class_name TurnGuide
extends Node3D
## Guía de los giros de los niveles para aprender a manejar el cubo (campo
## "guided_turns" del nivel, ver Levels): mientras el cubo entra en la casilla
## de un giro guiado con su rumbo, está activa. Encima del cubo, una flecha roja
## tumbada recorre el camino que hay que seguir, una y otra vez: sale recta hacia
## donde avanza, dobla la esquina (primero la punta y luego la cola, en forma de
## L) y acaba recta hacia donde hay que ir; abajo, otra señala el control que hay que pulsar. Game pone la cámara
## lenta y solo deja pedir ese giro (ver Game._press_side).
##
## Si no se hace el giro, el cubo rebota en la esquina y, cuando vuelve a pasar
## por ella con el mismo rumbo, la guía sale otra vez.
##
## Con "guide": "arrow" en el nivel solo sale la flecha del cubo: sin cámara lenta
## ni flecha del control, y con todos los controles libres. Sale una casilla antes;
## si se pulsa ya el lado que señala, el giro se guarda hasta llegar a la esquina
## (pedido antes, se descartaría contra el muro).
##
## "guide_alpha" (de 0 a 1) hace transparente la flecha del cubo. Con "guide_fade",
## cada giro guiado que se hace bien la aclara un poco más, y tras ese número de
## giros ya no sale (al reiniciar el nivel, vuelve a empezar).
##
## Un giro con "before_key" o "after_key" (color de una llave) solo se enseña antes
## o después de haberla cogido.

## La guía aparece (con el lado que hay que pulsar) o desaparece.
signal started(side: int)
signal ended

const COLOR := Color(1.0, 0.04, 0.04)
const OUTLINE := Color.WHITE
## Altura de la flecha sobre el suelo (el cubo mide 1).
const HEIGHT := 1.7
## Ciclo de la flecha, en segundos reales (no los frena la cámara lenta):
## quieta hacia el rumbo, doblando la esquina y quieta hacia el lado.
const HOLD_TIME := 0.2
const TURN_TIME := 0.75
const AIM_TIME := 0.3
## Con solo la flecha, el ciclo va más deprisa: cabe en las dos casillas que se ve.
const ARROW_ONLY_SPEED := 1.6
## Medidas de la flecha: largo total, punta (largo y medio ancho) y medio ancho
## de la cola.
const LENGTH := 1.4
const HEAD_LENGTH := 0.55
const HEAD_HALF := 0.48
const TAIL_HALF := 0.19
const OUTLINE_WIDTH := 0.08
## Radio de la curva del camino y tramos en que se divide la cola para doblarla.
const CURVE_RADIUS := 0.26
const TAIL_STEPS := 14
## Cuánto se queda la flecha encima del cubo mientras recorre el camino (1 = su
## centro no se mueve).
const PINNED := 0.75


var _cube: RollingCube
var _turns: Array = []
## Solo la flecha del cubo (ver la descripción de la clase).
var _arrow_only := false
var _materials: Array[StandardMaterial3D] = []
## Opacidad inicial de la flecha, giros en que desaparece (0 = nunca) y giros
## guiados que ya se han hecho.
var _alpha := 1.0
var _fade_turns := 0
var _done_turns := 0
## Giro guiado en curso y el que ya se ha pedido ({} si no hay): este no vuelve a
## salir hasta que el cubo pase la esquina.
var _current := {}
var _answered := {}
## El giro pedido espera a que el cubo llegue a la esquina.
var _queued := false
var _started_at := 0
## Mallas del borde y del relleno, que se rehacen en cada fotograma.
var _border: ArrayMesh
var _fill: ArrayMesh
## Flecha del control: va y viene sobre un hueco vacío junto a la indicación.
var _control_arrow: HintArrow
var _spots := {}


## La flecha del control va en `ui`, la interfaz de la partida: se oculta con ella
## en la pausa.
func setup(cube: RollingCube, ui: CanvasLayer) -> void:
	_cube = cube
	cube.turn_applied.connect(_on_turn_applied)
	visible = false
	_border = _add_shape(OUTLINE, 100)
	_fill = _add_shape(COLOR, 101)
	for side: int in [RollingCube.TURN_LEFT, RollingCube.TURN_RIGHT]:
		var spot := Control.new()
		spot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var x := 0.0 if side == RollingCube.TURN_LEFT else 1.0
		spot.anchor_left = x
		spot.anchor_right = x
		spot.anchor_top = 1.0
		spot.anchor_bottom = 1.0
		# Un punto cerca del borde, encima de «← Izquierda» o «Derecha →».
		spot.offset_left = 28.0 * -side
		spot.offset_right = spot.offset_left
		spot.offset_top = -150.0
		spot.offset_bottom = -150.0
		ui.add_child(spot)
		_spots[side] = spot
	_control_arrow = HintArrow.new()
	_control_arrow.fill = COLOR
	_control_arrow.outline = OUTLINE
	_control_arrow.scale = Vector2.ONE * 2.0
	ui.add_child(_control_arrow)


## Giros guiados del nivel que empieza (sin "guided_turns", ninguno).
func start_level(data: Dictionary) -> void:
	_stop()
	_answered = {}
	_queued = false
	_turns = data.get("guided_turns", [])
	_arrow_only = data.get("guide", "") == "arrow"
	_alpha = data.get("guide_alpha", 1.0)
	_fade_turns = data.get("guide_fade", 0)
	_done_turns = 0
	_apply_alpha()


## Pinta la guía en `at` para que sus materiales queden listos (ver Game.warm_up).
func warm_up(at: Vector3) -> void:
	global_position = at
	var points := _arrow_points(0.5, 1)
	var vertices := PackedVector2Array()
	for index in Geometry2D.triangulate_polygon(points):
		vertices.append(points[index])
	_set_shape(_fill, vertices)
	_set_shape(_border, _outline_of(points))
	visible = true
	_control_arrow.point_at(_spots[RollingCube.TURN_RIGHT], Vector2.RIGHT)


func end_warm_up() -> void:
	visible = false
	_control_arrow.hide_arrow()


func _has_faded() -> bool:
	return _fade_turns > 0 and _done_turns >= _fade_turns


func _apply_alpha() -> void:
	var left := 1.0 - float(_done_turns) / _fade_turns if _fade_turns > 0 else 1.0
	for material in _materials:
		material.albedo_color.a = _alpha * maxf(left, 0.0)


## Cuenta el giro si es el que enseña la guía en esa casilla.
func _on_turn_applied(direction: Vector2i) -> void:
	for turn: Dictionary in _turns:
		if turn["cell"] == _cube.cell and RollingCube.turned(turn["heading"], turn["turn"]) == direction \
				and _key_matches(turn):
			_done_turns += 1
			_apply_alpha()
			return


## El nivel enseña a girar.
func has_turns() -> bool:
	return not _turns.is_empty()


## Solo valen los giros que pide la guía, y en su momento.
func locks_input() -> bool:
	return not _turns.is_empty() and not _arrow_only


func is_active() -> bool:
	return not _current.is_empty()


## Se ha pulsado `side`: true si es el giro que toca ahora (y la guía se va).
func accept(side: int) -> bool:
	if _current.is_empty() or _current["turn"] != side:
		return false
	_answered = _current
	_stop()
	return true


## Con solo la flecha: si `side` es el giro que señala, lo guarda hasta la esquina
## y devuelve true.
func queue(side: int) -> bool:
	_queued = false
	if not _arrow_only or not accept(side):
		return false
	_queued = true
	return true


## Olvida el giro guardado (se ha pedido otra cosa).
func cancel_queued() -> void:
	if _queued:
		_queued = false
		_answered = {}


## Actualiza la guía; la llama Game en cada fotograma, sin contar la pausa.
func update() -> void:
	var turn := _turn_ahead()
	if turn != _answered:
		_answered = {}
		_queued = false
	elif not turn.is_empty():
		if _queued and _cube.roll_target() == turn["cell"]:
			_queued = false
			_cube.request_turn(turn["turn"])
		return
	if turn != _current:
		_stop()
	if turn.is_empty():
		return
	if _current.is_empty():
		_current = turn
		_started_at = Time.get_ticks_msec()
		visible = true
		var side: int = turn["turn"]
		if not _arrow_only:
			_control_arrow.point_at(_spots[side], Vector2(side, 0))
			started.emit(side)
	_animate()


## Giro guiado de la casilla a la que está llegando el cubo (con solo la flecha,
## también desde una antes), si va con su rumbo.
func _turn_ahead() -> Dictionary:
	if _cube.is_finished or _cube.is_appearing() or _has_faded():
		return {}
	for turn: Dictionary in _turns:
		if turn["heading"] != _cube.heading or not _key_matches(turn):
			continue
		var target := _cube.roll_target()
		if turn["cell"] == target or (_arrow_only and turn["cell"] == target + _cube.heading):
			return turn
	return {}


func _key_matches(turn: Dictionary) -> bool:
	if turn.has("before_key"):
		return not _has_got_key(turn["before_key"])
	return not turn.has("after_key") or _has_got_key(turn["after_key"])


## La lleva o ya ha abierto su puerta.
func _has_got_key(color: String) -> bool:
	return _cube.held_key == color or not _cube.level.has_door(color)


func _stop() -> void:
	if _current.is_empty():
		return
	_current = {}
	visible = false
	_control_arrow.hide_arrow()
	if not _arrow_only:
		ended.emit()


func _animate() -> void:
	var at := _cube._body.global_position
	global_position = Vector3(at.x, _cube.global_position.y + HEIGHT, at.z)
	var speed := ARROW_ONLY_SPEED if _arrow_only else 1.0
	var time := fmod((Time.get_ticks_msec() - _started_at) / 1000.0 * speed, HOLD_TIME + TURN_TIME + AIM_TIME)
	var t := smoothstep(0.0, 1.0, clampf((time - HOLD_TIME) / TURN_TIME, 0.0, 1.0))
	rotation = Vector3(0.0, -Vector2(_current["heading"]).angle(), 0.0)
	var points := _arrow_points(t, int(_current["turn"]))
	var vertices := PackedVector2Array()
	for index in Geometry2D.triangulate_polygon(points):
		vertices.append(points[index])
	_set_shape(_fill, vertices)
	_set_shape(_border, _outline_of(points))


## Contorno de la flecha en el momento `t` (de 0 a 1) de su recorrido, en el plano
## (x hacia el rumbo, y hacia su derecha), con el cubo en el origen.
func _arrow_points(t: float, side: int) -> PackedVector2Array:
	var half_curve := CURVE_RADIUS * PI * 0.25
	# De tener la punta justo antes de la curva a tener la cola justo después.
	var tail := lerpf(-half_curve - LENGTH, half_curve, t)
	var neck := tail + LENGTH - HEAD_LENGTH
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in TAIL_STEPS + 1:
		var at := lerpf(tail, neck, float(i) / TAIL_STEPS)
		var across := _path_direction(at, side).orthogonal() * TAIL_HALF
		left.append(_path_point(at, side) + across)
		right.append(_path_point(at, side) - across)
	var base := _path_point(neck, side)
	var forward := _path_direction(neck, side)
	left.append(base + forward.orthogonal() * HEAD_HALF)
	left.append(base + forward * HEAD_LENGTH)
	left.append(base - forward.orthogonal() * HEAD_HALF)
	right.reverse()
	left.append_array(right)
	var offset := _path_point(tail + LENGTH * 0.5, side) * PINNED
	for i in left.size():
		left[i] -= offset
	return left


## Camino de la flecha: recto hacia +x, curva y recto hacia `side`. `at` es la
## distancia recorrida, con 0 en la mitad de la curva.
func _path_point(at: float, side: int) -> Vector2:
	var half_curve := CURVE_RADIUS * PI * 0.25
	if at <= -half_curve:
		return Vector2(at + half_curve - CURVE_RADIUS, 0.0)
	if at >= half_curve:
		return Vector2(0.0, side * (CURVE_RADIUS + at - half_curve))
	var angle := (at + half_curve) / CURVE_RADIUS
	return Vector2(sin(angle) - 1.0, side * (1.0 - cos(angle))) * CURVE_RADIUS


func _path_direction(at: float, side: int) -> Vector2:
	var half_curve := CURVE_RADIUS * PI * 0.25
	return Vector2.from_angle(side * clampf((at + half_curve) / CURVE_RADIUS, 0.0, PI * 0.5))


## Franja alrededor del contorno, en triángulos. No pasa por debajo del relleno: con
## la flecha transparente, lo aclararía.
func _outline_of(points: PackedVector2Array) -> PackedVector2Array:
	var outward := -1.0 if Geometry2D.is_polygon_clockwise(points) else 1.0
	var outer := PackedVector2Array()
	for i in points.size():
		var before := (points[i] - points[i - 1]).normalized().orthogonal() * outward
		var after := (points[(i + 1) % points.size()] - points[i]).normalized().orthogonal() * outward
		outer.append(points[i] + (before + after) / maxf(1.0 + before.dot(after), 0.4) * OUTLINE_WIDTH)
	var triangles := PackedVector2Array()
	for i in points.size():
		var next := (i + 1) % points.size()
		triangles.append_array([points[i], outer[i], outer[next], points[i], outer[next], points[next]])
	return triangles


## Pone en la malla esos triángulos, tumbados.
func _set_shape(mesh: ArrayMesh, triangles: PackedVector2Array) -> void:
	var vertices := PackedVector3Array()
	for point in triangles:
		vertices.append(Vector3(point.x, 0.0, point.y))
	mesh.clear_surfaces()
	if vertices.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


## Figura plana que se ve siempre, por encima del cubo y los muros.
func _add_shape(color: Color, priority: int) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.no_depth_test = true
	material.render_priority = priority
	material.albedo_color = color
	_materials.append(material)
	var shape := MeshInstance3D.new()
	shape.mesh = mesh
	shape.material_override = material
	shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shape)
	return mesh
