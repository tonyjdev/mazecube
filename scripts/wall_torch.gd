class_name WallTorch
extends Node3D
## Hachero: el soporte de piedra y bronce de una antorcha, que forma parte del
## muro, apagado o encendido. El cubo lo enciende al chocar de frente con él
## llevando una antorcha (ver Level.light_torch); solo la apaga El Carcelero. Solo ilumina.
##
## El nodo va en el centro del muro y su +Z local mira a la casilla libre. Es un
## pilar del mismo bloque que el muro, más alto que él, con la antorcha en un
## cuenco encima: así se ve desde cualquier lado, también por detrás.

const BRONZE := Color(0.66, 0.49, 0.28)
const BRONZE_DARK := Color(0.40, 0.27, 0.14)
const PILLAR := Vector3(0.70, 0.84, 1.03)
const TILT := 0.30
const TORCH_SCALE := 1.75

static var _fittings: ArrayMesh
## bloque -> malla del pilar
static var _pillars := {}

var lit := false

var _torch: TorchVisual


func _init(start_lit := false, block := "stone_bricks") -> void:
	if not _pillars.has(block):
		_pillars[block] = BlockCatalog.make_mesh(block, PILLAR)
	var pillar := MeshInstance3D.new()
	pillar.mesh = _pillars[block]
	pillar.position.y = PILLAR.y * 0.5
	add_child(pillar)
	if _fittings == null:
		_fittings = _make_fittings()
	var fittings := MeshInstance3D.new()
	fittings.mesh = _fittings
	add_child(fittings)
	_torch = TorchVisual.new(TorchVisual.USES if start_lit else 0)
	_torch.position = Vector3(0, PILLAR.y + 0.36, 0.22)
	_torch.rotation.x = TILT
	_torch.scale = Vector3.ONE * TORCH_SCALE
	add_child(_torch)
	lit = start_lit


func light() -> void:
	lit = true
	_torch.set_uses(TorchVisual.USES)
	_torch.flare()


## La apaga El Carcelero (ver JailerBoss).
func put_out() -> void:
	lit = false
	_torch.set_uses(0)


## Dos flejes que abrazan el pilar, una placa delante y el cuenco de arriba.
static func _make_fittings() -> ArrayMesh:
	var box := BlockMesh.box()
	var top := PILLAR.y
	var parts := [
		[0, box, Vector3(0, top - 0.17, 0), Vector3(0.75, 0.07, 1.06)],
		[0, box, Vector3(0, 0.08, 0), Vector3(0.75, 0.07, 1.06)],
		[1, box, Vector3(0, 0.45, 0.52), Vector3(0.34, 0.46, 0.04)],
		[0, box, Vector3(0, 0.45, 0.53), Vector3(0.16, 0.28, 0.04)],
		[1, box, Vector3(0, top + 0.04, 0.12), Vector3(0.46, 0.08, 0.46)],
	]
	# El borde del cuenco, con una punta en cada esquina.
	for side: float in [-1.0, 1.0]:
		parts.append([0, box, Vector3(side * 0.22, top + 0.13, 0.12), Vector3(0.07, 0.14, 0.50)])
		parts.append([0, box, Vector3(0, top + 0.13, 0.12 + side * 0.22), Vector3(0.50, 0.14, 0.07)])
		for other: float in [-1.0, 1.0]:
			parts.append([0, box, Vector3(side * 0.22, top + 0.23, 0.12 + other * 0.22), Vector3(0.10, 0.12, 0.10)])
	return BlockMesh.merge(parts, [Enemy._make_material(BRONZE), Enemy._make_material(BRONZE_DARK)])
