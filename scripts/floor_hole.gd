class_name FloorHole
extends Node3D
## Baldosa agrietada por un plantador (ver Planter y Level.crack_floor).
##
## Fases:
## - CRACKING (CRACK_TIME s): aparecen grietas oscuras sobre la baldosa que
##   se van extendiendo; los últimos SHAKE_TIME segundos tiemblan y sueltan
##   polvo. La casilla se sigue pudiendo pisar.
## - OPEN (OPEN_TIME s): la baldosa se desmorona en una nube de polvo y deja
##   un pozo negro. La casilla es vacío: el cubo que entre se cae (Level la
##   quita de las casillas pisables mientras tanto).
## - CLOSING (CLOSE_TIME s): el pozo se cierra desde los bordes. Al acabar,
##   la casilla vuelve a ser suelo y el nodo desaparece.
##
## Level llama a update() en cada fotograma y mira lo que devuelve para
## cambiar la casilla (OPENED al hundirse, CLOSED al taparse). Si al acabar
## las grietas hay un enemigo encima, Level espera (hold()) antes de abrirlo.
## El origen del nodo es el centro de la casilla a ras de suelo.

enum Phase { CRACKING, OPEN, CLOSING }
enum Event { NONE, OPENED, CLOSED }

const CRACK_TIME := 2.6
const SHAKE_TIME := 0.7
const OPEN_TIME := 6.0
const CLOSE_TIME := 0.6
const PIT_GROW_TIME := 0.15
const DUST_COLOR := Color(0.5, 0.43, 0.35)
const TILE := 0.96
const TEXTURE_SIZE := 96
const CRACK_VARIANTS := 3

static var _crack_textures: Array[ImageTexture] = []
static var _pit_material: StandardMaterial3D
static var _dust_material: StandardMaterial3D
static var _dust_mesh: BoxMesh

## Quién la ha agrietado (para limitar cuántas tiene cada plantador).
var source: Node = null
var phase := Phase.CRACKING

var _time_left := CRACK_TIME
var _cracks: MeshInstance3D
var _crack_mat: StandardMaterial3D
var _pit: MeshInstance3D
## Polvillo que suelta mientras tiembla.
var _dust: CPUParticles3D


static func create(variant: int) -> FloorHole:
	_ensure_resources()
	var hole := FloorHole.new()
	hole._crack_mat = StandardMaterial3D.new()
	hole._crack_mat.albedo_texture = _crack_textures[variant % CRACK_VARIANTS]
	hole._crack_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hole._crack_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hole._crack_mat.albedo_color = Color(1, 1, 1, 0)
	return hole


func _ready() -> void:
	_cracks = MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE * TILE
	_cracks.mesh = quad
	_cracks.material_override = _crack_mat
	_cracks.position.y = 0.004
	_cracks.rotation.y = randi_range(0, 3) * PI * 0.5
	_cracks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cracks)
	_pit = MeshInstance3D.new()
	var pit_quad := PlaneMesh.new()
	pit_quad.size = Vector2.ONE * TILE
	_pit.mesh = pit_quad
	_pit.material_override = _pit_material
	_pit.position.y = 0.003
	_pit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pit.visible = false
	add_child(_pit)
	_dust = _make_dust(10, 0.7, false)
	add_child(_dust)


## Ha llegado el momento de hundirse pero hay alguien encima: espera un poco.
func hold() -> void:
	_time_left = maxf(_time_left, 0.15)


func update(delta: float) -> Event:
	_time_left -= delta
	match phase:
		Phase.CRACKING:
			var k := clampf(1.0 - _time_left / CRACK_TIME, 0.0, 1.0)
			_crack_mat.albedo_color.a = minf(1.0, k * 1.6)
			_cracks.scale = Vector3.ONE * lerpf(0.55, 1.0, minf(1.0, k * 1.3))
			var shaking := _time_left <= SHAKE_TIME
			_dust.emitting = shaking
			if shaking:
				var angle := randf() * TAU
				_cracks.position = Vector3(cos(angle) * 0.012, 0.004, sin(angle) * 0.012)
			if _time_left <= 0.0:
				_open()
				return Event.OPENED
		Phase.OPEN:
			var k := clampf((OPEN_TIME - _time_left) / PIT_GROW_TIME, 0.0, 1.0)
			_pit.scale = Vector3.ONE * lerpf(0.4, 1.0, k)
			if _time_left <= 0.0:
				phase = Phase.CLOSING
				_time_left = CLOSE_TIME
		Phase.CLOSING:
			var k := clampf(_time_left / CLOSE_TIME, 0.0, 1.0)
			_pit.scale = Vector3(k, 1.0, k)
			if _time_left <= 0.0:
				queue_free()
				return Event.CLOSED
	return Event.NONE


func _open() -> void:
	phase = Phase.OPEN
	_time_left = OPEN_TIME
	_dust.emitting = false
	_cracks.visible = false
	_pit.visible = true
	_pit.scale = Vector3.ONE * 0.4
	# Nube de polvo al desmoronarse (cuelga del tablero: dura más que el pozo
	# si se cierra pronto).
	var burst := _make_dust(28, 0.9, true)
	burst.position = position + Vector3(0, 0.05, 0)
	get_parent().add_child(burst)
	burst.emitting = true
	burst.finished.connect(burst.queue_free)


## Partículas de polvo: cuadraditos de tierra que suben un poco y caen.
func _make_dust(amount: int, lifetime: float, one_shot: bool) -> CPUParticles3D:
	var dust := CPUParticles3D.new()
	dust.one_shot = one_shot
	dust.explosiveness = 0.9 if one_shot else 0.0
	dust.amount = amount
	dust.lifetime = lifetime
	dust.local_coords = false
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(TILE * 0.4, 0.01, TILE * 0.4)
	dust.direction = Vector3.UP
	dust.spread = 35.0
	dust.initial_velocity_min = 0.4 if one_shot else 0.15
	dust.initial_velocity_max = 1.6 if one_shot else 0.5
	dust.gravity = Vector3(0.0, -3.0, 0.0)
	dust.scale_amount_min = 0.6
	dust.scale_amount_max = 1.4
	var fade := Gradient.new()
	fade.set_color(0, DUST_COLOR)
	fade.set_color(fade.get_point_count() - 1, Color(DUST_COLOR, 0.0))
	dust.color_ramp = fade
	dust.mesh = _dust_mesh
	dust.material_override = _dust_material
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.emitting = false
	dust.position.y = 0.03
	return dust


static func _ensure_resources() -> void:
	if _pit_material:
		return
	_pit_material = StandardMaterial3D.new()
	_pit_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pit_material.albedo_texture = ImageTexture.create_from_image(_make_pit_image())
	_dust_material = StandardMaterial3D.new()
	_dust_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dust_material.vertex_color_use_as_albedo = true
	_dust_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_dust_mesh = BoxMesh.new()
	_dust_mesh.size = Vector3.ONE * 0.035
	var rng := RandomNumberGenerator.new()
	for i in CRACK_VARIANTS:
		rng.seed = 7919 * (i + 1)
		_crack_textures.append(ImageTexture.create_from_image(_make_crack_image(rng)))


## Pozo: negro en el centro y algo más claro (tierra oscura) junto al borde.
static func _make_pit_image() -> Image:
	var n := TEXTURE_SIZE
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var rim := Color(0.16, 0.12, 0.09)
	for y in n:
		for x in n:
			var u := absf((x + 0.5) / n * 2.0 - 1.0)
			var v := absf((y + 0.5) / n * 2.0 - 1.0)
			var edge := maxf(u, v)
			var t := smoothstep(0.55, 1.0, edge)
			img.set_pixel(x, y, Color.BLACK.lerp(rim, t))
	return img


## Grietas: líneas quebradas oscuras que salen del centro hacia los bordes,
## con alguna rama, sobre fondo transparente.
static func _make_crack_image(rng: RandomNumberGenerator) -> Image:
	var n := TEXTURE_SIZE
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var center := Vector2(n, n) * 0.5 + Vector2(rng.randf_range(-6, 6), rng.randf_range(-6, 6))
	var arms := rng.randi_range(5, 7)
	for a in arms:
		var angle := TAU * a / arms + rng.randf_range(-0.3, 0.3)
		_crack_line(img, rng, center, angle, n * rng.randf_range(0.42, 0.62), 2.2)
	return img


static func _crack_line(img: Image, rng: RandomNumberGenerator, from: Vector2, angle: float,
		length: float, width: float) -> void:
	var p := from
	var travelled := 0.0
	while travelled < length:
		angle += rng.randf_range(-0.45, 0.45)
		var step := rng.randf_range(4.0, 8.0)
		var q := p + Vector2(cos(angle), sin(angle)) * step
		_stroke(img, p, q, maxf(width * (1.0 - travelled / length), 0.8))
		if width > 1.2 and rng.randf() < 0.18:
			_crack_line(img, rng, q, angle + rng.randf_range(-1.1, 1.1), (length - travelled) * 0.5,
				width * 0.55)
		p = q
		travelled += step


static func _stroke(img: Image, a: Vector2, b: Vector2, width: float) -> void:
	var n := img.get_width()
	var steps := int(a.distance_to(b) * 2.0) + 1
	for i in steps + 1:
		var c := a.lerp(b, float(i) / steps)
		var r := int(ceil(width))
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var x := int(c.x) + dx
				var y := int(c.y) + dy
				if x < 0 or y < 0 or x >= n or y >= n:
					continue
				var d := Vector2(dx, dy).length()
				if d > width:
					continue
				var alpha := clampf(width - d + 0.5, 0.0, 1.0) * 0.92
				var old := img.get_pixel(x, y)
				if alpha > old.a:
					img.set_pixel(x, y, Color(0.08, 0.06, 0.05, alpha))
