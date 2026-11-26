class_name Planter
extends Enemy
## Plantador: un octaedro truncado de color tierra que va agrietando el suelo.
##
## Deambula por los pasillos sin hacer caso al cubo (sigue el pasillo, elige
## al azar en los cruces y solo da media vuelta en un callejón sin salida).
## Cada PLANT_MIN_STEPS-PLANT_MAX_STEPS pasos se para y da un pisotón como el
## del cubo (salta, cae con fuerza y se aplasta) en su casilla, que vibra y
## queda agrietada (ver Level.crack_floor y FloorHole): unos
## segundos después la baldosa se desmorona y deja un pozo por el que el cubo
## se cae; al rato el pozo se cierra solo. Como mucho tiene MAX_HOLES
## agujeros a la vez, y nunca agrieta casillas especiales (salida, meta,
## casillas de inicio, llaves, puentes...: ver Level.can_crack).
##
## Su cuerpo mata al cubo si lo toca, como el de los demás enemigos.

const STEP_TIME := 0.7
const RADIUS := 0.3
const COLOR := Color(0.66, 0.45, 0.22)
const GLOW_COLOR := Color(0.95, 0.62, 0.2)
const PLANT_MIN_STEPS := 3
const PLANT_MAX_STEPS := 5
const MAX_HOLES := 3
## Sube y baja al andar.
const BOB_HEIGHT := 0.05
const BOB_SPEED := 7.0
## Pisotón (como el del cubo, ver RollingCube._stomp): subida, caída y
## recuperación del aplastamiento (segundos), altura del salto y cuánto se
## aplasta al caer. Mientras dura no anda.
const STOMP_RISE_TIME := 0.22
const STOMP_FALL_TIME := 0.1
const STOMP_RECOVER_TIME := 0.2
const STOMP_HEIGHT := 0.55
const STOMP_SQUASH := 0.35
## Pausa tras el pisotón antes de seguir andando.
const STOMP_REST_TIME := 0.15
const SPIN_SPEED := 1.2
## Pedazos en los que se rompe al destruirlo (ver _add_debris).
const DEBRIS_PIECES := 12

static var _shared_mesh: ArrayMesh
static var _mat: StandardMaterial3D

var _steps_left := 0
## Tiempo desde que empezó el pisotón (< 0 = no está pisoteando).
var _stomp_time := -1.0
var _stomp_landed := false
var _time := 0.0
var _rng := RandomNumberGenerator.new()
var _mesh: MeshInstance3D


func _init() -> void:
	lethal = true
	step_time = STEP_TIME
	float_height = RADIUS + 0.04
	_rng.randomize()
	_steps_left = _rng.randi_range(PLANT_MIN_STEPS, PLANT_MAX_STEPS)


func _choose_next() -> Vector2i:
	var options: Array[Vector2i] = []
	for dir in DIRS:
		if dir != -heading and _can_enter(cell + dir):
			options.append(cell + dir)
	if options.is_empty():
		return cell - heading if heading != Vector2i.ZERO and _can_enter(cell - heading) else cell
	return options[_rng.randi_range(0, options.size() - 1)]


func _on_arrived() -> void:
	_steps_left -= 1
	if _steps_left > 0 or level.holes_of(self) >= MAX_HOLES:
		return
	# Si su casilla no vale, lo intenta en el paso siguiente.
	if not level.can_crack(cell):
		return
	_stomp_time = 0.0
	_stomp_landed = false
	_wait = STOMP_RISE_TIME + STOMP_FALL_TIME + STOMP_RECOVER_TIME + STOMP_REST_TIME


## Cae el pisotón: agrieta su casilla (si sigue valiendo; si no, lo vuelve a
## intentar en el paso siguiente).
func _stomp_impact() -> void:
	if level.crack_floor(cell, self):
		_steps_left = _rng.randi_range(PLANT_MIN_STEPS, PLANT_MAX_STEPS)


func _dissolve_color() -> Color:
	return COLOR.lightened(0.35)


func _build_visual() -> Node3D:
	if _shared_mesh == null:
		_mat = _make_material(COLOR, 0.15)
		_mat.emission = GLOW_COLOR
		_mat.roughness = 0.85
		_shared_mesh = _build_truncated_octahedron(RADIUS)
	var root := Node3D.new()
	_mesh = MeshInstance3D.new()
	_mesh.mesh = _shared_mesh
	_mesh.set_surface_override_material(0, _mat)
	root.add_child(_mesh)
	return root


## Tierra y roca: se rompe en pedazos de su forma con un sonido de cristal y
## metal.
func _add_debris(debris: EnemyDebris, center: Vector3) -> void:
	_burst(debris, _shared_mesh, _mat, center, DEBRIS_PIECES, 0.2, 0.42, RADIUS, RADIUS * 0.4,
		1.8, 3.8, false)


func _animate(delta: float) -> void:
	_time += delta
	var bob := absf(sin(_time * BOB_SPEED)) * BOB_HEIGHT if _moving else 0.0
	var height := 0.0
	var squash := 0.0
	var spin := SPIN_SPEED
	if _stomp_time >= 0.0:
		_stomp_time += delta
		var t := _stomp_time
		spin *= 3.0
		if t < STOMP_RISE_TIME:
			# Sube frenando (como Tween.TRANS_QUAD / EASE_OUT).
			var k := t / STOMP_RISE_TIME
			height = STOMP_HEIGHT * (1.0 - (1.0 - k) * (1.0 - k))
		elif t < STOMP_RISE_TIME + STOMP_FALL_TIME:
			# Cae acelerando (TRANS_QUAD / EASE_IN).
			var k := (t - STOMP_RISE_TIME) / STOMP_FALL_TIME
			height = STOMP_HEIGHT * (1.0 - k * k)
		else:
			if not _stomp_landed:
				_stomp_landed = true
				_stomp_impact()
			# Se recupera del aplastamiento (TRANS_SINE / EASE_OUT).
			var k := minf((t - STOMP_RISE_TIME - STOMP_FALL_TIME) / STOMP_RECOVER_TIME, 1.0)
			squash = STOMP_SQUASH * (1.0 - sin(k * PI * 0.5))
			spin = SPIN_SPEED
			if k >= 1.0:
				_stomp_time = -1.0
	_mesh.scale = Vector3(1.0 + squash * 0.5, 1.0 - squash, 1.0 + squash * 0.5)
	_visual.position.y = float_height + bob + height - squash * RADIUS
	_mesh.rotate_y(spin * delta)


## Octaedro truncado de caras planas (6 cuadrados y 8 hexágonos) con
## vértices a `radius` del centro: los vértices son las permutaciones de
## (0, ±1, ±2); cada cara es la de los vértices más alineados con su normal.
static func _build_truncated_octahedron(radius: float) -> ArrayMesh:
	var verts: Array[Vector3] = []
	for a: float in [-1.0, 1.0]:
		for b: float in [-2.0, 2.0]:
			verts.append(Vector3(0, a, b))
			verts.append(Vector3(0, b, a))
			verts.append(Vector3(a, 0, b))
			verts.append(Vector3(b, 0, a))
			verts.append(Vector3(a, b, 0))
			verts.append(Vector3(b, a, 0))
	var normals: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN,
		Vector3.FORWARD, Vector3.BACK]
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				normals.append(Vector3(x, y, z).normalized())
	var factor := radius / sqrt(5.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in normals:
		var best := -INF
		for p in verts:
			best = maxf(best, p.dot(n))
		var face: Array[Vector3] = []
		for p in verts:
			if p.dot(n) > best - 0.01:
				face.append(p)
		# Ordena los vértices alrededor de la normal y triangula en abanico.
		var first: Vector3 = face[0]
		var u := (first - n * first.dot(n)).normalized()
		var v := n.cross(u)
		face.sort_custom(func(p: Vector3, q: Vector3) -> bool:
			return atan2(p.dot(v), p.dot(u)) < atan2(q.dot(v), q.dot(u)))
		for i in range(1, face.size() - 1):
			_add_flat_triangle(st, face[0] * factor, face[i] * factor, face[i + 1] * factor)
	return st.commit()
