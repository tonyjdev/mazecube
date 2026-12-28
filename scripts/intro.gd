class_name Intro
extends Node3D
## Introducción del juego (ver docs/introduccion.md): un planeta de bloques en
## calma, una sombra que lo cubre, un rayo que se posa en él desde fuera de plano
## y la corrupción que lo invade; después, ya en la superficie, un cubo blanco
## despierta, ve cómo se extiende por una montaña lejanísima y avanza hacia ella. Sin texto y sin
## enseñar quién llega.
##
## La lanza el menú (Menu._play_intro) la primera vez que se pulsa Jugar y desde
## Opciones. Emite `finished` al acabar o al tocar la pantalla para saltarla, y
## sigue animándose hasta que el menú la quita tras el fundido.
## Los decorados son mallas únicas (VoxelMesh) construidas en _ready.

signal finished

const SKIP_AFTER := 1.0
## Momentos de la secuencia (segundos).
const SHADOW_AT := 0.8
const HIT_AT := 8.5
const ZOOM_AT := 15.5
const LAND_AT := 18.0
const WAKE_AT := 22.0
const ROLL_AT := 26.5
const END_AT := 30.5
## Fundido a negro del final, con el cubo aún rodando (al saltarla, el normal).
const END_FADE := 1.2

const SPACE_COLOR := Color(0.020, 0.018, 0.045)
const CLOUD_COLOR := Color(0.86, 0.82, 0.93)
const BEAM_COLOR := OriginBoss.LIGHT_COLOR
const AIR_COLOR := Color(0.30, 0.60, 1.0)

## Planeta: radio del mar, y dónde se posa el rayo y a dónde se acerca la cámara
## (direcciones desde el centro, con el planeta ya parado).
const SEA_RADIUS := 12.0
const HIT_DIR := Vector3(-0.50, 0.52, 0.69)
const TARGET_DIR := Vector3(0.45, -0.18, 0.87)

const STEP_TIME := 0.55

const HALO_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.3, 0.6, 1.0);
uniform float strength = 0.5;
uniform float core = 0.45;
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = tint;
	// Al sumar en lineal (Mobile) la luz se ve más ancha y más fuerte.
	float falloff = OUTPUT_IS_SRGB ? 2.0 : 3.5;
	ALPHA = min(strength * pow(1.0 - smoothstep(core, 1.0, r), falloff), 1.0);
}
"""

var _time := 0.0
var _done := false
var _shake := 0.0
var _landed := false
var _next_cue := 0
var _steps := 0
var _rng := RandomNumberGenerator.new()
var _environment: Environment
var _camera: Camera3D
var _flash: ColorRect

var _space: Node3D
var _planet: Node3D
var _planet_mat: ShaderMaterial
var _halo_mat: ShaderMaterial
var _beam: Node3D
var _blast: MeshInstance3D
var _blast_mat: ShaderMaterial

var _land: MountainLand

## Sonidos y golpes de la secuencia: [segundo, qué hacer].
var _cues: Array[Array] = [
	[SHADOW_AT, func() -> void:
		Music.set_muffled(true, 1.5)
		Sfx.play("origin_rumble")],
	[HIT_AT - 1.2, func() -> void: Sfx.play("origin_warn", 0.0, -4.0)],
	[HIT_AT, _on_hit],
	[HIT_AT + 3.0, func() -> void: Sfx.play("origin_rumble", 0.0, -3.0)],
	[LAND_AT + 0.8, func() -> void: Sfx.play("origin_rumble", 0.0, -6.0)],
	[WAKE_AT, func() -> void: Sfx.play("powerup", 0.0, -4.0)],
	[WAKE_AT + 0.6, func() -> void: Sfx.play("bounce", 0.0, -4.0)],
	[WAKE_AT + 2.0, func() -> void: Sfx.play("origin_rumble", 0.0, -6.0)],
]


func _ready() -> void:
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_COLOR
	_environment.background_color = SPACE_COLOR
	var world := WorldEnvironment.new()
	world.environment = _environment
	add_child(world)
	_camera = Camera3D.new()
	_camera.far = 700.0
	add_child(_camera)
	_camera.current = true
	_build_space()
	_build_land()
	var layer := CanvasLayer.new()
	add_child(layer)
	_flash = ColorRect.new()
	_flash.color = Color(CLOUD_COLOR, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_flash)
	_update()


# --- Decorados --------------------------------------------------------------

func _build_space() -> void:
	_space = Node3D.new()
	add_child(_space)
	_rng.seed = 11
	_build_stars()
	_halo_mat = ShaderMaterial.new()
	_halo_mat.shader = Shader.new()
	_halo_mat.shader.code = HALO_SHADER
	var halo := _add_glow_quad(_halo_mat)
	halo.position.z = -6.0
	halo.scale = Vector3.ONE * 48.0

	# El eje, algo inclinado; el planeta gira dentro de él.
	var axis := Node3D.new()
	axis.rotation = Vector3(0.25, 0.0, -0.3)
	_space.add_child(axis)
	_planet = Node3D.new()
	axis.add_child(_planet)
	_planet_mat = VoxelMesh.make_material()
	_planet_mat.set_shader_parameter("spread", 0.045)
	var hit := axis.basis.inverse() * HIT_DIR.normalized()
	_planet.add_child(_build_planet(hit))

	# El rayo entra por arriba a la izquierda, desde fuera de plano.
	_beam = Node3D.new()
	_space.add_child(_beam)
	var at := HIT_DIR.normalized() * (SEA_RADIUS + 1.0)
	var way := Vector3(-0.62, 0.74, 0.12).normalized()
	_beam.transform = Transform3D(Basis(Quaternion(Vector3.UP, way)), at - way * 1.5)
	_add_beam(_beam, 70.0, 1.0)
	_blast_mat = _halo_mat.duplicate()
	_blast = _add_glow_quad(_blast_mat)
	_blast.position = HIT_DIR.normalized() * (SEA_RADIUS + 2.0)
	_blast_mat.set_shader_parameter("core", 0.0)
	_blast.visible = false


## Cuadrado de luz redonda y suave, de lado 1, mirando a la cámara del espacio.
func _add_glow_quad(mat: ShaderMaterial) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = QuadMesh.new()
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_space.add_child(node)
	return node


func _build_stars() -> void:
	var stars := MultiMesh.new()
	stars.transform_format = MultiMesh.TRANSFORM_3D
	stars.use_colors = true
	stars.mesh = BlockMesh.box()
	stars.instance_count = 240
	for i in stars.instance_count:
		var at := Vector3(_rng.randf_range(-110, 110), _rng.randf_range(-60, 60), _rng.randf_range(-130, -90))
		stars.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * _rng.randf_range(0.18, 0.55)), at))
		stars.set_instance_color(i, Color(0.75, 0.8, 1.0).lerp(Color(1.0, 0.9, 0.75), _rng.randf()) \
			* _rng.randf_range(0.35, 1.0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = stars
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	node.material_override = mat
	_space.add_child(node)


## `hit`: dirección del impacto, en los ejes del planeta. La corrupción llega a
## cada bloque según su ángulo con ella (0 a 1, con algo de azar).
func _build_planet(hit: Vector3) -> MeshInstance3D:
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 0.045
	var cells := {}
	var ground: Array[Vector3i] = []
	var reach := int(SEA_RADIUS) + 4
	for x in range(-reach, reach + 1):
		for y in range(-reach, reach + 1):
			for z in range(-reach, reach + 1):
				var cell := Vector3i(x, y, z)
				var length := Vector3(cell).length()
				if length < SEA_RADIUS - 3.0 or length > reach:
					continue
				var dir := Vector3(cell) / length
				var height := noise.get_noise_3dv(dir * SEA_RADIUS * 1.6)
				var radius := SEA_RADIUS
				if height > 0.0:
					radius += 0.8 + floorf(height * 6.0)
				if length > radius:
					continue
				var color := _planet_color(dir, height, length)
				if length < SEA_RADIUS - 1.8:
					color.a = 0.0
				cells[cell] = color
				if height > 0.06 and height < 0.3 and length > radius - 0.8 and absf(dir.y) < 0.8:
					ground.append(cell)
	var arrival := func(cell: Vector3i) -> float:
		return _planet_arrival(Vector3(cell), hit)
	var builder := VoxelMesh.new()
	builder.add_cells(cells, arrival, _rng)
	# Árboles y púas, sobre bloques con la cara de fuera libre.
	for cell in ground:
		var up := _main_axis(Vector3(cell))
		if cells.has(cell + Vector3i(up)):
			continue
		var top := Vector3(cell) + up * 0.5
		var when := _planet_arrival(top, hit)
		var roll := _rng.randf()
		if roll < 0.20:
			builder.add_box(top + up * 0.35, Vector3.ONE * 0.7, MountainLand.LEAVES.lightened(_rng.randf() * 0.12), when, _rng.randf())
		elif roll < 0.38:
			var tall := _rng.randf_range(1.2, 3.0)
			var size := Vector3.ONE * 0.5 + up.abs() * (tall - 0.5)
			builder.add_box(top + up * tall * 0.5, size, MountainLand.ROCK, when, _rng.randf(), VoxelMesh.Kind.SPIKE, top)
	# Nubes: grupos planos de bloques por encima de las montañas.
	for i in 13:
		var dir := Vector3(_rng.randfn(), _rng.randfn() * 0.6, _rng.randfn()).normalized()
		var up := _main_axis(dir)
		for k in 5:
			var spot := dir * (SEA_RADIUS + 4.6) + Vector3(_rng.randf_range(-2, 2), _rng.randf_range(-1, 1),
				_rng.randf_range(-2, 2)) * (Vector3.ONE - up.abs())
			spot = spot.round()
			builder.add_box(spot, Vector3.ONE * 1.5 - up.abs() * 0.9, MountainLand.SNOW, _planet_arrival(spot, hit), _rng.randf())
	return builder.build(_planet_mat)


func _planet_color(dir: Vector3, height: float, length: float) -> Color:
	var color := MountainLand.SEA
	if absf(dir.y) > 0.86:
		color = MountainLand.SNOW
	elif height > 0.0:
		if length < SEA_RADIUS + 0.2 or height < 0.05:
			color = MountainLand.SAND
		elif height > 0.36:
			color = MountainLand.SNOW
		elif height > 0.28:
			color = MountainLand.ROCK
		else:
			color = MountainLand.GRASS if height < 0.17 else MountainLand.GRASS_DARK
	return color.lightened(_rng.randf() * 0.09)


func _planet_arrival(at: Vector3, hit: Vector3) -> float:
	return at.normalized().angle_to(hit) / PI + _rng.randf_range(-0.03, 0.03)


static func _main_axis(v: Vector3) -> Vector3:
	var axis := v.abs().max_axis_index()
	var result := Vector3.ZERO
	result[axis] = signf(v[axis])
	return result


## El paisaje, con el rayo sobre la montaña.
func _build_land() -> void:
	_land = MountainLand.new()
	_land.visible = false
	add_child(_land)
	var beam := Node3D.new()
	beam.position = MountainLand.PEAK_AT + Vector3.UP * (MountainLand.PEAK_HEIGHT - 1.0) * MountainLand.PEAK_BLOCK
	_land.add_child(beam)
	_add_beam(beam, 300.0, 3.0)


## Rayo vertical de `length` desde el origen de `parent`: un núcleo claro y dos
## capas de luz alrededor.
func _add_beam(parent: Node3D, length: float, width: float) -> void:
	for part: Array in [[0.35, Color(1.0, 0.85, 1.0)], [0.9, Color(BEAM_COLOR, 0.55)], [1.9, Color(BEAM_COLOR, 0.22)]]:
		var node := MeshInstance3D.new()
		node.mesh = BlockMesh.box()
		node.scale = Vector3(part[0] * width, length, part[0] * width)
		node.position.y = length * 0.5
		node.material_override = _glow_material(part[1])
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)


static func _glow_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = color
	return mat


# --- Secuencia --------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventKey) and event.is_pressed():
		get_viewport().set_input_as_handled()
		skip()


## Acaba antes de tiempo (al tocar la pantalla o con Atrás).
func skip() -> void:
	if _time >= SKIP_AFTER:
		_finish()


## Si ha llegado al final, sin saltarla.
func is_complete() -> bool:
	return _time >= END_AT


func _finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()


func _process(delta: float) -> void:
	# Un fotograma largo (al empezar) no se come un trozo de la secuencia.
	delta = minf(delta, 0.05)
	_time += delta
	while not _done and _next_cue < _cues.size() and _time >= _cues[_next_cue][0]:
		(_cues[_next_cue][1] as Callable).call()
		_next_cue += 1
	_shake = move_toward(_shake, 0.0, delta * 0.7)
	_update()
	if _time >= END_AT:
		_finish()


## El rayo se posa, sin explosión: es una invasión, el planeta sigue entero.
func _on_hit() -> void:
	_shake = 0.2
	Sfx.play("origin_beam", 0.0, -4.0)
	GameState.vibrate(GameState.VIBRATION_BOMB)


func _update() -> void:
	if _time >= LAND_AT and not _landed:
		_landed = true
		_space.visible = false
		_land.visible = true
		_environment.background_color = MountainLand.SKY_COLOR
	if _landed:
		_update_land()
	else:
		_update_space()
	# La pantalla se aclara al atravesar las nubes.
	var cloud := smoothstep(LAND_AT - 0.7, LAND_AT - 0.05, _time) if not _landed \
		else 1.0 - smoothstep(0.05, 1.3, _time - LAND_AT)
	_flash.color.a = cloud
	_camera.h_offset = _rng.randf_range(-1, 1) * _shake
	_camera.v_offset = _rng.randf_range(-1, 1) * _shake


func _update_space() -> void:
	# Gira cada vez más despacio y se para con el impacto.
	_planet.rotation.y = -0.055 * pow(maxf(HIT_AT - _time, 0.0), 1.4)
	var since := _time - HIT_AT
	# La sombra entra por la izquierda y se queda encima.
	var cover := smoothstep(SHADOW_AT, HIT_AT - 0.3, _time)
	_planet_mat.set_shader_parameter("shade_box", Vector4(lerpf(-32.0, -7.0, cover), lerpf(12.0, 5.0, cover), 17.0, 0.72))
	var spread := clampf(since / (LAND_AT - HIT_AT), 0.0, 1.0)
	_planet_mat.set_shader_parameter("front", -1.0 if since < 0.0 else 0.03 + 0.195 * pow(spread, 0.8))
	_halo_mat.set_shader_parameter("tint", AIR_COLOR.lerp(BEAM_COLOR, smoothstep(0.0, 0.6, spread) * 0.8))
	_halo_mat.set_shader_parameter("strength", lerpf(0.55, 0.32, cover))

	# El rayo: un hilo que avisa y que se ensancha poco a poco, con una luz suave
	# donde toca.
	_beam.visible = since > -1.2
	var open := smoothstep(0.0, 1.8, since)
	var width := lerpf(0.12, 1.0 + 0.06 * sin(_time * 9.0), open)
	_beam.scale = Vector3(width, 1.0, width)
	_blast.visible = since >= 0.0
	_blast.scale = Vector3.ONE * lerpf(3.0, 11.0 + 0.6 * sin(_time * 3.0), open)
	_blast_mat.set_shader_parameter("tint", BEAM_COLOR)
	_blast_mat.set_shader_parameter("strength", 0.8 * open)

	_camera.fov = 40.0
	var from := Vector3(0.0, 0.0, lerpf(60.0, 50.0, smoothstep(0.0, ZOOM_AT, _time)))
	var zoom := clampf((_time - ZOOM_AT) / (LAND_AT - ZOOM_AT), 0.0, 1.0)
	zoom = zoom * zoom * zoom
	var target := TARGET_DIR.normalized() * SEA_RADIUS
	_camera.position = from.lerp(target * 1.35, zoom)
	_camera.look_at(Vector3.ZERO.lerp(target, smoothstep(0.0, 0.5, zoom)))


func _update_land() -> void:
	var t := _time - LAND_AT
	# La corrupción baja por la montaña y empieza a salir a las tierras de
	# alrededor, siempre muy lejos del cubo.
	_land.far_mat.set_shader_parameter("front", 115.0 * clampf((t - 1.5) / (END_AT - LAND_AT - 1.5), 0.0, 1.0))
	_move_cube()
	# La cámara baja del cielo hasta quedar detrás del cubo y luego lo sigue,
	# quedándose un poco atrás.
	var down := smoothstep(0.0, 3.6, t)
	var follow := _land.cube.position.z * 0.8
	_camera.fov = 45.0
	_camera.position = Vector3(1.6, lerpf(19.0, 6.6, down), lerpf(14.0, 8.5, down) + follow)
	_camera.look_at(Vector3(-0.4, lerpf(0.0, 1.6, down), lerpf(-10.0, -8.0, down) + follow))


func _move_cube() -> void:
	var awake := _time - WAKE_AT
	# Dormido, apagado; al despertar da un destello y se queda encendido.
	_land.cube_mat.set_shader_parameter("brightness", 0.35 if awake < 0.0 \
		else lerpf(0.35, 1.0, smoothstep(0.0, 0.5, awake)) + 0.4 * exp(-awake * 3.0) * smoothstep(0.0, 0.2, awake))
	var rolled := maxf((_time - ROLL_AT) / STEP_TIME, 0.0)
	var step := floorf(rolled)
	var f := rolled - step
	if int(step) > _steps:
		_steps = int(step)
		Sfx.play("roll", 0.05)
	var at := Vector3(0.0, 1.0 + (sqrt(2.0) * 0.5 - 0.5) * sin(PI * f), -(step + f))
	# Aplastado (positivo) o estirado (negativo).
	var squash := 0.0
	if awake < 0.0 and awake > -0.9:
		# Tiembla antes de despertar.
		at.x += sin(_time * 40.0) * 0.025
	elif awake >= 0.0 and rolled == 0.0:
		# Un saltito al despertar; después se estira para ver qué pasa a lo lejos
		# y se agacha un momento antes de echar a rodar.
		at.y += sin(PI * clampf(awake / 0.6, 0.0, 1.0)) * 0.5
		squash = 0.15 * sin(PI * clampf((awake - 0.6) / 0.3, 0.0, 1.0))
		squash -= 0.2 * smoothstep(1.4, 1.9, awake) * (1.0 - smoothstep(3.0, 3.5, awake))
		squash += 0.12 * sin(PI * clampf((_time - ROLL_AT + 0.6) / 0.6, 0.0, 1.0))
	_land.cube.position = at - Vector3.UP * squash * 0.5
	_land.cube_shadow.position = Vector3(at.x - 0.08, 0.52, at.z - 0.05)
	_land.cube.rotation.x = -(step + f) * PI * 0.5
	_land.cube.scale = Vector3(1.0 + squash * 0.5, 1.0 - squash, 1.0 + squash * 0.5)
