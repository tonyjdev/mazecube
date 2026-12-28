class_name EncyclopediaTexts
extends RefCounted
## Textos de la enciclopedia en cada idioma (ver EncyclopediaData). Se
## registran junto con los de Translations.
##
## Por cada página: ENC_<ID>_NAME (nombre), ENC_<ID>_DESC (descripción) y
## ENC_<ID>_FACTS (curiosidades, una por línea; si no hay, no se pone la
## clave y la página sale sin ese apartado).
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
		"ENC_CHASER_DESC": "Deambula por los pasillos en busca de cubos a los que cazar. No dejes que te alcance.",
		"ENC_CHASER_FACTS": "No te detecta a través de las paredes.\nSi te alejas lo suficiente, te pierde la pista.",

		"ENC_PATROLLER_NAME": "Patrulla",
		"ENC_PATROLLER_DESC": "No te persigue, pero siempre recorre la misma ruta establecida.",
		"ENC_PATROLLER_FACTS": "Su ritmo y velocidad no cambian.\nTiene la capacidad de reaparecer en solo unos segundos.",

		"ENC_BLOCKER_NAME": "Bloqueador",
		"ENC_BLOCKER_DESC": "Su objetivo es cortarte el paso siempre que pueda. No te acerques mucho, que puede pinchar.",
		"ENC_BLOCKER_FACTS": "Es más lento de lo habitual.\nTocarlo no te mata, pero sus pinchos sí.",
		"ENC_TURRET_NAME": "Torreta",
		"ENC_TURRET_DESC": "Si te ve cerca te disparará un láser. Evita su línea de tiro.",
		"ENC_TURRET_FACTS": "Se le engaña fácilmente, aprovéchalo.",
		"ENC_PLANTER_NAME": "Pisoteador",
		"ENC_PLANTER_DESC": "Dejan agujeros en el suelo tras su paso. Ten cuidado y no caigas en ellos.",
		"ENC_PLANTER_FACTS": "Ni siquiera sabe que existes.",
		"ENC_PLANT_NAME": "Planta carnívora",
		"ENC_PLANT_DESC": "Su radio de acción es limitado, pero sus mordeduras son mortales.",
		"ENC_PLANT_FACTS": "Aprovecha mientras muerde el suelo para atacarle.",
		"ENC_CHARGER_NAME": "Embestida",
		"ENC_CHARGER_DESC": "Te hará una embestida si te cruzas en su camino, así que anda con cuidado.",
		"ENC_CHARGER_FACTS": "El Pisotón detiene su embestida.",
		"ENC_YETI_NAME": "Yeti",
		"ENC_YETI_DESC": "Su forma de atacar es lanzarte bolas de nieve. Estas dejan bloques de hielo que puedes usar para contraatacar.",
		"ENC_DEVOURER_NAME": "Devorador",
		"ENC_DEVOURER_DESC": "Las frutas son su perdición. Dale de comer y podrás vencerle.",
		"ENC_DEVOURER_FACTS": "No pises la fruta, la aplastarás.",
		"ENC_CONDOR_NAME": "Cóndor",
		"ENC_CONDOR_DESC": "No le gusta que nadie invada su hogar, por lo que no dudará en atacarte.",
		"ENC_CONDOR_FACTS": "A veces se distrae con el paisaje.",
		"ENC_WORM_NAME": "Gusano de arena",
		"ENC_WORM_DESC": "Se mueve bajo tierra y solo sale para atacar, aunque a veces se queda atascado en la arena.",
		"ENC_WORM_FACTS": "Deja agujeros en el suelo allá donde ataca.",
		"ENC_JAILER_NAME": "Carcelero",
		"ENC_JAILER_DESC": "Vive en la oscuridad, por lo que la luz le deja aturdido.",
		"ENC_JAILER_FACTS": "Tu antorcha no lo deslumbra, solo los hacheros.",

		"ENC_HYDRA_NAME": "Hidra",
		"ENC_HYDRA_DESC": "Un ser artificial y agresivo, alimentado con la energía que genera el núcleo central.",
		"ENC_HYDRA_FACTS": "Ataca a las cabezas para dejar expuesta su fuente de energía.",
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
		"ENC_TURN_FACTS": "Haz el giro con antelación.",

		"ENC_REVERSE_NAME": "Media vuelta",
		"ENC_REVERSE_DESC": "Toca los dos lados de la pantalla a la vez y el cubo dará media vuelta en la siguiente casilla.",
		"ENC_REVERSE_FACTS": "Te quita el power up de velocidad.\nCuenta como dos giros.",

		"ENC_DASH_NAME": "Dash",
		"ENC_DASH_DESC": "Desliza el dedo hacia arriba y el cubo se lanzará a la casilla de delante. Destruye al enemigo que esté allí, rompe de una vez un muro agrietado y abre los cofres.",
		"ENC_DASH_FACTS": "Gasta toda la fuerza.\nDurante el dash el cubo es invulnerable.",

		"ENC_STOMP_NAME": "Pisotón",
		"ENC_STOMP_DESC": "Desliza el dedo hacia abajo y el cubo dará un pisotón en su casilla. Destruye a los enemigos cercanos y abre los cofres que alcance.",
		"ENC_STOMP_FACTS": "Las paredes no frenan la onda.\nQuita dos golpes a los muros agrietados que alcance.\nGasta toda la fuerza.\nEl cubo es invulnerable mientras salta.\nSe puede mejorar en las tiendas para que llegue más lejos.",
		"ENC_IMMUNITY_NAME": "Inmunidad",
		"ENC_IMMUNITY_DESC": "Desliza el dedo hacia la izquierda o la derecha y nada podrá destruir el cubo durante unos segundos: ni enemigos, ni pinchos, ni láseres, ni bombas. Se activa al momento.",
		"ENC_IMMUNITY_FACTS": "No te salva de caer al vacío.\nGasta toda la fuerza, que no se recarga hasta que se acaba la inmunidad.\nLa barra de fuerza muestra el tiempo que queda.",

		"ENC_GOLDEN_CUBE_NAME": "Cubito dorado",
		"ENC_GOLDEN_CUBE_DESC": "Hay uno en cada nivel. Cógelo antes de llegar a la meta para ganar una de las tres estrellas.",
		"ENC_GOLDEN_CUBE_FACTS": "Suele estar apartado del camino más corto.",

		"ENC_KEY_NAME": "Llave",
		"ENC_KEY_DESC": "Abre la puerta de su mismo color.",
		"ENC_KEY_FACTS": "Solo puedes llevar una llave a la vez.\nSi el cubo muere, conserva la llave.",

		"ENC_SPEED_NAME": "Velocidad",
		"ENC_SPEED_DESC": "Aumenta la velocidad del cubo. Puedes coger varios para ir aún más rápido.",
		"ENC_SPEED_FACTS": "No tiene límite de tiempo.\nLo pierdes al dar media vuelta o al morir.",

		"ENC_TORCH_NAME": "Antorcha",
		"ENC_TORCH_DESC": "Alumbra a tu alrededor y sirve para encender hacheros: choca de frente con uno que esté apagado.",
		"ENC_TORCH_FACTS": "Da para encender tres hacheros, y cada vez alumbra menos.\nSi coges otra, cambias la gastada por una nueva.\nVuelve a salir en su sitio a los pocos segundos.",

		"ENC_DOOR_NAME": "Puerta",
		"ENC_DOOR_DESC": "Corta el paso como una pared. Para abrirla, choca de frente con ella llevando la llave de su mismo color.",

		"ENC_BREAKABLE_NAME": "Muro agrietado",
		"ENC_BREAKABLE_DESC": "Se rompe tras varios choques de frente y deja el paso libre.",
		"ENC_BREAKABLE_FACTS": "Cuantas más grietas tiene, menos golpes le quedan.\nEl dash lo rompe de una vez y el pisotón le quita dos golpes.",

		"ENC_BARS_NAME": "Barrotes y botones",
		"ENC_BARS_DESC": "Los barrotes cierran el paso. Se abren y se cierran chocando de frente con su botón.",
		"ENC_BARS_FACTS": "Un botón puede abrir unos barrotes y cerrar otros a la vez.",

		"ENC_VOID_NAME": "Vacío",
		"ENC_VOID_DESC": "No hay nada que te salve. Si caes, mueres.",

		"ENC_BRIDGE_NAME": "Puente colgante",
		"ENC_BRIDGE_DESC": "Se deteriora cada vez que pasas. Cuando una tabla cede, se cae el puente entero.",
		"ENC_BRIDGE_FACTS": "Cada tabla aguanta cuatro pasadas.\nNo hagas un pisotón encima: se cae al momento, contigo.\nLos enemigos no los cruzan.",

		"ENC_TELEPORT_NAME": "Teletransporte",
		"ENC_TELEPORT_DESC": "Los del mismo color están conectados: el cubo entra por uno y sale por el otro con el mismo rumbo.",
		"ENC_TELEPORT_FACTS": "Los enemigos no pueden usarlos: son una buena forma de escapar.",

		"ENC_SPIKES_NAME": "Pinchos",
		"ENC_SPIKES_DESC": "Salen del suelo cada pocos segundos y se esconden enseguida. Solo son peligrosos mientras están fuera.",

		"ENC_GEYSER_NAME": "Géiser",
		"ENC_GEYSER_DESC": "Sopla cada pocos segundos. Si entras mientras sopla, el cubo sale volando y cae tres casillas más allá, por encima de lo que haya. En calma es suelo normal.",
		"ENC_GEYSER_FACTS": "Mira dónde vas a caer: el salto puede salvarte del vacío o tirarte a él.",

		"ENC_CRUMBLE_NAME": "Suelo inestable",
		"ENC_CRUMBLE_DESC": "El suelo es frágil y se cae a tu paso. Cuidado dónde pisas.",

		"ENC_ROCKFALL_NAME": "Desprendimiento",
		"ENC_ROCKFALL_DESC": "Los desprendimientos son habituales en las montañas. Las rocas caen y destruyen lo que encuentran a su paso.",
		"ENC_ROCKFALL_FACTS": "Su sombra advierte del peligro.",

		"ENC_LASER_NAME": "Cañón láser",
		"ENC_LASER_DESC": "Dispara un láser letal en línea recta. Aprovecha mientras está en calma.",

		"ENC_MORTAR_NAME": "Cañón de bombas",
		"ENC_MORTAR_DESC": "Lanza bombas para evitar que avances. Sal de su onda expansiva.",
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
		"ENC_CHASER_DESC": "It wanders the corridors looking for cubes to hunt. Don't let it catch you.",
		"ENC_CHASER_FACTS": "It can't detect you through walls.\nGet far enough away and it loses track of you.",

		"ENC_PATROLLER_NAME": "Patrol",
		"ENC_PATROLLER_DESC": "It won't chase you, but it always follows the same set route.",
		"ENC_PATROLLER_FACTS": "Its rhythm and speed never change.\nIt can reappear in just a few seconds.",

		"ENC_BLOCKER_NAME": "Blocker",
		"ENC_BLOCKER_DESC": "Its goal is to cut you off whenever it can. Don't get too close: it can be prickly.",
		"ENC_BLOCKER_FACTS": "It's slower than usual.\nTouching it won't kill you, but its spikes will.",
		"ENC_TURRET_NAME": "Turret",
		"ENC_TURRET_DESC": "If it sees you nearby, it will fire a laser at you. Stay out of its line of fire.",
		"ENC_TURRET_FACTS": "It's easily fooled: take advantage of it.",
		"ENC_PLANTER_NAME": "Trampler",
		"ENC_PLANTER_DESC": "They leave holes in the floor behind them. Be careful not to fall in.",
		"ENC_PLANTER_FACTS": "It doesn't even know you exist.",
		"ENC_PLANT_NAME": "Carnivorous plant",
		"ENC_PLANT_DESC": "Its reach is limited, but its bites are deadly.",
		"ENC_PLANT_FACTS": "Attack it while it's biting the floor.",
		"ENC_CHARGER_NAME": "Charger",
		"ENC_CHARGER_DESC": "It will charge at you if you cross its path, so watch your step.",
		"ENC_CHARGER_FACTS": "The Stomp stops its charge.",
		"ENC_YETI_NAME": "Yeti",
		"ENC_YETI_DESC": "It attacks by throwing snowballs at you. They leave ice blocks that you can use to fight back.",
		"ENC_DEVOURER_NAME": "Devourer",
		"ENC_DEVOURER_DESC": "Fruit is its downfall. Feed it and you'll be able to beat it.",
		"ENC_DEVOURER_FACTS": "Don't step on the fruit: you'll squash it.",
		"ENC_CONDOR_NAME": "Condor",
		"ENC_CONDOR_DESC": "It doesn't like anyone invading its home, so it won't hesitate to attack you.",
		"ENC_CONDOR_FACTS": "Sometimes it gets distracted by the view.",
		"ENC_WORM_NAME": "Sandworm",
		"ENC_WORM_DESC": "It moves underground and only comes out to attack, though sometimes it gets stuck in the sand.",
		"ENC_WORM_FACTS": "It leaves holes in the floor wherever it attacks.",
		"ENC_JAILER_NAME": "Jailer",
		"ENC_JAILER_DESC": "He lives in the dark, so light leaves him stunned.",
		"ENC_JAILER_FACTS": "Your own torch doesn't dazzle him: only wall torches do.",

		"ENC_HYDRA_NAME": "Hydra",
		"ENC_HYDRA_DESC": "An aggressive artificial being, powered by the energy its central core generates.",
		"ENC_HYDRA_FACTS": "Attack the heads to expose its power source.",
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
		"ENC_TURN_FACTS": "Make your turn ahead of time.",

		"ENC_REVERSE_NAME": "Turn around",
		"ENC_REVERSE_DESC": "Tap both sides of the screen at once and the cube will turn around at the next tile.",
		"ENC_REVERSE_FACTS": "It makes you lose the speed power-up.\nIt counts as two turns.",

		"ENC_DASH_NAME": "Dash",
		"ENC_DASH_DESC": "Swipe up and the cube will lunge to the tile ahead. It destroys any enemy there, smashes a cracked wall in one go and opens chests.",
		"ENC_DASH_FACTS": "It uses up all your strength.\nThe cube is invulnerable while dashing.",

		"ENC_STOMP_NAME": "Stomp",
		"ENC_STOMP_DESC": "Swipe down and the cube will stomp on its tile. It destroys nearby enemies and opens any chests it reaches.",
		"ENC_STOMP_FACTS": "Walls don't stop the shockwave.\nIt takes two hits off any cracked walls it reaches.\nIt uses up all your strength.\nThe cube is invulnerable while jumping.\nYou can upgrade it in shops to reach farther.",
		"ENC_IMMUNITY_NAME": "Immunity",
		"ENC_IMMUNITY_DESC": "Swipe left or right and nothing can destroy the cube for a few seconds: no enemies, spikes, lasers or bombs. It kicks in right away.",
		"ENC_IMMUNITY_FACTS": "It won't save you from falling into the void.\nIt uses up all your strength, which doesn't refill until immunity ends.\nThe strength bar shows the time left.",

		"ENC_GOLDEN_CUBE_NAME": "Golden cube",
		"ENC_GOLDEN_CUBE_DESC": "There's one in every level. Grab it before reaching the goal to earn one of the three stars.",
		"ENC_GOLDEN_CUBE_FACTS": "It's usually off the shortest path.",

		"ENC_KEY_NAME": "Key",
		"ENC_KEY_DESC": "It opens the door of the same colour.",
		"ENC_KEY_FACTS": "You can only carry one key at a time.\nIf the cube dies, it keeps the key.",

		"ENC_SPEED_NAME": "Speed",
		"ENC_SPEED_DESC": "It makes the cube faster. You can pick up several to go even faster.",
		"ENC_SPEED_FACTS": "It has no time limit.\nYou lose it when you turn around or die.",

		"ENC_TORCH_NAME": "Torch",
		"ENC_TORCH_DESC": "It lights up the area around you and can light wall torches: bump head-on into an unlit one.",
		"ENC_TORCH_FACTS": "It can light three wall torches, and it shines less each time.\nPicking up another one swaps your spent torch for a fresh one.\nIt comes back in its place after a few seconds.",

		"ENC_DOOR_NAME": "Door",
		"ENC_DOOR_DESC": "It blocks the way like a wall. To open it, bump into it head-on while carrying the key of the same colour.",

		"ENC_BREAKABLE_NAME": "Cracked wall",
		"ENC_BREAKABLE_DESC": "It breaks after several head-on hits and clears the way.",
		"ENC_BREAKABLE_FACTS": "The more cracks it has, the fewer hits it has left.\nThe dash smashes it in one go and the stomp takes two hits off.",

		"ENC_BARS_NAME": "Bars and buttons",
		"ENC_BARS_DESC": "Bars block the way. They open and close when you bump head-on into their button.",
		"ENC_BARS_FACTS": "One button can open some bars and close others at the same time.",

		"ENC_VOID_NAME": "Void",
		"ENC_VOID_DESC": "Nothing can save you. If you fall, you die.",

		"ENC_BRIDGE_NAME": "Hanging bridge",
		"ENC_BRIDGE_DESC": "It wears out every time you cross. When one plank gives way, the whole bridge falls.",
		"ENC_BRIDGE_FACTS": "Each plank survives four crossings.\nDon't stomp on it: it falls at once, with you on it.\nEnemies don't cross them.",

		"ENC_TELEPORT_NAME": "Teleporter",
		"ENC_TELEPORT_DESC": "Those of the same colour are linked: the cube goes in through one and comes out of the other with the same heading.",
		"ENC_TELEPORT_FACTS": "Enemies can't use them: they're a good way to escape.",

		"ENC_SPIKES_NAME": "Spikes",
		"ENC_SPIKES_DESC": "They shoot out of the floor every few seconds and hide again right away. They're only dangerous while they're out.",

		"ENC_GEYSER_NAME": "Geyser",
		"ENC_GEYSER_DESC": "It blows every few seconds. If you roll in while it's blowing, the cube flies up and lands three tiles further on, over whatever is in between. When calm, it's just floor.",
		"ENC_GEYSER_FACTS": "Check where you'll land: the jump can carry you over the void or drop you into it.",

		"ENC_CRUMBLE_NAME": "Unstable floor",
		"ENC_CRUMBLE_DESC": "The floor is fragile and falls away as you pass. Watch your step.",

		"ENC_ROCKFALL_NAME": "Rockfall",
		"ENC_ROCKFALL_DESC": "Rockfalls are common in the mountains. The rocks fall and destroy whatever is in their way.",
		"ENC_ROCKFALL_FACTS": "Their shadow warns of the danger.",

		"ENC_LASER_NAME": "Laser cannon",
		"ENC_LASER_DESC": "It fires a deadly laser in a straight line. Make your move while it's quiet.",

		"ENC_MORTAR_NAME": "Bomb cannon",
		"ENC_MORTAR_DESC": "It lobs bombs to stop you from advancing. Get out of the blast.",
		"ENC_MORTAR_FACTS": "The cube can push the bombs.\nThey don't hurt enemies.",

		"ENC_WALL_TORCH_NAME": "Wall torch",
		"ENC_WALL_TORCH_DESC": "It lights up the corridor. To light it, bump into it head-on while carrying a torch.",
		"ENC_WALL_TORCH_FACTS": "Once lit, only the Jailer puts it out.",
	},
}
