class_name FloorHead
extends HydraHead
## Cabeza de hidra que sale del suelo durante el combate con El Primer Cubo
## (ver FirstCubeBoss). Muerde como las de La Hidra, pero decide ella sola:
##
## - Su trampilla se abre en una casilla libre y la cabeza sale. Mientras está
##   fuera, esa casilla es un obstáculo.
## - Da BITES mordiscos, con aviso, si tiene al cubo a tiro y se puede esquivar.
##   Después, o a los LIFE_TIME segundos, se mete y desaparece.
## - Clavada, un choque de frente la revienta.

const BITES := 2
const LIFE_TIME := 11.0
const WARN_TIME := 1.2
const STUCK_TIME := 2.0
const FLOOR_REACH := Vector2(1.4, 4.5)

var master: FirstCubeBoss

var _bites_left := BITES
var _life_left := LIFE_TIME


func _init() -> void:
	super()
	drops_coins = false
	_top = 0.0
	_stem_count = 10
	_stem_base = Vector3(0, 0.02, 0)
	_head_at = Vector3(0, -0.3, 0)


func leave() -> void:
	awake = false


func on_cube_died() -> void:
	super()
	leave()


func take_hit() -> void:
	if state == State.STUCK:
		blow_up()
		Sfx.play("hydra_hurt", 0.05)
		level.boss_crashed.emit(cell)


func occupies(target: Vector2i) -> bool:
	return target == cell or super(target)


func _process(delta: float) -> void:
	if level == null:
		return
	if not level.are_enemies_frozen():
		_life_left -= delta
		if state == State.REST:
			if _bites_left <= 0 or _life_left <= 0.0:
				leave()
			if not awake and _out <= 0.0:
				master.head_gone(self)
				return
	super(delta)


func _on_rested() -> void:
	if not is_ready() or _bites_left <= 0 or not master.is_fighting():
		return
	var aim := _landing_spot(WARN_TIME)
	if aim.is_empty():
		return
	var target: Vector2i = aim["cell"]
	var distance := Vector2(cell).distance_to(Vector2(target))
	if distance < FLOOR_REACH.x or distance > FLOOR_REACH.y or not _can_dodge(target, aim["time"]):
		return
	_bites_left -= 1
	stuck_time = STUCK_TIME
	strike(target, aim["time"])
	Sfx.play("hydra_warn", 0.05)


func _on_bite() -> void:
	Sfx.play("hydra_bite", 0.06)
	level.boss_crashed.emit(_target)


func _rest_time() -> float:
	return 0.7


func _can_land(target: Vector2i) -> bool:
	return master.in_territory(target) and level.is_walkable(target) and not level.has_hole(target)


## No tiene cable.
func _lay_cable() -> void:
	_cable_mat = _glow(CABLE_OFF)
	_cable = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	_pulse = MeshInstance3D.new()
	_pulse.visible = false
	add_child(_pulse)


func _rest_pose() -> Dictionary:
	var look := Vector3.FORWARD
	if cube and cube.is_alive():
		var to_cube := cube_position() - Vector2(cell)
		if to_cube.length() > 0.1:
			look = Vector3(to_cube.x, -0.2 * to_cube.length(), to_cube.y).normalized()
	var sway := Vector3(sin(_time * 1.4), 0.0, cos(_time * 1.1)) * 0.08
	return {"at": Vector3.UP * lerpf(-0.3, 1.3, _out) + sway * _out, "dir": look, "open": 0.1 + 0.08 * sin(_time * 2.0)}


func _animate(delta: float) -> void:
	super(delta)
	_arm.visible = _out > 0.05
	_pulse.visible = false
