# Jefes — Cómo continuar

Punto de partida para una sesión nueva. Actualizado el 2026-12-17. **Hay cuatro jefes,
cada uno con su nivel:** El Embestidor (34), El Yeti (60) y El Gusano de arena (75, [`jefe_gusano.md`](jefe_gusano.md)), y La
Hidra (100, [`jefe_hidra.md`](jefe_hidra.md)), todos aprobados. El Guardián de cristal y los espejos sin
jefe ([`espejos.md`](espejos.md)) están aparcados.
Los diseños, que sirven de modelo para el siguiente, están en [`jefe_embestidor.md`](jefe_embestidor.md) y
[`jefe_yeti.md`](jefe_yeti.md).

## 1. Niveles de jefe

- Se hacen a mano en `levels.gd`: tramo de entrada con tienda y cofre, casilla de inicio a la puerta de la sala
  y el campo `"boss"` (`name`, `type`, `area`, `opens`, `burrows` y `view`, la zona que la cámara enseña entera).
- A la tienda hay que llegar **de frente**: el cubo no puede girar hacia un muro. Necesita suelo en línea con ella
  (el validador lo comprueba).
- `star_turns` se pone a mano. El resolvedor y las herramientas que colocan cosas ya respetan estos niveles;
  hay que añadir el número a `FIXED` en `tools/balance_threats.py` y quitarlo del generador.

## 2. Lo siguiente

El jefe final. La planta carnívora ya está repartida por las zonas I y II ([`planta_carnivora.md`](planta_carnivora.md)).
Ideas que no se han usado: **El Devorador** (se come el suelo; al usuario le gustó), **La Masa corrompida** (rebota como el cubo y
se parte en trozos), **El Ilusionista**, que salta entre portales y saca copias (solo el verdadero
tiene sombra) y al que se golpea por la espalda entrando por el portal emparejado.

Otras: **Tu Sombra**, un cubo que repite el recorrido con retraso y se atrapa con barrotes, y **El
Núcleo** (zona V, 115), en tres fases: apagar escudos, empujarle bombas y huir.

**No le gusta que los enemigos parpadeen** ni los sonidos agudos que chirrían. Un jefe golpeado lleva pajaritos
dando vueltas (`Boss._build_birds`) y los perseguidores que huyen se ponen pálidos.

## 3. Orden de trabajo (el que funcionó)

1. Documento de diseño `docs/jefe_<nombre>.md`: idea, arena, estados, fases, reglas. Acordarlo antes de
   programar.
2. Arena de pruebas con el ataque básico. Comprobar que esquivar divierte, antes de nada más.
3. Cómo se le daña y victoria, con una sola fase. Probarlo en el móvil.
4. Simulador propio y fases siguientes.
5. Aspecto, sonido y nivel definitivo.

**Reglas que valen para cualquier jefe:**
- Se puede ganar **solo girando**; las habilidades ayudan, pero no hacen falta.
- El cubo **no puede pararse** y tarda 0,40 s por casilla: todo peligro se avisa y deja al menos 0,35 s de
  reacción, además de 0,4 s hasta la siguiente casilla y 0,3 s para salir de la línea.
- No puede haber sitios donde el cubo esté a salvo para siempre, ni el nivel quedarse sin solución.
- Nada mortal junto a las entradas de la sala, y la casilla de inicio extra, a la entrada.
- Al usuario le gustan los perseguidores por oleadas, en aumento con el daño y con descansos.

## 4. Qué es común a los jefes

- `Boss` (`scripts/enemies/boss.gd`): vidas, fases, zona, entradas, golpe y lo que necesitan `BossWaves` y el
  marcador. `ChargerBoss` y `YetiBoss` heredan de ella.
- `Level.boss` es el jefe del nivel y `"type"`, en el campo `"boss"`, dice cuál (por defecto, el Embestidor).
- `BossWaves` sirve para cualquiera: cada jefe da sus cantidades en `wave_sizes()`.
- `BossArena.ARENAS` y `BossArena.KEYS`: una arena y una tecla por jefe.
- En `tools/boss_sim`, `fight` y `lanes` son del Embestidor; `yeti` y `yeti_passive`, del Yeti; `guardian` y `guardian_dodge`, del
  Guardián.

## 5. El Embestidor: dónde quedó

Combate completo, con su nivel, sonidos propios y página en la enciclopedia: 5 golpes, tres fases
(`ChargerBoss.PHASES`), columnas, aturdimiento, oleadas, grietas y victoria.

Decidido: los perseguidores siguen persiguiendo con el jefe aturdido, y en la última vida salen 2 como mucho
en lugar de 4, para compensar las grietas.

| Archivo | Qué tiene |
|---|---|
| `scripts/enemies/charger_boss.gd` (nuevo) | El jefe: estados, acecho, impaciencia, embestida, golpes |
| `scripts/enemies/boss_waves.gd` (nuevo) | Madrigueras y oleadas |
| `scripts/enemies/boss_minion.gd` (nuevo) | Perseguidor de madriguera, sobre `Chaser` |
| `scripts/boss_arena.gd` (nuevo) | Datos de la arena, fuera de `Levels.LIST` |
| `scripts/level.gd` | Símbolos `I` y `J`, columnas, `defeat_boss()`, `add_enemy()`, `remove_enemy()`, `destroy_minion()` |
| `scripts/game.gd` | Abrir la arena (F9), vidas en el rótulo, sin recompensa ni progreso |
| `scripts/rolling_cube.gd` | Girar y chocar contra un jefe aturdido lo golpea |
| `scripts/enemies/enemy.gd` | `indestructible`, `is_stunned()`, `take_hit()` |
| `scripts/follow_camera.gd` | `frame_level()` con el tablero entero |
| `scripts/abilities.gd` | Los perseguidores del jefe no sueltan monedas |
| `tools/boss_sim/` (nuevo) | Simulador (apartado 8) |

## 6. El Embestidor: ante las habilidades

Despierto, un dash contra él rebota sin daño (`Enemy.repels_dash`), un pisotón le corta el aviso pero no la
embestida (`Enemy.take_stomp`) y el cubo inmune lo atraviesa. Aturdido, dash y pisotón le quitan una vida.

## 7. El Embestidor: si hay que ajustarlo

La fase sale de `damage()` (0 a 4 golpes): fase 1 con 0 y 1, fase 2 con 2 y 3, fase 3 con 4. Los valores
están en `ChargerBoss.PHASES` y todo los lee con `phase()`. `BossWaves.WARN_TIME` es otra cosa.

**Riesgo principal: que el jefe se atasque.** Para embestir a un cubo que cruza su línea necesita estar, como
mínimo, a `_min_charge_distance()`: 2,0 casillas en la fase 1, 2,43 en la 2 y 2,9 en la 3. **No debe pasar
de 3**: con 4 hay huecos donde nunca puede atacar. Por el camino le bastan `IMPATIENT_CLEARANCE` (2,0).
Tras cambiar tiempos, pasar `lanes` y `lunge` con 0, 2 y 4.

**Grietas** (`_crack_floor()`): no añadir casillas sin excluir las entradas y las madrigueras. Un agujero es
vacío: el jefe frena en el borde (`_shorten_lane()`) y los perseguidores esperan si no hay camino.

**No romper:** siempre debe haber margen para esquivar (`min_contact` menos 0,7 s; por debajo de
0,35 s es injusto) y se debe poder ganar solo girando, sin habilidades.

## 8. Cómo probarlo

**Jugando en el PC:** F9 en cualquier nivel abre y cierra la arena (solo en builds de depuración).

**Simulando**, sin ventana (Godot es un Flatpak: no puede escribir en `/tmp`):

```bash
tools/boss_sim/run.sh fight 0.35 1200 5   # reacción, segundos, semilla; un 5.º argumento vacío: pasea
DAMAGE=4 tools/boss_sim/run.sh fight 0.5  # cada combate empieza con 4 golpes dados: solo la fase 3
tools/boss_sim/run.sh lanes 4             # atascos, con 4 golpes ya dados
```

`lanes` no simula las oleadas: mide solo al jefe. `tools/boss_sim` lleva `.gdignore`, así que ni se importa
ni va en el APK. Para capturas, lanzar `fight.tscn` con ventana y `SHOTS=1` (salen en `.godot/shots`).

Valores de referencia con la versión actual:

| Prueba | Resultado |
|---|---|
| `lunge 0`, `2` y `4` (cornadas) | 870, 1376 y 1376 casos; sin girar siempre da y siempre se puede esquivar |
| `lanes 0` (fase 1) | 252 casos, 0 fallos, mediana 3,5 s, peor 16,5 s |
| `lanes 4` (fases 2 y 3) | 252 casos, 0 fallos, mediana 4,1 s, peor 21,6 s |
| Antes de la cornada: `fight`, 16 partidas de 20 min (0,50 s) | 37 victorias, mediana 6 min, 342 muertes (260 por perseguidores, 0 por agujeros) |
| `DAMAGE=4 ... fight`, 8 partidas (solo fase 3) | 80 victorias, mediana 74 s, 80 golpes de 120 aturdimientos |
| Avisos en 20 min | De 90 a 117. **Muchos menos significa que el jefe se atasca**; `TR=1` traza la partida |
| `malos` | Siempre 0 (posiciones o listas de enemigos incoherentes); si no, imprime el motivo (`TR MALO`) |

Las partidas no se repiten igual ni con la misma semilla: comparar varias. Si `run.sh` tarda 10 minutos,
mirar si hay un error de compilación.

El jugador automático esquiva a los perseguidores con torpeza: sirve para comparar versiones, no para
decidir la dificultad.

**Después de cambiar algo, comprobar también:** golpe por choque, giro, dash y pisotón; reiniciar a mitad
de combate (5/5, cuatro columnas, sin perseguidores); victoria con perseguidores fuera; que cargan niveles
normales con enemigos (16, 60, 115), y que no cambian `progress.cfg` ni `settings.cfg` (`md5sum` antes y
después, en `~/.var/app/org.godotengine.Godot/data/godot/app_userdata/Maze Cube/`).

## 9. Móvil

```bash
flatpak run org.godotengine.Godot --headless --path . --export-debug "Android" build/android/mazecube-debug.apk
ADB=~/Android/Sdk/platform-tools/adb
$ADB kill-server; $ADB start-server; sleep 6; $ADB devices   # exportar corta la conexión
$ADB -d install -r build/android/mazecube-debug.apk
```

Para abrir una arena en el móvil hay que crear `files/boss_arena.txt` (`yeti`, `embestidor`, `guardian`, `espejos` o `gusano`). Mientras exista,
cualquier nivel abre esa arena y no se pueden jugar los normales. Desde el 2026-12-16 no está.

```bash
$ADB -d shell "run-as com.tonyjdev.mazecube sh -c 'echo yeti > files/boss_arena.txt'"   # activar
$ADB -d shell "run-as com.tonyjdev.mazecube rm files/boss_arena.txt"                    # quitar
```

## 10. Lo aprendido

- **Cuatro columnas alternadas, no seis en rejilla:** con seis casi no se podía provocar al jefe.
- **El jefe prevé los rebotes del cubo** y se aposta junto a su carril. Imitando su movimiento se quedaba
  pasivo.
- **Impaciencia a los 5 s**, y a los 10 se acerca más. Sin ella no atacaba a un cubo que va y viene en un
  hueco corto. Si se acerca antes de tiempo, se disparan las muertes por contacto.
- **Aturdido 5 s, no 4:** había golpes a los 3,9 s. La fase 2 lo baja a 4,5 y la 3, a 4: en la 3 el
  jugador automático ha llegado a golpear a los 4,0 s, justo al límite.
- **No pisa las casillas junto a las entradas:** mataría al cubo al salir del pasillo.
- **Los perseguidores se van solos** porque, sin habilidades, el cubo no puede matarlos.
- **Exigir la distancia de ataque solo en la casilla desde la que ataca**, no por el camino: si no, se queda
  encerrado. Y probar cada fase por separado: unas décimas en los tiempos bastan para que se atasque.
