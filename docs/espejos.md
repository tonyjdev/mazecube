# Espejos y rayos fijos (zona III)

> **Aparcado** (2026-12-17): sala de prueba hecha (arena `espejos`, F12). El usuario la jugó y tampoco le encaja con el resto
> del juego. No se borra: le dará una vuelta y dirá algo cuando lo tenga más claro. Viene de El Guardián de cristal
> ([`jefe_guardian.md`](jefe_guardian.md)), también aparcado.

## Reglas

| Elemento | Mapa | Qué hace |
|---|---|---|
| **Emisor** (`LightBeam`) | `E` | Cristal en un muro del que sale siempre un rayo hacia su única casilla libre. Tocarlo mata |
| **Espejo** (`LightMirror`) | `S` (en `\`) y `Z` (en `/`) | Obstáculo. Cada choque lo gira a la otra diagonal y así se queda. Refleja por las dos caras |
| **Receptor** (`LightReceiver`) | `X` | Cristal en un muro. Cuando le llega un rayo se enciende y ya no se apaga |
| **Barrotes** | `C`… | Campo `"light_opens": "c"`: se abren al encender todos los receptores |

- El rayo no apunta ni tiene ciclos: solo cambia cuando el jugador gira un espejo (o se abre algo que lo tapaba).
- **Aviso de 1,4 s** (`WARN_TIME`) en cada tramo nuevo: una línea en el suelo que se va encendiendo, sin daño. El cubo que
  gira un espejo suele rebotar por donde va a pasar el rayo. Los tramos que ya estaban no se interrumpen, y los que sobran se
  apagan al momento.
- El receptor se queda encendido para que haya puzles de llevar la luz y luego apartarla del camino.
- Al morir, los espejos y los receptores se quedan como estaban. Reiniciar el nivel lo pone todo de cero.
- El pisotón gira los espejos que alcanza.

## La sala de prueba

El rayo tapa la salida y el acceso al segundo espejo. Solución: apartar el rayo con el primer espejo, girar el segundo,
volver a poner el primero (se enciende el receptor) y salir. Tres choques, 11 giros y 46 pasos (unos 18 s).

## Comprobaciones

- `python3 tools/mirror_solver.py`: recorre todos los estados posibles solo girando. Exige que se pueda ganar siempre, también
  tras morir; que el cubo nunca se quede encerrado; y que después de girar un espejo haya forma de apartarse.
- `python3 tools/mirror_solver.py compare 12 300`: juega al azar en Godot y sigue la partida con el modelo.
- `python3 tools/mirror_solver.py search 5000 1`: busca salas nuevas de dos espejos, con pasillos.

## Si le gusta

1. Niveles: presentarlos en «Cuevas de cristal», complicarlos en «El eco» y «Galerías brillantes», y acabar en el 75,
   «El corazón de cristal», con un corazón apagado que se enciende llevándole la luz desde varios lados (el 75 es ahora del Gusano de arena: haría falta otro sitio).
2. Llevar `E`, `X`, `S` y `Z` a `tools/level_solver.py` y a las herramientas que colocan tiendas, cofres y peligros.
3. Mapa de la pausa (ahora los espejos, emisores y receptores salen como muros), enciclopedia (es/en), consejo y
   especificación.
4. Sonidos propios, graves o medios (ahora son los de la casilla de inicio y los barrotes).
5. Retirar El Guardián: `guardian_boss.gd`, `mirror.gd`, `crystal_beam.gd` (`LightBeam` usa su `_glow_material`),
   `crystal_sweep.gd`, su arena y sus pruebas.
