class_name Mirror
extends Node3D
## Espejo de la sala de El Guardián de cristal (ver docs/jefe_guardian.md). Es
## de una sola cara: plateada por delante y de piedra por detrás.
##
## - Es un obstáculo siempre, también roto: el cubo rebota en él.
## - De espaldas (BACK) para el rayo. Al chocar el cubo de frente con él, por
##   cualquier lado, se activa (ACTIVE): enseña la cara y, si el rayo le llega
##   por su carril (`incoming`), lo desvía hacia el Guardián (`outgoing`).
## - Activo, volver a chocar no hace nada: el cubo no para de rebotar y lo
##   estropearía sin querer. El carril que lo alimenta se ve en el suelo y un
##   aro de cuentas se va vaciando con el tiempo que le queda.
## - Se rompe al usarlo y vuelve, de espaldas, a los BROKEN_TIME segundos.
## - Mientras un rayo en marcha pasa por él está sujeto (hold()): ni cambia ni le
##   corre el tiempo. Un choque entonces lo activa al soltarlo.
##
## Los crea Level con las 'N' del mapa, en línea con el Guardián.

enum State { BACK, ACTIVE, BROKEN }

const BROKEN_TIME := 4.0
const TURN_TIME := 0.25
const PIECES := 18
const BEADS := 12
const BEAD_RADIUS := 0.46

const STONE_COLOR := Color(0.36, 0.34, 0.42)
const FRAME_COLOR := Color(0.62, 0.55, 0.72)
const SILVER_COLOR := Color(0.80, 0.95, 1.0)
## La cara, apagada: no debe parecer activo si se ve desde la cámara.
const DULL_COLOR := Color(0.30, 0.31, 0.38)
const GLOW_COLOR := Color(0.35, 0.90, 1.0)
const LANE_ALPHA := 0.28
const LANE_WIDTH := 0.62
const PANE_SIZE := Vector3(0.84, 0.78, 0.05)
const BASE_HEIGHT := 0.22

var level: Level
var cell := Vector2i.ZERO
var state := State.BACK
## Sentido en el que tiene que llegarle el rayo y en el que lo devuelve.
var incoming := Vector2i.ZERO
var outgoing := Vector2i.ZERO
var time_left := 0.0

var _total := 1.0
var _held := false
## Le han dado mientras estaba sujeto: se activa al soltarlo.
var _queued := 0.0
var _pane: Node3D
var _silver: StandardMaterial3D
var _lane: MeshInstance3D
var _lane_mat: StandardMaterial3D
var _beads: Array[MeshInstance3D] = []
var _turn: Tween


func setup(target_level: Level, at: Vector2i, boss: Boss) -> void:
	level = target_level
	cell = at
	var to_boss := boss.home() - cell
	outgoing = Vector2i(signi(to_boss.x), signi(to_boss.y))
	incoming = Vector2i(-outgoing.y, outgoing.x)
	position = Vector3(cell.x, 0.0, cell.y) * Level.CELL_SIZE
	_build()
	_build_lane(feed_cells(boss.area).size())


## Carril que lo alimenta: casillas de la zona desde las que el rayo le llega
## por la cara, de la más cercana a la más lejana.
func feed_cells(area: Rect2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var c := cell - incoming
	while area.has_point(c) and level.has_floor(c):
		cells.append(c)
		c -= incoming
	return cells


## El cubo choca con él (o lo alcanza un pisotón): se activa `duration`
## segundos si estaba de espaldas.
func bump(duration: float) -> void:
	if state != State.BACK:
		return
	if _held:
		_queued = duration
		return
	_total = duration
	_set_state(State.ACTIVE, duration)
	Sfx.play("checkpoint", 0.03, -2.0, 0.75)


## El cubo puede girar hacia él para activarlo.
func can_bump() -> bool:
	return state == State.BACK


func reflects(dir: Vector2i) -> bool:
	return state == State.ACTIVE and dir == incoming


## Un rayo en marcha pasa por él: no cambia hasta release().
func hold() -> void:
	_held = true


func release() -> void:
	_held = false
	if _queued > 0.0 and state == State.BACK:
		bump(_queued)
	_queued = 0.0


## Ha devuelto el rayo: salta en pedazos.
func shatter() -> void:
	var debris := EnemyDebris.new()
	debris.position = position
	level.add_child(debris)
	var shard := PrismMesh.new()
	shard.size = Vector3(1.0, 1.0, 0.25)
	Enemy._burst(debris, shard, _silver, Vector3.UP * 0.6, PIECES, 0.08, 0.2, 0.5, 0.3, 1.0, 3.0, false)
	Sfx.play("ice_break", 0.05, 0.0, 0.8)
	_set_state(State.BROKEN, BROKEN_TIME)


## Vuelve a estar de espaldas (ha muerto el cubo).
func reset() -> void:
	_held = false
	_queued = 0.0
	if state != State.BACK:
		_set_state(State.BACK, 0.0)


func _process(delta: float) -> void:
	if level.are_enemies_frozen():
		return
	if state != State.BACK and not _held:
		time_left -= delta
		if time_left <= 0.0:
			_set_state(State.BACK, 0.0)
	var active := state == State.ACTIVE
	var fade := minf(1.0, delta * 8.0)
	_silver.emission_energy_multiplier = lerpf(_silver.emission_energy_multiplier,
		(1.5 if _held else 0.7) if active else 0.0, fade)
	_silver.albedo_color = _silver.albedo_color.lerp(SILVER_COLOR if active else DULL_COLOR, fade)
	_lane_mat.albedo_color.a = lerpf(_lane_mat.albedo_color.a, LANE_ALPHA if active else 0.0, fade)
	_lane.visible = _lane_mat.albedo_color.a > 0.01
	for i in _beads.size():
		_beads[i].visible = active and i < ceili(time_left / _total * _beads.size())


func _set_state(next: State, duration: float) -> void:
	var was_broken := state == State.BROKEN
	state = next
	time_left = duration
	_pane.visible = state != State.BROKEN
	if _turn:
		_turn.kill()
	_turn = create_tween().set_parallel()
	_turn.tween_property(_pane, "rotation:y", _facing(state == State.ACTIVE), TURN_TIME) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if was_broken:
		_pane.scale = Vector3.ONE * 0.05
		_turn.tween_property(_pane, "scale", Vector3.ONE, TURN_TIME)


## Giro del espejo (la cara plateada es su -Z local): a 45 grados entre su
## carril y el Guardián o, de espaldas, justo al revés.
func _facing(front: bool) -> float:
	var normal := outgoing - incoming
	var angle := atan2(-normal.x, -normal.y)
	return angle if front else angle + PI


func _build() -> void:
	var stone := Enemy._make_material(STONE_COLOR)
	stone.roughness = 0.9
	var base := CylinderMesh.new()
	base.top_radius = 0.34
	base.bottom_radius = 0.42
	base.height = BASE_HEIGHT
	base.radial_segments = 8
	base.rings = 1
	base.material = stone
	_add_part(self, base, Vector3(0, BASE_HEIGHT * 0.5, 0))
	_pane = Node3D.new()
	_pane.position.y = BASE_HEIGHT + PANE_SIZE.y * 0.5
	_pane.rotation.y = _facing(false)
	add_child(_pane)
	# Piedra por detrás, con marco, y la cara plateada por delante.
	var back := BoxMesh.new()
	back.size = Vector3(PANE_SIZE.x, PANE_SIZE.y, 0.12)
	back.material = Enemy._make_material(FRAME_COLOR)
	_add_part(_pane, back, Vector3.ZERO)
	var slab := BoxMesh.new()
	slab.size = Vector3(PANE_SIZE.x - 0.14, PANE_SIZE.y - 0.14, 0.04)
	slab.material = stone
	_add_part(_pane, slab, Vector3(0, 0, 0.07))
	_silver = StandardMaterial3D.new()
	_silver.albedo_color = DULL_COLOR
	_silver.metallic = 0.3
	_silver.roughness = 0.15
	_silver.emission_enabled = true
	_silver.emission = GLOW_COLOR
	_silver.emission_energy_multiplier = 0.0
	var front := BoxMesh.new()
	front.size = Vector3(PANE_SIZE.x - 0.12, PANE_SIZE.y - 0.12, PANE_SIZE.z)
	front.material = _silver
	_add_part(_pane, front, Vector3(0, 0, -0.06))
	var bead := Chaser._make_sphere(0.05, Vector2i(8, 4), Enemy._make_material(GLOW_COLOR, 1.0))
	for i in BEADS:
		var angle := TAU * i / BEADS
		var part := _add_part(self, bead, Vector3(sin(angle), 0.0, -cos(angle)) * BEAD_RADIUS + Vector3.UP * 0.06)
		part.visible = false
		_beads.append(part)


## Reflejo suave en el suelo del carril que lo alimenta.
func _build_lane(length: int) -> void:
	_lane_mat = StandardMaterial3D.new()
	_lane_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lane_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_lane_mat.albedo_color = Color(GLOW_COLOR, 0.0)
	var strip := PlaneMesh.new()
	strip.size = Vector2(LANE_WIDTH, length)
	strip.material = _lane_mat
	var back := -Vector3(incoming.x, 0.0, incoming.y)
	_lane = _add_part(self, strip, back * (length + 1) * 0.5 + Vector3.UP * 0.02)
	_lane.rotation.y = atan2(back.x, back.z)
	_lane.visible = false


func _add_part(parent: Node3D, mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	parent.add_child(part)
	return part
