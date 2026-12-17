class_name GuardianBoss
extends Boss
## El Guardián de cristal, jefe de la zona III (ver docs/jefe_guardian.md): un
## cristal con un ojo, quieto en el centro de una sala con cuatro espejos.
##
## - Duerme hasta WAKE_TIME segundos después de que el cubo entre en su zona
##   (`area`). Es un obstáculo: tocarlo no mata.
## - Dispara al carril por el que avanza el cubo, su fila o su columna (_aim):
##   un solo giro lo saca de él. No apunta junto a las entradas de la zona
##   (Boss.in_territory).
## - El rayo (ver CrystalBeam) sale de un muro, en un extremo del tramo del
##   cubo, o del propio Guardián si ese tramo no llega a ninguno. Avisa `warn`
##   segundos con todo el recorrido marcado, que ya no cambia.
## - Un espejo activo (ver Mirror) desvía contra él el rayo que le llega por su
##   carril: pierde una vida, el espejo se rompe y se queda DOWN_TIME segundos
##   sin disparar, con pajaritos alrededor.
## - Descansa `rest` segundos entre disparos; el ojo se va encendiendo y avisa
##   de cuándo va a elegir el siguiente carril.
## - Desde la segunda fase dispara a la vez por el carril de al lado (rayo
##   doble), si el otro lado queda libre para apartarse (_twin_side).
## - En la tercera, cada SWEEP_EVERY disparos suelta un rayo giratorio (ver
##   CrystalSweep).
## - Tras el primer golpe salen perseguidores (ver BossWaves); el rayo también
##   los revienta.
## - Al morir el cubo vuelve a dormirse, con las vidas que le quedaran, y los
##   espejos quedan de espaldas.

const LIVES := 6
const WAKE_TIME := 2.0
const DOWN_TIME := 2.0
## Fases, cada una desde `damage` golpes recibidos:
## - warn: segundos de aviso. Con menos de 1,05 no da tiempo a apartarse.
## - rest: segundos de descanso entre disparos.
## - mirror: segundos que dura activo un espejo.
## - twin: rayo doble.
## - sweep: rayo giratorio.
const PHASES: Array[Dictionary] = [
	{"damage": 0, "warn": 1.4, "rest": 1.2, "mirror": 12.0, "twin": false, "sweep": false},
	{"damage": 2, "warn": 1.25, "rest": 1.0, "mirror": 11.0, "twin": true, "sweep": false},
	{"damage": 4, "warn": 1.15, "rest": 0.8, "mirror": 10.0, "twin": true, "sweep": true},
]
const SWEEP_EVERY := 3
## Ángulo del que viene el rayo giratorio hacia el cubo.
const SWEEP_MARGIN := PI * 0.5
## Perseguidores por oleada según los golpes recibidos (ver BossWaves).
const WAVE_SIZES: Array[int] = [0, 1, 1, 2, 1, 1]

const BODY_COLOR := Color(0.55, 0.40, 0.95)
const SHARD_COLOR := Color(0.75, 0.55, 1.0)
const STONE_COLOR := Color(0.30, 0.28, 0.36)
const IRIS_COLOR := Color(0.35, 0.10, 0.55)
const EYE_HEIGHT := 1.32
const EYE_RADIUS := 0.27
const SHARD_ORBIT := 0.6
const SHARD_SPEED := 0.8
const TURN_SPEED := 8.0
const BIRD_HEIGHT := 1.85
const DEBRIS_PIECES := 44

enum State { SLEEP, SEEK, WARN, FIRE, REST, DOWN, SWEEP }

var state := State.SLEEP

var _state_left := WAKE_TIME
## Rayos en marcha, los espejos por los que pasan y los que los devuelven
## contra él.
var _beams: Array[CrystalBeam] = []
var _touched: Array[Mirror] = []
var _reflectors: Array[Mirror] = []
var _sweep: CrystalSweep
## Disparos desde el último rayo giratorio.
var _shots := 0
var _time := 0.0
var _body: Node3D
var _body_mat: StandardMaterial3D
var _eye: Node3D
var _eye_mat: StandardMaterial3D
var _shards: Array[MeshInstance3D] = []
var _shard_ring: Node3D


func _init() -> void:
	super()
	lethal = false
	float_height = 0.0


func max_lives() -> int:
	return LIVES


func phases() -> Array[Dictionary]:
	return PHASES


func wave_sizes() -> Array[int]:
	return WAVE_SIZES


func is_fighting() -> bool:
	return state != State.SLEEP and state != State.DOWN and _sees_cube()


func on_cube_died() -> void:
	waves.scare()
	_drop_beams()
	_shots = 0
	for mirror in level.mirrors():
		mirror.reset()
	_enter(State.SLEEP)


## Un pisotón a una casilla le corta el aviso.
func take_stomp() -> void:
	var offset := (cube.cell - cell).abs()
	var warning := state == State.WARN or (state == State.SWEEP and _sweep.is_warning())
	if warning and maxi(offset.x, offset.y) <= 1:
		_drop_beams()
		_enter(State.REST)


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
				Sfx.play("charger_growl", 0.0, 0.0, 0.7)
				_enter(State.SEEK)
		State.SEEK:
			var aim := _aim()
			if not aim.is_empty():
				if phase()["sweep"] and _shots >= SWEEP_EVERY:
					_start_sweep()
				else:
					_start_beams(aim["from"], aim["dir"])
		State.WARN:
			if _state_left <= 0.0:
				_shoot()
		State.FIRE:
			if _state_left <= 0.0:
				_release_mirrors()
				_enter(State.REST)
		State.SWEEP:
			if _state_left <= 0.0:
				_sweep = null
				_enter(State.REST)
		State.REST, State.DOWN:
			if _state_left <= 0.0:
				_enter(State.SEEK)
	if level:
		_animate(delta)


func _enter(next: State) -> void:
	state = next
	match next:
		State.SLEEP:
			_state_left = WAKE_TIME
		State.WARN:
			_state_left = phase()["warn"]
		State.FIRE:
			_state_left = CrystalBeam.FIRE_TIME
		State.REST:
			_state_left = phase()["rest"]
		State.DOWN:
			_state_left = DOWN_TIME
		State.SWEEP:
			_state_left = CrystalSweep.total_time()


# --- El rayo ------------------------------------------------------------------

## Desde dónde dispara al carril por el que avanza el cubo: { "from": casilla
## de la que sale, "dir": sentido }. Vacío si ahora no puede.
func _aim() -> Dictionary:
	if not _sees_cube() or not in_territory(cube.roll_target()):
		return {}
	# Primero el extremo que le queda a la espalda: gana si empatan.
	var best := {}
	var best_rank := -1
	for out: Vector2i in [-cube.heading, cube.heading]:
		var end := cube.roll_target() + out
		while area.has_point(end) and level.is_terrain_walkable(end):
			end += out
		var rank := _emitter_rank(end)
		if rank > best_rank:
			best_rank = rank
			best = {"from": end, "dir": -out}
	return best


## Lo bueno que es el extremo de un tramo para que salga de él el rayo: un
## muro, los barrotes, una entrada de la zona o el Guardián. De un espejo no
## sale (-1).
func _emitter_rank(end: Vector2i) -> int:
	if level.has_mirror(end):
		return -1
	if end == _home:
		return 0
	if level.is_terrain_walkable(end):
		return 1
	return 2 if level.bars_closed(end) else 3


func _start_beams(from: Vector2i, dir: Vector2i) -> void:
	_shots += 1
	_beams.clear()
	_add_beam(from, dir)
	if phase()["twin"]:
		var side := _twin_side(from, dir)
		if side != Vector2i.ZERO:
			_add_beam(from + side, dir)
	for mirror in _touched:
		mirror.hold()
	Sfx.play("charger_snort", 0.03, -6.0, 0.8)
	_enter(State.WARN)


func _add_beam(from: Vector2i, dir: Vector2i) -> void:
	var beam := CrystalBeam.create(level, _trace(from, dir), phase()["warn"], from != _home)
	level.add_child(beam)
	_beams.append(beam)


## Hacia qué lado del rayo que sale de `from` va el segundo, al azar entre los
## que valen: el cubo tiene que tener libre el contrario en todas las casillas
## por las que pase durante el aviso. Dos casillas: con una, rebotaría en la
## pared y volvería al rayo. ZERO si no vale ninguno.
func _twin_side(from: Vector2i, dir: Vector2i) -> Vector2i:
	if from == _home:
		return Vector2i.ZERO
	var sides: Array[Vector2i] = []
	for side: Vector2i in [Vector2i(dir.y, dir.x), -Vector2i(dir.y, dir.x)]:
		if area.has_point(from + side + dir) and level.is_terrain_walkable(from + side + dir) \
				and _side_stays_free(-side):
			sides.append(side)
	return Vector2i.ZERO if sides.is_empty() else sides.pick_random()


func _side_stays_free(side: Vector2i) -> bool:
	var c := cube.roll_target()
	var dir := cube.heading
	var left: float = phase()["warn"] - cube.time_to_next_step()
	while left > 0.0:
		if not level.is_terrain_walkable(c + side) or not level.is_terrain_walkable(c + side * 2):
			return false
		if not level.is_terrain_walkable(c + dir):
			dir = -dir
		if level.is_terrain_walkable(c + dir):
			c += dir
		left -= cube.step_time()
	return true


func _start_sweep() -> void:
	_shots = 0
	var turn := 1.0 if randf() < 0.5 else -1.0
	var to_cube := (Vector2(cube.roll_target()) - Vector2(_home)).angle()
	_sweep = CrystalSweep.create(self, to_cube - turn * SWEEP_MARGIN, turn)
	level.add_child(_sweep)
	Sfx.play("charger_growl", 0.0, 0.0, 0.9)
	_enter(State.SWEEP)


## Recorrido del rayo hasta el primer obstáculo, con los rebotes en espejos
## activos. Apunta en _touched los espejos a los que llega y en _reflectors,
## el que se lo devuelve.
func _trace(from: Vector2i, dir: Vector2i) -> Array[Vector2]:
	var reflector: Mirror
	var points: Array[Vector2] = [Vector2(from) + Vector2(dir) * 0.5]
	var c := from + dir
	while true:
		var mirror := level.mirror_at(c)
		if mirror:
			_touched.append(mirror)
			if not mirror.reflects(dir):
				break
			points.append(Vector2(c))
			reflector = mirror
			dir = mirror.outgoing
		elif c == _home:
			break
		elif not area.has_point(c) or not level.is_terrain_walkable(c):
			break
		c += dir
	if c == _home and reflector:
		_reflectors.append(reflector)
	points.append(Vector2(c) - Vector2(dir) * (0.3 if c == _home else 0.5))
	return points


func _shoot() -> void:
	for beam in _beams:
		beam.fire()
	Sfx.play("laser", 0.03, 2.0, 0.55)
	if _reflectors.is_empty():
		_enter(State.FIRE)
		return
	# El golpe va antes que nada: cuenta aunque el rayo alcance también al cubo.
	var used := _reflectors.duplicate()
	_release_mirrors()
	for mirror: Mirror in used:
		mirror.shatter()
	if _lose_life():
		Sfx.play("shatter", 0.03, 0.0, 0.7)
		Sfx.play("birds", 0.0, -6.0)
		_enter(State.DOWN)


func _on_defeated() -> void:
	_drop_beams()


func _drop_beams() -> void:
	for i in _beams.size():
		if is_instance_valid(_beams[i]):
			_beams[i].cancel()
	_beams.clear()
	if is_instance_valid(_sweep):
		_sweep.cancel()
	_sweep = null
	_release_mirrors()


func _release_mirrors() -> void:
	for mirror in _touched:
		mirror.release()
	_touched.clear()
	_reflectors.clear()


# --- Aspecto ------------------------------------------------------------------

func _build_visual() -> Node3D:
	var root := Node3D.new()
	var stone := _make_material(STONE_COLOR)
	stone.roughness = 0.9
	_cone(root, 0.36, 0.46, 0.16, 8, stone, 0.08)
	_body = Node3D.new()
	root.add_child(_body)
	_body_mat = _make_material(BODY_COLOR, 0.35)
	_body_mat.roughness = 0.2
	# Cristal tallado, más ancho por arriba, con el ojo flotando encima.
	_cone(_body, 0.40, 0.16, 0.62, 6, _body_mat, 0.45)
	_cone(_body, 0.18, 0.40, 0.26, 6, _body_mat, 0.89)
	_eye = Node3D.new()
	_eye.position.y = EYE_HEIGHT
	_body.add_child(_eye)
	_eye_mat = _make_material(Color.WHITE, 0.2)
	_ball_part(_eye, EYE_RADIUS, _eye_mat, Vector3.ZERO, Vector3.ONE)
	# Mira a -Z local, algo hacia arriba para que se vea desde la cámara.
	var look := Vector3(0, 0.45, -1).normalized()
	var iris := _ball_part(_eye, EYE_RADIUS * 0.62, _make_material(IRIS_COLOR, 0.4), look * EYE_RADIUS * 0.52,
		Vector3.ONE)
	_ball_part(iris, EYE_RADIUS * 0.34, _make_material(Color(0.03, 0.02, 0.05)), look * EYE_RADIUS * 0.36,
		Vector3.ONE)
	# Un cristal pequeño a su alrededor por cada vida.
	_shard_ring = Node3D.new()
	_shard_ring.position.y = 0.62
	_body.add_child(_shard_ring)
	var shard_mat := _make_material(SHARD_COLOR, 0.8)
	for i in LIVES:
		var angle := TAU * i / LIVES
		var shard := Node3D.new()
		shard.position = Vector3(sin(angle), 0, cos(angle)) * SHARD_ORBIT
		_shard_ring.add_child(shard)
		var top := _cone(shard, 0.0, 0.085, 0.18, 6, shard_mat, 0.09)
		_cone(top, 0.085, 0.0, 0.12, 6, shard_mat, -0.15)
		_shards.append(top)
	_build_birds(root)
	return root


func _cone(parent: Node3D, top: float, bottom: float, height: float, sides: int, material: Material,
		y: float) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	mesh.material = material
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position.y = y
	parent.add_child(part)
	return part


func _add_debris(debris: EnemyDebris, center: Vector3) -> void:
	var piece := PrismMesh.new()
	piece.size = Vector3(1.0, 1.4, 0.5)
	_burst(debris, piece, _body_mat, center + Vector3.UP * 0.7, DEBRIS_PIECES, 0.08, 0.28, 0.5, 0.35, 1.5, 4.5, false)


func _destroy_sound() -> String:
	return "shatter"


func _animate(delta: float) -> void:
	_time += delta
	var asleep := state == State.SLEEP
	var down := state == State.DOWN
	if cube and not asleep and not down:
		var to_cube := cube.global_position - global_position
		var look := atan2(-to_cube.x, -to_cube.z)
		if state == State.SWEEP and is_instance_valid(_sweep):
			look = -_sweep.angle() - PI * 0.5
		_eye.rotation.y = lerp_angle(_eye.rotation.y, look, minf(1.0, delta * TURN_SPEED))
	_eye.scale.y = move_toward(_eye.scale.y, 0.18 if asleep or down else 1.0, delta * 5.0)
	_eye.position.y = EYE_HEIGHT + 0.04 * sin(_time * 2.0)
	# Se enciende según se acerca el siguiente disparo.
	var charge := 0.0
	match state:
		State.REST:
			charge = 1.0 - _state_left / phase()["rest"]
		State.SEEK, State.WARN, State.FIRE, State.SWEEP:
			charge = 1.0
	_eye_mat.emission = Color.WHITE.lerp(CrystalBeam.COLOR, charge)
	_eye_mat.emission_energy_multiplier = lerpf(0.15, 0.8, charge)
	_body_mat.emission_energy_multiplier = lerpf(_body_mat.emission_energy_multiplier,
		0.1 if asleep or down else 0.45, minf(1.0, delta * 4.0))
	_body.rotation.z = lerp_angle(_body.rotation.z, 0.22 if down else 0.0, minf(1.0, delta * 10.0))
	_shard_ring.rotation.y += delta * SHARD_SPEED * (0.2 if asleep else 1.0)
	for i in _shards.size():
		_shards[i].visible = i < lives
	_update_birds(delta, down, Vector3.UP * BIRD_HEIGHT)
