class_name OriginTower
extends Enemy
## Torre de energía de El Origen (ver OriginBoss): lo mantiene en el aire. Es
## un obstáculo inofensivo que se rompe con HITS choques de frente, un anillo
## por golpe (también vale un dash o un pisotón). Tras cada golpe se protege
## SHIELD_TIME segundos con un escudo azul y se comporta como un muro.

const HITS := 3
const HEIGHT := 1.75
const SHIELD_TIME := 6.0
const SHIELD_COLOR := Color(0.25, 0.75, 1.0)
const LIGHT_COLOR := Color(1.0, 0.16, 0.80)
const HURT_TIME := 0.5
const HURT_SHAKE := 0.07
const CABLE_WIDTH := 0.06

var boss: OriginBoss
var hits := HITS

var _time := 0.0
var _hurt_left := 0.0
var _shield_left := 0.0
var _shield: MeshInstance3D
var _light: StandardMaterial3D
var _rings: Array[MeshInstance3D] = []
var _cable: MeshInstance3D


func _init() -> void:
	lethal = false
	solid = true
	indestructible = true
	float_height = 0.0


## Se la puede golpear.
func is_stunned() -> bool:
	return hits > 0 and _shield_left <= 0.0


func take_hit() -> void:
	if not is_stunned():
		return
	hits -= 1
	_shield_left = SHIELD_TIME
	_hurt_left = HURT_TIME
	_light.albedo_color = Color.WHITE
	_rings[hits].visible = false
	_throw(6, Vector3.UP * _rings[hits].position.y)
	if hits > 0:
		Sfx.play("crack", 0.06)
		return
	_throw(22, Vector3.UP * 0.8)
	Sfx.play("shatter", 0.05)
	boss.tower_broken(self)


## Une la torre con el jefe, que está en `to` (posición en el tablero).
func link(to: Vector3) -> void:
	var from := Vector3.UP * HEIGHT
	var along := to - position - from
	_cable.position = from + along * 0.5
	if along.length() > 0.1:
		_cable.basis = Basis.looking_at(along.normalized(), Vector3.UP if absf(along.normalized().y) < 0.98
			else Vector3.FORWARD) * Basis.from_scale(Vector3(CABLE_WIDTH, CABLE_WIDTH, along.length()))


func _throw(count: int, at: Vector3) -> void:
	var debris := EnemyDebris.new()
	debris.position = position
	level.add_child(debris)
	_burst(debris, OriginBoss.box_mesh(), OriginBoss.dark_material(), at, count, 0.08, 0.22, 0.5, 0.3, 1.4, 3.8, false)
	_burst(debris, OriginBoss.box_mesh(), _light.duplicate(), at, ceili(count * 0.4), 0.05, 0.12, 0.5, 0.3, 1.8, 4.2, false)


func _build_visual() -> Node3D:
	var root := Node3D.new()
	var dark := OriginBoss.dark_material()
	_light = HydraHead._glow(LIGHT_COLOR)
	var box := OriginBoss.box_mesh()
	var body := MeshInstance3D.new()
	body.mesh = BlockMesh.merge([
		[0, box, Vector3(0, 0.12, 0), Vector3(0.88, 0.24, 0.88)],
		[0, box, Vector3(0, 0.75, 0), Vector3(0.34, 1.2, 0.34)],
		[0, box, Vector3(0, 1.42, 0), Vector3(0.56, 0.2, 0.56)],
		[1, box, Vector3(0, 1.62, 0), Vector3(0.26, 0.26, 0.26), Vector3(0, PI * 0.25, 0)],
	], [dark, _light])
	root.add_child(body)
	for i in HITS:
		var ring := MeshInstance3D.new()
		ring.mesh = box
		ring.set_surface_override_material(0, _light)
		ring.position.y = 0.42 + i * 0.32
		ring.scale = Vector3(0.6, 0.13, 0.6)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ring)
		_rings.append(ring)
	# Se va encogiendo hacia abajo: dice cuánto le queda.
	_shield = MeshInstance3D.new()
	_shield.mesh = BlockMesh.prism(0.48, 0.48, 1.0, 8)
	_shield.set_surface_override_material(0, OriginBoss.beam_material(Color(SHIELD_COLOR, 0.35)))
	_shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shield.visible = false
	root.add_child(_shield)
	_cable = MeshInstance3D.new()
	_cable.mesh = box
	_cable.set_surface_override_material(0, OriginBoss.beam_material(Color(LIGHT_COLOR, 0.55)))
	_cable.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(_cable)
	return root


func _animate(delta: float) -> void:
	_time += delta
	_hurt_left = maxf(_hurt_left - delta, 0.0)
	_shield_left = maxf(_shield_left - delta, 0.0)
	_shield.visible = _shield_left > 0.0
	if _shield.visible:
		_shield.scale.y = HEIGHT * maxf(_shield_left / SHIELD_TIME, 0.05)
		_shield.position.y = _shield.scale.y * 0.5
	_visual.position.x = sin(_time * 70.0) * HURT_SHAKE * _hurt_left / HURT_TIME
	for i in _rings.size():
		_rings[i].rotation.y += delta * (1.2 if i % 2 == 0 else -1.2)
	HydraHead._tint(_light, SHIELD_COLOR if _shield_left > 0.0 else LIGHT_COLOR, delta)
