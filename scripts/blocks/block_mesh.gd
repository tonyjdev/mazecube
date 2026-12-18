class_name BlockMesh
extends RefCounted
## Junta varias piezas en una sola malla, con una superficie por material: un
## enemigo hecho de muchos cubos se pinta con una o dos llamadas de dibujo.
##
## Cada pieza es [superficie, malla, posición, tamaño (opcional), giro en
## radianes (opcional)].


static func merge(parts: Array, materials: Array) -> ArrayMesh:
	var result := ArrayMesh.new()
	for surface in materials.size():
		var st := SurfaceTool.new()
		var used := false
		for part: Array in parts:
			if part[0] != surface:
				continue
			var size: Vector3 = part[3] if part.size() > 3 else Vector3.ONE
			var angles: Vector3 = part[4] if part.size() > 4 else Vector3.ZERO
			st.append_from(part[1], 0, Transform3D(Basis.from_euler(angles) * Basis.from_scale(size), part[2]))
			used = true
		if used:
			st.set_material(materials[surface])
			st.commit(result)
	return result


static func box() -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	return mesh


## Prisma de `sides` lados, o tronco de pirámide si los radios son distintos.
static func prism(bottom: float, top: float, height: float, sides: int) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	return mesh
