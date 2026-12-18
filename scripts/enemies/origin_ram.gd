class_name OriginRam
extends Enemy
## Ariete: un Embestidor pequeño que suelta El Origen (ver OriginBoss).
##
## - Deambula hasta tener al cubo en su fila o columna, sin nada en medio, a
##   entre SIGHT.x y SIGHT.y casillas.
## - Aviso (WARN_TIME): tiembla, en rojo, con el carril marcado. Ya no cambia
##   de dirección.
## - Embiste hasta el primer obstáculo y se queda clavado (STUN_TIME), en
##   amarillo: no mata y chocar de frente con él lo revienta.

const WANDER_STEP_TIME := 0.6
const CHARGE_STEP_TIME := 0.16
const WARN_TIME := 0.9
const STUN_TIME := 2.2
const REST_TIME := 1.5
const SIGHT := Vector2i(3, 7)
const LANE_HEIGHT := 0.022

enum State { WANDER, WARN, CHARGE, STUN }

static var _mesh: ArrayMesh

var state := State.WANDER

var _state_left := REST_TIME
var _time := 0.0
var _light: StandardMaterial3D
var _lane: MeshInstance3D


func _init() -> void:
	drops_coins = false
	step_time = WANDER_STEP_TIME
	float_height = 0.3


func is_stunned() -> bool:
	return state == State.STUN


func take_hit() -> void:
	level.destroy_enemies_at(cell)


func on_cube_died() -> void:
	if state == State.WARN:
		_enter(State.WANDER, REST_TIME)


func _process(delta: float) -> void:
	if level and not level.are_enemies_frozen() and not is_dropping():
		_state_left -= delta
	super(delta)


func _enter(next: State, duration: float) -> void:
	state = next
	_state_left = duration
	step_time = CHARGE_STEP_TIME if next == State.CHARGE else WANDER_STEP_TIME
	lethal = next != State.STUN
	solid = next == State.STUN
	level.solid_cells_changed()
	_lane.visible = next == State.WARN
	_wait = 0.0


func _choose_next() -> Vector2i:
	match state:
		State.WANDER:
			if _state_left <= 0.0 and _spot_cube():
				return cell
			return _wander()
		State.WARN:
			if _state_left > 0.0:
				return cell
			_enter(State.CHARGE, 0.0)
			return cell + heading
		State.CHARGE:
			if _can_enter(cell + heading):
				return cell + heading
			Sfx.play("crack", 0.1, -3.0)
			_enter(State.STUN, STUN_TIME)
		State.STUN:
			if _state_left <= 0.0:
				_enter(State.WANDER, REST_TIME)
	return cell


## Si tiene al cubo a tiro, empieza el aviso.
func _spot_cube() -> bool:
	if cube == null or not cube.is_vulnerable():
		return false
	var away := cube.roll_target() - cell
	var distance := absi(away.x) + absi(away.y)
	if (away.x != 0 and away.y != 0) or distance < SIGHT.x or distance > SIGHT.y:
		return false
	var dir := away.sign()
	for i in range(1, distance + 1):
		if not _can_enter(cell + dir * i):
			return false
	heading = dir
	_enter(State.WARN, WARN_TIME)
	var length := distance
	while _can_enter(cell + dir * (length + 1)):
		length += 1
	_lane.scale = Vector3(0.86, 0.01, length)
	_lane.position = Vector3(dir.x, 0, dir.y) * (length + 1) * 0.5 + Vector3.UP * LANE_HEIGHT
	_lane.rotation.y = atan2(dir.x, dir.y)
	Sfx.play("hydra_warn", 0.1, -6.0, 1.2)
	return true


func _wander() -> Vector2i:
	var options: Array[Vector2i] = []
	for dir in DIRS:
		if dir != -heading and _can_enter(cell + dir):
			options.append(cell + dir)
	if options.is_empty():
		return cell - heading
	return options.pick_random()


func _passable(target: Vector2i) -> bool:
	return level.boss != null and level.boss.in_territory(target) and super(target)


func _build_visual() -> Node3D:
	if _mesh == null:
		var box := OriginBoss.box_mesh()
		var horn := BlockMesh.prism(0.1, 0.0, 0.34, 4)
		_mesh = BlockMesh.merge([
			[0, box, Vector3(0, 0, 0.08), Vector3(0.5, 0.42, 0.5)],
			[0, box, Vector3(0, 0, -0.24), Vector3(0.64, 0.26, 0.16)],
			[1, box, Vector3(0, 0.22, 0.08), Vector3(0.12, 0.06, 0.52)],
			[1, horn, Vector3(-0.24, 0, -0.44), Vector3.ONE, Vector3(-PI * 0.5, 0, 0)],
			[1, horn, Vector3(0.24, 0, -0.44), Vector3.ONE, Vector3(-PI * 0.5, 0, 0)],
		], [OriginBoss.dark_material(), null])
	var root := Node3D.new()
	_light = HydraHead._glow(HydraHead.CALM_COLOR)
	var body := MeshInstance3D.new()
	body.mesh = _mesh
	body.set_surface_override_material(1, _light)
	root.add_child(body)
	# Cuelga del enemigo y no del cuerpo, que gira y tiembla.
	_lane = MeshInstance3D.new()
	_lane.mesh = OriginBoss.box_mesh()
	_lane.set_surface_override_material(0, OriginBoss.beam_material(Color(Biter.MARK_COLOR, 0.5)))
	_lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lane.visible = false
	add_child(_lane)
	return root


func _add_debris(debris: EnemyDebris, center: Vector3) -> void:
	OriginBoss.shatter(debris, center, _light)


func _animate(delta: float) -> void:
	_time += delta
	var shake := 0.04 if state == State.WARN else 0.0
	_visual.position.x = sin(_time * 70.0) * shake
	_visual.position.z = cos(_time * 61.0) * shake
	if heading != Vector2i.ZERO:
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-heading.x, -heading.y), minf(1.0, delta * 12.0))
	var color := HydraHead.CALM_COLOR
	if state == State.STUN:
		color = HydraHead.STUCK_COLOR
	elif state != State.WANDER:
		color = HydraHead.ATTACK_COLOR
	HydraHead._tint(_light, color, delta)
