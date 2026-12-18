# El Primer Cubo — Último jefe (interior de El Origen)

> **Estado** (2026-12-18): elegido por el usuario entre cinco ideas, **con huida final**. **Combate probado en el móvil y
> aprobado por el usuario**, en su arena de pruebas (`primer_cubo`, **F4**), sin sonidos propios. El mapa interior, la
> puerta que se cierra y la huida están en la arena `origen_dentro` (**F3**, ver [`jefe_origen.md`](jefe_origen.md)).

## Idea

El cubo del que salió todo: negro, enorme y agrietado, con luz dentro. Rueda como el del jugador. Cada vez que se rompe, sus
trozos siguen rodando, hasta que quedan cuatro del tamaño del jugador que pelean con sus mismas habilidades. Es el final del
juego: debe ser **muy difícil**.

## Combate (`FirstCubeBoss`, `FirstCubePiece`)

| Etapa | Cubos | Golpes | Ataques |
|---|---|---|---|
| Grande | 1 de 3×3 | 3 | Rueda dos veces y salta sobre el jugador |
| Partido | 2 de 2×2 | 2 cada uno | Lo mismo, más rápido, cada uno por su cuenta |
| Igual que tú | 4 de 1×1 | 2 cada uno | Acecha, **pisotón** (3×3, agrieta el suelo) y **dash** en línea recta |

- 15 vidas. Se gana solo girando. Cada golpe acorta un 7 % los tiempos de ese trozo.
- **Luces:** magenta en reposo, rojas al atacar, **amarillas cuando está clavado** y se le puede golpear de frente por cualquier
  lado. No parpadean.
- Cada golpe suelta chispas amarillas y esquirlas por la cara golpeada (`_spark`); el último lo revienta.
- Se clava al caer de un salto (los de 3×3 y 2×2) o tras un dash, que pasa de largo dos casillas (el pequeño).
- Todo lo que aplasta se pone rojo antes. No ataca si no se puede esquivar con un giro (`Enemy._can_dodge_all`).
- Parado es un obstáculo, y el dash del jugador rebota en él.
- **Suelo roto:** en la última etapa cada pisotón deja uno o dos hoyos durante un rato, 6 como mucho y nunca juntos.
- **Refuerzos:** centinelas por las madrigueras (`OriginMinion`, no huyen con los golpes) y cabezas de hidra por el suelo
  (`FloorHead`: dos mordiscos como mucho y se van; clavadas, se revientan de frente). Por cada cubo pequeño destruido salen más
  y con menos descanso, para que el final no se haga más fácil:

| | Grande | Medianos | 4 pequeños | 3 | 2 | 1 |
|---|---|---|---|---|---|---|
| Centinelas a la vez | 2 | 3 | 3 | 4 | 5 | 6 |
| Cabezas a la vez | 1 | 1 | 1 | 2 | 2 | 3 |

  Además, los últimos cubos son más rápidos (`rage`).

- Al morir el cubo los trozos se quedan quietos, con las vidas que tuvieran.

## Huida (`OriginInterior`)

Al vencerlo se apagan las luces, la estructura se derrumba y hay que volver por el puente. Si el derrumbe alcanza al
jugador, **repite solo la huida**, no el combate.

## Comprobaciones

`tools/boss_sim/run.sh first [REACT] [SECS] [SEED] [ERR]`: jugador automático que solo gira. `malos` debe ser 0 y `justos`, casi 0.
