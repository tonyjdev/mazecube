# Zona de mazmorras

Zona IV del mapa (76-100, ver `docs/plan_200_niveles.md`). Están hechos los 25; el último es el del jefe, El Carcelero (100). En
depuración, F2 abre el 76 como arena y F1 el del jefe (sin recompensa ni progreso).

| Nivel | Nombre | Oscuridad | Giros | Idea |
|---|---|---|---|---|
| 76 | Primeras antorchas | Entera. Enseña los hacheros | 16 | |
| 77 | Los calabozos | Entera | 20 | |
| 78 | La bodega | Entera | 27 | |
| 79 | Las criptas | Entera | 30 | |
| 80 | El cuerpo de guardia | Media; la otra mitad, en penumbra | 37 | |
| 81 | El pozo | Entera | 30 | Laberinto con pinchos y un perseguidor |
| 82 | La armería | Entera | 33 | Láseres y patrulleros entre muros que se rompen |
| 83 | Los grilletes | Entera | 35 | Dos barrotes y una puerta |
| 84 | El osario | Entera | 36 | Laberinto con portales de atajo y pinchos |
| 85 | El foso | El tercio central; el resto, en penumbra | 33 | Islas sobre el vacío y un puente colgante |
| 86 | El archivo | Entera | 38 | Salas de madera con un obstáculo móvil |
| 87 | Las despensas | Entera | 39 | Laberinto de madera con dos perseguidores |
| 88 | Los pasadizos | Entera | 40 | Los portales cortan el camino |
| 89 | La guardia nocturna | La mitad derecha; la otra, en penumbra | 38 | Cuatro patrulleros y láseres |
| 90 | La capilla | Entera | 34 | Salas grandes con muchos hacheros. Tienda |
| 91 | El corredor de las sombras | Entera | 42 | Laberinto con láseres |
| 92 | El doble fondo | Entera | 43 | Portales que cortan y portales de atajo |
| 93 | El puente de los condenados | La mitad izquierda; la otra, en penumbra | 40 | Islas y dos puentes colgantes |
| 94 | La cámara de los cerrojos | Entera | 45 | Dos barrotes y dos puertas |
| 95 | Los olvidados | Entera | 46 | Laberinto con pinchos, perseguidores y obstáculo |
| 96 | El mausoleo | Entera | 43 | Tres patrulleros, láseres y portales |
| 97 | El laberinto ciego | Entera | 48 | El laberinto más grande, partido por portales |
| 98 | El abismo sin fondo | El centro; el resto, en penumbra | 45 | El archipiélago más grande |
| 99 | La puerta del carcelero | Entera | 50 | Lo junta casi todo, antes del jefe |

- **Niveles**: los genera `python3 tools/build_dungeons.py` (es determinista) para pegar en su hueco de `Levels.LIST`.
  Las antorchas no cambian los giros mínimos.
- **Aspecto**: columnas, jaulas, estatuas, sarcófagos, barriles y cajas (`WallScenery`, `"scenery": 6`).
- **Decorado**: polvo (`AirDecor`, `dust`). Sin pájaros ni nada que vuele: no están a cielo abierto.
- **Mapa**: el camino y el cartel de la zona están en `tools/build_map.py`.

**El Carcelero** (aprobado el 2026-12-20): caballero de cubos que apaga los hacheros a su paso. A oscuras no se le puede
dañar: hay que encenderlos y atraerlo a la luz.

Combate: ver `docs/jefe_carcelero.md`.

Los niveles con foso (85, 93 y 98) nunca están del todo a oscuras: en penumbra se ve el borde del vacío.

Comprobado el 2026-12-20 con un bot que recorre en el juego el camino del resolvedor: los 19 nuevos se completan.

Medido en el móvil (Redmi Note 11S, 2026-12-20, cubo rodando cerca de la salida): niveles 89, 90, 96, 98 y 99 a 60 fps, con entre un
0,4 % y un 3 % de fotogramas de más de 20 ms.

## Entrada y salida

Campo `"gates"` del nivel: `[{"kind": tipo, "cell": casilla de la salida o la meta}]`, dibujado por `scripts/gateway.gd`. Solo se ve:
ocupa casillas que siguen siendo muro, así que ni el recorrido ni los choques cambian.

- `down` (meta del 75): escalera que baja a oscuras bajo un torreón, con dos antorchas.
- `arrival` (salida del 76): la escalera por la que se ha bajado, con el arco y la arena del desierto arriba.
- `up` (meta del 100): escalinata hasta un arco con hierba, flores y un cerezo al otro lado.

En los niveles a oscuras entra por ellas luz del día (`Gateway.DAYLIGHT`), que no llega a la arena de El Carcelero. La cámara mira
desde el sur: lo alto va al sur de la casilla para no taparla.

## Música

Dos temas propios (`tools/make_music.py`): `dungeon1` en los niveles 76-90 (dórico a 76 ppm: gotas de marimba grave con eco y un
latido de bombo) y `dungeon2` en los 91-100 (menor armónica a 70 ppm, toms de marcha y voz grave). Lentos, graves y con muy pocos
agudos. El Carcelero tiene el suyo, `boss_jailer`.

Pendiente: la salida del 101 (cuando exista).
