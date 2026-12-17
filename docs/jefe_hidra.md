# La Hidra — Propuesta para el jefe de la zona IV (nivel 100)

> **Estado** (2026-12-17): **propuesta, sin programar.** El usuario pidió la mecánica de la planta carnívora
> ([`planta_carnivora.md`](planta_carnivora.md)) con más dificultad y un aspecto tecnológico, oscuro y geométrico, porque la zona
> corrompida es la antesala de la final. El nombre y lo marcado con (?) están por acordar.

## Idea

Una máquina enterrada bajo la sala. En el centro flota su **núcleo**, un cubo negro con líneas de luz. De él salen cables
luminosos por el suelo hasta varias **trampillas**, por las que asoman las **cabezas**: cubos negros partidos en dos que se abren
como una boca, al final de un brazo de prismas.

## Combate

- **Se ve venir:** la luz corre por el cable desde el núcleo hasta la trampilla por la que va a salir la cabeza.
- **Mordisco:** como la planta, con aviso en la casilla. La que falla se queda clavada y se la golpea de frente.
- **Cada golpe apaga una cabeza**, y las demás se vuelven más rápidas: muerden varias a la vez, encadenadas.
- Siempre se puede esquivar con un solo giro, contando todas las cabezas (`Enemy._can_dodge`, ya hecho).
- Perseguidores desde el principio, como en El Gusano de arena.
- Final (?): sin cabezas, el núcleo se abre y hay que chocar con él.

| Golpes recibidos | 0 | 1 | 2 | 3 | 4 | 5 | 6 |
|---|---|---|---|---|---|---|---|
| Cabezas que atacan a la vez | 1 | 2 | 2 | 2 | 3 | 3 | 3 |
| Clavada | 3,0 s | 2,8 s | 2,6 s | 2,4 s | 2,2 s | 2,0 s | 2,0 s |

## Orden

Arena de pruebas con una cabeza; después varias a la vez y las fases; al final, sonidos y nivel 100.
