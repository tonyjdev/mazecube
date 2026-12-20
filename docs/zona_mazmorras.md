# Zona de mazmorras

Será la zona IV del mapa de 200 niveles (76-100, ver `docs/plan_200_niveles.md`), con El Carcelero en el último. De momento hay cinco de muestra fuera de
`Levels.LIST`, en `scripts/dungeon_levels.gd`. Se abren con F2 en cualquier nivel (solo en depuración) o con
`mazmorra1` ... `mazmorra5` en `user://boss_arena.txt`; al completar uno, el botón de siguiente abre el próximo.
No dan recompensa ni tocan el progreso.

| Nivel | Nombre | Oscuridad |
|---|---|---|
| 1 | Primeras antorchas | Entera. Enseña los hacheros |
| 2 | Los calabozos | Entera |
| 3 | La bodega | Entera |
| 4 | Las criptas | Entera |
| 5 | El cuerpo de guardia | Media; la otra mitad, en penumbra |

- **Niveles**: los escribe `python3 tools/build_dungeons.py` (es determinista; no editar el resultado a mano).
  Las antorchas no cambian los giros mínimos.
- **Aspecto**: columnas, jaulas, estatuas, sarcófagos, barriles y cajas (`WallScenery`, `"scenery": 6`).
- **Decorado**: polvo (`AirDecor`, `dust`). Sin pájaros ni nada que vuele: no están a cielo abierto.
- **Mapa**: el camino y el cartel de la zona están en `tools/build_map.py`.

**El Carcelero** (aprobado el 2026-12-20): caballero de cubos que apaga los hacheros a su paso. A oscuras no se le puede
dañar: hay que encenderlos y atraerlo a la luz.

Combate hecho, en la arena **F1**: ver `docs/jefe_carcelero.md`.

Pendiente: el nivel del jefe, los otros 19 niveles, la entrada y la salida, la imagen y la música.
