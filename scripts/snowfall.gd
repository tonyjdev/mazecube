class_name Snowfall
extends MultiMeshInstance3D
## Nieve que cae despacio (campo "snowfall" del nivel: {"count": copos, "wind":
## Vector2 en unidades por segundo}). Solo decora.
##
## Son unos pocos cubitos en una sola llamada de dibujo. Los mueve la tarjeta
## gráfica: cada copo da vueltas dentro de una caja que acompaña a la cámara, así
## que siempre hay los mismos en pantalla sea como sea de grande el nivel.

const BOX := Vector3(26, 7, 20)
const FALL := 0.9
const FLAKE := 0.065

const SHADER := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform vec3 center;
uniform vec3 box;
uniform vec3 drift;
uniform float flake;
void vertex() {
	float id = float(INSTANCE_ID);
	vec3 dice = fract(sin(vec3(id * 12.9898, id * 78.233, id * 37.719) + 1.3) * 43758.5453);
	float pace = 0.7 + 0.6 * dice.z;
	vec3 at = dice * box + drift * TIME * pace;
	at.x += 0.35 * sin(TIME * 0.7 * pace + id);
	vec3 low = center - box * 0.5;
	at = low + mod(at - low, box);
	// Nace y desaparece pequeño, sin aparecer de golpe.
	float way = (at.y - low.y) / box.y;
	float size = flake * (0.7 + 0.6 * dice.x) * smoothstep(0.0, 0.12, way) * smoothstep(1.0, 0.85, way);
	float turn = TIME * pace + id;
	VERTEX.xz = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xz;
	VERTEX = VERTEX * size + at;
}
void fragment() { ALBEDO = vec3(0.97, 0.99, 1.0); }
"""

static var _shader: Shader

var _material: ShaderMaterial


func _init(settings: Dictionary) -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	_material = ShaderMaterial.new()
	_material.shader = _shader
	var wind: Vector2 = settings.get("wind", Vector2.ZERO)
	_material.set_shader_parameter("box", BOX)
	_material.set_shader_parameter("drift", Vector3(wind.x, -FALL, wind.y))
	_material.set_shader_parameter("flake", FLAKE)
	var flakes := MultiMesh.new()
	flakes.transform_format = MultiMesh.TRANSFORM_3D
	flakes.mesh = BlockMesh.box()
	flakes.instance_count = settings.get("count", 60)
	for i in flakes.instance_count:
		flakes.set_instance_transform(i, Transform3D.IDENTITY)
	multimesh = flakes
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -4096.0, Vector3.ONE * 8192.0)
	add_to_group("snowfall")


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	# Punto del suelo al que mira la cámara.
	var ahead := -camera.global_basis.z
	var foot := camera.global_position
	if ahead.y < -0.1:
		foot += ahead * (foot.y / -ahead.y)
	_material.set_shader_parameter("center", Vector3(foot.x, BOX.y * 0.5 - 0.6, foot.z))
