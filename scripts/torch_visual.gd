class_name TorchVisual
extends Node3D
## Una antorcha hecha de cubos: el palo, la cazoleta y la llama. Sirve para las
## que se cogen, la que lleva el cubo y las de los muros (ver WallTorch).
##
## El palo tiene tantos tramos como usos (ver set_uses): con cada antorcha que
## se enciende se consume uno y la llama se queda más pequeña. El origen es el
## centro del palo entero. Son dos mallas (palo y llama) compartidas por todas.

const USES := 3
const SEGMENT := 0.13
const WOOD := Color(0.42, 0.26, 0.14)
const WOOD_DARK := Color(0.30, 0.18, 0.10)
const CHARRED := Color(0.20, 0.17, 0.16)
const FLAME_OUTER := Color(1.0, 0.42, 0.06)
const FLAME_INNER := Color(1.0, 0.86, 0.35)
## Tamaño de la llama con 1, 2 y 3 usos.
const FLAME_SIZES: Array[float] = [0.6, 0.8, 1.0]

static var _sticks := {}
static var _flame_mesh: ArrayMesh

var uses := USES

var _stick: MeshInstance3D
var _flame: MeshInstance3D
var _size := 1.0
var _shown := 1.0
var _time := randf() * 10.0


func _init(start_uses := USES) -> void:
	_stick = MeshInstance3D.new()
	add_child(_stick)
	_flame = MeshInstance3D.new()
	_flame.mesh = _make_flame()
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flame)
	set_uses(start_uses)
	_shown = _size


## Con 0 usos, la antorcha está entera pero apagada.
func set_uses(value: int) -> void:
	uses = clampi(value, 0, USES)
	var segments := uses if uses > 0 else USES
	_stick.mesh = _make_stick(segments)
	_flame.visible = uses > 0
	_flame.position.y = _top(segments) + 0.02
	_size = FLAME_SIZES[uses - 1] if uses > 0 else 0.0


## La llama se mece despacio: crece y mengua sin parpadear.
func _process(delta: float) -> void:
	if not _flame.visible:
		return
	_time += delta
	_shown = lerpf(_shown, _size, minf(1.0, delta * 6.0))
	var sway := 0.07 * sin(_time * 4.1) + 0.04 * sin(_time * 6.7)
	_flame.scale = Vector3(1.0 - sway * 0.5, 1.0 + sway, 1.0 - sway * 0.5) * maxf(_shown, 0.01)
	_flame.rotation.y = _time * 0.9


## Encenderla: la llama sale de golpe y se asienta.
func flare() -> void:
	_shown = 1.9


static func _top(segments: int) -> float:
	return (segments - USES * 0.5) * SEGMENT


static func _make_stick(segments: int) -> ArrayMesh:
	if not _sticks.has(segments):
		var box := BlockMesh.box()
		var parts := []
		for i in segments:
			parts.append([i % 2, box, Vector3(0, (i + 0.5 - USES * 0.5) * SEGMENT, 0), Vector3(0.085, SEGMENT, 0.085)])
		parts.append([2, box, Vector3(0, _top(segments) - 0.01, 0), Vector3(0.15, 0.07, 0.15)])
		_sticks[segments] = BlockMesh.merge(parts,
			[Enemy._make_material(WOOD), Enemy._make_material(WOOD_DARK), Enemy._make_material(CHARRED)])
	return _sticks[segments]


## Cubos girados que se estrechan hacia arriba, con el corazón más claro.
static func _make_flame() -> ArrayMesh:
	if _flame_mesh == null:
		var box := BlockMesh.box()
		_flame_mesh = BlockMesh.merge([
			[0, box, Vector3(0, 0.08, 0), Vector3.ONE * 0.17, Vector3(0, PI * 0.25, 0)],
			[0, box, Vector3(0.015, 0.19, 0), Vector3.ONE * 0.12, Vector3(0.3, 0.2, 0.2)],
			[1, box, Vector3(-0.01, 0.275, 0.01), Vector3.ONE * 0.075, Vector3(0.4, 0.6, 0.3)],
			[1, box, Vector3(0, 0.07, 0), Vector3(0.19, 0.08, 0.19)],
		], [_flame_material(FLAME_OUTER), _flame_material(FLAME_INNER)])
	return _flame_mesh


## Se pinta después de la oscuridad (ver Darkness): una llama brilla siempre.
static func _flame_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	mat.render_priority = Darkness.PRIORITY + 1
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return mat
