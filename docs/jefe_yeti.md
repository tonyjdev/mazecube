# El Yeti — Diseño del jefe de la zona VI (nivel 150)

> **Estado** (2026-12-16): hecho entero, con sus tres fases, perseguidores, sonido, página en la enciclopedia
> y el **nivel 150**, «El techo del mundo». El usuario lo probó entero en el móvil: le
> gustó, pero se le hizo algo fácil y corto, así que se le dio una vida más y se acortaron avisos y jadeos.
> **Falta que pruebe ese ajuste.** La arena de pruebas sigue (**F10** en builds de depuración; no da
> recompensa ni toca el progreso).

## 1. Idea

Un yeti enorme corre por una repisa de hielo alrededor de una plaza abierta al vacío y lanza bolas de
nieve. Donde cae una queda un bloque de hielo. **El jugador choca de frente con el bloque, que sale
deslizándose en línea recta; si llega a la repisa justo debajo del Yeti, lo derriba.** Cinco golpes y se
abre la salida.

Con El Embestidor se provoca al jefe; aquí se le devuelve lo que lanza. Se gana **solo girando**.

## 2. Arena (21×11)

```text
~~~###############~~~
~~~#.............#~~~
~~~#.............#~~~
~~~#.............#~~~
####.............####
#A##.............##B#
#.##.............##.#
#.##.............##.#
#................C..#
######~~~#.#~~~######
~~~~~~~~~###~~~~~~~~~
```

- **Repisas:** los muros de arriba (`z = 0`), de la izquierda (`x = 3`) y de la derecha (`x = 17`). El Yeti
  va por encima y ocupa tres casillas de ancho. No baja a la plaza, así que tocarlo no mata.
- **Vacío abajo**, en dos huecos de tres casillas. Es el riesgo propio de la arena: al golpear un bloque
  hacia arriba, el cubo rebota hacia abajo y hay que girar antes del borde.
- Rumbo inicial: abajo. Casilla de inicio extra en `2,8`. Cubito dorado en el entrante `10,9`.
- `C`, barrotes que abre la muerte del jefe. Madrigueras en `3,3` y `17,3`.
- Suelo de nieve y muros de hielo, como los niveles 130-150.

## 3. Comportamiento

```text
Dormido → Corre por la repisa → Lanza (2 o 3 bolas) → Jadea ─┬─ sin golpe → Corre
                    ▲                                        │
                    └──────── Derribado (inofensivo) ◄───────┘ golpe
```

| Estado | Qué hace |
|---|---|
| **Dormido** | Sentado en el centro de la repisa de arriba. Despierta 2 s después de que el cubo entre en la plaza |
| **Corre** | Se coloca en la repisa, en línea con la casilla a la que va a tirar |
| **Lanza** | Levanta los brazos y la sombra de la bola marca la casilla. **El blanco queda fijado** |
| **Jadea** | Tras la última bola se queda quieto, con la lengua fuera. Es la señal de «ahora» |
| **Derribado** | Tras un golpe cae de espaldas 2 s, intocable y con pajaritos dando vueltas sobre la cabeza (al usuario no le gustó que parpadeara). Se rompen los bloques que queden y cambia de sitio |

**A dónde tira:** a la casilla en la que estará el cubo si no gira, contando los rebotes. Quien no gira,
muere; basta con girar una vez. Si esa casilla no vale (entradas o entrante del cubito), prueba con la
siguiente del recorrido.

**La última bola de cada tanda la tira alineado con el blanco**, y ahí se queda jadeando. Así el bloque que
deja esa bola tiene al Yeti al final de su carril, que es el riesgo que tenía la idea: que no hubiera
ningún bloque con el que darle.

## 4. Bloques de hielo

- **Chocar de frente** con uno lo lanza a 9 casillas/s en el rumbo del cubo, que rebota. Girar hacia un
  bloque pegado también vale, igual que con un jefe aturdido; hoy el juego descartaría ese giro.
- **El bloque desaparece siempre:** contra la repisa, contra un muro, contra otro bloque (se rompen los dos)
  o en el vacío. Nunca hace daño al cubo. Por eso no pueden encerrarlo ni bloquear el nivel.
- **Golpe al Yeti:** el bloque da en la repisa en una de las tres casillas que ocupa. Vale en cualquier
  momento, no solo mientras jadea, salvo si está derribado.
- **Revientan a los perseguidores** que pillen por el camino.
- Como mucho hay 4 a la vez. Cada uno dura 15 s y parpadea los 3 últimos.
- En las columnas con vacío debajo, las bolas solo dejan bloque de `z = 1` a `5`. Así, tras golpear hacia
  arriba, quedan al menos 0,8 s para girar. Más abajo, la bola mata igual, pero se deshace.

## 5. Fases

| | Fase 1 (6 y 5 vidas) | Fase 2 (4 y 3 vidas) | Fase 3 (2 y 1 vidas) |
|---|---|---|---|
| Repisas | Solo la de arriba | Las tres | Las tres |
| Bolas por tanda | 2 | 3 | 3 |
| Aviso de la bola | 1,30 s | 1,15 s | 1,05 s |
| Jadeo | 5,0 s | 4,3 s | 3,8 s |
| Novedad | — | La primera es un **bolón**: marca 3×3 casillas con 1,8 s de aviso y no deja bloque | Al empezar la tanda golpea la repisa y agrieta 3 baldosas |

Las grietas siguen las reglas del Embestidor: 3 como mucho, nunca junto a las entradas ni delante de una
madriguera, y se cierran solas. Salen al azar, a 2 casillas o más del cubo y a 3 o más entre ellas: más
juntas podrían encerrarlo.

En las fases 2 y 3 cada tanda sale de una repisa distinta de la anterior; el Yeti pasa de una a otra
corriendo por las esquinas.

**Perseguidores**, menos que con El Embestidor porque aquí ya hay vacío y bloques:

| Golpes recibidos | 0 | 1 | 2 | 3 | 4 |
|---|---|---|---|---|---|
| Por oleada | 0 | 1 | 1-2 | 1-2 | 1 |

Avisan, duran y descansan igual que los del Embestidor.

### Comprobado con un script

Todas las posiciones y rumbos del cubo en la plaza, con cinco momentos distintos del paso. Se dejan fuera
los casos en que el cubo ya caía solo al vacío en la última fila.

| Comprobación | Resultado |
|---|---|
| Bola de 1,40, 1,25 y 1,10 s: tiempo para reaccionar | Al menos 0,4 s; casi siempre 0,6 o más |
| Bolón de 1,8 s | Al menos 0,4 s |
| Casillas donde un bloque sirve contra la repisa de arriba | 73 de 104 |
| Tras esquivar, pasos hasta golpear hacia arriba, jugando perfecto | 7 como mucho (2,8 s) |
| Lo mismo hacia los lados | 9 como mucho (3,6 s) |

El bolón no puede avisar solo 1,6 s: en la columna del cubito no daría tiempo. **No está comprobado** con
varios bloques, grietas o perseguidores a la vez; eso lo dirá el simulador.

## 6. Reglas

- **Nada cae** a 2 pasos o menos de las entradas (`4,8` y `16,8`) ni a 2 pasos o menos de `10,8`, la casilla
  sobre el entrante del cubito.
- **Al morir el cubo:** vuelve a la casilla de inicio activada, se quitan los bloques y las sombras, y el
  Yeti **conserva el daño**. Reiniciar lo pone todo de cero.
- **La bola mata** solo si el cubo tiene más de medio cuerpo en la casilla marcada. Si la está
  abandonando, la bola se deshace sin dejar bloque.

| Habilidad | Efecto |
|---|---|
| Dash contra un bloque | Lo lanza, igual que un choque |
| Pisotón | Rompe los bloques a su alcance, sin dañar al Yeti |
| Inmunidad | La bola se deshace contra el cubo |

- **Victoria:** cae de la repisa al vacío, suelta 25 monedas la primera vez y se abren los barrotes.
- **Estrellas:** límite de giros provisional, 100, a ajustar con el simulador.

## 7. Aspecto y sonido

- Blanco, peludo y redondeado, con cara y manos azules; unas dos casillas de alto.
- Seis colmillos de hielo en el collar: pierde uno con cada golpe. En pantalla, los mismos seis puntos
  que El Embestidor.
- Sombra redonda que crece y se oscurece hasta el impacto, con el borde rojo.
- Sonidos distintos para lanzar, caer la bola, deslizarse el bloque, fallar y acertar.

## 8. Qué hay que tocar

| Dónde | Cambio |
|---|---|
| `scripts/enemies/boss.gd` (nuevo) | Clase base con lo común a los dos jefes: vidas, fases, `damage()`, zona, entradas, golpe y retirada |
| `scripts/enemies/charger_boss.gd` | Pasa a heredar de ella **sin cambiar cómo juega** |
| `scripts/enemies/yeti_boss.gd`, `snowball.gd`, `ice_block.gd` (nuevos) | El jefe, sus bolas y los bloques |
| `scripts/enemies/boss_waves.gd` | Que acepte cualquier jefe y su propia tabla de oleadas |
| `scripts/level.gd` | Campo `"type"` en `"boss"`, bloques sólidos que se deslizan, jefe fuera de las casillas libres |
| `scripts/rolling_cube.gd` | Golpear un bloque al chocar, al girar hacia él y con dash |
| `scripts/boss_arena.gd`, `scripts/game.gd` | Elegir arena y que el marcador use el jefe que haya |
| `tools/boss_sim` | Jugador automático para el Yeti |

## 9. El nivel 150

- 33×11: una isla amurallada con la salida, la tienda y un cofre, un paso de dos casillas sobre el vacío y la
  plaza, igual que la arena pero 12 casillas más a la derecha. La casilla de inicio extra está a la entrada
  de la plaza: al morir no se repite el camino.
- **Cámara:** en la isla sigue al cubo; en la plaza la enseña entera (`"view"` en el campo `"boss"`).
- **Marcador:** en lugar del número del nivel, el nombre del jefe y sus vidas.
- **Monedas:** 25, solo la primera vez. Se apunta como un cofre abierto en la casilla del Yeti.
- **Estrella de giros:** 100, puesta a mano y confirmada por el usuario. El jugador automático atento gasta de 49 a 85.
- El resolvedor da por abiertos los barrotes del jefe y no comprueba la estrella. Las herramientas que
  colocan cubitos, cofres o amenazas no tocan este nivel, y `tools/build_islands.py` ya no lo genera.
- Conserva el nombre del nivel generado al que sustituye.

Decidido también: seis vidas (`YetiBoss.LIVES`), y en el móvil el nombre de la arena (`yeti`) escrito en `boss_arena.txt`.

## 10. Orden de trabajo

1. Clase base y selección de jefe. Los valores de referencia del Embestidor deben salir iguales.
2. Arena con el Yeti en la repisa de arriba, bolas y bloques que se deslizan. **Comprobar que esquivar y
   devolver bloques divierte.**
3. Golpe, derribo y victoria: el combate completo en fase 1. Probarlo en el móvil.
4. Simulador, fases 2 y 3 y perseguidores.
5. Aspecto, sonido, nivel 150 con su tienda, enciclopedia y traducciones.

## 11. Simulador

Con `--env=LEVEL=1` juega el nivel 150 en lugar de la arena: guarda progreso, así que antes hay que copiar
`progress.cfg` y restaurarlo al acabar.

```bash
tools/boss_sim/run.sh yeti 0.5 1200 2 0.3   # reacción, segundos, semilla, probabilidad de despistarse
tools/boss_sim/run.sh yeti_passive          # tramos rectos sin girar: cuánto tarda en caerle una bola
```

`DAMAGE=4 run.sh yeti ...` empieza con 4 golpes dados y `yeti_passive 4` prueba la fase 3. Resultados con las
tres fases y los perseguidores, en partidas de 20 minutos:

| Prueba | Resultado |
|---|---|
| `yeti_passive` 0, 2 y 4 | 160 tramos cada una, todos reciben una bola; peor, 19,0, 8,7 y 9,1 s |
| Jugador atento (0,35 s, 10 % de despistes) | 9 victorias, de 72 a 171 s; 0 a 6 muertes y 49 a 85 giros |
| Jugador despistado (0,50 s, 30 %), 2 partidas | 5 victorias, de 259 a 499 s; 13 a 34 muertes |
| Solo fase 3 (dos golpes), atento, 15 minutos | 13 victorias, mediana 53 s |
| Última bola de cada tanda | Dejó un bloque útil en 207 de 208 |
| `malos` | 0 |

Con cinco vidas y los tiempos de antes (avisos de 1,40, 1,25 y 1,10 s; jadeos de 5,5, 5,0 y 4,5 s), el atento
ganaba en 62 a 137 s y el despistado en 159 a 432 s.

El jugador automático calcula el camino perfecto: en manos de una persona será más largo. No lanzar más
de cuatro simulaciones a la vez, que se pasan de los 10 minutos.
