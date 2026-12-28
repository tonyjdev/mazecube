class_name Ending
extends Node3D
## Desenlace del juego (ver docs/desenlace.md): tras la explosión de El Origen
## (OriginFinale), el paisaje de la introducción (MountainLand), corrompido entero
## y bajo un cielo oscuro, se limpia desde la montaña hasta el cubo y sale el sol.
## Después suben los créditos (EndCredits) sobre el paisaje y se vuelve al menú.
##
## Es su propia escena (GameState.show_ending). Tocar la pantalla lleva directamente
## a los créditos; Atrás también y, en ellos, sale al menú.

const SKIP_AFTER := 1.0
## Momentos de la secuencia (segundos).
const HEAL_AT := 3.0
const SKY_AT := 6.0
## La limpieza llega al alto del cubo, donde va más despacio, y acaba.
const NEAR_AT := 8.6
const HEALED_AT := 12.0
const SUNNY_AT := 13.0
const HOP_AT := 13.2
const END_AT := 16.0
const HOP_TIME := 0.55

const DARK_SKY := Color(0.16, 0.12, 0.23)
const BLUE_SKY := Color(0.36, 0.67, 0.96)
const SUN_COLOR := Color(1.0, 0.88, 0.50)
## Distancias a la cima (ver MountainLand): hasta dónde llega la limpieza en las
## tierras lejanas y entre cuáles está el alto del cubo.
const FAR_END := 450.0
const HILL_RANGE := Vector2(300.0, 390.0)
const CUBE_DISTANCE := 341.0
const SUN_FROM := Vector3(150.0, -60.0, -400.0)
const SUN_TO := Vector3(150.0, 112.0, -400.0)

var _time := 0.0
var _done := false
var _leaving := false
var _next_cue := 0
var _rng := RandomNumberGenerator.new()
var _environment: Environment
var _camera: Camera3D
var _land: MountainLand
var _cloud_mat: ShaderMaterial
var _clouds: Node3D
var _sun: Node3D
var _halo_mat: ShaderMaterial
var _credits: EndCredits
var _music: AudioStream

## Sonidos de la secuencia: [segundo, qué hacer].
var _cues: Array[Array] = [
	[0.4, func() -> void: Sfx.play("origin_rumble", 0.0, -8.0)],
	[HEAL_AT, func() -> void: Sfx.play("powerup", 0.0, -4.0)],
	[SKY_AT, _play_music],
	[HOP_AT, func() -> void: Sfx.play("bounce", 0.0, -4.0)],
	[HOP_AT + HOP_TIME, func() -> void: Sfx.play("bounce", 0.0, -6.0)],
]


func _ready() -> void:
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_COLOR
	var world := WorldEnvironment.new()
	world.environment = _environment
	add_child(world)
	_camera = Camera3D.new()
	_camera.far = 900.0
	_camera.fov = 50.0
	add_child(_camera)
	_camera.current = true
	_land = MountainLand.new()
	add_child(_land)
	# Todo corrompido desde el principio.
	_land.far_mat.set_shader_parameter("front", 10000.0)
	_land.hill_mat.set_shader_parameter("front", 10000.0)
	_land.hill_mat.set_shader_parameter("spread", 3.0)
	_build_sky()
	# Cargada ya, con la pantalla en negro: hacerlo a mitad daba un tirón.
	_music = load(Music.DIR + "menu.ogg")
	_update()
	GameState.fade_from_black()


## Sol cuadrado con su resplandor y nubes de bloques.
func _build_sky() -> void:
	_sun = Node3D.new()
	add_child(_sun)
	_halo_mat = ShaderMaterial.new()
	_halo_mat.shader = Shader.new()
	_halo_mat.shader.code = Intro.HALO_SHADER
	_halo_mat.set_shader_parameter("tint", SUN_COLOR)
	_halo_mat.set_shader_parameter("core", 0.0)
	var halo := MeshInstance3D.new()
	halo.mesh = QuadMesh.new()
	halo.scale = Vector3.ONE * 210.0
	halo.material_override = _halo_mat
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sun.add_child(halo)
	var disc := MeshInstance3D.new()
	disc.mesh = QuadMesh.new()
	disc.scale = Vector3.ONE * 34.0
	disc.position.z = 1.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.95, 0.72)
	disc.material_override = mat
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sun.add_child(disc)

	_rng.seed = 31
	_cloud_mat = VoxelMesh.make_material()
	_cloud_mat.set_shader_parameter("light_dir", MountainLand.LIGHT_DIR)
	var builder := VoxelMesh.new()
	for i in 15:
		# Sin tapar el sol.
		var low := i in [9, 10, 11]
		var center := Vector3(-300.0 + i * 42.0 + _rng.randf_range(-14, 14), _rng.randf_range(48, 62) if low else _rng.randf_range(60, 125),
			_rng.randf_range(-370, -290))
		for k in 5:
			var size := Vector3(_rng.randf_range(16, 34), _rng.randf_range(5, 9), _rng.randf_range(10, 18))
			var at := center + Vector3(_rng.randf_range(-18, 18), _rng.randf_range(-3, 4), _rng.randf_range(-7, 7))
			builder.add_box(at.round(), size.round(), MountainLand.SNOW, 0.0, 0.0)
	_clouds = builder.build(_cloud_mat)
	add_child(_clouds)


func _play_music() -> void:
	Music.play("menu", 3.0)
	Music.set_muffled(false, 3.0)


# --- Secuencia --------------------------------------------------------------

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_go_back()
	elif not _done and event.is_pressed() and not event.is_echo() \
			and (event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventKey):
		get_viewport().set_input_as_handled()
		_skip()


func _go_back() -> void:
	if _credits:
		_credits.finish()
	else:
		_skip()


## Salta a los créditos, con todo ya limpio.
func _skip() -> void:
	if _time >= SKIP_AFTER and not _done:
		_time = maxf(_time, END_AT)
		_start_credits()


func _start_credits() -> void:
	_done = true
	_play_music()
	_credits = EndCredits.new()
	add_child(_credits)
	_credits.finished.connect(_leave)


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	await GameState.fade_to_black()
	GameState.go_to_menu()
	GameState.fade_from_black()


func _process(delta: float) -> void:
	# Un fotograma largo (al empezar) no se come un trozo de la secuencia.
	_time += minf(delta, 0.05)
	while not _done and _next_cue < _cues.size() and _time >= _cues[_next_cue][0]:
		(_cues[_next_cue][1] as Callable).call()
		_next_cue += 1
	_update()
	if _time >= END_AT and not _done:
		_start_credits()


func _update() -> void:
	# La limpieza sale de la cima y llega la última al cubo.
	var spread := clampf((_time - HEAL_AT) / (HEALED_AT - HEAL_AT), 0.0, 1.0)
	_land.far_mat.set_shader_parameter("heal", lerpf(-30.0, FAR_END, pow(spread, 1.3)))
	var heal := lerpf(HILL_RANGE.x, HILL_RANGE.y, clampf((_time - NEAR_AT) / (HEALED_AT - NEAR_AT), 0.0, 1.0))
	_land.hill_mat.set_shader_parameter("heal", heal)
	var day := smoothstep(SKY_AT, SUNNY_AT, _time)
	var sky := DARK_SKY.lerp(BLUE_SKY, day)
	_environment.background_color = sky
	_land.set_fog_color(sky)
	var light := lerpf(0.75, 1.08, day)
	_land.far_mat.set_shader_parameter("brightness", light)
	_land.hill_mat.set_shader_parameter("brightness", light)
	_cloud_mat.set_shader_parameter("brightness", lerpf(0.05, 1.0, day))
	_clouds.position.x = _time * 0.9
	_sun.position = SUN_FROM.lerp(SUN_TO, smoothstep(SKY_AT, END_AT, _time))
	_halo_mat.set_shader_parameter("strength", 0.5 * day)
	_move_cube(heal)
	# La cámara, detrás del cubo, sube la mirada hacia el cielo que se abre.
	var rise := smoothstep(HEAL_AT, SUNNY_AT, _time)
	_camera.position = Vector3(2.2, lerpf(7.0, 6.4, rise), lerpf(11.5, 13.5, rise))
	_camera.look_at(Vector3(-0.6, lerpf(2.9, 4.7, rise), -10.0))


## Apagado hasta que le llega la limpieza; con el sol da dos saltitos.
func _move_cube(heal: float) -> void:
	var awake := clampf((heal - CUBE_DISTANCE) / 25.0, 0.0, 1.0)
	_land.cube_mat.set_shader_parameter("brightness", lerpf(0.4, 1.0, awake) + 0.35 * sin(PI * awake))
	var hop := (_time - HOP_AT) / HOP_TIME
	var jump := absf(sin(PI * hop)) if hop > 0.0 and hop < 2.0 else 0.0
	# Se agacha antes de saltar y al caer.
	var squash := 0.0
	for at: float in [-0.15, 2.15]:
		squash += 0.16 * maxf(1.0 - absf(hop - at) / 0.3, 0.0)
	_land.cube.position = Vector3(0.0, 1.0 + jump * 0.8 - squash * 0.5, 0.0)
	_land.cube.scale = Vector3(1.0 + squash * 0.5, 1.0 - squash, 1.0 + squash * 0.5)
	_land.cube_shadow.position = Vector3(-0.08, 0.52, -0.05)
	_land.cube_shadow.scale = Vector3.ONE * (1.0 - jump * 0.25)
