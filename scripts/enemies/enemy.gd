class_name Enemy
extends Node3D
## Base de los enemigos: se mueven de casilla en casilla por el tablero.
##
## Cada enemigo decide su siguiente casilla con _choose_next() cuando está
## quieto en una casilla y se desliza hasta ella en `step_time` segundos.
## Mientras se mueve ocupa las dos casillas (la de salida y la de llegada).
##
## Reglas comunes:
## - Solo pisan casillas libres sin puerta, barrotes cerrados ni muro
##   destructible en pie (Level.is_terrain_walkable), y nunca la salida, la
##   meta ni los puentes colgantes (no los desgastan).
## - El obstáculo es sólido para todos: los demás enemigos no entran en sus
##   casillas. Perseguidores y patrulleros sí pueden cruzarse entre ellos.
## - `lethal`: si toca al cubo, el cubo explota (lo comprueba Level).
## - Los crea un punto de origen (EnemySpawner), que vuelve a crearlos un
##   tiempo después de que los destruyan.
## - Aparición (start_appearing): durante APPEAR_TIME segundos se queda
##   quieto en su casilla, «disolviéndose» como el cubo al reaparecer (ver
##   CubeDissolve) con el borde de su color (_dissolve_color), y no hace daño
##   al cubo (can_hurt). Surge de la nada en APPEAR_FADE_IN segundos y el
##   efecto se va en los últimos APPEAR_FADE_OUT. Sí se le puede destruir.
##
## El nodo es hijo de Level, así que `position` está en coordenadas del
## tablero (casilla * CELL_SIZE).

const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
## Tiempo de espera antes de volver a intentar moverse si el paso está cortado.
const RETRY_TIME := 0.15
## Pasos de más que mira por delante del cubo si el primer blanco no vale.
const AIM_STEPS := 4
## Para saber si se puede esquivar un golpe: segundos que tarda el jugador en
## reaccionar y margen alrededor de la caída.
const DODGE_REACT := 0.45
const DODGE_MARGIN := 0.5
## Aparición: duración total, lo que tarda en dejar de ser invisible y lo que
## tarda el efecto en irse al final.
const APPEAR_TIME := 2.0
## Lo que tarda en bajar al suelo (ver start_dropping).
const DROP_TIME := 0.6
const APPEAR_FADE_IN := 0.5
const APPEAR_FADE_OUT := 0.5

var level: Level
## Cubo del jugador (lo asigna Level).
var cube: RollingCube
var cell := Vector2i.ZERO
## Punto de origen que lo ha creado (se le avisa al destruirlo).
var spawner: EnemySpawner
## Rumbo del último paso (para no dar media vuelta sin motivo y orientar el visual).
var heading := Vector2i.ZERO
## Si toca al cubo, lo mata.
var lethal := true
## Si los demás enemigos y el cubo lo tratan como un obstáculo.
var solid := false
## Los golpes del cubo (dash y pisotón) no lo destruyen: los recibe con
## take_hit().
var indestructible := false
## Suelta monedas al destruirlo (ver Abilities.enemy_coins).
var drops_coins := true
## Segundos que tarda en pasar de una casilla a la siguiente.
var step_time := 0.5
## Altura del centro del visual sobre el suelo.
var float_height := 0.35

var _moving := false
var _from := Vector2i.ZERO
var _to := Vector2i.ZERO
var _t := 0.0
var _wait := 0.0
var _visual: Node3D
## Tiempo que le queda de aparición (0 = ya ha aparecido).
var _appear_left := 0.0
## Tiempo que le queda de bajada y altura de la que sale.
var _drop_left := 0.0
var _drop_from := 0.0
## Materiales de disolverse puestos durante la aparición:
## { "node": MeshInstance3D, "surface": int, "original": Material,
##   "material": ShaderMaterial }.
var _appear_materials: Array[Dictionary] = []


func setup(target_level: Level, start: Vector2i) -> void:
	level = target_level
	cell = start
	_from = start
	_to = start
	_visual = _build_visual()
	add_child(_visual)
	_place(Vector2(start))


func _process(delta: float) -> void:
	if level == null:
		return
	if _appear_left > 0.0:
		_process_appear(delta)
		_animate(delta)
		return
	if level.are_enemies_frozen():
		return
	if _drop_left > 0.0:
		_drop_left = maxf(_drop_left - delta, 0.0)
		_animate(delta)
		_visual.position.y = float_height + _drop_from * _drop_left / DROP_TIME
		return
	if _moving:
		_t = minf(_t + delta / step_time, 1.0)
		var eased := _t * _t * (3.0 - 2.0 * _t)
		_place(Vector2(_from).lerp(Vector2(_to), eased))
		if _t >= 1.0:
			_moving = false
			cell = _to
			_from = _to
			if solid:
				level.solid_cells_changed()
			_on_arrived()
	if not _moving:
		if _wait > 0.0:
			_wait -= delta
		else:
			var next := _choose_next()
			if next != cell and _can_enter(next):
				_start_move(next)
			else:
				_wait = RETRY_TIME
	_animate(delta)


## Empieza la aparición (ver la descripción de la clase).
func start_appearing() -> void:
	_appear_left = APPEAR_TIME
	var edge := _dissolve_color()
	var made := {}
	for node in _visual.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		for i in mesh_instance.mesh.get_surface_count():
			var source := mesh_instance.get_active_material(i)
			if not made.has(source):
				var color := Color.WHITE
				var emission := Color.BLACK
				var standard := source as BaseMaterial3D
				if standard:
					color = standard.albedo_color
					if standard.emission_enabled:
						emission = standard.emission.srgb_to_linear() \
							* standard.emission_energy_multiplier
				var mat := CubeDissolve.make_material(color, emission, edge)
				mat.set_shader_parameter("strength", 1.0)
				mat.set_shader_parameter("fade", 0.0)
				made[source] = mat
			_appear_materials.append({"node": mesh_instance, "surface": i,
				"original": mesh_instance.get_surface_override_material(i),
				"material": made[source]})
			mesh_instance.set_surface_override_material(i, made[source])


## Está apareciendo (quieto y sin hacer daño).
func is_appearing() -> bool:
	return _appear_left > 0.0


## Baja desde `height` hasta su casilla, quieto y sin hacer daño.
func start_dropping(height: float) -> void:
	_drop_left = DROP_TIME
	_drop_from = height
	_visual.position.y = float_height + height


func is_dropping() -> bool:
	return _drop_left > 0.0


## Si ahora mismo mata al cubo al tocarlo.
func can_hurt() -> bool:
	return lethal and not is_appearing() and not is_dropping()


## Nombre de su clase, para las estadísticas (ver Stats): "chaser", "yeti_boss"...
func kind() -> String:
	var type: String = get_script().get_global_name()
	return "enemy" if type.is_empty() else type.to_snake_case()


## Si ahora mismo mata al cubo, que está en `cube_pos` (en casillas, con
## decimales). Por defecto, si es letal y están más cerca que
## Level.ENEMY_HIT_DISTANCE; el obstáculo lo cambia por sus pinchos.
func touches_cube(cube_pos: Vector2) -> bool:
	return can_hurt() and board_position().distance_to(cube_pos) < Level.ENEMY_HIT_DISTANCE


func _process_appear(delta: float) -> void:
	_appear_left = maxf(_appear_left - delta, 0.0)
	var elapsed := APPEAR_TIME - _appear_left
	var fade := smoothstep(0.0, APPEAR_FADE_IN, elapsed)
	var strength := smoothstep(0.0, APPEAR_FADE_OUT, _appear_left)
	var done := {}
	for item in _appear_materials:
		var mat: ShaderMaterial = item["material"]
		if not done.has(mat):
			done[mat] = true
			mat.set_shader_parameter("fade", fade)
			mat.set_shader_parameter("strength", strength)
	if _appear_left <= 0.0:
		for item in _appear_materials:
			var mesh_instance: MeshInstance3D = item["node"]
			if is_instance_valid(mesh_instance):
				mesh_instance.set_surface_override_material(item["surface"], item["original"])
		_appear_materials.clear()


## Color del borde del efecto de aparición.
func _dissolve_color() -> Color:
	return Color.WHITE


## Lo ha alcanzado un dash o un pisotón del cubo (Level ya lo ha quitado de
## su lista): revienta en pedazos (EnemyDebris, que cada tipo llena en
## _add_debris), suena su rotura (_destroy_sound) y desaparece.
func destroy() -> void:
	if level == null:
		return
	if spawner:
		spawner.on_enemy_destroyed(self)
	var debris := EnemyDebris.new()
	debris.position = position
	level.add_child(debris)
	_add_debris(debris, _visual.position if _visual else Vector3(0, float_height, 0))
	Sfx.play(_destroy_sound(), 0.1)
	level = null
	queue_free()


## Llena `debris` con los pedazos del enemigo; `center` es el centro del
## visual relativo al suelo de su casilla.
func _add_debris(_debris: EnemyDebris, _center: Vector3) -> void:
	pass


## Sonido (ver Sfx) al reventar.
func _destroy_sound() -> String:
	return "shatter"


## Lanza `count` pedazos de `mesh` desde `center` hacia fuera y algo hacia
## arriba: salen a `spread` del centro con una velocidad entre `speed_min` y
## `speed_max` y una escala entre `size_min` y `size_max`.
static func _burst(debris: EnemyDebris, mesh: Mesh, material: Material, center: Vector3,
		count: int, size_min: float, size_max: float, radius: float, spread: float,
		speed_min: float, speed_max: float, organic: bool) -> void:
	for i in count:
		var dir := Vector3(randf_range(-1, 1), randf_range(-0.3, 1), randf_range(-1, 1)).normalized()
		var vel := dir * randf_range(speed_min, speed_max) + Vector3.UP * randf_range(0.8, 2.0)
		debris.add_piece(mesh, material, center + dir * spread, vel,
			randf_range(size_min, size_max), radius, organic)


## Aturdido: el cubo puede girar hacia él y, al chocar de frente, lo golpea.
func is_stunned() -> bool:
	return false


## Está aturdido y se le puede golpear chocando contra `target`.
func is_stunned_at(target: Vector2i) -> bool:
	return is_stunned() and occupies(target)


## Golpe del cubo a un enemigo `indestructible` (choque de frente si está
## aturdido, dash o pisotón).
func take_hit() -> void:
	pass


## Pisotón del cubo a un enemigo `indestructible`.
func take_stomp() -> void:
	take_hit()


## El cubo rebota contra él al hacerle un dash, sin daño para ninguno.
func repels_dash() -> bool:
	return false


## Casillas que ocupa ahora mismo (dos mientras se mueve).
func occupies(target: Vector2i) -> bool:
	return target == cell or (_moving and target == _to)


## Casillas en las que hace de obstáculo si es `solid`.
func solid_cells() -> Array[Vector2i]:
	return [cell, target_cell()]


## Casilla a la que va (la suya si está quieto).
func target_cell() -> Vector2i:
	return _to if _moving else cell


## Posición actual en el tablero (en casillas, con decimales mientras se mueve).
func board_position() -> Vector2:
	return Vector2(position.x, position.z) / Level.CELL_SIZE


## El cubo ha muerto y vuelve a la salida.
func on_cube_died() -> void:
	pass


## Casilla a la que quiere ir (la suya para quedarse quieto). Se vuelve a
## pedir cada RETRY_TIME si la casilla elegida no está libre.
func _choose_next() -> Vector2i:
	return cell


func _on_arrived() -> void:
	pass


## Camino más corto de `cell` a `goal` (sin incluir `cell`; vacío si no hay
## camino).
func _path(from: Vector2i, goal: Vector2i, can_pass: Callable) -> Array[Vector2i]:
	var came := {from: from}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size() and not came.has(goal):
		var current: Vector2i = queue[head]
		head += 1
		for dir in DIRS:
			var n := current + dir
			if not came.has(n) and can_pass.call(n):
				came[n] = current
				queue.append(n)
	var path: Array[Vector2i] = []
	if not came.has(goal) or goal == from:
		return path
	var step := goal
	while step != from:
		path.push_front(step)
		step = came[step]
	return path


# --- Puntería (los que golpean una casilla con aviso) --------------------------

## Posición del cubo en el tablero (en casillas, con decimales).
func cube_position() -> Vector2:
	var anchor := level.to_local(cube.get_trail_anchor())
	return Vector2(anchor.x, anchor.z) / Level.CELL_SIZE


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


## Casilla a la que puede apuntar _landing_spot().
func _can_land(target: Vector2i) -> bool:
	return level.enemy_can_pass(target) and not level.has_hole(target)


## Golpe que tiene anunciado: Vector3(casilla x, casilla y, segundos que
## faltan), o Vector3.INF si no hay ninguno.
func pending_strike() -> Vector3:
	return Vector3.INF


## Todos los golpes que tiene anunciados (por defecto, pending_strike).
func pending_strikes() -> Array[Vector3]:
	var strike := pending_strike()
	if strike == Vector3.INF:
		return []
	return [strike]


## El cubo puede librarse de un golpe que cae en `target` dentro de `time`
## segundos, y de los que ya tienen anunciados los demás, girando una vez (o
## ninguna) y sin pisar ningún hoyo.
func _can_dodge(target: Vector2i, time: float) -> bool:
	return _can_dodge_all([Vector3(target.x, target.y, time)])


## Lo mismo para varios golpes a la vez (ver pending_strike).
func _can_dodge_all(own: Array[Vector3]) -> bool:
	var strikes := level.pending_strikes(self)
	strikes.append_array(own)
	var last := 0.0
	for strike in strikes:
		last = maxf(last, strike.z)
	var start := cube.time_to_next_step()
	# -1: sin girar. Si no, el paso en el que gira y hacia qué lado.
	for turn_step in range(-1, ceili(last / cube.step_time()) + 1):
		for side: int in [-1, 1]:
			if _survives(strikes, last, start, turn_step, side):
				return true
	return false


func _survives(strikes: Array[Vector3], last: float, start: float, turn_step: int, side: int) -> bool:
	var step := cube.step_time()
	var c := cube.roll_target()
	var dir := cube.heading
	var t := start
	var i := 0
	while t < last + DODGE_MARGIN:
		if i == turn_step:
			var next := RollingCube.turned(dir, side)
			if t < DODGE_REACT or not level.is_walkable(c + next):
				return false
			dir = next
		if not level.is_walkable(c + dir) and not level.is_void(c + dir):
			dir = -dir
		if level.is_walkable(c + dir):
			var from := c
			c += dir
			if level.has_hole(c):
				return false
			for strike in strikes:
				var target := Vector2i(int(strike.x), int(strike.y))
				# Está en las dos casillas mientras vuelca.
				if (c == target or from == target) and t < strike.z + DODGE_MARGIN and t + step > strike.z:
					return false
		elif level.is_void(c + dir):
			return false
		t += step
		i += 1
	return true


## Se crea al preparar el enemigo; se coloca a `float_height` del suelo.
func _build_visual() -> Node3D:
	return Node3D.new()


func _animate(_delta: float) -> void:
	pass


## Casilla por la que puede pasar (sin contar a los demás enemigos).
func _passable(target: Vector2i) -> bool:
	return level.enemy_can_pass(target)


func _can_enter(target: Vector2i) -> bool:
	return _passable(target) and not level.solid_enemy_at(target, self)


func _start_move(next: Vector2i) -> void:
	heading = next - cell
	_from = cell
	_to = next
	_t = 0.0
	_moving = true
	if solid:
		level.solid_cells_changed()


func _place(board: Vector2) -> void:
	position = Vector3(board.x * Level.CELL_SIZE, 0.0, board.y * Level.CELL_SIZE)
	if _visual:
		_visual.position.y = float_height


## Distancias en pasos desde `origin` hasta cada casilla alcanzable (como
## mucho `max_steps`; -1 sin límite) usando `can_pass` para decidir por dónde
## se puede ir. El origen siempre cuenta, aunque `can_pass` lo rechace.
func _distances(origin: Vector2i, can_pass: Callable, max_steps := -1) -> Dictionary:
	var dist := {origin: 0}
	var queue: Array[Vector2i] = [origin]
	var head := 0
	while head < queue.size():
		var current: Vector2i = queue[head]
		head += 1
		if max_steps >= 0 and dist[current] >= max_steps:
			continue
		for dir in DIRS:
			var n := current + dir
			if not dist.has(n) and can_pass.call(n):
				dist[n] = dist[current] + 1
				queue.append(n)
	return dist


## Primer paso del camino más corto de `cell` a `goal` (o `cell` si no hay
## camino). Busca hacia atrás desde la meta y para en cuanto llega a una
## casilla vecina (la primera que encuentra está a la menor distancia), sin
## recorrer todo el mapa.
func _first_step_towards(goal: Vector2i, can_pass: Callable) -> Vector2i:
	if goal == cell:
		return cell
	var neighbors := {}
	for dir in DIRS:
		neighbors[cell + dir] = true
	if neighbors.has(goal):
		return goal
	var seen := {goal: true, cell: true}
	var queue: Array[Vector2i] = [goal]
	var head := 0
	while head < queue.size():
		var current: Vector2i = queue[head]
		head += 1
		for dir in DIRS:
			var n := current + dir
			if seen.has(n):
				continue
			seen[n] = true
			if can_pass.call(n):
				if neighbors.has(n):
					return n
				queue.append(n)
	return cell


## Añade a `st` un triángulo plano de un poliedro centrado en el origen, con
## la normal hacia fuera y en orden horario visto desde fuera (cara frontal en
## Godot), sea cual sea el orden en que lleguen los vértices.
static func _add_flat_triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (b - a).cross(c - a).normalized()
	# En orden horario visto desde fuera, este producto apunta hacia dentro.
	if normal.dot(a + b + c) > 0.0:
		var swap := b
		b = c
		c = swap
	else:
		normal = -normal
	for p: Vector3 in [a, b, c]:
		st.set_normal(normal)
		st.add_vertex(p)


static func _make_material(color: Color, emission := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.45
	if emission > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emission
	return mat
