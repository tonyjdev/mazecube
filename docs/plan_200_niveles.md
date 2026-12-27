# Plan de 200 niveles en 8 zonas

Pedido el 2026-12-20: 25 niveles por zona, y entre zonas uno o dos que mezclan los dos ambientes (cuentan dentro de
los 25). Nombres y reparto aprobados; (?) marca lo que falta por decidir.

| Zona | Nombre propuesto | Niveles | De los actuales | Nuevos | Jefe |
|---|---|---|---|---|---|
| I | El mundo de los cubos | 1-25 | 1-24 y 34 | 0 | El Embestidor |
| II | El bosque salvaje | 26-50 | 25-33 y 35-47 | 3 | Nuevo (?) |
| III | Las montañas olvidadas | 51-75 | 48-52 y 61-75 | 5 | El Gusano de arena |
| IV | La oscuridad de las catacumbas | 76-100 | 5 de muestra | 25 | El Carcelero |
| V | Las cumbres del cielo | 101-125 | - | 25 | Nuevo (?) |
| VI | El reino del hielo | 126-150 | 53-60 | 17 | El Yeti |
| VII | Los territorios corrompidos | 151-175 | 76-100 | 0 | La Hidra |
| VIII | El núcleo enemigo | 176-200 | 101-115 | 10 | El Origen |

Los 115 actuales conservan recorrido y dificultad; cambian de número y, en la zona I, de aspecto (más simple). Faltan
85 por hacer, contando los cinco de muestra de las mazmorras.

- **Entrada a las mazmorras**: estructura de piedra alrededor de la meta del nivel 75 y de la salida del 76. Hecha (`scripts/gateway.gd`).
- **Salida al exterior**: arco y escalinata alrededor de la meta del 100 y boca de piedra con la escalera junto a la
  salida del 101 (`Gateway`, "up" y "emerge"). Hechas.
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

**Sin huecos**: la zona V (101-124) ya está generada (ver `docs/zona_cumbres.md`). El 50 (El Devorador) y el 125
(El Cóndor de tormenta, «La cima de la tormenta») también están hechos.

## Niveles nuevos

- **48-49 y 56-60 (2026-12-21)**: islas de `tools/build_islands.py --nuevos` (tabla `NEW_SPECS`), con peligros de
  `balance_threats.py`, cubito dorado, cofres, inicios y la tienda del 60. El 48 y el 49 son del bosque, de 48 giros
  (entre las 47 del 47 y las 48 del 51); del 56 al 60, montaña de 56 a 59 giros, y el 59 y el 60 bajan al desierto:
  arena y arenisca en el 40 % y el 65 % de la derecha, con cactus y dunas.
- **133-149 (2026-12-21)**: zona VI con `tools/build_zones.py` (`_Z6`, `Z6_FIXES`): islas nevadas sin portales (7x4
  islas, hasta 89x42), laberintos helados y cuevas de salas con portales; peligros de `balance_threats.py`, cubito,
  cofres, inicios y tienda en el 140. Giros de 66 a 83 por oleadas (el 132 tiene 73). Muros de nieve desde el 137 y
  suelo de nieve desde el 143 (`Levels.THEMES`), y nieva en el 135, 141, 142, 146 y 149 (`Levels.SNOWFALL`).
  Móvil: jugando, 60 fps de media en el 143, 145, 147 y 148 (2-9 fotogramas de 25-37 ms en 40 s); en la medida fija,
  las cuevas grandes (143, 145, 147: 75x48, todo terreno en pantalla) dan 55-58 fps, como el 107 y el 112. Con la mitad
  de figuras no cambiaba: el límite es la GPU por píxel.
- **190-199 (2026-12-21)**: final de la zona VIII con `tools/build_zones.py` (`_Z8`): salas de la fortaleza con
  portales y dos de «conductos» (190 y 194, salas pequeñas muy juntas: los laberintos no salían con solución). Giros de
  85 a 101 (el 189 tiene 97), hasta 98x47; peligros al máximo de `balance_threats.py`, tienda en el 190 y suelo de
  metal con muros de obsidiana desde el 192.
  Móvil, jugando 40 s: 59,7-60 fps de media en el 190, 196, 198 y 199, con 14-39 fotogramas de 25-35 ms (el 186 y
  el 189, ya hechos: 6 y 19); en la medida fija, 55-60 fps.
