# Antorchas y oscuridad

> **Estado** (2026-12-20): aprobadas; **solo iluminan**, no abren nada (decisión del usuario). Son la mecánica de la zona de mazmorras, que irá
> entre la III y la IV (tras el nivel 75). Su primer nivel, aprobado, es la arena `mazmorra1` (**F2**); ver `docs/zona_mazmorras.md`.

## Reglas (aprobadas por el usuario)

- El cubo coge una antorcha al pasar por su casilla, y puede llevar a la vez una llave.
- Al chocar de frente con una antorcha de muro apagada, la enciende y rebota. Se queda encendida, ilumina su zona. Nada más.
- Da para **3 usos**. Con cada uno alumbra menos (alcance: 5,6 → 4,6 → 3,6 casillas) y su palo se acorta. Al tercero se apaga.
- Las que se cogen vuelven a salir a los 5 s en su sitio: no hay forma de quedarse atascado. Pasar por una con la tuya ya gastada la cambia por otra entera.
- Al morir se pierde la que se lleva (la llave no). Las de muro siguen encendidas; solo se apagan al reiniciar.

## En el mapa

| Símbolo o campo | Qué es |
|---|---|
| `a` | Antorcha que se coge |
| `W` | Muro con una antorcha apagada |
| `Q` | Muro con una antorcha ya encendida |
| `"dark": {"ambient": 0.0}` | Todo el nivel a oscuras |
| `"dark": {"areas": [Rect2i(...)]}` | Solo esas partes |

- Las de muro llevan **una sola casilla libre al lado**. Las apagadas, además, con otra libre detrás: el cubo no puede girar hacia un muro, así
  que hay que llegar a ellas en línea recta. Lo comprueba `tools/level_solver.py validate`.

## El hachero (`WallTorch`)

El soporte fijo del muro: un pilar del mismo bloque que el muro y más alto que él, con flejes y cuenco de bronce y la antorcha encima. Se ve por
delante y por detrás.

## Cómo se enseña

El primer nivel empieza con un pasillo con la antorcha. Cerca del final salen dos pasillos perpendiculares: uno con la llave, tapada por un
bloque destructible de 3 golpes, y otro con la puerta. El hachero está en el muro de enfrente del bloque, con 3 casillas libres en medio: al
romper el bloque, el cubo rebota contra el hachero y lo enciende sin buscarlo. El nivel no tiene enemigos.

## Cómo se pinta (`Darkness`)

Sin luces reales. La luz se reparte por casillas, sin atravesar muros, en una textura de un punto por casilla, y un solo rectángulo del tamaño
de la pantalla oscurece la imagen. Cuesta lo mismo con una antorcha que con veinte. Con el nivel entero a oscuras se quitan las sombras del sol.

La penumbra cae pronto a negro (`smoothstep` en el shader): charcos de luz con mucho contraste, pedido por el usuario el 2026-12-20.
`"outside"` es la luz de fuera de `"areas"` (1, de día; 0,14 en las mazmorras).

A los enemigos no se les ve a oscuras (pedido por el usuario el 2026-12-20: si todo se ve, las antorchas no sirven); solo a los
jefes, apenas (`BOSS_POWER`). La salida y la meta tienen su propia luz.

Medido en el móvil (Redmi Note 11S, 3D al 75 %, 2026-12-19, cubo rodando cerca de la salida de la sala): **60 fps sin ningún fotograma de más de
20 ms**, y lo mismo quitando la capa de oscuridad. Con las sombras del sol puestas bajaría a 58,9 fps, con el doble de dibujos (149 en vez de 75).
