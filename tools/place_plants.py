#!/usr/bin/env python3
"""Coloca las plantas carnívoras 'V' en algunos niveles de las zonas I a III.

Va aparte de balance_threats.py porque volver a repartir todas las amenazas
cambiaría casi todos los niveles. Aquí solo se tocan los de PLAN: cada uno
cambia una de las amenazas que tenía por plantas, así que el peligro se queda
parecido. El resto del nivel no se toca.

Una planta cuenta como un muro y solo muerde donde se puede esquivar con un
giro (ver CarnivorousPlant), así que cada una se pone:

- Fuera del camino más corto, con el mayor número posible de casillas suyas
  con salida lateral a su alcance.
- Sin cortar el paso: las casillas de alrededor siguen unidas entre sí.
- Lejos de la salida, la meta, las casillas de inicio, los portales, los
  puentes, los otros enemigos y las demás plantas, y fuera de las rutas de
  los patrulleros y de los disparos de los cañones.
- Sin cambiar los giros mínimos del nivel ni los del cubito dorado.

Es determinista y se puede repetir: quita las plantas y las vuelve a poner.
Hay que ejecutarlo después de balance_threats.py (que las quita). Después,
"python3 tools/level_solver.py validate".

Uso (desde la raíz del repositorio): python3 tools/place_plants.py [--dry-run]
"""
import argparse
import math
import re

from balance_threats import Context, LASER_STOP, add, manhattan
from level_solver import DIRS, LEVELS_GD, PATROL_CHARS, PLANT_CHAR, read_levels, route_cells, solve, with_chests

# Nivel: (plantas, amenaza que se quita). Se presentan en el 21. En la nieve
# (zona VI) no hay.
PLAN = {21: (3, "x"), 28: (3, "^"), 31: (3, "P"), 37: (2, "T"), 39: (2, "x"), 41: (2, "T"), 43: (3, "P"),
        44: (3, "L"), 45: (3, "L"), 46: (3, "T"), 51: (3, "T"), 54: (3, "P")}
REACH = 3.2  # CarnivorousPlant.REACH
PLANT_GAP = 7
MIN_TARGETS = 3


def turns(rows, level):
    rows = with_chests(rows, level["chests"])
    a = solve(rows, level["heading"], buttons=level["buttons"])
    b = solve(rows, level["heading"], buttons=level["buttons"], collectible=level["collectible"])
    return a and a[0], b and b[0]


def keeps_passage(is_floor, c):
    """Si las casillas de suelo junto a `c` siguen unidas sin pasar por ella."""
    sides = [add(c, d) for d in DIRS if is_floor(add(c, d))]
    if not sides:
        return False
    seen, todo = {sides[0]}, [sides[0]]
    while todo:
        p = todo.pop()
        for d in DIRS:
            n = add(p, d)
            if n != c and n not in seen and max(abs(n[0] - c[0]), abs(n[1] - c[1])) <= 1 and is_floor(n):
                seen.add(n)
                todo.append(n)
    return all(s in seen for s in sides)


def place(number, level, count, removed):
    reference = turns([r.replace(PLANT_CHAR, ".") for r in level["layout"]], level)
    ctx = Context(level)  # quita las amenazas; sirve para el camino y las distancias
    original = level["layout"]
    for z, row in enumerate(original):
        for x, ch in enumerate(row):
            if ch == PLANT_CHAR:
                continue
            if ch != removed:
                ctx.grid[z][x] = ch
            if ch == removed:
                continue
            if ch in "xzTP" + PATROL_CHARS:
                ctx.enemies.append((x, z))
            if ch == "^":
                ctx.spikes.append((x, z))
            if ch in PATROL_CHARS:
                ctx.routes |= set(route_cells((x, z), level["patrols"][ch]))
            if ch == "L":
                for d in DIRS:
                    p = add((x, z), d)
                    while ctx.at(p) not in LASER_STOP and 0 <= p[0] < ctx.w and 0 <= p[1] < ctx.h:
                        ctx.routes.add(p)
                        p = add(p, d)
    plants = []

    def is_floor(c):
        return ctx.any_floor(c) and ctx.at(c) not in "z" + PLANT_CHAR

    def targets(c):
        near = lambda p: is_floor(p) and math.dist(p, c) <= REACH
        hit = 0
        for p in ctx.bfs([c], near):
            if p != c and p in ctx.path_set:
                across = [is_floor(add(p, (1, 0))) or is_floor(add(p, (-1, 0))),
                          is_floor(add(p, (0, 1))) or is_floor(add(p, (0, -1)))]
                hit += all(across)
        return hit

    options = []
    for c in ctx.plain_cells():
        if c in ctx.path_set or not ctx.enemy_spot_ok(c) or not keeps_passage(is_floor, c):
            continue
        if any(ctx.at(add(c, d)) in "LM=" for d in DIRS):
            continue
        n = targets(c)
        if n >= MIN_TARGETS:
            walls = sum(not is_floor(add(c, d)) for d in DIRS)
            options.append((-n - 0.5 * walls, c))
    for _, c in sorted(options):
        if len(plants) >= count:
            break
        if any(manhattan(c, p) < PLANT_GAP for p in plants):
            continue
        ctx.put(c, PLANT_CHAR)
        if keeps_passage(is_floor, c) and turns(ctx.rows(), level) == reference:
            plants.append(c)
        else:
            ctx.put(c, ".")
    return ctx.rows(), plants


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--dry-run", action="store_true", help="solo muestra dónde irían")
    args = parser.parse_args()
    levels = read_levels()
    source = LEVELS_GD.read_text(encoding="utf-8")
    by_number = {level["number"]: i for i, level in enumerate(levels)}
    starts = [m.start() for m in re.finditer(r'^\t\{\n\t\t"name":', source, re.M)]
    assert len(starts) == len(levels)
    for number, (count, removed) in sorted(PLAN.items(), reverse=True):
        level = levels[by_number[number]]
        rows, plants = place(number, level, count, removed)
        print(f"{number:3} {level['name']:<24} {len(plants)}/{count} plantas {plants}")
        if not plants:
            raise SystemExit(f"nivel {number}: no cabe ninguna planta")
        body = "\n".join(f'\t\t\t"{r}",' for r in rows)
        start = source.index('"layout": [\n', starts[by_number[number]]) + len('"layout": [\n')
        end = source.index("\n\t\t],", start)
        source = source[:start] + body + source[end:]
    if not args.dry_run:
        LEVELS_GD.write_text(source, encoding="utf-8")


if __name__ == "__main__":
    main()
