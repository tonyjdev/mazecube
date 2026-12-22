class_name Gateway
extends Node3D
## Entradas y salidas de las mazmorras (campo "gates" del nivel): escalinatas pegadas a
## la salida o a la meta. Solo se ven: ocupan casillas de muro, que siguen siendo muro.
##
## "gates": [{"kind": tipo, "cell": casilla de la salida o la meta}, ...]. Tipos:
## - "down": escalera que baja hacia el sur y se mete bajo un torreón (meta del 75).
## - "arrival": escalera por la que se ha bajado, hacia el oeste, con la luz del día
##   arriba (salida del 76).
## - "up": escalera que sube hacia el sur hasta un arco, con hierba y la luz del día al
##   otro lado (meta del 100).
## - "emerge": boca de piedra al oeste, en la roca del risco, de la que sale la
##   escalera que sube de las mazmorras (salida del 101).
##
## La cámara mira siempre desde el sur: lo alto va al sur de la casilla para no taparla.

const STEPS := 8
const RISE := 0.14
const STONE: Array[Color] = [Color(0.30, 0.30, 0.35), Color(0.41, 0.41, 0.46), Color(0.52, 0.51, 0.54)]
const MOSS := Color(0.36, 0.50, 0.25)
const BANNER: Array[Color] = [Color(0.55, 0.12, 0.14), Color(0.86, 0.70, 0.36)]
const GRASS: Array[Color] = [Color(0.36, 0.60, 0.26), Color(0.44, 0.69, 0.31)]
const SAND: Array[Color] = [Color(0.86, 0.71, 0.46), Color(0.93, 0.79, 0.54)]
const BLOSSOM: Array[Color] = [Color(0.88, 0.50, 0.66), Color(0.96, 0.68, 0.80)]
const IRON := Color(0.20, 0.21, 0.25)
const WOOD := Color(0.40, 0.27, 0.17)
const FLAT := Vector3.ZERO

## Tipo -> casillas de muro que dejan de dibujarse, contadas desde "cell".
const CELLS := {
	"down": [Vector2i(0, 1), Vector2i(0, 2)],
	"arrival": [Vector2i(-1, 0)],
	"emerge": [Vector2i(-1, 0)],
	"up": [Vector2i(0, 1), Vector2i(0, 2), Vector2i(-1, 3), Vector2i(0, 3), Vector2i(1, 3), Vector2i(-1, 4), Vector2i(0, 4),
		Vector2i(1, 4)],
}
## Tipo -> luz del día (0-1) de las casillas, en los niveles a oscuras (ver Darkness).
const DAYLIGHT := {
	"down": {},
	"emerge": {},
	"arrival": {Vector2i(-1, 0): 0.7, Vector2i(-2, 0): 1.0, Vector2i(-2, -1): 0.5, Vector2i(-2, 1): 0.5},
	# También detrás del arco: lo alto cae, en pantalla, sobre la casilla del norte.
	"up": {Vector2i(0, 1): 0.45, Vector2i(-1, 2): 0.7, Vector2i(0, 2): 0.9, Vector2i(1, 2): 0.7, Vector2i(2, 2): 0.6,
		Vector2i(-1, 3): 1.0, Vector2i(0, 3): 1.0, Vector2i(1, 3): 1.0, Vector2i(2, 3): 1.0,
		Vector2i(-1, 4): 1.0, Vector2i(0, 4): 1.0, Vector2i(1, 4): 1.0, Vector2i(2, 4): 1.0,
		Vector2i(-1, 5): 0.5, Vector2i(0, 5): 0.5, Vector2i(1, 5): 0.5, Vector2i(2, 5): 0.5},
}

static var _meshes := {}


## Casillas de muro que tapa la estructura: { casilla: true }.
static func cells_of(gates: Array) -> Dictionary:
	var result := {}
	for gate: Dictionary in gates:
		for offset: Vector2i in CELLS[gate["kind"]]:
			result[gate["cell"] + offset] = true
	return result


## Luz del día que entra por ellas: { casilla: 0-1 }.
static func daylight_of(gates: Array) -> Dictionary:
	var result := {}
	for gate: Dictionary in gates:
		for offset: Vector2i in DAYLIGHT[gate["kind"]]:
			result[gate["cell"] + offset] = DAYLIGHT[gate["kind"]][offset]
	return result


func _init(kind: String) -> void:
	if not _meshes.has(kind):
		var parts: Array = _down() if kind == "down" else _arrival() if kind == "arrival" \
			else _emerge() if kind == "emerge" else _up()
		_meshes[kind] = WallScenery._bake(parts)
	var body := MeshInstance3D.new()
	body.mesh = _meshes[kind]
	body.material_override = WallScenery.material()
	add_child(body)
	if kind == "down":
		for side: float in [-1.0, 1.0]:
			var torch := TorchVisual.new()
			torch.position = Vector3(side * 0.82, 1.12, 1.45)
			torch.scale = Vector3.ONE * 1.6
			add_child(torch)


static func _part(at: Vector3, size: Vector3, color: Color, turn := FLAT) -> Array:
	return [at, size, turn, color]


## Caja dada por su base y su altura.
static func _block(x: float, base: float, z: float, size: Vector3, color: Color) -> Array:
	return _part(Vector3(x, base + size.y * 0.5, z), size, color)


static func _down() -> Array:
	var parts := []
	var deep := STEPS * RISE
	# Peldaños, cada vez más oscuros.
	for k in STEPS:
		var top := -RISE * (k + 1)
		parts.append(_block(0, -deep - 0.2, 0.625 + k * 0.25, Vector3(1.0, deep + 0.2 + top, 0.25),
			STONE[1 + k % 2].darkened(0.10 + 0.11 * k)))
	# Muretes a los lados, con un bordillo encima.
	for side: float in [-1.0, 1.0]:
		parts.append(_block(side * 0.54, -deep, 1.5, Vector3(0.10, deep + 0.5, 2.0), STONE[0].darkened(0.25)))
		for k in 3:
			parts.append(_block(side * 0.64, 0.5, 0.84 + k * 0.62, Vector3(0.30, 0.10 + 0.03 * (k % 2), 0.60), STONE[1 + k % 2]))
		# Pilares de las antorchas.
		parts.append(_block(side * 0.82, 0.5, 1.45, Vector3(0.50, 0.12, 0.50), STONE[0]))
		parts.append(_block(side * 0.82, 0.62, 1.45, Vector3(0.36, 0.16, 0.36), STONE[2]))
		parts.append(_block(side * 0.82, 0.78, 1.45, Vector3(0.46, 0.08, 0.46), STONE[0]))
		# Torres del torreón.
		parts.append(_block(side * 1.08, 0.5, 3.1, Vector3(0.74, 1.15, 0.80), STONE[1]))
		parts.append(_block(side * 1.08, 0.5, 3.1, Vector3(0.84, 0.14, 0.90), STONE[0]))
		parts.append(_block(side * 1.08, 1.65, 3.1, Vector3(0.88, 0.12, 0.94), STONE[0]))
		for x: float in [-0.32, 0.32]:
			for z: float in [-0.35, 0.35]:
				parts.append(_block(side * 1.08 + x, 1.77, 3.1 + z, Vector3(0.22, 0.20, 0.22), STONE[2]))
		parts.append(_block(side * 1.08, 1.0, 3.505, Vector3(0.12, 0.34, 0.02), Color(0.06, 0.06, 0.08)))
	# Cuerpo del torreón, sobre el final de la escalera.
	parts.append(_block(0, 0.3, 3.0, Vector3(1.50, 1.0, 1.0), STONE[2]))
	parts.append(_block(0, 1.3, 3.0, Vector3(1.50, 0.10, 1.08), STONE[0]))
	for k in 3:
		parts.append(_block(-0.45 + k * 0.45, 1.4, 3.42, Vector3(0.24, 0.18, 0.20), STONE[1]))
		parts.append(_block(-0.45 + k * 0.45, 1.4, 2.58, Vector3(0.24, 0.18, 0.20), STONE[1]))
	# Estandarte.
	parts.append(_block(0, 0.58, 3.515, Vector3(0.46, 0.68, 0.03), BANNER[0]))
	parts.append(_block(0, 0.80, 3.535, Vector3(0.20, 0.22, 0.02), BANNER[1]))
	parts.append(_block(0, 1.24, 3.53, Vector3(0.58, 0.05, 0.06), IRON))
	for moss: Array in [[-0.55, 0.5, 3.52, 0.30, 0.14], [0.50, 0.5, 3.52, 0.22, 0.24]]:
		parts.append(_block(moss[0], moss[1], moss[2], Vector3(moss[3], moss[4], 0.03), MOSS))
	return parts


static func _arrival() -> Array:
	var parts := []
	# Peldaños que suben hacia el oeste, más anchos que la casilla siguiente.
	for k in 6:
		parts.append(_block(-0.5 - (k + 0.5) * 0.18, -0.1, 0, Vector3(0.18, 0.1 + RISE * (k + 1), 1.0), STONE[1 + k % 2]))
	var top := RISE * 6
	# Arena del desierto de donde se viene.
	parts.append(_block(-2.1, -0.1, 0, Vector3(1.05, top + 0.1, 1.9), STONE[0]))
	parts.append(_block(-2.2, top, 0, Vector3(0.85, 0.04, 1.8), SAND[0]))
	parts.append(_block(-1.82, top, 0.10, Vector3(0.34, 0.07, 0.62), SAND[1]))
	parts.append(_block(-1.36, top - 0.02, -0.22, Vector3(0.24, 0.04, 0.34), SAND[0]))
	# Arco por el que se entra.
	for side: float in [-1.0, 1.0]:
		parts.append(_block(-1.66, 0.4, side * 0.68, Vector3(0.40, 1.05, 0.36), STONE[1]))
		parts.append(_block(-1.66, 0.4, side * 0.68, Vector3(0.50, 0.16, 0.46), STONE[0]))
		parts.append(_block(-1.66, 1.40, side * 0.68, Vector3(0.50, 0.12, 0.46), STONE[0]))
	parts.append(_block(-1.66, 1.52, 0, Vector3(0.40, 0.20, 1.80), STONE[2]))
	parts.append(_block(-1.66, 1.72, 0, Vector3(0.30, 0.12, 0.46), STONE[1]))
	return parts


static func _emerge() -> Array:
	var parts := []
	# Peldaños que bajan hacia el oeste, cada vez más oscuros, hasta perderse en la roca.
	for k in 6:
		var top := -RISE * (k + 1)
		parts.append(_block(-0.5 - (k + 0.5) * 0.2, -1.2, 0, Vector3(0.2, 1.2 + top, 0.9),
			STONE[1 + k % 2].darkened(0.12 + 0.12 * k)))
	parts.append(_block(-1.95, -1.2, 0, Vector3(0.5, 0.2, 0.9), Color(0.05, 0.05, 0.06)))
	# Paredes de la bajada.
	for side: float in [-1.0, 1.0]:
		parts.append(_block(-1.1, -1.2, side * 0.5, Vector3(1.2, 1.7, 0.12), STONE[0].darkened(0.3)))
	# Roca del risco en la que se mete la escalera.
	parts.append(_block(-2.35, -1.2, 0, Vector3(0.9, 2.6, 2.4), STONE[0]))
	parts.append(_block(-2.2, 1.4, -0.2, Vector3(0.7, 0.45, 1.6), STONE[1]))
	parts.append(_block(-1.7, 0.5, -0.95, Vector3(0.6, 0.55, 0.5), STONE[1]))
	parts.append(_block(-1.75, 0.5, 0.95, Vector3(0.5, 0.35, 0.45), STONE[0]))
	# Marco de la boca: dos jambas y un dintel, con musgo.
	for side: float in [-1.0, 1.0]:
		parts.append(_block(-1.55, 0.0, side * 0.62, Vector3(0.36, 1.3, 0.30), STONE[2]))
		parts.append(_block(-1.55, 0.0, side * 0.62, Vector3(0.44, 0.14, 0.38), STONE[1]))
	parts.append(_block(-1.55, 1.3, 0, Vector3(0.44, 0.24, 1.6), STONE[2]))
	parts.append(_block(-1.55, 1.54, 0, Vector3(0.30, 0.12, 0.5), STONE[1]))
	# Oscuridad del túnel, detrás del marco.
	parts.append(_block(-1.8, -0.3, 0, Vector3(0.06, 1.6, 0.94), Color(0.04, 0.04, 0.05)))
	parts.append(_block(-1.36, 0.9, 0.76, Vector3(0.03, 0.40, 0.14), MOSS))
	parts.append(_block(-1.36, 1.3, -0.3, Vector3(0.03, 0.12, 0.5), MOSS))
	return parts


static func _up() -> Array:
	var parts := []
	var top := RISE * STEPS
	# Peldaños, más claros cuanto más arriba.
	for k in STEPS:
		parts.append(_block(0, -0.1, 0.625 + k * 0.25, Vector3(1.0, 0.1 + RISE * (k + 1), 0.25),
			STONE[1 + k % 2].lightened(0.03 * k)))
		# Canto gastado de cada peldaño: se ve desde arriba.
		parts.append(_block(0, RISE * (k + 1), 0.535 + k * 0.25, Vector3(0.96, 0.012, 0.06), STONE[0]))
	for side: float in [-1.0, 1.0]:
		# Barandillas en escalera.
		for k in 4:
			parts.append(_block(side * 0.60, 0.0, 0.75 + k * 0.5, Vector3(0.20, 0.5 + RISE * 2 * k + 0.06, 0.50), STONE[k % 2]))
		# Arco de salida.
		parts.append(_block(side * 0.80, 0.5, 2.80, Vector3(0.48, 1.75, 0.46), STONE[1]))
		parts.append(_block(side * 0.80, 0.5, 2.80, Vector3(0.58, 0.72, 0.56), STONE[0]))
		parts.append(_block(side * 0.80, 2.20, 2.80, Vector3(0.58, 0.10, 0.56), STONE[0]))
		parts.append(_block(side * 0.86, 1.30, 3.04, Vector3(0.16, 0.62, 0.03), MOSS))
	parts.append(_block(0, 2.30, 2.80, Vector3(2.16, 0.22, 0.46), STONE[2]))
	parts.append(_block(0, 2.52, 2.80, Vector3(0.50, 0.14, 0.40), STONE[1]))
	parts.append(_block(-0.35, 2.28, 3.04, Vector3(0.50, 0.14, 0.03), MOSS))
	# El exterior: hierba, flores y un cerezo.
	parts.append(_block(0, -0.1, 3.5, Vector3(3.0, top + 0.02, 2.0), STONE[0]))
	for x in 3:
		for z in 2:
			parts.append(_block(x - 1.0, top - 0.08, 3.0 + z, Vector3(1.0, 0.10, 1.0), GRASS[(x + z) % 2]))
	parts.append(_block(-1.02, top, 3.95, Vector3(0.16, 0.50, 0.16), WOOD))
	parts.append(_block(-1.02, top + 0.42, 3.95, Vector3(0.80, 0.40, 0.72), BLOSSOM[0]))
	parts.append(_block(-0.96, top + 0.78, 3.92, Vector3(0.50, 0.24, 0.46), BLOSSOM[1]))
	parts.append(_block(1.05, top, 3.75, Vector3(0.60, 0.30, 0.50), GRASS[0].darkened(0.2)))
	parts.append(_block(0.95, top + 0.26, 3.72, Vector3(0.34, 0.16, 0.30), GRASS[1]))
	for flower: Array in [[0.10, 4.15, 0], [0.42, 3.60, 1], [-0.35, 3.45, 1], [0.62, 4.30, 0], [-0.40, 4.25, 1]]:
		parts.append(_block(flower[0], top, flower[1], Vector3(0.10, 0.09, 0.10), BLOSSOM[flower[2]]))
	return parts
