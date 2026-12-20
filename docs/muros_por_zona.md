# Muros con forma propia de cada zona

> Los números de nivel y de zona de este documento son los de **antes** de repartir los niveles en ocho zonas (tabla en
> `docs/plan_200_niveles.md`). Qué figuras lleva cada tramo está en `Levels.SCENERY`.

> **Estado** (2026-12-20): zonas I (niveles 1-33), II (35-59) y III (61-74) hechas, probadas y aprobadas por el usuario. IV (76-99)
> y V (101-114) también hechas y medidas en el móvil, dadas por buenas por el usuario.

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
Nivel 55 (hielo, río y la nevada más densa): 60 fps, con y sin nieve. El 70 y el 112, en «Rendimiento».

## Dunas

Cada una se une a las vecinas: sube desde un escalón en el borde que da al paso hasta la cresta, y se apoya en los bloques de al lado. Hay una malla
por combinación de vecinas, que se hace la primera vez y se guarda.

## Hielo y nieve (pedido por el usuario)

- En los niveles 53-60 se pisa hielo (`ice_floor`): solo es el aspecto, el cubo no resbala. Los brillos van pintados en la textura. Los puentes de
  tierra pasan a ser de nieve. Lo hace el campo `"swap"` del tema (`Levels.THEMES`), sin tocar los mapas.
- Nieva poco en el 53, el 55 (con viento) y el 59: ver `docs/decorado.md`.

## Zonas IV y V

| Dónde | Altas | Bajas |
|---|---|---|
| IV, tierra corrompida | Chimeneas de ladrillo y árboles muertos | Tuberías y espinos |
| IV, volcán (84-91) | Chimeneas y columnas de basalto | Tuberías, basalto bajo y ríos de lava |
| V, fortaleza (101-114) | Pilares de energía y depósitos | Generadores y tuberías |

- Las tuberías son de cobre oxidado (verdoso): con el cobre nuevo se confundían con los cofres.
- Los ríos de lava evitan los muros donde da un disparo recto (`_shot_walls`), para que no parezca que debe pasar por encima.
- Los jefes (100 y 115) no cambian.
- Para medir el coste de las figuras sin que engañe el calor del móvil: `pair 70` en `benchmark.txt`, que alterna los casos.

## Rendimiento (móvil, 2026-12-20, casos alternados)

| Nivel | Luz por píxel (antes) | Luz por vértice | Sin figuras, luz por píxel |
|---|---|---|---|
| 70 | 58,2 fps | 60,1 fps | 60,0 fps |
| 112 | 55,8 fps | 58,6 fps | 57,3 fps |

- La luz de **terreno y figuras** se calcula en los vértices (`SHADING_MODE_PER_VERTEX`, en `TerrainBuilder._material` y `WallScenery`). En caras
  planas se ve igual. Solo en las figuras apenas sirve: lo que más cuenta es el terreno, que llena la pantalla.
- Casi no ayudan: quitar la sombra de las figuras (unos 0,5 fps), que no la reciban, ni quitar caras ocultas y vértices repetidos.
