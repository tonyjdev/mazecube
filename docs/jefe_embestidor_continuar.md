# El Embestidor — Cómo continuar

Punto de partida para seguir con el jefe en una sesión nueva. Escrito el 2026-12-16. El diseño completo
(arena, estados, fases, reglas) está en [`jefe_embestidor.md`](jefe_embestidor.md): **léelo primero**.
Aquí va lo que no está allí: en qué punto quedó, qué falta, qué puede fallar y cómo comprobarlo.

## 1. Dónde quedó

- Hecho: combate completo con 5 golpes, columnas, aturdimiento, perseguidores por oleadas y victoria, con
  las **fases 1 y 2** (`ChargerBoss.PHASES`). Con 4 golpes sigue en la fase 2: falta la 3.
- **Opinión del usuario:** probó en el móvil la versión de 3 golpes («está muy bien») y pidió 5 golpes y
  perseguidores saliendo de 3 o 4 puntos de las paredes, de 0 a 3 o 4, no de forma constante y en aumento
  con el daño. Esa versión también le parece bien. La fase 2 está instalada en el móvil desde el
  2026-12-16 a las 18:00; **falta saber qué le parece**.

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

1. **¿Qué tal la fase 2?** Si da tiempo a esquivar y a golpearlo, y cuántos giros gastó al ganar (límite
   provisional: 100).
2. **Fase 3.** Recomendación: o baldosas agrietadas o tantos perseguidores, no las dos cosas al máximo.
3. Siguen sin respuesta: mover «Tablones gastados» del 34 al 35 y «Tres puentes» al 36, y conservar el
   daño del jefe al morir el cubo (hecho así por ahora).

Ya decidido (2026-12-16): las oleadas se quedan como están, los perseguidores **siguen persiguiendo** con el
jefe aturdido y la fase 2 usa los tiempos del diseño.

## 3. Qué falta

1. **Fase 3** (apartado 4).
2. **Jefe despierto ante las habilidades.** Hoy:
   - Dash: `take_hit()` lo ignora, pero `RollingCube._try_advance()` ve la casilla libre y el cubo se mete
     dentro del jefe; al acabar el dash, muere. Diseño: rebota sin daño.
   - Pisotón: no hace nada. Diseño: corta el aviso, pero no la embestida.
   - Inmunidad: debería atravesarlo ya (`is_vulnerable()`), sin probar.
3. **Aspecto y sonido:** grietas según el daño, ojos en espiral, marcador con puntos (hoy es texto:
   «El Embestidor  4/5») y sonidos propios (hoy reutiliza `alert`, `dash`, `stomp` y `break`).
4. **Recompensa** de 25 monedas la primera vez.
5. **Nivel definitivo:** pasar la arena a `levels.gd`, herramientas, enciclopedia, traducciones, mapa de la
   pausa y especificación (apartado 7 del diseño). El nombre del jefe no está traducido.
6. **Al terminar, en el móvil:** quitar la arena (apartado 6).

## 4. Fase 3: cómo y qué puede fallar

La fase sale de `damage()` (0 a 4 golpes): fase 1 con 0 y 1, fase 2 con 2 y 3, fase 3 con 4. Los tiempos se
añaden como otra fila de `ChargerBoss.PHASES` (valores en el apartado 4 del diseño); todo lo demás los lee
con `phase()`. `BossWaves.WARN_TIME` es otra cosa: no tocarla.

**Riesgo principal: que el jefe se atasque.** Para embestir a un cubo que cruza su línea necesita estar, como
mínimo, a `_min_charge_distance()`: 2,0 casillas en la fase 1, 2,43 en la 2 y 3,25 en la 3. Por el camino
le bastan `IMPATIENT_CLEARANCE` (2,0); exigir también ahí la distancia de embestida lo encerraba. En la
fase 3 serán 4 casillas en línea recta: comprobarlo con `tools/boss_sim/run.sh lanes 4`.

**Fase 3, agrieta 3 baldosas al chocar con un muro:** usar `level.crack_floor(cell, self)`, como
`Planter`. Ya protege casillas de inicio, meta, cubito, columnas (solo admite suelo `.`) y la del cubo. A
vigilar:
- Un agujero es vacío: el cubo cae y muere. `_contact_time()` y `_clear_of_cube()` creen que rebota en él.
- Para el jefe y los perseguidores es intransitable, y al embestir `_advance_charge()` lo trata como un
  muro (choque y mareo).
- Puede tapar el frente de una madriguera o encerrar al jefe o a un perseguidor. `BossMinion` espera si no
  hay camino; falta probarlo.
- `can_crack()` no protege las casillas junto a las entradas de la sala. El cubo no puede pararse, así que
  caería al salir del pasillo: hay que excluirlas con `in_territory()`.
- El jefe aturdido junto a un agujero puede quedar sin acceso: comprobar que siempre se le puede golpear.

**No romper:** siempre debe haber margen para esquivar (`MIN_CONTACT_TIME` menos 0,7 s; por debajo de
0,35 s es injusto) y se debe poder ganar solo girando, sin habilidades.

## 5. Cómo probarlo

**Jugando en el PC:** F9 en cualquier nivel abre y cierra la arena (solo en builds de depuración).

**Simulando**, sin ventana (Godot es un Flatpak: no puede escribir en `/tmp`):

```bash
tools/boss_sim/run.sh fight 0.35 1200 5   # reacción, segundos, semilla; un 5.º argumento vacío: pasea
tools/boss_sim/run.sh lanes 4             # atascos, con 4 golpes ya dados
```

`lanes` no simula las oleadas: mide solo al jefe. `tools/boss_sim` lleva `.gdignore`, así que ni se importa
ni va en el APK. Para capturas, lanzar `fight.tscn` con ventana y `SHOTS=1` (salen en `.godot/shots`).

Valores de referencia con la versión actual:

| Prueba | Resultado |
|---|---|
| `lanes 0` (fase 1) | 252 casos, 0 fallos, mediana 6,4 s, peor 20,5 s |
| `lanes 2` (fase 2; `lanes 4` es igual hasta que haya fase 3) | 252 casos, 0 fallos, mediana 6,8 s, peor 24,3 s |
| `fight`, 24 partidas de 20 min (0,50 s) | 52 victorias, mediana 6 min y medio, 575 muertes (436 por perseguidores) |
| Avisos en 20 min | De 94 a 116. **Muchos menos significa que el jefe se atasca**; `TR=1` traza la partida |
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
- **Aturdido 5 s, no 4:** había golpes a los 3,9 s. La fase 2 lo baja a 4,5 y la 3, a 4: vigilarlo.
- **No pisa las casillas junto a las entradas:** mataría al cubo al salir del pasillo.
- **Los perseguidores se van solos** porque, sin habilidades, el cubo no puede matarlos.
