class_name StormFlashes
extends Node
## Relámpagos lejanos (campo "decor" del nivel, { "kind": "lightning" }): de vez
## en cuando el cielo se ilumina un momento, con uno o dos destellos suaves, y
## al rato suena un trueno lejano. Solo es decorado: sube un poco la luz del sol
## y la ambiental, y aclara el fondo; no dibuja nada más.

## Segundos entre relámpagos (al azar entre los dos), cuánto sube la luz, lo
## que dura cada destello y cuánto se aclara el fondo.
const EVERY := Vector2(6.0, 14.0)
const BOOST := 0.9
const BLINK := 0.09
const SKY_LIFT := 0.22
const THUNDER_DELAY := Vector2(0.4, 1.4)

var _wait := 0.0
## Destellos que quedan: [empieza en (s), dura (s), fuerza].
var _blinks: Array = []
var _clock := 0.0
var _thunder_left := -1.0
var _sun: DirectionalLight3D
var _env: Environment
var _sun_base := 0.0
var _ambient_base := 0.0
var _sky_base := Color.BLACK
## Lo último que puso: al salir solo deshace lo suyo (si el juego ya ha puesto
## el fondo del nivel siguiente, no lo toca).
var _sky_set := Color.BLACK
var _sun_set := 0.0


func _ready() -> void:
	_wait = randf_range(3.0, EVERY.y)
	var scene := get_tree().current_scene
	if scene:
		_sun = scene.get_node_or_null("Sun") as DirectionalLight3D
		var world := scene.get_node_or_null("WorldEnvironment") as WorldEnvironment
		if world:
			_env = world.environment


func _exit_tree() -> void:
	_restore()


func _process(delta: float) -> void:
	if _thunder_left >= 0.0:
		_thunder_left -= delta
		if _thunder_left < 0.0:
			Sfx.play("worm_rumble", 0.1, -14.0, 0.6)
	if _blinks.is_empty():
		_wait -= delta
		if _wait <= 0.0:
			_start()
		return
	_clock += delta
	var light := 0.0
	for blink: Array in _blinks:
		var t: float = (_clock - blink[0]) / blink[1]
		if t >= 0.0 and t <= 1.0:
			light = maxf(light, blink[2] * (1.0 - t) * (1.0 - t))
	_apply(light)
	var last: Array = _blinks[-1]
	if _clock > last[0] + last[1]:
		_restore()
		_blinks.clear()
		_wait = randf_range(EVERY.x, EVERY.y)


## Un destello, a veces dos seguidos.
func _start() -> void:
	if _sun == null or _env == null:
		_wait = EVERY.y
		return
	_sun_base = _sun.light_energy
	_ambient_base = _env.ambient_light_energy
	_sky_base = _env.background_color
	_clock = 0.0
	_blinks = [[0.0, BLINK * 1.6, 1.0]]
	if randf() < 0.6:
		_blinks.append([BLINK * 1.8, BLINK * 2.4, 0.7])
	_thunder_left = randf_range(THUNDER_DELAY.x, THUNDER_DELAY.y)


func _apply(light: float) -> void:
	_sun.light_energy = _sun_base * (1.0 + BOOST * light)
	_env.ambient_light_energy = _ambient_base * (1.0 + BOOST * light)
	_env.background_color = _sky_base.lerp(Color(0.75, 0.8, 0.95), SKY_LIFT * light)
	_sky_set = _env.background_color
	_sun_set = _sun.light_energy


func _restore() -> void:
	if _blinks.is_empty() or _sun == null or _env == null:
		return
	if _env.background_color == _sky_set:
		_env.background_color = _sky_base
		_env.ambient_light_energy = _ambient_base
	if is_equal_approx(_sun.light_energy, _sun_set):
		_sun.light_energy = _sun_base
