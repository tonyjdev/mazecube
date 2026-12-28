# Desenlace y créditos finales (`Ending`, `EndCredits`)

> **Estado** (2026-12-28): hecho. Diseño aprobado por el usuario. En su móvil, 60 fps.

Tras la explosión de El Origen (`OriginFinale`, ver [`jefe_origen.md`](jefe_origen.md)) se vuelve al paisaje de la introducción
([`introduccion.md`](introduccion.md)): la corrupción desaparece del mundo y el cielo oscuro pasa a azul y soleado. Después suben los
créditos, como en el cine, y se vuelve al menú principal. No sale el menú de nivel completado; las estrellas y las monedas del
nivel 200 se guardan igual, antes de la explosión.

## Secuencia

| Segundos | Qué se ve |
|---|---|
| 0-3 | El paisaje entero corrompido, sin rayo, con el cielo oscuro; el cubo, apagado, de espaldas |
| 3-8,6 | La limpieza sale de la cima y recorre las tierras lejanas |
| 6-13 | El cielo se aclara hasta el azul, sale el sol y entra la música del menú |
| 8,6-12 | La limpieza llega al alto del cubo, más despacio, y el cubo se enciende |
| 13,2-14,3 | El cubo da dos saltitos |
| 16 | Empiezan a subir los créditos sobre el paisaje |

- Tocar la pantalla (o Atrás) en el paisaje lleva a los créditos. En ellos solo salen el botón **Salir al menú** y Atrás.
- Acaban con «Gracias por jugar / y salvar el mundo / ... / otra vez :)» quieto en el centro 6 s y vuelven solos al menú.

## Dudas resueltas

- **¿Hacia dónde desaparece la corrupción?** De la montaña hacia el cubo: se entiende que es por destruir a El Origen.
- **¿Qué sale al acabar?** Los créditos, no el menú de nivel completado (pedido por el usuario).

## Cómo está hecho

- Es su propia escena (`scenes/ending.tscn`, `GameState.show_ending`).
- `MountainLand` es el paisaje, compartido con `Intro`. El shader de `VoxelMesh` tiene `heal`, que deshace la corrupción por donde pasa.
- Los textos de los créditos están en `Credits`, compartidos con la pantalla del menú.

Pruebas: la arena «final» (`boss_arena.txt`) enseña la explosión y sigue con el desenlace. Modo «outro» del banco
(`echo outro > files/benchmark.txt`, ver `Benchmark`): lo mide por tramos; «ending» mide antes la explosión.
