class_name Level
extends Node3D
## Tablero del laberinto construido a partir de un mapa de texto.
##
## Leyenda del mapa:
##   '#' pared   '.' casilla libre   'A' inicio   'B' meta
##   Llaves (minúscula) y su puerta (mayúscula), del mismo color:
##   y/Y amarillo   o/O naranja   r/R rojo   u/U azul   g/G verde
##   Power ups: ver PowerUpCatalog (s = velocidad).
##   Muros destructibles: '1'..'5' = golpes que aguanta (5 pocas grietas,
##   1 muchas grietas). Ver BreakableWall.
##   Barrotes: c d e f h = grupo de barrotes; en minúscula empiezan abiertos y
##   en mayúscula cerrados. Ver Bars.
##   Botones: p q t v w = muro con un botón en la cara que da a su única
##   casilla libre. `button_links` indica qué grupos de barrotes cambia cada
##   botón ({"p": "cd"}). Ver WallButton.
##   Enemigos (sobre una casilla libre): x perseguidor (ver Chaser),
##   z obstáculo (ver Blocker), T torreta (ver Turret), V planta carnívora
##   (ver CarnivorousPlant), P plantador (ver
##   Planter), i j k m n patrulleros (ver Patroller); la ruta
##   de cada patrullero se indica en `patrol_routes` ({"i": "R3 D2 L3 U2"}).
##   Cada enemigo del mapa es un punto de origen (EnemySpawner), invisible,
##   que crea sus enemigos cuando el tablero termina de aparecer y los vuelve
##   a crear un rato después de que los destruyan. Por defecto gestiona un
##   enemigo y su radio se calcula solo; `spawner_settings` (campo
##   "spawners" del nivel) lo cambia por tipo de enemigo o por casilla:
##   {"x": {"count": 2}, Vector2i(10, 4): {"count": 3, "radius": 7}}
##   ("count" = enemigos que gestiona; "radius" = casillas de recorrido
##   alrededor del origen donde aparecen; lo de la casilla gana al del tipo).
##   Vacío: '~' = ni suelo ni pared. Si el cubo entra en el vacío, se cae y
##   explota (ver RollingCube). Fuera del mapa también es vacío. En los
##   niveles con vacío, bajo cada casilla con suelo o pared se dibuja un
##   bloque de roca para que el tablero parezca flotar.
##   Puente colgante: '=' = casilla de puente sobre el vacío. Las casillas '='
##   seguidas forman un puente recto, con vacío a ambos lados y suelo en los
##   dos extremos. Cada casilla aguanta HangingBridge.MAX_STABILITY salidas
##   del cubo; cuando una llega a 0 el puente entero cae y sus casillas pasan
##   a ser vacío (ver HangingBridge). Un pisotón en cualquier casilla del
##   puente lo tira entero al instante, con el cubo encima (ver stomp).
##   Teletransporte: '6' '7' '8' '9' = parejas de casillas conectadas (las dos
##   casillas con el mismo número). Cuando el cubo entra en una, se
##   teletransporta a la otra y sigue con el mismo rumbo (ver RollingCube).
##   Los enemigos no las pisan. Cada casilla debe tener al lado (no en
##   diagonal) un muro o el borde del suelo. Ver TeleportPad.
##   Pinchos: '^' = casilla con una trampa de pinchos. Salen del suelo cada
##   3-8 s (al azar), se quedan fuera 1 s y vuelven a esconderse; solo matan
##   al cubo mientras están fuera. Los enemigos no las pisan. Ver SpikeTrap.
##   Cañón láser: 'L' = muro con un cañón incrustado en la cara que da a su
##   única casilla libre. Dispara cada 2,5-4,5 s (al azar) un láser que
##   avanza en línea recta hasta chocar con un muro, una puerta, unos
##   barrotes cerrados, un enemigo o el cubo (al que mata). Pasa por encima
##   del vacío. Ver LaserCannon y LaserBolt.
##   Cañón de bombas: 'M' = muro con un cañón encima. Gira 360° hacia el
##   cubo y solo dispara (cada 10-15 s, al azar) si el cubo está a su
##   alcance: 10 casillas o menos en cualquier dirección. Lanza bombas con una
##   trayectoria calculada para que caigan en una casilla libre del camino
##   del cubo; las bombas se mueven con físicas, rebotan un poco y explotan a
##   los 2-3 s de tocar el suelo, matando al cubo si está a 2 casillas o
##   menos (en cuadrado, diagonales incluidas; esas casillas se ven rojas
##   mientras arde la mecha). A los enemigos no les hacen nada. `mortar_settings` (campo "mortars" del
##   nivel) fija hacia dónde mira en reposo y el alcance de cada cañón:
##   {Vector2i(10, 0): {"facing": Vector2i(0, 1), "range": 8}}
##   ("range" = casillas en cualquier dirección; si es un Vector2i, cuenta su
##   x). Si no se indica, en reposo mira hacia donde tiene más casillas libres
##   a su alcance. Ver MortarCannon y
##   Bomb.
##   Rayos fijos: '*' = muro con un cristal del que sale siempre un rayo mortal
##   hacia su única casilla libre; 'S' y 'Z' = espejo en '\' o en '/', un
##   obstáculo que gira cada vez que el cubo choca con él; 'X' = muro con un
##   receptor. Al encender todos los receptores se abren los grupos de barrotes
##   del campo "light_opens". Ver LightBeam, LightMirror y LightReceiver;
##   las salas se comprueban con tools/mirror_solver.py.
##   Antorchas: 'a' = una que se coge (vuelve a salir TORCH_RESPAWN segundos
##   después), 'W' = apagada en la cara de un muro y 'Q' = encendida. Al chocar de
##   frente con una apagada llevando otra, se enciende para siempre y la del cubo
##   se gasta un poco: da para TorchVisual.USES. Solo iluminan. Ver WallTorch.
## Oscuridad: campo "dark" (ver Darkness).
## Coleccionable: el campo "collectible" del nivel es la casilla del cubito
##   dorado (GoldenCube; lo colocan tools/place_collectibles.py). El cubo lo
##   coge al llegar a su casilla (take_collectible) y no vuelve a salir hasta
##   reiniciar el nivel.
## Tienda (ver ShopBuilding y Shop): los niveles con tienda (cada
##   Levels.SHOP_EVERY) traen en "shop" su muro y en "shop_front" la casilla
##   libre desde la que se entra (los coloca tools/place_extras.py, donde el
##   cubo puede chocar con ella de frente); si "shop" es solo true, se elige
##   sola en build() (ver _place_shop). Al chocar el cubo con ella de frente
##   por su entrada (desde "shop_front") se abre la tienda. Para todo lo demás,
##   y por los otros lados, es un muro. Su zona de entrada (la casilla de
##   delante y las que están a SHOP_GUARD_STEPS pasos o menos) es protegida:
##   los enemigos no la pisan, los láseres de las torretas no llegan y las
##   bombas no caen cerca de la entrada.
## Cofres (ver TreasureChest): el campo "chests" del nivel da sus casillas
##   (tools/place_extras.py). Son obstáculos como un muro que solo se abren
##   con un dash contra ellos (open_chest) o un pisotón que los alcance
##   (stomp); al abrirse sueltan entre Abilities.CHEST_COINS_MIN y
##   CHEST_COINS_MAX monedas, dejan de ser obstáculo (se atraviesan) y a
##   los dos segundos desaparecen. Los ya abiertos
##   (opened_chests, ver GameState.open_chest) no salen.
## Monedas (ver Coin): salen de los cofres y de los enemigos destruidos
##   (Abilities.enemy_coins), se dispersan con físicas y el cubo las coge al
##   pasar por encima o, con el imán (RollingCube.magnet_radius), las atrae
##   desde lejos. Se quedan en el suelo al morir y se pierden al reiniciar.
## Casillas de inicio (ver CheckpointTile): la salida 'A' y las del campo
##   "checkpoints" del nivel (mapas grandes, tools/place_extras.py). Solo una
##   está activada; al pasar el cubo por otra, se activa esa (cube_entered) y
##   al morir reaparece en ella (respawn_cell, respawn_heading). Al empezar o
##   reiniciar el nivel, la activada es la salida. Los enemigos no las pisan.
## Materiales (ver BlockCatalog): el campo "theme" del nivel elige el bloque
## del suelo ("floor"), de los muros ("wall") y, opcionalmente, de la roca de
## debajo ("foundation"; si no se da, la que va bajo el suelo). Lo que falte
## sale de DEFAULT_THEME. "theme_regions" cambia los bloques en zonas del mapa
## (para transiciones): lista de { "rect": Rect2i(x, z, ancho, alto), y las
## mismas claves que "theme" }; si se solapan, gana la última.
## Las filas crecen hacia +Z (hacia abajo en pantalla) y las columnas hacia +X.
##
## Aparición (start_reveal): al empezar o reiniciar el nivel, el tablero se
## dibuja casilla a casilla en diagonal, de arriba a la izquierda a abajo a
## la derecha, en REVEAL_TIME segundos: cada
## casilla (suelo, pared, roca y lo que haya encima) aparece en su sitio y
## con su tamaño, pasando de transparente a opaca. Mientras tanto los enemigos están
## quietos (ver set_enemies_frozen). Al acabar emite reveal_finished.

signal reveal_finished
## Ha explotado una bomba a `distance` casillas del cubo (INF si no está).
signal bomb_exploded(distance: float)
## Se ha destruido un enemigo (dash o pisotón del cubo; suelta monedas, ver
## Abilities.enemy_coins).
signal enemy_destroyed(enemy: Enemy)
## El jefe se ha estrellado contra un muro o una columna desde esa casilla.
signal boss_crashed(cell: Vector2i)
## El cubo ha golpeado al jefe, que se queda con esas vidas (0 = derrotado).
signal boss_hit(lives_left: int)
## El jefe recupera vidas (ver FirstCubeBoss).
signal boss_healed(lives_left: int)
## El jefe acaba de aparecer (ver Boss.is_shown).
signal boss_arrived
## El cubo ha cogido monedas (ver Coin).
signal coins_collected(amount: int)
## Se ha abierto el cofre de esa casilla (ver open_chest).
signal chest_opened(cell: Vector2i)
## Se ha activado la casilla de inicio de esa casilla (ver cube_entered).
signal checkpoint_activated(cell: Vector2i)
## Cambia la luz del sol (1 = la normal; ver OriginInterior).
signal lights_changed(factor: float)

const CELL_SIZE := 1.0
## Tipo de caja del terreno (ver _add_terrain_box).
const TERRAIN_WALL := 0
const TERRAIN_FLOOR := 1
const TERRAIN_FOUNDATION := 2
const WALL_HEIGHT := 0.5
const FLOOR_THICKNESS := 0.1
const KEY_CHARS := "yorug"
const BREAKABLE_CHARS := "12345"
const BAR_CHARS := "cdefh"
const BUTTON_CHARS := "pqtvw"
const CHASER_CHAR := "x"
const BLOCKER_CHAR := "z"
const PATROL_CHARS := "ijkmn"
const TURRET_CHAR := "T"
const PLANT_CHAR := "V"
const PLANTER_CHAR := "P"
## Jefe (ver ChargerBoss) y columna: un obstáculo redondo sobre el suelo.
const BOSS_CHAR := "J"
const COLUMN_CHAR := "I"
## El Guardián de cristal (ver GuardianBoss) y sus espejos (ver Mirror).
const GUARDIAN_CHAR := "K"
const MIRROR_CHAR := "N"
## Rayos fijos: emisor y receptor (en un muro) y espejo en '\' o en '/' (ver
## LightBeam, LightReceiver y LightMirror).
const LIGHT_CHAR := "*"
const RECEIVER_CHAR := "X"
const LIGHT_MIRROR_CHARS := "SZ"
## Antorchas: la que se coge y las de los muros, apagada y encendida.
const TORCH_CHAR := "a"
const UNLIT_CHAR := "W"
const LIT_CHAR := "Q"
const TORCH_WALLS := UNLIT_CHAR + LIT_CHAR
const TORCH_RESPAWN := 5.0
const TORCH_FLOAT_HEIGHT := 0.55
const COLUMN_RADIUS := 0.35
const COLUMN_HEIGHT := 0.9
const COLUMN_COLOR := Color(0.80, 0.77, 0.70)
const FIXED_COLUMN_COLOR := Color(0.40, 0.39, 0.45)
## Pinchos de las columnas: anillos, cuántos en cada uno y medidas. No se salen
## de la casilla.
const COLUMN_SPIKE_RINGS := 3
const COLUMN_SPIKES := 10
const COLUMN_SPIKE_LENGTH := 0.15
const COLUMN_SPIKE_RADIUS := 0.055
const COLUMN_SPIKE_COLOR := Color(0.80, 0.82, 0.87)
## Al romperse: pedazos. Al volver a salir del suelo: lo que tarda en subir.
const COLUMN_PIECES := 18
const FIXED_COLUMN_PIECES := 5
const COLUMN_RISE_TIME := 0.4
## Bloques de hielo quietos a la vez (ver IceBlock) y pedazos de una bola de nieve.
const MAX_ICE_BLOCKS := 4
const SNOWBALL_PIECES := 16
const VOID_CHAR := "~"
const BRIDGE_CHAR := "="
const TELEPORT_CHARS := "6789"
const SPIKE_CHAR := "^"
## Géiser (zona V): cada pocos segundos avisa y sopla un rato (ver Geyser);
## si el cubo entra mientras sopla, sale volando GEYSER_REACH casillas en su
## rumbo por encima de lo que haya (ver RollingCube). Si no, es suelo.
const GEYSER_CHAR := "&"
const GEYSER_REACH := 3
## Roca que se desmorona (zona V): cuando el cubo sale de ella, tiembla
## CRUMBLE_DELAY s, se hunde y vuelve CRUMBLE_OPEN s después (ver CrumbleRock).
const CRUMBLE_CHAR := "%"
const CRUMBLE_DELAY := 0.3
const CRUMBLE_OPEN := 3.5
## Desprendimiento (zona V): de vez en cuando cae una roca de lo alto (ver
## RockFall); las casillas seguidas forman un grupo que cae casi a la vez
## (ROCKFALL_STAGGER s entre una y la siguiente).
const ROCKFALL_CHAR := "!"
const ROCKFALL_STAGGER := 0.12
## Distancia (en casillas, en x y en z) entre el centro del cubo y el de una
## casilla con los pinchos fuera a partir de la cual el cubo muere (las
## lanzas están a SpikeTrap.SPEAR_OFFSET del centro).
const SPIKE_HIT_DISTANCE := 0.7
## Los pinchos solo se oyen a esta distancia del cubo o menos (en casillas);
## cada casilla más lejos suenan SPIKE_SOUND_FALLOFF dB más bajo.
const SPIKE_SOUND_RADIUS := 7.0
const SPIKE_SOUND_FALLOFF := 2.2
const LASER_CHAR := "L"
## Velocidad del láser (casillas por segundo; el cubo va a 2,5).
const LASER_SPEED := 5.0
## Distancia (en casillas, de lado) entre el eje del láser y el centro del
## cubo o de un enemigo a partir de la cual chocan.
const LASER_CUBE_RADIUS := 0.42
const LASER_ENEMY_RADIUS := 0.38
## Los cañones solo se oyen a esta distancia del cubo o menos (en casillas);
## cada casilla más lejos suenan LASER_SOUND_FALLOFF dB más bajo.
const LASER_SOUND_RADIUS := 9.0
const LASER_SOUND_FALLOFF := 1.6
const MORTAR_CHAR := "M"
## Alcance de la explosión: casillas alrededor de la de la bomba (en
## cuadrado, diagonales incluidas, sin que lo frenen los muros). Mata al cubo
## si está en alguna de ellas; Bomb las marca en rojo mientras arde la mecha.
const BOMB_BLAST_CELLS := 2
## Al explotar, empuja a las demás bombas que estén a esta distancia o menos.
const BOMB_PUSH_RADIUS := 1.6
## Inclinaciones del cañón que se prueban para que la bomba no choque con los
## muros por el camino (de la más baja a la más alta).
const MORTAR_PITCHES: Array[float] = [55.0, 62.0, 69.0, 75.0, 80.0]
## Las bombas y los cañones solo se oyen a esta distancia del cubo o menos;
## cada casilla más lejos suenan MORTAR_SOUND_FALLOFF dB más bajo.
const MORTAR_SOUND_RADIUS := 14.0
const MORTAR_SOUND_FALLOFF := 1.2
## Tamaño (en casillas) de las cajas con las que chocan las bombas: el cubo y
## los enemigos.
## Nada de lo que hay en las casillas (ver bomb_boxes) llega más arriba.
const BOMB_BOX_TOP := 0.8
const BOMB_CUBE_BOX := Vector3(0.96, 0.96, 0.96)
const BOMB_ENEMY_BOX := Vector3(0.6, 0.7, 0.6)
## Color de cada pareja de teletransporte.
const TELEPORT_COLORS := {
	"6": Color(0.25, 0.85, 1.0),
	"7": Color(1.0, 0.35, 0.9),
	"8": Color(0.65, 1.0, 0.25),
	"9": Color(1.0, 0.6, 0.35),
}
## Profundidad del bloque de roca bajo las casillas en los niveles con vacío.
const FOUNDATION_DEPTH := 0.9
## Distancia (en casillas) entre el centro del cubo y el de un enemigo letal a
## partir de la cual el cubo muere.
const ENEMY_HIT_DISTANCE := 0.72
## Bloques por defecto de los niveles sin "theme" (ver BlockCatalog).
const DEFAULT_THEME := {"floor": "grass", "wall": "stone_bricks"}
## Tono de las baldosas oscuras del ajedrezado del suelo y de la roca de
## debajo que no da al vacío (la del borde se deja con su color).
const FLOOR_DARK_TINT := Color(0.88, 0.88, 0.88)
const FOUNDATION_INNER_TINT := Color(0.78, 0.78, 0.78)
## Color de las casillas de salida y meta y de su luz (ver TileGlow).
const START_COLOR := Color(0.35, 0.60, 0.95)
const GOAL_COLOR := Color(0.30, 0.80, 0.45)
## La luz de la meta es más fuerte que la de la salida (TileGlow.power).
const GOAL_GLOW_POWER := 2.0
const ITEM_COLORS := {
	"y": Color(0.98, 0.80, 0.12),
	"o": Color(1.00, 0.50, 0.08),
	"r": Color(0.88, 0.16, 0.16),
	"u": Color(0.18, 0.42, 0.95),
	"g": Color(0.18, 0.70, 0.28),
}
## La puerta es un bloque estrecho que cierra el pasillo de muro a muro.
const DOOR_THICKNESS := 0.24
const DOOR_HEIGHT := 0.8
## Duración de la animación de la puerta hundiéndose al abrirse.
const DOOR_SINK_TIME := 0.6
## Al abrir una puerta, lo que tarda la llave en volar hasta ella
## encogiéndose (la puerta se hunde cuando llega).
const KEY_TO_DOOR_TIME := 0.4
## Altura y velocidad de giro (rad/s) de las llaves que están en el mapa.
const KEY_FLOAT_HEIGHT := 0.5
const KEY_SCALE := 1.6
const KEY_SPIN_SPEED := 1.2
const POWER_UP_FLOAT_HEIGHT := 0.5
## Casillas de recorrido (contando la de delante del botón) en las que el cubo
## se considera cerca de un botón. Ver button_near().
const BUTTON_APPROACH_CELLS := 4
const NO_CELL := Vector2i(-9999, -9999)
const DIRECTIONS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
## Pasos mínimos por el recorrido desde la salida hasta la entrada de la
## tienda (si hay sitio así).
const SHOP_MIN_STEPS := 4
## Pasos desde la entrada de la tienda que forman su zona protegida.
const SHOP_GUARD_STEPS := 2
## Monedas: velocidad de salida al azar (horizontal y vertical, casillas/s),
## distancia (en casillas, de centro a centro) a la que el cubo las coge y
## altura máxima a la que las coge.
const COIN_SPEED_H := Vector2(0.8, 2.6)
const COIN_SPEED_V := Vector2(3.0, 4.6)
const COIN_PICK_DISTANCE := 0.62
const COIN_PICK_HEIGHT := 1.4
## Radio (en casillas) alrededor del cubo que queda explorado para el mapa de
## la pausa (ver mark_seen_around). Lo que ha quedado a más de
## SEEN_CLEAR_RADIUS se dibuja más transparente cuanto más lejos, hasta
## SEEN_EDGE_ALPHA en el borde.
const SEEN_RADIUS := 8.5
const SEEN_CLEAR_RADIUS := 5.0
const SEEN_EDGE_ALPHA := 0.15
## Aparición del tablero: duración total y lo que tarda cada casilla en
## pasar de transparente a opaca.
const REVEAL_TIME := 1.3
const REVEAL_FADE_TIME := 0.45

@export var layout: PackedStringArray = PackedStringArray([
	"#######",
	"#A....#",
	"#.###.#",
	"#...#.#",
	"###.#.#",
	"#...#.#",
	"#.#####",
	"#....B#",
	"#######",
])
## Rumbo inicial del cubo en coordenadas de casilla (x, z). (0, 1) = abajo.
@export var start_heading := Vector2i(0, 1)
## Grupos de barrotes que cambia cada botón: {"p": "cd"} (campo "buttons" del
## nivel). Pulsar un botón abre los barrotes cerrados de esos grupos y cierra
## los abiertos.
@export var button_links := {}
## Ruta de cada patrullero (campo "patrols" del nivel): {"i": "R3 D2 L3 U2"}.
## Ver Patroller.set_route.
@export var patrol_routes := {}
## Bloques del nivel (campo "theme") y por zonas ("theme_regions"). Ver la
## leyenda del principio.
@export var block_theme := {}
## Ajustes de los puntos de origen de enemigos (campo "spawners"). Ver la
## leyenda del principio.
@export var spawner_settings := {}
@export var block_regions: Array = []
## Ajustes del jefe (campo "boss"): "type", cuál es ("charger", por defecto,
## "yeti", "guardian", "worm", "jailer"...); "area", la zona de la que no sale; "opens", los grupos de barrotes
## que se abren al derrotarlo, "fixed_columns", las columnas que no se rompen,
## y "burrows", las casillas de muro de las que
## salen perseguidores (ver BossWaves). El Yeti no va en el mapa con 'J', sino
## en "home", una casilla de muro, y en "ledges" lleva sus repisas (ver YetiBoss).
## "name" es su nombre en el marcador y "view", la zona que la cámara enseña
## entera mientras el cubo está en ella (ver view_region).
var boss_settings := {}
## Jefe del nivel (null si no hay o ya lo han derrotado).
var boss: Boss
## El suelo tiembla: la cámara también, mientras dure (ver FollowCamera).
var rumbling := false
## Interior de El Origen (campo "interior", ver OriginInterior; null en los
## demás niveles) y casillas que se han hundido en la huida.
var interior_settings := {}
var interior: OriginInterior
## Luz ya calculada: punto, en medias casillas -> Color.
var _shades := {}
var _collapsed := {}
## Las casillas de inicio ya no cambian (ver lock_respawn).
var _respawn_locked := false
## Punto que la cámara enseña inclinándose, para que se vea su altura
## (Vector3.INF = ninguno).
var tall_focus := Vector3.INF
## Bloques de hielo quietos (casilla -> IceBlock) y los que se deslizan.
var _ice_blocks := {}
var _sliding_blocks: Array[IceBlock] = []
## Espejos del Guardián: casilla -> Mirror.
var _mirrors := {}
## Espejos y receptores de los rayos fijos: casilla -> LightMirror y
## LightReceiver. `light_opens`: barrotes que abren los receptores.
var light_opens := ""
var _light_mirrors := {}
var _receivers := {}
## Antorchas que se cogen (casilla -> { "node": TorchVisual, "left": segundos que
## faltan para que vuelva }) y de los muros (casilla -> WallTorch). `torch_version`
## cambia al cogerlas o encenderlas.
var torch_version := 0
var _torch_items := {}
var _wall_torches := {}
## Campo "dark" y lo que lo pinta (null si el nivel no tiene oscuridad).
var dark_settings := {}
var darkness: Darkness
## Columnas en pie (casilla -> MeshInstance3D) y casillas de las rotas.
var _columns := {}
var _broken_columns: Array[Vector2i] = []
## Mallas de las columnas: fija o no -> ArrayMesh.
var _column_meshes := {}
## Hacia dónde mira y alcance de los cañones de bombas (campo "mortars"). Ver
## la leyenda del principio.
@export var mortar_settings := {}
## Casilla del cubito dorado (campo "collectible"); NO_CELL si no hay.
var collectible_cell := NO_CELL
## El nivel tiene tienda, y su muro y su entrada si los trae el nivel (ver
## la leyenda del principio y _place_shop).
var has_shop := false
var _shop_config := NO_CELL
var _shop_front_config := NO_CELL
## Casillas de la zona protegida de la tienda (los enemigos no las pisan).
var _protected := {}
## Casillas de los cofres del nivel (campo "chests") y de los ya abiertos,
## que no salen (los pone Game antes de build()).
var chest_cells: Array = []
var opened_chests: Array = []
## casilla -> TreasureChest (los que están en el mapa, abiertos o no).
var _chests := {}
## Monedas en el suelo (o volando).
var _coins: Array = []
## Casillas de inicio extra (campo "checkpoints") y, en el tablero, todas
## (con la salida): casilla -> CheckpointTile.
var checkpoint_cells: Array = []
var _checkpoints := {}
## Casilla de inicio activada y rumbo con el que el cubo pasó por ella.
var active_checkpoint := NO_CELL
var _checkpoint_heading := Vector2i.ZERO
## Muro de la tienda y casilla libre de delante, desde la que se entra
## (NO_CELL si no hay tienda).
var shop_cell := NO_CELL
var shop_front := NO_CELL
## Cubito dorado del mapa (null si no hay o ya se ha cogido).
var _collectible: GoldenCube
## Cubo del jugador: los enemigos lo buscan y lo matan.
var cube: RollingCube:
	set(value):
		cube = value
		for enemy in _enemies:
			enemy.cube = value

var start_cell := Vector2i.ZERO
var goal_cell := Vector2i.ZERO
var _walkable := {}
## Casillas de vacío ('~').
var _void := {}
## casilla -> { "color": String, "node": Node3D }
var _keys := {}
var _doors := {}
## casilla -> { "power_up": PowerUp, "node": Node3D }
var _power_ups := {}
## casilla -> BreakableWall (solo los que siguen en pie)
var _breakables := {}
## casilla -> { "group": String, "node": Bars }
var _bars := {}
## casilla -> { "symbol": String, "node": WallButton, "front": Vector2i,
##             "near": { casilla: casillas de recorrido hasta el botón } }
var _buttons := {}
var _enemies: Array[Enemy] = []
## Casillas ocupadas por enemigos sólidos: casilla -> [Enemy]. Se rehace al
## consultarla si _solid_dirty (ver solid_cells_changed).
var _solid_cells := {}
var _solid_dirty := true
## Cambia cada vez que cambia por dónde se puede ir sin contar puertas ni
## muros destructibles (al construir, al pulsar un botón y al caer un puente):
## sirve para reutilizar cálculos de caminos (ver Blocker).
var _topology_version := 0
## Rejilla plana del nivel para buscar caminos deprisa (ver nav_index) y lo que
## se calcula con ella, que vale mientras no cambie _topology_version.
var _nav_version := -1
var _nav_width := 0
var _nav_size := 0
var _enemy_grid: PackedByteArray = []
var _nav_landings: PackedInt32Array = []
## Por dónde puede ir el cubo, con los barrotes cerrados y sin contarlos, y los
## pasos hasta la meta desde cada casilla. Vacíos hasta que hacen falta.
var _cube_grids: Array[PackedByteArray] = [PackedByteArray(), PackedByteArray()]
var _goal_steps: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
var _spawners: Array[EnemySpawner] = []
## Los enemigos están quietos (ver set_enemies_frozen).
var _enemies_frozen := false
## casilla -> { "partner": Vector2i, "symbol": String, "node": TeleportPad }
var _teleports := {}
## casilla -> SpikeTrap
var _spikes := {}
## Corrientes de aire y rocas que se desmoronan: casilla -> nodo.
var _geysers := {}
var _crumbles := {}
## Desprendimientos: casilla -> RockFall.
var _rockfalls := {}
## casilla -> { "node": LaserCannon, "facing": Vector2i }
var _cannons := {}
## Láseres en vuelo.
var _lasers: Array[LaserBolt] = []
## casilla -> MortarCannon
var _mortars := {}
## Bombas en juego.
var _bombs: Array[Bomb] = []
## Efectos de las explosiones que faltan por crear: uno por fotograma, para que
## no se note el tirón en el móvil (ver Bomb.explode).
var _pending_effects: Array[Callable] = []
## Posición (en el tablero) del cubo y de cada enemigo en el fotograma
## anterior, para saber a qué velocidad empujan a las bombas.
var _body_positions := {}
## casilla -> HangingBridge (solo los que siguen en pie)
var _bridges := {}
## Baldosas agrietadas o hundidas por los plantadores: casilla -> FloorHole.
var _holes := {}
## Aparición en curso: tiempo transcurrido, retraso de cada casilla,
## MultiMesh ({ "multimesh", "materials", "cells" }; la opacidad de cada
## casilla va en el color de su instancia) y nodos sueltos ({ "delay", "node",
## "materials": [...] }, ver _fade_materials).
var _revealing := false
var _reveal_time := 0.0
var _reveal_delays := {}
var _reveal_multimeshes: Array[Dictionary] = []
var _reveal_nodes: Array[Dictionary] = []
## Terreno en mallas fusionadas por trozos (ver TerrainBuilder): sustituye a
## los MultiMesh al acabar la aparición. Casillas de muro (tapan los lados de
## lo que tienen al lado).
var _terrain: Node3D
## Efectos ya precalentados en esta ejecución ("mortar", "laser"; ver
## _warm_up_effects).
static var _warmed := {}
var _terrain_builder: TerrainBuilder
var _wall_set := {}
## Zona con cuyas figuras se cambian muros de este nivel (0 = ninguna; lo pide
## Game antes de construirlo) y los que la tienen (ver WallScenery.plan).
var scenery_zone := 0
## Cuánto decorado lleva en los primeros niveles (campo "scenery_step", ver
## Levels.FIRST_STEPS; vacío = el de siempre).
var scenery_step := {}
var _scenery := {}
## Entradas y salidas de mazmorra (campo "gates", ver Gateway) y las casillas de muro que tapan.
var gates: Array = []
var gate_cells := {}
## Decorado sin función: nubes, hojas, chispas... (ver AirDecor).
var decor_settings := []
## Casillas ya exploradas (las que han estado cerca del cubo, ver
## mark_seen_around): el mapa de la pausa solo enseña esas. Se mantienen al
## morir y se borran al reiniciar. casilla -> distancia más corta a la que ha
## estado el cubo.
var _seen := {}
## El mapa de la pausa enseña el tablero entero aunque no se haya visto (ver
## reveal_whole_map).
var _map_revealed := false


func _ready() -> void:
	build()


## Prepara el tablero de un nivel de Levels.LIST (se construye con build()).
func configure(data: Dictionary) -> void:
	layout = PackedStringArray(data["layout"])
	start_heading = data["start_heading"]
	button_links = data.get("buttons", {})
	patrol_routes = data.get("patrols", {})
	spawner_settings = data.get("spawners", {})
	block_theme = data.get("theme", {})
	block_regions = data.get("theme_regions", [])
	scenery_zone = data.get("scenery", 0)
	scenery_step = data.get("scenery_step", {})
	decor_settings = data.get("decor", [])
	gates = data.get("gates", [])
	gate_cells = Gateway.cells_of(gates)
	mortar_settings = data.get("mortars", {})
	boss_settings = data.get("boss", {})
	interior_settings = data.get("interior", {})
	_shades.clear()
	light_opens = data.get("light_opens", "")
	dark_settings = data.get("dark", {})
	collectible_cell = data.get("collectible", NO_CELL)
	var shop: Variant = data.get("shop", false)
	has_shop = shop is Vector2i or shop == true
	_shop_config = shop if shop is Vector2i else NO_CELL
	_shop_front_config = data.get("shop_front", NO_CELL)
	chest_cells = data.get("chests", [])
	checkpoint_cells = data.get("checkpoints", [])


func build() -> void:
	for child in get_children():
		child.queue_free()
	_revealing = false
	_reveal_multimeshes.clear()
	_reveal_nodes.clear()
	_walkable.clear()
	_void.clear()
	_keys.clear()
	_doors.clear()
	_power_ups.clear()
	_collectible = null
	_breakables.clear()
	_bars.clear()
	_buttons.clear()
	_columns.clear()
	_broken_columns.clear()
	_ice_blocks.clear()
	_sliding_blocks.clear()
	_mirrors.clear()
	_light_mirrors.clear()
	_receivers.clear()
	_torch_items.clear()
	_wall_torches.clear()
	torch_version += 1
	darkness = null
	boss = null
	interior = null
	_collapsed.clear()
	_respawn_locked = false
	lights_changed.emit(1.0)
	rumbling = false
	tall_focus = Vector3.INF
	_enemies.clear()
	_solid_dirty = true
	_topology_version += 1
	_spawners.clear()
	_bridges.clear()
	_holes.clear()
	_teleports.clear()
	_spikes.clear()
	_geysers.clear()
	_crumbles.clear()
	_rockfalls.clear()
	_cannons.clear()
	_lasers.clear()
	_mortars.clear()
	_bombs.clear()
	_pending_effects.clear()
	_body_positions.clear()
	_seen.clear()
	_map_revealed = false
	shop_cell = NO_CELL
	shop_front = NO_CELL
	_protected.clear()
	_chests.clear()
	_coins.clear()
	_checkpoints.clear()
	active_checkpoint = NO_CELL
	var enemy_cells := {}
	var boss_cell: Vector2i = boss_settings.get("home", NO_CELL)
	var mirror_cells: Array[Vector2i] = []
	var mortar_cells: Array[Vector2i] = []
	## símbolo -> casillas de teletransporte
	var teleport_cells := {}
	var rockfall_cells: Array[Vector2i] = []
	var bridge_cells := {}

	_terrain_builder = TerrainBuilder.new()
	if not interior_settings.is_empty():
		_terrain_builder.shade = _shade_at
	_wall_set.clear()
	_scenery = WallScenery.plan(self) if scenery_zone > 0 else {}
	var goal_mat := _make_material(GOAL_COLOR)
	# Muros y baldosas normales se dibujan con MultiMesh (una llamada de dibujo
	# por tipo de bloque): los mapas grandes tienen miles de casillas.
	var wall_cells: Array[Vector2i] = []
	## "bloque" -> casillas; las del suelo, "bloque|0" y "bloque|1" (ajedrezado).
	var wall_groups := {}
	var floor_groups := {}
	## "bloque|figura" -> casillas de los muros con forma de otra cosa.
	var mound_groups := {}

	for z in layout.size():
		var row: String = layout[z]
		for x in row.length():
			var cell := Vector2i(x, z)
			var symbol := row[x]
			if symbol == VOID_CHAR:
				_void[cell] = true
				continue
			if symbol == LASER_CHAR:
				# El muro recortado lo dibuja el propio cañón.
				wall_cells.append(cell)
				_add_cannon(cell)
				continue
			if symbol == "#" or BUTTON_CHARS.contains(symbol) or symbol == MORTAR_CHAR \
					or symbol == LIGHT_CHAR or symbol == RECEIVER_CHAR or TORCH_WALLS.contains(symbol):
				wall_cells.append(cell)
				if gate_cells.has(cell):
					continue
				if _scenery.has(cell):
					# La base es un montículo; los ríos y las dunas no lo llevan.
					if _scenery[cell].has("mound"):
						_group(mound_groups, "%s|%d" % [_scenery[cell]["mound"], _scenery[cell]["kind"]], cell)
					continue
				_group(wall_groups, _block_at(cell, "wall"), cell)
				if symbol == MORTAR_CHAR:
					mortar_cells.append(cell)
				elif symbol == LIGHT_CHAR:
					add_child(LightBeam.create(self, cell, _free_side(cell)))
				elif symbol == RECEIVER_CHAR:
					_add_light_receiver(cell)
				elif TORCH_WALLS.contains(symbol):
					_add_wall_torch(cell, symbol == LIT_CHAR)
				elif symbol != "#":
					_add_button(cell, symbol)
				continue
			if symbol == COLUMN_CHAR:
				_group(floor_groups, "%s|%d" % [_block_at(cell, "floor"), (x + z) % 2], cell)
				_add_column(cell)
				continue
			if LIGHT_MIRROR_CHARS.contains(symbol):
				_group(floor_groups, "%s|%d" % [_block_at(cell, "floor"), (x + z) % 2], cell)
				_add_light_mirror(cell, symbol == "Z")
				continue
			if symbol == GUARDIAN_CHAR or symbol == MIRROR_CHAR:
				# Con suelo debajo, pero no se puede pasar.
				_group(floor_groups, "%s|%d" % [_block_at(cell, "floor"), (x + z) % 2], cell)
				if symbol == GUARDIAN_CHAR:
					boss_cell = cell
				else:
					mirror_cells.append(cell)
				continue
			_walkable[cell] = true
			if symbol == BRIDGE_CHAR:
				bridge_cells[cell] = true
				continue
			var tile := Vector3(CELL_SIZE * 0.96, FLOOR_THICKNESS, CELL_SIZE * 0.96)
			if symbol == "A" or (symbol == "." and checkpoint_cells.has(cell)):
				if symbol == "A":
					start_cell = cell
				_add_checkpoint(cell)
			elif symbol == "B":
				goal_cell = cell
				_add_box(cell, tile, -FLOOR_THICKNESS * 0.5, goal_mat)
				_add_glow(cell, GOAL_COLOR, GOAL_GLOW_POWER)
			else:
				_group(floor_groups, "%s|%d" % [_block_at(cell, "floor"), (x + z) % 2], cell)
			if KEY_CHARS.contains(symbol):
				_add_key(cell, symbol)
			elif symbol == TORCH_CHAR:
				_add_torch(cell)
			elif KEY_CHARS.to_upper().contains(symbol):
				_add_door(cell, symbol.to_lower())
			elif PowerUpCatalog.has_symbol(symbol):
				_add_power_up(cell, symbol)
			elif BREAKABLE_CHARS.contains(symbol):
				_add_breakable(cell, int(symbol))
			elif BAR_CHARS.contains(symbol.to_lower()):
				_add_bars(cell, symbol)
			elif symbol == CHASER_CHAR or symbol == BLOCKER_CHAR or symbol == TURRET_CHAR or symbol == PLANT_CHAR \
					or symbol == PLANTER_CHAR or PATROL_CHARS.contains(symbol):
				enemy_cells[cell] = symbol
			elif symbol == BOSS_CHAR:
				boss_cell = cell
			elif TELEPORT_CHARS.contains(symbol):
				_group(teleport_cells, symbol, cell)
			elif symbol == SPIKE_CHAR:
				_add_spikes(cell)
			elif symbol == GEYSER_CHAR:
				_add_geyser(cell)
			elif symbol == CRUMBLE_CHAR:
				_add_crumble(cell)
			elif symbol == ROCKFALL_CHAR:
				rockfall_cells.append(cell)
	_add_rockfalls(rockfall_cells)
	# Los cañones láser no tapan: su muro está recortado y deja ver el lado
	# del muro de al lado.
	for cell in wall_cells:
		if layout[cell.y][cell.x] != LASER_CHAR:
			_wall_set[cell] = true
	for id: String in wall_groups:
		_add_multimesh(wall_groups[id], id, Vector3(CELL_SIZE, WALL_HEIGHT, CELL_SIZE),
			WALL_HEIGHT * 0.5, Color.WHITE, TERRAIN_WALL)
	for key: String in mound_groups:
		var parts := key.split("|")
		var height: float = WallScenery.BASE_HEIGHT[int(parts[1])]
		_add_multimesh(mound_groups[key], parts[0], Vector3(CELL_SIZE, height, CELL_SIZE), height * 0.5,
			WallScenery.MOUND_TINTS.get(parts[0], WallScenery.MOUND_TINT), TERRAIN_WALL)
	var tile_size := Vector3(CELL_SIZE * 0.96, FLOOR_THICKNESS, CELL_SIZE * 0.96)
	for key: String in floor_groups:
		var parts := key.split("|")
		_add_multimesh(floor_groups[key], parts[0], tile_size, -FLOOR_THICKNESS * 0.5,
			FLOOR_DARK_TINT if parts[1] == "1" else Color.WHITE, TERRAIN_FLOOR)
	if not _void.is_empty():
		_add_foundations(wall_cells)
	# Terreno para la partida (se ve al acabar la aparición, ver _finish_reveal).
	_terrain = Node3D.new()
	_terrain.name = "Terrain"
	_terrain.visible = false
	add_child(_terrain)
	_terrain_builder.build(_terrain)
	if not _scenery.is_empty():
		WallScenery.build(_terrain, _scenery)
		for entry in WallScenery.reveal_entries(_scenery):
			add_child(entry["instance"])
			_reveal_multimeshes.append(entry)
	_terrain_builder = null
	for gate: Dictionary in gates:
		var gateway := Gateway.new(gate["kind"])
		gateway.position = Vector3(gate["cell"].x * CELL_SIZE, 0.0, gate["cell"].y * CELL_SIZE)
		add_child(gateway)
	for settings: Dictionary in decor_settings:
		if settings["kind"] == "lightning":
			add_child(StormFlashes.new())
		else:
			add_child(AirDecor.new(settings))
	if not dark_settings.is_empty():
		darkness = Darkness.new(self, dark_settings)
		add_child(darkness)
	_add_bridges(bridge_cells)
	_add_teleports(teleport_cells)
	if _walkable.has(collectible_cell):
		_collectible = GoldenCube.new()
		_collectible.position = Vector3(collectible_cell.x * CELL_SIZE, 0.0, collectible_cell.y * CELL_SIZE)
		add_child(_collectible)
	# Antes que los enemigos: la tienda (su zona protegida) y los cofres
	# cambian por dónde pueden pasar.
	if has_shop:
		_place_shop()
	for cell: Variant in chest_cells:
		if cell is Vector2i and _walkable.has(cell) and not opened_chests.has(cell):
			_add_chest(cell)
	for cell: Vector2i in enemy_cells:
		_add_spawner(cell, enemy_cells[cell])
	if boss_cell != NO_CELL:
		_add_boss(boss_cell)
	if not interior_settings.is_empty():
		interior = OriginInterior.new()
		interior.settings = interior_settings
		add_child(interior)
		interior.setup(self)
	for cell in mirror_cells:
		_add_mirror(cell)
	for cell in mortar_cells:
		_add_mortar(cell)
	for button in _buttons.values():
		button["near"] = _cells_within(button["front"], BUTTON_APPROACH_CELLS)
	active_checkpoint = start_cell
	_checkpoint_heading = start_heading
	for cell: Vector2i in _checkpoints:
		_checkpoints[cell].set_active(cell == start_cell)
	if _spawners.any(func(spawner: EnemySpawner) -> bool: return spawner.symbol == BLOCKER_CHAR):
		_prepare_nav()
	if _floor_can_crack():
		_prepare_holes()
	_warm_up_effects.call_deferred()


## Hay quien agriete el suelo: plantadores o un jefe.
func _floor_can_crack() -> bool:
	return boss != null or interior != null or not _crumbles.is_empty() or _spawners.any(func(spawner: EnemySpawner) -> bool: return spawner.symbol == PLANTER_CHAR)


## Precalentamiento de efectos: en el renderizador Compatibility cada tipo
## de material se compila la primera vez que se pinta, y en el móvil eso
## congelaba el juego un momento al disparar el primer cañón. Al cargar un
## nivel con cañones de bombas o láser se pintan unos fotogramas, en la
## casilla de salida (mientras lo tapa la pantalla de carga o el fundido),
## una bomba real que se enciende y explota, el humo y el destello del
## cañón, y un láser que choca, con sus chispas. Si algo agrieta el
## suelo, una baldosa que se hunde. Después se borra todo. Solo
## la primera vez en cada ejecución (los shaders quedan compilados).
func _warm_up_effects() -> void:
	var mortar := not _mortars.is_empty() and not _warmed.has("mortar")
	var laser := not _cannons.is_empty() and not _warmed.has("laser")
	var planter := _floor_can_crack() and not _warmed.has("planter")
	if not mortar and not laser and not planter:
		return
	var at := Vector3(start_cell.x * CELL_SIZE, 0.0, start_cell.y * CELL_SIZE)
	var made: Array[Node] = []
	var bomb: Bomb
	var bolt: LaserBolt
	var cannon: LaserCannon
	var hole: FloorHole
	if planter:
		_warmed["planter"] = true
		hole = _make_hole(start_cell)
		hole.position = at
		made.append(hole)
		add_child(hole)
		# Temblando y soltando polvo.
		hole._time_left = FloorHole.SHAKE_TIME * 0.5
		hole.update(0.016)
	if mortar:
		_warmed["mortar"] = true
		bomb = Bomb.create(self, at + Vector3(0.0, 0.5, 0.0), Vector3.ZERO)
		made.append(bomb)
		add_child(bomb)
		# Mecha encendida: casillas rojas de la zona.
		bomb._fuse_total = 1.0
		bomb.fuse_left = 1.0
		bomb._update_visuals(0.016)
		var smoke := MortarCannon.make_smoke(6, 0.5, Color.GRAY, 1.0, Vector2.ONE, Vector2.ONE, 1.5)
		smoke.position = at
		smoke.emitting = true
		made.append(smoke)
		add_child(smoke)
		var flash := MeshInstance3D.new()
		flash.mesh = MortarCannon._flash_mesh
		flash.material_override = MortarCannon._flash_material
		flash.position = at + Vector3(0.0, 0.5, 0.0)
		flash.transparency = 0.5
		made.append(flash)
		add_child(flash)
	if laser:
		_warmed["laser"] = true
		bolt = LaserBolt.create(Vector2(start_cell), Vector2(1, 0))
		bolt.position = at + Vector3(0.0, LaserCannon.HEIGHT, 0.0)
		made.append(bolt)
		add_child(bolt)
		cannon = _cannons.values()[0]["node"]
		cannon.process_mode = Node.PROCESS_MODE_ALWAYS
		cannon._fire_effect()
	for node in made:
		node.process_mode = Node.PROCESS_MODE_ALWAYS
	var before := get_children()
	await _warm_up_frames(3)
	if is_instance_valid(bomb):
		for effect in bomb.explode():
			effect.call()
	if is_instance_valid(bolt):
		bolt.explode(Vector2(start_cell))
	if is_instance_valid(hole):
		hole.update(FloorHole.SHAKE_TIME)
	# Lo que han creado las explosiones (fuego, humo, chispas, destellos y la
	# mancha de quemado) también se procesa en la pausa de la carga.
	for node in get_children():
		if not before.has(node):
			node.process_mode = Node.PROCESS_MODE_ALWAYS
			made.append(node)
	await _warm_up_frames(4)
	if is_instance_valid(cannon):
		cannon.process_mode = Node.PROCESS_MODE_INHERIT
	for node in made:
		if is_instance_valid(node):
			node.queue_free()


func _warm_up_frames(count: int) -> void:
	for i in count:
		if not is_inside_tree():
			return
		await RenderingServer.frame_post_draw


func _process(delta: float) -> void:
	if _revealing:
		_update_reveal(delta)
	else:
		for spawner in _spawners:
			spawner.update(delta)
		for trap: SpikeTrap in _spikes.values():
			trap.update(delta)
		for item: Dictionary in _cannons.values():
			item["node"].update(delta)
		_update_lasers(delta)
		_update_mortars(delta)
		_update_bombs(delta)
		if not _pending_effects.is_empty():
			_pending_effects.pop_front().call()
		_update_coins(delta)
		_update_holes(delta)
		_update_torches(delta)
	_check_enemy_hits()
	_check_spike_hits()
	_check_rockfall_hits()
	for item in _keys.values():
		item["node"].rotate_y(KEY_SPIN_SPEED * delta)
	for item in _torch_items.values():
		item["node"].rotate_y(KEY_SPIN_SPEED * delta)
	for item in _power_ups.values():
		var power_up: PowerUp = item["power_up"]
		item["node"].rotate(power_up.pickup_spin_axis, power_up.pickup_spin_speed * delta)


## Casilla por la que puede pasar el cubo: como is_terrain_walkable() y,
## además, sin un obstáculo (enemigo sólido) en ella.
func is_walkable(cell: Vector2i) -> bool:
	return is_terrain_walkable(cell) and not solid_enemy_at(cell)


## Casilla libre, sin puerta ni barrotes cerrados y sin muro destructible en
## pie (sin tener en cuenta a los enemigos).
func is_terrain_walkable(cell: Vector2i) -> bool:
	return _walkable.has(cell) and not _doors.has(cell) and not _breakables.has(cell) \
		and not bars_closed(cell) and not chest_closed(cell) and not _ice_blocks.has(cell)


## Casilla de vacío ('~' o fuera del mapa): el cubo que entra en ella se cae.
func is_void(cell: Vector2i) -> bool:
	if _void.has(cell):
		return true
	return cell.y < 0 or cell.y >= layout.size() or cell.x < 0 or cell.x >= layout[cell.y].length()


## Casilla de un puente colgante que sigue en pie.
func is_bridge(cell: Vector2i) -> bool:
	return _bridges.has(cell)


## Estabilidad que le queda a una casilla de puente (0..MAX_STABILITY), o -1
## si no es un puente en pie.
func bridge_stability(cell: Vector2i) -> int:
	return _bridges[cell].stability(cell) if _bridges.has(cell) else -1


## El cubo acaba de salir de `cell` (ya está en otra casilla): si era un
## puente, pierde estabilidad y, si llega a 0, el puente empieza a romperse
## (se cae unos segundos después, ver _on_bridge_break_due).
func cube_left_cell(cell: Vector2i) -> void:
	if _crumbles.has(cell):
		_crumble(cell)
	if not _bridges.has(cell):
		return
	var bridge: HangingBridge = _bridges[cell]
	var broke := bridge.wear(cell)
	Sfx.play("creak", 0.1, -4.0 * bridge.stability(cell) + (4.0 if broke else 0.0))


## Al puente se le ha acabado el aguante: cae entero, con el cubo si está
## encima o volcando hacia él.
func _on_bridge_break_due(origin: Vector2i, bridge: HangingBridge) -> void:
	if not is_instance_valid(bridge) or not _bridges.has(origin):
		return
	_collapse_bridge(origin, bridge)


## Tira el puente entero empezando por `origin` (sus casillas pasan a ser
## vacío) y deja caer al cubo si está encima o volcando hacia él.
func _collapse_bridge(origin: Vector2i, bridge: HangingBridge) -> void:
	var cube_cell := NO_CELL
	if cube and cube.is_alive() and bridge.has_cell(cube.roll_target()):
		cube_cell = cube.roll_target()
	for c in bridge.cells:
		_bridges.erase(c)
		_walkable.erase(c)
		_void[c] = true
	_topology_version += 1
	bridge.collapse(origin, cube_cell)
	Sfx.play("collapse")
	if cube_cell != NO_CELL:
		cube.drop()


## Si un plantador puede agrietar la baldosa de `cell`: suelo normal ('.')
## por el que pasan los enemigos, sin agujero ya, que no es la del cubito
## dorado, un cofre, la entrada de la tienda ni junto a la salida o la meta,
## y sin el cubo encima.
func can_crack(cell: Vector2i) -> bool:
	if not _walkable.has(cell) or _holes.has(cell) or not enemy_can_pass(cell):
		return false
	if layout[cell.y][cell.x] != "." or cell == collectible_cell or chest_cells.has(cell):
		return false
	for dir in DIRECTIONS:
		if cell + dir == start_cell or cell + dir == goal_cell:
			return false
	return not (cube and (cube.cell == cell or cube.roll_target() == cell))


## Agrieta la baldosa de `cell` (ver FloorHole); `source` es el plantador y
## `crack_time`, lo que tarda en hundirse; con `silent`, el ruido lo pone quien la
## rompe (nueve a la vez saturan).
func crack_floor(cell: Vector2i, source: Node, crack_time := FloorHole.CRACK_TIME, silent := false) -> bool:
	if not can_crack(cell):
		return false
	var hole := _make_hole(cell)
	hole.source = source
	hole.silent = silent
	hole.set_crack_time(crack_time)
	hole.position = Vector3(cell.x * CELL_SIZE, 0.0, cell.y * CELL_SIZE)
	add_child(hole)
	_holes[cell] = hole
	var volume := sound_volume(cell, SPIKE_SOUND_RADIUS, SPIKE_SOUND_FALLOFF)
	if not silent and not is_nan(volume):
		Sfx.play("crack", 0.15, volume - 4.0)
	return true


## Baldosa agrietada con el aspecto de la de `cell`.
func _make_hole(cell: Vector2i) -> FloorHole:
	var block := _block_at(cell, "floor")
	var spin := BlockCatalog.spin(block)
	var turns := (_cell_hash(cell) % spin) * (4 / spin) if spin > 1 else 0
	return FloorHole.create(_cell_hash(cell), block, _hole_tint(cell), turns)


func _hole_tint(cell: Vector2i) -> Color:
	var tint := FLOOR_DARK_TINT if (cell.x + cell.y) % 2 == 1 else Color.WHITE
	if interior:
		# Redondeada: FloorHole guarda una malla por cada tono.
		var light := _shade_at(Vector2(cell))
		tint *= Color(snappedf(light.r, 0.1), snappedf(light.g, 0.1), snappedf(light.b, 0.1))
	return tint


## Deja hechas las texturas de las grietas y los pedazos de cada tipo de
## baldosa del nivel: hacerlo al agrietar la primera daba un tirón en el móvil.
## En el interior de El Origen hay demasiados tonos: solo las texturas.
func _prepare_holes() -> void:
	if interior:
		FloorHole.prepare(_block_at(start_cell, "floor"), _hole_tint(start_cell))
		return
	for cell: Vector2i in _walkable:
		if layout[cell.y][cell.x] == "." or _crumbles.has(cell):
			FloorHole.prepare(_block_at(cell, "floor"), _hole_tint(cell))


## Agujeros (agrietados o abiertos) de un plantador.
func holes_of(source: Node) -> int:
	var count := 0
	for hole: FloorHole in _holes.values():
		if hole.source == source:
			count += 1
	return count


## Grietas, baldosas que se hunden y pozos que se cierran.
func _update_holes(delta: float) -> void:
	if _holes.is_empty():
		return
	for cell: Vector2i in _holes.keys():
		var hole: FloorHole = _holes[cell]
		if hole.phase == FloorHole.Phase.CRACKING and enemy_at(cell):
			# No se hunde con un enemigo encima.
			hole.hold()
		match hole.update(delta):
			FloorHole.Event.OPENED:
				if _crumbles.has(cell):
					_crumbles[cell].visible = false
				_walkable.erase(cell)
				_void[cell] = true
				_cells_changed([cell], true)
				_solid_dirty = true
				var volume := sound_volume(cell, SPIKE_SOUND_RADIUS, SPIKE_SOUND_FALLOFF)
				if not hole.silent and not is_nan(volume):
					Sfx.play("collapse", 0.1, volume - 6.0)
				_drop_cube_if_over(cell)
			FloorHole.Event.CLOSED:
				if _crumbles.has(cell):
					_crumbles[cell].visible = true
				_holes.erase(cell)
				_void.erase(cell)
				_walkable[cell] = true
				_cells_changed([cell], true)


## Se ha abierto un agujero en `cell`: si el cubo está encima o volcando
## hacia ella, se cae.
func _drop_cube_if_over(cell: Vector2i) -> void:
	if cube == null or not cube.is_alive() or cube.is_teleporting():
		return
	var anchor := to_local(cube.get_trail_anchor())
	var d := (Vector2(anchor.x, anchor.z) / CELL_SIZE - Vector2(cell)).abs()
	if cube.roll_target() == cell or maxf(d.x, d.y) < 0.5:
		cube.drop()


## Casilla con suelo (no es pared), haya lo que haya en ella.
func has_floor(cell: Vector2i) -> bool:
	return _walkable.has(cell)


## Casilla por la que pueden pasar los enemigos (sin contar a los demás
## enemigos): libre, sin puerta, barrotes cerrados, muro destructible ni
## cofre, y que no sea una casilla de inicio, la meta, un puente colgante, un
## teletransporte, unos pinchos ni la zona protegida de la tienda.
func enemy_can_pass(cell: Vector2i) -> bool:
	return is_terrain_walkable(cell) and cell != start_cell and cell != goal_cell \
		and not is_bridge(cell) and not _teleports.has(cell) and not _spikes.has(cell) \
		and not _geysers.has(cell) and not _crumbles.has(cell) and not _rockfalls.has(cell) \
		and not _checkpoints.has(cell) and not _protected.has(cell)


## Casilla de teletransporte conectada con `cell`, o NO_CELL si `cell` no es
## de teletransporte.
func teleport_partner(cell: Vector2i) -> Vector2i:
	return _teleports[cell]["partner"] if _teleports.has(cell) else NO_CELL


func is_teleport(cell: Vector2i) -> bool:
	return _teleports.has(cell)


## El cubo entra o sale por la casilla de teletransporte: brilla un momento.
func pulse_teleport(cell: Vector2i) -> void:
	if _teleports.has(cell):
		_teleports[cell]["node"].pulse()


## Hay algún enemigo (de cualquier tipo) ocupando la casilla.
func enemy_at(cell: Vector2i) -> bool:
	for enemy in _enemies:
		if enemy.occupies(cell):
			return true
	return false


## Hay un enemigo sólido (obstáculo) ocupando la casilla, sin contar `except`.
## Se consulta muchísimo (en cada búsqueda de camino), así que usa la tabla
## _solid_cells en lugar de recorrer los enemigos.
func solid_enemy_at(cell: Vector2i, except: Enemy = null) -> bool:
	if _solid_dirty:
		_solid_dirty = false
		_solid_cells.clear()
		for enemy in _enemies:
			if enemy.solid:
				for c in enemy.solid_cells():
					if not _solid_cells.has(c):
						_solid_cells[c] = []
					if not _solid_cells[c].has(enemy):
						_solid_cells[c].append(enemy)
	var found: Array = _solid_cells.get(cell, [])
	for enemy in found:
		if enemy != except:
			return true
	return false


## Enemigo aturdido en la casilla (ver Enemy.is_stunned), o null.
func stunned_enemy_at(cell: Vector2i) -> Enemy:
	for enemy in _enemies:
		if enemy.is_stunned_at(cell):
			return enemy
	return null


## Golpes que tienen anunciados los enemigos, sin contar `except` (ver
## Enemy.pending_strike).
func pending_strikes(except: Enemy) -> Array[Vector3]:
	var strikes: Array[Vector3] = []
	for enemy in _enemies:
		if enemy != except:
			strikes.append_array(enemy.pending_strikes())
	return strikes


## Un enemigo sólido ha cambiado las casillas que ocupa.
func solid_cells_changed() -> void:
	_solid_dirty = true


func topology_version() -> int:
	return _topology_version


# --- Rejilla para buscar caminos -----------------------------------------------
#
# Cada casilla es un número (fila a fila, con NAV_MARGIN casillas alrededor para
# no tener que mirar si se sale del mapa). Recorrerla es mucho más rápido
# que los diccionarios de casillas, que en los niveles grandes daban tirones.

const NAV_MARGIN := 2

func _refresh_nav() -> void:
	if _nav_version == _topology_version:
		return
	_nav_version = _topology_version
	_nav_width = 0
	for row in layout:
		_nav_width = maxi(_nav_width, row.length())
	_nav_width += NAV_MARGIN * 2
	_nav_size = _nav_width * (layout.size() + NAV_MARGIN * 2)
	_enemy_grid = PackedByteArray()
	for i in 2:
		_cube_grids[i] = PackedByteArray()
		_goal_steps[i] = PackedInt32Array()
	# Donde sigue el cubo al entrar en cada casilla: ella misma o la pareja del
	# teletransporte.
	_nav_landings.resize(_nav_size)
	for i in _nav_size:
		_nav_landings[i] = i
	for cell: Vector2i in _teleports:
		_nav_landings[nav_index(cell)] = nav_index(_teleports[cell]["partner"])


## Han cambiado solo esas casillas: se corrigen en la rejilla en lugar de
## rehacerla entera, que en el móvil daba un tirón. Los agujeros que se abren y
## se cierran (`hole`) no cambian los pasos hasta la meta: se calculan como si
## no estuvieran (ver _route_downhill).
func _cells_changed(cells: Array, hole := false) -> void:
	var known := _nav_version == _topology_version
	_topology_version += 1
	if not known:
		return
	_nav_version = _topology_version
	for cell: Vector2i in cells:
		var index := nav_index(cell)
		if not _enemy_grid.is_empty():
			_enemy_grid[index] = int(enemy_can_pass(cell))
		for i in 2:
			if _cube_grids[i].is_empty():
				continue
			var open := int(_cube_passes(cell, i))
			if _cube_grids[i][index] != open:
				_cube_grids[i][index] = open
				if not hole:
					_goal_steps[i] = PackedInt32Array()


## El cubo puede pasar por la casilla, con los barrotes (0) o sin contarlos (1).
func _cube_passes(cell: Vector2i, through_bars: int) -> bool:
	return _walkable.has(cell) and (through_bars == 1 or not bars_closed(cell))


## Número de la casilla. Las que están más allá del margen son la 0 (una
## esquina, por la que no se puede ir).
func nav_index(cell: Vector2i) -> int:
	_refresh_nav()
	var x := cell.x + NAV_MARGIN
	var index := (cell.y + NAV_MARGIN) * _nav_width + x
	return index if x >= 0 and x < _nav_width and index >= 0 and index < _nav_size else 0


func nav_cell(index: int) -> Vector2i:
	@warning_ignore("integer_division")
	return Vector2i(index % _nav_width - NAV_MARGIN, index / _nav_width - NAV_MARGIN)


func nav_size() -> int:
	_refresh_nav()
	return _nav_size


## Lo que hay que sumar para ir a cada casilla vecina, en el orden de DIRECTIONS.
func nav_steps() -> PackedInt32Array:
	_refresh_nav()
	return PackedInt32Array([-_nav_width, 1, _nav_width, -1])


## 1 en las casillas en las que enemy_can_pass() es true. Es la de todos: para
## tachar casillas hay que duplicarla.
func enemy_grid() -> PackedByteArray:
	_refresh_nav()
	if _enemy_grid.is_empty():
		_enemy_grid.resize(_nav_size)
		for cell: Vector2i in _walkable:
			if enemy_can_pass(cell):
				_enemy_grid[nav_index(cell)] = 1
	return _enemy_grid


## Casillas con enemigos sólidos, sin contar `except` (ver solid_enemy_at).
func solid_cells_except(except: Enemy) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for enemy in _enemies:
		if enemy.solid and enemy != except:
			cells.append_array(enemy.solid_cells())
	return cells


## Camino más corto del cubo desde `from` hasta la meta, sin incluir `from`
## (vacío si no hay): como si las puertas y los muros destructibles estuvieran
## abiertos, respetando los barrotes cerrados si se puede. Al entrar en un
## teletransporte sigue desde su pareja (el camino incluye los dos) y no vuelve
## a usarlo.
func route_to_goal(from: Vector2i) -> Array[Vector2i]:
	if from != goal_cell and has_floor(from):
		for through_bars in 2:
			_ensure_goal_steps(through_bars)
			var route := _route_downhill(from, through_bars)
			if not route.is_empty():
				return route
	return []


## Va bajando por los pasos que faltan hasta la meta, sin pisar agujeros. Si no
## puede seguir, o si pasa por un teletransporte, hace la búsqueda completa
## (_route_search), que es la que sabe cuáles se han usado ya.
func _route_downhill(from: Vector2i, through_bars: int) -> Array[Vector2i]:
	var grid := _cube_grids[through_bars]
	var left := _goal_steps[through_bars]
	var at := nav_index(from)
	if grid[at] == 0 or _teleports.has(from):
		return _route_search(from, grid)
	var route: Array[Vector2i] = []
	var steps := nav_steps()
	for here in range(left[at], 0, -1):
		var next := -1
		for step in steps:
			var n := at + step
			if grid[n] == 1 and left[_nav_landings[n]] == here - 1:
				next = n
				break
		if next < 0 or _nav_landings[next] != next:
			return _route_search(from, grid)
		route.append(nav_cell(next))
		at = next
	return route


## Búsqueda desde `from`, pasando una sola vez por cada casilla.
func _route_search(from: Vector2i, grid: PackedByteArray) -> Array[Vector2i]:
	var start := nav_index(from)
	var goal := nav_index(goal_cell)
	var came := PackedInt32Array()
	came.resize(_nav_size)
	came.fill(-1)
	came[start] = start
	var queue := PackedInt32Array([start])
	var head := 0
	var steps := nav_steps()
	while head < queue.size() and came[goal] < 0:
		var current := queue[head]
		head += 1
		for step in steps:
			var n := current + step
			if grid[n] == 0 or came[n] >= 0:
				continue
			came[n] = current
			var landing := _nav_landings[n]
			if landing == n:
				queue.append(n)
			elif came[landing] < 0:
				came[landing] = n
				queue.append(landing)
	var route: Array[Vector2i] = []
	if came[goal] < 0:
		return route
	var at := goal
	while at != start:
		route.append(nav_cell(at))
		at = came[at]
	route.reverse()
	return route


## Pasos hasta la meta desde cada casilla (-1 si no se llega), hacia atrás y
## como si no hubiera ningún agujero abierto.
func _ensure_goal_steps(through_bars: int) -> void:
	_refresh_nav()
	if _cube_grids[through_bars].is_empty():
		var fresh := PackedByteArray()
		fresh.resize(_nav_size)
		for cell: Vector2i in _walkable:
			if _cube_passes(cell, through_bars):
				fresh[nav_index(cell)] = 1
		_cube_grids[through_bars] = fresh
	if not _goal_steps[through_bars].is_empty():
		return
	var grid := _cube_grids[through_bars].duplicate()
	for cell: Vector2i in _holes:
		if through_bars == 1 or not bars_closed(cell):
			grid[nav_index(cell)] = 1
	var left := PackedInt32Array()
	left.resize(_nav_size)
	left.fill(-1)
	var goal := nav_index(goal_cell)
	if grid[goal] == 1:
		left[goal] = 0
		var queue := PackedInt32Array([goal])
		var head := 0
		var steps := nav_steps()
		while head < queue.size():
			var current := queue[head]
			head += 1
			# A un teletransporte se llega entrando en su pareja.
			var entry := _nav_landings[current]
			if grid[entry] == 0:
				continue
			var further := left[current] + 1
			for step in steps:
				var n := entry + step
				if grid[n] == 1 and left[n] < 0:
					left[n] = further
					queue.append(n)
	_goal_steps[through_bars] = left


## Deja hecha la rejilla al cargar, para que no se note al empezar a jugar.
func _prepare_nav() -> void:
	enemy_grid()
	for i in 2:
		_ensure_goal_steps(i)


## Zona del tablero que hay que ver entera con el cubo en `cell`: la de "view"
## del jefe. Sin área si no hay ninguna.
func view_region(cell: Vector2i) -> Rect2i:
	var region: Rect2i = boss_settings.get("view", Rect2i())
	return region if region.has_point(cell) else Rect2i()


## El cubo ha muerto: los enemigos le pierden la pista.
func notify_cube_died() -> void:
	for enemy in _enemies:
		enemy.on_cube_died()
	if interior:
		interior.on_cube_died()


## Si un enemigo letal (o los pinchos de un obstáculo) toca al cubo, el cubo
## explota.
func _check_enemy_hits() -> void:
	if cube == null or not cube.is_vulnerable():
		return
	var anchor := to_local(cube.get_trail_anchor())
	var cube_pos := Vector2(anchor.x, anchor.z) / CELL_SIZE
	for enemy in _enemies:
		if enemy.touches_cube(cube_pos):
			cube.die(enemy.kind())
			return


## Casillas que lanza hacia delante el géiser de `cell` ahora mismo (0 si no
## es un géiser o no está soplando).
func geyser_reach(cell: Vector2i) -> int:
	return GEYSER_REACH if _geysers.has(cell) and _geysers[cell].is_erupting() else 0


func is_geyser(cell: Vector2i) -> bool:
	return _geysers.has(cell)


func is_crumble(cell: Vector2i) -> bool:
	return _crumbles.has(cell)


## El géiser de `cell` lanza al cubo.
func launch_from_geyser(cell: Vector2i) -> void:
	if _geysers.has(cell):
		_geysers[cell].launch()
		Sfx.play("geyser_launch", 0.08, -2.0)


func _add_geyser(cell: Vector2i) -> void:
	var geyser := Geyser.create(_cell_hash(cell))
	geyser.position = Vector3(cell.x * CELL_SIZE, 0.0, cell.y * CELL_SIZE)
	add_child(geyser)
	geyser.phase_changed.connect(_on_geyser_phase.bind(cell))
	_geysers[cell] = geyser


## Avisa y sopla con su sonido, más bajo cuanto más lejos del cubo.
func _on_geyser_phase(phase: int, cell: Vector2i) -> void:
	if phase == Geyser.Phase.CALM:
		return
	var volume := sound_volume(cell, SPIKE_SOUND_RADIUS, SPIKE_SOUND_FALLOFF)
	if not is_nan(volume):
		Sfx.play("geyser_warn" if phase == Geyser.Phase.WARN else "geyser_burst", 0.08, volume - 4.0)


func _add_crumble(cell: Vector2i) -> void:
	var rock := CrumbleRock.create(_cell_hash(cell))
	rock.position = Vector3(cell.x * CELL_SIZE, 0.0, cell.y * CELL_SIZE)
	add_child(rock)
	_crumbles[cell] = rock


## El cubo ha salido de una roca que se desmorona: tiembla y se hunde (como
## una baldosa agrietada, ver FloorHole) y vuelve al rato.
func _crumble(cell: Vector2i) -> void:
	if _holes.has(cell):
		return
	var hole := _make_hole(cell)
	hole.silent = true
	hole.set_crack_time(CRUMBLE_DELAY)
	hole.set_open_time(CRUMBLE_OPEN)
	hole.position = Vector3(cell.x * CELL_SIZE, 0.0, cell.y * CELL_SIZE)
	add_child(hole)
	_holes[cell] = hole
	_crumbles[cell].shake(CRUMBLE_DELAY)
	var volume := sound_volume(cell, SPIKE_SOUND_RADIUS, SPIKE_SOUND_FALLOFF)
	if not is_nan(volume):
		Sfx.play("rock_crumble", 0.1, volume - 2.0)


func is_rockfall(cell: Vector2i) -> bool:
	return _rockfalls.has(cell)


## Desprendimientos en grupos de casillas seguidas (también en diagonal): cada
## grupo empieza el ciclo en un punto distinto y sus rocas caen una tras otra.
func _add_rockfalls(cells: Array[Vector2i]) -> void:
	var left := {}
	for cell in cells:
		left[cell] = true
	while not left.is_empty():
		var first: Vector2i = left.keys()[0]
		var group: Array[Vector2i] = []
		var queue: Array[Vector2i] = [first]
		left.erase(first)
		while not queue.is_empty():
			var c: Vector2i = queue.pop_front()
			group.append(c)
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					var n := c + Vector2i(dx, dz)
					if left.has(n):
						left.erase(n)
						queue.append(n)
		group.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x + a.y < b.x + b.y)
		var offset := float(_cell_hash(group[0]) % 997) * 0.53
		for i in group.size():
			var cell := group[i]
			var fall := RockFall.create(offset - i * ROCKFALL_STAGGER, _cell_hash(cell))
			fall.position = Vector3(cell.x * CELL_SIZE, 0.0, cell.y * CELL_SIZE)
			add_child(fall)
			fall.phase_changed.connect(_on_rockfall_phase.bind(cell, i == 0))
			_rockfalls[cell] = fall


## Sonidos del desprendimiento (solo el de la primera roca de cada grupo para
## el aviso), más bajos cuanto más lejos del cubo.
func _on_rockfall_phase(phase: int, cell: Vector2i, leader: bool) -> void:
	var sound := ""
	if phase == RockFall.Phase.WARN and leader:
		sound = "rockfall_warn"
	elif phase == RockFall.Phase.SETTLE:
		sound = "rockfall_hit"
	if sound.is_empty():
		return
	var volume := sound_volume(cell, SPIKE_SOUND_RADIUS, SPIKE_SOUND_FALLOFF)
	if not is_nan(volume):
		Sfx.play(sound, 0.1, volume - (3.0 if leader else 5.0))


## Si cae una roca en la casilla del cubo (o en la que entra o deja, lo bastante
## cerca), el cubo muere.
func _check_rockfall_hits() -> void:
	if _rockfalls.is_empty() or cube == null or not cube.is_vulnerable():
		return
	var anchor := to_local(cube.get_trail_anchor())
	var cube_pos := Vector2(anchor.x, anchor.z) / CELL_SIZE
	for c: Vector2i in [cube.cell, cube.roll_target()]:
		var fall: RockFall = _rockfalls.get(c)
		if fall == null or not fall.is_dangerous():
			continue
		var d := (cube_pos - Vector2(c)).abs()
		if maxf(d.x, d.y) < SPIKE_HIT_DISTANCE:
			cube.die("rocks")
			return


func is_spikes(cell: Vector2i) -> bool:
	return _spikes.has(cell)


## Si el cubo está sobre una casilla con los pinchos fuera (o volcando hacia
## ella o desde ella lo bastante cerca), el cubo explota.
func _check_spike_hits() -> void:
	if _spikes.is_empty() or cube == null or not cube.is_vulnerable():
		return
	var anchor := to_local(cube.get_trail_anchor())
	var cube_pos := Vector2(anchor.x, anchor.z) / CELL_SIZE
	for c: Vector2i in [cube.cell, cube.roll_target()]:
		var trap: SpikeTrap = _spikes.get(c)
		if trap == null or not trap.is_dangerous():
			continue
		var d := (cube_pos - Vector2(c)).abs()
		if maxf(d.x, d.y) < SPIKE_HIT_DISTANCE:
			cube.die("spikes")
			return


func _add_spikes(cell: Vector2i) -> void:
	var trap := SpikeTrap.create()
	trap.position = Vector3(cell.x * CELL_SIZE, 0.0, cell.y * CELL_SIZE)
	add_child(trap)
	_spikes[cell] = trap
	trap.extended.connect(_on_spikes_extended.bind(cell))


## Sonido de los pinchos al salir, más bajo cuanto más lejos del cubo (y nada
## si están lejos, para que no suenen todos los del mapa).
func _on_spikes_extended(cell: Vector2i) -> void:
	if cube == null:
		return
	var distance := Vector2(cube.cell).distance_to(Vector2(cell))
	if distance <= SPIKE_SOUND_RADIUS:
		Sfx.play("spikes", 0.08, -SPIKE_SOUND_FALLOFF * distance)


func is_cannon(cell: Vector2i) -> bool:
	return _cannons.has(cell)


## El cañón se mete en el muro y apunta a su única casilla libre (como los
## botones).
func _add_cannon(cell: Vector2i) -> void:
	var facing := _free_side(cell)
	if facing == Vector2i.ZERO:
		push_warning("Cañón láser en %s sin casilla libre al lado" % cell)
		facing = Vector2i.DOWN
	var cannon := LaserCannon.create(_block_at(cell, "wall"), _block_at(cell, "floor"))
	cannon.position = Vector3(cell.x * CELL_SIZE, 0.0, cell.y * CELL_SIZE)
	cannon.rotation.y = atan2(facing.x, facing.y)
	add_child(cannon)
	_cannons[cell] = {"node": cannon, "facing": facing}
	cannon.fired.connect(_on_cannon_fired.bind(cell))
	cannon.beeped.connect(_on_cannon_beeped.bind(cell))


## Primera casilla de al lado (no en diagonal) que no es muro, botón, cañón
## ni vacío, o Vector2i.ZERO si no hay.
func _free_side(cell: Vector2i) -> Vector2i:
	for dir: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		var n := cell + dir
		if n.y >= 0 and n.y < layout.size() and n.x >= 0 and n.x < layout[n.y].length() \
				and not "#~".contains(layout[n.y][n.x]) and not BUTTON_CHARS.contains(layout[n.y][n.x]) \
				and layout[n.y][n.x] != LASER_CHAR and layout[n.y][n.x] != MORTAR_CHAR \
				and layout[n.y][n.x] != LIGHT_CHAR and layout[n.y][n.x] != RECEIVER_CHAR \
				and not TORCH_WALLS.contains(layout[n.y][n.x]):
			return dir
	return Vector2i.ZERO


## Volumen (dB) de un sonido de cañón según lo lejos que esté del cubo, o NAN
## si está demasiado lejos para oírse.
func _cannon_volume(cell: Vector2i) -> float:
	if cube == null:
		return NAN
	var distance := Vector2(cube.cell).distance_to(Vector2(cell))
	return -LASER_SOUND_FALLOFF * distance if distance <= LASER_SOUND_RADIUS else NAN


func _on_cannon_beeped(cell: Vector2i) -> void:
	var volume := _cannon_volume(cell)
	if not is_nan(volume):
		Sfx.play("laser_beep", 0.0, volume)


## Sale un láser por la boca del cañón (en el borde de su casilla).
func _on_cannon_fired(cell: Vector2i) -> void:
	var dir := Vector2(_cannons[cell]["facing"])
	fire_laser(Vector2(cell) + dir * 0.5, dir)
	var volume := _cannon_volume(cell)
	if not is_nan(volume):
		Sfx.play("laser", 0.06, volume)


## Lanza un láser desde `from` (casillas) en la dirección `dir`. Con `reach`
## se apaga solo tras recorrer esas casillas; `source` es quien dispara (el
## láser no choca con él).
func fire_laser(from: Vector2, dir: Vector2, reach := INF, source: Node = null) -> void:
	var bolt := LaserBolt.create(from, dir)
	bolt.reach_left = reach
	bolt.source = source
	add_child(bolt)
	_lasers.append(bolt)


## Si un láser se para al entrar en la casilla (muro, puerta, barrotes
## cerrados o muro destructible). Ver _laser_stop.
func laser_blocked(cell: Vector2i) -> bool:
	return _laser_stop(cell) >= 0.0


## Volumen (dB) de un sonido en `cell` que se deja de oír a `radius`
## casillas del cubo y baja `falloff` dB por casilla, o NAN si no se oye.
func sound_volume(cell: Vector2i, radius: float, falloff: float) -> float:
	if cube == null:
		return NAN
	var distance := Vector2(cube.cell).distance_to(Vector2(cell))
	return NAN if distance > radius else -falloff * distance


## Mueve los láseres y hace chocar los que tocan algo.
func _update_lasers(delta: float) -> void:
	if _lasers.is_empty():
		return
	var grid := get_grid_size()
	for bolt: LaserBolt in _lasers.duplicate():
		var advance := LASER_SPEED * delta
		bolt.board_pos += bolt.direction * advance
		bolt.reach_left -= advance
		var p := bolt.board_pos
		if p.x < -2.0 or p.y < -2.0 or p.x > grid.x + 1.0 or p.y > grid.y + 1.0:
			# Se ha ido por el vacío de fuera del mapa.
			_lasers.erase(bolt)
			bolt.queue_free()
			continue
		var impact := _laser_impact(bolt)
		if is_nan(impact.x):
			if bolt.reach_left <= 0.0:
				_lasers.erase(bolt)
				bolt.fade_out()
			continue
		_lasers.erase(bolt)
		bolt.explode(impact)
		var volume := _cannon_volume(Vector2i(roundi(impact.x), roundi(impact.y)))
		if not is_nan(volume):
			Sfx.play("laser_hit", 0.1, volume)


## Punto (en casillas) donde choca el láser en este fotograma, o (NAN, NAN)
## si no choca con nada. Si toca al cubo y es vulnerable, el cubo explota.
func _laser_impact(bolt: LaserBolt) -> Vector2:
	var dir := bolt.direction
	var front := bolt.board_pos + dir * LaserBolt.LENGTH * 0.5
	var best := Vector2(NAN, NAN)
	var best_along := INF
	# Lo que haya en la casilla de la punta: muro, puerta o barrotes.
	var cell := Vector2i(roundi(front.x), roundi(front.y))
	var stop := _laser_stop(cell)
	if stop >= 0.0:
		var face := Vector2(cell) - dir * stop
		if (front - face).dot(dir) >= 0.0:
			best = face
			best_along = (face - bolt.board_pos).dot(dir)
	# El cubo (salvo si está cayendo del cielo, saltando por encima o
	# teletransportándose).
	var hit_cube := false
	if cube and cube.is_alive() and not cube.is_appearing() and not cube.is_teleporting() \
			and not cube.is_above(LaserCannon.HEIGHT + LaserBolt.CORE_RADIUS):
		var anchor := to_local(cube.get_trail_anchor())
		var along := _laser_touch(bolt, Vector2(anchor.x, anchor.z) / CELL_SIZE, LASER_CUBE_RADIUS)
		if along < best_along:
			best_along = along
			best = bolt.board_pos + dir * along
			hit_cube = true
	for enemy in _enemies:
		if enemy.is_appearing() or enemy == bolt.source:
			continue
		var along := _laser_touch(bolt, enemy.board_position(), LASER_ENEMY_RADIUS)
		if along < best_along:
			best_along = along
			best = bolt.board_pos + dir * along
			hit_cube = false
	if hit_cube:
		cube.die("laser")
	return best


## Si el láser toca un cuerpo de radio `radius` con centro en `center`
## (casillas), la distancia a lo largo del láser desde su centro hasta el
## punto de choque; si no, INF.
func _laser_touch(bolt: LaserBolt, center: Vector2, radius: float) -> float:
	var offset := center - bolt.board_pos
	var along := offset.dot(bolt.direction)
	if absf(offset.cross(bolt.direction)) >= radius or absf(along) >= radius + LaserBolt.LENGTH * 0.5:
		return INF
	return maxf(along - radius, -LaserBolt.LENGTH * 0.5)


## Distancia desde el centro de la casilla hasta la cara contra la que choca
## un láser que entra en ella, o -1 si el láser la atraviesa (casillas libres,
## vacío, puentes y fuera del mapa).
func _laser_stop(cell: Vector2i) -> float:
	if cell.y < 0 or cell.y >= layout.size() or cell.x < 0 or cell.x >= layout[cell.y].length():
		return -1.0
	if _is_wall(cell) and not BREAKABLE_CHARS.contains(layout[cell.y][cell.x]):
		return CELL_SIZE * 0.5
	if _breakables.has(cell):
		return CELL_SIZE * 0.5
	if _doors.has(cell):
		return DOOR_THICKNESS * 0.5
	if bars_closed(cell):
		return 0.06
	return -1.0


# --- Cañones de bombas -------------------------------------------------------

func is_mortar(cell: Vector2i) -> bool:
	return _mortars.has(cell)


## Cañón de bombas encima del muro de `cell`, con lo que diga mortar_settings
## o, si no, mirando en reposo hacia donde tiene más casillas libres a su
## alcance (luego gira hacia el cubo).
func _add_mortar(cell: Vector2i) -> void:
	var settings: Dictionary = mortar_settings.get(cell, {})
	var range_value: Variant = settings.get("range", MortarCannon.RANGE)
	var reach: int = range_value.x if range_value is Vector2i else int(range_value)
	var facing: Vector2i = settings.get("facing", Vector2i.ZERO)
	if facing == Vector2i.ZERO:
		var best := -1
		for dir: Vector2i in [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.UP, Vector2i.LEFT]:
			var count := 0
			for c: Vector2i in _walkable:
				if _in_reach(cell, reach, c) and (c.x - cell.x) * dir.x + (c.y - cell.y) * dir.y >= 1:
					count += 1
			if count > best:
				best = count
				facing = dir
	var cannon := MortarCannon.create(facing, reach)
	cannon.position = Vector3(cell.x * CELL_SIZE, WALL_HEIGHT, cell.y * CELL_SIZE)
	add_child(cannon)
	_mortars[cell] = cannon
	cannon.fired.connect(_on_mortar_fired.bind(cell))


## La casilla `target` está al alcance de un cañón en `cell` con alcance
## `reach` (casillas en cualquier dirección: gira 360°).
static func _in_reach(cell: Vector2i, reach: int, target: Vector2i) -> bool:
	var offset := target - cell
	return offset != Vector2i.ZERO and offset.length_squared() <= reach * reach


## El cubo está en el tablero y se le puede apuntar.
func _cube_targetable() -> bool:
	return cube != null and cube.is_alive() and not cube.is_finished and not cube.is_appearing() \
		and not cube.is_teleporting()


func _update_mortars(delta: float) -> void:
	var planned := false
	for cell: Vector2i in _mortars:
		var cannon: MortarCannon = _mortars[cell]
		cannon.update(delta)
		if not planned and cannon.wants_to_fire() and _cube_targetable() \
				and _in_reach(cell, cannon.reach, cube.cell):
			# Como mucho un cañón calcula su tiro en cada fotograma, y si no
			# encuentra blanco espera un poco: es lo más lento de las bombas.
			cannon.postpone()
			var target := _mortar_target(cell, cannon)
			var shot := _plan_mortar_shot(cell, target) if target != NO_CELL else {}
			if not shot.is_empty():
				cannon.aim(shot["yaw"], shot["pitch"], shot["velocity"])
			planned = true


## Casilla donde caerá la bomba: la del camino previsto del cubo en la que
## estará más o menos cuando la bomba lleve un rato en el suelo (o un poco
## antes), siempre libre y al alcance del cañón. NO_CELL si no hay ninguna.
func _mortar_target(cell: Vector2i, cannon: MortarCannon) -> Vector2i:
	var path := _predict_cube_path(24)
	var step := cube.step_time()
	var extra := randf_range(-0.6, 1.4)
	var index := 0
	# Dos pasadas: el tiempo de vuelo depende de la casilla elegida.
	var flight := 1.5
	for i in 2:
		var previous := index
		index = clampi(roundi((MortarCannon.AIM_TIME + flight + extra) / step), 0, path.size() - 1)
		if i > 0 and index == previous:
			break
		var shot := _plan_mortar_shot(cell, path[index])
		if not shot.is_empty():
			flight = shot["time"]
	for k in range(index, -1, -1):
		var c: Vector2i = path[k]
		if _bomb_target_ok(c) and _in_reach(cell, cannon.reach, c):
			return c
	return NO_CELL


## Casilla en la que puede caer una bomba: libre (por donde pasan el cubo y
## los enemigos), sin ser la salida ni la meta, y tan lejos de la entrada de la
## tienda que la explosión no llegue (con una casilla de margen por si rueda).
func _bomb_target_ok(cell: Vector2i) -> bool:
	return is_terrain_walkable(cell) and cell != start_cell and cell != goal_cell and not _void.has(cell) \
		and not _checkpoints.has(cell) and not _bomb_near_shop(cell)


func _bomb_near_shop(cell: Vector2i) -> bool:
	if shop_front == NO_CELL:
		return false
	var d := (cell - shop_front).abs()
	return maxi(d.x, d.y) <= BOMB_BLAST_CELLS + 1


## Casillas por las que pasará el cubo si nadie gira, empezando por la suya:
## sigue recto y, al chocar, rebota (hasta `count` casillas).
func _predict_cube_path(count: int) -> Array[Vector2i]:
	var path: Array[Vector2i] = [cube.cell]
	var dir := cube.heading
	var current := cube.cell
	while path.size() < count:
		var next := current + dir
		if not is_terrain_walkable(next):
			dir = -dir
			next = current + dir
			if not is_terrain_walkable(next):
				break
		path.append(next)
		current = next
	return path


## Trayectoria de una bomba desde el cañón de `cell` hasta el centro de
## `target`: giro, inclinación, velocidad de salida y tiempo de vuelo
## ({ "yaw", "pitch", "velocity", "time" }), con la inclinación más baja de
## MORTAR_PITCHES que no choca con ningún muro por el camino (o la más alta si
## todas chocan). Vacío si no hay trayectoria.
func _plan_mortar_shot(cell: Vector2i, target: Vector2i) -> Dictionary:
	var origin := Vector3(cell.x * CELL_SIZE, WALL_HEIGHT, cell.y * CELL_SIZE)
	var land := Vector3(target.x * CELL_SIZE, Bomb.INRADIUS, target.y * CELL_SIZE)
	var yaw := atan2(land.x - origin.x, land.z - origin.z)
	var result := {}
	for degrees in MORTAR_PITCHES:
		var pitch := deg_to_rad(degrees)
		var muzzle := origin + MortarCannon.muzzle_offset(yaw, pitch)
		var flat := Vector2(land.x - muzzle.x, land.z - muzzle.z)
		var d := flat.length()
		var drop := muzzle.y - land.y
		var denom := 2.0 * cos(pitch) * cos(pitch) * (d * tan(pitch) + drop)
		if d < 0.05 or denom <= 0.0:
			continue
		# Tiro parabólico con ese ángulo: v² = g·d² / (2·cos²θ·(d·tanθ + h)).
		var speed := sqrt(Bomb.GRAVITY * d * d / denom)
		var dir := flat / d
		var velocity := Vector3(dir.x * speed * cos(pitch), speed * sin(pitch), dir.y * speed * cos(pitch))
		result = {"yaw": yaw, "pitch": pitch, "velocity": velocity, "time": d / (speed * cos(pitch))}
		if _arc_clear(cell, muzzle, velocity, result["time"]):
			break
	return result


## La bomba que sale de `muzzle` con `velocity` no choca con nada en los
## primeros `time` segundos (salvo con el muro de su propio cañón).
func _arc_clear(cell: Vector2i, muzzle: Vector3, velocity: Vector3, time: float) -> bool:
	const SAMPLES := 24
	for i in range(1, SAMPLES):
		var t := time * i / SAMPLES
		var p := muzzle + velocity * t + Vector3.DOWN * Bomb.GRAVITY * t * t * 0.5
		if p.y - Bomb.INRADIUS >= BOMB_BOX_TOP:
			continue
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var c := Vector2i(roundi(p.x / CELL_SIZE), roundi(p.z / CELL_SIZE)) + Vector2i(dx, dz)
				if c == cell or not Bomb.near_cell(p, c):
					continue
				for box: AABB in bomb_boxes(c):
					if box.end.y > 0.01 and _point_box_distance(p, box) < Bomb.INRADIUS:
						return false
	return true


static func _point_box_distance(p: Vector3, box: AABB) -> float:
	return p.distance_to(p.clamp(box.position, box.end))


## El cañón de `cell` ha disparado: sale la bomba.
func _on_mortar_fired(muzzle: Vector3, velocity: Vector3, cell: Vector2i) -> void:
	var bomb := Bomb.create(self, muzzle, velocity)
	add_child(bomb)
	_bombs.append(bomb)
	bomb.touched_ground.connect(func() -> void: _bomb_sound(bomb, "bomb_fuse", 0.05))
	bomb.bounced.connect(func(speed: float) -> void:
		_bomb_sound(bomb, "bomb_bounce", 0.12, clampf((speed - 6.0) * 1.5, -14.0, 0.0)))
	var volume := _mortar_volume(Vector2(cell))
	if not is_nan(volume):
		Sfx.play("mortar", 0.08, volume)


## Volumen (dB) de un sonido de cañón o bomba según lo lejos que esté del
## cubo, o NAN si está demasiado lejos para oírse.
func _mortar_volume(at: Vector2) -> float:
	if cube == null:
		return NAN
	var distance := Vector2(cube.cell).distance_to(at)
	return -MORTAR_SOUND_FALLOFF * distance if distance <= MORTAR_SOUND_RADIUS else NAN


func _bomb_sound(bomb: Bomb, sound: String, jitter: float, extra_db := 0.0) -> void:
	if not is_instance_valid(bomb):
		return
	var volume := _mortar_volume(Vector2(bomb.position.x, bomb.position.z) / CELL_SIZE)
	if not is_nan(volume):
		Sfx.play(sound, jitter, volume + extra_db)


## Mueve las bombas, las hace chocar entre ellas y hace explotar las que
## han agotado la mecha.
func _update_bombs(delta: float) -> void:
	if _bombs.is_empty():
		_body_positions.clear()
		return
	var bodies := _bomb_bodies(delta)
	for bomb: Bomb in _bombs.duplicate():
		bomb.update(delta, bodies)
		if bomb.is_lost():
			_bombs.erase(bomb)
			bomb.queue_free()
		elif bomb.fuse_left <= 0.0:
			_explode_bomb(bomb)
	# Choques entre bombas: se separan y se pasan la velocidad que llevan la
	# una hacia la otra.
	for i in _bombs.size():
		for j in range(i + 1, _bombs.size()):
			var a := _bombs[i]
			var b := _bombs[j]
			var diff := b.position - a.position
			var dist := diff.length()
			if dist >= Bomb.INRADIUS * 2.0 or dist < 1e-5:
				continue
			var normal := diff / dist
			var push := (Bomb.INRADIUS * 2.0 - dist) * 0.5
			a.position -= normal * push
			b.position += normal * push
			var closing := (a.velocity - b.velocity).dot(normal)
			if closing > 0.0:
				var impulse := normal * closing * (1.0 + Bomb.BOUNCE) * 0.5
				a.velocity -= impulse
				b.velocity += impulse


## Cajas del cubo y de los enemigos para los choques de las bombas, con su
## velocidad: [{ "box": AABB, "velocity": Vector3 }].
func _bomb_bodies(delta: float) -> Array:
	var bodies := []
	var seen := {}
	if cube and cube.is_alive() and not cube.is_appearing() and not cube.is_teleporting():
		var anchor := to_local(cube.get_trail_anchor())
		_add_bomb_body(bodies, seen, "cube", Vector2(anchor.x, anchor.z), BOMB_CUBE_BOX, delta)
	for enemy in _enemies:
		if not enemy.is_appearing():
			_add_bomb_body(bodies, seen, enemy.get_instance_id(), enemy.board_position() * CELL_SIZE,
				BOMB_ENEMY_BOX, delta)
	_body_positions = seen
	return bodies


func _add_bomb_body(bodies: Array, seen: Dictionary, id: Variant, at: Vector2, size: Vector3,
		delta: float) -> void:
	var velocity := Vector3.ZERO
	if _body_positions.has(id) and delta > 0.0:
		var moved: Vector2 = (at - _body_positions[id]) / delta
		# Un salto grande (reaparecer, teletransporte) no es velocidad.
		if moved.length() < 12.0:
			velocity = Vector3(moved.x, 0.0, moved.y)
	seen[id] = at
	var box := AABB(Vector3(at.x - size.x * 0.5, 0.0, at.y - size.z * 0.5), size)
	bodies.append({"box": box, "velocity": velocity})


## La bomba explota: si el cubo está cerca, muere (con las inmunidades de
## siempre); las bombas de alrededor salen despedidas.
func _explode_bomb(bomb: Bomb) -> void:
	_bombs.erase(bomb)
	var at := bomb.position
	var flat := Vector2(at.x, at.z)
	var distance := INF
	if cube and cube.is_alive():
		var anchor := to_local(cube.get_trail_anchor())
		distance = Vector2(anchor.x, anchor.z).distance_to(flat) / CELL_SIZE
		var offset := Vector2i(roundi(anchor.x / CELL_SIZE), roundi(anchor.z / CELL_SIZE)) - bomb.board_cell()
		if maxi(absi(offset.x), absi(offset.y)) <= BOMB_BLAST_CELLS and at.y < WALL_HEIGHT + 0.8 \
				and not cube.is_above(0.6):
			cube.die("bomb")
	for other in _bombs:
		var offset := other.position - at
		var d := offset.length()
		if d < BOMB_PUSH_RADIUS:
			var away := Vector3(offset.x, 0.0, offset.z).normalized() if d > 0.01 else Vector3.ZERO
			other.velocity += away * (BOMB_PUSH_RADIUS - d) * 3.0 + Vector3.UP * (BOMB_PUSH_RADIUS - d) * 2.5
	# El fuego sale ya; la sacudida y la vibración (lo más lento en el móvil) y
	# los demás efectos, en los fotogramas siguientes.
	var effects := bomb.explode()
	effects.insert(1, bomb_exploded.emit.bind(distance))
	_pending_effects.append_array(effects)
	var volume := _mortar_volume(flat / CELL_SIZE)
	if not is_nan(volume):
		Sfx.play("bomb_explode", 0.08, volume * 0.6)


## Cajas (en el tablero) con las que chocan las bombas en `cell`: el suelo
## (hasta y = 0), los muros (hasta WALL_HEIGHT, con el cañón de bombas
## encima si lo hay), las puertas y los barrotes cerrados. En el vacío y
## fuera del mapa, ninguna.
func bomb_boxes(cell: Vector2i) -> Array[AABB]:
	var boxes: Array[AABB] = []
	if cell.y < 0 or cell.y >= layout.size() or cell.x < 0 or cell.x >= layout[cell.y].length() \
			or _void.has(cell):
		return boxes
	var corner := Vector3((cell.x - 0.5) * CELL_SIZE, -1.0, (cell.y - 0.5) * CELL_SIZE)
	var symbol := layout[cell.y][cell.x]
	if (_is_wall(cell) and not BREAKABLE_CHARS.contains(symbol)) or _breakables.has(cell):
		boxes.append(AABB(corner, Vector3(CELL_SIZE, 1.0 + WALL_HEIGHT, CELL_SIZE)))
		if _mortars.has(cell):
			var r := MortarCannon.BASE_RADIUS * 0.8
			boxes.append(AABB(Vector3(cell.x * CELL_SIZE - r, WALL_HEIGHT, cell.y * CELL_SIZE - r),
				Vector3(r * 2.0, MortarCannon.PIVOT_HEIGHT, r * 2.0)))
		return boxes
	boxes.append(AABB(corner, Vector3(CELL_SIZE, 1.0, CELL_SIZE)))
	var center := Vector3(cell.x * CELL_SIZE, 0.0, cell.y * CELL_SIZE)
	if _doors.has(cell):
		var size: Vector3 = (_doors[cell]["node"].mesh as BoxMesh).size
		boxes.append(AABB(center - Vector3(size.x * 0.5, 0.0, size.z * 0.5), size))
	elif bars_closed(cell):
		var across_x: bool = is_zero_approx(_bars[cell]["node"].rotation.y)
		var size := Vector3(CELL_SIZE, 0.55, 0.16) if across_x else Vector3(0.16, 0.55, CELL_SIZE)
		boxes.append(AABB(center - Vector3(size.x * 0.5, 0.0, size.z * 0.5), size))
	elif chest_closed(cell):
		var size := TreasureChest.BASE_SIZE + Vector3(0.0, TreasureChest.LID_HEIGHT, 0.0)
		var side := maxf(size.x, size.z)
		boxes.append(AABB(center - Vector3(side * 0.5, 0.0, side * 0.5), Vector3(side, size.y, side)))
	return boxes


## Altura del suelo (o de la cara de arriba del muro) de la casilla para las
## bombas, o NAN si es vacío.
func bomb_floor_height(cell: Vector2i) -> float:
	var top := NAN
	for box in bomb_boxes(cell):
		if box.size.x >= CELL_SIZE * 0.99 and box.size.z >= CELL_SIZE * 0.99:
			top = box.end.y if is_nan(top) else maxf(top, box.end.y)
	return top


## Hay barrotes cerrados en la casilla.
func bars_closed(cell: Vector2i) -> bool:
	return _bars.has(cell) and not _bars[cell]["node"].is_open


## Hay un muro con botón en la casilla.
func is_button(cell: Vector2i) -> bool:
	return _buttons.has(cell)


## Botón cerca de la casilla (a BUTTON_APPROACH_CELLS casillas de recorrido o
## menos de la casilla de delante del botón), o NO_CELL si no hay ninguno. Si
## hay varios, el más cercano.
func button_near(cell: Vector2i) -> Vector2i:
	var best := NO_CELL
	var best_steps := BUTTON_APPROACH_CELLS + 1
	for button_cell in _buttons:
		var near: Dictionary = _buttons[button_cell]["near"]
		if near.has(cell) and near[cell] < best_steps:
			best = button_cell
			best_steps = near[cell]
	return best


## Casilla libre de delante del botón.
func button_front(button_cell: Vector2i) -> Vector2i:
	return _buttons[button_cell]["front"] if _buttons.has(button_cell) else NO_CELL


## Casillas de todos los barrotes que cambia el botón.
func button_bars(button_cell: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if not _buttons.has(button_cell):
		return cells
	var groups: String = button_links.get(_buttons[button_cell]["symbol"], "")
	for bar_cell in _bars:
		if groups.contains(_bars[bar_cell]["group"]):
			cells.append(bar_cell)
	return cells


## Pulsa el botón de la casilla: todos los barrotes de sus grupos cambian de
## estado al instante (los abiertos se cierran y los cerrados se abren).
func press_button(cell: Vector2i) -> void:
	if not _buttons.has(cell):
		return
	_buttons[cell]["node"].press()
	var groups: String = button_links.get(_buttons[cell]["symbol"], "")
	for item in _bars.values():
		if groups.contains(item["group"]):
			var bars: Bars = item["node"]
			bars.set_open(not bars.is_open)
	_cells_changed(_bars.keys())


## Golpes que le quedan al muro destructible de la casilla (0 si no hay).
func breakable_hits(cell: Vector2i) -> int:
	return _breakables[cell].hits if _breakables.has(cell) else 0


## Golpea de frente el muro destructible de la casilla en la dirección
## `heading`. Devuelve los golpes que le quedan; con 0 el muro se rompe y la
## casilla pasa a ser libre al instante, aunque los pedazos sigan cayendo.
func hit_breakable(cell: Vector2i, heading: Vector2i) -> int:
	if not _breakables.has(cell):
		return 0
	var left: int = _breakables[cell].hit(Vector3(heading.x, 0, heading.y))
	if left == 0:
		_breakables.erase(cell)
		_cells_changed([cell])
	return left


## Rompe de una vez el muro destructible de la casilla (dash del cubo).
func smash_breakable(cell: Vector2i, heading: Vector2i) -> void:
	while hit_breakable(cell, heading) > 0:
		pass


## Destruye a todos los enemigos que ocupan la casilla (de cualquier tipo).
## Devuelve cuántos.
func destroy_enemies_at(cell: Vector2i) -> int:
	var destroyed := 0
	for enemy in _enemies.duplicate():
		if enemy.occupies(cell):
			_destroy_enemy(enemy)
			destroyed += 1
	return destroyed


## Hay algún enemigo a `distance` casillas o menos, en cuadrado.
func enemy_within(cell: Vector2i, distance: int) -> bool:
	for enemy in _enemies:
		var away := (enemy.cell - cell).abs()
		if maxi(away.x, away.y) <= distance:
			return true
	return false


## Hay un enemigo contra el que rebota un dash (ver Enemy.repels_dash).
func repels_dash(cell: Vector2i) -> bool:
	for enemy in _enemies:
		if enemy.occupies(cell) and enemy.repels_dash():
			return true
	return false


## Pisotón del cubo en `center`: destruye a los enemigos que ocupan alguna
## casilla a `radius` o menos (en cuadrado, diagonales incluidas, sin que lo
## frenen las paredes), abre los cofres y quita `wall_hits` golpes a los
## muros destructibles de esa zona. También rompe los bloques de hielo y
## activa o gira los espejos.
func stomp(center: Vector2i, radius: int, wall_hits: int) -> void:
	for cell: Vector2i in _chests.keys():
		var offset := cell - center
		if maxi(absi(offset.x), absi(offset.y)) <= radius:
			open_chest(cell)
	for enemy in _enemies.duplicate():
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				if is_instance_valid(enemy) and _enemies.has(enemy) \
						and enemy.occupies(center + Vector2i(dx, dy)):
					if enemy.indestructible:
						enemy.take_stomp()
					else:
						_destroy_enemy(enemy)
	for cell: Vector2i in _ice_blocks.keys():
		var offset := cell - center
		if maxi(absi(offset.x), absi(offset.y)) <= radius:
			break_ice_block_at(cell)
	for cell: Vector2i in _mirrors:
		var offset := cell - center
		if maxi(absi(offset.x), absi(offset.y)) <= radius:
			bump_mirror(cell)
	for cell: Vector2i in _light_mirrors:
		var offset := cell - center
		if maxi(absi(offset.x), absi(offset.y)) <= radius:
			flip_light_mirror(cell)
	if boss is WormBoss or boss is DevourerBoss or boss is CondorBoss:
		boss.stomped_near(center, radius)
	var broke := false
	var cracked := false
	for cell: Vector2i in _breakables.keys():
		var offset := cell - center
		if maxi(absi(offset.x), absi(offset.y)) > radius:
			continue
		var away := Vector2i(signi(offset.x), signi(offset.y))
		var left := 1
		for i in wall_hits:
			left = hit_breakable(cell, away)
			if left == 0:
				break
		broke = broke or left == 0
		cracked = cracked or left > 0
	if broke:
		Sfx.play("break", 0.08)
		GameState.vibrate(GameState.VIBRATION_WALL_BROKEN)
	elif cracked:
		Sfx.play("crack", 0.08)
	# Un pisotón sobre un puente colgante lo tira entero al momento, esté
	# como esté y caiga el cubo donde caiga.
	if _bridges.has(center):
		_collapse_bridge(center, _bridges[center])


func _destroy_enemy(enemy: Enemy) -> void:
	if enemy.indestructible:
		enemy.take_hit()
		return
	_enemies.erase(enemy)
	_solid_dirty = true
	var at := enemy.board_position()
	var coins := Abilities.enemy_coins(enemy)
	enemy.destroy()
	spawn_coins(Vector3(at.x, 0.45, at.y) * CELL_SIZE, coins)
	enemy_destroyed.emit(enemy)


# --- Cofres y monedas ---------------------------------------------------------

func is_chest(cell: Vector2i) -> bool:
	return _chests.has(cell)


## Hay un cofre sin abrir en la casilla (los abiertos se pueden atravesar).
func chest_closed(cell: Vector2i) -> bool:
	return _chests.has(cell) and not _chests[cell].is_open


## El cofre se orienta con el cierre hacia su casilla libre de al lado.
func _add_chest(cell: Vector2i) -> void:
	var facing := Vector2i.DOWN
	for dir: Vector2i in DIRECTIONS:
		if is_terrain_walkable(cell + dir):
			facing = dir
			break
	var chest := TreasureChest.new()
	chest.position = Vector3(cell.x, 0.0, cell.y) * CELL_SIZE
	chest.rotation.y = atan2(facing.x, facing.y)
	add_child(chest)
	_chests[cell] = chest
	chest.vanished.connect(func() -> void: _chests.erase(cell))


## Abre el cofre de la casilla (dash o pisotón): suelta sus monedas y, al
## rato, desaparece. Desde que se abre la casilla queda libre (el cubo lo
## atraviesa). Devuelve true si se ha abierto.
func open_chest(cell: Vector2i) -> bool:
	var chest: TreasureChest = _chests.get(cell)
	if chest == null or chest.is_open:
		return false
	chest.open()
	_cells_changed([cell])
	spawn_coins(chest.position + Vector3(0.0, TreasureChest.BASE_SIZE.y + 0.1, 0.0),
		randi_range(Abilities.CHEST_COINS_MIN, Abilities.CHEST_COINS_MAX))
	chest_opened.emit(cell)
	return true


## Suelta `count` monedas en `at` (posición en el tablero), que salen
## disparadas en direcciones al azar (ver Coin).
func spawn_coins(at: Vector3, count: int, attracted := false) -> void:
	for i in count:
		var angle := randf() * TAU
		var speed := randf_range(COIN_SPEED_H.x, COIN_SPEED_H.y)
		var velocity := Vector3(cos(angle) * speed, randf_range(COIN_SPEED_V.x, COIN_SPEED_V.y),
			sin(angle) * speed)
		var coin := Coin.create(at, velocity)
		coin.magnetized = attracted
		add_child(coin)
		_coins.append(coin)


## Mueve las monedas, las atrae hacia el cubo si tiene imán y coge las que
## toca.
func _update_coins(delta: float) -> void:
	if _coins.is_empty():
		return
	var can_pick := cube != null and cube.is_alive() and not cube.is_appearing() \
		and not cube.is_teleporting() and not cube.is_finished
	var anchor := Vector3.ZERO
	var magnet := 0.0
	if can_pick:
		anchor = to_local(cube.get_trail_anchor()) + Vector3(0.0, 0.35, 0.0)
		magnet = cube.magnet_radius
	var picked := 0
	for item: Variant in _coins.duplicate():
		if not is_instance_valid(item):
			_coins.erase(item)
			continue
		var coin := item as Coin
		coin.update(delta, _coin_blocked, has_floor)
		if not can_pick or not coin.can_pick():
			continue
		var flat := coin.board_position().distance_to(Vector2(anchor.x, anchor.z)) / CELL_SIZE
		var reached := flat < COIN_PICK_DISTANCE and coin.position.y < COIN_PICK_HEIGHT
		if not reached and (coin.magnetized or (magnet > 0.0 and flat <= magnet + 0.5)):
			reached = coin.attract(anchor, delta) < 0.15
		if reached:
			_coins.erase(coin)
			coin.collect()
			picked += Abilities.COINS_PER_PICKUP
	if picked > 0:
		coins_collected.emit(picked)


## Casilla que frena las monedas: no se puede pasar (muro, puerta, barrotes
## cerrados, muro destructible, cofre) o es vacío.
func _coin_blocked(cell: Vector2i) -> bool:
	return not is_terrain_walkable(cell)


# --- Casillas de inicio -------------------------------------------------------

func _add_checkpoint(cell: Vector2i) -> void:
	var tile := CheckpointTile.new()
	tile.position = Vector3(cell.x, 0.0, cell.y) * CELL_SIZE
	add_child(tile)
	_checkpoints[cell] = tile


func is_checkpoint(cell: Vector2i) -> bool:
	return _checkpoints.has(cell)


## El cubo acaba de llegar a `cell` con rumbo `heading`: si es una casilla de
## inicio desactivada, se activa y las demás se apagan.
func cube_entered(cell: Vector2i, heading: Vector2i) -> void:
	if _respawn_locked or not _checkpoints.has(cell) or cell == active_checkpoint:
		return
	if _checkpoints.has(active_checkpoint):
		_checkpoints[active_checkpoint].set_active(false)
	active_checkpoint = cell
	_checkpoint_heading = heading
	_checkpoints[cell].set_active(true, true)
	checkpoint_activated.emit(cell)


## A partir de ahora el cubo reaparece siempre en `cell` con ese rumbo.
func lock_respawn(cell: Vector2i, heading: Vector2i) -> void:
	active_checkpoint = cell
	_checkpoint_heading = heading
	_respawn_locked = true


## Hunde una casilla del todo (ver OriginInterior): el cubo que esté encima cae.
func collapse_cell(cell: Vector2i) -> void:
	if _holes.has(cell):
		_holes[cell].queue_free()
		_holes.erase(cell)
	_collapsed[cell] = true
	_walkable.erase(cell)
	_void[cell] = true
	if _checkpoints.has(cell):
		_checkpoints[cell].visible = false
	_topology_version += 1
	_solid_dirty = true
	_drop_cube_if_over(cell)


## Devuelve el suelo hundido con collapse_cell().
func restore_collapsed() -> void:
	for cell: Vector2i in _collapsed:
		_void.erase(cell)
		_walkable[cell] = true
		if _checkpoints.has(cell):
			_checkpoints[cell].visible = true
	_collapsed.clear()
	_topology_version += 1


## Los enemigos de El Origen pueden pisar `cell`: la zona de su oleada dentro
## de la estructura o la del jefe fuera.
func in_origin_zone(cell: Vector2i) -> bool:
	return interior.allows(cell) if interior else boss != null and boss.in_territory(cell)


## Abre o cierra los barrotes de `groups`. Devuelve si ha cambiado alguno.
func set_bars(groups: String, open: bool) -> bool:
	var changed := false
	for item in _bars.values():
		if groups.contains(item["group"]) and (item["node"] as Bars).is_open != open:
			(item["node"] as Bars).set_open(open)
			changed = true
	if changed:
		_cells_changed(_bars.keys())
		Sfx.play("bars", 0.05)
	return changed


func _shade_at(at: Vector2) -> Color:
	if interior_settings.is_empty():
		return Color.WHITE
	var key := Vector2i((at * 2.0).round())
	if not _shades.has(key):
		_shades[key] = OriginInterior.shade(interior_settings, Vector2(key) * 0.5)
	return _shades[key]


## Casilla donde reaparece el cubo al morir: la casilla de inicio activada.
func respawn_cell() -> Vector2i:
	return active_checkpoint if active_checkpoint != NO_CELL else start_cell


## Rumbo con el que reaparece: el que llevaba al pasar por la casilla de
## inicio (el inicial en la salida), salvo que lleve al vacío; entonces el
## de una casilla libre de al lado.
func respawn_heading() -> Vector2i:
	var cell := respawn_cell()
	if _respawn_locked:
		return _checkpoint_heading
	if cell == start_cell and active_checkpoint == start_cell:
		return start_heading
	var heading := _checkpoint_heading
	if heading != Vector2i.ZERO and not is_void(cell + heading):
		return heading
	for dir: Vector2i in DIRECTIONS:
		if is_terrain_walkable(cell + dir):
			return dir
	return start_heading


## Casilla de la zona protegida de la entrada de la tienda.
func is_shop_zone(cell: Vector2i) -> bool:
	return _protected.has(cell)


## Muro de la tienda (ver _place_shop).
func is_shop(cell: Vector2i) -> bool:
	return cell == shop_cell and shop_cell != NO_CELL


## Pone la tienda en el muro que trae el nivel ("shop" y "shop_front") o, si
## no, en uno elegido aquí: un muro '#' contra el que el cubo choca de frente,
## el de detrás de una casilla '.' (sin nada) a la que se llega en línea recta
## desde la casilla opuesta (sin comprobar las reglas del cubo: mejor
## colocarla con tools/place_extras.py). Prefiere el fondo de un callejón (la casilla '.' solo
## tiene una salida) y, entre ellos, el más cercano a la salida por el
## recorrido, a SHOP_MIN_STEPS pasos o más (para no chocar con ella nada más
## empezar).
func _place_shop() -> void:
	if _shop_config != NO_CELL and _is_plain_wall(_shop_config) and _walkable.has(_shop_front_config) \
			and (_shop_config - _shop_front_config).length_squared() == 1:
		shop_cell = _shop_config
		shop_front = _shop_front_config
	else:
		_choose_shop_cell()
	if shop_cell == NO_CELL:
		push_warning("Nivel sin sitio para la tienda")
		return
	_protected = _cells_within(shop_front, SHOP_GUARD_STEPS + 1)
	var facing := shop_front - shop_cell
	var building := ShopBuilding.new()
	building.name = "Shop"
	building.position = Vector3(shop_cell.x, 0.0, shop_cell.y) * CELL_SIZE
	building.rotation.y = atan2(facing.x, facing.y)
	add_child(building)


## Elige sola la tienda (niveles sin "shop_front", ver _place_shop).
func _choose_shop_cell() -> void:
	var steps := _path_steps(start_cell)
	var best_score := INF
	for cell: Vector2i in steps:
		if layout[cell.y][cell.x] != "." or cell == collectible_cell:
			continue
		var exits := 0
		for dir: Vector2i in DIRECTIONS:
			if _walkable.has(cell + dir):
				exits += 1
		for dir: Vector2i in DIRECTIONS:
			var wall := cell + dir
			if not _walkable.has(cell - dir) or not _is_plain_wall(wall):
				continue
			var distance: int = steps[cell]
			var score := float(distance) + (0.0 if exits == 1 else 1000.0) \
				+ (500.0 if distance < SHOP_MIN_STEPS else 0.0)
			if score < best_score:
				best_score = score
				shop_cell = wall
				shop_front = cell


func _is_plain_wall(cell: Vector2i) -> bool:
	return cell.y >= 0 and cell.y < layout.size() and cell.x >= 0 \
		and cell.x < layout[cell.y].length() and layout[cell.y][cell.x] == "#"


## Pasos por el recorrido (casillas con suelo, sin tener en cuenta puertas,
## barrotes ni muros destructibles) desde `origin` hasta cada casilla.
func _path_steps(origin: Vector2i) -> Dictionary:
	var steps := {origin: 0}
	var queue: Array[Vector2i] = [origin]
	while not queue.is_empty():
		var current: Vector2i = queue.pop_front()
		for dir: Vector2i in DIRECTIONS:
			var n := current + dir
			if _walkable.has(n) and not steps.has(n):
				steps[n] = steps[current] + 1
				queue.append(n)
	return steps


## Color de la puerta cerrada de la casilla, o "" si no hay.
## Si queda alguna puerta cerrada de ese color.
func has_door(color: String) -> bool:
	for cell: Vector2i in _doors:
		if _doors[cell]["color"] == color:
			return true
	return false


func door_color(cell: Vector2i) -> String:
	return _doors[cell]["color"] if _doors.has(cell) else ""


## Color de la llave que hay en la casilla, o "" si no hay.
func key_color(cell: Vector2i) -> String:
	return _keys[cell]["color"] if _keys.has(cell) else ""


## Quita la llave del mapa y devuelve su color.
## Posición y giro (globales) de la llave de esa casilla en el mapa.
func key_transform(cell: Vector2i) -> Transform3D:
	return _keys[cell]["node"].global_transform if _keys.has(cell) else Transform3D()


func take_key(cell: Vector2i) -> String:
	var color := key_color(cell)
	if color != "":
		_keys[cell]["node"].queue_free()
		_keys.erase(cell)
	return color


func _add_torch(cell: Vector2i) -> void:
	var torch := TorchVisual.new()
	torch.scale = Vector3.ONE * KEY_SCALE
	torch.position = Vector3(cell.x * CELL_SIZE, TORCH_FLOAT_HEIGHT, cell.y * CELL_SIZE)
	add_child(torch)
	_torch_items[cell] = {"node": torch, "left": 0.0}


func _add_wall_torch(cell: Vector2i, lit: bool) -> void:
	var facing: Vector2i = torch_fronts(cell)[0] - cell
	var torch := WallTorch.new(lit, _block_at(cell, "wall"))
	torch.position = Vector3(cell.x, 0.0, cell.y) * CELL_SIZE
	torch.rotation.y = atan2(facing.x, facing.y)
	add_child(torch)
	_wall_torches[cell] = torch


## Hay una antorcha para coger en la casilla.
func has_torch(cell: Vector2i) -> bool:
	return _torch_items.has(cell) and _torch_items[cell]["left"] <= 0.0


func torch_transform(cell: Vector2i) -> Transform3D:
	return _torch_items[cell]["node"].global_transform


## El cubo la coge: volverá a salir dentro de un rato.
func take_torch(cell: Vector2i) -> void:
	_torch_items[cell]["left"] = TORCH_RESPAWN
	_torch_items[cell]["node"].visible = false
	torch_version += 1


func _update_torches(delta: float) -> void:
	for cell: Vector2i in _torch_items:
		var item: Dictionary = _torch_items[cell]
		if item["left"] <= 0.0:
			continue
		item["left"] -= delta
		if item["left"] > 0.0:
			continue
		if cube and cube.roll_target() == cell:
			# Con el cubo encima, espera.
			item["left"] = 0.2
			continue
		var node: TorchVisual = item["node"]
		node.visible = true
		node.scale = Vector3.ONE * 0.01
		node.create_tween().tween_property(node, "scale", Vector3.ONE * KEY_SCALE, 0.35) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		torch_version += 1


## Antorcha de muro apagada en la casilla.
func has_unlit_torch(cell: Vector2i) -> bool:
	return _wall_torches.has(cell) and not _wall_torches[cell].lit


## El cubo enciende la antorcha de un muro: se queda así para siempre.
func light_torch(cell: Vector2i) -> void:
	_wall_torches[cell].light()
	torch_version += 1


## El Carcelero apaga una antorcha de muro (ver JailerBoss).
func snuff_torch(cell: Vector2i) -> void:
	var torch: WallTorch = _wall_torches[cell]
	torch.put_out()
	torch_version += 1
	Sfx.play("torch_out")
	var smoke := MortarCannon.make_smoke(6, 0.8, Color(0.35, 0.33, 0.33), 0.5, Vector2.ONE, Vector2.ONE, 1.0)
	add_child(smoke)
	smoke.position = torch.position + Vector3.UP * 1.3


func lit_torches() -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for cell: Vector2i in _wall_torches:
		if _wall_torches[cell].lit:
			found.append(cell)
	return found


## Casillas libres que hay delante de un hachero: una, o las cuatro si está
## suelto en medio de una sala (la primera, la que mira a la cámara).
func torch_fronts(cell: Vector2i) -> Array[Vector2i]:
	var around: Array[Vector2i] = []
	for dir: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
		if _walkable.has(cell + dir):
			around.append(cell + dir)
	if around.size() == 4:
		return around
	return [cell + _free_side(cell)]


## Luces de antorcha fijas: [casilla libre de la que sale, alcance].
func torch_lights() -> Array:
	var lights := []
	for cell: Vector2i in _wall_torches:
		if _wall_torches[cell].lit:
			for front in torch_fronts(cell):
				lights.append([front, Darkness.WALL_RADIUS])
	for cell: Vector2i in _torch_items:
		if has_torch(cell):
			lights.append([cell, Darkness.ITEM_RADIUS])
	return lights


## La luz de las antorchas no pasa de esta casilla.
func blocks_light(cell: Vector2i) -> bool:
	return _doors.has(cell) or _breakables.has(cell) or not (_walkable.has(cell) or _void.has(cell) or _columns.has(cell))


## Power up que hay en la casilla, o null si no hay.
func power_up_at(cell: Vector2i) -> PowerUp:
	return _power_ups[cell]["power_up"] if _power_ups.has(cell) else null


## Coge el cubito dorado si está en `cell` (animación de recogida).
func take_collectible(cell: Vector2i) -> bool:
	if _collectible == null or cell != collectible_cell:
		return false
	_collectible.collect()
	_collectible = null
	return true


func has_collectible() -> bool:
	return collectible_cell != NO_CELL


## Quita el power up del mapa y lo devuelve (null si no había).
func take_power_up(cell: Vector2i) -> PowerUp:
	var power_up := power_up_at(cell)
	if power_up:
		_power_ups[cell]["node"].queue_free()
		_power_ups.erase(cell)
	return power_up


## Abre la puerta: la casilla pasa a ser libre al instante y la puerta se
## hunde en el suelo hasta desaparecer.
## Abre la puerta (deja de ser obstáculo al momento). Si se pasa la llave
## (`key`, el nodo que lleva el cubo), primero vuela desde donde está hasta
## la puerta encogiéndose hasta desaparecer, y entonces la puerta se hunde.
func open_door(cell: Vector2i, key: Node3D = null) -> void:
	if not _doors.has(cell):
		return
	var door: Node3D = _doors[cell]["node"]
	_doors.erase(cell)
	_cells_changed([cell])
	var tween := door.create_tween()
	if key:
		# La llave pasa a ser del tablero: si se reinicia el nivel, se va con él.
		var from := key.global_transform
		key.reparent(self)
		key.top_level = false
		key.global_transform = from
		var fly := key.create_tween().set_parallel()
		fly.tween_property(key, "position", door.position, KEY_TO_DOOR_TIME) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		fly.tween_property(key, "scale", Vector3.ONE * 0.01, KEY_TO_DOOR_TIME) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fly.tween_property(key, "rotation:y", key.rotation.y + TAU, KEY_TO_DOOR_TIME)
		fly.chain().tween_callback(key.queue_free)
		tween.tween_interval(KEY_TO_DOOR_TIME)
	tween.tween_property(door, "position:y", door.position.y - DOOR_HEIGHT - FLOOR_THICKNESS,
			DOOR_SINK_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(door.queue_free)


func cell_to_world(cell: Vector2i) -> Vector3:
	return global_transform * Vector3(cell.x * CELL_SIZE, 0.0, cell.y * CELL_SIZE)


func get_center() -> Vector3:
	var size := get_grid_size()
	return global_transform * Vector3((size.x - 1) * CELL_SIZE * 0.5, 0.0, (size.y - 1) * CELL_SIZE * 0.5)


## Marca como vistas las casillas a SEEN_RADIUS casillas o menos de `center`
## (de centro a centro, en línea recta: los muros no tapan).
func mark_seen_around(center: Vector2i) -> void:
	var grid := get_grid_size()
	var reach := floori(SEEN_RADIUS)
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var cell := center + Vector2i(dx, dz)
			var distance := sqrt(dx * dx + dz * dz)
			if distance <= SEEN_RADIUS and cell.x >= 0 and cell.y >= 0 \
					and cell.x < grid.x and cell.y < grid.y:
				_seen[cell] = minf(_seen.get(cell, INF), distance)


## El mapa de la pausa pasa a enseñar el tablero entero, visto o no (con el
## mapa del nivel comprado, ver GameState.buy_map; se olvida al reconstruir
## el nivel).
func reveal_whole_map() -> void:
	_map_revealed = true


func is_seen(cell: Vector2i) -> bool:
	return _map_revealed or _seen.has(cell)


## Opacidad de la casilla en el mapa de la pausa: 1 hasta SEEN_CLEAR_RADIUS
## del cubo, bajando hasta SEEN_EDGE_ALPHA en SEEN_RADIUS, y 0 si no se ha
## visto.
func seen_alpha(cell: Vector2i) -> float:
	if _map_revealed:
		return 1.0
	if not _seen.has(cell):
		return 0.0
	var k := inverse_lerp(SEEN_CLEAR_RADIUS, SEEN_RADIUS, _seen[cell])
	return lerpf(1.0, SEEN_EDGE_ALPHA, clampf(k, 0.0, 1.0))


## Imagen de grid × casillas con la opacidad de cada casilla en el mapa de la
## pausa (ver seen_alpha).
func _seen_alpha_image() -> Image:
	var grid := get_grid_size().max(Vector2i.ONE)
	var image := Image.create(grid.x, grid.y, false, Image.FORMAT_L8)
	if _map_revealed:
		image.fill(Color.WHITE)
		return image
	for cell: Vector2i in _seen:
		var alpha := seen_alpha(cell)
		image.set_pixelv(cell, Color(alpha, alpha, alpha))
	return image


## Estado del tablero para el mapa 2D de la pausa (ver PauseMap): solo lo ya
## explorado (ver mark_seen_around y reveal_whole_map), y de eso solo lo fijo y lo que se
## puede coger, tal como está ahora (sin las llaves ni los power ups ya
## cogidos, sin las puertas abiertas ni los muros rotos y sin los puentes
## caídos). Nunca los enemigos ni lo que se mueve (láseres, bombas).
## Los muros son solo el contorno (los que tocan, también en diagonal, una
## casilla por la que se pasa); "bounds" es el rectángulo que abarca lo que
## se ve.
func map_snapshot() -> Dictionary:
	var walls: Array[Vector2i] = []
	var mortars: Array[Vector2i] = []
	var bounds := Rect2i()
	var floor_cells: Array[Vector2i] = []
	for cell: Vector2i in _walkable:
		if is_seen(cell) and not _bridges.has(cell):
			floor_cells.append(cell)
			bounds = _grow_bounds(bounds, cell)
	for z in layout.size():
		var row: String = layout[z]
		for x in row.length():
			var symbol := row[x]
			var cell := Vector2i(x, z)
			if not is_seen(cell) or not (symbol == "#" or symbol == LASER_CHAR \
					or symbol == MORTAR_CHAR or _columns.has(cell) or _light_mirrors.has(cell) \
					or symbol == LIGHT_CHAR or symbol == RECEIVER_CHAR or BUTTON_CHARS.contains(symbol) \
					or TORCH_WALLS.contains(symbol)):
				continue
			var outline := false
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					outline = outline or _walkable.has(cell + Vector2i(dx, dz))
			if not outline:
				continue
			walls.append(cell)
			bounds = _grow_bounds(bounds, cell)
			if symbol == MORTAR_CHAR:
				mortars.append(cell)
	var bridges := {}
	for cell: Vector2i in _bridges:
		if is_seen(cell):
			bridges[cell] = _bridges.has(cell + Vector2i.LEFT) or _bridges.has(cell + Vector2i.RIGHT) \
				or (_is_solid(cell + Vector2i.LEFT) and _is_solid(cell + Vector2i.RIGHT))
			bounds = _grow_bounds(bounds, cell)
	var keys := {}
	for cell: Vector2i in _keys:
		if is_seen(cell):
			keys[cell] = _keys[cell]["color"]
	var doors := {}
	for cell: Vector2i in _doors:
		if is_seen(cell):
			# La puerta cierra el pasillo de muro a muro.
			var horizontal := _is_wall(cell + Vector2i.LEFT) or _is_wall(cell + Vector2i.RIGHT) \
				or not (_is_wall(cell + Vector2i.UP) or _is_wall(cell + Vector2i.DOWN))
			doors[cell] = {"color": _doors[cell]["color"], "horizontal": horizontal}
	var power_ups := {}
	for cell: Vector2i in _power_ups:
		if is_seen(cell):
			power_ups[cell] = _power_ups[cell]["power_up"].id
	var bars := {}
	for cell: Vector2i in _bars:
		if is_seen(cell):
			bars[cell] = {"group": _bars[cell]["group"], "closed": bars_closed(cell)}
	var buttons := {}
	for cell: Vector2i in _buttons:
		if is_seen(cell):
			var symbol: String = _buttons[cell]["symbol"]
			buttons[cell] = {"front": _buttons[cell]["front"], "groups": str(button_links.get(symbol, ""))}
	var teleports := {}
	for cell: Vector2i in _teleports:
		if is_seen(cell):
			teleports[cell] = _teleports[cell]["symbol"]
	var lasers := {}
	for cell: Vector2i in _cannons:
		if is_seen(cell):
			lasers[cell] = _cannons[cell]["facing"]
	return {
		"size": get_grid_size(),
		"bounds": bounds,
		"walls": walls,
		"floor": floor_cells,
		"bridges": bridges,
		"start": start_cell if is_seen(start_cell) else NO_CELL,
		"checkpoints": _seen_checkpoints(),
		"chests": _chests.keys().filter(func(c: Vector2i) -> bool:
			return is_seen(c) and not _chests[c].is_open),
		"goal": goal_cell if is_seen(goal_cell) else NO_CELL,
		"keys": keys,
		"doors": doors,
		"power_ups": power_ups,
		"collectible": collectible_cell if _collectible and is_seen(collectible_cell) else NO_CELL,
		"breakables": _breakables.keys().filter(is_seen),
		"bars": bars,
		"buttons": buttons,
		"teleports": teleports,
		"spikes": _spikes.keys().filter(is_seen),
		"geysers": _geysers.keys().filter(is_seen),
		"crumbles": _crumbles.keys().filter(is_seen),
		"rockfalls": _rockfalls.keys().filter(is_seen),
		"lasers": lasers,
		"mortars": mortars,
		"torches": _torch_items.keys().filter(is_seen),
		"wall_torches": _seen_wall_torches(),
		"alpha": _seen_alpha_image(),
		"shop": shop_cell if shop_cell != NO_CELL and is_seen(shop_cell) else NO_CELL,
		"shop_facing": shop_front - shop_cell,
	}


## Antorchas de los muros ya vistas: casilla -> { "lit", "dir" }.
func _seen_wall_torches() -> Dictionary:
	var found := {}
	for cell: Vector2i in _wall_torches:
		if is_seen(cell):
			found[cell] = {"lit": _wall_torches[cell].lit, "dir": _free_side(cell)}
	return found


## Casillas de inicio ya vistas: casilla -> activada.
func _seen_checkpoints() -> Dictionary:
	var found := {}
	for cell: Vector2i in _checkpoints:
		if is_seen(cell):
			found[cell] = cell == active_checkpoint
	return found


## Rectángulo `bounds` ampliado para abarcar `cell` (vacío = todavía nada).
static func _grow_bounds(bounds: Rect2i, cell: Vector2i) -> Rect2i:
	var cell_rect := Rect2i(cell, Vector2i.ONE)
	return cell_rect if bounds.size == Vector2i.ZERO else bounds.merge(cell_rect)


## Casilla con suelo o muro (no vacío).
func _is_solid(cell: Vector2i) -> bool:
	return _walkable.has(cell) or _is_wall(cell)


func get_grid_size() -> Vector2i:
	var width := 0
	for row in layout:
		width = maxi(width, row.length())
	return Vector2i(width, layout.size())


# --- Aparición del tablero -----------------------------------------------------

## Oculta el tablero y lo hace aparecer casilla a casilla en diagonal, desde
## arriba a la izquierda (ver REVEAL_TIME).
## Los enemigos se quedan quietos hasta set_enemies_frozen(false).
func start_reveal() -> void:
	_reveal_time = 0.0
	_reveal_delays.clear()
	var max_delay := REVEAL_TIME - REVEAL_FADE_TIME
	var grid := get_grid_size()
	# Cada diagonal (x + z constante) empieza algo después de la anterior.
	var diagonals := maxf(1.0, grid.x + grid.y - 2)
	for z in layout.size():
		for x in layout[z].length():
			_reveal_delays[Vector2i(x, z)] = (x + z) / diagonals * max_delay
	# Los materiales del fundido escriben profundidad: si no, el suelo y las
	# paredes (un solo objeto transparente cada uno) taparían lo que tienen
	# encima según el orden en que se dibujen.
	for entry in _reveal_multimeshes:
		for mat: BaseMaterial3D in entry["materials"]:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	_reveal_nodes.clear()
	for child in get_children():
		var node := child as Node3D
		if node == null or node is MultiMeshInstance3D or node == _terrain or node.is_queued_for_deletion():
			continue
		var cell := Vector2i(roundi(node.position.x / CELL_SIZE), roundi(node.position.z / CELL_SIZE))
		_reveal_nodes.append({"delay": _reveal_delays.get(cell, 0.0),
			"materials": _fade_materials(node), "node": node})
	set_enemies_frozen(true)
	_revealing = true
	# Todo empieza transparente.
	_apply_reveal()


func is_revealing() -> bool:
	return _revealing


## Detiene o reanuda a los enemigos (durante la aparición del nivel y del
## cubo). Los que están apareciendo terminan su aparición, pero no se mueven.
func set_enemies_frozen(frozen: bool) -> void:
	_enemies_frozen = frozen


func are_enemies_frozen() -> bool:
	return _enemies_frozen


func _update_reveal(delta: float) -> void:
	_reveal_time += delta
	_apply_reveal()
	if _reveal_time >= REVEAL_TIME:
		_finish_reveal()
		reveal_finished.emit()


## Deja todo opaco, con los materiales del juego normales, y cambia los
## MultiMesh del terreno por el terreno fusionado (mucho más ligero de pintar).
func _finish_reveal() -> void:
	_revealing = false
	for entry in _reveal_multimeshes:
		(entry["instance"] as Node).queue_free()
	_reveal_multimeshes.clear()
	if _terrain:
		_terrain.visible = true
	for entry in _reveal_nodes:
		if is_instance_valid(entry["node"]) and entry["node"].has_method("set_reveal_alpha"):
			entry["node"].set_reveal_alpha(1.0)
		for item: Dictionary in entry["materials"]:
			var mesh_instance: MeshInstance3D = item["node"]
			if not is_instance_valid(mesh_instance):
				continue
			if item["surface"] < 0:
				mesh_instance.material_override = item["original"]
			else:
				mesh_instance.set_surface_override_material(item["surface"], item["original"])
	_reveal_nodes.clear()


## Durante la aparición, enseña (o deja de enseñar) el tablero ya acabado, con
## sus materiales y luces definitivos (ver Game.warm_up).
func preview_finished(shown: bool) -> void:
	if not _revealing:
		return
	if _terrain:
		_terrain.visible = shown
	for entry in _reveal_nodes:
		if is_instance_valid(entry["node"]) and entry["node"].has_method("set_reveal_alpha"):
			entry["node"].set_reveal_alpha(1.0 if shown else 0.0)
		for item: Dictionary in entry["materials"]:
			var mesh_instance: MeshInstance3D = item["node"]
			if not is_instance_valid(mesh_instance):
				continue
			var material: Material = item["original"] if shown else item["material"]
			if item["surface"] < 0:
				mesh_instance.material_override = material
			else:
				mesh_instance.set_surface_override_material(item["surface"], material)
	if not shown:
		_apply_reveal()


## Opacidad de cada casilla según su progreso: de transparente a opaca.
func _apply_reveal() -> void:
	for entry in _reveal_multimeshes:
		var multimesh: MultiMesh = entry["multimesh"]
		var cells: Array = entry["cells"]
		for i in cells.size():
			var k := _reveal_progress(_reveal_delays.get(cells[i], 0.0))
			if k >= 0.0:
				multimesh.set_instance_color(i, Color(_shade_at(Vector2(cells[i])), k))
	for entry in _reveal_nodes:
		var k := _reveal_progress(entry["delay"])
		if k < 0.0:
			continue
		for item: Dictionary in entry["materials"]:
			var mat: BaseMaterial3D = item["material"]
			mat.albedo_color.a = item["alpha"] * k
		if is_instance_valid(entry["node"]) and entry["node"].has_method("set_reveal_alpha"):
			entry["node"].set_reveal_alpha(k)


## Pone a las mallas de `node` (y sus descendientes) copias transparentes
## de sus materiales para el fundido. Devuelve lo necesario para animarlas
## y restaurarlas: { "node", "surface" (-1 = material_override), "original",
## "material", "alpha" }.
func _fade_materials(node: Node3D) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	var found: Array[Node] = node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		found.append(node)
	for mesh_instance: MeshInstance3D in found:
		if mesh_instance.material_override:
			var fade := _fade_copy(mesh_instance.material_override)
			if fade:
				items.append({"node": mesh_instance, "surface": -1,
					"original": mesh_instance.material_override, "material": fade,
					"alpha": fade.albedo_color.a})
				mesh_instance.material_override = fade
			continue
		if mesh_instance.mesh == null:
			continue
		for i in mesh_instance.mesh.get_surface_count():
			var fade := _fade_copy(mesh_instance.get_active_material(i))
			if fade == null:
				continue
			items.append({"node": mesh_instance, "surface": i,
				"original": mesh_instance.get_surface_override_material(i), "material": fade,
				"alpha": fade.albedo_color.a})
			mesh_instance.set_surface_override_material(i, fade)
	return items


static func _fade_copy(material: Material) -> BaseMaterial3D:
	var base := material as BaseMaterial3D
	if base == null:
		return null
	var fade := base.duplicate() as BaseMaterial3D
	if fade.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
		fade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fade.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	return fade


## Opacidad (0-1, suavizada) de una casilla con ese retraso; -1 si ya ha
## terminado y no hay que tocarla (para no repintar miles de casillas en
## cada fotograma).
func _reveal_progress(delay: float) -> float:
	if _reveal_time - delay > REVEAL_FADE_TIME + 0.1:
		return -1.0
	return smoothstep(0.0, 1.0, (_reveal_time - delay) / REVEAL_FADE_TIME)


## Un mismo bloque del catálogo (BlockCatalog) repetido en varias casillas,
## en un solo MultiMesh (para la aparición del tablero) y, además, en el
## terreno fusionado de la partida (TerrainBuilder, ver _add_terrain_box).
## La cara de arriba de cada casilla va girada al azar (siempre igual en la
## misma casilla) para que no se note la repetición.
func _add_multimesh(cells: Array, block: String, size: Vector3, y: float, tint: Color,
		kind: int) -> void:
	if cells.is_empty():
		return
	var mesh := BlockCatalog.make_mesh(block, size, tint)
	var materials: Array[BaseMaterial3D] = []
	for i in mesh.get_surface_count():
		materials.append(mesh.surface_get_material(i))
	var spin := BlockCatalog.spin(block)
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	# El color de cada instancia (blanco) lleva su opacidad en la aparición.
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = cells.size()
	for i in cells.size():
		var cell: Vector2i = cells[i]
		var turns := 0
		if spin > 1:
			turns = (_cell_hash(cell) % spin) * (4 / spin)
		multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, turns * PI * 0.5),
			Vector3(cell.x * CELL_SIZE, y, cell.y * CELL_SIZE)))
		multimesh.set_instance_color(i, _shade_at(Vector2(cell)))
		_add_terrain_box(cell, block, size, y, tint, kind, turns)
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	if kind != TERRAIN_WALL:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	_reveal_multimeshes.append({"multimesh": multimesh, "materials": materials,
		"cells": cells.duplicate(), "instance": instance})


## Añade una caja al terreno fusionado solo con las caras que se pueden ver:
## - Muros: arriba y los lados que no dan a otro muro.
## - Baldosas: arriba y los lados que no dan a un muro (asoman por las juntas).
## - Roca de debajo (niveles con vacío): arriba solo bajo las baldosas (se ve
##   por las juntas) y los lados que dan al vacío.
## Ni el suelo ni la roca dan sombra: caería donde no se ve.
func _add_terrain_box(cell: Vector2i, block: String, size: Vector3, y: float, tint: Color,
		kind: int, turns: int) -> void:
	var sides: Array[bool] = []
	for i in TerrainBuilder.SIDES.size():
		var other := TerrainBuilder.side_neighbor(cell, i)
		if kind == TERRAIN_FOUNDATION:
			sides.append(is_void(other) or bridge_cell(other))
		else:
			# Un muro tapa el lado de otro si es igual de alto o más.
			sides.append(not _wall_set.has(other) or (kind == TERRAIN_WALL and _wall_top(other) < y + size.y * 0.5 - 0.001))
	var top := kind != TERRAIN_FOUNDATION or not _wall_set.has(cell)
	_terrain_builder.add_box(cell, Vector3(cell.x * CELL_SIZE, y, cell.y * CELL_SIZE), size,
		block, tint, top, sides, turns, kind == TERRAIN_WALL)


func _wall_top(cell: Vector2i) -> float:
	if gate_cells.has(cell):
		return 0.0
	return WallScenery.height(_scenery[cell]) if _scenery.has(cell) else WALL_HEIGHT


static func _cell_hash(cell: Vector2i) -> int:
	return absi((cell.x * 73856093) ^ (cell.y * 19349663)) >> 3


static func _group(groups: Dictionary, key: String, cell: Vector2i) -> void:
	if not groups.has(key):
		groups[key] = []
	groups[key].append(cell)


## Bloque del catálogo de una casilla para `part` ("floor", "wall" o
## "foundation"): el de la última zona de block_regions que la contiene, si
## no el del nivel y si no el de DEFAULT_THEME. La roca, si no se indica, es
## la que va bajo el bloque del suelo.
func _block_at(cell: Vector2i, part: String) -> String:
	var found := ""
	for i in range(block_regions.size() - 1, -1, -1):
		var region: Dictionary = block_regions[i]
		if region.has(part) and (region["rect"] as Rect2i).has_point(cell):
			# El tema puede cambiar unos suelos de las zonas por otros ("swap").
			found = region[part]
			if part == "floor":
				found = (block_theme.get("swap", {}) as Dictionary).get(found, found)
			break
	if found == "":
		found = block_theme.get(part, "")
	if found == "":
		if part == "foundation":
			return BlockCatalog.under(_block_at(cell, "floor"))
		found = DEFAULT_THEME[part]
	if not BlockCatalog.has(found):
		push_error("Bloque desconocido '%s' en el tema del nivel" % found)
		return DEFAULT_THEME.get(part, "stone")
	return found


## Bloques de roca bajo el suelo y las paredes (niveles con vacío): el
## tablero parece una isla flotando sobre el abismo. Las casillas que dan al
## vacío llevan un bloque algo más claro para que se vea el borde.
func _add_foundations(wall_cells: Array[Vector2i]) -> void:
	## "bloque" -> casillas, por separado las que dan al vacío.
	var inner := {}
	var edge := {}
	var cells: Array[Vector2i] = []
	cells.append_array(wall_cells)
	cells.append_array(_walkable.keys())
	for cell in cells:
		if bridge_cell(cell):
			continue
		var at_edge := false
		for dir: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			if is_void(cell + dir):
				at_edge = true
				break
		_group(edge if at_edge else inner, _block_at(cell, "foundation"), cell)
	var size := Vector3(CELL_SIZE, FOUNDATION_DEPTH, CELL_SIZE)
	var y := -FLOOR_THICKNESS - FOUNDATION_DEPTH * 0.5
	for id: String in inner:
		_add_multimesh(inner[id], id, size, y, FOUNDATION_INNER_TINT, TERRAIN_FOUNDATION)
	for id: String in edge:
		_add_multimesh(edge[id], id, size, y, Color.WHITE, TERRAIN_FOUNDATION)


## La casilla es '=' en el mapa (aunque el puente ya se haya caído).
func bridge_cell(cell: Vector2i) -> bool:
	return cell.y >= 0 and cell.y < layout.size() and cell.x >= 0 and cell.x < layout[cell.y].length() \
		and layout[cell.y][cell.x] == BRIDGE_CHAR


## Agrupa las casillas '=' en puentes rectos (horizontales o verticales).
func _add_bridges(bridge_cells: Dictionary) -> void:
	var pending := bridge_cells.duplicate()
	for z in layout.size():
		for x in layout[z].length():
			var first := Vector2i(x, z)
			if not pending.has(first):
				continue
			var along := Vector2i.RIGHT
			if not bridge_cells.has(first + Vector2i.RIGHT) and bridge_cells.has(first + Vector2i.DOWN):
				along = Vector2i.DOWN
			elif not bridge_cells.has(first + Vector2i.RIGHT):
				# Puente de una casilla: va de un suelo al otro.
				if has_floor(first + Vector2i.UP) and has_floor(first + Vector2i.DOWN):
					along = Vector2i.DOWN
			var run: Array[Vector2i] = []
			var c := first
			while pending.has(c):
				run.append(c)
				pending.erase(c)
				c += along
			var bridge := HangingBridge.new()
			bridge.name = "Bridge%d" % get_child_count()
			bridge.setup(run, along, CELL_SIZE)
			bridge.break_due.connect(_on_bridge_break_due.bind(bridge))
			add_child(bridge)
			for cell in run:
				_bridges[cell] = bridge


## Luz que sale del suelo de la casilla (salida y meta).
## Empareja las casillas de teletransporte de cada símbolo y les pone su
## aspecto. Avisa si un símbolo no tiene exactamente dos casillas o si una
## casilla no tiene un muro o el borde al lado.
func _add_teleports(teleport_cells: Dictionary) -> void:
	for symbol: String in teleport_cells:
		var cells: Array = teleport_cells[symbol]
		if cells.size() != 2:
			push_warning("El teletransporte '%s' tiene %d casillas (deben ser 2)" % [symbol, cells.size()])
			continue
		for i in 2:
			var cell: Vector2i = cells[i]
			var by_edge := false
			for dir: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
				by_edge = by_edge or _is_wall(cell + dir) or is_void(cell + dir)
			if not by_edge:
				push_warning("La casilla de teletransporte %s no tiene muro ni borde al lado" % cell)
			var pad := TeleportPad.create(TELEPORT_COLORS[symbol])
			pad.position = Vector3(cell.x * CELL_SIZE, 0.0, cell.y * CELL_SIZE)
			add_child(pad)
			_teleports[cell] = {"partner": cells[1 - i], "symbol": symbol, "node": pad}


func _add_glow(cell: Vector2i, glow_color: Color, power := 1.0) -> void:
	var glow := TileGlow.create(glow_color, power)
	glow.position = Vector3(cell.x * CELL_SIZE, 0.0, cell.y * CELL_SIZE)
	add_child(glow)


func _add_box(cell: Vector2i, size: Vector3, y: float, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = Vector3(cell.x * CELL_SIZE, y, cell.y * CELL_SIZE)
	add_child(instance)
	return instance


func _add_key(cell: Vector2i, color: String) -> void:
	var key := KeyVisual.create(ITEM_COLORS[color])
	key.scale = Vector3.ONE * KEY_SCALE
	key.position = Vector3(cell.x * CELL_SIZE, KEY_FLOAT_HEIGHT, cell.y * CELL_SIZE)
	add_child(key)
	_keys[cell] = {"color": color, "node": key}


func _add_power_up(cell: Vector2i, symbol: String) -> void:
	var power_up := PowerUpCatalog.create(symbol)
	var node := power_up.create_pickup_visual()
	node.position = Vector3(cell.x * CELL_SIZE, POWER_UP_FLOAT_HEIGHT, cell.y * CELL_SIZE)
	add_child(node)
	_power_ups[cell] = {"power_up": power_up, "node": node}


## Los barrotes se orientan como las puertas: las lanzas van de muro a muro
## y, al abrirse, se esconden dentro de ellos.
func _add_bars(cell: Vector2i, symbol: String) -> void:
	var bars := Bars.new(symbol == symbol.to_lower())
	bars.position = Vector3(cell.x * CELL_SIZE, 0.0, cell.y * CELL_SIZE)
	if not (_is_wall(cell + Vector2i.LEFT) and _is_wall(cell + Vector2i.RIGHT)):
		bars.rotation.y = PI * 0.5
	add_child(bars)
	_bars[cell] = {"group": symbol.to_lower(), "node": bars}


## El botón se pega a la cara del muro que da a la casilla libre de al lado
## (nunca a una de vacío: su cara exterior no se puede pulsar).
func _add_button(cell: Vector2i, symbol: String) -> void:
	var facing := Vector2i.ZERO
	for dir: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		var n := cell + dir
		if n.y >= 0 and n.y < layout.size() and n.x >= 0 and n.x < layout[n.y].length() \
				and not "#~".contains(layout[n.y][n.x]) and not BUTTON_CHARS.contains(layout[n.y][n.x]) \
				and layout[n.y][n.x] != LASER_CHAR and layout[n.y][n.x] != MORTAR_CHAR \
				and not TORCH_WALLS.contains(layout[n.y][n.x]):
			facing = dir
			break
	if facing == Vector2i.ZERO:
		push_warning("Botón '%s' en %s sin casilla libre al lado" % [symbol, cell])
		return
	var button := WallButton.new()
	button.position = Vector3((cell.x + facing.x * 0.5) * CELL_SIZE, 0.0, (cell.y + facing.y * 0.5) * CELL_SIZE)
	button.rotation.y = atan2(facing.x, facing.y)
	add_child(button)
	_buttons[cell] = {"symbol": symbol, "node": button, "front": cell + facing, "near": {}}


## Casillas libres a `max_steps` pasos o menos de `origin` (contando origin
## como 1), sin tener en cuenta puertas, barrotes ni muros destructibles.
func _cells_within(origin: Vector2i, max_steps: int) -> Dictionary:
	var steps := {origin: 1}
	var queue: Array[Vector2i] = [origin]
	while not queue.is_empty():
		var current: Vector2i = queue.pop_front()
		if steps[current] >= max_steps:
			continue
		for dir: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			var n := current + dir
			if _walkable.has(n) and not steps.has(n):
				steps[n] = steps[current] + 1
				queue.append(n)
	return steps


## Punto de origen de enemigos del tipo `symbol` en `cell` (ver la leyenda
## del principio y EnemySpawner).
func _add_spawner(cell: Vector2i, symbol: String) -> void:
	var settings: Dictionary = spawner_settings.get(symbol, {}).duplicate()
	settings.merge(spawner_settings.get(cell, {}), true)
	var route := ""
	if PATROL_CHARS.contains(symbol):
		route = patrol_routes.get(symbol, "")
		var check := Patroller.new()
		var problem := check.set_route(cell, route)
		for route_cell in check.route:
			if problem == "" and not _walkable.has(route_cell):
				problem = "pasa por la casilla %s, que no es libre" % route_cell
		check.free()
		if problem != "":
			push_warning("Ruta del patrullero '%s': %s" % [symbol, problem])
			route = ""
	var radius: int = settings.get("radius", EnemySpawner.auto_radius(self, cell))
	_spawners.append(EnemySpawner.new(self, symbol, cell, settings.get("count", 1),
		clampi(radius, 1, 99), route))


## Crea un enemigo del punto de origen `spawner` en `cell` y empieza su
## aparición.
func spawn_enemy(spawner: EnemySpawner, cell: Vector2i) -> Enemy:
	var enemy: Enemy
	if spawner.symbol == CHASER_CHAR:
		enemy = Chaser.new()
	elif spawner.symbol == BLOCKER_CHAR:
		enemy = Blocker.new()
	elif spawner.symbol == TURRET_CHAR:
		enemy = Turret.new()
	elif spawner.symbol == PLANT_CHAR:
		enemy = CarnivorousPlant.new()
	elif spawner.symbol == PLANTER_CHAR:
		enemy = Planter.new()
	else:
		var patroller := Patroller.new()
		patroller.set_route(cell, spawner.route)
		enemy = patroller
	enemy.spawner = spawner
	add_child(enemy)
	enemy.setup(self, cell)
	enemy.cube = cube
	enemy.start_appearing()
	_enemies.append(enemy)
	_solid_dirty = true
	return enemy


## El jefe está en el tablero desde el principio (no tiene punto de origen).
func _add_boss(cell: Vector2i) -> void:
	var type: String = boss_settings.get("type", "charger")
	if type == "yeti":
		var yeti := YetiBoss.new()
		yeti.ledges = boss_settings["ledges"]
		boss = yeti
	elif type == "guardian":
		boss = GuardianBoss.new()
	elif type == "worm":
		boss = WormBoss.new()
	elif type == "devourer":
		var devourer := DevourerBoss.new()
		devourer.trees = boss_settings.get("trees", [])
		boss = devourer
	elif type == "condor":
		var condor := CondorBoss.new()
		condor.perches = boss_settings.get("perches", [])
		boss = condor
	elif type == "jailer":
		boss = JailerBoss.new()
	elif type == "hydra":
		var hydra := HydraBoss.new()
		hydra.hatches = boss_settings["hatches"]
		boss = hydra
	elif type == "first_cube":
		var first := FirstCubeBoss.new()
		first.arrives = boss_settings.get("arrives", false)
		boss = first
	elif type == "origin":
		var origin := OriginBoss.new()
		origin.tower_cells = boss_settings["towers"]
		boss = origin
	else:
		boss = ChargerBoss.new()
	boss.area = boss_settings.get("area", Rect2i(Vector2i.ZERO, get_grid_size()))
	add_child(boss)
	boss.setup(self, cell)
	boss.cube = cube
	_enemies.append(boss)
	boss.waves = BossWaves.new()
	add_child(boss.waves)
	boss.waves.setup(self, boss, boss_settings.get("burrows", []))


## Añade un enemigo que no viene de un punto de origen (ver BossWaves).
func add_enemy(enemy: Enemy, cell: Vector2i) -> void:
	add_child(enemy)
	enemy.setup(self, cell)
	enemy.cube = cube
	_enemies.append(enemy)
	_solid_dirty = true


## Quita un enemigo sin destruirlo (se ha ido del tablero).
func remove_enemy(enemy: Enemy) -> void:
	_enemies.erase(enemy)
	_solid_dirty = true
	enemy.queue_free()


## Revienta un perseguidor del jefe, sin monedas.
func destroy_minion(minion: BossMinion) -> void:
	_enemies.erase(minion)
	_solid_dirty = true
	minion.destroy()


func _add_column(cell: Vector2i) -> void:
	var column := MeshInstance3D.new()
	column.mesh = _column_mesh(is_fixed_column(cell))
	column.position = Vector3(cell.x * CELL_SIZE, 0.0, cell.y * CELL_SIZE)
	add_child(column)
	_columns[cell] = column


## Columna con anillos de pinchos cortos: dicen que chocar contra ella duele. Las
## fijas son de piedra oscura, con zunchos de hierro. Superficies: piedra y metal.
func _column_mesh(fixed: bool) -> ArrayMesh:
	if _column_meshes.has(fixed):
		return _column_meshes[fixed]
	var stone := SurfaceTool.new()
	stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	stone.append_from(_column_cylinder(COLUMN_RADIUS, COLUMN_RADIUS * 1.1, COLUMN_HEIGHT, 16), 0,
		Transform3D(Basis.IDENTITY, Vector3.UP * COLUMN_HEIGHT * 0.5))
	var metal := SurfaceTool.new()
	metal.begin(Mesh.PRIMITIVE_TRIANGLES)
	if fixed:
		var band := _column_cylinder(COLUMN_RADIUS * 1.12, COLUMN_RADIUS * 1.12, 0.09, 16)
		for y: float in [0.045, COLUMN_HEIGHT - 0.06]:
			metal.append_from(band, 0, Transform3D(Basis.IDENTITY, Vector3.UP * y))
	var spike := _column_cylinder(0.0, COLUMN_SPIKE_RADIUS, COLUMN_SPIKE_LENGTH, 6)
	for ring in COLUMN_SPIKE_RINGS:
		var y := COLUMN_HEIGHT * (ring + 0.75) / (COLUMN_SPIKE_RINGS + 0.5)
		for i in COLUMN_SPIKES:
			# Al tresbolillo de un anillo a otro.
			var angle := TAU * (i + 0.5 * (ring % 2)) / COLUMN_SPIKES
			var out := Vector3(cos(angle), 0.0, sin(angle))
			metal.append_from(spike, 0, Transform3D(Basis(Quaternion(Vector3.UP, out)),
				out * (COLUMN_RADIUS + COLUMN_SPIKE_LENGTH * 0.42) + Vector3.UP * y))
	var mesh := stone.commit()
	metal.commit(mesh)
	mesh.surface_set_material(0, _make_material(FIXED_COLUMN_COLOR if fixed else COLUMN_COLOR))
	var steel := _make_material(COLUMN_SPIKE_COLOR)
	steel.metallic = 0.4
	steel.roughness = 0.35
	mesh.surface_set_material(1, steel)
	_column_meshes[fixed] = mesh
	return mesh


static func _column_cylinder(top: float, bottom: float, height: float, sides: int) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	return mesh


func has_column(cell: Vector2i) -> bool:
	return _columns.has(cell)


## Columnas de las que se rompen que siguen en pie.
func columns_standing() -> int:
	return _columns.size() - boss_settings.get("fixed_columns", []).size()


## Encajada en la pared: aturde al jefe igual, pero no se rompe.
func is_fixed_column(cell: Vector2i) -> bool:
	return boss_settings.get("fixed_columns", []).has(cell)


## El jefe se estrella contra la columna hacia `dir`: se hace pedazos y deja
## la casilla libre. Las fijas solo tiemblan y sueltan unas esquirlas.
func break_column(cell: Vector2i, dir: Vector2i) -> void:
	if not _columns.has(cell):
		return
	var column: MeshInstance3D = _columns[cell]
	var fixed := is_fixed_column(cell)
	if not fixed:
		_columns.erase(cell)
		_broken_columns.append(cell)
		_walkable[cell] = true
		_topology_version += 1
	var chunk := BoxMesh.new()
	chunk.size = Vector3.ONE
	var debris := EnemyDebris.new()
	debris.position = Vector3(cell.x * CELL_SIZE, 0.0, cell.y * CELL_SIZE)
	add_child(debris)
	for i in (FIXED_COLUMN_PIECES if fixed else COLUMN_PIECES):
		var out := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
		debris.add_piece(chunk, column.mesh.surface_get_material(0),
			out * COLUMN_RADIUS * 0.7 + Vector3.UP * randf_range(0.1, COLUMN_HEIGHT),
			out * 1.6 + Vector3(dir.x, 0, dir.y) * randf_range(0.5, 2.5) + Vector3.UP * randf_range(0.8, 2.6),
			randf_range(0.12, 0.26) * (0.5 if fixed else 1.0), 0.5, false)
	if fixed:
		var rest := column.position
		var shake := column.create_tween()
		for k in 4:
			shake.tween_property(column, "position", rest + Vector3(dir.x, 0, dir.y) * [0.07, -0.04, 0.02, 0.0][k], 0.05)
		Sfx.play("break", 0.05, -4.0, 0.75)
		return
	column.queue_free()
	Sfx.play("break", 0.05)


## Las columnas rotas vuelven a salir del suelo, salvo las que tienen encima
## al cubo o a un enemigo (hay que volver a llamarla). Devuelve si ya están todas.
func raise_columns() -> bool:
	for cell: Vector2i in _broken_columns.duplicate():
		if enemy_at(cell) or (cube and cube.occupies(cell)):
			continue
		_broken_columns.erase(cell)
		_walkable.erase(cell)
		_topology_version += 1
		_add_column(cell)
		var column: MeshInstance3D = _columns[cell]
		var top := column.position.y
		column.position.y = top - COLUMN_HEIGHT
		column.create_tween().tween_property(column, "position:y", top, COLUMN_RISE_TIME) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		Sfx.play("bars", 0.05, 0.0, 0.7)
	return _broken_columns.is_empty()


# --- Bolas de nieve y bloques de hielo del Yeti -------------------------------

## Cae una bola de nieve en la casilla: mata al cubo si tiene en ella más de
## medio cuerpo, arrolla a los perseguidores y, con `leaves_block`, deja un
## bloque de hielo, salvo si el cubo está ahí, entrando o saliendo. Con `reach`
## (el bolón) alcanza también las casillas de alrededor y rompe sus bloques.
func land_snowball(cell: Vector2i, leaves_block: bool, reach := 0) -> void:
	Sfx.play("snow_land", 0.08, 3.0 * reach, 1.0 - 0.3 * reach)
	var debris := EnemyDebris.new()
	debris.position = Vector3(cell.x, 0.0, cell.y) * CELL_SIZE
	add_child(debris)
	Enemy._burst(debris, Chaser._make_sphere(1.0, Vector2i(8, 4), null),
		Enemy._make_material(Snowball.SNOW_COLOR, 0.15), Vector3.UP * 0.2, SNOWBALL_PIECES * (1 + reach),
		0.05, 0.13 + 0.07 * reach, 1.0, 0.3 + 0.5 * reach, 1.0, 2.5 + 1.5 * reach, true)
	for dx in range(-reach, reach + 1):
		for dz in range(-reach, reach + 1):
			var hit := cell + Vector2i(dx, dz)
			if _ice_blocks.has(hit):
				break_ice_block_at(hit)
			for enemy in _enemies.duplicate():
				if enemy is BossMinion and enemy.occupies(hit):
					destroy_minion(enemy)
	if cube and cube.is_vulnerable():
		var anchor := to_local(cube.get_trail_anchor())
		var d := (Vector2(anchor.x, anchor.z) / CELL_SIZE - Vector2(cell)).abs()
		if maxf(d.x, d.y) < reach + 0.5:
			cube.die("snowball")
			return
	if leaves_block and is_walkable(cell) and not has_hole(cell) and not (cube and cube.occupies(cell)):
		_add_ice_block(cell)


## Baldosa agrietada, hundiéndose o abierta.
func has_hole(cell: Vector2i) -> bool:
	return _holes.has(cell)


func hole_cells() -> Array:
	return _holes.keys()


func has_ice_block(cell: Vector2i) -> bool:
	return _ice_blocks.has(cell)


## Si ya hay MAX_ICE_BLOCKS, se rompe el más antiguo.
func _add_ice_block(cell: Vector2i) -> void:
	if _ice_blocks.size() >= MAX_ICE_BLOCKS:
		break_ice_block(_ice_blocks.values()[0])
	var block := IceBlock.new(self, cell)
	add_child(block)
	_ice_blocks[cell] = block
	_topology_version += 1


## El cubo choca de frente con el bloque de `cell`: sale deslizándose.
func push_ice_block(cell: Vector2i, dir: Vector2i) -> void:
	var block: IceBlock = _ice_blocks[cell]
	_ice_blocks.erase(cell)
	_topology_version += 1
	_sliding_blocks.append(block)
	Sfx.play("ice_slide", 0.05)
	block.push(dir)


func break_ice_block_at(cell: Vector2i) -> void:
	break_ice_block(_ice_blocks[cell])


func break_ice_block(block: IceBlock) -> void:
	block.shatter()
	Sfx.play("ice_break", 0.1)
	remove_ice_block(block)


## Lo quita sin romperlo.
func remove_ice_block(block: IceBlock) -> void:
	if _ice_blocks.get(block.cell) == block:
		_ice_blocks.erase(block.cell)
		_topology_version += 1
	_sliding_blocks.erase(block)
	block.queue_free()


## Rompe todos los bloques.
func clear_ice_blocks() -> void:
	for block: IceBlock in _ice_blocks.values() + _sliding_blocks:
		break_ice_block(block)


# --- Espejos y rayos de El Guardián de cristal --------------------------------

func _add_mirror(cell: Vector2i) -> void:
	var mirror := Mirror.new()
	add_child(mirror)
	mirror.setup(self, cell, boss)
	_mirrors[cell] = mirror


func has_mirror(cell: Vector2i) -> bool:
	return _mirrors.has(cell)


## Espejo de la casilla, o null.
func mirror_at(cell: Vector2i) -> Mirror:
	return _mirrors.get(cell)


func mirrors() -> Array:
	return _mirrors.values()


## El cubo choca con el espejo de la casilla, o lo alcanza su pisotón.
func bump_mirror(cell: Vector2i) -> void:
	if boss:
		_mirrors[cell].bump(boss.phase()["mirror"])


## Un rayo ocupa la línea quebrada `points` (en casillas): mata al cubo y
## revienta a los perseguidores del jefe que toque.
func burn(points: Array[Vector2]) -> void:
	for enemy in _enemies.duplicate():
		if enemy is BossMinion and _near_line(points, enemy.board_position(), LASER_ENEMY_RADIUS):
			destroy_minion(enemy)
	if cube and cube.is_vulnerable():
		var anchor := to_local(cube.get_trail_anchor())
		if _near_line(points, Vector2(anchor.x, anchor.z) / CELL_SIZE, LASER_CUBE_RADIUS):
			cube.die("beam")


static func _near_line(points: Array[Vector2], at: Vector2, distance: float) -> bool:
	for i in points.size() - 1:
		if Geometry2D.get_closest_point_to_segment(at, points[i], points[i + 1]).distance_to(at) < distance:
			return true
	return false


# --- Rayos fijos -------------------------------------------------------------

func _add_light_mirror(cell: Vector2i, slash: bool) -> void:
	var mirror := LightMirror.create(slash)
	mirror.position = Vector3(cell.x, 0.0, cell.y) * CELL_SIZE
	add_child(mirror)
	_light_mirrors[cell] = mirror


func _add_light_receiver(cell: Vector2i) -> void:
	var facing := _free_side(cell)
	var receiver := LightReceiver.new()
	receiver.position = Vector3(cell.x, 0.0, cell.y) * CELL_SIZE
	receiver.rotation.y = atan2(facing.x, facing.y)
	add_child(receiver)
	_receivers[cell] = receiver


func has_light_mirror(cell: Vector2i) -> bool:
	return _light_mirrors.has(cell)


## Espejo de la casilla, o null.
func light_mirror_at(cell: Vector2i) -> LightMirror:
	return _light_mirrors.get(cell)


func has_light_receiver(cell: Vector2i) -> bool:
	return _receivers.has(cell)


## El cubo choca con el espejo de la casilla, o lo alcanza su pisotón: gira y
## los rayos cambian de camino.
func flip_light_mirror(cell: Vector2i) -> void:
	_light_mirrors[cell].flip()
	_topology_version += 1
	Sfx.play("checkpoint", 0.03, -4.0, 0.7)


## Distancia desde el centro de la casilla hasta donde para un rayo fijo, o -1
## si la atraviesa. Fuera del mapa se corta.
func light_stop(cell: Vector2i) -> float:
	if not Rect2i(Vector2i.ZERO, get_grid_size()).has_point(cell):
		return 0.0
	return CELL_SIZE * 0.5 if chest_closed(cell) else _laser_stop(cell)


## Un rayo llega al receptor de la casilla: se enciende para siempre y, si es
## el último, se abren los barrotes.
func light_receiver(cell: Vector2i) -> void:
	if _receivers[cell].lit:
		return
	_receivers[cell].light()
	Sfx.play("checkpoint", 0.0, 0.0, 0.9)
	if not _receivers.values().all(func(r: LightReceiver) -> bool: return r.lit):
		return
	for item in _bars.values():
		if light_opens.contains(item["group"]):
			item["node"].set_open(true)
	_topology_version += 1
	Sfx.play("bars")


## Derrota del jefe: revienta y se abren los barrotes de la salida (o los abre
## él más tarde, ver Boss.opens_exit_later).
func defeat_boss(defeated: Boss) -> void:
	_enemies.erase(defeated)
	_solid_dirty = true
	defeated.destroy()
	boss = null
	# El Guardián era un obstáculo: deja libre su casilla.
	if layout[defeated.home().y][defeated.home().x] == GUARDIAN_CHAR:
		_walkable[defeated.home()] = true
		_topology_version += 1
	if not defeated.opens_exit_later():
		open_boss_exit()


func open_boss_exit() -> void:
	set_bars(boss_settings.get("opens", ""), true)


func _add_breakable(cell: Vector2i, hits: int) -> void:
	var wall := BreakableWall.new(hits)
	wall.position = Vector3(cell.x * CELL_SIZE, 0.0, cell.y * CELL_SIZE)
	add_child(wall)
	_breakables[cell] = wall


## La puerta se orienta según los muros que la rodean: si los muros están a
## izquierda y derecha, el pasillo va de arriba abajo y la puerta lo cruza en X.
func _add_door(cell: Vector2i, color: String) -> void:
	var across_x := _is_wall(cell + Vector2i.LEFT) and _is_wall(cell + Vector2i.RIGHT)
	var size := Vector3(CELL_SIZE * 0.98, DOOR_HEIGHT, DOOR_THICKNESS) if across_x \
		else Vector3(DOOR_THICKNESS, DOOR_HEIGHT, CELL_SIZE * 0.98)
	var mat := _make_material(ITEM_COLORS[color])
	mat.roughness = 0.5
	var door := _add_box(cell, size, DOOR_HEIGHT * 0.5, mat)
	_add_keyhole(door, across_x, ITEM_COLORS[color])
	_doors[cell] = {"color": color, "node": door}


## Cerradura en el centro de las dos caras de la puerta: una chapa algo más
## oscura que la puerta y el agujero (círculo y ranura) casi negro. Las piezas
## atraviesan la puerta, así que se ven por los dos lados.
func _add_keyhole(door: MeshInstance3D, across_x: bool, color: Color) -> void:
	var plate_mat := _make_material(color.darkened(0.35))
	plate_mat.roughness = 0.5
	var hole_mat := _make_material(Color(0.05, 0.04, 0.04))
	var depth := DOOR_THICKNESS
	var pieces := [
		[Vector3(0.2, 0.3, depth + 0.02), Vector3(0, 0.0, 0), plate_mat],
		[Vector3(0.06, 0.12, depth + 0.04), Vector3(0, -0.05, 0), hole_mat],
	]
	for piece: Array in pieces:
		var mesh := BoxMesh.new()
		mesh.size = piece[0]
		mesh.material = piece[2]
		var part := MeshInstance3D.new()
		part.mesh = mesh
		part.position = piece[1]
		door.add_child(part)
		if not across_x:
			part.rotation.y = PI * 0.5
	var ring := CylinderMesh.new()
	ring.top_radius = 0.05
	ring.bottom_radius = 0.05
	ring.height = depth + 0.04
	ring.radial_segments = 12
	ring.rings = 1
	ring.material = hole_mat
	var circle := MeshInstance3D.new()
	circle.mesh = ring
	circle.position = Vector3(0, 0.04, 0)
	circle.rotation = Vector3(PI * 0.5, 0, 0) if across_x else Vector3(0, 0, PI * 0.5)
	door.add_child(circle)


func _is_wall(cell: Vector2i) -> bool:
	if cell.y < 0 or cell.y >= layout.size() or cell.x < 0 or cell.x >= layout[cell.y].length():
		return true
	var symbol := layout[cell.y][cell.x]
	return symbol == "#" or BREAKABLE_CHARS.contains(symbol) or BUTTON_CHARS.contains(symbol) \
		or symbol == LASER_CHAR or symbol == MORTAR_CHAR or _columns.has(cell) \
		or symbol == LIGHT_CHAR or symbol == RECEIVER_CHAR or _light_mirrors.has(cell) \
		or TORCH_WALLS.contains(symbol) \
		or symbol == MIRROR_CHAR or (symbol == GUARDIAN_CHAR and boss != null)


func _make_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	return mat
