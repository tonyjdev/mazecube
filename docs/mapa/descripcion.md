# Imagen del mapa de 200 niveles

`plantilla_mapa.png` (724×3608) es el mapa completo. Se conservan el bosque, las montañas, la corrupción y el
núcleo; lo gris está por pintar. Un mapa tan alto suele salir mal de una vez, así que cada hueco va aparte, al
doble de tamaño y con un poco de lo que tiene arriba y abajo:

| Archivo en `huecos/` | Tamaño | Qué es |
|---|---|---|
| `1_cubos.png` | 1448×1240 | Zona I entera, con la casilla de inicio |
| `4_mazmorras.png` | 1448×1080 | Zona IV |
| `5_alturas.png` | 1448×1080 | Zona V |
| `6_hielo.png` | 1448×1080 | Zona VI |
| `8_nucleo.png` | 1448×580 | Ampliación de la zona VIII |

Cada imagen pintada se guarda en `docs/mapa/pintadas/` con el mismo nombre y las mismas proporciones. Después,
`python3 docs/mapa/hacer_plantilla.py` la coloca en el mapa y rehace los huecos, de modo que el siguiente ya lleva
pintado a su vecino. Orden recomendado: 1, 4, 5, 6 y 8.

## Texto común (va delante en todos)

> Edita esta imagen: es un trozo del mapa de niveles de un juego de móvil, isométrico, hecho con cubos, de colores
> vivos y con nubes en los bordes izquierdo y derecho. Pinta solo el fondo gris liso, con el mismo estilo que lo que se
> ve arriba y abajo, y únelo a ello sin cortes rectos. Conserva exactamente el camino color crema con borde naranja y
> los círculos grises: misma posición, tamaño, forma y número. Nada los tapa y no hay otros círculos grises. Conserva
> el cartel de la izquierda, si lo hay, en su sitio y tamaño, con la banda lisa y vacía. Sin letras ni números. Mismo
> tamaño y encuadre. El fondo gris pasa a ser:

## Texto de cada hueco

**1_cubos**
> Un mundo sencillo y luminoso hecho de cubos grandes y lisos: suelo en damero de dos verdes suaves, bloques blancos,
> crema y de colores pastel, colinas en escalones, algún arbolito de un solo cubo, arcos simples y charcos cuadrados.
> Pocos detalles y mucho aire. Abajo a la izquierda, la casilla de inicio con el cubo azul brillante en su pedestal,
> igual que está. El borde inferior acaba en nubes. Hacia arriba aparecen cada vez más árboles, hasta el bosque.

**4_mazmorras**
> Mazmorras medievales y catacumbas de piedra gris azulada: muros, arcos, columnas rotas, escaleras, rejas de hierro,
> celdas, sarcófagos, barriles, cadenas y estandartes granates. Oscuro, iluminado por muchas antorchas de llama naranja.
> Abajo, junto al primer círculo, una gran puerta de piedra en la ladera de la montaña, con dos antorchas, por la que se
> entra. Arriba, una escalinata y un arco por los que se sale a la luz del día.

**5_alturas**
> Cumbres muy altas al aire libre tras salir de las mazmorras: picos de roca clara, terrazas de hierba corta, puentes
> colgantes de madera, banderines al viento, molinos, nidos y un mar de nubes por debajo. Luz limpia de mañana. Abajo se
> ve el arco de piedra por el que se sale de las mazmorras. Hacia arriba empieza a haber nieve.

**6_hielo**
> El lugar más alto y frío: cumbres de nieve y hielo hechas de cubos, lagos helados, carámbanos, pinos nevados, cascadas
> congeladas y una aurora verde y azul. Hacia arriba la nieve se vuelve gris ceniza, con grietas moradas y brillos
> naranjas, hasta la tierra corrompida.

**8_nucleo**
> Bloques de obsidiana morada y metal oscuro con líneas de energía magenta, torres y cables. Abajo quedan restos de
> tuberías y luz naranja; hacia arriba todo se vuelve magenta.

## Al tenerlas todas

Copiar `plantilla_mapa.png` a `ui/level_select/map.png` y pasar `python3 tools/find_level_circles.py --check salida.png`:
debe dar 200 círculos y 8 zonas de 25. No se hace hasta que los niveles estén en su orden nuevo.
