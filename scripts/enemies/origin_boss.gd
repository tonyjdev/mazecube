class_name OriginBoss
extends Boss
## El Origen, jefe final (ver docs/jefe_origen.md): la estructura que flota en
## lo alto del mapa de niveles y suelta enemigos por un rayo.
##
## - Flota sobre el tablero: no ocupa ninguna casilla ni se le puede golpear.
##   Duerme hasta WAKE_TIME segundos después de que el cubo entre en su zona.
## - Sigue al cubo más despacio que él (FOLLOW). Si lleva PATIENCE segundos sin
##   atacar, acelera.
## - Con el cubo a menos de REACH casillas, avisa (WARN): la casilla donde
##   estará si no gira se pone roja y la estructura se coloca encima. Nunca si
##   no se puede esquivar con un giro (Enemy._can_dodge).
## - Rayo (STRIKE): mata en esa casilla durante STRIKE_TIME segundos.
## - Después (DROP) queda un rayo fino, inofensivo, por el que bajan los
##   enemigos uno detrás de otro, `spawn` como mucho y sin pasar de `cap` a la
##   vez. Si el cubo está cerca, esperan.
## - Sus vidas son las torres de energía (OriginTower). Con cada una que se
##   rompe baja un poco y asoma otra parte de la estructura (_stages).
## - Sin torres, los enemigos revientan, tiembla y cae sobre su casilla (FALL; la
##   cámara va a verlo), donde
##   espera (LANDED). Cuando el cubo se acerca por delante, baja una estructura
##   enorme (DOCK, ver OriginSpire), encaja (LOCK) y se abre la entrada (OPEN).
##   Desde que baja hasta que se abre, todo tiembla.
## - Al morir el cubo, los enemigos revientan y espera. Las torres rotas no
##   vuelven.

## Torres de energía: una vida cada una. Constante porque Boss la pide al
## construirse, antes de que existan las variables de esta clase.
const TOWERS := 4
const WAKE_TIME := 2.0
const STRIKE_TIME := 0.45
const HIT_DISTANCE := 0.8
const REACH := 3.5
const PATIENCE := 5.0
const HURRY := 0.35
const MAX_SPEED := 3.6
const SPAWN_GAP := 0.75
const SPAWN_CLEARANCE := 2.5
## Segundos que espera a que el cubo se aparte antes de dejar de soltar.
const SPAWN_PATIENCE := 4.0
const FALL_TIME := 1.3
## Antes de caer tiembla mientras la cámara va hacia él, y después se le ve
## caído un momento.
const FALL_WAIT := 1.3
const FALLEN_VIEW := 0.8
## Acople: a cuántas casillas empieza, lo que tarda en bajar y en abrir, desde
## qué altura baja y dónde encaja (sobre la punta de la base).
const DOCK_DISTANCE := 6.0
const DOCK_TIME := 5.5
const LOCK_TIME := 1.4
const DOCK_FROM := 34.0
const DOCK_AT := 2.9
const RUMBLE_EVERY := 1.1
## Mientras el cubo no se aleje más, la cámara enseña la estructura.
const VIEW_DISTANCE := 9.5
## Fases, cada una desde `damage` torres rotas:
## - warn: segundos de aviso. rest: descanso tras soltar enemigos.
## - spawn: enemigos por rayo. cap: enemigos a la vez, como mucho.
## - speed: casillas por segundo (el cubo va a 2,5).
## - height: altura de la base sobre el suelo.
const PHASES: Array[Dictionary] = [
	{"damage": 0, "warn": 1.6, "rest": 2.2, "spawn": 3, "cap": 4, "speed": 1.9, "height": 3.6, "kinds": ["sentinel"]},
	{"damage": 1, "warn": 1.5, "rest": 1.9, "spawn": 3, "cap": 5, "speed": 2.05, "height": 3.2,
		"kinds": ["sentinel", "shard"]},
	{"damage": 2, "warn": 1.4, "rest": 1.6, "spawn": 4, "cap": 6, "speed": 2.2, "height": 2.8,
		"kinds": ["sentinel", "shard", "ram"]},
	{"damage": 3, "warn": 1.3, "rest": 1.3, "spawn": 5, "cap": 7, "speed": 2.35, "height": 2.4,
		"kinds": ["sentinel", "shard", "ram", "ram"]},
]

const LIGHT_COLOR := Color(1.0, 0.16, 0.80)
const SLEEP_COLOR := Color(0.30, 0.08, 0.28)
const CORE_COLOR := Color(1.0, 0.90, 1.0)
## Transparencia cuando tapa al cubo.
const SEE_THROUGH := 0.28
const HURT_TIME := 0.8
const HURT_SHAKE := 0.14

enum State { SLEEP, FOLLOW, WARN, STRIKE, DROP, FALL, LANDED, DOCK, LOCK, OPEN }

static var _box: BoxMesh
static var _dark: StandardMaterial3D

## Casillas de las torres.
var tower_cells: Array = []
var towers: Array[OriginTower] = []
var minions: Array[Enemy] = []
var state := State.SLEEP

var _state_left := WAKE_TIME
var _warn_total := 1.0
var _target := Vector2i.ZERO
## Dónde flota (en casillas) y de dónde sale al colocarse sobre el blanco.
var _spot := Vector2.ZERO
var _spot_from := Vector2.ZERO
var _height := 3.6
var _rest_left := 0.0
var _idle := 0.0
var _queue: Array[String] = []
var _waited := 0.0
var _time := 0.0
var _hurt_left := 0.0
var _alpha := 1.0
var _spire: OriginSpire
var _rumble_left := 0.0

## Materiales propios: se vuelven transparentes sin tocar a los demás.
var _hull_mat: StandardMaterial3D
var _light_mat: StandardMaterial3D
var _body: Node3D
## Partes de la estructura, de abajo arriba; cada torre rota enseña otra.
var _stages: Array[MeshInstance3D] = []
var _beam: Node3D
var _beam_glow: MeshInstance3D
var _mark: MeshInstance3D
var _mark_mat: StandardMaterial3D


static func box_mesh() -> BoxMesh:
	if _box == null:
		_box = BlockMesh.box()
	return _box


## Negro que comparten los enemigos y las torres.
static func dark_material() -> StandardMaterial3D:
	if _dark == null:
		_dark = _make_material(HydraHead.DARK_COLOR)
		_dark.metallic = 0.5
		_dark.roughness = 0.3
	return _dark


static func beam_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat


## Pedazos de cualquiera de sus enemigos.
static func shatter(debris: EnemyDebris, center: Vector3, light: Material) -> void:
	_burst(debris, box_mesh(), dark_material(), center, 8, 0.1, 0.22, 0.5, 0.15, 1.6, 3.8, false)
	_burst(debris, box_mesh(), light, center, 4, 0.05, 0.11, 0.5, 0.15, 1.8, 4.2, false)


func _init() -> void:
	super()
	lethal = false
	float_height = 0.0


func setup(target_level: Level, start: Vector2i) -> void:
	_spot = Vector2(start)
	super(target_level, start)
	if tower_cells.size() != TOWERS:
		push_warning("El Origen necesita %d torres" % TOWERS)
	for at: Vector2i in tower_cells:
		var tower := OriginTower.new()
		tower.boss = self
		level.add_enemy(tower, at)
		towers.append(tower)


func max_lives() -> int:
	return TOWERS


func phases() -> Array[Dictionary]:
	return PHASES


func is_fighting() -> bool:
	return state != State.SLEEP and _sees_cube()


## Está en el aire: ni estorba ni lo alcanzan el dash y el pisotón.
func occupies(_at: Vector2i) -> bool:
	return false


func touches_cube(cube_pos: Vector2) -> bool:
	return state == State.STRIKE and Vector2(_target).distance_to(cube_pos) < HIT_DISTANCE


func pending_strike() -> Vector3:
	if state == State.WARN or state == State.STRIKE:
		return Vector3(_target.x, _target.y, _state_left if state == State.WARN else 0.0)
	return Vector3.INF


func reward_position() -> Vector2:
	return Vector2(_home + Vector2i.DOWN * 3)


func tower_broken(tower: OriginTower) -> void:
	towers.erase(tower)
	level.remove_enemy(tower)
	_hurt_left = HURT_TIME
	Sfx.play("tower_break", 0.04, 1.0)
	_lose_life()


func on_cube_died() -> void:
	_clear_minions()
	_enter(State.SLEEP, WAKE_TIME)


func _on_defeated() -> void:
	_clear_minions()


## Derrotado no revienta: cae sobre su casilla y se queda, con la entrada
## abierta. Level ya lo ha quitado de sus enemigos.
func destroy() -> void:
	_spot_from = _spot
	_enter(State.FALL, FALL_WAIT + FALL_TIME)
	Sfx.play("origin_fall")
	_hurt_left = FALL_WAIT
	# El cubo puede estar en la otra punta, pero ya no hay peligro.
	level.tall_focus = Vector3(_home.x, 1.5, _home.y) * Level.CELL_SIZE


func opens_exit_later() -> bool:
	return true


func _clear_minions() -> void:
	_queue.clear()
	for minion in _alive_minions():
		level.remove_enemy(minion)
		# Con sus pedazos, pero un solo sonido para todos.
		var debris := EnemyDebris.new()
		debris.position = minion.position
		level.add_child(debris)
		minion._add_debris(debris, minion._visual.position)
	if not minions.is_empty():
		Sfx.play("shatter", 0.1)
	minions.clear()


func _alive_minions() -> Array[Enemy]:
	minions.assign(minions.filter(func(m: Variant) -> bool: return is_instance_valid(m) and m.level != null))
	return minions


func _enter(next: State, duration: float) -> void:
	state = next
	_state_left = duration


func _process(delta: float) -> void:
	if level == null:
		return
	if not level.are_enemies_frozen():
		_state_left -= delta
		_advance(delta)
	_animate(delta)


func _advance(delta: float) -> void:
	match state:
		State.SLEEP:
			if not _sees_cube():
				_state_left = WAKE_TIME
			elif _state_left <= 0.0:
				Sfx.play("origin_wake")
				_rest_left = 1.0
				_idle = 0.0
				_enter(State.FOLLOW, 0.0)
		State.FOLLOW:
			if not _sees_cube():
				return
			_rest_left -= delta
			_idle += delta
			var speed: float = phase()["speed"] + HURRY * maxf(_idle - PATIENCE, 0.0)
			var away := cube_position() - _spot
			# Frena al llegar, para no dar tirones sobre el cubo.
			_spot = _spot.move_toward(cube_position(), minf(speed, minf(MAX_SPEED, away.length() * 2.5)) * delta)
			if _rest_left <= 0.0:
				_aim()
		State.WARN:
			# Está encima del blanco a los dos tercios del aviso.
			var k := clampf((1.0 - _state_left / _warn_total) * 1.5, 0.0, 1.0)
			_spot = _spot_from.lerp(Vector2(_target), smoothstep(0.0, 1.0, k))
			if _state_left <= 0.0:
				_spot = Vector2(_target)
				Sfx.play("origin_beam", 0.04)
				level.boss_crashed.emit(_target)
				_fill_queue()
				_enter(State.STRIKE, STRIKE_TIME)
		State.STRIKE:
			if _state_left <= 0.0:
				_waited = 0.0
				_enter(State.DROP, 0.0)
		State.DROP:
			_drop(delta)
		State.FALL:
			var k := clampf(1.0 - _state_left / FALL_TIME, 0.0, 1.0)
			_spot = _spot_from.lerp(Vector2(_home), smoothstep(0.0, 0.7, k))
			if _state_left <= 0.0:
				Sfx.play("origin_crash", 0.0, 2.0)
				level.boss_crashed.emit(_home)
				_enter(State.LANDED, 0.0)
		State.LANDED:
			if _state_left > -FALLEN_VIEW:
				return
			level.tall_focus = Vector3.INF
			if cube.is_alive() and cube.cell.y > _home.y and cube_position().distance_to(Vector2(_home)) <= DOCK_DISTANCE:
				_spire = OriginSpire.new()
				_body.add_child(_spire)
				_spire.position.y = DOCK_FROM
				level.rumbling = true
				_enter(State.DOCK, DOCK_TIME)
		State.DOCK:
			_rumble(delta)
			# Baja cada vez más despacio y encaja con un golpe seco.
			var k := clampf(1.0 - _state_left / DOCK_TIME, 0.0, 1.0)
			_spire.position.y = lerpf(DOCK_FROM, DOCK_AT, 1.0 - pow(1.0 - k, 1.6))
			if _state_left <= 0.0:
				Sfx.play("origin_lock", 0.0, 2.0)
				level.boss_crashed.emit(_home)
				_enter(State.LOCK, LOCK_TIME)
		State.LOCK:
			_rumble(delta)
			if _state_left <= 0.0:
				level.rumbling = false
				level.open_boss_exit()
				Sfx.play("origin_door")
				_enter(State.OPEN, 0.0)
	if state >= State.DOCK:
		_show_spire()


func _rumble(delta: float) -> void:
	_rumble_left -= delta
	if _rumble_left <= 0.0:
		_rumble_left = RUMBLE_EVERY
		Sfx.play("origin_rumble", 0.04)


## La cámara enseña la estructura y al cubo, si está delante y no muy lejos.
func _show_spire() -> void:
	var at := cube_position()
	if cube.cell.y > _home.y and at.distance_to(Vector2(_home)) <= VIEW_DISTANCE:
		var mid := (at + Vector2(_home)) * 0.5
		level.tall_focus = Vector3(mid.x, 5.0, mid.y) * Level.CELL_SIZE
	else:
		level.tall_focus = Vector3.INF


func _aim() -> void:
	var aim := _landing_spot(phase()["warn"])
	if aim.is_empty():
		return
	var target: Vector2i = aim["cell"]
	if _spot.distance_to(Vector2(target)) > REACH or not _can_dodge(target, aim["time"]):
		return
	_target = target
	_spot_from = _spot
	_warn_total = aim["time"]
	_idle = 0.0
	Sfx.play("origin_warn", 0.02)
	_enter(State.WARN, _warn_total)


## Solo donde pueden salir enemigos (ni la meta ni las casillas de inicio).
func _can_land(target: Vector2i) -> bool:
	return in_territory(target) and level.enemy_can_pass(target) and not level.solid_enemy_at(target) \
		and not level.has_hole(target)


func _fill_queue() -> void:
	_queue.clear()
	var kinds: Array = phase()["kinds"]
	var count := mini(phase()["spawn"], phase()["cap"] - _alive_minions().size())
	for i in count:
		_queue.append(kinds.pick_random())


func _drop(delta: float) -> void:
	if not _queue.is_empty() and _waited < SPAWN_PATIENCE:
		if _state_left > 0.0:
			return
		if cube_position().distance_to(Vector2(_target)) < SPAWN_CLEARANCE or level.enemy_at(_target):
			_waited += delta
			return
		_waited = 0.0
		_release(_queue.pop_front())
		_state_left = SPAWN_GAP
		return
	if _state_left > 0.0:
		return
	_queue.clear()
	_rest_left = phase()["rest"]
	_enter(State.FOLLOW, 0.0)


static func make_enemy(kind: String) -> Enemy:
	match kind:
		"shard":
			return OriginShard.new()
		"ram":
			return OriginRam.new()
	return OriginSentinel.new()


func _release(kind: String) -> void:
	var minion := make_enemy(kind)
	level.add_enemy(minion, _target)
	minion.start_dropping(_height)
	minions.append(minion)
	Sfx.play("origin_spawn", 0.06)


# --- Aspecto -----------------------------------------------------------------

## El origen de `_body` es la punta de la base, por donde sale el rayo.
func _build_visual() -> Node3D:
	var root := Node3D.new()
	_hull_mat = _make_material(Color(0.10, 0.08, 0.16))
	_hull_mat.roughness = 0.35
	_light_mat = HydraHead._glow(SLEEP_COLOR)
	_body = Node3D.new()
	root.add_child(_body)
	var box := box_mesh()
	# Base: embudo de ocho lados con la boca del rayo.
	var base := [
		[1, BlockMesh.prism(0.30, 0.34, 0.1, 8), Vector3(0, 0.05, 0)],
		[0, BlockMesh.prism(0.40, 0.95, 0.5, 8), Vector3(0, 0.33, 0)],
		[1, BlockMesh.prism(0.99, 0.99, 0.07, 8), Vector3(0, 0.61, 0)],
	]
	# La cámara mira desde arriba: tapa negra con bloques y un aro de luz.
	_add_lid(base, 0.64, 0.92)
	var hull := [
		[0, BlockMesh.prism(0.98, 1.45, 0.6, 8), Vector3(0, 0.95, 0)],
		[1, BlockMesh.prism(1.48, 1.48, 0.07, 8), Vector3(0, 1.28, 0)],
	]
	_add_lid(hull, 1.31, 1.38)
	var arms := []
	for i in 4:
		var turn := Basis(Vector3.UP, PI * 0.25 + i * PI * 0.5)
		var yaw := Vector3(0, PI * 0.25 + i * PI * 0.5, 0)
		# Codo hacia fuera y garra hacia abajo, con luz por dentro.
		arms.append([0, box, turn * Vector3(1.65, 1.35, 0), Vector3(0.7, 0.42, 0.5), yaw])
		arms.append([0, box, turn * Vector3(2.0, 0.95, 0), Vector3(0.36, 0.8, 0.42), yaw])
		arms.append([1, box, turn * Vector3(1.8, 0.92, 0), Vector3(0.06, 0.62, 0.2), yaw])
	var crown := [
		[0, BlockMesh.prism(1.42, 1.0, 0.5, 8), Vector3(0, 1.56, 0)],
		[0, box, Vector3(0, 1.95, 0), Vector3(1.1, 0.34, 1.1)],
		[1, box, Vector3(0, 2.13, 0), Vector3(0.9, 0.05, 0.9)],
		[0, box, Vector3(0, 2.17, 0), Vector3(0.6, 0.05, 0.6)],
		[1, box, Vector3(0, 2.2, 0), Vector3(0.3, 0.06, 0.3)],
	]
	for parts: Array in [base, hull, arms, crown]:
		var part := MeshInstance3D.new()
		part.mesh = BlockMesh.merge(parts, [_hull_mat, _light_mat])
		part.visible = _stages.is_empty()
		_body.add_child(part)
		_stages.append(part)
	# Rayo: un núcleo blanco dentro de un resplandor.
	_beam = Node3D.new()
	root.add_child(_beam)
	var core := _beam_part(CORE_COLOR)
	core.scale = Vector3(0.4, 1.0, 0.4)
	_beam_glow = _beam_part(Color(LIGHT_COLOR, 0.5))
	_mark_mat = beam_material(Color(Biter.MARK_COLOR, 0.0))
	var tile := PlaneMesh.new()
	tile.size = Vector2.ONE * 0.92
	_mark = MeshInstance3D.new()
	_mark.mesh = tile
	_mark.set_surface_override_material(0, _mark_mat)
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# El jefe se mueve durante el aviso y la marca no.
	_mark.top_level = true
	root.add_child(_mark)
	return root


## Tapa a la altura `y`: placa negra, ocho bloques alrededor y, en el centro,
## un cuadrado de luz con otro negro dentro.
func _add_lid(parts: Array, y: float, radius: float) -> void:
	parts.append([0, BlockMesh.prism(radius, radius, 0.08, 8), Vector3(0, y + 0.04, 0)])
	for i in 8:
		var angle := TAU * (i + 0.5) / 8.0
		parts.append([0, box_mesh(), Vector3(sin(angle), 0, cos(angle)) * radius * 0.78 + Vector3.UP * (y + 0.12),
			Vector3(radius * 0.42, 0.2 if i % 2 == 0 else 0.12, radius * 0.3), Vector3(0, angle, 0)])
	parts.append([1, box_mesh(), Vector3(0, y + 0.1, 0), Vector3(radius * 0.72, 0.06, radius * 0.72)])
	parts.append([0, box_mesh(), Vector3(0, y + 0.13, 0), Vector3(radius * 0.54, 0.06, radius * 0.54)])


func _beam_part(color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = box_mesh()
	part.set_surface_override_material(0, beam_material(color))
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.add_child(part)
	return part


func _animate(delta: float) -> void:
	_time += delta
	_place(_spot)
	var fallen := state >= State.FALL
	if state == State.FALL:
		var k := clampf(1.0 - _state_left / FALL_TIME, 0.0, 1.0)
		_height = lerpf(_height, Level.WALL_HEIGHT, k * k)
	else:
		_height = lerpf(_height, Level.WALL_HEIGHT if fallen else float(phase()["height"]), minf(1.0, delta * 1.5))
	_hurt_left = maxf(_hurt_left - delta, 0.0)
	var shake := HURT_SHAKE * minf(_hurt_left / HURT_TIME, 1.0)
	var bob := 0.0 if fallen else 0.08 * sin(_time * 1.6)
	_body.position = Vector3(sin(_time * 67.0) * shake, _height + bob, cos(_time * 59.0) * shake)
	if not fallen:
		_body.rotation.y += delta * (0.15 if state == State.SLEEP else 0.5)
	else:
		# Los brazos quedan en las esquinas: no tapan la entrada.
		_body.rotation.y = lerp_angle(_body.rotation.y, 0.0, minf(1.0, delta * 5.0))
	# Las partes nuevas bajan desde arriba hasta encajar.
	for i in _stages.size():
		var part := _stages[i]
		if i <= damage() and not part.visible:
			part.visible = true
			part.position.y = 3.0
		part.position.y = lerpf(part.position.y, 0.0, minf(1.0, delta * 3.0))
	HydraHead._tint(_light_mat, SLEEP_COLOR if state == State.SLEEP or state in [State.FALL, State.LANDED, State.DOCK]
		else (Biter.MARK_COLOR if state == State.WARN else LIGHT_COLOR), delta)
	_fade(delta)
	_update_beam()
	for tower in towers:
		tower.link(_body.position + position + Vector3.UP * 0.6)


## Se vuelve transparente si tapa al cubo. Entonces se pinta sin iluminar: son
## muchas capas unas sobre otras e iluminarlas costaba 3 ms por fotograma en el
## móvil (con el 3D al 100 %). La cámara está inclinada: lo que
## está a `h` de altura tapa el suelo de más arriba en la pantalla.
func _fade(delta: float) -> void:
	var goal := 1.0
	if cube and state >= State.LANDED:
		# En el suelo tapa lo que tiene detrás y a los lados.
		var behind := cube_position() - Vector2(_home)
		if behind.y < 0.5 and absf(behind.x) < 7.0 and behind.length() > 1.0:
			goal = SEE_THROUGH
	elif cube and cube.is_alive():
		var offset := cube_position() - _spot
		var reach := 1.4 if damage() == 0 else 2.3
		if absf(offset.x) < reach and offset.y < -_height * 0.47 + reach and offset.y > -(_height + 2.5) * 0.6 - reach:
			goal = SEE_THROUGH
	_alpha = move_toward(_alpha, goal, delta * 4.0)
	_apply_alpha()


func _apply_alpha() -> void:
	var clear := _alpha < 1.0
	var mode := BaseMaterial3D.TRANSPARENCY_ALPHA if clear else BaseMaterial3D.TRANSPARENCY_DISABLED
	for mat: StandardMaterial3D in [_hull_mat, _light_mat]:
		if mat.transparency != mode:
			mat.transparency = mode
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if clear else BaseMaterial3D.SHADING_MODE_PER_PIXEL
		mat.albedo_color.a = _alpha
	if _spire:
		_spire.set_alpha(_alpha)


func _update_beam() -> void:
	var width := 0.0
	match state:
		State.WARN:
			width = lerpf(0.03, 0.1, 1.0 - _state_left / _warn_total)
		State.STRIKE:
			width = 0.75 + 0.1 * sin(_time * 40.0)
		State.DROP:
			width = 0.3
	_beam.visible = width > 0.0
	if _beam.visible:
		_beam.scale = Vector3(width, _height + 0.05, width)
		_beam.position.y = _height * 0.5
	_mark.visible = state == State.WARN or state == State.STRIKE
	if _mark.visible:
		var k := clampf(1.0 - _state_left / _warn_total, 0.0, 1.0) if state == State.WARN else 1.0
		_mark.global_position = level.to_global(Vector3(_target.x, 0, _target.y) * Level.CELL_SIZE
			+ Vector3.UP * Biter.MARK_HEIGHT)
		_mark.scale = Vector3.ONE * lerpf(0.55, 1.0, k)
		_mark_mat.albedo_color.a = lerpf(0.45, 0.85, k)
