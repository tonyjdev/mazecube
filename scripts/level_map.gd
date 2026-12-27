class_name LevelMap
extends Control
## Selector de niveles: el paisaje (ui/level_select/map.png) a toda la pantalla
## (ocupa todo el ancho y se desplaza en vertical) y, encima, dibujados aquí, el
## camino, los círculos de los niveles y los carteles de las zonas.
##
## La imagen no trae nada de eso: dónde va cada cosa lo dice
## ui/level_select/map.json, que genera tools/build_map.py (los círculos en el orden
## de los niveles, el tramo de camino que llega a cada uno y el sitio de los
## carteles). Para mover algo no hay que tocar la imagen.
##
## - Camino: una cinta de losas con los colores de su zona (PATHS), tumbada como el
##   suelo del dibujo. Hasta el nivel activo se ve viva; después, apagada.
## - Círculos: verde, completado; dorado y latiendo, el activo (el siguiente por
##   jugar); gris, bloqueado o de un nivel que aún no existe.
## - Bajo cada nivel completado, sus tres estrellas (las de su mejor partida:
##   llenas las conseguidas y huecas las que no; ver StarIcon.draw_star).
## - El cartel de cada zona (ui/level_select/signs) con su nombre, e «INICIO» bajo la
##   salida.
##
## Se arrastra con el dedo (o el ratón) para desplazarse, con inercia, y la
## rueda del ratón también desplaza. Tocar un círculo desbloqueado juega ese
## nivel (un toque es una pulsación que no se ha movido más de TAP_SLOP
## píxeles). Con el teclado, arriba/abajo cambian el nivel elegido e Intro
## lo juega.
##
## Al volver de terminar un nivel se abre en él (ver show_finished). Si se acaba
## de completar por primera vez, se ve cómo se pone verde y salen sus
## estrellas, cómo el cubo va rodando y enciende el camino y cómo se activa el siguiente, con
## el paisaje oscurecido y efectos de luz (ver LevelMapFx). Tocar
## el mapa durante la animación la termina de golpe.
##
## Solo se usan los eventos de ratón: en el móvil los toques llegan también
## como clic (emulate_mouse_from_touch) y en el PC el ratón se emula como toque.

signal level_chosen(index: int)
## Se ha tocado el rótulo «INICIO» bajo la casilla de salida.
signal start_tapped
## Se ha tocado un nivel que solo está en el juego completo (ver FullGame).
signal paid_level_tapped

const MAP_TEXTURE := preload("res://ui/level_select/map.png")
const SIGNS: Array[Texture2D] = [
	preload("res://ui/level_select/signs/1_cubos.png"), preload("res://ui/level_select/signs/2_bosque.png"),
	preload("res://ui/level_select/signs/3_montanas.png"), preload("res://ui/level_select/signs/4_mazmorras.png"),
	preload("res://ui/level_select/signs/5_alturas.png"), preload("res://ui/level_select/signs/6_hielo.png"),
	preload("res://ui/level_select/signs/7_corrupcion.png"), preload("res://ui/level_select/signs/8_nucleo.png"),
]
const LAYOUT_PATH := "res://ui/level_select/map.json"
## Claves de traducción del nombre de cada zona, de abajo arriba.
const ZONE_KEYS: Array[String] = ["ZONE_1", "ZONE_2", "ZONE_3", "ZONE_4", "ZONE_5", "ZONE_6", "ZONE_7",
	"ZONE_8"]
const ROMAN: Array[String] = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]

const TAP_SLOP := 14.0
## Margen extra (fracción del tamaño del círculo) para acertar al tocar.
const TAP_MARGIN := 0.35
## Frenado de la inercia (fracción de velocidad que se pierde por segundo).
const FRICTION := 4.0
const WHEEL_STEP := 90.0
## Latido del círculo activo: amplitud y velocidad.
const PULSE_AMOUNT := 0.06
const PULSE_SPEED := 4.0
## Tamaño del número respecto a la altura del círculo.
const NUMBER_SCALE := 0.78

const TEXT_COLOR := Color(1.0, 0.98, 0.92)
## Colores de un círculo: cara, reborde, canto y contorno del número.
const DONE := [Color(0.36, 0.78, 0.22), Color(0.80, 0.98, 0.55), Color(0.13, 0.40, 0.11), Color(0.08, 0.30, 0.08)]
const ACTIVE := [Color(1.0, 0.74, 0.14), Color(1.0, 0.95, 0.62), Color(0.62, 0.33, 0.04), Color(0.45, 0.25, 0.02)]
const LOCKED := [Color(0.47, 0.49, 0.56), Color(0.72, 0.74, 0.80), Color(0.24, 0.25, 0.31), Color(0.18, 0.18, 0.22, 0.6)]
const LOCKED_TEXT := Color(0.95, 0.95, 0.97, 0.72)
const ACTIVE_GLOW := Color(1.0, 0.85, 0.30, 0.28)
## Camino de cada zona: losas y borde.
const PATHS := [
	[Color(0.98, 0.89, 0.66), Color(0.45, 0.28, 0.12)], [Color(0.90, 0.72, 0.45), Color(0.31, 0.18, 0.08)],
	[Color(0.95, 0.93, 0.86), Color(0.27, 0.31, 0.45)], [Color(0.96, 0.78, 0.50), Color(0.20, 0.13, 0.14)],
	[Color(0.97, 0.93, 0.76), Color(0.33, 0.25, 0.17)], [Color(0.90, 0.98, 1.0), Color(0.10, 0.31, 0.56)],
	[Color(1.0, 0.68, 0.32), Color(0.20, 0.06, 0.16)], [Color(1.0, 0.66, 0.96), Color(0.22, 0.03, 0.30)],
]
## Por donde aún no se ha pasado.
const PATH_OFF := Color(0.30, 0.31, 0.42)
const PATH_OFF_AMOUNT := 0.55
## Medio ancho del camino y de su borde, y cada cuánto hay una junta (píxeles de la imagen).
const PATH_HALF := 5.6
const PATH_EDGE := 7.6
const PATH_JOINT := 9.0
## El suelo se ve inclinado: lo que va hacia el fondo se acorta esto.
const TILT := 0.66
const ELLIPSE_POINTS := 40
const LABEL_OUTLINE := Color(0.06, 0.05, 0.1, 0.85)
const SELECTED_RING := Color(1, 1, 1, 0.95)
## Estrellas bajo el círculo: radio y separación (fracción del ancho del
## círculo) y cuánto bajan las de los lados (en arco).
const STAR_RADIUS := 0.2
const STAR_SPACING := 0.42
const STAR_ARC := 0.08

## Animación de nivel completado (segundos): espera inicial (con el fundido),
## salto del círculo y pausa tras las estrellas, en la que aparece el cubo.
const FINISH_DELAY := 0.9
const FINISH_POP := 0.5
const FINISH_PAUSE := 0.45
## Camino hasta el siguiente: cuánto avanza el cubo en cada vuelco y su lado
## (fracciones del ancho del círculo), segundos por vuelco y vuelcos como mucho
## (si hay niveles que aún no existen, el tramo es largo).
const CUBE_STEP := 0.45
const CUBE_EDGE := 0.6
const CUBE_ROLL := 0.36
const CUBE_MAX_ROLLS := 10
## Cada cuánto sale una de las tres estrellas, y su tono.
const FINISH_STAR := 0.24
const FINISH_STAR_PITCHES := [1.0, 1.12, 1.26]
## Oscurecido del paisaje durante la animación, para que destaquen las luces.
const FINISH_DIM := 0.5
const FINISH_DIM_IN := 0.5
const FINISH_DIM_OUT := 1.4
const DONE_LIGHT := Color(0.55, 1.0, 0.4)
const GOLD_LIGHT := Color(1.0, 0.8, 0.3)

## Fases de esa animación: el nivel aún se ve activo; ya completado.
enum Finish { NONE, BEFORE, DONE }

var _scroll := 0.0
var _velocity := 0.0
var _pressing := false
var _dragged := false
var _press_pos := Vector2.ZERO
var _last_y := 0.0
var _last_time := 0.0
var _selected := 0
var _time := 0.0
var _center_pending := false
## Mientras el jugador no mueva el mapa, se vuelve a centrar en el nivel
## activo cada vez que cambia de tamaño (al abrir la pantalla en el móvil el
## tamaño definitivo puede llegar unos fotogramas después).
var _follow_selected := false
## Datos de map.json (_zones, los carteles).
var _image_size := Vector2.ONE
var _circles: Array[Dictionary] = []
var _zones: Array[Rect2] = []
## Tramo de camino que llega a cada círculo, en píxeles de la imagen.
var _paths: Array[PackedVector2Array] = []
var _start_label := Rect2()
## Capas del dibujo (ver _create_layers).
var _content: Node2D
var _active_node: Node2D
var _ring_node: Node2D
var _path_nodes: Array[Node2D] = []
var _badge_nodes: Array[Node2D] = []
var _star_nodes: Array[Node2D] = []
## Nivel activo y tamaño de letra de los carteles (calculados en _rebuild).
var _active := 0
var _zone_font_size := 0
## Nivel que se tiene como activo aunque no sea el primero sin completar (con
## los niveles desbloqueados con el truco); -1, ninguno.
var _forced_active := -1
## Animación de nivel completado: fase, nivel, el que se activa después (-1,
## ninguno) y parte del camino entre los dos ya encendida (0-1).
var _finish := Finish.NONE
var _finish_level := -1
var _finish_next := -1
var _finish_path := 0.0
var _finish_tween: Tween
## Estrellas del nivel terminado que ya se ven.
var _finish_stars := 3
## Efectos por detrás y por delante de los círculos, y sombra del paisaje.
var _fx_back: LevelMapFx
var _fx_front: LevelMapFx
var _dim_node: Node2D
## El cubo que va hasta el siguiente nivel, vuelcos del recorrido y los ya dados.
var _cube: LevelMapCube
var _cube_rolls := 1
var _cube_landed := 0
var _dim_tween: Tween
## Escala del círculo activo al aparecer (se suma a su latido).
var _active_pop := 1.0


func _ready() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_on_resized)
	focus_entered.connect(_update_ring)
	focus_exited.connect(_update_ring)
	_load_layout()
	_create_layers()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		_rebuild()
	elif what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_end_finish()


## Rehace el mapa (progreso o idioma cambiados) y centra el nivel activo.
func refresh() -> void:
	_stop_finish()
	_forced_active = -1
	_selected = _next_level()
	_velocity = 0.0
	# Se centra en el siguiente fotograma, cuando el mapa ya tiene su tamaño.
	_center_pending = true
	_follow_selected = true
	_rebuild()


## Abre el mapa en el nivel `level`, recién terminado. Con `completed` (primera
## vez que se completa) enseña cómo se marca y cómo se activa el siguiente.
func show_finished(level: int, completed: bool) -> void:
	refresh()
	if level < 0 or level >= _selectable_count():
		return
	var next := Levels.next_index(level)
	if next >= _selectable_count() or not GameState.is_unlocked(next):
		next = -1
	if next >= 0 and not GameState.is_completed(next):
		_forced_active = next
	_selected = level
	if not completed:
		_rebuild()
		return
	_finish = Finish.BEFORE
	_finish_level = level
	_finish_next = next if next == _forced_active else -1
	_finish_path = 0.0
	_finish_stars = 0
	_rebuild()
	_dim_to(FINISH_DIM, FINISH_DIM_IN)
	if _finish_next >= 0:
		_prepare_cube()
	_finish_tween = create_tween()
	_finish_tween.tween_interval(FINISH_DELAY)
	_finish_tween.tween_callback(_mark_finished)
	_finish_tween.tween_interval(FINISH_POP)
	for k in 3:
		_finish_tween.tween_callback(_show_finish_star.bind(k))
		_finish_tween.tween_interval(FINISH_STAR)
	if _finish_next >= 0:
		_finish_tween.tween_callback(_show_cube)
	_finish_tween.tween_interval(FINISH_PAUSE)
	if _finish_next >= 0:
		_finish_tween.tween_callback(_follow_next)
		_finish_tween.tween_method(_set_finish_path, 0.0, 1.0, _cube_rolls * CUBE_ROLL)
	_finish_tween.tween_callback(_activate_next)


## El nivel terminado pasa a verde, con un salto y un estallido de luz.
func _mark_finished() -> void:
	_finish = Finish.DONE
	_rebuild()
	Sfx.play("checkpoint")
	_pop(_badge_nodes[_finish_level], 1.9)
	var at := _badge_nodes[_finish_level].position
	var unit := _circle_width(_finish_level)
	_fx_back.rays(at, unit * 2.4, 1.6, Color(DONE_LIGHT, 0.8))
	_fx_back.flash(at, unit * 2.2, 0.9, DONE_LIGHT)
	_fx_front.flash(at, unit * 1.1, 0.35, Color.WHITE)
	_fx_front.ring(at, unit * 2.2, 0.7, DONE_LIGHT)
	_fx_front.burst(at, unit * 1.3, 36, [DONE_LIGHT, GOLD_LIGHT, Color.WHITE])


## Sale la estrella `k` del nivel terminado; las conseguidas, con destello.
func _show_finish_star(k: int) -> void:
	_finish_stars = k + 1
	_star_nodes[_finish_level].queue_redraw()
	var stars := GameState.best_stars(_finish_level)
	if stars.size() != 3 or not stars[k]:
		return
	Sfx.play("star", 0.0, 0.0, FINISH_STAR_PITCHES[k])
	var at := _star_nodes[_finish_level].position + _star_offset(_finish_level, k)
	var unit := _circle_width(_finish_level)
	_fx_front.flash(at, unit * 0.8, 0.45, GOLD_LIGHT)
	_fx_front.rays(at, unit * 0.9, 0.5, GOLD_LIGHT)
	_fx_front.burst(at, unit * 0.7, 12, [GOLD_LIGHT, Color.WHITE])


## El mapa se desliza hacia el nivel siguiente mientras se enciende el camino.
func _follow_next() -> void:
	_selected = _finish_next
	_update_ring()
	if _follow_selected:
		_center_on(_selected, false)


func _prepare_cube() -> void:
	var length := 0.0
	for i in range(_finish_level + 1, _finish_next + 1):
		for k in range(1, _paths[i].size()):
			length += _paths[i][k].distance_to(_paths[i][k - 1])
	var step: float = _circles[_finish_level]["size"].x * CUBE_STEP
	_cube_rolls = clampi(roundi(length / step), 1, CUBE_MAX_ROLLS)
	_cube_landed = 0
	_cube.prepare(_circle_width(_finish_level) * CUBE_EDGE)


## El cubo aparece sobre el nivel terminado.
func _show_cube() -> void:
	_set_finish_path(0.0)
	_cube.visible = true
	_pop(_cube, 0.0)


## El cubo avanza por el camino, volcando, y enciende lo que deja atrás.
## `amount` es la parte del recorrido (0-1).
func _set_finish_path(amount: float) -> void:
	var rolled := amount * _cube_rolls
	var landed := int(rolled)
	var turns := landed + smoothstep(0.0, 1.0, rolled - landed)
	_finish_path = turns / _cube_rolls
	for i in range(_finish_level + 1, _finish_next + 1):
		_path_nodes[i].queue_redraw()
	var at := _route_point(_finish_path)
	_cube.roll(at, _route_point(_finish_path + 0.05) - _route_point(_finish_path - 0.05), turns)
	if landed > _cube_landed:
		_cube_landed = landed
		Sfx.play("roll")
		_fx_front.burst(at, _circle_width(_finish_level) * 0.5, 8, [GOLD_LIGHT, Color.WHITE])


## Punto del recorrido hasta el siguiente nivel (0-1), en el mapa.
func _route_point(amount: float) -> Vector2:
	var count := _finish_next - _finish_level
	var reached := clampf(amount, 0.0, 1.0) * count
	var part := mini(int(reached), count - 1)
	var points := _path_start(_paths[_finish_level + 1 + part], reached - part)
	return points[points.size() - 1] * _scale()


## Fin de la animación: el siguiente nivel aparece activo.
func _activate_next() -> void:
	var activated := _finish_next >= 0
	_finish = Finish.NONE
	_rebuild()
	_cube.stop()
	_dim_to(0.0, FINISH_DIM_OUT)
	if not activated:
		return
	Sfx.play("powerup")
	GameState.vibrate(GameState.VIBRATION_PREVIEW)
	var at := _active_node.position
	var unit := _circle_width(_active)
	_fx_back.rays(at, unit * 3.2, 2.2, GOLD_LIGHT)
	_fx_back.flash(at, unit * 2.8, 1.3, GOLD_LIGHT)
	_fx_back.beam(at, unit * 1.3, 1.5, GOLD_LIGHT)
	_fx_front.flash(at, unit * 1.4, 0.4, Color.WHITE)
	_fx_front.ring(at, unit * 2.0, 0.6, Color.WHITE)
	_fx_front.ring(at, unit * 3.2, 1.0, GOLD_LIGHT)
	_fx_front.burst(at, unit * 1.7, 60, [GOLD_LIGHT, Color(1.0, 0.6, 0.2), Color.WHITE])
	_active_pop = 0.2
	var tween := create_tween()
	tween.tween_property(self, "_active_pop", 1.0, FINISH_POP) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _pop(node: Node2D, from: float) -> void:
	node.scale = Vector2.ONE * from
	var tween := node.create_tween()
	tween.tween_property(node, "scale", Vector2.ONE, FINISH_POP) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Oscurece (o aclara) el paisaje; el camino y los círculos quedan iluminados.
func _dim_to(amount: float, time: float) -> void:
	if _dim_tween and _dim_tween.is_valid():
		_dim_tween.kill()
	_dim_node.visible = true
	_dim_tween = create_tween()
	_dim_tween.tween_property(_dim_node, "modulate:a", amount, time)
	if amount <= 0.0:
		_dim_tween.tween_callback(_dim_node.hide)


func _circle_width(i: int) -> float:
	return _circles[i]["size"].x * _scale()


func _stop_finish() -> void:
	if _finish_tween and _finish_tween.is_valid():
		_finish_tween.kill()
	_finish = Finish.NONE
	_cube.stop()
	_fx_back.clear()
	_fx_front.clear()
	if _dim_node.visible:
		_dim_to(0.0, 0.2)


## Termina de golpe la animación, si está en marcha.
func _end_finish() -> void:
	if _finish == Finish.NONE:
		return
	_stop_finish()
	if _finish_next >= 0:
		_selected = _finish_next
	_rebuild()


func _on_resized() -> void:
	if _follow_selected and size.y > 0.0:
		_center_on(_selected)
	_clamp_scroll()
	_rebuild()


func _load_layout() -> void:
	var data: Variant = null
	var resource := load(LAYOUT_PATH)
	if resource is JSON:
		data = (resource as JSON).data
	else:
		var file := FileAccess.open(LAYOUT_PATH, FileAccess.READ)
		if file:
			data = JSON.parse_string(file.get_as_text())
	if not data is Dictionary:
		push_error("No se puede leer %s" % LAYOUT_PATH)
		return
	_image_size = Vector2(data["size"][0], data["size"][1])
	_circles.clear()
	for c: Dictionary in data["circles"]:
		_circles.append({"pos": Vector2(c["x"], c["y"]), "size": Vector2(c["w"], c["h"]), "zone": int(c["zone"])})
	_zones.clear()
	_paths.clear()
	for flat: Array in data["path"]:
		var points := PackedVector2Array()
		for k in range(0, flat.size(), 2):
			points.append(Vector2(flat[k], flat[k + 1]))
		_paths.append(points)
	for z: Dictionary in data["signs"]:
		_zones.append(Rect2(z["x"], z["y"], z["w"], z["h"]))
	var label: Dictionary = data["start"]["label"]
	_start_label = Rect2(label["x"], label["y"], label["w"], label["h"])
	if Levels.count() > _circles.size():
		push_warning("Hay %d niveles pero el mapa solo tiene %d círculos" % [Levels.count(), _circles.size()])


func _process(delta: float) -> void:
	_time += delta
	if _center_pending and size.y > 0.0:
		_center_pending = false
		_center_on(_selected)
	if not _pressing and absf(_velocity) > 1.0:
		_scroll += _velocity * delta
		_velocity *= maxf(0.0, 1.0 - FRICTION * delta)
		_clamp_scroll()
	if _active_node and _active_node.visible:
		_active_node.scale = Vector2.ONE * (1.0 + PULSE_AMOUNT * sin(_time * PULSE_SPEED)) * _active_pop


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button:
		if button.pressed:
			_follow_selected = false
			_end_finish()
		if button.button_index == MOUSE_BUTTON_WHEEL_UP and button.pressed:
			_scroll_by(WHEEL_STEP)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN and button.pressed:
			_scroll_by(-WHEEL_STEP)
		elif button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed:
				_pressing = true
				_dragged = false
				_press_pos = button.position
				_last_y = button.position.y
				_last_time = _now()
				_velocity = 0.0
			elif _pressing:
				_pressing = false
				if not _dragged:
					_tap(button.position)
		accept_event()
		return
	var motion := event as InputEventMouseMotion
	if motion and _pressing:
		if not _dragged and motion.position.distance_to(_press_pos) > TAP_SLOP:
			_dragged = true
		if _dragged:
			var dy := motion.position.y - _last_y
			var now := _now()
			var dt := maxf(now - _last_time, 0.001)
			_scroll += dy
			_clamp_scroll()
			_velocity = lerpf(_velocity, dy / dt, 0.5)
			_last_y = motion.position.y
			_last_time = now
		accept_event()
		return
	if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down") \
			or event.is_action_pressed("ui_accept"):
		if _finish != Finish.NONE:
			_end_finish()
			accept_event()
			return
	if event.is_action_pressed("ui_up"):
		_follow_selected = false
		_select(Levels.next_index(_selected))
		accept_event()
	elif event.is_action_pressed("ui_down"):
		_follow_selected = false
		_select(Levels.previous_index(_selected))
		accept_event()
	elif event.is_action_pressed("ui_accept"):
		if GameState.is_unlocked(_selected):
			level_chosen.emit(_selected)
		elif _is_paid(_selected):
			paid_level_tapped.emit()
		accept_event()


# --- Dibujo -------------------------------------------------------------------
#
# Para que el desplazamiento sea fluido no se redibuja nada al mover el mapa:
# todo cuelga de _content, que se dibuja una sola vez (en _rebuild) en
# coordenadas de la imagen ya escalada, y al desplazarse solo cambia su
# posición. Cada círculo es su propio CanvasItem (insignia y estrellas), así
# que el motor descarta los que quedan fuera de la pantalla. El círculo activo
# late cambiando la escala de su nodo, sin redibujarlo.

func _create_layers() -> void:
	_content = Node2D.new()
	_content.name = "Content"
	add_child(_content)
	_content.draw.connect(_draw_content)
	_dim_node = Node2D.new()
	_dim_node.name = "Dim"
	_dim_node.modulate.a = 0.0
	_dim_node.visible = false
	_content.add_child(_dim_node)
	_dim_node.draw.connect(func() -> void:
		_dim_node.draw_rect(Rect2(Vector2.ZERO, _image_size * _scale()), Color(0.03, 0.03, 0.12)))
	var paths := Node2D.new()
	paths.name = "Paths"
	_content.add_child(paths)
	for i in _paths.size():
		var part := Node2D.new()
		paths.add_child(part)
		part.draw.connect(_draw_path.bind(part, i))
		_path_nodes.append(part)
	_fx_back = LevelMapFx.new()
	_fx_back.name = "FxBack"
	_content.add_child(_fx_back)
	var badges := Node2D.new()
	badges.name = "Badges"
	_content.add_child(badges)
	_active_node = Node2D.new()
	_active_node.name = "Active"
	_content.add_child(_active_node)
	_active_node.draw.connect(_draw_active)
	var stars := Node2D.new()
	stars.name = "Stars"
	_content.add_child(stars)
	_ring_node = Node2D.new()
	_ring_node.name = "Ring"
	_content.add_child(_ring_node)
	_ring_node.draw.connect(_draw_ring)
	_cube = LevelMapCube.new()
	_cube.name = "Cube"
	_content.add_child(_cube)
	_fx_front = LevelMapFx.new()
	_fx_front.name = "FxFront"
	_content.add_child(_fx_front)
	for i in _circles.size():
		var badge := Node2D.new()
		badges.add_child(badge)
		badge.draw.connect(_draw_badge.bind(badge, i))
		_badge_nodes.append(badge)
		var star := Node2D.new()
		stars.add_child(star)
		star.draw.connect(_draw_stars.bind(star, i))
		_star_nodes.append(star)


## Vuelve a dibujar todo el mapa (tamaño, progreso o idioma cambiados).
func _rebuild() -> void:
	if _content == null or size.x <= 0.0 or size.y <= 0.0:
		return
	var scale := _scale()
	var font := get_theme_default_font()
	# Todos los carteles con el mismo tamaño de letra: el que cabe en todos.
	_zone_font_size = 0
	for i in _zones.size():
		var fit := _fit_font_size(_zone_text_area(_scaled_rect(_zones[i])), _zone_words(i), font)
		_zone_font_size = fit if _zone_font_size == 0 else mini(_zone_font_size, fit)
	_active = _shown_active()
	for i in _circles.size():
		var center: Vector2 = _circles[i]["pos"] * scale
		_badge_nodes[i].position = center
		_badge_nodes[i].queue_redraw()
		_star_nodes[i].position = center
		_star_nodes[i].visible = _shows_completed(i)
		_star_nodes[i].queue_redraw()
	for part in _path_nodes:
		part.queue_redraw()
	_active_node.visible = _has_active()
	if _active < _circles.size():
		_active_node.position = _circles[_active]["pos"] * scale
	_active_node.queue_redraw()
	_update_ring()
	_content.queue_redraw()
	_dim_node.queue_redraw()
	_update_content_position()


func _has_active() -> bool:
	return _active < _circles.size() and GameState.is_unlocked(_active) and not _shows_completed(_active)


## Nivel que se ve como activo; durante la animación de nivel completado, el
## que se acaba de terminar.
func _shown_active() -> int:
	if _finish != Finish.NONE:
		return _finish_level
	return _forced_active if _forced_active >= 0 else _next_level()


## El nivel se ve completado (el recién terminado, solo cuando le toca).
func _shows_completed(i: int) -> bool:
	return GameState.is_completed(i) and not (_finish == Finish.BEFORE and i == _finish_level)


func _update_content_position() -> void:
	if _content:
		var origin := _image_origin()
		if _content.position != origin:
			_content.position = origin


func _update_ring() -> void:
	if _ring_node == null:
		return
	_ring_node.visible = has_focus() and _selected < _circles.size()
	if _ring_node.visible:
		_ring_node.position = _circles[_selected]["pos"] * _scale()
		_ring_node.queue_redraw()


## La imagen, los carteles de las zonas con su nombre e «INICIO».
func _draw_content() -> void:
	var scale := _scale()
	_content.draw_texture_rect(MAP_TEXTURE, Rect2(Vector2.ZERO, _image_size * scale), false)
	var font := get_theme_default_font()
	for i in _zones.size():
		_content.draw_texture_rect(SIGNS[mini(i, SIGNS.size() - 1)], _scaled_rect(_zones[i]), false)
		_draw_fitted_text(_content, _zone_text_area(_scaled_rect(_zones[i])), _zone_words(i), font,
			TEXT_COLOR, HORIZONTAL_ALIGNMENT_LEFT, _zone_font_size)
	_draw_fitted_text(_content, _scaled_rect(_start_label), [tr("MAP_START")], font, TEXT_COLOR)


## Tramo `i`: encendido hasta el nivel activo y apagado después. Con la
## animación de nivel completado, los que llegan al siguiente se van encendiendo.
func _draw_path(canvas: Node2D, i: int) -> void:
	var lit := 1.0 if i <= _active else 0.0
	if _finish == Finish.DONE and i > _finish_level and i <= _finish_next:
		lit = clampf(_finish_path * (_finish_next - _finish_level) - (i - _finish_level - 1), 0.0, 1.0)
	if lit < 1.0:
		_draw_path_part(canvas, i, _paths[i], false)
	if lit > 0.0:
		_draw_path_part(canvas, i, _paths[i] if lit == 1.0 else _path_start(_paths[i], lit), true)


## Principio de `points`, hasta la fracción `amount` de su longitud.
func _path_start(points: PackedVector2Array, amount: float) -> PackedVector2Array:
	var left := 0.0
	for k in range(1, points.size()):
		left += points[k].distance_to(points[k - 1])
	left *= amount
	var part := PackedVector2Array([points[0]])
	for k in range(1, points.size()):
		var step := points[k].distance_to(points[k - 1])
		if step >= left:
			part.append(points[k - 1].lerp(points[k], left / maxf(step, 0.001)))
			break
		part.append(points[k])
		left -= step
	return part


## Tramo de camino por `path`: sombra, borde, losas con sus juntas y un filo de luz.
func _draw_path_part(canvas: Node2D, i: int, path: PackedVector2Array, lit: bool) -> void:
	var scale := _scale()
	var zone: int = mini(_circles[i]["zone"], PATHS.size() - 1)
	var stone: Color = PATHS[zone][0]
	var edge: Color = PATHS[zone][1]
	if not lit:
		stone = stone.lerp(PATH_OFF, PATH_OFF_AMOUNT)
		edge = edge.lerp(PATH_OFF.darkened(0.6), PATH_OFF_AMOUNT)
	var points := PackedVector2Array()
	for point in path:
		points.append(point * scale)
	# Hacia el lado del camino en cada punto, con el suelo inclinado.
	var sides := PackedVector2Array()
	for k in points.size():
		var along := points[mini(k + 1, points.size() - 1)] - points[maxi(k - 1, 0)]
		var side := Vector2(-along.y / TILT, along.x).normalized()
		sides.append(Vector2(side.x, side.y * TILT) * scale)
	_draw_band(canvas, points, sides, PATH_EDGE, Vector2(0, 3.4 * scale), Color(0, 0, 0, 0.30))
	_draw_band(canvas, points, sides, PATH_EDGE, Vector2(0, 1.6 * scale), edge.darkened(0.35))
	_draw_band(canvas, points, sides, PATH_EDGE, Vector2.ZERO, edge)
	_draw_band(canvas, points, sides, PATH_HALF, Vector2.ZERO, stone)
	var light := PackedVector2Array()
	var length := 0.0
	var joint := PATH_JOINT * scale * 0.5
	for k in points.size():
		var up := -1.0 if sides[k].y > 0.0 else 1.0
		light.append(points[k] + sides[k] * (PATH_HALF - 1.2) * up)
		if k == 0:
			continue
		var step := points[k].distance_to(points[k - 1])
		while joint <= length + step:
			var at := points[k - 1].lerp(points[k], (joint - length) / step)
			canvas.draw_line(at - sides[k] * PATH_HALF, at + sides[k] * PATH_HALF, Color(edge, 0.42), 0.9 * scale, true)
			joint += PATH_JOINT * scale
		length += step
	canvas.draw_polyline(light, Color(stone.lightened(0.55), 0.75), 0.9 * scale, true)


## Una capa de la cinta: de un lado al otro del camino, movida `shift`.
func _draw_band(canvas: Node2D, points: PackedVector2Array, sides: PackedVector2Array, half: float,
		shift: Vector2, color: Color) -> void:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var vertices := PackedVector2Array()
	var indices := PackedInt32Array()
	for k in points.size():
		left.append(points[k] + shift + sides[k] * half)
		right.append(points[k] + shift - sides[k] * half)
		vertices.append(left[k])
		vertices.append(right[k])
		if k > 0:
			indices.append_array([k * 2 - 2, k * 2 - 1, k * 2, k * 2 - 1, k * 2 + 1, k * 2])
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), indices, vertices, PackedColorArray([color]))
	if color.a == 1.0:
		# Los bordes de los triángulos no se suavizan: se repasan con una línea.
		canvas.draw_polyline(left, color, 1.5, true)
		canvas.draw_polyline(right, color, 1.5, true)


## Círculo `i` (completado, bloqueado o que aún no existe); el activo lo
## dibuja _active_node.
func _draw_badge(canvas: Node2D, i: int) -> void:
	if i == _active and _has_active():
		return
	var completed := _shows_completed(i)
	_draw_circle_face(canvas, i, DONE if completed else LOCKED, TEXT_COLOR if completed else LOCKED_TEXT)
	if _is_paid(i):
		_draw_padlock(canvas, _circles[i]["size"] * _scale())


## Candado de los niveles de pago, en la esquina de arriba del círculo.
func _draw_padlock(canvas: Node2D, circle_size: Vector2) -> void:
	var unit := circle_size.y * 0.1
	var center := Vector2(circle_size.x * 0.42, -circle_size.y * 0.42)
	var body := Rect2(center + Vector2(-2.6, -0.6) * unit, Vector2(5.2, 4.2) * unit)
	canvas.draw_arc(center + Vector2(0, -0.6) * unit, 1.7 * unit, PI, TAU, 12, ACTIVE[3], 2.0 * unit, true)
	canvas.draw_rect(body.grow(unit * 0.6), ACTIVE[3])
	canvas.draw_arc(center + Vector2(0, -0.6) * unit, 1.7 * unit, PI, TAU, 12, ACTIVE[1], unit, true)
	canvas.draw_rect(body, ACTIVE[0])
	canvas.draw_circle(body.get_center(), unit * 0.8, ACTIVE[3])


func _draw_active() -> void:
	if not _has_active():
		return
	var half: Vector2 = _circles[_active]["size"] * _scale() * 0.5
	for k: float in [1.65, 1.4]:
		_draw_ellipse(_active_node, Vector2.ZERO, half * k, ACTIVE_GLOW)
	_draw_circle_face(_active_node, _active, ACTIVE, TEXT_COLOR)


## Dibuja el círculo `i` centrado en el origen de `canvas`: una ficha gruesa
## tumbada en el suelo (sombra, canto, reborde, cara y brillo) y el número.
func _draw_circle_face(canvas: CanvasItem, i: int, colors: Array, text_color: Color) -> void:
	var circle_size: Vector2 = _circles[i]["size"] * _scale()
	var half := circle_size * 0.5
	var thick := Vector2(0, circle_size.y * 0.24)
	_draw_ellipse(canvas, thick * 1.7, half * 1.12, Color(0, 0, 0, 0.32))
	_draw_ellipse(canvas, thick, half * 1.06, colors[2].darkened(0.45))
	_draw_ellipse(canvas, thick * 0.7, half, colors[2])
	_draw_ellipse(canvas, Vector2.ZERO, half * 1.06, colors[2].darkened(0.45))
	_draw_ellipse(canvas, Vector2.ZERO, half, colors[1])
	_draw_ellipse(canvas, Vector2(0, half.y * 0.05), half * Vector2(0.86, 0.82), colors[0].darkened(0.14))
	_draw_ellipse(canvas, Vector2(0, half.y * 0.13), half * Vector2(0.82, 0.72), colors[0])
	var font := get_theme_default_font()
	var number := str(i + 1)
	var font_size := maxi(8, int(circle_size.y * NUMBER_SCALE))
	var text_size := font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var baseline := Vector2(-text_size.x * 0.5,
		font.get_ascent(font_size) * 0.5 - font.get_descent(font_size) * 0.3)
	canvas.draw_string_outline(font, baseline, number, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size,
		maxi(2, font_size / 6), colors[3])
	canvas.draw_string(font, baseline, number, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, text_color)


func _draw_ellipse(canvas: CanvasItem, center: Vector2, radii: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for k in ELLIPSE_POINTS:
		points.append(center + Vector2.from_angle(TAU * k / ELLIPSE_POINTS) * radii)
	canvas.draw_colored_polygon(points, color)
	if color.a == 1.0:
		points.append(points[0])
		canvas.draw_polyline(points, color, 1.5, true)


## Las tres estrellas de la mejor partida, en arco bajo el círculo.
func _draw_stars(canvas: Node2D, i: int) -> void:
	if not _shows_completed(i):
		return
	var circle_size: Vector2 = _circles[i]["size"] * _scale()
	var stars := GameState.best_stars(i)
	var radius := circle_size.x * STAR_RADIUS
	var count := _finish_stars if _finish != Finish.NONE and i == _finish_level else 3
	for k in count:
		StarIcon.draw_star(canvas, _star_offset(i, k), radius, stars.size() == 3 and stars[k])


## Sitio de la estrella `k` respecto al centro del círculo `i`.
func _star_offset(i: int, k: int) -> Vector2:
	var circle_size: Vector2 = _circles[i]["size"] * _scale()
	var side := k - 1
	return Vector2(side * circle_size.x * STAR_SPACING,
		circle_size.y * 0.5 + circle_size.x * (STAR_RADIUS * 0.9 + absf(side) * STAR_ARC))


func _draw_ring() -> void:
	if _selected >= _circles.size():
		return
	var radii: Vector2 = _circles[_selected]["size"] * _scale() * 0.5 + Vector2(10, 8)
	var points := PackedVector2Array()
	for s in 41:
		var a := TAU * s / 40.0
		points.append(Vector2(cos(a) * radii.x, sin(a) * radii.y))
	_ring_node.draw_polyline(points, SELECTED_RING, 3.0, true)


## Texto del cartel de la zona `i`: el número romano seguido del nombre
## («II. LAS TIERRAS SALVAJES»), palabra a palabra.
func _zone_words(i: int) -> Array[String]:
	var words: Array[String] = [ROMAN[mini(i, ROMAN.size() - 1)] + "."]
	if i < ZONE_KEYS.size():
		words.append_array(tr(ZONE_KEYS[i]).split(" ", false))
	return words


## Hueco para el texto dentro del cartel: entre el emblema y la punta.
func _zone_text_area(rect: Rect2) -> Rect2:
	return Rect2(rect.position + Vector2(rect.size.x * 0.39, rect.size.y * 0.25),
		Vector2(rect.size.x * 0.51, rect.size.y * 0.48))


## Tamaño de letra más grande con el que `words`, repartidas en líneas,
## caben en `rect`.
func _fit_font_size(rect: Rect2, words: Array[String], font: Font) -> int:
	var font_size := maxi(int(rect.size.y), 8)
	while font_size > 8:
		var lines := _wrap(words, font, font_size, rect.size.x)
		var widest := 0.0
		for line in lines:
			widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
		if lines.size() * font.get_height(font_size) <= rect.size.y and widest <= rect.size.x:
			break
		font_size -= 1
	return font_size


## Escribe `words` en `rect` (en `canvas`), repartidas en líneas y centradas en vertical.
## `align` es la alineación horizontal de cada línea (izquierda o centro) y
## `font_size` el tamaño de letra (0 = el más grande que quepa).
func _draw_fitted_text(canvas: CanvasItem, rect: Rect2, words: Array[String], font: Font, color: Color,
		align := HORIZONTAL_ALIGNMENT_CENTER, font_size := 0) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	if font_size <= 0:
		font_size = _fit_font_size(rect, words, font)
	var lines := _wrap(words, font, font_size, rect.size.x)
	var line_h := font.get_height(font_size)
	var y := rect.position.y + (rect.size.y - lines.size() * line_h) * 0.5 + font.get_ascent(font_size)
	var outline_size := maxi(3, font_size / 5)
	for line in lines:
		var w := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var x := rect.position.x
		if align == HORIZONTAL_ALIGNMENT_CENTER:
			x += (rect.size.x - w) * 0.5
		var pos := Vector2(x, y)
		canvas.draw_string_outline(font, pos, line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline_size, LABEL_OUTLINE)
		canvas.draw_string(font, pos, line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
		y += line_h


func _wrap(words: Array[String], font: Font, font_size: int, max_width: float) -> Array[String]:
	var lines: Array[String] = []
	var current := ""
	for word in words:
		var candidate := word if current == "" else current + " " + word
		if current != "" and font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > max_width:
			lines.append(current)
			current = word
		else:
			current = candidate
	if current != "":
		lines.append(current)
	return lines


# --- Posiciones -----------------------------------------------------------------

## Escala de la imagen: ocupa todo el ancho del mapa y, como mínimo, todo
## el alto (si sobra anchura se recorta por los lados, centrada).
func _scale() -> float:
	if _image_size.x <= 0.0 or _image_size.y <= 0.0:
		return 1.0
	return maxf(size.x / _image_size.x, size.y / _image_size.y)


func _content_height() -> float:
	return _image_size.y * _scale()


## Esquina superior izquierda de la imagen en pantalla. Con _scroll = 0 se ve
## la parte de abajo (la salida); al subir, _scroll crece.
func _image_origin() -> Vector2:
	var x := (size.x - _image_size.x * _scale()) * 0.5
	return Vector2(x, size.y - _content_height() + _scroll)


func _to_screen(point: Vector2) -> Vector2:
	return _image_origin() + point * _scale()


func _to_screen_rect(rect: Rect2) -> Rect2:
	return Rect2(_to_screen(rect.position), rect.size * _scale())


## `rect` de la imagen, escalado (en coordenadas de _content).
func _scaled_rect(rect: Rect2) -> Rect2:
	return Rect2(rect.position * _scale(), rect.size * _scale())


func _circle_center(i: int) -> Vector2:
	return _to_screen(_circles[i]["pos"])


# --- Selección y desplazamiento ---------------------------------------------

func _tap(at: Vector2) -> void:
	if _to_screen_rect(_start_label).grow(12.0).has_point(at):
		start_tapped.emit()
		return
	for i in _circles.size():
		var half: Vector2 = _circles[i]["size"] * _scale() * (0.5 + TAP_MARGIN)
		var d := (at - _circle_center(i)) / half
		if d.length_squared() <= 1.0:
			_selected = i
			if GameState.is_unlocked(i):
				level_chosen.emit(i)
			elif _is_paid(i):
				paid_level_tapped.emit()
			return


func _select(index: int) -> void:
	if index < 0 or index >= _circles.size():
		return
	_selected = index
	_center_on(_selected, false)
	_update_ring()


## El nivel solo está en el juego completo, que aún no se ha comprado.
func _is_paid(i: int) -> bool:
	return i >= Levels.playable_count() and Levels.exists(i)


func _selectable_count() -> int:
	return maxi(1, mini(Levels.playable_count(), _circles.size()))


## Nivel activo: el primero desbloqueado sin completar (o el último si están
## todos completados).
func _next_level() -> int:
	for i in _selectable_count():
		if GameState.is_unlocked(i) and not GameState.is_completed(i):
			return i
	return _selectable_count() - 1


func _max_scroll() -> float:
	return maxf(0.0, _content_height() - size.y)


func _center_on(i: int, instant := true) -> void:
	if i >= _circles.size():
		return
	var y: float = _circles[i]["pos"].y * _scale()
	var target := clampf(size.y * 0.5 - y - size.y + _content_height(), 0.0, _max_scroll())
	if instant:
		_scroll = target
	else:
		# Se desliza hasta él (con la inercia del arrastre).
		_velocity = (target - _scroll) * FRICTION
	_clamp_scroll()


func _scroll_by(amount: float) -> void:
	_velocity = 0.0
	_scroll += amount
	_clamp_scroll()


func _clamp_scroll() -> void:
	var clamped := clampf(_scroll, 0.0, _max_scroll())
	if clamped != _scroll:
		_velocity = 0.0
	_scroll = clamped
	_update_content_position()


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
