class_name AbilityTutorial
extends Control
## Enseña el gesto de una habilidad recién conseguida (ver Game._update_tutorial):
## con la partida detenida y oscurecida, una mano lo repite una y otra vez hasta
## que el jugador lo hace.
##
## Dash, pisotón e inmunidad: un círculo marca dónde se apoya el dedo y una
## flecha, el camino que tiene que hacer; la mano lo recorre. Media vuelta: dos
## círculos, uno en cada mitad de la pantalla, que dos manos pulsan a la vez.
##
## Solo dibuja: los gestos los reconoce Game, igual que durante la partida.

const HAND := preload("res://ui/hand_point.svg")
## La punta del dedo en el dibujo de la mano.
const FINGERTIP := Vector2(59, 16)
const HAND_SCALE := 1.15
const HAND_TILT := -0.2
const DIM := Color(0.05, 0.04, 0.03, 0.55)
const COLOR := TurnGuide.COLOR
const OUTLINE := Color.WHITE
## Punto de partida (fracción de la pantalla) y recorrido (fracción de su alto) de
## cada deslizamiento.
const SWIPES := {
	Abilities.DASH: [Vector2(0.72, 0.8), Vector2(0.0, -0.4)],
	Abilities.STOMP: [Vector2(0.72, 0.4), Vector2(0.0, 0.4)],
	Abilities.IMMUNITY: [Vector2(0.38, 0.62), Vector2(0.55, 0.0)],
}
const TAPS: Array[Vector2] = [Vector2(0.2, 0.62), Vector2(0.8, 0.62)]
const CIRCLE_RADIUS := 34.0
const LINE_WIDTH := 20.0
const HEAD_LENGTH := 52.0
const HEAD_HALF := 42.0
const BORDER := 6.0
## Ciclo en segundos: aparece la mano, pulsa, recorre la flecha (o mantiene la
## pulsación), se levanta y espera.
const APPEAR_TIME := 0.35
const PRESS_TIME := 0.15
const MOVE_TIME := 0.5
const LIFT_TIME := 0.25
const WAIT_TIME := 0.35

## Habilidad que se está enseñando ("" si ninguna).
var ability := ""
var _started_at := 0
var _title: Label
var _text: Label


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	box.offset_left = 220.0
	box.offset_right = -220.0
	box.offset_top = 96.0
	add_child(box)
	_title = _add_label(box, 44)
	_title.add_theme_color_override("font_color", Shop.GOLD)
	_text = _add_label(box, 28)


func _add_label(box: Control, font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", 10)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(label)
	return label


func open(id: String) -> void:
	ability = id
	_title.text = Shop.NAME_KEYS[id]
	_text.text = "SHOP_%s_DESC" % id.to_upper()
	_started_at = Time.get_ticks_msec()
	visible = true


func close() -> void:
	ability = ""
	visible = false


func is_open() -> bool:
	return ability != ""


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	if ability == "":
		return
	draw_rect(Rect2(Vector2.ZERO, size), DIM)
	var cycle := APPEAR_TIME + PRESS_TIME + MOVE_TIME + LIFT_TIME + WAIT_TIME
	var time := fmod((Time.get_ticks_msec() - _started_at) / 1000.0, cycle)
	if ability == Abilities.REVERSE:
		for i in TAPS.size():
			_draw_circle_mark(TAPS[i] * size, time)
		for i in TAPS.size():
			_draw_hand(TAPS[i] * size, time, i == 0)
		return
	var from: Vector2 = SWIPES[ability][0] * size
	var path: Vector2 = SWIPES[ability][1] * size.y
	_draw_arrow(from, path)
	_draw_circle_mark(from, time)
	var moved := smoothstep(0.0, 1.0, _phase(time, APPEAR_TIME + PRESS_TIME, MOVE_TIME))
	_draw_hand(from + path * moved, time, false)


## Avance (de 0 a 1) del tramo del ciclo que empieza en `start`.
func _phase(time: float, start: float, duration: float) -> float:
	return clampf((time - start) / duration, 0.0, 1.0)


## Punto en que se apoya el dedo, con una onda al pulsar.
func _draw_circle_mark(center: Vector2, time: float) -> void:
	draw_circle(center, CIRCLE_RADIUS + BORDER, OUTLINE, true, -1.0, true)
	draw_circle(center, CIRCLE_RADIUS, COLOR, true, -1.0, true)
	draw_circle(center, CIRCLE_RADIUS * 0.45, OUTLINE, true, -1.0, true)
	var wave := _phase(time, APPEAR_TIME + PRESS_TIME * 0.6, 0.5)
	if wave > 0.0 and wave < 1.0:
		draw_arc(center, CIRCLE_RADIUS * (1.0 + wave * 1.4), 0.0, TAU, 48,
			Color(OUTLINE, 1.0 - wave), 8.0 * (1.0 - wave) + 1.0, true)


func _draw_arrow(from: Vector2, path: Vector2) -> void:
	var forward := path.normalized()
	var side := forward.orthogonal()
	var tip := from + path
	var neck := tip - forward * HEAD_LENGTH
	var half := side * LINE_WIDTH * 0.5
	var points := PackedVector2Array([from + half, neck + half, neck + side * HEAD_HALF, tip,
		neck - side * HEAD_HALF, neck - half, from - half])
	draw_colored_polygon(Geometry2D.offset_polygon(points, BORDER, Geometry2D.JOIN_ROUND)[0], OUTLINE)
	draw_colored_polygon(points, COLOR)


## La mano, con la punta del dedo en `at`: baja, pulsa y, al final, se levanta.
func _draw_hand(at: Vector2, time: float, mirrored: bool) -> void:
	var shown := _phase(time, 0.0, APPEAR_TIME)
	var pressed := _phase(time, APPEAR_TIME, PRESS_TIME)
	var lifted := _phase(time, APPEAR_TIME + PRESS_TIME + MOVE_TIME, LIFT_TIME)
	var up := 1.0 - pressed + lifted
	var zoom := HAND_SCALE * (1.0 + 0.18 * up)
	var flip := -1.0 if mirrored else 1.0
	draw_set_transform(at + Vector2(14.0 * flip, 26.0) * up, HAND_TILT * flip, Vector2(zoom * flip, zoom))
	draw_texture(HAND, -FINGERTIP, Color(1, 1, 1, shown * (1.0 - lifted)))
	draw_set_transform_matrix(Transform2D.IDENTITY)
