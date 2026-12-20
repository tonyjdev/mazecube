# Muros con forma propia de cada zona

> **Estado** (2026-12-20): zonas I (niveles 1-33), II (35-59) y III (61-74) hechas, probadas y aprobadas por el usuario. Pendientes la IV
> (chimeneas y tuberías) y la V (pilares de energía).

`WallScenery` (`scripts/wall_scenery.gd`) cambia parte de los muros por figuras de su zona. **Solo cambia el dibujo**: en el mapa
siguen siendo `#`, así que no afecta al recorrido, a la dificultad ni al validador. Las casillas se eligen solas, por manchas, y son siempre las
mismas para un mismo mapa.

| Zona | Figuras |
|---|---|
| I (1-33) | Árboles, arbustos con flores, rocas con musgo y ríos |
| II, pradera (35-48) | Bosque y ruinas: columnas enteras, partidas y tumbadas, trozos de muralla; alguna roca y río |
| II, piedra (49-52) | Ruinas y rocas |
| II, nieve (53-59) | Pinos nevados, rocas con nieve y ríos helados |
| III, arena (61-71) | Dunas, cactus y rocas de arenisca |
| III, cuevas (72-74) | Grupos de cristales |

- No se tocan los muros que sujetan algo (puertas, barrotes, botones, cañones, tienda, muros destructibles) ni los de al lado.
- Lo alto (árboles y peñascos) solo se pone donde no tapa un paso: si la casilla de detrás es de paso, sale un arbusto o una roca baja.
- Los ríos tienen orilla de piedra y dejan ver el otro lado. No salen en niveles con torretas ni cañones: parecería que los disparos deben cruzarlos.
- Las bases son de hierba más oscura que el suelo, para que se lean como muro.
- Excluidos: la nieve del nivel 17 y los niveles con jefe (el 34, el 60 y el 75).

Cada trozo de 12×12 casillas es una sola malla con el color en los vértices (dos si hay río).
Medido en el móvil (Redmi Note 11S, nivel 26, `why 26` en el banco, cubo cerca de la salida): **59-60 fps**, igual que con las figuras ocultas
(59,9). Suman unos 14 dibujos por fotograma (150 en vez de 136) y triplican los triángulos (31.000 en vez de 10.000), sin efecto apreciable.

Niveles 51 y 57: 60 fps, también con las figuras ocultas.
Nivel 55 (hielo, río y la nevada más densa): 60 fps, con y sin nieve. Nivel 70 (desierto): de 60,1 al empezar a 56,9 al terminar, y 60,0 con las
figuras ocultas. **Sin aclarar**: puede ser el calor del móvil o el coste de las dunas; hay que comparar alternando con y sin figuras.

## Dunas

Cada una se une a las vecinas: sube desde un escalón en el borde que da al paso hasta la cresta, y se apoya en los bloques de al lado. Hay una malla
por combinación de vecinas, que se hace la primera vez y se guarda.

## Hielo y nieve (pedido por el usuario)

- En los niveles 53-60 se pisa hielo (`ice_floor`): solo es el aspecto, el cubo no resbala. Los brillos van pintados en la textura. Los puentes de
  tierra pasan a ser de nieve. Lo hace el campo `"swap"` del tema (`Levels.THEMES`), sin tocar los mapas.
- Nieva poco en el 53, el 55 (con viento) y el 59: `Levels.SNOWFALL` y `Snowfall`, unos cubitos movidos por la tarjeta gráfica en una sola llamada.
