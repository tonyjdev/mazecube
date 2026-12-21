class_name DevourerBoss
extends Boss
## El Devorador, jefe de la zona II (ver docs/jefe_devorador.md): un escarabajo
## enorme que se come el suelo del claro.
##
## - Ocupa 2×2 casillas (FOOT desde `cell`, su esquina de arriba a la
##   izquierda): anda, muerde, pisa y recibe golpes en todas ellas.
## - Duerme en su sitio hasta WAKE_TIME segundos después de que el cubo entre
##   en su zona (`area`).
## - Primer movimiento, solo la primera vez que entra el cubo: va al árbol más
##   cercano y pisa a su lado, para que se vea cómo cae la fruta (ver
##   _start_intro). Después de morir el cubo ya no lo repite.
## - Acecho: anda casilla a casilla hacia el cubo, más despacio que él (`step`
##   segundos por casilla: STEP_MOVE andando y el resto parado, vigilando),
##   sin pisar la casilla a la que va el cubo ni las de junto a las entradas.
##   Tocarle mata.
## - Mordisco: parado, con el cubo a BITE_REACH casillas o menos, mira las
##   cuatro direcciones. Si mordiendo en una lo alcanzaría en caso de que no
##   gire (también si solo va a cruzar esa franja), avisa `warn` segundos (las
##   casillas se ponen rojas y salta hierba) y avanza mordiendo hasta `bite`
##   casillas a BITE_SPEED. Solo ataca si se puede esquivar girando una vez
##   (Enemy._can_dodge_all).
## - Detrás deja una zanja de dos de ancho: las casillas mordidas se agrietan y
##   a los TRENCH_CRACK segundos se hunden (ver FloorHole, que se cierra
##   solo). Una zanja nunca toca otro hoyo, ni en diagonal, y no se abren más
##   de `holes` a la vez. Después mastica `chew` segundos, quieto.
## - Pisotón: si el cubo va a pasar a su lado (las 6×6 casillas a su
##   alrededor, STOMP_REACH), se agacha y tiembla, salta como el cubo y cae al acabar los
##   STOMP_WARN segundos de aviso (esas casillas se ponen rojas): mata en ellas. Con las mismas reglas de esquivar.
## - Árboles (`trees`, casillas de muro de la zona): un pisotón al lado de un
##   tronco, del cubo (habilidad) o del Devorador, o el cubo chocando con el
##   tronco (por si aún no tiene el pisotón), sacude el árbol y cae una
##   fruta en cualquier parte del claro (las ramas lo cubren entero). Su sombra
##   avisa FRUIT_FALL segundos antes. Solo hay una a la vez.
## - Fruta: él lo deja todo (menos un ataque ya avisado) y va a por ella
##   deprisa, sin atacar, hasta tenerla bajo el cuerpo. Si el cubo pasa por
##   encima antes, la aplasta.
## - Come `eat` segundos y mientras tanto abre las placas del caparazón: es un
##   obstáculo inofensivo. Chocar con él de frente (o un dash o un pisotón) le
##   arranca una placa: pierde una de sus LIVES vidas. Un golpe por fruta.
##   Golpeado, se queda DOWN_TIME segundos con pajaritos y vuelve a acechar.
## - Desde el primer golpe salen larvas (ver BossWaves).
## - Al morir el cubo vuelve a su sitio y se duerme, con las vidas que le
##   quedaran.

const LIVES := 6
const WAKE_TIME := 2.0
const FOOT: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
## Distancia al cubo (en cuadrado, desde el centro) a la que lo mata al tocarlo.
const BODY_REACH := 1.2
## Solo intenta morder con el cubo a esta distancia o menos (en casillas).
const BITE_REACH := 7.0
const STEP_MOVE := 0.3
## Casillas por segundo al morder (el cubo va a 2,5).
const BITE_SPEED := 8.0
const TRENCH_CRACK := 0.7
const RETURN_STEP_TIME := 0.3
## Pisotón: aviso, lo que dura el golpe y el descanso.
const STOMP_WARN := 0.9
const STOMP_HIT := 0.15
const STOMP_REST := 0.7
## Casillas alrededor de su cuerpo a las que llega el pisotón (6×6 en total).
const STOMP_REACH := 2
## Salto del pisotón, como el del cubo (ver RollingCube): sube en JUMP_RISE,
## cae en JUMP_FALL justo al acabar el aviso y se aplasta al tocar el suelo.
const JUMP_RISE := 0.22
const JUMP_FALL := 0.1
const JUMP_HEIGHT := 1.0
const SQUASH := 0.28
const SQUASH_TIME := 0.2
## Al despertar va al árbol más cercano y pisa a su lado: así se ve qué hay que
## hacer para que caiga la fruta. Si en INTRO_PATIENCE segundos no llega,
## acecha sin más.
const INTRO_STEP_TIME := 0.35
const INTRO_PATIENCE := 8.0
## Fruta: lo que tarda en caer (con su sombra de aviso), altura desde la que
## cae, distancia mínima (en cuadrado) al cubo, paso del Devorador al ir a por
## ella y lo que la busca antes de rendirse si no puede llegar.
const FRUIT_FALL := 0.9
const FRUIT_HEIGHT := 3.2
const FRUIT_CUBE_GAP := 2
const FRUIT_STEP_TIME := 0.3
const FETCH_PATIENCE := 6.0
const DOWN_TIME := 1.5
## Fases, cada una desde `damage` golpes recibidos:
## - step: segundos por casilla al acechar.
## - warn: segundos de aviso antes de morder.
## - bite: casillas que avanza mordiendo, como mucho.
## - chew: segundos quieto después de morder.
## - holes: casillas de zanja que puede haber a la vez.
## - eat: segundos comiendo (se le puede golpear).
const PHASES: Array[Dictionary] = [
	{"damage": 0, "step": 0.6, "warn": 1.2, "bite": 3, "chew": 1.0, "holes": 6, "eat": 3.0},
	{"damage": 2, "step": 0.5, "warn": 1.1, "bite": 4, "chew": 0.85, "holes": 8, "eat": 2.5},
	{"damage": 4, "step": 0.45, "warn": 1.0, "bite": 5, "chew": 0.7, "holes": 10, "eat": 2.0},
]
const WAVE_SIZES: Array[int] = [0, 1, 1, 2, 2, 2]

const SHELL_COLOR := Color(0.18, 0.36, 0.14)
const BELLY_COLOR := Color(0.12, 0.24, 0.10)
const PLATE_COLOR := Color(0.45, 0.28, 0.12)
## Lo que se ve bajo las placas abiertas: su punto débil.
const SOFT_COLOR := Color(1.0, 0.55, 0.30)
const JAW_COLOR := Color(0.30, 0.17, 0.07)
const EYE_COLOR := Color(1.0, 0.78, 0.15)
const LEG_COLOR := Color(0.10, 0.16, 0.07)
const LANE_COLOR := Color(0.85, 0.20, 0.05)
const GRASS_COLOR := Color(0.35, 0.62, 0.18)
const FRUIT_COLOR := Color(0.85, 0.10, 0.08)
const LEAF_COLOR := Color(0.25, 0.65, 0.15)
const BARK_COLOR := Color(0.36, 0.23, 0.12)
const LANE_HEIGHT := 0.025
const TURN_SPEED := 12.0
const DEBRIS_DROPS := 48
const PLATES := 6
## Escala del dibujo (hecho para una casilla de largo) y lo que se adelanta
## para quedar centrado en sus 2×2 casillas.
const SIZE := 1.2
const MODEL_SHIFT := 0.25
## Placas abiertas al comer: ángulo, meneo y velocidad al abrirse.
const PLATE_OPEN := 1.0
const PLATE_WOBBLE := 0.12
const PLATE_SPEED := 8.0
## Árboles: distancia al tronco (en horizontal) a la que las ramas empiezan a
## desvanecerse y a la que ya no se ven.
const FADE_FROM := 2.6
const FADE_TO := 5.5
## Radio por debajo del cual una rama es de cuatro lados en vez de seis.
const THIN_LIMB := 0.09
const SHADE_TEXTURE := "res://textures/devourer_shade.png"
const SHADE_ALPHA := 0.5
const SHADE_SWAY := 0.06

const NO_FRUIT := Vector2i(-1, -1)

enum State { SLEEP, STALK, WARN, BITE, CHEW, RETURN, FETCH, EAT, DOWN, RAISE, SLAM, INTRO }

var state := State.SLEEP
## Troncos (los da Level con el campo "trees" del jefe).
var trees: Array = []

var _state_left := WAKE_TIME
## Esquina de arriba a la izquierda (en casillas, con decimales).
var _at := Vector2.ZERO
## Paso en curso: de dónde a dónde y cuánto lleva (0 a 1).
var _step_from := Vector2i.ZERO
var _step_to := Vector2i.ZERO
var _step_t := 1.0
var _step_time := 0.75
var _pause_left := 0.0
## Ataque avisado: casillas en las que mata, en orden, y en qué paso del
## mordisco (desde 1) cae cada una; también dónde acaba.
var _lane: Array[Vector2i] = []
var _lane_step: Array[int] = []
var _bite_dir := Vector2i.ZERO
var _bite_from := Vector2.ZERO
var _bite_to := Vector2i.ZERO
## Fruta: casilla (NO_FRUIT si no hay) y segundos que le quedan de caída;
## sitio desde el que se la come.
var _fruit := NO_FRUIT
var _fruit_fall := 0.0
var _fetch_goal := Vector2i.ZERO
var _fetch_left := 0.0
var _time := 0.0
var _yaw := 0.0
var _plate_angle := 0.0
var _squash_left := 0.0
## Ya ha enseñado el pisotón junto al árbol.
var _intro_done := false
## Superficies del árbol mientras se genera (ver _tree_mesh).
var _tree_solid: SurfaceTool
var _tree_fade: SurfaceTool
var _body: Node3D
var _model: Node3D
var _jaws: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _plates: Array[Node3D] = []
var _marks: Array[MeshInstance3D] = []
var _mark_mat: StandardMaterial3D
var _grass: CPUParticles3D
var _shell: StandardMaterial3D
var _plate_mat: StandardMaterial3D
var _fruit_node: Node3D
var _fruit_shadow: MeshInstance3D
var _fruit_shadow_mat: StandardMaterial3D
## Árboles y sombra de las ramas: cuelgan del nivel, no del jefe, para que
## sigan ahí cuando lo derrotan.
var _scenery: Node3D
## Por árbol: { "cell", "tree" (Node3D), "leaves" (CPUParticles3D), "shake"
## (segundos que le quedan de sacudida) }.
var _trees: Array[Dictionary] = []


func _init() -> void:
	super()
	float_height = 0.0


func setup(target_level: Level, start: Vector2i) -> void:
	super(target_level, start)
	_step_from = start
	_step_to = start
	_move_to(Vector2(start))
	level.add_child(_scenery)
	_sway_shade()


func max_lives() -> int:
	return LIVES


func phases() -> Array[Dictionary]:
	return PHASES


func wave_sizes() -> Array[int]:
	return WAVE_SIZES


func is_fighting() -> bool:
	return state != State.SLEEP and state != State.RETURN and _sees_cube()


func occupies(target: Vector2i) -> bool:
	return _in_foot(_step_from, target) or _in_foot(_step_to, target)


func solid_cells() -> Array[Vector2i]:
	var cells := _foot(_step_from)
	for c in _foot(_step_to):
		if not cells.has(c):
			cells.append(c)
	return cells


func board_position() -> Vector2:
	return _center()


func reward_position() -> Vector2:
	return _center()


func touches_cube(cube_pos: Vector2) -> bool:
	match state:
		State.SLEEP, State.EAT, State.DOWN:
			return false
		State.SLAM:
			return _lane.has(Vector2i(cube_pos.round()))
	var d := cube_pos - _center()
	return maxf(absf(d.x), absf(d.y)) < BODY_REACH


func is_stunned() -> bool:
	return state == State.EAT


func repels_dash() -> bool:
	return state != State.EAT


func take_hit() -> void:
	if state != State.EAT:
		return
	_drop_plate()
	_clear_fruit()
	if _lose_life():
		Sfx.play("devourer_hurt", 0.05)
		Sfx.play("birds", 0.0, -6.0)
		_enter(State.DOWN, DOWN_TIME)


## Pisotón del cubo (ver Level.stomp): junto a un tronco, cae una fruta.
func stomped_near(center: Vector2i, _radius: int) -> void:
	_shake_tree_near([center])


func _on_defeated() -> void:
	_clear_fruit()


## El ataque anunciado: cada casilla con el momento en que la alcanza.
func pending_strikes() -> Array[Vector3]:
	match state:
		State.WARN:
			return _lane_strikes(_state_left)
		State.BITE:
			return _lane_strikes(0.0)
		State.RAISE:
			return _stomp_strikes(_state_left)
		State.SLAM:
			return _stomp_strikes(0.0)
	return []


func on_cube_died() -> void:
	waves.scare()
	_clear_fruit()
	if state != State.SLEEP:
		_enter(State.RETURN, 0.0)


func _process(delta: float) -> void:
	if level == null:
		return
	if level.are_enemies_frozen():
		_animate(delta)
		return
	_state_left -= delta
	if cube != null and not cube.bounced.is_connected(_on_cube_bounced):
		cube.bounced.connect(_on_cube_bounced)
	_update_fruit(delta)
	match state:
		State.SLEEP:
			if not _sees_cube():
				_state_left = WAKE_TIME
			elif _state_left <= 0.0:
				Sfx.play("devourer_wake", 0.05)
				_start_intro()
		State.INTRO:
			_intro(delta)
		State.STALK:
			_stalk(delta)
		State.WARN:
			if _state_left <= 0.0:
				_bite_from = _at
				Sfx.play("devourer_bite", 0.05)
				_enter(State.BITE, _bite_time())
		State.BITE:
			var done := clampf(1.0 - _state_left / _bite_time(), 0.0, 1.0)
			_move_to(_bite_from.lerp(Vector2(_bite_to), done))
			waves.crush(_center(), BODY_REACH + 0.3)
			if _state_left <= 0.0:
				_step_from = _bite_to
				_step_to = _bite_to
				_step_t = 1.0
				_move_to(Vector2(_bite_to))
				_dig_trench()
				_enter(State.CHEW, phase()["chew"])
		State.RAISE:
			if _state_left <= JUMP_RISE + JUMP_FALL and _state_left + delta > JUMP_RISE + JUMP_FALL:
				Sfx.play("devourer_jump", 0.05)
			if _state_left <= 0.0:
				Sfx.play("devourer_slam", 0.05)
				level.boss_crashed.emit(cell)
				waves.crush(_center(), 2.0)
				_shake_tree_near(_foot(cell))
				_squash_left = SQUASH_TIME
				_grass.restart()
				_enter(State.SLAM, STOMP_HIT)
		State.SLAM:
			if _state_left <= 0.0:
				_enter(State.CHEW, STOMP_REST)
		State.CHEW:
			if _state_left <= 0.0:
				_enter(State.STALK, 0.0)
		State.RETURN:
			_walk_home(delta)
		State.FETCH:
			_fetch(delta)
		State.EAT:
			if _state_left <= 0.0:
				_clear_fruit()
				_enter(State.STALK, 0.0)
		State.DOWN:
			if _state_left <= 0.0:
				_enter(State.STALK, 0.0)
	_animate(delta)


func _enter(next: State, duration: float) -> void:
	state = next
	_state_left = duration
	var still := next == State.EAT or next == State.DOWN
	if solid != still:
		solid = still
		level.solid_cells_changed()
	if next == State.STALK:
		_pause_left = 0.0


# --- Cuerpo de 2×2 -------------------------------------------------------------

func _foot(anchor: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for offset in FOOT:
		cells.append(anchor + offset)
	return cells


func _in_foot(anchor: Vector2i, target: Vector2i) -> bool:
	var d := target - anchor
	return d.x >= 0 and d.x <= 1 and d.y >= 0 and d.y <= 1


func _center() -> Vector2:
	return _at + Vector2(0.5, 0.5)


## Puede ponerse con la esquina en `anchor`.
func _fits(anchor: Vector2i) -> bool:
	for c in _foot(anchor):
		if not _can_walk(c):
			return false
	return true


## Casilla por la que puede andar.
func _can_walk(target: Vector2i) -> bool:
	return in_territory(target) and level.enemy_can_pass(target) and not level.has_hole(target) \
		and not level.solid_enemy_at(target, self)


# --- Árboles y fruta -----------------------------------------------------------

## Si alguna de `cells` está al lado de un tronco, lo sacude y, si no hay otra,
## cae una fruta.
func _shake_tree_near(cells: Array[Vector2i]) -> void:
	for tree in _trees:
		var trunk: Vector2i = tree["cell"]
		var near := false
		for c in cells:
			if maxi(absi(c.x - trunk.x), absi(c.y - trunk.y)) <= 1:
				near = true
		if not near:
			continue
		tree["shake"] = 0.6
		tree["leaves"].restart()
		Sfx.play("tree_shake", 0.1)
		if _fruit == NO_FRUIT and state != State.SLEEP and state != State.RETURN:
			_drop_fruit()
		return


## Chocar con un tronco también lo sacude: así cae fruta aunque el cubo no
## tenga aún el pisotón (se compra en la tienda).
func _on_cube_bounced(at: Vector2i) -> void:
	var hit := at - cube.heading
	for tree in _trees:
		if tree["cell"] == hit:
			_shake_tree_near([hit] as Array[Vector2i])
			return


## Casilla del claro en la que cae la fruta: lejos del cubo, fuera del cuerpo
## del Devorador y donde él quepa para comérsela.
func _drop_fruit() -> void:
	var options: Array[Vector2i] = []
	for x in range(area.position.x, area.end.x):
		for y in range(area.position.y, area.end.y):
			var c := Vector2i(x, y)
			var gap := maxi(absi(c.x - cube.cell.x), absi(c.y - cube.cell.y))
			if gap < FRUIT_CUBE_GAP or c == cube.roll_target() or occupies(c) or not _can_walk(c) \
					or waves.is_front(c) or _eating_spots(c).is_empty():
				continue
			options.append(c)
	if options.is_empty():
		return
	_fruit = options.pick_random()
	_fruit_fall = FRUIT_FALL


## Sitios (esquinas) desde los que tiene la fruta `c` bajo el cuerpo.
func _eating_spots(c: Vector2i) -> Array[Vector2i]:
	var spots: Array[Vector2i] = []
	for offset in FOOT:
		var anchor := c - offset
		var fits := true
		for f in _foot(anchor):
			if not occupies(f) and not _can_walk(f):
				fits = false
		if fits:
			spots.append(anchor)
	return spots


## Deja caer la fruta y mira si el cubo la aplasta.
func _update_fruit(delta: float) -> void:
	for tree in _trees:
		tree["shake"] = maxf(tree["shake"] - delta, 0.0)
	if _fruit == NO_FRUIT:
		return
	if _fruit_fall > 0.0:
		_fruit_fall -= delta
		if _fruit_fall <= 0.0:
			Sfx.play("fruit_drop", 0.05)
	if state != State.EAT and cube != null and cube.is_alive() and cube.cell == _fruit:
		Sfx.play("splat", 0.05, -6.0)
		_clear_fruit()
		if state == State.FETCH:
			_enter(State.STALK, 0.0)
		return
	if state == State.STALK or state == State.CHEW:
		_fetch_left = FETCH_PATIENCE
		_choose_eating_spot()
		_enter(State.FETCH, 0.0)


## El sitio más cercano desde el que comérsela.
func _choose_eating_spot() -> void:
	var steps := _distances(cell, _fits)
	var best := -1
	for spot in _eating_spots(_fruit):
		if steps.has(spot) and (best < 0 or steps[spot] < best):
			best = steps[spot]
			_fetch_goal = spot
	if best < 0:
		_fetch_goal = cell


func _clear_fruit() -> void:
	_fruit = NO_FRUIT


## Va a por la fruta por el camino más corto. Al tenerla debajo, come.
func _fetch(delta: float) -> void:
	_fetch_left -= delta
	if _advance_step(delta):
		return
	if _fruit == NO_FRUIT or _fetch_left <= 0.0:
		_clear_fruit()
		_enter(State.STALK, 0.0)
		return
	if _in_foot(cell, _fruit):
		if _fruit_fall <= 0.0:
			_face(Vector2(_fruit) - _center())
			Sfx.play("devourer_eat", 0.05)
			_enter(State.EAT, phase()["eat"])
		return
	if not _fits(_fetch_goal) and cell != _fetch_goal:
		_choose_eating_spot()
	var next := _first_step_towards(_fetch_goal, _fits)
	if next == cell or not _safe_step(next):
		return
	_begin_step(next, FRUIT_STEP_TIME)


## Mira hacia la dirección más parecida a `toward` (la de ahora si empata).
func _face(toward: Vector2) -> void:
	var best := heading
	var score := Vector2(heading).dot(toward) + 0.01
	for dir in DIRS:
		if Vector2(dir).dot(toward) > score:
			score = Vector2(dir).dot(toward)
			best = dir
	heading = best


# --- Primer pisotón -------------------------------------------------------------

## La primera vez que despierta va al árbol más cercano; si no hay árboles o
## ya lo hizo, acecha.
func _start_intro() -> void:
	if _intro_done or _trees.is_empty():
		_enter(State.STALK, 0.0)
		return
	var steps := _distances(cell, _fits)
	var best := -1
	for anchor: Vector2i in steps:
		if not _beside_tree(anchor):
			continue
		if best < 0 or steps[anchor] < best:
			best = steps[anchor]
			_fetch_goal = anchor
	if best < 0:
		_intro_done = true
		_enter(State.STALK, 0.0)
		return
	_enter(State.INTRO, INTRO_PATIENCE)


## Alguna casilla del cuerpo con la esquina en `anchor` está al lado de un
## tronco.
func _beside_tree(anchor: Vector2i) -> bool:
	for tree in _trees:
		var trunk: Vector2i = tree["cell"]
		for c in _foot(anchor):
			if maxi(absi(c.x - trunk.x), absi(c.y - trunk.y)) <= 1:
				return true
	return false


## Va hacia el árbol y, al llegar, pisa (si el cubo puede librarse).
func _intro(delta: float) -> void:
	if _advance_step(delta):
		return
	if not _sees_cube() or _state_left <= 0.0:
		_intro_done = true
		_enter(State.STALK, 0.0)
		return
	if cell == _fetch_goal:
		var trunk: Vector2i = _trees[0]["cell"]
		for tree in _trees:
			if _beside_tree_cell(tree["cell"]):
				trunk = tree["cell"]
		_face(Vector2(trunk) - _center())
		_lane = _stomp_cells()
		if _lane.is_empty() or not _can_dodge_all(_stomp_strikes(STOMP_WARN)):
			_lane = []
			return
		_intro_done = true
		Sfx.play("devourer_crouch", 0.05)
		_enter(State.RAISE, STOMP_WARN)
		return
	var next := _first_step_towards(_fetch_goal, _fits)
	if next == cell or not _safe_step(next):
		return
	_begin_step(next, INTRO_STEP_TIME)


func _beside_tree_cell(trunk: Vector2i) -> bool:
	for c in _foot(cell):
		if maxi(absi(c.x - trunk.x), absi(c.y - trunk.y)) <= 1:
			return true
	return false


# --- Acecho ------------------------------------------------------------------

func _stalk(delta: float) -> void:
	if _advance_step(delta):
		return
	if not _sees_cube():
		_enter(State.RETURN, 0.0)
		return
	if _try_stomp() or _try_bite():
		return
	_pause_left -= delta
	if _pause_left > 0.0:
		return
	var next := _first_step_towards(cube.roll_target(), _fits)
	if next == cell or not _safe_step(next):
		return
	_begin_step(next, STEP_MOVE)
	_pause_left = phase()["step"] - STEP_MOVE


## No se echa encima del cubo: ni su casilla ni las dos siguientes.
func _safe_step(next: Vector2i) -> bool:
	for c: Vector2i in [cube.cell, cube.roll_target(), cube.roll_target() + cube.heading]:
		if _in_foot(next, c):
			return false
	return true


func _begin_step(next: Vector2i, seconds: float) -> void:
	heading = next - cell
	_step_from = cell
	_step_to = next
	_step_t = 0.0
	_step_time = seconds
	if solid:
		level.solid_cells_changed()


## Avanza el paso en curso. Devuelve si sigue andando.
func _advance_step(delta: float) -> bool:
	if _step_t >= 1.0:
		return false
	_step_t = minf(_step_t + delta / _step_time, 1.0)
	var eased := _step_t * _step_t * (3.0 - 2.0 * _step_t)
	_move_to(Vector2(_step_from).lerp(Vector2(_step_to), eased))
	if _step_t >= 1.0:
		_step_from = _step_to
		_move_to(Vector2(_step_to))
		return false
	return true


func _walk_home(delta: float) -> void:
	if _advance_step(delta):
		return
	if cell == _home:
		_enter(State.SLEEP, WAKE_TIME)
		return
	var next := _first_step_towards(_home, func(anchor: Vector2i) -> bool:
		for c in _foot(anchor):
			if not area.has_point(c) or not level.is_terrain_walkable(c) or level.has_hole(c):
				return false
		return true)
	if next != cell:
		_begin_step(next, RETURN_STEP_TIME)


# --- Ataques -----------------------------------------------------------------

## Pisotón si el cubo va a pasar a su lado y puede librarse girando una vez.
func _try_stomp() -> bool:
	if Vector2(cube.roll_target()).distance_to(_center()) > 2.5 + STOMP_REACH:
		return false
	_lane = _stomp_cells()
	if _lane.is_empty():
		return false
	var strikes := _stomp_strikes(STOMP_WARN)
	if _survives(strikes, STOMP_WARN, cube.time_to_next_step(), -1, 1) or not _can_dodge_all(strikes):
		_lane = []
		return false
	Sfx.play("devourer_crouch", 0.05)
	_enter(State.RAISE, STOMP_WARN)
	return true


## Casillas del pisotón: las de su cuerpo y STOMP_REACH más alrededor (vacío
## si alguna está junto a una entrada).
func _stomp_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for dx in range(-STOMP_REACH, 2 + STOMP_REACH):
		for dy in range(-STOMP_REACH, 2 + STOMP_REACH):
			var c := cell + Vector2i(dx, dy)
			if _exits.has(c):
				return []
			if level.is_terrain_walkable(c):
				cells.append(c)
	return cells


func _stomp_strikes(delay: float) -> Array[Vector3]:
	var strikes: Array[Vector3] = []
	for c in _lane:
		strikes.append(Vector3(c.x, c.y, delay))
	return strikes


## Mira las cuatro direcciones: si al morder en una de ellas alcanzaría al cubo
## en caso de que no gire, y puede esquivarlo girando una vez, avisa.
func _try_bite() -> bool:
	if Vector2(cube.roll_target()).distance_to(_center()) > BITE_REACH:
		return false
	var warn: float = phase()["warn"]
	var start := cube.time_to_next_step()
	for dir in DIRS:
		var lane: Array[Vector2i] = []
		var steps: Array[int] = []
		var anchor := cell
		for i in phase()["bite"]:
			var next := anchor + dir
			if not _fits(next):
				break
			for c in _foot(next):
				if not _in_foot(anchor, c):
					lane.append(c)
					steps.append(i + 1)
			anchor = next
		if steps.is_empty() or steps[-1] < 2:
			continue
		_lane = lane
		_lane_step = steps
		var strikes := _lane_strikes(warn)
		if not _survives(strikes, strikes[-1].z, start, -1, 1) and _can_dodge_all(strikes):
			_bite_dir = dir
			_bite_to = anchor
			heading = dir
			Sfx.play("devourer_warn", 0.05)
			_enter(State.WARN, warn)
			return true
	_lane = []
	return false


func _bite_time() -> float:
	return _lane_step[-1] / BITE_SPEED


## Casillas del mordisco con el momento en que llega a cada una, contando
## desde dentro de `delay` segundos.
func _lane_strikes(delay: float) -> Array[Vector3]:
	var strikes: Array[Vector3] = []
	for i in _lane.size():
		strikes.append(Vector3(_lane[i].x, _lane[i].y, delay + _lane_step[i] / BITE_SPEED))
	return strikes


## Agrieta lo mordido, menos donde se queda, si cabe y no toca otro hoyo.
func _dig_trench() -> void:
	var trench: Array[Vector2i] = []
	for c in _lane:
		if not _in_foot(_bite_to, c):
			trench.append(c)
	if trench.is_empty() or level.holes_of(self) + trench.size() > phase()["holes"]:
		return
	for c in trench:
		if waves.is_front(c):
			return
		for hole: Vector2i in level.hole_cells():
			if maxi(absi(hole.x - c.x), absi(hole.y - c.y)) <= 1:
				return
	var first := true
	for c in trench:
		if level.crack_floor(c, self, TRENCH_CRACK, not first):
			first = false


func _move_to(at: Vector2) -> void:
	_at = at
	position = Vector3(at.x, 0.0, at.y) * Level.CELL_SIZE
	cell = Vector2i(at.round())
	_from = cell
	_to = cell


# --- Aspecto -----------------------------------------------------------------

## Escarabajo de cubos que mira hacia -Z: cuerpo, seis placas encima (con
## bisagra en el borde de delante), cabeza con dos mandíbulas y seis patas.
## También los árboles, la sombra de sus ramas, la fruta y las marcas.
func _build_visual() -> Node3D:
	var root := Node3D.new()
	_body = Node3D.new()
	root.add_child(_body)
	_model = Node3D.new()
	_model.scale = Vector3.ONE * SIZE
	_model.position.z = MODEL_SHIFT * SIZE
	_body.add_child(_model)
	_shell = _make_material(SHELL_COLOR)
	_plate_mat = _make_material(PLATE_COLOR)
	var belly := _make_material(BELLY_COLOR)
	var jaw := _make_material(JAW_COLOR)
	var leg := _make_material(LEG_COLOR)
	_box(_model, Vector3(0.92, 0.36, 1.12), belly, Vector3(0, 0.30, 0.05))
	_box(_model, Vector3(0.84, 0.16, 1.02), _shell, Vector3(0, 0.54, 0.05))
	_box(_model, Vector3(0.76, 0.03, 0.94), _make_material(SOFT_COLOR, 0.5), Vector3(0, 0.635, 0.05))
	for i in PLATES:
		var row := i / 2
		var side := -1.0 if i % 2 == 0 else 1.0
		var hinge := Node3D.new()
		hinge.position = Vector3(side * 0.21, 0.69, -0.42 + row * 0.33)
		_model.add_child(hinge)
		_box(hinge, Vector3(0.38, 0.10, 0.31), _plate_mat, Vector3(0, 0, 0.155))
		_plates.append(hinge)
	var head := Node3D.new()
	head.position = Vector3(0, 0.34, -0.62)
	_model.add_child(head)
	_box(head, Vector3(0.56, 0.30, 0.30), _shell, Vector3.ZERO)
	var eye := _make_material(EYE_COLOR, 0.6)
	for side: float in [-1.0, 1.0]:
		_box(head, Vector3(0.10, 0.10, 0.06), eye, Vector3(side * 0.18, 0.07, -0.15))
		var pivot := Node3D.new()
		pivot.position = Vector3(side * 0.20, -0.06, -0.14)
		head.add_child(pivot)
		_box(pivot, Vector3(0.10, 0.09, 0.34), jaw, Vector3(0, 0, -0.15))
		_box(pivot, Vector3(0.14, 0.09, 0.08), jaw, Vector3(-side * 0.06, 0, -0.30))
		_jaws.append(pivot)
	for i in 6:
		var side := -1.0 if i < 3 else 1.0
		var pivot := Node3D.new()
		pivot.position = Vector3(side * 0.44, 0.24, -0.35 + (i % 3) * 0.36)
		_model.add_child(pivot)
		_box(pivot, Vector3(0.30, 0.08, 0.08), leg, Vector3(side * 0.14, 0.02, 0))
		_box(pivot, Vector3(0.08, 0.26, 0.08), leg, Vector3(side * 0.27, -0.10, 0))
		_legs.append(pivot)
	_mark_mat = StandardMaterial3D.new()
	_mark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mark_mat.albedo_color = Color(LANE_COLOR, 0.0)
	var tile := BoxMesh.new()
	tile.size = Vector3(0.9, 0.01, 0.9)
	tile.material = _mark_mat
	for i in (2 + 2 * STOMP_REACH) * (2 + 2 * STOMP_REACH):
		var mark := MeshInstance3D.new()
		mark.mesh = tile
		mark.visible = false
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mark)
		_marks.append(mark)
	_grass = CPUParticles3D.new()
	_grass.amount = 32
	_grass.lifetime = 0.5
	_grass.emitting = false
	_grass.local_coords = false
	var blade := BoxMesh.new()
	blade.size = Vector3(0.05, 0.12, 0.05)
	blade.material = _make_material(GRASS_COLOR)
	_grass.mesh = blade
	_grass.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_grass.direction = Vector3.UP
	_grass.spread = 30.0
	_grass.initial_velocity_min = 1.2
	_grass.initial_velocity_max = 2.4
	_grass.gravity = Vector3.DOWN * 9.0
	root.add_child(_grass)
	_build_fruit(root)
	_scenery = Node3D.new()
	_scenery.name = "DevourerScenery"
	for i in trees.size():
		_build_tree(_scenery, trees[i], i)
	if not trees.is_empty():
		_build_shade(_scenery)
	_build_birds(root)
	return root


func _build_fruit(root: Node3D) -> void:
	_fruit_node = Node3D.new()
	_fruit_node.visible = false
	root.add_child(_fruit_node)
	_box(_fruit_node, Vector3(0.34, 0.34, 0.34), _make_material(FRUIT_COLOR, 0.15), Vector3(0, 0.17, 0))
	_box(_fruit_node, Vector3(0.05, 0.10, 0.05), _make_material(LEG_COLOR), Vector3(0, 0.38, 0))
	_box(_fruit_node, Vector3(0.16, 0.03, 0.08), _make_material(LEAF_COLOR), Vector3(0.08, 0.40, 0))
	_fruit_shadow_mat = StandardMaterial3D.new()
	_fruit_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_fruit_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fruit_shadow_mat.albedo_color = Color(0, 0, 0, 0)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.38
	disc.bottom_radius = 0.38
	disc.height = 0.01
	disc.radial_segments = 20
	disc.rings = 1
	disc.material = _fruit_shadow_mat
	_fruit_shadow = MeshInstance3D.new()
	_fruit_shadow.mesh = disc
	_fruit_shadow.visible = false
	_fruit_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(_fruit_shadow)


## Árbol sobre el muro de `trunk`: una malla de tronco y ramas que se abren
## hacia el centro de la zona y se desvanecen (alfa por vértice) antes de
## llegar a la copa.
func _build_tree(root: Node3D, trunk: Vector2i, index: int) -> void:
	var center := Vector2(area.position) + Vector2(area.size - Vector2i.ONE) * 0.5
	var toward := (center - Vector2(trunk)).normalized()
	var base := Node3D.new()
	base.position = _board(Vector2(trunk), Level.WALL_HEIGHT)
	base.rotation.y = atan2(toward.x, toward.y)
	root.add_child(base)
	var tree := MeshInstance3D.new()
	tree.mesh = _tree_mesh(31 + index * 17)
	# Lo cercano al tronco es opaco; solo lo que se desvanece es transparente.
	for surface in tree.mesh.get_surface_count():
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = 0.9
		# Corteza mate: la luz por vértice no se distingue y ahorra en el móvil.
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		if surface == 1:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tree.mesh.surface_set_material(surface, mat)
	tree.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	base.add_child(tree)
	var leaves := CPUParticles3D.new()
	leaves.amount = 36
	leaves.lifetime = 1.6
	leaves.one_shot = true
	leaves.emitting = false
	leaves.local_coords = false
	leaves.explosiveness = 0.8
	var leaf := BoxMesh.new()
	leaf.size = Vector3(0.12, 0.02, 0.08)
	leaf.material = _make_material(LEAF_COLOR)
	leaves.mesh = leaf
	leaves.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	leaves.emission_box_extents = Vector3(2.0, 0.4, 1.8)
	leaves.position = Vector3(0, 3.8, 2.2)
	leaves.direction = Vector3.DOWN
	leaves.spread = 60.0
	leaves.initial_velocity_min = 0.3
	leaves.initial_velocity_max = 0.8
	leaves.gravity = Vector3.DOWN * 1.8
	leaves.angular_velocity_min = -180.0
	leaves.angular_velocity_max = 180.0
	base.add_child(leaves)
	_trees.append({"cell": trunk, "tree": tree, "leaves": leaves, "shake": 0.0})


## Tronco y ramas (troncos de cono), con +Z hacia el centro del claro. El alfa
## de cada vértice baja con la distancia al tronco. Dos superficies: la 0, opaca
## (lo que está a menos de FADE_FROM), y la 1, la que se desvanece. Lo que queda
## más allá de FADE_TO no se genera.
func _tree_mesh(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_tree_solid = SurfaceTool.new()
	_tree_solid.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tree_fade = SurfaceTool.new()
	_tree_fade.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st := _tree_solid
	# Tronco en tres tramos, algo inclinado hacia el centro.
	var low := Vector3(0, 1.4, 0.12)
	var mid := Vector3(0, 2.6, 0.4)
	var top := Vector3(0, 3.6, 0.8)
	_limb(st, Vector3.ZERO, low, 0.5, 0.4)
	_limb(st, low, mid, 0.4, 0.32)
	_limb(st, mid, top, 0.32, 0.24)
	# Ramas bajas a los lados y hacia el centro.
	for k in 4:
		var side := -1.0 if k % 2 == 0 else 1.0
		var at := low.lerp(mid, 0.3 + 0.45 * (k / 2))
		var dir := Vector3(side * rng.randf_range(0.6, 0.9), rng.randf_range(0.45, 0.65),
			rng.randf_range(0.5, 0.8)).normalized()
		_branch(st, rng, at, dir, 1.9, 0.2, 3)
	# Copa: ramas en abanico hacia el centro.
	for k in 6:
		var yaw := (k - 2.5) * 0.42 + rng.randf_range(-0.1, 0.1)
		var tilt := rng.randf_range(0.65, 1.05)
		var dir := Vector3(sin(yaw) * sin(tilt), cos(tilt), cos(yaw) * sin(tilt))
		_branch(st, rng, top, dir, 2.2, 0.22, 4)
	var mesh := ArrayMesh.new()
	for tool: SurfaceTool in [_tree_solid, _tree_fade]:
		tool.generate_normals()
		tool.commit(mesh)
	_tree_solid = null
	_tree_fade = null
	return mesh


## Rama que se abre en dos o tres más finas hasta `depth` niveles, con algo
## de curva.
func _branch(st: SurfaceTool, rng: RandomNumberGenerator, from: Vector3, dir: Vector3, length: float,
		radius: float, depth: int) -> void:
	var bend := (dir + Vector3(rng.randf_range(-0.25, 0.25), rng.randf_range(-0.1, 0.15),
		rng.randf_range(-0.25, 0.25))).normalized()
	var middle := from + dir * length * 0.5
	var end := middle + bend * length * 0.5
	_limb(st, from, middle, radius, radius * 0.85)
	_limb(st, middle, end, radius * 0.85, radius * 0.7)
	if depth <= 1 or Vector2(end.x, end.z).length() > FADE_TO:
		return
	var children := 3 if depth >= 3 else 2
	for k in children:
		var side := (k - (children - 1) * 0.5) * 0.9
		var axis := bend.cross(Vector3.UP)
		if axis.length_squared() < 0.001:
			axis = Vector3.RIGHT
		var child := bend.rotated(Vector3.UP, side + rng.randf_range(-0.2, 0.2)) \
			.rotated(axis.normalized(), rng.randf_range(-0.25, 0.15))
		_branch(st, rng, end, child.normalized(), length * rng.randf_range(0.6, 0.75), radius * 0.62,
			depth - 1)


## Tramo de cono de `a` a `b`: de seis lados, o de cuatro si es una ramita
## fina. Va a la superficie opaca o a la que se desvanece según lo lejos que
## llegue del tronco; si está entero más allá de FADE_TO, no se genera.
func _limb(_st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float) -> void:
	var near := minf(Vector2(a.x, a.z).length(), Vector2(b.x, b.z).length())
	var far := maxf(Vector2(a.x, a.z).length(), Vector2(b.x, b.z).length()) + ra
	if near - ra > FADE_TO:
		return
	var st := _tree_solid if far < FADE_FROM else _tree_fade
	var axis := (b - a).normalized()
	var side := axis.cross(Vector3.UP if absf(axis.y) < 0.95 else Vector3.RIGHT).normalized()
	var other := axis.cross(side).normalized()
	var sides := 6 if ra >= THIN_LIMB else 4
	for i in sides:
		var t0 := TAU * i / sides
		var t1 := TAU * (i + 1) / sides
		var d0 := side * cos(t0) + other * sin(t0)
		var d1 := side * cos(t1) + other * sin(t1)
		var p := [a + d0 * ra, a + d1 * ra, b + d1 * rb, b + d0 * rb]
		for idx: int in [0, 2, 1, 0, 3, 2]:
			var v: Vector3 = p[idx]
			var shade := 0.85 + 0.15 * sin(v.y * 7.0 + v.x * 3.0)
			st.set_color(Color(BARK_COLOR.r * shade, BARK_COLOR.g * shade, BARK_COLOR.b * shade,
				1.0 - smoothstep(FADE_FROM, FADE_TO, Vector2(v.x, v.z).length())))
			st.add_vertex(v)


## Sombra de las ramas sobre todo el claro (ver tools/make_branch_shade.py):
## un plano con una casilla de margen alrededor de la zona.
func _build_shade(root: Node3D) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(area.size + Vector2i(2, 2))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = load(SHADE_TEXTURE)
	mat.albedo_color = Color(0.0, 0.05, 0.0, SHADE_ALPHA)
	plane.material = mat
	var shade := MeshInstance3D.new()
	shade.name = "Shade"
	shade.mesh = plane
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var middle := Vector2(area.position) - Vector2.ONE * 1.5 + Vector2(area.size + Vector2i(2, 2)) * 0.5
	shade.position = _board(middle, 0.015)
	root.add_child(shade)


## La sombra se mece despacio, en bucle (sigue aunque el jefe ya no esté).
func _sway_shade() -> void:
	var shade := _scenery.get_node_or_null("Shade") as Node3D
	if shade == null:
		return
	var rest := shade.position
	var tween := _scenery.create_tween().set_loops()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for offset: Vector3 in [Vector3(1, 0, 0.6), Vector3(-0.4, 0, 1), Vector3(-1, 0, -0.5), Vector3(0.5, 0, -1)]:
		tween.tween_property(shade, "position", rest + offset * SHADE_SWAY, 1.8)


func _box(parent: Node3D, size: Vector3, material: Material, at: Vector3) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	parent.add_child(part)
	return part


## Quita una placa del caparazón, que salta en pedazos.
func _drop_plate() -> void:
	var index := damage()
	if index >= _plates.size():
		return
	_plates[index].visible = false
	var debris := EnemyDebris.new()
	debris.position = _board(_center(), 0.0)
	level.add_child(debris)
	_burst(debris, BoxMesh.new(), _plate_mat, Vector3.UP * 0.8, 14,
		0.06, 0.18, 0.4, 0.4, 1.5, 3.5, false)


func _animate(delta: float) -> void:
	_time += delta
	# Los hijos de `_visual` están en coordenadas del tablero.
	_visual.position = -position
	if heading != Vector2i.ZERO:
		var goal := atan2(-float(heading.x), -float(heading.y))
		_yaw = lerp_angle(_yaw, goal, minf(TURN_SPEED * delta, 1.0))
	var walking := (state == State.STALK or state == State.RETURN or state == State.FETCH \
		or state == State.INTRO) and _step_t < 1.0
	var pace := 16.0 if walking else (30.0 if state == State.BITE else 0.0)
	for i in _legs.size():
		var shift := PI if (i % 2 == 0) != (i < 3) else 0.0
		_legs[i].rotation.y = 0.35 * sin(_time * pace + shift) if pace > 0.0 else 0.0
	var open := 0.15
	match state:
		State.SLEEP:
			open = 0.0
		State.WARN:
			open = 0.55 + 0.08 * sin(_time * 30.0)
		State.BITE:
			open = 0.3 + 0.3 * sin(_time * 40.0)
		State.CHEW, State.EAT:
			open = 0.15 + 0.15 * sin(_time * 18.0)
		State.DOWN, State.RAISE:
			open = 0.45
	for i in _jaws.size():
		_jaws[i].rotation.y = open * (1.0 if i == 0 else -1.0)
	_body.position = _board(_center(), 0.03 * sin(_time * (2.0 if state == State.SLEEP else 8.0)))
	_body.rotation = Vector3(0, _yaw, 0)
	match state:
		State.WARN:
			_body.position.x += sin(_time * 60.0) * 0.03
		State.RAISE:
			_body.position.y = _jump_height()
			if _state_left > JUMP_RISE + JUMP_FALL:
				# Se agacha y tiembla antes de saltar.
				_body.position.y = -0.05
				_body.position.x += sin(_time * 55.0) * 0.025
		State.EAT:
			_body.rotation.x = -0.1
		State.DOWN:
			_body.rotation.z = 0.1 * sin(_time * 3.0)
	_squash_left = maxf(_squash_left - delta, 0.0)
	var squash := SQUASH * _squash_left / SQUASH_TIME
	if state == State.RAISE and _state_left > JUMP_RISE + JUMP_FALL:
		squash = 0.12
	_model.scale = Vector3(1.0 + squash * 0.5, 1.0 - squash, 1.0 + squash * 0.5) * SIZE
	_animate_plates(delta)
	_animate_marks()
	_animate_fruit()
	_animate_trees()
	_update_birds(delta, state == State.DOWN, _board(_center(), 1.4))


## Altura del salto del pisotón: sube deprisa, frenando, y cae de golpe justo
## al acabar el aviso (como el cubo).
func _jump_height() -> float:
	var left := _state_left
	if left > JUMP_RISE + JUMP_FALL:
		return 0.0
	if left > JUMP_FALL:
		var k := 1.0 - (left - JUMP_FALL) / JUMP_RISE
		return JUMP_HEIGHT * (1.0 - (1.0 - k) * (1.0 - k))
	var f := 1.0 - left / JUMP_FALL
	return JUMP_HEIGHT * (1.0 - f * f)


## Comiendo, las placas se abren por detrás y se mecen sin llegar a cerrarse.
func _animate_plates(delta: float) -> void:
	var goal := PLATE_OPEN if state == State.EAT else 0.0
	_plate_angle = move_toward(_plate_angle, goal, PLATE_SPEED * delta)
	for i in _plates.size():
		var wobble := PLATE_WOBBLE * sin(_time * 7.0 + i * 0.9) * (_plate_angle / PLATE_OPEN)
		_plates[i].rotation.x = -(_plate_angle - absf(wobble))


## Aviso: las casillas del ataque se van poniendo rojas.
func _animate_marks() -> void:
	var warning := state == State.WARN or state == State.RAISE
	for i in _marks.size():
		var mark := _marks[i]
		mark.visible = warning and i < _lane.size()
		if mark.visible:
			mark.position = _board(Vector2(_lane[i]), LANE_HEIGHT)
	if warning:
		var total: float = phase()["warn"] if state == State.WARN else STOMP_WARN
		var t := clampf(1.0 - _state_left / total, 0.0, 1.0)
		_mark_mat.albedo_color.a = lerpf(0.35, 0.8, t)
	var biting := state == State.WARN
	if biting:
		var middle := Vector2.ZERO
		for c in _lane:
			middle += Vector2(c)
		middle /= _lane.size()
		_grass.position = _board(middle, 0.05)
		var length := float(_lane_step[-1]) * 0.5
		_grass.emission_box_extents = Vector3(
			maxf(absf(_bite_dir.x) * length, 0.8), 0.02, maxf(absf(_bite_dir.y) * length, 0.8))
	_grass.emitting = biting


## Fruta cayendo o en el suelo, con su sombra; comiendo, entre las mandíbulas.
func _animate_fruit() -> void:
	_fruit_node.visible = _fruit != NO_FRUIT
	_fruit_shadow.visible = _fruit != NO_FRUIT and _fruit_fall > 0.0
	if _fruit == NO_FRUIT:
		return
	var k := clampf(_fruit_fall / FRUIT_FALL, 0.0, 1.0)
	_fruit_node.position = _board(Vector2(_fruit), FRUIT_HEIGHT * k * k)
	_fruit_node.rotation.y = _time * 2.0 if k > 0.0 else 0.0
	var size := 1.0
	if state == State.EAT:
		_fruit_node.position = _board(_center() + Vector2(heading) * 1.05, 0.0)
		size = clampf(_state_left / phase()["eat"], 0.2, 1.0)
	_fruit_node.scale = Vector3.ONE * size
	if _fruit_shadow.visible:
		_fruit_shadow.position = _board(Vector2(_fruit), 0.03)
		_fruit_shadow.scale = Vector3.ONE * lerpf(1.0, 0.4, k)
		_fruit_shadow_mat.albedo_color.a = lerpf(0.55, 0.15, k)


## Los árboles se sacuden con un pisotón.
func _animate_trees() -> void:
	for tree in _trees:
		var shake: float = tree["shake"]
		tree["tree"].rotation.x = 0.03 * sin(_time * 40.0) * shake / 0.6


func _board(at: Vector2, y: float) -> Vector3:
	return Vector3(at.x * Level.CELL_SIZE, y, at.y * Level.CELL_SIZE)


func _add_debris(debris: EnemyDebris, _center_at: Vector3) -> void:
	_burst(debris, BoxMesh.new(), _shell, Vector3.UP * 0.5, DEBRIS_DROPS,
		0.07, 0.22, 1.2, 0.6, 1.5, 4.5, true)


func _destroy_sound() -> String:
	return "splat"
