# El Origen — Jefe final (nivel 200)

> **Estado** (2026-12-18): montado en el **nivel 200** («El núcleo»), exterior e interior seguidos. También sueltos en sus arenas de
> pruebas: `origen` (**F5**) y `origen_dentro` (**F3**). El interior está aprobado.

## Idea

La estructura que flota en lo alto del mapa de niveles (`ui/level_select/map.png`): una corona de cubos negros con brazos que
lanza un rayo al suelo. Es el origen de todo: por el rayo llegan los enemigos. Unas **torres de energía** la mantienen en el aire.
Al romperlas todas cae a la superficie y se abre una entrada junto al suelo. Dentro está el último nivel, que no sale en el mapa.

Decidido por el usuario (2026-12-18):
- Al principio solo se ve la base, por donde sale el rayo. Baja con cada golpe y asoma otra parte.
- Suelta oleadas: uno o varios enemigos seguidos, no todos a la vez.
- Mapa abierto y grande, con muros y zonas separadas por pasos estrechos. El jefe sigue al cubo a todas, con retraso.
- Los enemigos son versiones de otros ya vistos, con el aspecto de La Hidra y baratos de dibujar.
- De los enemigos se libra uno con las **habilidades** (dash, pisotón...): no se van solos.

## Exterior (`OriginBoss`, `OriginTower`)

```text
Dormido → Sigue al cubo → Aviso → Rayo → Suelta enemigos → Sigue al cubo
                          (última torre rota) → Cae en el pedestal → (el cubo se acerca) → Acople → Entrada abierta
```

- **Vidas = torres** (4). Cada una aguanta 3 choques de frente (también vale un dash o un
  pisotón). Tras cada golpe se protege 6 s con un escudo azul, que baja según se acaba: hay que seguir moviéndose. Un cable de luz las une al jefe
  y dice dónde están.
- **Rayo:** la casilla donde estará el cubo si no gira se pone roja. Mata 0,45 s, solo en esa casilla. Nunca cae si no se puede
  esquivar con un giro (`Enemy._can_dodge`). Después queda un rayo fino, inofensivo, por el que bajan los enemigos.
- **Descargas de las torres** (pedido por el usuario, 2026-12-28): con el cubo a menos de 7 casillas, cada torre en pie lanza
  rayos quebrados desde su centro (`ArcBolt`, como los del Cóndor pero a ras de suelo), rectos y en diagonal, de 4 casillas como
  mucho y sin atravesar muros. Uno va siempre hacia el lado del cubo. Las casillas se ponen rojas antes; matan 0,4 s. Solo si se
  pueden esquivar con un giro. Golpear la torre corta la descarga; el escudo no la impide.
- Los enemigos no hacen daño mientras bajan, y esperan si el cubo está cerca.
- Es más lento que el cubo, pero acelera si lleva tiempo sin alcanzarlo.
- Si tapa al cubo, se vuelve transparente.
- Al morir el cubo, los enemigos revientan y el jefe espera. Las torres rotas no vuelven.

| Torres rotas | 0 | 1 | 2 | 3 |
|---|---|---|---|---|
| Aviso | 1,6 s | 1,5 s | 1,4 s | 1,3 s |
| Descanso | 2,2 s | 1,9 s | 1,6 s | 1,3 s |
| Enemigos por rayo, como mucho | 3 | 3 | 4 | 5 |
| Enemigos a la vez, como mucho | 4 | 5 | 6 | 7 |
| Tipos | centinela | + fragmento | + ariete | todos |
| Descarga: aviso | 1,6 s | 1,5 s | 1,4 s | 1,3 s |
| Descarga: rayos | 2 | 3 | 3 | 4 |
| Descarga: descanso | 4-6 s | 3,5-5,5 s | 3-5 s | 2,5-4,5 s |

### Acople (`OriginSpire`)

Pedido por el usuario (2026-12-18), que se imaginaba al jefe más alto. Caído, espera a que el cubo se acerque por delante (6
casillas). Entonces baja en 5,5 s una estructura enorme (18 casillas de alto; pidió el doble de la primera, que medía 9), encaja y 1,4 s después se abre la entrada. La cámara se inclina y se
aleja para enseñarla (`Level.tall_focus`) y tiembla levemente de principio a fin (`Level.rumbling`). Sus seis luces se encienden
y se apagan despacio, cada una a su aire. 1140 triángulos, 7 dibujos.

Sin tienda: el usuario prefiere que quien la necesite vuelva a niveles anteriores.

### Enemigos (no sueltan monedas)

- **Centinela** (perseguidor): cubo negro con visor; azul cuando busca, rojo cuando persigue. Ve desde más lejos.
- **Fragmento** (patrullero): los octaedros que flotan en la imagen. Va recto y cambia de rumbo al chocar.
- **Ariete** (Embestidor pequeño): avisa marcando el carril, embiste y queda clavado en el muro, amarillo. Entonces se le puede
  reventar también chocando de frente.

Cada uno es **una malla de menos de 150 triángulos**, compartida, sin texturas ni luces reales (`BlockMesh`).

### Rendimiento en el móvil (2026-12-19)

De 50 a 57-58 fps en el combate (Redmi Note 11S, 3D al 75 %). Dos causas, medidas con la vista congelada (`final frozen` en el
banco de pruebas), de 25,1 a 19,3 ms por fotograma con el 3D al 100 %:
- El jefe **transparente**: ahora se pinta sin iluminar mientras tapa al cubo (2,8 ms).
- Los **reflejos del cielo** en los bloques: el nivel lleva `"sky_reflections": false` y una luz ambiente algo más fuerte (2,5 ms).

## Interior

Pedido por el usuario (2026-12-18). En la arena del exterior, la entrada hace de meta.

- Caótico y oscuro, con puntos de luz en las zonas estratégicas.
- Mapa alargado: oleadas de enemigos según se avanza, hasta un puente.
- Pasado el puente se cierra una puerta detrás y llega el último jefe: [El Primer Cubo](jefe_primer_cubo.md), con huida final.

Hecho (`OriginInterior`, campo `"interior"` del nivel; mapa de 102×22):

```text
Zona 1 → inicio → Zona 2 → inicio → Zona 3 → plataforma (inicio) → puente → puerta e inicio → El Primer Cubo
Huida: sala → puerta → puente → plataforma → barrotes que abre su derrota → pasillos → meta
```

- **Oscuridad:** la luz va en el color de los vértices del terreno (`Level._shade_at`): no hay luces reales y no cuesta nada al
  pintar. Los focos marcan entradas, salidas y obstáculos. Los enemigos brillan.
- **Oleadas:** 2, 3 y 3 (9, 13 y 18 enemigos), que caen del techo según se avanza, o cada 9 s si uno se entretiene. Siempre por
  delante del cubo, en el camino que le queda hasta la sala, a 5 casillas o más. 9 enemigos a la vez como mucho: si hacen falta
  más, desaparecen los que se han quedado atrás. El doble que al principio y por delante, pedido por el usuario (2026-12-28):
  caían alrededor del cubo y casi todos quedaban atrás. No salen de su zona ni pisan junto a sus entradas: los pasillos son un respiro.
- **Muerte:** la zona empieza de nuevo. Las superadas (con la casilla de inicio siguiente activada) quedan vacías.
- **Llegada:** la puerta se cierra detrás y el cubo cae del techo, con su sitio marcado 2,6 s. Hasta entonces el marcador no dice
  quién es.
- **Huida:** el sol baja a la mitad, se apagan los focos, se encienden luces verdes en el camino y todo tiembla. El suelo se hunde
  de lo más lejano a la meta a lo más cercano, a 0,45 s por casilla (el cubo tarda 0,40), a 13 casillas del cubo como mucho. Lo que
  va a caer tiembla y enrojece. Las zonas de la entrada se hunden con la plataforma: no vale esconderse.
- Si se cae, se repite **solo la huida**, desde la puerta, con el derrumbe a 5 casillas.
- Pozos y baldosas son dos `MultiMesh`: 2 dibujos.

## Nivel 200

Dos tableros en una sola partida (`Levels.ORIGIN_OUTSIDE`, campo `"inside"`, y `Levels.ORIGIN_INSIDE`; `Game._enter_inside`):

- **Entrada** nueva, sin enemigos: una isla y dos caminos sobre el abismo, cada uno con un cofre; el de la derecha, con el cubito
  dorado. Se juntan en la puerta de la plaza, con su casilla de inicio.
- **Al cruzar la puerta** de El Origen se funde a negro y sigue el interior: giros, muertes, cubito y monedas se conservan. No se
  puede volver fuera.
- Al cruzarla se **guarda la partida** (`GameState.save_inside_run`), pedido por el usuario: reiniciar, salir o cerrar el juego es
  seguir desde el principio del interior, con los giros, muertes y cubito que se llevaban al entrar.
- El nivel se completa al acabar la huida. Entonces se borra lo guardado y la próxima vez empieza desde la entrada.
- 25 monedas por cada jefe, solo la primera vez. Las de El Primer Cubo van solas hacia el cubo: hay que huir.
- 350 giros para la estrella; el jugador automático gasta 236-312.
- **Caída:** la cámara va a ver cómo El Origen tiembla y cae (3,4 s) y vuelve al cubo. Ya no hay enemigos.

## Final del juego (`OriginFinale`)

Al llegar a la meta de la huida del nivel 200 (`Game._on_reached_goal` desde dentro, sin nivel siguiente), `Game._play_finale` funde
a negro y monta el exterior sin jefe, cofres ni casillas de inicio, con la entrada abierta y sin la animación de aparición. Encima va
`OriginFinale`: El Origen caído con todas sus partes y la estructura acoplada, el cubo que sale rodando 4 casillas por la entrada y
una cámara propia, amplia y al sur, sin la interfaz. Al acabar (o al tocar la pantalla, desde el primer segundo) siguen el
desenlace y los créditos (ver [`desenlace.md`](desenlace.md)).

- 0-7,4 s: tiembla; las luces de la estructura (`OriginSpire.overheat`) y de El Origen van hacia el naranja y parpadean cada vez
  más deprisa; explosiones pequeñas cada vez más seguidas. Desde los 3,2 s la estructura pasa a trozos sueltos
  (`OriginSpire.break_into_chunks`: unos 25, por altura y lado, con el mismo aspecto) y los de arriba se sueltan y caen.
- `BOOM_AT` (7,4 s): destello de pantalla, bola de fuego, onda por el suelo y todos los trozos despedidos hacia los lados y atrás
  (no contra la cámara).
- Hasta `END_AT` (12,5 s): humo y el fondo pasa a un violeta más claro (`DAWN`).

Explosiones: esferas de 10×5 caras sin iluminar (fuego sumando color, humo transparente); escombros con `CPUParticles3D`; sin luces.
Sonidos `finale_crack`, `finale_blast` y `finale_boom` (`make_sfx.py final`), graves.

Pruebas: arena «final» (`boss_arena.txt`) y modo «ending» del banco (`medir.sh ending`), que mide la escena por tramos. En el móvil,
el 2026-12-22: 59,3-60 fps en todos los tramos, 17 000 triángulos como mucho y un tirón de 52 ms al principio, tapado por el fundido.

## Sonidos

Veinte propios, también para El Primer Cubo (`tools/make_sfx.py`, lista en `scripts/sfx.gd`): graves y metálicos, con armónicos
medios para el altavoz del móvil y sin agudos (al usuario no le gustan). Los centinelas tienen su aviso (`origin_alert`). Las cabezas
de hidra del suelo conservan los de La Hidra.

## Enciclopedia y consejos

Aprobados por el usuario (2026-12-18). Páginas de El Origen, El Primer Cubo, el centinela, el fragmento y el ariete, y tres consejos en la pantalla de carga. La página y el
consejo de El Primer Cubo no salen hasta haber entrado en El Origen una vez (`EncyclopediaData.knows_inside`): no desvelan el final.

## Pendiente

- Sonidos aprobados por el usuario (2026-12-18).

- Nivel entero probado por el usuario en el móvil (2026-12-18).

- Que el usuario pruebe el exterior, en el PC y en el móvil (rendimiento sin medir).
- Interior probado en el móvil y aprobado por el usuario (2026-12-18).

## Comprobaciones

`LEVEL=1 tools/boss_sim/run.sh origin ...` juega el nivel 200 entero. **Guarda progreso**: copiar antes `progress.cfg`. El 2026-12-18 lo
completa en 6,5-8,5 min con 7-18 muertes, con pisotón o solo girando, y `malos` a 0.

`tools/boss_sim/run.sh interior [REACT] [SECS] [SEED] [ERR]`: recorre el interior entero solo girando. Con `HURT=1` delante, el jefe cae
solo, para probar la huida. `malos` debe quedar vacío.

`tools/boss_sim/run.sh origin [REACT] [SECS] [SEED] [ERR]` (también con `DAMAGE=3`): jugador automático que gira y usa el pisotón
(`STOMP=0`: solo gira). `malos` debe ser 0. El 2026-12-18, con 0,4-0,5 s de reacción gana en 116-164 s con 0-3 muertes; sin
pisotón, en 152-181 s con 2-5.
