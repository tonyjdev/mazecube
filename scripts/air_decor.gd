class_name AirDecor
extends MultiMeshInstance3D
## Decorado sin función: nieve, lluvia, hojas, arena al viento, motas, esporas, chispas,
## ceniza, pájaros y nubes (campo "decor" del nivel, ver Levels.decor_for): una lista de
## { "kind", "count" (opcional), "wind" (opcional, Vector2 en unidades por segundo) }.
##
## Cada tipo es una sola llamada de dibujo de figuras opacas y sin luz. Las mueve
## la tarjeta gráfica: dan vueltas dentro de una caja que acompaña a la cámara, así que
## siempre hay las mismas en pantalla sea como sea de grande el nivel.

## "box": caja por la que se mueven, "y": altura de su centro, "fall": velocidad de
## caída (negativa = sube), "piece": tamaño, "sway": vaivén, "tumble": si dan vueltas
## de campana, "turn": si giran, "whirl": si van en grupos que hacen remolinos, "colors": cada pieza, un tono entre los dos.
const KINDS := {
	"snow": {"count": 60, "box": Vector3(26, 7, 20), "y": 2.9, "fall": 0.9, "piece": Vector3.ONE * 0.065,
		"sway": 0.35, "colors": [Color(0.97, 0.99, 1.0), Color(0.97, 0.99, 1.0)]},
	# Lluvia: gotas largas y finas que caen deprisa; "rain_light", la de antes de la
	# tormenta (nivel 124).
	"rain": {"count": 240, "box": Vector3(26, 9, 20), "y": 3.6, "fall": 11.0, "wind": Vector2(0.9, 0.3),
		"piece": Vector3(0.022, 0.55, 0.022), "sway": 0.0, "turn": 0.0,
		"colors": [Color(0.72, 0.80, 0.90), Color(0.56, 0.64, 0.78)]},
	"rain_light": {"like": "rain", "count": 90, "fall": 8.5},
	"leaves": {"count": 20, "box": Vector3(32, 6, 22), "y": 2.4, "fall": 0.55, "wind": Vector2(0.7, 0.2),
		"piece": Vector3(0.21, 0.03, 0.14), "sway": 0.6, "tumble": 1.0,
		"colors": [Color(0.42, 0.68, 0.24), Color(0.90, 0.72, 0.28)]},
	"sand": {"count": 60, "box": Vector3(36, 1.8, 22), "y": 0.95, "fall": 0.0, "wind": Vector2(5.5, 0.0),
		"piece": Vector3(0.62, 0.03, 0.045), "sway": 0.0, "turn": 0.0, "whirl": 1.0,
		"colors": [Color(0.92, 0.74, 0.46), Color(0.60, 0.42, 0.22)]},
	"motes": {"count": 24, "box": Vector3(32, 3.6, 22), "y": 1.7, "fall": -0.16, "piece": Vector3.ONE * 0.09,
		"sway": 0.5, "colors": [Color(0.86, 0.70, 1.0), Color(1.0, 0.92, 1.0)]},
	"spores": {"count": 24, "box": Vector3(32, 4.0, 22), "y": 1.6, "fall": -0.28, "piece": Vector3.ONE * 0.10,
		"sway": 0.6, "colors": [Color(0.72, 0.30, 0.68), Color(0.50, 0.36, 0.62)]},
	"embers": {"count": 32, "box": Vector3(32, 4.6, 22), "y": 1.7, "fall": -1.0, "piece": Vector3.ONE * 0.085,
		"sway": 0.4, "colors": [Color(1.0, 0.46, 0.12), Color(1.0, 0.76, 0.28)]},
	"ash": {"count": 26, "box": Vector3(32, 6, 22), "y": 2.4, "fall": 0.45, "wind": Vector2(0.35, 0.1),
		"piece": Vector3(0.13, 0.025, 0.10), "sway": 0.5, "tumble": 0.6,
		"colors": [Color(0.62, 0.58, 0.58), Color(0.42, 0.39, 0.40)]},
	"energy": {"count": 22, "box": Vector3(32, 3.6, 22), "y": 1.6, "fall": -0.4, "piece": Vector3.ONE * 0.085,
		"sway": 0.25, "colors": [Color(0.36, 0.86, 1.0), Color(0.78, 0.97, 1.0)]},
	# En las mazmorras, la oscuridad se pinta encima: solo se ven cerca de las antorchas.
	"dust": {"count": 34, "box": Vector3(30, 3.0, 20), "y": 1.5, "fall": -0.07, "piece": Vector3.ONE * 0.055,
		"sway": 0.6, "colors": [Color(0.80, 0.70, 0.52), Color(0.60, 0.55, 0.50)]},
	# Las nubes van por debajo de las islas, en tonos cercanos al del fondo para que no
	# parezcan suelo (el juego aclara los colores, menos el del fondo).
	"clouds": {"count": 11, "box": Vector3(62, 3.0, 40), "y": -6.5, "fall": 0.0, "wind": Vector2(0.35, 0.0),
		"piece": Vector3.ONE * 1.9, "sway": 0.0, "turn": 0.0, "colors": [Color(0.22, 0.19, 0.142), Color(0.26, 0.226, 0.172)]},
	"snow_clouds": {"like": "clouds", "colors": [Color(0.25, 0.255, 0.275), Color(0.29, 0.295, 0.32)]},
	"dark_clouds": {"like": "clouds", "colors": [Color(0.19, 0.14, 0.18), Color(0.215, 0.16, 0.21)]},
	"storm_clouds": {"like": "clouds", "colors": [Color(0.20, 0.21, 0.25), Color(0.24, 0.25, 0.30)]},
	"smoke": {"like": "clouds", "colors": [Color(0.215, 0.14, 0.105), Color(0.245, 0.155, 0.11)]},
	# Bandadas: "y" es la altura a la que vuelan.
	"birds": {"count": 4, "y": 3.0, "colors": [Color(0.95, 0.96, 0.98), Color(0.95, 0.96, 0.98)]},
	"birds_below": {"count": 4, "y": -2.6, "colors": [Color(0.80, 0.78, 0.74), Color(0.80, 0.78, 0.74)]},
}

const SHADER := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform vec3 center;
uniform vec3 box;
uniform vec3 drift;
uniform vec3 piece;
uniform float sway;
uniform float tumble;
uniform float spin;
uniform float whirl;
uniform vec3 color_a : source_color;
uniform vec3 color_b : source_color;
varying vec3 tone;
// Remolinos: cada grupo de 6 frena un poco, da una o dos vueltas en WHIRL segundos y sigue.
const float WHIRL = 2.4;
const float BRAKE = 0.75;
void vertex() {
	float id = float(INSTANCE_ID);
	vec3 dice = fract(sin(vec3(id * 12.9898, id * 78.233, id * 37.719) + 1.3) * 43758.5453);
	float pace = 0.7 + 0.6 * dice.z;
	vec3 at = dice * box;
	float time = TIME;
	vec2 loop_at = vec2(0.0);
	vec2 heading = vec2(1.0, 0.0);
	float lift = 0.0;
	if (whirl > 0.0) {
		float team = floor(id / 6.0);
		vec3 luck = fract(sin(vec3(team * 31.71, team * 17.13, team * 53.97) + 2.1) * 43758.5453);
		pace = 0.8 + 0.4 * luck.y;
		at = vec3(luck.x * box.x + (dice.x - 0.5) * 2.4, dice.y * box.y, luck.z * box.z + (dice.z - 0.5) * 1.5);
		float lap = 3.8 + 1.4 * luck.y;
		// Entran una detrás de otra.
		float clock = TIME + luck.x * lap + dice.x * 0.5;
		float rounds = floor(clock / lap);
		float p = min((clock - rounds * lap) / WHIRL, 1.0);
		time -= BRAKE * WHIRL * (rounds * 0.5 + p * 0.5 - sin(p * TAU) / (2.0 * TAU));
		float laps = mod(team, 2.0) + 1.0;
		float hand = mod(team, 4.0) < 2.0 ? 1.0 : -1.0;
		float angle = TAU * laps * smoothstep(0.0, 1.0, p);
		float rate = TAU * laps * 6.0 * p * (1.0 - p) / WHIRL;
		float radius = 0.55 + 0.6 * dice.y;
		loop_at = radius * vec2(sin(angle), hand * (1.0 - cos(angle)));
		// Cada raya apunta hacia donde va.
		heading = normalize(vec2(drift.x * pace * (1.0 - BRAKE * 0.5 * (1.0 - cos(p * TAU))) + radius * rate * cos(angle),
			hand * radius * rate * sin(angle)) + vec2(0.001, 0.0));
		lift = 0.5 * sin(p * PI);
	}
	at += drift * time * pace;
	at.x += sway * sin(TIME * 0.7 * pace + id);
	vec3 low = center - box * 0.5;
	at = low + mod(at - low, box);
	// Nace y desaparece pequeño, sin aparecer de golpe.
	vec3 way = (at - low) / box;
	vec3 edge = smoothstep(vec3(0.0), vec3(0.12, 0.12, 0.05), way) * smoothstep(vec3(1.0), vec3(0.88, 0.85, 0.95), way);
	float size = (0.7 + 0.6 * dice.x) * edge.x * edge.z * (drift.y == 0.0 ? 1.0 : edge.y);
	tone = mix(color_a, color_b, dice.y) * (NORMAL.y > 0.5 ? 1.0 : 0.86);
	VERTEX *= piece;
	float roll = (TIME * 1.7 * pace + id) * tumble;
	VERTEX.yz = mat2(vec2(cos(roll), sin(roll)), vec2(-sin(roll), cos(roll))) * VERTEX.yz;
	float turn = (TIME * pace + id) * spin;
	VERTEX.xz = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xz;
	VERTEX.x *= 1.0 - 0.5 * lift;
	VERTEX.xz = mat2(heading, vec2(-heading.y, heading.x)) * VERTEX.xz;
	VERTEX = VERTEX * size + at + vec3(loop_at.x, lift, loop_at.y);
}
void fragment() { ALBEDO = tone; }
"""

## Una bandada que cruza en diagonal y tarda en volver. Baten las alas despacio.
const BIRD_SHADER := """
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
uniform vec3 center;
uniform vec3 color_a : source_color;
uniform float phase;
uniform float flap;
const vec2 GO = vec2(0.9285, -0.3714);
const float LAP = 74.0;
const float WIDE = 18.0;
varying vec3 tone;
void vertex() {
	float id = float(INSTANCE_ID);
	float row = ceil(id * 0.5);
	float side = mod(id, 2.0) * 2.0 - 1.0;
	tone = color_a * (abs(VERTEX.x) > 0.36 ? 0.1 : 1.0);
	VERTEX.y += abs(VERTEX.x) * 0.75 * sin(TIME * flap + id * 1.7);
	vec2 across = vec2(-GO.y, GO.x);
	float along_c = dot(center.xz, GO);
	float across_c = dot(center.xz, across);
	float along = along_c + mod(TIME * 3.2 + phase - along_c, LAP) - LAP * 0.5 - row * 1.25;
	float beside = across_c + mod(phase * 5.3 - across_c, WIDE) - WIDE * 0.5 + side * row * 1.15;
	// El morro (-Z) hacia donde van.
	vec2 flat_at = -VERTEX.z * GO + VERTEX.x * across + GO * along + across * beside;
	VERTEX = vec3(flat_at.x, VERTEX.y + center.y + 0.25 * sin(TIME * 0.6 + id), flat_at.y);
}
void fragment() { ALBEDO = tone; }
"""

static var _shaders := {}
static var _cloud: ArrayMesh
static var _bird: ArrayMesh

var _material := ShaderMaterial.new()
var _height := 0.0


func _init(settings: Dictionary) -> void:
	var kind: Dictionary = KINDS[settings["kind"]]
	if kind.has("like"):
		kind = (KINDS[kind["like"]] as Dictionary).merged(kind, true)
	var birds: bool = not kind.has("box")
	_height = kind["y"]
	_material.shader = _shader(BIRD_SHADER if birds else SHADER)
	_material.set_shader_parameter("color_a", kind["colors"][0])
	if birds:
		_material.set_shader_parameter("phase", settings.get("phase", 20.0))
		_material.set_shader_parameter("flap", kind.get("flap", 7.0))
	else:
		var wind: Vector2 = settings.get("wind", kind.get("wind", Vector2.ZERO))
		_material.set_shader_parameter("color_b", kind["colors"][1])
		_material.set_shader_parameter("box", kind["box"])
		_material.set_shader_parameter("drift", Vector3(wind.x, -kind["fall"], wind.y))
		_material.set_shader_parameter("piece", kind["piece"])
		_material.set_shader_parameter("sway", kind["sway"])
		_material.set_shader_parameter("tumble", kind.get("tumble", 0.0))
		_material.set_shader_parameter("whirl", kind.get("whirl", 0.0))
		_material.set_shader_parameter("spin", kind.get("turn", 1.0))
	var pieces := MultiMesh.new()
	pieces.transform_format = MultiMesh.TRANSFORM_3D
	pieces.mesh = _bird_mesh() if birds else _cloud_mesh() if _height < -3.0 else BlockMesh.box()
	pieces.instance_count = settings.get("count", kind["count"])
	for i in pieces.instance_count:
		pieces.set_instance_transform(i, Transform3D.IDENTITY)
	multimesh = pieces
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -4096.0, Vector3.ONE * 8192.0)
	add_to_group("decor")


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	# Punto al que mira la cámara: en el suelo o, si va por debajo, a su altura.
	var ahead := -camera.global_basis.z
	var foot := camera.global_position
	if ahead.y < -0.1:
		foot += ahead * ((foot.y - minf(_height, 0.0)) / -ahead.y)
	_material.set_shader_parameter("center", Vector3(foot.x, _height, foot.z))


static func _shader(code: String) -> Shader:
	if not _shaders.has(code):
		var shader := Shader.new()
		shader.code = code
		_shaders[code] = shader
	return _shaders[code]


static func _cloud_mesh() -> ArrayMesh:
	if _cloud == null:
		var box := BlockMesh.box()
		_cloud = BlockMesh.merge([
			[0, box, Vector3(0, 0, 0), Vector3(2.0, 0.55, 1.1)],
			[0, box, Vector3(-0.35, 0.32, -0.08), Vector3(0.95, 0.5, 0.75)],
			[0, box, Vector3(0.45, 0.24, 0.1), Vector3(0.7, 0.4, 0.6)],
			[0, box, Vector3(1.05, -0.06, 0.12), Vector3(0.6, 0.36, 0.7)],
			[0, box, Vector3(-1.1, -0.08, 0.05), Vector3(0.6, 0.34, 0.65)]], [null])
	return _cloud


static func _bird_mesh() -> ArrayMesh:
	if _bird == null:
		var box := BlockMesh.box()
		_bird = BlockMesh.merge([
			[0, box, Vector3(0, 0, 0), Vector3(0.09, 0.08, 0.26)],
			[0, box, Vector3(-0.19, 0, -0.01), Vector3(0.34, 0.025, 0.13), Vector3(0, 0.3, 0)],
			[0, box, Vector3(0.19, 0, -0.01), Vector3(0.34, 0.025, 0.13), Vector3(0, -0.3, 0)],
			[0, box, Vector3(-0.45, 0, 0.12), Vector3(0.28, 0.02, 0.08), Vector3(0, 0.65, 0)],
			[0, box, Vector3(0.45, 0, 0.12), Vector3(0.28, 0.02, 0.08), Vector3(0, -0.65, 0)]], [null])
	return _bird
