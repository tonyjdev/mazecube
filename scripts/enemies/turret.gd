class_name Turret
extends Enemy
## Torreta móvil: un prisma hexagonal de metal con un cañón láser en lo alto.
##
## Deambula por los pasillos como el perseguidor cuando no ve al cubo (sigue
## el pasillo, elige al azar en los cruces y solo da media vuelta en un
## callejón sin salida). Cada vez que se para en una casilla mira en las
## cuatro direcciones: si el cubo está en su misma fila o columna, a RANGE
## casillas o menos y sin nada en medio que pare un láser (muros, puertas,
## barrotes cerrados, muros destructibles) ni la entrada de la tienda, se queda quieta, gira el cañón
## hacia él y avisa durante AIM_TIME segundos (las luces parpadean y pita).
## Entonces dispara un láser en esa dirección, que recorre RANGE casillas (o
## hasta chocar con algo) y mata al cubo si lo toca. La dirección se fija al
## empezar el aviso: si el cubo se aparta a tiempo, falla. Después sigue
## deambulando y no vuelve a apuntar hasta pasados COOLDOWN segundos.
##
## Su cuerpo también mata al cubo si lo toca, como el de los demás enemigos.

const WANDER_STEP_TIME := 0.62
const RANGE := 4
const AIM_TIME := 0.8
const AIM_BLINKS := 4
const AFTER_SHOT_TIME := 0.35
const COOLDOWN := 2.5
const BODY_RADIUS := 0.3
const BODY_HEIGHT := 0.3
const BODY_COLOR := Color(0.36, 0.42, 0.52)
const TOP_COLOR := Color(0.24, 0.27, 0.33)
const LIGHT_COLOR := Color(1.0, 0.1, 0.06)
const LIGHT_OFF_COLOR := Color(0.2, 0.04, 0.04)
const BARREL_RADIUS := 0.05
const BARREL_LENGTH := 0.3
## Altura a la que flota la base sobre el suelo y cuánto sube y baja.
const HOVER := 0.04
const HOVER_AMPLITUDE := 0.015
const HOVER_SPEED := 5.0
## Velocidad (rad/s) a la que gira la cabeza para apuntar.
const AIM_TURN_SPEED := 14.0
## Pedazos en los que se rompe al destruirlo (ver _add_debris).
const DEBRIS_PIECES := 12

enum State { ROAM, AIM, FIRED }

static var _body_mesh: CylinderMesh
static var _top_mesh: CylinderMesh
static var _barrel_mesh: CylinderMesh
static var _lens_mesh: SphereMesh
static var _chunk_mesh: CylinderMesh
static var _body_mat: StandardMaterial3D
static var _top_mat: StandardMaterial3D

var _state := State.ROAM
var _state_left := 0.0
var _cooldown_left := 0.0
var _aim_dir := Vector2i.ZERO
var _time := 0.0
var _rng := RandomNumberGenerator.new()
var _head: Node3D
var _light_mat: StandardMaterial3D
var _lights_on := true


func _init() -> void:
	lethal = true
	step_time = WANDER_STEP_TIME
	float_height = HOVER + BODY_HEIGHT * 0.5
	_rng.randomize()


func on_cube_died() -> void:
	if _state == State.AIM:
		_state = State.ROAM
		_set_lights(true)
	_cooldown_left = COOLDOWN


func _process(delta: float) -> void:
	if level != null and not is_appearing() and not level.are_enemies_frozen():
		_update_attack(delta)
	super(delta)


func _update_attack(delta: float) -> void:
	_cooldown_left -= delta
	if _state == State.ROAM:
		return
	_state_left -= delta
	if _state == State.AIM:
		# Parpadeo: AIM_BLINKS apagados y encendidos, con un pitido al
		# volver a encenderse.
		var phase := int((1.0 - _state_left / AIM_TIME) * AIM_BLINKS * 2.0)
		var on := phase % 2 == 1
		if on and not _lights_on:
			var volume := level.sound_volume(cell, Level.LASER_SOUND_RADIUS, Level.LASER_SOUND_FALLOFF)
			if not is_nan(volume):
				Sfx.play("laser_beep", 0.0, volume)
		_set_lights(on)
		if _state_left <= 0.0:
			_fire()
	elif _state_left <= 0.0:
		_state = State.ROAM
		_cooldown_left = COOLDOWN


func _fire() -> void:
	_set_lights(true)
	_state = State.FIRED
	_state_left = AFTER_SHOT_TIME
	var dir := Vector2(_aim_dir)
	var muzzle := 0.12 + BARREL_LENGTH
	# El láser se apaga antes de entrar en la zona de la tienda.
	var reach := 0
	while reach < RANGE and not level.is_shop_zone(cell + _aim_dir * (reach + 1)):
		reach += 1
	level.fire_laser(board_position() + dir * muzzle, dir, reach + 0.5 - muzzle, self)
	var volume := level.sound_volume(cell, Level.LASER_SOUND_RADIUS, Level.LASER_SOUND_FALLOFF)
	if not is_nan(volume):
		Sfx.play("laser", 0.06, volume)


func _choose_next() -> Vector2i:
	if _state != State.ROAM:
		return cell
	if _cooldown_left <= 0.0:
		var dir := _sight_direction()
		if dir != Vector2i.ZERO:
			_aim_dir = dir
			_state = State.AIM
			_state_left = AIM_TIME
			_set_lights(false)
			return cell
	return _wander()


## Dirección (de las cuatro) en la que ve al cubo, o ZERO si no lo ve.
func _sight_direction() -> Vector2i:
	if cube == null or not cube.is_alive() or cube.is_finished:
		return Vector2i.ZERO
	var targets := [cube.cell, cube.roll_target()]
	for dir in DIRS:
		for k in range(1, RANGE + 1):
			var c := cell + dir * k
			if level.laser_blocked(c) or level.is_shop_zone(c):
				break
			if targets.has(c):
				return dir
	return Vector2i.ZERO


## Sigue el pasillo; en los cruces elige al azar, y solo da media vuelta si
## no le queda otra.
func _wander() -> Vector2i:
	var options: Array[Vector2i] = []
	for dir in DIRS:
		if dir != -heading and _can_enter(cell + dir):
			options.append(cell + dir)
	if options.is_empty():
		return cell - heading if heading != Vector2i.ZERO and _can_enter(cell - heading) else cell
	return options[_rng.randi_range(0, options.size() - 1)]


func _set_lights(on: bool) -> void:
	_lights_on = on
	if _light_mat:
		_light_mat.albedo_color = LIGHT_COLOR if on else LIGHT_OFF_COLOR
		_light_mat.emission = _light_mat.albedo_color
		_light_mat.emission_energy_multiplier = 2.0 if on else 0.2


func _dissolve_color() -> Color:
	return BODY_COLOR.lightened(0.4)


func _build_visual() -> Node3D:
	_init_shared()
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = _body_mesh
	body.set_surface_override_material(0, _body_mat)
	root.add_child(body)
	var top := MeshInstance3D.new()
	top.mesh = _top_mesh
	top.set_surface_override_material(0, _top_mat)
	top.position.y = BODY_HEIGHT * 0.5 + 0.02
	root.add_child(top)
	# Cabeza: el cañón y su luz, a la altura de los láseres de los cañones
	# (LaserCannon.HEIGHT sobre el suelo), apuntando a -Z local.
	_head = Node3D.new()
	_head.position.y = LaserCannon.HEIGHT - float_height
	root.add_child(_head)
	var barrel := MeshInstance3D.new()
	barrel.mesh = _barrel_mesh
	barrel.set_surface_override_material(0, _top_mat)
	barrel.rotation.x = PI * 0.5
	barrel.position.z = -(0.12 + BARREL_LENGTH * 0.5)
	_head.add_child(barrel)
	_light_mat = _make_material(LIGHT_COLOR, 2.0)
	for side: float in [-1.0, 1.0]:
		var lens := MeshInstance3D.new()
		lens.mesh = _lens_mesh
		lens.set_surface_override_material(0, _light_mat)
		lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lens.position = Vector3(side * 0.13, 0.0, -BODY_RADIUS * 0.8)
		_head.add_child(lens)
	_set_lights(true)
	return root


## Máquina: se rompe en trozos hexagonales de metal con un sonido de cristal
## y metal.
func _add_debris(debris: EnemyDebris, center: Vector3) -> void:
	_burst(debris, _chunk_mesh, _body_mat, center, DEBRIS_PIECES, 0.6, 1.0, 0.1,
		BODY_RADIUS * 0.4, 1.8, 3.8, false)


func _animate(delta: float) -> void:
	_time += delta
	_visual.position.y = float_height + sin(_time * HOVER_SPEED) * HOVER_AMPLITUDE
	var look := Vector2(_aim_dir) if _state != State.ROAM else Vector2(heading)
	if look.length() > 0.01:
		var target_yaw := atan2(-look.x, -look.y)
		_head.rotation.y = lerp_angle(_head.rotation.y, target_yaw, minf(1.0, delta * AIM_TURN_SPEED))


static func _init_shared() -> void:
	if _body_mesh:
		return
	_body_mat = _make_material(BODY_COLOR)
	_body_mat.metallic = 0.6
	_body_mat.roughness = 0.35
	_top_mat = _make_material(TOP_COLOR)
	_top_mat.metallic = 0.7
	_top_mat.roughness = 0.3
	_body_mesh = _hex(BODY_RADIUS, BODY_RADIUS, BODY_HEIGHT)
	_top_mesh = _hex(BODY_RADIUS * 0.62, BODY_RADIUS * 0.8, 0.06)
	_chunk_mesh = _hex(0.1, 0.1, 0.06)
	_barrel_mesh = CylinderMesh.new()
	_barrel_mesh.top_radius = BARREL_RADIUS
	_barrel_mesh.bottom_radius = BARREL_RADIUS
	_barrel_mesh.height = BARREL_LENGTH
	_barrel_mesh.radial_segments = 8
	_barrel_mesh.rings = 1
	_lens_mesh = SphereMesh.new()
	_lens_mesh.radius = 0.04
	_lens_mesh.height = 0.08
	_lens_mesh.radial_segments = 8
	_lens_mesh.rings = 4


## Prisma (o tronco) hexagonal.
static func _hex(top: float, bottom: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 6
	mesh.rings = 1
	return mesh
