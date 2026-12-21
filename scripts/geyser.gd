class_name Geyser
extends Node3D
## Géiser (Level.GEYSER_CHAR, zona V): un corro de piedras alrededor de un
## agujero húmedo del que sale un poco de vapor. Repite un ciclo:
## - CALM (CALM_TIME s): vapor suave. El cubo pasa por encima como por suelo.
## - WARN (WARN_TIME s): borbotea, salen chorritos cortos y las piedras
##   tiemblan. Todavía no lanza.
## - ERUPT (ERUPT_TIME s): un chorro alto de agua y vapor. Si el cubo entra
##   ahora, sale volando (Level.geyser_reach, RollingCube).
## Cada géiser empieza el ciclo en un punto distinto (según su casilla).
## Barato: las piedras son una sola malla compartida, el chorro un cilindro que
## se estira y el vapor, pocas partículas.

signal phase_changed(phase: int)

enum Phase { CALM, WARN, ERUPT }

const CALM_TIME := 3.0
const WARN_TIME := 0.9
const ERUPT_TIME := 1.9
const CYCLE := CALM_TIME + WARN_TIME + ERUPT_TIME
const JET_HEIGHT := 3.4
const JET_COLOR := Color(0.86, 0.93, 1.0, 0.55)
const STEAM_COLOR := Color(0.95, 0.97, 1.0, 0.6)
const HOLE_COLOR := Color(0.10, 0.11, 0.12)
const ROCK_COLORS := [Color(0.42, 0.40, 0.37), Color(0.50, 0.47, 0.43), Color(0.36, 0.35, 0.33)]

static var _rocks_mesh: ArrayMesh
static var _hole_mesh: CylinderMesh
static var _jet_mesh: CylinderMesh
static var _steam_mesh: BoxMesh

var phase := Phase.CALM
var _clock := 0.0
var _rocks: MeshInstance3D
var _jet: MeshInstance3D
var _steam: CPUParticles3D
var _spray: CPUParticles3D
var _launch_left := 0.0


static func create(variant: int) -> Geyser:
	_ensure_resources()
	var geyser := Geyser.new()
	geyser._clock = fmod(float(variant % 997) * 0.37, CYCLE)
	return geyser


## Está soplando: lanza al cubo que entre.
func is_erupting() -> bool:
	return phase == Phase.ERUPT


## Segundos que faltan para que empiece a soplar (0 si ya sopla).
func time_to_eruption() -> float:
	return maxf(CALM_TIME + WARN_TIME - _clock, 0.0) if phase != Phase.ERUPT else 0.0


## Acaba de lanzar al cubo: el chorro da un empujón más alto.
func launch() -> void:
	_launch_left = 0.35


static func _ensure_resources() -> void:
	if _rocks_mesh:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Corro de piedras de tamaños distintos alrededor del agujero.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4021
	for k in 9:
		var angle := TAU * k / 9.0 + rng.randf_range(-0.15, 0.15)
		var r := 0.36 + rng.randf_range(-0.03, 0.04)
		var size := Vector3(rng.randf_range(0.13, 0.2), rng.randf_range(0.07, 0.15), rng.randf_range(0.11, 0.17))
		_box(st, Vector3(cos(angle) * r, size.y * 0.5, sin(angle) * r), size, angle, ROCK_COLORS[k % 3])
	st.generate_normals()
	_rocks_mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	_rocks_mesh.surface_set_material(0, mat)
	_hole_mesh = CylinderMesh.new()
	_hole_mesh.top_radius = 0.24
	_hole_mesh.bottom_radius = 0.24
	_hole_mesh.height = 0.01
	_hole_mesh.radial_segments = 12
	var hole_mat := StandardMaterial3D.new()
	hole_mat.albedo_color = HOLE_COLOR
	hole_mat.roughness = 0.2
	_hole_mesh.material = hole_mat
	_jet_mesh = CylinderMesh.new()
	_jet_mesh.top_radius = 0.42
	_jet_mesh.bottom_radius = 0.2
	_jet_mesh.height = 1.0
	_jet_mesh.radial_segments = 10
	_jet_mesh.rings = 1
	_jet_mesh.cap_top = false
	_jet_mesh.cap_bottom = false
	var jet_mat := StandardMaterial3D.new()
	jet_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	jet_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	jet_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.7, Color(1, 1, 1, 0.7))
	var tex := GradientTexture2D.new()
	tex.gradient = fade
	tex.fill_from = Vector2(0, 1)
	tex.fill_to = Vector2(0, 0)
	tex.width = 4
	tex.height = 32
	jet_mat.albedo_texture = tex
	jet_mat.albedo_color = JET_COLOR
	_jet_mesh.material = jet_mat
	_steam_mesh = BoxMesh.new()
	_steam_mesh.size = Vector3(0.14, 0.14, 0.14)
	var steam_mat := StandardMaterial3D.new()
	steam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	steam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	steam_mat.vertex_color_use_as_albedo = true
	steam_mat.albedo_color = STEAM_COLOR
	_steam_mesh.material = steam_mat


static func _box(st: SurfaceTool, center: Vector3, size: Vector3, yaw: float, color: Color) -> void:
	var h := size * 0.5
	var basis := Basis(Vector3.UP, -yaw)
	var c := [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z), Vector3(-h.x, -h.y, h.z),
		Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	for face: Array in [[4, 7, 6, 5], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]]:
		st.set_color(color)
		for i: int in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(center + basis * c[face[i]])


func _ready() -> void:
	_rocks = MeshInstance3D.new()
	_rocks.mesh = _rocks_mesh
	_rocks.material_override = _rocks_mesh.surface_get_material(0)
	add_child(_rocks)
	var hole := MeshInstance3D.new()
	hole.mesh = _hole_mesh
	hole.position.y = 0.006
	hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hole)
	_jet = MeshInstance3D.new()
	_jet.mesh = _jet_mesh
	_jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_jet.visible = false
	add_child(_jet)
	_steam = _particles(6, 1.6, 0.5, 0.18)
	add_child(_steam)
	_steam.emitting = true
	_spray = _particles(22, 0.8, 5.5, 0.12)
	add_child(_spray)
	phase = _phase_at(_clock)


func _particles(amount: int, life: float, speed: float, spread_box: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = _steam_mesh
	p.amount = amount
	p.lifetime = life
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(spread_box, 0.02, spread_box)
	p.direction = Vector3.UP
	p.spread = 10.0
	p.gravity = Vector3(0, -2.0, 0)
	p.initial_velocity_min = speed * 0.7
	p.initial_velocity_max = speed
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.9))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = fade
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false
	p.position.y = 0.05
	return p


func _phase_at(t: float) -> Phase:
	if t < CALM_TIME:
		return Phase.CALM
	if t < CALM_TIME + WARN_TIME:
		return Phase.WARN
	return Phase.ERUPT


func _process(delta: float) -> void:
	_clock = fmod(_clock + delta, CYCLE)
	var now := _phase_at(_clock)
	if now != phase:
		phase = now
		_spray.emitting = phase == Phase.ERUPT
		phase_changed.emit(phase)
	_launch_left = maxf(_launch_left - delta, 0.0)
	var height := 0.0
	match phase:
		Phase.WARN:
			# Chorritos que suben y bajan y las piedras tiemblan.
			var t := (_clock - CALM_TIME) / WARN_TIME
			height = (0.15 + 0.45 * t) * absf(sin(_clock * 17.0))
			_rocks.position = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * 0.012 * t
		Phase.ERUPT:
			var t := (_clock - CALM_TIME - WARN_TIME) / ERUPT_TIME
			# Sube deprisa, se mantiene ondulando y baja al final.
			var envelope := minf(t / 0.12, 1.0) * minf((1.0 - t) / 0.2, 1.0)
			height = JET_HEIGHT * envelope * (0.92 + 0.08 * sin(_clock * 23.0)) + _launch_left * 3.0
			_rocks.position = Vector3.ZERO
		_:
			_rocks.position = Vector3.ZERO
	_jet.visible = height > 0.02
	if _jet.visible:
		_jet.scale = Vector3(1.0 + 0.06 * sin(_clock * 31.0), height, 1.0 + 0.06 * cos(_clock * 27.0))
		_jet.position.y = height * 0.5
