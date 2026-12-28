class_name Benchmark
extends Node
## Banco de pruebas de rendimiento (solo en builds de depuración).
##
## Si existe user://benchmark.txt, el menú lo lanza al arrancar (ver
## maybe_start): el archivo tiene los números de nivel (desde 1) separados
## por espacios. Para cada nivel abre la partida, deja que el cubo ruede y
## mide los fotogramas por segundo en varios escenarios, desactivando cosas
## una a una para ver cuánto cuesta cada una. Los resultados se escriben en
## el log (líneas «BENCH», ver `adb logcat -s godot`) y en
## user://benchmark_result.txt; al acabar cierra el juego.
##
## En el móvil (build de depuración):
##   adb shell "run-as com.tonyjdev.mazecube sh -c 'echo 200 1 > files/benchmark.txt'"
##   (nivel final: 'echo final > files/benchmark.txt', o 'final full')
##   adb shell monkey -p com.tonyjdev.mazecube -c android.intent.category.LAUNCHER 1
##   adb shell "run-as com.tonyjdev.mazecube cat files/benchmark_result.txt"

const REQUEST := "user://benchmark.txt"
const RESULT := "user://benchmark_result.txt"
## Espera tras cargar el nivel (aparición del tablero y del cubo) y duración
## de cada medida.
const SETTLE_TIME := 6.0
const SAMPLE_TIME := 5.0

var _levels: Array[int] = []
## Con «pair», arenas de pruebas por su nombre ("pair mazmorra4").
var _arenas: Array[String] = []
## Modo «frames»: juega cada nivel FRAMES_TIME segundos y apunta los
## fotogramas lentos (más de SLOW_FRAME_MS) con los disparos y explosiones.
var _frames_mode := false
## Modo «sky»: solo las variantes del fondo y la luz ambiente, con capturas
## (user://shot_<nivel>_<n>.png) para comparar el aspecto.
var _sky_mode := false
## Modo «matte»: brillo especular desactivado en los materiales mates o en
## todos, con capturas.
var _matte_mode := false
## Modo «repeat»: la misma medida varias veces sin tocar nada.
var _repeat_mode := false
## Modo «map»: abre la pausa y guarda capturas del mapa 2D
## (user://map_<nivel>_<n>.png): al abrir, con la leyenda, acercado y
## centrado en el cubo.
var _map_mode := false
## Modo «shop»: captura del nivel (con la tienda) y de la tienda abierta
## (user://shop_<nivel>_<n>.png), sin comprar nada.
var _shop_mode := false
## Modo «leak»: deja jugar el nivel un rato con los ajustes del jugador
## para mirar desde fuera si la memoria nativa crece (ver _leak_check).
var _leak_mode := false
## Modo «final»: recorre los momentos más cargados del nivel 200 con los
## ajustes del jugador (con «full», el 3D al 100 %, para ver el margen) y
## apunta cómo se reparten los tiempos de los fotogramas. El cubo no muere y
## el progreso no se guarda.
var _final_mode := false
## Con «ending», la escena final del juego (OriginFinale) y el desenlace (Ending),
## enteros, por tramos.
var _ending := false
## Con «outro», solo el desenlace.
var _outro := false
## Modo «intro»: la introducción (Intro) desde el menú, por tramos.
var _intro_mode := false
var _full_scale := false
## Con «diag», solo el combate de El Origen, quitando cosas de una en una.
var _diag := false
## Con «frozen», la vista congelada (ver _freeze_origin); «shots» la guarda.
var _frozen := false
var _shots := false
## Modo «bombs»: bombas encendidas y explosiones junto al cubo en cada nivel,
## y lo que cuesta cada explosión.
var _bombs_mode := false
## Modo «aim»: el cubo rueda cerca de cada cañón, siempre listo para disparar.
var _aim_mode := false
## Modo «who»: juega el nivel cronometrando el _process de cada script y dice
## cuál ha tardado más en cada fotograma lento.
var _who_mode := false
## Modo «why»: anota qué pasa en cada tirón y repite el mismo recorrido
## quitando cosas de una en una.
var _why_mode := false
var _pair_mode := false
## Modo «gate»: con y sin la escalinata de la mazmorra (ver Gateway), con el cubo parado a su lado.
var _gate_mode := false
const LEAK_PHASE := 15.0
const FRAMES_TIME := 40.0
const SLOW_FRAME_MS := 25.0
var _lines: PackedStringArray = []


static func maybe_start(tree: SceneTree) -> bool:
	if not OS.is_debug_build() or not FileAccess.file_exists(REQUEST):
		return false
	if tree.root.has_node("Benchmark"):
		return true
	var bench := Benchmark.new()
	bench.name = "Benchmark"
	for word in FileAccess.get_file_as_string(REQUEST).split(" ", false):
		if word.strip_edges() == "frames":
			bench._frames_mode = true
		elif word.strip_edges() == "sky":
			bench._sky_mode = true
		elif word.strip_edges() == "matte":
			bench._matte_mode = true
		elif word.strip_edges() == "repeat":
			bench._repeat_mode = true
		elif word.strip_edges() == "map":
			bench._map_mode = true
		elif word.strip_edges() == "shop":
			bench._shop_mode = true
		elif word.strip_edges() == "final":
			bench._final_mode = true
		elif word.strip_edges() == "intro":
			bench._intro_mode = true
		elif word.strip_edges() == "outro":
			bench._outro = true
		elif word.strip_edges() == "ending":
			bench._ending = true
		elif word.strip_edges() == "bombs":
			bench._bombs_mode = true
		elif word.strip_edges() == "aim":
			bench._aim_mode = true
		elif word.strip_edges() == "who":
			bench._who_mode = true
		elif word.strip_edges() == "why":
			bench._why_mode = true
		elif word.strip_edges() == "pair":
			bench._pair_mode = true
		elif word.strip_edges() == "gate":
			bench._gate_mode = true
		elif word.strip_edges() == "diag":
			bench._diag = true
		elif word.strip_edges() == "frozen":
			bench._diag = true
			bench._frozen = true
		elif word.strip_edges() == "shots":
			bench._shots = true
		elif word.strip_edges() == "full":
			bench._full_scale = true
		elif word.strip_edges() == "leak":
			bench._leak_mode = true
		elif word.strip_edges().is_valid_int():
			bench._levels.append(int(word.strip_edges()))
		elif BossArena.ARENAS.has(word.strip_edges()):
			bench._arenas.append(word.strip_edges())
	tree.root.add_child.call_deferred(bench)
	return true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_log("dispositivo %s, %s, ventana %s, fps máx %d" % [OS.get_model_name(),
		RenderingServer.get_video_adapter_name(), get_viewport().get_visible_rect().size,
		DisplayServer.screen_get_refresh_rate()])
	GameState.read_only = true
	if _final_mode:
		await _bench_final()
	if _intro_mode:
		await _bench_intro()
	if _ending:
		await _bench_ending()
	if _outro:
		await _wait(2.0)
		await _bench_outro()
	for level in _levels:
		await _bench_level(level)
	if not _arenas.is_empty():
		await _open_level(1)
	for arena in _arenas:
		var game := get_tree().current_scene
		game._load_boss_arena(arena)
		await _wait(SETTLE_TIME)
		_log("arena %s" % arena)
		await _bench_pair(0, game)
	var file := FileAccess.open(RESULT, FileAccess.WRITE)
	if file:
		file.store_string("\n".join(_lines) + "\n")
	_log("FIN")
	get_tree().quit()


func _open_level(number: int) -> void:
	GameState.play_level(number - 1)
	await _wait(1.0)
	while GameState.is_loading:
		# La pantalla de carga espera a que se pulse Continuar.
		for node in get_tree().root.get_children():
			if node is LoadingScreen and node._continue_button.visible:
				node._continue_button.pressed.emit()
		await get_tree().process_frame
	await _wait(SETTLE_TIME)


func _bench_level(number: int) -> void:
	await _open_level(number)
	var game := get_tree().current_scene
	var level: Level = game.get_node("Level")
	if _frames_mode:
		await _log_slow_frames(number, level)
		return
	if _map_mode:
		await _map_shots(number, game)
		return
	if _shop_mode:
		await _shop_shots(number, game)
		return
	if _leak_mode:
		await _leak_check(number, game)
		return
	if _why_mode:
		await _bench_why(number, game)
		return
	if _pair_mode:
		await _bench_pair(number, game)
		return
	if _gate_mode:
		await _bench_gate(number, game)
		return
	if _who_mode:
		await _bench_who(number, game)
		return
	if _aim_mode:
		await _bench_aim(number, game)
		return
	if _bombs_mode:
		await _bench_bombs(number, game)
		return
	var cube: RollingCube = game.get_node("Cube")
	var sun: DirectionalLight3D = game.get_node("Sun")
	var viewport := get_viewport()
	# El cubo se queda quieto (la cámara lo sigue igual): así no muere ni
	# llega a la meta durante la medida.
	cube.set_process(false)
	RenderingServer.viewport_set_measure_render_time(viewport.get_viewport_rid(), true)
	_log("renderizador %s, MSAA %d" % [RenderingServer.get_current_rendering_method(), viewport.msaa_3d])
	_log("nivel %d: %d nodos, pantalla %s, interfaz %s" % [number, game.get_tree().get_node_count(),
		DisplayServer.window_get_size(), viewport.get_visible_rect().size])
	# Combinaciones de ajustes: cada una se aplica, se mide y se deshace.
	var shadow_quality: int = ProjectSettings.get_setting(
		"rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality.mobile")
	var camera: Node = game.get_node("Camera3D")
	var atlas: int = ProjectSettings.get_setting_with_override(
		"rendering/lights_and_shadows/directional_shadow/size")
	var env: Environment = game.get_node("WorldEnvironment").environment
	var bg := env.background_mode
	var bg_color := env.background_color
	var refl := env.reflected_light_source
	var radiance := env.sky.radiance_size
	var ambient := env.ambient_light_source
	var tonemap := env.tonemap_mode
	var setups := [
		["normal (3D al 75 %)", {"scale": 0.75}],
		["3D al 67 %", {"scale": 0.67}],
		["3D al 60 %", {"scale": 0.6}],
		["BASE: 3D al 100 %", {}],
		["sin MSAA", {"msaa": false}],
		["sin sombras", {"shadows": false}],
		["fondo de color (sin cielo)", {"sky": false}],
		["sin tonemap", {"tonemap": false}],
		["luz por vértice", {"shading": BaseMaterial3D.SHADING_MODE_PER_VERTEX}],
		["sin iluminación", {"shading": BaseMaterial3D.SHADING_MODE_UNSHADED}],
		["sin transparentes", {"no_alpha": true}],
		["solo terreno", {"terrain_only": true}],
		["sin UI", {"ui": false}],
		["cielo+vértice+sin MSAA", {"sky": false, "msaa": false,
			"shading": BaseMaterial3D.SHADING_MODE_PER_VERTEX}],
		["sin 3D ni UI", {"no3d": true, "ui": false}],
		["base 100 % (otra vez)", {}],
	]
	if _sky_mode:
		setups = [
			["actual", {"shot": true}],
			["reflejos de 64", {"radiance": Sky.RADIANCE_SIZE_64}],
			["reflejos de 32", {"radiance": Sky.RADIANCE_SIZE_32, "shot": true}],
			["sin reflejos del cielo", {"refl": false}],
			["actual (otra vez)", {}],
		]
	if _matte_mode:
		setups = [
			["actual", {"shot": true}],
			["mates sin especular", {"specular": "matte", "shot": true}],
			["todos sin especular", {"specular": "all", "shot": true}],
			["actual (otra vez)", {}],
		]
	if _repeat_mode:
		setups = [["actual 1", {}], ["actual 2", {}], ["actual 3", {}], ["actual 4", {}]]
	var shot := 0
	var materials := _materials(game)
	# Sin vsync para ver cuánto margen hay por encima de 60 fps.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for setup: Array in setups:
		var o: Dictionary = setup[1]
		# Base al 100 % para que la GPU no llegue a 60 fps y se vea lo que
		# ahorra cada cambio (Android no deja quitar la vsync).
		viewport.scaling_3d_scale = o.get("scale", 1.0)
		RenderingServer.directional_shadow_atlas_set_size(o.get("atlas", atlas), true)
		RenderingServer.directional_soft_shadow_filter_set_quality(o.get("quality", shadow_quality))
		sun.directional_shadow_max_distance = o.get("distance", 40.0)
		sun.shadow_enabled = o.get("shadows", GameState.shadows)
		game.get_node("UI").visible = o.get("ui", true)
		viewport.disable_3d = o.get("no3d", false)
		viewport.msaa_3d = Viewport.MSAA_4X if o.get("msaa", GameState.antialiasing) else Viewport.MSAA_DISABLED
		var sky: bool = o.get("sky", true)
		env.background_mode = Environment.BG_SKY if o.get("sky_bg", false) \
			else bg if sky else Environment.BG_COLOR
		env.background_color = bg_color
		env.reflected_light_source = refl if o.get("refl", true) else Environment.REFLECTION_SOURCE_BG
		if env.sky.radiance_size != o.get("radiance", radiance):
			env.sky.radiance_size = o.get("radiance", radiance)
			await _wait(1.0)
		env.ambient_light_source = ambient if sky and o.get("amb", true) else Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.5, 0.55, 0.62)
		env.tonemap_mode = tonemap if o.get("tonemap", true) else Environment.TONE_MAPPER_LINEAR
		var hidden: Array = []
		for mat in materials:
			if not is_instance_valid(mat):
				continue
			mat.shading_mode = o.get("shading", materials[mat]["shading"])
			var spec: String = o.get("specular", "")
			var matte: bool = mat.roughness >= 0.8 and mat.metallic == 0.0
			mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED \
				if spec == "all" or (spec == "matte" and matte) else materials[mat]["specular"]
			if o.get("no_alpha", false) and mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				for node in materials[mat]["nodes"]:
					if is_instance_valid(node) and node.visible:
						node.visible = false
						hidden.append(node)
		if o.get("terrain_only", false):
			for node in level.get_children():
				if node is Node3D and node != level._terrain and node.visible:
					node.visible = false
					hidden.append(node)
			if cube.visible:
				cube.visible = false
				hidden.append(cube)
		if o.has("shading") or o.has("specular"):
			# Recompilación de los shaders.
			await _wait(2.0)
		await _sample(setup[0])
		if o.get("shot", false):
			shot += 1
			viewport.get_texture().get_image().save_png("user://shot_%d_%d.png" % [number, shot])
		for node in hidden:
			if is_instance_valid(node):
				node.visible = true
	cube.set_process(true)


# --- Nivel final ---------------------------------------------------------------

## La introducción, tres veces: calma y sombra, rayo y corrupción, acercamiento
## y superficie.
func _bench_intro() -> void:
	await _wait(2.0)
	var menu := get_tree().current_scene
	for run in 3:
		menu._play_intro("main")
		while menu._intro == null:
			await get_tree().process_frame
		var edges := [0.0, 0.5, Intro.HIT_AT, Intro.ZOOM_AT, Intro.LAND_AT + 0.5, Intro.END_AT]
		await _bench_parts("introducción, vuelta %d" % (run + 1), menu._intro, edges)
		await _wait(2.0)


## Mide una escena con `_time` y `_done` hasta que acaba, por tramos.
func _bench_parts(title: String, scene: Node, edges: Array) -> void:
	var parts: Array[PackedFloat32Array] = []
	for i in edges.size() - 1:
		parts.append(PackedFloat32Array())
	var tris := 0
	var last := Time.get_ticks_usec()
	while not scene._done:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var at: float = scene._time
		for i in parts.size():
			if at >= edges[i] and at < edges[i + 1]:
				parts[i].append((now - last) / 1000.0)
		last = now
		tris = maxi(tris, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	_log("%s (tris máx %d)" % [title, tris])
	for i in parts.size():
		var all := parts[i]
		if all.is_empty():
			continue
		all.sort()
		var total := 0.0
		var slow := 0
		for ms in all:
			total += ms
			slow += int(ms > 20.0)
		_log("  %.1f-%.1f s: %.1f fps | peor %.1f ms | >20 ms %.1f %%" % [edges[i], edges[i + 1],
			all.size() * 1000.0 / total, all[all.size() - 1], 100.0 * slow / all.size()])


func _bench_ending() -> void:
	await _open_level(1)
	await _wait(SETTLE_TIME)
	var game := get_tree().current_scene
	for run in 3:
		game._play_finale()
		var finale: OriginFinale = null
		while finale == null:
			await get_tree().process_frame
			for child in game.level.get_children():
				if child is OriginFinale:
					finale = child
		# Tramos: llegada, calentamiento, trozos, explosión y humo.
		var edges := [0.0, 3.0, 5.5, OriginFinale.BOOM_AT, OriginFinale.BOOM_AT + 2.5, OriginFinale.END_AT]
		await _bench_parts("escena final, vuelta %d" % (run + 1), finale, edges)
		finale.queue_free()
		await _wait(1.0)
	await _bench_outro()


## El desenlace (Ending): corrupción, limpieza lejana, limpieza cercana y sol.
func _bench_outro() -> void:
	GameState.show_ending()
	while not get_tree().current_scene is Ending:
		await get_tree().process_frame
	var edges := [0.0, 1.0, Ending.HEAL_AT, Ending.SKY_AT, Ending.NEAR_AT, Ending.HEALED_AT, Ending.END_AT]
	await _bench_parts("desenlace", get_tree().current_scene, edges)
	await _wait(8.0)


func _bench_final() -> void:
	await _open_level(189)
	if _full_scale:
		get_viewport().scaling_3d_scale = 1.0
	_log("3D al %d %%, sombras %s, MSAA %d, FXAA %d" % [roundi(get_viewport().scaling_3d_scale * 100.0),
		GameState.shadows, get_viewport().msaa_3d, get_viewport().screen_space_aa])
	var game := get_tree().current_scene
	game.cube.invincible = true
	if not _diag:
		await _pace("nivel 189, referencia", 12.0)
	GameState._inside_runs.clear()
	await _open_level(200)
	if _full_scale:
		get_viewport().scaling_3d_scale = 1.0
	game = get_tree().current_scene
	var level: Level = game.level
	var cube: RollingCube = game.cube
	cube.invincible = true
	await _pace("entrada", 8.0)
	# El Origen con una sola torre y todos los enemigos que suelta.
	var origin := level.boss as OriginBoss
	_put(game, Vector2i(10, 10), Vector2i.RIGHT)
	while origin.towers.size() > 1:
		_break_tower(origin)
	await _until(func() -> bool: return origin._alive_minions().size() >= 6, 45.0)
	if _frozen:
		await _freeze_origin(game, origin)
		return
	if _diag:
		await _diagnose_origin(game, origin)
		return
	await _pace("El Origen, %d enemigos" % origin._alive_minions().size(), 15.0)
	_break_tower(origin)
	await _pace("caída", 4.0)
	_put(game, Vector2i(18, 9), Vector2i.DOWN)
	await _pace("acople de la estructura", OriginBoss.DOCK_TIME + OriginBoss.LOCK_TIME)
	await _pace("estructura acoplada", 8.0, func() -> bool: return cube.is_finished)
	if not cube.is_finished:
		cube.is_finished = true
		cube.reached_goal.emit()
	await _pace("paso al interior (en negro)", 30.0, func() -> bool: return game._inside and not cube.is_finished)
	await cube.appeared
	_put(game, Vector2i(44, 7), Vector2i.RIGHT)
	await _until(func() -> bool: return level.interior.minions.size() >= 6, 45.0)
	await _pace("zona 3, %d enemigos" % level.interior.minions.size(), 12.0)
	_put(game, Vector2i(75, 7), Vector2i.RIGHT)
	var first := level.boss as FirstCubeBoss
	await _pace("puente y llegada del jefe", 7.0)
	await _until(func() -> bool: return first.awake, 30.0)
	await _pace("El Primer Cubo entero", 12.0)
	await _break_pieces(first, func() -> bool: return first.pieces.size() >= 4)
	await _wait(5.0)
	await _pace("cuatro cubos pequeños", 12.0)
	await _break_pieces(first, func() -> bool: return first.pieces.size() <= 1)
	await _until(func() -> bool: return first.waves.minions.size() >= 5, 25.0)
	await _pace("último cubo, %d perseguidores y %d cabezas" % [first.waves.minions.size(), first.heads.size()], 12.0)
	await _break_pieces(first, func() -> bool: return level.boss == null)
	await _until(func() -> bool: return level.interior.escaping, 5.0)
	await _pace("huida", 60.0, func() -> bool:
		_steer(cube, level.interior._order)
		return cube.is_finished)
	_log("  huida completada: %s, caídas %d" % [cube.is_finished, game._run_deaths])


## Cada medida empieza con los enemigos que haya y sin que salgan más.
func _diagnose_origin(game: Node, origin: OriginBoss) -> void:
	var level: Level = game.level
	var minions: Array[Enemy] = origin._alive_minions().duplicate()
	var sun: DirectionalLight3D = game.get_node("Sun")
	var viewport := get_viewport()
	var scale := viewport.scaling_3d_scale
	origin.set_process(false)
	var think := func(on: bool) -> void:
		for minion in minions:
			if is_instance_valid(minion):
				minion.set_process(on)
	var show := func(on: bool) -> void:
		for minion in minions:
			if is_instance_valid(minion):
				minion.visible = on
	var same := func(_on: bool) -> void: pass
	var setups := [
		["todo (jefe parado)", same],
		["enemigos sin pensar", think],
		["enemigos sin pensar ni verse", func(on: bool) -> void: think.call(on); show.call(on)],
		["sin la estructura", func(on: bool) -> void: origin.visible = on],
		["sin interfaz", func(on: bool) -> void: game.get_node("UI").visible = on],
		["sin sombras", func(on: bool) -> void: sun.shadow_enabled = on],
		["3D al 60 %", func(on: bool) -> void: viewport.scaling_3d_scale = scale if on else 0.6],
		["sin terreno", func(on: bool) -> void: level._terrain.visible = on],
		["nada se mueve", func(on: bool) -> void: level.set_process(on); game.cube.set_process(on); think.call(on)],
		["todo (otra vez)", same],
	]
	for setup: Array in setups:
		setup[1].call(false)
		await _wait(0.5)
		await _pace(setup[0], 6.0)
		setup[1].call(true)


## La misma vista congelada, con el jefe delante y el 3D al 100 % para que la
## GPU no llegue a 60 fps: milisegundos por fotograma quitando cosas de una en
## una, en FROZEN_TURNS vueltas alternas (si no coinciden, es ruido).
func _freeze_origin(game: Node, origin: OriginBoss) -> void:
	var level: Level = game.level
	_put(game, Vector2i(18, 10), Vector2i.RIGHT)
	await _until(func() -> bool: return origin._spot.distance_to(Vector2(game.cube.cell)) < 4.0, 20.0)
	# En pausa: el cubo y el nivel tienen su propio modo y no bastaría con parar
	# el nodo del juego. La cámara sigue aunque haya pausa.
	get_tree().paused = true
	game.camera.process_mode = Node.PROCESS_MODE_DISABLED
	var root := get_tree().root
	var first: Image
	_log("  jefe en %s, opacidad %.2f" % [origin._spot, origin._alpha])
	root.scaling_3d_scale = 1.0
	var sun: DirectionalLight3D = game.get_node("Sun")
	var env: Environment = game.get_node("WorldEnvironment").environment
	var refl := env.reflected_light_source
	var tonemap := env.tonemap_mode
	var quality: int = ProjectSettings.get_setting(
		"rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality.mobile")
	var reflections := func(on: bool) -> void:
		env.reflected_light_source = refl if on else Environment.REFLECTION_SOURCE_SKY
	# El jefe, transparente como cuando tapa al cubo.
	for part in origin._stages:
		part.visible = true
		part.position.y = 0.0
	origin._alpha = OriginBoss.SEE_THROUGH
	origin._apply_alpha()
	var lit := func(on: bool) -> void:
		for mat: StandardMaterial3D in [origin._hull_mat, origin._light_mat]:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if on else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	var filter := func(value: int) -> void: RenderingServer.directional_soft_shadow_filter_set_quality(value)
	var setups := [
		["REFERENCIA", func(_on: bool) -> void: pass],
		["con reflejos del cielo", reflections],
		["jefe transparente iluminado", lit],
		["las dos cosas", func(on: bool) -> void:
			reflections.call(on)
			lit.call(on)],
		["sombras, filtro 1", func(on: bool) -> void: filter.call(quality if on else 1)],
		["sin sombras", func(on: bool) -> void: sun.shadow_enabled = on],
		["sin jefe", func(on: bool) -> void: origin.visible = on],
		["sin tonemap", func(on: bool) -> void: env.tonemap_mode = tonemap if on else Environment.TONE_MAPPER_LINEAR],
		["sin terreno", func(on: bool) -> void: level._terrain.visible = on],
	]
	var results := {}
	for turn in FROZEN_TURNS:
		for setup: Array in setups:
			setup[1].call(false)
			# Que se preparen los materiales y se vacíe la cola de la pantalla.
			await _wait(1.0 if turn == 0 else 0.4)
			if turn == 0 and _shots:
				root.get_texture().get_image().save_png("user://frozen_%02d.png" % setups.find(setup))
			if setup[0] == "REFERENCIA":
				var image := root.get_texture().get_image()
				if first == null:
					first = image
				else:
					_log("  vuelta %d, diferencia con la primera vista: %s" % [turn + 1,
						first.compute_image_metrics(image, false)])
			var start := Time.get_ticks_usec()
			var frames := 0
			while Time.get_ticks_usec() - start < 2500000:
				await get_tree().process_frame
				frames += 1
			results.get_or_add(setup[0], []).append((Time.get_ticks_usec() - start) / 1000.0 / frames)
			setup[1].call(true)
	var base := 0.0
	for setup: Array in setups:
		var mean := 0.0
		var text := ""
		for ms: float in results[setup[0]]:
			mean += ms / FROZEN_TURNS
			text += " %5.1f" % ms
		if setup[0] == "REFERENCIA":
			base = mean
		_log("  %-30s %5.1f ms (%+5.1f) |%s" % [setup[0], mean, mean - base, text])


# --- Bombas ------------------------------------------------------------------

const BOMB_EVERY := 1.5
const FROZEN_TURNS := 4

func _bench_bombs(number: int, game: Node) -> void:
	if _full_scale:
		get_viewport().scaling_3d_scale = 1.0
	var level: Level = game.level
	var cube: RollingCube = game.cube
	cube.invincible = true
	# Los cañones no disparan por su cuenta y el cubo se queda quieto.
	for cannon: MortarCannon in level._mortars.values():
		cannon._time_left = INF
	cube.set_process(false)
	_log("nivel %d: bombas, %d cañones, 3D al %d %%" % [number, level._mortars.size(),
		roundi(get_viewport().scaling_3d_scale * 100.0)])
	_time_bomb_scripts(level)
	await _pace("sin bombas", 8.0)
	# Encendidas sin llegar a explotar.
	for count: int in [1, 3]:
		var lit: Array[Bomb] = []
		for i in count:
			lit.append(_drop_bomb(level, i))
		await _wait(1.0)
		await _pace("%d encendidas, sin explotar" % count, 8.0, func() -> bool:
			for bomb in lit:
				bomb.fuse_left = 1.5
			return false)
		for bomb in lit:
			level._bombs.erase(bomb)
			bomb.queue_free()
		await _wait(0.5)
	await _explosions(level, "explosiones", 1)
	await _explosions(level, "explosiones de tres en tres", 3)
	await _pace("sin bombas (otra vez)", 8.0)
	cube.set_process(true)


func _bench_why(number: int, game: Node) -> void:
	var level: Level = game.level
	var cube: RollingCube = game.cube
	var viewport := get_viewport()
	var rid := viewport.get_viewport_rid()
	var sun: DirectionalLight3D = game.get_node("Sun")
	var scale := viewport.scaling_3d_scale
	var sun_shadows := sun.shadow_enabled
	cube.invincible = true
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var glows: Array[Node] = []
	for node in level.find_children("*", "Node3D", true, false):
		if node is TileGlow or node is CheckpointTile:
			glows.append(node)
	var show := func(nodes: Array, on: bool) -> void:
		for node in nodes:
			if is_instance_valid(node):
				node.visible = on
	var same := func(_on: bool) -> void: pass
	var setups := [
		["normal", same],
		["sin árboles, rocas ni ríos", func(on: bool) -> void:
			for node in get_tree().get_nodes_in_group("wall_scenery"):
				node.visible = on],
		["sin decorado", func(on: bool) -> void:
			for node in get_tree().get_nodes_in_group("decor"):
				node.visible = on],
		["sin oscuridad", func(on: bool) -> void:
			if level.darkness:
				level.darkness.visible = on],
		["con sombras del sol" if not sun.shadow_enabled else "sin sombras", func(on: bool) -> void:
			sun.shadow_enabled = sun_shadows if on else not sun_shadows],
		["3D al 50 %", func(on: bool) -> void: viewport.scaling_3d_scale = scale if on else 0.5],
		["sin interfaz", func(on: bool) -> void: game.get_node("UI").visible = on],
		["sin brillos del suelo", func(on: bool) -> void: show.call(glows, on)],
		["sin terreno", func(on: bool) -> void: level._terrain.visible = on],
		["sin enemigos a la vista", func(on: bool) -> void: show.call(level._enemies, on)],
		["nivel parado", func(on: bool) -> void: level.set_process(on)],
		["cubo quieto", func(on: bool) -> void: cube.set_process(on)],
		["sin nada en 3D", func(on: bool) -> void: viewport.disable_3d = not on],
		["normal (otra vez)", same],
	]
	_log("nivel %d: por qué (cubo en %s, %d enemigos)" % [number, level.start_cell, level._enemies.size()])
	for setup: Array in setups:
		setup[1].call(false)
		_put(game, level.start_cell, level.start_heading)
		await _wait(1.0)
		var state := {"t": 0.0, "last": Time.get_ticks_usec(), "draws": 0.0, "nodes": 0, "ms": 0.0, "slow": 0}
		var detail: bool = setup[1] == same
		var cpu := [0.0, 0.0, 0]
		await _pace(setup[0], 12.0, func() -> bool:
			var now := Time.get_ticks_usec()
			var ms: float = (now - state["last"]) / 1000.0
			state["last"] = now
			state["t"] += ms / 1000.0
			var draws := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
			var render := RenderingServer.viewport_get_measured_render_time_cpu(rid) \
				+ RenderingServer.get_frame_setup_time_cpu()
			cpu[0] += render
			cpu[1] = maxf(cpu[1], render)
			cpu[2] += 1
			if ms > 24.0:
				state["slow"] += 1
				if detail:
					_log("      %5.2f s  %5.1f ms (antes %4.1f)  cubo %s  dibujos %d (%+d)  nodos %+d  dibujar en CPU %.1f ms" % [
						state["t"], ms, state["ms"], cube.cell, draws, draws - state["draws"],
						nodes - state["nodes"], render])
			state["ms"] = ms
			state["draws"] = draws
			state["nodes"] = nodes
			return false)
		_log("      tirones %d; dibujar en CPU: media %.1f ms, peor %.1f ms" % [state["slow"], cpu[0] / cpu[2], cpu[1]])
		setup[1].call(true)


## Coste de las figuras de los muros y del decorado, alternando el orden (el calor del
## móvil afecta por igual a todos los casos). "pair 70" en benchmark.txt.
func _bench_pair(number: int, game: Node) -> void:
	var level: Level = game.level
	game.cube.invincible = true
	var names := ["normal", "sin decorado", "sin figuras"]
	var times: Array[PackedFloat32Array] = []
	for which in names.size():
		times.append(PackedFloat32Array())
	var triangles := [0, 0, 0]
	_log("nivel %d: figuras, alternando" % number)
	for turn in 12:
		var order: Array = [[0, 1, 2], [2, 1, 0], [1, 2, 0], [0, 2, 1]][turn / 3]
		var which: int = order[turn % 3]
		for node: GeometryInstance3D in get_tree().get_nodes_in_group("wall_scenery"):
			node.visible = which != 2
		for node: GeometryInstance3D in get_tree().get_nodes_in_group("decor"):
			node.visible = which != 1
		# En los niveles de jefe, desde la última casilla de inicio (la de la sala):
		# así se mide el combate y no el tramo de entrada.
		if level.boss != null and not level._checkpoints.is_empty():
			var far: Vector2i = level._checkpoints.keys()[0]
			for c: Vector2i in level._checkpoints:
				if Vector2(c).distance_to(Vector2(level.start_cell)) > Vector2(far).distance_to(Vector2(level.start_cell)):
					far = c
			_put(game, far, Vector2i(1, 0))
		else:
			_put(game, level.start_cell, level.start_heading)
		await _wait(1.0)
		var begin := Time.get_ticks_usec()
		var last := begin
		var part := PackedFloat32Array()
		while last - begin < 8000000:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			part.append((now - last) / 1000.0)
			last = now
			triangles[which] = maxi(triangles[which], int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		times[which].append_array(part)
		_log("  %s: %.1f fps" % [names[which], part.size() * 1000000.0 / (last - begin)])
	for which in names.size():
		var all: PackedFloat32Array = times[which]
		all.sort()
		var total := 0.0
		var slow := 0
		for ms in all:
			total += ms
			slow += int(ms > 20.0)
		_log("  TOTAL %s: %.1f fps | p95 %.1f p99 %.1f ms | >20 ms %.1f %% | tris máx %d" % [names[which], all.size() * 1000.0 / total,
			all[int(all.size() * 0.95)], all[int(all.size() * 0.99)], 100.0 * slow / all.size(), triangles[which]])


func _bench_gate(number: int, game: Node) -> void:
	var level: Level = game.level
	game.cube.invincible = true
	var gates := level.get_children().filter(func(node: Node) -> bool: return node is Gateway)
	var cell: Vector2i = level.gates[0]["cell"]
	_put(game, cell if cell == level.start_cell else cell + Vector2i.UP, level.start_heading)
	game.cube.set_process(false)
	_log("nivel %d: escalinata en %s, cubo en %s" % [number, cell, game.cube.cell])
	await _wait(3.0)
	var times: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
	for turn in 8:
		var which: int = [0, 1, 1, 0][turn % 4]
		for gate: Node3D in gates:
			gate.visible = which == 0
		await _wait(1.0)
		var begin := Time.get_ticks_usec()
		var last := begin
		while last - begin < 8000000:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			times[which].append((now - last) / 1000.0)
			last = now
	for which in 2:
		var all := times[which]
		all.sort()
		var total := 0.0
		var slow := 0
		for ms in all:
			total += ms
			slow += int(ms > 20.0)
		_log("  TOTAL %s: %.1f fps | p95 %.1f p99 %.1f ms | >20 ms %.1f %%" % [["con", "sin"][which], all.size() * 1000.0 / total,
			all[int(all.size() * 0.95)], all[int(all.size() * 0.99)], 100.0 * slow / all.size()])
	game.cube.set_process(true)


## Los _process se apagan y se llaman desde aquí, en el mismo orden.
func _bench_who(number: int, game: Node) -> void:
	var level: Level = game.level
	game.cube.invincible = true
	_log("nivel %d: quién tarda (%d cañones, %d enemigos)" % [number, level._mortars.size(), level._enemies.size()])
	var nodes: Array[Node] = []
	for node in [game] + game.find_children("*", "", true, false):
		if node.get_script() and node.is_processing():
			nodes.append(node)
	var total := {}
	var worst := {}
	var blame := {}
	var slow := 0
	var slow_bomb := 0
	var frames := 0
	var boom := [-10]
	level.bomb_exploded.connect(func(_d: float) -> void: boom[0] = frames)
	var booms := 0
	var bombs := 0
	var shots := 0
	var start := Time.get_ticks_usec()
	var last := start
	var before := {}
	while last - start < 30000000:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		frames += 1
		# `before` es lo que tardó cada script en el fotograma que acaba de terminar.
		if ms > 24.0 and frames > 1:
			slow += 1
			var top := "(fuera de los scripts)"
			var cost := 3.0
			for key: String in before:
				if before[key] > cost:
					cost = before[key]
					top = key
			blame[top] = blame.get(top, 0) + 1
			if level._bombs.size() != bombs or boom[0] >= 0:
				slow_bomb += 1
		if boom[0] >= 0:
			booms += 1
		boom[0] = -10
		if level._bombs.size() > bombs:
			shots += 1
		bombs = level._bombs.size()
		before = {}
		var delta := get_process_delta_time()
		for node in nodes:
			if not is_instance_valid(node) or not node.is_inside_tree():
				continue
			node.set_process(false)
			var t := Time.get_ticks_usec()
			node._process(delta)
			var spent := (Time.get_ticks_usec() - t) / 1000.0
			var key: String = node.get_script().resource_path.get_file()
			before[key] = before.get(key, 0.0) + spent
		for key: String in before:
			total[key] = total.get(key, 0.0) + before[key]
			worst[key] = maxf(worst.get(key, 0.0), before[key])
	for node in nodes:
		if is_instance_valid(node):
			node.set_process(true)
	_log("  %.1f fps, %d fotogramas de más de 24 ms (%d con disparo o explosión); %d disparos, %d explosiones" % [
		frames * 1000000.0 / (last - start), slow, slow_bomb, shots, booms])
	_log("  culpables: %s" % [blame])
	var keys := total.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return worst[a] > worst[b])
	for key: String in keys.slice(0, 8):
		_log("    %-24s media %5.2f ms, peor %5.1f ms" % [key, total[key] / frames, worst[key]])


## Compara los fotogramas en los que un cañón sigue listo y sin disparar (busca
## blanco en cada uno) con los demás.
func _bench_aim(number: int, game: Node) -> void:
	var level: Level = game.level
	game.cube.invincible = true
	_log("nivel %d: cañones listos para disparar" % number)
	_time_bomb_scripts(level)
	for cell: Vector2i in level._mortars:
		for other: MortarCannon in level._mortars.values():
			other._time_left = INF
		var near := Level.NO_CELL
		for r in range(1, 8):
			for dz in range(-r, r + 1):
				for dx in range(-r, r + 1):
					var c := cell + Vector2i(dx, dz)
					if near == Level.NO_CELL and level.is_terrain_walkable(c):
						near = c
		if near == Level.NO_CELL:
			continue
		_put(game, near, Vector2i.RIGHT)
		await _wait(0.5)
		var cannon: MortarCannon = level._mortars[cell]
		var searching := [0, 0.0]
		var others := [0, 0.0]
		var state := {"last": Time.get_ticks_usec(), "was": false}
		await _pace("cañón %s" % cell, 6.0, func() -> bool:
			var now := Time.get_ticks_usec()
			var into: Array = searching if state["was"] else others
			into[0] += 1
			into[1] += (now - state["last"]) / 1000.0
			state["last"] = now
			if not cannon._aiming:
				cannon._time_left = 0.0
			state["was"] = cannon.wants_to_fire() and level._in_reach(cell, cannon.reach, level.cube.cell)
			return false)
		_log("      buscando blanco: %d fotogramas de %.1f ms; los demás: %d de %.1f ms" % [
			searching[0], searching[1] / maxi(searching[0], 1), others[0], others[1] / maxi(others[0], 1)])


## Lo que tarda el código (sin dibujar) de las partes que no son de cada fotograma.
func _time_bomb_scripts(level: Level) -> void:
	for cell: Vector2i in level._mortars:
		var start := Time.get_ticks_usec()
		var target := level._mortar_target(cell, level._mortars[cell])
		var shot := level._plan_mortar_shot(cell, target) if target != Level.NO_CELL else {}
		_log("  apuntar desde %s: %.2f ms (%s)" % [cell, (Time.get_ticks_usec() - start) / 1000.0,
			"dispara" if not shot.is_empty() else "sin blanco"])


## Deja una bomba a punto de caer en una casilla libre cercana al cubo.
func _drop_bomb(level: Level, index: int) -> Bomb:
	var cells: Array[Vector2i] = []
	for r in range(1, 6):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var c := level.cube.cell + Vector2i(dx, dz)
				if maxi(absi(dx), absi(dz)) == r and level.is_terrain_walkable(c):
					cells.append(c)
	var cell := cells[index % cells.size()]
	var bomb := Bomb.create(level, Vector3(cell.x * Level.CELL_SIZE, 1.0, cell.y * Level.CELL_SIZE), Vector3.ZERO)
	level.add_child(bomb)
	level._bombs.append(bomb)
	return bomb


## Explosiones cada BOMB_EVERY segundos. Apunta
## aparte el primer fotograma de cada una (lo que cuesta crearla).
func _explosions(level: Level, label: String, at_once: int) -> void:
	var state := {"next": 0.6, "time": 0.0, "last": Time.get_ticks_usec(), "ready": [], "boom": -1}
	var first: PackedFloat32Array = []
	var code: PackedFloat32Array = []
	await _pace(label, 12.0, func() -> bool:
		var now := Time.get_ticks_usec()
		var ms: float = (now - state["last"]) / 1000.0
		state["last"] = now
		state["time"] += ms / 1000.0
		# Los dos fotogramas siguientes a la explosión.
		if state["boom"] >= 0:
			state["boom"] += 1
			first.append(ms)
			if state["boom"] >= 2:
				state["boom"] = -1
		if state["ready"].is_empty():
			for i in at_once:
				state["ready"].append(_drop_bomb(level, i))
		if state["time"] >= state["next"]:
			state["next"] += BOMB_EVERY
			var start := Time.get_ticks_usec()
			for bomb: Bomb in state["ready"]:
				level._explode_bomb(bomb)
			code.append((Time.get_ticks_usec() - start) / 1000.0)
			state["ready"].clear()
			state["boom"] = 0
		return false)
	first.sort()
	code.sort()
	_log("      al explotar: código %.1f ms (peor %.1f); fotograma siguiente %.1f ms (peor %.1f)" % [
		code[code.size() / 2], code[-1], first[first.size() / 2], first[-1]])
	await _wait(1.0)


func _until(done: Callable, limit: float) -> void:
	var end := Time.get_ticks_msec() + int(limit * 1000.0)
	while not done.call():
		if Time.get_ticks_msec() > end:
			_log("  (no ha llegado a tiempo: %d s)" % limit)
			return
		await get_tree().process_frame


func _put(game: Node, cell: Vector2i, heading: Vector2i) -> void:
	var cube: RollingCube = game.cube
	if cube._tween and cube._tween.is_valid():
		cube._tween.kill()
	cube._rolling = false
	cube._clear_pending()
	cube.cell = cell
	cube.heading = heading
	cube.global_position = game.level.cell_to_world(cell)
	cube._body.transform = Transform3D(Basis.IDENTITY, Vector3(0, RollingCube.HALF, 0))
	game.camera.snap()


func _break_tower(origin: OriginBoss) -> void:
	var tower := origin.towers[0]
	tower.hits = 1
	tower._shield_left = 0.0
	tower.take_hit()


func _break_pieces(first: FirstCubeBoss, done: Callable) -> void:
	for i in 60:
		if not is_instance_valid(first) or done.call():
			return
		var piece := first.pieces[0]
		for other in first.pieces:
			if other.size > piece.size:
				piece = other
		piece.state = FirstCubePiece.State.STUCK
		piece.take_hit()
		await _wait(0.3)


## Gira hacia la meta siguiendo las distancias `order` (ver OriginInterior).
func _steer(cube: RollingCube, order: Dictionary) -> void:
	var at := cube.roll_target()
	var best := cube.heading
	for dir in Enemy.DIRS:
		if order.get(at + dir, INF if at + dir != cube.level.goal_cell else 0.0) < order.get(at + best, INF
				if at + best != cube.level.goal_cell else 0.0):
			best = dir
	cube.cancel_turn()
	if best == -cube.heading:
		cube.request_reverse()
	elif best == RollingCube.turned(cube.heading, 1):
		cube.request_turn(1)
	elif best == RollingCube.turned(cube.heading, -1):
		cube.request_turn(-1)


## Tiempos de los fotogramas durante `seconds`, o hasta que `stop` (que se llama
## en cada uno) devuelva true.
func _pace(label: String, seconds: float, stop := Callable()) -> void:
	var times: PackedFloat32Array = []
	var draws := 0.0
	var peak := 0.0
	var tris := 0.0
	var start := Time.get_ticks_usec()
	var last := start
	while last - start < int(seconds * 1000000.0):
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
		var d := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		draws += d
		peak = maxf(peak, d)
		tris += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		if stop.is_valid() and stop.call():
			break
	var n := times.size()
	var late := 0
	var slow := 0
	for ms in times:
		late += int(ms > 20.0)
		slow += int(ms > 34.0)
	times.sort()
	_log("  %-44s %5.1f fps | p95 %5.1f p99 %5.1f peor %6.1f ms | >20 ms %4.1f %% >34 ms %3d | draws %3d (máx %3d) tris %3dk | nodos %d vídeo %.0f MB" % [
		label, n * 1000000.0 / (last - start), times[int(n * 0.95)], times[int(n * 0.99)], times[n - 1],
		100.0 * late / n, slow, draws / n, peak, tris / n / 1000.0, get_tree().get_node_count(),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])


## Materiales 3D de la escena -> { "shading": modo original, "nodes": nodos que lo usan }.
func _materials(root: Node) -> Dictionary:
	var result := {}
	for node in root.find_children("*", "GeometryInstance3D", true, false):
		var mats: Array = [node.material_override]
		var mesh: Mesh = null
		if node is MeshInstance3D:
			mesh = node.mesh
			for i in node.get_surface_override_material_count():
				mats.append(node.get_surface_override_material(i))
		elif node is MultiMeshInstance3D and node.multimesh:
			mesh = node.multimesh.mesh
		if mesh:
			for i in mesh.get_surface_count():
				mats.append(mesh.surface_get_material(i))
		for mat in mats:
			if mat is BaseMaterial3D:
				if not result.has(mat):
					result[mat] = {"shading": mat.shading_mode, "specular": mat.specular_mode, "nodes": []}
				result[mat]["nodes"].append(node)
	return result


func _map_shots(number: int, game: Node) -> void:
	# El cubo rueda solo un rato para explorar algo más que la salida.
	await _wait(8.0)
	game._set_paused(true)
	await _wait(1.0)
	var map: PauseMap = game._map
	_log("nivel %d: mapa %s, %.1f px por casilla" % [number, map._grid, map._zoom])
	await _map_shot(number, 1)
	map._legend_open = true
	map._legend.visible = true
	await _wait(0.5)
	await _map_shot(number, 2)
	map._legend_open = false
	map._legend.visible = false
	map._zoom_smoothly(PauseMap.ZOOM_STEP * PauseMap.ZOOM_STEP)
	await _wait(0.6)
	_log("  tras acercar: zoom %s, offset %s, canvas %s / %s, visible %s" % [map._zoom, map._offset,
		map._canvas.position, map._canvas.scale, map._canvas.is_visible_in_tree()])
	await _map_shot(number, 3)
	map.center_on_cube()
	await _wait(0.6)
	await _map_shot(number, 4)
	game._set_paused(false)
	await _wait(1.5)
	# Con el mapa entero a la vista (mecánica futura).
	game.level.reveal_whole_map()
	game._set_paused(true)
	await _wait(1.0)
	await _map_shot(number, 5)
	game._set_paused(false)
	await _wait(1.0)


func _shop_shots(number: int, game: Node) -> void:
	await _shot("shop_%d_1" % number)
	game._open_shop()
	await _wait(0.8)
	await _shot("shop_%d_2" % number)
	game._shop.close()
	await _wait(1.0)


func _leak_check(number: int, game: Node) -> void:
	# La memoria nativa (fuera de Godot, p. ej. la del driver) se mira desde
	# fuera con `adb shell dumpsys meminfo com.tonyjdev.mazecube` y se cruza
	# con la hora de cada línea. Con los ajustes del jugador tal cual.
	var viewport := get_viewport()
	_log_memory("nivel %d: MSAA %d, FXAA %s, escala %.2f" % [number, viewport.msaa_3d,
		viewport.screen_space_aa == Viewport.SCREEN_SPACE_AA_FXAA, viewport.scaling_3d_scale])
	for i in 3:
		await _wait(LEAK_PHASE)
		_log_memory("%d s" % ((i + 1) * LEAK_PHASE))


func _log_memory(label: String) -> void:
	var rss := ""
	var file := FileAccess.open("/proc/self/status", FileAccess.READ)
	if file:
		while not file.eof_reached():
			var line := file.get_line()
			if line.begins_with("VmRSS") or line.begins_with("VmSwap"):
				rss += " " + line.replace("\t", "").replace(" ", "")
	_log("  %-24s Godot %.1f MB, objetos %d, nodos %d, vídeo %.1f MB,%s" % [label,
		OS.get_static_memory_usage() / 1048576.0, Performance.get_monitor(Performance.OBJECT_COUNT),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, rss])


func _shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://%s.png" % file)


func _map_shot(number: int, index: int) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://map_%d_%d.png" % [number, index])


func _log_slow_frames(number: int, level: Level) -> void:
	_log("nivel %d: fotogramas lentos durante %d s" % [number, FRAMES_TIME])
	var start := Time.get_ticks_usec()
	var last := start
	var bombs := 0
	var lasers := 0
	var frames := 0
	var slow := 0
	while last - start < int(FRAMES_TIME * 1000000.0):
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var t := (now - start) / 1000000.0
		frames += 1
		if level._bombs.size() > bombs:
			_log("  %5.1f s  dispara bomba" % t)
		elif level._bombs.size() < bombs:
			_log("  %5.1f s  explota bomba" % t)
		if level._lasers.size() > lasers:
			_log("  %5.1f s  dispara láser" % t)
		bombs = level._bombs.size()
		lasers = level._lasers.size()
		var ms := (now - last) / 1000.0
		if ms > SLOW_FRAME_MS:
			slow += 1
			_log("  %5.1f s  fotograma lento: %.0f ms" % [t, ms])
		last = now
	_log("  %d fotogramas, %.1f fps de media, %d lentos" % [frames, frames / FRAMES_TIME, slow])


func _sample(label: String) -> void:
	await _wait(0.5)
	var rid := get_viewport().get_viewport_rid()
	var frames := 0
	var worst := 0.0
	var start := Time.get_ticks_usec()
	var last := start
	var end := start + int(SAMPLE_TIME * 1000000.0)
	var draws := 0.0
	var prims := 0.0
	var cpu := 0.0
	var gpu := 0.0
	var script_ms := 0.0
	var objects := 0.0
	while last < end:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
		frames += 1
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		prims += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid) \
			+ RenderingServer.get_frame_setup_time_cpu()
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		script_ms += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		objects += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	var ms := (last - start) / 1000.0 / frames
	_log("  %-22s %5.1f fps %5.1f ms/f peor %5.1f | render CPU %4.1f GPU %5.1f ms | proceso %4.1f ms | objs %4d draws %4d tris %4dk" % [
		label, 1000.0 / ms, ms, worst, cpu / frames, gpu / frames, script_ms / frames,
		objects / frames, draws / frames, prims / frames / 1000.0])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _log(text: String) -> void:
	_lines.append(text)
	print("BENCH ", text)
