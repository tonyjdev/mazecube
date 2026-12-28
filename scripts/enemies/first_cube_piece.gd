class_name FirstCubePiece
extends Enemy
## Cada uno de los cubos de El Primer Cubo (ver FirstCubeBoss), de `size`
## casillas de lado. `cell` es su esquina de arriba a la izquierda.
##
## - 3×3 y 2×2: rueda `rolls` veces hacia el cubo y después salta sobre la
##   casilla donde estará. Al caer del salto se queda clavado.
## - 1×1: acecha sin acercarse demasiado y alterna un pisotón, que aplasta 3×3
##   casillas y agrieta el suelo, con un dash en línea recta: pasa de largo
##   DASH_OVERSHOOT casillas (o choca antes) y se queda clavado.
## - Aviso (WARN): lo que va a aplastar se pone rojo. Los últimos segundos ya
##   está en movimiento. Nunca ataca si no se puede esquivar con un giro.
## - Unido a otro por un rayo (LINK, ver FirstCubeBoss): quieto y en amarillo.
##   Golpearlo corta el rayo.
## - Parado es un obstáculo. Clavado (STUCK), en amarillo, chocar de frente
##   con él por cualquier lado lo golpea.

const PARAMS := {
	3: {"roll": 1.7, "leap": 2.1, "rolls": 2, "rest": 0.6, "stuck": 3.4},
	2: {"roll": 1.3, "leap": 1.65, "rolls": 2, "rest": 0.5, "stuck": 2.9},
	1: {"dash": 0.95, "leap": 1.6, "rest": 0.5, "stuck": 3.2},
}
## Cada golpe recibido acorta un poco más sus tiempos, hasta MIN_PACE.
const PACE := 0.07
const MIN_PACE := 0.74
const ROLL_TIME := 0.45
const LEAP_TIME := 0.6
const THROW_TIME := 1.1
const LAND_TIME := 0.25
## Llegada desde el techo: aviso, caída y altura.
const ARRIVE_TIME := 2.6
const DROP_FALL := 0.55
const DROP_HEIGHT := 11.0
const HURT_TIME := 0.9
## Cada cuánto vuelve a buscar un ataque que se pueda esquivar.
const SEARCH_EVERY := 0.12
## Lo que se mete el cubo en el trozo (en casillas) sin que lo mate.
const TOUCH := 0.3
## El pequeño: segundos por casilla al acechar y en el dash, y distancias.
const STALK_STEP := 0.42
const DASH_STEP := 0.1
const STALK_CLEARANCE := 3.0
const DASH_RANGE := Vector2i(2, 12)
const DASH_OVERSHOOT := 2
const STALK_STEPS := 3
const DASH_PATIENCE := 4.0
const MAX_HOLES := 6
const HOLE_SPACING := 2
## Casillas que agrieta cada pisotón.
const CRACKS := 2
const CRACK_TIME := 1.2

enum State { REST, WARN, LAND, STUCK, HURT, DASH, STALK, LINK }
enum Move { ROLL, LEAP, DASH, THROW, ARRIVE }

static var _meshes := {}

var boss: FirstCubeBoss
var size := 3
var hits := 2
var state := State.REST
## El jefe lo ha llamado para unirlo a otro: espera quieto.
var called := false

var _state_left := 1.0
var _warn_total := 1.0
var _move := Move.ROLL
var _goal := Vector2i.ZERO
var _dir := Vector2i.ZERO
var _from_at := Vector2.ZERO
var _rolls_done := 0
var _search_left := 0.0
var _steps := 0
var _dash_next := false
var _dash_wait := 0.0
var _above := false
var _time := 0.0
var _squash := 0.0
var _light: StandardMaterial3D
var _body: Node3D
var _mark: MeshInstance3D
var _mark_mat: StandardMaterial3D


static func footprint(at: Vector2i, side: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x in side:
		for y in side:
			cells.append(at + Vector2i(x, y))
	return cells


func _init() -> void:
	lethal = false
	solid = true
	indestructible = true
	drops_coins = false
	float_height = 0.0


func center() -> Vector2:
	return Vector2(cell) + Vector2.ONE * (size - 1) * 0.5


## Casilla a la que va (la suya si no se mueve).
func goal() -> Vector2i:
	return _goal if state == State.WARN or state == State.DASH or state == State.STALK else cell


## Está en el aire: no ocupa ninguna casilla.
func _airborne() -> bool:
	return _above or state == State.WARN and (_move == Move.THROW or _move == Move.ARRIVE or _move == Move.LEAP and _state_left <= LEAP_TIME)


func solid_cells() -> Array[Vector2i]:
	if _airborne():
		return []
	if state == State.STALK or state == State.DASH:
		return [cell, _to]
	return footprint(cell, size)


func occupies(target: Vector2i) -> bool:
	return solid_cells().has(target)


func is_stunned() -> bool:
	return state == State.STUCK or state == State.LINK


func repels_dash() -> bool:
	return not is_stunned()


func take_hit() -> void:
	if not is_stunned():
		return
	hits -= 1
	_enter(State.HURT, HURT_TIME)
	_light.albedo_color = Color.WHITE
	if hits > 0:
		_spark()
	boss.piece_hit(self)


## Se une a otro durante `time` segundos.
func link(time: float) -> void:
	called = false
	_enter(State.LINK, time)


## Se acaba el rayo, si no lo ha cortado un golpe a este.
func unlink() -> void:
	called = false
	if state == State.LINK:
		_steps = 0
		_enter(State.REST, 0.6)


func on_cube_died() -> void:
	if state == State.WARN and not _airborne():
		_enter(State.REST, 1.0)


## Casillas que va a aplastar, con los segundos que faltan.
func pending_strikes() -> Array[Vector3]:
	var strikes: Array[Vector3] = []
	if state == State.WARN:
		strikes = _strikes_of(_move, _goal, _state_left)
	elif state == State.DASH:
		strikes = _strikes_of(Move.DASH, _goal, 0.0)
	return strikes


func _strikes_of(move: Move, at: Vector2i, time: float) -> Array[Vector3]:
	var strikes: Array[Vector3] = []
	if move == Move.DASH:
		var c := cell
		var i := 0
		while c != at:
			c += _dir
			i += 1
			strikes.append(Vector3(c.x, c.y, time + DASH_STEP * i))
	elif move == Move.LEAP and size == 1:
		for c in footprint(at - Vector2i.ONE, 3):
			strikes.append(Vector3(c.x, c.y, time))
	else:
		for c in footprint(at, size):
			strikes.append(Vector3(c.x, c.y, time))
	return strikes


## Mata a quien tenga debajo al caer y a quien lo toque mientras corre.
func touches_cube(cube_pos: Vector2) -> bool:
	if _above or state == State.WARN:
		return false
	if state == State.DASH or state == State.STALK:
		return board_position().distance_to(cube_pos) < 0.75
	var low := Vector2(cell) - Vector2.ONE * 0.5
	var high := low + Vector2.ONE * size
	var reach := TOUCH
	if state == State.LAND and _move == Move.LEAP and size == 1:
		reach = 1.2
	var out := Vector2(maxf(low.x - cube_pos.x, cube_pos.x - high.x), maxf(low.y - cube_pos.y, cube_pos.y - high.y))
	return maxf(out.x, out.y) < reach


## Sale despedido de `from` (esquina, en casillas) hacia su casilla.
func throw_from(from: Vector2) -> void:
	_from_at = from
	_move = Move.THROW
	_goal = cell
	_warn_total = THROW_TIME
	_enter(State.WARN, THROW_TIME)
	_place(from)


## Todavía no ha caído del techo (ver FirstCubeBoss.arrives).
func wait_above() -> void:
	_above = true
	_visual.visible = false
	level.solid_cells_changed()


func is_above() -> bool:
	return _above


## Empieza a caer sobre su casilla, si el cubo se puede apartar.
func arrive() -> bool:
	if not _can_dodge_all(_strikes_of(Move.ARRIVE, cell, ARRIVE_TIME)):
		return false
	_above = false
	_visual.visible = true
	_move = Move.ARRIVE
	_goal = cell
	_warn_total = ARRIVE_TIME
	_enter(State.WARN, ARRIVE_TIME)
	return true


## Golpe que no lo rompe: chispas y esquirlas por la cara en la que le han dado.
func _spark() -> void:
	var half := size * 0.5
	var out := (cube_position() - center()).limit_length(size * 2.0)
	out /= maxf(maxf(absf(out.x), absf(out.y)), 0.01)
	var face := center() + out * half
	var debris := EnemyDebris.new()
	debris.position = Vector3(face.x, 0, face.y) * Level.CELL_SIZE
	level.add_child(debris)
	var at := Vector3.UP * minf(half, 0.8)
	_burst(debris, OriginBoss.box_mesh(), HydraHead._glow(HydraHead.STUCK_COLOR), at, 16 + size * 6, 0.12, 0.2 + size * 0.04, 0.5,
		0.3, 2.6, 6.0, false)
	_burst(debris, OriginBoss.box_mesh(), OriginBoss.dark_material(), at, 6 + size * 4, 0.14, 0.22 + size * 0.06, 0.5,
		0.3, 2.0, 4.6, false)


## Pedazos al romperse.
func shatter() -> void:
	var debris := EnemyDebris.new()
	debris.position = Vector3(center().x, 0, center().y) * Level.CELL_SIZE
	level.add_child(debris)
	var at := Vector3.UP * size * 0.5
	_burst(debris, OriginBoss.box_mesh(), OriginBoss.dark_material(), at, 10 + size * 8, 0.12, 0.16 + size * 0.1, 0.5,
		size * 0.3, 1.8, 4.5, false)
	_burst(debris, OriginBoss.box_mesh(), _light.duplicate(), at, 6 + size * 3, 0.06, 0.18, 0.5, size * 0.3, 2.0, 5.0, false)


## Tiempo de PARAMS, más corto cuantos más golpes lleva.
func _pace(key: String) -> float:
	return PARAMS[size][key] * maxf(1.0 - PACE * (FirstCubeBoss.HITS[size] - hits), MIN_PACE) * boss.rage()


func _enter(next: State, duration: float) -> void:
	state = next
	_state_left = duration
	level.solid_cells_changed()


func _process(delta: float) -> void:
	if level == null:
		return
	if not level.are_enemies_frozen():
		_time += delta
		_state_left -= delta
		_advance(delta)
	_animate(delta)


func _advance(delta: float) -> void:
	_search_left -= delta
	_dash_wait += delta
	match state:
		State.REST:
			if _state_left <= 0.0 and not called and boss.is_fighting():
				_think()
		State.WARN:
			# Al despegar deja libre su sitio.
			if _state_left <= LEAP_TIME and _move == Move.LEAP:
				level.solid_cells_changed()
			if _state_left <= 0.0:
				_strike()
		State.LAND:
			if _state_left <= 0.0:
				_landed()
		State.STUCK:
			if _state_left <= 0.0:
				_enter(State.REST, 0.4)
		State.HURT:
			if _state_left <= 0.0:
				_enter(State.REST, 0.3)
		State.STALK:
			_slide(delta, STALK_STEP)
			if _t >= 1.0:
				_arrive(_to)
				_steps += 1
				_enter(State.REST, 0.0)
		State.DASH:
			_slide(delta, DASH_STEP)
			boss.waves.crush(board_position(), 0.8)
			if _t >= 1.0:
				_arrive(_to)
				if cell != _goal and _free(cell + _dir):
					_step_to(cell + _dir)
				else:
					Sfx.play("tower_hit", 0.05, 0.0, 0.85)
					level.boss_crashed.emit(cell)
					_dash_next = false
					_enter(State.STUCK, _pace("stuck"))


func _think() -> void:
	if size == 1:
		_think_small()
		return
	if _search_left > 0.0:
		return
	_search_left = SEARCH_EVERY
	if _rolls_done < PARAMS[size]["rolls"]:
		if _try_roll():
			_rolls_done += 1
	elif _try_leap():
		_rolls_done = 0


func _try_roll() -> bool:
	var to_cube := cube_position() - center()
	var dirs := DIRS.duplicate()
	dirs.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return Vector2(a).dot(to_cube) > Vector2(b).dot(to_cube))
	for dir: Vector2i in dirs:
		if _announce(Move.ROLL, cell + dir * size, dir, _pace("roll")):
			return true
	return false


## Salta de modo que el cubo quede debajo o, si así no se pudiera esquivar, lo
## más cerca posible.
func _try_leap() -> bool:
	var time: float = _pace("leap")
	var aim := _landing_spot(time)
	var spot: Vector2i = aim["cell"] if not aim.is_empty() else cube.roll_target()
	var middle := Vector2(spot) - Vector2.ONE * (size - 1) * 0.5
	var options: Array[Vector2i] = []
	# El pequeño tiene que poder caer más lejos: aplasta más de lo que ocupa.
	var near := 2 if size > 1 else 4
	for x in range(-size if size > 1 else -3, near):
		for y in range(-size if size > 1 else -3, near):
			options.append(spot + Vector2i(x, y))
	options.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Vector2(a).distance_squared_to(middle) < Vector2(b).distance_squared_to(middle))
	for at in options:
		if at != cell and _announce(Move.LEAP, at, Vector2i.ZERO, time):
			return true
	return false


## Empieza el aviso si cabe y se puede esquivar.
func _announce(move: Move, at: Vector2i, dir: Vector2i, time: float) -> bool:
	for c in footprint(at, size):
		if not _free(c):
			return false
	_dir = dir
	if not _can_dodge_all(_strikes_of(move, at, time)):
		return false
	_move = move
	_goal = at
	_from_at = Vector2(cell)
	_warn_total = time
	if move != Move.ROLL:
		Sfx.play("cube_warn", 0.04, 0.0, 0.8 + 0.2 * (3 - size))
	_enter(State.WARN, time)
	return true


## Puede caer o rodar sobre `target`: está en su zona, entera y sin nadie.
func _free(target: Vector2i) -> bool:
	if not boss.in_territory(target) or not level.is_terrain_walkable(target) or level.has_hole(target):
		return false
	if level.solid_enemy_at(target, self):
		return false
	for piece in boss.pieces:
		if piece != self and (piece.occupies(target) or footprint(piece.goal(), piece.size).has(target)):
			return false
	return true


func _can_land(target: Vector2i) -> bool:
	return boss.in_territory(target) and level.is_walkable(target) and not level.has_hole(target)


func _strike() -> void:
	if _move == Move.DASH:
		# Otro se le ha puesto delante durante el aviso.
		if not _free(cell + _dir):
			_enter(State.REST, 0.3)
			return
		Sfx.play("cube_dash", 0.05)
		_enter(State.DASH, 0.0)
		_step_to(cell + _dir)
		return
	_arrive(_goal)
	_squash = 1.0
	Sfx.play("cube_land", 0.06, -4.0 if _move == Move.ROLL else 1.0, 0.75 + 0.2 * (3 - size))
	level.boss_crashed.emit(cell)
	boss.waves.crush(center(), size * 0.5 + 0.4)
	_enter(State.LAND, LAND_TIME)


func _landed() -> void:
	if _move == Move.LEAP and size > 1:
		_enter(State.STUCK, _pace("stuck"))
		return
	if _move == Move.LEAP:
		_crack()
		_dash_next = true
		_dash_wait = 0.0
	_steps = 0
	_enter(State.REST, 1.0 if _move == Move.THROW else _pace("rest"))


## Agrieta CRACKS casillas de las que ha aplastado, sin juntar hoyos.
func _crack() -> void:
	var left := mini(CRACKS, MAX_HOLES - level.holes_of(boss))
	var options := footprint(cell - Vector2i.ONE, 3)
	options.shuffle()
	for c in options:
		if left <= 0:
			return
		var spaced := c != cell and boss.in_territory(c)
		for hole: Vector2i in level.hole_cells():
			if maxi(absi(hole.x - c.x), absi(hole.y - c.y)) < HOLE_SPACING:
				spaced = false
		if spaced and not level.solid_enemy_at(c) and not boss.is_taken(c) and level.crack_floor(c, boss, CRACK_TIME):
			left -= 1


# --- El pequeño ---------------------------------------------------------------

func _think_small() -> void:
	if _dash_next:
		if _search_left <= 0.0:
			_search_left = SEARCH_EVERY
			if _try_dash():
				return
		if _dash_wait > DASH_PATIENCE:
			_dash_next = false
	elif _steps >= STALK_STEPS and _search_left <= 0.0:
		_search_left = SEARCH_EVERY
		if _try_leap():
			return
	_stalk()


func _try_dash() -> bool:
	var away := cube.roll_target() - cell
	var distance := absi(away.x) + absi(away.y)
	if (away.x != 0 and away.y != 0) or distance < DASH_RANGE.x or distance > DASH_RANGE.y:
		return false
	_dir = away.sign()
	var at := cell
	var steps := 0
	while steps < distance + DASH_OVERSHOOT and _free(at + _dir):
		at += _dir
		steps += 1
	# Con algo en medio no llegaría.
	if steps < distance:
		return false
	var time: float = _pace("dash")
	if not _can_dodge_all(_strikes_of(Move.DASH, at, time)):
		return false
	_move = Move.DASH
	_goal = at
	_warn_total = time
	Sfx.play("cube_aim", 0.03)
	_enter(State.WARN, time)
	return true


## Rueda una casilla, guardando las distancias. Si le toca dash, busca la fila
## o la columna del cubo.
func _stalk() -> void:
	var best := cell
	var best_score := INF
	var at := Vector2(cube.roll_target())
	for dir in DIRS:
		var c := cell + dir
		if not _free(c) or level.enemy_at(c) or Vector2(c).distance_to(at) < STALK_CLEARANCE \
				or Vector2(c).distance_to(at + Vector2(cube.heading) * 2.0) < STALK_CLEARANCE - 1.0:
			continue
		var off := (Vector2(c) - at).abs()
		var score := absf(off.length() - 5.0) + randf() * 0.8
		if _dash_next:
			score += minf(off.x, off.y) * 3.0
		if score < best_score:
			best_score = score
			best = c
	if best == cell:
		_enter(State.REST, 0.2)
		_steps += 1
		return
	_dir = best - cell
	_goal = best
	_enter(State.STALK, 0.0)
	_step_to(best)


func _step_to(next: Vector2i) -> void:
	_from = cell
	_to = next
	_t = 0.0
	level.solid_cells_changed()


func _slide(delta: float, time: float) -> void:
	_t = minf(_t + delta / time, 1.0)
	_place(Vector2(_from).lerp(Vector2(_to), _t))


func _arrive(at: Vector2i) -> void:
	cell = at
	_from = at
	_to = at
	_place(Vector2(at))


# --- Aspecto -----------------------------------------------------------------

## Cubo de luz dentro de ocho bloques negros, con un cuadrado de luz en cada
## cara. Todas las caras son iguales: al acabar de rodar vuelve a su postura.
func _build_visual() -> Node3D:
	if not _meshes.has(size):
		_meshes[size] = _make_mesh(float(size) * 0.98)
	var root := Node3D.new()
	_light = HydraHead._glow(OriginBoss.SLEEP_COLOR)
	_body = Node3D.new()
	root.add_child(_body)
	var mesh := MeshInstance3D.new()
	mesh.mesh = _meshes[size]
	mesh.set_surface_override_material(1, _light)
	_body.add_child(mesh)
	_mark_mat = OriginBoss.beam_material(Color(Biter.MARK_COLOR, 0.0))
	_mark = MeshInstance3D.new()
	_mark.mesh = OriginBoss.box_mesh()
	_mark.set_surface_override_material(0, _mark_mat)
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mark.top_level = true
	_mark.visible = false
	root.add_child(_mark)
	return root


static func _make_mesh(side: float) -> ArrayMesh:
	var box := OriginBoss.box_mesh()
	var parts := [[1, box, Vector3.ZERO, Vector3.ONE * side * 0.92]]
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				parts.append([0, box, Vector3(x, y, z) * side * 0.265, Vector3.ONE * side * 0.47])
	for axis in 3:
		for sign_of: float in [-1.0, 1.0]:
			var out := Vector3.ZERO
			out[axis] = sign_of
			var flat := Vector3.ONE - out.abs()
			parts.append([0, box, out * side * 0.485, flat * side * 0.44 + out.abs() * side * 0.05])
			parts.append([1, box, out * side * 0.492, flat * side * 0.30 + out.abs() * side * 0.05])
			parts.append([0, box, out * side * 0.499, flat * side * 0.18 + out.abs() * side * 0.05])
	return BlockMesh.merge(parts, [OriginBoss.dark_material(), null])


func _animate(delta: float) -> void:
	var half := size * 0.5
	var offset := Vector3(half - 0.5, 0, half - 0.5)
	var pose := Transform3D(Basis.IDENTITY, Vector3.UP * half)
	_squash = maxf(_squash - delta * 4.0, 0.0)
	match state:
		State.WARN:
			pose = _moving_pose(half)
		State.STALK:
			pose = _roll_pose(half, _t, _dir)
			# La posición ya avanza sola.
			pose.origin -= Vector3(_dir.x, 0, _dir.y) * _t
		State.DASH:
			var along := Vector3(absf(_dir.x), 0, absf(_dir.y))
			pose.basis = Basis.from_scale(Vector3.ONE + along * 0.35 - Vector3.UP * 0.15)
		State.STUCK:
			# Hundido y torcido; tira para soltarse.
			var pull := sin(_time * 9.0) * 0.03
			pose.origin.y -= size * 0.1
			pose.basis = Basis.from_euler(Vector3(0.07 + pull, 0, 0.09 - pull))
		State.LINK:
			# Se hincha y tiembla: está a punto de dividirse.
			var k := clampf(1.0 - _state_left / FirstCubeBoss.LINK_TOTAL, 0.0, 1.0)
			pose.basis = Basis.from_scale(Vector3.ONE * (1.0 + 0.14 * k))
			pose.origin += Vector3(sin(_time * 55.0) * 0.03 * k, half * 0.14 * k, cos(_time * 47.0) * 0.03 * k)
		State.HURT:
			var k := clampf(_state_left / HURT_TIME, 0.0, 1.0)
			pose.origin += Vector3(sin(_time * 70.0), 0, cos(_time * 61.0)) * 0.08 * k
	if _squash > 0.0:
		pose.basis = Basis.from_scale(Vector3(1.0 + 0.1 * _squash, 1.0 - 0.16 * _squash, 1.0 + 0.1 * _squash)) * pose.basis
		pose.origin.y -= half * 0.16 * _squash
	pose.origin += offset
	_body.transform = pose
	_body.visible = not (state == State.WARN and _move == Move.ARRIVE and _state_left > DROP_FALL)
	var color := OriginBoss.LIGHT_COLOR
	match state:
		State.WARN, State.LAND, State.DASH:
			color = HydraHead.ATTACK_COLOR
		State.STUCK, State.LINK:
			color = HydraHead.STUCK_COLOR
		State.HURT:
			color = Color.WHITE if _state_left > HURT_TIME * 0.6 else OriginBoss.LIGHT_COLOR
		_:
			if not boss.awake:
				color = OriginBoss.SLEEP_COLOR
	HydraHead._tint(_light, color, delta)
	_update_mark()


func _moving_pose(half: float) -> Transform3D:
	var pose := Transform3D(Basis.IDENTITY, Vector3.UP * half)
	var shake := Vector3(sin(_time * 55.0), 0, cos(_time * 47.0)) * 0.02 * size
	if _move == Move.ARRIVE:
		var left := clampf(_state_left / DROP_FALL, 0.0, 1.0)
		pose.origin.y += DROP_HEIGHT * (1.0 - (1.0 - left) * (1.0 - left))
		return pose
	if _move == Move.ROLL:
		if _state_left > ROLL_TIME:
			pose.origin += shake * 0.5
			return pose
		var k := clampf(1.0 - _state_left / ROLL_TIME, 0.0, 1.0)
		return _roll_pose(half, k * k, _dir)
	var fly := THROW_TIME if _move == Move.THROW else LEAP_TIME
	if _move == Move.DASH or _state_left > fly:
		# Se agacha antes de saltar.
		var k := clampf(1.0 - (_state_left - fly) / maxf(_warn_total - fly, 0.01), 0.0, 1.0)
		pose.basis = Basis.from_scale(Vector3(1.0 + 0.06 * k, 1.0 - 0.14 * k, 1.0 + 0.06 * k))
		pose.origin.y = half * (1.0 - 0.14 * k)
		pose.origin += shake
		return pose
	var k := clampf(1.0 - _state_left / fly, 0.0, 1.0)
	var at := _from_at.lerp(Vector2(_goal), smoothstep(0.0, 0.85, k))
	var away := at - board_position()
	pose.origin += Vector3(away.x, 0, away.y) + Vector3.UP * (2.2 + half) * sin(PI * pow(k, 0.8))
	pose.basis = Basis(Vector3(1, 0, 1).normalized(), TAU * k if _move == Move.THROW else 0.0)
	return pose


## Vuelca sobre la arista de abajo, como el cubo del jugador.
func _roll_pose(half: float, k: float, dir: Vector2i) -> Transform3D:
	var ahead := Vector3(dir.x, 0, dir.y)
	var turn := Basis(Vector3.UP.cross(ahead).normalized(), PI * 0.5 * k)
	var pivot := ahead * half
	return Transform3D(turn, pivot + turn * (Vector3.UP * half - pivot))


func _update_mark() -> void:
	_mark.visible = state == State.WARN or state == State.DASH
	if not _mark.visible:
		return
	var low := _goal
	var wide := Vector2.ONE * size
	if _move == Move.LEAP and size == 1:
		low -= Vector2i.ONE
		wide = Vector2.ONE * 3.0
	elif _move == Move.DASH:
		var first := cell + _dir if state == State.WARN else cell
		low = Vector2i(mini(first.x, _goal.x), mini(first.y, _goal.y))
		wide = Vector2((_goal - first).abs()) + Vector2.ONE
	var k := 1.0 if state == State.DASH else clampf(1.0 - _state_left / _warn_total, 0.0, 1.0)
	var middle := Vector2(low) + (wide - Vector2.ONE) * 0.5
	var shown := (wide - Vector2.ONE * 0.08) * (lerpf(0.7, 1.0, k) if _move != Move.DASH else 1.0)
	_mark.global_transform = level.global_transform * Transform3D(Basis.from_scale(Vector3(shown.x, 0.01, shown.y)),
		Vector3(middle.x, Biter.MARK_HEIGHT, middle.y) * Level.CELL_SIZE)
	_mark_mat.albedo_color.a = lerpf(0.4, 0.8, k)
