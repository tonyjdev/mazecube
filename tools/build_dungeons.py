#!/usr/bin/env python3
"""Generador de la zona de mazmorras: escribe scripts/dungeon_levels.gd.

Parte de los mapas de tools/build_zones.py (salas y laberintos con sus llaves, botones y peligros) y les
añade la oscuridad y las antorchas (ver docs/antorchas.md):
- 'a': la primera, en los primeros pasos del camino; las demás, cada TORCH_EVERY pasos.
- 'W' (hacheros apagados): muros a los que se llega en línea recta, cerca del camino y separados.
- 'Q' (ya encendidos): pocos, de referencia.
Ninguna cambia por dónde se pasa: los giros son los del mapa sin ellas.

Pone también el cubito dorado, los cofres y las casillas de inicio, con las mismas reglas que
place_collectibles.py y place_extras.py. Cada nivel lo hace un proceso. Es determinista.

Uso (desde la raíz del repositorio): python3 tools/build_dungeons.py [intentos]
"""
import multiprocessing
import random
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_zones as bz  # noqa: E402
import level_solver as ls  # noqa: E402
import place_collectibles as pc  # noqa: E402
import place_extras as pe  # noqa: E402

OUTPUT = Path(__file__).resolve().parents[1] / "scripts" / "dungeon_levels.gd"
TORCH_EVERY = 20
APART = 7

BASE = dict(patrols=0, chasers=0, blockers=0, speed=0, split=0, short=0, spikes=0, lasers=0, mortars=0)
CELLS = {"floor": "stone", "wall": "mossy_stone"}
CRYPT = {"floor": "stone", "wall": "stone_bricks"}
# "dark": "all" (todo el nivel) o "half" (la mitad derecha).
SPECS = [
    dict(BASE, name="Los calabozos", kind="rooms", rooms=(3, 2), slot=(7, 5), gap=4, extra=1, items=["door"],
         patrols=1, turns=22, theme=CELLS, dark="all"),
    dict(BASE, name="La bodega", kind="maze", size=(25, 17), braid=0.08, items=["door", "break"], chasers=1,
         turns=27, theme=CRYPT, dark="all"),
    dict(BASE, name="Las criptas", kind="rooms", rooms=(3, 3), slot=(7, 6), gap=4, extra=1, items=["bars", "door"],
         patrols=1, spikes=4, turns=32, theme=CRYPT, dark="all"),
    dict(BASE, name="El cuerpo de guardia", kind="rooms", rooms=(4, 3), slot=(7, 5), gap=4, extra=2,
         items=["door", "bars", "door"], patrols=2, chasers=1, lasers=2, turns=37, theme=CELLS, dark="half"),
]

FIRST = '''	{
		"name": "Primeras antorchas",
		"turns": 16,
		"start_heading": Vector2i(1, 0),
		"layout": [
			"#########W#############",
			"#A..a.........#########",
			"#########.###.#########",
			"#########.###Y#########",
			"#########3#W#.#######W#",
			"#B......#.#...#...a...#",
			"#.#####.#.#.###.###.#.#",
			"#.....#.#y#.#.....#...#",
			"###.###.###.###.#.#.#.#",
			"#...#.....#.....#.#.#.#",
			"#.###.###.#######.#.#.#",
			"#...#.......#.....#...#",
			"#.#.#######.#.#######.#",
			"#.........#...........#",
			"###########W#########W#",
		],
		"collectible": Vector2i(13, 7),
		"star_turns": 24,
'''


def apart(a, b):
    return abs(a[0] - b[0]) + abs(a[1] - b[1])


def add_torches(rng, level, dark_cells):
    rows = level["layout"]
    grid = [list(r) for r in rows]
    path = [c for c, _ in ls.solve(rows, level["heading"], buttons=level["buttons"])[2]]
    free, start, goal = ls.parse(rows)
    routes = set(bz.patrol_cells(dict(level, grid=grid)))
    used = []
    # Las que se cogen.
    k = 3
    while k < len(path) - 6:
        here = [i for i in range(k, min(k + 8, len(path))) if grid[path[i][1]][path[i][0]] == "."
                and path[i] not in routes and path[i] in dark_cells
                and all(apart(path[i], o) >= APART for o in used)]
        if here:
            x, z = path[here[0]]
            grid[z][x] = "a"
            used.append((x, z))
            k = here[0] + TORCH_EVERY
        else:
            k += 4
    if not used:
        raise bz.Fail("sin sitio para la antorcha")
    # Muros con una sola casilla libre delante y otra detrás de ella.
    spots = []
    for z, row in enumerate(rows):
        for x, c in enumerate(row):
            if c != "#":
                continue
            sides = [(x + dx, z + dz) for dx, dz in ls.DIRS if (x + dx, z + dz) in free]
            if len(sides) != 1 or sides[0] not in dark_cells or rows[sides[0][1]][sides[0][0]] != ".":
                continue
            front = sides[0]
            if (2 * front[0] - x, 2 * front[1] - z) not in free:
                continue
            near = min(apart(front, p) for p in path)
            spots.append((near, rng.random(), (x, z), front))
    spots.sort()
    walls = []
    for want, symbol, reach in ((max(3, len(path) // 14), "W", 2), (max(1, len(path) // 45), "Q", 5)):
        for near, _, cell, front in spots:
            if want == 0 or near > reach:
                break
            if any(apart(cell, o) < APART for o in walls) or apart(front, start) < 3:
                continue
            grid[cell[1]][cell[0]] = symbol
            walls.append(cell)
            want -= 1
    level = dict(level, layout=["".join(r) for r in grid])
    problems = ls.check_torches(level["layout"])
    if problems or sum(r.count("W") for r in level["layout"]) < 3:
        raise bz.Fail("antorchas: " + "; ".join(problems))
    return level


def make(args):
    index, attempts = args
    spec = SPECS[index]
    best, valid, t0 = None, 0, time.time()
    for seed in range(7600 + index * 1000, 7600 + index * 1000 + attempts):
        try:
            level = bz.build(spec, seed)
            w, h = len(level["layout"][0]), len(level["layout"])
            area = (w // 2, 0, w - w // 2, h) if spec["dark"] == "half" else (0, 0, w, h)
            dark = {(x, z) for x in range(area[0], area[0] + area[2]) for z in range(area[1], area[1] + area[3])}
            level = add_torches(random.Random(seed), level, dark)
        except bz.Fail:
            continue
        valid += 1
        level["area"] = area
        if best is None or abs(level["turns"] - spec["turns"]) < abs(best["turns"] - spec["turns"]):
            best = level
        if best["turns"] == spec["turns"] or valid >= 25:
            break
    if best is None:
        return index, None, f"{spec['name']}: SIN NIVEL"
    full = dict(best, name=spec["name"], collectible=None, boss=False)
    result = ls.solve(best["layout"], best["heading"], buttons=best["buttons"])
    if result is None or result[0] != best["turns"]:
        return index, None, f"{spec['name']}: las antorchas cambian los giros"
    cell, _, with_turns = pc.place(full)
    full["collectible"] = cell
    star = pc.star_turns(with_turns)
    extra = pe.place(1, full)
    text = bz.to_gdscript(spec, best).rsplit("\n\t},", 1)[0]
    text += f'\n\t\t"collectible": {pe.vec(cell)},\n\t\t"star_turns": {star},\n'
    for field in ("chests", "checkpoints"):
        if extra.get(field):
            text += f'\t\t"{field}": [{", ".join(pe.vec(c) for c in extra[field])}],\n'
    marks = "".join(best["layout"])
    note = (f"{spec['name']}: {len(best['layout'][0])}x{len(best['layout'])} giros {best['turns']} (objetivo {spec['turns']}) "
            f"a {marks.count('a')} W {marks.count('W')} Q {marks.count('Q')} válidos {valid} {time.time() - t0:.0f}s")
    return index, (text, best["area"], spec), note


def look(theme, dark, number, last):
    """Campos comunes del final de cada nivel."""
    decor = ['{"kind": "dust"}'] + (['{"kind": "bats"}'] if number % 2 == 0 else [])
    lines = [f'"dark": {dark}', f'"theme": {{"floor": "{theme["floor"]}", "wall": "{theme["wall"]}"}}', '"scenery": 6',
             f'"decor": [{", ".join(decor)}]', '"background": Color(0.02, 0.02, 0.04)', '"sky_reflections": false']
    lines.append('"next": "carcelero"' if last else f'"next": "mazmorra{number + 1}"')
    return "".join(f"\t\t{line},\n" for line in lines) + "\t},\n"


def main():
    attempts = int(sys.argv[1]) if len(sys.argv) > 1 else 1500
    with multiprocessing.Pool(min(len(SPECS), 8)) as pool:
        results = sorted(pool.imap_unordered(make, [(i, attempts) for i in range(len(SPECS))]), key=lambda r: r[0])
    for _, _, note in results:
        print(note)
    if any(r[1] is None for r in results):
        return 1
    body = FIRST + look(CELLS, '{"ambient": 0.0}', 1, False)
    for i, (text, area, spec), _ in results:
        dark = '{"ambient": 0.0}' if spec["dark"] == "all" else \
            '{"ambient": 0.0, "outside": 0.14, "areas": [Rect2i(%d, %d, %d, %d)]}' % area
        body += text + look(spec["theme"], dark, i + 2, i == len(SPECS) - 1)
    OUTPUT.write_text('''class_name DungeonLevels
extends RefCounted
## Niveles de la zona de mazmorras (ver docs/zona_mazmorras.md), todavía fuera de Levels.LIST: se
## prueban como arenas, uno detrás de otro (ver BossArena). Los escribe tools/build_dungeons.py.

const LIST: Array[Dictionary] = [
''' + body + "]\n", encoding="utf-8")
    print("->", OUTPUT)
    return 0


if __name__ == "__main__":
    sys.exit(main())
