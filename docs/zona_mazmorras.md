# Zona de mazmorras

Zona IV del mapa (76-100, ver `docs/plan_200_niveles.md`). Están hechos los cinco primeros y el del jefe, El Carcelero (100). En
depuración, F2 abre el 76 como arena y F1 el del jefe (sin recompensa ni progreso).

| Nivel | Nombre | Oscuridad |
|---|---|---|
| 76 | Primeras antorchas | Entera. Enseña los hacheros |
| 77 | Los calabozos | Entera |
| 78 | La bodega | Entera |
| 79 | Las criptas | Entera |
| 80 | El cuerpo de guardia | Media; la otra mitad, en penumbra |

- **Niveles**: los genera `python3 tools/build_dungeons.py` (es determinista) para pegar en su hueco de `Levels.LIST`.
  Las antorchas no cambian los giros mínimos.
- **Aspecto**: columnas, jaulas, estatuas, sarcófagos, barriles y cajas (`WallScenery`, `"scenery": 6`).
- **Decorado**: polvo (`AirDecor`, `dust`). Sin pájaros ni nada que vuele: no están a cielo abierto.
- **Mapa**: el camino y el cartel de la zona están en `tools/build_map.py`.

**El Carcelero** (aprobado el 2026-12-20): caballero de cubos que apaga los hacheros a su paso. A oscuras no se le puede
dañar: hay que encenderlos y atraerlo a la luz.

Combate: ver `docs/jefe_carcelero.md`.

Pendiente: los otros 19 niveles (81-99), la entrada y la salida, la imagen y la música.
