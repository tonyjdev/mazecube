# La Hidra — Jefe de la zona VII (nivel 175)

> **Estado** (2026-12-17): combate completo en su arena de pruebas (`hidra`, **F6**), con sonidos propios. **Aprobado**
> («está genial», «perfecto»). La primera versión le pareció fácil para un nivel tan avanzado, y pidió las reglas de ahora: las
> cabezas no quitan vida, solo el núcleo. La mecánica es la de la planta carnívora
> ([`planta_carnivora.md`](planta_carnivora.md)), con la que comparte la clase `Biter`. Aspecto tecnológico, oscuro y geométrico,
> porque la zona corrompida es la antesala de la final.

## Idea

Una máquina enterrada bajo la sala. En el centro flota su **núcleo**, un cubo de luz dentro de ocho cubos negros. De él salen
cables por el suelo hasta siete **trampillas** en lo alto de los muros, por las que asoman las **cabezas**: cubos negros partidos
en dos que se abren como una boca, al final de un brazo de cubos.

Las luces dicen cómo está cada una: **azul** en reposo, **roja** al atacar y **amarilla** clavada. No parpadean.

## Combate (`HydraBoss`, `HydraHead`)

```text
Dormida → Cabezas fuera → (todas reventadas) → Núcleo abierto ─┬─ golpe: una vida menos ─┬→ Cerrado 1,2 s → Cabezas nuevas
                                                               └─ se acaba el tiempo ────┘
```

- **Aviso:** la luz corre del núcleo a la trampilla, la cabeza se echa hacia atrás y la casilla donde estará el cubo si no gira se
  pone roja.
- **Mordisco** (0,4 s): mata a quien esté en esa casilla. Si falla, se queda clavada y hace de obstáculo.
- **Chocar de frente con una cabeza clavada la revienta** (también un dash o un pisotón). No quita vida, y las demás siguen
  atacando.
- **Núcleo abierto:** al acabar con todas. Chocar con él quita una vida. Sus bloques se van cerrando, y eso dice cuánto queda.
  Golpeado, se pone blanco un instante, tiembla y echa chispas.
- **Cabezas nuevas** al golpearlo o al cerrarse, por trampillas al azar.
- Nunca lanza un mordisco si no se pueden esquivar todos los anunciados con un solo giro (`Enemy._can_dodge`).
- Perseguidores desde que despierta, con descansos de 1,5 a 3 s. Solo huyen cuando se golpea el núcleo.
- Al morir el cubo, se duerme con las vidas y las cabezas que le quedaran.

| Golpes al núcleo | 0 | 1 | 2 | 3 | 4 |
|---|---|---|---|---|---|
| Cabezas | 2 | 3 | 3 | 4 | 5 |
| Mordiscos por ronda | 2 | 2 | 3 | 3 | 4 (el primero no se clava) |
| Entre un aviso y el siguiente, como mínimo | 0,6 s | 0,5 s | 0,4 s | 0,3 s | 0,25 s |
| Entre rondas | 2,2 s | 1,9 s | 1,7 s | 1,5 s | 1,2 s |
| Aviso | 1,35 s | 1,25 s | 1,20 s | 1,10 s | 1,05 s |
| Clavada | 2,8 s | 2,6 s | 2,4 s | 2,2 s | 2,0 s |
| Núcleo abierto | 5,0 s | 4,7 s | 4,5 s | 4,2 s | 4,0 s |
| Perseguidores por oleada, como mucho | 2 | 2 | 3 | 3 | 4 |

5 vidas.

## Comprobaciones

`tools/boss_sim/run.sh hydra [REACT] [SECS] [SEED] [ERR]` (también con `DAMAGE=4` y `BLIND=1`): jugador automático que solo gira.
`malos` debe ser 0 y `justos`, casi 0 (un fotograma después del aviso, el margen de 0,45 s puede fallar por milésimas). El
2026-12-17, con 0,35 s de reacción gana en 100-166 s con 1-5 muertes; con 0,4-0,45 s y algún despiste, en 165-231 s con 5-7;
con 0,5 s y muchos despistes, en 289 s con 15.

## Nivel 175, «El umbral» (30×11)

- Conserva el nombre; sustituye al archipiélago que hacía `tools/build_zones.py`. Hecho a mano: 7 giros sin contar el combate.
- **Entrada:** una isla de obsidiana con la tienda y un camino de magma sobre el abismo, con dos esquinas en las que hay que girar
  a tiempo. Hacia el oeste, otra isla con el cofre y el cubito dorado; hacia el este, la casilla de inicio a la puerta de la sala.
- **Sala:** la misma de la arena de pruebas, de 13×9. La derrota abre los barrotes de la meta.
- `star_turns` 200. El jugador automático gasta de 70 a 150, muertes incluidas.
- `LEVEL=1 tools/boss_sim/run.sh hydra` lo juega entero (guarda progreso: copiar antes `progress.cfg`).

**Probado y aprobado por el usuario** (2026-12-17).
