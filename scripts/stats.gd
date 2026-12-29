class_name Stats
extends Node
## Estadísticas de juego, solo si el jugador acepta (ver docs/estadisticas.md):
## en qué niveles se atasca la gente, qué la mata y qué errores hay. Sin nada que
## identifique al jugador ni al móvil. Las recibe el servicio de stats/, que
## rechaza cualquier dato que no esté en su lista (stats/app/events.py).
##
## Hijo de GameState (GameState.stats). Lo que se registra espera en una cola
## (user://stats.cfg) y se envía en segundo plano al empezar y al superar un
## nivel, al volver al menú y al salir de la aplicación. Sin conexión, se queda
## para otra vez.
##
## Solo en la versión de Google Play. En depuración está apagado, salvo que se
## indique otro servidor: godot -- --stats-url=http://127.0.0.1:8000/v1/events

enum Consent { UNASKED = -1, NO, YES }

const URL := "https://stats.tonyj.dev/v1/events"
const PRIVACY_URL := "https://tonyj.dev/legal/roll-to-the-end-of-the-world.html"
const SAVE_PATH := "user://stats.cfg"
const URL_ARG := "--stats-url="
## Lo que espera sin enviar: al pasarse se pierde lo más antiguo.
const MAX_QUEUE := 500
## Eventos por envío (el servicio admite 64 KB).
const MAX_BATCH := 100
const TIMEOUT := 15.0
const MAX_ERRORS := 10
## Segundos jugados que hacen falta para que los FPS digan algo.
const MIN_SESSION_TIME := 10.0
## Un fotograma más largo no es tiempo de juego (la aplicación estaba parada).
const MAX_FRAME := 0.25

var consent := Consent.UNASKED

var _url := ""
var _http: HTTPRequest
var _logger: ErrorLogger
## Eventos por enviar, y el envío en marcha: {"id", "events"}. Se repite con el
## mismo número hasta que llega, para que no cuente dos veces.
var _queue: Array = []
var _outgoing := {}
var _sending := false
## Niveles ya empezados y ya superados alguna vez.
var _started: Array = []
var _passed: Array = []
## Nivel sin superar -> [segundos, muertes, reinicios] de todas las visitas.
var _tries := {}
## Visita en curso a un nivel (vacía, ninguna).
var _run := {}
## Rendimiento desde que se abrió el juego: segundos y fotogramas jugados.
var _played := 0.0
var _frames := 0
var _session_sent := false
var _errors_seen := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.is_debug_build():
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with(URL_ARG):
				_url = arg.trim_prefix(URL_ARG)
	elif OS.has_feature("demo"):
		_url = URL
	set_process(is_available())
	if not is_available():
		return
	_http = HTTPRequest.new()
	_http.timeout = TIMEOUT
	_http.use_threads = true
	_http.request_completed.connect(_on_sent)
	add_child(_http)
	_load()
	_logger = ErrorLogger.new()
	OS.add_logger(_logger)
	# Se cerró el juego a mitad de un nivel.
	if not _run.is_empty():
		_end_run("closed")


func _exit_tree() -> void:
	if _logger:
		OS.remove_logger(_logger)


func _process(delta: float) -> void:
	for error: Array in _logger.take():
		_add_error(error)
	if _run.is_empty() or get_tree().paused or GameState.is_loading:
		return
	var time := minf(delta / maxf(Engine.time_scale, 0.01), MAX_FRAME)
	_run["seconds"] += time
	_played += time
	_frames += 1


func _notification(what: int) -> void:
	# En el móvil el sistema puede cerrar la aplicación sin avisar.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if is_active():
			_save()
			send()


## Esta versión del juego puede enviar estadísticas.
func is_available() -> bool:
	return not _url.is_empty()


func is_active() -> bool:
	return is_available() and consent == Consent.YES


func should_ask() -> bool:
	return is_available() and consent == Consent.UNASKED


## Al rechazarlo se borra todo lo guardado, también lo que no se había enviado.
func set_consent(accepted: bool) -> void:
	if not is_available():
		return
	consent = Consent.YES if accepted else Consent.NO
	if not accepted:
		_http.cancel_request()
		_sending = false
		_queue.clear()
		_outgoing = {}
		_started.clear()
		_passed.clear()
		_tries.clear()
		_run = {}
	_save()


# --- Lo que cuenta la partida -------------------------------------------------

## Se entra en un nivel. Al reiniciarlo, sigue la misma visita.
func start_level(index: int) -> void:
	if not is_active():
		return
	var level := index + 1
	if _run.get("level", 0) == level:
		return
	leave_level()
	var completed := GameState.is_completed(index)
	_run = {"level": level, "completed": completed, "seconds": 0.0, "deaths": 0, "restarts": 0}
	var first := not completed and level not in _started
	if first:
		_started.append(level)
	_add("level_start", {"level": level, "first": first})
	_save()
	send()


func restart_level(index: int) -> void:
	if _run.is_empty():
		start_level(index)
	else:
		_run["restarts"] += 1


func add_death(cause: String, cell: Vector2i, inside: bool) -> void:
	if _run.is_empty():
		return
	_run["deaths"] += 1
	_add("death", {"level": _run["level"], "part": "inside" if inside else "outside", "cause": cause,
		"x": cell.x, "y": cell.y})


## Hay que llamarlo antes de apuntar el nivel como completado. La primera vez
## cuenta lo que ha costado entre todas las visitas.
func complete_level(turns: int, stars: int) -> void:
	if _run.is_empty():
		return
	var level: int = _run["level"]
	var total := _total_tries()
	var first: bool = not _run["completed"] and level not in _passed
	if first:
		_passed.append(level)
	_tries.erase(level)
	_add("level_complete", {"level": level, "first": first, "seconds": total[0], "turns": turns,
		"deaths": total[1], "restarts": total[2], "stars": stars})
	_run = {}
	_add_session()
	_save()
	send()


## Se sale del nivel sin terminarlo (si ya se había terminado, no hace nada).
func leave_level() -> void:
	if not _run.is_empty():
		_end_run("menu")


func _end_run(how: String) -> void:
	_add("level_quit", {"level": _run["level"], "completed": _run["completed"], "seconds": int(_run["seconds"]),
		"deaths": _run["deaths"], "restarts": _run["restarts"], "how": how})
	if not _run["completed"]:
		_tries[_run["level"]] = _total_tries()
	_run = {}
	_add_session()
	_save()


## [segundos, muertes, reinicios] del nivel en curso, con las visitas anteriores.
func _total_tries() -> Array:
	var before: Array = _tries.get(_run["level"], [0, 0, 0])
	return [before[0] + int(_run["seconds"]), before[1] + _run["deaths"], before[2] + _run["restarts"]]


## Una vez por cada vez que se abre el juego, al dejar el primer nivel.
func _add_session() -> void:
	if _session_sent or _played < MIN_SESSION_TIME:
		return
	_session_sent = true
	_add("session", {"model": _model(), "android": _system(), "locale": GameState.locale,
		"quality": GameState.graphics_quality, "fps": snappedf(_frames / _played, 0.1)})


func _add_error(error: Array) -> void:
	if not is_active() or _errors_seen.size() >= MAX_ERRORS or _errors_seen.has(error):
		return
	_errors_seen[error] = true
	_add("error", {"message": _clean(error[0], 300), "file": _clean(error[1], 120), "line": maxi(error[2], 0),
		"model": _model(), "android": _system()})
	_save()


func _add(type: String, data: Dictionary) -> void:
	if not is_active():
		return
	data["type"] = type
	_queue.append(data)
	if _queue.size() > MAX_QUEUE:
		_queue = _queue.slice(-MAX_QUEUE)


static func _model() -> String:
	return _clean(OS.get_model_name(), 80)


## Versión de Android (nivel de API). Lo que viene detrás del punto es la
## compilación exacta del sistema: no hace falta y distinguiría al móvil.
static func _system() -> String:
	return _clean(OS.get_version().get_slice(".", 0), 20)


## Una línea sin caracteres raros: el servicio no admite otra cosa.
static func _clean(text: String, limit: int) -> String:
	var line := ""
	for i in mini(text.length(), limit):
		var code := text.unicode_at(i)
		line += text[i] if code >= 32 and code < 127 or code > 160 and code < 0x250 and code != 173 else " "
	line = line.strip_edges()
	return "?" if line.is_empty() else line


# --- Envío --------------------------------------------------------------------

func send() -> void:
	if not is_active() or _sending:
		return
	if _outgoing.is_empty():
		if _queue.is_empty():
			return
		_outgoing = {"id": Crypto.new().generate_random_bytes(16).hex_encode(), "events": _queue.slice(0, MAX_BATCH)}
		_queue = _queue.slice(MAX_BATCH)
		_save()
	var body := {
		"batch": _outgoing["id"],
		"version": str(ProjectSettings.get_setting("application/config/version", "")),
		"code": int(ProjectSettings.get_setting("application/config/build", 0)),
		"edition": "demo" if Levels.demo else "full",
		"channel": "play" if OS.has_feature("demo") and not OS.has_feature("prueba") else "prueba",
		"events": _outgoing["events"],
	}
	_sending = _http.request(_url, ["Content-Type: application/json"], HTTPClient.METHOD_POST,
		JSON.stringify(body)) == OK


func _on_sent(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_sending = false
	# Recibido, o rechazado para siempre. Lo demás (sin conexión, demasiados
	# envíos, servidor caído) se repite la próxima vez.
	if result != HTTPRequest.RESULT_SUCCESS or code not in [200, 400, 413]:
		return
	_outgoing = {}
	_save()
	send()


# --- Guardado -----------------------------------------------------------------

func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("stats", "consent", consent)
	if consent == Consent.YES:
		cfg.set_value("stats", "queue", _queue)
		cfg.set_value("stats", "outgoing", _outgoing)
		cfg.set_value("stats", "started", _started)
		cfg.set_value("stats", "passed", _passed)
		cfg.set_value("stats", "tries", _tries)
		cfg.set_value("stats", "run", _run)
	cfg.save(SAVE_PATH)


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	consent = cfg.get_value("stats", "consent", Consent.UNASKED)
	_queue = cfg.get_value("stats", "queue", [])
	_outgoing = cfg.get_value("stats", "outgoing", {})
	_started = cfg.get_value("stats", "started", [])
	_passed = cfg.get_value("stats", "passed", [])
	_tries = cfg.get_value("stats", "tries", {})
	_run = cfg.get_value("stats", "run", {})


## Recoge los errores del juego. En la versión de publicación, Godot solo avisa
## de los del motor y de push_error: los fallos de script (usar un objeto nulo,
## salirse de una lista...) los pasa por alto. Puede llamar desde cualquier hilo, así que solo
## los apunta; Stats los recoge en su _process.
class ErrorLogger extends Logger:
	var _mutex := Mutex.new()
	var _errors: Array = []

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		# En los del motor, la línea del juego que lo ha provocado.
		for trace in backtraces:
			if error_type != ERROR_TYPE_SCRIPT and trace.get_frame_count() > 0:
				file = trace.get_frame_file(0)
				line = trace.get_frame_line(0)
				break
		_mutex.lock()
		if _errors.size() < MAX_ERRORS:
			_errors.append([rationale if not rationale.is_empty() else code, file, line])
		_mutex.unlock()

	func take() -> Array:
		_mutex.lock()
		var errors := _errors
		_errors = []
		_mutex.unlock()
		return errors
