class_name Boss
extends Enemy
## Base de los jefes (ver docs/jefe_embestidor.md y docs/jefe_yeti.md): lo que
## tienen en común.
##
## - Viven en una zona del tablero (`area`): fuera de ella no ven al cubo, y
##   sus perseguidores (ver BossWaves) no salen de ella.
## - Las casillas a EXIT_STEPS pasos o menos de una entrada de la zona no son
##   suyas (in_territory): el cubo no puede pararse, así que cualquier peligro
##   ahí lo mataría al salir del pasillo.
## - Aguantan MAX_LIVES golpes. Según los que llevan cambian de fase: la
##   última de phases() cuyo `damage` alcanzan.
## - No los destruyen el dash ni el pisotón. Cada jefe decide cuándo vale un
##   golpe y llama a _lose_life().
## - Al morir el cubo conservan el daño.
##
## Los crea Level con el campo "boss" del nivel (ver Level.boss_settings).

const MAX_LIVES := 5
const EXIT_STEPS := 2

## Zona de la que no sale (casillas del tablero).
var area := Rect2i()
var lives := MAX_LIVES
## Oleadas de perseguidores (las asigna Level).
var waves: BossWaves

var _home := Vector2i.ZERO
## Casillas junto a las entradas de la zona.
var _exits := {}


func _init() -> void:
	indestructible = true


func setup(target_level: Level, start: Vector2i) -> void:
	super(target_level, start)
	_home = start
	_find_exits()


## Golpes que ha recibido.
func damage() -> int:
	return MAX_LIVES - lives


## Fases del jefe, cada una desde `damage` golpes recibidos.
func phases() -> Array[Dictionary]:
	return []


## Valores de phases() que le tocan por los golpes recibidos.
func phase() -> Dictionary:
	var current := phases()[0]
	for candidate in phases():
		if damage() >= candidate["damage"]:
			current = candidate
	return current


## Perseguidores por oleada, como mucho, según los golpes recibidos.
func wave_sizes() -> Array[int]:
	return [0]


## Está despierto y en pleno combate, con el cubo en su zona: pueden salir
## perseguidores.
func is_fighting() -> bool:
	return false


## Casilla de su zona que no está junto a una entrada.
func in_territory(target: Vector2i) -> bool:
	return area.has_point(target) and not _exits.has(target)


## Un bloque de hielo (ver IceBlock) choca contra el muro `wall`. Devuelve si
## le ha dado.
func hit_by_block(_wall: Vector2i) -> bool:
	return false


## Pierde una vida. Los perseguidores huyen o, si era la última, revientan y
## Level abre la salida. Devuelve si sigue vivo.
func _lose_life() -> bool:
	lives -= 1
	level.boss_hit.emit(lives)
	if lives > 0:
		waves.scare()
		return true
	waves.finish()
	_on_defeated()
	level.defeat_boss(self)
	return false


## Lo han derrotado: quita lo que tenga suelto por el tablero.
func _on_defeated() -> void:
	pass


## El cubo está en juego y dentro de la zona.
func _sees_cube() -> bool:
	return cube != null and cube.is_alive() and not cube.is_finished \
		and not cube.is_appearing() and area.has_point(cube.cell)


func _find_exits() -> void:
	var inside := func(c: Vector2i) -> bool:
		return area.has_point(c) and level.is_terrain_walkable(c)
	for x in range(area.position.x, area.end.x):
		for y in range(area.position.y, area.end.y):
			var c := Vector2i(x, y)
			for dir in DIRS:
				if inside.call(c) and not area.has_point(c + dir) and level.is_terrain_walkable(c + dir):
					_exits.merge(_distances(c, inside, EXIT_STEPS))
