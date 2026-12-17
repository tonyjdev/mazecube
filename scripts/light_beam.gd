class_name LightBeam
extends Node3D
## Rayo fijo: sale de un cristal emisor metido en un muro y sigue en línea
## recta, desviándose en los espejos (ver LightMirror), hasta un muro, una
## puerta, unos barrotes cerrados o un receptor (ver LightReceiver).
##
## - Siempre está encendido y mata al cubo que lo toca (ver Level.burn).
## - Cuando cambia el camino, los tramos que ya estaban no se tocan y los que
##   sobran se apagan al momento. Los nuevos avisan durante WARN_TIME con una
##   línea en el suelo que se va encendiendo, sin hacer daño: el cubo que gira
##   un espejo suele salir rebotado por donde va a pasar el rayo.
## - Un receptor se enciende cuando su tramo acaba el aviso.
##
## Los crea Level con las 'E' del mapa. tools/mirror_solver.py comprueba las
## salas y cuenta con este WARN_TIME.

const COLOR := Color(1.0, 0.22, 0.48)
const WARN_TIME := 1.4
const FADE_TIME := 0.15
const HEIGHT := 0.30
const MARK_HEIGHT := 0.035
const CORE_WIDTH := 0.10
const HALO_WIDTH := 0.26
const GLOW_WIDTH := 0.8
## Ancho y opacidad de la línea del aviso, al empezar y al acabar.
const MARK_WIDTH := Vector2(0.10, 0.34)
const MARK_ALPHA := Vector2(0.35, 0.9)
const MAX_STEPS := 400

var level: Level
var cell := Vector2i.ZERO
var facing := Vector2i.DOWN

var _version := -1
## Tramos por [inicio, fin, llega a un receptor]: {"points", "age", "receiver",
## "mark", "mark_mat", "beam"}.
var _segments := {}


static func create(target_level: Level, at: Vector2i, dir: Vector2i) -> LightBeam:
	var beam := LightBeam.new()
	beam.level = target_level
	beam.cell = at
	beam.facing = dir
	var crystal := StandardMaterial3D.new()
	crystal.albedo_color = COLOR
	crystal.emission_enabled = true
	crystal.emission = COLOR
	crystal.emission_energy_multiplier = 0.9
	var center := Vector3(at.x, 0.0, at.y) * Level.CELL_SIZE
	var side := Vector3(dir.x, 0.0, dir.y)
	var holder := Node3D.new()
	holder.position = center
	holder.rotation.y = atan2(side.x, side.z)
	beam.add_child(holder)
	make_crystal(holder, crystal, Vector3(0, 0.27, 0.5), true, 0.24)
	make_crystal(holder, crystal, Vector3(0, Level.WALL_HEIGHT, 0.0), false, 0.3)
	return beam


## Cristal hexagonal de dos puntas, medio hundido en el muro: tumbado hacia +Z
## (`lying`) o de pie.
static func make_crystal(parent: Node3D, material: Material, at: Vector3, lying: bool, radius: float) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.8
	mesh.radial_segments = 6
	mesh.rings = 1
	mesh.material = material
	var crystal := MeshInstance3D.new()
	crystal.mesh = mesh
	crystal.position = at
	if lying:
		crystal.rotation.x = PI * 0.5
	parent.add_child(crystal)
	return crystal


func _process(delta: float) -> void:
	# Espera a que el tablero termine de aparecer.
	if level.is_revealing():
		return
	if _version != level.topology_version():
		_version = level.topology_version()
		_retrace()
	for segment: Dictionary in _segments.values():
		var was_live: bool = segment["age"] >= WARN_TIME
		segment["age"] += delta
		if segment["age"] < WARN_TIME:
			var t: float = segment["age"] / WARN_TIME
			segment["mark"].scale.x = lerpf(MARK_WIDTH.x, MARK_WIDTH.y, t)
			segment["mark_mat"].albedo_color.a = lerpf(MARK_ALPHA.x, MARK_ALPHA.y, t)
			continue
		if not was_live:
			segment["mark"].visible = false
			segment["beam"].visible = true
			if segment["receiver"] != Level.NO_CELL:
				level.light_receiver(segment["receiver"])
		level.burn(segment["points"])


## Casillas por las que pasa ahora un rayo que ya mata.
func is_deadly(at: Vector2i) -> bool:
	for segment: Dictionary in _segments.values():
		if segment["age"] >= WARN_TIME and Level._near_line(segment["points"], Vector2(at), 0.3):
			return true
	return false


func _retrace() -> void:
	var found := {}
	var dir := facing
	var from := Vector2(cell) + Vector2(dir) * 0.5
	var at := cell + dir
	var receiver := Level.NO_CELL
	var seen := {}
	for i in MAX_STEPS:
		if seen.has([at, dir]):
			return
		seen[[at, dir]] = true
		var mirror := level.light_mirror_at(at)
		if mirror:
			found[[from, Vector2(at), Level.NO_CELL]] = true
			from = Vector2(at)
			dir = mirror.reflect(dir)
		else:
			var stop := level.light_stop(at)
			if stop >= 0.0 or i == MAX_STEPS - 1:
				if level.has_light_receiver(at):
					receiver = at
				var to := Vector2(at) - Vector2(dir) * maxf(stop, 0.0)
				if not to.is_equal_approx(from):
					found[[from, to, receiver]] = true
				break
		at += dir
	for key: Array in _segments.keys():
		if not found.has(key):
			_drop(_segments[key])
			_segments.erase(key)
	for key: Array in found:
		if not _segments.has(key):
			_segments[key] = _make_segment(key[0], key[1], key[2])


func _drop(segment: Dictionary) -> void:
	for node: Node3D in [segment["mark"], segment["beam"]]:
		if not node.visible:
			node.queue_free()
			continue
		var tween := create_tween()
		tween.tween_property(node, "scale:x", 0.01, FADE_TIME)
		tween.tween_callback(node.queue_free)


func _make_segment(from: Vector2, to: Vector2, receiver: Vector2i) -> Dictionary:
	var points: Array[Vector2] = [from, to]
	var pivot := Node3D.new()
	var middle := (from + to) * 0.5
	pivot.position = Vector3(middle.x, 0.0, middle.y) * Level.CELL_SIZE
	pivot.rotation.y = atan2(to.x - from.x, to.y - from.y)
	add_child(pivot)
	var length := from.distance_to(to)
	var mark_mat := CrystalBeam._glow_material(COLOR, MARK_ALPHA.x)
	var mark := _add_strip(pivot, Vector3(1.0, 0.0, length), MARK_HEIGHT, mark_mat)
	mark.scale.x = MARK_WIDTH.x
	var beam := Node3D.new()
	beam.visible = false
	pivot.add_child(beam)
	_add_strip(beam, Vector3(CORE_WIDTH, CORE_WIDTH, length), HEIGHT, CrystalBeam._glow_material(Color.WHITE, 1.0))
	_add_strip(beam, Vector3(HALO_WIDTH, HALO_WIDTH, length), HEIGHT, CrystalBeam._glow_material(COLOR, 0.5))
	_add_strip(beam, Vector3(GLOW_WIDTH, 0.0, length), MARK_HEIGHT, CrystalBeam._glow_material(COLOR, 0.32))
	return {"points": points, "age": 0.0, "receiver": receiver, "mark": mark, "mark_mat": mark_mat, "beam": beam}


func _add_strip(parent: Node3D, size: Vector3, height: float, material: Material) -> MeshInstance3D:
	var strip := MeshInstance3D.new()
	if size.y > 0.0:
		var box := BoxMesh.new()
		box.size = size
		box.material = material
		strip.mesh = box
	else:
		var plane := PlaneMesh.new()
		plane.size = Vector2(size.x, size.z)
		plane.material = material
		strip.mesh = plane
	strip.position.y = height
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(strip)
	return strip
