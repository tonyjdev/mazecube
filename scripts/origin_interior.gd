class_name OriginInterior
extends Node3D
## El interior de El Origen (ver docs/jefe_origen.md): lo que pasa en el último
## nivel además del combate con El Primer Cubo. Lo crea Level con el campo
## "interior" del nivel:
##
## - "dark", color del tablero sin luz, y "lights", sus focos: [casilla, radio,
##   color, muro de la lámpara (opcional)]. La luz va en el color de los vértices
##   del terreno (ver shade), así que no cuesta nada al pintar.
## - "zones": [{"area": Rect2i, "waves": [[tipo, ...], ...]}]. Las oleadas caen
##   del techo según avanza el cubo, o cada WAVE_PATIENCE segundos si se
##   entretiene, siempre por delante de él: entre el cubo y la sala del jefe. Los enemigos no salen de su zona ni pisan junto a sus
##   entradas: los pasillos son seguros. Al morir el cubo desaparecen y la zona
##   empieza de nuevo, salvo que ya se haya llegado a la siguiente casilla de
##   inicio.
## - "door": [grupo de barrotes, casilla]: al pasar el cubo por la casilla se
##   cierran detrás.
## - "escape": {"from": casilla de inicio de la huida, "heading": rumbo,
##   "guides": casillas de las luces que enseñan el camino, "cut": Rect2i de lo
##   que queda atrás y casilla con la que se hunde}. Empieza al caer el jefe: el
##   suelo se hunde desde lo más lejano a la meta (ver _update_escape). Si el
##   cubo cae, se repite solo la huida.

const WAVE_PATIENCE := 9.0
const MAX_MINIONS := 9
const SPAWN_GAP := 0.45
const SPAWN_RANGE := Vector2(5.0, 11.0)
## Casillas de camino que le sacan al cubo, como mínimo, al caer.
const SPAWN_AHEAD := 4
## Los que se quedan así de atrás desaparecen si hacen falta otros delante.
const LEFT_BEHIND := 7
const DROP_HEIGHT := 7.0
const EXIT_STEPS := 2
## Huida: segundos por casilla a los que avanza el derrumbe (el cubo tarda
## 0,40), segundos antes de empezar, casillas de ventaja al repetirla y a
## cuántas del cubo se queda como mucho.
const PACE := 0.45
const ESCAPE_DELAY := 2.5
const HEAD_START := 5.0
const MAX_LEAD := 13.0
## Casillas antes del derrumbe que ya tiemblan, y lo que tarda en caer una.
const SHAKE_CELLS := 2.5
const FALL_TIME := 0.8
## Las baldosas que caen solo se ven a esta distancia del cubo.
const SLAB_RANGE := 16.0
const MAX_SLABS := 220
const LIGHTS_OUT := 0.5
const GUIDE_COLOR := Color(0.25, 1.0, 0.55)
const LAMP_SIZE := Vector3(0.34, 0.12, 0.34)

var level: Level
var settings := {}
var minions: Array[Enemy] = []
var escaping := false
## Distancia a la meta por la que va el derrumbe: lo que está más lejos ha caído.
var front := INF

## casilla -> zona (solo las que pueden pisar los enemigos).
var _allowed := {}
## casilla -> pasos que faltan hasta la puerta de la sala del jefe.
var _way := {}
## Por zona: oleadas soltadas, tiempo desde la última y si ya está superada.
var _zones: Array[Dictionary] = []
var _queue: Array = []
var _spawn_left := 0.0
var _delay := 0.0
## casilla -> distancia a la meta con la que se hunde.
var _order := {}
var _pending: Array[Vector2i] = []
var _falling := {}
var _pits: MultiMesh
var _slabs: MultiMesh
var _lamps: Node3D
var _rumble_left := 0.0
var _time := 0.0


func setup(target: Level) -> void:
	level = target
	for zone: Dictionary in settings["zones"]:
		_zones.append({"fired": 0, "waited": 0.0, "done": false})
		_find_allowed(zone["area"], _zones.size() - 1)
	_measure_way()
	_build_lamps()
	level.checkpoint_activated.connect(_on_checkpoint)


## Luz que recibe un punto del tablero (en casillas).
static func shade(data: Dictionary, at: Vector2) -> Color:
	var sum: Color = data["dark"]
	for light: Array in data["lights"]:
		var k := 1.0 - Vector2(light[0]).distance_to(at) / float(light[1])
		if k > 0.0:
			sum += (light[2] as Color) * (k * k * (3.0 - 2.0 * k))
	return Color(minf(sum.r, 1.0), minf(sum.g, 1.0), minf(sum.b, 1.0))


## Los enemigos de las oleadas pueden pisar `cell`.
func allows(cell: Vector2i) -> bool:
	return _allowed.has(cell)


func on_cube_died() -> void:
	_clear_minions()
	if escaping:
		return
	for zone in _zones:
		if not zone["done"]:
			zone["fired"] = 0
			zone["waited"] = 0.0


func _on_checkpoint(_cell: Vector2i) -> void:
	for zone in _zones:
		if zone["fired"] > 0:
			zone["done"] = true
	_queue.clear()


func _find_allowed(area: Rect2i, index: int) -> void:
	var near := {}
	var border: Array[Vector2i] = []
	for x in range(area.position.x, area.end.x):
		for y in range(area.position.y, area.end.y):
			var c := Vector2i(x, y)
			if not level.is_terrain_walkable(c):
				continue
			_allowed[c] = index
			for dir in Enemy.DIRS:
				if not area.has_point(c + dir) and level.is_terrain_walkable(c + dir):
					border.append(c)
	for c in border:
		near[c] = 0
	while not border.is_empty():
		var c: Vector2i = border.pop_front()
		_allowed.erase(c)
		if near[c] >= EXIT_STEPS:
			continue
		for dir in Enemy.DIRS:
			if area.has_point(c + dir) and level.is_terrain_walkable(c + dir) and not near.has(c + dir):
				near[c + dir] = near[c] + 1
				border.append(c + dir)


func _measure_way() -> void:
	var open: Array[Vector2i] = [settings["door"][1]]
	_way = {open[0]: 0}
	var i := 0
	while i < open.size():
		var c := open[i]
		i += 1
		for dir in Enemy.DIRS:
			if not _way.has(c + dir) and level.is_terrain_walkable(c + dir):
				_way[c + dir] = _way[c] + 1
				open.append(c + dir)


func _process(delta: float) -> void:
	_time += delta
	if level.cube == null or level.are_enemies_frozen():
		return
	if escaping:
		_update_escape(delta)
	elif level.boss == null:
		_start_escape()
	elif level.cube.is_alive() and not level.cube.is_appearing():
		_update_waves(delta)
		_update_door()


# --- Oleadas -------------------------------------------------------------------

func _update_waves(delta: float) -> void:
	minions.assign(minions.filter(func(m: Variant) -> bool: return is_instance_valid(m) and m.level != null \
		and not m.is_queued_for_deletion()))
	var at := level.cube.cell
	for i in _zones.size():
		var area: Rect2i = settings["zones"][i]["area"]
		var waves: Array = settings["zones"][i]["waves"]
		var zone := _zones[i]
		if zone["done"] or not area.has_point(at):
			continue
		zone["waited"] += delta
		var fired: int = zone["fired"]
		if fired >= waves.size():
			continue
		var progress := float(at.x - area.position.x) / area.size.x
		if fired == 0:
			# Los de la zona anterior se quedan atrás.
			_clear_minions()
		# La última sale con sitio de sobra por delante.
		if fired == 0 or progress >= float(fired) / (waves.size() + 1) or zone["waited"] >= WAVE_PATIENCE:
			zone["fired"] += 1
			zone["waited"] = 0.0
			for kind: String in waves[fired]:
				_queue.append([kind, i])
	_spawn_left -= delta
	if not _queue.is_empty() and _spawn_left <= 0.0 and (minions.size() < MAX_MINIONS or _drop_left_behind()):
		if _spawn(_queue[0][0], _queue[0][1]):
			_queue.pop_front()
			_spawn_left = SPAWN_GAP


## Quita al que más atrás se ha quedado. Devuelve si había alguno.
func _drop_left_behind() -> bool:
	var last: Enemy = null
	var worst: int = _way.get(level.cube.cell, 0) + LEFT_BEHIND
	for minion in minions:
		if _way.get(minion.cell, 0) >= worst:
			worst = _way[minion.cell]
			last = minion
	if last == null:
		return false
	minions.erase(last)
	level.remove_enemy(last)
	return true


func _spawn(kind: String, zone: int) -> bool:
	var at := Vector2(level.cube.roll_target())
	var ahead := at + Vector2(level.cube.heading) * 2.0
	var most: int = _way.get(level.cube.roll_target(), 0) - SPAWN_AHEAD
	var options: Array[Vector2i] = []
	for c: Vector2i in _allowed:
		var away := Vector2(c).distance_to(at)
		if _allowed[c] == zone and _way.get(c, INF) <= most and away >= SPAWN_RANGE.x and away <= SPAWN_RANGE.y \
				and Vector2(c).distance_to(ahead) >= SPAWN_RANGE.x - 1.0 \
				and level.enemy_can_pass(c) and not level.enemy_at(c):
			options.append(c)
	if options.is_empty():
		return false
	var minion := OriginBoss.make_enemy(kind)
	level.add_enemy(minion, options.pick_random())
	minion.start_dropping(DROP_HEIGHT)
	minions.append(minion)
	Sfx.play("origin_spawn", 0.06)
	return true


func _clear_minions() -> void:
	_queue.clear()
	for minion: Variant in minions:
		if is_instance_valid(minion) and minion.level != null and not minion.is_queued_for_deletion():
			level.remove_enemy(minion)
	minions.clear()


func _update_door() -> void:
	var door: Array = settings["door"]
	if level.cube.cell == door[1] and level.set_bars(door[0], false):
		_clear_minions()
		Sfx.play("origin_door", 0.0, 2.0)
		level.boss_crashed.emit(door[1])


# --- Huida ---------------------------------------------------------------------

func _start_escape() -> void:
	var escape: Dictionary = settings["escape"]
	escaping = true
	_clear_minions()
	_measure()
	_build_collapse()
	_lamps.visible = false
	_build_guides()
	level.lock_respawn(escape["from"], escape["heading"])
	level.rumbling = true
	level.lights_changed.emit(LIGHTS_OUT)
	Sfx.play("escape_alarm", 0.0, 1.0)
	_delay = ESCAPE_DELAY
	front = INF
	for c: Vector2i in _order:
		front = _order[c] if front == INF else maxf(front, _order[c])


## Distancia a la meta de cada casilla. Lo que está en "cut" (las zonas de la
## entrada) se hunde a la vez que su casilla de paso: no vale esconderse allí.
func _measure() -> void:
	var open: Array[Vector2i] = [level.goal_cell]
	_order = {level.goal_cell: 0.0}
	while not open.is_empty():
		var c: Vector2i = open.pop_front()
		for dir in Enemy.DIRS:
			if not _order.has(c + dir) and (level.is_terrain_walkable(c + dir) or level.has_hole(c + dir)):
				_order[c + dir] = _order[c] + 1.0
				open.append(c + dir)
	var cut: Array = settings["escape"]["cut"]
	for c: Vector2i in _order:
		if (cut[0] as Rect2i).has_point(c):
			_order[c] = _order[cut[1]]
	_order.erase(level.goal_cell)
	_pending.assign(_order.keys())
	_pending.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _order[a] < _order[b])


func fall_time(cell: Vector2i) -> float:
	return maxf(_delay, 0.0) + (front - _order[cell]) * PACE if _order.has(cell) else INF


func _update_escape(delta: float) -> void:
	var cube := level.cube
	if cube.is_finished:
		if level.rumbling:
			level.rumbling = false
		return
	_rumble_left -= delta
	if _rumble_left <= 0.0:
		_rumble_left = OriginBoss.RUMBLE_EVERY
		Sfx.play("origin_rumble", 0.04)
	if cube.is_alive() and not cube.is_appearing():
		_delay -= delta
		if _delay <= 0.0:
			front -= delta / PACE
			front = minf(front, _order.get(cube.cell, 0.0) + MAX_LEAD)
			while not _pending.is_empty() and _order[_pending[-1]] > front:
				_collapse(_pending.pop_back(), true)
	_update_slabs(delta)


func _collapse(cell: Vector2i, animated: bool) -> void:
	_pits.set_instance_transform(_pits.visible_instance_count, Transform3D(Basis.IDENTITY,
		Vector3(cell.x, 0.004, cell.y) * Level.CELL_SIZE))
	_pits.visible_instance_count += 1
	if animated and Vector2(cell).distance_to(Vector2(level.cube.cell)) < SLAB_RANGE and _falling.size() < MAX_SLABS:
		_falling[cell] = 0.0
		if randf() < 0.25:
			Sfx.play("collapse", 0.2, -8.0)
	level.collapse_cell(cell)


## El cubo ha caído: el suelo vuelve a estar como al empezar la huida desde la
## casilla de inicio, con el derrumbe a HEAD_START casillas.
func restart_escape() -> void:
	level.restore_collapsed()
	_falling.clear()
	_slabs.visible_instance_count = 0
	_pits.visible_instance_count = 0
	_pending.assign(_order.keys())
	_pending.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _order[a] < _order[b])
	front = _order[settings["escape"]["from"]] + HEAD_START
	_delay = 0.0
	while _order[_pending[-1]] > front:
		_collapse(_pending.pop_back(), false)


## Baldosas que tiemblan y que caen, todas en una malla.
func _update_slabs(delta: float) -> void:
	var count := 0
	var at := Vector2(level.cube.cell)
	for i in range(_pending.size() - 1, -1, -1):
		var c := _pending[i]
		if _order[c] < front - SHAKE_CELLS or count >= MAX_SLABS:
			break
		if Vector2(c).distance_to(at) > SLAB_RANGE:
			continue
		var k := clampf(1.0 - (front - _order[c]) / SHAKE_CELLS, 0.0, 1.0)
		var shake := Vector3(sin(_time * 60.0 + c.x), 0, cos(_time * 53.0 + c.y)) * 0.03 * k
		_slabs.set_instance_transform(count, Transform3D(Basis.IDENTITY, Vector3(c.x, -0.045, c.y) + shake))
		_slabs.set_instance_color(count, Color(0.2, 0.19, 0.26).lerp(Color(1.0, 0.18, 0.12), k))
		count += 1
	for c: Vector2i in _falling.keys():
		_falling[c] += delta
		var t: float = _falling[c]
		if t >= FALL_TIME:
			_falling.erase(c)
			continue
		if count >= MAX_SLABS:
			continue
		var k := t / FALL_TIME
		# El pozo es un dibujo en el suelo: en lugar de hundirse, encoge.
		var turn := Basis.from_euler(Vector3(k * 1.2, k * float(posmod(c.x * 7 + c.y * 3, 5) - 2), k))
		_slabs.set_instance_transform(count, Transform3D(turn.scaled(Vector3.ONE * (1.0 - k)),
			Vector3(c.x, 0.06 * (1.0 - k), c.y)))
		_slabs.set_instance_color(count, Color(1.0, 0.18, 0.12).lerp(Color(0.1, 0.08, 0.12), k))
		count += 1
	_slabs.visible_instance_count = count


# --- Aspecto ---------------------------------------------------------------------

func _build_lamps() -> void:
	_lamps = Node3D.new()
	add_child(_lamps)
	## color -> casillas de muro
	var groups := {}
	for light: Array in settings["lights"]:
		if light.size() > 3:
			if not groups.has(light[2]):
				groups[light[2]] = []
			groups[light[2]].append(light[3])
	for color: Color in groups:
		var parts := []
		for c: Vector2i in groups[color]:
			parts.append([0, OriginBoss.box_mesh(), Vector3(c.x, Level.WALL_HEIGHT + 0.06, c.y), LAMP_SIZE])
		_lamps.add_child(_mesh(parts, HydraHead._glow(color)))


## Luces verdes que enseñan el camino durante la huida: en el suelo, bajas.
func _build_guides() -> void:
	var parts := []
	for c: Vector2i in settings["escape"]["guides"]:
		parts.append([0, OriginBoss.box_mesh(), Vector3(c.x, Level.WALL_HEIGHT + 0.08, c.y), LAMP_SIZE * 1.4])
	add_child(_mesh(parts, HydraHead._glow(GUIDE_COLOR)))


func _mesh(parts: Array, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = BlockMesh.merge(parts, [material])
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _build_collapse() -> void:
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color(0.02, 0.01, 0.03)
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE * Level.CELL_SIZE
	quad.material = black
	_pits = _multimesh(quad, _order.size(), false)
	var slab := BoxMesh.new()
	slab.size = Vector3(0.96, 0.1, 0.96)
	var stone := StandardMaterial3D.new()
	stone.vertex_color_use_as_albedo = true
	stone.roughness = 0.9
	slab.material = stone
	_slabs = _multimesh(slab, MAX_SLABS, true)


func _multimesh(mesh: Mesh, count: int, colors: bool) -> MultiMesh:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = colors
	multimesh.mesh = mesh
	multimesh.instance_count = count
	multimesh.visible_instance_count = 0
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Se van llenando: sin esto, la caja con la que se descarta se queda vieja.
	var grid := level.get_grid_size()
	instance.custom_aabb = AABB(Vector3(0, -2, 0), Vector3(grid.x, 4, grid.y) * Level.CELL_SIZE)
	add_child(instance)
	return multimesh
