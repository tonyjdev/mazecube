class_name WallScenery
extends RefCounted
## Muros con forma de otra cosa en lugar de bloques: árboles, rocas y ríos en la
## zona I; ruinas con vegetación y, en la nieve, pinos y ríos helados en la II;
## dunas, cactus y cristales en la III; chimeneas, tuberías, árboles muertos, basalto y
## ríos de lava en la IV; pilares de energía y generadores en la V.
## Columnas, estatuas, sarcófagos y barriles en las mazmorras.
## Solo cambia cómo se ven: en el mapa siguen siendo '#' y nada de lo que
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

enum {TREE, BUSH, ROCK, RIVER, RUIN, DUNE}

## Los números de zona de este archivo son los juegos de figuras (Level.scenery_zone), que
## elige Levels.SCENERY para cada tramo de niveles: no son los de las zonas del mapa.
## Las mazmorras:
const DUNGEON := 6

## Altura del montículo que hace de base (la del río es la del agua).
const BASE_HEIGHT := {TREE: 0.26, BUSH: 0.26, ROCK: 0.14, RIVER: -0.1, RUIN: 0.24, DUNE: 0.0}
## Suelos en los que hay figuras y bloque de sus montículos, siempre de hierba y más
## oscuro que el suelo, para que se vea que por ahí no se pasa.
const AROUND: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0),
	Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]
const FLOORS := {"grass": "grass", "grass_flowers": "grass", "grass_dry": "grass_dry", "dirt": "grass",
	"stone": "grass", "wood_planks": "grass"}
const MOUND_TINT := Color(0.70, 0.74, 0.70)
## Los de otros bloques.
const MOUND_TINTS := {"snow": Color(0.74, 0.82, 0.94), "sand": Color(0.80, 0.66, 0.50), "crystal": Color(0.50, 0.46, 0.58),
	"obsidian": Color(0.80, 0.74, 0.86), "magma": Color(0.95, 0.90, 0.90), "metal": Color(0.62, 0.66, 0.74)}
const FOREST_SHARE := 0.60
const ROCK_SHARE := 0.64
const PATCH := 3.5
## Lo que suben FOREST_SHARE y ROCK_SHARE en un nivel sin figuras (ver plan).
const STEP_SHRINK := 0.32
const RIVER_MIN := 5
const LAVA_MIN := 3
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
const RUINS: Array[Color] = [Color(0.58, 0.54, 0.46), Color(0.70, 0.66, 0.56), Color(0.80, 0.76, 0.66)]
const PINE: Array[Color] = [Color(0.13, 0.31, 0.26), Color(0.17, 0.38, 0.31), Color(0.22, 0.45, 0.36)]
const SNOW := Color(0.94, 0.97, 1.0)
const ICE: Array[Color] = [Color(0.24, 0.50, 0.70), Color(0.66, 0.85, 0.94)]
const CACTUS: Array[Color] = [Color(0.20, 0.42, 0.25), Color(0.27, 0.52, 0.30), Color(0.38, 0.62, 0.36)]
const CACTUS_FLOWER := Color(0.93, 0.36, 0.50)
const SANDSTONE: Array[Color] = [Color(0.62, 0.47, 0.32), Color(0.73, 0.57, 0.39), Color(0.82, 0.67, 0.48)]
const CRYSTAL: Array[Color] = [Color(0.45, 0.30, 0.66), Color(0.60, 0.42, 0.82), Color(0.79, 0.66, 0.95)]
const PLANK: Array[Color] = [Color(0.36, 0.24, 0.15), Color(0.50, 0.34, 0.21), Color(0.62, 0.44, 0.28)]
const IRON := Color(0.30, 0.31, 0.36)
const CARVED: Array[Color] = [Color(0.30, 0.30, 0.35), Color(0.41, 0.41, 0.46), Color(0.52, 0.51, 0.54)]
const BRICK: Array[Color] = [Color(0.42, 0.24, 0.21), Color(0.55, 0.32, 0.27), Color(0.66, 0.42, 0.34)]
## Cobre oxidado: el nuevo se confundía con los cofres.
const COPPER: Array[Color] = [Color(0.20, 0.37, 0.35), Color(0.31, 0.54, 0.49), Color(0.50, 0.72, 0.64)]
const BASALT: Array[Color] = [Color(0.25, 0.23, 0.27), Color(0.34, 0.31, 0.36), Color(0.44, 0.40, 0.45)]
const BARK: Array[Color] = [Color(0.34, 0.27, 0.35), Color(0.45, 0.37, 0.46), Color(0.56, 0.47, 0.56)]
const THORN := Color(0.82, 0.30, 0.74)
const EMBER := Color(1.0, 0.55, 0.16)
const STEEL: Array[Color] = [Color(0.27, 0.30, 0.37), Color(0.42, 0.46, 0.55), Color(0.60, 0.65, 0.74)]
const ENERGY: Array[Color] = [Color(0.25, 0.80, 0.95), Color(0.72, 0.97, 1.0)]
const SAND_LOW := Color(0.74, 0.56, 0.35)
const SAND_HIGH := Color(0.93, 0.79, 0.54)
## Dunas: parte de los muros que cubren, escalón del borde (para que se vea que no se
## sube), altura de la cresta y divisiones por casilla.
const DUNE_SHARE := 0.45
const DUNE_LIP := 0.17
const DUNE_TOP := 0.68
const DUNE_GRID := 4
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

## Lava espesa: más lenta que el agua, con costra oscura.
const LAVA_SHADER := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
varying vec2 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
	float wave = sin(at.x * 4.0 + at.y * 2.3 + TIME * 0.45) + sin(at.y * 5.0 - at.x * 1.9 + TIME * 0.3);
	ALBEDO = vec3(0.95, 0.38, 0.08) + vec3(0.05, 0.28, 0.14) * step(0.9, wave) - vec3(0.45, 0.22, 0.04) * step(wave, -1.1);
}
"""

static var _meshes := {}
static var _material: StandardMaterial3D
static var _water: ShaderMaterial
static var _lava: ShaderMaterial


## Casilla -> { "kind", "mesh" (clave de mesh()), "turn", "scale", "mound" (bloque
## de su base), "ice" (río helado), "lava" }.
static func plan(level: Level) -> Dictionary:
	# La tienda sin sitio fijo se elige después y podría caer en cualquier muro.
	if level.has_shop and level._shop_config == Level.NO_CELL:
		return {}
	# Los primeros niveles, con menos (ver Levels.FIRST_STEPS): las manchas encogen.
	var amount: float = level.scenery_step.get("amount", 1.0)
	if amount <= 0.0:
		return {}
	var fewer := (1.0 - amount) * STEP_SHRINK
	var rows := level.layout
	var seed_value := hash("".join(rows))
	var usable := {}
	for z in rows.size():
		for x in rows[z].length():
			var cell := Vector2i(x, z)
			if _usable(level, cell):
				usable[cell] = true
	var result := {}
	if level.scenery_step.get("rivers", true):
		_plan_rivers(level, usable, seed_value, result)
	var base_floor: String = level.block_theme.get("floor", "grass")
	for cell: Vector2i in usable:
		if result.has(cell):
			continue
		if level.scenery_zone > 1:
			var item := _dungeon(level, cell, seed_value) if level.scenery_zone == DUNGEON \
				else _dark_zones(level, cell, seed_value, base_floor) if level.scenery_zone > 3 \
				else _later_zones(level, cell, seed_value, base_floor)
			if not item.is_empty():
				result[cell] = item
			continue
		var kind := -1
		if _noise(cell, seed_value) > FOREST_SHARE + fewer:
			kind = TREE
		elif _noise(cell, seed_value + 977) > ROCK_SHARE + fewer:
			kind = ROCK
		else:
			continue
		var dice := _hash(cell, seed_value + 31)
		var low := _is_open(level, cell + Vector2i.UP)
		if kind == TREE and (low or dice % 7 == 0 or not level.scenery_step.get("trees", true)):
			kind = BUSH
		var id := ""
		match kind:
			TREE: id = "tree%d" % (dice % 3)
			BUSH: id = "bush%d" % (dice % 3)
			ROCK: id = ("rock%d" if low else "crag%d") % (dice % 2)
		result[cell] = {"kind": kind, "mesh": id, "turn": (dice / 8) % 4 * PI * 0.5,
			"scale": 0.92 + (dice / 64) % 9 * 0.01, "mound": FLOORS[level._block_at(cell, "floor")]}
	_join_dunes(level, result)
	return result


## Zona II: en la nieve, pinos y rocas nevadas; en la piedra, ruinas y rocas; en lo
## demás, bosque y ruinas. Zona III: en la arena, cactus y dunas; en las cuevas,
## cristales.
static func _later_zones(level: Level, cell: Vector2i, seed_value: int, base_floor: String) -> Dictionary:
	# En la zona II, la parte de arena de los niveles que bajan al desierto (59 y 60) lleva
	# lo de la III.
	var sandy := base_floor == "sand" or (level.scenery_zone == 2 and level._block_at(cell, "floor") == "sand")
	var green := _noise(cell, seed_value) > FOREST_SHARE
	if not green and _noise(cell, seed_value + 977) <= (DUNE_SHARE if sandy else ROCK_SHARE - 0.04):
		return {}
	var dice := _hash(cell, seed_value + 31)
	var low := _is_open(level, cell + Vector2i.UP)
	var kind := ROCK
	var id := ""
	var mound := "mossy_stone"
	if level.scenery_zone == 3 or sandy:
		if not sandy:
			id = ("shard%d" if low else "crystal%d") % (dice % 2)
			mound = "crystal"
		elif not green:
			return {"kind": DUNE, "mesh": "dune", "turn": 0.0, "scale": 1.0}
		else:
			mound = "sand"
			if dice % 5 == 0:
				id = ("sandrock%d" if low else "sandcrag%d") % (dice / 5 % 2)
			else:
				kind = BUSH if low else TREE
				id = ("barrel%d" if low else "cactus%d") % (dice % 2)
	elif _is_snowy(base_floor):
		mound = "snow"
		if green:
			kind = BUSH if low else TREE
			id = ("pinelet%d" if low else "pine%d") % (dice % 2)
		else:
			id = ("snowrock%d" if low else "snowcrag%d") % (dice % 2)
	elif green and base_floor.begins_with("grass"):
		low = low or dice % 7 == 0
		kind = BUSH if low else TREE
		id = ("bush%d" if low else "tree%d") % (dice % 3)
		mound = FLOORS[base_floor]
	elif green or dice % 4 > 0:
		kind = RUIN
		id = ("stub%d" if low else "ruin%d") % (dice % 3)
	else:
		id = ("rock%d" if low else "crag%d") % (dice % 2)
	return {"kind": kind, "mesh": id, "turn": (dice / 16) % 4 * PI * 0.5,
		"scale": 0.92 + (dice / 64) % 9 * 0.01, "mound": mound}


## Mazmorras: columnas y estatuas donde no tapan; si no, sarcófagos, barriles y escombros.
static func _dungeon(level: Level, cell: Vector2i, seed_value: int) -> Dictionary:
	# Menos que en otras zonas: en los niveles grandes se notaba en el móvil.
	var first := _noise(cell, seed_value) > FOREST_SHARE + 0.05
	if not first and _noise(cell, seed_value + 977) <= ROCK_SHARE + 0.03:
		return {}
	var dice := _hash(cell, seed_value + 31)
	var low := _is_open(level, cell + Vector2i.UP)
	var id := ("tomb%d" if low else "column%d") if first else ("cask%d" if low else "statue%d")
	return {"kind": BUSH if low else TREE, "mesh": id % (dice % 2), "turn": 0.0 if id.begins_with("statue") else (dice / 16) % 4 * PI * 0.5,
		"scale": 0.96 + (dice / 64) % 5 * 0.01, "mound": level.block_theme.get("wall", "mossy_stone")}


## Zona IV: chimeneas y tuberías, y además árboles muertos y espinos en la tierra
## corrompida o basalto en la volcánica. Zona V: pilares de energía y generadores.
static func _dark_zones(level: Level, cell: Vector2i, seed_value: int, base_floor: String) -> Dictionary:
	var first := _noise(cell, seed_value) > FOREST_SHARE
	if not first and _noise(cell, seed_value + 977) <= ROCK_SHARE - 0.04:
		return {}
	var dice := _hash(cell, seed_value + 31)
	var low := _is_open(level, cell + Vector2i.UP)
	var id := ""
	var mound := "obsidian"
	if level.scenery_zone == 5:
		id = ("generator%d" if low else "pillar%d") if first else ("pipe%d" if low else "tank%d")
		if base_floor == "obsidian":
			mound = "metal"
	else:
		if base_floor == "obsidian":
			mound = "magma"
		if first:
			id = "pipe%d" if low else "chimney%d"
		elif base_floor == "obsidian":
			id = "basaltlow%d" if low else "basalt%d"
		else:
			id = "thorn%d" if low else "deadtree%d"
	return {"kind": BUSH if low else TREE, "mesh": id % (dice % 2), "turn": (dice / 16) % 4 * PI * 0.5,
		"scale": 0.92 + (dice / 64) % 9 * 0.01, "mound": mound}


static func _is_snowy(floor_block: String) -> bool:
	return floor_block == "snow" or floor_block == "ice_floor"


## Cada duna sabe cómo son sus ocho vecinas: otra duna (1), a la que se une, un bloque
## (2), en el que se apoya, u otra cosa (0), hacia la que baja.
static func _join_dunes(level: Level, planned: Dictionary) -> void:
	for cell: Vector2i in planned:
		if planned[cell]["kind"] != DUNE:
			continue
		var mask := ""
		for i in AROUND.size():
			var other: Vector2i = cell + AROUND[i]
			if planned.has(other):
				mask += str(int(planned[other]["kind"] == DUNE))
			else:
				mask += "2" if level._is_plain_wall(other) and other != level._shop_config else "0"
		planned[cell]["mesh"] = "dune" + mask


## Muro corriente que no sujeta nada, con alguna casilla de paso cerca (lo que
## queda en medio de un macizo no se cambia: no se ve y solo costaría).
static func _usable(level: Level, cell: Vector2i) -> bool:
	if level.gate_cells.has(cell) or level.gate_cells.has(cell + Vector2i.UP) or level.gate_cells.has(cell + Vector2i.DOWN):
		return false
	if not level._is_plain_wall(cell) or cell == level._shop_config \
			or (level.scenery_zone == 1 and not FLOORS.has(level._block_at(cell, "floor"))):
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


## Muros en los que puede dar un disparo recto.
static func _shot_walls(level: Level) -> Dictionary:
	var hit := {}
	for z in level.layout.size():
		for x in level.layout[z].length():
			if not [Level.TURRET_CHAR, Level.LASER_CHAR].has(level.layout[z][x]):
				continue
			for dir: Vector2i in Level.DIRECTIONS:
				var cell := Vector2i(x, z) + dir
				while _symbol(level, cell) != "" and _symbol(level, cell) != "#":
					cell += dir
				hit[cell] = true
	return hit


## Ríos: caminos por muros con paso a los dos lados, sin tocarse a sí mismos. Nunca
## donde dé un disparo, que parecería que debe pasar por encima: en las zonas I y II no
## los hay en niveles con disparos, y en la IV se evitan esos muros.
static func _plan_rivers(level: Level, usable: Dictionary, seed_value: int, result: Dictionary) -> void:
	# Solo hay agua en las zonas I y II, y lava en la parte volcánica de la IV.
	var lava: bool = level.scenery_zone == 4 and level.block_theme.get("floor", "") == "obsidian"
	if level.scenery_zone > 2 and not lava:
		return
	var grid := level.get_grid_size()
	if not lava:
		for row in level.layout:
			for symbol: String in [Level.TURRET_CHAR, Level.LASER_CHAR, Level.MORTAR_CHAR]:
				if row.contains(symbol):
					return
	var shot := _shot_walls(level) if lava else {}
	var bed := {}
	var ice: bool = level.scenery_zone > 1 and _is_snowy(level.block_theme.get("floor", ""))
	for cell: Vector2i in usable:
		if shot.has(cell):
			continue
		var sides := 0
		for dir: Vector2i in Level.DIRECTIONS:
			sides += int(_is_open(level, cell + dir))
		if sides >= 1 and cell.x > 0 and cell.y > 0 and cell.x < grid.x - 1 and cell.y < grid.y - 1:
			# En las islas de la zona II, el agua no llega al borde.
			if level.scenery_zone == 1 or not Level.DIRECTIONS.any(func(dir: Vector2i) -> bool: return _symbol(level, cell + dir) == Level.VOID_CHAR):
				bed[cell] = true
	for n in clampi(grid.x * grid.y / RIVER_EVERY, 1, MAX_RIVERS):
		var best: Array[Vector2i] = []
		for start: Vector2i in bed:
			var river := _flow(bed, start, seed_value + n)
			if river.size() > best.size():
				best = river
		if best.size() < (LAVA_MIN if lava else RIVER_MIN):
			return
		for cell in best:
			result[cell] = {"kind": RIVER, "mesh": "", "turn": 0.0, "scale": 1.0, "ice": ice, "lava": lava}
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
	var ice: bool = planned[cell]["ice"]
	var stones: Array[Color] = BASALT if planned[cell]["lava"] else STONE
	var id := ("icebank" if ice else "lavabank" if planned[cell]["lava"] else "bank") + open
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
					along * 0.333 + dir.abs() * (BANK + 0.02 * (k % 2)) + Vector3.UP * depth, Vector3.ZERO, stones[(k + i) % 3]])
				if ice:
					parts.append([dir * (0.5 - BANK * 0.5) + along * (k - 1) * 0.333 + Vector3.UP * (BANK_TOP + rise + 0.02),
						along * 0.30 + dir.abs() * (BANK + 0.05) + Vector3.UP * 0.05, Vector3.ZERO, SNOW])
		if ice:
			var top: float = BASE_HEIGHT[RIVER]
			parts.append([Vector3(0, top - 0.05, 0), Vector3(1, 0.1, 1), Vector3.ZERO, ICE[0]])
			for crack: Array in [[Vector2(-0.15, 0.1), 0.5, 0.7], [Vector2(0.2, -0.15), 0.35, -0.5], [Vector2(0.1, 0.25), 0.22, 1.3]]:
				parts.append([Vector3(crack[0].x, top + 0.002, crack[0].y), Vector3(crack[1], 0.01, 0.045), Vector3(0, crack[2], 0), ICE[1]])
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
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX  # ver TerrainBuilder._material
	return mat


static func water_material() -> ShaderMaterial:
	if _water == null:
		var shader := Shader.new()
		shader.code = WATER_SHADER
		_water = ShaderMaterial.new()
		_water.shader = shader
	return _water


static func lava_material() -> ShaderMaterial:
	if _lava == null:
		var shader := Shader.new()
		shader.code = LAVA_SHADER
		_lava = ShaderMaterial.new()
		_lava.shader = shader
	return _lava


static func lava_mesh() -> ArrayMesh:
	if not _meshes.has("lava"):
		_meshes["lava"] = _bake([[Vector3(0, BASE_HEIGHT[RIVER] - 0.05, 0), Vector3(1, 0.1, 1), Vector3.ZERO, EMBER]], true)
	return _meshes["lava"]


static func water_mesh() -> ArrayMesh:
	if not _meshes.has("water"):
		_meshes["water"] = _bake([[Vector3(0, BASE_HEIGHT[RIVER] - 0.05, 0), Vector3(1, 0.1, 1), Vector3.ZERO, WATER]], true)
	return _meshes["water"]


static func mesh(id: String) -> ArrayMesh:
	if not _meshes.has(id):
		_meshes[id] = _bake_dune(id.trim_prefix("dune")) if id.begins_with("dune") else _bake(_parts(id))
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
		"ruin0":
			# Columna entera, con su basa y su capitel.
			return [[Vector3(0, 0.07, 0), Vector3(0.82, 0.16, 0.82), Vector3.ZERO, RUINS[0]],
				[Vector3(0, 0.55, 0), Vector3(0.50, 0.84, 0.50), Vector3.ZERO, RUINS[1]],
				[Vector3(0, 0.55, 0), Vector3(0.44, 0.84, 0.44), Vector3(0, PI * 0.25, 0), RUINS[2]],
				[Vector3(0, 1.03, 0), Vector3(0.74, 0.14, 0.74), Vector3.ZERO, RUINS[2]],
				[Vector3(0.20, 1.11, 0.16), Vector3(0.32, 0.05, 0.40), Vector3.ZERO, MOSS]]
		"ruin1":
			# Columna partida, con un trozo caído a los pies.
			return [[Vector3(-0.08, 0.07, -0.08), Vector3(0.76, 0.16, 0.76), Vector3.ZERO, RUINS[0]],
				[Vector3(-0.08, 0.45, -0.08), Vector3(0.50, 0.64, 0.50), Vector3.ZERO, RUINS[1]],
				[Vector3(-0.12, 0.80, -0.10), Vector3(0.34, 0.16, 0.36), Vector3(0.12, 0.3, 0.1), RUINS[2]],
				[Vector3(0.24, 0.16, 0.30), Vector3(0.46, 0.32, 0.34), Vector3(0, 0.4, 0.2), RUINS[2]],
				[Vector3(-0.08, 0.17, 0.20), Vector3(0.50, 0.05, 0.16), Vector3.ZERO, MOSS]]
		"ruin2":
			# Trozo de muralla en escalera.
			return [[Vector3(0, 0.25, 0), Vector3(0.96, 0.52, 0.60), Vector3.ZERO, RUINS[0]],
				[Vector3(-0.16, 0.64, 0), Vector3(0.62, 0.28, 0.54), Vector3.ZERO, RUINS[1]],
				[Vector3(-0.30, 0.90, 0), Vector3(0.34, 0.26, 0.50), Vector3.ZERO, RUINS[2]],
				[Vector3(0.28, 0.10, 0.36), Vector3(0.34, 0.22, 0.24), Vector3(0, 0.5, 0), RUINS[2]],
				[Vector3(0.32, 0.53, 0), Vector3(0.28, 0.05, 0.48), Vector3.ZERO, MOSS]]
		"stub0":
			return [[Vector3(0, 0.07, 0), Vector3(0.80, 0.16, 0.80), Vector3.ZERO, RUINS[0]],
				[Vector3(0, 0.27, 0), Vector3(0.50, 0.26, 0.50), Vector3.ZERO, RUINS[1]],
				[Vector3(0.05, 0.42, -0.03), Vector3(0.36, 0.08, 0.38), Vector3(0, 0.2, 0.1), RUINS[2]],
				[Vector3(-0.28, 0.17, 0.26), Vector3(0.26, 0.06, 0.24), Vector3.ZERO, MOSS]]
		"stub1":
			return [[Vector3(0, 0.17, 0), Vector3(0.94, 0.36, 0.58), Vector3.ZERO, RUINS[0]],
				[Vector3(-0.22, 0.42, 0), Vector3(0.46, 0.16, 0.52), Vector3.ZERO, RUINS[1]],
				[Vector3(0.22, 0.10, 0.34), Vector3(0.36, 0.20, 0.24), Vector3(0, 0.3, 0), RUINS[2]],
				[Vector3(0.24, 0.36, 0), Vector3(0.36, 0.05, 0.46), Vector3.ZERO, MOSS]]
		"stub2":
			# Columna tumbada.
			return [[Vector3(-0.20, 0.22, 0), Vector3(0.50, 0.42, 0.42), Vector3(0, 0.15, 0), RUINS[1]],
				[Vector3(0.28, 0.19, 0.04), Vector3(0.36, 0.38, 0.38), Vector3(0.3, -0.12, 0), RUINS[2]],
				[Vector3(0.02, 0.08, -0.32), Vector3(0.44, 0.16, 0.24), Vector3(0, 0.2, 0), RUINS[0]],
				[Vector3(-0.20, 0.44, 0), Vector3(0.34, 0.05, 0.30), Vector3(0, 0.15, 0), MOSS]]
		"pine0", "pine1":
			var wide := 1.0 if id == "pine0" else 0.86
			var turn := 0.0 if id == "pine0" else 0.45
			return [[Vector3(0, 0.12, 0), Vector3(0.18, 0.26, 0.18), Vector3.ZERO, TRUNK],
				[Vector3(0, 0.36, 0), Vector3(0.90 * wide, 0.26, 0.90 * wide), Vector3(0, turn * 0.3, 0), PINE[0]],
				[Vector3(0, 0.51, 0), Vector3(0.78 * wide, 0.05, 0.78 * wide), Vector3(0, turn * 0.3, 0), SNOW],
				[Vector3(0, 0.67, 0), Vector3(0.66 * wide, 0.28, 0.66 * wide), Vector3(0, turn, 0), PINE[1]],
				[Vector3(0, 0.83, 0), Vector3(0.54 * wide, 0.05, 0.54 * wide), Vector3(0, turn, 0), SNOW],
				[Vector3(0, 0.98, 0), Vector3(0.42 * wide, 0.28, 0.42 * wide), Vector3(0, turn * 1.6, 0), PINE[2]],
				[Vector3(0, 1.17, 0), Vector3(0.24, 0.14, 0.24), Vector3(0, turn * 1.6, 0), SNOW]]
		"pinelet0":
			return [[Vector3(0, 0.15, 0), Vector3(0.84, 0.24, 0.84), Vector3(0, 0.1, 0), PINE[0]],
				[Vector3(0, 0.285, 0), Vector3(0.70, 0.05, 0.70), Vector3(0, 0.1, 0), SNOW],
				[Vector3(0, 0.40, 0), Vector3(0.48, 0.20, 0.48), Vector3(0, 0.5, 0), PINE[2]],
				[Vector3(0, 0.53, 0), Vector3(0.32, 0.08, 0.32), Vector3(0, 0.5, 0), SNOW]]
		"pinelet1":
			return [[Vector3(-0.18, 0.17, -0.12), Vector3(0.56, 0.32, 0.56), Vector3(0, 0.3, 0), PINE[1]],
				[Vector3(-0.18, 0.36, -0.12), Vector3(0.44, 0.08, 0.44), Vector3(0, 0.3, 0), SNOW],
				[Vector3(0.22, 0.13, 0.18), Vector3(0.50, 0.26, 0.50), Vector3(0, -0.2, 0), PINE[0]],
				[Vector3(0.22, 0.29, 0.18), Vector3(0.38, 0.07, 0.38), Vector3(0, -0.2, 0), SNOW]]
		"snowrock0", "snowrock1", "snowcrag0", "snowcrag1":
			# Las rocas de la pradera con nieve gruesa en lugar de musgo.
			var parts := _parts(id.trim_prefix("snow"))
			for part: Array in parts:
				if part[3] == MOSS:
					part[3] = SNOW
					part[0] += Vector3.UP * 0.02
					part[1] += Vector3(0.10, 0.06, 0.10)
			return parts
		"column0":
			return [[Vector3(0, 0.09, 0), Vector3(0.82, 0.20, 0.82), Vector3.ZERO, CARVED[0]],
				[Vector3(0, 0.55, 0), Vector3(0.48, 0.76, 0.48), Vector3.ZERO, CARVED[1]],
				[Vector3(0, 0.55, 0), Vector3(0.45, 0.76, 0.45), Vector3(0, PI * 0.25, 0), CARVED[2]],
				[Vector3(0, 0.95, 0), Vector3(0.56, 0.10, 0.56), Vector3.ZERO, CARVED[0]],
				[Vector3(0, 1.05, 0), Vector3(0.66, 0.11, 0.66), Vector3.ZERO, CARVED[1]]]
		"column1":
			# Rota, con un trozo caído.
			return [[Vector3(0, 0.09, 0), Vector3(0.82, 0.20, 0.82), Vector3.ZERO, CARVED[0]],
				[Vector3(-0.06, 0.40, -0.04), Vector3(0.46, 0.46, 0.46), Vector3.ZERO, CARVED[1]],
				[Vector3(-0.06, 0.40, -0.04), Vector3(0.43, 0.46, 0.43), Vector3(0, PI * 0.25, 0), CARVED[2]],
				[Vector3(-0.12, 0.70, -0.08), Vector3(0.30, 0.22, 0.34), Vector3(0.1, 0.2, 0.15), CARVED[1]],
				[Vector3(0.26, 0.28, 0.26), Vector3(0.32, 0.26, 0.30), Vector3(0.3, 0.5, 0.4), CARVED[2]]]
		"statue0":
			# Caballero de piedra con la espada apoyada en el suelo.
			return [[Vector3(0, 0.10, 0), Vector3(0.76, 0.22, 0.66), Vector3.ZERO, CARVED[0]],
				[Vector3(0, 0.40, 0), Vector3(0.34, 0.42, 0.26), Vector3.ZERO, CARVED[1]],
				[Vector3(0, 0.74, 0), Vector3(0.50, 0.32, 0.30), Vector3.ZERO, CARVED[2]],
				[Vector3(0, 1.02, 0), Vector3(0.26, 0.26, 0.26), Vector3.ZERO, CARVED[1]],
				[Vector3(0, 1.02, 0.12), Vector3(0.20, 0.05, 0.06), Vector3.ZERO, IRON],
				[Vector3(0, 0.46, 0.24), Vector3(0.07, 0.56, 0.05), Vector3.ZERO, IRON],
				[Vector3(0, 0.66, 0.24), Vector3(0.28, 0.06, 0.07), Vector3.ZERO, IRON]]
		"statue1":
			# Jaula colgada de un poste.
			var parts := [[Vector3(0, 0.07, 0), Vector3(0.70, 0.16, 0.70), Vector3.ZERO, PLANK[0]],
				[Vector3(0, 0.24, 0), Vector3(0.60, 0.07, 0.60), Vector3.ZERO, IRON],
				[Vector3(0, 0.98, 0), Vector3(0.60, 0.07, 0.60), Vector3.ZERO, IRON],
				[Vector3(0, 1.08, 0), Vector3(0.24, 0.14, 0.24), Vector3.ZERO, IRON]]
			for x: float in [-0.25, 0.25]:
				for z: float in [-0.25, 0.25]:
					parts.append([Vector3(x, 0.61, z), Vector3(0.05, 0.70, 0.05), Vector3.ZERO, IRON])
			return parts
		"tomb0", "tomb1":
			# Sarcófago, cerrado o con la losa corrida.
			var open := id == "tomb1"
			return [[Vector3(0, 0.15, 0), Vector3(0.58, 0.32, 0.92), Vector3.ZERO, CARVED[0]],
				[Vector3(0, 0.315, 0), Vector3(0.44, 0.02, 0.78), Vector3.ZERO, Color(0.10, 0.10, 0.12)],
				[Vector3(0.14 if open else 0.0, 0.37, 0.05 if open else 0.0), Vector3(0.64, 0.11, 0.94),
					Vector3(0, 0.22 if open else 0.0, 0), CARVED[1]],
				[Vector3(0.14 if open else 0.0, 0.45, 0.05 if open else 0.0), Vector3(0.14, 0.06, 0.62),
					Vector3(0, 0.22 if open else 0.0, 0), CARVED[2]],
				[Vector3(0.18 if open else 0.0, 0.45, -0.13 if open else -0.15), Vector3(0.38, 0.06, 0.14),
					Vector3(0, 0.22 if open else 0.0, 0), CARVED[2]]]
		"cask0":
			# Barril tumbado y otro de pie.
			return [[Vector3(-0.20, 0.27, -0.14), Vector3(0.42, 0.54, 0.42), Vector3.ZERO, PLANK[1]],
				[Vector3(-0.20, 0.27, -0.14), Vector3(0.40, 0.56, 0.40), Vector3(0, PI * 0.25, 0), PLANK[2]],
				[Vector3(-0.20, 0.14, -0.14), Vector3(0.47, 0.06, 0.47), Vector3.ZERO, IRON],
				[Vector3(-0.20, 0.42, -0.14), Vector3(0.47, 0.06, 0.47), Vector3.ZERO, IRON],
				[Vector3(0.16, 0.18, 0.26), Vector3(0.54, 0.34, 0.34), Vector3(0, 0.3, 0), PLANK[1]],
				[Vector3(0.16, 0.18, 0.26), Vector3(0.07, 0.39, 0.39), Vector3(0, 0.3, 0), IRON]]
		"cask1":
			# Cajas.
			return [[Vector3(-0.18, 0.23, -0.10), Vector3(0.48, 0.48, 0.48), Vector3(0, 0.15, 0), PLANK[1]],
				[Vector3(-0.18, 0.48, -0.10), Vector3(0.52, 0.05, 0.12), Vector3(0, 0.15, 0), PLANK[0]],
				[Vector3(0.26, 0.15, 0.18), Vector3(0.36, 0.32, 0.36), Vector3(0, -0.4, 0), PLANK[2]],
				[Vector3(-0.16, 0.11, 0.34), Vector3(0.28, 0.22, 0.22), Vector3(0, 0.5, 0), PLANK[0]]]
		"chimney0":
			# Chimenea de ladrillo que se estrecha, con brasas en la boca.
			return [[Vector3(0, 0.16, 0), Vector3(0.80, 0.34, 0.80), Vector3.ZERO, BRICK[0]],
				[Vector3(0, 0.55, 0), Vector3(0.60, 0.50, 0.60), Vector3.ZERO, BRICK[1]],
				[Vector3(0, 0.95, 0), Vector3(0.46, 0.36, 0.46), Vector3.ZERO, BRICK[2]],
				[Vector3(0, 1.17, 0), Vector3(0.60, 0.12, 0.60), Vector3.ZERO, BRICK[0]],
				[Vector3(0, 1.22, 0), Vector3(0.34, 0.05, 0.34), Vector3.ZERO, EMBER]]
		"chimney1":
			# Dos chimeneas finas unidas por un tubo.
			return [[Vector3(0, 0.12, 0), Vector3(0.88, 0.26, 0.62), Vector3.ZERO, BRICK[0]],
				[Vector3(-0.22, 0.66, 0), Vector3(0.34, 0.92, 0.34), Vector3.ZERO, BRICK[1]],
				[Vector3(0.24, 0.48, 0), Vector3(0.32, 0.58, 0.32), Vector3.ZERO, BRICK[2]],
				[Vector3(0, 0.52, 0), Vector3(0.30, 0.13, 0.13), Vector3.ZERO, COPPER[1]],
				[Vector3(-0.22, 1.14, 0), Vector3(0.44, 0.10, 0.44), Vector3.ZERO, BRICK[0]],
				[Vector3(0.24, 0.80, 0), Vector3(0.42, 0.10, 0.42), Vector3.ZERO, BRICK[0]],
				[Vector3(-0.22, 1.18, 0), Vector3(0.24, 0.05, 0.24), Vector3.ZERO, EMBER],
				[Vector3(0.24, 0.84, 0), Vector3(0.22, 0.05, 0.22), Vector3.ZERO, EMBER]]
		"pipe0":
			# Dos tuberías paralelas con bridas.
			var parts := []
			for side: float in [-1.0, 1.0]:
				parts.append([Vector3(0, 0.22, side * 0.22), Vector3(0.98, 0.24, 0.24), Vector3.ZERO, COPPER[1]])
				for x: float in [-0.36, 0.12]:
					parts.append([Vector3(x + side * 0.12, 0.22, side * 0.22), Vector3(0.09, 0.34, 0.34), Vector3.ZERO, COPPER[0]])
			parts.append([Vector3(0, 0.05, 0), Vector3(0.24, 0.12, 0.84), Vector3.ZERO, COPPER[0]])
			return parts
		"pipe1":
			# Codo con una válvula encima.
			return [[Vector3(-0.22, 0.20, 0.10), Vector3(0.52, 0.28, 0.28), Vector3.ZERO, COPPER[1]],
				[Vector3(0.14, 0.20, -0.12), Vector3(0.28, 0.28, 0.72), Vector3.ZERO, COPPER[1]],
				[Vector3(0.14, 0.20, 0.12), Vector3(0.38, 0.38, 0.38), Vector3.ZERO, COPPER[0]],
				[Vector3(0.14, 0.43, 0.12), Vector3(0.10, 0.12, 0.10), Vector3.ZERO, COPPER[0]],
				[Vector3(0.14, 0.50, 0.12), Vector3(0.32, 0.06, 0.32), Vector3(0, 0.5, 0), COPPER[2]],
				[Vector3(-0.42, 0.20, 0.10), Vector3(0.10, 0.38, 0.38), Vector3.ZERO, COPPER[0]]]
		"deadtree0":
			return [[Vector3(0, 0.46, 0), Vector3(0.24, 0.94, 0.24), Vector3(0.04, 0.3, 0.06), BARK[1]],
				[Vector3(0.20, 0.78, 0.02), Vector3(0.46, 0.13, 0.14), Vector3(0, 0.2, 0.6), BARK[2]],
				[Vector3(-0.19, 0.60, 0.06), Vector3(0.42, 0.13, 0.13), Vector3(0, 0.4, -0.7), BARK[2]],
				[Vector3(0.02, 1.02, -0.10), Vector3(0.13, 0.40, 0.13), Vector3(-0.5, 0, 0), BARK[2]],
				[Vector3(0, 0.07, 0), Vector3(0.52, 0.16, 0.44), Vector3(0, 0.5, 0), BARK[0]]]
		"deadtree1":
			# Tronco roto y hueco con espinas.
			return [[Vector3(0, 0.34, 0), Vector3(0.44, 0.70, 0.44), Vector3(0, 0.2, 0.05), BARK[1]],
				[Vector3(-0.12, 0.80, -0.08), Vector3(0.18, 0.40, 0.22), Vector3(0, 0.2, 0.12), BARK[2]],
				[Vector3(0.26, 0.52, 0.10), Vector3(0.38, 0.14, 0.14), Vector3(0, 0.3, 0.5), BARK[0]],
				[Vector3(0.06, 0.08, 0.24), Vector3(0.62, 0.18, 0.24), Vector3(0, 0.4, 0), BARK[0]],
				[Vector3(-0.12, 1.04, -0.08), Vector3(0.11, 0.16, 0.11), Vector3(0.2, 0.6, 0), THORN],
				[Vector3(0.40, 0.66, 0.06), Vector3(0.10, 0.14, 0.10), Vector3(0, 0.6, 0.3), THORN]]
		"thorn0":
			return [[Vector3(-0.10, 0.20, 0.04), Vector3(0.72, 0.17, 0.17), Vector3(0, 0.5, 0.45), BARK[1]],
				[Vector3(0.10, 0.20, -0.06), Vector3(0.72, 0.16, 0.16), Vector3(0, -0.7, 0.4), BARK[2]],
				[Vector3(0, 0.10, 0.10), Vector3(0.66, 0.20, 0.50), Vector3(0, 0.2, 0), BARK[0]],
				[Vector3(0.18, 0.38, -0.14), Vector3(0.11, 0.18, 0.11), Vector3(0.2, 0.6, 0), THORN],
				[Vector3(-0.22, 0.32, 0.22), Vector3(0.11, 0.18, 0.11), Vector3(0, 0.3, 0.3), THORN],
				[Vector3(0.28, 0.26, 0.26), Vector3(0.10, 0.16, 0.10), Vector3(0.3, 0.1, 0), THORN]]
		"thorn1":
			return [[Vector3(0, 0.18, 0), Vector3(0.50, 0.38, 0.50), Vector3(0, 0.3, 0), BARK[1]],
				[Vector3(0, 0.38, 0), Vector3(0.36, 0.05, 0.36), Vector3(0, 0.3, 0), BARK[2]],
				[Vector3(0.28, 0.08, 0.24), Vector3(0.40, 0.17, 0.18), Vector3(0, -0.7, 0), BARK[0]],
				[Vector3(-0.28, 0.08, -0.22), Vector3(0.40, 0.17, 0.18), Vector3(0, -0.7, 0), BARK[0]],
				[Vector3(-0.22, 0.22, 0.26), Vector3(0.12, 0.28, 0.12), Vector3(0.3, 0.5, 0.2), THORN],
				[Vector3(0.24, 0.22, -0.24), Vector3(0.12, 0.30, 0.12), Vector3(-0.3, 0.2, -0.2), THORN]]
		"basalt0", "basalt1", "basaltlow0", "basaltlow1":
			# Columnas de distinta altura, alguna con la punta al rojo.
			var top := 0.46 if id.begins_with("basaltlow") else 1.0
			var order := [0, 1, 2, 3] if id.ends_with("0") else [2, 0, 3, 1]
			var parts := []
			for i in 4:
				var tall: float = top * [1.0, 0.72, 0.84, 0.50][order[i]]
				var at: Vector3 = [Vector3(-0.21, 0, -0.21), Vector3(0.21, 0, -0.17), Vector3(-0.17, 0, 0.21), Vector3(0.21, 0, 0.23)][i]
				parts.append([at + Vector3.UP * tall * 0.5, Vector3(0.40, tall, 0.40), Vector3(0, 0.12 * (i - 1), 0), BASALT[i % 3]])
				if order[i] == 1 or order[i] == 3:
					parts.append([at + Vector3.UP * (tall + 0.015), Vector3(0.26, 0.04, 0.26), Vector3(0, 0.12 * (i - 1), 0), EMBER])
			return parts
		"pillar0":
			# Núcleo de energía entre dos piezas de acero.
			return [[Vector3(0, 0.12, 0), Vector3(0.78, 0.26, 0.78), Vector3.ZERO, STEEL[0]],
				[Vector3(0, 0.60, 0), Vector3(0.34, 0.74, 0.34), Vector3.ZERO, ENERGY[0]],
				[Vector3(0, 0.60, 0), Vector3(0.27, 0.74, 0.27), Vector3(0, PI * 0.25, 0), ENERGY[1]],
				[Vector3(0, 0.60, 0), Vector3(0.50, 0.08, 0.50), Vector3.ZERO, STEEL[2]],
				[Vector3(0, 1.04, 0), Vector3(0.62, 0.18, 0.62), Vector3.ZERO, STEEL[1]],
				[Vector3(0, 1.15, 0), Vector3(0.30, 0.06, 0.30), Vector3.ZERO, ENERGY[1]]]
		"pillar1":
			# Torre de acero con una franja de energía en cada cara.
			return [[Vector3(0, 0.55, 0), Vector3(0.54, 1.12, 0.54), Vector3.ZERO, STEEL[1]],
				[Vector3(0, 0.58, 0), Vector3(0.14, 0.78, 0.58), Vector3.ZERO, ENERGY[0]],
				[Vector3(0, 0.58, 0), Vector3(0.58, 0.78, 0.14), Vector3.ZERO, ENERGY[0]],
				[Vector3(0, 0.08, 0), Vector3(0.80, 0.18, 0.80), Vector3.ZERO, STEEL[0]],
				[Vector3(0, 1.14, 0), Vector3(0.66, 0.10, 0.66), Vector3.ZERO, STEEL[2]],
				[Vector3(0, 1.20, 0), Vector3(0.24, 0.05, 0.24), Vector3.ZERO, ENERGY[1]]]
		"generator0":
			return [[Vector3(0, 0.17, 0), Vector3(0.84, 0.36, 0.70), Vector3.ZERO, STEEL[1]],
				[Vector3(0, 0.20, 0), Vector3(0.60, 0.10, 0.74), Vector3.ZERO, ENERGY[0]],
				[Vector3(-0.22, 0.40, 0), Vector3(0.24, 0.12, 0.46), Vector3.ZERO, STEEL[0]],
				[Vector3(0.16, 0.39, 0), Vector3(0.34, 0.08, 0.34), Vector3.ZERO, STEEL[2]],
				[Vector3(0.16, 0.44, 0), Vector3(0.18, 0.05, 0.18), Vector3.ZERO, ENERGY[1]]]
		"generator1":
			return [[Vector3(0, 0.10, 0), Vector3(0.82, 0.22, 0.82), Vector3.ZERO, STEEL[0]],
				[Vector3(0, 0.29, 0), Vector3(0.44, 0.22, 0.44), Vector3.ZERO, ENERGY[0]],
				[Vector3(0, 0.44, 0), Vector3(0.60, 0.10, 0.60), Vector3.ZERO, STEEL[2]],
				[Vector3(0.30, 0.25, 0.30), Vector3(0.12, 0.32, 0.12), Vector3.ZERO, STEEL[1]],
				[Vector3(-0.30, 0.25, -0.30), Vector3(0.12, 0.32, 0.12), Vector3.ZERO, STEEL[1]]]
		"tank0", "tank1":
			# Depósito de acero con visor, o dos más finos.
			if id == "tank0":
				return [[Vector3(0, 0.48, 0), Vector3(0.66, 0.92, 0.66), Vector3.ZERO, STEEL[1]],
					[Vector3(0, 0.48, 0), Vector3(0.56, 0.96, 0.56), Vector3(0, PI * 0.25, 0), STEEL[2]],
					[Vector3(0, 0.26, 0), Vector3(0.74, 0.08, 0.74), Vector3.ZERO, STEEL[0]],
					[Vector3(0, 0.74, 0), Vector3(0.74, 0.08, 0.74), Vector3.ZERO, STEEL[0]],
					[Vector3(0, 1.00, 0), Vector3(0.26, 0.10, 0.26), Vector3.ZERO, COPPER[1]]]
			return [[Vector3(-0.22, 0.48, 0), Vector3(0.38, 0.94, 0.42), Vector3.ZERO, STEEL[2]],
				[Vector3(0.24, 0.36, 0), Vector3(0.38, 0.70, 0.42), Vector3.ZERO, STEEL[1]],
				[Vector3(0, 0.50, 0), Vector3(0.14, 0.12, 0.12), Vector3.ZERO, COPPER[1]],
				[Vector3(-0.22, 0.98, 0), Vector3(0.22, 0.08, 0.22), Vector3.ZERO, ENERGY[0]],
				[Vector3(0, 0.07, 0), Vector3(0.90, 0.16, 0.62), Vector3.ZERO, STEEL[0]]]
		"cactus0":
			# Saguaro con dos brazos.
			return [[Vector3(0, 0.58, 0), Vector3(0.32, 1.18, 0.32), Vector3.ZERO, CACTUS[1]],
				[Vector3(0, 0.58, 0), Vector3(0.25, 1.22, 0.25), Vector3(0, PI * 0.25, 0), CACTUS[2]],
				[Vector3(0.28, 0.50, 0), Vector3(0.30, 0.19, 0.20), Vector3.ZERO, CACTUS[0]],
				[Vector3(0.37, 0.70, 0), Vector3(0.20, 0.48, 0.20), Vector3.ZERO, CACTUS[1]],
				[Vector3(-0.27, 0.66, 0), Vector3(0.28, 0.18, 0.20), Vector3.ZERO, CACTUS[0]],
				[Vector3(-0.36, 0.84, 0), Vector3(0.19, 0.42, 0.19), Vector3.ZERO, CACTUS[1]],
				[Vector3(0.10, 0.07, 0.32), Vector3(0.34, 0.16, 0.26), Vector3(0, 0.4, 0), SANDSTONE[1]]]
		"cactus1":
			# Tres troncos juntos, con una flor.
			return [[Vector3(-0.14, 0.50, -0.10), Vector3(0.32, 1.02, 0.32), Vector3(0, 0.3, 0), CACTUS[1]],
				[Vector3(0.22, 0.36, -0.04), Vector3(0.28, 0.74, 0.28), Vector3(0, 0.1, 0), CACTUS[2]],
				[Vector3(-0.02, 0.25, 0.26), Vector3(0.28, 0.52, 0.28), Vector3(0, 0.6, 0), CACTUS[0]],
				[Vector3(-0.14, 1.06, -0.10), Vector3(0.18, 0.12, 0.18), Vector3(0, 0.7, 0), CACTUS_FLOWER]]
		"barrel0":
			return [[Vector3(0, 0.22, 0), Vector3(0.62, 0.46, 0.62), Vector3.ZERO, CACTUS[0]],
				[Vector3(0, 0.22, 0), Vector3(0.50, 0.52, 0.50), Vector3(0, PI * 0.25, 0), CACTUS[1]],
				[Vector3(0, 0.50, 0), Vector3(0.18, 0.09, 0.18), Vector3(0, 0.4, 0), CACTUS_FLOWER],
				[Vector3(0.32, 0.09, 0.30), Vector3(0.22, 0.20, 0.22), Vector3(0, 0.3, 0), CACTUS[2]]]
		"barrel1":
			# Chumbera baja: palas cuadradas.
			return [[Vector3(-0.14, 0.21, 0), Vector3(0.48, 0.44, 0.26), Vector3(0, 0.3, 0), CACTUS[1]],
				[Vector3(0.20, 0.17, 0.14), Vector3(0.42, 0.36, 0.24), Vector3(0, -0.5, 0), CACTUS[2]],
				[Vector3(0.10, 0.14, -0.26), Vector3(0.38, 0.30, 0.24), Vector3(0, 0.1, 0), CACTUS[0]],
				[Vector3(-0.24, 0.46, 0.02), Vector3(0.12, 0.10, 0.12), Vector3(0, 0.3, 0), CACTUS_FLOWER],
				[Vector3(0.26, 0.38, 0.12), Vector3(0.11, 0.09, 0.11), Vector3(0, 0.1, 0), CACTUS_FLOWER]]
		"sandrock0", "sandrock1", "sandcrag0", "sandcrag1":
			# Las mismas rocas, de arenisca y sin musgo.
			var parts := _parts(id.trim_prefix("sand"))
			for part: Array in parts:
				var tone := STONE.find(part[3])
				part[3] = SANDSTONE[tone] if tone >= 0 else SANDSTONE[2]
			return parts
		"crystal0":
			return [[Vector3(-0.04, 0.55, -0.04), Vector3(0.30, 1.14, 0.30), Vector3(0.08, 0.4, 0.06), CRYSTAL[1]],
				[Vector3(0.24, 0.36, 0.06), Vector3(0.24, 0.76, 0.24), Vector3(0.05, 0.2, -0.28), CRYSTAL[2]],
				[Vector3(-0.28, 0.30, 0.10), Vector3(0.24, 0.62, 0.24), Vector3(0.12, 0.7, 0.26), CRYSTAL[0]],
				[Vector3(0.06, 0.20, 0.30), Vector3(0.22, 0.44, 0.22), Vector3(0.3, 0.1, 0), CRYSTAL[2]]]
		"crystal1":
			return [[Vector3(0.10, 0.46, -0.08), Vector3(0.34, 0.96, 0.34), Vector3(-0.06, 0.2, -0.14), CRYSTAL[0]],
				[Vector3(-0.18, 0.40, 0), Vector3(0.28, 0.84, 0.28), Vector3(0, 0.6, 0.18), CRYSTAL[1]],
				[Vector3(0.12, 0.18, 0.28), Vector3(0.26, 0.40, 0.24), Vector3(0.25, 0.3, 0), CRYSTAL[2]]]
		"shard0":
			return [[Vector3(-0.08, 0.24, 0), Vector3(0.34, 0.52, 0.34), Vector3(0.08, 0.3, 0.12), CRYSTAL[1]],
				[Vector3(0.24, 0.17, 0.12), Vector3(0.28, 0.38, 0.28), Vector3(0, 0.7, -0.22), CRYSTAL[2]],
				[Vector3(0.02, 0.14, -0.30), Vector3(0.28, 0.30, 0.24), Vector3(-0.2, 0.1, 0), CRYSTAL[0]]]
		"shard1":
			return [[Vector3(0.14, 0.22, -0.06), Vector3(0.36, 0.48, 0.34), Vector3(0, 0.2, -0.14), CRYSTAL[0]],
				[Vector3(-0.22, 0.19, 0.04), Vector3(0.32, 0.42, 0.32), Vector3(0.06, 0.5, 0.2), CRYSTAL[2]],
				[Vector3(0.02, 0.12, 0.30), Vector3(0.30, 0.26, 0.22), Vector3(0.2, 0, 0), CRYSTAL[1]]]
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


## Duna de una casilla: sube desde el escalón de los bordes que dan a otra cosa hasta
## la cresta, y sigue a la misma altura en los que dan a otra duna. En un punto
## compartido, dos dunas vecinas calculan lo mismo, así que no quedan costuras.
static func _bake_dune(mask: String) -> ArrayMesh:
	var heights := {}
	for j in DUNE_GRID + 1:
		for i in DUNE_GRID + 1:
			var at := Vector2(i, j) / DUNE_GRID - Vector2(0.5, 0.5)
			var away := 0.5
			var away_block := 0.5
			for k in AROUND.size():
				var far := ((at - Vector2(AROUND[k])).abs() - Vector2(0.5, 0.5)).max(Vector2.ZERO).length()
				if mask[k] == "0":
					away = minf(away, far)
				elif mask[k] == "2":
					away_block = minf(away_block, far)
			var k := smoothstep(0.0, 0.5, away)
			var rise := lerpf(DUNE_LIP, DUNE_TOP, k) + 0.06 * k * sin(at.x * TAU) * cos(at.y * TAU)
			heights[Vector2i(i, j)] = lerpf(minf(rise, Level.WALL_HEIGHT), rise, smoothstep(0.0, 0.5, away_block))
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var add := func(a: Vector3, b: Vector3, c: Vector3) -> void:
		var normal := (c - a).cross(b - a).normalized()
		for v: Vector3 in [a, b, c]:
			positions.append(v)
			normals.append(normal)
			colors.append(SAND_LOW.lerp(SAND_HIGH, clampf(v.y / DUNE_TOP, 0.0, 1.0)))
	var point := func(i: int, j: int) -> Vector3:
		return Vector3(float(i) / DUNE_GRID - 0.5, heights[Vector2i(i, j)], float(j) / DUNE_GRID - 0.5)
	for j in DUNE_GRID:
		for i in DUNE_GRID:
			var a: Vector3 = point.call(i, j)
			var b: Vector3 = point.call(i + 1, j)
			var c: Vector3 = point.call(i + 1, j + 1)
			var d: Vector3 = point.call(i, j + 1)
			if (i + j) % 2 == 0:
				add.call(a, b, c)
				add.call(a, c, d)
			else:
				add.call(a, b, d)
				add.call(b, c, d)
	# El escalón: una pared baja en los lados que no siguen en otra duna.
	var down := Vector3.DOWN * (DUNE_LIP + Level.FLOOR_THICKNESS)
	for side: Array in [["1", Vector3(0.5, DUNE_LIP, -0.5), Vector3(-0.5, DUNE_LIP, -0.5)],
			["6", Vector3(-0.5, DUNE_LIP, 0.5), Vector3(0.5, DUNE_LIP, 0.5)],
			["3", Vector3(-0.5, DUNE_LIP, -0.5), Vector3(-0.5, DUNE_LIP, 0.5)],
			["4", Vector3(0.5, DUNE_LIP, 0.5), Vector3(0.5, DUNE_LIP, -0.5)]]:
		if mask[int(side[0])] != "0":
			continue
		add.call(side[1], side[2], side[2] + down)
		add.call(side[1], side[2] + down, side[1] + down)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result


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


## La figura sin las caras que, ya girada, miran justo al norte: la cámara (ver
## FollowCamera) y el sol están siempre al sur, así que ni se ven ni dan sombra.
static func _seen_mesh(item: Dictionary) -> ArrayMesh:
	var whole := mesh(item["mesh"])
	var quarter := roundi(item["turn"] / (PI * 0.5))
	if not is_equal_approx(item["turn"], quarter * PI * 0.5):
		return whole
	var id := "%s|%d" % [item["mesh"], posmod(quarter, 4)]
	if not _meshes.has(id):
		var turn := Basis(Vector3.UP, item["turn"])
		var from := whole.surface_get_arrays(0)
		var positions := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		for i in from[Mesh.ARRAY_VERTEX].size():
			if (turn * from[Mesh.ARRAY_NORMAL][i]).z < -0.9995:
				continue
			positions.append(from[Mesh.ARRAY_VERTEX][i])
			normals.append(from[Mesh.ARRAY_NORMAL][i])
			colors.append(from[Mesh.ARRAY_COLOR][i])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = positions
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		var result := ArrayMesh.new()
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_meshes[id] = result
	return _meshes[id]


## Figuras de la partida, juntas por trozos, dentro de `parent`.
static func build(parent: Node3D, planned: Dictionary) -> void:
	var solid := {}
	var water := {}
	var has_lava := false
	for cell: Vector2i in planned:
		var chunk := Vector2i(cell.x / TerrainBuilder.CHUNK, cell.y / TerrainBuilder.CHUNK)
		var item: Dictionary = planned[cell]
		var at := transform_of(cell, item)
		var is_river: bool = item["kind"] == RIVER
		if not solid.has(chunk):
			solid[chunk] = _new_surface()
		(solid[chunk] as SurfaceTool).append_from(bank_mesh(cell, planned) if is_river else _seen_mesh(item), 0, at)
		if is_river and not item["ice"]:
			if not water.has(chunk):
				water[chunk] = _new_surface()
			has_lava = item["lava"]
			(water[chunk] as SurfaceTool).append_from(water_mesh(), 0, at)
	for chunk: Vector2i in solid:
		_add_chunk(parent, solid[chunk], material(), true)
	for chunk: Vector2i in water:
		_add_chunk(parent, water[chunk], lava_material() if has_lava else water_material(), false)


static func _new_surface() -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return surface


static func _add_chunk(parent: Node3D, surface: SurfaceTool, mat: Material, shadow: bool) -> void:
	var instance := MeshInstance3D.new()
	surface.index()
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
		var meshes: Array = [mesh(item["mesh"])] if item["kind"] != RIVER else [bank_mesh(cell, planned)]
		if item["kind"] == RIVER and not item["ice"]:
			meshes.append(lava_mesh() if item["lava"] else water_mesh())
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
