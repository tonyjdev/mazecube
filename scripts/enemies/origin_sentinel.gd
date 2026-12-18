class_name OriginSentinel
extends Chaser
## Centinela: el perseguidor de El Origen (ver OriginBoss), un cubo negro con
## visor. Ve al cubo desde más lejos que los demás perseguidores y no sale de
## la zona del jefe. Azul cuando busca y rojo cuando persigue.

const SEE_RADIUS := 9
const FORGET_RADIUS := 14
const SIZE := 0.5

static var _mesh: ArrayMesh


func _init() -> void:
	super()
	drops_coins = false
	float_height = 0.34


func _update_awareness() -> void:
	if cube == null or not cube.is_alive() or cube.is_finished or _forget_left > 0.0:
		_set_chasing(false)
		return
	_set_chasing(_distances(cube.cell, _passable, FORGET_RADIUS if is_chasing else SEE_RADIUS).has(cell))


func _set_chasing(chasing: bool) -> void:
	super(chasing)
	if _body_mat:
		tint(_body_mat, chasing)


static func tint(material: StandardMaterial3D, chasing: bool) -> void:
	material.albedo_color = HydraHead.ATTACK_COLOR if chasing else HydraHead.CALM_COLOR
	material.emission = material.albedo_color
	material.emission_energy_multiplier = 1.3


func _passable(target: Vector2i) -> bool:
	return level.in_origin_zone(target) and super(target)


func _build_visual() -> Node3D:
	_eyes = Node3D.new()
	_body_mat = HydraHead._glow(HydraHead.CALM_COLOR)
	return build(_eyes, _body_mat)


## Cuerpo dentro de `turning`, que gira hacia donde mira.
static func build(turning: Node3D, light: StandardMaterial3D) -> Node3D:
	if _mesh == null:
		var box := OriginBoss.box_mesh()
		_mesh = BlockMesh.merge([
			[0, box, Vector3(0, 0.15, 0), Vector3(SIZE, 0.2, SIZE)],
			[0, box, Vector3(0, -0.14, 0), Vector3(SIZE, 0.22, SIZE)],
			[0, box, Vector3(0, 0.3, 0.06), Vector3(0.24, 0.12, 0.3)],
			# Franja y visor, hacia donde mira (-Z).
			[1, box, Vector3(0, 0.01, 0), Vector3(SIZE * 0.94, 0.1, SIZE * 0.94)],
			[1, box, Vector3(0, 0.27, -0.2), Vector3(0.36, 0.07, 0.1)],
		], [OriginBoss.dark_material(), null])
	var root := Node3D.new()
	root.add_child(turning)
	var body := MeshInstance3D.new()
	body.mesh = _mesh
	body.set_surface_override_material(1, light)
	turning.add_child(body)
	return root


func _add_debris(debris: EnemyDebris, center: Vector3) -> void:
	OriginBoss.shatter(debris, center, _body_mat)


func _alert_sound() -> String:
	return "origin_alert"


func _destroy_sound() -> String:
	return "shatter"
