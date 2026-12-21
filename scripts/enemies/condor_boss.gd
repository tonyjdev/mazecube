class_name CondorBoss
extends Boss
## El Cóndor de tormenta, jefe de la zona V (ver docs/jefe_condor.md): un ave
## enorme de cubos que vuela sobre unas islas flotantes.
##
## - Dormido en lo alto hasta que el cubo pasa WAKE_TIME segundos en su zona.
## - Vuela en círculos sobre el cubo y pasa en vuelo rasante por una franja de
##   `width` casillas de ancho (filas, columnas o, desde `diag`, diagonales) que
##   cruza por donde estará el cubo si no gira. La franja se pone roja `warn`
##   segundos; luego la cruza de lado a lado a SWOOP_SPEED casillas por segundo
##   y mata en ella. Solo si se puede esquivar girando una vez
##   (Enemy._can_dodge_all) y nunca por las casillas junto a las entradas.
## - Picotazo: entre pasadas, si vuela cerca del cubo, baja en picado a la
##   casilla donde estará si no gira (aviso de PECK_WARN segundos como mínimo) y
##   le da un picotazo. Con las mismas reglas de esquivar.
## - Tras `passes` pasadas se cansa y vuela al risco (`perches`, casillas de
##   muro del borde de las islas) más lejano del cubo. Posado, alterna entre
##   vigilar (mira hacia dentro LOOK_IN segundos) y distraerse (mira hacia
##   fuera `out` segundos); se posa mirando a un lado o al otro, al azar.
##   Vigilando, si el cubo llega a SCARE_STEPS pasos del risco, sale volando
##   (una pasada y vuelve a posarse). Mirando hacia fuera no ve al cubo: chocar
##   de frente con el risco (o un pisotón a su lado) le arranca una pluma de la
##   cola, una de sus LIVES vidas. Cae aturdido con pajaritos DOWN_TIME segundos
##   y vuelve a volar. Si en lo que tarda el cubo en llegar más `slack` y
##   REST_EXTRA segundos nadie le da, se va.
## - Desde `bolts` > 0, las nubes descargan rayos en casillas sueltas, marcadas
##   BOLT_WARN segundos: matan al caer y la casilla se hunde un rato (FloorHole).
##   Nunca en los puentes, junto a otro hoyo ni delante de un risco.
## - Con `double`, la segunda pasada de cada par sale en cuanto acaba la primera.
## - Desde el primer golpe salen crías (perseguidores, ver BossWaves).
## - Al morir el cubo vuelve a lo alto y conserva las plumas que le queden.

const LIVES := 7
const WAKE_TIME := 2.0
## Alturas: volando en círculos, en la pasada y posado sobre el risco.
const FLY_HEIGHT := 3.2
const SWOOP_HEIGHT := 0.55
const PERCH_HEIGHT := Level.WALL_HEIGHT
## Vuelo en círculos alrededor del cubo (el centro lo sigue despacio): radio,
## vueltas por segundo (en radianes) y lo deprisa que sigue al cubo.
const CIRCLE_RADIUS := 2.6
const CIRCLE_SPEED := 1.3
const CIRCLE_FOLLOW := 1.2
## Picotazo: aviso mínimo, distancia (en el suelo) al cubo a la que lo intenta,
## cada cuánto como mucho, altura a la que baja y lo que tarda en volver arriba.
const PECK_WARN := 0.75
const PECK_RANGE := 3.0
const PECK_EVERY := Vector2(1.8, 2.8)
const PECK_HEIGHT := 0.45
const PECK_HIT := 0.15
const PECK_UP := 0.5
## Casillas por segundo en la pasada (el cubo va a 2,5) y casillas que vuela
## antes y después de la zona.
const SWOOP_SPEED := 11.0
const SWOOP_LEAD := 3.0
## Pasos del cubo que se miran para buscar la línea de la pasada.
const AIM_AHEAD := 6
const TRY_EVERY := 0.1
## Distancia (en casillas) a la que mata al cubo en la pasada.
const SWOOP_REACH := 0.7
const PERCH_FLY := 1.3
const TAKEOFF_TIME := 0.8
const DOWN_TIME := 1.6
## Elige el risco más lejano del cubo a esta distancia andando o menos (en
## pasos); si no hay ninguno, el más cercano.
const RACE_STEPS := 16
## Posado: segundos vigilando (al azar entre los dos), lo que tarda en darse la
## vuelta (hasta entonces no se le puede dar), pasos del cubo al risco a los que
## lo ve vigilando y tiempo de más que se queda.
const LOOK_IN := Vector2(1.0, 1.6)
const TURN_TIME := 0.35
const SCARE_STEPS := 3
const REST_EXTRA := 2.5
## Rayos: aviso, tiempo hasta que se hunde la casilla, distancia mínima al
## cubo y cada cuánto intenta uno.
const BOLT_WARN := 1.3
const BOLT_CRACK := 1.0
const BOLT_CUBE_GAP := 2
const BOLT_EVERY := 1.4
const BOLT_HIT := 0.15
## Rayo a la vista: lo que dura, cada cuánto cambia un poco, altura desde la que
## cae, tramos del rayo principal y ramas.
const FLASH_TIME := 0.45
const FLASH_JITTER := 0.06
const FLASH_HEIGHT := 9.0
const FLASH_STEPS := 12
const FLASH_BRANCHES := 4
const FLASH_COLOR := Color(0.88, 0.94, 1.0)
const HALO_COLOR := Color(0.55, 0.70, 1.0)
## Fases, cada una desde `damage` golpes recibidos:
## - passes: pasadas antes de posarse.
## - width: casillas de ancho de la pasada.
## - warn: segundos de aviso de la pasada.
## - gap: segundos en círculo entre pasadas.
## - diag: puede pasar en diagonal.
## - bolts: rayos a la vez, como mucho (y hoyos abiertos por ellos, como mucho
##   uno más).
## - slack: segundos de margen posado en el risco, además de lo que tarda el
##   cubo en llegar (se le puede golpear).
## - out: segundos que pasa posado mirando hacia fuera (se le puede golpear).
## - double: la segunda pasada de cada par sale sin descanso.
const PHASES: Array[Dictionary] = [
	{"damage": 0, "passes": 2, "width": 2, "warn": 1.3, "gap": 1.6, "diag": false, "bolts": 0, "slack": 2.6, "out": 4.2,
		"double": false},
	{"damage": 1, "passes": 2, "width": 2, "warn": 1.2, "gap": 1.5, "diag": true, "bolts": 0, "slack": 2.3, "out": 3.9,
		"double": false},
	{"damage": 3, "passes": 3, "width": 3, "warn": 1.15, "gap": 1.4, "diag": true, "bolts": 2, "slack": 2.0, "out": 3.6,
		"double": false},
	{"damage": 5, "passes": 3, "width": 3, "warn": 1.1, "gap": 1.3, "diag": true, "bolts": 3, "slack": 1.7, "out": 3.3,
		"double": true},
]
const WAVE_SIZES: Array[int] = [0, 1, 1, 2, 2, 2, 2]

const BODY_COLOR := Color(0.22, 0.22, 0.25)
const WING_COLOR := Color(0.16, 0.16, 0.19)
const TIP_COLOR := Color(0.85, 0.86, 0.88)
const COLLAR_COLOR := Color(0.95, 0.95, 0.93)
const HEAD_COLOR := Color(0.78, 0.28, 0.22)
const HOOK_COLOR := Color(0.90, 0.78, 0.45)
const EYE_COLOR := Color(1.0, 0.85, 0.2)
const FEATHER_COLOR := Color(0.30, 0.30, 0.34)
const NEST_COLOR := Color(0.42, 0.30, 0.16)
const LANE_COLOR := Color(0.85, 0.20, 0.05)
const BOLT_COLOR := Color(0.55, 0.75, 1.0)
const LANE_HEIGHT := 0.025
const MARKS := 72
const SIZE := 1.6
const DEBRIS_DROPS := 40

enum State { SLEEP, CIRCLE, WARN, SWOOP, TO_PERCH, REST, DOWN, TAKEOFF, PECK, PECK_HIT, PECK_UP }

var state := State.SLEEP
## Riscos en los que se posa (los da Level con el campo "perches" del jefe).
var perches: Array = []

var _state_left := WAKE_TIME
## Posición en el tablero (x, altura, z) y rumbo en el plano.
var _pos := Vector3.ZERO
var _facing := Vector2(0, 1)
var _circle_angle := 0.0
var _circle_center := Vector2.ZERO
## Picotazo: casilla, desde dónde baja, segundos que le quedan al de después y
## lo que dura el aviso; segundos que le quedan de vuelta en círculos.
var _peck := Vector2i.ZERO
var _peck_from := Vector3.ZERO
var _peck_wait := 0.0
var _peck_time := 0.0
var _gap_left := 0.0
## Pasadas que le quedan antes de posarse y si la siguiente sale sin descanso.
var _passes_left := 0
## Si se ha ido del risco al ver llegar al cubo, pasadas antes de volver a posarse.
var _passes_after_flee := 0
var _rush_next := false
var _try_left := 0.0
## Pasada: casillas en las que mata, con la distancia (en casillas, a lo largo
## de la pasada) desde el punto de salida, que está SWOOP_LEAD antes de la
## primera.
var _lane: Array[Vector2i] = []
var _lane_dist: Array[float] = []
var _swoop_from := Vector2.ZERO
var _swoop_dir := Vector2.ZERO
var _swoop_length := 0.0
## Al empezar el aviso, de dónde sale hacia el punto de salida.
var _warn_from := Vector3.ZERO
## Risco en el que está (o al que va) y desde dónde vuela.
var _perch := Vector2i.ZERO
var _fly_from := Vector3.ZERO
var _rest_time := 0.0
## Posado: hacia dónde queda el interior (desde el risco), si mira hacia fuera,
## lo que le queda así y lo que le falta para acabar de girarse.
var _perch_in := Vector2.ZERO
var _looking_out := false
var _look_left := 0.0
var _turn_left := 0.0
## Rayos anunciados: { "cell", "left" } (segundos hasta que cae) y cada cuánto
## lo intenta.
var _bolts: Array[Dictionary] = []
var _bolt_try := 0.0
var _time := 0.0
var _body: Node3D
var _arms: Array[Node3D] = []
var _feathers: Array[Node3D] = []
var _head: Node3D
var _shadow: MeshInstance3D
var _shadow_mat: StandardMaterial3D
var _marks: Array[MeshInstance3D] = []
var _mark_mat: StandardMaterial3D
var _bolt_marks: Array[MeshInstance3D] = []
var _bolt_mat: StandardMaterial3D
## Rayo que cae: malla del rayo (se rehace cada FLASH_JITTER segundos con el
## mismo trazado, un poco movido), halo en el aire y resplandor en el suelo.
var _flash: Node3D
var _flash_bolt: MeshInstance3D
var _flash_halo: MeshInstance3D
var _flash_glow: MeshInstance3D
var _flash_halo_mat: StandardMaterial3D
var _flash_glow_mat: StandardMaterial3D
var _flash_left := 0.0
var _flash_jitter := 0.0
## Trazado del rayo: tramos [puntos (PackedVector3Array), grosor].
var _flash_paths: Array = []
var _feather_mat: StandardMaterial3D
var _body_mat: StandardMaterial3D
## Nidos sobre los riscos: cuelgan del nivel para que sigan al vencerlo.
var _scenery: Node3D


func _init() -> void:
	super()
	float_height = 0.0


func setup(target_level: Level, start: Vector2i) -> void:
	super(target_level, start)
	_pos = Vector3(_center().x, FLY_HEIGHT, _center().y)
	_circle_center = _center()
	_set_cell()
	level.add_child(_scenery)


func max_lives() -> int:
	return LIVES


func phases() -> Array[Dictionary]:
	return PHASES


func wave_sizes() -> Array[int]:
	return WAVE_SIZES


func is_fighting() -> bool:
	return state != State.SLEEP and _sees_cube()


func occupies(_target: Vector2i) -> bool:
	return false


func board_position() -> Vector2:
	return Vector2(_pos.x, _pos.z)


func reward_position() -> Vector2:
	return Vector2(_perch) if state == State.REST or state == State.DOWN else _center()


func touches_cube(cube_pos: Vector2) -> bool:
	for bolt in _bolts:
		if bolt["left"] <= 0.0 and Vector2i(cube_pos.round()) == bolt["cell"]:
			return true
	if state == State.PECK_HIT:
		return Vector2i(cube_pos.round()) == _peck
	if state != State.SWOOP:
		return false
	# La franja entera: cuenta lo lejos que está a lo largo de la pasada.
	return _lane.has(Vector2i(cube_pos.round())) \
		and absf((cube_pos - Vector2(_pos.x, _pos.z)).dot(_swoop_dir)) < SWOOP_REACH


func is_stunned() -> bool:
	return state == State.REST and _looking_out and _turn_left <= 0.0


func repels_dash() -> bool:
	return true


func take_hit() -> void:
	if not is_stunned():
		return
	_drop_feather()
	if _lose_life():
		Sfx.play("worm_hurt", 0.05, 0.0, 0.8)
		Sfx.play("birds", 0.0, -6.0)
		_enter(State.DOWN, DOWN_TIME)


## Pisotón del cubo (ver Level.stomp): si el risco en el que descansa le pilla
## dentro, cuenta como golpe.
func stomped_near(center: Vector2i, radius: int) -> void:
	if is_stunned() and maxi(absi(_perch.x - center.x), absi(_perch.y - center.y)) <= radius:
		take_hit()


func _on_defeated() -> void:
	_bolts.clear()


## Los ataques anunciados: cada casilla con el momento en que cae.
func pending_strikes() -> Array[Vector3]:
	var strikes: Array[Vector3] = []
	if state == State.WARN:
		strikes = _lane_strikes(_state_left)
	elif state == State.SWOOP:
		strikes = _lane_strikes(-_swoop_time_done())
	elif state == State.PECK:
		strikes = [Vector3(_peck.x, _peck.y, maxf(_state_left, 0.0))]
	elif state == State.PECK_HIT:
		strikes = [Vector3(_peck.x, _peck.y, 0.0)]
	for bolt in _bolts:
		strikes.append(Vector3(bolt["cell"].x, bolt["cell"].y, maxf(bolt["left"], 0.0)))
	return strikes


func on_cube_died() -> void:
	waves.scare()
	_bolts.clear()
	_lane = []
	if state != State.SLEEP:
		_take_off(_pos)


func _process(delta: float) -> void:
	if level == null:
		return
	if level.are_enemies_frozen():
		_animate(delta)
		return
	_state_left -= delta
	if cube != null and not cube.bounced.is_connected(_on_cube_bounced):
		cube.bounced.connect(_on_cube_bounced)
	_update_bolts(delta)
	match state:
		State.SLEEP:
			_circle(delta)
			if not _sees_cube():
				_state_left = WAKE_TIME
			elif _state_left <= 0.0:
				Sfx.play("worm_roar", 0.05, -2.0, 1.3)
				_start_circling()
		State.CIRCLE:
			_circle(delta)
			_peck_wait -= delta
			if _sees_cube() and _peck_wait <= 0.0 and _try_peck():
				pass
			elif _sees_cube() and _state_left <= 0.0:
				_try_left -= delta
				if _try_left <= 0.0:
					_try_left = TRY_EVERY
					if _passes_left <= 0:
						_fly_to_perch()
					else:
						_try_swoop()
		State.WARN:
			var t := clampf(1.0 - _state_left / phase()["warn"], 0.0, 1.0)
			var goal := Vector3(_swoop_from.x, SWOOP_HEIGHT, _swoop_from.y)
			var eased := t * t * (3.0 - 2.0 * t)
			_pos = _warn_from.lerp(goal, eased)
			_pos.y = lerpf(_warn_from.y, SWOOP_HEIGHT, eased) + sin(t * PI) * 1.2
			_face(_swoop_dir if t > 0.6 else Vector2(goal.x - _pos.x, goal.z - _pos.z))
			if _state_left <= 0.0:
				Sfx.play("charger_rush", 0.05, 0.0, 0.7)
				_enter(State.SWOOP, _swoop_length / SWOOP_SPEED)
		State.SWOOP:
			var done := _swoop_time_done() * SWOOP_SPEED
			var flat := _swoop_from + _swoop_dir * done
			_pos = Vector3(flat.x, SWOOP_HEIGHT, flat.y)
			_face(_swoop_dir)
			waves.crush(flat, 0.8)
			if _state_left <= 0.0:
				_lane = []
				_passes_left -= 1
				var rush: bool = phase()["double"] and not _rush_next and _passes_left > 0
				_rush_next = rush
				_enter(State.CIRCLE, 0.0 if rush else phase()["gap"])
				_try_left = 0.0
		State.TO_PERCH:
			var t := clampf(1.0 - _state_left / PERCH_FLY, 0.0, 1.0)
			var goal := Vector3(_perch.x, PERCH_HEIGHT, _perch.y)
			var eased := t * t * (3.0 - 2.0 * t)
			_pos = _fly_from.lerp(goal, eased)
			_pos.y = lerpf(_fly_from.y, PERCH_HEIGHT, eased) + sin(t * PI) * 0.8
			_face(Vector2(goal.x - _fly_from.x, goal.z - _fly_from.z))
			if _state_left <= 0.0:
				_pos = goal
				Sfx.play("charger_snort", 0.05, -2.0, 0.6)
				_land()
		State.REST:
			_rest(delta)
		State.DOWN:
			if _state_left <= 0.0:
				_take_off(_pos)
		State.PECK:
			var t := clampf(1.0 - _state_left / _peck_time, 0.0, 1.0)
			var goal := Vector3(_peck.x, PECK_HEIGHT, _peck.y)
			_pos = _peck_from.lerp(goal, t * t)
			_pos.y = lerpf(_peck_from.y, PECK_HEIGHT, t * t * t) + sin(t * PI) * 0.4
			_face(Vector2(goal.x - _peck_from.x, goal.z - _peck_from.z))
			if _state_left <= 0.0:
				_pos = goal
				Sfx.play("plant_bite", 0.05, 0.0, 0.7)
				waves.crush(Vector2(_peck), 0.6)
				_enter(State.PECK_HIT, PECK_HIT)
		State.PECK_HIT:
			if _state_left <= 0.0:
				_fly_from = _pos
				_enter(State.PECK_UP, PECK_UP)
		State.PECK_UP:
			var t := clampf(1.0 - _state_left / PECK_UP, 0.0, 1.0)
			_circle_angle += CIRCLE_SPEED * delta
			_pos = _fly_from.lerp(_circle_point(), t * (2.0 - t))
			if _state_left <= 0.0:
				_enter(State.CIRCLE, maxf(_gap_left, 0.3))
		State.TAKEOFF:
			var t := clampf(1.0 - _state_left / TAKEOFF_TIME, 0.0, 1.0)
			_pos = _fly_from.lerp(_circle_point(), t * t)
			if _state_left <= 0.0:
				_start_circling()
	_set_cell()
	_animate(delta)


func _enter(next: State, duration: float) -> void:
	state = next
	_state_left = duration


func _start_circling() -> void:
	_passes_left = phase()["passes"]
	if _passes_after_flee > 0:
		_passes_left = _passes_after_flee
		_passes_after_flee = 0
	_rush_next = false
	_try_left = 0.0
	_enter(State.CIRCLE, phase()["gap"])


func _take_off(from: Vector3) -> void:
	_fly_from = from
	_circle_angle = atan2(from.z - _circle_center.y, from.x - _circle_center.x)
	_enter(State.TAKEOFF, TAKEOFF_TIME)


# --- Posado ------------------------------------------------------------------

## Se posa mirando hacia dentro o hacia fuera, al azar.
func _land() -> void:
	_perch_in = _center() - Vector2(_perch)
	for dir in DIRS:
		if level.is_walkable(_perch + dir):
			_perch_in = Vector2(dir)
	_looking_out = randf() < 0.65
	_look_left = _look_time()
	_turn_left = 0.0
	_facing = -_perch_in if _looking_out else _perch_in
	_enter(State.REST, _rest_time + REST_EXTRA)


func _look_time() -> float:
	return phase()["out"] if _looking_out else randf_range(LOOK_IN.x, LOOK_IN.y)


## Vigila o se distrae; vigilando, si ve llegar al cubo, se va.
func _rest(delta: float) -> void:
	_look_left -= delta
	_turn_left = maxf(_turn_left - delta, 0.0)
	if _look_left <= 0.0:
		_looking_out = not _looking_out
		_look_left = _look_time()
		_turn_left = TURN_TIME
	_face(-_perch_in if _looking_out else _perch_in)
	var watching := not _looking_out or _turn_left > 0.0
	if watching and _cube_near_perch():
		Sfx.play("worm_roar", 0.05, -4.0, 1.6)
		_take_off(_pos)
		_passes_after_flee = 1
		return
	if _state_left <= 0.0:
		_take_off(_pos)


## El cubo está a SCARE_STEPS pasos o menos de la casilla de delante del risco.
func _cube_near_perch() -> bool:
	if not _sees_cube():
		return false
	var front := _perch + Vector2i(_perch_in.round())
	if maxi(absi(cube.cell.x - front.x), absi(cube.cell.y - front.y)) > SCARE_STEPS:
		return false
	var steps := _distances(cube.roll_target(), func(c: Vector2i) -> bool:
		return level.is_walkable(c) and not level.has_hole(c), SCARE_STEPS)
	return steps.has(front)


func _center() -> Vector2:
	return Vector2(area.position) + Vector2(area.size - Vector2i.ONE) * 0.5


func _set_cell() -> void:
	cell = Vector2i(Vector2(_pos.x, _pos.z).round())
	position = Vector3(cell.x, 0.0, cell.y) * Level.CELL_SIZE


# --- Vuelo en círculos -----------------------------------------------------------

func _circle_point() -> Vector3:
	var c := _circle_center
	return Vector3(c.x + cos(_circle_angle) * CIRCLE_RADIUS, FLY_HEIGHT,
		c.y + sin(_circle_angle) * CIRCLE_RADIUS * 0.8)


## Da vueltas sobre el cubo: el centro del círculo lo sigue despacio.
func _circle(delta: float) -> void:
	var goal_center := cube_position() if _sees_cube() else _center()
	_circle_center = _circle_center.lerp(goal_center, minf(CIRCLE_FOLLOW * delta, 1.0))
	_circle_angle += CIRCLE_SPEED * delta
	var goal := _circle_point()
	var before := _pos
	_pos = _pos.lerp(goal, minf(3.0 * delta, 1.0))
	var moved := Vector2(_pos.x - before.x, _pos.z - before.z)
	if moved.length_squared() > 0.000001:
		_face(moved)


# --- Picotazo -----------------------------------------------------------------

## Si vuela cerca del cubo, baja a picarle donde estará si no gira (si puede
## librarse). Devuelve si lo intenta.
func _try_peck() -> bool:
	if Vector2(_pos.x, _pos.z).distance_to(cube_position()) > PECK_RANGE:
		return false
	_peck_wait = 0.3
	var spot := _landing_spot(PECK_WARN)
	if spot.is_empty():
		return false
	var target: Vector2i = spot["cell"]
	var time: float = spot["time"]
	if not _can_dodge(target, time):
		return false
	_peck = target
	_peck_from = _pos
	_peck_time = time
	_peck_wait = randf_range(PECK_EVERY.x, PECK_EVERY.y)
	_gap_left = _state_left
	Sfx.play("charger_growl", 0.05, -3.0, 1.2)
	_enter(State.PECK, time)
	return true


# --- Pasada rasante --------------------------------------------------------------

## Busca una línea que pase por donde estará el cubo si no gira y de la que se
## pueda librar girando una vez.
func _try_swoop() -> void:
	var warn: float = phase()["warn"]
	var start := cube.time_to_next_step()
	var options: Array[Dictionary] = []
	var seen := {}
	var width: int = phase()["width"]
	for c in _cube_path():
		var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1)]
		if phase()["diag"]:
			dirs.append_array([Vector2i(1, 1), Vector2i(1, -1)])
		for dir in dirs:
			# Franjas paralelas: la línea del cubo y las de al lado.
			var side := Vector2i(0, 1) if dir == Vector2i(1, 0) else Vector2i(1, 0)
			var bands: Array = [[-side, Vector2i.ZERO, side]] if width >= 3 \
				else [[Vector2i.ZERO, side], [-side, Vector2i.ZERO]]
			for band_index in bands.size():
				for sense: int in [1, -1]:
					var key := [_line_key(c, dir), sense, band_index]
					if seen.has(key):
						continue
					seen[key] = true
					var lane := _make_lane(c, dir * sense, bands[band_index])
					if lane.is_empty():
						continue
					_set_lane(lane)
					var strikes := _lane_strikes(warn)
					if not _survives(strikes, strikes[-1].z, start, -1, 1) and _can_dodge_all(strikes):
						options.append(lane)
	_lane = []
	if options.is_empty():
		return
	# Con diagonales, una de cada dos veces sale una si la hay.
	var diagonals := options.filter(func(o: Dictionary) -> bool: return o["dir"].x != 0 and o["dir"].y != 0)
	var chosen: Dictionary = options.pick_random()
	if not diagonals.is_empty() and randf() < 0.5:
		chosen = diagonals.pick_random()
	_set_lane(chosen)
	_warn_from = _pos
	Sfx.play("devourer_crouch", 0.05, 0.0, 0.8)
	_enter(State.WARN, warn)


## Casillas por las que pasará el cubo en sus próximos pasos si no gira.
func _cube_path() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var c := cube.roll_target()
	var dir := cube.heading
	for i in AIM_AHEAD:
		if not cells.has(c):
			cells.append(c)
		if not level.is_walkable(c + dir) and not level.is_void(c + dir):
			dir = -dir
		if not level.is_walkable(c + dir):
			break
		c += dir
	return cells


func _line_key(c: Vector2i, dir: Vector2i) -> Vector3i:
	if dir.y == 0:
		return Vector3i(0, c.y, 0)
	if dir.x == 0:
		return Vector3i(1, c.x, 0)
	if dir.x == dir.y:
		return Vector3i(2, c.x - c.y, 0)
	return Vector3i(3, c.x + c.y, 0)


## Franja de la zona a lo largo de la línea que pasa por `through` en la
## dirección `dir` (de un borde al otro), con las líneas paralelas desplazadas
## `band`: { "dir", "cells" (las de suelo), "dist" (a lo largo de la pasada,
## desde el punto de salida), "from", "unit", "length" }. Vacía si toca alguna
## casilla junto a una entrada.
func _make_lane(through: Vector2i, dir: Vector2i, band: Array) -> Dictionary:
	var unit := Vector2(dir).normalized()
	var cells: Array[Vector2i] = []
	var along: Array[float] = []
	var low := INF
	var high := -INF
	var reach := area.size.x + area.size.y
	for i in range(-reach, reach + 1):
		var base := through + dir * i
		for shift: Vector2i in band:
			var c := base + shift
			if not area.has_point(c):
				continue
			var p := Vector2(c - through).dot(unit)
			low = minf(low, p)
			high = maxf(high, p)
			if level.is_terrain_walkable(c) and not cells.has(c):
				if _exits.has(c):
					return {}
				cells.append(c)
				along.append(p)
	if cells.is_empty():
		return {}
	var dist: Array[float] = []
	for p in along:
		dist.append(p - low + SWOOP_LEAD)
	# Vuela por el centro de la franja.
	var middle := Vector2.ZERO
	for shift: Vector2i in band:
		middle += Vector2(shift)
	middle /= band.size()
	middle -= unit * middle.dot(unit)
	return {"dir": dir, "cells": cells, "dist": dist,
		"from": Vector2(through) + middle + unit * (low - SWOOP_LEAD),
		"unit": unit, "length": high - low + 2.0 * SWOOP_LEAD}


func _set_lane(lane: Dictionary) -> void:
	_lane = lane["cells"]
	_lane_dist = lane["dist"]
	_swoop_from = lane["from"]
	_swoop_dir = lane["unit"]
	_swoop_length = lane["length"]


## Casillas de la pasada con el momento en que pasa por cada una, contando
## desde dentro de `delay` segundos.
func _lane_strikes(delay: float) -> Array[Vector3]:
	var strikes: Array[Vector3] = []
	for i in _lane.size():
		var t := delay + _lane_dist[i] / SWOOP_SPEED
		if t >= -BOLT_HIT:
			strikes.append(Vector3(_lane[i].x, _lane[i].y, maxf(t, 0.0)))
	return strikes


func _swoop_time_done() -> float:
	return _swoop_length / SWOOP_SPEED - _state_left


# --- Risco ---------------------------------------------------------------------

## Vuela al risco más lejano del cubo (hasta RACE_STEPS pasos andando) y se
## queda lo que tarde el cubo en llegar más `slack` segundos.
func _fly_to_perch() -> void:
	var steps := _distances(cube.roll_target(), func(c: Vector2i) -> bool:
		return level.is_walkable(c) and not level.has_hole(c))
	var far := -1
	var near := -1
	var near_perch := Vector2i.ZERO
	for p: Vector2i in perches:
		var d := -1
		for dir in DIRS:
			if steps.has(p + dir) and (d < 0 or steps[p + dir] < d):
				d = steps[p + dir]
		if d < 0:
			continue
		if d <= RACE_STEPS and d > far:
			far = d
			_perch = p
		if near < 0 or d < near:
			near = d
			near_perch = p
	if far < 0:
		if near < 0:
			_start_circling()
			return
		far = near
		_perch = near_perch
	_rest_time = maxf(far * cube.step_time() - PERCH_FLY, 0.0) + phase()["slack"]
	_fly_from = _pos
	Sfx.play("worm_leap", 0.05, -4.0, 0.7)
	_enter(State.TO_PERCH, PERCH_FLY)


## El cubo ha chocado con algo: si es el risco en el que descansa, golpe.
func _on_cube_bounced(at: Vector2i) -> void:
	if is_stunned() and at - cube.heading == _perch:
		take_hit()


# --- Rayos ---------------------------------------------------------------------

func _update_bolts(delta: float) -> void:
	for bolt in _bolts.duplicate():
		bolt["left"] -= delta
		if bolt["left"] <= 0.0 and not bolt["struck"]:
			bolt["struck"] = true
			_strike_flash(bolt["cell"])
			Sfx.play("worm_land", 0.05, -2.0, 0.7)
			level.crack_floor(bolt["cell"], self, BOLT_CRACK)
		if bolt["left"] <= -BOLT_HIT:
			_bolts.erase(bolt)
	var most: int = phase()["bolts"]
	if most <= 0 or state == State.SLEEP or not _sees_cube():
		return
	_bolt_try -= delta
	if _bolt_try > 0.0 or _bolts.size() >= most or level.holes_of(self) + _bolts.size() > most:
		return
	_bolt_try = BOLT_EVERY * randf_range(0.7, 1.3)
	var options: Array[Vector2i] = []
	for x in range(area.position.x, area.end.x):
		for y in range(area.position.y, area.end.y):
			var c := Vector2i(x, y)
			if _bolt_spot(c):
				options.append(c)
	options.shuffle()
	for c in options.slice(0, 6):
		if _can_dodge_all([Vector3(c.x, c.y, BOLT_WARN)]):
			_bolts.append({"cell": c, "left": BOLT_WARN, "struck": false})
			return


func _bolt_spot(c: Vector2i) -> bool:
	if not in_territory(c) or not level.can_crack(c) or waves.is_front(c):
		return false
	if maxi(absi(c.x - cube.cell.x), absi(c.y - cube.cell.y)) < BOLT_CUBE_GAP:
		return false
	for dir in DIRS:
		# Puentes (vacío al lado) y casillas delante de un risco.
		if level.is_void(c + dir) or perches.has(c + dir):
			return false
	for hole: Vector2i in level.hole_cells():
		if maxi(absi(hole.x - c.x), absi(hole.y - c.y)) <= 1:
			return false
	for bolt in _bolts:
		if maxi(absi(bolt["cell"].x - c.x), absi(bolt["cell"].y - c.y)) <= 1:
			return false
	return true


# --- Aspecto -----------------------------------------------------------------

## Cóndor de cubos que mira hacia -Z: cuerpo, collar blanco, cabeza roja con
## pico, alas largas escalonadas y siete plumas en la cola (sus vidas). También
## su sombra, las marcas de aviso, el destello del rayo y los nidos.
func _build_visual() -> Node3D:
	var root := Node3D.new()
	_body = Node3D.new()
	_body.scale = Vector3.ONE * SIZE
	root.add_child(_body)
	_body_mat = _make_material(BODY_COLOR)
	var wing_mat := _make_material(WING_COLOR)
	var tip_mat := _make_material(TIP_COLOR)
	_feather_mat = _make_material(FEATHER_COLOR)
	_box(_body, Vector3(0.42, 0.32, 0.86), _body_mat, Vector3(0, 0, 0.05))
	_box(_body, Vector3(0.36, 0.1, 0.6), _body_mat, Vector3(0, -0.18, 0.1))
	_box(_body, Vector3(0.36, 0.2, 0.14), _make_material(COLLAR_COLOR), Vector3(0, 0.06, -0.38))
	_head = Node3D.new()
	_head.position = Vector3(0, 0.12, -0.5)
	_body.add_child(_head)
	_box(_head, Vector3(0.2, 0.2, 0.22), _make_material(HEAD_COLOR), Vector3.ZERO)
	_box(_head, Vector3(0.1, 0.1, 0.14), _make_material(HOOK_COLOR), Vector3(0, -0.01, -0.16))
	_box(_head, Vector3(0.08, 0.1, 0.06), _make_material(HOOK_COLOR), Vector3(0, -0.07, -0.22))
	var eye := _make_material(EYE_COLOR, 0.6)
	for side: float in [-1.0, 1.0]:
		_box(_head, Vector3(0.03, 0.05, 0.05), eye, Vector3(side * 0.1, 0.04, -0.05))
		var shoulder := Node3D.new()
		shoulder.position = Vector3(side * 0.2, 0.08, -0.05)
		_body.add_child(shoulder)
		# Tres tramos cada vez más finos; las puntas, más claras.
		_box(shoulder, Vector3(0.75, 0.07, 0.5), wing_mat, Vector3(side * 0.38, 0, 0.02))
		_box(shoulder, Vector3(0.7, 0.06, 0.42), wing_mat, Vector3(side * 1.08, 0, 0.08))
		_box(shoulder, Vector3(0.55, 0.05, 0.32), tip_mat, Vector3(side * 1.68, 0, 0.14))
		for k in 3:
			_box(shoulder, Vector3(0.12, 0.04, 0.3), tip_mat, Vector3(side * (1.9 + k * 0.1), 0, 0.12 + k * 0.08))
		_arms.append(shoulder)
	for i in LIVES:
		var pivot := Node3D.new()
		pivot.position = Vector3(0, 0.02, 0.45)
		pivot.rotation.y = (i - (LIVES - 1) * 0.5) * 0.16
		_body.add_child(pivot)
		_box(pivot, Vector3(0.09, 0.04, 0.42), _feather_mat, Vector3(0, 0, 0.2))
		_feathers.append(pivot)
	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.albedo_color = Color(0, 0, 0, 0.4)
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.01
	disc.radial_segments = 20
	disc.rings = 1
	disc.material = _shadow_mat
	_shadow = MeshInstance3D.new()
	_shadow.mesh = disc
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(_shadow)
	_mark_mat = _flat_material(Color(LANE_COLOR, 0.0))
	_bolt_mat = _flat_material(Color(BOLT_COLOR, 0.0))
	var tile := BoxMesh.new()
	tile.size = Vector3(0.9, 0.01, 0.9)
	tile.material = _mark_mat
	for i in MARKS:
		_marks.append(_mark(root, tile))
	var bolt_tile := BoxMesh.new()
	bolt_tile.size = Vector3(0.9, 0.01, 0.9)
	bolt_tile.material = _bolt_mat
	for i in 4:
		_bolt_marks.append(_mark(root, bolt_tile))
	_build_flash(root)
	_scenery = Node3D.new()
	_scenery.name = "CondorScenery"
	var nest := _make_material(NEST_COLOR)
	for p: Vector2i in perches:
		for k in 6:
			var stick := _box(_scenery, Vector3(0.6, 0.06, 0.07), nest,
				_board(Vector2(p), PERCH_HEIGHT + 0.03 + (k % 2) * 0.04))
			stick.rotation.y = k * PI / 6.0
	_build_birds(root)
	return root


## Rayo, halo y resplandor, escondidos hasta que cae uno. El halo y el
## resplandor son un degradado redondo que se suma a lo de detrás (sin luces).
func _build_flash(root: Node3D) -> void:
	_flash = Node3D.new()
	_flash.visible = false
	root.add_child(_flash)
	var bolt_mat := StandardMaterial3D.new()
	bolt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bolt_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bolt_mat.albedo_color = FLASH_COLOR
	_flash_bolt = MeshInstance3D.new()
	_flash_bolt.material_override = bolt_mat
	_flash_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash.add_child(_flash_bolt)
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	gradient.add_point(0.35, Color(1, 1, 1, 0.45))
	var glow_tex := GradientTexture2D.new()
	glow_tex.gradient = gradient
	glow_tex.fill = GradientTexture2D.FILL_RADIAL
	glow_tex.fill_from = Vector2(0.5, 0.5)
	glow_tex.fill_to = Vector2(0.5, 0.0)
	glow_tex.width = 64
	glow_tex.height = 64
	_flash_halo_mat = _glow_material(glow_tex)
	_flash_halo_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var halo := QuadMesh.new()
	halo.size = Vector2(3.6, 6.5)
	_flash_halo = MeshInstance3D.new()
	_flash_halo.mesh = halo
	_flash_halo.material_override = _flash_halo_mat
	_flash_halo.position.y = 2.6
	_flash_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash.add_child(_flash_halo)
	_flash_glow_mat = _glow_material(glow_tex)
	var ground := PlaneMesh.new()
	ground.size = Vector2(3.0, 3.0)
	_flash_glow = MeshInstance3D.new()
	_flash_glow.mesh = ground
	_flash_glow.material_override = _flash_glow_mat
	_flash_glow.position.y = 0.04
	_flash_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash.add_child(_flash_glow)


func _glow_material(texture: Texture2D) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.no_depth_test = false
	mat.albedo_texture = texture
	mat.albedo_color = HALO_COLOR
	return mat


## Cae un rayo en `target`: trazado nuevo, en zigzag y con ramas.
func _strike_flash(target: Vector2i) -> void:
	_flash.position = _board(Vector2(target), 0.0)
	_flash_paths.clear()
	var main := PackedVector3Array()
	var drift := Vector2(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5))
	for k in FLASH_STEPS + 1:
		var t := 1.0 - float(k) / FLASH_STEPS
		var wobble := Vector2(randf_range(-0.4, 0.4), randf_range(-0.4, 0.4)) * (1.0 if k < FLASH_STEPS else 0.0)
		var flat := drift * t * t + wobble * minf(t * 3.0, 1.0)
		main.append(Vector3(flat.x, FLASH_HEIGHT * t, flat.y))
	_flash_paths.append([main, 0.07])
	for b in FLASH_BRANCHES:
		var from := randi_range(2, FLASH_STEPS - 3)
		var branch := PackedVector3Array([main[from]])
		var way := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
		var at := main[from]
		for k in randi_range(2, 4):
			at += way * randf_range(0.35, 0.6) + Vector3(randf_range(-0.2, 0.2), -randf_range(0.4, 0.8),
				randf_range(-0.2, 0.2))
			branch.append(at)
		_flash_paths.append([branch, 0.035])
	_flash_left = FLASH_TIME
	_flash_jitter = 0.0


func _animate_flash(delta: float) -> void:
	_flash_left = maxf(_flash_left - delta, 0.0)
	_flash.visible = _flash_left > 0.0
	if not _flash.visible:
		return
	_flash_jitter -= delta
	if _flash_jitter <= 0.0:
		_flash_jitter = FLASH_JITTER
		_flash_bolt.mesh = _flash_mesh()
	var k := _flash_left / FLASH_TIME
	var flicker := 0.75 + 0.25 * sin(_time * 60.0)
	_flash_halo_mat.albedo_color = Color(HALO_COLOR, k * flicker)
	_flash_glow_mat.albedo_color = Color(HALO_COLOR, k * 0.9)
	_flash_bolt.scale = Vector3(1.0, 1.0, 1.0) * (0.7 + 0.3 * k)


## Malla del rayo: cada tramo, dos tiras cruzadas (se ven desde cualquier lado),
## con los puntos movidos un poco cada vez.
func _flash_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for path: Array in _flash_paths:
		var points: PackedVector3Array = path[0]
		var width: float = path[1]
		var moved := PackedVector3Array()
		for i in points.size():
			var shake := Vector3.ZERO if i == points.size() - 1 and width > 0.05 \
				else Vector3(randf_range(-0.08, 0.08), 0, randf_range(-0.08, 0.08))
			moved.append(points[i] + shake)
		for i in moved.size() - 1:
			var a := moved[i]
			var b := moved[i + 1]
			var along := (b - a).normalized()
			for side: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
				var w := along.cross(side).normalized() * width
				for v: Vector3 in [a - w, a + w, b + w, a - w, b + w, b - w]:
					st.add_vertex(v)
	return st.commit()


func _mark(root: Node3D, mesh: Mesh) -> MeshInstance3D:
	var mark := MeshInstance3D.new()
	mark.mesh = mesh
	mark.visible = false
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mark)
	return mark


func _flat_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	return mat


func _box(parent: Node3D, size: Vector3, material: Material, at: Vector3) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	parent.add_child(part)
	return part


## Le arranca una pluma de la cola, que sale girando.
func _drop_feather() -> void:
	var index := damage()
	if index >= _feathers.size():
		return
	_feathers[LIVES - 1 - index if index % 2 == 0 else index].visible = false
	var debris := EnemyDebris.new()
	debris.position = _board(Vector2(_pos.x, _pos.z), _pos.y)
	level.add_child(debris)
	_burst(debris, BoxMesh.new(), _feather_mat, Vector3.UP * 0.5, 10,
		0.05, 0.16, 0.4, 0.4, 1.5, 3.0, false)


func _face(dir: Vector2) -> void:
	if dir.length_squared() > 0.0001:
		_facing = dir.normalized()


func _animate(delta: float) -> void:
	_time += delta
	# Los hijos de `_visual` están en coordenadas del tablero.
	_visual.position = -position
	var resting := state == State.REST or state == State.DOWN
	_body.position = _board(Vector2(_pos.x, _pos.z), _pos.y + (0.35 if resting else 0.0))
	var yaw := atan2(-_facing.x, -_facing.y)
	_body.rotation.y = lerp_angle(_body.rotation.y, yaw, minf(8.0 * delta, 1.0))
	var flap := 0.0
	var bank := 0.0
	match state:
		State.SLEEP, State.CIRCLE, State.TAKEOFF:
			flap = 0.35 * sin(_time * 4.0)
			bank = 0.25 if state == State.CIRCLE else 0.0
		State.WARN:
			flap = 0.5 * sin(_time * 9.0)
		State.SWOOP:
			# Alas extendidas, un poco hacia atrás.
			flap = -0.1
		State.TO_PERCH:
			flap = 0.6 * sin(_time * 12.0)
		State.REST:
			flap = -0.9
			if _looking_out:
				# Distraído: jadea con la cabeza baja.
				_body.position.y += 0.03 * sin(_time * 7.0)
		State.DOWN:
			flap = -1.1
	_body.rotation.z = lerpf(_body.rotation.z, bank, minf(4.0 * delta, 1.0))
	_body.rotation.x = (-0.2 if _looking_out else 0.12) if state == State.REST \
		else (0.25 if state == State.DOWN else 0.0)
	for i in _arms.size():
		var side := -1.0 if i == 0 else 1.0
		# Posado, las alas se pliegan hacia atrás a lo largo del cuerpo.
		_arms[i].rotation = Vector3(0, -side * 1.35, side * 0.25) if resting else Vector3(0, 0, side * flap)
		_arms[i].scale = Vector3.ONE * (0.5 if resting else 1.0)
	_head.rotation = Vector3.ZERO
	if state == State.REST:
		if _looking_out:
			_head.rotation.x = 0.3 * sin(_time * 7.0)
		else:
			# Vigilando: cabeza alta, mirando a un lado y a otro.
			_head.rotation = Vector3(0.25, 0.5 * sin(_time * 2.2), 0)
	# Sombra en el suelo: más pequeña y clara cuanto más alto.
	var high := clampf(_pos.y / FLY_HEIGHT, 0.0, 1.0)
	_shadow.visible = not resting
	_shadow.position = _board(Vector2(_pos.x, _pos.z), 0.03)
	_shadow.scale = Vector3(lerpf(1.6, 1.0, high), 1.0, lerpf(0.9, 0.6, high))
	_shadow.rotation.y = yaw
	_shadow_mat.albedo_color.a = lerpf(0.45, 0.2, high)
	_animate_marks()
	_animate_flash(delta)
	_update_birds(delta, state == State.DOWN, _body.position + Vector3.UP * 0.6)


## Aviso: la línea de la pasada y las casillas de los rayos se ponen rojas o
## azules, cada vez más fuertes.
func _animate_marks() -> void:
	var warning := state == State.WARN
	for i in _marks.size():
		var mark := _marks[i]
		mark.visible = warning and i < _lane.size()
		if mark.visible:
			mark.position = _board(Vector2(_lane[i]), LANE_HEIGHT)
	if warning:
		var t := clampf(1.0 - _state_left / phase()["warn"], 0.0, 1.0)
		_mark_mat.albedo_color.a = lerpf(0.35, 0.8, t)
	elif state == State.PECK:
		# El picotazo marca su casilla igual.
		_marks[0].visible = true
		_marks[0].position = _board(Vector2(_peck), LANE_HEIGHT)
		var t := clampf(1.0 - _state_left / _peck_time, 0.0, 1.0)
		_mark_mat.albedo_color.a = lerpf(0.35, 0.8, t)
	var strongest := 0.0
	for i in _bolt_marks.size():
		var mark := _bolt_marks[i]
		mark.visible = i < _bolts.size() and _bolts[i]["left"] > 0.0
		if mark.visible:
			mark.position = _board(Vector2(_bolts[i]["cell"]), LANE_HEIGHT)
			strongest = maxf(strongest, 1.0 - _bolts[i]["left"] / BOLT_WARN)
	_bolt_mat.albedo_color.a = lerpf(0.3, 0.85, strongest)


func _board(at: Vector2, y: float) -> Vector3:
	return Vector3(at.x * Level.CELL_SIZE, y, at.y * Level.CELL_SIZE)


func _add_debris(debris: EnemyDebris, _center_at: Vector3) -> void:
	_burst(debris, BoxMesh.new(), _body_mat, Vector3.UP * 0.5, DEBRIS_DROPS,
		0.07, 0.22, 1.2, 0.6, 1.5, 4.5, true)


func _destroy_sound() -> String:
	return "splat"
