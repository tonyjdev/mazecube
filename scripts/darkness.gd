class_name Darkness
extends MeshInstance3D
## La oscuridad de un nivel (campo "dark") y las luces que la rompen: la
## antorcha que lleva el cubo, las de los muros, las que se pueden coger, la
## salida y la meta. A los enemigos no se les ve a oscuras; solo a los jefes, apenas.
##
## No usa luces reales, que en el móvil se suman una a una. La luz se reparte por
## casillas (los muros la paran y dobla las esquinas) en una textura muy pequeña,
## de un punto por casilla, y un solo rectángulo del tamaño de la pantalla
## oscurece lo ya pintado según el punto del suelo que tiene detrás. Cuesta lo
## mismo con una antorcha que con veinte.
##
## "dark": {"ambient": luz que queda sin ninguna antorcha (0-1), "areas": [Rect2i,
## ...], "outside": luz fuera de ellas (1, de día; menos, penumbra)}. Sin "areas",
## todo el nivel está a oscuras.

const AMBIENT := 0.0
## Se pinta encima de todo menos de las llamas.
const PRIORITY := 126
## Alcance en casillas, andando, de cada luz. La del cubo depende de los usos que
## le quedan a su antorcha; la primera es la de no llevar ninguna.
const HELD_RADIUS: Array[float] = [2.1, 3.6, 4.6, 5.6]
const HELD_POWER: Array[float] = [0.42, 0.85, 0.95, 1.0]
const WALL_RADIUS := 5.2
const ITEM_RADIUS := 2.4
const MARK_RADIUS := 2.6
const MARK_POWER := 0.55
const BOSS_POWER := 0.38
const BOSS_RANGE := 11
## Veces por segundo que se mira dónde está el jefe.
const ENEMY_RATE := 8.0
## Lo deprisa que cada casilla llega a su luz (por segundo).
const EASE := 7.0
const STEPS := [[1, 0, 1.0], [-1, 0, 1.0], [0, 1, 1.0], [0, -1, 1.0],
	[1, 1, 1.414], [1, -1, 1.414], [-1, 1, 1.414], [-1, -1, 1.414]]
## Lo que se aclara un muro junto al suelo iluminado.
const WALL_SHARE := 0.92

## Se pinta encima de todo, multiplicando. `light`: R, luz cálida; G, fría; B, la
## que hay sin antorchas.
const SHADER := """
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D light : filter_linear, repeat_disable;
uniform vec2 grid;
uniform float ambient;
uniform float sway;
varying vec3 ray;
void vertex() {
	vec4 far = INV_PROJECTION_MATRIX * vec4(VERTEX.xy, 0.5, 1.0);
	ray = (INV_VIEW_MATRIX * vec4(far.xyz / far.w, 0.0)).xyz;
	POSITION = vec4(VERTEX.xy, 0.5, 1.0);
}
void fragment() {
	vec3 at = CAMERA_POSITION_WORLD + ray * ((0.3 - CAMERA_POSITION_WORLD.y) / ray.y);
	vec2 uv = (at.xz + 1.5) / grid;
	// Fuera del mapa no llega la luz del borde (los niveles a oscuras por zonas sí se ven).
	vec3 l = texture(light, uv).rgb;
	// Más contraste: la penumbra cae antes a negro y el centro sigue claro.
	l.r = smoothstep(0.10, 0.80, l.r);
	l.rg *= step(0.0, uv.x) * step(0.0, uv.y) * step(uv.x, 1.0) * step(uv.y, 1.0);
	vec3 color = vec3(0.55, 0.72, 1.0) * max(ambient, l.g) + vec3(1.12, 0.82, 0.50) * l.r * sway;
	ALBEDO = min(mix(color, vec3(1.0), l.b), vec3(1.0));
}
"""

static var _shader: Shader

var level: Level

var _width := 0
var _height := 0
var _open: PackedByteArray = []
var _fixed: PackedFloat32Array = []
var _cool_fixed: PackedFloat32Array = []
## Luz a la que va cada casilla y la que tiene ahora.
var _warm_goal: PackedFloat32Array = []
var _cool_goal: PackedFloat32Array = []
var _warm: PackedFloat32Array = []
var _cool: PackedFloat32Array = []
var _bytes: PackedByteArray = []
var _moving := {}
var _image: Image
var _texture: ImageTexture
var _material: ShaderMaterial
var _time := 0.0
var _enemy_wait := 0.0
## Lo último que se calculó: si cambia, se repite.
var _fixed_key := ""
var _held_key := []
var _held: Dictionary = {}


func _init(target: Level, settings: Dictionary) -> void:
	level = target
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	_material = ShaderMaterial.new()
	_material.shader = _shader
	_material.render_priority = PRIORITY
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	mesh = quad
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Cubre la pantalla entera esté donde esté la cámara.
	extra_cull_margin = 16384.0
	# Un marco de una casilla alrededor del mapa.
	var grid := level.get_grid_size() + Vector2i(2, 2)
	_width = grid.x
	_height = grid.y
	for list in ["_fixed", "_cool_fixed", "_warm_goal", "_cool_goal", "_warm", "_cool"]:
		var values: PackedFloat32Array = []
		values.resize(_width * _height)
		set(list, values)
	_open.resize(_width * _height)
	_bytes.resize(_width * _height * 3)
	var areas: Array = settings.get("areas", [])
	if not areas.is_empty():
		for z in _height:
			for x in _width:
				var cell := Vector2i(x - 1, z - 1)
				if not areas.any(func(area: Rect2i) -> bool: return area.has_point(cell)):
					_bytes[(z * _width + x) * 3 + 2] = int(255 * clampf(settings.get("outside", 1.0), 0.0, 1.0))
	var daylight := Gateway.daylight_of(level.gates)
	for cell: Vector2i in daylight:
		if _index(cell) >= 0:
			_bytes[_index(cell) * 3 + 2] = int(255 * float(daylight[cell]))
	_image = Image.create_from_data(_width, _height, false, Image.FORMAT_RGB8, _bytes)
	_texture = ImageTexture.create_from_image(_image)
	_material.set_shader_parameter("light", _texture)
	_material.set_shader_parameter("grid", Vector2(grid))
	_material.set_shader_parameter("ambient", float(settings.get("ambient", AMBIENT)))
	_material.set_shader_parameter("sway", 1.0)


func _process(delta: float) -> void:
	_time += delta
	# Se mece despacio, como la llama.
	_material.set_shader_parameter("sway", 1.0 + 0.025 * sin(_time * 4.1) + 0.015 * sin(_time * 6.7))
	var changed := _update_fixed()
	changed = _update_held() or changed
	_enemy_wait -= delta
	if _enemy_wait <= 0.0 or changed:
		_enemy_wait = 1.0 / ENEMY_RATE
		_update_goals()
	_ease(delta)


## Luz (0-1) que tiene ahora una casilla.
func light_at(cell: Vector2i) -> float:
	var i := _index(cell)
	return 1.0 if i < 0 else clampf(maxf(_warm[i], _cool[i]) + _bytes[i * 3 + 2] / 255.0, 0.0, 1.0)


func _index(cell: Vector2i) -> int:
	if cell.x < -1 or cell.y < -1 or cell.x >= _width - 1 or cell.y >= _height - 1:
		return -1
	return (cell.y + 1) * _width + cell.x + 1


## Las que no se mueven. Solo se repite si se enciende o se coge una, se abre una
## puerta, se rompe un muro o se activa una casilla de inicio.
func _update_fixed() -> bool:
	var key := "%d %d %d %s" % [level._doors.size(), level._breakables.size(), level.torch_version, level.active_checkpoint]
	if key == _fixed_key:
		return false
	_fixed_key = key
	for z in _height:
		for x in _width:
			_open[z * _width + x] = int(not level.blocks_light(Vector2i(x - 1, z - 1)))
	_fixed.fill(0.0)
	_cool_fixed.fill(0.0)
	for source: Array in level.torch_lights():
		_merge(_fixed, _spread(source[0], source[1], 1.0))
	for cell: Vector2i in [level.start_cell, level.goal_cell, level.active_checkpoint]:
		_merge(_cool_fixed, _spread(cell, MARK_RADIUS, MARK_POWER))
	_held_key = []
	return true


## La del cubo. Va a la casilla hacia la que rueda, para no ir por detrás.
func _update_held() -> bool:
	var cube := level.cube
	if cube == null:
		return false
	var alive := cube.is_alive() and not cube.is_teleporting()
	var key := [cube.roll_target(), cube.torch_uses, alive]
	if key == _held_key:
		return false
	_held_key = key
	_held = _spread(key[0], HELD_RADIUS[key[1]], HELD_POWER[key[1]]) if alive else {}
	return true


func _update_goals() -> void:
	var warm := _fixed.duplicate()
	var cool := _cool_fixed.duplicate()
	# Sin antorcha, el cubo da un poco de luz fría.
	var cube := level.cube
	if cube:
		_merge(warm if cube.torch_uses > 0 else cool, _held)
		for enemy in level._enemies:
			if not enemy is Boss or not enemy.visible or enemy.cell.distance_squared_to(cube.cell) > BOSS_RANGE * BOSS_RANGE:
				continue
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					var i := _index(enemy.cell + Vector2i(dx, dz))
					if i >= 0:
						cool[i] = maxf(cool[i], BOSS_POWER if dx == 0 and dz == 0 else BOSS_POWER * 0.35)
	for i in warm.size():
		if warm[i] != _warm_goal[i] or cool[i] != _cool_goal[i]:
			_moving[i] = true
	_warm_goal = warm
	_cool_goal = cool


## Acerca cada casilla a su luz y sube la textura si algo ha cambiado.
func _ease(delta: float) -> void:
	if _moving.is_empty():
		return
	var k := minf(1.0, delta * EASE)
	for i: int in _moving.keys():
		var warm := _warm_goal[i] - _warm[i]
		var cool := _cool_goal[i] - _cool[i]
		if absf(warm) < 0.004 and absf(cool) < 0.004:
			_warm[i] = _warm_goal[i]
			_cool[i] = _cool_goal[i]
			_moving.erase(i)
		else:
			_warm[i] += warm * k
			_cool[i] += cool * k
		_bytes[i * 3] = int(_warm[i] * 255.0)
		_bytes[i * 3 + 1] = int(_cool[i] * 255.0)
	_image.set_data(_width, _height, false, Image.FORMAT_RGB8, _bytes)
	_texture.update(_image)


func _merge(into: PackedFloat32Array, light: Dictionary) -> void:
	for i: int in light:
		into[i] = maxf(into[i], light[i])


## Luz que llega a cada casilla (índice -> 0-1) desde `origin`, según los pasos
## que hay que dar: no atraviesa los muros, pero los aclara.
func _spread(origin: Vector2i, radius: float, power: float) -> Dictionary:
	var result := {}
	var first := _index(origin)
	if first < 0:
		return result
	var steps := {first: 0.0}
	var queue: PackedInt32Array = [first]
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		var here: float = steps[i]
		for step: Array in STEPS:
			var far: float = here + step[2]
			var n: int = i + step[0] + step[1] * _width
			if far >= radius or n < 0 or n >= _open.size() or far >= steps.get(n, INF):
				continue
			# En diagonal, solo si no hay que cortar una esquina.
			if step[2] > 1.0 and (_open[i + step[0]] == 0 or _open[i + step[1] * _width] == 0):
				continue
			if _open[n] == 1:
				steps[n] = far
				queue.append(n)
	for i: int in steps:
		var k: float = 1.0 - steps[i] / radius
		var value := power * k * k * (3.0 - 2.0 * k)
		# Cerca de la luz se ve todo bien: solo cae hacia el borde.
		value = minf(power, value * 1.2)
		result[i] = maxf(result.get(i, 0.0), value)
		for step: Array in STEPS:
			var n: int = i + step[0] + step[1] * _width
			if n >= 0 and n < _open.size() and _open[n] == 0:
				result[n] = maxf(result.get(n, 0.0), value * WALL_SHARE)
	# Los hacheros son altos: en pantalla, su remate cae sobre la casilla de detrás.
	for cell: Vector2i in level._wall_torches:
		var i := _index(cell)
		var behind := i - _width
		if result.has(i) and _open[behind] == 0:
			result[behind] = maxf(result.get(behind, 0.0), result[i])
	return result
