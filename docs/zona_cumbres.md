# Zona V, «Las cumbres del cielo» (niveles 101-124)

Decidido el 2026-12-21: **riscos de alta montaña** (islas y laberintos de roca, granito y piedra musgosa, que ganan
altura; algo de nieve al final para enlazar con la zona VI) y **dos mecánicas nuevas**: géiseres desde el 101 y
roca que se desmorona desde el 112. De unos 51 a 58 giros (el 99 tiene 50 y el 126, 59). El 124 lleva lluvia suave
(`Levels.RAINFALL`) antes de El Cóndor de tormenta (125).

## Géiser (`&`)

- Sustituye a la corriente de aire con rejilla (2026-12-21: el usuario no quiere objetos fabricados en un entorno
  natural). Corro de piedras alrededor de un agujero húmedo con algo de vapor. Ver `Geyser`.
- Ciclo, cada uno desfasado según su casilla: calma 3 s (es suelo: el cubo pasa por encima), aviso 0,9 s (borbotea,
  chorritos y las piedras tiemblan) y chorro 1,9 s (alto, de agua y vapor).
- Si el cubo **entra mientras sopla**, sale volando **3 casillas** (`Level.GEYSER_REACH`) en su rumbo, dando vueltas, por
  encima de lo que haya, y sigue rodando desde donde cae. En el aire no le pasa nada. Si cae en el **vacío**, se cae; si
  cae en un **muro**, sube y vuelve al géiser, de vuelta (rebota).
- Hay que medir el tiempo: un géiser al borde del vacío en calma deja caer al cubo.
- Los giros pedidos en el aire se aplican al aterrizar. Los enemigos no los pisan.

## Roca que se desmorona (`%`)

- Losa de roca suelta, más clara y algo levantada, con grietas y piedrecitas. Ver `CrumbleRock`.
- Cuando el cubo **sale** de ella, tiembla 0,3 s (`Level.CRUMBLE_DELAY`), se hunde y vuelve a salir 3,5 s después
  (`CRUMBLE_OPEN`), como las baldosas que agrieta el plantador (`FloorHole`).
- Si el cubo rebota justo después y vuelve por ella, cae. Pasillos sin salida y puentes de roca sobre el vacío.
- Los enemigos no las pisan.

## Resolvedor

`tools/level_solver.py` prueba cada géiser soplando y en calma (salto fijo, vacío descartado, muro = rebote) y, de la roca,
solo el caso inmediato: volver a ella al rebotar en la casilla siguiente es caer.

## Sala de pruebas

`boss_arena.txt` = `cumbres` (`BossArena.ARENAS["cumbres"]`): un géiser que cruza al vacío, otro que tira al vacío,
otro que rebota contra un muro si se entra hacia la izquierda, un pasillo de roca sin salida y un puente de roca hasta la
meta. Sonidos: `geyser_warn`, `geyser_burst`, `geyser_launch` y `rock_crumble` (`python3 tools/make_sfx.py cumbres`).

## Niveles

`tools/build_zones.py` (`_Z5_NEW`, claves 1101-1124, porque 101-115 son los números antiguos de la zona VIII):
islas de 7×4 riscos, con laberintos en el 103, 106, 113 y 119, y cuevas en el 109, 116 y 122. Giros de 51 a 60.

- `add_geysers`: algunos géiseres sustituyen las dos primeras casillas de un puente de tierra (mejor uno de paso
  obligado; cada uno se comprueba con el resolvedor) y otros quedan sueltos en el camino, con salto a un atajo o al
  vacío. Ninguno a menos de 6 pasos de la salida.
- `add_crumbles` (desde el 112): puentes de tierra enteros de 2-5 casillas, el pasillo que lleva a un fondo de saco y
  tramos rectos de pasillo de 3 casillas.

Después se pasan `place_collectibles.py 101 124`, `place_extras.py 101 124` (tiendas en el 110 y el 120) y
`balance_threats.py`. Aspecto (`Levels.THEMES`): granito (101-108), piedra musgosa con hierba seca (109-116),
granito (117-120) y muros nevados con nevada suave (121-124).

## Desprendimientos ('!', desde el 105)

Tercera mecánica (`RockFall`, `Level.ROCKFALL_CHAR`). En la casilla hay siempre unas piedras oscuras sueltas. El ciclo
dura unos 7 s: calma 3,6 s; aviso 1,2 s (crece una sombra, caen piedrecitas y suena `rockfall_warn`); caída 0,45 s;
golpe 0,35 s (`rockfall_hit`; mata al cubo desde que la roca está a su altura hasta el final del golpe); rotura 0,6 s
(pedazos y polvo, ya no hace daño). Las casillas seguidas (también en diagonal) forman un grupo con el mismo ritmo y
caen una detrás de otra (`ROCKFALL_STAGGER` 0,12 s). Los enemigos no las pisan y el resolvedor las trata como suelo.

En los niveles los pone `python3 tools/balance_threats.py --rockfalls` (solo añade desprendimientos sobre lo que ya
hay; volver a repartir todo movería otras amenazas): grupos de 1-3 casillas del camino, mejor en pasillos y puentes,
lejos de la salida, la meta, las casillas de inicio, los enemigos, los pinchos y los géiseres. 12 casillas en el 105
y de 2 a 10 en los demás. Sala de pruebas: `boss_arena.txt` = `desprendimientos`. En el móvil: sala, 105 y 124 a
60 fps.

Las tres mecánicas tienen su página en la enciclopedia (`geyser`, `crumble`, `rockfall`) y su icono en el mapa de
la pausa.
