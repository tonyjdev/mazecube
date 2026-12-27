class_name FullGamePanel
extends ColorRect
## Ventana para comprar el juego completo (ver FullGame), encima del menú.
## Sale al tocar un nivel de los de pago, al terminar la demo y desde Opciones.

signal closed

const TEXT_WIDTH := 680.0

var _store: FullGame
var _text: Label
var _message: Label
var _buy: Button
var _later: Button
var _restore: Button


func _init(store: FullGame) -> void:
	_store = store
	name = "FullGamePanel"
	visible = false
	color = Color(0, 0, 0, 0.6)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 22)
	panel.add_child(box)
	var title := _label("FULL_GAME_TITLE", 40)
	title.theme_type_variation = &"TitleLabel"
	box.add_child(title)
	_text = _label("", 26)
	box.add_child(_text)
	_message = _label("", 24)
	_message.add_theme_color_override("font_color", Color("#fad98c"))
	box.add_child(_message)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 24)
	box.add_child(buttons)
	_later = _button(buttons, close)
	_buy = _button(buttons, _store.buy)
	_buy.theme_type_variation = &"PrimaryButton"
	_buy.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_restore = _button(box, _store.restore)
	_restore.text = "FULL_GAME_RESTORE"
	_restore.flat = true
	_restore.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_restore.add_theme_font_size_override("font_size", 22)
	_store.changed.connect(_refresh)


func open() -> void:
	_store.clear_message()
	show()
	_refresh()
	if not OS.has_feature("mobile"):
		_later.grab_focus.call_deferred()


func close() -> void:
	hide()
	closed.emit()


func _refresh() -> void:
	if not visible:
		return
	var owned := _store.is_owned()
	_text.text = tr("FULL_GAME_OWNED") if owned \
		else tr("FULL_GAME_TEXT") % [Levels.DEMO_LEVELS, Levels.count() - Levels.DEMO_LEVELS]
	var selling := FullGame.selling and not owned
	if not selling and not owned:
		_text.text = tr("FULL_GAME_SOON") % [Levels.DEMO_LEVELS, Levels.count() - Levels.DEMO_LEVELS]
	_message.text = _store.message
	_message.visible = not _store.message.is_empty()
	_buy.text = tr("FULL_GAME_BUY") if _store.price.is_empty() else tr("FULL_GAME_BUY_PRICE") % _store.price
	_buy.visible = selling
	_buy.disabled = _store.busy
	_restore.visible = selling
	_restore.disabled = _store.busy
	_later.text = "FULL_GAME_LATER" if selling else "FULL_GAME_CONTINUE"


func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = TEXT_WIDTH
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	return label


func _button(parent: Control, action: Callable) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(280, 72)
	button.pressed.connect(func() -> void: Sfx.play("click"))
	button.pressed.connect(action)
	parent.add_child(button)
	return button
