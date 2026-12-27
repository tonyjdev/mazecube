extends SceneTree
## Capturas de la ficha de Google Play (1920×1080), en un idioma.
##
## Uso, desde la raíz del repositorio (ocupa la pantalla unos 45 s; con la
## carpeta de datos cambiada no usa la partida guardada):
##   XDG_DATA_HOME=$(mktemp -d) godot --audio-driver Dummy --fullscreen \
##     -s tools/store_shots.gd -- es docs/play_store/capturas/es

const SIZE := Vector2i(1920, 1080)
## [nombre, nivel o arena de jefe, segundos hasta la captura]
const GAMES := [["2_perseguidor", 15, 4.6], ["3_atajo", 8, 5.6], ["4_puente", 34, 5.2],
	["5_embestidor", "embestidor", 6.5], ["6_devorador", "devorador", 6.5]]

var _dir := ""


func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	_dir = args[1]
	DirAccess.make_dir_recursive_absolute(_dir)
	TranslationServer.set_locale(args[0])
	var state := root.get_node("GameState")
	state.read_only = true
	state.locale = args[0]
	for i in 37:
		state._completed.append(i)
		state._stars[i] = [i % 4 != 2, i % 5 != 3, true]
	for id: String in ["reverse", "dash", "stomp", "immunity"]:
		state._abilities[id] = 1
		state._tips_seen.append("ability_" + id)
	for id: String in load("res://scripts/tip_card.gd").TIPS:
		state._tips_seen.append_array(["mechanic_" + id, "mechanic_%s_ability" % id])
	state.menu_screen = "levels"
	var menu: Node = load("res://scenes/menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	menu.get_node("VersionLabel").hide()
	await _shot("1_mapa", 1.5)
	menu._show("main")
	menu._encyclopedia.open()
	await _shot("7_enciclopedia", 1.0)
	menu.free()
	for entry: Array in GAMES:
		if entry[1] is int:
			state.current_level = entry[1] - 1
		var game: Node = load("res://scenes/game.tscn").instantiate()
		root.add_child(game)
		current_scene = game
		if entry[1] is String:
			game._load_boss_arena(entry[1])
		await _shot(entry[0], entry[2])
		game.free()
	quit()


func _shot(name: String, wait: float) -> void:
	await create_timer(wait).timeout
	var image := root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	if image.get_size() != SIZE:
		push_warning("La pantalla no es de 1920×1080: %s" % image.get_size())
	image.save_jpg(_dir.path_join(name + ".jpg"), 0.93)
