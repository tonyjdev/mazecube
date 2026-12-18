class_name FirstCubeBoss
extends Boss
## El Primer Cubo, último jefe (ver docs/jefe_primer_cubo.md). Este nodo solo
## lleva el combate: los que ruedan son sus trozos (FirstCubePiece).
##
## - Duerme hasta WAKE_TIME segundos después de que el cubo entre en su zona.
## - Empieza siendo un cubo de 3×3. Roto, se parte en dos de 2×2, y cada uno de
##   ellos en otros dos de 1×1: al final son cuatro. Cada golpe a cualquiera
##   quita una vida. Cuantos menos quedan, más rápidos son (rage).
## - Perseguidores por las paredes (ver BossWaves), que no huyen con los golpes,
##   y cabezas de hidra por el suelo (FloorHead). Por cada cubo pequeño
##   destruido salen más y más seguidos (_stage), para que no se haga más
##   fácil cuantos menos queden.
## - Al morir el cubo, los trozos se quedan quietos y conservan sus golpes.

const HITS := {3: 3, 2: 2, 1: 2}
## Los del grande, los de los dos medianos y los de los cuatro pequeños.
const LIVES := 3 + 2 * 2 + 4 * 2
const WAKE_TIME := 2.0
## Al partirse, los trozos caen al menos a esta distancia del cubo.
const SPLIT_CLEARANCE := 4.0
## Perseguidores a la vez, con cuántos fuera sale la siguiente oleada, descanso
## entre ellas, cabezas de hidra a la vez y segundos entre una y otra: con el
## grande, con los medianos y con 0, 1, 2 y 3 cubos pequeños destruidos.
const MINIONS: Array[int] = [2, 3, 3, 4, 5, 6]
const OVERLAP: Array[int] = [0, 0, 0, 1, 2, 3]
const WAVE_RESTS: Array[Vector2] = [Vector2(2.0, 4.0), Vector2(1.5, 3.5), Vector2(1.5, 3.5), Vector2(1.2, 2.5),
	Vector2(0.8, 1.8), Vector2(0.4, 1.0)]
const HEADS: Array[int] = [1, 1, 1, 2, 2, 3]
const HEAD_RESTS: Array[Vector2] = [Vector2(4.0, 7.0), Vector2(4.0, 7.0), Vector2(4.0, 7.0), Vector2(3.0, 5.0),
	Vector2(2.0, 4.0), Vector2(1.5, 3.0)]
const HEAD_RANGE := Vector2(3.0, 5.5)

var pieces: Array[FirstCubePiece] = []
var awake := false
## No está en la sala: cae del techo al despertar.
var arrives := false
var heads: Array[FloorHead] = []

var _wake_left := WAKE_TIME
var _last_at := Vector2.ZERO
var _head_left := HEAD_RESTS[0].y


func _init() -> void:
	super()
	lethal = false


func setup(target_level: Level, start: Vector2i) -> void:
	super(target_level, start)
	_last_at = Vector2(start)
	var piece := _add_piece(3, start - Vector2i.ONE)
	if arrives:
		piece.wait_above()


func max_lives() -> int:
	return LIVES


## Cubos que quedan por romper, contando los que saldrán de los grandes.
func _left() -> int:
	var count := 0
	for piece in pieces:
		count += [0, 1, 2, 4][piece.size]
	return count


## Los últimos van más deprisa.
func rage() -> float:
	return [1.0, 0.82, 0.88, 0.94, 1.0][clampi(_left(), 0, 4)]


## Columna de MINIONS, HEADS…: sube cada vez que se destruye un cubo pequeño.
func _stage() -> int:
	for piece in pieces:
		if piece.size == 3:
			return 0
	var left := _left()
	return 1 if left == 4 and pieces.size() < 4 else 2 + clampi(4 - left, 0, 3)


func wave_sizes() -> Array[int]:
	return [MINIONS[_stage()]]


func wave_overlap() -> int:
	return OVERLAP[_stage()]


func wave_rest() -> Vector2:
	return WAVE_RESTS[_stage()]


func make_minion() -> BossMinion:
	return OriginMinion.new()


func hits_scare_minions() -> bool:
	return false


func _max_heads() -> int:
	return HEADS[_stage()]


func is_shown() -> bool:
	return pieces.is_empty() or not pieces[0].is_above()


func is_fighting() -> bool:
	return awake and _sees_cube()


func occupies(_at: Vector2i) -> bool:
	return false


func solid_cells() -> Array[Vector2i]:
	return []


func reward_position() -> Vector2:
	return _last_at


func on_cube_died() -> void:
	awake = false
	_wake_left = WAKE_TIME
	waves.scare()


func _on_defeated() -> void:
	for head in heads:
		level.remove_enemy(head)
	heads.clear()


func head_gone(head: FloorHead) -> void:
	heads.erase(head)
	level.remove_enemy(head)


func _process(delta: float) -> void:
	if level == null or level.are_enemies_frozen():
		return
	if awake:
		_head_left -= delta
		if _head_left <= 0.0 and is_fighting() and heads.size() < _max_heads():
			var rest := HEAD_RESTS[_stage()]
			_head_left = randf_range(rest.x, rest.y)
			_raise_head()
		return
	_wake_left = _wake_left - delta if _sees_cube() else WAKE_TIME
	if _wake_left <= 0.0:
		# Espera si no diera tiempo a apartarse.
		if pieces[0].is_above() and not pieces[0].arrive():
			return
		level.boss_arrived.emit()
		awake = true
		Sfx.play("cube_wake", 0.0, 1.0)


## Han golpeado un trozo clavado.
func piece_hit(piece: FirstCubePiece) -> void:
	_last_at = piece.center()
	level.boss_crashed.emit(piece.cell)
	if piece.hits > 0:
		Sfx.play("cube_hurt", 0.04, 1.0, 0.85 + 0.12 * (3 - piece.size))
		_lose_life()
		return
	Sfx.play("cube_split", 0.04, 1.0, 0.85 + 0.15 * (3 - piece.size))
	piece.shatter()
	pieces.erase(piece)
	level.remove_enemy(piece)
	if piece.size == 3:
		for i in 2:
			_throw_piece(2, piece.center())
	elif piece.size == 2:
		for i in 2:
			_throw_piece(1, piece.center())
	_lose_life()


func _add_piece(size: int, at: Vector2i) -> FirstCubePiece:
	var piece := FirstCubePiece.new()
	piece.boss = self
	piece.size = size
	piece.hits = HITS[size]
	level.add_enemy(piece, at)
	pieces.append(piece)
	return piece


## Una cabeza de hidra sale del suelo, cerca del cubo pero no en su camino.
func _raise_head() -> void:
	var at := Vector2(cube.roll_target())
	var options: Array[Vector2i] = []
	for x in range(area.position.x, area.end.x):
		for y in range(area.position.y, area.end.y):
			var c := Vector2i(x, y)
			var away := Vector2(c) - at
			if away.length() >= HEAD_RANGE.x and away.length() <= HEAD_RANGE.y and away.x != 0.0 and away.y != 0.0 \
					and in_territory(c) and level.is_walkable(c) and not level.has_hole(c) and not is_taken(c) \
					and not waves.is_front(c) and not level.enemy_at(c):
				options.append(c)
	if options.is_empty():
		return
	var head := FloorHead.new()
	head.master = self
	level.add_enemy(head, options.pick_random())
	head.wake()
	heads.append(head)


## Saca un trozo de `from`, que cae lejos del cubo y de los demás.
func _throw_piece(size: int, from: Vector2) -> void:
	var spots: Array[Vector2i] = []
	var far: Array[Vector2i] = []
	for x in range(area.position.x, area.end.x):
		for y in range(area.position.y, area.end.y):
			var at := Vector2i(x, y)
			var middle := Vector2(at) + Vector2.ONE * (size - 1) * 0.5
			var free := true
			for c in FirstCubePiece.footprint(at, size):
				if not in_territory(c) or not level.is_walkable(c) or level.has_hole(c) or is_taken(c):
					free = false
					break
			if free:
				spots.append(at)
				if middle.distance_to(cube_position()) >= SPLIT_CLEARANCE and middle.distance_to(from) < 7.0:
					far.append(at)
	var options := far if not far.is_empty() else spots
	if options.is_empty():
		push_warning("El Primer Cubo no tiene dónde caer")
		options = [_home]
	# `from` es el centro del trozo roto y la posición, la de su esquina.
	_add_piece(size, options.pick_random()).throw_from(from - Vector2.ONE * (size - 1) * 0.5)


## Donde está o va a caer otro trozo.
func is_taken(target: Vector2i) -> bool:
	for piece in pieces:
		if FirstCubePiece.footprint(piece.cell, piece.size).has(target) \
				or FirstCubePiece.footprint(piece.goal(), piece.size).has(target):
			return true
	return false
