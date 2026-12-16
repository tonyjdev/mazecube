class_name IceBlock
extends Node3D
## Bloque de hielo que deja una bola de nieve del Yeti (ver YetiBoss y
## Level.add_ice_block).
##
## - Quieto es sólido para el cubo y los enemigos. Se rompe solo a los
##   LIFE_TIME segundos (en los últimos WARN_TIME tiembla).
## - Si el cubo choca con él de frente, sale deslizándose en el rumbo del
##   cubo a SLIDE_SPEED casillas por segundo hasta un muro, otro bloque (se
##   rompen los dos) o el vacío (cae). No hace daño al cubo, arrolla a los
##   perseguidores y, si el muro es el del jefe, lo golpea
##   (Boss.hit_by_block).

const SIZE := 0.86
const HEIGHT := 0.7
const LIFE_TIME := 15.0
const WARN_TIME := 3.0
const SLIDE_SPEED := 9.0
const CRUSH_DISTANCE := 0.8
const GROW_TIME := 0.18
const FALL_TIME := 0.9
const FALL_GRAVITY := 11.0
const COLOR := Color(0.55, 0.82, 1.0)
const PIECES := 14

static var _mesh: BoxMesh

var level: Level
var cell := Vector2i.ZERO

var _dir := Vector2i.ZERO
var _life_left := LIFE_TIME
var _falling := false
var _fall_time := 0.0
## Casillas recorridas desde `cell` hacia la siguiente.
var _travel := 0.0
var _body: MeshInstance3D


func _init(target_level: Level, at: Vector2i) -> void:
	level = target_level
	cell = at
	if _mesh == null:
		_mesh = BoxMesh.new()
		_mesh.size = Vector3(SIZE, HEIGHT, SIZE)
		var mat := Enemy._make_material(COLOR, 0.18)
		mat.roughness = 0.12
		_mesh.material = mat
	_body = MeshInstance3D.new()
	_body.mesh = _mesh
	_body.position.y = HEIGHT * 0.5
	add_child(_body)
	_place(Vector2(cell))


## El cubo lo lanza hacia `dir`.
func push(dir: Vector2i) -> void:
	_dir = dir
	_body.position.x = 0.0
	_enter_next()


func _place(board: Vector2) -> void:
	position = Vector3(board.x, 0.0, board.y) * Level.CELL_SIZE


func _process(delta: float) -> void:
	if is_queued_for_deletion():
		return
	if _falling:
		_fall_time += delta
		position += Vector3(_dir.x, 0, _dir.y) * 2.5 * delta
		position.y -= FALL_GRAVITY * _fall_time * delta
		rotate(Vector3.UP.cross(Vector3(_dir.x, 0, _dir.y)), 3.0 * delta)
		if _fall_time >= FALL_TIME:
			level.remove_ice_block(self)
		return
	if _dir == Vector2i.ZERO:
		_life_left -= delta
		var age := LIFE_TIME - _life_left
		_body.scale = Vector3.ONE * clampf(age / GROW_TIME, 0.05, 1.0)
		if _life_left < WARN_TIME:
			_body.position.x = sin(_life_left * 60.0) * 0.03
		if _life_left <= 0.0:
			level.break_ice_block(self)
		return
	_body.scale = Vector3.ONE
	_travel += SLIDE_SPEED * delta
	while _travel >= 1.0:
		_travel -= 1.0
		cell += _dir
		if not _enter_next():
			return
	var at := Vector2(cell) + Vector2(_dir) * _travel
	_place(at)
	if level.boss and is_instance_valid(level.boss):
		level.boss.waves.crush(at, CRUSH_DISTANCE)


## Mira la casilla a la que va. Devuelve si puede seguir deslizándose.
func _enter_next() -> bool:
	var next := cell + _dir
	if level.is_void(next):
		_place(Vector2(cell))
		_falling = true
		Sfx.play("fall", 0.05, -6.0, 1.3)
		return false
	if level.has_ice_block(next):
		level.break_ice_block_at(next)
		level.break_ice_block(self)
		return false
	if level.is_terrain_walkable(next):
		return true
	_place(Vector2(cell))
	# El golpe puede quitar todos los bloques, este incluido.
	level.break_ice_block(self)
	if level.boss and is_instance_valid(level.boss):
		level.boss.hit_by_block(next)
	return false


## Pedazos de hielo al romperse.
func shatter() -> void:
	var debris := EnemyDebris.new()
	debris.position = position
	level.add_child(debris)
	for i in PIECES:
		var out := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
		debris.add_piece(_mesh, null, out * 0.3 + Vector3.UP * randf_range(0.1, HEIGHT),
			out * 1.8 + Vector3(_dir.x, 0, _dir.y) * randf_range(0.0, 1.5) + Vector3.UP * randf_range(0.8, 2.6),
			randf_range(0.14, 0.32), HEIGHT * 0.5, false)
