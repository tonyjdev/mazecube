class_name JailerBoss
extends Boss
## El Carcelero, jefe de las mazmorras (ver docs/jefe_carcelero.md): un caballero de hierro con una bola
## encadenada, en una sala a oscuras con hacheros en las paredes.
##
## - Sigue al cubo de lejos y le lanza la bola a donde estará si no gira; la casilla se marca en rojo. Solo
##   lanza si da tiempo a apartarse (ver Enemy._can_dodge). Según los golpes recibidos (PHASES) lanza hasta
##   tres veces seguidas.
## - A oscuras no se le puede dañar. Si acaba la tanda a LIGHT_STEPS pasos o menos de un hachero encendido,
##   la luz lo deslumbra: `stun` segundos quieto, sólido e inofensivo, y el cubo le quita una vida al chocar
##   con él de frente (o con un dash o un pisotón).
## - Un hachero encendido lo atrae: va hasta él y lo apaga. Si por el camino ha descansado (`rest`) y tiene
##   el cubo a tiro, lanza la bola: es el momento de deslumbrarlo. Si se recupera sin que le den, lo primero es apagar el hachero.
## - Donde cae la bola se rompe el suelo, que vuelve a los FloorHole.OPEN_TIME segundos. A oscuras
##   los hoyos no se ven. Nunca deja al cubo encerrado (ver _leaves_room).
## - Espada: si el cubo va a pasar por una casilla pegada a la suya, la marca en rojo y da un tajo. Como la
##   bola, solo si da tiempo a apartarse. No rompe el suelo ni lo deja deslumbrado.
## - Desde la segunda fase, una de cada `slam` tandas es un mazazo: avisa más tiempo y hunde 3×3 casillas.
## - Con cada golpe se le cae una llave del cinturón, apaga todos los hacheros y se retira, inofensivo.
## - Despierto, un dash contra él rebota y un pisotón le corta el lanzamiento.
## - Al morir el cubo vuelve, inofensivo, a su casilla y se duerme, con las vidas que le quedaran.

const LIVES := 6
const HIT_DISTANCE := 0.8
const BALL_DISTANCE := 0.7
const WAKE_TIME := 2.0
const LIGHT_STEPS := 3
## Al andar no se acerca al cubo más que esto, y cuando lo sigue busca estar a estas distancias.
const CLEARANCE := 2.0
const FOLLOW := Vector2(3.0, 5.0)
const THROW_RANGE := Vector2(1.5, 7.5)
const FLIGHT_TIME := 0.45
## Lo que la bola sigue haciendo daño donde cae, y lo que tarda en volver.
const HOT_TIME := 0.12
const PULL_TIME := 0.45
## Entre lanzamientos seguidos: pausa, y lo que busca un blanco antes de dejarlo.
const CHAIN_GAP := 0.3
const CHAIN_PATIENCE := 1.6
const DAZE_TIME := 0.5
## Hasta dónde se oyen sus pasos y cuántos dB pierden por casilla.
const STEP_RADIUS := 9.0
const STEP_FALLOFF := 1.5
## Mazazo: aviso, distancia mínima (para no hundir su propia casilla) y tamaño de la bola.
const SLAM_WARN := 1.9
const SLAM_DISTANCE := 3.0
const SLAM_BALL := 1.8
## Espada: avisos que prueba (de menos a más, hasta dar con el paso del cubo), lo que se queda quieto después y lo que tarda en poder dar otro tajo.
const SWORD_WARN: Array[float] = [0.7, 0.9, 1.1]
const SWORD_RECOVER := 0.35
const SWORD_REST := 1.4
const SLASH_TIME := 0.22
## Lo que tarda el suelo en hundirse tras el golpe, y lo que espera a que el cubo salga de la casilla.
const BREAK_TIME := 0.05
const BREAK_PATIENCE := 0.6
## Un trozo de suelo suelto más pequeño que esto es una trampa sin salida.
const MIN_ROOM := 14
const STUN_END_TIME := 0.8
const RETREAT_TIME := 1.6
const RETREAT_STEP_TIME := 0.18
const RETURN_STEP_TIME := 0.35
## Fases, cada una desde `damage` golpes: segundos de aviso, lanzamientos por tanda, descanso entre tandas,
## segundos deslumbrado, lo que tarda en apagar un hachero y en dar un paso, y cada cuántas tandas da un
## mazazo (0, nunca).
const PHASES: Array[Dictionary] = [
	{"damage": 0, "warn": 1.15, "throws": 1, "rest": 3.0, "stun": 5.0, "snuff": 1.6, "step": 0.62, "slam": 0},
	{"damage": 2, "warn": 1.0, "throws": 2, "rest": 2.6, "stun": 4.5, "snuff": 1.2, "step": 0.55, "slam": 3},
	{"damage": 4, "warn": 0.95, "throws": 3, "rest": 2.2, "stun": 4.2, "snuff": 0.9, "step": 0.5, "slam": 2},
]
const WAVE_SIZES: Array[int] = [0, 0, 1, 1, 2, 2]

const STEEL: Array[Color] = [Color(0.17, 0.18, 0.23), Color(0.31, 0.33, 0.40), Color(0.47, 0.50, 0.58)]
const BLADE := Color(0.80, 0.84, 0.92)
const CLOTH := Color(0.45, 0.06, 0.10)
const LEATHER := Color(0.28, 0.17, 0.10)
const GOLD := Color(1.0, 0.76, 0.22)
const EYE_COLOR := Color(1.0, 0.25, 0.10)
## Ojos y penacho en la luz: si lanza, quedará deslumbrado.
const EYE_LIT := Color(1.0, 0.95, 0.62)
const MARK_COLOR := Color(1.0, 0.10, 0.05)
const LINKS := 7
const REST_BALL := Vector3(0.55, 0.20, 0.14)
const TURN_SPEED := 10.0
const SIZE := 1.25
## Deslumbrado, unos destellos dan vueltas sobre su cabeza.
const STARS := 4
## Giro de la hoja respecto al brazo cuando la lleva en alto, en reposo.
const BLADE_REST := 2.75

enum State { SLEEP, STALK, THROW, GAP, DAZE, STUN, SNUFF, RETREAT, RETURN, SWORD, RECOVER }

static var _body_mesh: ArrayMesh
static var _helmet_mesh: ArrayMesh
static var _arm_mesh: ArrayMesh
static var _ball_mesh: ArrayMesh
static var _blade_mesh: ArrayMesh
static var _key_mesh: ArrayMesh

var state := State.SLEEP

var _state_left := WAKE_TIME
var _state_total := 1.0
var _rest_left := 0.0
var _throws_left := 0
## Lo acaban de deslumbrar sin darle: no vuelve a lanzar hasta apagar ese hachero o salir de su luz.
var _wary := false
var _target := Vector2i.ZERO
var _hot_left := 0.0
var _sword_rest := 0.0
var _slash_left := 0.0
## Casillas que golpea el lanzamiento en curso, y si es un mazazo.
var _blast: Array[Vector2i] = []
var _slam := false
var _tandas := 0
## Ya ha soltado la bola (para el sonido), y la casilla en la que sonó su último paso.
var _released := false
var _step_from := Vector2i.MAX
## Casillas golpeadas que aún no se han podido romper -> segundos que quedan para intentarlo.
var _breaking := {}
## Vuelta de la bola: lo que falta y desde dónde (en coordenadas del tablero).
var _pull_left := 0.0
var _pull_from := Vector3.ZERO
## Casillas que alumbran los hacheros encendidos, y con qué Level.torch_version se calcularon.
var _lit_cells := {}
var _lit_version := -1
var _time := 0.0
var _squash := 0.0
var _body: Node3D
var _arm: Node3D
var _helmet: Node3D
var _sword_arm: Node3D
var _blade: MeshInstance3D
var _ball: MeshInstance3D
var _links: Array[MeshInstance3D] = []
var _keys: Array[MeshInstance3D] = []
var _eyes: MeshInstance3D
var _stars: MeshInstance3D
var _eye_mat: StandardMaterial3D
## Marcas de la casilla a la que va la bola y de las 3×3 del mazazo.
var _mark: Node3D
var _big_mark: Node3D


func _init() -> void:
	super()
	float_height = 0.0


func setup(target_level: Level, start: Vector2i) -> void:
	super(target_level, start)
	step_time = phase()["step"]
	_mark = _build_mark(1.0)
	_big_mark = _build_mark(3.0)


func max_lives() -> int:
	return LIVES


func phases() -> Array[Dictionary]:
	return PHASES


func wave_sizes() -> Array[int]:
	return WAVE_SIZES


func is_fighting() -> bool:
	return [State.STALK, State.THROW, State.GAP, State.DAZE, State.SNUFF, State.SWORD, State.RECOVER].has(state) and _sees_cube()


func touches_cube(cube_pos: Vector2) -> bool:
	if _hot_left > 0.0:
		for c in _blast:
			if Vector2(c).distance_to(cube_pos) < BALL_DISTANCE:
				return true
	return can_hurt() and board_position().distance_to(cube_pos) < HIT_DISTANCE


func pending_strikes() -> Array[Vector3]:
	return _strikes(_blast, _state_left) if state == State.THROW or state == State.SWORD else [] as Array[Vector3]


static func _strikes(cells: Array[Vector2i], time: float) -> Array[Vector3]:
	var strikes: Array[Vector3] = []
	for c in cells:
		strikes.append(Vector3(c.x, c.y, time))
	return strikes


func is_stunned() -> bool:
	return state == State.STUN


func take_hit() -> void:
	if state != State.STUN:
		return
	_squash = 1.0
	_drop_key()
	if _lose_life():
		Sfx.play("jailer_hurt", 0.05)
		for torch: Vector2i in level.lit_torches():
			level.snuff_torch(torch)
		_enter(State.RETREAT, RETREAT_TIME)


func take_stomp() -> void:
	if state == State.STUN:
		take_hit()
	elif state == State.THROW or state == State.GAP or state == State.SNUFF or state == State.SWORD:
		_squash = 1.0
		Sfx.play("jailer_hurt", 0.05, -5.0, 1.15)
		_finish_throws(false)


func repels_dash() -> bool:
	return can_hurt()


func on_cube_died() -> void:
	waves.scare()
	if state != State.SLEEP:
		_enter(State.RETURN, 0.0)


func _on_defeated() -> void:
	_mark.queue_free()
	_big_mark.queue_free()


## La casilla está cerca de un hachero encendido.
func in_light(target: Vector2i) -> bool:
	if _lit_version != level.torch_version:
		_lit_version = level.torch_version
		_lit_cells.clear()
		var open := func(c: Vector2i) -> bool:
			return area.has_point(c) and not level.blocks_light(c)
		for torch: Vector2i in level.lit_torches():
			for front in level.torch_fronts(torch):
				_lit_cells.merge(_distances(front, open, LIGHT_STEPS))
	return _lit_cells.has(target)


func _process(delta: float) -> void:
	if level == null:
		return
	if level.are_enemies_frozen():
		_animate(delta)
		return
	_hot_left -= delta
	_break_floor(delta)
	_pull_left = maxf(_pull_left - delta, 0.0)
	_rest_left -= delta
	_sword_rest -= delta
	_slash_left = maxf(_slash_left - delta, 0.0)
	_state_left -= delta
	match state:
		State.STALK, State.RETURN, State.RETREAT:
			if state == State.RETREAT and _state_left <= 0.0 and not _moving and not _near_cube():
				_rest_left = phase()["rest"]
				_enter(State.STALK, 0.0)
			# Se mueve de casilla en casilla como los demás (ver _choose_next).
			super(delta)
			return
		State.SLEEP:
			if not _sees_cube():
				_state_left = WAKE_TIME
			elif _state_left <= 0.0:
				Sfx.play("jailer_wake")
				_rest_left = 1.0
				_enter(State.STALK, 0.0)
		State.THROW:
			if not _released and _state_left <= FLIGHT_TIME:
				_released = true
				Sfx.play("jailer_throw", 0.05)
			if _state_left <= 0.0:
				_land()
		State.SWORD:
			if _state_left <= 0.0:
				_slash()
		State.RECOVER:
			if _state_left <= 0.0:
				_enter(State.STALK, 0.0)
		State.GAP:
			if not _sees_cube() or _state_left <= 0.0:
				_finish_throws(true)
			elif _state_total - _state_left >= CHAIN_GAP:
				_try_throw()
		State.SNUFF:
			if _state_left <= 0.0:
				for torch: Vector2i in level.lit_torches():
					if level.torch_fronts(torch).has(cell):
						level.snuff_torch(torch)
				_enter(State.STALK, 0.0)
		State.DAZE, State.STUN:
			if _state_left <= 0.0:
				_wary = state == State.STUN
				_rest_left = phase()["rest"]
				_enter(State.STALK, 0.0)
	_animate(delta)


func _enter(next: State, duration: float) -> void:
	state = next
	_state_left = duration
	_state_total = maxf(duration, 0.001)
	_wait = 0.0
	lethal = next != State.STUN and next != State.RETREAT and next != State.RETURN
	if solid != (next == State.STUN):
		solid = next == State.STUN
		level.solid_cells_changed()
	step_time = RETREAT_STEP_TIME if next == State.RETREAT else RETURN_STEP_TIME if next == State.RETURN \
		else phase()["step"]
	_mark.visible = next == State.SWORD or (next == State.THROW and not _slam)
	_big_mark.visible = next == State.THROW and _slam


func _near_cube() -> bool:
	return cube != null and cube.is_alive() and Vector2(cube.cell - cell).length() < CLEARANCE + 1.0


func _passable(target: Vector2i) -> bool:
	return in_territory(target) and super(target)


func _choose_next() -> Vector2i:
	if state == State.RETURN:
		if cell == _home:
			_enter(State.SLEEP, WAKE_TIME)
			return cell
		return _first_step_towards(_home, _can_enter)
	if state == State.RETREAT:
		return _retreat_step()
	if not _sees_cube():
		return _first_step_towards(_home, _can_enter)
	if _try_sword():
		return cell
	_wary = _wary and in_light(cell)
	if not _wary and _rest_left <= 0.0:
		var every: int = phase()["slam"]
		_slam = every > 0 and _tandas % every == every - 1 and level.holes_of(self) == 0
		_throws_left = 1 if _slam else phase()["throws"]
		if _try_throw():
			_tandas += 1
			return cell
	var can_step := func(c: Vector2i) -> bool:
		return _can_enter(c) and Vector2(c - cube.cell).length() >= CLEARANCE
	var dist := _distances(cell, can_step)
	var goal := cell
	var best := INF
	var torches := level.lit_torches()
	if torches.is_empty():
		for c: Vector2i in dist:
			var away := Vector2(c - cube.cell).length()
			if away >= FOLLOW.x and away <= FOLLOW.y and dist[c] < best:
				best = dist[c]
				goal = c
	for torch in torches:
		for front in level.torch_fronts(torch):
			if front == cell:
				Sfx.play("jailer_snuff", 0.05)
				_enter(State.SNUFF, phase()["snuff"])
				return cell
			if dist.has(front) and dist[front] < best:
				best = dist[front]
				goal = front
	if goal == cell:
		return cell
	return _path(cell, goal, can_step)[0]


## Siguiente casilla para retirarse: hacia la más alejada del cubo.
func _retreat_step() -> Vector2i:
	var goal := cell
	var best := Vector2(cell - cube.cell).length()
	for c: Vector2i in _distances(cell, _can_enter):
		var away := Vector2(c - cube.cell).length()
		if away > best + 0.5:
			best = away
			goal = c
	return _first_step_towards(goal, _can_enter)


## Desenvaina si el cubo va a pasar por una casilla pegada a la suya y puede esquivarlo.
func _try_sword() -> bool:
	if _sword_rest > 0.0:
		return false
	var aim := {}
	for warn in SWORD_WARN:
		var spot := _landing_spot(warn)
		if not spot.is_empty() and DIRS.has(spot["cell"] - cell) and in_territory(spot["cell"]) \
				and _can_dodge(spot["cell"], spot["time"]):
			aim = spot
			break
	if aim.is_empty():
		return false
	_target = aim["cell"]
	_blast = [_target]
	_slam = false
	_mark.position = Vector3(_target.x, 0.025, _target.y) * Level.CELL_SIZE
	Sfx.play("jailer_draw", 0.05)
	_enter(State.SWORD, aim["time"])
	return true


func _slash() -> void:
	_hot_left = HOT_TIME
	_slash_left = SLASH_TIME
	_sword_rest = SWORD_REST
	Sfx.play("jailer_sword", 0.05)
	waves.crush(Vector2(_target), HIT_DISTANCE)
	_enter(State.RECOVER, SWORD_RECOVER)


## Lanza la bola a donde va a estar el cubo, si lo tiene a tiro y puede esquivarla.
func _try_throw() -> bool:
	var aim := _landing_spot(SLAM_WARN if _slam else phase()["warn"])
	if aim.is_empty():
		return false
	var away := Vector2(aim["cell"] - cell).length()
	if away < (SLAM_DISTANCE if _slam else THROW_RANGE.x) or away > THROW_RANGE.y:
		return false
	var blast: Array[Vector2i] = []
	for dz in (range(-1, 2) if _slam else [0]):
		for dx in (range(-1, 2) if _slam else [0]):
			var c: Vector2i = aim["cell"] + Vector2i(dx, dz)
			if in_territory(c) and level.is_terrain_walkable(c):
				blast.append(c)
	if not _can_dodge_all(_strikes(blast, aim["time"])) or not _leaves_room(blast):
		return false
	_target = aim["cell"]
	_blast = blast
	for mark: Node3D in [_mark, _big_mark]:
		mark.position = Vector3(_target.x, 0.025, _target.y) * Level.CELL_SIZE
	_throws_left -= 1
	Sfx.play("jailer_slam_warn" if _slam else "jailer_whirl", 0.04)
	_released = false
	_enter(State.THROW, aim["time"])
	return true


## Sin las casillas de `blast` ni las ya rotas no queda ningún rincón aislado: el cubo no puede pararse, y
## en uno pequeño no tendría salida.
func _leaves_room(blast: Array[Vector2i]) -> bool:
	var open := func(c: Vector2i) -> bool:
		return level.is_terrain_walkable(c) and not level.has_hole(c) and not blast.has(c)
	var seen := {}
	for x in range(area.position.x, area.end.x):
		for y in range(area.position.y, area.end.y):
			var c := Vector2i(x, y)
			if seen.has(c) or not open.call(c):
				continue
			var room := _distances(c, open)
			if room.size() < MIN_ROOM:
				return false
			seen.merge(room)
	return true


## Rompe las casillas golpeadas; si el cubo aún está saliendo de una, espera un poco.
func _break_floor(delta: float) -> void:
	for c: Vector2i in _breaking.keys():
		_breaking[c] -= delta
		if _breaking[c] <= 0.0 or level.crack_floor(c, self, BREAK_TIME, true):
			_breaking.erase(c)


func _land() -> void:
	_hot_left = HOT_TIME
	for c in _blast:
		if not waves.is_front(c):
			_breaking[c] = BREAK_PATIENCE
	_pull_left = PULL_TIME
	_pull_from = Vector3(_target.x, 0.2, _target.y) * Level.CELL_SIZE
	Sfx.play("jailer_slam" if _slam else "jailer_hit", 0.05, -1.5 if _slam else -2.5)
	level.boss_crashed.emit(_target)
	waves.crush(Vector2(_target), 1.9 if _slam else HIT_DISTANCE)
	if _throws_left > 0:
		_enter(State.GAP, CHAIN_PATIENCE)
	else:
		_finish_throws(true)


## Fin de la tanda: deslumbrado si le da la luz de un hachero.
func _finish_throws(can_stun: bool) -> void:
	if can_stun and in_light(cell):
		# Si el cubo ya estaba volcando hacia esta casilla, lo arrolla.
		if cube and cube.is_alive() and cube.occupies(cell):
			cube.die(kind())
			return
		Sfx.play("jailer_dazed", 0.05)
		_enter(State.STUN, phase()["stun"])
	else:
		_enter(State.DAZE, DAZE_TIME)


# --- Aspecto -----------------------------------------------------------------

## Mira a -Z local.
func _build_visual() -> Node3D:
	var root := Node3D.new()
	if _body_mesh == null:
		_make_meshes()
	_body = Node3D.new()
	root.add_child(_body)
	_part(_body, _body_mesh, Vector3.ZERO)
	_helmet = Node3D.new()
	_helmet.position.y = 0.86
	_body.add_child(_helmet)
	_part(_helmet, _helmet_mesh, Vector3.ZERO)
	_eye_mat = _bright_material(EYE_COLOR)
	_eyes = MeshInstance3D.new()
	_eyes.mesh = BlockMesh.merge([[0, BlockMesh.box(), Vector3(-0.10, 0.22, -0.245), Vector3(0.11, 0.06, 0.03)],
		[0, BlockMesh.box(), Vector3(0.10, 0.22, -0.245), Vector3(0.11, 0.06, 0.03)],
		[0, BlockMesh.box(), Vector3(0, 0.50, 0.04), Vector3(0.12, 0.16, 0.50)]], [_eye_mat])
	_eyes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_helmet.add_child(_eyes)
	_arm = Node3D.new()
	_arm.position = Vector3(0.40, 0.74, 0)
	_body.add_child(_arm)
	_part(_arm, _arm_mesh, Vector3.ZERO)
	_sword_arm = Node3D.new()
	_sword_arm.position = Vector3(-0.42, 0.74, 0)
	_body.add_child(_sword_arm)
	_part(_sword_arm, _arm_mesh, Vector3(-0.02, 0, 0))
	_blade = _part(_sword_arm, _blade_mesh, Vector3(0, -0.42, -0.04))
	_blade.rotation.x = BLADE_REST
	for i in LIVES:
		var turn := TAU * (i + 0.5) / LIVES
		var key := _part(_body, _key_mesh, Vector3(sin(turn) * 0.37, 0.31, cos(turn) * 0.30))
		key.rotation.y = turn
		_keys.append(key)
	_ball = _part(root, _ball_mesh, REST_BALL)
	var link := BlockMesh.merge([[0, BlockMesh.box(), Vector3.ZERO, Vector3(0.07, 0.07, 0.11)]], [_make_material(STEEL[2])])
	for i in LINKS:
		_links.append(_part(root, link, Vector3.ZERO))
	var sparks := []
	for i in STARS:
		var angle := TAU * i / STARS
		sparks.append([0, BlockMesh.box(), Vector3(cos(angle), 0, sin(angle)) * 0.48, Vector3.ONE * 0.13, Vector3(PI * 0.25, angle, PI * 0.25)])
	_stars = _part(root, BlockMesh.merge(sparks, [_bright_material(EYE_LIT)]), Vector3.UP * 1.85)
	_stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


func _part(parent: Node3D, mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	parent.add_child(part)
	return part


## Se ve aunque esté a oscuras (ver Darkness).
static func _bright_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.render_priority = Darkness.PRIORITY + 1
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return mat


static func _make_meshes() -> void:
	var box := BlockMesh.box()
	var mats: Array[Material] = []
	for color: Color in STEEL + [CLOTH, LEATHER]:
		mats.append(_make_material(color))
	var body := [
		[1, box, Vector3(0, 0.56, 0), Vector3(0.56, 0.48, 0.38)],
		[2, box, Vector3(0, 0.68, -0.19), Vector3(0.40, 0.20, 0.04)],
		[3, box, Vector3(0, 0.36, -0.20), Vector3(0.24, 0.44, 0.03)],
		[3, box, Vector3(0, 0.50, 0.21), Vector3(0.50, 0.62, 0.04)],
		[4, box, Vector3(0, 0.35, 0), Vector3(0.62, 0.09, 0.44)],
	]
	for side: float in [-1.0, 1.0]:
		body.append([0, box, Vector3(side * 0.15, 0.16, 0), Vector3(0.22, 0.32, 0.26)])
		body.append([1, box, Vector3(side * 0.15, 0.06, -0.05), Vector3(0.25, 0.12, 0.36)])
		body.append([2, box, Vector3(side * 0.40, 0.82, 0), Vector3(0.28, 0.18, 0.36)])
		body.append([0, box, Vector3(side * 0.42, 0.95, 0), Vector3(0.09, 0.12, 0.09)])
	_body_mesh = BlockMesh.merge(body, mats)
	_helmet_mesh = BlockMesh.merge([
		[1, box, Vector3(0, 0.20, 0), Vector3(0.46, 0.42, 0.46)],
		[2, box, Vector3(0, 0.38, 0), Vector3(0.50, 0.08, 0.50)],
		[0, box, Vector3(0, 0.22, -0.23), Vector3(0.38, 0.11, 0.02)],
		[2, box, Vector3(0, 0.10, -0.24), Vector3(0.06, 0.20, 0.05)],
	], mats)
	_arm_mesh = BlockMesh.merge([
		[0, box, Vector3(0.02, -0.18, 0), Vector3(0.16, 0.40, 0.20)],
		[2, box, Vector3(0.02, -0.40, 0), Vector3(0.19, 0.13, 0.23)],
	], mats)
	# Cuelga de la mano: la punta, hacia abajo.
	_blade_mesh = BlockMesh.merge([
		[4, box, Vector3(0, 0.04, 0), Vector3(0.08, 0.20, 0.08)],
		[0, box, Vector3(0, -0.08, 0), Vector3(0.09, 0.07, 0.32)],
		[5, box, Vector3(0, -0.40, 0), Vector3(0.07, 0.60, 0.16)],
		[5, box, Vector3(0, -0.70, 0), Vector3(0.07, 0.11, 0.11), Vector3(PI * 0.25, 0, 0)],
	], mats + ([_make_material(BLADE)] as Array[Material]))
	var ball := [[0, box, Vector3.ZERO, Vector3.ONE * 0.34], [1, box, Vector3.ZERO, Vector3.ONE * 0.30, Vector3(0, PI * 0.25, 0)]]
	for axis: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
		ball.append([2, box, Vector3.ZERO, Vector3.ONE * 0.11 + axis * 0.43])
	_ball_mesh = BlockMesh.merge(ball, mats)
	_key_mesh = BlockMesh.merge([
		[0, box, Vector3(0, 0, 0), Vector3(0.11, 0.09, 0.04)],
		[0, box, Vector3(0, -0.11, 0), Vector3(0.04, 0.16, 0.04)],
		[0, box, Vector3(0.04, -0.16, 0), Vector3(0.07, 0.04, 0.04)],
	], [_make_material(GOLD, 0.5)])


## Marca de las casillas a las que va la bola: un marco y un cuadro que crece hasta que cae.
func _build_mark(side_length: float) -> Node3D:
	var mark := Node3D.new()
	mark.visible = false
	level.add_child(mark)
	var edge_at := side_length * 0.5 - 0.07
	var inner := side_length - 0.22
	var box := BlockMesh.box()
	var frame := []
	for side: float in [-1.0, 1.0]:
		frame.append([0, box, Vector3(side * edge_at, 0, 0), Vector3(0.08, 0.01, inner + 0.16)])
		frame.append([0, box, Vector3(0, 0, side * edge_at), Vector3(inner, 0.01, 0.08)])
	var edge := _bright_material(MARK_COLOR)
	_part(mark, BlockMesh.merge(frame, [edge]), Vector3.ZERO).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fill := _bright_material(Color(MARK_COLOR, 0.55))
	# El segundo hijo es el que crece (ver _animate_ball).
	_part(mark, BlockMesh.merge([[0, box, Vector3.ZERO, Vector3(inner, 0.008, inner)]], [fill]), Vector3.ZERO) \
		.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mark


## La llave que pierde salta y desaparece.
func _drop_key() -> void:
	var key := _keys[clampi(lives - 1, 0, LIVES - 1)]
	key.visible = false
	var loose := MeshInstance3D.new()
	loose.mesh = _key_mesh
	level.add_child(loose)
	loose.global_position = key.global_position
	loose.scale = Vector3.ONE * 2.2
	var tween := loose.create_tween().set_parallel()
	tween.tween_property(loose, "position:y", 1.9, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(loose, "rotation:y", TAU, 0.9)
	tween.tween_property(loose, "scale", Vector3.ONE * 0.01, 0.3).set_delay(0.6)
	tween.chain().tween_callback(loose.queue_free)


func _add_debris(debris: EnemyDebris, center: Vector3) -> void:
	for i in 3:
		_burst(debris, BlockMesh.box(), _make_material(STEEL[i]), center + Vector3.UP * 0.5, 14, 0.08, 0.24, 1.0, 0.35, 1.5, 4.5, true)
	_burst(debris, BlockMesh.box(), _make_material(GOLD, 0.5), center + Vector3.UP * 0.5, 10, 0.05, 0.1, 1.0, 0.3, 2.0, 5.0, true)


func _destroy_sound() -> String:
	return "jailer_break"


func _animate(delta: float) -> void:
	_time += delta
	if _moving and _step_from != _from:
		_step_from = _from
		var volume := level.sound_volume(cell, STEP_RADIUS, STEP_FALLOFF)
		if not is_nan(volume):
			Sfx.play("jailer_step", 0.08, volume - 5.0)
	var asleep := state == State.SLEEP
	var stunned := state == State.STUN
	var lit := not asleep and in_light(cell)
	_squash = maxf(_squash - delta * 2.5, 0.0)
	# Dormido, encogido y con la cabeza caída; deslumbrado, se echa hacia atrás.
	var low := 0.80 + 0.02 * sin(_time * 1.8) if asleep else 1.0
	var tall := lerpf(_body.scale.y / SIZE, low, minf(1.0, delta * 5.0)) if _squash <= 0.0 else 1.0 - 0.25 * _squash
	_body.scale = Vector3(1.0 + (1.0 - tall) * 0.4, tall, 1.0 + (1.0 - tall) * 0.4) * SIZE
	_stars.visible = stunned
	_stars.rotation.y += delta * 3.5
	_body.position.y = absf(sin(_t * PI)) * 0.07 if _moving else 0.0
	var lean := -0.28 if stunned else (0.12 if state == State.SNUFF else 0.0)
	_body.rotation.x = lerpf(_body.rotation.x, lean, minf(1.0, delta * 7.0))
	_body.rotation.z = 0.10 * sin(_time * 3.2) if stunned else 0.0
	if stunned and _state_left < STUN_END_TIME:
		_body.rotation.z = 0.05 * sin(_time * 28.0)
	_helmet.rotation.x = lerpf(_helmet.rotation.x, 0.45 if asleep else 0.0, minf(1.0, delta * 6.0))
	_eyes.visible = not asleep
	_eye_mat.albedo_color = _eye_mat.albedo_color.lerp(EYE_LIT if lit else EYE_COLOR, minf(1.0, delta * 6.0))
	_animate_ball(delta)
	_animate_sword(delta)
	var look := Vector3(heading.x, 0, heading.y)
	if state == State.THROW or state == State.SWORD or state == State.RECOVER:
		look = _mark.position - position
	elif state == State.SNUFF or stunned:
		for torch: Vector2i in level.lit_torches():
			if state == State.SNUFF and level.torch_fronts(torch).has(cell):
				look = Vector3(torch.x - cell.x, 0, torch.y - cell.y)
	elif not _moving and _sees_cube() and not asleep and cube != null:
		look = level.to_local(cube.get_trail_anchor()) - position
	look.y = 0.0
	if look.length() > 0.01:
		_body.rotation.y = lerp_angle(_body.rotation.y, atan2(-look.x, -look.z), minf(1.0, delta * TURN_SPEED))


## La lleva en alto junto al hombro; en el aviso la echa atrás por encima de la cabeza y la descarga delante.
func _animate_sword(delta: float) -> void:
	var arm := 0.0
	var blade := BLADE_REST
	var speed := 10.0
	if state == State.SWORD:
		arm = 3.3
		blade = 0.0
		_mark.get_child(1).scale = Vector3.ONE * clampf(1.0 - _state_left / _state_total, 0.05, 1.0)
	elif state == State.RECOVER:
		arm = 1.05
		blade = 0.0
		speed = 32.0 if _slash_left > 0.0 else 10.0
	var k := minf(1.0, delta * speed)
	_sword_arm.rotation.x = lerpf(_sword_arm.rotation.x, arm, k)
	_blade.rotation.x = lerpf(_blade.rotation.x, blade, k)


## La bola descansa a su lado, gira sobre su cabeza en el aviso, vuela a su casilla y vuelve arrastrada.
func _animate_ball(delta: float) -> void:
	var facing := Basis(Vector3.UP, _body.rotation.y)
	var at := facing * REST_BALL
	var raise := 0.0
	if state == State.THROW:
		var elapsed := _state_total - _state_left
		var angle := _body.rotation.y + elapsed * 9.0
		var whirl := Vector3(sin(angle) * 0.62, 1.62, cos(angle) * 0.62) + Vector3.UP * 0.35
		raise = 1.0
		if _state_left > FLIGHT_TIME:
			at = at.lerp(whirl, smoothstep(0.0, 0.3, elapsed))
		else:
			var k := 1.0 - _state_left / FLIGHT_TIME
			var end := _mark.position - position + Vector3.UP * 0.2
			at = whirl.lerp(end, k) + Vector3.UP * sin(k * PI) * 0.5
		(_big_mark if _slam else _mark).get_child(1).scale = Vector3.ONE * clampf(elapsed / _state_total, 0.05, 1.0)
	elif _pull_left > 0.0:
		var k := 1.0 - _pull_left / PULL_TIME
		at = (_pull_from - position).lerp(at, smoothstep(0.25, 1.0, k))
		raise = 0.6 * (1.0 - k)
	elif state == State.SNUFF:
		# Levanta la bola y la descarga contra el hachero.
		var k := 1.0 - _state_left / _state_total
		raise = smoothstep(0.0, 0.6, k)
		at = at.lerp(facing * Vector3(0.1, 1.5, -0.1), raise)
		at = at.lerp(facing * Vector3(0.0, 1.0, -0.85), smoothstep(0.8, 1.0, k))
	_ball.position = at
	var size := SLAM_BALL if _slam and (state == State.THROW or _pull_left > 0.0) else 1.0
	_ball.scale = Vector3.ONE * lerpf(_ball.scale.x, size, minf(1.0, delta * 5.0))
	_ball.rotation.y += delta * (7.0 if state == State.THROW else 0.0)
	# El brazo acompaña; los eslabones van de la mano a la bola.
	_arm.rotation.x = lerpf(_arm.rotation.x, 2.7 * raise, minf(1.0, delta * 14.0))
	var hand := _body.transform * (_arm.transform * Vector3(0.02, -0.42, 0))
	var sag := clampf(0.5 - hand.distance_to(at) * 0.2, 0.0, 0.25)
	for i in LINKS:
		var k := (i + 0.5) / LINKS
		var link := _links[i]
		link.position = hand.lerp(at, k) + Vector3.DOWN * sin(k * PI) * sag
		link.position.y = maxf(link.position.y, 0.05)
		link.rotation = Vector3(0, i * PI * 0.5, 0)
