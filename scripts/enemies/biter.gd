class_name Biter
extends Enemy
## Base de los que muerden sin moverse de su sitio: la planta carnívora
## (CarnivorousPlant) y las cabezas de La Hidra (HydraHead).
##
## - Aviso (WARN): se echa hacia atrás con la boca abierta y la casilla a la que
##   va a morder se pone roja. El blanco ya no cambia. Los últimos STRIKE_TIME
##   segundos se lanza hacia él.
## - Mordisco (BITE): mata a quien esté en esa casilla.
## - Clavada (STUCK): si falla, se queda con los dientes en el suelo, inofensiva
##   y haciendo de obstáculo. Un choque de frente contra la cabeza la golpea.
## - Se recoge (RETRACT) y descansa (REST).
##
## Cada tipo decide cuándo y a quién muerde, y construye su cabeza, que mira a
## -Z local, con una mandíbula en cada bisagra de `_jaws`.

const STRIKE_TIME := 0.28
const BITE_TIME := 0.4
const RETRACT_TIME := 0.6
## Distancia (en casillas) a la que mata al morder: en la de al lado se está a
## salvo.
const HIT_DISTANCE := 0.8
const MARK_COLOR := Color(1.0, 0.12, 0.05)
const MARK_HEIGHT := 0.025

enum State { REST, WARN, BITE, STUCK, RETRACT }

var state := State.REST
## Segundos que se queda clavada (0 = no se clava).
var stuck_time := 2.6

var _state_left := 0.0
var _warn_total := 1.0
var _target := Vector2i.ZERO
var _time := 0.0
## Cuánto abre la boca (radianes cada mandíbula).
var _open := 0.0
## Cabeza: dónde está y hacia dónde mira, respecto al suelo de su casilla.
var _head_at := Vector3(0, 1.0, 0)
var _head_dir := Vector3.FORWARD
## De dónde sale la cabeza al lanzarse.
var _from_at := Vector3.ZERO
var _from_dir := Vector3.FORWARD
## Al echarse hacia atrás: altura y distancia.
var _rear := Vector2(1.35, 0.35)
var _head: Node3D
var _jaws: Array[Node3D] = []
var _stem: Array[MeshInstance3D] = []
## De dónde sale el tallo y lo que hay de la nuca al centro de la cabeza.
var _stem_base := Vector3(0, 0.32, 0)
var _neck := 0.3
var _mark: MeshInstance3D
var _mark_mat: StandardMaterial3D


func _init() -> void:
	lethal = false
	solid = true
	float_height = 0.0
	_time = randf() * 10.0


func _process(delta: float) -> void:
	if level != null and not is_appearing() and not level.are_enemies_frozen():
		_state_left -= delta
		if _state_left <= 0.0:
			_next_state()
	super(delta)


func _next_state() -> void:
	match state:
		State.REST:
			_on_rested()
		State.WARN:
			_enter(State.BITE, BITE_TIME)
			_on_bite()
		State.BITE:
			if stuck_time > 0.0:
				_enter(State.STUCK, stuck_time)
			else:
				_enter(State.RETRACT, RETRACT_TIME)
		State.STUCK:
			_enter(State.RETRACT, RETRACT_TIME)
		State.RETRACT:
			_enter(State.REST, _rest_time())


## Empieza el aviso: morderá `target` dentro de `time` segundos.
func strike(target: Vector2i, time: float) -> void:
	_target = target
	_warn_total = time
	_enter(State.WARN, time)


func _enter(next: State, duration: float) -> void:
	state = next
	_state_left = duration
	level.solid_cells_changed()


func _rest_time() -> float:
	return 0.0


## Ha acabado de descansar (se repite mientras no haga nada).
func _on_rested() -> void:
	pass


## Acaba de cerrar la boca sobre su casilla.
func _on_bite() -> void:
	pass


func pending_strike() -> Vector3:
	if state == State.WARN or state == State.BITE:
		return Vector3(_target.x, _target.y, _state_left if state == State.WARN else 0.0)
	return Vector3.INF


func on_cube_died() -> void:
	if state == State.WARN:
		_enter(State.RETRACT, RETRACT_TIME)


func touches_cube(cube_pos: Vector2) -> bool:
	return state == State.BITE and Vector2(_target).distance_to(cube_pos) < HIT_DISTANCE


func is_stunned() -> bool:
	return state == State.STUCK


## Solo en la cabeza.
func is_stunned_at(target: Vector2i) -> bool:
	return is_stunned() and target == _target


## Su sitio y, mordiendo o clavada, la casilla de la cabeza.
func occupies(target: Vector2i) -> bool:
	return target == cell or target == target_cell()


func target_cell() -> Vector2i:
	return _target if state == State.BITE or state == State.STUCK else cell


## Donde salen sus monedas: la cabeza si está clavada.
func board_position() -> Vector2:
	return Vector2(target_cell())


# --- Aspecto -----------------------------------------------------------------

func _add_mesh(parent: Node3D, mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.set_surface_override_material(0, material)
	part.position = at
	parent.add_child(part)
	return part


func _build_mark(root: Node3D) -> void:
	_mark_mat = StandardMaterial3D.new()
	_mark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mark_mat.albedo_color = Color(MARK_COLOR, 0.0)
	var tile := PlaneMesh.new()
	tile.size = Vector2.ONE * 0.92
	_mark = _add_mesh(root, tile, _mark_mat, Vector3.ZERO)
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mark.visible = false


## Cabeza en reposo: { "at", "dir", "open" }.
func _rest_pose() -> Dictionary:
	return {"at": Vector3.UP, "dir": Vector3.FORWARD, "open": 0.1}


func _animate(delta: float) -> void:
	_time += delta
	var to_target := Vector3(_target.x - cell.x, 0, _target.y - cell.y) * Level.CELL_SIZE
	var flat := to_target.normalized()
	var bite_at := to_target + Vector3.UP * 0.24 - flat * 0.1
	var bite_dir := (Vector3.DOWN + flat * 0.35).normalized()
	var open := 0.12
	match state:
		State.WARN:
			if _state_left > STRIKE_TIME:
				# Se echa hacia atrás, temblando, con la boca cada vez más abierta.
				var shake := Vector3(sin(_time * 50.0), 0, cos(_time * 43.0)) * 0.015
				_glide(Vector3.UP * _rear.x - flat * _rear.y + shake, (flat + Vector3.DOWN * 0.35).normalized(),
					7.0, delta)
				_from_at = _head_at
				_from_dir = _head_dir
				open = 0.85
			else:
				var k := clampf(1.0 - _state_left / STRIKE_TIME, 0.0, 1.0)
				_head_at = _from_at.lerp(bite_at, k * k) + Vector3.UP * 0.5 * sin(PI * k)
				_head_dir = _from_dir.lerp(bite_dir, k).normalized()
				open = 0.95
		State.BITE:
			_head_at = bite_at
			_head_dir = bite_dir
		State.STUCK:
			# Tira para soltarse.
			var pull := absf(sin(_time * 8.0)) * 0.05
			_head_at = bite_at + Vector3.UP * pull - flat * pull
			_head_dir = (bite_dir + flat.cross(Vector3.UP) * sin(_time * 11.0) * 0.12).normalized()
		_:
			var pose := _rest_pose()
			_glide(pose["at"], pose["dir"], 5.0, delta)
			open = pose["open"]
	_open = lerpf(_open, open, minf(1.0, delta * (30.0 if state == State.BITE else 9.0)))
	_head.position = _head_at
	var up := Vector3.UP if absf(_head_dir.y) < 0.97 else Vector3.FORWARD
	_head.basis = Basis.looking_at(_head_dir, up)
	_jaws[0].rotation.x = _open
	_jaws[1].rotation.x = -_open
	_place_stem()
	_mark.visible = state == State.WARN
	if _mark.visible:
		var t := clampf(1.0 - _state_left / _warn_total, 0.0, 1.0)
		_mark.position = to_target + Vector3.UP * MARK_HEIGHT
		_mark.scale = Vector3.ONE * lerpf(0.55, 1.0, t)
		_mark_mat.albedo_color.a = lerpf(0.45, 0.85, t)


func _glide(at: Vector3, dir: Vector3, speed: float, delta: float) -> void:
	var k := minf(1.0, delta * speed)
	_head_at = _head_at.lerp(at, k)
	var mixed := _head_dir.lerp(dir, k)
	if mixed.length() > 0.05:
		_head_dir = mixed.normalized()


## Cubos del tallo, en una curva de la base a la nuca.
func _place_stem() -> void:
	var neck := _head_at - _head_dir * _neck
	var away := neck - _stem_base
	var mid := (_stem_base + neck) * 0.5 + Vector3.UP * (0.25 + 0.35 * Vector2(away.x, away.z).length())
	var last := _stem_base
	for i in _stem.size():
		var t := (i + 0.5) / _stem.size()
		var at := _stem_base.lerp(mid, t).lerp(mid.lerp(neck, t), t)
		_stem[i].position = at
		var dir := at - last
		if dir.length() > 0.01 and absf(dir.normalized().y) < 0.98:
			_stem[i].basis = Basis.looking_at(dir, Vector3.UP)
		else:
			_stem[i].basis = Basis.IDENTITY
		last = at
