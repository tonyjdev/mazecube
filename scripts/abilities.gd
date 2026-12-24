class_name Abilities
extends RefCounted
## Habilidades del cubo que se compran en las tiendas (ver Shop y
## ShopBuilding) y reglas de las monedas con que se pagan.
##
## Girar es el movimiento básico y siempre está disponible. El resto empieza
## bloqueado (nivel 0) y cada compra sube un nivel: el primero la
## desbloquea y los siguientes la mejoran. «Recarga» no es una acción sino
## una mejora de la fuerza (la comparten dash, pisotón e inmunidad), así que
## empieza en el nivel 0 con la recarga normal y solo se puede comprar
## teniendo alguna de esas tres.
##
## Cada habilidad del catálogo:
##   id       también la clave de sus textos (SHOP_<ID>_NAME...) y de su dibujo
##            en la enciclopedia (ui/encyclopedia/<id>.png)
##   prices   precio de cada nivel (el primero, el de desbloquearla); su
##            tamaño es el nivel máximo
##   values   valor del efecto en cada nivel, desde el 0 (ver value())
##   needs    habilidades de las que hace falta tener alguna para comprarla
##
## Los precios son provisionales: hay que calibrarlos con lo que se gana de
## verdad (ver las monedas más abajo). Al llegar a la primera tienda (nivel
## 10) se tienen unas 140 monedas solo de completar niveles.

const REVERSE := "reverse"
const DASH := "dash"
const STOMP := "stomp"
const IMMUNITY := "immunity"
const RECHARGE := "recharge"
const MAGNET := "magnet"
const CARTOGRAPHY := "cartography"
## El mapa no es una habilidad sino un objeto de la tienda (ver map_price y
## GameState.buy_map); comparte con ellas los textos (SHOP_MAP_*) y la ficha.
const MAP := "map"

const CATALOG: Array[Dictionary] = [
	{"id": REVERSE, "prices": [60]},
	{"id": DASH, "prices": [100]},
	# Radio del pisotón en casillas (2 = cuadrado de 5×5).
	{"id": STOMP, "prices": [140, 300], "values": [0, 2, 3]},
	# Segundos de inmunidad.
	{"id": IMMUNITY, "prices": [180, 300, 450], "values": [0.0, 3.0, 4.5, 6.0]},
	# Segundos que tarda la fuerza en volver a llenarse.
	{"id": RECHARGE, "prices": [150, 300], "values": [2.0, 1.5, 1.0],
		"needs": [DASH, STOMP, IMMUNITY]},
	# Casillas alrededor del cubo desde las que atrae las monedas.
	{"id": MAGNET, "prices": [80, 160, 260], "values": [0.0, 1.0, 2.0, 3.0]},
	# Mapas que desbloquea cada compra del objeto «mapa» (ver MAP): los de
	# los niveles siguientes al de la tienda; con 10 se llega a la próxima.
	{"id": CARTOGRAPHY, "prices": [70, 110, 160, 220, 290], "values": [0, 2, 4, 6, 8, 10]},
]

## Precio del objeto «mapa» según el nivel de Cartografía (desde el 1): cuantos
## más mapas desbloquea, más caro, con algo de descuento por cantidad.
const MAP_PRICES: Array[int] = [15, 28, 40, 50, 60]

## Monedas (ver GameState.coins): las que se recogen del suelo (cada una vale
## COINS_PER_PICKUP; salen de los enemigos destruidos y de los cofres) y la
## recompensa por completar un nivel (ver reward_for_run).
const COINS_PER_PICKUP := 1
## Las que suelta un jefe la primera vez que se le derrota en su nivel.
const BOSS_COINS := 25
const COINS_LEVEL_COMPLETE := 10
const COINS_PER_SPARE_TURN := 1
## Monedas que suelta cada enemigo al destruirlo: obstáculo (dodecaedro),
## patrullero (octaedro), perseguidor (esfera), plantador (octaedro
## truncado), torreta (prisma hexagonal) y planta carnívora.
const COINS_BLOCKER := 2
const COINS_PLANTER := 3
const COINS_TURRET := 4
const COINS_PLANT := 3
const COINS_PATROLLER := 3
const COINS_CHASER := 5
## Monedas que suelta un cofre al abrirse (al azar, ambos incluidos).
const CHEST_COINS_MIN := 4
const CHEST_COINS_MAX := 7


## Habilidades que se hacen con un gesto, en el orden en que se enseñan (ver
## AbilityTutorial).
const GESTURES: Array[String] = [REVERSE, DASH, STOMP, IMMUNITY]


## Aviso con que se apunta que ya se conoce su gesto (ver GameState.has_seen_tip).
static func tip(id: String) -> String:
	return "ability_" + id


static func ids() -> Array[String]:
	var list: Array[String] = []
	for entry in CATALOG:
		list.append(entry["id"])
	return list


static func entry(id: String) -> Dictionary:
	for item in CATALOG:
		if item["id"] == id:
			return item
	return {}


static func max_level(id: String) -> int:
	return entry(id).get("prices", []).size()


## Precio del siguiente nivel de la habilidad (0 si ya está al máximo).
static func price(id: String, current_level: int) -> int:
	var prices: Array = entry(id).get("prices", [])
	return prices[current_level] if current_level < prices.size() else 0


## Valor del efecto de la habilidad en ese nivel (ver "values"); null si no
## tiene.
static func value(id: String, at_level: int) -> Variant:
	var values: Array = entry(id).get("values", [])
	if values.is_empty():
		return null
	return values[clampi(at_level, 0, values.size() - 1)]


## Mapas que desbloquea el objeto «mapa» con ese nivel de Cartografía.
static func maps_per_purchase(cartography_level: int) -> int:
	return value(CARTOGRAPHY, cartography_level)


## Precio del objeto «mapa» con ese nivel de Cartografía (0 si no se tiene).
static func map_price(cartography_level: int) -> int:
	if cartography_level <= 0:
		return 0
	return MAP_PRICES[mini(cartography_level, MAP_PRICES.size()) - 1]


## Habilidades de las que hace falta tener alguna para comprar `id` (vacío
## si ninguna).
static func needs(id: String) -> Array:
	return entry(id).get("needs", [])


## Recompensa por completar un nivel: COINS_LEVEL_COMPLETE más una moneda por
## cada giro que sobra respecto al reto de giros. Devuelve el total y el
## desglose: { "total", "level", "spare" }.
static func reward_for_run(turns_used: int, star_turns: int) -> Dictionary:
	var spare := maxi(star_turns - turns_used, 0) * COINS_PER_SPARE_TURN
	return {"total": COINS_LEVEL_COMPLETE + spare, "level": COINS_LEVEL_COMPLETE, "spare": spare}


## Monedas que suelta este enemigo al destruirlo.
static func enemy_coins(enemy: Node) -> int:
	# Los del jefe salen sin parar: darían monedas infinitas.
	if enemy is BossMinion or not enemy.drops_coins:
		return 0
	if enemy is Blocker:
		return COINS_BLOCKER
	if enemy is Patroller:
		return COINS_PATROLLER
	if enemy is Chaser:
		return COINS_CHASER
	if enemy is Planter:
		return COINS_PLANTER
	if enemy is CarnivorousPlant:
		return COINS_PLANT
	if enemy is Turret:
		return COINS_TURRET
	return 0
