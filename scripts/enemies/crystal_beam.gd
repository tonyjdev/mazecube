class_name CrystalBeam
extends Node3D
## Rayo de El Guardián de cristal (ver docs/jefe_guardian.md). Su recorrido
## (`points`, en casillas, con los rebotes) no cambia desde que se crea.
##
## - Aviso: una línea fina en el suelo lo marca entero y se va encendiendo
##   durante `warn` segundos. No hace daño.
## - Disparo (fire()): FIRE_TIME segundos a lo largo de todo el recorrido a la
##   vez. Mata a lo que toque (ver Level.burn).
## - Después, o si lo cortan (cancel()), se apaga y se borra solo.

enum Phase { WARN, FIRE, FADE }

const FIRE_TIME := 0.25
const FADE_TIME := 0.18
## Altura del rayo y de las marcas del suelo.
const HEIGHT := 0.35
const MARK_HEIGHT := 0.035
## Ancho de la línea del aviso, al empezar y al acabar.
const MARK_WIDTH := Vector2(0.07, 0.20)
const MARK_ALPHA := Vector2(0.35, 0.95)
const CORE_WIDTH := 0.2
const HALO_WIDTH := 0.5
const GLOW_WIDTH := 0.9
const COLOR := Color(1.0, 0.22, 0.48)
const EMITTER_RADIUS := 0.2

var level: Level
var points: Array[Vector2] = []

var _phase := Phase.WARN
var _time := 0.0
var _warn := 1.0
var _mark_mat: StandardMaterial3D
var _marks: Array[Node3D] = []
var _beam: Node3D
var _beam_mats: Array[StandardMaterial3D] = []
var _emitter: MeshInstance3D


## Con `from_wall` sale un cristal del muro del que nace.
static func create(target_level: Level, path: Array[Vector2], warn: float, from_wall: bool) -> CrystalBeam:
	var beam := CrystalBeam.new()
	beam.level = target_level
	beam.points = path
	beam._warn = warn
	beam._build(from_wall)
	return beam


func fire() -> void:
	if _phase != Phase.WARN:
		return
	_phase = Phase.FIRE
	_time = 0.0
	_beam.visible = true
	for mark in _marks:
		mark.visible = false


func is_firing() -> bool:
	return _phase == Phase.FIRE


## Se apaga, esté como esté.
func cancel() -> void:
	if _phase != Phase.FADE:
		_phase = Phase.FADE
		_time = 0.0


func _process(delta: float) -> void:
	if level.are_enemies_frozen():
		return
	_time += delta
	match _phase:
		Phase.WARN:
			_show_warning(minf(_time / _warn, 1.0))
		Phase.FIRE:
			level.burn(points)
			if _time >= FIRE_TIME:
				cancel()
		Phase.FADE:
			var left := 1.0 - _time / FADE_TIME
			if left <= 0.0:
				queue_free()
				return
			for mat in _beam_mats:
				mat.albedo_color.a = minf(mat.albedo_color.a, left)
			_mark_mat.albedo_color.a = minf(_mark_mat.albedo_color.a, left)
			if _emitter:
				_emitter.scale = Vector3.ONE * left


func _show_warning(t: float) -> void:
	_mark_mat.albedo_color = Color(COLOR.lerp(Color.WHITE, t * t * 0.5), lerpf(MARK_ALPHA.x, MARK_ALPHA.y, t))
	for mark in _marks:
		mark.scale.x = lerpf(MARK_WIDTH.x, MARK_WIDTH.y, t)
	if _emitter:
		_emitter.scale = Vector3.ONE * lerpf(0.4, 1.0, minf(t * 3.0, 1.0))
		_emitter.rotation.y = _time * lerpf(1.0, 9.0, t)


func _build(from_wall: bool) -> void:
	_mark_mat = _glow_material(COLOR, MARK_ALPHA.x)
	_beam = Node3D.new()
	_beam.visible = false
	add_child(_beam)
	var core := _glow_material(Color.WHITE, 1.0)
	var halo := _glow_material(COLOR, 0.45)
	var glow := _glow_material(COLOR, 0.35)
	_beam_mats = [core, halo, glow]
	for i in points.size() - 1:
		# En las esquinas, los tramos se solapan para que no quede hueco.
		_marks.append(_add_strip(self, i, 1.0, MARK_WIDTH.x * 0.5, MARK_HEIGHT, 0.0, _mark_mat))
		_marks[-1].scale.x = MARK_WIDTH.x
		_add_strip(_beam, i, CORE_WIDTH, CORE_WIDTH * 0.5, HEIGHT, CORE_WIDTH, core)
		_add_strip(_beam, i, HALO_WIDTH, CORE_WIDTH * 0.5, HEIGHT, HALO_WIDTH * 0.7, halo)
		_add_strip(_beam, i, GLOW_WIDTH, 0.0, MARK_HEIGHT, 0.0, glow)
	if from_wall:
		var crystal := CylinderMesh.new()
		crystal.top_radius = 0.0
		crystal.bottom_radius = EMITTER_RADIUS
		crystal.height = EMITTER_RADIUS * 2.2
		crystal.radial_segments = 6
		crystal.rings = 1
		crystal.material = Enemy._make_material(COLOR, 0.9)
		_emitter = MeshInstance3D.new()
		_emitter.mesh = crystal
		var away := (points[0] - points[1]).normalized() * 0.2
		_emitter.position = Vector3(points[0].x + away.x, Level.WALL_HEIGHT + EMITTER_RADIUS, points[0].y + away.y)
		add_child(_emitter)


## Tramo `i` del recorrido, alargado `extra` por cada extremo. Plano si no
## tiene `thickness`.
func _add_strip(parent: Node3D, i: int, width: float, extra: float, height: float, thickness: float,
		material: Material) -> MeshInstance3D:
	var a := points[i]
	var b := points[i + 1]
	var length := a.distance_to(b) + extra * 2.0
	var strip := MeshInstance3D.new()
	if thickness > 0.0:
		var box := BoxMesh.new()
		box.size = Vector3(width, thickness, length)
		box.material = material
		strip.mesh = box
	else:
		var plane := PlaneMesh.new()
		plane.size = Vector2(width, length)
		plane.material = material
		strip.mesh = plane
	var middle := (a + b) * 0.5
	strip.position = Vector3(middle.x, height, middle.y) * Level.CELL_SIZE
	strip.rotation.y = atan2(b.x - a.x, b.y - a.y)
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(strip)
	return strip


static func _glow_material(color: Color, alpha: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(color, alpha)
	return mat
