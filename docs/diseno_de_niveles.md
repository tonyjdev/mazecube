# Diseño de niveles — Guía y formato de entrega

> Qué hace falta saber para diseñar un nivel de *Maze Cube* y cómo entregarlo en un archivo para
> meterlo en el juego. Basado en el formato real de `scripts/levels.gd`, `scripts/level.gd` y
> `tools/level_solver.py` (noviembre de 2026).

---

## 1. Cómo funciona un nivel (lo que hay que tener en la cabeza)

- El tablero es una **cuadrícula rectangular de casillas**. Cada casilla es **un carácter**.
- El cubo **avanza solo** desde la salida `A` en el **rumbo inicial** que se indique.
- El jugador solo puede **girar a la izquierda o a la derecha** (relativo al rumbo del cubo).
  - Un giro hacia un muro **se descarta** y el cubo sigue recto.
  - Si delante hay un obstáculo, el cubo **rebota** (invierte el rumbo).
  - **En la casilla de salida no se puede girar** (no hay tiempo de reacción). Tampoco en la casilla
    de llegada de un teletransporte.
  - La media vuelta voluntaria (izquierda + derecha a la vez) cuenta como 2 giros.
- El nivel termina al llegar a la meta `B`.
- **La dificultad se mide en giros mínimos** para resolverlo (`turns`), que calcula el resolvedor.
- Coordenadas: **x = columna** (hacia la derecha), **z = fila** (hacia abajo). La esquina de arriba a
  la izquierda es `(0, 0)`.

### Lo que sale solo (no hace falta diseñarlo)

Estas cosas las calculan las herramientas a partir del mapa; puedes dejarlas sin indicar:

| Dato | Qué es | Lo calcula |
|---|---|---|
| `turns` | Giros mínimos para resolverlo | `tools/level_solver.py` |
| `collectible` | Casilla del cubito dorado | `tools/place_collectibles.py` |
| `star_turns` | Giros máximos para la estrella de giros (mínimo con cubito + 30 %, al menos 3) | `tools/place_collectibles.py` |
| `chests` | Cofres (en mapas medianos y grandes, fuera del recorrido óptimo) | `tools/place_extras.py` |
| `checkpoints` | Casillas de inicio extra (mapas grandes) | `tools/place_extras.py` |
| `shop` / `shop_front` | Tienda, solo en los niveles 10, 20, 30… | `tools/place_extras.py` |
| `theme` | Materiales de suelo y muro | El tramo de `THEMES` que le toque por número de nivel |

Si quieres fijar alguno a mano (por ejemplo, el cubito en un sitio concreto), se puede: ver el
apartado 4.

---

## 2. Leyenda de casillas

### Básicas

| Carácter | Significado |
|---|---|
| `#` | Muro |
| `.` | Casilla libre (suelo) |
| `A` | Salida (exactamente una) |
| `B` | Meta (exactamente una) |
| `~` | Vacío: ni suelo ni pared. El cubo **no rebota**, se cae y vuelve a la salida. Fuera del mapa también es vacío |

### Puzle

| Caracteres | Significado | Reglas |
|---|---|---|
| `y o r u g` | Llaves: amarilla, naranja, roja, azul, verde | El cubo lleva **una sola llave a la vez** (si ya lleva una, la otra se queda en el mapa) |
| `Y O R U G` | Puerta del color de su llave | Cerrada es un muro. Se abre al **chocar de frente** llevando su llave (el cubo rebota igualmente) |
| `a` | Antorcha | Da para encender 3 de muro; se puede llevar junto a una llave. Ver [antorchas.md](antorchas.md) |
| `W` `Q` | Muro con antorcha apagada / encendida | Una sola casilla libre al lado; a la apagada hay que llegar en línea recta |
| `1`–`5` | Muro destructible: golpes que aguanta | Cada choque de frente le quita un golpe; al romperse queda libre |
| `c d e f h` | Barrotes (grupo). Minúscula = empiezan **abiertos**; mayúscula = **cerrados** | Deben cerrar un pasillo (muro o borde a ambos lados) |
| `p q t v w` | Botón: muro con botón en la cara que da a su casilla libre | **Exactamente una casilla libre al lado**. Al chocar de frente cambia sus grupos de barrotes (hay que decir cuáles, ver 4) |
| `6 7 8 9` | Teletransporte: parejas con el mismo número | **Exactamente dos** casillas por número. Cada una con un muro o el borde del suelo al lado. El cubo sale con el mismo rumbo y no puede girar en la de llegada |
| `=` | Puente colgante | En fila recta, con vacío `~` a ambos lados y suelo en los dos extremos. Cada casilla aguanta 4 salidas del cubo; después cae el puente entero. Un pisotón lo tira al instante |
| `s` | Power up de velocidad | Para el resolvedor es suelo |

### Amenazas (enemigos y trampas)

| Carácter | Significado | Notas |
|---|---|---|
| `x` | Perseguidor | Va a por el cubo |
| `z` | Obstáculo | Para el resolvedor es un **muro** (hay que rodearlo). A veces saca pinchos al pararse |
| `i j k m n` | Patrulleros | Necesitan **ruta** (ver 4). La ruta solo pasa por casillas libres, no toca `A`, `B` ni pinchos y tiene al menos 3 salidas (una lateral) |
| `T` | Torreta | Deambula y dispara un láser corto si ve al cubo en su fila o columna a ≤ 4 casillas |
| `P` | Plantador | Agrieta el suelo a su paso (pozo durante 6 s) |
| `V` | Planta carnívora | No se mueve: es un **muro** que muerde con aviso a 3 casillas o menos. Solo muerde donde se puede esquivar con un giro: ponla en salas o cruces, junto al recorrido y sin cortar el paso |
| `^` | Pinchos | Salen cada 3-8 s durante 1 s. Los enemigos no los pisan |
| `L` | Cañón láser (es un muro) | **Exactamente una casilla libre al lado**: dispara hacia ella en línea recta |
| `M` | Cañón de bombas (es un muro) | Alcance 10 casillas en cualquier dirección (configurable, ver 4). Necesita alguna casilla libre a su alcance |

Cada enemigo del mapa es un **punto de origen**: lo crea al empezar y lo regenera un rato después
de destruirlo.

---

## 3. Reglas de diseño (lo que comprueba el validador)

1. **Todas las filas con la misma longitud** (rellena con `#` o `~`).
2. Una `A` y una `B`.
3. **Debe tener solución** con las reglas del cubo (sin contar enemigos móviles; obstáculos `z`,
   cofres y cañones cuentan como muros, pinchos y power ups como suelo). El nivel tiene que poder
   resolverse **sin abrir cofres**.
4. Botones: una sola casilla libre al lado y con barrotes asignados.
5. Barrotes: cerrando un pasillo.
6. Teletransportes: por parejas, con muro o borde al lado, y sin dejar al cubo encajonado al salir.
7. Puentes `=`: rectos, vacío a los lados, suelo en los extremos.
8. Cañones láser: una sola casilla libre al lado.
9. Cañones de bombas: alguna casilla libre a su alcance.
10. Patrulleros: ruta válida (ver la tabla de amenazas).

### Recomendaciones (no las obliga el validador)

- **Tamaño y dificultad progresivos**: los niveles actuales crecen un 15-20 % de casillas cada uno
  y alternan forma **apaisada** y **vertical**. Referencias actuales: nivel 1 = 9×5 y 1 giro;
  nivel 11 ≈ 21 giros; nivel 41 ≈ 34; nivel 111 ≈ 94; el mayor mide 108×58.
- Los mapas pequeños caben enteros en pantalla; en los grandes la cámara sigue al cubo.
- Bordea el mapa con `#` (o `~` si es un nivel de islas flotantes).
- Cada mecanismo que pongas debería ser **imprescindible** (si quitas el botón, la llave o el
  teletransporte, el nivel no se puede resolver) o un **atajo claro**.
- Deja **fondos de saco** fuera del recorrido óptimo: ahí van el cubito dorado y los cofres.
- Presentación de amenazas en la progresión actual: pinchos en el 19, plantas carnívoras en el
  21, torretas en el 22, láseres en el 25, plantadores en el 28, bombas en el 38. No uses en un nivel temprano algo que el jugador
  aún no conoce.
- En los niveles 10, 20, 30… hace falta un muro `#` contra el que el cubo pueda chocar de frente al
  fondo de un callejón (ahí se pone la tienda).

---

## 4. Formato del archivo de entrega

Un archivo de texto plano por nivel, con extensión **`.nivel`**, en la carpeta
**`docs/niveles/`** del repositorio (o pásamelo directamente en el chat). Se edita con cualquier
editor de texto con **fuente monoespaciada** (para que las columnas cuadren).

Estructura: una cabecera de campos `clave: valor`, el mapa entre las líneas `mapa:` y `fin`, y
secciones opcionales. Las líneas que empiezan por `//` son comentarios.

### Campos

| Campo | Obligatorio | Valores | Ejemplo |
|---|---|---|---|
| `nombre` | Sí | Texto en español (sin comillas) | `nombre: El cruce` |
| `nombre_en` | No | Nombre en inglés (si falta, en inglés sale el español) | `nombre_en: The Crossing` |
| `posicion` | Sí | `sustituye N` (reemplaza el nivel N) o `despues N` (lo inserta tras el N; ver 6) | `posicion: sustituye 42` |
| `rumbo` | Sí | `derecha`, `izquierda`, `arriba`, `abajo` | `rumbo: derecha` |
| `giros` | No | Los giros que **esperas**; si el resolvedor da otro número, te aviso | `giros: 12` |
| `amenazas` | No | `a mano` (por defecto: se respetan las que pongas) o `auto` (las reparte `balance_threats.py` según el número de nivel; desde el 14) | `amenazas: a mano` |
| `tema` | No | `suelo / muro [/ base]` con nombres del catálogo de bloques (ver 5) | `tema: sand / sandstone` |
| `camara` | No | Distancia de la cámara (si no, la máxima) | `camara: 14` |
| `cubito` | No | Casilla `x,z` del cubito dorado (si no, se calcula) | `cubito: 3,5` |
| `cofres` | No | Lista de casillas `x,z` (si no, se calculan; vacío = sin cofres) | `cofres: 7,3  15,1` |
| `inicios` | No | Casillas de inicio extra `x,z` (si no, se calculan; vacío = ninguna) | `inicios: 20,4` |

Los nombres de los campos admiten tildes (`posición`, `cámara`). Pon `notas:` al final: una línea de
notas que empiece por el nombre de un campo seguido de dos puntos se tomaría como ese campo.

### Secciones (solo si el mapa usa ese elemento)

```text
botones:
p = cd        // el botón p cambia los grupos de barrotes c y d
q = e

patrullas:
i = R3 D2 L3 U2   // tramos rectos desde su casilla: R derecha, L izquierda, U arriba, D abajo
j = D6            // si acaba donde empieza es circular; si no, de ida y vuelta

bombas:
19,13 = mira abajo           // hacia dónde mira en reposo
35,16 = mira izquierda, alcance 8

zonas:                       // materiales por zonas (transiciones de tema)
0,0 14x16 = grass / stone_bricks       // x,z anchoxalto = suelo / muro
14,0 10x16 = grass_dry / stone

notas:
Texto libre: la idea del nivel, qué debe aprender el jugador, trucos, etc.
```

### Ejemplo completo

```text
// docs/niveles/el-cruce.nivel
nombre: El cruce
posicion: despues 12
rumbo: derecha
giros: 16
amenazas: a mano

mapa:
#############
#A.....#...y#
#.####.#.####
#......C....#
#.##.#####.##
#..#.x...#..#
##.#####.####
#p.......Y.B#
#############
fin

botones:
p = c

notas:
Los barrotes C cortan el paso a la llave amarilla. Hay que bajar al botón p de abajo
a la izquierda para abrirlos, subir a por la llave y volver a la puerta Y junto a la
meta. El perseguidor ronda el pasillo del centro. Sin el botón o sin la llave no hay
solución (comprobado con el resolvedor: 16 giros, 96 pasos).
```

### Alternativa: hoja de cálculo

Si prefieres dibujar en una cuadrícula visual, usa una hoja de cálculo con **una casilla por
celda** (columnas estrechas, colorea con formato condicional si quieres) y expórtala a **CSV**.
Pon los campos de la cabecera en las primeras filas (`nombre;El cruce`), el mapa debajo, desde una
fila que diga `mapa` hasta una que diga `fin`, con un carácter por celda (**celda vacía = suelo
`.`**), y cada sección como una fila con su nombre seguida de filas `izquierda;derecha` (`p;cd`,
`i;R3 D2 L3 U2`, `19,13;mira abajo`). El separador puede ser `;` o `,`.

---

## 5. Materiales disponibles (`tema` y `zonas`)

`grass`, `grass_flowers`, `grass_dry`, `dirt`, `stone`, `stone_bricks`, `mossy_stone`, `granite`,
`sand`, `sandstone`, `snow`, `ice`, `lava`, `magma`, `fire`, `wood_planks`, `wood_log`, `brick`,
`metal`, `obsidian`, `crystal`, `corrupted`.

Si no indicas `tema`, el nivel lleva el de su zona según su número (zona I prados 1-34, zona II
islas 35-60, zona III desierto y cuevas de cristal 61-75, zona IV territorios corrompidos 76-100,
zona V núcleo enemigo 101-115). La `base` es la roca que se ve bajo las islas flotantes.

---

## 6. Importarlo al juego: `tools/import_level.py`

```bash
# 1. Comprobar y resolver, sin tocar nada
python3 tools/import_level.py docs/niveles/el-cruce.nivel --comprobar

# 2. Escribirlo en el juego
python3 tools/import_level.py docs/niveles/el-cruce.nivel

# «despues N» (insertar) exige confirmarlo
python3 tools/import_level.py docs/niveles/el-cruce.nivel --insertar
```

Lo que hace:

1. **Comprueba el archivo** y te da a la vez todos los errores, con su número de línea: campos,
   caracteres desconocidos, filas de distinta longitud, `A` y `B`, botones, barrotes, patrulleros,
   puentes, teletransportes, cañones, casillas fijadas a mano…
2. **Lo resuelve**: giros mínimos, pasos, en qué casillas girar y, para cada llave, botón,
   teletransporte y muro destructible, si es **imprescindible**, un **atajo** o **no cambia nada**.
   Si pusiste `giros:` y no coincide, te avisa.
3. Con `--comprobar` termina aquí. Si no, **escribe el nivel** en `scripts/levels.gd` con `turns`
   calculado, y además:
   - pone el cubito y la estrella de giros (`place_collectibles.py`) y los cofres, las casillas de
     inicio y la tienda (`place_extras.py`), respetando lo que hayas fijado a mano;
   - con `amenazas: a mano` añade el nivel a `FIXED` de `tools/balance_threats.py` (así no reparte
     amenazas encima); con `auto`, las reparte en ese nivel;
   - añade la traducción del nombre en `scripts/translations.gd` y, si sustituye a un nivel, quita la
     del nombre anterior cuando ya no la usa nadie.
4. **Al insertar** (`despues N`) desplaza los tramos de tema (`THEMES`) y los números de nivel de
   `balance_threats.py` (`FIXED`, `INTRO`, `LIGHT`), y recoloca la tienda de los niveles que pasan a
   ser múltiplo de 10 o dejan de serlo. Te avisa de lo que **no puede arreglar solo**: el mapa del
   selector de niveles tiene un círculo por nivel (115), el progreso guardado va por número de nivel,
   y los textos que citan números de nivel pueden quedarse desfasados. Por eso, mejor `sustituye N`.
5. **Valida todos los niveles** (`level_solver.py validate`) y te enseña la línea del nivel nuevo y
   cualquier error. Tarda uno o dos minutos.

Si algo falla mientras escribe, deja los archivos como estaban. Después, a probarlo en el juego.

### Consejo para iterar rápido

Para comprobar un mapa mientras lo diseñas, sin esperar a entregarlo:

```bash
python3 tools/level_solver.py solve 1,0 \
  "#########" \
  "#A......#" \
  "#######.#" \
  "#######B#" \
  "#########"
```

El primer argumento es el rumbo (`1,0` derecha, `-1,0` izquierda, `0,1` abajo, `0,-1` arriba);
añade `--buttons p=cd,q=e` si hay botones. Y para partir de un laberinto generado con un número de
giros dado: `python3 tools/level_solver.py generate 15 11 8` (ancho y alto impares).
