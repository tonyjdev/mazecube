class_name WallScenery
extends RefCounted
## Muros con forma de otra cosa: árboles, arbustos, rocas y ríos en lugar de
## bloques. Solo cambia cómo se ven: en el mapa siguen siendo '#' y nada de lo que
## decide por dónde se pasa los mira.
##
## plan() elige qué casillas cambian, siempre las mismas para un mismo mapa, por
## manchas (bosquecillos, pedregales) y como mucho un par de ríos. No toca los
## muros que sujetan algo (puertas, barrotes, botones, cañones, la tienda) ni los
## de al lado. Lo alto solo se pone donde no tapa un pasillo: con la inclinación de
## la cámara, cada unidad de altura tapa media casilla de la de detrás.
##
## Todo son cubos con el color en los vértices y un solo material: en la partida se
## juntan por trozos de TerrainBuilder.CHUNK casillas, uno por llamada de dibujo.

enum {TREE, BUSH, ROCK, RIVER}

## Altura del montículo que hace de base (la del río es la del agua).
const BASE_HEIGHT := {TREE: 0.26, BUSH: 0.26, ROCK: 0.14, RIVER: -0.1}
## Suelos en los que hay figuras y bloque de sus montículos, siempre de hierba y más
## oscuro que el suelo, para que se vea que por ahí no se pasa.
const FLOORS := {"grass": "grass", "grass_flowers": "grass", "grass_dry": "grass_dry", "dirt": "grass",
	"stone": "grass", "wood_planks": "grass"}
const MOUND_TINT := Color(0.70, 0.74, 0.70)
const FOREST_SHARE := 0.60
const ROCK_SHARE := 0.64
const PATCH := 3.5
const RIVER_MIN := 5
const RIVER_MAX := 16
## Un río por cada tantas casillas de mapa, hasta MAX_RIVERS.
const RIVER_EVERY := 260
const MAX_RIVERS := 3
const BANK := 0.13
const BANK_TOP := 0.15
const WATER := Color(0.20, 0.50, 0.72)

const TRUNK := Color(0.40, 0.27, 0.17)
const LEAVES: Array[Color] = [Color(0.22, 0.44, 0.20), Color(0.29, 0.54, 0.24), Color(0.40, 0.64, 0.30)]
const LEAVES_WARM: Array[Color] = [Color(0.36, 0.46, 0.17), Color(0.47, 0.56, 0.21), Color(0.60, 0.67, 0.29)]
const STONE: Array[Color] = [Color(0.40, 0.41, 0.43), Color(0.50, 0.51, 0.52), Color(0.61, 0.61, 0.60)]
const MOSS := Color(0.36, 0.50, 0.25)
const FLOWERS: Array[Color] = [Color(0.95, 0.86, 0.45), Color(0.93, 0.93, 0.95), Color(0.88, 0.50, 0.58)]

## Agua opaca con vetas claras que corren despacio a lo largo de cada casilla.
const WATER_SHADER := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
varying vec2 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
	float wave = sin(at.x * 5.0 + at.y * 2.0 + TIME * 1.1) + sin(at.y * 6.0 - at.x * 1.7 + TIME * 0.8);
	ALBEDO = vec3(0.20, 0.50, 0.72) + vec3(0.05, 0.08, 0.08) * step(0.7, wave) + vec3(0.16, 0.14, 0.10) * step(1.65, wave);
}
"""

static var _meshes := {}
static var _material: StandardMaterial3D
static var _water: ShaderMaterial


## Casilla -> { "kind", "mesh" (clave de mesh()), "turn", "scale" }.
static func plan(level: Level) -> Dictionary:
	# La tienda sin sitio fijo se elige después y podría caer en cualquier muro.
	if level.has_shop and level._shop_config == Level.NO_CELL:
		return {}
	var rows := level.layout
	var seed_value := hash("".join(rows))
	var usable := {}
	for z in rows.size():
		for x in rows[z].length():
			var cell := Vector2i(x, z)
			if _usable(level, cell):
				usable[cell] = true
	var result := {}
	_plan_rivers(level, usable, seed_value, result)
	for cell: Vector2i in usable:
		if result.has(cell):
			continue
		var kind := -1
		if _noise(cell, seed_value) > FOREST_SHARE:
			kind = TREE
		elif _noise(cell, seed_value + 977) > ROCK_SHARE:
			kind = ROCK
		else:
			continue
		var dice := _hash(cell, seed_value + 31)
		var low := _is_open(level, cell + Vector2i.UP)
		if kind == TREE and (low or dice % 7 == 0):
			kind = BUSH
		var id := ""
		match kind:
			TREE: id = "tree%d" % (dice % 3)
			BUSH: id = "bush%d" % (dice % 3)
			ROCK: id = ("rock%d" if low else "crag%d") % (dice % 2)
		result[cell] = {"kind": kind, "mesh": id, "turn": (dice / 8) % 4 * PI * 0.5,
			"scale": 0.92 + (dice / 64) % 9 * 0.01}
	return result


## Muro corriente que no sujeta nada, con alguna casilla de paso cerca (lo que
## queda en medio de un macizo no se cambia: no se ve y solo costaría).
static func _usable(level: Level, cell: Vector2i) -> bool:
	if not level._is_plain_wall(cell) or cell == level._shop_config \
			or not FLOORS.has(level._block_at(cell, "floor")):
		return false
	for dir: Vector2i in Level.DIRECTIONS:
		var symbol := _symbol(level, cell + dir)
		if cell + dir == level._shop_config or symbol != "" and not ("#~." + "AB^" + Level.KEY_CHARS).contains(symbol) \
				and not _is_open(level, cell + dir):
			return false
		if symbol != "" and (Level.KEY_CHARS.to_upper() + Level.BAR_CHARS + Level.BAR_CHARS.to_upper()
				+ Level.BREAKABLE_CHARS + Level.BRIDGE_CHAR).contains(symbol):
			return false
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			if _is_open(level, cell + Vector2i(dx, dz)):
				return true
	return false


static func _symbol(level: Level, cell: Vector2i) -> String:
	if cell.y < 0 or cell.y >= level.layout.size() or cell.x < 0 or cell.x >= level.layout[cell.y].length():
		return ""
	return level.layout[cell.y][cell.x]


## Por la casilla se puede pasar, ahora o más tarde (puertas, barrotes...).
static func _is_open(level: Level, cell: Vector2i) -> bool:
	var symbol := _symbol(level, cell)
	return symbol != "" and not ("#" + Level.VOID_CHAR + Level.BUTTON_CHARS + Level.LASER_CHAR
		+ Level.MORTAR_CHAR + Level.COLUMN_CHAR + Level.LIGHT_CHAR + Level.RECEIVER_CHAR + Level.TORCH_WALLS).contains(symbol)


## Ríos: caminos por muros con paso a los dos lados, sin tocarse a sí mismos. Nunca
## en niveles con disparos, que parecería que deben pasar por encima del agua.
static func _plan_rivers(level: Level, usable: Dictionary, seed_value: int, result: Dictionary) -> void:
	var grid := level.get_grid_size()
	for row in level.layout:
		for symbol: String in [Level.TURRET_CHAR, Level.LASER_CHAR, Level.MORTAR_CHAR]:
			if row.contains(symbol):
				return
	var bed := {}
	for cell: Vector2i in usable:
		var sides := 0
		for dir: Vector2i in Level.DIRECTIONS:
			sides += int(_is_open(level, cell + dir))
		if sides >= 1 and cell.x > 0 and cell.y > 0 and cell.x < grid.x - 1 and cell.y < grid.y - 1:
			bed[cell] = true
	for n in clampi(grid.x * grid.y / RIVER_EVERY, 1, MAX_RIVERS):
		var best: Array[Vector2i] = []
		for start: Vector2i in bed:
			var river := _flow(bed, start, seed_value + n)
			if river.size() > best.size():
				best = river
		if best.size() < RIVER_MIN:
			return
		for cell in best:
			result[cell] = {"kind": RIVER, "mesh": "", "turn": 0.0, "scale": 1.0}
		# El siguiente, lejos de este.
		for cell in best:
			for dz in range(-3, 4):
				for dx in range(-3, 4):
					bed.erase(cell + Vector2i(dx, dz))


static func _flow(bed: Dictionary, start: Vector2i, seed_value: int) -> Array[Vector2i]:
	var river: Array[Vector2i] = [start]
	var heading := Vector2i.ZERO
	while river.size() < RIVER_MAX:
		var here := river[-1]
		var next := Level.NO_CELL
		var best := -1
		for dir: Vector2i in Level.DIRECTIONS:
			var to := here + dir
			if not bed.has(to) or river.has(to):
				continue
			var touching := 0
			for other: Vector2i in Level.DIRECTIONS:
				touching += int(river.has(to + other))
			if touching > 1:
				continue
			var score := _hash(to, seed_value) % 100 + (60 if dir == heading else 0)
			if score > best:
				best = score
				next = to
		if next == Level.NO_CELL:
			break
		heading = next - here
		river.append(next)
	return river


static func _hash(cell: Vector2i, seed_value: int) -> int:
	return hash(Vector3i(cell.x, cell.y, seed_value)) & 0x7fffffff


## Ruido suave (0-1): manchas de unas PATCH casillas.
static func _noise(cell: Vector2i, seed_value: int) -> float:
	var at := Vector2(cell) / PATCH
	var base := Vector2i(at.floor())
	var f := at - Vector2(base)
	f = f * f * (Vector2(3, 3) - 2.0 * f)
	var corner := func(x: int, y: int) -> float: return (_hash(base + Vector2i(x, y), seed_value) % 1000) / 999.0
	return lerpf(lerpf(corner.call(0, 0), corner.call(1, 0), f.x), lerpf(corner.call(0, 1), corner.call(1, 1), f.x), f.y)


static func height(item: Dictionary) -> float:
	return BASE_HEIGHT[item["kind"]]


static func transform_of(cell: Vector2i, item: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, item["turn"]).scaled(Vector3.ONE * float(item["scale"])),
		Vector3(cell.x * Level.CELL_SIZE, maxf(height(item), 0.0), cell.y * Level.CELL_SIZE))


## Orillas de una casilla de río: piedras en los lados que no siguen el cauce.
static func bank_mesh(cell: Vector2i, planned: Dictionary) -> ArrayMesh:
	var open := ""
	for dir: Vector2i in Level.DIRECTIONS:
		open += str(int(planned.has(cell + dir) and planned[cell + dir]["kind"] == RIVER))
	var id := "bank" + open
	if not _meshes.has(id):
		var parts := []
		var depth := BANK_TOP + 0.3
		for i in Level.DIRECTIONS.size():
			if open[i] == "1":
				continue
			var dir := Vector3(Level.DIRECTIONS[i].x, 0, Level.DIRECTIONS[i].y)
			var along := Vector3(absf(dir.z), 0, absf(dir.x))
			# Tres piedras desiguales por orilla.
			for k in 3:
				var rise := [0.0, -0.035, 0.02][(k + i) % 3] as float
				parts.append([dir * (0.5 - BANK * 0.5) + along * (k - 1) * 0.333 + Vector3.UP * (BANK_TOP + rise - depth * 0.5),
					along * 0.333 + dir.abs() * (BANK + 0.02 * (k % 2)) + Vector3.UP * depth, Vector3.ZERO, STONE[(k + i) % 3]])
		_meshes[id] = _bake(parts)
	return _meshes[id]


static func material() -> StandardMaterial3D:
	if _material == null:
		_material = _make_material()
	return _material


## Uno nuevo en cada llamada, para los fundidos.
static func _make_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 1.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return mat


static func water_material() -> ShaderMaterial:
	if _water == null:
		var shader := Shader.new()
		shader.code = WATER_SHADER
		_water = ShaderMaterial.new()
		_water.shader = shader
	return _water


static func water_mesh() -> ArrayMesh:
	if not _meshes.has("water"):
		_meshes["water"] = _bake([[Vector3(0, BASE_HEIGHT[RIVER] - 0.05, 0), Vector3(1, 0.1, 1), Vector3.ZERO, WATER]], true)
	return _meshes["water"]


static func mesh(id: String) -> ArrayMesh:
	if not _meshes.has(id):
		_meshes[id] = _bake(_parts(id))
	return _meshes[id]


## Cajas de cada figura: [centro, tamaño, giro, color]. El origen es el centro de
## la base. Ninguna se sale de su casilla.
static func _parts(id: String) -> Array:
	match id:
		"tree0":
			return [[Vector3(0, 0.22, 0), Vector3(0.20, 0.46, 0.20), Vector3.ZERO, TRUNK],
				[Vector3(0, 0.60, 0), Vector3(0.92, 0.42, 0.92), Vector3.ZERO, LEAVES[0]],
				[Vector3(0.03, 0.94, -0.02), Vector3(0.68, 0.36, 0.68), Vector3(0, 0.25, 0), LEAVES[1]],
				[Vector3(-0.02, 1.22, 0.02), Vector3(0.38, 0.28, 0.38), Vector3(0, 0.6, 0), LEAVES[2]]]
		"tree1":
			return [[Vector3(0, 0.28, 0), Vector3(0.17, 0.58, 0.17), Vector3.ZERO, TRUNK],
				[Vector3(0, 0.78, 0), Vector3(0.74, 0.58, 0.74), Vector3(0, 0.35, 0), LEAVES[1]],
				[Vector3(0.22, 0.62, 0.20), Vector3(0.44, 0.40, 0.44), Vector3(0, 0.1, 0), LEAVES[0]],
				[Vector3(-0.20, 1.02, -0.12), Vector3(0.42, 0.34, 0.42), Vector3(0, 0.7, 0), LEAVES[2]]]
		"tree2":
			return [[Vector3(0, 0.22, 0), Vector3(0.18, 0.46, 0.18), Vector3.ZERO, TRUNK],
				[Vector3(0, 0.66, 0), Vector3(0.80, 0.48, 0.80), Vector3(0, 0.15, 0), LEAVES_WARM[0]],
				[Vector3(-0.05, 1.00, 0.04), Vector3(0.58, 0.34, 0.58), Vector3(0, 0.5, 0), LEAVES_WARM[1]],
				[Vector3(0.06, 1.22, 0), Vector3(0.30, 0.22, 0.30), Vector3(0, 0.2, 0), LEAVES_WARM[2]]]
		"bush0", "bush1", "bush2":
			var kind := int(id[4])
			var parts := [[Vector3(-0.12, 0.18, 0.06), Vector3(0.62, 0.38, 0.62), Vector3(0, 0.2, 0), LEAVES[0]],
				[Vector3(0.20, 0.15, -0.16), Vector3(0.50, 0.32, 0.50), Vector3(0, 0.6, 0), LEAVES[1]],
				[Vector3(-0.10, 0.38, 0.02), Vector3(0.36, 0.16, 0.36), Vector3(0, 0.5, 0), LEAVES[2]]]
			for at: Vector3 in [Vector3(0.26, 0.33, -0.10), Vector3(-0.30, 0.39, 0.20), Vector3(0.02, 0.48, 0.06), Vector3(0.14, 0.33, -0.30)]:
				parts.append([at, Vector3.ONE * 0.09, Vector3(0, at.x * 9.0, 0), FLOWERS[kind]])
			return parts
		"rock0":
			return [[Vector3(-0.06, 0.24, 0.04), Vector3(0.78, 0.50, 0.72), Vector3(0.06, 0.25, 0.08), STONE[1]],
				[Vector3(0.28, 0.14, -0.24), Vector3(0.40, 0.30, 0.38), Vector3(0.1, 0.7, 0), STONE[0]],
				[Vector3(0.30, 0.10, 0.30), Vector3(0.28, 0.22, 0.28), Vector3(0, 0.4, 0.1), STONE[2]],
				[Vector3(-0.12, 0.49, 0.04), Vector3(0.46, 0.06, 0.42), Vector3(0.06, 0.25, 0.08), MOSS]]
		"rock1":
			return [[Vector3(-0.20, 0.19, -0.12), Vector3(0.50, 0.42, 0.56), Vector3(0, 0.3, 0.1), STONE[0]],
				[Vector3(0.20, 0.25, 0.10), Vector3(0.52, 0.54, 0.54), Vector3(0.08, -0.3, 0), STONE[2]],
				[Vector3(-0.22, 0.10, 0.32), Vector3(0.30, 0.22, 0.26), Vector3(0, 0.6, 0), STONE[1]],
				[Vector3(-0.22, 0.41, -0.12), Vector3(0.34, 0.05, 0.38), Vector3(0, 0.3, 0.1), MOSS]]
		"crag0":
			return [[Vector3(-0.04, 0.36, -0.04), Vector3(0.70, 0.76, 0.64), Vector3(0.05, 0.3, 0.07), STONE[1]],
				[Vector3(0.02, 0.82, -0.06), Vector3(0.44, 0.36, 0.42), Vector3(0.1, 0.8, 0), STONE[2]],
				[Vector3(0.28, 0.20, 0.24), Vector3(0.38, 0.42, 0.38), Vector3(0, 0.6, 0.1), STONE[0]],
				[Vector3(-0.30, 0.14, 0.30), Vector3(0.28, 0.30, 0.28), Vector3(0, 0.2, 0), STONE[2]],
				[Vector3(0.02, 1.00, -0.06), Vector3(0.30, 0.05, 0.28), Vector3(0.1, 0.8, 0), MOSS]]
		"crag1":
			return [[Vector3(-0.20, 0.42, -0.10), Vector3(0.48, 0.88, 0.52), Vector3(0, 0.2, 0.06), STONE[0]],
				[Vector3(0.20, 0.30, -0.12), Vector3(0.46, 0.64, 0.50), Vector3(0.06, -0.25, 0), STONE[1]],
				[Vector3(0.04, 0.18, 0.28), Vector3(0.56, 0.38, 0.34), Vector3(0, 0.15, 0), STONE[2]],
				[Vector3(-0.20, 0.87, -0.10), Vector3(0.34, 0.05, 0.36), Vector3(0, 0.2, 0.06), MOSS]]
	push_error("Figura desconocida: " + id)
	return []


## Junta las cajas en una malla con el color en los vértices, sin las caras de
## abajo. El pie de cada caja va algo más oscuro, como el de los muros.
static func _bake(parts: Array, only_top := false) -> ArrayMesh:
	var box := BlockMesh.box().get_mesh_arrays()
	var from: PackedVector3Array = box[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = box[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = box[Mesh.ARRAY_INDEX]
	var positions := PackedVector3Array()
	var out := PackedVector3Array()
	var colors := PackedColorArray()
	for part: Array in parts:
		var turn := Basis.from_euler(part[2])
		for i in indices:
			if normals[i].y < -0.5 or only_top and normals[i].y < 0.5:
				continue
			positions.append(turn * (from[i] * part[1]) + part[0])
			out.append(turn * normals[i])
			var color: Color = part[3]
			colors.append(color * Color(0.8, 0.8, 0.8) if from[i].y < 0.0 else color)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = out
	arrays[Mesh.ARRAY_COLOR] = colors
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result


## Figuras de la partida, juntas por trozos, dentro de `parent`.
static func build(parent: Node3D, planned: Dictionary) -> void:
	var solid := {}
	var water := {}
	for cell: Vector2i in planned:
		var chunk := Vector2i(cell.x / TerrainBuilder.CHUNK, cell.y / TerrainBuilder.CHUNK)
		var item: Dictionary = planned[cell]
		var at := transform_of(cell, item)
		var is_river: bool = item["kind"] == RIVER
		if not solid.has(chunk):
			solid[chunk] = _new_surface()
		(solid[chunk] as SurfaceTool).append_from(bank_mesh(cell, planned) if is_river else mesh(item["mesh"]), 0, at)
		if is_river:
			if not water.has(chunk):
				water[chunk] = _new_surface()
			(water[chunk] as SurfaceTool).append_from(water_mesh(), 0, at)
	for chunk: Vector2i in solid:
		_add_chunk(parent, solid[chunk], material(), true)
	for chunk: Vector2i in water:
		_add_chunk(parent, water[chunk], water_material(), false)


static func _new_surface() -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return surface


static func _add_chunk(parent: Node3D, surface: SurfaceTool, mat: Material, shadow: bool) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = surface.commit()
	instance.material_override = mat
	instance.add_to_group("wall_scenery")
	if not shadow:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)


## Las mismas figuras, por tipos, para la aparición del nivel: una lista de
## { "multimesh", "materials", "cells", "instance" } (ver Level._apply_reveal).
static func reveal_entries(planned: Dictionary) -> Array[Dictionary]:
	var groups := {}
	for cell: Vector2i in planned:
		var item: Dictionary = planned[cell]
		var meshes: Array = [mesh(item["mesh"])] if item["kind"] != RIVER else [bank_mesh(cell, planned), water_mesh()]
		for one: ArrayMesh in meshes:
			if not groups.has(one):
				groups[one] = []
			groups[one].append(cell)
	var entries: Array[Dictionary] = []
	for one: ArrayMesh in groups:
		var cells: Array = groups[one]
		var mat := _make_material()
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.mesh = one
		multimesh.instance_count = cells.size()
		for i in cells.size():
			multimesh.set_instance_transform(i, transform_of(cells[i], planned[cells[i]]))
			multimesh.set_instance_color(i, Color.WHITE)
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multimesh
		instance.material_override = mat
		entries.append({"multimesh": multimesh, "materials": [mat], "cells": cells, "instance": instance})
	return entries
