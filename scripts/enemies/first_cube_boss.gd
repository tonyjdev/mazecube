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
## - Rayo entre dos cubos pequeños: se quedan quietos y en amarillo, la línea
##   entre ellos se pone roja LINK_WARN segundos y después la recorre un rayo
##   que mata durante LINK_TIME. Golpear a uno de los dos lo corta. Si acaba
##   entero y hay menos de MAX_SMALL, uno se divide y el jefe recupera las vidas
##   del nuevo, MAX_SPLITS veces por combate como mucho.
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
## Rayo entre dos cubos pequeños: aviso, duración, descanso, distancia entre
## ellos, segundos que se esperan el uno al otro y cada cuánto suena.
const LINK_WARN := 1.4
const LINK_TIME := 1.8
const LINK_TOTAL := LINK_WARN + LINK_TIME
const LINK_EVERY := Vector2(4.0, 7.0)
const LINK_RANGE := Vector2(3.0, 11.0)
const LINK_PATIENCE := 1.5
const LINK_RETRY := 0.12
## Descanso si no han podido unirse.
const LINK_REST := 0.8
const LINK_HUM := 0.6
const LINK_HIT := 0.6
const LINK_DODGE := 0.8
const MAX_SMALL := 4
const MAX_SPLITS := 3
const HEAD_RANGE := Vector2(3.0, 5.5)

var pieces: Array[FirstCubePiece] = []
var awake := false
## No está en la sala: cae del techo al despertar.
var arrives := false
var heads: Array[FloorHead] = []

var _wake_left := WAKE_TIME
## Cubos que se unen (dos o ninguno), si ya lo están y lo que queda.
var _pair: Array[FirstCubePiece] = []
var _linked := false
var _link_left := 0.0
var _link_wait := LINK_EVERY.x
var _link_cells: Array[Vector2i] = []
var _call_left := 0.0
var _try_left := 0.0
var _hum_left := 0.0
var _splits := 0
var _bolt: ArcBolt
var _link_mark: MeshInstance3D
var _link_mark_mat: StandardMaterial3D
var _last_at := Vector2.ZERO
var _head_left := HEAD_RESTS[0].y


func _init() -> void:
	super()
	lethal = false


func setup(target_level: Level, start: Vector2i) -> void:
	super(target_level, start)
	_last_at = Vector2(start)
	# Los rayos van en coordenadas del tablero.
	_bolt = ArcBolt.new()
	_bolt.position = -position
	add_child(_bolt)
	_link_mark_mat = OriginBoss.beam_material(Color(Biter.MARK_COLOR, 0.0))
	_link_mark = MeshInstance3D.new()
	_link_mark.material_override = _link_mark_mat
	_link_mark.position = -position + Vector3.UP * Biter.MARK_HEIGHT
	_link_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_link_mark.visible = false
	add_child(_link_mark)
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
	_end_link()
	_link_wait = LINK_REST
	_wake_left = WAKE_TIME
	waves.scare()


func _on_defeated() -> void:
	_end_link()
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
		_update_link(delta)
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
	if _pair.has(piece):
		_end_link()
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


# --- Rayo entre dos cubos ------------------------------------------------------

func _update_link(delta: float) -> void:
	if _linked:
		_run_link(delta)
		return
	_link_wait -= delta
	if _link_wait > 0.0 or not is_fighting():
		return
	if _pair.is_empty():
		_call_pair()
		return
	_call_left -= delta
	_try_left -= delta
	if _try_left <= 0.0:
		_try_left = LINK_RETRY
		if _start_link():
			return
	if _call_left <= 0.0:
		_end_link()
		_link_wait = LINK_REST


## Elige dos cubos pequeños que no estén atacando, los más lejanos al cubo: hay
## que ir a por ellos. Esperan a estar los dos quietos.
func _call_pair() -> void:
	var free: Array[FirstCubePiece] = []
	for piece in pieces:
		if piece.size == 1 and (piece.state == FirstCubePiece.State.REST or piece.state == FirstCubePiece.State.STALK):
			free.append(piece)
	var best := -INF
	for i in free.size():
		for j in i:
			var away := Vector2(free[i].goal()).distance_to(Vector2(free[j].goal()))
			var near := minf(free[i].center().distance_to(cube_position()), free[j].center().distance_to(cube_position()))
			if away >= LINK_RANGE.x and away <= LINK_RANGE.y and near > best:
				best = near
				_pair = [free[i], free[j]]
	if _pair.is_empty():
		_link_wait = 0.5
		return
	for piece in _pair:
		piece.called = true
	_call_left = LINK_PATIENCE
	_try_left = 0.0


func _start_link() -> bool:
	for piece in _pair:
		if piece.state != FirstCubePiece.State.REST:
			return false
	var cells := _cells_between(_pair[0].cell, _pair[1].cell)
	for c in cells:
		if not in_territory(c) or not level.is_terrain_walkable(c) or level.solid_enemy_at(c):
			return false
	# Basta con poder apartarse cuando empieza: después el rayo está a la vista y
	# no se mueve.
	if not _can_dodge_all(_link_strikes(cells, LINK_WARN, LINK_WARN + LINK_DODGE)):
		return false
	_link_cells = cells
	_link_left = LINK_TOTAL
	_hum_left = 0.0
	_linked = true
	for piece in _pair:
		piece.link(LINK_TOTAL)
	_link_mark.mesh = ArcBolt.tiles_mesh(cells, Vector2.ZERO)
	_link_mark.visible = true
	Sfx.play("arc_warn", 0.03, 0.0, 0.8)
	return true


func _run_link(delta: float) -> void:
	_link_left -= delta
	var a := _bolt_end(_pair[0])
	var b := _bolt_end(_pair[1])
	if _link_left > LINK_TIME:
		# Los dos extremos se van acercando.
		var k := 1.0 - (_link_left - LINK_TIME) / LINK_WARN
		_link_mark_mat.albedo_color.a = lerpf(0.35, 0.8, k)
		_bolt.show_lines([[a, a.lerp(b, 0.42 * k)], [b, b.lerp(a, 0.42 * k)]], 0.022)
	else:
		_bolt.show_lines([[a, b]], 0.07)
		_hum_left -= delta
		if _hum_left <= 0.0:
			Sfx.play("arc", 0.06, 0.0 if _link_left > LINK_TIME - 0.1 else -5.0)
			_hum_left = LINK_HUM
	_bolt.animate(delta)
	if _link_left > 0.0:
		return
	var parent: FirstCubePiece = _pair.pick_random()
	_end_link()
	if _splits < MAX_SPLITS and _left() < MAX_SMALL:
		_split(parent)


## El rayo ha acabado entero: de `parent` sale un cubo nuevo.
func _split(parent: FirstCubePiece) -> void:
	_splits += 1
	Sfx.play("cube_split", 0.04, 1.0, 1.15)
	_throw_piece(1, parent.center())
	lives = mini(lives + HITS[1], LIVES)
	level.boss_healed.emit(lives)


## Deja de unir a los dos cubos, estén ya unidos o solo llamados.
func _end_link() -> void:
	for piece in _pair:
		piece.unlink()
	_pair.clear()
	_linked = false
	_link_wait = randf_range(LINK_EVERY.x, LINK_EVERY.y)
	_bolt.stop()
	_link_mark.visible = false


func _bolt_end(piece: FirstCubePiece) -> Vector3:
	return Vector3(piece.cell.x, 0.5, piece.cell.y) * Level.CELL_SIZE


## Casillas que toca la línea entre `a` y `b`, sin contarlas a ellas.
static func _cells_between(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x in range(mini(a.x, b.x) - 1, maxi(a.x, b.x) + 2):
		for y in range(mini(a.y, b.y) - 1, maxi(a.y, b.y) + 2):
			var c := Vector2i(x, y)
			if c != a and c != b and Geometry2D.get_closest_point_to_segment(Vector2(c), Vector2(a), Vector2(b)) \
					.distance_to(Vector2(c)) < LINK_HIT:
				cells.append(c)
	return cells


## El rayo dura: cuenta como varios golpes seguidos, de `from` a `to` segundos.
static func _link_strikes(cells: Array[Vector2i], from: float, to: float) -> Array[Vector3]:
	var strikes: Array[Vector3] = []
	var time := maxf(from, 0.0)
	while true:
		for c in cells:
			strikes.append(Vector3(c.x, c.y, time))
		if time >= to:
			return strikes
		time = minf(time + 0.8, to)
	return strikes


func pending_strikes() -> Array[Vector3]:
	if not _linked:
		return []
	return _link_strikes(_link_cells, _link_left - LINK_TIME, maxf(_link_left, 0.0))


func touches_cube(cube_pos: Vector2) -> bool:
	if not _linked or _link_left > LINK_TIME:
		return false
	for c in _link_cells:
		if Vector2(c).distance_to(cube_pos) < LINK_HIT:
			return true
	return false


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
