class_name FloorHole
extends Node3D
## Baldosa agrietada por un plantador (ver Planter y Level.crack_floor).
##
## El suelo del tablero es una malla fusionada (TerrainBuilder), así que para
## moverla el nodo lleva su propia copia de la baldosa encima de la original;
## solo se ve mientras tiembla.
##
## Fases:
## - CRACKING (CRACK_TIME s, o lo que diga set_crack_time): la baldosa vibra un poco con el pisotón
##   (VIBRATE_TIME s) y aparecen grietas oscuras que se van extendiendo; los
##   últimos SHAKE_TIME segundos tiembla con más fuerza y suelta polvo. La
##   casilla se sigue pudiendo pisar.
## - OPEN (OPEN_TIME s): la baldosa se rompe como un muro agrietado
##   (BreakableWall): se parte en PIECES_PER_SIDE² pedazos que saltan, dan
##   vueltas y caen al pozo negro que deja, entre una nube de polvo. La
##   casilla es vacío: el cubo que entre se cae (Level la quita de las
##   casillas pisables mientras tanto).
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
## Vibración del pisotón: duración y desplazamiento máximo (se va apagando).
const VIBRATE_TIME := 0.5
const VIBRATE_AMOUNT := 0.014
## Temblor antes de hundirse.
const SHAKE_AMOUNT := 0.022
## Pedazos al romperse: rejilla, gravedad, cuánto saltan (velocidad hacia
## arriba), cuándo empiezan a encoger y cuándo desaparecen.
const PIECES_PER_SIDE := 3
const PIECE_GRAVITY := 14.0
const PIECE_JUMP_MIN := 1.6
const PIECE_JUMP_MAX := 3.2
const PIECE_SHRINK_START := 0.45
const PIECE_LIFETIME := 0.9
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
## Mallas de la baldosa entera y de sus pedazos por bloque y tinte:
## "bloque|tinte" -> { "tile": ArrayMesh, "pieces": Array[ArrayMesh] }.
static var _tile_meshes := {}

## Quién la ha agrietado (para limitar cuántas tiene cada plantador).
var source: Node = null
## No suena al romperse (ver Level.crack_floor).
var silent := false
var phase := Phase.CRACKING

var _crack_time := CRACK_TIME
var _open_time := OPEN_TIME
var _time_left := CRACK_TIME
var _vibrate_left := VIBRATE_TIME
var _meshes: Dictionary
var _turns := 0
## Copia de la baldosa (con las grietas encima) que se mueve al temblar.
var _tile: Node3D
var _tile_mesh: MeshInstance3D
var _cracks: MeshInstance3D
## Pedazos que caen:
## { "node": MeshInstance3D, "vel": Vector3, "spin": Vector3, "size": float }.
var _pieces: Array[Dictionary] = []
var _pieces_root: Node3D
var _piece_age := 0.0
var _crack_mat: StandardMaterial3D
var _pit: MeshInstance3D
## Polvillo que suelta mientras tiembla.
var _dust: CPUParticles3D


## `block` y `tint` son los de la baldosa del suelo y `turns` los cuartos de
## vuelta de su cara de arriba (ver Level._add_multimesh).
static func create(variant: int, block: String, tint: Color, turns: int) -> FloorHole:
	_ensure_resources()
	var hole := FloorHole.new()
	hole._meshes = _meshes_for(block, tint)
	hole._turns = turns
	hole._crack_mat = StandardMaterial3D.new()
	hole._crack_mat.albedo_texture = _crack_textures[variant % CRACK_VARIANTS]
	hole._crack_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hole._crack_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hole._crack_mat.albedo_color = Color(1, 1, 1, 0)
	return hole


## Texturas de las grietas (también las pinta CrumbleRock).
static func prepare_cracks() -> void:
	_ensure_resources()


static func crack_textures() -> Array[ImageTexture]:
	return _crack_textures


## Deja hecho lo que se comparte entre las baldosas de ese tipo.
static func prepare(block: String, tint: Color) -> void:
	_ensure_resources()
	_meshes_for(block, tint)


func _ready() -> void:
	_tile = Node3D.new()
	_tile.rotation.y = _turns * PI * 0.5
	add_child(_tile)
	_tile_mesh = MeshInstance3D.new()
	_tile_mesh.mesh = _meshes["tile"]
	# Un pelo por encima de la original para taparla.
	_tile_mesh.position.y = -Level.FLOOR_THICKNESS * 0.5 + 0.002
	_tile_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tile.add_child(_tile_mesh)
	_cracks = MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE * TILE
	_cracks.mesh = quad
	_cracks.material_override = _crack_mat
	_cracks.position.y = 0.006
	_cracks.rotation.y = randi_range(0, 3) * PI * 0.5
	_cracks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tile.add_child(_cracks)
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


## Cambia lo que tarda en hundirse. Solo antes del primer update().
func set_crack_time(seconds: float) -> void:
	_crack_time = seconds
	_time_left = seconds


## Cambia lo que está abierto el pozo. Solo antes de que se abra.
func set_open_time(seconds: float) -> void:
	_open_time = seconds


## Ha llegado el momento de hundirse pero hay alguien encima: espera un poco.
func hold() -> void:
	_time_left = maxf(_time_left, 0.15)


func update(delta: float) -> Event:
	_time_left -= delta
	if not _pieces.is_empty():
		_update_pieces(delta)
	match phase:
		Phase.CRACKING:
			var k := clampf(1.0 - _time_left / _crack_time, 0.0, 1.0)
			_crack_mat.albedo_color.a = minf(1.0, k * 1.6)
			_cracks.scale = Vector3.ONE * lerpf(0.55, 1.0, minf(1.0, k * 1.3))
			_vibrate_left = maxf(_vibrate_left - delta, 0.0)
			var shaking := _time_left <= SHAKE_TIME
			_dust.emitting = shaking
			var amount := 0.0
			if shaking:
				amount = SHAKE_AMOUNT
			elif _vibrate_left > 0.0:
				amount = VIBRATE_AMOUNT * _vibrate_left / VIBRATE_TIME
			_tile_mesh.visible = amount > 0.0
			if amount > 0.0:
				var angle := randf() * TAU
				_tile.position = Vector3(cos(angle) * amount, randf() * amount * 0.5,
					sin(angle) * amount)
			else:
				_tile.position = Vector3.ZERO
			if _time_left <= 0.0:
				_open()
				return Event.OPENED
		Phase.OPEN:
			var k := clampf((_open_time - _time_left) / PIT_GROW_TIME, 0.0, 1.0)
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
	_time_left = _open_time
	_dust.emitting = false
	_tile.visible = false
	_pit.visible = true
	_pit.scale = Vector3.ONE * 0.4
	_shatter()
	# Nube de polvo al desmoronarse (cuelga del tablero: dura más que el pozo
	# si se cierra pronto).
	var burst := _make_dust(36, 0.9, true)
	burst.position = position + Vector3(0, 0.05, 0)
	get_parent().add_child(burst)
	burst.emitting = true
	burst.finished.connect(burst.queue_free)


## La baldosa se parte en pedazos (con su trozo de textura y las grietas por
## encima) que saltan, dan vueltas y caen al pozo; al final encogen hasta
## desaparecer. Cada pedazo apunta a un sitio al azar dentro del pozo para no
## caer encima de las baldosas vecinas.
func _shatter() -> void:
	_pieces_root = Node3D.new()
	_pieces_root.rotation.y = _turns * PI * 0.5
	add_child(_pieces_root)
	var pieces: Array = _meshes["pieces"]
	var step := TILE / PIECES_PER_SIDE
	var crack_tex := _crack_mat.albedo_texture
	for iz in PIECES_PER_SIDE:
		for ix in PIECES_PER_SIDE:
			var local := Vector3((ix + 0.5) * step - TILE * 0.5, -Level.FLOOR_THICKNESS * 0.5,
				(iz + 0.5) * step - TILE * 0.5)
			var piece := MeshInstance3D.new()
			piece.mesh = pieces[iz * PIECES_PER_SIDE + ix]
			piece.position = local
			var size := randf_range(0.82, 0.97)
			piece.scale = Vector3.ONE * size
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_pieces_root.add_child(piece)
			if crack_tex:
				piece.add_child(_piece_cracks(ix, iz, step))
			var jump := randf_range(PIECE_JUMP_MIN, PIECE_JUMP_MAX)
			# Tiempo hasta volver a la altura del suelo.
			var air := 2.0 * jump / PIECE_GRAVITY
			var target := Vector3(randf_range(-0.3, 0.3), 0.0, randf_range(-0.3, 0.3)) * TILE
			var vel := (target - Vector3(local.x, 0.0, local.z)) / air * randf_range(0.4, 0.9)
			vel.y = jump
			var spin := Vector3(randf_range(-9, 9), randf_range(-4, 4), randf_range(-9, 9))
			_pieces.append({"node": piece, "vel": vel, "spin": spin, "size": size})
	_piece_age = 0.0


## Grietas encima de un pedazo: su trozo de la textura de grietas.
func _piece_cracks(ix: int, iz: int, step: float) -> MeshInstance3D:
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE * step
	var mat := _crack_mat.duplicate() as StandardMaterial3D
	mat.albedo_color.a = 1.0
	# Las grietas iban giradas respecto a la baldosa: se gira la cuadrícula.
	var turns := posmod(roundi(_cracks.rotation.y / (PI * 0.5)), 4)
	var basis := Basis(Vector3.UP, turns * PI * 0.5)
	var center := basis.inverse() * Vector3((ix + 0.5) / PIECES_PER_SIDE - 0.5, 0,
		(iz + 0.5) / PIECES_PER_SIDE - 0.5)
	mat.uv1_scale = Vector3.ONE / PIECES_PER_SIDE
	mat.uv1_offset = Vector3(center.x + 0.5 - 0.5 / PIECES_PER_SIDE,
		center.z + 0.5 - 0.5 / PIECES_PER_SIDE, 0)
	var decal := MeshInstance3D.new()
	decal.mesh = quad
	decal.material_override = mat
	decal.rotation.y = turns * PI * 0.5
	decal.position.y = Level.FLOOR_THICKNESS * 0.5 + 0.004
	decal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return decal


func _update_pieces(delta: float) -> void:
	_piece_age += delta
	var shrink := clampf((_piece_age - PIECE_SHRINK_START) / (PIECE_LIFETIME - PIECE_SHRINK_START),
		0.0, 1.0)
	for piece in _pieces:
		var node: MeshInstance3D = piece["node"]
		var vel: Vector3 = piece["vel"]
		vel.y -= PIECE_GRAVITY * delta
		piece["vel"] = vel
		node.position += vel * delta
		node.rotation += piece["spin"] * delta
		node.scale = Vector3.ONE * maxf(piece["size"] * (1.0 - shrink), 0.01)
	if _piece_age >= PIECE_LIFETIME:
		_pieces_root.queue_free()
		_pieces.clear()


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


## Malla de la baldosa entera y de cada pedazo (con su trozo de la textura de
## arriba; fila a fila, de -z a +z y de -x a +x).
static func _meshes_for(block: String, tint: Color) -> Dictionary:
	var key := "%s|%s" % [block, tint.to_html()]
	if _tile_meshes.has(key):
		return _tile_meshes[key]
	var size := Vector3(TILE, Level.FLOOR_THICKNESS, TILE)
	var tile := BlockCatalog.make_mesh(block, size, tint)
	var step := TILE / PIECES_PER_SIDE
	var base := BlockCatalog.make_mesh(block, Vector3(step, Level.FLOOR_THICKNESS, step), tint)
	var top_arrays := base.surface_get_arrays(0)
	var side_arrays := base.surface_get_arrays(1)
	var pieces: Array[ArrayMesh] = []
	for iz in PIECES_PER_SIDE:
		for ix in PIECES_PER_SIDE:
			var arrays := top_arrays.duplicate()
			var uvs := PackedVector2Array(top_arrays[Mesh.ARRAY_TEX_UV])
			for i in uvs.size():
				uvs[i] = (uvs[i] + Vector2(ix, iz)) / PIECES_PER_SIDE
			arrays[Mesh.ARRAY_TEX_UV] = uvs
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(0, base.surface_get_material(0))
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, side_arrays)
			mesh.surface_set_material(1, base.surface_get_material(1))
			pieces.append(mesh)
	var meshes := {"tile": tile, "pieces": pieces}
	_tile_meshes[key] = meshes
	return meshes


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
