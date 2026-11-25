#!/usr/bin/env python3
"""Añade torretas ('T') y plantadores ('P') a los niveles desde FIRST_LEVEL.

Los niveles de la mitad del juego en adelante se parecen mucho entre sí; este
script les da más vida añadiendo puntos de origen de los dos enemigos nuevos
(ver scripts/enemies/turret.gd y planter.gd) sin tocar nada más del mapa:
cambia algunas casillas '.' por 'T' o 'P' en el "layout" de scripts/levels.gd.

- No todos los niveles los tienen: cada nivel tira los dados (con una semilla
  fija por nivel, así que es determinista) y le toca nada, torretas,
  plantadores o ambos (ver CHOICES). El primer nivel lleva una torreta y el
  segundo un plantador (uno solo), para que salgan los dos desde el principio.
- Cuántos: uno de cada tipo elegido, y uno más en los mapas grandes
  (EXTRA_EVERY casillas pisables o más), hasta MAX_PER_TYPE.
- Dónde: en casillas '.' cerca del recorrido óptimo (para que el jugador se
  los encuentre), lejos de la salida (START_AWAY pasos) y de la meta, de los
  demás puntos de origen (ORIGIN_AWAY), de los cofres, las casillas de inicio,
  la tienda y el cubito dorado, fuera de las rutas de patrulla y con espacio
  alrededor para moverse (ROOM casillas pisables por los enemigos). Las
  torretas prefieren casillas con pasillos rectos largos (ven más lejos).

Los enemigos no cuentan para el resolvedor (no son sólidos), así que los giros
del nivel no cambian. Volver a ejecutarlo quita antes los 'T' y 'P' que haya y
los vuelve a poner igual. Después, "python3 tools/level_solver.py validate".

Uso (desde la raíz del repositorio): python3 tools/place_enemies.py
"""
import random
import re

from level_solver import (DIRS, ENEMY_CHARS, LEVELS_GD, PATROL_CHARS, TELEPORT_CHARS, SPIKE_CHAR,
                          BRIDGE_CHAR, PLANTER_CHAR, TURRET_CHAR, Board, read_levels, route_cells, solve)

# Primer nivel (1 = el primero) con los enemigos nuevos.
FIRST_LEVEL = 30
# (probabilidad acumulada, tipos): nada, torretas, plantadores o ambos.
CHOICES = [(0.25, ""), (0.55, TURRET_CHAR), (0.80, PLANTER_CHAR), (1.0, TURRET_CHAR + PLANTER_CHAR)]
EXTRA_EVERY = 600
MAX_PER_TYPE = 2
START_AWAY = 8
GOAL_AWAY = 4
ORIGIN_AWAY = 5
EXTRAS_AWAY = 2
PATH_NEAR = 3
ROOM = 14
# Casillas que pisan los enemigos (ver Level.enemy_can_pass): suelo sin
# puertas, muros destructibles, barrotes, teletransportes, pinchos ni puentes.
ENEMY_FLOOR = ".AB" + ENEMY_CHARS + "s" + "yorug"


def add(a, b):
    return (a[0] + b[0], a[1] + b[1])


def at(rows, cell):
    x, z = cell
    if z < 0 or z >= len(rows) or x < 0 or x >= len(rows[z]):
        return "~"
    return rows[z][x]


def bfs(rows, sources, ok, limit=None):
    dist = {c: 0 for c in sources}
    queue = list(sources)
    head = 0
    while head < len(queue):
        c = queue[head]
        head += 1
        if limit is not None and dist[c] >= limit:
            continue
        for d in DIRS:
            n = add(c, d)
            if n not in dist and ok(n):
                dist[n] = dist[c] + 1
                queue.append(n)
    return dist


def straight_view(rows, cell, reach=4):
    """Casillas libres que ve en línea recta (hasta `reach` por dirección)."""
    seen = 0
    for d in DIRS:
        c = cell
        for _ in range(reach):
            c = add(c, d)
            if at(rows, c) in "#~LMpqtvw12345YORUGCDEFH":
                break
            seen += 1
    return seen


def place(index, level):
    rows = [r.replace(TURRET_CHAR, ".").replace(PLANTER_CHAR, ".") for r in level["layout"]]
    rng = random.Random(index * 7919 + 13)
    if index + 1 == FIRST_LEVEL:
        kinds = TURRET_CHAR
    elif index + 1 == FIRST_LEVEL + 1:
        kinds = PLANTER_CHAR
    else:
        roll = rng.random()
        kinds = next(k for p, k in CHOICES if roll < p)
    if not kinds:
        return rows, ""
    walk_cells = [(x, z) for z, row in enumerate(rows) for x, c in enumerate(row) if c not in "#~LMpqtvw"]
    count = min(MAX_PER_TYPE, 1 + len(walk_cells) // EXTRA_EVERY)
    if index + 1 < FIRST_LEVEL + 2:
        count = 1

    board = Board(rows)
    result = solve(rows, level["heading"], buttons=level["buttons"])
    path = [c for c, _ in result[2]] + [board.goal] if result else []

    def enemy_ok(c):
        return at(rows, c) in ENEMY_FLOOR and c not in (board.start, board.goal)

    def any_floor(c):
        return at(rows, c) not in "#~LMpqtvw"

    from_start = bfs(rows, [board.start], any_floor)
    near_goal = bfs(rows, [board.goal], any_floor, GOAL_AWAY)
    near_path = bfs(rows, path, any_floor, PATH_NEAR) if path else {}
    routes, origins = set(), set()
    for z, row in enumerate(rows):
        for x, c in enumerate(row):
            if c in ENEMY_CHARS:
                origins.add((x, z))
            if c in PATROL_CHARS and c in level["patrols"]:
                routes |= set(route_cells((x, z), level["patrols"][c]))
    extras = set(level["chests"]) | set(level["checkpoints"])
    if level["collectible"]:
        extras.add(level["collectible"])
    if level["shop"]:
        extras |= set(level["shop"])
    near_extras = bfs(rows, list(extras), any_floor, EXTRAS_AWAY) if extras else {}

    placed = ""
    for kind in kinds:
        for _ in range(count):
            near_origin = bfs(rows, list(origins), any_floor, ORIGIN_AWAY - 1) if origins else {}
            best = None
            for c in walk_cells:
                if at(rows, c) != "." or from_start.get(c, 0) < START_AWAY or c in near_goal \
                        or c in near_origin or c in routes or c in near_extras:
                    continue
                if any(at(rows, add(c, d)) in TELEPORT_CHARS + SPIKE_CHAR + BRIDGE_CHAR for d in DIRS):
                    continue
                if len(bfs(rows, [c], enemy_ok, 3)) < ROOM:
                    continue
                score = rng.random() * 3.0 + (0.0 if c in near_path else 6.0)
                if kind == TURRET_CHAR:
                    score -= straight_view(rows, c) * 0.4
                if best is None or score < best[0]:
                    best = (score, c)
            if best is None:
                break
            x, z = best[1]
            rows[z] = rows[z][:x] + kind + rows[z][x + 1:]
            origins.add(best[1])
            placed += kind
    return rows, placed


def write(layouts):
    source = LEVELS_GD.read_text(encoding="utf-8")
    pattern = re.compile(r'("layout":\s*\[\n)(.*?)(\n\t\t\],)', re.S)
    index = 0

    def replace(match):
        nonlocal index
        rows = layouts[index]
        index += 1
        body = "\n".join(f'\t\t\t"{r}",' for r in rows)
        return match.group(1) + body + match.group(3)

    source = pattern.sub(replace, source)
    if index != len(layouts):
        raise SystemExit(f"Se han reescrito {index} mapas de {len(layouts)}")
    LEVELS_GD.write_text(source, encoding="utf-8")


def main():
    levels = read_levels()
    layouts = []
    for i, level in enumerate(levels):
        if i + 1 < FIRST_LEVEL:
            layouts.append(level["layout"])
            continue
        rows, placed = place(i, level)
        layouts.append(rows)
        summary = f"torretas {placed.count(TURRET_CHAR)}  plantadores {placed.count(PLANTER_CHAR)}" \
            if placed else "-"
        print(f"{i + 1:3} {level['name']:<24} {summary}", flush=True)
    write(layouts)


if __name__ == "__main__":
    main()
