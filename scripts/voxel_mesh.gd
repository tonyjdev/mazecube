class_name VoxelMesh
extends RefCounted
## Construye en una sola malla el decorado de bloques de la introducción (ver
## Intro) y le pone el material de la corrupción: cada bloque lleva cuándo le
## llega (`arrival`), y al subir el parámetro `front` se vuelve morado, con un
## borde magenta por donde avanza. Todo se pinta con una llamada de dibujo.
##
## La luz se calcula en el shader, sin luces reales: se ve igual en Mobile y en
## Compatibility.

## Bloque normal o púa que crece al llegar la corrupción.
enum Kind { BLOCK, SPIKE }

const NORMALS: Array[Vector3i] = [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.UP, Vector3i.DOWN,
	Vector3i.BACK, Vector3i.FORWARD]
## Oscurecimiento de las esquinas según los bloques que las tapan (0 a 3).
const CORNER_SHADE := [1.0, 0.82, 0.68, 0.56]

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

uniform float front = -100.0;
// Por dónde va la limpieza (ver Ending): deshace la corrupción por donde pasa.
uniform float heal = -10000.0;
// Lo que tarda un bloque en cambiar, en las unidades de `arrival`.
uniform float spread = 0.1;
uniform vec3 light_dir = vec3(0.5, 0.65, 0.6);
uniform float brightness = 1.0;
// Sombra cuadrada que pasa por delante: centro, medio lado e intensidad.
uniform vec4 shade_box = vec4(0.0, 0.0, 1.0, 0.0);
uniform vec3 fog_color = vec3(0.0);
uniform vec2 fog_range = vec2(1000.0, 2000.0);

varying float reached;
varying float healed;
varying float dice;
varying vec3 world_normal;
varying vec3 world_pos;

void vertex() {
	reached = (front - CUSTOM0.x) / spread;
	healed = (heal - CUSTOM0.x) / spread;
	dice = CUSTOM0.y;
	vec3 base = vec3(UV, UV2.x);
	if (UV2.y > 0.5) {
		VERTEX = mix(base, VERTEX, smoothstep(0.3, 2.5, reached));
	}
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float light = 0.55 + 0.75 * max(dot(world_normal, normalize(light_dir)), 0.0);
	vec2 d = abs(world_pos.xy - shade_box.xy) - shade_box.z;
	light *= 1.0 - shade_box.w * (1.0 - smoothstep(-1.5, 1.5, max(d.x, d.y)));
	light *= COLOR.a;
	vec3 color = pow(COLOR.rgb, vec3(2.0)) * light;
	float clean = smoothstep(0.0, 0.6, healed);
	float turned = smoothstep(0.0, 0.6, reached) * (1.0 - clean);
	// Morado y no negro, y con algo del color de antes: se tiene que ver que el
	// bloque sigue ahí, sobre todo contra el espacio.
	vec3 dark = mix(vec3(0.050, 0.012, 0.080), vec3(0.105, 0.020, 0.135), dice) * (0.35 + light) + color * 0.10;
	color = mix(color, dark, turned) * brightness;
	// El borde que avanza y unos pocos bloques que se quedan encendidos.
	vec3 magenta = vec3(1.0, 0.03, 0.55);
	color += magenta * turned * exp(-max(reached, 0.0) * 1.9) * 1.1;
	float ember = step(0.93, dice) * (0.45 + 0.25 * sin(TIME * 3.0 + dice * 400.0));
	color += magenta * turned * ember;
	// Un borde de luz cálida por donde se limpia.
	color += vec3(1.0, 0.85, 0.45) * clean * exp(-max(healed, 0.0) * 1.9) * 0.9;
	color = mix(color, pow(fog_color, vec3(2.2)), smoothstep(fog_range.x, fog_range.y, -VERTEX.z));
	// Compatibility pinta en sRGB; Mobile, en lineal.
	ALBEDO = OUTPUT_IS_SRGB ? pow(color, vec3(1.0 / 2.2)) : color;
}
"""

static var _shader: Shader

var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _uvs := PackedVector2Array()
var _uvs2 := PackedVector2Array()
var _custom := PackedFloat32Array()
var _indices := PackedInt32Array()


static func make_material() -> ShaderMaterial:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	return mat


## Bloques de lado 1 en una rejilla: `cells` es casilla -> color. Los de alfa 0
## cuentan como macizos, pero no se dibujan. Solo se ponen las caras a la vista.
## `arrival` recibe la casilla y dice cuándo le llega la corrupción.
func add_cells(cells: Dictionary, arrival: Callable, rng: RandomNumberGenerator) -> void:
	for cell: Vector3i in cells:
		var color: Color = cells[cell]
		if color.a <= 0.0:
			continue
		var data := Vector2(INF, 0.0)
		for n in NORMALS:
			if cells.has(cell + n):
				continue
			if data.x == INF:
				data = Vector2(arrival.call(cell), rng.randf())
			var u := Vector3i(n.y, n.z, n.x)
			var v := Vector3i(Vector3(n).cross(Vector3(u)))
			var shades := PackedFloat32Array()
			for corner: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)]:
				var side_u := cells.has(cell + n + u * corner.x)
				var side_v := cells.has(cell + n + v * corner.y)
				var both := cells.has(cell + n + u * corner.x + v * corner.y)
				shades.append(CORNER_SHADE[3 if side_u and side_v else int(side_u) + int(side_v) + int(both)])
			_add_face(Vector3(cell), Vector3.ONE, Vector3(n), Vector3(u), Vector3(v), color, shades, data,
				Vector3.ZERO, Kind.BLOCK)


## Caja suelta. Las púas y las nubes crecen o se encogen hacia `base`.
func add_box(center: Vector3, size: Vector3, color: Color, arrival: float, dice: float,
		kind := Kind.BLOCK, base := Vector3.ZERO) -> void:
	for n in NORMALS:
		var u := Vector3(n.y, n.z, n.x)
		_add_face(center, size, Vector3(n), u, Vector3(n).cross(u), color,
			PackedFloat32Array([1.0, 1.0, 1.0, 1.0]), Vector2(arrival, dice), base, kind)


func _add_face(center: Vector3, size: Vector3, n: Vector3, u: Vector3, v: Vector3, color: Color,
		shades: PackedFloat32Array, data: Vector2, base: Vector3, kind: Kind) -> void:
	var first := _vertices.size()
	var corners: Array[Vector3] = [n - u - v, n + u - v, n + u + v, n - u + v]
	for i in 4:
		_vertices.append(center + corners[i] * 0.5 * size)
		_normals.append(n)
		_colors.append(Color(color, shades[i]))
		_uvs.append(Vector2(base.x, base.y))
		_uvs2.append(Vector2(base.z, kind))
		_custom.append_array([data.x, data.y, 0.0, 0.0])
	# La diagonal se elige para que la sombra de las esquinas no haga picos.
	var order := [0, 2, 1, 0, 3, 2] if shades[0] + shades[2] >= shades[1] + shades[3] else [1, 3, 2, 1, 0, 3]
	for i: int in order:
		_indices.append(first + i)


func build(material: Material) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_TEX_UV2] = _uvs2
	arrays[Mesh.ARRAY_CUSTOM0] = _custom
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
		Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
