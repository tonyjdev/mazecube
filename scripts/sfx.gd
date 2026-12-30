class_name Sfx
extends RefCounted
## Efectos de sonido: Sfx.play("nombre") reproduce res://audio/sfx/nombre.wav
## por el bus "SFX" (su volumen se ajusta en Opciones).
##
## Usa un pequeño banco de reproductores (POOL_SIZE) colgados de la raíz del
## árbol, así que los sonidos se solapan, no se cortan al cambiar de escena y
## suenan también con el juego en pausa. Los sonidos se generan con
## tools/make_sfx.py, salvo los hechos con grabaciones
## (docs/sonidos.md).
##
## Sonidos: roll (vuelco), bounce (rebote), reject (giro descartado), key,
## door, torch_pick, torch_light y torch_out (antorcha cogida, encendida en un
## muro y gastada), crack (golpe a un muro destructible), break (muro roto), button,
## bars, powerup, reverse (media vuelta), explode (muerte del cubo), goal,
## alert (un perseguidor ha visto al cubo), burrow (un enemigo sale de su
## guarida en un combate), fall (caída al vacío), dash,
## stomp (pisotón), splat (perseguidor reventado), shatter (enemigo
## sintético roto), teleport (el cubo entra en un portal), teleport_in (sale
## por el otro), spikes (salen los pinchos), laser_beep (aviso del cañón
## láser), laser (disparo), laser_hit (el láser choca), mortar (disparo del
## cañón de bombas), bomb_bounce (bote de una bomba), bomb_fuse (se enciende
## la mecha), bomb_explode (explosión), collect (cubito dorado), star y
## star_miss (estrella conseguida o no en la pantalla final), immunity
## (se activa la inmunidad), immunity_hum (zumbido en bucle mientras dura;
## lo reproduce Game), coin (moneda cogida), chest (cofre abierto),
## checkpoint (casilla de inicio activada), charger_roar, charger_snort,
## charger_growl, charger_rush y charger_hurt (El Embestidor despierta, avisa
## de que embiste o da una cornada, embiste o recibe un golpe), yeti_roar y yeti_hurt (el Yeti
## ruge o cae derribado), worm_roar, worm_rumble, worm_leap, worm_land y
## worm_hurt (el Gusano de arena despierta, avisa, salta, cae o recibe un
## golpe), devourer_wake, devourer_warn, devourer_bite, devourer_crouch,
## devourer_jump, devourer_slam, devourer_eat y devourer_hurt (El Devorador
## despierta, avisa del mordisco, muerde, se agacha, salta, pisa, come o pierde
## una placa), tree_shake y fruit_drop (árbol sacudido y fruta que cae),
## condor_wake, condor_warn, condor_swoop, condor_land, condor_flap,
## condor_dive, condor_peck, condor_caw y condor_hurt (El Cóndor de tormenta
## despierta, toma impulso, pasa rasante, se posa, vuela al risco, se lanza a
## picar, pica, se va al ver al cubo o pierde una pluma), thunder (cae un rayo)
## y thunder_far (trueno lejano de los relámpagos),
## geyser_warn, geyser_burst y geyser_launch (un géiser borbotea, sopla o
## lanza al cubo), rock_crumble (se desmorona una roca de la zona V),
## rockfall_warn y rockfall_hit (aviso y golpe de un desprendimiento),
## birds (pajaritos de un jefe aturdido),
## origin_wake, origin_warn, origin_beam, origin_spawn, origin_fall,
## origin_crash, origin_rumble, origin_lock y origin_door (El Origen despierta,
## carga el rayo, lo lanza, suelta un enemigo, cae, se estrella, tiembla al
## acoplarse, encaja y abre la puerta; varios suenan también en su interior),
## origin_alert (un centinela ha visto al cubo), tower_hit y tower_break (torre
## de energía golpeada o rota), cube_wake, cube_warn, cube_aim, cube_dash,
## cube_land, cube_hurt y cube_split (El Primer Cubo despierta, avisa de un
## salto o de una carrera, la empieza, cae, recibe un golpe o se parte),
## escape_alarm (empieza la huida), jailer_wake, jailer_step, jailer_whirl,
## jailer_slam_warn, jailer_throw, jailer_hit, jailer_slam, jailer_dazed,
## jailer_hurt, jailer_snuff, jailer_break,
## jailer_draw y jailer_sword (El Carcelero despierta, da un paso,
## voltea la bola, prepara el mazazo, la suelta, rompe el suelo, hunde 3×3, queda
## deslumbrado, recibe un golpe, va a apagar un hachero, cae derrotado,
## alza la espada y da el tajo),
## arc_warn y arc (se carga una descarga y salta, ver ArcBolt),
## snow_throw y snow_land (bola de nieve lanzada y al caer), ice_slide e
## ice_break (bloque de hielo que se desliza o se rompe), page (pasar
## página en la enciclopedia) y click (botones de la interfaz).

const POOL_SIZE := 14
## Ajuste de volumen (dB) de cada sonido respecto a los demás.
const VOLUMES := {
	"roll": -14.0,
	"bounce": -6.0,
	"reject": -8.0,
	"click": -6.0,
	"bars": -4.0,
	# Suenan a la vez que el golpe común a todos los jefes.
	"jailer_hurt": -3.5,
	"jailer_break": -5.0,
}

static var _streams := {}
static var _players: Array[AudioStreamPlayer] = []
static var _next := 0


## Reproduce un sonido. `pitch_jitter` varía el tono al azar (±) para que los
## sonidos repetidos no suenen idénticos; `pitch` lo cambia a propósito.
static func play(sound: String, pitch_jitter := 0.0, volume_db := 0.0, pitch := 1.0) -> void:
	var stream := _stream(sound)
	if stream == null or not _ensure_players():
		return
	var player := _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = stream
	player.pitch_scale = pitch * (1.0 + randf_range(-pitch_jitter, pitch_jitter))
	player.volume_db = VOLUMES.get(sound, 0.0) + volume_db
	if player.is_inside_tree():
		player.play()
	else:
		# El banco se acaba de crear y se añade al árbol en diferido.
		player.play.call_deferred()


## Corta un sonido que esté sonando.
static func stop(sound: String) -> void:
	var stream: AudioStream = _streams.get(sound)
	if stream == null:
		return
	for player in _players:
		if is_instance_valid(player) and player.stream == stream:
			player.stop()


static func _stream(sound: String) -> AudioStream:
	if not _streams.has(sound):
		var path := "res://audio/sfx/%s.wav" % sound
		_streams[sound] = load(path) if ResourceLoader.exists(path) else null
	return _streams[sound]


static func _ensure_players() -> bool:
	if not _players.is_empty() and is_instance_valid(_players[0]):
		return true
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return false
	_players.clear()
	var holder := Node.new()
	holder.name = "Sfx"
	holder.process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.bus = &"SFX"
		holder.add_child(player)
		_players.append(player)
	tree.root.add_child.call_deferred(holder)
	return true
