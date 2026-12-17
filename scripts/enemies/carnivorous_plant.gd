class_name CarnivorousPlant
extends Enemy
## Planta carnívora: no se mueve de su casilla y muerde a quien pase cerca.
##
## - El bulbo es sólido, como un muro, y no hace daño. Unos brotes rosas en el
##   suelo marcan las casillas a las que llega (`_reach`): a REACH o menos y
##   sin muros por medio.
## - Cuando el cubo va a pasar por una de ellas, se echa hacia atrás, abre la
##   boca y la casilla se pone roja durante WARN_TIME segundos. El blanco ya no
##   cambia. Los últimos STRIKE_TIME segundos se lanza hacia él.
## - Muerde (BITE_TIME segundos): mata a quien esté en esa casilla.
## - Si falla, se queda STUCK_TIME segundos con los dientes clavados en el
##   suelo, inofensiva y haciendo de obstáculo. Un choque de frente contra la
##   cabeza la destruye (también un dash o un pisotón, en cualquier momento).
## - Solo muerde si se puede esquivar girando una vez, aunque otras plantas
##   estén mordiendo a la vez (ver Enemy._can_dodge): en un pasillo sin
##   salidas no hace nada.
## - Vuelve a salir en su casilla, como los demás enemigos (ver EnemySpawner).

const REACH := 3.2
const WARN_TIME := 1.4
const STRIKE_TIME := 0.28
const BITE_TIME := 0.4
const STUCK_TIME := 2.6
const RETRACT_TIME := 0.6
## Descanso entre mordiscos (al azar entre estos dos valores).
const REST := Vector2(1.2, 2.2)
## Distancia (en casillas) a la que mata al morder: en la de al lado se está a
## salvo.
const HIT_DISTANCE := 0.8
## Está atenta (boca abierta, mirando al cubo) a esta distancia o menos.
const ALERT_DISTANCE := 5.0
const SOUND_RADIUS := 9.0
const SOUND_FALLOFF := 1.6

const STEM_PARTS := 8
const HEAD_SIZE := 0.46
const STEM_COLOR := Color(0.13, 0.40, 0.20)
const LEAF_COLOR := Color(0.16, 0.50, 0.24)
const JAW_COLOR := Color(0.80, 0.14, 0.46)
const SPOT_COLOR := Color(1.0, 0.80, 0.88)
const MOUTH_COLOR := Color(0.98, 0.42, 0.55)
const TOOTH_COLOR := Color(1.0, 0.97, 0.86)
const POT_COLOR := Color(0.45, 0.22, 0.40)
const MARK_COLOR := Color(1.0, 0.12, 0.05)
const MARK_HEIGHT := 0.025
const DEBRIS_PIECES := 16

enum State { REST, WARN, BITE, STUCK, RETRACT }

static var _jaw_mesh: ArrayMesh
static var _leaf_mesh: ArrayMesh

var state := State.REST

var _state_left := 0.0
var _target := Vector2i.ZERO
## Casillas a las que llega.
var _reach := {}
var _time := 0.0
## Cuánto abre la boca (radianes cada mandíbula).
var _open := 0.0
## Cabeza: dónde está y hacia dónde mira, respecto al suelo de su casilla.
var _head_at := Vector3(0, 1.0, 0)
var _head_dir := Vector3.FORWARD
## De dónde sale la cabeza al lanzarse o al recogerse.
var _from_at := Vector3.ZERO
var _from_dir := Vector3.FORWARD
var _head: Node3D
var _jaws: Array[Node3D] = []
var _stem: Array[MeshInstance3D] = []
var _mark: MeshInstance3D
var _mark_mat: StandardMaterial3D
var _jaw_mat: StandardMaterial3D


func _init() -> void:
	lethal = false
	solid = true
	float_height = 0.0
	_time = randf() * 10.0
	_rest()


func setup(target_level: Level, start: Vector2i) -> void:
	super(target_level, start)
	_target = start
	var floor_near := func(c: Vector2i) -> bool:
		return level.has_floor(c) and Vector2(c).distance_to(Vector2(start)) <= REACH
	_reach = _distances(start, floor_near)
	_reach.erase(start)
	_add_sprouts()


func _process(delta: float) -> void:
	if level != null and not is_appearing() and not level.are_enemies_frozen():
		_update_attack(delta)
	super(delta)


func _update_attack(delta: float) -> void:
	_state_left -= delta
	match state:
		State.REST:
			if _state_left <= 0.0:
				_try_bite()
		State.WARN:
			if _state_left <= 0.0:
				_play("plant_bite")
				_enter(State.BITE, BITE_TIME)
		State.BITE:
			if _state_left <= 0.0:
				_enter(State.STUCK, STUCK_TIME)
		State.STUCK:
			if _state_left <= 0.0:
				_enter(State.RETRACT, RETRACT_TIME)
		State.RETRACT:
			if _state_left <= 0.0:
				_rest()


func _rest() -> void:
	state = State.REST
	_state_left = randf_range(REST.x, REST.y)


func _enter(next: State, duration: float) -> void:
	state = next
	_state_left = duration
	_from_at = _head_at
	_from_dir = _head_dir
	level.solid_cells_changed()


func _try_bite() -> void:
	if cube == null or not cube.is_vulnerable() or cube.is_appearing():
		return
	var aim := _landing_spot(WARN_TIME)
	if aim.is_empty() or not _can_dodge(aim["cell"], aim["time"]):
		return
	_target = aim["cell"]
	_play("plant_warn")
	_enter(State.WARN, aim["time"])


## No muerde donde no se puede girar (teletransportes) ni en las casillas de
## inicio, la meta o la puerta de la tienda.
func _can_land(target: Vector2i) -> bool:
	return _reach.has(target) and super(target) and not level.enemy_at(target)


func pending_strike() -> Vector3:
	return Vector3(_target.x, _target.y, _state_left) if state == State.WARN else Vector3.INF


func on_cube_died() -> void:
	if state == State.WARN:
		_enter(State.RETRACT, RETRACT_TIME)


func touches_cube(cube_pos: Vector2) -> bool:
	return state == State.BITE and Vector2(_target).distance_to(cube_pos) < HIT_DISTANCE


func is_stunned() -> bool:
	return state == State.STUCK


## Solo en la cabeza: el bulbo es como un muro.
func is_stunned_at(target: Vector2i) -> bool:
	return is_stunned() and target == _target


func take_hit() -> void:
	level.destroy_enemies_at(_target)


## El bulbo y, mordiendo o clavada, la cabeza.
func occupies(target: Vector2i) -> bool:
	return target == cell or target == target_cell()


func target_cell() -> Vector2i:
	return _target if state == State.BITE or state == State.STUCK else cell


## Donde salen sus monedas: la cabeza si está clavada.
func board_position() -> Vector2:
	return Vector2(target_cell())


func _play(sound: String) -> void:
	var volume := level.sound_volume(cell, SOUND_RADIUS, SOUND_FALLOFF)
	if not is_nan(volume):
		Sfx.play(sound, 0.08, volume)


# --- Aspecto -----------------------------------------------------------------

func _dissolve_color() -> Color:
	return JAW_COLOR.lightened(0.3)


func _build_visual() -> Node3D:
	_init_shared()
	var root := Node3D.new()
	var pot := CylinderMesh.new()
	pot.top_radius = 0.22
	pot.bottom_radius = 0.36
	pot.height = 0.34
	pot.radial_segments = 6
	pot.rings = 1
	_add_mesh(root, pot, _make_material(POT_COLOR), Vector3(0, 0.17, 0))
	var leaf_mat := _make_material(LEAF_COLOR)
	for i in 6:
		var leaf := _add_mesh(root, _leaf_mesh, leaf_mat, Vector3.ZERO)
		leaf.rotation.y = TAU * (i + 0.5) / 6
		leaf.position = Vector3(0, 0.14 + 0.08 * (i % 2), 0)
	var stem_mat := _make_material(STEM_COLOR)
	for i in STEM_PARTS:
		var part := BoxMesh.new()
		part.size = Vector3.ONE * lerpf(0.24, 0.18, i / float(STEM_PARTS - 1))
		_stem.append(_add_mesh(root, part, stem_mat, Vector3.ZERO))
	_head = Node3D.new()
	root.add_child(_head)
	_jaw_mat = _make_material(JAW_COLOR)
	var mouth_mat := _make_material(MOUTH_COLOR, 0.25)
	var tooth_mat := _make_material(TOOTH_COLOR, 0.15)
	var tooth := CylinderMesh.new()
	tooth.top_radius = 0.0
	tooth.bottom_radius = 0.065
	tooth.height = 0.24
	tooth.radial_segments = 4
	tooth.rings = 1
	# Mira a -Z local. Cada mandíbula gira por detrás, en la bisagra.
	for side: float in [1.0, -1.0]:
		var hinge := Node3D.new()
		hinge.position.z = HEAD_SIZE * 0.8
		_head.add_child(hinge)
		_jaws.append(hinge)
		var jaw := _add_mesh(hinge, _jaw_mesh, _jaw_mat, Vector3(0, 0, -HEAD_SIZE * 0.8))
		jaw.scale = Vector3(HEAD_SIZE, HEAD_SIZE * 0.75, HEAD_SIZE * 1.15)
		if side < 0.0:
			jaw.rotation.z = PI
		var inner := CylinderMesh.new()
		inner.top_radius = HEAD_SIZE * 0.84
		inner.bottom_radius = HEAD_SIZE * 0.84
		inner.height = 0.02
		inner.radial_segments = 6
		inner.rings = 1
		var gum := _add_mesh(hinge, inner, mouth_mat, Vector3(0, -0.015 * side, -HEAD_SIZE * 0.8))
		gum.scale.z = 1.15
		for k in 5:
			var angle := (k - 2) * 0.62 + (0.15 if side < 0.0 else -0.15)
			var fang := _add_mesh(hinge, tooth, tooth_mat, Vector3(sin(angle) * HEAD_SIZE * 0.82, -0.08 * side,
				-HEAD_SIZE * 0.8 - cos(angle) * HEAD_SIZE * 0.95))
			if side > 0.0:
				fang.rotation.x = PI
	# Ojos y lunares, sobre la mandíbula de arriba: desde la cámara se ve hacia
	# dónde mira.
	var upper := _jaws[0]
	var white := _make_material(Color.WHITE, 0.3)
	var black := _make_material(Color(0.08, 0.03, 0.06))
	var spot_mat := _make_material(SPOT_COLOR)
	var box := BoxMesh.new()
	for side: float in [-1.0, 1.0]:
		var eye := _add_mesh(upper, box, white, Vector3(side * 0.17, 0.30, -HEAD_SIZE * 0.95))
		eye.scale = Vector3(0.17, 0.17, 0.17)
		var pupil := _add_mesh(upper, box, black, eye.position + Vector3(0, 0.045, -0.055))
		pupil.scale = Vector3(0.09, 0.10, 0.09)
	for at: Vector3 in [Vector3(0.0, 0.31, -0.22), Vector3(-0.27, 0.20, -0.26), Vector3(0.27, 0.20, -0.26),
			Vector3(0.0, 0.22, 0.02)]:
		var spot := _add_mesh(upper, box, spot_mat, at)
		spot.scale = Vector3(0.12, 0.05, 0.12)
		spot.rotation = Vector3(0.5 * signf(at.z + 0.1), PI * 0.25, -at.x * 2.2)
	_mark_mat = StandardMaterial3D.new()
	_mark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mark_mat.albedo_color = Color(MARK_COLOR, 0.0)
	var tile := PlaneMesh.new()
	tile.size = Vector2.ONE * 0.92
	_mark = _add_mesh(root, tile, _mark_mat, Vector3.ZERO)
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mark.visible = false
	return root


## Brotes en las casillas a las que llega, para ver hasta dónde muerde.
func _add_sprouts() -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.075
	cone.height = 0.17
	cone.radial_segments = 4
	cone.rings = 1
	cone.material = _make_material(MOUTH_COLOR, 0.2)
	var sprouts := MultiMesh.new()
	sprouts.transform_format = MultiMesh.TRANSFORM_3D
	sprouts.mesh = cone
	var spots: Array[Vector2] = []
	for c: Vector2i in _reach:
		if not level.enemy_can_pass(c):
			continue
		for corner: Vector2 in [Vector2(-0.36, -0.36), Vector2(0.36, 0.36)]:
			spots.append(Vector2(c - cell) + corner)
	sprouts.instance_count = spots.size()
	for i in spots.size():
		sprouts.set_instance_transform(i, Transform3D(Basis(Vector3.UP, i * 1.3),
			Vector3(spots[i].x * Level.CELL_SIZE, 0.08, spots[i].y * Level.CELL_SIZE)))
	var node := MultiMeshInstance3D.new()
	node.multimesh = sprouts
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _add_mesh(parent: Node3D, mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.set_surface_override_material(0, material)
	part.position = at
	parent.add_child(part)
	return part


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
				_glide(Vector3.UP * 1.35 - flat * 0.35 + shake, (flat + Vector3.DOWN * 0.35).normalized(), 7.0, delta)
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
			var look := Vector3(sin(_time * 0.5), -0.1, cos(_time * 0.5))
			if cube and cube.is_alive():
				var to_cube := cube_position() - Vector2(cell)
				if to_cube.length() <= ALERT_DISTANCE and to_cube.length() > 0.1:
					look = Vector3(to_cube.x, -0.25 * to_cube.length(), to_cube.y).normalized()
					open = 0.3 + 0.08 * sin(_time * 4.0)
			var sway := Vector3(sin(_time * 1.7), 0.35 * sin(_time * 2.3), cos(_time * 1.3)) * 0.08
			_glide(Vector3(look.x * 0.2, 1.05, look.z * 0.2) + sway, look, 5.0, delta)
	_open = lerpf(_open, open, minf(1.0, delta * (30.0 if state == State.BITE else 9.0)))
	_head.position = _head_at
	var up := Vector3.UP if absf(_head_dir.y) < 0.97 else Vector3.FORWARD
	_head.basis = Basis.looking_at(_head_dir, up)
	_jaws[0].rotation.x = _open
	_jaws[1].rotation.x = -_open
	_place_stem()
	_mark.visible = state == State.WARN
	if _mark.visible:
		var t := clampf(1.0 - _state_left / WARN_TIME, 0.0, 1.0)
		_mark.position = to_target + Vector3.UP * MARK_HEIGHT
		_mark.scale = Vector3.ONE * lerpf(0.55, 1.0, t)
		_mark_mat.albedo_color.a = lerpf(0.45, 0.85, t)


func _glide(at: Vector3, dir: Vector3, speed: float, delta: float) -> void:
	var k := minf(1.0, delta * speed)
	_head_at = _head_at.lerp(at, k)
	var mixed := _head_dir.lerp(dir, k)
	if mixed.length() > 0.05:
		_head_dir = mixed.normalized()


## Cubos del tallo, en una curva del bulbo a la nuca.
func _place_stem() -> void:
	var base := Vector3(0, 0.32, 0)
	var neck := _head_at - _head_dir * HEAD_SIZE * 0.8
	var mid := (base + neck) * 0.5 + Vector3.UP * (0.25 + 0.35 * Vector2(neck.x, neck.z).length())
	var last := base
	for i in _stem.size():
		var t := (i + 0.5) / _stem.size()
		var at := base.lerp(mid, t).lerp(mid.lerp(neck, t), t)
		_stem[i].position = at
		var dir := at - last
		if dir.length() > 0.01 and absf(dir.normalized().y) < 0.98:
			_stem[i].basis = Basis.looking_at(dir, Vector3.UP)
		else:
			_stem[i].basis = Basis.IDENTITY
		last = at


func _add_debris(debris: EnemyDebris, _center: Vector3) -> void:
	_burst(debris, _jaw_mesh, _jaw_mat, _head_at, DEBRIS_PIECES, 0.07, 0.17, 1.0, 0.2, 1.4, 3.2, true)
	_burst(debris, _stem[0].mesh, _stem[0].get_active_material(0), Vector3.UP * 0.4, 8, 0.6, 1.0, 0.1, 0.15,
		1.0, 2.4, false)


func _destroy_sound() -> String:
	return "splat"


## Mandíbula: media esfera de caras planas, de radio 1, con la cúpula hacia
## arriba. Hoja: un rombo doblado que sale hacia -Z.
static func _init_shared() -> void:
	if _jaw_mesh:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var point := func(ring: int, i: int) -> Vector3:
		var angle := TAU * (i + 0.5 * ring) / 6
		var radius: float = [1.0, 0.72][ring]
		return Vector3(sin(angle) * radius, [-0.02, 0.62][ring], cos(angle) * radius)
	var top := Vector3(0, 0.88, 0)
	var below := Vector3(0, -0.02, 0)
	for i in 6:
		_add_flat_triangle(st, point.call(0, i), point.call(0, i + 1), point.call(1, i))
		_add_flat_triangle(st, point.call(0, i + 1), point.call(1, i + 1), point.call(1, i))
		_add_flat_triangle(st, point.call(1, i), point.call(1, i + 1), top)
		_add_flat_triangle(st, point.call(0, i), point.call(0, i + 1), below)
	_jaw_mesh = st.commit()
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Pirámide tumbada: dos caras por arriba y dos por abajo.
	var root_point := Vector3(0, 0, -0.12)
	var tip := Vector3(0, -0.05, -0.52)
	var left := Vector3(-0.13, 0.05, -0.32)
	var right := Vector3(0.13, 0.05, -0.32)
	var high := Vector3(0, 0.10, -0.31)
	var low := Vector3(0, 0.0, -0.31)
	var center := (root_point + tip + left + right + high + low) / 6.0
	for tri: Array in [[root_point, left, high], [left, tip, high], [tip, right, high], [right, root_point, high],
			[root_point, left, low], [left, tip, low], [tip, right, low], [right, root_point, low]]:
		var normal: Vector3 = (tri[1] - tri[0]).cross(tri[2] - tri[0]).normalized()
		var order := [0, 1, 2]
		# Frontal en Godot: orden horario visto desde fuera.
		if normal.dot((tri[0] + tri[1] + tri[2]) / 3.0 - center) > 0.0:
			order = [0, 2, 1]
		else:
			normal = -normal
		for k: int in order:
			st.set_normal(normal)
			st.add_vertex(tri[k])
	_leaf_mesh = st.commit()
