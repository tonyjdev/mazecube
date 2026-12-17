class_name LightMirror
extends Node3D
## Espejo que desvía los rayos fijos (ver LightBeam). Refleja por las dos caras
## y está siempre en una de sus dos diagonales.
##
## - Es un obstáculo: el cubo rebota en él y, al chocar, lo gira a la otra
##   diagonal. Se queda así hasta el siguiente choque, sin tiempo.
## - Se puede girar hacia él como hacia un bloque de hielo.
##
## Los crea Level con las 'S' ('\') y las 'Z' ('/') del mapa: la raya de la
## letra es la del espejo al empezar.

const TURN_TIME := 0.22
const BASE_HEIGHT := 0.16
const PANE_SIZE := Vector3(0.98, 0.56, 0.07)
const BASE_COLOR := Color(0.36, 0.34, 0.42)
const FRAME_COLOR := Color(0.95, 0.78, 0.35)
const SILVER_COLOR := Color(0.74, 0.92, 1.0)

## En '/'; si no, en '\'.
var slash := false

var _pane: Node3D
var _turn: Tween


static func create(starts_slash: bool) -> LightMirror:
	var mirror := LightMirror.new()
	mirror.slash = starts_slash
	mirror._build()
	return mirror


## Sentido en el que sale un rayo que llega en el sentido `dir`.
func reflect(dir: Vector2i) -> Vector2i:
	return Vector2i(-dir.y, -dir.x) if slash else Vector2i(dir.y, dir.x)


func flip() -> void:
	slash = not slash
	if _turn:
		_turn.kill()
	_turn = create_tween()
	_turn.tween_property(_pane, "rotation:y", _angle(), TURN_TIME) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _angle() -> float:
	return PI * 0.25 if slash else -PI * 0.25


func _build() -> void:
	var base := CylinderMesh.new()
	base.top_radius = 0.30
	base.bottom_radius = 0.38
	base.height = BASE_HEIGHT
	base.radial_segments = 12
	base.rings = 1
	base.material = Enemy._make_material(BASE_COLOR)
	_add_part(self, base, Vector3.UP * BASE_HEIGHT * 0.5)
	_pane = Node3D.new()
	_pane.position.y = BASE_HEIGHT + PANE_SIZE.y * 0.5
	_pane.rotation.y = _angle()
	add_child(_pane)
	# Marco dorado algo más fino que el cristal, que asoma por las dos caras.
	var frame := BoxMesh.new()
	frame.size = PANE_SIZE
	frame.material = Enemy._make_material(FRAME_COLOR)
	_add_part(_pane, frame, Vector3.ZERO)
	var silver := StandardMaterial3D.new()
	silver.albedo_color = SILVER_COLOR
	silver.metallic = 0.3
	silver.roughness = 0.15
	silver.emission_enabled = true
	silver.emission = SILVER_COLOR
	silver.emission_energy_multiplier = 0.25
	var glass := BoxMesh.new()
	glass.size = Vector3(PANE_SIZE.x - 0.14, PANE_SIZE.y - 0.14, PANE_SIZE.z + 0.03)
	glass.material = silver
	_add_part(_pane, glass, Vector3.ZERO)


func _add_part(parent: Node3D, mesh: Mesh, at: Vector3) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	parent.add_child(part)
