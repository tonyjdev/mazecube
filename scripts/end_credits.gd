class_name EndCredits
extends CanvasLayer
## Créditos del final del juego (ver Ending): suben por la pantalla, como en el
## cine, hasta que el agradecimiento queda en el centro. Emite `finished` al
## acabar o al pulsar el botón de salir. Tocar fuera del botón no hace nada.

signal finished

## Píxeles por segundo (la pantalla mide 720 de alto).
const SPEED := 75.0
const WIDTH := 900.0
const FADE_TIME := 1.2
## Segundos con el agradecimiento quieto en el centro antes de salir.
const HOLD_TIME := 6.0
const TITLE := "ROLL TO THE END\nOF THE WORLD"
const SHADE := Color(0.03, 0.05, 0.12, 0.5)

var _root: Control
var _column: VBoxContainer
var _thanks: Label
var _exit: Button
var _scrolled := 0.0
var _hold := 0.0
var _done := false


func _ready() -> void:
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.modulate.a = 0.0
	add_child(_root)
	var shade := ColorRect.new()
	shade.color = SHADE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	_build_column()
	_exit = Button.new()
	_exit.text = "ENDING_EXIT"
	_exit.custom_minimum_size = Vector2(220, 64)
	_root.add_child(_exit)
	_exit.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 28)
	_exit.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_exit.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_exit.pressed.connect(func() -> void:
		Sfx.play("click")
		finish())
	if not OS.has_feature("mobile"):
		_exit.grab_focus.call_deferred()
	_place()
	create_tween().tween_property(_root, "modulate:a", 1.0, FADE_TIME)


func _build_column() -> void:
	_column = VBoxContainer.new()
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.custom_minimum_size.x = WIDTH
	_column.add_theme_constant_override("separation", 130)
	_root.add_child(_column)
	_column.add_child(_make_label(TITLE, 60))
	var text := RichTextLabel.new()
	text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	text.bbcode_enabled = true
	text.fit_content = true
	text.scroll_active = false
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_theme_constant_override("outline_size", 8)
	text.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.1, 0.8))
	text.text = "[center]%s[/center]" % Credits.entries_text(2).strip_edges()
	_column.add_child(text)
	_thanks = _make_label(tr("ENDING_THANKS"), 48)
	_column.add_child(_thanks)


func _make_label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
	label.theme_type_variation = &"TitleLabel"
	label.add_theme_font_size_override("font_size", font_size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _process(delta: float) -> void:
	if _done:
		return
	_scrolled += minf(delta, 0.05) * SPEED
	if _place():
		_hold += delta
		if _hold >= HOLD_TIME:
			finish()


## Coloca la columna según lo que ha subido. Devuelve si ya ha llegado arriba,
## con el agradecimiento en el centro.
func _place() -> bool:
	var screen := _root.size
	var travel := screen.y * 0.5 + _thanks.position.y + _thanks.size.y * 0.5
	_scrolled = minf(_scrolled, travel)
	_column.position = Vector2((screen.x - _column.size.x) * 0.5, screen.y - _scrolled)
	return _thanks.position.y > 0.0 and _scrolled >= travel


func finish() -> void:
	if _done:
		return
	_done = true
	_exit.disabled = true
	finished.emit()
