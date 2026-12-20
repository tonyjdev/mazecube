# La planta carnívora — Enemigo de las zonas I y II

> **Estado** (2026-12-17): hecha en su sala de pruebas (`plantas`, **F7**). **Aprobada** («me gusta») y
> repartida por 12 niveles, también aprobados. Pidió que no fuera un jefe, sino un enemigo más, fijo en una zona del mapa. El jefe de la
> zona VII usa la misma mecánica: [`jefe_hidra.md`](jefe_hidra.md).

## Reglas (`CarnivorousPlant`, símbolo `V`)

- **El bulbo** no se mueve: es como un muro y no hace daño. Unos brotes rosas en el suelo enseñan hasta dónde llega: 3 casillas,
  sin atravesar muros.
- **Aviso** (1,4 s): se echa hacia atrás, abre la boca y se pone roja la casilla en la que estará el cubo si no gira. El
  blanco ya no cambia.
- **Mordisco** (0,4 s): mata a quien esté en esa casilla.
- **Clavada** (2,6 s): si falla, se queda con los dientes en el suelo. Es un obstáculo inofensivo, y **chocar de frente con la
  cabeza la destruye** (3 monedas). El dash y el pisotón la destruyen siempre.
- Descansa de 1,2 a 2,2 s entre mordiscos. Destruida, vuelve a salir en su casilla a los 30-60 s, como los demás enemigos.
- **Solo muerde si se puede esquivar con un giro**, contando los mordiscos de otras plantas (`Enemy._can_dodge`). En un
  pasillo sin salidas no hace nada, así que hay que ponerla en salas o cruces.

La puntería y la comprobación de la esquiva están en `Enemy`, compartidas con El Yeti, El Gusano y el próximo jefe.

## Comprobaciones

`tools/boss_sim/run.sh plants [REACT] [SECS] [SEED]`: un jugador automático da vueltas por la sala. `malos` debe ser 0. Con
`BLIND=1` no esquiva (todos los mordiscos le dan) y con `HUNT=1` va a por las cabezas.

`tools/boss_sim/run.sh level N [REACT] [SECS] [SEED]` prueba las plantas del nivel `N`, SECS segundos junto a cada una y sin los
demás peligros. El 2026-12-17, con 0,45 s de reacción y 60 s por planta: todas muerden, `malos` 0 y una sola muerte por mordisco en los
12 niveles (`justos` 2). Las muertes `?` son caídas al vacío del jugador automático.

## En los niveles

`tools/place_plants.py` las coloca: dos o tres por nivel, en lugar de otra amenaza, para que el peligro se quede parecido. No
cambian los giros ni el cubito dorado. Va aparte de `balance_threats.py` porque repartirlo todo de nuevo cambiaría casi todos los
niveles desde el 36. Si se ejecuta ese, hay que ejecutar después este.

| Nivel | Plantas | En lugar de |
|---|---|---|
| 21 Los aposentos (se presenta) | 3 | 1 perseguidor |
| 27 La ronda | 3 | los pinchos |
| 30 El gran laberinto | 3 | los plantadores |
| 37 El salto | 2 | 1 torreta |
| 39 El cerezo | 2 | 1 perseguidor |
| 41 Ruinas en el aire | 2 | 1 torreta |
| 43 El valle perdido | 3 | 1 plantador |
| 44 Matorrales | 3 | los láseres |
| 45 El templo del bosque | 3 | los láseres |
| 46 Hierba seca | 3 | 1 torreta |
| 48 Desfiladero | 3 | las torretas |
| 51 Granito | 3 | los plantadores |

En la nieve (desde el 53) no hay.
