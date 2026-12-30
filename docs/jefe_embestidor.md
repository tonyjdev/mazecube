# El Embestidor — Diseño del jefe de la zona I (nivel 25)

> **Estado** (2026-12-16): hecho entero, con su nivel: el **25, «El ruedo»**, el último de la zona I. Aprobado por
> el usuario, con la cornada que pidió (apartado 3). La arena de pruebas sigue (**F9** en builds de depuración; no da
> recompensa ni toca el progreso). Cómo seguir con los jefes: [`jefe_embestidor_continuar.md`](jefe_embestidor_continuar.md).

## 1. Idea

Una esfera roja enorme, con los ojos del perseguidor, en una sala abierta con cuatro columnas. Solo
sabe embestir en línea recta. **El jugador la lleva a estrellarse contra una columna y, mientras está
aturdida, choca de frente con ella.** Cinco golpes y se abre la salida. Desde el primero, además, salen
perseguidores de las paredes.

Se gana **solo girando**: las habilidades ayudan, pero no hacen falta.

## 2. Arena (21×11)

```text
#######I#####I#######
##...............C..#
####.............##.#
####..I..........##.#
####..........I..##.#
#A#I......J......I#B#
#.##..I..........####
#.##..........I..####
#.##.............####
#................####
#######I#####I#######
```

- **Columnas con pinchos** cortos, para que se entienda que ahí se hace daño (2026-12-25). Al cubo no lo dañan. Las cuatro
  del centro se rompen y vuelven a salir. Las seis encajadas en las paredes (dos arriba, dos abajo y una a cada lado),
  de piedra oscura, aturden igual y **no se rompen** (campo `fixed_columns` del jefe). Se probó a ponerlas sobre el suelo,
  junto a la pared, pero dejaban un hueco ante la entrada donde el cubo rebotaba a salvo para siempre.
- `I` columna y `J` jefe son **símbolos nuevos**. `C` son barrotes cerrados que abre la muerte del jefe.
- Cuatro madrigueras en las paredes: `10,0`, `17,7`, `10,10` y `3,4` (en el mapa son muro normal; van en
  el campo `burrows` del jefe).
- Rumbo inicial: abajo. Casilla de inicio extra en `2,9`, a la entrada. Cubito dorado en `2,1`.
- El pasillo de entrada y el hueco del cubito son **refugio**: el jefe no sale de la sala (columnas
  x = 4 a 16) ni ve al cubo fuera de ella. Para salir del hueco del cubito hay que volver a la fila 1.

Comprobado con un script y con `tools/level_solver.py`:

| Comprobación | Resultado |
|---|---|
| Recorrido de `A` a `B` con los barrotes abiertos y sin combate | 4 giros, 34 pasos |
| Posiciones en un carril de embestida sin ninguna casilla libre a un lado | 0 |
| Formas de cebar cada columna (jefe a 4 casillas o más) | 21 cada una |
| Tras apartarse, pasos hasta golpear al jefe, jugando perfecto | 6 como mucho (2,4 s) |

Si se mueven las columnas, hay que repetirlo: con seis columnas en rejilla casi no quedaba sitio para
el jefe, el cubo y la columna en la misma línea.

## 3. Comportamiento

```text
Dormido → Acecho → Aviso → Embestida ─┬─ columna → Aturdido ─┬─ golpe → Retirada → Acecho
             ▲                        │                      └─ sin golpe ─────────→ Acecho
             └────── Mareo corto ◄────┴─ muro
```

| Estado | Qué hace |
|---|---|
| **Dormido** | En el centro, con los ojos cerrados. Despierta 2 s después de que el cubo entre en la sala |
| **Acecho** | Busca ponerse en el carril del cubo, previendo sus rebotes, más lento que él (0,6 s por casilla). Guarda las distancias: 2,5 casillas, o 5 si lo tendría de frente. Mata al tocarlo |
| **Aviso** | Se para, tiembla, se enciende y marca en rojo el carril. **La dirección queda fijada** |
| **Embestida** | Línea recta hasta chocar con una columna o con el límite de la sala. Mata al tocarlo |
| **Mareo corto** | Contra un muro: 0,6 s parado. No se le puede dañar, y sigue matando |
| **Aturdido** | Contra una columna, que se rompe. No mata, es sólido y el cubo rebota en él |
| **Retirada** | Tras un golpe: 1,2 s (o más, hasta estar lejos del cubo) inofensivo e intocable mientras rueda a la casilla más alejada |

**Cuándo embiste:** el cubo está en su fila o columna, sin nada en medio, y **avanza a lo largo de esa
línea**. Si solo la cruza, no embiste. Además tiene que darle tiempo a apartarse: el jefe calcula cuándo
lo alcanzaría si no girase (contando los rebotes) y solo avisa si el tiempo es suficiente (apartado 4).

**Cornada:** si el cubo va a pasar por una casilla pegada a la del jefe, este se agacha hacia atrás, gruñe, marca
esa casilla en rojo y salta a ella justo cuando el cubo estaría entrando. Si el cubo no gira, siempre le da.
Solo la da si quedan 0,55 s o más para girar (0,50 en la fase 2 y 0,45 en la 3) y hay hacia dónde. El aviso dura
entre 0,70 y 0,97 s. Después se queda mareado 0,6 s y descansa 5, 4 o 3 s según la fase. Un pisotón la corta.

**Impaciencia:** si lleva 5 s viendo al cubo sin embestir, lo hace también cuando solo cruza su línea,
con el mismo aviso y margen. Sin esto, yendo y viniendo por un hueco corto no atacaba nunca. A partir de
los 15 s alterna 5 s de acecho normal y 5 de impaciencia, por si acercándose no encuentra sitio.

**Entradas:** no pisa las casillas a 2 pasos o menos del pasillo ni del hueco del cubito. El cubo no
puede pararse, así que lo mataría sin remedio al salir.

### Perseguidores

Salen por oleadas, más cuanto más dañado está el jefe. En la última vida son menos, porque además se
agrieta el suelo:

| Golpes recibidos | 0 | 1 | 2 | 3 | 4 |
|---|---|---|---|---|---|
| Perseguidores por oleada | 0 | 1 | 1-2 | 2-3 | 1-2 |

- **Aviso:** la boca de la madriguera se enciende en rojo y asoman unos ojos 1,2 s antes. Salen de uno en
  uno, cada uno de una madriguera, y nunca con el cubo a 3 pasos o menos.
- **Duran 12 s** y vuelven solos a la madriguera más cercana: sin habilidades, el cubo no puede con ellos.
  Cuando se han ido todos hay un descanso de 5 a 8 s sin ninguno.
- **El jefe los arrolla** si los pilla embistiendo. Dash y pisotón también los revientan. No sueltan
  monedas, porque serían infinitas.
- **Respiro:** un golpe al jefe o la muerte del cubo cortan la oleada. Los que quedan huyen pálidos,
  inofensivos. Con el jefe aturdido no sale ninguno nuevo, pero los que ya estaban siguen persiguiendo.
- No salen de la sala ni pisan las casillas junto a sus entradas, igual que el jefe.

## 4. Fases

| | Fase 1 (5 y 4 vidas) | Fase 2 (3 y 2 vidas) | Fase 3 (1 vida) |
|---|---|---|---|
| Aviso | 1,00 s | 0,85 s | 0,80 s |
| Velocidad (casillas/s; el cubo, 2,5) | 6 | 6,5 | 7 |
| Tiempo mínimo hasta alcanzar al cubo | 1,2 s | 1,1 s | 1,1 s |
| Aturdido | 5,0 s | 4,5 s | 4,0 s |
| Margen mínimo para reaccionar | 0,5 s | 0,4 s | 0,4 s |
| Novedad | — | Si falla contra un muro, vuelve a avisar enseguida | Al chocar con un muro agrieta 3 baldosas, como el plantador |

**Grietas de la fase 3:** la baldosa del choque y las de los lados (o, si no valen, las de detrás). Tardan
2,6 s en hundirse y el agujero dura 6 s. Como mucho hay 3 a la vez, y nunca junto a las entradas ni delante
de una madriguera. Si se abre un agujero en el carril del jefe, frena en el borde sin chocar.

El aviso de la fase 3 iba a ser de 0,75 s, pero obligaba al jefe a estar a 4 casillas en línea y en algunos
huecos no las hay: el cubo estaba a salvo para siempre. Con 0,80 s le bastan 3.

El margen es el tiempo que queda en el peor caso, descontando 0,4 s hasta la siguiente casilla y 0,3 s
para salir del carril. Por debajo de unos 0,35 s sería injusto. Con velocidad (`s`) cambiarían las
cuentas, así que no hay power ups en la sala.

**Simulado (5 vidas, con perseguidores y los tiempos de la fase 1)**: un jugador automático que provoca
al jefe y esquiva con torpeza, 120 minutos con 0,35 y 0,50 s de reacción:

| Dato | Resultado |
|---|---|
| Victorias | 16, de 2 minutos y medio a 14; la mediana, casi 6 |
| Muertes | 122, unas 7 u 8 por victoria: 102 por perseguidores y 20 por el jefe |
| Avisos del jefe | 627, uno cada 11 s |
| Golpes tras aturdirlo | 86 de 110 |

Ninguna victoria fue sin morir. Si jugando resulta demasiado duro, lo primero que hay que bajar es el
máximo por oleada (`ChargerBoss.WAVE_SIZES`) o lo que duran (`BossMinion.LIFE_TIME`).

Esos datos son de la versión con solo la fase 1. Con las tres fases, 16 partidas de 20 minutos (0,50 s de
reacción): 37 victorias, mediana de 6 minutos y 176 giros; la más corta, 57. Nadie cayó en un agujero.

Sin perseguidores, los 252 tramos rectos de la arena se probaron sin girar nunca y el jefe acaba atacando
en todos (21 s como mucho en la fase 1 y 24 en la 2 y la 3).

## 5. Reglas

- **Un golpe por aturdimiento**, se dé como se dé. Desde la casilla de al lado basta con girar hacia él
  (hacia un muro, el giro se descartaría).
- **Columnas:** para el cubo son un muro normal; solo las rompe el jefe. Cuando queda una o ninguna,
  de las del centro, las rotas vuelven a salir del suelo a los 4 s (nunca sobre el cubo ni sobre el jefe). Así el nivel no se
  puede quedar sin solución.
- **Al morir el cubo:** reaparece en la casilla de inicio activada. El jefe vuelve al centro y **conserva
  el daño**; las columnas siguen como estaban. Reiniciar el nivel lo pone todo de cero.
- **Choque:** mata a menos de 0,8 casillas. En el carril de al lado (1 casilla) se está a salvo.

| Habilidad | Jefe aturdido | Jefe despierto |
|---|---|---|
| Dash | Quita una vida | El cubo rebota, sin daño para nadie |
| Pisotón | Quita una vida si lo alcanza | Corta el aviso; nada si ya está embistiendo |
| Inmunidad | — | El jefe lo atraviesa sin matarlo |

- **Victoria:** revienta en gotas grandes, suelta 25 monedas la primera vez y se abren los barrotes.
- **Estrellas:** las tres de siempre. Límite de **150 giros**, puesto a mano porque el resolvedor no simula el
  combate: ver lo que gasta el jugador automático en el apartado 9.

## 6. Aspecto y sonido

- Esfera de radio 0,48 (el perseguidor, 0,32), roja y con ceño. Ocupa una sola casilla.
- Lleva una tirita en la cabeza por cada golpe. Arriba en la pantalla, su nombre y las vidas que quedan.
- Golpeado, se retira con pajaritos dando vueltas sobre la cabeza.
- Aturdido: las pupilas dan vueltas y lleva estrellas girando, y se oyen pajaritos. Es la señal de «ahora».
- Sonido distinto para el aviso, el choque con muro y el choque con columna, para reconocerlos de oído.
- El temblor de cámara y la vibración se guardan para columnas y golpes.

## 7. Qué hay que tocar

| Dónde | Cambio |
|---|---|
| `scripts/enemies/charger_boss.gd` (nuevo) | El jefe, sobre `Enemy`: estados, fases y vidas |
| `scripts/enemies/boss_waves.gd`, `boss_minion.gd` (nuevos) | Madrigueras, oleadas y sus perseguidores |
| `scripts/enemies/enemy.gd`, `scripts/level.gd` | `destroy_enemies_at()` y `stomp()` destruyen a cualquier enemigo: hace falta que un enemigo pueda recibir un golpe y sobrevivir |
| `scripts/rolling_cube.gd` | Al rebotar contra un enemigo aturdido, avisarle del golpe |
| `scripts/level.gd` | Símbolos `I` y `J`, columnas que se rompen y vuelven, y barrotes que abre el jefe |
| `scripts/follow_camera.gd` | La arena necesita una distancia de unos **19** para verse entera y el máximo es 13,5. Hecho: `frame_level()` admite ver siempre el tablero entero |
| `scripts/levels.gd` | El nivel, con un campo `boss` (barrotes que abre) |
| `tools/level_solver.py`, `tools/import_level.py` | Aceptar `I`, `J` y los barrotes del jefe (cuentan como abiertos) |
| `tools/balance_threats.py` | Añadir el nivel a `FIXED` |
| Enciclopedia, traducciones, mapa de la pausa, especificación | Página y dibujo del jefe, columnas en el mapa y documentación |

Lo común a futuros jefes (vidas, fases, golpe que no destruye, marcador y barrotes) conviene separarlo
en una clase base **cuando llegue el segundo jefe**, no antes.

## 8. Orden de trabajo

1. Jefe en una arena de pruebas: acecho, aviso, embestida y choque. **Comprobar que esquivar divierte.**
2. Columnas, aturdimiento, golpe y victoria: el combate completo en fase 1.
3. Fases 2 y 3, muerte del cubo y habilidades.
4. Cámara, aspecto, sonido y marcador.
5. Nivel definitivo, herramientas, enciclopedia y ajuste en el móvil.

## 9. El nivel 25, «El ruedo»

- 30×11: un pasillo en zigzag con la tienda y un cofre, y la sala, igual que la arena pero 9 casillas más a la
  derecha. La casilla de inicio extra está a la entrada de la sala.
- Cámara, marcador, barrotes y 25 monedas la primera vez, como en el nivel de El Yeti
  ([`jefe_yeti.md`](jefe_yeti.md), apartado 9).
- «Tablones gastados» pasó del 34 al 35 y «Tres puentes» al 36; desapareció «Islas flotantes», que era generado.
- El jefe conserva el daño al morir el cubo.

Simulado en el propio nivel, tres partidas de 20 minutos con 0,35 y 0,50 s de reacción:

| | Victorias | Duración | Muertes por victoria | Giros |
|---|---|---|---|---|
| Sin la cornada | 8 | 3 a 14 min | 2 a 17 | 89 a 502 |
| Con la cornada | 5 | 6 a 14 min | 8 a 17 | 205 a 492 |

Con ella da unas 50 cornadas por partida, que casi no matan (una muerte de 70), pero estorban para provocarlo:
se aturde menos veces.

Con las seis columnas de las paredes (arena, seis partidas de 20 minutos, 0,50 s de reacción): de 11 victorias a 24, de
90 aturdimientos a 163 y de unas 14 muertes por victoria a unas 5. Es bastante más fácil que antes. Para endurecerlo, quitar columnas de `fixed_columns`.
