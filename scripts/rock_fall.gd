class_name RockFall
extends Node3D
## Desprendimiento (Level.ROCKFALL_CHAR, zona V): casilla donde caen rocas de
## lo alto. En el suelo hay siempre unas piedras sueltas y polvo, para que se
## sepa que ahí caen. Repite un ciclo fijo (las casillas de un mismo grupo lo
## llevan a la vez, ver Level):
## - CALM: nada; el cubo pasa como por suelo.
## - WARN (WARN_TIME s): la sombra de la roca crece en el suelo y caen unas
##   piedrecitas.
## - FALL (FALL_TIME s): la roca cae desde DROP_HEIGHT.
## - SETTLE (SETTLE_TIME s): la roca golpea, rebota un poco y se queda. Desde
##   que está a la altura del cubo hasta el final de SETTLE, mata
##   (is_dangerous).
## - BREAK (BREAK_TIME s): la roca se parte en pedazos que se deshacen. Ya no
##   hace daño.
## Barato: todo son cajas en mallas compartidas y pocas partículas.

signal phase_changed(phase: int)

enum Phase { CALM, WARN, FALL, SETTLE, BREAK }

const CALM_TIME := 3.6
const WARN_TIME := 1.2
const FALL_TIME := 0.45
const SETTLE_TIME := 0.35
const BREAK_TIME := 0.6
const CYCLE := CALM_TIME + WARN_TIME + FALL_TIME + SETTLE_TIME + BREAK_TIME
const DROP_HEIGHT := 8.0
## Altura del centro de la roca apoyada y altura (de su parte de abajo) por
## debajo de la cual ya toca al cubo.
const REST_HEIGHT := 0.4
const HIT_HEIGHT := 0.95
const SHADOW_COLOR := Color(0.05, 0.04, 0.03)
const SHADOW_ALPHA := 0.9
const ROCK_COLORS := [Color(0.34, 0.31, 0.28), Color(0.27, 0.25, 0.23), Color(0.40, 0.36, 0.32)]
const DEBRIS_COLOR := Color(0.40, 0.37, 0.34)

static var _rock_mesh: ArrayMesh
static var _debris_mesh: ArrayMesh
static var _shadow_mesh: PlaneMesh
static var _shadow_material: StandardMaterial3D
static var _piece_mesh: BoxMesh
static var _dust_mesh: BoxMesh

var phase := Phase.CALM
var _clock := 0.0
var _rock: MeshInstance3D
var _shadow: MeshInstance3D
var _shadow_mat: StandardMaterial3D
var _pebbles: CPUParticles3D
var _pieces: CPUParticles3D
var _dust: CPUParticles3D
var _spin := Vector3.ZERO


## `offset`: segundos de adelanto en el ciclo (lo da Level por grupo).
static func create(offset: float, variant: int) -> RockFall:
	_ensure_resources()
	var fall := RockFall.new()
	fall._clock = fposmod(offset, CYCLE)
	fall._spin = Vector3(1.3 + (variant % 3) * 0.4, 0.7 + (variant % 5) * 0.3, 0.9)
	return fall


## La roca está cayendo sobre la casilla o acaba de caer: mata al cubo.
func is_dangerous() -> bool:
	if phase == Phase.SETTLE:
		return true
	return phase == Phase.FALL and _rock.position.y - REST_HEIGHT < HIT_HEIGHT


static func _ensure_resources() -> void:
	if _rock_mesh:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Roca: tres bloques torcidos encajados.
	_box(st, Vector3(0, 0, 0), Vector3(0.78, 0.62, 0.7), Vector3(0.1, 0.3, 0.05), ROCK_COLORS[0])
	_box(st, Vector3(0.15, 0.17, -0.08), Vector3(0.52, 0.45, 0.55), Vector3(-0.2, 0.8, 0.15), ROCK_COLORS[1])
	_box(st, Vector3(-0.17, -0.1, 0.12), Vector3(0.5, 0.42, 0.48), Vector3(0.25, -0.5, -0.1), ROCK_COLORS[2])
	st.generate_normals()
	_rock_mesh = st.commit()
	_rock_mesh.surface_set_material(0, _vertex_material())
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Piedras sueltas en las esquinas de la casilla (siempre a la vista).
	var rng := RandomNumberGenerator.new()
	rng.seed = 7151
	for p: Vector2 in [Vector2(0.33, 0.3), Vector2(-0.36, 0.22), Vector2(0.28, -0.35), Vector2(-0.3, -0.32),
			Vector2(0.4, -0.05), Vector2(-0.05, 0.4)]:
		var s := Vector3(rng.randf_range(0.1, 0.17), rng.randf_range(0.06, 0.11), rng.randf_range(0.1, 0.16))
		_box(st, Vector3(p.x, s.y * 0.5, p.y), s, Vector3(0, rng.randf_range(0, TAU), 0),
			ROCK_COLORS[rng.randi() % 3].darkened(0.1))
	st.generate_normals()
	_debris_mesh = st.commit()
	_debris_mesh.surface_set_material(0, _vertex_material())
	_shadow_mesh = PlaneMesh.new()
	_shadow_mesh.size = Vector2.ONE * 0.9
	var soft := Gradient.new()
	soft.set_color(0, Color(1, 1, 1, 1))
	soft.set_color(1, Color(1, 1, 1, 0))
	soft.add_point(0.6, Color(1, 1, 1, 0.85))
	var tex := GradientTexture2D.new()
	tex.gradient = soft
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	_shadow_material = StandardMaterial3D.new()
	_shadow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_material.albedo_texture = tex
	_shadow_material.albedo_color = Color(SHADOW_COLOR, 0.0)
	_piece_mesh = BoxMesh.new()
	var piece_mat := StandardMaterial3D.new()
	piece_mat.albedo_color = ROCK_COLORS[0]
	_piece_mesh.size = Vector3(0.2, 0.16, 0.18)
	piece_mat.roughness = 1.0
	_piece_mesh.material = piece_mat
	_dust_mesh = BoxMesh.new()
	_dust_mesh.size = Vector3(0.18, 0.18, 0.18)
	var dust_mat := StandardMaterial3D.new()
	dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_mat.vertex_color_use_as_albedo = true
	dust_mat.albedo_color = Color(0.72, 0.68, 0.62, 0.55)
	_dust_mesh.material = dust_mat


static func _vertex_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	return mat


static func _box(st: SurfaceTool, center: Vector3, size: Vector3, tilt: Vector3, color: Color) -> void:
	var h := size * 0.5
	var basis := Basis.from_euler(tilt)
	var c := [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z), Vector3(-h.x, -h.y, h.z),
		Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	for face: Array in [[4, 7, 6, 5], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0], [0, 1, 2, 3]]:
		st.set_color(color)
		for i: int in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(center + basis * c[face[i]])


func _ready() -> void:
	var debris := MeshInstance3D.new()
	debris.mesh = _debris_mesh
	debris.material_override = _debris_mesh.surface_get_material(0)
	debris.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(debris)
	_shadow = MeshInstance3D.new()
	_shadow.mesh = _shadow_mesh
	_shadow_mat = _shadow_material.duplicate()
	_shadow.material_override = _shadow_mat
	_shadow.position.y = 0.012
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow.visible = false
	add_child(_shadow)
	_rock = MeshInstance3D.new()
	_rock.mesh = _rock_mesh
	_rock.material_override = _rock_mesh.surface_get_material(0)
	_rock.visible = false
	add_child(_rock)
	# Piedrecitas que caen durante el aviso.
	_pebbles = _particles(_piece_mesh, 4, 0.8, false)
	_pebbles.position.y = 5.0
	_pebbles.emission_box_extents = Vector3(0.3, 0.1, 0.3)
	_pebbles.direction = Vector3.DOWN
	_pebbles.initial_velocity_min = 3.0
	_pebbles.initial_velocity_max = 4.0
	_pebbles.gravity = Vector3(0, -9.0, 0)
	_pebbles.scale_amount_min = 0.3
	_pebbles.scale_amount_max = 0.5
	add_child(_pebbles)
	# Pedazos y polvo al partirse.
	_pieces = _particles(_piece_mesh, 7, BREAK_TIME + 0.2, true)
	_pieces.position.y = REST_HEIGHT
	_pieces.direction = Vector3.UP
	_pieces.spread = 70.0
	_pieces.initial_velocity_min = 1.5
	_pieces.initial_velocity_max = 3.0
	_pieces.gravity = Vector3(0, -12.0, 0)
	_pieces.angular_velocity_min = -400.0
	_pieces.angular_velocity_max = 400.0
	add_child(_pieces)
	_dust = _particles(_dust_mesh, 8, 0.9, true)
	_dust.position.y = 0.1
	_dust.direction = Vector3.UP
	_dust.spread = 85.0
	_dust.initial_velocity_min = 0.6
	_dust.initial_velocity_max = 1.4
	_dust.gravity = Vector3(0, 0.3, 0)
	_dust.scale_amount_min = 0.6
	_dust.scale_amount_max = 1.6
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.8))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	_dust.color_ramp = fade
	add_child(_dust)
	phase = _phase_at(_clock)


func _particles(mesh: Mesh, amount: int, life: float, burst: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = mesh
	p.amount = amount
	p.lifetime = life
	p.one_shot = burst
	p.explosiveness = 1.0 if burst else 0.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.25, 0.05, 0.25)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false
	return p


func _phase_at(t: float) -> Phase:
	if t < CALM_TIME:
		return Phase.CALM
	t -= CALM_TIME
	if t < WARN_TIME:
		return Phase.WARN
	t -= WARN_TIME
	if t < FALL_TIME:
		return Phase.FALL
	t -= FALL_TIME
	return Phase.SETTLE if t < SETTLE_TIME else Phase.BREAK


func _process(delta: float) -> void:
	_clock = fmod(_clock + delta, CYCLE)
	var now := _phase_at(_clock)
	if now != phase:
		phase = now
		_pebbles.emitting = phase == Phase.WARN
		if phase == Phase.SETTLE:
			_dust.restart()
		elif phase == Phase.BREAK:
			_pieces.restart()
			_dust.restart()
		phase_changed.emit(phase)
	# Sombra: crece y se oscurece durante el aviso y la caída.
	var grow := 0.0
	match phase:
		Phase.WARN, Phase.FALL:
			grow = 0.3 + 0.7 * (_clock - CALM_TIME) / (WARN_TIME + FALL_TIME)
		Phase.SETTLE:
			grow = 1.0
	_shadow.visible = grow > 0.0
	if _shadow.visible:
		var g := clampf(grow, 0.0, 1.0)
		_shadow.scale = Vector3.ONE * (0.4 + 0.65 * g)
		_shadow_mat.albedo_color.a = SHADOW_ALPHA * g
	# Roca.
	_rock.visible = phase == Phase.FALL or phase == Phase.SETTLE
	if phase == Phase.FALL:
		var t := (_clock - CALM_TIME - WARN_TIME) / FALL_TIME
		_rock.position.y = REST_HEIGHT + DROP_HEIGHT * (1.0 - t * t)
		_rock.rotation = _spin * (1.0 - t) * 2.0
	elif phase == Phase.SETTLE:
		var t := (_clock - CALM_TIME - WARN_TIME - FALL_TIME) / SETTLE_TIME
		_rock.position.y = REST_HEIGHT + 0.18 * sin(minf(t / 0.6, 1.0) * PI)
		_rock.rotation = Vector3.ZERO
