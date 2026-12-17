class_name CrystalSweep
extends Node3D
## Rayo giratorio de El Guardián de cristal (ver docs/jefe_guardian.md): sale
## del ojo y gira como la aguja de un reloj hasta SWEEP radianes.
##
## - Avisa WARN_TIME segundos, quieto, con una línea fina. Unas flechas en el
##   suelo van siempre por delante de él y enseñan hacia dónde gira.
## - Después gira a SPEED y mata a lo que toque (ver Level.burn).
## - Lo paran los espejos, estén como estén: detrás de uno se está a salvo.
##   Nunca sale de la zona del jefe.

const WARN_TIME := 1.0
const SPEED := deg_to_rad(30.0)
const SWEEP := PI
const FADE_TIME := 0.2
## Medio ancho de un espejo para el rayo.
const MIRROR_HALF := 0.5
## Distancia del centro del Guardián a la que empieza.
const START := 0.4
const ARROWS := 3
const ARROW_GAP := deg_to_rad(13.0)
const ARROW_RADII: Array[float] = [2.2, 4.0]

var level: Level
var center := Vector2.ZERO
var area := Rect2i()

var _from := 0.0
var _turn := 1.0
var _time := 0.0
var _left := FADE_TIME
var _ending := false
var _pivot: Node3D
var _mark: MeshInstance3D
var _strips: Array[MeshInstance3D] = []
var _mats: Array[StandardMaterial3D] = []
var _alphas: Array[float] = []


## `from` es el ángulo inicial (en el tablero, 0 = derecha) y `turn`, 1 o -1.
static func create(boss: Boss, from: float, turn: float) -> CrystalSweep:
	var sweep := CrystalSweep.new()
	sweep.level = boss.level
	sweep.center = Vector2(boss.home())
	sweep.area = boss.area
	sweep._from = from
	sweep._turn = turn
	sweep._build()
	return sweep


static func total_time() -> float:
	return WARN_TIME + SWEEP / SPEED


func is_warning() -> bool:
	return not _ending and _time < WARN_TIME


## Se apaga, esté como esté.
func cancel() -> void:
	_ending = true


func angle() -> float:
	return angle_in(0.0)


## Ángulo que tendrá dentro de `seconds` segundos.
func angle_in(seconds: float) -> float:
	return _from + _turn * clampf((_time + seconds - WARN_TIME) * SPEED, 0.0, SWEEP)


## Estará girando dentro de `seconds` segundos.
func burns_in(seconds: float) -> bool:
	var at := _time + seconds
	return not _ending and at >= WARN_TIME and at < total_time()


## Recorrido con ese ángulo, hasta el primer espejo o el borde de la zona.
func path(at: float) -> Array[Vector2]:
	var dir := Vector2.from_angle(at)
	var low := Vector2(area.position) - Vector2.ONE * 0.5
	var high := Vector2(area.end) - Vector2.ONE * 0.5
	var length := INF
	for axis in 2:
		if absf(dir[axis]) > 0.001:
			length = minf(length, ((high if dir[axis] > 0.0 else low)[axis] - center[axis]) / dir[axis])
	for mirror: Mirror in level.mirrors():
		var offset := Vector2(mirror.cell) - center
		var along := offset.dot(dir)
		if along > 0.0 and absf(offset.cross(dir)) < MIRROR_HALF:
			length = minf(length, along)
	var line: Array[Vector2] = [center + dir * START, center + dir * maxf(length, START + 0.01)]
	return line


func _process(delta: float) -> void:
	if level.are_enemies_frozen():
		return
	_time += delta
	if _time >= total_time():
		cancel()
	if _ending:
		_left -= delta
		if _left <= 0.0:
			queue_free()
			return
		for i in _mats.size():
			_mats[i].albedo_color.a = _alphas[i] * _left / FADE_TIME
		return
	var line := path(angle())
	if not is_warning():
		level.burn(line)
	_show_line(line)


func _show_line(line: Array[Vector2]) -> void:
	_pivot.rotation.y = -angle()
	var length := line[0].distance_to(line[1])
	var warning := is_warning()
	for strip in _strips:
		strip.visible = warning == (strip == _mark)
		strip.scale.x = length
		strip.position.x = START + length * 0.5
	if warning:
		_mark.scale.z = lerpf(CrystalBeam.MARK_WIDTH.x, CrystalBeam.MARK_WIDTH.y, _time / WARN_TIME)


## Todo cuelga de _pivot, que apunta el rayo hacia su +X local.
func _build() -> void:
	position = Vector3(center.x, 0.0, center.y) * Level.CELL_SIZE
	_pivot = Node3D.new()
	add_child(_pivot)
	_mark = _add_strip(1.0, 0.0, CrystalBeam.MARK_HEIGHT, CrystalBeam.COLOR, 0.9)
	_add_strip(CrystalBeam.CORE_WIDTH, CrystalBeam.CORE_WIDTH, CrystalBeam.HEIGHT, Color.WHITE, 1.0)
	_add_strip(CrystalBeam.HALO_WIDTH, CrystalBeam.HALO_WIDTH * 0.7, CrystalBeam.HEIGHT, CrystalBeam.COLOR, 0.45)
	_add_strip(CrystalBeam.GLOW_WIDTH, 0.0, CrystalBeam.MARK_HEIGHT, CrystalBeam.COLOR, 0.35)
	for i in ARROWS:
		var mat := _material(CrystalBeam.COLOR, 0.75 - 0.2 * i)
		var arrow := PrismMesh.new()
		arrow.size = Vector3(0.36, 0.7, 0.01)
		arrow.material = mat
		for radius in ARROW_RADII:
			var arm := Node3D.new()
			arm.rotation.y = -_turn * ARROW_GAP * (i + 1) * ARROW_RADII[0] / radius * 1.4
			_pivot.add_child(arm)
			var part := MeshInstance3D.new()
			part.mesh = arrow
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			part.position = Vector3(radius, CrystalBeam.MARK_HEIGHT, 0)
			# Tumbada en el suelo, con la punta hacia donde gira.
			part.rotation.x = PI * 0.5 * _turn
			arm.add_child(part)
	_show_line(path(angle()))


func _add_strip(width: float, thickness: float, height: float, color: Color, alpha: float) -> MeshInstance3D:
	var strip := MeshInstance3D.new()
	var mat := _material(color, alpha)
	if thickness > 0.0:
		var box := BoxMesh.new()
		box.size = Vector3(1.0, thickness, width)
		box.material = mat
		strip.mesh = box
	else:
		var plane := PlaneMesh.new()
		plane.size = Vector2(1.0, width)
		plane.material = mat
		strip.mesh = plane
	strip.position.y = height
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pivot.add_child(strip)
	_strips.append(strip)
	return strip


func _material(color: Color, alpha: float) -> StandardMaterial3D:
	var mat := CrystalBeam._glow_material(color, alpha)
	_mats.append(mat)
	_alphas.append(alpha)
	return mat
