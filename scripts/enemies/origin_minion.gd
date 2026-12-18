class_name OriginMinion
extends BossMinion
## Perseguidor de madriguera (ver BossMinion) con el aspecto de los centinelas
## de El Origen (ver OriginSentinel).


func _init() -> void:
	super()
	drops_coins = false
	float_height = 0.34


func _set_chasing(chasing: bool) -> void:
	super(chasing)
	if _body_mat and not _fleeing:
		OriginSentinel.tint(_body_mat, chasing)


func _build_visual() -> Node3D:
	_body_mat = HydraHead._glow(HydraHead.CALM_COLOR)
	_eyes = Node3D.new()
	return OriginSentinel.build(_eyes, _body_mat)


func _add_debris(debris: EnemyDebris, center: Vector3) -> void:
	OriginBoss.shatter(debris, center, _body_mat)


func _destroy_sound() -> String:
	return "shatter"
