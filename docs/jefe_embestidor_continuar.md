# El Embestidor — Cómo continuar

Punto de partida para seguir con el jefe en una sesión nueva. Escrito el 2026-12-16. El diseño completo
(arena, estados, fases, reglas) está en [`jefe_embestidor.md`](jefe_embestidor.md): **léelo primero**.
Aquí va lo que no está allí: en qué punto quedó, qué falta, qué puede fallar y cómo comprobarlo.

## 1. Dónde quedó

- Hecho: combate completo con 5 golpes, columnas, aturdimiento, perseguidores por oleadas y victoria, con
  las **tres fases** (`ChargerBoss.PHASES`).
- **Opinión del usuario:** probó en el móvil la versión de 3 golpes («está muy bien») y pidió 5 golpes y
  perseguidores saliendo de 3 o 4 puntos de las paredes, de 0 a 3 o 4, no de forma constante y en aumento
  con el daño. Esa versión también le parece bien. Las tres fases están instaladas en el móvil desde
  el 2026-12-16 a las 18:12; **falta saber qué le parecen**.

Archivos (los nuevos, con su `.uid`):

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
| `tools/boss_sim/` (nuevo) | Simulador (apartado 5) |

## 2. Antes de empezar: preguntar al usuario

1. **¿Qué tal las fases 2 y 3?** Si da tiempo a esquivar y a golpearlo, y cuántos giros gastó al ganar (límite
   provisional: 100).
2. **¿Bien los perseguidores de la última vida?** Se bajaron de 4 a 2 como mucho al añadir las grietas
   (`BossWaves.MAX_BY_DAMAGE`).
3. Siguen sin respuesta: mover «Tablones gastados» del 34 al 35 y «Tres puentes» al 36, y conservar el
   daño del jefe al morir el cubo (hecho así por ahora).

Ya decidido (2026-12-16): las oleadas se quedan como están, los perseguidores **siguen persiguiendo** con el
jefe aturdido y la fase 2 usa los tiempos del diseño.

## 3. Qué falta

1. **Jefe despierto ante las habilidades.** Hoy:
   - Dash: `take_hit()` lo ignora, pero `RollingCube._try_advance()` ve la casilla libre y el cubo se mete
     dentro del jefe; al acabar el dash, muere. Diseño: rebota sin daño.
   - Pisotón: no hace nada. Diseño: corta el aviso, pero no la embestida.
   - Inmunidad: debería atravesarlo ya (`is_vulnerable()`), sin probar.
2. **Aspecto y sonido:** grietas según el daño, ojos en espiral, marcador con puntos (hoy es texto:
   «El Embestidor  4/5») y sonidos propios (hoy reutiliza `alert`, `dash`, `stomp` y `break`).
3. **Recompensa** de 25 monedas la primera vez.
4. **Nivel definitivo:** pasar la arena a `levels.gd`, herramientas, enciclopedia, traducciones, mapa de la
   pausa y especificación (apartado 7 del diseño). El nombre del jefe no está traducido.
5. **Al terminar, en el móvil:** quitar la arena (apartado 6).

## 4. Fases: si hay que ajustarlas

La fase sale de `damage()` (0 a 4 golpes): fase 1 con 0 y 1, fase 2 con 2 y 3, fase 3 con 4. Los valores
están en `ChargerBoss.PHASES` y todo los lee con `phase()`. `BossWaves.WARN_TIME` es otra cosa.

**Riesgo principal: que el jefe se atasque.** Para embestir a un cubo que cruza su línea necesita estar, como
mínimo, a `_min_charge_distance()`: 2,0 casillas en la fase 1, 2,43 en la 2 y 2,9 en la 3. **No debe pasar
de 3**: con 4 hay huecos donde nunca puede atacar. Por el camino le bastan `IMPATIENT_CLEARANCE` (2,0).
Tras cambiar tiempos, pasar `lanes 0`, `lanes 2` y `lanes 4`.

**Grietas** (`_crack_floor()`): no añadir casillas sin excluir las entradas y las madrigueras. Un agujero es
vacío: el jefe frena en el borde (`_shorten_lane()`) y los perseguidores esperan si no hay camino.

**No romper:** siempre debe haber margen para esquivar (`MIN_CONTACT_TIME` menos 0,7 s; por debajo de
0,35 s es injusto) y se debe poder ganar solo girando, sin habilidades.

## 5. Cómo probarlo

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
| `lanes 0` (fase 1) | 252 casos, 0 fallos, mediana 6,4 s, peor 20,5 s |
| `lanes 2` y `lanes 4` (fases 2 y 3, iguales) | 252 casos, 0 fallos, mediana 6,8 s, peor 24,3 s |
| `fight`, 16 partidas de 20 min (0,50 s) | 37 victorias, mediana 6 min, 342 muertes (260 por perseguidores, 0 por agujeros) |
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

## 6. Móvil

```bash
flatpak run org.godotengine.Godot --headless --path . --export-debug "Android" build/android/mazecube-debug.apk
ADB=~/Android/Sdk/platform-tools/adb
$ADB kill-server; $ADB start-server; sleep 6; $ADB devices   # exportar corta la conexión
$ADB -d install -r build/android/mazecube-debug.apk
```

La arena está **activada** con `files/boss_arena.txt`: mientras exista, cualquier nivel abre la arena y no
se pueden jugar los normales. Para quitarla:

```bash
$ADB shell "run-as com.tonyjdev.mazecube rm files/boss_arena.txt"
```

## 7. Lo aprendido

- **Cuatro columnas alternadas, no seis en rejilla:** con seis casi no se podía provocar al jefe.
- **El jefe prevé los rebotes del cubo** y se aposta junto a su carril. Imitando su movimiento se quedaba
  pasivo.
- **Impaciencia a los 5 s**, y a los 10 se acerca más. Sin ella no atacaba a un cubo que va y viene en un
  hueco corto. Si se acerca antes de tiempo, se disparan las muertes por contacto.
- **Aturdido 5 s, no 4:** había golpes a los 3,9 s. La fase 2 lo baja a 4,5 y la 3, a 4: en la 3 el
  jugador automático ha llegado a golpear a los 4,0 s, justo al límite.
- **No pisa las casillas junto a las entradas:** mataría al cubo al salir del pasillo.
- **Los perseguidores se van solos** porque, sin habilidades, el cubo no puede matarlos.
