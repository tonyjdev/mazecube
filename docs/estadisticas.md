# Estadísticas del juego

**Estado:** diseño aprobado (29 de diciembre de 2026). Hecho el servicio con su panel ([`stats/`](../stats/README.md)), sin desplegar. Falta la
parte del juego.

## Para qué

Saber en qué niveles se atasca o deja de jugar la gente, qué la mata y si hay errores o móviles en los que va mal,
para corregirlo antes de publicar en abierto.

- **Sí:** datos de juego y errores, solo de quien acepte, en un servidor propio.
- **No:** publicidad, servicios de terceros en la app, cuentas, ubicación ni seguimiento de personas.
- **Sería un fracaso si** el juego dejara de funcionar sin conexión, diera tirones por esto o costara más mantener el
  servicio que el propio juego.

## Decisiones

| Duda | Decisión | Quién |
|---|---|---|
| Dónde se guarda | Servidor propio (Dokploy), no GameAnalytics ni Firebase | Usuario |
| Permiso | Se pregunta la primera vez y se puede cambiar en Opciones | Usuario |
| Identificar cada móvil | **Sin identificador** (ver abajo) | Usuario |
| Dónde vive el servicio | Carpeta `stats/` de este repositorio, con `.gdignore` | Aprobado |
| Dirección | `stats.tonyj.dev` | Aprobado |
| Se conservan | 12 meses | Aprobado |

### Con o sin identificador

| | Sin identificador | Con un identificador aleatorio por móvil |
|---|---|---|
| Cuántos llegan a cada nivel y cuántos lo superan | Sí | Sí |
| Muertes, causas y tiempo por nivel | Sí | Sí |
| Seguir la partida de un jugador concreto | No | Sí |
| Saber si quien está en el nivel 14 lo ha dejado o sigue jugando | Solo por la evolución de los totales | Sí, por su última conexión |
| Privacidad | Los datos guardados no distinguen a nadie | Los de cada jugador quedan enlazados: más obligaciones (consultarlos, borrarlos) |

Funciona sin identificador porque el propio móvil ya sabe si es la primera vez que se empieza o se supera un nivel, y lo
manda como un sí o no. El servidor solo cuenta.

## Qué se envía

Todo lleva la versión del juego, si es demo o completo y el canal (`play` o `prueba`).

| Evento | Cuándo | Datos |
|---|---|---|
| `level_start` | Se entra en un nivel | nivel, si es la primera vez |
| `level_complete` | Se supera | nivel, si es la primera vez, segundos, giros, muertes, reinicios, estrellas |
| `level_quit` | Se sale sin terminar | nivel, si ya estaba superado, segundos, muertes, reinicios, si salió al menú o cerró la app |
| `death` | Muere o cae | nivel, parte (fuera o dentro), causa, casilla |
| `session` | Al terminar la sesión | modelo de móvil, versión de Android, idioma, calidad gráfica, FPS medios |
| `error` | Error de script | mensaje, archivo y línea, modelo y versión de Android; máximo 10 por sesión |

El servidor no guarda la dirección IP ni relaciona entre sí los eventos de un mismo envío. Cada envío lleva un número
aleatorio de un solo uso, para no contarlo dos veces si se repite; se borra a los 7 días.

Los cierres del motor (código nativo) no pasan por aquí: los muestra Play Console.

## En el juego

- **`scripts/stats.gd`** (`class_name Stats`), hijo de `GameState` como `FullGame`. El resto del juego solo llama a
  `GameState.stats.record(evento, datos)`, que no hace nada si no hay permiso.
- **Cola** en `user://stats_queue.json`, de 500 eventos como mucho (se descartan los más antiguos). Se envía en segundo
  plano al volver al menú y al superar un nivel. Si no hay conexión, se reintenta otro día sin avisar al jugador.
- **App cerrada a mitad de nivel:** al perder el foco se apunta la partida en curso. Si no se reanuda, en el siguiente
  arranque se registra como `level_quit`.
- **Permiso:** ventana en el primer arranque, con «Sí» y «No» igual de visibles y enlace a la política. En Opciones >
  Otros, un interruptor. Al desactivarlo se borra la cola. Borrar el progreso no cambia el permiso.
- **No cuentan:** el editor, las compilaciones de depuración (el juego completo del móvil de desarrollo), la arena de
  pruebas de jefes ni `benchmark.gd`. La demo de `export_play.sh --movil` se marca como canal `prueba`.

Puntos donde se registra:

| Qué | Dónde |
|---|---|
| Empezar | `Game._load_level` |
| Reinicio | `Game._restart_with_fade` |
| Superar | `Game._on_reached_goal`, después de pasar a la segunda parte si la hay y antes de `record_result` (que marca el nivel como superado); incluye el nivel 200 |
| Salir | Al volver al menú desde la pausa |
| Morir | `cube.died` y `cube.fell`. `RollingCube.die()` recibe la causa: las llamadas de `level.gd`, `jailer_boss.gd` y `charger_boss.gd` indican enemigo (su clase), pinchos, rocas, láser, bomba, golpe o rayo de jefe. `fell` y la explosión en el vacío (`_explode(false)`) son «caída» |
| Errores | Un `Logger` añadido con `OS.add_logger`. Puede llamar desde otros hilos: lleva `Mutex` |

Permiso `INTERNET` solo en el perfil «Play demo».

## El servicio

Un contenedor con Python (FastAPI) y SQLite en un volumen.

- **`POST /v1/events`**: recibe el envío. Solo acepta los eventos y campos de la tabla, con sus tipos y márgenes; máximo
  64 KB y con límite de frecuencia. El repositorio es público, así que no puede haber una clave secreta en el juego:
  alguien podría mandar datos falsos, y estos límites solo lo contienen.
- **`/`**: panel con usuario y contraseña, que van en las variables de Dokploy y nunca en el repositorio.
- **`/healthz`**: comprobación de Dokploy.
- Limpieza diaria de lo que pase de 12 meses y copia diaria de la base de datos (las 7 últimas, en el mismo volumen).
- Sin registro de accesos propio. Cloudflare y Traefik sí ven la IP al pasar la conexión: hay que mirar qué guarda
  Traefik y decirlo en la política.

El panel, con filtro por versión y canal (números inventados):

```text
Nivel               Llegan  Lo superan  Se quedan  Muertes*  Tiempo*  Lo que más mata
12                      41          40        2 %         1     0:48  Pinchos (61 %)
13                      40          39        2 %         2     1:05  Perseguidor (70 %)
14                      39          22       44 %        11     4:32  Caída (83 %), casilla 6,3   <-- atasco
* mediana de quienes lo superan por primera vez

Errores: mensaje · veces · versión · móviles          Rendimiento: FPS por modelo y calidad
```

«Se quedan» incluye a quien sigue intentándolo. Con 12 probadores los porcentajes orientan, no demuestran.

## Privacidad y Google Play

Hay que cambiarlo **antes** de publicar la primera versión con estadísticas, y no antes de tenerla lista:

- **`privacidad.md` y la página de `tonyj.dev`:** qué se envía, para qué, cuánto se guarda, cómo desactivarlo, y que la
  conexión pasa por Cloudflare.
- **`formularios.md`, Seguridad de los datos:** pasa a «sí recopila»: interacciones con la app, registros de fallos y
  diagnóstico. Opcional, cifrado en tránsito, no compartido, con fines de análisis.
- **`ficha.md`:** «Sin conexión a Internet» pasa a «Se puede jugar sin conexión».

**Por consultar** (no lo resuelve este diseño):

- El público es de 13 años o más, y en España el consentimiento propio para datos personales empieza a los 14 (en otros
  países, hasta los 16). Sin identificador el riesgo es menor, pero conviene confirmarlo.
- Las normas europeas piden identificar al responsable de los datos. La política solo dice «tonyjdev» y un correo.

## Comprobaciones

- **Servicio:** pruebas automáticas de validación, repetidos, límites, limpieza y cuentas del panel.
- **Juego:** con un servidor local, cada evento de la tabla; sin permiso no sale nada; sin conexión se guarda y se envía
  después; el nivel con segunda parte cuenta una sola vez; al cerrar a mitad se registra la salida.
- **En el móvil:** la demo `--movil` contra el servidor real, y ver si los errores de script traen archivo y línea en una
  compilación de publicación (puede requerir un ajuste del proyecto).
- **AAB:** los únicos permisos son `VIBRATE` e `INTERNET`.

## Orden

1. Servicio y panel, desplegados en `stats.tonyj.dev`.
2. Registro y permiso en el juego.
3. Política, formularios y ficha.
4. Nuevo AAB: primero a prueba interna y después a la prueba cerrada.

**Lo que hace el usuario:** dar de alta `stats.tonyj.dev` en Cloudflare, elegir la contraseña del panel y enviar los
formularios.
