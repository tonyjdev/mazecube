# Introducción (`Intro`)

> **Estado** (2026-12-25): hecha y revisada con el usuario (más lenta, sin destruir el planeta y con la montaña a lo lejos). Idea elegida por el usuario entre tres (planeta de bloques, vista desde el suelo o viñetas).

Da contexto antes de empezar: el mundo de los cubos es invadido y se corrompe. Es el reflejo del final (`OriginFinale`, ver
[`jefe_origen.md`](jefe_origen.md), y `Ending`, ver [`desenlace.md`](desenlace.md), que usa el mismo paisaje, `MountainLand`). Sin texto, y sin desvelar nada: de quien llega solo se ven la sombra y el rayo.

## Cuándo sale

- La primera vez que se pulsa **Jugar**, antes del mapa de niveles (`Menu._play_intro`). También a quien ya tenía partida.
- Desde **Opciones > Otros > Introducción**, siempre que se quiera.
- Se salta tocando la pantalla, con una tecla o con Atrás, desde el primer segundo. Saltada cuenta como vista.
- Se guarda como un aviso más (`GameState.mark_tip_seen("intro")`); **Borrar progreso** la vuelve a enseñar.

## Secuencia (30,5 s y 1,2 de fundido)

| Segundos | Qué se ve |
|---|---|
| 0-0,8 | El planeta gira en calma |
| 0,8-8,5 | Una sombra cuadrada lo cubre muy despacio; la música se amortigua; un hilo de luz avisa |
| 8,5 | El rayo magenta se posa y se ensancha poco a poco, sin explosión ni trozos: es una invasión, el planeta sigue entero |
| 8,5-15,5 | La corrupción se extiende, sin llegar a un cuarto del planeta, bloque a bloque desde el rayo, con púas. Los bloques cambian a morado, no a negro: contra el espacio parecía que faltaba un trozo de planeta |
| 15,5-18 | La cámara baja a la parte aún sana y atraviesa las nubes |
| 18-22 | Un alto con un cubo apagado; abajo, bosques, desiertos, lagos y nieve, y **muy a lo lejos** una montaña con el rayo encima |
| 22-26,5 | El cubo despierta, da un saltito y se estira para ver cómo la montaña va cambiando de color |
| 26,5-30,5 | El cubo avanza rodando hacia ella, y sigue mientras se funde a negro |

La montaña está lejísimos a propósito: entre ella y el cubo caben todos los niveles, hasta el último.

Los momentos son las constantes `*_AT` de `scripts/intro.gd`. Los sonidos son los que ya había.

## Cómo está hecha

- Cada decorado es **una sola malla** (`VoxelMesh`). Cada bloque lleva cuándo le llega la corrupción, y el shader lo cambia al
  subir `front`: no se toca la malla mientras se anima.
- La luz se calcula en el shader, sin luces ni sombras reales, y se corrige el color (`OUTPUT_IS_SRGB`) para que se vea igual en el
  PC (Mobile) y en el móvil (Compatibility).

Pruebas: modo «intro» del banco (`echo intro > files/benchmark.txt`, ver `Benchmark`), que la repite tres veces y la mide por tramos.
