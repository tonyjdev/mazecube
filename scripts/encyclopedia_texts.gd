class_name EncyclopediaTexts
extends RefCounted
## Textos de la enciclopedia en cada idioma (ver EncyclopediaData). Se
## registran junto con los de Translations.
##
## Por cada página: ENC_<ID>_NAME (nombre), ENC_<ID>_DESC (descripción) y
## ENC_<ID>_FACTS (curiosidades, una por línea; al menos una).
##
## Solo lo que sirve para jugar: qué hace, cómo se esquiva y cómo se vence. Nada
## de aspecto ni de efectos, salvo las señales que avisan de algo, ni cifras que
## no cambien lo que hay que hacer.

const MESSAGES := {
	"es": {
		"MENU_ENCYCLOPEDIA": "Enciclopedia",
		"ENC_TITLE": "Enciclopedia",
		"ENC_TAB_ENEMIES": "Enemigos",
		"ENC_TAB_ABILITIES": "Habilidades",
		"ENC_TAB_ITEMS": "Objetos",
		"ENC_TAB_OBSTACLES": "Obstáculos",
		"ENC_FACTS": "Curiosidades",
		"ENC_FIRST_LEVEL": "Aparece por primera vez en el nivel %d",
		"ENC_FROM_START": "Desde el primer nivel",
		"ENC_LOCKED": "Aún no lo has encontrado. Sigue avanzando por los niveles para descubrirlo.",
		"ENC_LOCKED_ABILITY": "Aún no tienes esta habilidad. Cómprala en una tienda para saber cómo se usa.",
		"ENC_PAGE": "%d / %d",

		"ENC_CHASER_NAME": "Perseguidor",
		"ENC_CHASER_DESC": "Deambula por los pasillos hasta que te acercas. Entonces tiembla un momento y te persigue por el camino más corto, algo más deprisa que antes. Si te toca, el cubo explota.",
		"ENC_CHASER_FACTS": "No te detecta a través de las paredes: cuenta lo que tendría que recorrer.\nSi te alejas lo suficiente, te pierde la pista.",

		"ENC_PATROLLER_NAME": "Patrullero",
		"ENC_PATROLLER_DESC": "Recorre siempre la misma ruta y no te persigue. Si te toca, el cubo explota.",
		"ENC_PATROLLER_FACTS": "Su ritmo no cambia: obsérvalo y pasa cuando no esté.\nSu ruta siempre tiene alguna salida lateral para esquivarlo.",

		"ENC_BLOCKER_NAME": "Obstáculo",
		"ENC_BLOCKER_DESC": "Se adelanta a tu camino hacia la meta para cortarte el paso. El cubo rebota contra él como contra un muro. Si tiembla mientras está parado, va a sacar pinchos hacia los cuatro lados: apártate.",
		"ENC_BLOCKER_FACTS": "Es más lento que el cubo y no bloquea mucho tiempo el mismo sitio.\nPuedes encerrarlo o dejarlo fuera con los barrotes.\nLos pinchos solo llegan a las casillas de al lado, no a las diagonales.",
		"ENC_TURRET_NAME": "Torreta",
		"ENC_TURRET_DESC": "Si te ve cerca en su misma fila o columna, se para, avisa y dispara un láser. Sal de su línea de tiro antes de que dispare.",
		"ENC_TURRET_FACTS": "No corrige la puntería: si te mueves a tiempo, falla.\nLos muros, las puertas y los barrotes cerrados paran su láser.",
		"ENC_PLANTER_NAME": "Plantador",
		"ENC_PLANTER_DESC": "Pasea sin hacerte caso y va agrietando el suelo. Las casillas agrietadas se hunden a los pocos segundos: si caes en el pozo, el cubo muere. Si te toca, el cubo explota.",
		"ENC_PLANTER_FACTS": "Los pozos se cierran solos al cabo de un rato.",
		"ENC_PLANT_NAME": "Planta carnívora",
		"ENC_PLANT_DESC": "No se mueve, pero muerde a quien pasa cerca. Marca en rojo la casilla que va a morder: gira a tiempo y se quedará clavada en el suelo. Entonces choca de frente con su cabeza para destruirla.",
		"ENC_PLANT_FACTS": "Los brotes del suelo marcan hasta dónde llega.\nSe suelta enseguida: no tardes.\nUn dash o un pisotón la destruyen en cualquier momento.",
		"ENC_CHARGER_NAME": "El Embestidor",
		"ENC_CHARGER_DESC": "Embiste en línea recta por el carril que marca en rojo. Haz que se estrelle contra una columna con pinchos y choca de frente con él mientras está aturdido. Aguanta cinco golpes.",
		"ENC_CHARGER_FACTS": "Solo embiste si estás en su misma fila o columna.\nEstrellarse contra una pared no lo aturde lo bastante para golpearlo.\nSi pasas a su lado, también ataca: evita la casilla que marca.\nUn pisotón interrumpe su embestida antes de que salga.",
		"ENC_YETI_NAME": "El Yeti",
		"ENC_YETI_DESC": "Te lanza bolas de nieve a las casillas que se ponen rojas. Cada una deja un bloque de hielo: choca de frente con él para deslizarlo hasta el Yeti y derribarlo. Aguanta seis golpes.",
		"ENC_YETI_FACTS": "Apunta a donde estarás si no giras: gira una vez y fallará.\nTras cada tanda descansa en línea con el último bloque: es tu momento.\nAl golpear un bloque rebotas: cuidado con el vacío que tienes detrás.",
		"ENC_DEVOURER_NAME": "El Devorador",
		"ENC_DEVOURER_DESC": "Choca con un árbol, o haz un pisotón a su lado, para que caiga una fruta. Mientras El Devorador se la come, choca con él para hacerle daño. Aguanta seis golpes.",
		"ENC_DEVOURER_FACTS": "Antes de atacar marca las casillas en rojo: sal de ellas.\nDonde muerde, el suelo se hunde un rato.\nSus propios pisotones también pueden hacer caer fruta.\nNo pises la fruta: la aplastarías.",
		"ENC_CONDOR_NAME": "El Cóndor de tormenta",
		"ENC_CONDOR_DESC": "Ataca en vuelo las casillas que se ponen rojas. Cuando se posa en un risco, espera a que mire hacia fuera y choca de frente con el risco para hacerle daño. Aguanta siete golpes.",
		"ENC_CONDOR_FACTS": "Si te ve llegar, se va a otro risco.\nUn pisotón junto a su risco también le hace daño.\nDesde el tercer golpe caen rayos en las casillas azules y abren un hoyo.",
		"ENC_WORM_NAME": "El Gusano de arena",
		"ENC_WORM_DESC": "Se mueve bajo el suelo y salta a la casilla que se pone roja. Si lo esquivas, se queda clavado: choca de frente con su cola antes de que la esconda. Aguanta siete golpes.",
		"ENC_WORM_FACTS": "Apunta a donde estarás si no giras: gira una vez y fallará.\nSolo hace daño al caer.\nCon el daño salta varias veces seguidas y solo se clava en la última.\nDonde cae, el suelo se hunde un rato.",
		"ENC_JAILER_NAME": "El Carcelero",
		"ENC_JAILER_DESC": "Solo se le puede hacer daño a la luz. Enciende un hachero para atraerlo y esquiva la bola que lanza a la casilla roja. Si falla junto a un hachero encendido, se deslumbra: choca de frente con él. Aguanta seis golpes.",
		"ENC_JAILER_FACTS": "Tu antorcha no lo deslumbra: solo los hacheros.\nDonde cae la bola, el suelo se hunde unos segundos.\nSi pasas pegado a él, te ataca con la espada.\nCon cada golpe apaga todos los hacheros.",

		"ENC_HYDRA_NAME": "La Hidra",
		"ENC_HYDRA_DESC": "Sus cabezas muerden la casilla que se pone roja. La que falla se queda clavada: choca de frente con ella para destruirla. Cuando no queda ninguna, el núcleo del centro se abre unos segundos: golpéalo. Aguanta cinco golpes.",
		"ENC_HYDRA_FACTS": "Destruir cabezas no le quita vida: solo los golpes al núcleo.\nCuando el núcleo recibe un golpe o se cierra, salen cabezas nuevas.",
		"ENC_SENTINEL_NAME": "Centinela",
		"ENC_SENTINEL_DESC": "Te detecta desde más lejos que el perseguidor y te sigue por el camino más corto. Si te toca, el cubo explota.",
		"ENC_SENTINEL_FACTS": "Cuesta mucho que te pierda la pista: destrúyelo con un dash o un pisotón.\nNo suelta monedas.",
		"ENC_SHARD_NAME": "Fragmento",
		"ENC_SHARD_DESC": "No te persigue, pero cambia de dirección sin avisar. Si te toca, el cubo explota.",
		"ENC_SHARD_FACTS": "Un dash o un pisotón lo destruyen.\nNo suelta monedas.",
		"ENC_RAM_NAME": "Ariete",
		"ENC_RAM_DESC": "Si te ve en su fila o columna, marca un carril y embiste. Apártate para que se estrelle y se quede clavado; entonces choca de frente con él para destruirlo.",
		"ENC_RAM_FACTS": "Una vez marcado el carril, ya no cambia de dirección.\nSe suelta enseguida: no tardes.\nUn dash o un pisotón lo destruyen en cualquier momento.",
		"ENC_ORIGIN_NAME": "El Origen",
		"ENC_ORIGIN_DESC": "No puedes alcanzarlo: rompe las cuatro torres de energía que lo sostienen, chocando tres veces con cada una. Mientras tanto, descarga un rayo en la casilla que se pone roja y suelta enemigos.",
		"ENC_ORIGIN_FACTS": "El rayo apunta a donde estarás si no giras: gira una vez y fallará.\nLos cables de luz llevan hasta las torres que quedan.\nTras cada golpe, la torre se protege unos segundos: aprovecha para ir a por otra.\nSi mueres, las torres rotas no vuelven.\nCuando caiga, acércate por delante.",
		"ENC_FIRST_CUBE_NAME": "El Primer Cubo",
		"ENC_FIRST_CUBE_DESC": "Salta sobre las casillas que se ponen rojas y, al caer, se queda clavado: choca de frente con él por cualquier lado. Al romperse se divide en cubos más pequeños, y hay que destruirlos todos. Aguanta quince golpes en total.",
		"ENC_FIRST_CUBE_FACTS": "Luz roja: va a atacar. Luz amarilla: puedes golpearlo.\nLos pequeños también embisten en línea recta y se clavan al acabar.\nSi mueres, los golpes que ya le has dado se conservan.\nCuando lo venzas, corre: las luces verdes marcan la salida.",

		"ENC_TURN_NAME": "Girar",
		"ENC_TURN_DESC": "El cubo avanza solo. Toca la mitad izquierda o derecha de la pantalla para que gire hacia ese lado al llegar a la siguiente casilla.",
		"ENC_TURN_FACTS": "Puedes pulsar con antelación.\nSi pides un giro hacia una pared, se descarta y el cubo sigue recto.\nEn la casilla de salida no se puede girar.\nLos rebotes no cuentan para la estrella de giros.",

		"ENC_REVERSE_NAME": "Media vuelta",
		"ENC_REVERSE_DESC": "Toca los dos lados de la pantalla a la vez y el cubo dará media vuelta en la siguiente casilla.",
		"ENC_REVERSE_FACTS": "Cuenta como dos giros para la estrella de giros.\nNo gasta fuerza.\nTe quita el power up de velocidad.",

		"ENC_DASH_NAME": "Dash",
		"ENC_DASH_DESC": "Desliza el dedo hacia arriba y el cubo se lanzará a la casilla de delante. Destruye al enemigo que esté allí, rompe de una vez un muro agrietado y abre los cofres.",
		"ENC_DASH_FACTS": "Gasta toda la fuerza.\nDurante el dash el cubo es invulnerable.\nNo te salva del vacío: si lo hay delante, el cubo se cae.",

		"ENC_STOMP_NAME": "Pisotón",
		"ENC_STOMP_DESC": "Desliza el dedo hacia abajo y el cubo dará un pisotón en su casilla. Destruye a los enemigos cercanos y abre los cofres que alcance.",
		"ENC_STOMP_FACTS": "Las paredes no frenan la onda.\nQuita dos golpes a los muros agrietados que alcance.\nGasta toda la fuerza.\nEl cubo es invulnerable mientras salta.\nSe puede mejorar en las tiendas para que llegue más lejos.",
		"ENC_IMMUNITY_NAME": "Inmunidad",
		"ENC_IMMUNITY_DESC": "Desliza el dedo hacia la izquierda o la derecha y nada podrá destruir el cubo durante unos segundos: ni enemigos, ni pinchos, ni láseres, ni bombas. Se activa al momento.",
		"ENC_IMMUNITY_FACTS": "No te salva de caer al vacío.\nGasta toda la fuerza, que no se recarga hasta que se acaba la inmunidad.\nLa barra de fuerza muestra el tiempo que queda.",

		"ENC_GOLDEN_CUBE_NAME": "Cubito dorado",
		"ENC_GOLDEN_CUBE_DESC": "Hay uno en cada nivel. Cógelo antes de llegar a la meta para ganar una de las tres estrellas.",
		"ENC_GOLDEN_CUBE_FACTS": "Suele estar apartado del camino más corto.\nEl límite de la estrella de giros ya cuenta con el desvío para cogerlo.",

		"ENC_KEY_NAME": "Llave",
		"ENC_KEY_DESC": "Abre la puerta de su mismo color. Pasa por encima para cogerla.",
		"ENC_KEY_FACTS": "Solo puedes llevar una a la vez: las demás se quedan en el mapa.\nSi el cubo muere, conserva la llave.",

		"ENC_SPEED_NAME": "Velocidad",
		"ENC_SPEED_DESC": "Aumenta la velocidad del cubo. Puedes coger varios para ir aún más rápido.",
		"ENC_SPEED_FACTS": "No tiene límite de tiempo ni se pierde al rebotar.\nLo pierdes al dar media vuelta o al morir.",

		"ENC_TORCH_NAME": "Antorcha",
		"ENC_TORCH_DESC": "Alumbra a tu alrededor y sirve para encender hacheros: choca de frente con uno que esté apagado. Pasa por encima para cogerla.",
		"ENC_TORCH_FACTS": "Da para encender tres hacheros, y cada vez alumbra menos.\nSi coges otra, cambias la gastada por una nueva.\nVuelve a salir en su sitio a los pocos segundos.",

		"ENC_DOOR_NAME": "Puerta",
		"ENC_DOOR_DESC": "Corta el paso como una pared. Para abrirla, choca de frente con ella llevando la llave de su mismo color.",
		"ENC_DOOR_FACTS": "Los enemigos tampoco pueden atravesarla.",

		"ENC_BREAKABLE_NAME": "Muro agrietado",
		"ENC_BREAKABLE_DESC": "Se rompe tras varios choques de frente y deja el paso libre.",
		"ENC_BREAKABLE_FACTS": "Cuantas más grietas tiene, menos golpes le quedan.\nEl dash lo rompe de una vez y el pisotón le quita dos golpes.",

		"ENC_BARS_NAME": "Barrotes y botones",
		"ENC_BARS_DESC": "Los barrotes cierran el paso. Se abren y se cierran chocando de frente con su botón.",
		"ENC_BARS_FACTS": "Un botón puede abrir unos barrotes y cerrar otros a la vez.\nTambién detienen a los enemigos: sirven para encerrarlos.",

		"ENC_VOID_NAME": "Vacío",
		"ENC_VOID_DESC": "El cubo no rebota en el borde: si entra en el vacío, se cae y muere.",
		"ENC_VOID_FACTS": "Te caes aunque seas invulnerable.\nLos giros hacia el vacío no se descartan: ¡cuidado con dónde giras!",

		"ENC_BRIDGE_NAME": "Puente colgante",
		"ENC_BRIDGE_DESC": "Se gasta cada vez que pasas. Cuando una tabla cede, se cae el puente entero.",
		"ENC_BRIDGE_FACTS": "Cada tabla aguanta cuatro pasadas.\nNo hagas un pisotón encima: se cae al momento, contigo.\nLos enemigos no los cruzan.",

		"ENC_TELEPORT_NAME": "Teletransporte",
		"ENC_TELEPORT_DESC": "Los del mismo color están conectados: el cubo entra por uno y sale por el otro con el mismo rumbo.",
		"ENC_TELEPORT_FACTS": "Los enemigos no pueden usarlos: son una buena forma de escapar.",

		"ENC_SPIKES_NAME": "Pinchos",
		"ENC_SPIKES_DESC": "Salen del suelo cada pocos segundos y se esconden enseguida. Solo son peligrosos mientras están fuera.",
		"ENC_SPIKES_FACTS": "La placa tiembla justo antes de que salgan: gira o da media vuelta.",

		"ENC_GEYSER_NAME": "Géiser",
		"ENC_GEYSER_DESC": "Sopla cada pocos segundos. Si entras mientras sopla, el cubo sale volando y cae tres casillas más allá, por encima de lo que haya. En calma es suelo normal.",
		"ENC_GEYSER_FACTS": "Borbotea justo antes de soplar.\nMira dónde vas a caer: el salto puede salvarte del vacío o tirarte a él.\nSi chocas contra un muro, vuelves al géiser dando media vuelta.",

		"ENC_CRUMBLE_NAME": "Roca que se desmorona",
		"ENC_CRUMBLE_DESC": "Aguanta al cubo, pero se hunde en cuanto sale de ella. Vuelve a su sitio a los pocos segundos.",
		"ENC_CRUMBLE_FACTS": "Cuidado con los callejones sin salida: si rebotas y vuelves enseguida, la roca ya no estará.",

		"ENC_ROCKFALL_NAME": "Desprendimiento",
		"ENC_ROCKFALL_DESC": "Cada pocos segundos cae una roca en estas casillas. Si te pilla debajo, el cubo explota.",
		"ENC_ROCKFALL_FACTS": "Una sombra avisa justo antes de cada caída.\nCaen siempre al mismo ritmo: espera y pasa después.",

		"ENC_LASER_NAME": "Cañón láser",
		"ENC_LASER_DESC": "Dispara cada pocos segundos un láser en línea recta. Si te alcanza, el cubo explota.",
		"ENC_LASER_FACTS": "Parpadea y pita justo antes de disparar.\nLos muros, las puertas, los barrotes cerrados y los enemigos paran el láser.",

		"ENC_MORTAR_NAME": "Cañón de bombas",
		"ENC_MORTAR_DESC": "Si estás a su alcance, lanza bombas a tu camino. Explotan a los pocos segundos: sal de las casillas rojas antes de que estallen.",
		"ENC_MORTAR_FACTS": "El cubo puede empujar las bombas.\nNo hacen daño a los enemigos.",

		"ENC_WALL_TORCH_NAME": "Hachero",
		"ENC_WALL_TORCH_DESC": "Alumbra el pasillo. Para encenderlo, choca de frente con él llevando una antorcha.",
		"ENC_WALL_TORCH_FACTS": "Una vez encendido, solo lo apaga El Carcelero.",
	},
	"en": {
		"MENU_ENCYCLOPEDIA": "Encyclopedia",
		"ENC_TITLE": "Encyclopedia",
		"ENC_TAB_ENEMIES": "Enemies",
		"ENC_TAB_ABILITIES": "Abilities",
		"ENC_TAB_ITEMS": "Items",
		"ENC_TAB_OBSTACLES": "Obstacles",
		"ENC_FACTS": "Did you know?",
		"ENC_FIRST_LEVEL": "First appears in level %d",
		"ENC_FROM_START": "From the first level",
		"ENC_LOCKED": "You haven't found this yet. Keep playing through the levels to discover it.",
		"ENC_LOCKED_ABILITY": "You don't have this ability yet. Buy it in a shop to learn how it works.",
		"ENC_PAGE": "%d / %d",

		"ENC_CHASER_NAME": "Chaser",
		"ENC_CHASER_DESC": "It wanders the corridors until you get close. Then it trembles for a moment and chases you along the shortest path, a little faster than before. If it touches you, the cube explodes.",
		"ENC_CHASER_FACTS": "It can't detect you through walls: what counts is how far it would have to walk.\nGet far enough away and it loses track of you.",

		"ENC_PATROLLER_NAME": "Patroller",
		"ENC_PATROLLER_DESC": "It always follows the same route and won't chase you. If it touches you, the cube explodes.",
		"ENC_PATROLLER_FACTS": "Its rhythm never changes: watch it and pass when it's away.\nIts route always has a side exit so you can dodge it.",

		"ENC_BLOCKER_NAME": "Blocker",
		"ENC_BLOCKER_DESC": "It gets ahead of you on the way to the goal to cut you off. The cube bounces off it like a wall. If it trembles while standing still, it's about to push out spikes on all four sides: get away.",
		"ENC_BLOCKER_FACTS": "It's slower than the cube and never blocks the same spot for long.\nYou can use bars to lock it in or keep it out.\nThe spikes only reach the neighbouring tiles, not the diagonals.",
		"ENC_TURRET_NAME": "Turret",
		"ENC_TURRET_DESC": "If it sees you nearby in its row or column, it stops, gives a warning and fires a laser. Get out of its line of fire before it shoots.",
		"ENC_TURRET_FACTS": "It doesn't correct its aim: move in time and it misses.\nWalls, doors and closed bars stop its laser.",
		"ENC_PLANTER_NAME": "Planter",
		"ENC_PLANTER_DESC": "It wanders around ignoring you and cracks the floor as it goes. Cracked tiles cave in after a few seconds: if you fall into the pit, the cube dies. If it touches you, the cube explodes.",
		"ENC_PLANTER_FACTS": "Pits close on their own after a while.",
		"ENC_PLANT_NAME": "Carnivorous plant",
		"ENC_PLANT_DESC": "It doesn't move, but it bites anyone passing by. It marks in red the tile it's about to bite: turn in time and it gets stuck in the floor. Then bump into its head to destroy it.",
		"ENC_PLANT_FACTS": "The sprouts on the floor mark how far it reaches.\nIt breaks free quickly: don't take long.\nA dash or a stomp destroys it at any time.",
		"ENC_CHARGER_NAME": "The Charger",
		"ENC_CHARGER_DESC": "It charges in a straight line along the lane it marks in red. Make it crash into a spiked column and bump into it head-on while it's stunned. It takes five hits.",
		"ENC_CHARGER_FACTS": "It only charges when you're in its row or column.\nCrashing into a wall doesn't stun it enough for you to hit it.\nIt also attacks if you pass next to it: avoid the tile it marks.\nA stomp interrupts its charge before it starts.",
		"ENC_YETI_NAME": "The Yeti",
		"ENC_YETI_DESC": "It throws snowballs at the tiles that turn red. Each one leaves an ice block: bump into it head-on to slide it into the Yeti and knock it down. It takes six hits.",
		"ENC_YETI_FACTS": "It aims at where you'll be if you don't turn: turn once and it misses.\nAfter each volley it rests in line with the last block: that's your chance.\nYou bounce back when you hit a block: mind the void behind you.",
		"ENC_DEVOURER_NAME": "The Devourer",
		"ENC_DEVOURER_DESC": "Bump into a tree, or stomp next to it, to make a fruit fall. While the Devourer eats it, bump into it to hurt it. It takes six hits.",
		"ENC_DEVOURER_FACTS": "It marks the tiles in red before attacking: get off them.\nWhere it bites, the floor caves in for a while.\nIts own stomps can make fruit fall too.\nDon't step on the fruit: you'd squash it.",
		"ENC_CONDOR_NAME": "The Storm Condor",
		"ENC_CONDOR_DESC": "It attacks from the air on the tiles that turn red. When it lands on a crag, wait until it looks outwards and bump head-on into the crag to hurt it. It takes seven hits.",
		"ENC_CONDOR_FACTS": "If it sees you coming, it flies off to another crag.\nA stomp next to its crag hurts it too.\nFrom the third hit, lightning strikes the blue tiles and opens a hole.",
		"ENC_WORM_NAME": "The Sandworm",
		"ENC_WORM_DESC": "It moves under the floor and leaps at the tile that turns red. Dodge it and it gets stuck: bump into its tail head-on before it hides it. It takes seven hits.",
		"ENC_WORM_FACTS": "It aims at where you'll be if you don't turn: turn once and it misses.\nIt only hurts when it lands.\nAs it takes damage it leaps several times in a row and only gets stuck on the last one.\nThe floor caves in for a while where it lands.",
		"ENC_JAILER_NAME": "The Jailer",
		"ENC_JAILER_DESC": "He can only be hurt in the light. Light a wall torch to lure him and dodge the ball he throws at the red tile. If he misses next to a lit wall torch, he's dazzled: bump into him head-on. He takes six hits.",
		"ENC_JAILER_FACTS": "Your own torch doesn't dazzle him: only wall torches do.\nWhere the ball lands, the floor caves in for a few seconds.\nIf you pass right next to him, he attacks with his sword.\nWith each hit he puts out every wall torch.",

		"ENC_HYDRA_NAME": "The Hydra",
		"ENC_HYDRA_DESC": "Its heads bite the tile that turns red. A head that misses gets stuck: bump into it head-on to destroy it. When none are left, the core in the middle opens for a few seconds: hit it. It takes five hits.",
		"ENC_HYDRA_FACTS": "Destroying heads doesn't hurt it: only hits to the core do.\nWhen the core is hit or closes, new heads come out.",
		"ENC_SENTINEL_NAME": "Sentinel",
		"ENC_SENTINEL_DESC": "It detects you from farther away than the chaser and follows you along the shortest path. If it touches you, the cube explodes.",
		"ENC_SENTINEL_FACTS": "It's very hard to shake off: destroy it with a dash or a stomp.\nIt drops no coins.",
		"ENC_SHARD_NAME": "Shard",
		"ENC_SHARD_DESC": "It doesn't chase you, but it changes direction without warning. If it touches you, the cube explodes.",
		"ENC_SHARD_FACTS": "A dash or a stomp destroys it.\nIt drops no coins.",
		"ENC_RAM_NAME": "Ram",
		"ENC_RAM_DESC": "If it sees you in its row or column, it marks a lane and charges. Step aside so it crashes and gets stuck; then bump into it head-on to destroy it.",
		"ENC_RAM_FACTS": "Once the lane is marked, it no longer changes direction.\nIt breaks free quickly: don't take long.\nA dash or a stomp destroys it at any time.",
		"ENC_ORIGIN_NAME": "The Origin",
		"ENC_ORIGIN_DESC": "You can't reach it: break the four energy towers that hold it up by bumping into each one three times. Meanwhile, it fires a beam at the tile that turns red and drops enemies.",
		"ENC_ORIGIN_FACTS": "The beam aims at where you'll be if you don't turn: turn once and it misses.\nThe cables of light lead to the towers that are left.\nAfter each hit, the tower shields itself for a few seconds: use that time to go for another one.\nIf you die, broken towers stay broken.\nOnce it falls, approach it from the front.",
		"ENC_FIRST_CUBE_NAME": "The First Cube",
		"ENC_FIRST_CUBE_DESC": "It leaps onto the tiles that turn red and gets stuck when it lands: bump into it head-on from any side. When broken it splits into smaller cubes, and you have to destroy them all. It takes fifteen hits in all.",
		"ENC_FIRST_CUBE_FACTS": "Red light: it's about to attack. Yellow light: you can hit it.\nThe small ones also charge in a straight line and get stuck at the end.\nIf you die, the hits you've already landed still count.\nOnce you beat it, run: the green lights mark the way out.",

		"ENC_TURN_NAME": "Turn",
		"ENC_TURN_DESC": "The cube moves on its own. Tap the left or right half of the screen to make it turn that way when it reaches the next tile.",
		"ENC_TURN_FACTS": "You can tap ahead of time.\nIf you ask for a turn into a wall, it's ignored and the cube keeps going straight.\nYou can't turn on the starting tile.\nBounces don't count towards the turns star.",

		"ENC_REVERSE_NAME": "Turn around",
		"ENC_REVERSE_DESC": "Tap both sides of the screen at once and the cube will turn around at the next tile.",
		"ENC_REVERSE_FACTS": "It counts as two turns for the turns star.\nIt doesn't use strength.\nIt makes you lose the speed power-up.",

		"ENC_DASH_NAME": "Dash",
		"ENC_DASH_DESC": "Swipe up and the cube will lunge to the tile ahead. It destroys any enemy there, smashes a cracked wall in one go and opens chests.",
		"ENC_DASH_FACTS": "It uses up all your strength.\nThe cube is invulnerable while dashing.\nIt won't save you from the void: if there's void ahead, the cube falls.",

		"ENC_STOMP_NAME": "Stomp",
		"ENC_STOMP_DESC": "Swipe down and the cube will stomp on its tile. It destroys nearby enemies and opens any chests it reaches.",
		"ENC_STOMP_FACTS": "Walls don't stop the shockwave.\nIt takes two hits off any cracked walls it reaches.\nIt uses up all your strength.\nThe cube is invulnerable while jumping.\nYou can upgrade it in shops to reach farther.",
		"ENC_IMMUNITY_NAME": "Immunity",
		"ENC_IMMUNITY_DESC": "Swipe left or right and nothing can destroy the cube for a few seconds: no enemies, spikes, lasers or bombs. It kicks in right away.",
		"ENC_IMMUNITY_FACTS": "It won't save you from falling into the void.\nIt uses up all your strength, which doesn't refill until immunity ends.\nThe strength bar shows the time left.",

		"ENC_GOLDEN_CUBE_NAME": "Golden cube",
		"ENC_GOLDEN_CUBE_DESC": "There's one in every level. Grab it before reaching the goal to earn one of the three stars.",
		"ENC_GOLDEN_CUBE_FACTS": "It's usually off the shortest path.\nThe turns star limit already allows for the detour to get it.",

		"ENC_KEY_NAME": "Key",
		"ENC_KEY_DESC": "It opens the door of the same colour. Roll over it to pick it up.",
		"ENC_KEY_FACTS": "You can only carry one at a time: the others stay on the map.\nIf the cube dies, it keeps the key.",

		"ENC_SPEED_NAME": "Speed",
		"ENC_SPEED_DESC": "It makes the cube faster. You can pick up several to go even faster.",
		"ENC_SPEED_FACTS": "It has no time limit and you don't lose it by bouncing.\nYou lose it when you turn around or die.",

		"ENC_TORCH_NAME": "Torch",
		"ENC_TORCH_DESC": "It lights up the area around you and can light wall torches: bump head-on into an unlit one. Roll over it to pick it up.",
		"ENC_TORCH_FACTS": "It can light three wall torches, and it shines less each time.\nPicking up another one swaps your spent torch for a fresh one.\nIt comes back in its place after a few seconds.",

		"ENC_DOOR_NAME": "Door",
		"ENC_DOOR_DESC": "It blocks the way like a wall. To open it, bump into it head-on while carrying the key of the same colour.",
		"ENC_DOOR_FACTS": "Enemies can't pass through it either.",

		"ENC_BREAKABLE_NAME": "Cracked wall",
		"ENC_BREAKABLE_DESC": "It breaks after several head-on hits and clears the way.",
		"ENC_BREAKABLE_FACTS": "The more cracks it has, the fewer hits it has left.\nThe dash smashes it in one go and the stomp takes two hits off.",

		"ENC_BARS_NAME": "Bars and buttons",
		"ENC_BARS_DESC": "Bars block the way. They open and close when you bump head-on into their button.",
		"ENC_BARS_FACTS": "One button can open some bars and close others at the same time.\nThey also stop enemies: use them to trap them.",

		"ENC_VOID_NAME": "Void",
		"ENC_VOID_DESC": "The cube doesn't bounce at the edge: if it rolls into the void, it falls and dies.",
		"ENC_VOID_FACTS": "You fall even when you're invulnerable.\nTurns towards the void aren't ignored: watch where you turn!",

		"ENC_BRIDGE_NAME": "Hanging bridge",
		"ENC_BRIDGE_DESC": "It wears out every time you cross. When one plank gives way, the whole bridge falls.",
		"ENC_BRIDGE_FACTS": "Each plank survives four crossings.\nDon't stomp on it: it falls at once, with you on it.\nEnemies don't cross them.",

		"ENC_TELEPORT_NAME": "Teleporter",
		"ENC_TELEPORT_DESC": "Those of the same colour are linked: the cube goes in through one and comes out of the other with the same heading.",
		"ENC_TELEPORT_FACTS": "Enemies can't use them: they're a good way to escape.",

		"ENC_SPIKES_NAME": "Spikes",
		"ENC_SPIKES_DESC": "They shoot out of the floor every few seconds and hide again right away. They're only dangerous while they're out.",
		"ENC_SPIKES_FACTS": "The plate trembles just before they come out: turn or turn around.",

		"ENC_GEYSER_NAME": "Geyser",
		"ENC_GEYSER_DESC": "It blows every few seconds. If you roll in while it's blowing, the cube flies up and lands three tiles further on, over whatever is in between. When calm, it's just floor.",
		"ENC_GEYSER_FACTS": "It bubbles just before blowing.\nCheck where you'll land: the jump can carry you over the void or drop you into it.\nIf you hit a wall, you fall back onto the geyser facing the other way.",

		"ENC_CRUMBLE_NAME": "Crumbling rock",
		"ENC_CRUMBLE_DESC": "It holds the cube, but sinks as soon as the cube rolls off. It comes back after a few seconds.",
		"ENC_CRUMBLE_FACTS": "Watch out for dead ends: if you bounce straight back, the rock will be gone.",

		"ENC_ROCKFALL_NAME": "Rockfall",
		"ENC_ROCKFALL_DESC": "Every few seconds a rock falls on these tiles. If it catches you underneath, the cube explodes.",
		"ENC_ROCKFALL_FACTS": "A shadow warns you just before each fall.\nThey always fall at the same pace: wait, then cross.",

		"ENC_LASER_NAME": "Laser cannon",
		"ENC_LASER_DESC": "Every few seconds it fires a laser in a straight line. If it hits you, the cube explodes.",
		"ENC_LASER_FACTS": "It blinks and beeps just before firing.\nWalls, doors, closed bars and enemies stop the laser.",

		"ENC_MORTAR_NAME": "Bomb cannon",
		"ENC_MORTAR_DESC": "If you're in range, it lobs bombs into your path. They explode after a few seconds: get off the red tiles before they go off.",
		"ENC_MORTAR_FACTS": "The cube can push the bombs.\nThey don't hurt enemies.",

		"ENC_WALL_TORCH_NAME": "Wall torch",
		"ENC_WALL_TORCH_DESC": "It lights up the corridor. To light it, bump into it head-on while carrying a torch.",
		"ENC_WALL_TORCH_FACTS": "Once lit, only the Jailer puts it out.",
	},
}
