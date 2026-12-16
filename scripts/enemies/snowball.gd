class_name Snowball
extends Node3D
## Bola de nieve del Yeti (ver YetiBoss). Marca la casilla en la que va a caer
## desde que se crea: un cuadro rojo y una sombra que crece hasta el impacto.
## La bola se queda HOLD_TIME segundos en las manos del Yeti, creciendo, y
## después vuela en arco. Al caer avisa a Level.land_snowball(). Con `reach`
## mayor que 0 es un bolón: marca y alcanza también las casillas de alrededor.

const RADIUS := 0.36
const HOLD_TIME := 0.4
const ARC := 1.6
## Tamaño del bolón respecto a la bola normal, por casilla de alcance.
const BIG_SCALE := 1.6
const SPIN := 7.0
const MARK_COLOR := Color(1.0, 0.10, 0.05)
const SHADOW_COLOR := Color(0.05, 0.08, 0.20, 0.65)
const MARK_HEIGHT := 0.02
const SNOW_COLOR := Color(0.95, 0.97, 1.0)

var level: Level
var cell := Vector2i.ZERO
var leaves_block := true
var reach := 0

var _from := Vector3.ZERO
var _time := 0.0
var _total := 1.0
var _size := 1.0
var _ball: MeshInstance3D
var _shadow: MeshInstance3D
var _mark_mat: StandardMaterial3D


## `from` está en coordenadas del tablero; `time`, segundos hasta el impacto.
static func create(target_level: Level, from: Vector3, target: Vector2i, time: float,
		block: bool, target_reach := 0) -> Snowball:
	var ball := Snowball.new()
	ball.level = target_level
	ball.cell = target
	ball.leaves_block = block
	ball.reach = target_reach
	ball._size = 1.0 + BIG_SCALE * target_reach
	ball._from = from
	ball._total = time
	ball._build()
	return ball


## Sigue en las manos del Yeti.
func is_held() -> bool:
	return _time < HOLD_TIME


func _build() -> void:
	var center := Vector3(cell.x, 0.0, cell.y) * Level.CELL_SIZE
	_mark_mat = _flat_material(MARK_COLOR, -2)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 0.94
	for dx in range(-reach, reach + 1):
		for dz in range(-reach, reach + 1):
			var at := cell + Vector2i(dx, dz)
			if level.has_floor(at):
				_add_flat(plane, _mark_mat, Vector3(at.x, 0.0, at.y) * Level.CELL_SIZE + Vector3.UP * MARK_HEIGHT)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.42
	disc.bottom_radius = 0.42
	disc.height = 0.002
	disc.radial_segments = 28
	disc.rings = 1
	_shadow = _add_flat(disc, _flat_material(SHADOW_COLOR, -1), center + Vector3.UP * (MARK_HEIGHT + 0.01))
	_ball = MeshInstance3D.new()
	_ball.mesh = Chaser._make_sphere(RADIUS, Vector2i(12, 6), Enemy._make_material(SNOW_COLOR, 0.15))
	add_child(_ball)
	_update()


func _flat_material(color: Color, priority: int) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	# Encima del suelo, pero detrás de los demás transparentes.
	mat.render_priority = priority
	return mat


func _add_flat(mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = at
	add_child(node)
	return node


func _process(delta: float) -> void:
	if level.are_enemies_frozen() or is_queued_for_deletion():
		return
	var held := is_held()
	_time += delta
	if held and not is_held():
		Sfx.play("snow_throw", 0.05, 0.0, 1.0 if reach == 0 else 0.7)
	if _time >= _total:
		queue_free()
		level.land_snowball(cell, leaves_block, reach)
		return
	_ball.rotate_x(SPIN * delta)
	_update()


func _update() -> void:
	var done := _time / _total
	_mark_mat.albedo_color.a = lerpf(0.4, 0.7, done) + 0.1 * sin(_time * 25.0)
	_shadow.scale = Vector3(_size, 1.0, _size) * lerpf(0.25, 1.0, done)
	if is_held():
		_ball.position = _from
		_ball.scale = Vector3.ONE * _size * maxf(_time / HOLD_TIME, 0.05)
		return
	var fly := (_time - HOLD_TIME) / (_total - HOLD_TIME)
	var to := Vector3(cell.x, RADIUS * _size, cell.y) * Level.CELL_SIZE
	_ball.scale = Vector3.ONE * _size
	_ball.position = _from.lerp(to, fly) + Vector3.UP * ARC * 4.0 * fly * (1.0 - fly)
