# Decorado sin función

Hojas, pájaros, nubes, nieve, arena al viento, motas, esporas, chispas y ceniza. No afecta al juego: nada choca con ello ni tapa el recorrido.

- `AirDecor` (`scripts/air_decor.gd`): los tipos están en `KINDS`. Cada uno es una sola llamada de dibujo, con figuras opacas y sin luz que mueve la
  tarjeta gráfica dentro de una caja que acompaña a la cámara.
- `Levels.decor_for(index)` decide qué lleva cada nivel, variando entre niveles seguidos. Los jefes no llevan.

| Niveles | Decorado |
|---|---|
| 1-33 | Hojas y pájaros, según el nivel. Con islas, nubes por debajo |
| 35-52 | Nubes, y hojas o pájaros bajo las islas |
| 53-59 | Nubes grises; nieve en el 53, el 55 y el 59, y pájaros en otros |
| 61-71 | Arena al viento, con tres fuerzas; va en grupos que a veces dan una o dos vueltas en un remolino |
| 72-74 | Motas de los cristales |
| 76-83 y 92-99 | Esporas; con islas, nubes moradas |
| 84-91 | Chispas, y ceniza en los impares; con islas, humo |
| 101-114 | Motas de energía |

Las nubes llevan tonos cercanos al fondo para que no parezcan rocas ni suelo.

Medido en el móvil (2026-12-20, casos alternados): niveles 128, 70 (con remolinos), 164 y 187 a unos 60 fps, con y sin decorado.
