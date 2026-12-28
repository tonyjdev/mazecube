class_name MountainLand
extends Node3D
## Paisaje de bloques de la introducción (Intro) y del final (Ending): un alto
## con hierba y árboles y un cubo; abajo, bosques, desiertos, lagos y nieve y, a
## lo lejos, la montaña de la corrupción. Cada escena mueve el cubo y sube los
## parámetros de sus materiales (ver VoxelMesh): `front`, por dónde va la
## corrupción, y `heal`, por dónde va la limpieza, en distancia a la cima.

const SKY_COLOR := Color(0.53, 0.52, 0.74)
const LIGHT_DIR := Vector3(0.45, 0.8, 0.5)

## Casillas a cada lado del cubo (x) y hacia el fondo y la cámara (z).
const LAND_X := 26
const LAND_BACK := -17
const LAND_FRONT := 10
## Las tierras bajas entre el cubo y la montaña, en bloques de FAR_BLOCK, y la
## montaña a la que baja el rayo, en bloques de PEAK_BLOCK.
const FAR_Y := -30.0
const FAR_BLOCK := 4.0
const FAR_ROWS := Vector2i(8, 100)
const PEAK_AT := Vector3(-14.0, FAR_Y, -340.0)
const PEAK_BLOCK := 2.0
const PEAK_HEIGHT := 25
const PEAK_RADIUS := 36

const GRASS := Color(0.42, 0.72, 0.34)
const GRASS_DARK := Color(0.30, 0.60, 0.30)
const SAND := Color(0.93, 0.84, 0.58)
const DIRT := Color(0.55, 0.40, 0.28)
const ROCK := Color(0.60, 0.60, 0.64)
const SNOW := Color(0.95, 0.97, 1.0)
const SEA := Color(0.20, 0.50, 0.86)
const LEAVES := Color(0.22, 0.52, 0.27)
const TRUNK := Color(0.45, 0.31, 0.21)

## Materiales de las tierras lejanas (con la montaña) y del alto del cubo.
var far_mat: ShaderMaterial
var hill_mat: ShaderMaterial
var cube: MeshInstance3D
var cube_shadow: MeshInstance3D
var cube_mat: ShaderMaterial

var _rng := RandomNumberGenerator.new()


## Un alto con hierba y árboles, donde está el cubo; abajo, las tierras que lo
## separan de la montaña a la que baja el rayo, muy a lo lejos.
func _init() -> void:
	_rng.seed = 23
	var noise := FastNoiseLite.new()
	noise.seed = 9
	noise.frequency = 0.07
	_build_hilltop(noise)
	far_mat = VoxelMesh.make_material()
	far_mat.set_shader_parameter("spread", 9.0)
	far_mat.set_shader_parameter("light_dir", LIGHT_DIR)
	set_fog_color(SKY_COLOR)
	far_mat.set_shader_parameter("fog_range", Vector2(60.0, 800.0))
	_build_lowlands(noise)
	_build_peak(noise)
	_build_cube()


func _build_cube() -> void:
	cube = MeshInstance3D.new()
	cube.mesh = RollingCube._build_colored_cube(1.0)
	cube_mat = VoxelMesh.make_material()
	cube_mat.set_shader_parameter("light_dir", LIGHT_DIR)
	cube.material_override = cube_mat
	add_child(cube)
	# Sombra en el suelo, para que no parezca que flota.
	cube_shadow = MeshInstance3D.new()
	cube_shadow.mesh = PlaneMesh.new()
	(cube_shadow.mesh as PlaneMesh).size = Vector2(1.25, 1.15)
	var shade := StandardMaterial3D.new()
	shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.albedo_color = Color(0.02, 0.05, 0.03, 0.4)
	cube_shadow.material_override = shade
	add_child(cube_shadow)


func _build_hilltop(noise: FastNoiseLite) -> void:
	var cells := {}
	var tops := {}
	for x in range(-LAND_X, LAND_X + 1):
		for z in range(LAND_BACK, LAND_FRONT + 1):
			# Llano en el centro y algo más alto a los lados.
			var side := clampf((absf(x) - 5.0) / 16.0, 0.0, 1.0)
			var height := int(maxf((noise.get_noise_2d(x, z) + 0.3) * 5.0 * side, 0.0))
			tops[Vector2i(x, z)] = height
			for y in range(0, height + 1):
				var color := GRASS if y == height else DIRT
				# El césped, a cuadros muy suaves, como las casillas del juego.
				cells[Vector3i(x, y, z)] = color.lightened(_rng.randf() * 0.05 + (0.05 if (x + z) % 2 == 0 else 0.0))
	var trees: Array[Vector2i] = []
	for i in 40:
		var spot := Vector2i(_rng.randi_range(-LAND_X + 2, LAND_X - 2), _rng.randi_range(LAND_BACK + 2, -2))
		# Sin tapar la vista de la montaña.
		if absi(spot.x) < 12 or trees.any(func(other: Vector2i) -> bool: return other.distance_to(spot) < 5.0):
			continue
		trees.append(spot)
		var base := Vector3i(spot.x, tops[spot] + 1, spot.y)
		var tall := _rng.randi_range(2, 3)
		for y in tall:
			cells[base + Vector3i.UP * y] = TRUNK
		for x in range(-1, 2):
			for z in range(-1, 2):
				for y in 2:
					cells[base + Vector3i(x, tall + y, z)] = LEAVES.lightened(_rng.randf() * 0.1)
		cells[base + Vector3i.UP * (tall + 2)] = LEAVES.lightened(0.1)
	hill_mat = VoxelMesh.make_material()
	hill_mat.set_shader_parameter("light_dir", LIGHT_DIR)
	var builder := VoxelMesh.new()
	builder.add_cells(cells, func(cell: Vector3i) -> float: return _distance_to_peak(Vector3(cell), noise), _rng)
	add_child(builder.build(hill_mat))


## Bosques, desiertos, lagos y nieve, uno detrás de otro: el camino que queda.
func _build_lowlands(noise: FastNoiseLite) -> void:
	var heights := {}
	var colors := {}
	for row in range(FAR_ROWS.x, FAR_ROWS.y):
		var half := 10 + row
		for x in range(-half, half + 1):
			var spot := Vector2i(x, -row)
			var hills := noise.get_noise_2d(x * 1.3 + 200.0, row * 1.3)
			var region := row / 17.0 + noise.get_noise_2d(x * 0.35, row * 0.35 + 90.0) * 2.2
			var kind := posmod(int(floorf(region)), 4)
			var height := int(maxf(hills * 6.0, 0.0))
			var color: Color = [GRASS_DARK, SAND, SEA, SNOW][kind]
			if kind == 2:
				height = 0
			elif kind == 0 and _rng.randf() < 0.25:
				height += 1
				color = LEAVES
			heights[spot] = height
			colors[spot] = color.lightened(_rng.randf() * 0.08)
	_add_far_ground(heights, func(spot: Vector2i, _y: int) -> Color: return colors[spot],
		FAR_BLOCK, Vector3(0.0, FAR_Y, 0.0), noise)


func _build_peak(noise: FastNoiseLite) -> void:
	var heights := {}
	for x in range(-PEAK_RADIUS, PEAK_RADIUS + 1):
		for z in range(-PEAK_RADIUS, PEAK_RADIUS + 1):
			var away := Vector2(x, z).length() / PEAK_RADIUS
			if away > 1.0:
				continue
			var height := PEAK_HEIGHT * pow(1.0 - away, 1.35) + noise.get_noise_2d(x * 2.0, z * 2.0) * 7.0 * away * (1.0 - away) * 3.0
			heights[Vector2i(x, z)] = int(maxf(height, 0.0))
	var paint := func(_spot: Vector2i, y: int) -> Color:
		var level := y + _rng.randf_range(-1.5, 1.5)
		var color := SNOW if level > PEAK_HEIGHT * 0.62 else (ROCK if level > PEAK_HEIGHT * 0.28 else GRASS_DARK)
		return color.lightened(_rng.randf() * 0.08)
	_add_far_ground(heights, paint, PEAK_BLOCK, PEAK_AT, noise)


## Terreno de `heights` (casilla -> altura) con bloques de lado `block`. Solo se
## ponen los bloques que asoman, con uno macizo sin dibujar debajo. La corrupción
## llega según la distancia a la cima, en unidades del mundo.
func _add_far_ground(heights: Dictionary, paint: Callable, block: float, origin: Vector3, noise: FastNoiseLite) -> void:
	var cells := {}
	for spot: Vector2i in heights:
		var top: int = heights[spot]
		var low := top
		for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			low = mini(low, heights.get(spot + side, top))
		cells[Vector3i(spot.x, low - 1, spot.y)] = Color(0, 0, 0, 0)
		for y in range(low, top + 1):
			cells[Vector3i(spot.x, y, spot.y)] = paint.call(spot, y)
	var arrival := func(cell: Vector3i) -> float:
		return _distance_to_peak(origin + Vector3(cell) * block, noise) + _rng.randf_range(-3.0, 3.0)
	var builder := VoxelMesh.new()
	builder.add_cells(cells, arrival, _rng)
	var node := builder.build(far_mat)
	node.position = origin
	node.scale = Vector3.ONE * block
	add_child(node)


## Cuándo llega la corrupción (o se va) a `at`: su distancia a la cima, con algo
## de desorden.
static func _distance_to_peak(at: Vector3, noise: FastNoiseLite) -> float:
	var peak := PEAK_AT + Vector3.UP * PEAK_HEIGHT * PEAK_BLOCK
	return at.distance_to(peak) + noise.get_noise_2d(at.x * 0.8, at.z * 0.8 + at.y) * 16.0


## La lejanía se difumina hacia el color del cielo.
func set_fog_color(color: Color) -> void:
	far_mat.set_shader_parameter("fog_color", Vector3(color.r, color.g, color.b))
