class_name StatsPanel
extends ColorRect
## Pregunta si se pueden enviar estadísticas (ver Stats), encima del menú, la
## primera vez que se abre el juego. Las dos respuestas pesan lo mismo; si se
## cierra sin contestar no se envía nada y se vuelve a preguntar otro día.

signal closed

const TEXT_WIDTH := 760.0

var _no: Button


func _init() -> void:
	name = "StatsPanel"
	visible = false
	color = Color(0, 0, 0, 0.6)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	panel.add_child(box)
	var title := _label("STATS_TITLE", 40)
	title.theme_type_variation = &"TitleLabel"
	box.add_child(title)
	box.add_child(_label("STATS_TEXT", 25))
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 24)
	box.add_child(buttons)
	_no = _button(buttons, "STATS_NO", _answer.bind(false))
	_button(buttons, "STATS_YES", _answer.bind(true))
	var privacy := _button(box, "STATS_PRIVACY", func() -> void: OS.shell_open(Stats.PRIVACY_URL))
	privacy.flat = true
	privacy.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	privacy.add_theme_font_size_override("font_size", 22)


func open() -> void:
	show()
	if not OS.has_feature("mobile"):
		_no.grab_focus.call_deferred()


func close() -> void:
	hide()
	closed.emit()


func _answer(accepted: bool) -> void:
	GameState.stats.set_consent(accepted)
	close()


func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = TEXT_WIDTH
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	return label


func _button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(300, 72)
	button.pressed.connect(func() -> void: Sfx.play("click"))
	button.pressed.connect(action)
	parent.add_child(button)
	return button
