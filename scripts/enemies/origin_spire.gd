class_name OriginSpire
extends Node3D
## Estructura enorme que baja y se acopla a El Origen, ya caído, para abrir la
## entrada (ver OriginBoss). Solo es decorado.
##
## Su origen es el plano del acople. Es una sola malla con un material oscuro y
## LIGHTS de luz: cada uno se enciende y se apaga despacio, a su aire, sin
## seguir ningún patrón.

const LIGHTS := 6
## Las medidas de _parts() son a escala 1. A esta, la estructura mide 18
## casillas y sus patas se apoyan en muros, a LEG_SPREAD casillas de la casilla
## del jefe en cada eje: si cambia la escala o el mapa, hay que comprobarlo.
const SCALE := 2.0
const LEG_SPREAD := 4.0
## Segundos que tarda una luz en cambiar y los que espera hasta la siguiente.
const FADE_TIME := Vector2(0.7, 1.8)
const HOLD_TIME := Vector2(0.4, 2.6)
const COLORS: Array[Color] = [Color(1.0, 0.16, 0.80), Color(0.62, 0.25, 1.0), Color(1.0, 0.16, 0.80),
	Color(0.15, 0.80, 1.0), Color(1.0, 0.16, 0.80), Color(1.0, 0.45, 0.12)]

var _dark: StandardMaterial3D
var _whole: MeshInstance3D
var _lights: Array[StandardMaterial3D] = []
## Por cada luz: brillo, brillo al que va, velocidad y espera.
var _glow: Array[Vector4] = []
var _heat := 0.0
var _heat_color := Color.WHITE


func _init() -> void:
	_dark = Enemy._make_material(Color(0.10, 0.08, 0.16))
	_dark.metallic = 0.5
	_dark.roughness = 0.35
	for i in LIGHTS:
		_lights.append(HydraHead._glow(COLORS[i]))
		_glow.append(Vector4(0.1, 0.1, 1.0, randf_range(0.0, HOLD_TIME.y)))
	_whole = MeshInstance3D.new()
	_whole.mesh = BlockMesh.merge(_parts(), [_dark] + _lights)
	_whole.scale = Vector3.ONE * SCALE
	add_child(_whole)


## Para el final (ver OriginFinale): cambia la malla entera por trozos sueltos,
## agrupando sus partes por altura y por lado, y los devuelve (cada uno con su
## centro como origen, ya colocado). Mismo aspecto, más dibujos.
func break_into_chunks() -> Array[MeshInstance3D]:
	var groups := {}
	for part: Array in _parts():
		var at: Vector3 = part[2]
		var flat := Vector2(at.x, at.z)
		var band := clampi(int(floor((at.y + 1.0) / 2.2)), 0, 4)
		var side := -1 if flat.length() < 0.9 else int(fposmod(atan2(flat.y, flat.x) + PI * 0.25, TAU) / (PI * 0.5))
		var key := "%d|%d" % [band, side]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(part)
	var chunks: Array[MeshInstance3D] = []
	for key: String in groups:
		var parts: Array = groups[key]
		var center := Vector3.ZERO
		for part: Array in parts:
			center += part[2]
		center /= parts.size()
		var moved := []
		for part: Array in parts:
			var copy := part.duplicate()
			copy[2] = part[2] - center
			moved.append(copy)
		var chunk := MeshInstance3D.new()
		chunk.mesh = BlockMesh.merge(moved, [_dark] + _lights)
		chunk.scale = Vector3.ONE * SCALE
		chunk.position = center * SCALE
		add_child(chunk)
		chunks.append(chunk)
	_whole.queue_free()
	return chunks


## Para el final: las luces parpadean más deprisa y van hacia `color` (0-1).
func overheat(amount: float, color: Color) -> void:
	_heat = amount
	_heat_color = color


func _parts() -> Array:
	# Siempre la misma forma.
	var rng := RandomNumberGenerator.new()
	rng.seed = 115
	var box := OriginBoss.box_mesh()
	var parts := [
		# Cuello que abraza la corona, y cuerpo en tramos cada vez más estrechos.
		[0, BlockMesh.prism(1.55, 2.1, 0.8, 8), Vector3(0, -0.1, 0)],
		[1, BlockMesh.prism(2.14, 2.14, 0.1, 8), Vector3(0, 0.34, 0)],
		[0, BlockMesh.prism(2.1, 2.6, 1.0, 8), Vector3(0, 0.88, 0)],
		[0, BlockMesh.prism(2.6, 2.0, 1.5, 8), Vector3(0, 2.13, 0)],
		[2, BlockMesh.prism(2.06, 2.06, 0.1, 8), Vector3(0, 2.92, 0)],
		[0, BlockMesh.prism(1.8, 1.45, 2.1, 8), Vector3(0, 4.0, 0)],
		[4, BlockMesh.prism(1.5, 1.5, 0.1, 8), Vector3(0, 5.08, 0)],
		[0, BlockMesh.prism(1.2, 0.85, 2.0, 8), Vector3(0, 6.1, 0)],
		[0, box, Vector3(0, 7.4, 0), Vector3(1.2, 0.7, 1.2), Vector3(0, PI * 0.25, 0)],
		[6, box, Vector3(0, 7.8, 0), Vector3(0.8, 0.1, 0.8), Vector3(0, PI * 0.25, 0)],
		[0, box, Vector3(0, 8.4, 0), Vector3(0.3, 1.2, 0.3)],
	]
	for i in 8:
		var angle := TAU * (i + 0.5) / 8.0
		var out := Vector3(sin(angle), 0, cos(angle))
		var yaw := Vector3(0, angle, 0)
		# Contrafuertes, unos más altos que otros, con su franja de luz.
		var tall := rng.randf_range(1.6, 3.4)
		parts.append([0, box, out * 2.35 + Vector3.UP * (1.0 + tall * 0.5), Vector3(0.62, tall, 0.6), yaw])
		parts.append([1 + rng.randi() % LIGHTS, box, out * 2.67 + Vector3.UP * (1.0 + tall * 0.5),
			Vector3(0.14, tall * 0.7, 0.05), yaw])
		# Bloques y ventanas repartidos por la torre.
		for k in 2:
			var y := rng.randf_range(3.3, 4.7) if k == 0 else rng.randf_range(5.4, 6.8)
			var radius := 1.62 if k == 0 else 1.02
			parts.append([0, box, out * radius + Vector3.UP * y, Vector3(0.5, rng.randf_range(0.4, 0.9), 0.4), yaw])
			parts.append([1 + rng.randi() % LIGHTS, box, out * (radius + 0.2) + Vector3.UP * (y + 0.05),
				Vector3(0.26, 0.2, 0.06), yaw])
	for i in 4:
		# Patas, que bajan hasta la altura de los muros.
		var leg := LEG_SPREAD * sqrt(2.0) / SCALE
		var foot := -OriginBoss.DOCK_AT / SCALE
		var angle := PI * 0.25 + i * PI * 0.5
		var out := Vector3(sin(angle), 0, cos(angle))
		var yaw := Vector3(0, angle, 0)
		parts.append([0, box, out * (leg - 0.3) + Vector3.UP * 0.75, Vector3(0.5, 0.5, 1.1), yaw])
		parts.append([0, box, out * leg + Vector3.UP * (foot + 0.9) * 0.5, Vector3(0.42, 0.9 - foot, 0.42), yaw])
		parts.append([1 + i, box, out * (leg + 0.22) + Vector3.UP * (foot + 0.9) * 0.5, Vector3(0.12, (0.9 - foot) * 0.7, 0.05), yaw])
	return parts


func set_alpha(alpha: float) -> void:
	var mode := BaseMaterial3D.TRANSPARENCY_ALPHA if alpha < 1.0 else BaseMaterial3D.TRANSPARENCY_DISABLED
	for mat: StandardMaterial3D in [_dark] + _lights:
		if mat.transparency != mode:
			mat.transparency = mode
		mat.albedo_color.a = alpha


func _process(delta: float) -> void:
	for i in LIGHTS:
		var g := _glow[i]
		if is_equal_approx(g.x, g.y):
			g.w -= delta
			if g.w <= 0.0:
				g.y = randf_range(0.05, 0.3) if g.x > 0.5 else randf_range(0.7, 1.0)
				g.z = absf(g.y - g.x) / randf_range(FADE_TIME.x, FADE_TIME.y)
				g.w = randf_range(HOLD_TIME.x, HOLD_TIME.y)
		g.x = move_toward(g.x, g.y, g.z * delta * (1.0 + _heat * 6.0))
		if _heat > 0.0:
			g.w -= delta * _heat * 4.0
		_glow[i] = g
		var color := COLORS[i].lerp(_heat_color, _heat) * maxf(g.x, _heat * 0.8)
		color.a = _lights[i].albedo_color.a
		_lights[i].albedo_color = color
		_lights[i].emission = color
