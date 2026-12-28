class_name OriginTower
extends Enemy
## Torre de energía de El Origen (ver OriginBoss): lo mantiene en el aire. Es
## un obstáculo inofensivo que se rompe con HITS choques de frente, un anillo
## por golpe (también vale un dash o un pisotón). Tras cada golpe se protege
## SHIELD_TIME segundos con un escudo azul y se comporta como un muro.
##
## Descargas: con el jefe despierto y el cubo a menos de ARC_NEAR casillas,
## salen rayos de su centro en varias direcciones (rectas y diagonales) hasta
## ARC_REACH casillas o el primer muro. Antes, ARC_WARN segundos, esas casillas se
## ponen rojas. Nunca si no se pueden esquivar con un giro. Golpear la torre
## corta la descarga.

const HITS := 3
const HEIGHT := 1.75
const SHIELD_TIME := 6.0
const SHIELD_COLOR := Color(0.25, 0.75, 1.0)
const LIGHT_COLOR := Color(1.0, 0.16, 0.80)
const HURT_TIME := 0.5
const HURT_SHAKE := 0.07
const CABLE_WIDTH := 0.06
## Descargas, según las torres rotas: aviso, direcciones y descanso.
const ARC_WARN: Array[float] = [1.6, 1.5, 1.4, 1.3]
const ARC_COUNT: Array[int] = [2, 3, 3, 4]
const ARC_RESTS: Array[Vector2] = [Vector2(4.0, 6.0), Vector2(3.5, 5.5), Vector2(3.0, 5.0), Vector2(2.5, 4.5)]
const ARC_TIME := 0.4
const ARC_NEAR := 7.0
const ARC_REACH := 4
const ARC_HIT := 0.6
## Cada cuánto vuelve a buscar una descarga que se pueda esquivar.
const ARC_RETRY := 0.4
const ARC_HEIGHT := 0.75
const ARC_DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1),
	Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1)]

enum Arc { REST, WARN, STRIKE }

var boss: OriginBoss
var hits := HITS

var _time := 0.0
var _hurt_left := 0.0
var _shield_left := 0.0
var _shield: MeshInstance3D
var _light: StandardMaterial3D
var _rings: Array[MeshInstance3D] = []
var _cable: MeshInstance3D
var _arc := Arc.REST
var _arc_left := ARC_RESTS[0].x
var _arc_total := 1.0
## Casillas que recorre cada rayo, y todas juntas.
var _arc_lanes: Array = []
var _arc_cells: Array[Vector2i] = []
var _bolt: ArcBolt
var _arc_mark: MeshInstance3D
var _arc_mark_mat: StandardMaterial3D


func _init() -> void:
	lethal = false
	solid = true
	indestructible = true
	float_height = 0.0


## Se la puede golpear.
func is_stunned() -> bool:
	return hits > 0 and _shield_left <= 0.0


func take_hit() -> void:
	if not is_stunned():
		return
	hits -= 1
	stop_arc()
	_shield_left = SHIELD_TIME
	_hurt_left = HURT_TIME
	_light.albedo_color = Color.WHITE
	_rings[hits].visible = false
	_throw(6, Vector3.UP * _rings[hits].position.y)
	if hits > 0:
		Sfx.play("tower_hit", 0.05)
		return
	_throw(22, Vector3.UP * 0.8)
	boss.tower_broken(self)


func on_cube_died() -> void:
	stop_arc()


func touches_cube(cube_pos: Vector2) -> bool:
	if _arc != Arc.STRIKE:
		return false
	for c in _arc_cells:
		if Vector2(c).distance_to(cube_pos) < ARC_HIT:
			return true
	return false


func pending_strikes() -> Array[Vector3]:
	return [] if _arc == Arc.REST else _strikes(_arc_cells, _arc_left if _arc == Arc.WARN else 0.0)


static func _strikes(cells: Array[Vector2i], time: float) -> Array[Vector3]:
	var strikes: Array[Vector3] = []
	for c in cells:
		strikes.append(Vector3(c.x, c.y, time))
	return strikes


## Corta la descarga y vuelve a descansar.
func stop_arc() -> void:
	_arc = Arc.REST
	var rest := ARC_RESTS[_arc_phase()]
	_arc_left = randf_range(rest.x, rest.y)
	_bolt.stop()
	_arc_mark.visible = false


func _arc_phase() -> int:
	return clampi(boss.damage(), 0, ARC_WARN.size() - 1)


func _process(delta: float) -> void:
	super(delta)
	if level == null or hits <= 0 or level.are_enemies_frozen():
		return
	_arc_left -= delta
	match _arc:
		Arc.REST:
			if _arc_left <= 0.0 and not _start_arc():
				_arc_left = ARC_RETRY
		Arc.WARN:
			var k := clampf(1.0 - _arc_left / _arc_total, 0.0, 1.0)
			_arc_mark_mat.albedo_color.a = lerpf(0.35, 0.8, k)
			# Chispas que crecen hacia donde van a salir los rayos.
			_bolt.show_lines(_arc_lines(lerpf(0.35, 0.8, k)), 0.02)
			if _arc_left <= 0.0:
				_arc = Arc.STRIKE
				_arc_left = ARC_TIME
				_bolt.show_lines(_arc_lines(INF), 0.055)
				Sfx.play("arc", 0.08)
		Arc.STRIKE:
			if _arc_left <= 0.0:
				stop_arc()
	_bolt.animate(delta)


func _start_arc() -> bool:
	if not boss.is_fighting() or cube_position().distance_to(Vector2(cell)) > ARC_NEAR:
		return false
	var lanes := []
	for dir in ARC_DIRS:
		var lane := _arc_lane(dir)
		if not lane.is_empty():
			lanes.append(lane)
	lanes.shuffle()
	# Una va siempre hacia el lado del cubo.
	var toward := (cube_position() - Vector2(cell)).normalized()
	var best := -INF
	var first := []
	for lane: Array[Vector2i] in lanes:
		var fits := Vector2(lane[0] - cell).normalized().dot(toward)
		if fits > best:
			best = fits
			first = lane
	lanes.erase(first)
	lanes.push_front(first)
	lanes = lanes.slice(0, ARC_COUNT[_arc_phase()])
	var cells: Array[Vector2i] = []
	for lane: Array[Vector2i] in lanes:
		cells.append_array(lane)
	var time := ARC_WARN[_arc_phase()]
	if cells.is_empty() or not _can_dodge_all(_strikes(cells, time)):
		return false
	_arc_lanes = lanes
	_arc_cells = cells
	_arc_total = time
	_arc_left = time
	_arc = Arc.WARN
	_arc_mark.mesh = ArcBolt.tiles_mesh(cells, Vector2(cell))
	_arc_mark.visible = true
	Sfx.play("arc_warn", 0.04)
	return true


## Casillas que recorre un rayo hacia `dir`. En diagonal no pasa entre muros.
func _arc_lane(dir: Vector2i) -> Array[Vector2i]:
	var lane: Array[Vector2i] = []
	var c := cell
	for i in ARC_REACH:
		var next := c + dir
		if not _arc_passes(next) or dir.x != 0 and dir.y != 0 \
				and not (_arc_passes(c + Vector2i(dir.x, 0)) and _arc_passes(c + Vector2i(0, dir.y))):
			break
		lane.append(next)
		c = next
	return lane


func _arc_passes(c: Vector2i) -> bool:
	return boss.in_territory(c) and level.is_terrain_walkable(c) and not level.solid_enemy_at(c, self)


## Rayos desde el centro de la torre, de `reach` casillas como mucho.
func _arc_lines(reach: float) -> Array:
	var from := Vector3.UP * ARC_HEIGHT
	var lines := []
	for lane: Array[Vector2i] in _arc_lanes:
		var away := Vector2(lane[-1] - cell)
		away += away.normalized() * 0.4
		var to := Vector3(away.x, 0, away.y) * Level.CELL_SIZE + Vector3.UP * 0.3
		lines.append([from, from + (to - from).limit_length(reach * Level.CELL_SIZE)])
	return lines


## Une la torre con el jefe, que está en `to` (posición en el tablero).
func link(to: Vector3) -> void:
	var from := Vector3.UP * HEIGHT
	var along := to - position - from
	_cable.position = from + along * 0.5
	if along.length() > 0.1:
		_cable.basis = Basis.looking_at(along.normalized(), Vector3.UP if absf(along.normalized().y) < 0.98
			else Vector3.FORWARD) * Basis.from_scale(Vector3(CABLE_WIDTH, CABLE_WIDTH, along.length()))


func _throw(count: int, at: Vector3) -> void:
	var debris := EnemyDebris.new()
	debris.position = position
	level.add_child(debris)
	_burst(debris, OriginBoss.box_mesh(), OriginBoss.dark_material(), at, count, 0.08, 0.22, 0.5, 0.3, 1.4, 3.8, false)
	_burst(debris, OriginBoss.box_mesh(), _light.duplicate(), at, ceili(count * 0.4), 0.05, 0.12, 0.5, 0.3, 1.8, 4.2, false)


func _build_visual() -> Node3D:
	var root := Node3D.new()
	var dark := OriginBoss.dark_material()
	_light = HydraHead._glow(LIGHT_COLOR)
	var box := OriginBoss.box_mesh()
	var body := MeshInstance3D.new()
	body.mesh = BlockMesh.merge([
		[0, box, Vector3(0, 0.12, 0), Vector3(0.88, 0.24, 0.88)],
		[0, box, Vector3(0, 0.75, 0), Vector3(0.34, 1.2, 0.34)],
		[0, box, Vector3(0, 1.42, 0), Vector3(0.56, 0.2, 0.56)],
		[1, box, Vector3(0, 1.62, 0), Vector3(0.26, 0.26, 0.26), Vector3(0, PI * 0.25, 0)],
	], [dark, _light])
	root.add_child(body)
	for i in HITS:
		var ring := MeshInstance3D.new()
		ring.mesh = box
		ring.set_surface_override_material(0, _light)
		ring.position.y = 0.42 + i * 0.32
		ring.scale = Vector3(0.6, 0.13, 0.6)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ring)
		_rings.append(ring)
	# Se va encogiendo hacia abajo: dice cuánto le queda.
	_shield = MeshInstance3D.new()
	_shield.mesh = BlockMesh.prism(0.48, 0.48, 1.0, 8)
	_shield.set_surface_override_material(0, OriginBoss.beam_material(Color(SHIELD_COLOR, 0.35)))
	_shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shield.visible = false
	root.add_child(_shield)
	_cable = MeshInstance3D.new()
	_cable.mesh = box
	_cable.set_surface_override_material(0, OriginBoss.beam_material(Color(LIGHT_COLOR, 0.55)))
	_cable.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(_cable)
	_bolt = ArcBolt.new()
	root.add_child(_bolt)
	_arc_mark_mat = OriginBoss.beam_material(Color(Biter.MARK_COLOR, 0.0))
	_arc_mark = MeshInstance3D.new()
	_arc_mark.material_override = _arc_mark_mat
	_arc_mark.position.y = Biter.MARK_HEIGHT
	_arc_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arc_mark.visible = false
	root.add_child(_arc_mark)
	return root


func _animate(delta: float) -> void:
	_time += delta
	_hurt_left = maxf(_hurt_left - delta, 0.0)
	_shield_left = maxf(_shield_left - delta, 0.0)
	_shield.visible = _shield_left > 0.0
	if _shield.visible:
		_shield.scale.y = HEIGHT * maxf(_shield_left / SHIELD_TIME, 0.05)
		_shield.position.y = _shield.scale.y * 0.5
	_visual.position.x = sin(_time * 70.0) * HURT_SHAKE * _hurt_left / HURT_TIME
	for i in _rings.size():
		_rings[i].rotation.y += delta * (1.2 if i % 2 == 0 else -1.2)
	HydraHead._tint(_light, Biter.MARK_COLOR if _arc != Arc.REST
		else (SHIELD_COLOR if _shield_left > 0.0 else LIGHT_COLOR), delta)
