class_name CrumbleRock
extends Node3D
## Roca que se desmorona (Level.CRUMBLE_CHAR, zona V): una losa de roca suelta,
## más oscura y un poco levantada, con grietas y unas piedrecitas alrededor.
## Cuando el cubo sale de ella tiembla (shake) y Level la hunde como una
## baldosa agrietada (FloorHole); vuelve a salir cuando se cierra el pozo.

const SLAB_COLOR := Color(0.52, 0.45, 0.38)
const PEBBLE_COLOR := Color(0.40, 0.35, 0.30)
const SLAB_HEIGHT := 0.05
const SHAKE_AMOUNT := 0.03

static var _slab_mesh: ArrayMesh
static var _crack_materials: Array[StandardMaterial3D] = []
static var _quad: PlaneMesh

var _slab: Node3D
var _shake_left := 0.0


static func create(variant: int) -> CrumbleRock:
	_ensure_resources()
	var rock := CrumbleRock.new()
	rock._slab = Node3D.new()
	rock._slab.rotation.y = (variant / 3 % 4) * PI * 0.5
	rock.add_child(rock._slab)
	var slab := MeshInstance3D.new()
	slab.mesh = _slab_mesh
	slab.material_override = _slab_mesh.surface_get_material(0)
	rock._slab.add_child(slab)
	var cracks := MeshInstance3D.new()
	cracks.mesh = _quad
	cracks.material_override = _crack_materials[variant % _crack_materials.size()]
	cracks.position.y = SLAB_HEIGHT + 0.004
	cracks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rock._slab.add_child(cracks)
	return rock


static func _ensure_resources() -> void:
	if _slab_mesh:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(0, SLAB_HEIGHT * 0.5, 0), Vector3(0.9, SLAB_HEIGHT, 0.9), SLAB_COLOR)
	for p: Vector3 in [Vector3(0.43, 0, -0.3), Vector3(-0.44, 0, 0.12), Vector3(0.2, 0, 0.44), Vector3(-0.3, 0, -0.43)]:
		_box(st, p + Vector3(0, 0.03, 0), Vector3(0.09, 0.06, 0.08), PEBBLE_COLOR)
	st.generate_normals()
	_slab_mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	_slab_mesh.surface_set_material(0, mat)
	FloorHole.prepare_cracks()
	for texture in FloorHole.crack_textures():
		var crack := StandardMaterial3D.new()
		crack.albedo_texture = texture
		crack.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		crack.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		crack.albedo_color = Color(0.25, 0.2, 0.16, 1.0)
		_crack_materials.append(crack)
	_quad = PlaneMesh.new()
	_quad.size = Vector2.ONE * 0.88


static func _box(st: SurfaceTool, center: Vector3, size: Vector3, color: Color) -> void:
	var h := size * 0.5
	var c := [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z), Vector3(-h.x, -h.y, h.z),
		Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	for face: Array in [[4, 7, 6, 5], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]]:
		st.set_color(color)
		for i: int in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(center + c[face[i]])


## Tiembla `seconds` segundos (justo antes de hundirse).
func shake(seconds: float) -> void:
	_shake_left = seconds


func _process(delta: float) -> void:
	if _shake_left <= 0.0:
		return
	_shake_left -= delta
	if _shake_left <= 0.0:
		_slab.position = Vector3.ZERO
		return
	var angle := randf() * TAU
	_slab.position = Vector3(cos(angle), randf() * 0.5, sin(angle)) * SHAKE_AMOUNT
