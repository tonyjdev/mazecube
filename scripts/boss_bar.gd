class_name BossBar
extends Control
## Barra de vida del jefe: como la de fuerza (StrengthBar), pero roja y a todo
## lo ancho, justo encima de ella. Con cada golpe el relleno baja de una vez y
## deja un rastro claro que se consume poco a poco. Al quedarse vacía, se
## desvanece.

const FILL_COLOR := Color(0.9, 0.16, 0.14)
const TRAIL_COLOR := Color(1.0, 0.72, 0.62)
## Lo que tarda el rastro en empezar a bajar y su velocidad (barras/s).
const TRAIL_DELAY := 0.35
const TRAIL_SPEED := 0.5
const FADE_TIME := 0.4

## Vida que se muestra, de 0 a 1.
var value := 1.0:
	set(v):
		v = clampf(v, 0.0, 1.0)
		if v < value:
			_trail_wait = TRAIL_DELAY
		value = v
		_trail = maxf(_trail, value)
## Se ve (el jefe ya ha aparecido). Oculta, sigue ocupando su sitio para que
## el tablero no cambie de tamaño a mitad del nivel.
var shown := false

var _trail := 1.0
var _trail_wait := 0.0
var _back_style := StyleBoxFlat.new()
var _fill_style := StyleBoxFlat.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.0
	_back_style.bg_color = StrengthBar.BACK_COLOR
	_back_style.border_color = StrengthBar.BORDER_COLOR
	_back_style.set_border_width_all(StrengthBar.BORDER_WIDTH)
	_back_style.anti_aliasing = true
	_fill_style.anti_aliasing = true


func _process(delta: float) -> void:
	_trail_wait -= delta
	if _trail_wait <= 0.0:
		_trail = move_toward(_trail, value, TRAIL_SPEED * delta)
	var target := 1.0 if shown and _trail > 0.0 else 0.0
	modulate.a = move_toward(modulate.a, target, delta / FADE_TIME)
	queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	_back_style.set_corner_radius_all(int(size.y * 0.5))
	_back_style.draw(get_canvas_item(), rect)
	var inner := rect.grow(-StrengthBar.BORDER_WIDTH - 1)
	_draw_fill(inner, _trail, TRAIL_COLOR)
	_draw_fill(inner, value, FILL_COLOR)


func _draw_fill(inner: Rect2, amount: float, color: Color) -> void:
	var width := inner.size.x * amount
	if width < 1.0:
		return
	_fill_style.bg_color = color
	# Con poca vida el redondeo no puede ser mayor que la mitad del ancho.
	_fill_style.set_corner_radius_all(int(minf(inner.size.y, width) * 0.5))
	_fill_style.draw(get_canvas_item(), Rect2(inner.position, Vector2(width, inner.size.y)))
