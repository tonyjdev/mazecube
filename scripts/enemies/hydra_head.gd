class_name HydraHead
extends Biter
## Cabeza de La Hidra (ver HydraBoss): un cubo negro partido en dos que se abre
## como una boca, al final de un brazo de cubos que sale de una trampilla en lo
## alto de un muro. La Hidra decide cuándo y a quién muerde (ver Biter.strike).
##
## - Guardada (`awake` = false), la trampilla está cerrada y su cable apagado.
## - Al despertar, la trampilla se abre y la cabeza sale.
## - Clavada, un choque de frente (o un dash o un pisotón) la revienta. No suelta
##   monedas, y La Hidra la regenera más tarde.
## - Las luces dicen cómo está: azules en reposo, rojas al atacar y amarillas
##   clavada.

const OUT_TIME := 0.8
const STEM_PARTS := 20
const HEAD_SIZE := 0.72
const STEM_SIZE := 0.22
const DARK_COLOR := Color(0.07, 0.07, 0.11)
const PLATE_COLOR := Color(0.15, 0.15, 0.22)
const CALM_COLOR := Color(0.15, 0.80, 1.0)
const ATTACK_COLOR := Color(1.0, 0.10, 0.08)
const STUCK_COLOR := Color(1.0, 0.78, 0.15)
## Cable apagado y ancho.
const CABLE_OFF := Color(0.10, 0.13, 0.20)
const CABLE_WIDTH := 0.09
const CABLE_HEIGHT := 0.012
## Lo que tarda la luz en llegar del núcleo a la trampilla.
const PULSE_TIME := 0.5
const DEBRIS_PIECES := 20

var boss: HydraBoss
var awake := false

## 0 = guardada, 1 = fuera del todo.
var _out := 0.0
## Altura de la trampilla y cubos del brazo.
var _top := Level.WALL_HEIGHT
var _stem_count := STEM_PARTS
var _root: Node3D
var _arm: Node3D
var _doors: Array[MeshInstance3D] = []
var _light: StandardMaterial3D
var _dark: StandardMaterial3D
var _cable_mat: StandardMaterial3D
var _strips: Array[MeshInstance3D] = []
var _pulse: MeshInstance3D
## Recorrido del cable, del núcleo a la trampilla (casillas del tablero).
var _cable: Array[Vector2] = []


func _init() -> void:
	super()
	indestructible = true
	_stem_base = Vector3(0, Level.WALL_HEIGHT - 0.1, 0)
	_neck = HEAD_SIZE * 0.45
	_rear = Vector2(1.9, 0.45)
	_head_at = Vector3(0, 0.2, 0)


func setup(target_level: Level, start: Vector2i) -> void:
	super(target_level, start)
	_lay_cable()


func wake() -> void:
	awake = true
	state = State.REST
	_head_at = Vector3(0, 0.2, 0)
	Sfx.play("bars", 0.05, -4.0, 0.7)


## Lista para morder.
func is_ready() -> bool:
	return awake and _out >= 1.0 and state == State.REST


func is_busy() -> bool:
	return awake and state != State.REST


## Se suelta o deja de atacar y vuelve a su sitio.
func retreat() -> void:
	if is_busy() and state != State.RETRACT:
		_enter(State.RETRACT, RETRACT_TIME)


## La revientan: la trampilla se cierra.
func blow_up() -> void:
	var debris := EnemyDebris.new()
	debris.position = position
	level.add_child(debris)
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	_burst(debris, box, _dark, _head_at, DEBRIS_PIECES, 0.08, 0.24, 0.5, 0.25, 1.4, 3.6, false)
	_burst(debris, box, _light.duplicate(), _head_at, 8, 0.05, 0.1, 0.5, 0.25, 1.4, 3.6, false)
	for part in _stem:
		_burst(debris, box, _dark, part.position, 1, 0.14, 0.2, 0.5, 0.0, 0.3, 1.0, false)
	awake = false
	_out = 0.0
	_enter(State.REST, 0.0)


func take_hit() -> void:
	if state == State.STUCK:
		boss.head_hit(self)


func _on_bite() -> void:
	Sfx.play("hydra_bite", 0.06)
	boss.head_bit(_target)


## La trampilla está en un muro: solo cuenta la casilla que muerde.
func occupies(target: Vector2i) -> bool:
	return (state == State.BITE or state == State.STUCK) and target == _target


# --- Aspecto -----------------------------------------------------------------

func _build_visual() -> Node3D:
	_root = Node3D.new()
	_dark = _make_material(DARK_COLOR)
	_dark.metallic = 0.5
	_dark.roughness = 0.3
	var plate := _make_material(PLATE_COLOR)
	plate.metallic = 0.5
	_light = _glow(CABLE_OFF)
	var box := BoxMesh.new()
	# Trampilla: marco de luz, hueco y dos puertas que se apartan.
	var frame := []
	for side: float in [-1.0, 1.0]:
		frame.append([0, box, Vector3(side * 0.42, _top + 0.02, 0), Vector3(0.05, 0.05, 0.89)])
		frame.append([0, box, Vector3(0, _top + 0.02, side * 0.42), Vector3(0.89, 0.05, 0.05)])
	var hole := StandardMaterial3D.new()
	hole.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hole.albedo_color = Color(0.01, 0.01, 0.02)
	frame.append([1, box, Vector3(0, _top + 0.005, 0), Vector3(0.8, 0.02, 0.8)])
	_add_merged(_root, frame, [_light, hole])
	for side: float in [-1.0, 1.0]:
		var door := _add_mesh(_root, box, plate, Vector3.ZERO)
		_doors.append(door)
		door.set_meta("side", side)
	_arm = Node3D.new()
	_root.add_child(_arm)
	for i in _stem_count:
		var lit := i % 3 == 1
		var part := _add_mesh(_arm, box, _light if lit else _dark, Vector3.ZERO)
		var mesh := BoxMesh.new()
		mesh.size = Vector3.ONE * STEM_SIZE * (0.75 if lit else 1.15)
		part.mesh = mesh
		_stem.append(part)
	_head = Node3D.new()
	_arm.add_child(_head)
	var tooth := CylinderMesh.new()
	tooth.top_radius = 0.0
	tooth.bottom_radius = 0.07
	tooth.height = 0.17
	tooth.radial_segments = 4
	tooth.rings = 1
	var half := HEAD_SIZE * 0.5
	for side: float in [1.0, -1.0]:
		var hinge := Node3D.new()
		hinge.position.z = half
		_head.add_child(hinge)
		_jaws.append(hinge)
		var jaw := [[0, box, Vector3(0, side * 0.15, -half), Vector3(HEAD_SIZE, 0.26, HEAD_SIZE)]]
		# Franja de luz alrededor del borde y dientes.
		jaw.append([1, box, Vector3(0, side * 0.045, -half), Vector3(HEAD_SIZE + 0.03, 0.035, HEAD_SIZE + 0.03)])
		for k in 3:
			for at: Vector3 in [Vector3((k - 1) * 0.22, 0, -HEAD_SIZE + 0.06), Vector3((k - 1) * 0.28, 0, -half)]:
				if k == 1 and at.z == -half:
					continue
				jaw.append([2, tooth, at - Vector3(0, side * 0.05, 0), Vector3.ONE,
					Vector3(PI if side > 0.0 else 0.0, PI * 0.25, 0)])
		if side > 0.0:
			# Visor y placas, sobre la mandíbula de arriba: se ve hacia dónde mira.
			jaw.append([1, box, Vector3(0, 0.27, -HEAD_SIZE * 0.82), Vector3(0.44, 0.07, 0.11)])
			jaw.append([2, box, Vector3(0, 0.29, -HEAD_SIZE * 0.36), Vector3(0.36, 0.08, 0.34)])
		_add_merged(hinge, jaw, [_dark, _light, plate])
	_build_mark(_root)
	return _root


## Varias piezas en una sola malla (ver BlockMesh).
func _add_merged(parent: Node3D, parts: Array, materials: Array) -> void:
	var part := MeshInstance3D.new()
	part.mesh = BlockMesh.merge(parts, materials)
	parent.add_child(part)


## Cable de luz por el suelo, en ángulo recto, del núcleo a la trampilla.
func _lay_cable() -> void:
	var from := Vector2(boss.home() - cell)
	_cable_mat = _glow(CABLE_OFF)
	# El tramo final entra de frente en el muro de la trampilla.
	var above := boss.area.position.x <= cell.x and cell.x < boss.area.end.x
	var corner := Vector2(0.0, from.y) if above else Vector2(from.x, 0.0)
	_cable = [from, corner, Vector2.ZERO]
	var box := BoxMesh.new()
	for i in 2:
		var a := _cable[i]
		var b := _cable[i + 1]
		if a.is_equal_approx(b):
			continue
		var strip := _add_mesh(self, box, _cable_mat, _on_floor((a + b) * 0.5))
		var size := (b - a).abs() * Level.CELL_SIZE + Vector2.ONE * CABLE_WIDTH
		strip.scale = Vector3(size.x, 0.01, size.y)
		_strips.append(strip)
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pulse = _add_mesh(self, box, _glow(ATTACK_COLOR), Vector3.ZERO)
	_pulse.scale = Vector3(0.24, 0.06, 0.24)
	_pulse.visible = false


func _on_floor(at: Vector2) -> Vector3:
	return Vector3(at.x * Level.CELL_SIZE, CABLE_HEIGHT, at.y * Level.CELL_SIZE)


func _rest_pose() -> Dictionary:
	var inward := Vector2(boss.home() - cell).normalized()
	var look := Vector3(inward.x, -0.2, inward.y)
	if cube and cube.is_alive():
		var to_cube := cube_position() - Vector2(cell)
		if to_cube.length() > 0.1:
			look = Vector3(to_cube.x, -0.2 * to_cube.length(), to_cube.y).normalized()
	var sway := Vector3(sin(_time * 1.4), 0.4 * sin(_time * 2.1), cos(_time * 1.1)) * 0.09
	return {"at": Vector3(inward.x * 0.35, lerpf(0.2, 1.55, _out), inward.y * 0.35) + sway * _out, "dir": look,
		"open": 0.1 + 0.08 * sin(_time * 2.0)}


func _animate(delta: float) -> void:
	_out = move_toward(_out, 1.0 if awake else 0.0, delta / OUT_TIME)
	super(delta)
	_arm.visible = awake
	var gap := minf(_out * 2.0, 1.0)
	for door in _doors:
		var side: float = door.get_meta("side")
		var width := lerpf(0.4, 0.06, gap)
		door.scale = Vector3(width, 0.05, 0.8)
		door.position = Vector3(side * (0.4 - width * 0.5), _top + 0.02, 0)
	var color := CALM_COLOR
	match state:
		State.WARN, State.BITE:
			color = ATTACK_COLOR
		State.STUCK:
			color = STUCK_COLOR
	if not awake:
		color = CABLE_OFF
	_tint(_light, color, delta)
	_tint(_cable_mat, color, delta)
	# Donde comparten tramo, encima el más importante.
	var rank := 0 if not awake else (1 if state == State.REST or state == State.RETRACT else 2)
	for strip in _strips:
		strip.position.y = CABLE_HEIGHT + 0.004 * rank
	# La luz sale del núcleo en cuanto empieza el aviso.
	var run := (_warn_total - _state_left) / PULSE_TIME
	_pulse.visible = state == State.WARN and run < 1.0
	if _pulse.visible:
		var first := _cable[0].distance_to(_cable[1])
		var total := first + _cable[1].distance_to(_cable[2])
		var gone := run * total
		var at := _cable[0].move_toward(_cable[1], gone) if gone < first \
			else _cable[1].move_toward(_cable[2], gone - first)
		_pulse.position = _on_floor(at) + Vector3.UP * 0.03


static func _tint(material: StandardMaterial3D, color: Color, delta: float) -> void:
	material.albedo_color = material.albedo_color.lerp(color, minf(1.0, delta * 9.0))
	material.emission = material.albedo_color


static func _glow(color: Color) -> StandardMaterial3D:
	return _make_material(color, 1.3)
