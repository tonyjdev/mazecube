class_name HintArrow
extends Control
## Flecha de ayuda que señala un botón de la interfaz (ver Game: en el nivel 6,
## si se coge la llave que no toca, al mapa y luego a «Reiniciar»). Sigue al
## botón cada fotograma, va y viene hacia él y funciona también en pausa.

const SIZE := 64.0
const GAP := 10.0
const BOB := 12.0
const BOB_SPEED := 6.0
const FILL := Color(1.0, 0.84, 0.2)
const OUTLINE := Color(0.12, 0.08, 0.04)

var _target: Control
## Hacia dónde apunta la flecha (desde la flecha hacia el botón).
var _dir := Vector2.UP
var _time := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	size = Vector2.ONE * SIZE
	pivot_offset = size * 0.5


## Señala `target`, llegando desde el lado contrario a `dir`.
func point_at(target: Control, dir: Vector2) -> void:
	_target = target
	_dir = dir.normalized()
	_time = 0.0
	visible = true
	_follow()


func hide_arrow() -> void:
	_target = null
	visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	if _target == null or not is_instance_valid(_target) or not _target.is_visible_in_tree():
		modulate.a = 0.0
		return
	modulate.a = 1.0
	_time += delta
	_follow()


func _follow() -> void:
	var rect := _target.get_global_rect()
	var center := rect.get_center()
	# Del centro del botón a su borde, en la dirección de la flecha.
	var half := rect.size * 0.5
	var reach := minf(half.x / maxf(absf(_dir.x), 0.001), half.y / maxf(absf(_dir.y), 0.001))
	var tip := center - _dir * (reach + GAP + BOB * (0.5 + 0.5 * sin(_time * BOB_SPEED)))
	global_position = tip - _dir * SIZE * 0.5 - size * 0.5
	rotation = _dir.angle()


func _draw() -> void:
	# Apunta hacia +x, con la punta en el borde derecho.
	var s := SIZE
	var points := PackedVector2Array([
		Vector2(s, s * 0.5),
		Vector2(s * 0.5, s * 0.08),
		Vector2(s * 0.5, s * 0.32),
		Vector2(0, s * 0.32),
		Vector2(0, s * 0.68),
		Vector2(s * 0.5, s * 0.68),
		Vector2(s * 0.5, s * 0.92),
	])
	draw_colored_polygon(points, FILL)
	var closed := points.duplicate()
	closed.append(points[0])
	draw_polyline(closed, OUTLINE, 4.0, true)
