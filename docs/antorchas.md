# Antorchas y oscuridad

> **Estado** (2026-12-20): aprobadas; **solo iluminan**, no abren nada (decisión del usuario). Son la mecánica de la zona de mazmorras, que irá
> entre la III y la IV (tras el nivel 75). Su primer nivel está en la sala `antorchas` (**F2**), pendiente de que el usuario lo pruebe.

## Reglas (aprobadas por el usuario)

- El cubo coge una antorcha al pasar por su casilla, y puede llevar a la vez una llave.
- Al chocar de frente con una antorcha de muro apagada, la enciende y rebota. Se queda encendida, ilumina su zona. Nada más.
- Da para **3 usos**. Con cada uno alumbra menos (alcance: 6,6 → 5,4 → 4,2 casillas) y su palo se acorta. Al tercero se apaga.
- Las que se cogen vuelven a salir a los 5 s en su sitio: no hay forma de quedarse atascado. Pasar por una con la tuya ya gastada la cambia por otra entera.
- Al morir se pierde la que se lleva (la llave no). Las de muro siguen encendidas; solo se apagan al reiniciar.

## En el mapa

| Símbolo o campo | Qué es |
|---|---|
| `a` | Antorcha que se coge |
| `W` | Muro con una antorcha apagada |
| `Q` | Muro con una antorcha ya encendida |
| `"dark": {"ambient": 0.05}` | Todo el nivel a oscuras |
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

A los enemigos siempre se les ve un poco (`ENEMY_POWER`), y la salida y la meta tienen su propia luz.

Medido en el móvil (Redmi Note 11S, 3D al 75 %, 2026-12-19, cubo rodando cerca de la salida de la sala): **60 fps sin ningún fotograma de más de
20 ms**, y lo mismo quitando la capa de oscuridad. Con las sombras del sol puestas bajaría a 58,9 fps, con el doble de dibujos (149 en vez de 75).
