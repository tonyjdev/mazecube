class_name ChargerBoss
extends Boss
## El Embestidor, jefe de la zona I (ver docs/jefe_embestidor.md): una esfera
## enorme con cuernos que embiste en línea recta.
##
## - Según los golpes recibidos va cambiando de fase (PHASES): avisa menos
##   tiempo, embiste más rápido y se queda menos tiempo aturdido. Desde la
##   segunda, si falla contra un muro puede volver a avisar enseguida. En la
##   tercera, además, al chocar agrieta el suelo (ver _crack_floor). Si se abre
##   un agujero en su carril, frena en el borde.
## - Duerme en su casilla hasta WAKE_TIME segundos después de que el cubo
##   entre en su zona (`area`), de la que nunca sale y fuera de la que no ve.
## - Acecha: busca ponerse en el carril por el que va el cubo, más despacio que
##   él y guardando las distancias (STALK_CLEARANCE, AHEAD_CLEARANCE): nunca se
##   le echa encima sin avisar. Si el cubo sale de la zona, vuelve a su
##   casilla y lo espera despierto.
## - Embiste si el cubo está en su misma fila o columna, sin nada en medio, y
##   avanza a lo largo de esa línea (si solo la cruza, no), siempre que le dé
##   tiempo a apartarse: calcula cuándo lo alcanzaría si no girase y exige
##   `min_contact` segundos o más (ver _contact_time).
## - Impaciencia: si lleva PATIENCE segundos viéndolo sin embestir, lo hace
##   también cuando el cubo solo cruza su línea (con el mismo margen). Sin
##   esto, yendo y viniendo por un hueco corto no atacaría nunca.
## - Aviso: `warn` segundos temblando, con el carril marcado en rojo. La
##   dirección ya no cambia.
## - Embestida: en línea recta hasta un muro, una columna o el borde de la
##   zona. Contra un muro se queda mareado DAZE_TIME segundos.
## - Cornada: si el cubo va a pasar por una casilla pegada a la suya, se agacha
##   hacia atrás, gruñe, marca esa casilla y salta a ella justo cuando el cubo
##   estaría entrando (ver _lunge_plan). Solo la da si al cubo le quedan
##   `lunge_react` segundos o más para girar antes de entrar y tiene hacia
##   dónde. Después se queda mareado y descansa `lunge_rest` segundos.
## - Contra una columna, la rompe y se queda aturdido `stun` segundos (en los
##   últimos STUN_END_TIME tiembla): no mata, es sólido y el cubo le quita
##   una de sus MAX_LIVES vidas al chocar con él de frente (o con un dash o un
##   pisotón). Un golpe por aturdimiento.
## - Tras un golpe se retira: RETREAT_TIME segundos, o los que haga falta hasta
##   estar lejos del cubo, inofensivo e intocable, hacia la casilla más
##   alejada. Sin vidas, revienta y se abre la salida (Level.defeat_boss).
## - Despierto, un dash contra él rebota sin daño para nadie y un pisotón le
##   corta el aviso (se queda mareado), también el de la cornada, pero no la
##   embestida.
## - Por cada golpe lleva una tirita en la cabeza.
## - Las columnas pegadas a las paredes (Level.is_fixed_column) lo aturden
##   igual, pero no se rompen.
## - Si de las otras queda una en pie o ninguna, a los REGROW_TIME segundos vuelven
##   a salir todas: siempre se le puede ganar.
## - Nunca pisa las casillas a EXIT_STEPS pasos o menos de una entrada de su
##   zona: el cubo no puede pararse, así que lo mataría al salir del pasillo.
## - Tras el primer golpe empiezan a salir perseguidores de las paredes, más
##   cuanto más dañado está (ver BossWaves). Si los pilla embistiendo, los
##   arrolla.
## - Al morir el cubo, vuelve a su casilla y se duerme, con las vidas que le
##   quedaran.
##
## Mata al tocarlo salvo aturdido o retirándose. Ocupa una sola casilla.

const RADIUS := 0.48
## Distancia (en casillas) al cubo a la que lo mata: menos de 1, para que en
## el carril de al lado se esté a salvo.
const HIT_DISTANCE := 0.8
const WAKE_TIME := 2.0
const STALK_STEP_TIME := 0.6
## Al acechar no pisa casillas a menos de STALK_CLEARANCE del cubo, ni entra
## en su carril si al llegar lo tendría de frente a menos de AHEAD_CLEARANCE.
const STALK_CLEARANCE := 2.5
const AHEAD_CLEARANCE := 5.0
## Lo mismo cuando está impaciente. Desde más cerca de _min_charge_distance()
## no puede embestir, pero sí pasar camino de otra casilla.
const IMPATIENT_CLEARANCE := 2.0
const RETURN_STEP_TIME := 0.35
## Fases, cada una desde `damage` golpes recibidos:
## - warn: segundos de aviso.
## - speed: casillas por segundo al embestir (el cubo va a 2,5).
## - min_contact: tiempo mínimo desde que avisa hasta que alcanzaría al cubo:
##   0,4 s hasta su siguiente casilla, 0,3 s para salir del carril y el resto
##   para reaccionar (menos de 0,35 s sería injusto).
## - stun: segundos aturdido.
## - miss_cooldown: descanso tras fallar contra un muro.
## - lunge_react: segundos que deja como mínimo para esquivar la cornada.
## - lunge_rest: descanso entre cornadas.
## - cracks: baldosas que agrieta al chocar con un muro (y las que puede tener
##   agrietadas o hundidas a la vez).
const PHASES: Array[Dictionary] = [
	{"damage": 0, "warn": 1.0, "speed": 6.0, "min_contact": 1.2, "stun": 5.0, "miss_cooldown": COOLDOWN,
		"lunge_react": 0.55, "lunge_rest": 5.0, "cracks": 0},
	{"damage": 2, "warn": 0.85, "speed": 6.5, "min_contact": 1.1, "stun": 4.5, "miss_cooldown": 0.0,
		"lunge_react": 0.5, "lunge_rest": 4.0, "cracks": 0},
	{"damage": 4, "warn": 0.8, "speed": 7.0, "min_contact": 1.1, "stun": 4.0, "miss_cooldown": 0.0,
		"lunge_react": 0.45, "lunge_rest": 3.0, "cracks": 3},
]
## Perseguidores por oleada según los golpes recibidos (ver BossWaves): con una
## vida son menos, porque además agrieta el suelo.
const WAVE_SIZES: Array[int] = [0, 1, 2, 3, 2]
const DAZE_TIME := 0.6
const STUN_END_TIME := 0.8
## Cada cuánto se repiten los pajaritos mientras está aturdido (lo que dura el
## sonido). No empiezan si no les da tiempo a acabar.
const BIRDS_TIME := 2.0
const RETREAT_TIME := 1.2
const RETREAT_STEP_TIME := 0.15
const REGROW_TIME := 4.0
## Descanso tras una embestida antes de poder volver a avisar.
const COOLDOWN := 1.0
const PATIENCE := 5.0
const CONTACT_STEP := 0.02
## Cornada: lo que dura el salto, en qué momento del paso del cubo (0 a 1)
## cae sobre su casilla y cuánto se echa hacia atrás al prepararla.
const LUNGE_TIME := 0.15
const LUNGE_LANDING := 0.75
const LUNGE_PULL := 0.3
const LUNGE_HOP := 0.25

const CALM_COLOR := Color(0.62, 0.14, 0.18)
const ANGRY_COLOR := Color(1.0, 0.14, 0.08)
const HORN_COLOR := Color(0.95, 0.90, 0.80)
const LANE_COLOR := Color(1.0, 0.10, 0.05)
const LANE_WIDTH := 0.9
const LANE_HEIGHT := 0.02
const SHAKE := 0.06
const SHAKE_SPEED := 70.0
const BOUNCE_HEIGHT := 0.06
const BOUNCE_SPEED := 8.0
const TURN_SPEED := 12.0
## Aplastamiento al chocar y lo que tarda en recuperarse.
const SQUASH := 0.35
const SQUASH_TIME := 0.35

## Estrellas que dan vueltas sobre él mientras está aturdido.
const STARS := 4
const STAR_COLOR := Color(1.0, 0.85, 0.2)
const STAR_RADIUS := 0.4
const STAR_SPEED := 5.0
const DEBRIS_DROPS := 48
## Tiritas: una por golpe, en la mitad de arriba (giro alrededor de la
## vertical y distancia a la coronilla, en radianes).
const PLASTER_COLOR := Color(0.98, 0.84, 0.66)
const PLASTER_PAD_COLOR := Color(1.0, 0.96, 0.88)
const PLASTERS: Array[Vector2] = [Vector2(0.5, 0.35), Vector2(2.5, 0.75), Vector2(4.2, 0.6), Vector2(5.4, 1.0)]
## Aturdido, las pupilas dan vueltas.
const DIZZY_SPEED := 9.0
const DIZZY_RADIUS := 0.1

enum State { SLEEP, STALK, WARN, CHARGE, DAZE, RETURN, STUN, RETREAT, LUNGE_WARN, LUNGE }

var state := State.SLEEP

var _state_left := WAKE_TIME
var _birds_left := 0.0
var _cooldown_left := 0.0
var _charge_dir := Vector2i.ZERO
## Última casilla de la embestida.
var _charge_end := Vector2i.ZERO
## Descanso que le queda antes de otra cornada y duración del aviso en curso.
var _lunge_rest := 0.0
var _warn_total := 1.0
## El mareo viene de una cornada: no cuenta como descanso entre embestidas.
var _lunged := false
## El cubo ha muerto durante la embestida: al acabar, vuelve a su casilla.
var _go_home := false
var _regrow_left := REGROW_TIME
var _time := 0.0
var _squash_left := 0.0
var _body_mat: StandardMaterial3D
var _face: Node3D
var _eyes: Array[MeshInstance3D] = []
var _pupils: Array[MeshInstance3D] = []
var _plasters: Array[Node3D] = []
var _stars: Node3D
var _lane: MeshInstance3D
var _lane_mat: StandardMaterial3D


func _init() -> void:
	super()
	lethal = true
	step_time = STALK_STEP_TIME
	float_height = RADIUS + 0.02


func setup(target_level: Level, start: Vector2i) -> void:
	super(target_level, start)
	_build_lane()


func touches_cube(cube_pos: Vector2) -> bool:
	return can_hurt() and board_position().distance_to(cube_pos) < HIT_DISTANCE


## Está despierto y en pleno combate: ni aturdido ni retirándose, y con el cubo
## en su zona.
func is_fighting() -> bool:
	return state != State.SLEEP and state != State.RETURN and state != State.STUN \
		and state != State.RETREAT and _sees_cube()


func phases() -> Array[Dictionary]:
	return PHASES


func wave_sizes() -> Array[int]:
	return WAVE_SIZES


## Distancia (en casillas) desde la que una embestida a un cubo que cruza su
## línea cumple justo `min_contact`. Más cerca no puede embestirlo.
func _min_charge_distance() -> float:
	var now := phase()
	return HIT_DISTANCE + (now["min_contact"] - now["warn"]) * now["speed"] - 0.001


func on_cube_died() -> void:
	waves.scare()
	if state == State.CHARGE or state == State.LUNGE or state == State.DAZE or state == State.STUN:
		_go_home = true
	else:
		_enter(State.RETURN)


func is_stunned() -> bool:
	return state == State.STUN


func take_hit() -> void:
	if state != State.STUN:
		return
	_squash_left = SQUASH_TIME
	Sfx.stop("birds")
	if _lose_life():
		Sfx.play("charger_hurt", 0.05)
		_enter(State.RETREAT)


func take_stomp() -> void:
	if state != State.WARN and state != State.LUNGE_WARN:
		take_hit()
		return
	_squash_left = SQUASH_TIME
	Sfx.play("charger_hurt", 0.05, -4.0, 1.3)
	_enter(State.DAZE)


func repels_dash() -> bool:
	return can_hurt()


func _on_defeated() -> void:
	_lane.queue_free()


func _process(delta: float) -> void:
	if level == null:
		return
	if level.are_enemies_frozen():
		_animate(delta)
		return
	_cooldown_left -= delta
	_lunge_rest -= delta
	_update_columns(delta)
	if state == State.RETREAT:
		_state_left -= delta
		if _state_left <= 0.0 and not _moving and not _near_cube():
			_cooldown_left = COOLDOWN
			_enter(State.STALK)
	match state:
		State.STALK, State.RETURN, State.RETREAT:
			# Se mueve de casilla en casilla como los demás (ver _choose_next).
			super(delta)
			return
		State.SLEEP:
			if _sees_cube():
				_state_left -= delta
				if _state_left <= 0.0:
					Sfx.play("charger_roar")
					_cooldown_left = 0.0
					_enter(State.STALK)
		State.WARN:
			_shorten_lane()
			_state_left -= delta
			if _state_left <= 0.0:
				Sfx.play("charger_rush", 0.05)
				_enter(State.CHARGE)
		State.CHARGE:
			_advance_charge(delta)
		State.LUNGE_WARN:
			_state_left -= delta
			if not _passable(_charge_end):
				_enter(State.STALK)
			elif _state_left <= 0.0:
				Sfx.play("dash", 0.05, 0.0, 1.25)
				_enter(State.LUNGE)
		State.LUNGE:
			_state_left -= delta
			_advance_lunge()
		State.DAZE, State.STUN:
			if state == State.STUN:
				_sing(delta)
			_state_left -= delta
			if _state_left <= 0.0:
				if state == State.STUN:
					_cooldown_left = COOLDOWN
				elif not _lunged:
					_cooldown_left = phase()["miss_cooldown"]
				_lunged = false
				_enter(State.RETURN if _go_home else State.STALK)
	_animate(delta)


## Vuelve a sacar las columnas cuando casi no quedan. Nunca mientras avisa o
## embiste: podría salir una en medio del carril.
func _update_columns(delta: float) -> void:
	if level.columns_standing() > 1 and _regrow_left > 0.0:
		_regrow_left = REGROW_TIME
		return
	_regrow_left -= delta
	if _regrow_left <= 0.0 and not _attacking() \
			and level.raise_columns():
		_regrow_left = REGROW_TIME


## Los pajaritos suenan mientras está aturdido.
func _sing(delta: float) -> void:
	_birds_left -= delta
	if _birds_left <= 0.0 and _state_left >= BIRDS_TIME:
		_birds_left = BIRDS_TIME
		Sfx.play("birds", 0.0, -6.0)


## Avisando o atacando.
func _attacking() -> bool:
	return state == State.WARN or state == State.CHARGE or state == State.LUNGE_WARN or state == State.LUNGE


func _near_cube() -> bool:
	return cube != null and cube.is_alive() \
		and Vector2(cube.cell - cell).length() < STALK_CLEARANCE


func _enter(next: State) -> void:
	state = next
	_wait = 0.0
	lethal = next != State.STUN and next != State.RETREAT
	if solid != (next == State.STUN):
		solid = next == State.STUN
		level.solid_cells_changed()
	_stars.visible = next == State.STUN
	if next != State.STUN:
		Sfx.stop("birds")
	match next:
		State.SLEEP:
			_state_left = WAKE_TIME
		State.STALK:
			step_time = STALK_STEP_TIME
		State.RETURN:
			_go_home = false
			step_time = RETURN_STEP_TIME
		State.WARN:
			_warn_total = phase()["warn"]
			_state_left = _warn_total
		State.LUNGE_WARN:
			_state_left = _warn_total
		State.LUNGE:
			_state_left = LUNGE_TIME
		State.DAZE:
			_state_left = DAZE_TIME
		State.STUN:
			_state_left = phase()["stun"]
			_birds_left = 0.0
		State.RETREAT:
			_go_home = false
			_state_left = RETREAT_TIME
			step_time = RETREAT_STEP_TIME
	var angry := _attacking()
	_lane.visible = angry
	_body_mat.albedo_color = ANGRY_COLOR if angry else CALM_COLOR
	_body_mat.emission = _body_mat.albedo_color
	_body_mat.emission_energy_multiplier = 0.9 if angry else 0.2


func _choose_next() -> Vector2i:
	if state == State.RETURN:
		if cell == _home:
			_enter(State.SLEEP)
			return cell
		return _first_step_towards(_home, _can_enter)
	if state == State.RETREAT:
		return _retreat_step()
	if not _sees_cube():
		_cooldown_left = maxf(_cooldown_left, 0.0)
		return _first_step_towards(_home, _can_enter)
	if _cooldown_left <= 0.0:
		if _lunge_rest <= 0.0:
			var plan := _lunge_plan()
			if not plan.is_empty():
				_start_lunge(plan)
				return cell
		for dir in DIRS:
			if _can_charge(dir):
				_start_warning(dir)
				return cell
	var waited := -_cooldown_left
	# Si ni acercándose encuentra sitio, alterna con el acecho normal, que sabe
	# meterse en el carril por detrás del cubo.
	if waited >= PATIENCE and (waited < PATIENCE * 3.0 or fmod(waited, PATIENCE * 2.0) < PATIENCE):
		return _impatient_step()
	return _stalk_step()


## Siguiente casilla para retirarse: hacia la más alejada del cubo.
func _retreat_step() -> Vector2i:
	var goal := cell
	var best := Vector2(cell - cube.cell).length()
	for c: Vector2i in _distances(cell, _can_enter):
		var away := Vector2(c - cube.cell).length()
		if away > best + 0.5:
			best = away
			goal = c
	return _first_step_towards(goal, _can_enter)


## Siguiente casilla para acechar: hacia la más cercana del carril del cubo
## desde la que, al llegar, podría embestirlo. Si no hay ninguna, se aposta al
## lado del carril, a un paso de entrar. Si ya está en él, espera.
func _stalk_step() -> Vector2i:
	var lane := {}
	for dir: Vector2i in [cube.heading, -cube.heading]:
		var c := cube.cell
		# Sigue por las entradas aunque él no las pise: el cubo volverá por ahí.
		while area.has_point(c) and level.is_terrain_walkable(c):
			lane[c] = true
			c += dir
	if lane.has(cell):
		return cell
	var can_step := func(c: Vector2i) -> bool:
		return _can_enter(c) and Vector2(c - cube.cell).length() >= STALK_CLEARANCE \
			and (not lane.has(c) or _clear_of_cube(c, STALK_STEP_TIME))
	var dist := _distances(cell, can_step)
	var side := Vector2i(cube.heading.y, cube.heading.x)
	var goal := cell
	var beside := cell
	for c: Vector2i in dist:
		if lane.has(c):
			if (goal == cell or dist[c] < dist[goal]) \
					and _clear_of_cube(c, dist[c] * STALK_STEP_TIME):
				goal = c
		elif lane.has(c + side) or lane.has(c - side):
			if beside == cell or dist[c] < dist[beside]:
				beside = c
	if goal == cell:
		if lane.has(cell + side) or lane.has(cell - side) or beside == cell:
			return cell
		goal = beside
	var path := _path(cell, goal, can_step)
	return path[0] if not path.is_empty() else cell


## Impaciente: hacia la casilla más cercana que esté en línea con el cubo (o
## con las dos de al lado en su rumbo, por si va y viene) y sin nada en medio.
## Solo se acerca a IMPATIENT_CLEARANCE si no hay otra a la que pueda llegar o
## si lleva el doble de PATIENCE (para que no dude sin fin entre dos caminos).
func _impatient_step() -> Vector2i:
	var closest := _min_charge_distance()
	var clearances: Array[float] = [STALK_CLEARANCE, IMPATIENT_CLEARANCE]
	if _cooldown_left <= -PATIENCE * 2.0:
		clearances = [IMPATIENT_CLEARANCE]
	for clearance in clearances:
		var can_step := func(c: Vector2i) -> bool:
			var offset := Vector2(c - cube.cell)
			var in_lane := is_zero_approx(offset.cross(Vector2(cube.heading)))
			return _can_enter(c) and offset.length() >= clearance \
				and (not in_lane or _clear_of_cube(c, STALK_STEP_TIME))
		var spots := {}
		for origin: Vector2i in [cube.cell, cube.cell + cube.heading, cube.cell - cube.heading]:
			for dir in DIRS:
				var c := origin
				while _passable(c):
					if can_step.call(c) and Vector2(c - cube.cell).length() >= closest:
						spots[c] = true
					c += dir
		if spots.has(cell):
			return cell
		var dist := _distances(cell, can_step)
		var goal := cell
		for c: Vector2i in dist:
			if spots.has(c) and (goal == cell or dist[c] < dist[goal]):
				goal = c
		if goal != cell:
			return _path(cell, goal, can_step)[0]
	return cell


## Si dentro de `time` segundos el cubo, siguiendo recto y rebotando, estará
## lo bastante lejos de la casilla `target` de su carril.
func _clear_of_cube(target: Vector2i, time: float) -> bool:
	var dir := cube.heading
	var ahead := 0
	while level.is_walkable(cube.cell + dir * (ahead + 1)):
		ahead += 1
	var behind := 0
	while level.is_walkable(cube.cell - dir * (behind + 1)):
		behind += 1
	# Posición a lo largo del carril desde su extremo de atrás, ida y vuelta.
	var length := float(ahead + behind)
	var travel := fposmod(behind + time / cube.step_time(), maxf(length * 2.0, 0.001))
	var forward := travel <= length
	var at := (travel if forward else length * 2.0 - travel) - behind
	var gap := Vector2(target - cube.cell).dot(Vector2(dir)) - at
	if not forward:
		gap = -gap
	return gap >= AHEAD_CLEARANCE or gap <= -STALK_CLEARANCE


## Nunca sale de su zona.
func _passable(target: Vector2i) -> bool:
	return in_territory(target) and super(target)


## El cubo está en el carril que sale hacia `dir`, avanza a lo largo de él y
## le daría tiempo a apartarse.
func _can_charge(dir: Vector2i) -> bool:
	var crossing := cube.heading != dir and cube.heading != -dir
	if crossing and _cooldown_left > -PATIENCE:
		return false
	var now := phase()
	var c := cell + dir
	while _passable(c):
		if c == cube.cell:
			var time := _contact_time(dir)
			if crossing:
				time = now["warn"] + (Vector2(c - cell).length() - HIT_DISTANCE) / now["speed"]
			return time >= now["min_contact"] - 0.001
		c += dir
	return false


## Última casilla a la que llega embistiendo hacia `dir`.
func _lane_end(dir: Vector2i) -> Vector2i:
	var end := cell
	while _passable(end + dir):
		end += dir
	return end


## Segundos hasta tocar al cubo si empezara a avisar ahora y el cubo no
## girase (rebotando en los extremos del carril). INF si no lo alcanza.
func _contact_time(dir: Vector2i) -> float:
	# Todo se mide en casillas a lo largo del carril, desde la del jefe.
	var anchor := level.to_local(cube.get_trail_anchor()) / Level.CELL_SIZE
	var at := (Vector2(anchor.x, anchor.z) - Vector2(cell)).dot(Vector2(dir))
	var ahead := cube.heading == dir
	var far := (cube.cell - cell).length()
	while level.is_walkable(cell + dir * (int(far) + 1)):
		far += 1.0
	var reach := float((_lane_end(dir) - cell).length())
	var speed := 1.0 / cube.step_time()
	var warn: float = phase()["warn"]
	var charge_speed: float = phase()["speed"]
	var boss := 0.0
	var t := 0.0
	while t < warn or boss < reach:
		if absf(at - boss) < HIT_DISTANCE:
			return t
		t += CONTACT_STEP
		if t > warn:
			boss = minf(boss + charge_speed * CONTACT_STEP, reach)
		at += speed * CONTACT_STEP * (1.0 if ahead else -1.0)
		if at >= far:
			at = far
			ahead = false
	return INF


func _start_warning(dir: Vector2i) -> void:
	_charge_dir = dir
	heading = dir
	_charge_end = _lane_end(dir)
	_place_lane(cell)
	Sfx.play("charger_snort", 0.05)
	_enter(State.WARN)


## Si se ha abierto un agujero en el carril, la embestida acaba antes de él.
func _shorten_lane() -> void:
	var end := _lane_end(_charge_dir)
	if (end - cell).length_squared() < (_charge_end - cell).length_squared():
		_charge_end = end
		_place_lane(cell)


## Casilla pegada a la suya por la que va a pasar el cubo si no gira: { "cell",
## "warn": segundos hasta saltar }. Vacío si no hay ninguna con la que le dé
## tiempo a esquivar.
func _lunge_plan() -> Dictionary:
	var step := cube.step_time()
	var react: float = phase()["lunge_react"]
	var c := cube.roll_target()
	var dir := cube.heading
	# Momento en el que el cubo decide su siguiente paso desde `c`.
	var t := cube.time_to_next_step()
	while t < react + step:
		if not level.is_walkable(c + dir):
			dir = -dir
		var next := c + dir
		if next == cell or not level.is_walkable(next):
			return {}
		if t >= react and (next - cell).length_squared() == 1 and _passable(next) and _has_side_exit(c, dir):
			return {"cell": next, "warn": t + step * LUNGE_LANDING - LUNGE_TIME}
		c = next
		t += step
	return {}


## En `c`, el cubo puede girar hacia algún lado que no sea el del jefe.
func _has_side_exit(c: Vector2i, dir: Vector2i) -> bool:
	var side := Vector2i(dir.y, dir.x)
	for q: Vector2i in [c + side, c - side]:
		if q != cell and level.is_walkable(q):
			return true
	return false


func _start_lunge(plan: Dictionary) -> void:
	_charge_end = plan["cell"]
	_charge_dir = _charge_end - cell
	heading = _charge_dir
	_warn_total = plan["warn"]
	_lunge_rest = phase()["lunge_rest"] + _warn_total
	_place_lane(_charge_end)
	Sfx.play("charger_growl", 0.05)
	_enter(State.LUNGE_WARN)


func _advance_lunge() -> void:
	var at := Vector2(_charge_end).lerp(Vector2(_charge_end - _charge_dir), clampf(_state_left / LUNGE_TIME, 0.0, 1.0))
	_place(at)
	waves.crush(at, HIT_DISTANCE)
	cell = Vector2i(at.round())
	if _state_left > 0.0:
		return
	_from = cell
	_to = cell
	_squash_left = SQUASH_TIME
	_lunged = true
	Sfx.play("stomp", 0.05, -6.0, 1.3)
	_enter(State.DAZE)


## Marca las casillas desde `from` hasta _charge_end.
func _place_lane(from: Vector2i) -> void:
	var middle := (Vector2(from) + Vector2(_charge_end)) * 0.5 * Level.CELL_SIZE
	var length := (Vector2(_charge_end - from).length() + LANE_WIDTH) * Level.CELL_SIZE
	_lane.position = Vector3(middle.x, LANE_HEIGHT, middle.y)
	_lane.scale = Vector3(length if _charge_dir.x != 0 else LANE_WIDTH, 1.0,
		length if _charge_dir.y != 0 else LANE_WIDTH)


## Agrieta baldosas alrededor de donde ha chocado: la suya, las de los lados y,
## si no valen, las de atrás. Nunca junto a una entrada de su zona (el cubo no
## puede pararse: caería al salir del pasillo) ni delante de una madriguera.
func _crack_floor() -> void:
	var left: int = phase()["cracks"] - level.holes_of(self)
	var side := Vector2i(_charge_dir.y, _charge_dir.x)
	var back := cell - _charge_dir
	for c: Vector2i in [cell, cell + side, cell - side, back, back + side, back - side]:
		if left > 0 and in_territory(c) and not waves.is_front(c) and level.crack_floor(c, self):
			left -= 1


func _advance_charge(delta: float) -> void:
	_shorten_lane()
	var at := board_position().move_toward(Vector2(_charge_end), phase()["speed"] * delta)
	_place(at)
	waves.crush(at, HIT_DISTANCE)
	cell = Vector2i(at.round())
	if at.is_equal_approx(Vector2(_charge_end)):
		_place(Vector2(_charge_end))
		cell = _charge_end
		_from = cell
		_to = cell
		var ahead := cell + _charge_dir
		if level.has_column(ahead):
			_squash_left = SQUASH_TIME
			level.boss_crashed.emit(cell)
			level.break_column(ahead, _charge_dir)
			# Si el cubo ya estaba volcando hacia esta casilla, lo arrolla.
			if cube and cube.occupies(cell):
				cube.die(kind())
			_enter(State.STUN)
			return
		# Frena sin chocar si tiene delante una salida de su zona o un agujero.
		if not level.is_terrain_walkable(ahead) and not level.is_void(ahead):
			_squash_left = SQUASH_TIME
			level.boss_crashed.emit(cell)
			_crack_floor()
		_enter(State.DAZE)


func _build_visual() -> Node3D:
	var root := Node3D.new()
	_body_mat = _make_material(CALM_COLOR, 0.2)
	var white := _make_material(Color(0.97, 0.97, 0.97))
	var black := _make_material(Color(0.05, 0.05, 0.08))
	var body := MeshInstance3D.new()
	body.mesh = Chaser._make_sphere(RADIUS, Vector2i(28, 14), _body_mat)
	root.add_child(body)
	# Cara (ojos, ceño y cuernos): mira a -Z local y gira hacia donde va.
	_face = Node3D.new()
	root.add_child(_face)
	var horn_mesh := CylinderMesh.new()
	horn_mesh.top_radius = 0.0
	horn_mesh.bottom_radius = 0.09
	horn_mesh.height = 0.34
	horn_mesh.radial_segments = 10
	horn_mesh.rings = 1
	horn_mesh.material = _make_material(HORN_COLOR)
	var brow_mesh := BoxMesh.new()
	brow_mesh.size = Vector3(0.24, 0.06, 0.08)
	brow_mesh.material = black
	for side: float in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		eye.mesh = Chaser._make_sphere(RADIUS * 0.27, Vector2i(12, 6), white)
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		eye.position = Vector3(side * RADIUS * 0.38, RADIUS * 0.42, -RADIUS * 0.76)
		_face.add_child(eye)
		_eyes.append(eye)
		var pupil := MeshInstance3D.new()
		pupil.mesh = Chaser._make_sphere(RADIUS * 0.13, Vector2i(8, 4), black)
		pupil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pupil.position = Vector3(0, RADIUS * 0.06, -RADIUS * 0.18)
		eye.add_child(pupil)
		_pupils.append(pupil)
		var brow := MeshInstance3D.new()
		brow.mesh = brow_mesh
		brow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		brow.position = Vector3(side * RADIUS * 0.4, RADIUS * 0.74, -RADIUS * 0.74)
		brow.rotation.z = side * 0.45
		_face.add_child(brow)
		var horn := MeshInstance3D.new()
		horn.mesh = horn_mesh
		horn.position = Vector3(side * RADIUS * 0.72, RADIUS * 0.82, -RADIUS * 0.35)
		horn.rotation = Vector3(-1.0, 0.0, -side * 0.35)
		_face.add_child(horn)
	_stars = Node3D.new()
	_stars.position.y = RADIUS * 1.35
	_stars.visible = false
	root.add_child(_stars)
	var star_mesh := Chaser._make_sphere(0.07, Vector2i(8, 4), _make_material(STAR_COLOR, 1.2))
	for i in STARS:
		var star := MeshInstance3D.new()
		star.mesh = star_mesh
		star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		star.position = Vector3(STAR_RADIUS, 0, 0).rotated(Vector3.UP, TAU * i / STARS)
		_stars.add_child(star)
	for at in PLASTERS:
		_plasters.append(_build_plaster(at))
	_build_birds(root)
	return root


## Tirita en cruz pegada a la esfera, escondida hasta que le toque.
func _build_plaster(at: Vector2) -> Node3D:
	var plaster := Node3D.new()
	var up := Vector3.UP.rotated(Vector3.RIGHT, at.y).rotated(Vector3.UP, at.x)
	plaster.position = up * RADIUS
	plaster.basis = Basis(Quaternion(Vector3.UP, up))
	plaster.visible = false
	_face.add_child(plaster)
	var strip := BoxMesh.new()
	strip.size = Vector3(0.27, 0.05, 0.08)
	strip.material = _make_material(PLASTER_COLOR, 0.15)
	var pad := BoxMesh.new()
	pad.size = Vector3(0.08, 0.07, 0.08)
	pad.material = _make_material(PLASTER_PAD_COLOR, 0.15)
	for part: Array in [[strip, PI * 0.25], [strip, -PI * 0.25], [pad, PI * 0.25]]:
		var node := MeshInstance3D.new()
		node.mesh = part[0]
		node.rotation.y = part[1]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plaster.add_child(node)
	return plaster


func _add_debris(debris: EnemyDebris, center: Vector3) -> void:
	var drop := Chaser._make_sphere(1.0, Vector2i(12, 6), null)
	_burst(debris, drop, _body_mat, center, DEBRIS_DROPS, 0.06, 0.2, 1.0, RADIUS * 0.6, 1.5, 4.5, true)


func _destroy_sound() -> String:
	return "splat"


## Franja roja del carril (cuelga del tablero: no se mueve con el jefe).
func _build_lane() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	_lane_mat = StandardMaterial3D.new()
	_lane_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lane_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_lane_mat.albedo_color = LANE_COLOR
	_lane = MeshInstance3D.new()
	_lane.mesh = plane
	_lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Encima del suelo, pero siempre detrás de los demás transparentes.
	_lane_mat.render_priority = -1
	_lane.material_override = _lane_mat
	_lane.visible = false
	level.add_child(_lane)


func _animate(delta: float) -> void:
	_time += delta
	var asleep := state == State.SLEEP
	var warning := state == State.WARN
	var stunned := state == State.STUN
	var waking := stunned and _state_left < STUN_END_TIME
	var shake := SHAKE if warning or waking else 0.0
	# Antes de la cornada se echa hacia atrás, cada vez más.
	var pull := Vector2.ZERO
	if state == State.LUNGE_WARN:
		pull = -Vector2(_charge_dir) * LUNGE_PULL * smoothstep(0.0, 1.0, 1.0 - _state_left / _warn_total)
	_visual.position.x = sin(_time * SHAKE_SPEED) * shake + pull.x
	_visual.position.z = cos(_time * SHAKE_SPEED * 1.3) * shake + pull.y
	var hop := 0.0
	if _moving:
		hop = absf(sin(_time * BOUNCE_SPEED)) * BOUNCE_HEIGHT
	if state == State.LUNGE:
		hop = sin(PI * clampf(_state_left / LUNGE_TIME, 0.0, 1.0)) * LUNGE_HOP
	_visual.position.y = float_height + hop
	# Aplastado al chocar; dormido, respira despacio.
	_squash_left = maxf(_squash_left - delta, 0.0)
	var squash := SQUASH * _squash_left / SQUASH_TIME
	if asleep:
		squash = 0.04 + 0.04 * sin(_time * 2.0)
	elif state == State.LUNGE_WARN:
		squash = 0.25 * smoothstep(0.0, 1.0, 1.0 - _state_left / _warn_total)
	_stars.rotation.y += STAR_SPEED * delta
	_update_birds(delta, state == State.RETREAT, Vector3.UP * RADIUS * 1.7)
	_visual.scale = Vector3(1.0 + squash * 0.4, 1.0 - squash, 1.0 + squash * 0.4)
	for eye in _eyes:
		eye.scale.y = move_toward(eye.scale.y, 0.15 if asleep else (0.45 if stunned else 1.0), delta * 5.0)
	var dizzy := Vector3(cos(_time * DIZZY_SPEED), sin(_time * DIZZY_SPEED), 0.0) * DIZZY_RADIUS \
		if stunned else Vector3(0.0, RADIUS * 0.06, 0.0)
	for pupil in _pupils:
		pupil.position = dizzy + Vector3(0.0, 0.0, -RADIUS * 0.18)
	for i in _plasters.size():
		_plasters[i].visible = i < damage()
	if _lane.visible:
		# Se enciende poco a poco y parpadea más fuerte al final del aviso.
		var charged: float = 1.0 - _state_left / _warn_total \
			if warning or state == State.LUNGE_WARN else 1.0
		_lane_mat.albedo_color.a = lerpf(0.45 if state == State.LUNGE_WARN else 0.2, 0.6, charged) + 0.1 * sin(_time * 25.0)
	var look := Vector3(heading.x, 0, heading.y)
	if state == State.STALK and _sees_cube():
		look = level.to_local(cube.get_trail_anchor()) - position
		look.y = 0.0
	if look.length() > 0.01:
		_face.rotation.y = lerp_angle(_face.rotation.y, atan2(-look.x, -look.z),
			minf(1.0, delta * TURN_SPEED))
