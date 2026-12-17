# El Guardián de cristal — Diseño del jefe de la zona III (nivel 75)

> **Aparcado, sin borrar** (2026-12-17): el usuario probó las tres fases y no le encaja con el resto del juego; tampoco los
> espejos como puzle sin jefe ([`espejos.md`](espejos.md)). Le dará una vuelta. El combate está completo en la arena de
> pruebas (F11), con aspecto y sonidos provisionales y sin nivel.

## 0. Para empezar la sesión

1. Leer este documento y [`jefe_embestidor_continuar.md`](jefe_embestidor_continuar.md): reglas comunes, qué comparten los
   jefes, niveles de jefe, instalación en el móvil y lo aprendido. Los otros dos diseños
   ([`jefe_embestidor.md`](jefe_embestidor.md), [`jefe_yeti.md`](jefe_yeti.md)) sirven de modelo.
2. Seguir el orden del apartado 10 por donde diga el estado de arriba.

Cuentas que se usan abajo: el cubo **no puede pararse**, tarda 0,40 s por casilla (0,35 de vuelco y 0,05 de pausa),
rebota sin perder tiempo y **no puede girar hacia un muro** (el giro se descarta).

## 1. Idea

Un cristal enorme con un ojo, quieto en el centro de una sala con cuatro espejos. Marca una línea y, al momento,
un rayo la cruza de lado a lado. **El jugador activa un espejo chocando con él, se pone en el carril que lo
alimenta para que el Guardián dispare por ahí y se aparta: el rayo rebota en el espejo y le da.**

En El Embestidor se esquiva y en El Yeti se devuelve; aquí hay que pensar dónde colocarse. Se gana **solo
girando**: las habilidades ayudan, pero no hacen falta.

## 2. Arena (21×11)

```text
#####################
##...............C..#
####.............##.#
####.............##.#
####......N......##.#
#A##..N...K...N..##B#
#.##......N......####
#.##.............####
#.##.............####
#................####
#####################
```

- `K` es el Guardián y `N`, un espejo. `C`, barrotes que abre su derrota.
- Zona del combate: columnas 4 a 16, filas 1 a 9. Entradas, casilla de inicio extra (`2,9`) y cubito dorado
  (`2,1`), como en la arena de El Embestidor. Rumbo inicial, abajo.
- El Guardián y los espejos son sólidos siempre: el cubo rebota en ellos y tocarlos no mata.

Comprobado con `python3 tools/boss_sim/guardian_geometry.py` (no cuenta perseguidores):

| Comprobación | Resultado |
|---|---|
| Casillas libres | 112 |
| Casillas y rumbos sin ningún lado al que girar | 0 |
| Tramos a los que no puede disparar nadie (sitios seguros) | 0 |
| Pasos hasta chocar con un espejo concreto, en el peor caso | 14 (5,6 s) |
| De ahí a su carril, en el peor caso | 5 pasos (2 s) |
| De `A` a `B` con los barrotes abiertos | 4 giros, 34 pasos |

**No mover los espejos sin repetirlo.** Con los de arriba y abajo en las filas 2 y 8, o 3 y 7, quedaba una casilla
encerrada entre el espejo y la pared, o entre el espejo y el Guardián, de la que no se podía salir a los lados.

## 3. El rayo

1. **Elección.** Va al carril por el que **avanza** el cubo: su fila si rueda en horizontal, su columna si rueda
   en vertical. Así un solo giro lo saca de él.
2. **De dónde sale.** Se enciende un cristal en la pared, en un extremo del tramo del cubo. Si ese tramo tiene un
   extremo en la pared y el otro en un espejo o en el Guardián, sale de la pared. Si los dos son pared, del que
   quede a la espalda del cubo. Una entrada de la sala o los barrotes solo valen si el otro extremo no es un muro. Si ninguno lo es (entre un espejo lateral y él), dispara el propio Guardián.
3. **Aviso.** Una línea fina marca **todo el recorrido, con el rebote incluido**, y se va encendiendo. Desde ese
   momento el recorrido ya no cambia: los espejos que toca quedan fijos y brillan.
4. **Disparo.** El rayo ocupa el recorrido entero a la vez durante unos 0,25 s y mata al cubo y a los
   perseguidores que pille.
5. **Descanso** y vuelta a empezar.

El rayo se para en la primera pared, espejo o Guardián que encuentre, y en el borde de la zona: nunca entra en
los pasillos. No apunta a un cubo que esté a 2 pasos o menos de una entrada (`Boss.in_territory`).

**Tiempo mínimo del aviso: 1,05 s.** Son 0,35 de reacción, 0,4 hasta la siguiente casilla y 0,3 para salir del
carril.

## 4. Los espejos

Son de **una sola cara**: plateada por delante, piedra por detrás.

| Estado | Aspecto | Efecto |
|---|---|---|
| **De espaldas** | Piedra mate hacia el Guardián | Para el rayo |
| **Activo** | La cara brilla y mira al Guardián; un aro se va apagando | Si el rayo le llega por su carril, lo desvía contra él |
| **Roto** | Esquirlas en el suelo | Sigue siendo sólido. Vuelve, de espaldas, a los 4 s |

- **Chocar de frente con un espejo lo activa 12 s**, por cualquier lado. Volver a chocar mientras está activo no hace
  nada: si cambiara en cada choque, el cubo lo estropearía al rebotar contra la pared y volver.
- Se rompe al usarlo. Siempre quedan otros tres: el nivel no se puede quedar sin solución.
- En el giro del cubo hay que admitir el espejo como destino, igual que el bloque de hielo
  (`RollingCube._try_advance`). Solo si está de espaldas: activo o roto, girar hacia él no serviría de nada y se descarta.
- Mientras un rayo en marcha pasa por él no cambia ni le corre el tiempo. Si el cubo choca entonces, se activa al acabar
  el disparo.

Cada espejo solo sirve desde un carril, que conviene pintar en el suelo con un reflejo suave cuando está activo:

| Espejo | Carril que lo alimenta | El rayo le llega | Sale hacia | Casillas del rebote |
|---|---|---|---|---|
| Izquierda `6,5` | Columna 6, filas 1 a 4 | De arriba | La derecha | `7,5` a `9,5` |
| Derecha `14,5` | Columna 14, filas 6 a 9 | De abajo | La izquierda | `13,5` a `11,5` |
| Arriba `10,4` | Fila 4, columnas 11 a 16 | De la derecha | Abajo | Ninguna: está pegado a él |
| Abajo `10,6` | Fila 6, columnas 4 a 9 | De la izquierda | Arriba | Ninguna |

El sitio de cada espejo ya está girado respecto al anterior, así que el truco se aprende una vez y vale para los
cuatro. Por el otro lado, el rayo da en la espalda y se para.

## 5. Estados del Guardián

```text
Dormido → Busca → Aviso → Disparo ─┬─ sin rebote → Descanso → Busca
   ▲                               └─ rebote → Golpeado → Descanso → Busca
   └── muere el cubo
```

- **Dormido:** ojo cerrado. Despierta 2 s después de que el cubo entre en la sala.
- **Golpeado:** 2 s sin disparar, inofensivo, con pajaritos alrededor. Pierde una vida y se le quiebra una faceta.
- **Vidas:** 6. Al morir el cubo las conserva y vuelve a dormirse; los espejos quedan de espaldas. Reiniciar el nivel
  lo pone todo de cero.
- **Victoria:** estalla en trozos de cristal, abre los barrotes y suelta 25 monedas la primera vez.

## 6. Fases

Valores de partida, para ajustar jugando y con el simulador:

| | Fase 1 (6 y 5 vidas) | Fase 2 (4 y 3 vidas) | Fase 3 (2 y 1 vidas) |
|---|---|---|---|
| Aviso | 1,40 s | 1,25 s | 1,15 s |
| Descanso entre disparos | 1,2 s | 1,0 s | 0,8 s |
| Espejo activo | 12 s | 11 s | 10 s |
| Novedad | — | **Rayo doble** | **Rayo giratorio** |
| Perseguidores por oleada, según los golpes | 0 y 1 | 1 y 2 | 1 y 1 |

**Rayo doble:** a la vez que el del cubo, otro por el carril de al lado, así que solo vale girar hacia el otro. Solo lo
hace si en todas las casillas por las que pasaría el cubo durante el aviso ese otro lado está libre; si no, rayo
simple. «Libre» son **dos casillas**: con una sola, el cubo rebota en la pared y vuelve al rayo, y un giro no bastaba.
El segundo también puede rebotar en un espejo y dañarlo.

**Rayo giratorio:** cada tres disparos, un rayo sale del ojo y gira como la aguja de un reloj media vuelta, a unos
30 grados por segundo (6 s). Hay que moverse por delante de él o esconderse **a la sombra de un espejo**, que lo para.
Avisa 1 s antes, con una línea fina en la posición inicial y una flecha hacia donde gira, y empieza a 90 grados o más
del cubo, girando hacia él. No daña al Guardián. El script lo probó desde todas las casillas y rumbos: jugando perfecto se
puede huir siempre, incluso a 50 grados por segundo y la vuelta entera. Eso no dice si es justo para una persona.

> Es la parte con más riesgo. Si en el móvil agobia o no se entiende, quitarlo y dejar en la fase 3 el rayo doble con los
> tiempos cortos.

**Perseguidores:** con `BossWaves`, dos madrigueras (`3,5` y `17,7`; delante de `3,3` es zona de entrada y no vale). El rayo los arrolla, así que
también se pueden usar a favor.

## 7. Habilidades

| Habilidad | Contra el Guardián | Contra un espejo |
|---|---|---|
| Dash | Rebota sin daño (`repels_dash`) | Lo activa, como un choque |
| Pisotón | A una casilla, corta el aviso (`take_stomp`) | Activa los que alcance |
| Inmunidad | El cubo atraviesa los rayos | — |

## 8. Aspecto y sonido

- Cristal tallado y alto sobre un pedestal, del color de las cuevas, con un ojo que sigue al cubo. Cabe en una
  casilla por abajo. Que no tape el espejo de arriba ni lo que pasa detrás.
- Cada golpe le deja una faceta rota. En pantalla, nombre y vidas, como los otros jefes.
- El recorrido del rayo debe distinguirse a la primera: línea fina y tenue en el aviso, gruesa y blanca en el disparo.
- **Nada de parpadeos** (al usuario no le gustan) **ni sonidos agudos que chirríen**. Para los cristales, notas graves o
  medias y que se apaguen del todo. Cuidado con `bell` por encima de unos 2000 Hz.
- Sonidos que harían falta: despertar, carga del rayo, disparo, espejo que se activa, rebote, espejo roto, golpe y
  rayo giratorio. Añadirlos **al final** de `tools/make_sfx.py`, para no cambiar los demás.

## 9. Qué hay que tocar

| Dónde | Cambio |
|---|---|
| `scripts/enemies/guardian_boss.gd` (nuevo) | El jefe, sobre `Boss`: elección de carril, estados, fases |
| `scripts/enemies/mirror.gd` (nuevo) | El espejo: cara, estados y cuenta atrás |
| `scripts/enemies/crystal_beam.gd` (nuevo) | Aviso y rayo con su recorrido. Los láseres de `LaserCannon` y `LaserBolt` son proyectiles que avanzan: sirven de referencia, no tal cual |
| `scripts/level.gd` | `"type": "guardian"`, símbolos `K` y `N`, espejos sólidos, trazado del rayo y a quién alcanza |
| `scripts/rolling_cube.gd` | Activar un espejo al chocar, al girar hacia él y con dash |
| `scripts/boss_arena.gd` | Arena `guardian` con la tecla F11 |
| `tools/boss_sim` | Jugador automático y comprobaciones propias, como `yeti.gd` y `lunge.gd` |
| `tools/level_solver.py` | `N` y `K`, como muros. Los barrotes del jefe ya cuentan como abiertos |
| Al montar el nivel | `levels.gd`; `75` en `FIXED` (`tools/balance_threats.py`) y fuera de `SPECS` (`tools/build_zones.py`); enciclopedia con dibujo, textos en español e inglés, consejo, mapa de la pausa y especificación |

Ya existe y vale tal cual: vidas, fases y pajaritos (`Boss`), oleadas, marcador, cámara de la sala (`"view"`),
barrotes, monedas de la primera vez y arenas de pruebas.

**El nivel 75, «El corazón de cristal»** (desde el 2026-12-17 es «El mar de arena», con El Gusano de arena)**:** sustituye al generado y conserva el nombre. Tramo de entrada con la tienda, a
la que se llega **de frente**, y un cofre; casilla de inicio extra a la puerta de la sala. Como en «El ruedo», poner el
cofre en una casilla distinta de las del nivel actual (`19,24`, `21,24` y `3,12`): si no, a quien ya las abriera no le
saldría. Límite de giros a mano, con lo que gaste el jugador automático.

## 10. Orden de trabajo

1. Acordar el diseño.
2. Arena con el Guardián, el rayo simple y su aviso. **Comprobar que esquivar divierte y que se entiende.**
3. Espejos, rebote, golpe y victoria: el combate completo en fase 1. **Probarlo en el móvil.**
4. Simulador. Como mínimo: sin girar, el rayo siempre da; girando 0,35 s después del aviso, siempre hay salida; no
   hay sitios donde el cubo esté a salvo para siempre; y el jugador automático gana solo girando.
5. Fases 2 y 3 y perseguidores, probando cada una por separado.
6. Aspecto, sonidos, habilidades y nivel 75 con lo del apartado 9.

Al acabar, comprobar que los otros dos jefes dan los resultados de referencia de sus documentos y que las pruebas no
han tocado `progress.cfg` ni `settings.cfg`.

Hechos los pasos 1 a 5; del 5 falta la prueba del usuario.

### Cómo probarlo

F11 en cualquier nivel abre y cierra la arena (solo en builds de depuración); en el móvil, `guardian` en
`files/boss_arena.txt` (ver [`jefe_embestidor_continuar.md`](jefe_embestidor_continuar.md), apartado 9). Sin ventana:

```bash
tools/boss_sim/run.sh guardian 0.35 600      # combate solo girando: reacción, segundos, semilla, despistes
DAMAGE=4 tools/boss_sim/run.sh guardian 0.5  # solo la fase 3
tools/boss_sim/run.sh guardian_dodge 4 0.5   # si se puede esquivar, con 4 golpes dados y 0,5 s de reacción
```

| Prueba | Resultado |
|---|---|
| `guardian_dodge 0`, `2` y `4` (0,35 s) | 400 casos cada una: sin girar siempre da y con un solo giro siempre hay salida |
| `guardian_dodge 4 0.5` | Con 0,5 s de reacción, 12 casos de 400 sin salida con un solo giro |
| `guardian 0.35 900 5` | 7 victorias, de 65 a 135 s; 0 a 4 muertes (14 por rayo y 4 por el giratorio) |
| `guardian 0.5 900 7 0.3` (despistado) | 3 victorias, de 211 a 315 s; 12 a 17 muertes |
| `DAMAGE=2 ... guardian 0.5 600 3` | 6 victorias, de 58 a 118 s |
| `DAMAGE=4 ... guardian 0.5 600 3` (fase 3) | 11 victorias, de 25 a 65 s |
| `malos` | Siempre 0 |

El jugador automático sabe cuándo va a disparar el Guardián y planea el golpe perfecto: una persona tardará más.

## 11. Decidido con el usuario (2026-12-16)

1. **Espejos:** chocar con uno lo activa un rato; volver a chocar no cambia nada.
2. **Rayo giratorio:** sí, en la fase 3. Se decide en el móvil si se queda.
3. **Vidas:** 6.
4. **Nivel 75:** el actual se sustituye por el del jefe, hecho a mano.
