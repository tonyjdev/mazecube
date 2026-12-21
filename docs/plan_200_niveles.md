# Plan de 200 niveles en 8 zonas

Pedido el 2026-12-20: 25 niveles por zona, y entre zonas uno o dos que mezclan los dos ambientes (cuentan dentro de
los 25). Nombres y reparto aprobados; (?) marca lo que falta por decidir.

| Zona | Nombre propuesto | Niveles | De los actuales | Nuevos | Jefe |
|---|---|---|---|---|---|
| I | El mundo de los cubos | 1-25 | 1-24 y 34 | 0 | El Embestidor |
| II | El bosque salvaje | 26-50 | 25-33 y 35-47 | 3 | Nuevo (?) |
| III | Las montañas olvidadas | 51-75 | 48-52 y 61-75 | 5 | El Gusano de arena |
| IV | Las catacumbas sin luz | 76-100 | 5 de muestra | 25 | El Carcelero |
| V | Las cumbres del cielo | 101-125 | - | 25 | Nuevo (?) |
| VI | El reino del hielo | 126-150 | 53-60 | 17 | El Yeti |
| VII | Los territorios corrompidos | 151-175 | 76-100 | 0 | La Hidra |
| VIII | El núcleo enemigo | 176-200 | 101-115 | 10 | El Origen |

Los 115 actuales conservan recorrido y dificultad; cambian de número y, en la zona I, de aspecto (más simple). Faltan
85 por hacer, contando los cinco de muestra de las mazmorras.

- **Entrada a las mazmorras**: estructura de piedra alrededor de la meta del nivel 75 y de la salida del 76. Hecha (`scripts/gateway.gd`).
- **Salida al exterior**: arco y escalinata alrededor de la meta del 100 (hecha) y de la salida del 101 (cuando exista el nivel).
- **Desierto y cristales**: los 61-75 actuales van en la zona III, como un valle árido al pie de las montañas, con las
  cuevas de cristal como paso hacia las mazmorras.
- **Partidas guardadas**: se convierten solas la primera vez (`GameState._renumber_progress`, tabla en
  `Levels.OLD_NUMBERS`); queda una copia en `progress_115.cfg`.
- **Tiendas**: en los niveles 10, 20, 30... y en los de jefe, menos el 100 y el 200. El 60 ya la tiene; falta la del
  50 (jefe).

## Reparto hecho (2026-12-20)

Los números ya son los definitivos: un nivel nuevo ocupa su hueco y no mueve a los demás.

| Antes | Ahora | | Antes | Ahora |
|---|---|---|---|---|
| 1-24 | 1-24 | | 60 (Yeti) | 150 |
| 34 (Embestidor) | 25 | | 61-75 (75, Gusano) | 61-75 |
| 25-33 | 26-34 | | 76-100 (100, Hidra) | 151-175 |
| 35-47 | 35-47 | | 101-114 | 176-189 |
| 48-52 | 51-55 | | 115 (El Origen) | 200 |
| 53-59 | 126-132 | | mazmorras de muestra y El Carcelero | 76-80 y 100 |

**Huecos (53)**: 50, 101-125, 133-149 y 190-199. El 50 y el 125 son de jefe, por decidir.

## Niveles nuevos

- **48-49 y 56-60 (2026-12-21)**: islas de `tools/build_islands.py --nuevos` (tabla `NEW_SPECS`), con peligros de
  `balance_threats.py`, cubito dorado, cofres, inicios y la tienda del 60. El 48 y el 49 son del bosque, de 48 giros
  (entre las 47 del 47 y las 48 del 51); del 56 al 60, montaña de 56 a 59 giros, y el 59 y el 60 bajan al desierto:
  arena y arenisca en el 40 % y el 65 % de la derecha, con cactus y dunas.
