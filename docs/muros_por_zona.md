# Muros con forma propia de cada zona

> **Estado** (2026-12-20): zona I hecha (niveles 1-33), probada y aprobada por el usuario, y medida en el móvil. Las demás, pendientes.

`WallScenery` (`scripts/wall_scenery.gd`) cambia parte de los muros por árboles, arbustos, rocas y ríos. **Solo cambia el dibujo**: en el mapa
siguen siendo `#`, así que no afecta al recorrido, a la dificultad ni al validador. Las casillas se eligen solas, por manchas, y son siempre las
mismas para un mismo mapa.

- No se tocan los muros que sujetan algo (puertas, barrotes, botones, cañones, tienda, muros destructibles) ni los de al lado.
- Lo alto (árboles y peñascos) solo se pone donde no tapa un paso: si la casilla de detrás es de paso, sale un arbusto o una roca baja.
- Los ríos tienen orilla de piedra y dejan ver el otro lado. No salen en niveles con torretas ni cañones: parecería que los disparos deben cruzarlos.
- Las bases son de hierba más oscura que el suelo, para que se lean como muro.
- Excluidos: la nieve del nivel 17 y los niveles con jefe (el 34).

Cada trozo de 12×12 casillas es una sola malla con el color en los vértices (dos si hay río).
Medido en el móvil (Redmi Note 11S, nivel 26, `why 26` en el banco, cubo cerca de la salida): **59-60 fps**, igual que con las figuras ocultas
(59,9). Suman unos 14 dibujos por fotograma (150 en vez de 136) y triplican los triángulos (31.000 en vez de 10.000), sin efecto apreciable.
