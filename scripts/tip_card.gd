class_name TipCard
extends Control
## Ficha que explica una mecánica con dibujos la primera vez que el cubo se la
## encuentra (ver Game._update_tip): con la partida detenida, una o varias
## pizarras (los dibujos de tiza de la enciclopedia) con una frase corta debajo.
## Se quita tocando la pantalla.
##
## Las pizarras de una habilidad que aún no se tiene salen apagadas, con el aviso
## de que se consigue en la tienda. En las mecánicas con "abilities", la ficha
## vuelve a salir una vez más cuando ya se tiene alguna.

## Mecánicas: título y pizarras [dibujo, texto, habilidad que hace falta o ""].
const TIPS := {
	"key": {"title": "ENC_KEY_NAME", "boards": [
		["key", "TIPCARD_KEY", ""], ["door", "TIPCARD_DOOR", ""]]},
	"breakable": {"title": "ENC_BREAKABLE_NAME", "abilities": true, "boards": [
		["breakable", "TIPCARD_BREAKABLE", ""],
		["dash", "TIPCARD_BREAKABLE_DASH", Abilities.DASH],
		["stomp", "TIPCARD_BREAKABLE_STOMP", Abilities.STOMP]]},
	"chest": {"title": "MAP_LEGEND_CHEST", "abilities": true, "boards": [
		["chest", "TIPCARD_CHEST", ""],
		["dash", "TIPCARD_CHEST_DASH", Abilities.DASH],
		["stomp", "TIPCARD_CHEST_STOMP", Abilities.STOMP]]},
	"bars": {"title": "ENC_BARS_NAME", "boards": [["bars", "TIPCARD_BARS", ""]]},
	"enemy": {"title": "ENC_TAB_ENEMIES", "abilities": true, "boards": [
		["dash", "TIPCARD_ENEMY_DASH", Abilities.DASH],
		["stomp", "TIPCARD_ENEMY_STOMP", Abilities.STOMP]]},
	"bridge": {"title": "ENC_BRIDGE_NAME", "boards": [["bridge", "TIPCARD_BRIDGE", ""]]},
	"torch": {"title": "ENC_TORCH_NAME", "boards": [
		["torch", "TIPCARD_TORCH", ""], ["wall_torch", "TIPCARD_WALL_TORCH", ""]]},
}
const DIM := Color(0.05, 0.04, 0.03, 0.72)
const BOARD_SIZE := Vector2(336, 280)
const LOCKED_TINT := Color(1, 1, 1, 0.35)
## Segundos antes de poder quitarla (para no hacerlo sin querer al girar) y lo que
## tarda en salir cada pizarra.
const MIN_TIME := 0.6
const POP_TIME := 0.25
const POP_INTERVAL := 0.12

var _title: Label
var _row: HBoxContainer
var _continue: Label
var _opened_at := 0
var _tween: Tween


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var dim := ColorRect.new()
	dim.color = DIM
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(box)
	_title = _label(46, Shop.GOLD)
	box.add_child(_title)
	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 26)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_row)
	_continue = _label(26, Shop.SOFT)
	_continue.text = "TIPCARD_CONTINUE"
	box.add_child(_continue)


static func has_abilities(id: String) -> bool:
	return TIPS[id].get("abilities", false)


func open(id: String) -> void:
	for child in _row.get_children():
		child.queue_free()
	_title.text = TIPS[id]["title"]
	_continue.modulate.a = 0.0
	_opened_at = Time.get_ticks_msec()
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween().set_parallel()
	var delay := 0.0
	for board: Array in TIPS[id]["boards"]:
		var node := _board(board[0], board[1], board[2] != "" and not GameState.has_ability(board[2]))
		_row.add_child(node)
		node.scale = Vector2.ZERO
		_tween.tween_property(node, "scale", Vector2.ONE, POP_TIME).set_delay(delay) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		delay += POP_INTERVAL
	_tween.tween_property(_continue, "modulate:a", 1.0, 0.3).set_delay(MIN_TIME)
	visible = true


func close() -> void:
	visible = false


func is_open() -> bool:
	return visible


func can_close() -> bool:
	return Time.get_ticks_msec() - _opened_at >= int(MIN_TIME * 1000.0)


func _board(image: String, text: String, locked: bool) -> Control:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 10)
	box.pivot_offset = BOARD_SIZE * 0.5
	var frame := PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Encyclopedia.SLATE_COLOR
	style.border_color = Encyclopedia.WOOD_COLOR
	style.set_border_width_all(Encyclopedia.FRAME_WIDTH)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(Encyclopedia.FRAME_WIDTH)
	frame.add_theme_stylebox_override("panel", style)
	box.add_child(frame)
	var picture := TextureRect.new()
	picture.texture = load(EncyclopediaData.IMAGE_DIR + image + ".png")
	picture.custom_minimum_size = BOARD_SIZE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(picture)
	var caption := _label(26, Color.WHITE)
	caption.text = text
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.custom_minimum_size.x = BOARD_SIZE.x
	box.add_child(caption)
	if locked:
		picture.modulate = LOCKED_TINT
		caption.modulate.a = 0.6
		var lock := _label(28, Shop.GOLD)
		lock.text = "TIPCARD_LOCKED"
		lock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		frame.add_child(lock)
	return box


func _label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", 8)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
