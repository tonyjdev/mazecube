class_name WormBoss
extends Boss
## El Gusano de arena, jefe de la zona III (ver docs/jefe_gusano.md): nada bajo
## el suelo y salta sobre el cubo.
##
## - Duerme enterrado en su casilla hasta WAKE_TIME segundos después de que el
##   cubo entre en su zona (`area`).
## - Enterrado (PROWL) solo se ve un bulto que da vueltas alrededor del cubo.
##   No hace daño ni estorba.
## - Aviso: el bulto se para y tiembla, y la arena se pone roja en la casilla a
##   la que va a saltar: donde estará el cubo si no gira (Boss._landing_spot). Desde
##   entonces el blanco ya no cambia. Los últimos LEAP_TIME segundos va por el
##   aire.
## - Cae de cabeza en esa casilla y mata a quien esté en ella. El resto del
##   salto no hace daño.
## - Según la fase da `jumps` saltos seguidos: en los primeros entra entero en
##   la arena y vuelve a por el cubo; solo se clava en el último.
## - Donde cae, el suelo se agrieta cuando se va y a los CRACK_TIME segundos se
##   hunde un rato (ver FloorHole). Los hoyos no se tocan (HOLE_SPACING), así
##   que no pueden encerrar al cubo, y el Gusano no salta si por culpa de
##   ellos no quedara forma de esquivarlo girando una vez (_can_dodge).
## - Se queda clavado `stuck` segundos con la cola fuera, inofensivo. Es un
##   obstáculo: si el cubo choca con ella de frente (o con un dash o un
##   pisotón), pierde una vida y un anillo del cuerpo.
## - Golpeado, la cola se queda floja DOWN_TIME segundos, con pajaritos, y se
##   entierra.
## - Un pisotón cerca del bulto le corta el aviso.
## - Desde que despierta salen perseguidores (ver BossWaves). Si cae encima de
##   uno, lo aplasta.
## - Al morir el cubo, se entierra, vuelve a su casilla y se duerme, con las
##   vidas que le quedaran.

const LIVES := 7
const WAKE_TIME := 2.0
## Distancia (en casillas) a la que mata al caer: en la de al lado se está a
## salvo.
const HIT_DISTANCE := 0.8
## Bulto: velocidad, distancia a la que da vueltas y cuánto se adelanta en el
## círculo (radianes).
const PROWL_SPEED := 4.5
const PROWL_RADIUS := 3.6
const PROWL_LEAD := 0.55
## Distancia del salto. Si en PATIENCE segundos no la consigue, salta igual.
const LEAP_DISTANCE := Vector2(2.2, 5.5)
const PATIENCE := 2.5
const LEAP_TIME := 0.6
## Lo que tarda en entrar el cuerpo: más que un vuelco, para que mate al cubo
## que ya venía rodando hacia la casilla.
const DIVE_TIME := 0.45
const DOWN_TIME := 1.5
const SINK_TIME := 0.35
## Fases, cada una desde `damage` golpes recibidos:
## - warn: segundos de aviso, con el salto incluido (1,05 como mínimo).
## - stuck: segundos con la cola fuera. Cada golpe deja menos.
## - rest: descanso bajo tierra antes de la siguiente tanda.
## - jumps: saltos por tanda.
## - holes: hoyos que puede haber a la vez.
const PHASES: Array[Dictionary] = [
	{"damage": 0, "warn": 1.4, "stuck": 4.0, "rest": 1.4, "jumps": 1, "holes": 0},
	{"damage": 1, "warn": 1.35, "stuck": 3.7, "rest": 1.3, "jumps": 1, "holes": 2},
	{"damage": 2, "warn": 1.3, "stuck": 3.3, "rest": 1.2, "jumps": 2, "holes": 3},
	{"damage": 3, "warn": 1.25, "stuck": 3.0, "rest": 1.1, "jumps": 2, "holes": 3},
	{"damage": 4, "warn": 1.2, "stuck": 2.7, "rest": 1.0, "jumps": 2, "holes": 4},
	{"damage": 5, "warn": 1.15, "stuck": 2.3, "rest": 0.9, "jumps": 3, "holes": 4},
	{"damage": 6, "warn": 1.15, "stuck": 2.0, "rest": 0.8, "jumps": 3, "holes": 4},
]
## Perseguidores por oleada según los golpes recibidos (ver BossWaves): al
## final, con tres saltos seguidos, menos.
const WAVE_SIZES: Array[int] = [1, 1, 2, 2, 3, 2, 2]
## Descanso entre oleadas. Corto, porque cada golpe corta la oleada y se le
## golpea cada pocos segundos: con el de los demás jefes casi no salían.
const WAVE_REST := Vector2(1.5, 3.0)
## Pausa entre los saltos de una tanda y distancia mínima a la que los da.
const CHAIN_GAP := 0.15
const CHAIN_DISTANCE := 1.5
const CRACK_TIME := 1.2
## Casillas entre hoyos (en cuadrado): nunca se tocan, ni en diagonal.
const HOLE_SPACING := 2
## Para saber si se puede esquivar: segundos que tarda el jugador en
## reaccionar y margen alrededor de la caída.
const DODGE_REACT := 0.45
const DODGE_MARGIN := 0.5

## Anillos del cuerpo sin contar la cabeza: los de la cola y uno por vida.
const TAIL_RINGS := 3
const SPACING := 0.42
const HEAD_RADIUS := 0.64
const BODY_RADIUS := 0.52
const TIP_RADIUS := 0.24
## Altura de la punta de la cola clavada.
const TAIL_HEIGHT := 1.4
const ARC_HEIGHT := Vector2(1.3, 0.22)
const MOUNDS := 3
const MOUND_GAP := 0.55

const SKIN_COLOR := Color(0.80, 0.30, 0.38)
const BAND_COLOR := Color(0.97, 0.62, 0.52)
const MOUTH_COLOR := Color(0.28, 0.03, 0.08)
const TOOTH_COLOR := Color(1.0, 0.96, 0.85)
const STING_COLOR := Color(0.38, 0.14, 0.30)
const SAND_COLOR := Color(0.78, 0.56, 0.28)
const MARK_COLOR := Color(1.0, 0.12, 0.05)
const MARK_HEIGHT := 0.025
const DEBRIS_DROPS := 44

enum State { SLEEP, PROWL, WARN, LEAP, DIVE, STUCK, DOWN, SINK }

var state := State.SLEEP

var _state_left := WAKE_TIME
var _state_total := 1.0
## Posición en el tablero: la del bulto o, fuera, la de la cola.
var _at := Vector2.ZERO
var _searching := 0.0
var _rest_left := 0.0
## Saltos que le quedan en esta tanda.
var _jumps_left := 1
## El cubo ha muerto: al enterrarse, vuelve a su casilla.
var _go_home := false
## Salto: de dónde sale, dónde cae y lo que mide el arco.
var _leap_from := Vector2.ZERO
var _target := Vector2i.ZERO
var _arc := 1.0
var _time := 0.0
var _rings: Array[Node3D] = []
var _head: Node3D
var _sting: Node3D
var _mounds: Array[Node3D] = []
## Por dónde ha ido el bulto, para que los de atrás lo sigan.
var _trail: Array[Vector2] = []
var _mark: MeshInstance3D
var _mark_mat: StandardMaterial3D
var _craters: Array[Node3D] = []
var _grains: CPUParticles3D
var _skin: StandardMaterial3D
var _sand: StandardMaterial3D


func _init() -> void:
	super()
	lethal = false
	float_height = 0.0


func setup(target_level: Level, start: Vector2i) -> void:
	super(target_level, start)
	_move_to(Vector2(start))


func max_lives() -> int:
	return LIVES


func phases() -> Array[Dictionary]:
	return PHASES


func wave_sizes() -> Array[int]:
	return WAVE_SIZES


func wave_rest() -> Vector2:
	return WAVE_REST


## También con la cola fuera: si no, apenas habría tiempo para oleadas.
func is_fighting() -> bool:
	return state != State.SLEEP and not _go_home and _sees_cube()


## Enterrado no ocupa ninguna casilla.
func occupies(target: Vector2i) -> bool:
	return solid and target == cell


func touches_cube(cube_pos: Vector2) -> bool:
	return state == State.DIVE and Vector2(_target).distance_to(cube_pos) < HIT_DISTANCE


func is_stunned() -> bool:
	return state == State.STUCK


func repels_dash() -> bool:
	return solid and state != State.STUCK


func take_hit() -> void:
	if state != State.STUCK:
		return
	_burst_ring()
	if _lose_life():
		Sfx.play("worm_hurt", 0.05)
		Sfx.play("birds", 0.0, -6.0)
		_enter(State.DOWN, DOWN_TIME)


## Pisotón del cubo en `center`, aunque el bulto no ocupe ninguna casilla.
func stomped_near(center: Vector2i, radius: int) -> void:
	if state == State.WARN and maxf(absf(_at.x - center.x), absf(_at.y - center.y)) <= radius + 0.5:
		Sfx.play("worm_hurt", 0.05, -5.0, 1.2)
		_prowl()


func on_cube_died() -> void:
	waves.scare()
	match state:
		State.SLEEP:
			pass
		State.PROWL, State.WARN:
			_go_home = true
			_enter(State.PROWL, 0.0)
		_:
			_go_home = true


func _process(delta: float) -> void:
	if level == null:
		return
	if level.are_enemies_frozen():
		_animate(delta)
		return
	_state_left -= delta
	match state:
		State.SLEEP:
			if not _sees_cube():
				_state_left = WAKE_TIME
			elif _state_left <= 0.0:
				Sfx.play("worm_roar")
				_prowl()
		State.PROWL:
			_swim(delta)
		State.WARN:
			if _state_left <= LEAP_TIME:
				_leap_from = _at
				Sfx.play("worm_leap", 0.05)
				_enter(State.LEAP, _state_left)
		State.LEAP:
			if _state_left <= 0.0:
				_land()
		State.DIVE:
			if _state_left <= 0.0:
				_jumps_left -= 1
				if _jumps_left > 0:
					_enter(State.PROWL, 0.0)
					_searching = 0.0
					_rest_left = CHAIN_GAP
					_trail.clear()
					_crack_landing()
				else:
					_enter(State.STUCK, phase()["stuck"])
		State.STUCK, State.DOWN:
			if _state_left <= 0.0 or (_go_home and state == State.STUCK):
				_enter(State.SINK, SINK_TIME)
		State.SINK:
			if _state_left <= 0.0:
				_prowl()
				_crack_landing()
	_animate(delta)


func _prowl() -> void:
	_searching = 0.0
	_rest_left = phase()["rest"]
	_jumps_left = phase()["jumps"]
	_trail.clear()
	_enter(State.PROWL, 0.0)


func _enter(next: State, duration: float) -> void:
	state = next
	_state_left = duration
	_state_total = maxf(duration, 0.001)
	var out := next == State.DIVE or next == State.STUCK or next == State.DOWN or next == State.SINK
	if solid != out:
		solid = out
		level.solid_cells_changed()


## Da vueltas alrededor del cubo, como un tiburón, y salta en cuanto puede. Si
## el cubo no está en la zona, vuelve a su casilla.
func _swim(delta: float) -> void:
	if _go_home or not _sees_cube():
		_move_to(_at.move_toward(Vector2(_home), PROWL_SPEED * delta))
		if _go_home and _at.is_equal_approx(Vector2(_home)):
			_go_home = false
			_enter(State.SLEEP, WAKE_TIME)
		return
	_rest_left -= delta
	var center := cube_position()
	var goal := center + Vector2.from_angle((_at - center).angle() + PROWL_LEAD) * PROWL_RADIUS
	goal = goal.clamp(Vector2(area.position), Vector2(area.end - Vector2i.ONE))
	_move_to(_at.move_toward(goal, PROWL_SPEED * delta))
	if _rest_left > 0.0:
		return
	_searching += delta
	var aim := _landing_spot(phase()["warn"])
	if aim.is_empty():
		return
	var distance := _at.distance_to(Vector2(aim["cell"]))
	var nearest := CHAIN_DISTANCE if _jumps_left < phase()["jumps"] else LEAP_DISTANCE.x
	if distance < CHAIN_DISTANCE or (_searching < PATIENCE and (distance < nearest or distance > LEAP_DISTANCE.y)):
		return
	if not _can_dodge(aim["cell"], aim["time"]):
		return
	_target = aim["cell"]
	_leap_from = _at
	_arc = _arc_length()
	Sfx.play("worm_rumble", 0.05)
	_enter(State.WARN, aim["time"])


func _land() -> void:
	_move_to(Vector2(_target))
	Sfx.play("worm_land", 0.05)
	level.boss_crashed.emit(_target)
	waves.crush(Vector2(_target), HIT_DISTANCE)
	_enter(State.DIVE, DIVE_TIME)


## Se ha ido de donde cayó: el suelo se agrieta, si cabe otro hoyo.
func _crack_landing() -> void:
	if _go_home or waves.is_front(_target) or level.holes_of(self) >= phase()["holes"]:
		return
	for hole: Vector2i in level.hole_cells():
		if maxi(absi(hole.x - _target.x), absi(hole.y - _target.y)) < HOLE_SPACING:
			return
	level.crack_floor(_target, self, CRACK_TIME)


## El cubo puede librarse de un salto que cae en `target` dentro de `time`
## segundos girando una vez (o ninguna), sin pisar ningún hoyo.
func _can_dodge(target: Vector2i, time: float) -> bool:
	var start := cube.time_to_next_step()
	# -1: sin girar. Si no, el paso en el que gira y hacia qué lado.
	for turn_step in range(-1, ceili(time / cube.step_time()) + 1):
		for side: int in [-1, 1]:
			if _survives(target, time, start, turn_step, side):
				return true
	return false


func _survives(target: Vector2i, time: float, start: float, turn_step: int, side: int) -> bool:
	var step := cube.step_time()
	var c := cube.roll_target()
	var dir := cube.heading
	var t := start
	var i := 0
	while t < time + DODGE_MARGIN:
		if i == turn_step:
			var next := RollingCube.turned(dir, side)
			if t < DODGE_REACT or not level.is_walkable(c + next):
				return false
			dir = next
		if not level.is_walkable(c + dir) and not level.is_void(c + dir):
			dir = -dir
		if level.is_walkable(c + dir):
			var from := c
			c += dir
			if level.has_hole(c):
				return false
			# Está en las dos casillas mientras vuelca.
			if (c == target or from == target) and t < time + DODGE_MARGIN and t + step > time:
				return false
		elif level.is_void(c + dir):
			return false
		t += step
		i += 1
	return true


func _move_to(at: Vector2) -> void:
	if _trail.is_empty() or _trail[0].distance_to(at) > 0.08:
		_trail.push_front(at)
		if _trail.size() > 40:
			_trail.pop_back()
	_at = at
	position = Vector3(at.x, 0.0, at.y) * Level.CELL_SIZE
	cell = Vector2i(at.round())
	_from = cell
	_to = cell


func cube_position() -> Vector2:
	var anchor := level.to_local(cube.get_trail_anchor())
	return Vector2(anchor.x, anchor.z) / Level.CELL_SIZE


# --- Aspecto -----------------------------------------------------------------

## Los hijos de `_visual` están en coordenadas del tablero.
func _build_visual() -> Node3D:
	var root := Node3D.new()
	_skin = _make_material(SKIN_COLOR)
	var band := _make_material(BAND_COLOR)
	var tooth := _make_material(TOOTH_COLOR, 0.15)
	_sand = _make_material(SAND_COLOR)
	_sand.roughness = 1.0
	_head = Node3D.new()
	root.add_child(_head)
	# Mira a -Z local, con la boca abierta. Está dibujada con radio 0,5.
	var face := Node3D.new()
	face.scale = Vector3.ONE * HEAD_RADIUS / 0.5
	_head.add_child(face)
	_ball_part(face, 0.5, _skin, Vector3.ZERO, Vector3(1.0, 1.0, 0.9))
	_ball_part(face, 0.4, _make_material(MOUTH_COLOR), Vector3(0, 0, -0.16), Vector3(1.0, 1.0, 0.85))
	var lip := TorusMesh.new()
	lip.inner_radius = 0.34
	lip.outer_radius = 0.50
	lip.rings = 20
	lip.ring_segments = 8
	lip.material = band
	var lips := MeshInstance3D.new()
	lips.mesh = lip
	lips.rotation.x = PI * 0.5
	lips.position.z = -0.32
	face.add_child(lips)
	var fang := CylinderMesh.new()
	fang.top_radius = 0.0
	fang.bottom_radius = 0.06
	fang.height = 0.22
	fang.radial_segments = 6
	fang.rings = 1
	fang.material = tooth
	for i in 8:
		var arm := Node3D.new()
		arm.rotation.z = TAU * i / 8
		arm.position.z = -0.38
		face.add_child(arm)
		var part := MeshInstance3D.new()
		part.mesh = fang
		part.position.y = 0.30
		part.rotation.x = PI + 0.5
		arm.add_child(part)
	var white := _make_material(Color.WHITE, 0.3)
	var black := _make_material(Color(0.05, 0.03, 0.05))
	for side: float in [-1.0, 1.0]:
		var eye := _ball_part(face, 0.13, white, Vector3(side * 0.26, 0.42, -0.05), Vector3.ONE)
		_ball_part(eye, 0.07, black, Vector3(0, 0.05, -0.08), Vector3.ONE)
	for i in TAIL_RINGS + LIVES:
		var ring := Node3D.new()
		root.add_child(ring)
		_ball_part(ring, 1.0, _skin if i % 2 == 0 else band, Vector3.ZERO, Vector3(1.0, 1.0, 0.75))
		_rings.append(ring)
	_sting = Node3D.new()
	root.add_child(_sting)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.15
	cone.height = 0.42
	cone.radial_segments = 10
	cone.rings = 1
	cone.material = _make_material(STING_COLOR)
	var point := MeshInstance3D.new()
	point.mesh = cone
	point.rotation.x = PI * 0.5
	point.position.z = 0.24
	_sting.add_child(point)
	for i in MOUNDS:
		var mound := Node3D.new()
		root.add_child(mound)
		_ball_part(mound, 0.56 - 0.11 * i, _sand, Vector3.ZERO, Vector3(1.0, 0.55, 1.0))
		_mounds.append(mound)
	for i in 2:
		var crater := Node3D.new()
		crater.visible = false
		root.add_child(crater)
		for j in 9:
			var angle := TAU * j / 9
			_ball_part(crater, 0.17, _sand, Vector3(sin(angle), 0.0, cos(angle)) * 0.40, Vector3(1.1, 0.8, 1.1))
		_craters.append(crater)
	_mark_mat = StandardMaterial3D.new()
	_mark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mark_mat.albedo_color = Color(MARK_COLOR, 0.0)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.47
	disc.bottom_radius = 0.47
	disc.height = 0.01
	disc.radial_segments = 28
	disc.rings = 1
	disc.material = _mark_mat
	_mark = MeshInstance3D.new()
	_mark.mesh = disc
	_mark.visible = false
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(_mark)
	_grains = CPUParticles3D.new()
	_grains.amount = 22
	_grains.lifetime = 0.45
	_grains.emitting = false
	_grains.local_coords = false
	var grain := BoxMesh.new()
	grain.size = Vector3.ONE * 0.07
	grain.material = _sand
	_grains.mesh = grain
	_grains.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_grains.emission_sphere_radius = 0.35
	_grains.direction = Vector3.UP
	_grains.spread = 35.0
	_grains.initial_velocity_min = 1.0
	_grains.initial_velocity_max = 2.2
	_grains.gravity = Vector3.DOWN * 9.0
	root.add_child(_grains)
	_build_birds(root)
	return root


func _animate(delta: float) -> void:
	_time += delta
	_visual.position = -position
	var buried := state == State.SLEEP or state == State.PROWL or state == State.WARN
	_animate_mounds(buried)
	_animate_mark()
	var done := clampf(1.0 - _state_left / _state_total, 0.0, 1.0)
	_craters[0].visible = (state == State.LEAP or state == State.DIVE) \
		and not level.is_void(Vector2i(_leap_from.round()))
	_craters[0].position = _board(_leap_from, 0.0)
	_craters[1].visible = solid
	_craters[1].position = _board(Vector2(_target), 0.0)
	_craters[1].scale = Vector3.ONE * (1.0 - done * 0.9 if state == State.SINK else 1.0)
	_animate_body(done, buried)
	_update_birds(delta, state == State.DOWN, _board(Vector2(_target), TAIL_HEIGHT + 0.55))


## Bultos de arena: el primero es la cabeza y los demás siguen su rastro.
func _animate_mounds(shown: bool) -> void:
	var asleep := state == State.SLEEP
	for i in _mounds.size():
		var mound := _mounds[i]
		var at := _at if i == 0 else _trail_point(MOUND_GAP * i)
		# Sobre un hoyo abierto no hay arena que levantar.
		mound.visible = shown and (i == 0 or not asleep) and not level.is_void(Vector2i(at.round()))
		if state == State.WARN:
			at += Vector2(sin(_time * 55.0 + i), cos(_time * 47.0 + i)) * 0.04
		mound.position = _board(at, -0.04)
		var breath := 0.06 * sin(_time * (2.0 if asleep else 9.0) - i)
		var swell := 1.25 if state == State.WARN and i == 0 else 1.0
		mound.scale = Vector3(swell, swell * (1.0 + breath), swell)


func _trail_point(back: float) -> Vector2:
	var left := back
	for i in _trail.size() - 1:
		var step := _trail[i].distance_to(_trail[i + 1])
		if step >= left:
			return _trail[i].move_toward(_trail[i + 1], left)
		left -= step
	return _at if _trail.is_empty() else _trail[-1]


## La arena tiembla y se va poniendo roja donde va a caer.
func _animate_mark() -> void:
	var warning := state == State.WARN or state == State.LEAP
	_mark.visible = warning
	if warning:
		var left := _state_left
		var t := clampf(1.0 - left / phase()["warn"], 0.0, 1.0)
		_mark.position = _board(Vector2(_target), MARK_HEIGHT)
		_mark.scale = Vector3(lerpf(0.55, 1.0, t), 1.0, lerpf(0.55, 1.0, t))
		_mark_mat.albedo_color.a = lerpf(0.45, 0.85, t)
	_grains.emitting = warning or state == State.DIVE
	_grains.position = _board(Vector2(_target), 0.02)


## Cuerpo: la cabeza va por delante y cada anillo la sigue por el mismo arco.
## Al clavarse, los de la cola se ponen de pie y se menean.
func _animate_body(done: float, buried: bool) -> void:
	var count := _ring_count()
	var length := count * SPACING
	var ahead := 0.0
	var standing := 0.0
	match state:
		State.LEAP:
			ahead = done * _arc
		State.DIVE:
			if _jumps_left > 1:
				ahead = _arc + done * (length + 1.2)
			else:
				ahead = _arc + done * length
				standing = smoothstep(0.35, 1.0, done)
		State.STUCK, State.DOWN, State.SINK:
			ahead = _arc + length
			standing = 1.0
	_head.visible = not buried and standing < 1.0 and _curve(ahead).y > -0.6
	if _head.visible:
		_orient(_head, _curve(ahead), _curve(ahead + 0.1) - _curve(ahead - 0.1))
	var tip := Vector3.ZERO
	var tip_dir := Vector3.DOWN
	for i in _rings.size():
		var ring := _rings[i]
		ring.visible = not buried and i < count
		if not ring.visible:
			continue
		var s := ahead - (i + 1) * SPACING
		var at := _curve(s)
		var dir := _curve(s + 0.1) - _curve(s - 0.1)
		# Puesto que ocupa contando desde la punta.
		var from_tip := count - 1 - i
		if standing > 0.0:
			at = at.lerp(_stand(from_tip, done), standing)
			dir = dir.lerp(_stand(from_tip + 1, done) - _stand(from_tip, done), standing)
		ring.visible = at.y > -0.6
		var radius := lerpf(TIP_RADIUS, BODY_RADIUS, minf(from_tip / 3.0, 1.0))
		_orient(ring, at, dir)
		ring.scale = Vector3.ONE * radius
		if from_tip == 0:
			tip = at
			tip_dir = dir
	_sting.visible = not buried and tip.y > -0.4
	if _sting.visible:
		_orient(_sting, tip, tip_dir)


## Puesto de la cola clavada, contando desde la punta: se menea para soltarse
## o, golpeada, cuelga hacia un lado.
func _stand(from_tip: int, done: float) -> Vector3:
	var y := TAIL_HEIGHT - from_tip * SPACING
	var lean := maxf(y, 0.0)
	var sway := Vector2(sin(_time * 7.0 - y * 1.5), cos(_time * 5.0)) * 0.16 * lean
	if state == State.DOWN:
		sway = Vector2(0.45 * lean * lean, 0.05 * sin(_time * 3.0))
		y -= 0.22 * lean * lean
	elif state == State.SINK:
		y -= done * (TAIL_HEIGHT + 0.7)
	return _board(Vector2(_target) + sway, y)


## Punto del recorrido del salto a `s` casillas de donde sale: sube del suelo,
## hace el arco y vuelve a entrar.
func _curve(s: float) -> Vector3:
	if s <= 0.0:
		return _board(_leap_from, s)
	if s >= _arc:
		return _board(Vector2(_target), _arc - s)
	var k := s / _arc
	return _board(_leap_from.lerp(Vector2(_target), k), 4.0 * _arc_height() * k * (1.0 - k))


func _arc_height() -> float:
	return ARC_HEIGHT.x + ARC_HEIGHT.y * _leap_from.distance_to(Vector2(_target))


func _arc_length() -> float:
	var length := 0.0
	_arc = 1.0
	var last := _curve(0.0)
	for i in range(1, 17):
		var next := _curve(i / 16.0)
		length += last.distance_to(next)
		last = next
	return length


func _board(at: Vector2, y: float) -> Vector3:
	return Vector3(at.x * Level.CELL_SIZE, y, at.y * Level.CELL_SIZE)


func _orient(node: Node3D, at: Vector3, dir: Vector3) -> void:
	node.position = at
	if dir.length_squared() < 0.00001:
		return
	dir = dir.normalized()
	var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.FORWARD
	node.basis = Basis.looking_at(dir, up)


func _ring_count() -> int:
	return TAIL_RINGS + lives


## Al golpearlo salta en pedazos un anillo.
func _burst_ring() -> void:
	var debris := EnemyDebris.new()
	debris.position = _board(Vector2(_target), 0.0)
	level.add_child(debris)
	_burst(debris, Chaser._make_sphere(1.0, Vector2i(12, 6), null), _skin, Vector3.UP * 0.7, 14,
		0.05, 0.14, 1.0, 0.3, 1.2, 3.0, true)


func _add_debris(debris: EnemyDebris, _center: Vector3) -> void:
	_burst(debris, Chaser._make_sphere(1.0, Vector2i(12, 6), null), _skin, Vector3.UP * 0.6, DEBRIS_DROPS,
		0.07, 0.22, 1.0, 0.5, 1.5, 4.5, true)


func _destroy_sound() -> String:
	return "splat"
