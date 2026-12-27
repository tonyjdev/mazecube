class_name LevelMapFx
extends Node2D
## Efectos de luz del mapa de niveles (ver LevelMap.show_finished): destellos,
## ondas, rayos, columna de luz y chispas.
##
## Se dibujan sumando luz, en las coordenadas del mapa, así que se desplazan
## con él. Cada efecto se borra solo al acabar; sin efectos no se redibuja nada.

const GRAVITY := 260.0
const RAY_COUNT := 12

static var _dot: GradientTexture2D

## {kind, at, size, time, age, color}
var _effects: Array[Dictionary] = []
## {at, speed, size, time, age, color}
var _sparks: Array[Dictionary] = []


func _init() -> void:
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = additive
	set_process(false)
	if _dot == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
		gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
		_dot = GradientTexture2D.new()
		_dot.gradient = gradient
		_dot.width = 64
		_dot.height = 64
		_dot.fill = GradientTexture2D.FILL_RADIAL
		_dot.fill_from = Vector2(0.5, 0.5)
		_dot.fill_to = Vector2(1.0, 0.5)


## Resplandor redondo que crece y se apaga.
func flash(at: Vector2, size: float, time: float, color: Color) -> void:
	_add("flash", at, size, time, color)


## Onda que se abre por el suelo.
func ring(at: Vector2, size: float, time: float, color: Color) -> void:
	_add("ring", at, size, time, color)


## Rayos que giran alrededor del punto.
func rays(at: Vector2, size: float, time: float, color: Color) -> void:
	_add("rays", at, size, time, color)


## Columna de luz que sube desde el punto.
func beam(at: Vector2, size: float, time: float, color: Color) -> void:
	_add("beam", at, size, time, color)


## Chispas en todas direcciones, que luego caen. `size` es el alcance.
func burst(at: Vector2, size: float, count: int, colors: Array[Color]) -> void:
	for k in count:
		var speed := Vector2.from_angle(randf() * TAU) * size * randf_range(0.5, 2.2)
		speed.y -= size * 0.9
		_spark(at, speed, size * randf_range(0.1, 0.26), randf_range(0.7, 1.5), colors.pick_random())


func clear() -> void:
	_effects.clear()
	_sparks.clear()
	queue_redraw()


func _add(kind: String, at: Vector2, size: float, time: float, color: Color) -> void:
	_effects.append({"kind": kind, "at": at, "size": size, "time": time, "age": 0.0, "color": color})
	set_process(true)


func _spark(at: Vector2, speed: Vector2, size: float, time: float, color: Color) -> void:
	_sparks.append({"at": at, "speed": speed, "size": size, "time": time, "age": 0.0, "color": color})
	set_process(true)


func _process(delta: float) -> void:
	for list: Array[Dictionary] in [_effects, _sparks]:
		for k in range(list.size() - 1, -1, -1):
			list[k]["age"] += delta
			if list[k]["age"] >= list[k]["time"]:
				list.remove_at(k)
	for spark in _sparks:
		spark["speed"] = spark["speed"] * maxf(0.0, 1.0 - 1.6 * delta) + Vector2(0, GRAVITY * delta)
		spark["at"] += spark["speed"] * delta
	if _effects.is_empty() and _sparks.is_empty():
		set_process(false)
	queue_redraw()


func _draw() -> void:
	for effect in _effects:
		var t: float = effect["age"] / effect["time"]
		var at: Vector2 = effect["at"]
		var size: float = effect["size"]
		var grown := 1.0 - pow(1.0 - t, 3.0)
		var color: Color = effect["color"]
		color.a *= 1.0 - t
		match effect["kind"]:
			"flash":
				_draw_dot(at, Vector2.ONE * size * (0.4 + 0.6 * grown), color)
			"ring":
				_draw_ring(at, size * grown, size * 0.16 * (1.0 - t), color)
			"rays":
				_draw_rays(at, size * (0.35 + 0.65 * grown), effect["age"] * 0.9, color)
			"beam":
				# Se abre deprisa y se estrecha al apagarse.
				var width := size * 0.5 * minf(t * 8.0, 1.0) * (1.0 - t * 0.6)
				_draw_beam(at, width, size * 3.2 * minf(t * 5.0, 1.0), color)
				_draw_beam(at, width * 0.45, size * 3.2 * minf(t * 5.0, 1.0), Color(1, 1, 1, color.a))
	for spark in _sparks:
		var left: float = 1.0 - spark["age"] / spark["time"]
		var color: Color = spark["color"]
		_draw_dot(spark["at"], Vector2.ONE * spark["size"] * (0.5 + left), Color(color, minf(left * 2.0, 1.0)))
		_draw_dot(spark["at"], Vector2.ONE * spark["size"] * 0.4 * left, Color.WHITE)


func _draw_dot(at: Vector2, radii: Vector2, color: Color) -> void:
	draw_texture_rect(_dot, Rect2(at - radii, radii * 2.0), false, color)


## Aro tumbado en el suelo, como los círculos.
func _draw_ring(at: Vector2, radius: float, width: float, color: Color) -> void:
	var points := PackedVector2Array()
	for k in 49:
		points.append(at + Vector2.from_angle(TAU * k / 48.0) * Vector2(radius, radius * LevelMap.TILT))
	draw_polyline(points, Color(color, color.a * 0.35), maxf(width * 2.4, 1.0), true)
	draw_polyline(points, color, maxf(width, 1.0), true)


func _draw_rays(at: Vector2, radius: float, turn: float, color: Color) -> void:
	var off := Color(color, 0.0)
	for k in RAY_COUNT:
		var angle := TAU * k / RAY_COUNT + turn
		var length := radius * (1.0 if k % 2 == 0 else 0.68)
		draw_polygon(PackedVector2Array([at, at + Vector2.from_angle(angle - 0.1) * length,
			at + Vector2.from_angle(angle + 0.1) * length]), PackedColorArray([color, off, off]))


func _draw_beam(at: Vector2, half: float, height: float, color: Color) -> void:
	if half <= 0.0 or height <= 0.0:
		return
	var off := Color(color, 0.0)
	var up := Vector2(0, -height)
	for side: float in [-1.0, 1.0]:
		var edge := Vector2(half * side, 0)
		draw_polygon(PackedVector2Array([at, at + edge, at + edge + up, at + up]),
			PackedColorArray([color, off, off, off]))
