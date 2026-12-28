class_name Music
extends RefCounted
## Música: Music.play("nombre") pone en bucle res://audio/music/nombre.ogg por
## el bus "Music" (su volumen se ajusta en Opciones), con un fundido cruzado
## desde el tema anterior. Si ya suena ese tema, sigue sin cortarse (p. ej. al
## pasar a otro nivel del mismo tramo).
##
## Temas (los compone tools/make_music.py, de unos 2 minutos cada uno): menu
## y, para los niveles, dos o tres por zona (cuatro en la I), cada uno en un
## tramo de niveles (TRACKS). Cada jefe tiene el suyo (BOSS_TRACKS), que suena
## hasta que cae; después vuelve el del tramo.
## Cada uno tiene una intro que suena solo al empezar: el bucle vuelve al
## punto que indica audio/music/loops.json.
##
## Music.set_muffled(true) amortigua la música (más baja y sin agudos, con el
## filtro paso bajo y el amplificador del bus "Music"); se usa en la pausa y al
## completar un nivel.
##
## Los reproductores cuelgan del autoload GameState (ver attach()), así que la
## música no se corta al cambiar de escena y sigue sonando con el juego en pausa.

const DIR := "res://audio/music/"
const LOOPS_PATH := "res://audio/music/loops.json"
const BUS := &"Music"
## Volumen de la música respecto a los efectos (dB).
const VOLUME_DB := -8.0
const SILENT_DB := -60.0
const FADE_TIME := 1.5
## Tema de cada tramo de niveles: [primer nivel (índice), tema]. Los tramos
## siguen las zonas del mapa (ui/level_select/map.json) y, dentro de cada
## una, los cambios de paisaje o de mecánicas:
## I: 1-13 aprendizaje, 14-24 enemigos y mapas grandes, 25 el jefe; II: 26-31
## grandes travesías, 32-34 vacío y puentes colgantes, 35-42 islas flotantes,
## 43-50 el valle y el bosque; III: 51-60 montaña, 61-68 portales, pinchos,
## láseres y bombas, 69-71 desierto, 72-75 cuevas de cristal; IV (mazmorras):
## 76-90 primeras salas, 91-100 lo más hondo y El Carcelero; V: 101-112 los
## riscos, 113-125 la tormenta que se acerca y El Cóndor; VI (hielo):
## 126-137 nieve, lagos y glaciares, 138-150 la fortaleza y la ventisca; VII: 151-158 tierra corrompida,
## 159-166 volcán y obsidiana, 167-175 la plaga y el abismo; VIII: 176-179 la
## fortaleza, 180-183 la fundición y el arsenal, 184-200 el final. Los nombres de
## los temas son los de las cinco zonas de antes.
const TRACKS := [
	[0, "zone1a"], [13, "zone1b"], [24, "zone1d"],
	[25, "zone1c"], [31, "zone1d"], [34, "zone2a"], [42, "zone2c"],
	[51, "zone2b"], [60, "zone3a"], [68, "zone3b"], [71, "zone3c"],
	[75, "dungeon1"], [90, "dungeon2"], [100, "peaks1"], [112, "peaks2"],
	[125, "ice1"], [137, "ice2"],
	[150, "zone4a"], [158, "zone4b"], [166, "zone4c"],
	[175, "zone5a"], [179, "zone5c"], [183, "zone5b"],
]
## Tema de cada jefe, según el "type" de su campo "boss" (ver Levels).
const BOSS_TRACKS := {
	"charger": "boss_charger", "devourer": "boss_devourer", "worm": "boss_worm", "jailer": "boss_jailer",
	"condor": "boss_condor", "yeti": "boss_yeti", "hydra": "boss_hydra", "origin": "boss_origin",
	"first_cube": "boss_first_cube",
}
## Amortiguado: frecuencia de corte (Hz), volumen (dB) y duración de la transición.
const MUFFLED_CUTOFF := 700.0
const OPEN_CUTOFF := 20000.0
const MUFFLED_DB := -6.0
const MUFFLE_TIME := 0.4
## Efectos del bus "Music" (ver default_bus_layout.tres).
const LOWPASS_EFFECT := 0
const AMPLIFY_EFFECT := 1

static var _holder: Node
static var _players: Array[AudioStreamPlayer] = []
static var _active := 0
static var _current := ""
static var _loops := {}
static var _fade_tweens: Array[Tween] = [null, null]
static var _muffle_tween: Tween
static var _muffled := false


## Tema del tramo al que pertenece el nivel `index`.
static func track_for_level(index: int) -> String:
	var track: String = TRACKS[0][1]
	for entry: Array in TRACKS:
		if index >= entry[0]:
			track = entry[1]
	return track


## Tema del jefe con esos ajustes (campo "boss"), o "" si no tiene.
static func track_for_boss(settings: Dictionary) -> String:
	return "" if settings.is_empty() else BOSS_TRACKS.get(settings.get("type", "charger"), "")


static func play(track: String, fade := FADE_TIME) -> void:
	if track == _current or not _ensure_players():
		return
	var stream := _stream(track)
	if stream == null:
		return
	_current = track
	# El tema anterior se apaga y el nuevo entra en el otro reproductor.
	_fade(_active, SILENT_DB, fade, true)
	_active = 1 - _active
	var player := _players[_active]
	player.stream = stream
	player.volume_db = SILENT_DB if fade > 0.0 else VOLUME_DB
	player.play()
	_fade(_active, VOLUME_DB, fade, false)


static func stop(fade := FADE_TIME) -> void:
	if not _ensure_players():
		return
	_current = ""
	_fade(_active, SILENT_DB, fade, true)


## Amortigua la música (pausa, nivel completado) o la devuelve a la normalidad.
static func set_muffled(muffled: bool, time := MUFFLE_TIME) -> void:
	if muffled == _muffled or not _ensure_players():
		return
	_muffled = muffled
	var bus := AudioServer.get_bus_index(BUS)
	if bus < 0:
		return
	var lowpass := AudioServer.get_bus_effect(bus, LOWPASS_EFFECT) as AudioEffectLowPassFilter
	var amplify := AudioServer.get_bus_effect(bus, AMPLIFY_EFFECT) as AudioEffectAmplify
	if lowpass == null or amplify == null:
		return
	if _muffle_tween and _muffle_tween.is_valid():
		_muffle_tween.kill()
	if muffled:
		AudioServer.set_bus_effect_enabled(bus, LOWPASS_EFFECT, true)
	_muffle_tween = _holder.create_tween().set_parallel()
	_muffle_tween.tween_property(lowpass, "cutoff_hz", MUFFLED_CUTOFF if muffled else OPEN_CUTOFF, time) \
		.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT if muffled else Tween.EASE_IN)
	_muffle_tween.tween_property(amplify, "volume_db", MUFFLED_DB if muffled else 0.0, time)
	if not muffled:
		# Sin amortiguar, el filtro se quita para no gastar en él.
		_muffle_tween.chain().tween_callback(func() -> void:
			if not _muffled:
				AudioServer.set_bus_effect_enabled(bus, LOWPASS_EFFECT, false))


static func _fade(index: int, to_db: float, time: float, stop_after: bool) -> void:
	var player := _players[index]
	if _fade_tweens[index] and _fade_tweens[index].is_valid():
		_fade_tweens[index].kill()
	if not player.playing:
		return
	if time <= 0.0:
		player.volume_db = to_db
		if stop_after:
			player.stop()
		return
	var tween := _holder.create_tween()
	tween.tween_property(player, "volume_db", to_db, time) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT if to_db > player.volume_db else Tween.EASE_IN)
	if stop_after:
		tween.tween_callback(player.stop)
	_fade_tweens[index] = tween


static func _stream(track: String) -> AudioStream:
	var path := DIR + track + ".ogg"
	if not ResourceLoader.exists(path):
		return null
	var stream := load(path) as AudioStreamOggVorbis
	if stream == null:
		return null
	if _loops.is_empty() and FileAccess.file_exists(LOOPS_PATH):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(LOOPS_PATH))
		if data is Dictionary:
			_loops = data
	stream.loop = true
	stream.loop_offset = float(_loops.get(track, 0.0))
	return stream


## Crea los reproductores colgando de `parent` (el autoload GameState, así
## están en el árbol desde el principio y no se pierden al cambiar de escena).
static func attach(parent: Node) -> void:
	_players.clear()
	_holder = Node.new()
	_holder.name = "Music"
	_holder.process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.bus = BUS
		_holder.add_child(player)
		_players.append(player)
	parent.add_child(_holder)
	# Sin amortiguar, el filtro paso bajo no hace falta.
	var bus := AudioServer.get_bus_index(BUS)
	if bus >= 0 and AudioServer.get_bus_effect_count(bus) > LOWPASS_EFFECT:
		AudioServer.set_bus_effect_enabled(bus, LOWPASS_EFFECT, false)


static func _ensure_players() -> bool:
	return _holder != null and is_instance_valid(_holder) and _holder.is_inside_tree()
