class_name ArcBolt
extends Node3D
## Rayos quebrados: los que caen del cielo (CondorBoss usa solo bolt_mesh) y las
## descargas a ras de suelo de las torres del Merodeador (OriginTower) y entre
## los trozos del Cubo Invasor (FirstCubeBoss).
##
## show_lines() dice entre qué puntos saltan; cada JITTER segundos cambian de
## trazado. No avanza solo: su dueño llama a animate(), así se para cuando se
## paran los enemigos. Todo es una malla sin luces: dos dibujos.

const COLOR := Color(0.88, 0.94, 1.0)
const HALO_COLOR := Color(0.35, 0.55, 1.0)
const JITTER := 0.06
## Largo de cada tramo, lo que se desvía del camino recto, y ramas.
const STEP := 0.42
const SWAY := 0.17
const BRANCH_EVERY := 1.6
## Ancho del halo respecto al del rayo.
const HALO := 6.0

var _lines: Array = []
var _width := 0.05
var _jitter_left := 0.0
var _part: MeshInstance3D
var _core_mat: StandardMaterial3D
var _halo_mat: StandardMaterial3D


func _init() -> void:
	_core_mat = OriginBoss.beam_material(COLOR)
	_core_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_halo_mat = OriginBoss.beam_material(Color(HALO_COLOR, 0.6))
	_halo_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_halo_mat.vertex_color_use_as_albedo = true
	_part = MeshInstance3D.new()
	_part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_part)
	visible = false


## `lines`: pares [desde, hasta] (Vector3), en las coordenadas de este nodo.
func show_lines(lines: Array, width: float) -> void:
	_lines = lines
	_width = width
	if not visible:
		visible = true
		_jitter_left = 0.0


func stop() -> void:
	visible = false


func animate(delta: float) -> void:
	if not visible:
		return
	_jitter_left -= delta
	if _jitter_left > 0.0:
		return
	_jitter_left = JITTER
	var paths := []
	for line: Array in _lines:
		_trace(paths, line[0], line[1])
	var mesh := bolt_mesh(paths, [Vector3.UP, Vector3.RIGHT], 0.0)
	_add_halo(mesh, paths)
	if mesh.get_surface_count() == 2:
		mesh.surface_set_material(0, _core_mat)
		mesh.surface_set_material(1, _halo_mat)
	_part.mesh = mesh


## Añade a `paths` un zigzag de `from` a `to`, con alguna rama corta.
func _trace(paths: Array, from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	if length < 0.05:
		return
	var side := (to - from).normalized().cross(Vector3.UP).normalized()
	var steps := maxi(ceili(length / STEP), 2)
	var main := PackedVector3Array([from])
	for i in range(1, steps):
		var at := from.lerp(to, float(i) / steps) + side * randf_range(-SWAY, SWAY) \
			+ Vector3.UP * randf_range(-0.08, 0.08)
		main.append(at)
		if randf() * BRANCH_EVERY < STEP * 0.6:
			var out := (to - from).normalized() * 0.2 + side * (0.28 if randf() < 0.5 else -0.28)
			paths.append([PackedVector3Array([at, at + out, at + out * 1.7 + Vector3.UP * randf_range(-0.1, 0.1)]), _width * 0.5])
	main.append(to)
	paths.append([main, _width])


## Cinta ancha y tumbada, más clara en el centro.
func _add_halo(mesh: ArrayMesh, paths: Array) -> void:
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var clear := Color(1, 1, 1, 0)
	for path: Array in paths:
		var line: PackedVector3Array = path[0]
		for i in line.size() - 1:
			var a := line[i]
			var b := line[i + 1]
			var w := (b - a).normalized().cross(Vector3.UP).normalized() * float(path[1]) * HALO
			for out: Vector3 in [w, -w]:
				points.append_array([a, b, b + out, a, b + out, a + out])
				colors.append_array([Color.WHITE, Color.WHITE, clear, Color.WHITE, clear, clear])
	if points.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


## Malla de un rayo. `paths`: tramos [puntos (PackedVector3Array), grosor]. Cada
## uno son dos tiras cruzadas, una por cada dirección de `sides`, para que se vean
## desde cualquier lado. Los puntos se mueven hasta `shake`, menos el último de
## los tramos gruesos.
static func bolt_mesh(paths: Array, sides: Array[Vector3], shake: float) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var points := PackedVector3Array()
	for path: Array in paths:
		var line: PackedVector3Array = path[0]
		var width: float = path[1]
		var moved := PackedVector3Array()
		for i in line.size():
			moved.append(line[i] if shake <= 0.0 or i == line.size() - 1 and width > 0.05
				else line[i] + Vector3(randf_range(-shake, shake), 0, randf_range(-shake, shake)))
		for i in moved.size() - 1:
			var a := moved[i]
			var b := moved[i + 1]
			var along := (b - a).normalized()
			for side in sides:
				var w := along.cross(side).normalized() * width
				points.append_array([a - w, a + w, b + w, a - w, b + w, b - w])
	if points.is_empty():
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Marca de aviso de varias casillas en una sola malla, vista desde `origin`
## (casilla en la que está el nodo que la lleva).
static func tiles_mesh(cells: Array[Vector2i], origin: Vector2) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if cells.is_empty():
		return mesh
	var points := PackedVector3Array()
	for c in cells:
		var at := Vector2(c) - origin
		var low := Vector3(at.x - 0.46, 0, at.y - 0.46) * Level.CELL_SIZE
		var x := Vector3(0.92, 0, 0) * Level.CELL_SIZE
		var z := Vector3(0, 0, 0.92) * Level.CELL_SIZE
		points.append_array([low, low + x, low + x + z, low, low + x + z, low + z])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
