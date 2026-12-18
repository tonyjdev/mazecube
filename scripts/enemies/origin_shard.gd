class_name OriginShard
extends Enemy
## Fragmento: el patrullero de El Origen (ver OriginBoss), uno de los
## octaedros que flotan a su alrededor en el mapa de niveles. No sigue ninguna
## ruta: va recto hasta que algo lo para y sale hacia otro lado al azar.

const STEP_TIME := 0.5
const TURN_CHANCE := 0.12
const COLOR := Color(1.0, 0.12, 0.45)
const SPIN_SPEED := 3.0

static var _mesh: ArrayMesh
static var _light: StandardMaterial3D

var _time := randf() * 6.0


func _init() -> void:
	drops_coins = false
	step_time = STEP_TIME
	float_height = 0.55


func _choose_next() -> Vector2i:
	var ahead := cell + heading
	if heading != Vector2i.ZERO and _can_enter(ahead) and randf() > TURN_CHANCE:
		return ahead
	var options: Array[Vector2i] = []
	for dir in DIRS:
		if dir != -heading and _can_enter(cell + dir):
			options.append(cell + dir)
	if options.is_empty():
		return cell - heading
	return options.pick_random()


func _passable(target: Vector2i) -> bool:
	return level.boss != null and level.boss.in_territory(target) and super(target)


func _build_visual() -> Node3D:
	if _mesh == null:
		_light = HydraHead._glow(COLOR)
		var half := BlockMesh.prism(0.3, 0.0, 0.34, 4)
		_mesh = BlockMesh.merge([
			[0, half, Vector3(0, 0.22, 0)],
			[0, half, Vector3(0, -0.22, 0), Vector3.ONE, Vector3(PI, 0, 0)],
			[1, BlockMesh.prism(0.27, 0.27, 0.1, 4), Vector3.ZERO],
		], [OriginBoss.dark_material(), _light])
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = _mesh
	root.add_child(body)
	return root


func _add_debris(debris: EnemyDebris, center: Vector3) -> void:
	OriginBoss.shatter(debris, center, _light)


func _animate(delta: float) -> void:
	_time += delta
	_visual.position.y += sin(_time * 3.0) * 0.05
	_visual.rotation.y += SPIN_SPEED * delta
