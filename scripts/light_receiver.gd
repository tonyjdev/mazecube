class_name LightReceiver
extends Node3D
## Cristal receptor, metido en la cara de un muro y con la punta asomando por
## encima. Está apagado hasta que le llega un rayo (ver LightBeam); entonces se
## enciende y ya no se apaga, aunque el rayo se vaya. Con todos encendidos se
## abren los barrotes de `light_opens` (ver Level.light_receiver).
##
## El nodo va en el centro del muro y su +Z local mira a la casilla libre.

const OFF_COLOR := Color(0.24, 0.22, 0.32)
const LIT_TIME := 0.35
const RIM_COLOR := Color(0.95, 0.78, 0.35)

var lit := false

var _material: StandardMaterial3D
var _crystals: Array[MeshInstance3D] = []


func _init() -> void:
	_material = StandardMaterial3D.new()
	_material.albedo_color = OFF_COLOR
	_material.roughness = 0.2
	_material.emission_enabled = true
	_material.emission = LightBeam.COLOR
	_material.emission_energy_multiplier = 0.0
	var rim := TorusMesh.new()
	rim.inner_radius = 0.30
	rim.outer_radius = 0.40
	rim.rings = 20
	rim.ring_segments = 8
	rim.material = Enemy._make_material(RIM_COLOR)
	# En la cara del muro y, para verlo desde cualquier lado, también encima.
	var face := MeshInstance3D.new()
	face.mesh = rim
	face.rotation.x = PI * 0.5
	face.scale = Vector3.ONE * 0.62
	face.position = Vector3(0, 0.27, 0.5)
	add_child(face)
	var top := MeshInstance3D.new()
	top.mesh = rim
	top.position = Vector3(0, Level.WALL_HEIGHT, 0.0)
	add_child(top)
	_crystals = [
		LightBeam.make_crystal(self, _material, Vector3(0, 0.27, 0.5), true, 0.2),
		LightBeam.make_crystal(self, _material, Vector3(0, Level.WALL_HEIGHT, 0.0), false, 0.27),
	]


func light() -> void:
	lit = true
	var tween := create_tween().set_parallel()
	tween.tween_property(_material, "albedo_color", LightBeam.COLOR, LIT_TIME)
	tween.tween_property(_material, "emission_energy_multiplier", 1.4, LIT_TIME)
	for crystal in _crystals:
		crystal.scale = Vector3.ONE * 1.7
		tween.tween_property(crystal, "scale", Vector3.ONE * 1.2, LIT_TIME * 1.6) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
