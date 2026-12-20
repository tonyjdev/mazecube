#!/usr/bin/env python3
"""Generador de los niveles de mazmorras (zona IV, del 76 en adelante): los escribe por la salida estándar, para
pegar en su hueco de Levels.LIST (scripts/levels.gd).

Parte de los mapas de tools/build_zones.py (salas y laberintos con sus llaves, botones y peligros) y les
añade la oscuridad y las antorchas (ver docs/antorchas.md):
- 'a': la primera, en los primeros pasos del camino; las demás, cada TORCH_EVERY pasos.
- 'W' (hacheros apagados): muros a los que se llega en línea recta, cerca del camino y separados.
- 'Q' (ya encendidos): pocos, de referencia.
Ninguna cambia por dónde se pasa: los giros son los del mapa sin ellas.

Pone también el cubito dorado, los cofres y las casillas de inicio, con las mismas reglas que
place_collectibles.py y place_extras.py. Cada nivel lo hace un proceso. Es determinista.

Uso (desde la raíz del repositorio): python3 tools/build_dungeons.py [intentos] [primer_nivel] [último_nivel]
"""
import math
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

TORCH_EVERY = 20
APART = 7
# Candidatos válidos entre los que se elige (los cuatro primeros, ya aprobados, con 25).
MANY = 500

BASE = dict(patrols=0, chasers=0, blockers=0, speed=0, split=0, short=0, spikes=0, lasers=0, mortars=0)
CELLS = {"floor": "stone", "wall": "mossy_stone"}
CRYPT = {"floor": "stone", "wall": "stone_bricks"}
STORE = {"floor": "wood_planks", "wall": "stone_bricks"}
DEEP = {"floor": "stone_bricks", "wall": "mossy_stone"}
BRICK = {"floor": "stone", "wall": "brick"}
# Foso: islas sobre el vacío. Nunca del todo a oscuras, para que se vea el borde.
PIT = dict(BASE, kind="islands", kinds=bz.W_HARD, extra=1, path="stone", ruin="stone_bricks", theme=CELLS)
# "dark": "all" (todo el nivel) o la parte a oscuras, en fracciones del mapa (x, z, ancho, alto); el resto, en
# penumbra.
HALF = (0.5, 0, 0.5, 1)
SPECS = [
    dict(BASE, name="Los calabozos", kind="rooms", rooms=(3, 2), slot=(7, 5), gap=4, extra=1, items=["door"],
         patrols=1, turns=22, theme=CELLS, dark="all"),
    dict(BASE, name="La bodega", kind="maze", size=(25, 17), braid=0.08, items=["door", "break"], chasers=1,
         turns=27, theme=CRYPT, dark="all"),
    dict(BASE, name="Las criptas", kind="rooms", rooms=(3, 3), slot=(7, 6), gap=4, extra=1, items=["bars", "door"],
         patrols=1, spikes=4, turns=32, theme=CRYPT, dark="all"),
    dict(BASE, name="El cuerpo de guardia", kind="rooms", rooms=(4, 3), slot=(7, 5), gap=4, extra=2,
         items=["door", "bars", "door"], patrols=2, chasers=1, lasers=2, turns=37, theme=CELLS, dark=HALF),
    # Del 81 al 99: más largos poco a poco, con un respiro cada cuatro o cinco. Cada uno se apoya en una cosa.
    dict(BASE, name="El pozo", kind="maze", size=(27, 19), braid=0.09, items=["door"], chasers=1, spikes=4, turns=30,
         theme=DEEP, dark="all"),
    dict(BASE, name="La armería", kind="rooms", rooms=(4, 2), slot=(7, 6), gap=4, extra=1, items=["break", "door", "break"],
         patrols=2, lasers=3, turns=33, theme=BRICK, dark="all"),
    dict(BASE, name="Los grilletes", kind="rooms", rooms=(3, 3), slot=(7, 6), gap=4, extra=1, items=["bars", "door", "bars"],
         patrols=1, chasers=1, turns=35, theme=CELLS, dark="all"),
    dict(BASE, name="El osario", kind="maze", size=(31, 21), braid=0.08, items=["door", "break"], short=1, spikes=6,
         turns=36, theme=CRYPT, dark="all"),
    dict(PIT, name="El foso", grid=(3, 3), slot=(8, 7), gap=4, hanging=1, holes=0, items=["door", "bars"], patrols=1,
         turns=33, dark=(0.34, 0, 0.33, 1)),
    dict(BASE, name="El archivo", kind="rooms", rooms=(4, 3), slot=(7, 5), gap=4, extra=2, items=["door", "break", "door"],
         patrols=2, blockers=1, turns=38, theme=STORE, dark="all"),
    dict(BASE, name="Las despensas", kind="maze", size=(33, 21), braid=0.09, items=["door", "break", "door"], chasers=2,
         turns=39, theme=STORE, dark="all"),
    dict(BASE, name="Los pasadizos", kind="rooms", rooms=(4, 3), slot=(7, 6), gap=4, extra=1, items=["door", "bars"], split=1,
         patrols=1, spikes=4, turns=40, theme=CRYPT, dark="all"),
    dict(BASE, name="La guardia nocturna", kind="rooms", rooms=(5, 2), slot=(8, 6), gap=4, extra=2,
         items=["bars", "door", "bars"], patrols=4, lasers=3, turns=38, theme=BRICK, dark=HALF),
    dict(BASE, name="La capilla", kind="rooms", rooms=(3, 3), slot=(9, 7), gap=4, extra=2, items=["door", "break", "door"],
         patrols=2, spikes=6, turns=41, theme=DEEP, dark="all"),
    dict(BASE, name="El corredor de las sombras", kind="maze", size=(37, 19), braid=0.08, items=["door", "break"],
         chasers=1, lasers=5, turns=42, theme=CELLS, dark="all"),
    dict(BASE, name="El doble fondo", kind="rooms", rooms=(4, 3), slot=(7, 6), gap=4, extra=1, items=["door", "break", "door"],
         split=1, short=1, patrols=1, chasers=1, turns=44, theme=STORE, dark="all"),
    dict(PIT, name="El puente de los condenados", grid=(4, 2), slot=(9, 8), gap=5, hanging=2, holes=1,
         items=["door", "break", "door"], patrols=1, spikes=3, turns=40, theme=CRYPT, dark=(0, 0, 0.5, 1)),
    dict(BASE, name="La cámara de los cerrojos", kind="rooms", rooms=(4, 3), slot=(7, 6), gap=4, extra=2,
         items=["bars", "door", "bars", "door"], patrols=2, chasers=1, spikes=4, turns=45, theme=BRICK, dark="all"),
    dict(BASE, name="Los olvidados", kind="maze", size=(37, 25), braid=0.08, items=["door", "break", "door"], chasers=2,
         blockers=1, spikes=8, turns=46, theme=DEEP, dark="all"),
    dict(BASE, name="El mausoleo", kind="rooms", rooms=(4, 3), slot=(8, 7), gap=4, extra=2, items=["door", "bars", "door"],
         short=1, patrols=3, lasers=4, turns=46, theme=CRYPT, dark="all"),
    dict(BASE, name="El laberinto ciego", kind="maze", size=(41, 25), braid=0.09, items=["door", "break", "door"], split=1,
         chasers=2, spikes=6, turns=48, theme=CELLS, dark="all"),
    dict(PIT, name="El abismo sin fondo", grid=(4, 3), slot=(8, 7), gap=4, hanging=2, holes=1, extra=2,
         items=["door", "bars", "door"], patrols=2, chasers=1, turns=46, dark=(0.25, 0, 0.5, 1)),
    dict(BASE, name="La puerta del carcelero", kind="rooms", rooms=(5, 3), slot=(7, 6), gap=4, extra=2,
         items=["door", "bars", "door", "break"], patrols=3, chasers=1, lasers=3, spikes=5, turns=50, theme=CRYPT,
         dark="all"),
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
            area = (0, 0, w, h)
            if spec["dark"] != "all":
                x0, z0 = int(w * spec["dark"][0]), int(h * spec["dark"][1])
                area = (x0, z0, min(w - x0, math.ceil(w * spec["dark"][2])), min(h - z0, math.ceil(h * spec["dark"][3])))
            dark = {(x, z) for x in range(area[0], area[0] + area[2]) for z in range(area[1], area[1] + area[3])}
            level = add_torches(random.Random(seed), level, dark)
        except bz.Fail:
            continue
        valid += 1
        level["area"] = area
        if best is None or abs(level["turns"] - spec["turns"]) < abs(best["turns"] - spec["turns"]):
            best = level
        if best["turns"] == spec["turns"] or valid >= (25 if index < 4 else MANY):
            break
    if best is None:
        return index, None, f"{spec['name']}: SIN NIVEL"
    # El primero de SPECS es el nivel 77 (el 76 es FIRST).
    full = dict(best, name=spec["name"], number=77 + index, collectible=None, boss=False)
    result = ls.solve(best["layout"], best["heading"], buttons=best["buttons"])
    if result is None or result[0] != best["turns"]:
        return index, None, f"{spec['name']}: las antorchas cambian los giros"
    cell, _, with_turns = pc.place(full)
    full["collectible"] = cell
    star = pc.star_turns(with_turns)
    extra = pe.place(full)
    text = bz.to_gdscript(spec, best).rsplit("\n\t},", 1)[0]
    text += f'\n\t\t"collectible": {pe.vec(cell)},\n\t\t"star_turns": {star},\n'
    if "shop" in extra:
        text += f'\t\t"shop": {pe.vec(extra["shop"][0])},\n\t\t"shop_front": {pe.vec(extra["shop"][1])},\n'
    for field in ("chests", "checkpoints"):
        if extra.get(field):
            text += f'\t\t"{field}": [{", ".join(pe.vec(c) for c in extra[field])}],\n'
    marks = "".join(best["layout"])
    note = (f"{spec['name']}: {len(best['layout'][0])}x{len(best['layout'])} giros {best['turns']} (objetivo {spec['turns']}) "
            f"a {marks.count('a')} W {marks.count('W')} Q {marks.count('Q')} válidos {valid} {time.time() - t0:.0f}s")
    return index, (text, best["area"], spec), note


def look(theme, dark):
    """Campos comunes del final de cada nivel."""
    lines = [f'"dark": {dark}', f'"theme": {{"floor": "{theme["floor"]}", "wall": "{theme["wall"]}"}}', '"scenery": 6',
             '"decor": [{"kind": "dust"}]', '"background": Color(0.02, 0.02, 0.04)', '"sky_reflections": false']
    return "".join(f"\t\t{line},\n" for line in lines) + "\t},\n"


def main():
    attempts = int(sys.argv[1]) if len(sys.argv) > 1 else 12000
    first = int(sys.argv[2]) if len(sys.argv) > 2 else 76
    last = int(sys.argv[3]) if len(sys.argv) > 3 else 99
    jobs = [(i, attempts) for i in range(len(SPECS)) if first <= 77 + i <= last]
    with multiprocessing.Pool(min(len(SPECS), 8)) as pool:
        results = sorted(pool.imap_unordered(make, jobs), key=lambda r: r[0])
    for _, _, note in results:
        print(note, file=sys.stderr)
    if any(r[1] is None for r in results):
        return 1
    body = FIRST + look(CELLS, '{"ambient": 0.0}') if first <= 76 else ""
    for i, (text, area, spec), _ in results:
        dark = '{"ambient": 0.0}' if spec["dark"] == "all" else \
            '{"ambient": 0.0, "outside": 0.14, "areas": [Rect2i(%d, %d, %d, %d)]}' % area
        body += text + look(spec["theme"], dark)
    print(body, end="")
    return 0


if __name__ == "__main__":
    sys.exit(main())
