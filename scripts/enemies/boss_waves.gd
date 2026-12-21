class_name BossWaves
extends Node3D
## Oleadas de perseguidores (BossMinion) que salen de las madrigueras de las
## paredes mientras se lucha con el jefe.
##
## - Cuanto más dañado está el jefe, más salen: como mucho Boss.wave_sizes() a
##   la vez.
## - Van por oleadas, no sin parar: sale un número al azar entre la mitad del
##   máximo y el máximo, cada uno de una madriguera y con STAGGER segundos
##   entre ellos. Hasta que no se han ido todos (o no quedan más que
##   Boss.wave_overlap()) no empieza el descanso, de Boss.wave_rest() segundos,
##   previo a la siguiente.
## - Aviso: durante WARN_TIME segundos la boca de la madriguera se enciende y
##   asoman unos ojos. No sale nadie con el cubo a CUBE_CLEARANCE pasos o menos
##   (sigue avisando), ni mientras el jefe está aturdido o retirándose.
## - Un golpe al jefe o la muerte del cubo cortan la oleada: los que quedan
##   huyen. Al derrotarlo, revientan.

const STAGGER := 1.0
const WARN_TIME := 1.2
const CUBE_CLEARANCE := 3

const HOLE_COLOR := Color(0.04, 0.03, 0.04)
const RIM_COLOR := Color(0.30, 0.22, 0.20)
const WARN_COLOR := Color(1.0, 0.18, 0.10)
const HOLE_RADIUS := 0.34
const RIM_WIDTH := 0.08

var level: Level
var boss: Boss
## Casillas de muro con madriguera.
var burrows: Array[Vector2i] = []
var minions: Array[BossMinion] = []

## Madriguera -> casilla a la que se sale.
var _fronts := {}
## Madriguera -> { "eyes": Node3D, "rim": StandardMaterial3D }.
var _visuals := {}
## Madrigueras de las que falta por salir alguien -> segundos que quedan.
var _pending := {}
var _rest_left := 0.0
var _time := 0.0


func setup(target_level: Level, target_boss: Boss, cells: Array) -> void:
	level = target_level
	boss = target_boss
	_rest()
	for cell: Vector2i in cells:
		for dir in Enemy.DIRS:
			# Solo hacia suelo: hacia un muro o el vacío no puede salir nadie.
			if boss.in_territory(cell + dir) and level.is_terrain_walkable(cell + dir):
				_fronts[cell] = cell + dir
		if not _fronts.has(cell):
			push_warning("Madriguera en %s sin casilla libre delante" % cell)
			continue
		burrows.append(cell)
		_build_burrow(cell)


func has_burrow(cell: Vector2i) -> bool:
	return _fronts.has(cell)


func front(burrow: Vector2i) -> Vector2i:
	return _fronts[burrow]


## La casilla está delante de una madriguera.
func is_front(cell: Vector2i) -> bool:
	return _fronts.values().has(cell)


## Corta la oleada: los que están fuera huyen y no sale ninguno más.
func scare() -> void:
	_pending.clear()
	_rest()
	for minion in minions:
		minion.flee()


## Han derrotado al jefe: se acabaron las oleadas.
func finish() -> void:
	_pending.clear()
	set_process(false)
	_update_visuals()
	for minion: BossMinion in minions.duplicate():
		level.destroy_minion(minion)


## El jefe arrolla a los que pilla embistiendo.
func crush(at: Vector2, distance: float) -> void:
	for minion: BossMinion in minions.duplicate():
		if minion.board_position().distance_to(at) < distance:
			level.destroy_minion(minion)


func _rest() -> void:
	var span := boss.wave_rest()
	_rest_left = randf_range(span.x, span.y)


func _process(delta: float) -> void:
	if level.are_enemies_frozen():
		return
	_time += delta
	if not _pending.is_empty():
		_update_pending(delta)
	elif minions.size() <= boss.wave_overlap() and boss.is_fighting():
		_rest_left -= delta
		if _rest_left <= 0.0:
			_start_wave()
	_update_visuals()


func _start_wave() -> void:
	_rest()
	var sizes := boss.wave_sizes()
	var most := mini(sizes[mini(boss.damage(), sizes.size() - 1)], burrows.size()) - minions.size()
	if most <= 0:
		return
	var chosen := burrows.duplicate()
	chosen.shuffle()
	for i in randi_range(ceili(most * 0.5), most):
		_pending[chosen[i]] = WARN_TIME + STAGGER * i


func _update_pending(delta: float) -> void:
	if not boss.is_fighting():
		return
	for burrow: Vector2i in _pending.keys():
		_pending[burrow] -= delta
		if _pending[burrow] > 0.0 or _near_cube(_fronts[burrow]) or level.solid_enemy_at(_fronts[burrow]):
			continue
		_pending.erase(burrow)
		var minion := boss.make_minion()
		minion.waves = self
		level.add_enemy(minion, burrow)
		minions.append(minion)
		minion.emerge(burrow)
		Sfx.play("alert", 0.1, -6.0, 1.3)


func _near_cube(cell: Vector2i) -> bool:
	var cube := level.cube
	if cube == null:
		return false
	for c: Vector2i in [cube.cell, cube.roll_target()]:
		if absi(c.x - cell.x) + absi(c.y - cell.y) <= CUBE_CLEARANCE:
			return true
	return false


## Boca oscura en el muro, abierta hacia el tablero. Se dibuja también por
## encima: desde la cámara, la cara de los muros de abajo no se ve.
func _build_burrow(cell: Vector2i) -> void:
	var dir: Vector2i = _fronts[cell] - cell
	var root := Node3D.new()
	root.position = Vector3(cell.x, 0.0, cell.y) * Level.CELL_SIZE
	# -Z local mira hacia la salida.
	root.rotation.y = atan2(-dir.x, -dir.y)
	add_child(root)
	var rim := Enemy._make_material(RIM_COLOR)
	rim.emission_enabled = true
	rim.emission = WARN_COLOR
	rim.emission_energy_multiplier = 0.0
	var hole := StandardMaterial3D.new()
	hole.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hole.albedo_color = HOLE_COLOR
	_add_mouth(root, rim, HOLE_RADIUS + RIM_WIDTH, 0.01)
	_add_mouth(root, hole, HOLE_RADIUS, 0.02)
	var eyes := Node3D.new()
	eyes.position = Vector3(0, Level.WALL_HEIGHT + 0.04, -0.2)
	eyes.visible = false
	root.add_child(eyes)
	var eye_mesh := Chaser._make_sphere(0.085, Vector2i(10, 5), Enemy._make_material(Color.WHITE, 0.8))
	for side: float in [-1.0, 1.0]:
		var eye := _add_part(eyes, eye_mesh, Vector3(side * 0.13, 0, 0))
		_add_part(eye, Chaser._make_sphere(0.045, Vector2i(8, 4),
			Enemy._make_material(Color(0.05, 0.05, 0.08))), Vector3(0, 0.05, -0.03))
	_visuals[cell] = {"eyes": eyes, "rim": rim}


## Forma de U por encima del muro y hueco rectangular en su cara, que
## sobresalen `out` para que no parpadeen con la superficie.
func _add_mouth(root: Node3D, material: Material, radius: float, out: float) -> void:
	var round_end := CylinderMesh.new()
	round_end.top_radius = radius
	round_end.bottom_radius = radius
	round_end.height = 0.02
	round_end.radial_segments = 24
	round_end.rings = 1
	round_end.material = material
	_add_part(root, round_end, Vector3(0, Level.WALL_HEIGHT + out - 0.01, 0))
	var lane := BoxMesh.new()
	lane.size = Vector3(radius * 2.0, 0.02, 0.5 + out)
	lane.material = material
	_add_part(root, lane, Vector3(0, Level.WALL_HEIGHT + out - 0.01, -(0.5 + out) * 0.5))
	var face := BoxMesh.new()
	face.size = Vector3(radius * 2.0, Level.WALL_HEIGHT + out - 0.02, 0.02)
	face.material = material
	_add_part(root, face, Vector3(0, face.size.y * 0.5 + 0.01, -0.5 - out + 0.01))


func _add_part(parent: Node3D, mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part


func _update_visuals() -> void:
	for burrow: Vector2i in _visuals:
		var warning: bool = _pending.has(burrow) and _pending[burrow] <= WARN_TIME
		_visuals[burrow]["eyes"].visible = warning
		_visuals[burrow]["rim"].emission_energy_multiplier = \
			1.2 + 0.8 * sin(_time * 18.0) if warning else 0.0
