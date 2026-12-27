class_name LevelMapCube
extends Node2D
## El cubo del juego en el mapa de niveles: va rodando por el camino desde el
## nivel completado hasta el siguiente (ver LevelMap.show_finished).
##
## Es el cubo de verdad, en una vista 3D propia con la misma inclinación que el
## suelo del mapa. La posición del nodo es el punto del suelo en el que se
## apoya. La vista solo se dibuja mientras está en marcha.

## Lado de la vista, en lados del cubo (cabe aunque esté volcando).
const VIEW := 2.4
## Píxeles de la vista por píxel del mapa: se ve más nítido en el móvil.
const DETAIL := 2.0

var _edge := 0.0
var _viewport: SubViewport
var _sprite: Sprite2D
var _cube: MeshInstance3D


func _init() -> void:
	visible = false
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = VIEW
	# Desde esta altura, el suelo se acorta lo mismo que en el dibujo (TILT).
	var eye := Vector3(0, LevelMap.TILT, _height_scale()) * 5.0
	camera.transform = Transform3D(Basis.looking_at(-eye), eye + Vector3.UP * 0.5)
	_viewport.add_child(camera)
	LoadingScreen.add_cube_lights(_viewport)
	_cube = MeshInstance3D.new()
	_cube.mesh = RollingCube._build_colored_cube(1.0)
	_viewport.add_child(_cube)
	_sprite = Sprite2D.new()
	_sprite.texture = _viewport.get_texture()
	add_child(_sprite)


## Empieza a dibujar la vista, aún sin enseñarla, para que esté lista (la
## primera vez hay que preparar sus materiales).
func prepare(edge: float) -> void:
	_edge = edge
	_viewport.size = Vector2i.ONE * maxi(int(edge * VIEW * DETAIL), 16)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_sprite.scale = Vector2.ONE * edge * VIEW / _viewport.size.x
	_sprite.position = Vector2(0, -0.5 * _height_scale() * edge)
	queue_redraw()


func stop() -> void:
	visible = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


## Coloca el cubo en `at`, avanzando en la dirección `along` (del dibujo), con
## `turns` cuartos de vuelta ya dados (con decimales, a medio volcar).
func roll(at: Vector2, along: Vector2, turns: float) -> void:
	position = at
	var forward := Vector3(along.x, 0, along.y / LevelMap.TILT).normalized()
	if forward == Vector3.ZERO:
		forward = Vector3.RIGHT
	var facing := Basis(forward, Vector3.UP, forward.cross(Vector3.UP))
	_cube.basis = facing * Basis(Vector3.FORWARD, turns * PI * 0.5)
	# Al volcar se apoya en una arista y el centro sube.
	_cube.position.y = sqrt(0.5) * sin(PI * 0.25 + fposmod(turns, 1.0) * PI * 0.5)


static func _height_scale() -> float:
	return sqrt(1.0 - LevelMap.TILT * LevelMap.TILT)


## Sombra en el suelo.
func _draw() -> void:
	for k: float in [0.85, 0.7]:
		var points := PackedVector2Array()
		for i in 24:
			points.append(Vector2.from_angle(TAU * i / 24.0) * Vector2(1.0, LevelMap.TILT) * _edge * k)
		draw_colored_polygon(points, Color(0, 0, 0, 0.22))
