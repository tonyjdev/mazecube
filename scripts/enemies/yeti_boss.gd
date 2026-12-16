class_name YetiBoss
extends Boss
## El Yeti, jefe de la zona II (ver docs/jefe_yeti.md): corre por una repisa
## por encima de los muros y lanza bolas de nieve a la plaza.
##
## - Duerme en el centro de la repisa hasta WAKE_TIME segundos después de que
##   el cubo entre en su zona (`area`). Nunca baja a ella: tocarlo no mata.
## - Corre hasta ponerse en línea con la casilla a la que va a tirar y lanza
##   `balls` bolas por tanda. Apunta a donde estará el cubo si no gira,
##   contando los rebotes (_aim); desde que sale la sombra, el blanco ya no
##   cambia. Nunca tira junto a las entradas de la zona (Boss.in_territory).
## - Cada bola deja un bloque de hielo (ver IceBlock), salvo si hay vacío a
##   menos de EDGE_CELLS casillas: el cubo, al rebotar, caería sin remedio.
## - La última bola de la tanda solo la tira alineado con el blanco y si deja
##   un bloque con el que se le puede dar; después jadea `pant` segundos sin
##   moverse de ahí. Si en LAST_PATIENCE segundos no lo consigue, la tira igual.
## - Un bloque que choca contra uno de los tres muros sobre los que está le
##   quita una vida, esté haciendo lo que esté haciendo. Entonces se queda
##   tumbado DOWN_TIME segundos, intocable y con pajaritos dando vueltas sobre
##   la cabeza, y desaparecen las bolas y los bloques.
## - Según los golpes recibidos cambia de fase (PHASES). Desde la segunda,
##   cada tanda la lanza desde otra de sus tres repisas y la empieza con un
##   bolón, que ocupa 3×3 casillas y no deja bloque. En la tercera, además,
##   antes de cada tanda pisotea la repisa y agrieta el suelo (_crack_floor).
## - Tras el primer golpe salen perseguidores (ver BossWaves).
## - Al morir el cubo vuelve a su sitio y se duerme, con las vidas que le
##   quedaran.

const WAKE_TIME := 2.0
const RUN_SPEED := 7.0
## Casillas a cada lado de la suya en las que se le puede dar.
const HALF_WIDTH := 1
const DOWN_TIME := 2.0
const EDGE_CELLS := 3
## Pausa mínima entre el impacto de una bola y la siguiente.
const THROW_GAP := 0.35
## Segundos que espera como mucho a estar alineado para tirar.
const PATIENCE := 1.2
const LAST_PATIENCE := 4.0
## Pasos de más que mira por delante del cubo si el primer blanco no vale.
const AIM_STEPS := 4
## Fases, cada una desde `damage` golpes recibidos:
## - balls: bolas por tanda.
## - warn: segundos desde que sale la sombra hasta el impacto.
## - pant: segundos que jadea tras la última.
## - all_ledges: usa todas las repisas; si no, solo la de su sitio.
## - big_ball: la primera bola de la tanda es un bolón.
## - cracks: baldosas que agrieta en cada tanda (y las que puede tener
##   agrietadas o hundidas a la vez).
const PHASES: Array[Dictionary] = [
	{"damage": 0, "balls": 2, "warn": 1.4, "pant": 5.5, "all_ledges": false, "big_ball": false, "cracks": 0},
	{"damage": 2, "balls": 3, "warn": 1.25, "pant": 5.0, "all_ledges": true, "big_ball": true, "cracks": 0},
	{"damage": 4, "balls": 3, "warn": 1.1, "pant": 4.5, "all_ledges": true, "big_ball": true, "cracks": 3},
]
## Bolón: segundos de aviso y casillas a cada lado de la del centro. Con menos
## de 1,8 s no siempre da tiempo a salir.
const BIG_WARN := 1.8
const BIG_REACH := 1
## Perseguidores por oleada según los golpes recibidos (ver BossWaves).
const WAVE_SIZES: Array[int] = [0, 1, 2, 2, 1]
## Pisotón en la repisa: duración del salto y su altura.
const STOMP_TIME := 0.6
const STOMP_HEIGHT := 0.8
## Las grietas salen a esta distancia o más del cubo y entre ellas (en
## cuadrado): tan separadas no pueden encerrarlo.
const CRACK_CUBE_DISTANCE := 2
const CRACK_SPACING := 3

## Pajaritos que dan vueltas sobre su cabeza mientras está tumbado.
const BIRDS := 4
const BIRD_COLOR := Color(1.0, 0.82, 0.18)
const BEAK_COLOR := Color(1.0, 0.45, 0.10)
const BIRD_RADIUS := 0.1
const BIRD_ORBIT := 0.6
const BIRD_HEIGHT := 0.75
const BIRD_SPEED := 4.5
const BIRD_FLAP := 22.0
const HEAD := Vector3(0, 1.42, -0.08)

const FUR_COLOR := Color(0.93, 0.95, 1.0)
const SKIN_COLOR := Color(0.35, 0.60, 0.85)
const TONGUE_COLOR := Color(0.95, 0.42, 0.50)
const FANG_COLOR := Color(0.55, 0.90, 1.0)
const DEBRIS_DROPS := 48
const TURN_SPEED := 12.0
const ARM_SPEED := 14.0
## Giro de los brazos (radianes): colgando, en alto y tras lanzar.
const ARMS_DOWN := 0.15
const ARMS_UP := 2.9
const ARMS_THROWN := 1.0
const PANT_SPEED := 9.0
const RUN_BOB := 0.12
## Altura a la que sostiene la bola antes de lanzarla, sobre la repisa.
const HAND_HEIGHT := 1.9

enum State { SLEEP, RUN, THROW, PANT, DOWN, RETURN, CROSS, STOMP }

var state := State.SLEEP
## Repisas, en el orden en que se unen por las esquinas. De cada una, los dos
## extremos: las casillas de muro sobre las que puede ponerse.
var ledges: Array = []

var _state_left := WAKE_TIME
## Posición en el tablero, sobre la repisa.
var _at := Vector2.ZERO
## Repisa en la que está, la de su sitio y hacia dónde queda la plaza.
var _ledge := 0
var _home_ledge := 0
var _inward := Vector2i.DOWN
## Esquinas que le faltan para cambiar de repisa: { "at": Vector2, "ledge": int }.
var _route: Array[Dictionary] = []
var _balls_left := 0
## Segundos que lleva buscando sitio para la siguiente bola.
var _searching := 0.0
var _ball: Snowball
var _time := 0.0
var _running := false
var _tilt: Node3D
var _arms: Array[Node3D] = []
var _eyes: Array[MeshInstance3D] = []
var _fangs: Array[MeshInstance3D] = []
var _tongue: MeshInstance3D
var _birds: Node3D
var _wings: Array[Node3D] = []
var _fur_mat: StandardMaterial3D


func _init() -> void:
	super()
	lethal = false
	float_height = Level.WALL_HEIGHT


func setup(target_level: Level, start: Vector2i) -> void:
	super(target_level, start)
	_at = Vector2(start)
	for i in ledges.size():
		if _on_ledge(start, ledges[i]):
			_home_ledge = i
	_set_ledge(_home_ledge)
	_visual.rotation.y = atan2(-_inward.x, -_inward.y)


func phases() -> Array[Dictionary]:
	return PHASES


func wave_sizes() -> Array[int]:
	return WAVE_SIZES


func is_fighting() -> bool:
	return state != State.SLEEP and state != State.DOWN and state != State.RETURN and _sees_cube()


func on_cube_died() -> void:
	waves.scare()
	_clear_board()
	if state != State.SLEEP:
		_enter(State.RETURN)


func hit_by_block(wall: Vector2i) -> bool:
	if state == State.SLEEP or state == State.DOWN or state == State.RETURN:
		return false
	var offset := Vector2(wall) - _at
	var along := absf(offset.dot(Vector2(_side())))
	if absf(offset.dot(Vector2(_inward))) > 0.5 or along > HALF_WIDTH + 0.5:
		return false
	if _lose_life():
		_clear_board()
		_enter(State.DOWN)
	return true


func _on_defeated() -> void:
	_clear_board()


## Quita la bola que esté en el aire y los bloques de hielo.
func _clear_board() -> void:
	if is_instance_valid(_ball):
		_ball.queue_free()
	_ball = null
	level.clear_ice_blocks()


func _process(delta: float) -> void:
	if level == null:
		return
	if level.are_enemies_frozen():
		_animate(delta)
		return
	_running = false
	match state:
		State.SLEEP:
			if _sees_cube():
				_state_left -= delta
				if _state_left <= 0.0:
					Sfx.play("alert", 0.0, 0.0, 0.5)
					_start_volley()
		State.RUN:
			if _sees_cube():
				_seek(delta)
		State.THROW:
			_state_left -= delta
			if _state_left <= 0.0:
				_ball = null
				_balls_left -= 1
				_enter(State.PANT if _balls_left <= 0 else State.RUN)
		State.PANT, State.DOWN:
			_state_left -= delta
			if _state_left <= 0.0:
				_start_volley()
		State.CROSS:
			if _follow_route(delta):
				_enter(State.STOMP if phase()["cracks"] > 0 else State.RUN)
		State.STOMP:
			_state_left -= delta
			if _state_left <= 0.0:
				level.boss_crashed.emit(cell)
				_crack_floor()
				_enter(State.RUN)
		State.RETURN:
			if _follow_route(delta) and _run_to(Vector2(_home), delta):
				_enter(State.SLEEP)
	_animate(delta)


func _start_volley() -> void:
	_balls_left = phase()["balls"]
	var goal := _home_ledge
	if phase()["all_ledges"]:
		goal = (_ledge + randi_range(1, ledges.size() - 1)) % ledges.size()
	_plan_route(goal)
	_enter(State.CROSS)


func _on_ledge(wall: Vector2i, ends: Array) -> bool:
	var a: Vector2i = ends[0]
	var b: Vector2i = ends[1]
	return Rect2i(a, b - a + Vector2i.ONE).has_point(wall)


func _set_ledge(index: int) -> void:
	_ledge = index
	var middle: Vector2i = (ledges[index][0] + ledges[index][1]) / 2
	for dir in DIRS:
		if area.has_point(middle + dir):
			_inward = dir


## Esquinas por las que pasa hasta la repisa `goal`.
func _plan_route(goal: int) -> void:
	_route.clear()
	var i := _ledge
	while i != goal:
		var next := i + signi(goal - i)
		var a: Vector2i = ledges[i][0]
		var b: Vector2i = ledges[next][0]
		# La esquina está en la fila de la horizontal y la columna de la otra.
		var horizontal: bool = a.y == ledges[i][1].y
		_route.append({"at": Vector2(b.x, a.y) if horizontal else Vector2(a.x, b.y), "ledge": next})
		i = next


## Va a la repisa de _plan_route(). Devuelve si ya está en ella.
func _follow_route(delta: float) -> bool:
	if not _route.is_empty():
		if _run_to(_route[0]["at"], delta):
			_set_ledge(_route[0]["ledge"])
			_route.pop_front()
		return false
	return _run_to(_at.clamp(Vector2(ledges[_ledge][0]), Vector2(ledges[_ledge][1])), delta)


func _enter(next: State) -> void:
	state = next
	match next:
		State.SLEEP:
			_state_left = WAKE_TIME
		State.RUN:
			_searching = 0.0
		State.PANT:
			_state_left = phase()["pant"]
		State.DOWN:
			_state_left = DOWN_TIME
		State.STOMP:
			_state_left = STOMP_TIME
		State.RETURN:
			_plan_route(_home_ledge)


## Se pone en línea con el blanco y, cuando lo está, lanza.
func _seek(delta: float) -> void:
	_searching += delta
	var now := phase()
	var big: bool = now["big_ball"] and _balls_left == now["balls"]
	var aim := _aim(BIG_WARN if big else now["warn"])
	if aim.is_empty():
		return
	var target: Vector2i = aim["cell"]
	_run_to(_spot_for(target), delta)
	var last := _balls_left == 1
	var ready := absf((Vector2(target) - _at).dot(Vector2(_side()))) <= HALF_WIDTH \
		and (not last or _is_useful(target))
	if _searching < THROW_GAP or not (ready or _searching > (LAST_PATIENCE if last else PATIENCE)):
		return
	var from := Vector3(_at.x, Level.WALL_HEIGHT + HAND_HEIGHT, _at.y) * Level.CELL_SIZE
	_ball = Snowball.create(level, from, target, aim["time"], not big and _leaves_block(target),
		BIG_REACH if big else 0)
	level.add_child(_ball)
	Sfx.play("alert", 0.05, -4.0, 0.65)
	_enter(State.THROW)
	_state_left = aim["time"]


## Corre por la repisa hacia `spot`. Devuelve si ha llegado.
func _run_to(spot: Vector2, delta: float) -> bool:
	_running = not _at.is_equal_approx(spot)
	_at = _at.move_toward(spot, RUN_SPEED * delta)
	_place(_at)
	cell = Vector2i(_at.round())
	_from = cell
	_to = cell
	return _at.is_equal_approx(spot)


## Dirección a lo largo de la repisa.
func _side() -> Vector2i:
	return Vector2i(_inward.y, _inward.x).abs()


## Sitio de la repisa más cercano a la línea de la casilla `target`.
func _spot_for(target: Vector2i) -> Vector2:
	var from: Vector2i = ledges[_ledge][0]
	return Vector2(target * _side() + from * _inward.abs()).clamp(Vector2(from), Vector2(ledges[_ledge][1]))


## Dónde estará el cubo dentro de `time` segundos si no gira: { "cell",
## "time" }. Si esa casilla no vale, la siguiente de su recorrido que valga,
## con el tiempo que tardará en llegar. Vacío si no hay ninguna cerca.
func _aim(time: float) -> Dictionary:
	var step := cube.step_time()
	var c := cube.roll_target()
	var dir := cube.heading
	# Momento en el que el cubo decide su siguiente paso desde `c`.
	var t := cube.time_to_next_step()
	var extra := 0
	while extra <= AIM_STEPS:
		# Está en `c` (más de medio cuerpo) hasta medio paso después.
		if t + step * 0.5 > time:
			if _can_target(c):
				return {"cell": c, "time": time if extra == 0 else maxf(t, time)}
			extra += 1
		var ahead := c + dir
		if not level.is_walkable(ahead) and not level.is_void(ahead):
			dir = -dir
			ahead = c + dir
		if level.is_void(ahead):
			# Va a caerse: o gira aquí o no hace falta darle.
			return {"cell": c, "time": maxf(t, time)} if _can_target(c) else {}
		if level.is_walkable(ahead):
			c = ahead
		t += step
	return {}


func _can_target(target: Vector2i) -> bool:
	return in_territory(target) and level.is_terrain_walkable(target) and not level.has_hole(target)


## La bola que caiga en `target` deja un bloque: no hay vacío a EDGE_CELLS
## casillas o menos en ninguna dirección.
func _leaves_block(target: Vector2i) -> bool:
	for dir in DIRS:
		for i in range(1, EDGE_CELLS + 1):
			if level.is_void(target + dir * i):
				return false
			if not level.is_terrain_walkable(target + dir * i):
				break
	return true


## Un bloque en `target` se puede lanzar contra la repisa.
func _is_useful(target: Vector2i) -> bool:
	return _leaves_block(target) and level.is_terrain_walkable(target + _inward)


## Agrieta baldosas al azar de la plaza, separadas del cubo, de los demás
## agujeros y de las madrigueras.
func _crack_floor() -> void:
	var left: int = phase()["cracks"] - level.holes_of(self)
	var spots: Array[Vector2i] = []
	for x in range(area.position.x, area.end.x):
		for y in range(area.position.y, area.end.y):
			spots.append(Vector2i(x, y))
	spots.shuffle()
	for c in spots:
		if left <= 0:
			return
		if not in_territory(c) or waves.is_front(c) or _square_distance(c, cube.roll_target()) < CRACK_CUBE_DISTANCE \
				or level.hole_cells().any(func(h: Vector2i) -> bool: return _square_distance(c, h) < CRACK_SPACING):
			continue
		if level.crack_floor(c, self):
			left -= 1


func _square_distance(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


func _build_visual() -> Node3D:
	var root := Node3D.new()
	# Mira a -Z local. _tilt lo tumba de espaldas.
	_tilt = Node3D.new()
	root.add_child(_tilt)
	_fur_mat = _make_material(FUR_COLOR, 0.12)
	_fur_mat.roughness = 0.95
	var skin := _make_material(SKIN_COLOR)
	var white := _make_material(Color.WHITE, 0.3)
	var black := _make_material(Color(0.05, 0.05, 0.08))
	for side: float in [-1.0, 1.0]:
		_ball_part(_tilt, 0.24, skin, Vector3(side * 0.32, 0.14, -0.12), Vector3(1.0, 0.6, 1.4))
	_ball_part(_tilt, 0.64, _fur_mat, Vector3(0, 0.72, 0), Vector3(1.15, 1.0, 0.9))
	_ball_part(_tilt, 0.46, _fur_mat, Vector3(0, 1.42, -0.08), Vector3(1.1, 1.0, 1.0))
	_ball_part(_tilt, 0.34, skin, Vector3(0, 1.42, -0.30), Vector3(1.1, 0.95, 0.8))
	# Mechones sobre la cabeza.
	for i in 3:
		_ball_part(_tilt, 0.14, _fur_mat, Vector3((i - 1) * 0.16, 1.88 - absf(i - 1) * 0.06, -0.1),
			Vector3(0.8, 1.5, 0.8))
	for side: float in [-1.0, 1.0]:
		var eye := _ball_part(_tilt, 0.11, white, Vector3(side * 0.15, 1.54, -0.53), Vector3.ONE)
		_ball_part(eye, 0.055, black, Vector3(0, 0.01, -0.08), Vector3.ONE)
		_eyes.append(eye)
		var brow := _ball_part(_tilt, 0.12, _fur_mat, Vector3(side * 0.16, 1.68, -0.52), Vector3(1.3, 0.45, 0.6))
		brow.rotation.z = side * 0.4
	_ball_part(_tilt, 0.13, black, Vector3(0, 1.28, -0.53), Vector3(1.4, 0.6, 0.5))
	_tongue = _ball_part(_tilt, 0.1, _make_material(TONGUE_COLOR), Vector3(0, 1.18, -0.60), Vector3(0.9, 1.5, 0.5))
	_tongue.visible = false
	for side: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.68, 1.08, 0)
		arm.rotation.x = ARMS_DOWN
		_tilt.add_child(arm)
		_ball_part(arm, 0.22, _fur_mat, Vector3(side * 0.06, -0.32, 0), Vector3(1.0, 2.0, 1.0))
		_ball_part(arm, 0.2, skin, Vector3(side * 0.08, -0.78, 0), Vector3.ONE)
		_arms.append(arm)
	# Collar de colmillos de hielo: uno por vida.
	var fang_mesh := CylinderMesh.new()
	fang_mesh.top_radius = 0.07
	fang_mesh.bottom_radius = 0.0
	fang_mesh.height = 0.26
	fang_mesh.radial_segments = 8
	fang_mesh.rings = 1
	fang_mesh.material = _make_material(FANG_COLOR, 0.5)
	for i in MAX_LIVES:
		var angle := (i - (MAX_LIVES - 1) * 0.5) * 0.36
		var fang := MeshInstance3D.new()
		fang.mesh = fang_mesh
		fang.position = Vector3(sin(angle) * 0.70, 0.94, -cos(angle) * 0.58)
		_tilt.add_child(fang)
		_fangs.append(fang)
	_build_birds(root)
	return root


## Cuelgan de la raíz, que no se tumba, para que vuelen en horizontal.
func _build_birds(root: Node3D) -> void:
	_birds = Node3D.new()
	_birds.visible = false
	root.add_child(_birds)
	var yellow := _make_material(BIRD_COLOR, 0.5)
	var beak_mesh := CylinderMesh.new()
	beak_mesh.top_radius = 0.0
	beak_mesh.bottom_radius = 0.045
	beak_mesh.height = 0.11
	beak_mesh.radial_segments = 8
	beak_mesh.rings = 1
	beak_mesh.material = _make_material(BEAK_COLOR, 0.4)
	for i in BIRDS:
		var arm := Node3D.new()
		arm.rotation.y = TAU * i / BIRDS
		_birds.add_child(arm)
		# Vuela hacia -Z local, en el sentido del giro.
		var bird := Node3D.new()
		bird.position.x = BIRD_ORBIT
		arm.add_child(bird)
		_ball_part(bird, BIRD_RADIUS, yellow, Vector3.ZERO, Vector3(0.9, 0.9, 1.3))
		_ball_part(bird, BIRD_RADIUS * 0.7, yellow, Vector3(0, 0.08, -0.11), Vector3.ONE)
		var beak := MeshInstance3D.new()
		beak.mesh = beak_mesh
		beak.position = Vector3(0, 0.07, -0.21)
		beak.rotation.x = -PI * 0.5
		bird.add_child(beak)
		for side: float in [-1.0, 1.0]:
			var wing := Node3D.new()
			wing.position = Vector3(side * 0.06, 0.03, 0)
			bird.add_child(wing)
			_ball_part(wing, 0.09, yellow, Vector3(side * 0.09, 0, 0.02), Vector3(1.3, 0.25, 0.8))
			_wings.append(wing)


func _ball_part(parent: Node3D, radius: float, material: Material, at: Vector3,
		stretch: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = Chaser._make_sphere(radius, Vector2i(20, 10), material)
	part.position = at
	part.scale = stretch
	parent.add_child(part)
	return part


func _add_debris(debris: EnemyDebris, center: Vector3) -> void:
	var drop := Chaser._make_sphere(1.0, Vector2i(12, 6), null)
	_burst(debris, drop, _fur_mat, center + Vector3.UP * 0.8, DEBRIS_DROPS, 0.06, 0.22, 1.0, 0.5, 1.5, 4.5, true)


func _destroy_sound() -> String:
	return "splat"


func _animate(delta: float) -> void:
	_time += delta
	var asleep := state == State.SLEEP
	var panting := state == State.PANT
	var down := state == State.DOWN
	var arms := ARMS_DOWN
	if state == State.THROW and is_instance_valid(_ball):
		arms = ARMS_UP if _ball.is_held() else ARMS_THROWN
	elif _running:
		arms = 0.0
	var hop := absf(sin(_time * 14.0)) * RUN_BOB if _running else 0.0
	if state == State.STOMP:
		hop = sin(PI * clampf(1.0 - _state_left / STOMP_TIME, 0.0, 1.0)) * STOMP_HEIGHT
		arms = ARMS_UP
	_visual.position.y = float_height + hop
	_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-_inward.x, -_inward.y), minf(1.0, delta * TURN_SPEED))
	var squash := 0.0
	if panting:
		squash = 0.06 + 0.06 * sin(_time * PANT_SPEED)
	elif asleep:
		squash = 0.12 + 0.03 * sin(_time * 2.0)
	_tilt.scale = Vector3(1.0 + squash * 0.5, 1.0 - squash, 1.0 + squash * 0.5)
	_tilt.rotation.x = lerp_angle(_tilt.rotation.x, PI * 0.45 if down else 0.0, minf(1.0, delta * TURN_SPEED))
	for i in _arms.size():
		var swing := sin(_time * 14.0 + PI * i) * 0.8 if _running else 0.0
		_arms[i].rotation.x = lerpf(_arms[i].rotation.x, arms + swing, minf(1.0, delta * ARM_SPEED))
	for eye in _eyes:
		eye.scale.y = move_toward(eye.scale.y, 0.15 if asleep or down else (0.6 if panting else 1.0), delta * 5.0)
	_tongue.visible = panting or down
	for i in _fangs.size():
		_fangs[i].visible = i < lives
	_birds.visible = down
	if down:
		_birds.position = _tilt.basis * HEAD + Vector3.UP * (BIRD_HEIGHT + 0.06 * sin(_time * 5.0))
		_birds.rotation.y += BIRD_SPEED * delta
		for i in _wings.size():
			_wings[i].rotation.z = (1.0 if i % 2 == 0 else -1.0) * 0.8 * sin(_time * BIRD_FLAP)
