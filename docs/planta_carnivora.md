# La planta carnívora — Enemigo de las zonas I y II

> **Estado** (2026-12-17): hecha en su sala de pruebas (`plantas`, **F7**). **Aprobada** («me gusta»). Falta
> repartirla por los niveles. Pidió que no fuera un jefe, sino un enemigo más, fijo en una zona del mapa. El jefe de la
> zona IV usa la misma mecánica: [`jefe_hidra.md`](jefe_hidra.md).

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

## Lo siguiente

1. Presentarla en un nivel y repartirla por las zonas I y II: `tools/balance_threats.py` (coste, nivel en el que sale y máximo
   por nivel) y `python3 tools/level_solver.py validate`. Ya la conoce el resolvedor: cuenta como un muro.
2. Enciclopedia (es/en, con dibujo), consejo, especificación y guía de diseño de niveles.
