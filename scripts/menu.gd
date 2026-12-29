extends Control
## Menú del juego: pantalla principal (Jugar, Enciclopedia, Opciones, Créditos,
## Salir), selector de niveles, opciones y créditos. Solo se ve una pantalla a
## la vez. La enciclopedia (ver Encyclopedia) se abre encima de la pantalla
## principal.
##
## Los textos fijos de la escena son claves de traducción (ver Translations);
## los que se generan aquí se rehacen al cambiar de idioma.
## Atrás (Esc o el botón Atrás de Android) cierra la enciclopedia o la
## confirmación de borrar el progreso si están abiertas; si no, vuelve a la
## pantalla principal y, desde ella, cierra el juego.
##
## La primera vez que se pulsa Jugar sale la introducción (ver Intro) antes del
## mapa de niveles; se puede volver a ver desde Opciones > Otros.
##
## Las opciones van en pestañas (Audio, Gráficos, Otros); en Otros está el
## botón de borrar el progreso, que pide confirmación (ver
## GameState.reset_progress).
##
## Truco (solo en builds de depuración): tocar 5 veces seguidas el rótulo
## «INICIO» del mapa de niveles desbloquea todos los niveles.

const LANGUAGE_NAMES := {"es": "Español", "en": "English"}
## Truco de desbloqueo: toques necesarios y tiempo máximo entre dos toques.
const UNLOCK_TAPS := 5
const UNLOCK_TAP_WINDOW := 0.6
## Marca de que ya se ha visto la introducción (GameState.has_seen_tip).
const INTRO_TIP := "intro"
## Segundos que el botón de borrar el progreso dice «Progreso borrado».
const RESET_DONE_TIME := 2.0
## Espera, al terminar la demo, a que el mapa enseñe el último nivel completado.
const DEMO_END_DELAY := 3.2

## Redes sociales y web al final de los créditos: (icono, enlace). Se abren en el
## navegador o en su aplicación al tocarlas.
const SOCIAL_HANDLE := "@tonyjdev"
const SOCIAL := [
	["res://ui/social_instagram.svg", "https://www.instagram.com/tonyjdev"],
	["res://ui/social_x.svg", "https://x.com/tonyjdev"],
	["res://ui/social_web.svg", "https://tonyj.dev"],
]
const SOCIAL_ICON_SIZE := 52

var _screens: Dictionary
var _current := "main"
var _unlock_taps := 0
var _demo_shown := Levels.demo
var _last_unlock_tap := 0.0
var _encyclopedia: Encyclopedia
var _full_game: FullGamePanel
var _stats: StatsPanel
## La introducción mientras se ve, y si está en marcha (fundidos incluidos).
var _intro: Intro
var _intro_running := false
## Pestañas de las opciones: botón -> página.
var _option_tabs: Dictionary


func _ready() -> void:
	_screens = {
		"main": %MainScreen,
		"levels": %LevelsScreen,
		"options": %OptionsScreen,
		"credits": %CreditsScreen,
	}
	%PlayButton.pressed.connect(_on_play_pressed)
	%OptionsButton.pressed.connect(_show.bind("options"))
	%CreditsButton.pressed.connect(_show.bind("credits"))
	%QuitButton.pressed.connect(get_tree().quit)
	%CreditsText.meta_underlined = false
	%CreditsText.meta_clicked.connect(func(meta: Variant) -> void:
		Sfx.play("click")
		OS.shell_open(str(meta)))
	%LevelMap.level_chosen.connect(func(index: int) -> void:
		Sfx.play("click")
		GameState.play_level(index))
	for button in find_children("*", "BaseButton", true, false):
		(button as BaseButton).pressed.connect(func() -> void: Sfx.play("click"))
	# La enciclopedia pone sus propios sonidos (después de lo de arriba).
	_encyclopedia = Encyclopedia.new()
	add_child(_encyclopedia)
	_encyclopedia.closed.connect(func() -> void: _focus_first(_screens[_current]))
	%EncyclopediaButton.pressed.connect(_encyclopedia.open)
	_full_game = FullGamePanel.new(GameState.full_game)
	add_child(_full_game)
	_stats = StatsPanel.new()
	add_child(_stats)
	_stats.closed.connect(func() -> void:
		%StatsToggle.set_pressed_no_signal(GameState.stats.is_active())
		_focus_first(_screens[_current]))
	_build_version_label()
	_full_game.closed.connect(func() -> void:
		if _current == "levels":
			%LevelMap.grab_focus()
		else:
			_focus_first(_screens[_current]))
	%LevelMap.paid_level_tapped.connect(_full_game.open)
	GameState.full_game.changed.connect(_on_full_game_changed)
	for back in [%LevelsBack, %OptionsBack, %CreditsBack]:
		back.pressed.connect(_show.bind("main"))
	_setup_options()
	if OS.is_debug_build():
		%LevelMap.start_tapped.connect(_on_start_tapped)
	# Banco de pruebas de rendimiento (solo en depuración, ver Benchmark).
	Benchmark.maybe_start(get_tree())
	_show(GameState.menu_screen)
	GameState.menu_screen = "main"
	if GameState.finished_level >= 0:
		GameState.finished_level = -1
		GameState.fade_from_black()
	Music.set_muffled(false)
	if GameState.stats.should_ask() and _current == "main":
		_stats.open()
	GameState.stats.send()


## Versión, abajo a la derecha en todas las pantallas del menú (y sobre la
## enciclopedia). El número de compilación lo pone tools/export_play.sh.
func _build_version_label() -> void:
	var label := Label.new()
	label.name = "VersionLabel"
	label.text = "v%s" % ProjectSettings.get_setting("application/config/version", "")
	var build: int = ProjectSettings.get_setting("application/config/build", 0)
	if build > 0:
		label.text += " (%d)" % build
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color(1.0, 0.98, 0.92, 0.75))
	label.add_theme_constant_override("outline_size", 6)
	add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE)
	label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	label.offset_right = -28.0
	label.offset_bottom = -8.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_build_level_grid()
		_build_credits()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_go_back()
		get_viewport().set_input_as_handled()


func _go_back() -> void:
	if _intro_running:
		if _intro:
			_intro.skip()
	elif _full_game.visible:
		_full_game.close()
	elif _stats.visible:
		_stats.close()
	elif %ResetConfirm.visible:
		_close_reset_confirm()
	elif _encyclopedia.is_open():
		_encyclopedia.close()
	elif _current == "main":
		get_tree().quit()
	else:
		_show("main")


func _show(screen: String) -> void:
	if not _screens.has(screen):
		screen = "main"
	_current = screen
	for name in _screens:
		_screens[name].visible = name == screen
	# El mapa de niveles tapa toda la pantalla: el fondo animado no se ve y
	# solo gastaría tiempo de dibujo.
	$Background.visible = screen != "levels"
	# Al llegar al mapa desde un nivel, sigue su música hasta entrar en otro o
	# volver a la portada.
	if screen != "levels" or not Music.is_playing():
		Music.play("menu")
	match screen:
		"levels":
			_build_level_grid()
			_show_finished_level()
		"options":
			_show_option_tab(%AudioTab)
		"credits":
			_build_credits()
			%Scroll.scroll_vertical = 0
	if screen == "levels" and not OS.has_feature("mobile"):
		# Con el teclado se elige nivel en el mapa (arriba/abajo e Intro).
		%LevelMap.grab_focus.call_deferred()
	else:
		_focus_first(_screens[screen])


## Da el foco al primer botón de la pantalla para poder usar el teclado (no
## en el móvil, donde solo se vería el recuadro de foco).
func _focus_first(root: Node) -> void:
	if OS.has_feature("mobile"):
		return
	for node in root.find_children("*", "BaseButton", true, false):
		var button := node as BaseButton
		if button.visible and not button.disabled:
			button.grab_focus.call_deferred()
			return


# --- Introducción -----------------------------------------------------------

func _on_play_pressed() -> void:
	if GameState.has_seen_tip(INTRO_TIP):
		_show("levels")
	else:
		_play_intro("levels")


## Funde a negro, enseña la introducción sin el menú y vuelve a la pantalla
## `next`. Se da por vista también si se salta.
func _play_intro(next: String) -> void:
	if _intro_running:
		return
	_intro_running = true
	await GameState.fade_to_black()
	for screen: Control in _screens.values():
		screen.hide()
	$Background.hide()
	_intro = Intro.new()
	add_child(_intro)
	GameState.fade_from_black()
	await _intro.finished
	GameState.mark_tip_seen(INTRO_TIP)
	await GameState.fade_to_black(Intro.END_FADE if _intro.is_complete() else GameState.FADE_OUT_TIME)
	_intro.queue_free()
	_intro = null
	Music.set_muffled(false)
	_show(next)
	if next == "options":
		_show_option_tab(%OtherTab)
	_intro_running = false
	GameState.fade_from_black()


# --- Selector de niveles ----------------------------------------------------

## Mapa de niveles con desplazamiento (ver LevelMap): solo se puede entrar
## en los niveles desbloqueados; los completados se marcan en verde.
func _build_level_grid() -> void:
	%LevelMap.refresh()


## Si se viene de terminar un nivel, el mapa se abre en él y, si es la primera
## vez que se completa, enseña cómo se marca y se activa el siguiente.
func _show_finished_level() -> void:
	var completed := GameState.newly_completed
	GameState.newly_completed = -1
	if completed >= 0:
		%LevelMap.show_finished(completed, true)
		if Levels.demo and Levels.next_index(completed) < 0:
			await get_tree().create_timer(DEMO_END_DELAY).timeout
			if _current == "levels" and Levels.demo:
				_full_game.open()
	elif GameState.finished_level >= 0:
		%LevelMap.show_finished(GameState.finished_level, false)


## Al comprar el juego completo (o al devolverlo) cambian los niveles del mapa.
func _on_full_game_changed() -> void:
	if _demo_shown == Levels.demo:
		return
	_demo_shown = Levels.demo
	if _current == "levels":
		_build_level_grid()


func _on_start_tapped() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	_unlock_taps = _unlock_taps + 1 if now - _last_unlock_tap <= UNLOCK_TAP_WINDOW else 1
	_last_unlock_tap = now
	if _unlock_taps >= UNLOCK_TAPS:
		_unlock_taps = 0
		GameState.unlock_all_levels()
		GameState.vibrate(GameState.VIBRATION_PREVIEW)
		_build_level_grid()


# --- Opciones ---------------------------------------------------------------

func _setup_options() -> void:
	%SfxSlider.value = GameState.sfx_volume * 100.0
	%MusicSlider.value = GameState.music_volume * 100.0
	%AaToggle.button_pressed = GameState.antialiasing
	%ShadowsToggle.button_pressed = GameState.shadows
	var quality: OptionButton = %QualityOption
	quality.clear()
	for key in ["OPT_QUALITY_LOW", "OPT_QUALITY_MEDIUM", "OPT_QUALITY_HIGH"]:
		quality.add_item(key)
	quality.select(GameState.graphics_quality)
	%VibrationToggle.button_pressed = GameState.vibration
	var language: OptionButton = %LanguageOption
	language.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	language.clear()
	for locale in GameState.LOCALES:
		language.add_item(LANGUAGE_NAMES[locale])
	language.select(GameState.LOCALES.find(GameState.locale))

	%SfxSlider.value_changed.connect(func(v: float) -> void: GameState.set_sfx_volume(v / 100.0))
	%MusicSlider.value_changed.connect(func(v: float) -> void: GameState.set_music_volume(v / 100.0))
	%AaToggle.toggled.connect(GameState.set_antialiasing)
	quality.item_selected.connect(GameState.set_graphics_quality)
	%ShadowsToggle.toggled.connect(GameState.set_shadows)
	%VibrationToggle.toggled.connect(GameState.set_vibration)
	language.item_selected.connect(func(index: int) -> void:
		GameState.set_locale(GameState.LOCALES[index]))

	_option_tabs = {%AudioTab: %AudioPage, %GraphicsTab: %GraphicsPage, %OtherTab: %OtherPage}
	var group := ButtonGroup.new()
	for tab: Button in _option_tabs:
		tab.button_group = group
		tab.pressed.connect(_show_option_tab.bind(tab))
	_show_option_tab(%AudioTab)

	# Solo la versión de Google Play vende el juego completo (cuando se venda).
	%FullGameLabel.visible = OS.has_feature("demo") and FullGame.selling
	%FullGameButton.visible = %FullGameLabel.visible
	%FullGameButton.pressed.connect(func() -> void: _full_game.open())
	%StatsLabel.visible = GameState.stats.is_available()
	%StatsToggle.visible = %StatsLabel.visible
	%StatsToggle.button_pressed = GameState.stats.is_active()
	%StatsToggle.toggled.connect(GameState.stats.set_consent)
	%IntroButton.pressed.connect(_play_intro.bind("options"))
	%ResetButton.pressed.connect(_open_reset_confirm)
	%ResetCancel.pressed.connect(_close_reset_confirm)
	%ResetAccept.pressed.connect(_on_reset_accepted)


## Enseña la página de una pestaña; la elegida se resalta en dorado.
func _show_option_tab(tab: Button) -> void:
	for other: Button in _option_tabs:
		var selected := other == tab
		other.set_pressed_no_signal(selected)
		other.theme_type_variation = &"PrimaryButton" if selected else &""
		_option_tabs[other].visible = selected


func _open_reset_confirm() -> void:
	%ResetConfirm.show()
	_focus_first(%ResetConfirm)


func _close_reset_confirm() -> void:
	%ResetConfirm.hide()
	_focus_first(%OtherPage)


func _on_reset_accepted() -> void:
	GameState.reset_progress()
	GameState.vibrate(GameState.VIBRATION_PREVIEW)
	_close_reset_confirm()
	var button: Button = %ResetButton
	button.text = "OPT_RESET_DONE"
	button.disabled = true
	get_tree().create_timer(RESET_DONE_TIME).timeout.connect(func() -> void:
		button.text = "OPT_RESET_BUTTON"
		button.disabled = false)


# --- Créditos ---------------------------------------------------------------

func _build_credits() -> void:
	var text := "[center]" + Credits.entries_text()
	text += "[font_size=34][color=#fad98c]%s[/color][/font_size]\n\n" % tr("CREDITS_THANKS")
	text += "[font_size=22][color=#d9b98a]%s[/color][/font_size]\n" % tr("CREDITS_FOLLOW")
	var icons: Array[String] = []
	for entry in SOCIAL:
		icons.append("[url=%s][img=%dx%d]%s[/img][/url]" % [entry[1], SOCIAL_ICON_SIZE, SOCIAL_ICON_SIZE, entry[0]])
	text += "      ".join(icons) + "\n"
	text += "[font_size=28]%s[/font_size][/center]" % SOCIAL_HANDLE
	var label: RichTextLabel = %CreditsText
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
