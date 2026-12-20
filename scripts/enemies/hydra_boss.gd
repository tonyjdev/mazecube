class_name HydraBoss
extends Boss
## La Hidra, jefe de la zona VII (ver docs/jefe_hidra.md): una máquina enterrada
## bajo la sala. En el centro flota su núcleo y por las trampillas de los muros
## (`hatches`) asoman sus cabezas (HydraHead), que muerden como la planta
## carnívora.
##
## - Duerme hasta WAKE_TIME segundos después de que el cubo entre en su zona.
## - Cabezas (FIGHT): salen `heads`, por trampillas al azar. Atacan por rondas,
##   una cada `rest` segundos: `bites` mordiscos, con al menos `gap` segundos
##   entre uno y otro, cada uno de una cabeza libre, a la casilla donde estará
##   el cubo si no gira. Nunca si no se pueden esquivar todos con un solo giro
##   (Enemy._can_dodge). Los primeros `loose` mordiscos no se clavan.
## - Golpear una cabeza clavada la revienta, pero no quita vidas. Las demás
##   siguen atacando.
## - Sin cabezas, el núcleo se abre (OPEN) `open` segundos: sus bloques se van
##   cerrando, y eso dice cuánto queda. Chocar con él le quita una vida. Cerrado
##   es un muro.
## - Golpeado o al cerrarse (SHUT), al cabo de SHUT_TIME segundos salen cabezas
##   nuevas.
## - Perseguidores desde que despierta (ver BossWaves).
## - Al morir el cubo, las cabezas se recogen y se duerme. Conserva las vidas y
##   las cabezas que le quedaran.

const LIVES := 5
const WAKE_TIME := 2.0
const SHUT_TIME := 1.2
## Segundos que busca sitio para un mordisco antes de saltárselo.
const PATIENCE := 1.2
## Distancia (en casillas) de la trampilla al blanco.
const REACH := Vector2(1.4, 7.2)
## Fases, cada una desde `damage` golpes al núcleo:
## - heads: cabezas que salen en cada vuelta.
## - warn: segundos de aviso (1,05 como mínimo).
## - stuck: segundos que se queda clavada.
## - rest: del último mordisco de una ronda al primero de la siguiente.
## - bites: mordiscos por ronda; los `loose` primeros no se clavan.
## - gap: segundos entre el aviso de uno y el del siguiente, como mínimo.
## - open: segundos que se abre el núcleo.
const PHASES: Array[Dictionary] = [
	{"damage": 0, "heads": 2, "warn": 1.35, "stuck": 2.8, "rest": 2.2, "bites": 2, "loose": 0, "gap": 0.6, "open": 5.0},
	{"damage": 1, "heads": 3, "warn": 1.25, "stuck": 2.6, "rest": 1.9, "bites": 2, "loose": 0, "gap": 0.5, "open": 4.7},
	{"damage": 2, "heads": 3, "warn": 1.2, "stuck": 2.4, "rest": 1.7, "bites": 3, "loose": 0, "gap": 0.4, "open": 4.5},
	{"damage": 3, "heads": 4, "warn": 1.1, "stuck": 2.2, "rest": 1.5, "bites": 3, "loose": 0, "gap": 0.3, "open": 4.2},
	{"damage": 4, "heads": 5, "warn": 1.05, "stuck": 2.0, "rest": 1.2, "bites": 4, "loose": 1, "gap": 0.25, "open": 4.0},
]
const WAVE_SIZES: Array[int] = [2, 2, 3, 3, 4]
const WAVE_REST := Vector2(1.5, 3.0)

const HOVER := 0.62
const CORE_SIZE := 0.46
const SHELL_SIZE := 0.40
const SHELL_GAP := 0.24
const OPEN_GAP := 0.52
const CORE_COLOR := Color(0.62, 0.25, 1.0)
const OPEN_COLOR := Color(1.0, 0.78, 0.15)
## Golpeado: tiembla y echa chispas, cada vez menos.
const HURT_TIME := 0.9
const HURT_SHAKE := 0.11
const SPARK_EVERY := 0.12
const SPARKS := 12
const DEBRIS_PIECES := 50

enum State { SLEEP, FIGHT, SHUT, OPEN }

var state := State.SLEEP
## Trampillas (casillas de muro), en el orden en que se abren.
var hatches: Array = []
var heads: Array[HydraHead] = []

var _state_left := WAKE_TIME
var _rest_left := 0.0
## Ronda: mordiscos que faltan, los que lleva, espera hasta el siguiente y
## tiempo que lleva buscándole sitio.
var _bites_left := 0
var _bites_done := 0
var _gap_left := 0.0
var _searching := 0.0
## Hay que sacar cabezas nuevas en cuanto despierte o acabe de cerrarse.
var _regrow := true
var _time := 0.0
var _spread := 0.0
var _hurt_left := 0.0
var _spark_left := 0.0
var _core: MeshInstance3D
var _core_mat: StandardMaterial3D
var _shell_mat: StandardMaterial3D
var _shell: Array[Node3D] = []


func _init() -> void:
	super()
	lethal = false
	solid = true
	float_height = 0.0


func setup(target_level: Level, start: Vector2i) -> void:
	super(target_level, start)
	for cell_at: Vector2i in hatches:
		var head := HydraHead.new()
		head.boss = self
		level.add_enemy(head, cell_at)
		heads.append(head)


func max_lives() -> int:
	return LIVES


func phases() -> Array[Dictionary]:
	return PHASES


func wave_sizes() -> Array[int]:
	return WAVE_SIZES


func wave_rest() -> Vector2:
	return WAVE_REST


func is_fighting() -> bool:
	return state != State.SLEEP and _sees_cube()


func is_stunned() -> bool:
	return state == State.OPEN


func repels_dash() -> bool:
	return state != State.OPEN


func take_hit() -> void:
	if state != State.OPEN:
		return
	Sfx.play("hydra_hurt", 0.05, 2.0, 0.75)
	if _lose_life():
		_hurt_left = HURT_TIME
		_spark_left = 0.0
		_core_mat.albedo_color = Color.WHITE
		_close()


## Han golpeado a una cabeza clavada: las demás siguen a lo suyo.
func head_hit(head: HydraHead) -> void:
	head.blow_up()
	Sfx.play("hydra_hurt", 0.05)
	level.boss_crashed.emit(head._target)


func head_bit(target: Vector2i) -> void:
	level.boss_crashed.emit(target)
	waves.crush(Vector2(target), Biter.HIT_DISTANCE)


func on_cube_died() -> void:
	waves.scare()
	for head in heads:
		head.retreat()
	_bites_left = 0
	if state == State.OPEN or state == State.SHUT:
		_regrow = true
	_enter(State.SLEEP, WAKE_TIME)


func _on_defeated() -> void:
	for head in heads:
		level.remove_enemy(head)


func _enter(next: State, duration: float) -> void:
	state = next
	_state_left = duration


func _process(delta: float) -> void:
	if level == null:
		return
	if level.are_enemies_frozen():
		_animate(delta)
		return
	_state_left -= delta
	match state:
		State.SLEEP:
			if not _sees_cube():
				_state_left = WAKE_TIME
			elif _state_left <= 0.0:
				Sfx.play("hydra_wake")
				_fight()
		State.FIGHT:
			if not heads.any(func(head: HydraHead) -> bool: return head.awake):
				Sfx.play("hydra_open", 0.03)
				_enter(State.OPEN, phase()["open"])
			elif _sees_cube():
				_attack(delta)
		State.OPEN:
			if _state_left <= 0.0:
				_close()
		State.SHUT:
			if _state_left <= 0.0:
				_fight()
	_animate(delta)


func _close() -> void:
	_regrow = true
	_enter(State.SHUT, SHUT_TIME)


## Vuelve al combate, con cabezas nuevas si tocan.
func _fight() -> void:
	if _regrow:
		_regrow = false
		var order := heads.duplicate()
		order.shuffle()
		for i in mini(phase()["heads"], order.size()):
			order[i].wake()
	_bites_left = 0
	_rest_left = HydraHead.OUT_TIME
	_enter(State.FIGHT, 0.0)


func _attack(delta: float) -> void:
	if _bites_left == 0:
		_rest_left -= delta
		if _rest_left <= 0.0:
			_bites_left = phase()["bites"]
			_bites_done = 0
			_gap_left = 0.0
			_searching = 0.0
		return
	_gap_left -= delta
	if _gap_left > 0.0:
		return
	_searching += delta
	if _launch() or _searching > PATIENCE:
		_bites_left -= 1
		_bites_done += 1
		_gap_left = phase()["gap"]
		_searching = 0.0
		if _bites_left == 0:
			_rest_left = phase()["rest"]


## Manda una cabeza libre a por el cubo. Devuelve si ha podido.
func _launch() -> bool:
	var aim := _landing_spot(phase()["warn"])
	if aim.is_empty():
		return false
	var target: Vector2i = aim["cell"]
	var free: Array[HydraHead] = []
	for head in heads:
		var distance := Vector2(head.cell).distance_to(Vector2(target))
		if head.is_ready() and distance >= REACH.x and distance <= REACH.y:
			free.append(head)
	if free.is_empty() or not _can_dodge(target, aim["time"]):
		return false
	var chosen: HydraHead = free.pick_random()
	chosen.stuck_time = 0.0 if _bites_done < phase()["loose"] else phase()["stuck"]
	chosen.strike(target, aim["time"])
	Sfx.play("hydra_warn", 0.05)
	return true


## Ni donde ya va a morder otra cabeza.
func _can_land(target: Vector2i) -> bool:
	if not in_territory(target) or not level.is_walkable(target) or level.has_hole(target):
		return false
	for strike in level.pending_strikes(self):
		if Vector2i(int(strike.x), int(strike.y)) == target:
			return false
	return true


# --- Aspecto -----------------------------------------------------------------

## Núcleo: un cubo de luz dentro de ocho cubos negros, uno por esquina.
func _build_visual() -> Node3D:
	var root := Node3D.new()
	_core_mat = _make_material(CORE_COLOR, 1.6)
	_shell_mat = _make_material(HydraHead.DARK_COLOR)
	_shell_mat.metallic = 0.5
	_shell_mat.roughness = 0.3
	var inner := BoxMesh.new()
	inner.size = Vector3.ONE * CORE_SIZE
	_core = MeshInstance3D.new()
	_core.mesh = inner
	_core.set_surface_override_material(0, _core_mat)
	root.add_child(_core)
	var block := BoxMesh.new()
	block.size = Vector3.ONE * SHELL_SIZE
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				var part := MeshInstance3D.new()
				part.mesh = block
				part.set_surface_override_material(0, _shell_mat)
				part.set_meta("out", Vector3(x, y, z))
				_core.add_child(part)
				_shell.append(part)
	return root


func _animate(delta: float) -> void:
	_time += delta
	var open := state == State.OPEN
	# Se abre de golpe y se va cerrando según se acaba el tiempo.
	var goal := lerpf(0.25, 1.0, clampf(_state_left / phase()["open"], 0.0, 1.0)) if open else 0.0
	_spread = lerpf(_spread, goal, minf(1.0, delta * 8.0))
	_hurt_left = maxf(_hurt_left - delta, 0.0)
	var hurt := _hurt_left / HURT_TIME
	_core.position = Vector3(sin(_time * 71.0), 0.6 * sin(_time * 83.0), cos(_time * 59.0)) * HURT_SHAKE * hurt \
		+ Vector3.UP * (HOVER + 0.05 * sin(_time * 1.8))
	_core.rotation.z = 0.14 * hurt * sin(_time * 47.0)
	_spark_left -= delta
	if hurt > 0.2 and _spark_left <= 0.0:
		_spark_left = SPARK_EVERY
		_throw_sparks(ceili(SPARKS * hurt))
	var speed := 0.0 if state == State.SLEEP else (2.6 if open else 0.7)
	_core.rotation.y += speed * delta
	for part in _shell:
		var out: Vector3 = part.get_meta("out")
		part.position = out * lerpf(SHELL_GAP, OPEN_GAP, _spread)
		part.scale = Vector3.ONE * lerpf(1.0, 0.62, _spread)
	var color := OPEN_COLOR if open else CORE_COLOR
	if state == State.SLEEP:
		color = CORE_COLOR.darkened(0.65)
	HydraHead._tint(_core_mat, color, delta)


func _throw_sparks(count: int) -> void:
	var debris := EnemyDebris.new()
	debris.position = position
	level.add_child(debris)
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	for color: Color in [OPEN_COLOR, Color.WHITE]:
		_burst(debris, box, _make_material(color, 2.5), _core.position, ceili(count * 0.5), 0.05, 0.11, 0.5, 0.45,
			2.2, 4.8, false)


func _add_debris(debris: EnemyDebris, _center: Vector3) -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var at := Vector3.UP * HOVER
	_burst(debris, box, _shell_mat, at, DEBRIS_PIECES, 0.08, 0.28, 0.5, 0.4, 2.0, 5.0, false)
	_burst(debris, box, _core_mat, at, DEBRIS_PIECES / 2, 0.06, 0.16, 0.5, 0.3, 2.0, 5.5, false)


func _destroy_sound() -> String:
	return "shatter"
