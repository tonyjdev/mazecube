class_name OriginFinale
extends Node3D
## Final del juego (ver docs/jefe_origen.md): tras la huida de El Origen, fuera,
## la estructura acoplada se rompe y explota. Lo lanza Game al llegar a la meta
## del último nivel; emite `finished` al acabar o al tocar la pantalla para
## saltarlo.
##
## Va en el tablero del exterior (Level), ya construido y sin enemigos: El Origen
## caído en su casilla con la estructura (OriginSpire) encima, y el cubo que sale
## por la entrada. Secuencia (segundos):
## - 0-2: el cubo sale rodando; empieza a temblar.
## - 1-7: las luces se calientan y parpadean; pequeñas explosiones cada vez más
##   seguidas y trozos de lo alto que se sueltan y caen.
## - BOOM_AT: gran explosión (destello, bola de fuego, onda y todos los trozos
##   despedidos).
## - Después: humo, el cielo se aclara y, a END_AT, se acaba.
## Todo son cajas y esferas de pocas caras, sin luces reales.

signal finished

const BOOM_AT := 7.4
const END_AT := 12.5
const SKIP_AFTER := 1.0
const GRAVITY := 9.0
const HEAT_COLOR := Color(1.0, 0.42, 0.12)
const FIRE_COLOR := Color(1.0, 0.55, 0.15)
const WHITE_HOT := Color(1.0, 0.92, 0.75)
const SMOKE_COLOR := Color(0.16, 0.13, 0.17)
const DAWN := Color(0.30, 0.26, 0.38)
const CUBE_STEPS := 4
const STEP_TIME := 0.4

var level: Level
var _time := 0.0
var _done := false
var _home := Vector2i.ZERO
var _origin: OriginBoss
var _spire: OriginSpire
var _camera: Camera3D
var _previous_camera: Camera3D
var _cube: MeshInstance3D
var _cube_from := Vector3.ZERO
## Trozos sueltos: { "node", "vel", "spin", "loose" }.
var _chunks: Array[Dictionary] = []
## Destellos, bolas de fuego y humo: { "node", "mat", "age", "life", "from", "to", "rise", "color" }.
var _puffs: Array[Dictionary] = []
var _next_blast := 1.6
var _dropped := 0
var _shake := 0.0
var _flash: ColorRect
var _environment: Environment
var _sky_from := Color.BLACK
var _rng := RandomNumberGenerator.new()
var _rumble_left := 0.0
var _boomed := false

static var _sphere: SphereMesh
static var _ring: TorusMesh
static var _bit: BoxMesh


## `board`: el tablero del exterior ya construido; `home`: casilla de El Origen;
## `cube_body`: la malla del cubo (para que el que sale sea igual).
func setup(board: Level, home: Vector2i, cube_body: MeshInstance3D, environment: Environment) -> void:
	level = board
	_home = home
	_environment = environment
	_sky_from = environment.background_color
	_rng.seed = 200
	_ensure_resources()
	# El Origen caído, con todas sus partes, y la estructura acoplada.
	_origin = OriginBoss.new()
	var body_root := _origin._build_visual()
	body_root.position = Vector3(home.x, 0.0, home.y) * Level.CELL_SIZE
	add_child(body_root)
	_origin._body.position.y = Level.WALL_HEIGHT
	for stage in _origin._stages:
		stage.visible = true
	_origin._beam.visible = false
	_origin._mark.visible = false
	_spire = OriginSpire.new()
	_origin._body.add_child(_spire)
	_spire.position.y = OriginBoss.DOCK_AT
	# El cubo, en la entrada.
	_cube = MeshInstance3D.new()
	_cube.mesh = cube_body.mesh
	_cube.material_override = cube_body.material_override
	_cube_from = Vector3(home.x, 0.5, home.y + 1) * Level.CELL_SIZE
	_cube.position = _cube_from
	add_child(_cube)
	# Cámara propia, al sur y en alto, mirando a toda la estructura.
	_previous_camera = get_viewport().get_camera_3d()
	_camera = Camera3D.new()
	_camera.fov = 52.0
	add_child(_camera)
	_place_camera(0.0)
	_camera.current = true
	# Destello de pantalla.
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_flash = ColorRect.new()
	_flash.color = Color(1, 0.97, 0.9, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_flash)


static func _ensure_resources() -> void:
	if _sphere:
		return
	_sphere = SphereMesh.new()
	_sphere.radius = 0.5
	_sphere.height = 1.0
	_sphere.radial_segments = 10
	_sphere.rings = 5
	_ring = TorusMesh.new()
	_ring.inner_radius = 0.42
	_ring.outer_radius = 0.5
	_ring.rings = 24
	_ring.ring_segments = 4
	_bit = BoxMesh.new()


func _place_camera(t: float) -> void:
	# Se aleja y sube un poco a lo largo de toda la escena.
	var k := clampf(t / END_AT, 0.0, 1.0)
	var target := Vector3(_home.x, 9.5 + 1.0 * k, _home.y)
	_camera.position = Vector3(_home.x + 3.0 * k, 9.0 + 4.0 * k, _home.y + 31.0 + 5.0 * k)
	_camera.look_at(target)
	_camera.h_offset = _rng.randf_range(-1, 1) * _shake
	_camera.v_offset = _rng.randf_range(-1, 1) * _shake


func _unhandled_input(event: InputEvent) -> void:
	if _done or _time < SKIP_AFTER:
		return
	if (event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventKey) and event.is_pressed():
		get_viewport().set_input_as_handled()
		_finish()


func _process(delta: float) -> void:
	if _done:
		return
	_time += delta
	_shake = move_toward(_shake, _base_shake(), delta * 0.6)
	_place_camera(_time)
	_roll_cube()
	_update_heat(delta)
	_update_chunks(delta)
	_update_puffs(delta)
	if not _boomed and _time >= BOOM_AT:
		_boom()
	if _boomed:
		var k := clampf((_time - BOOM_AT - 1.5) / 3.5, 0.0, 1.0)
		_environment.background_color = _sky_from.lerp(DAWN, smoothstep(0.0, 1.0, k))
		_flash.color.a = maxf(_flash.color.a - delta * 1.1, 0.0)
	if _time >= END_AT:
		_finish()


## Temblor de fondo: crece hasta la explosión y se calma después.
func _base_shake() -> float:
	if _time < 0.8:
		return 0.0
	if not _boomed:
		return lerpf(0.02, 0.12, clampf(_time / BOOM_AT, 0.0, 1.0))
	return 0.0


func _roll_cube() -> void:
	var t := clampf((_time - 0.3) / STEP_TIME, 0.0, CUBE_STEPS)
	var step := floorf(t)
	var f := t - step
	if t >= CUBE_STEPS:
		step = CUBE_STEPS
		f = 0.0
	# Vuelca hacia el sur (hacia la cámara): el canto de delante hace de eje.
	_cube.position = _cube_from + Vector3(0, (sqrt(2.0) * 0.5 - 0.5) * sin(PI * f), step + f) * Level.CELL_SIZE
	_cube.rotation.x = (step + f) * PI * 0.5


func _update_heat(delta: float) -> void:
	if _boomed:
		return
	var heat := clampf((_time - 1.0) / (BOOM_AT - 1.5), 0.0, 1.0)
	_spire.overheat(heat, HEAT_COLOR)
	HydraHead._tint(_origin._light_mat, OriginBoss.SLEEP_COLOR.lerp(HEAT_COLOR, heat), delta)
	_rumble_left -= delta
	if _time > 0.8 and _rumble_left <= 0.0:
		_rumble_left = 1.1
		Sfx.play("origin_rumble", 0.05)
	# Pequeñas explosiones cada vez más seguidas.
	if _time >= _next_blast and _time < BOOM_AT - 0.3:
		_next_blast = _time + lerpf(0.85, 0.22, heat)
		_small_blast()
	# Trozos de lo alto que se sueltan.
	var drops := [3.2, 4.3, 5.0, 5.6, 6.1, 6.5]
	if _dropped < drops.size() and _time >= drops[_dropped]:
		_dropped += 1
		if _dropped == 1:
			_break_apart()
		_drop_chunk()


## Punto al azar sobre la estructura (en el tablero).
func _random_point() -> Vector3:
	var top := OriginBoss.DOCK_AT + Level.WALL_HEIGHT
	var y := _rng.randf_range(top + 1.0, top + 16.0)
	var radius := lerpf(4.6, 1.6, (y - top) / 16.0)
	var angle := _rng.randf_range(-PI * 0.9, -PI * 0.1)
	return Vector3(_home.x + cos(angle) * radius, y, _home.y - sin(angle) * radius * 0.8)


func _small_blast() -> void:
	var at := _random_point()
	_puff(at, 0.2, _rng.randf_range(1.2, 2.0), 0.45, WHITE_HOT, 0.0, true)
	_puff(at, 0.4, _rng.randf_range(1.8, 2.8), 0.7, FIRE_COLOR, 0.3, true)
	_puff(at, 0.6, 2.4, 2.2, SMOKE_COLOR, 1.2, false)
	_bits(at, 6, 4.0)
	_shake = maxf(_shake, 0.12)
	Sfx.play("finale_blast", 0.15, _rng.randf_range(-6.0, -2.0))


## Cambia la estructura por trozos sueltos (lo de El Origen también).
func _break_apart() -> void:
	for chunk in _spire.break_into_chunks():
		_add_chunk(chunk)
	for stage in _origin._stages:
		_add_chunk(stage)
	# Los de más arriba primero.
	_chunks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["node"].global_position.y > b["node"].global_position.y)


func _add_chunk(node: Node3D) -> void:
	node.reparent(self, true)
	_chunks.append({"node": node, "vel": Vector3.ZERO, "spin": Vector3.ZERO, "loose": false})


func _drop_chunk() -> void:
	for chunk in _chunks:
		if chunk["loose"] or chunk["node"].global_position.y < 9.0:
			continue
		chunk["loose"] = true
		var out: Vector3 = chunk["node"].global_position - Vector3(_home.x, chunk["node"].global_position.y, _home.y)
		chunk["vel"] = out.normalized() * _rng.randf_range(1.0, 2.0) + Vector3.UP * 1.5
		chunk["spin"] = Vector3(_rng.randf_range(-1.5, 1.5), _rng.randf_range(-1, 1), _rng.randf_range(-1.5, 1.5))
		_puff(chunk["node"].global_position, 0.3, 2.6, 0.6, FIRE_COLOR, 0.2, true)
		_bits(chunk["node"].global_position, 8, 3.0)
		Sfx.play("finale_crack", 0.1, -3.0)
		_shake = maxf(_shake, 0.2)
		return


func _boom() -> void:
	_boomed = true
	_spire.overheat(1.0, WHITE_HOT)
	var center := Vector3(_home.x, 6.0, _home.y)
	_flash.color.a = 1.0
	_shake = 0.6
	Sfx.play("finale_boom", 0.0, 2.0)
	_puff(center, 1.0, 16.0, 0.9, WHITE_HOT, 0.0, true)
	_puff(center, 2.0, 22.0, 1.6, FIRE_COLOR, 1.0, true)
	for i in 7:
		var at := center + Vector3(_rng.randf_range(-4, 4), _rng.randf_range(-3, 9), _rng.randf_range(-3, 3))
		_puff(at, 1.0, _rng.randf_range(5.0, 8.0), _rng.randf_range(1.0, 1.6), FIRE_COLOR, 0.8, true)
	for i in 9:
		var at := center + Vector3(_rng.randf_range(-6, 6), _rng.randf_range(-4, 6), _rng.randf_range(-4, 3))
		_puff(at, 2.0, _rng.randf_range(6.0, 10.0), _rng.randf_range(3.5, 5.0), SMOKE_COLOR, 2.5, false)
	# Onda por el suelo.
	var ring := MeshInstance3D.new()
	ring.mesh = _ring
	ring.position = Vector3(_home.x, Level.WALL_HEIGHT + 0.2, _home.y)
	var mat := _glow_material(WHITE_HOT)
	ring.material_override = mat
	add_child(ring)
	_puffs.append({"node": ring, "mat": mat, "age": 0.0, "life": 1.3, "from": 2.0, "to": 46.0, "rise": 0.0,
		"color": WHITE_HOT, "flat": true, "glow": true})
	# Todos los trozos salen despedidos.
	if _chunks.is_empty():
		_break_apart()
	for chunk in _chunks:
		var node: Node3D = chunk["node"]
		var out := node.global_position - center
		out.y = absf(out.y) * 0.4 + 2.0
		# Hacia los lados y hacia atrás, no contra la cámara.
		out.z = -absf(out.z) * 0.6 - 0.5
		chunk["vel"] = out.normalized() * _rng.randf_range(9.0, 16.0)
		chunk["spin"] = Vector3(_rng.randf_range(-4, 4), _rng.randf_range(-3, 3), _rng.randf_range(-4, 4))
		chunk["loose"] = true
	_bits(center, 40, 14.0)
	_cube.visible = true


func _update_chunks(delta: float) -> void:
	for chunk in _chunks:
		if not chunk["loose"]:
			continue
		var node: Node3D = chunk["node"]
		if not node.visible:
			continue
		chunk["vel"] += Vector3.DOWN * GRAVITY * delta
		node.global_position += chunk["vel"] * delta
		node.rotation += chunk["spin"] * delta
		if node.global_position.y < -6.0:
			node.visible = false


## Esfera que crece de `from` a `to` de diámetro y se apaga en `life` segundos,
## subiendo `rise`. `glow`: sin luz y sumando color (fuego); si no, humo.
func _puff(at: Vector3, from: float, to: float, life: float, color: Color, rise: float, glow: bool) -> void:
	var node := MeshInstance3D.new()
	node.mesh = _sphere
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := _glow_material(color) if glow else _smoke_material(color)
	node.material_override = mat
	node.position = at
	node.scale = Vector3.ONE * from
	add_child(node)
	_puffs.append({"node": node, "mat": mat, "age": 0.0, "life": life, "from": from, "to": to, "rise": rise,
		"color": color, "flat": false, "glow": glow})


func _update_puffs(delta: float) -> void:
	for i in range(_puffs.size() - 1, -1, -1):
		var p := _puffs[i]
		p["age"] += delta
		var k: float = p["age"] / p["life"]
		var node: MeshInstance3D = p["node"]
		if k >= 1.0:
			node.queue_free()
			_puffs.remove_at(i)
			continue
		var size := lerpf(p["from"], p["to"], 1.0 - pow(1.0 - k, 2.5))
		node.scale = Vector3(size, 0.12 if p["flat"] else size, size)
		node.position.y += p["rise"] * delta
		var color: Color = p["color"]
		color.a = (1.0 - k) * (1.0 - k) * (0.9 if p["flat"] else 1.0 if p["glow"] else 0.6)
		(p["mat"] as StandardMaterial3D).albedo_color = color


## Pedacitos negros que saltan de `at`.
func _bits(at: Vector3, amount: int, speed: float) -> void:
	var p := CPUParticles3D.new()
	p.mesh = _bit
	p.material_override = _origin._hull_mat
	p.amount = amount
	p.lifetime = 2.2
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3.DOWN * GRAVITY
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.scale_amount_min = 0.12
	p.scale_amount_max = 0.35
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = at
	add_child(p)
	p.emitting = true
	get_tree().create_timer(2.5).timeout.connect(p.queue_free)


func _glow_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = color
	return mat


func _smoke_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	return mat


func _finish() -> void:
	if _done:
		return
	_done = true
	# Queda el humo y el cielo aclarado, sin la estructura.
	_environment.background_color = DAWN
	for chunk in _chunks:
		chunk["node"].visible = false
	if not _boomed:
		_spire.visible = false
		for stage in _origin._stages:
			stage.visible = false
	_flash.color.a = 0.0
	_shake = 0.0
	_place_camera(END_AT)
	finished.emit()


func _exit_tree() -> void:
	if _origin:
		_origin.free()
	if _previous_camera and is_instance_valid(_previous_camera):
		_previous_camera.current = true
