# El Cóndor de tormenta — Diseño del jefe de la zona V (nivel 125)

> **Estado** (2026-12-21): diseño aprobado. Arena de pruebas (`condor` en `user://boss_arena.txt`; no tiene tecla, las F
> están todas usadas) con vuelo, pasadas rectas y en diagonal, riscos, golpes, rayos, pasadas dobles, crías y victoria
> (`CondorBoss`). Sonidos propios (`python3 tools/make_sfx.py condor`: `condor_*`, `thunder` y `thunder_far`),
> página de la enciclopedia (`ui/encyclopedia/condor.png`, `draw_condor`), consejo `TIP_CONDOR` y nivel 125.
>
> Cambios pedidos al probarlo (se hacía lento y aburrido): cóndor más grande (escala 1,6); pasadas de 2 casillas de ancho
> (3 desde el tercer golpe); picotazo cuando vuela cerca (da vueltas sobre el cubo); crías que salían hacia un muro o el
> vacío (`BossWaves` solo sale hacia suelo, para todos los jefes); rayos ramificados que cambian un poco mientras duran,
> con halo y resplandor en el suelo; lluvia (`rain` en `AirDecor`) y nubes de tormenta, y lluvia suave (`rain_light`) en
> el nivel 124 (`Levels.RAINFALL`) como aviso. 60 fps en el móvil (`pair condor`).
>
> Segunda ronda: posado alterna entre vigilar (mira hacia dentro 1-1,6 s; si el cubo llega a 3 pasos, sale volando, hace
> una pasada y vuelve a posarse) y distraerse (mira hacia fuera `out` segundos, de 4,2 a 3,3 según la fase; solo entonces
> se le puede golpear). Se posa mirando hacia fuera dos de cada tres veces. Relámpagos de decorado (`StormFlashes`, decor
> `lightning`): suben un momento la luz y aclaran el fondo, con un trueno lejano. Elegido para el 125 junto con El Devorador
> para el 50. Reglas comunes y orden de trabajo: [`jefe_embestidor_continuar.md`](jefe_embestidor_continuar.md).

## Idea

Un ave enorme de cubos grises y blancos vuela en círculos sobre unas islas flotantes, entre nubes de tormenta. No baja a
pelear: **pasa en vuelo rasante** cruzando las islas de lado a lado, en línea recta o en diagonal, y su sombra avisa por
dónde. Tras unas pasadas se cansa y **se posa a descansar en uno de sus riscos**, siempre en el más lejano del cubo. Hay
que llegar antes de que vuelva a despegar y **chocar de frente con el risco**: lo derriba de un susto y pierde una pluma
grande de la cola, que es su barra de vida. Se gana solo girando.

Se diferencia de los demás jefes en que **no se le esquiva y se le golpea en el mismo sitio**: el peligro está en todo el
mapa y el punto débil es una carrera hasta el otro lado, por islas unidas por puentes de tierra estrechos.

## Combate (`CondorBoss`)

```text
Dormido → Vuela en círculos → Aviso → Rasante ─┬─ quedan pasadas → Vuela en círculos
   ▲                                           └─ cansado → Se posa en un risco ─┬─ no llega → Despega → Vuela
   │                                                                             └─ golpe → Cae del risco (pajaritos) → Despega
   └── muere el cubo: vuelve a lo alto, conserva las vidas
```

- **Rasante:** elige una franja de 2 casillas de ancho (3 desde el tercer golpe) a lo largo de una fila, una columna o una
  **diagonal** que pase por donde estará el cubo si no gira. Las casillas se ponen rojas; al acabar el aviso cruza de un borde al otro deprisa y mata en ellas.
  Siempre se puede esquivar girando una vez (`_can_dodge_all`) y nunca pasa junto a las entradas. Las diagonales son lo
  nuevo: al girar hay que pensar hacia qué lado sale uno de la línea.
- **Se posa:** tras `passes` pasadas vuela al risco más lejano del cubo a 16 pasos o menos andando (hay cuatro, uno por
  isla, en el muro del borde, con un nido encima). Se queda lo que tarda el cubo en llegar andando más un margen
  (`slack`), jadeando, con las alas plegadas. Chocar de frente con el risco (o un dash o un
  pisotón al lado) le quita una pluma y cae un momento con pajaritos. Un golpe por descanso.
- **Picotazo:** vuela en círculos sobre el cubo; si pasa cerca (3 casillas) baja en picado a la casilla donde estará si no
  gira, con al menos 0,75 s de aviso (la casilla en rojo), cada 1,8-2,8 s como mucho.
- **Rayos (desde el tercer golpe):** las nubes descargan sobre casillas sueltas marcadas con una sombra que crece; la
  casilla se agrieta y a los 1,2 s se hunde un rato en el vacío, como los hoyos del Gusano. Nunca junto a un hoyo, en los
  puentes ni delante de un risco, y nunca si dejan de poder esquivarse las pasadas.
- **Doble pasada (desde el quinto golpe):** la segunda sale en cuanto acaba la primera, en otra dirección.
- **Crías:** desde el primer golpe salen pollitos de cubos grises de los nidos (perseguidores, `BossWaves`).

| Golpes recibidos | 0 | 1-2 | 3-4 | 5-6 |
|---|---|---|---|---|
| Pasadas antes de posarse | 2 | 2 | 3 | 3 |
| Aviso de la pasada | 1,3 s | 1,2 s | 1,1 s | 1,0 s |
| Diagonales | no | sí | sí | sí |
| Rayos a la vez, como mucho | 0 | 0 | 2 | 3 |
| Margen en el risco (además del camino) | 2,6 s | 2,3 s | 2,0 s | 1,7 s |

**7 plumas**, como El Gusano (75): la zona V va después de las mazmorras y antes de El Yeti (150), y el usuario quiere más
dificultad en las zonas avanzadas.

## Arena

Cuatro islas amuralladas de 7×4 sobre el vacío ('~'), en cuadro, unidas por puentes de tierra de una casilla de ancho y dos
de largo; área de 20×14. Cuatro riscos, uno por isla, en el muro de fuera. Los rayos nunca caen en los puentes. Como mucho
hay un hoyo de rayo más que rayos a la vez. Dos entradas: la del cubo y la de
la meta, con barrotes que se abren al vencerlo. Nubes de tormenta alrededor (decorado `dark_clouds`) y algún relámpago lejano
en el cielo, sin parpadeos en el propio jefe.

## Aspecto y sonido

- Cuerpo de cubos gris oscuro, collar blanco, cabeza roja pequeña y pico ganchudo; alas largas de cubos escalonados que se
  ven grandes desde arriba (unas 5 casillas de envergadura). La sombra es un óvalo oscuro en el suelo.
- Al posarse, alas plegadas y la cabeza baja, jadeando. Cada pluma perdida sale girando.
- Sonidos graves: graznido ronco al despertar, viento que crece en el aviso, zumbido de la pasada, aleteo al posarse,
  trueno sordo de los rayos y golpe al caer del risco.

## Nivel 125, «La cima de la tormenta»

Hecho a mano, como el 50 y el 75: un tramo corto de islas con la tienda y el cofre, el cubito dorado y la casilla de inicio
a la puerta de la sala.

Hecho (2026-12-21): 37x16. Dos islas de entrada (salida, tienda en (4,1), cofre en (5,4), cubito dorado en (2,12)) y un
puente a la sala, que es la arena de pruebas desplazada 12 columnas; casilla de inicio en (13,11). 4 giros, estrella en 120.
Lluvia, nubes de tormenta y relámpagos; el 124 (cuando exista) trae `rain_light`.

## Orden de trabajo

1. Acordar este diseño.
2. Arena de pruebas con el vuelo, las pasadas y posarse en los riscos.
3. Golpes, rayos, doble pasada, crías y victoria. Probar en el móvil.
4. Aspecto, sonidos, enciclopedia y nivel 125.
