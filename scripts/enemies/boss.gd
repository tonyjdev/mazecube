class_name Boss
extends Enemy
## Base de los jefes (ver docs/jefe_embestidor.md y docs/jefe_yeti.md): lo que
## tienen en común.
##
## - Viven en una zona del tablero (`area`): fuera de ella no ven al cubo, y
##   sus perseguidores (ver BossWaves) no salen de ella.
## - Las casillas a EXIT_STEPS pasos o menos de una entrada de la zona no son
##   suyas (in_territory): el cubo no puede pararse, así que cualquier peligro
##   ahí lo mataría al salir del pasillo.
## - Aguantan max_lives() golpes. Según los que llevan cambian de fase: la
##   última de phases() cuyo `damage` alcanzan.
## - No los destruyen el dash ni el pisotón. Cada jefe decide cuándo vale un
##   golpe y llama a _lose_life().
## - Al morir el cubo conservan el daño.
##
## Los crea Level con el campo "boss" del nivel (ver Level.boss_settings).

const MAX_LIVES := 5
const EXIT_STEPS := 2
## Pasos de más que mira por delante del cubo si el primer blanco no vale.
const AIM_STEPS := 4

## Pajaritos que dan vueltas sobre su cabeza cuando lo golpean (ver
## _build_birds): se ve que no hace daño ni se le puede dar.
const BIRDS := 4
const BIRD_COLOR := Color(1.0, 0.82, 0.18)
const BEAK_COLOR := Color(1.0, 0.45, 0.10)
const BIRD_RADIUS := 0.1
const BIRD_ORBIT := 0.6
const BIRD_SPEED := 4.5
const BIRD_FLAP := 22.0

## Zona de la que no sale (casillas del tablero).
var area := Rect2i()
var lives := max_lives()
## Oleadas de perseguidores (las asigna Level).
var waves: BossWaves

var _home := Vector2i.ZERO
## Casillas junto a las entradas de la zona.
var _exits := {}
var _birds: Node3D
var _wings: Array[Node3D] = []
var _bird_time := 0.0


func _init() -> void:
	indestructible = true


func setup(target_level: Level, start: Vector2i) -> void:
	super(target_level, start)
	_home = start
	_find_exits()


## Su casilla: en la que duerme.
func home() -> Vector2i:
	return _home


## Golpes que ha recibido.
func damage() -> int:
	return max_lives() - lives


## Golpes que aguanta.
func max_lives() -> int:
	return MAX_LIVES


## Fases del jefe, cada una desde `damage` golpes recibidos.
func phases() -> Array[Dictionary]:
	return []


## Valores de phases() que le tocan por los golpes recibidos.
func phase() -> Dictionary:
	var current := phases()[0]
	for candidate in phases():
		if damage() >= candidate["damage"]:
			current = candidate
	return current


## Perseguidores por oleada, como mucho, según los golpes recibidos.
func wave_sizes() -> Array[int]:
	return [0]


## Descanso entre oleadas: segundos como mínimo y como máximo.
func wave_rest() -> Vector2:
	return Vector2(5.0, 8.0)


## Está despierto y en pleno combate, con el cubo en su zona: pueden salir
## perseguidores.
func is_fighting() -> bool:
	return false


## Casilla de su zona que no está junto a una entrada.
func in_territory(target: Vector2i) -> bool:
	return area.has_point(target) and not _exits.has(target)


## Un bloque de hielo (ver IceBlock) choca contra el muro `wall`. Devuelve si
## le ha dado.
func hit_by_block(_wall: Vector2i) -> bool:
	return false


## Pierde una vida. Los perseguidores huyen o, si era la última, revientan y
## Level abre la salida. Devuelve si sigue vivo.
func _lose_life() -> bool:
	lives -= 1
	level.boss_hit.emit(lives)
	if lives > 0:
		waves.scare()
		return true
	waves.finish()
	_on_defeated()
	level.defeat_boss(self)
	return false


## Lo han derrotado: quita lo que tenga suelto por el tablero.
func _on_defeated() -> void:
	pass


## Punto del tablero (en casillas) en el que salen sus monedas al derrotarlo.
func reward_position() -> Vector2:
	return board_position()


## El cubo está en juego y dentro de la zona.
func _sees_cube() -> bool:
	return cube != null and cube.is_alive() and not cube.is_finished \
		and not cube.is_appearing() and area.has_point(cube.cell)


## Dónde estará el cubo dentro de `time` segundos si no gira: { "cell",
## "time" }. Si esa casilla no vale, la siguiente de su recorrido que valga,
## con el tiempo que tardará en llegar. Vacío si no hay ninguna cerca.
func _landing_spot(time: float) -> Dictionary:
	var step := cube.step_time()
	var c := cube.roll_target()
	var dir := cube.heading
	# Momento en el que el cubo decide su siguiente paso desde `c`.
	var t := cube.time_to_next_step()
	var extra := 0
	while extra <= AIM_STEPS:
		# Está en `c` (más de medio cuerpo) hasta medio paso después.
		if t + step * 0.5 > time:
			if _can_land(c):
				return {"cell": c, "time": time if extra == 0 else maxf(t, time)}
			extra += 1
		var ahead := c + dir
		if not level.is_walkable(ahead) and not level.is_void(ahead):
			dir = -dir
			ahead = c + dir
		if level.is_void(ahead):
			# Va a caerse: o gira aquí o no hace falta darle.
			return {"cell": c, "time": maxf(t, time)} if _can_land(c) else {}
		if level.is_walkable(ahead):
			c = ahead
		t += step
	return {}


func _can_land(target: Vector2i) -> bool:
	return in_territory(target) and level.is_terrain_walkable(target) and not level.has_hole(target)


func _find_exits() -> void:
	var inside := func(c: Vector2i) -> bool:
		return area.has_point(c) and level.is_terrain_walkable(c)
	for x in range(area.position.x, area.end.x):
		for y in range(area.position.y, area.end.y):
			var c := Vector2i(x, y)
			for dir in DIRS:
				if inside.call(c) and not area.has_point(c + dir) and level.is_terrain_walkable(c + dir):
					_exits.merge(_distances(c, inside, EXIT_STEPS))


## Pajaritos, escondidos hasta que _update_birds() los enseñe. Cuelgan de
## `root`, que no debe tumbarse, para que vuelen en horizontal.
func _build_birds(root: Node3D) -> void:
	_birds = Node3D.new()
	_birds.visible = false
	root.add_child(_birds)
	var yellow := _make_material(BIRD_COLOR, 0.5)
	var beak_mesh := CylinderMesh.new()
	beak_mesh.top_radius = 0.0
	beak_mesh.bottom_radius = 0.045
	beak_mesh.height = 0.11
	beak_mesh.radial_segments = 8
	beak_mesh.rings = 1
	beak_mesh.material = _make_material(BEAK_COLOR, 0.4)
	for i in BIRDS:
		var arm := Node3D.new()
		arm.rotation.y = TAU * i / BIRDS
		_birds.add_child(arm)
		# Vuela hacia -Z local, en el sentido del giro.
		var bird := Node3D.new()
		bird.position.x = BIRD_ORBIT
		arm.add_child(bird)
		_ball_part(bird, BIRD_RADIUS, yellow, Vector3.ZERO, Vector3(0.9, 0.9, 1.3))
		_ball_part(bird, BIRD_RADIUS * 0.7, yellow, Vector3(0, 0.08, -0.11), Vector3.ONE)
		var beak := MeshInstance3D.new()
		beak.mesh = beak_mesh
		beak.position = Vector3(0, 0.07, -0.21)
		beak.rotation.x = -PI * 0.5
		bird.add_child(beak)
		for side: float in [-1.0, 1.0]:
			var wing := Node3D.new()
			wing.position = Vector3(side * 0.06, 0.03, 0)
			bird.add_child(wing)
			_ball_part(wing, 0.09, yellow, Vector3(side * 0.09, 0, 0.02), Vector3(1.3, 0.25, 0.8))
			_wings.append(wing)


## Los enseña o los esconde y los hace volar alrededor de `center`.
func _update_birds(delta: float, shown: bool, center: Vector3) -> void:
	_birds.visible = shown
	if not shown:
		return
	_bird_time += delta
	_birds.position = center + Vector3.UP * 0.06 * sin(_bird_time * 5.0)
	_birds.rotation.y += BIRD_SPEED * delta
	for i in _wings.size():
		_wings[i].rotation.z = (1.0 if i % 2 == 0 else -1.0) * 0.8 * sin(_bird_time * BIRD_FLAP)


func _ball_part(parent: Node3D, radius: float, material: Material, at: Vector3,
		stretch: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = Chaser._make_sphere(radius, Vector2i(20, 10), material)
	part.position = at
	part.scale = stretch
	parent.add_child(part)
	return part
