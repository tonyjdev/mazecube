# Jefes — Cómo continuar

Punto de partida para una sesión nueva. Actualizado el 2026-12-16. **Lo siguiente es diseñar el segundo
jefe** (apartados 1 a 4). El primero, El Embestidor, se deja como está: su diseño completo está en
[`jefe_embestidor.md`](jefe_embestidor.md), que además sirve de modelo para el documento del nuevo, y aquí
abajo va lo necesario para reutilizarlo (apartados 5 a 10).

## 1. El siguiente jefe: qué se sabe

**No hay nada decidido**: ni nombre, ni idea, ni nivel. Es lo primero que hay que hablar con el usuario.

Si se sigue el orden de las zonas, le toca a la **zona II, «Las tierras salvajes»** (niveles 35-60). El
Embestidor está pensado para el 34, el último de la zona I; por analogía, este iría en el 60, «El techo del
mundo» (hoy, un nivel generado). Lo que ofrece la zona:

- **Aspecto:** islas flotantes que suben de los prados en flor a las cumbres nevadas. En los niveles 57-60,
  suelo de nieve y muros de hielo.
- **Mecánicas propias:** vacío (`~`, el cubo se cae), puentes colgantes (`=`, cada casilla aguanta 4 salidas
  y, si una llega a 0, cae el puente entero; el pisotón lo tira al momento), islas y mesetas sin muros.
- **Ya presentado antes del 60:** llaves, muros destructibles, botones y barrotes, todos los enemigos,
  pinchos, láseres y cañones de bombas. Los teletransportes llegan en el 61.

## 2. Antes de empezar: preguntar al usuario

1. ¿El segundo jefe es el de la zona II, y en qué nivel?
2. ¿Tiene ya una idea, o le propongo dos o tres? Proponer cada una en pocas líneas: qué hace, cómo se le
   daña y qué mecánica de la zona usa.
3. ¿También en una arena de pruebas primero, como El Embestidor?
4. Del Embestidor, solo si sale el tema: qué le parecieron las fases 2 y 3 jugando y cuántos giros gastó.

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

## 4. Qué se reutiliza y qué está atado al Embestidor

**Sirve tal cual:** `Enemy` (`indestructible`, `is_stunned()`, `take_hit()`), las columnas, los barrotes que
abre la muerte del jefe (`"opens"`), `Level.crack_floor()`, `add_enemy()` y `remove_enemy()`, la cámara con
el tablero entero y que la arena no toque el progreso.

**Hay que generalizarlo:**

| Dónde | Qué está fijo |
|---|---|
| `Level._add_boss()` | Siempre crea un `ChargerBoss` y `BossWaves`; el símbolo `J` no dice qué jefe es. Falta un campo en `"boss"`, por ejemplo `"type"` |
| `BossWaves` | `boss` es de tipo `ChargerBoss` y usa su `damage()`, `is_fighting()` e `in_territory()`. `MAX_BY_DAMAGE` está pensado para 5 vidas |
| `Game` | El marcador usa `ChargerBoss.MAX_LIVES` y `BossArena.DATA["name"]` |
| `BossArena` | Una sola arena: F9 y `boss_arena.txt` abren siempre la del Embestidor |
| `tools/boss_sim` | `fight.gd` y `lanes.gd` conocen sus estados y sus columnas |

Con el segundo jefe llega el momento de separar una **clase base** con lo común (vidas, fases, `damage()`,
zona, entradas, golpe, retirada y marcador), como prevé el diseño. Hacerlo sin cambiar al Embestidor: los
valores de referencia del apartado 8 deben salir iguales.

## 5. El Embestidor: dónde quedó

Combate completo en la arena de pruebas: 5 golpes, tres fases (`ChargerBoss.PHASES`), columnas, aturdimiento,
oleadas, grietas y victoria. Instalado en el móvil el 2026-12-16 a las 18:12. **El usuario decidió dejarlo
así**: no seguir con él salvo que lo pida. No consta qué le parecieron jugando las fases 2 y 3.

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

## 6. El Embestidor: pendiente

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
5. **Sin decidir:** mover «Tablones gastados» del 34 al 35 y «Tres puentes» al 36, y el límite de giros
   (provisional, 100; en el simulador la mediana es de 176). El jefe conserva el daño al morir el cubo: hecho
   así, sin confirmar.

## 7. El Embestidor: si hay que ajustarlo

La fase sale de `damage()` (0 a 4 golpes): fase 1 con 0 y 1, fase 2 con 2 y 3, fase 3 con 4. Los valores
están en `ChargerBoss.PHASES` y todo los lee con `phase()`. `BossWaves.WARN_TIME` es otra cosa.

**Riesgo principal: que el jefe se atasque.** Para embestir a un cubo que cruza su línea necesita estar, como
mínimo, a `_min_charge_distance()`: 2,0 casillas en la fase 1, 2,43 en la 2 y 2,9 en la 3. **No debe pasar
de 3**: con 4 hay huecos donde nunca puede atacar. Por el camino le bastan `IMPATIENT_CLEARANCE` (2,0).
Tras cambiar tiempos, pasar `lanes 0`, `lanes 2` y `lanes 4`.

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

## 9. Móvil

```bash
flatpak run org.godotengine.Godot --headless --path . --export-debug "Android" build/android/mazecube-debug.apk
ADB=~/Android/Sdk/platform-tools/adb
$ADB kill-server; $ADB start-server; sleep 6; $ADB devices   # exportar corta la conexión
$ADB -d install -r build/android/mazecube-debug.apk
```

La arena está **desactivada** en el móvil desde el 2026-12-16. Se activa creando `files/boss_arena.txt`:
mientras exista, cualquier nivel abre la arena y no se pueden jugar los normales. Quitarla al acabar.

```bash
$ADB -d shell "run-as com.tonyjdev.mazecube touch files/boss_arena.txt"   # activar
$ADB -d shell "run-as com.tonyjdev.mazecube rm files/boss_arena.txt"      # quitar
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
