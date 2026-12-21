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

## Pendiente

Probar la sala en el móvil; después, `tools/build_zones.py` con las dos mecánicas y los 24 niveles.
