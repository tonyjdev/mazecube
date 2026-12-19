class_name WallTorch
extends Node3D
## Antorcha fija en un muro, apagada o encendida. El cubo la enciende al chocar
## de frente con ella llevando otra (ver Level.light_torch) y ya no se apaga.
##
## El nodo va en el centro del muro y su +Z local mira a la casilla libre. La
## antorcha asoma por encima, inclinada hacia fuera, para que se vea desde
## cualquier lado.

const METAL := Color(0.34, 0.35, 0.40)
const TILT := 0.38

static var _bracket: ArrayMesh

var lit := false

var _torch: TorchVisual


func _init(start_lit := false) -> void:
	if _bracket == null:
		var box := BlockMesh.box()
		_bracket = BlockMesh.merge([
			[0, box, Vector3(0, 0.30, 0.515), Vector3(0.22, 0.30, 0.04)],
			[0, box, Vector3(0, 0.36, 0.60), Vector3(0.07, 0.07, 0.16)],
			[0, box, Vector3(0, 0.36, 0.68), Vector3(0.16, 0.06, 0.16)],
		], [Enemy._make_material(METAL)])
	var bracket := MeshInstance3D.new()
	bracket.mesh = _bracket
	add_child(bracket)
	_torch = TorchVisual.new(TorchVisual.USES if start_lit else 0)
	_torch.position = Vector3(0, 0.50, 0.70)
	_torch.rotation.x = TILT * 0.5
	_torch.scale = Vector3.ONE * 1.25
	add_child(_torch)
	lit = start_lit


func light() -> void:
	lit = true
	_torch.set_uses(TorchVisual.USES)
	_torch.flare()
