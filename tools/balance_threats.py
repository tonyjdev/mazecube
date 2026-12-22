#!/usr/bin/env python3
"""Reparte los enemigos y los peligros de los niveles para que no se repitan.

Antes, casi todos los niveles de una misma zona llevaban la misma mezcla
(perseguidor, obstáculo y patrulleros en las zonas I-II; pinchos, láseres,
bombas, perseguidor, obstáculo y patrulleros en todos los de las zonas III-V)
y solo cambiaba la cantidad. Este script los vuelve a repartir:

- Amenazas que reparte (las que no cambian el recorrido): perseguidores 'x',
  obstáculos 'z', patrulleros 'i' 'j' 'k' 'm' 'n' (con su ruta), torretas
  'T', plantadores 'P', pinchos '^', cañones láser 'L' y cañones de bombas
  'M'. No toca llaves, puertas, botones, barrotes, muros destructibles,
  portales, puentes ni el vacío, que forman parte del puzle.
- Cada amenaza se presenta en un nivel (INTRO): allí es la protagonista, con
  poca compañía, y en los INTRO_BOOST niveles siguientes sale más a menudo.
- Cada nivel tiene un presupuesto de peligro (BUDGET) que crece con el
  número de nivel y con su tamaño, en oleadas de cinco niveles (WAVE: el
  primero de cada cinco es un respiro y el quinto el más duro) y más bajo en
  los niveles que presentan el vacío y los puentes (LIGHT).
- Cada nivel elige FEATURED amenazas entre las ya presentadas: una
  protagonista (se lleva PROTAGONIST_SHARE del presupuesto) y el resto a
  partes iguales. Las que han salido en los niveles anteriores pesan menos
  (RECENT_WEIGHT) y la protagonista no se repite de un nivel al siguiente,
  así que la mezcla cambia de nivel a nivel.
- Lo que cuesta cada amenaza está en COST. Si no cabe todo lo pedido (no hay
  sitio para más láseres, por ejemplo), lo que sobra se reparte entre las
  demás elegidas.

Los niveles 1-16 (presentación de los mecanismos básicos y de los tres
primeros enemigos), el 34 y el 60 (jefes) y los 61-68 (portales, pinchos, láseres y bombas en niveles
hechos a mano) no se tocan (FIXED).

Los cañones y los obstáculos cuentan como muros para el resolvedor: un cañón
que se quita pasa a ser muro (no cambia nada), y un obstáculo solo se quita
o se pone si los giros del nivel y los del cubito dorado no cambian. El resto
cuenta como suelo. Así "turns", "star_turns", cofres y casillas de inicio
siguen valiendo. Los "spawners" de los niveles que toca se quitan: el número
de enemigos ya lo da el presupuesto.

Es determinista (una semilla por nivel). Si se regenera un nivel con
build_levels.py, build_islands.py o build_zones.py, hay que volver a
ejecutarlo después de place_collectibles.py y place_extras.py. Después,
"python3 tools/level_solver.py validate".

Uso (desde la raíz del repositorio): python3 tools/balance_threats.py [--dry-run]
"""
import argparse
import math
import random
import re
import sys

from level_solver import (BUTTON_CHARS, DIRS, LEVELS_GD, MORTAR_RANGE, PATROL_CHARS, PATROL_MIN_EXITS,
                          TELEPORT_CHARS, check_enemies, check_lasers, check_mortars, patrol_exits,
                          read_levels, route_cells, solve, with_chests)

DEBUG = False
# Los que ya están hechos y aprobados (el reparto depende del número de nivel y
# saldría otro): solo se reparte en los nuevos que se quiten de aquí.
FIXED = set(range(1, 101)) | {125} | set(range(126, 150)) | set(range(150, 201))
TYPES = ["x", "z", "pat", "T", "P", "^", "L", "M"]
NAMES = {"x": "perseguidores", "z": "obstáculos", "pat": "patrulleros", "T": "torretas",
         "P": "plantadores", "^": "pinchos", "L": "láseres", "M": "bombas", "!": "desprendimientos"}
# Nivel (1 = el primero) en el que se presenta cada amenaza.
INTRO = {"pat": 14, "x": 15, "z": 16, "^": 19, "T": 22, "L": 26, "P": 29, "M": 38}
INTRO_BOOST = 3
# Peligro de cada unidad.
COST = {"x": 3.0, "z": 2.0, "pat": 2.0, "T": 3.0, "P": 3.0, "^": 0.5, "L": 1.0, "M": 2.5}
# Peso base al elegir (las amenazas de una sola casilla salen algo menos).
BASE_WEIGHT = {"x": 1.0, "z": 0.7, "pat": 1.0, "T": 1.0, "P": 0.9, "^": 1.0, "L": 1.0, "M": 0.8}
# Peligro por cada 100 casillas pisables: del primer nivel que se reparte al
# último (curva suave) y mínimo por nivel.
DENSITY_FROM, DENSITY_TO, DENSITY_POWER = 1.6, 4.6, 0.85
MIN_BUDGET = 3.0
WAVE = {1: 0.75, 2: 0.95, 3: 1.05, 4: 1.15, 0: 1.25}
LIGHT = {32: 0.5, 34: 0.4, 35: 0.45, 36: 0.8}
PROTAGONIST_SHARE = 0.5
INTRO_SHARE = 0.7
RECENT_WEIGHT = (0.15, 0.45, 0.75)

START_AWAY = 8
SPIKE_START_AWAY = 5
GOAL_AWAY = 3
ORIGIN_AWAY = 5
CHECKPOINT_AWAY = 4
ROOM = 14
SPIKE_GAP = 2
LASER_GAP = 2
MORTAR_GAP = 7
MORTAR_START_AWAY = 7.0
MORTAR_MIN_CELLS = 18
PATROL_LENGTHS = (3, 4, 5, 6)
# Desprendimientos ('!', zona V): se ponen aparte, después del reparto y con su
# propio azar (así no cambia lo demás), del ROCKFALL_FROM en adelante (el
# primero, con más grupos) hasta el ROCKFALL_TO.
ROCKFALL_FROM, ROCKFALL_TO = 105, 124
ROCKFALL_GAP = 5
NOT_FLOOR = "#~LM" + BUTTON_CHARS
LASER_STOP = "#LMz" + BUTTON_CHARS + "12345" + "YORUG" + "CDEFH"


def add(a, b):
    return (a[0] + b[0], a[1] + b[1])


def manhattan(a, b):
    return abs(a[0] - b[0]) + abs(a[1] - b[1])


def caps(walk):
    return {"x": min(5, 1 + walk // 250), "z": min(3, 1 + walk // 400), "pat": min(5, 1 + walk // 180),
            "T": min(4, 1 + walk // 300), "P": min(3, 1 + walk // 350), "^": min(24, max(3, walk // 40)),
            "L": min(18, max(2, walk // 50)), "M": min(7, max(1, walk // 140))}


class Context:
    def __init__(self, level):
        self.level = level
        self.grid = [list(r) for r in level["layout"]]
        self.h, self.w = len(self.grid), len(self.grid[0])
        self.patrols = {}
        self.mortars = {}
        self.blockers = []
        self.enemies = []  # orígenes de enemigos (incluidos los obstáculos)
        self.spikes = []
        self.lasers = []
        self.routes = set()
        self.reserved = set(level["chests"]) | set(level["checkpoints"])
        if level["collectible"]:
            self.reserved.add(level["collectible"])
        if level["shop"]:
            self.reserved |= set(level["shop"])
        for z, row in enumerate(self.grid):
            for x, c in enumerate(row):
                if c in "xTPV^!" + PATROL_CHARS:
                    row[x] = "."
                elif c in "LM":
                    row[x] = "#"
                elif c == "z":
                    self.blockers.append((x, z))
        self.start = self.find("A")
        self.goal = self.find("B")
        rows = with_chests(self.rows(), level["chests"])
        result = solve(rows, level["heading"], buttons=level["buttons"])
        self.path = [c for c, _ in result[2]] + [self.goal] if result else []
        self.path_set = set(self.path)
        self.from_start = self.bfs([self.start], self.any_floor)
        self.near_goal = self.bfs([self.goal], self.any_floor, GOAL_AWAY)
        self.near_path = self.bfs(self.path, self.any_floor, 3) if self.path else {}
        cps = level["checkpoints"]
        self.near_cp = self.bfs(cps, self.any_floor, CHECKPOINT_AWAY) if cps else {}
        self.walk = sum(1 for r in self.grid for c in r if c not in NOT_FLOOR)

    def rows(self):
        return ["".join(r) for r in self.grid]

    def at(self, c):
        x, z = c
        if 0 <= z < self.h and 0 <= x < self.w:
            return self.grid[z][x]
        return "~"

    def find(self, ch):
        for z, row in enumerate(self.grid):
            for x, c in enumerate(row):
                if c == ch:
                    return (x, z)
        return None

    def any_floor(self, c):
        return self.at(c) not in NOT_FLOOR

    def enemy_floor(self, c):
        return self.at(c) in ".AByorugsxzTP" + PATROL_CHARS and c not in (self.start, self.goal)

    def bfs(self, sources, ok, limit=None):
        dist = {c: 0 for c in sources}
        queue, head = list(sources), 0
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

    def near_special(self, c):
        """Junto a portales o puentes."""
        return any(self.at(add(c, d)) in TELEPORT_CHARS + "=" for d in DIRS)

    def plain_cells(self):
        return [(x, z) for z, row in enumerate(self.grid) for x, ch in enumerate(row)
                if ch == "." and (x, z) not in self.reserved]

    def enemy_spot_ok(self, c):
        if self.at(c) != "." or c in self.reserved or c in self.routes:
            return False
        if self.from_start.get(c, 0) < START_AWAY or c in self.near_goal or c in self.near_cp:
            return False
        if any(manhattan(c, o) < ORIGIN_AWAY for o in self.enemies):
            return False
        if any(manhattan(c, s) <= 1 for s in self.spikes) or self.near_special(c):
            return False
        return len(self.bfs([c], self.enemy_floor, 3)) >= ROOM

    def score(self, rng, c):
        return rng.random() * 3.0 + (0.0 if c in self.near_path else 6.0)

    def put(self, c, ch):
        self.grid[c[1]][c[0]] = ch


# --- Colocación ---------------------------------------------------------------

def straight_view(ctx, c, reach=4):
    seen = 0
    for d in DIRS:
        p = c
        for _ in range(reach):
            p = add(p, d)
            if ctx.at(p) in LASER_STOP or ctx.at(p) == "~":
                break
            seen += 1
    return seen


def place_walker(ctx, rng, ch):
    """Perseguidor, torreta o plantador: casilla con sitio, cerca del camino."""
    best = None
    for c in ctx.plain_cells():
        if not ctx.enemy_spot_ok(c):
            continue
        s = ctx.score(rng, c)
        if ch == "T":
            s -= straight_view(ctx, c) * 0.4
        if best is None or s < best[0]:
            best = (s, c)
    if best is None:
        return False
    ctx.put(best[1], ch)
    ctx.enemies.append(best[1])
    return True


def place_patrol(ctx, rng, letter):
    """Patrullero de ida y vuelta en un pasillo recto, o en circuito
    rectangular en una sala."""
    options = []
    for c in ctx.plain_cells():
        if not ctx.enemy_spot_ok(c):
            continue
        for d, name in (((1, 0), "R"), ((0, 1), "D"), ((-1, 0), "L"), ((0, -1), "U")):
            for n in PATROL_LENGTHS:
                cells = [c]
                for _ in range(n):
                    cells.append(add(cells[-1], d))
                if all(ctx.at(p) == "." and p not in ctx.reserved and p not in ctx.routes
                       and p not in (ctx.start, ctx.goal) and not ctx.near_special(p)
                       and all(manhattan(p, s) > 0 for s in ctx.spikes) for p in cells):
                    options.append((c, f"{name}{n}", cells))
        # Circuito: derecha, abajo, izquierda, arriba.
        for wx, hz in ((3, 2), (2, 3), (3, 3), (4, 2)):
            route = f"R{wx} D{hz} L{wx} U{hz}"
            cells = route_cells(c, route)
            if all(ctx.at(p) == "." and p not in ctx.reserved and p not in ctx.routes
                   and p not in (ctx.start, ctx.goal) and not ctx.near_special(p) for p in cells):
                options.append((c, route, cells))
    free = {(x, z) for z, row in enumerate(ctx.grid) for x, ch in enumerate(row) if ch not in NOT_FLOOR + "z"}
    best = None
    for c, route, cells in options:
        total, lateral = patrol_exits(free, cells)
        if total < PATROL_MIN_EXITS or lateral < 1:
            continue
        on_path = sum(1 for p in cells if p in ctx.path_set)
        s = rng.random() * 3.0 - min(on_path, 3) * 1.5 + (0.0 if c in ctx.near_path else 4.0)
        if best is None or s < best[0]:
            best = (s, c, route, cells)
    if best is None:
        return False
    _, c, route, cells = best
    ctx.put(c, letter)
    ctx.patrols[letter] = route
    ctx.routes |= set(cells)
    ctx.enemies.append(c)
    return True


def place_spikes(ctx, rng, count, runs):
    """Pinchos: la mitad en el camino; si son protagonistas, en tiras de
    dos o tres casillas seguidas del camino."""
    def ok(c):
        if ctx.at(c) != "." or c in ctx.reserved or c in ctx.routes:
            return False
        if ctx.from_start.get(c, 0) < SPIKE_START_AWAY or c in ctx.near_goal or c in ctx.near_cp:
            return False
        if ctx.near_special(c) or any(manhattan(c, e) <= 1 for e in ctx.enemies):
            return False
        return True

    placed = 0
    if runs:
        segments = []
        for i in range(len(ctx.path) - 2):
            a, b, cc = ctx.path[i:i + 3]
            if (b[0] - a[0], b[1] - a[1]) == (cc[0] - b[0], cc[1] - b[1]) and all(ok(p) for p in (a, b, cc)):
                segments.append((a, b, cc))
        rng.shuffle(segments)
        for seg in segments:
            if placed + 2 > count:
                break
            length = 3 if count - placed >= 3 and rng.random() < 0.5 else 2
            cells = seg[:length]
            if all(ok(p) and all(manhattan(p, s) > SPIKE_GAP for s in ctx.spikes) for p in cells):
                for p in cells:
                    ctx.put(p, "^")
                ctx.spikes.extend(cells)
                placed += len(cells)
    on_path = [c for c in ctx.path if ok(c)]
    rest = [c for c in ctx.plain_cells() if c not in ctx.path_set and ok(c)]
    rng.shuffle(on_path)
    rng.shuffle(rest)
    for pool, want in ((on_path, placed + (count - placed + 1) // 2), (rest, count), (on_path, count)):
        for c in pool:
            if placed >= want:
                break
            if ok(c) and all(manhattan(c, s) > SPIKE_GAP for s in ctx.spikes):
                ctx.put(c, "^")
                ctx.spikes.append(c)
                placed += 1
    return placed


def place_lasers(ctx, rng, count):
    """Cañones láser en muros con una sola casilla libre al lado cuyo disparo
    cruza el camino (sin recorrerlo a lo largo) y no pasa por la salida, las
    casillas de inicio ni los cofres."""
    pdirs = {}
    for a, b in zip(ctx.path, ctx.path[1:]):
        if manhattan(a, b) == 1:
            axis = (abs(b[0] - a[0]), abs(b[1] - a[1]))
            pdirs.setdefault(a, set()).add(axis)
            pdirs.setdefault(b, set()).add(axis)
    shop = set(ctx.level["shop"] or ())
    protected = {c for c in ctx.from_start if ctx.from_start[c] <= 3} | set(ctx.level["checkpoints"]) \
        | set(ctx.level["chests"])
    options = []
    for z, row in enumerate(ctx.grid):
        for x, ch in enumerate(row):
            if ch != "#" or (x, z) in shop:
                continue
            sides = [d for d in DIRS if ctx.at(add((x, z), d)) not in NOT_FLOOR + "z"]
            if any(ctx.at(add((x, z), d)) == "z" for d in DIRS):
                continue
            if len(sides) != 1:
                continue
            d = sides[0]
            ray, p = [], add((x, z), d)
            while 0 <= p[1] < ctx.h and 0 <= p[0] < ctx.w and ctx.at(p) not in LASER_STOP:
                if ctx.at(p) != "~":
                    ray.append(p)
                p = add(p, d)
            if len(ray) < 2 or protected & set(ray):
                continue
            axis = (abs(d[0]), abs(d[1]))
            crossing = sum(1 for c in ray if c in pdirs and axis not in pdirs[c])
            along = sum(1 for c in ray if c in pdirs and axis in pdirs[c])
            if crossing < 1 or along > 1:
                continue
            options.append(((x, z), min(crossing, 3) + rng.random() * 1.5))
    options.sort(key=lambda o: -o[1])
    placed = 0
    for c, _ in options:
        if placed >= count:
            break
        if all(manhattan(c, o) > LASER_GAP for o in ctx.lasers):
            ctx.put(c, "L")
            ctx.lasers.append(c)
            placed += 1
    return placed


def place_mortars(ctx, rng, count):
    floor = [(x, z) for z, row in enumerate(ctx.grid) for x, c in enumerate(row) if c not in NOT_FLOOR]
    shop = set(ctx.level["shop"] or ())
    reach2 = MORTAR_RANGE * MORTAR_RANGE
    options = []
    for z, row in enumerate(ctx.grid):
        for x, ch in enumerate(row):
            if ch != "#" or (x, z) in shop:
                continue
            walls = sum(1 for d in DIRS if ctx.at(add((x, z), d)) in "#LM")
            border = x in (0, ctx.w - 1) or z in (0, ctx.h - 1)
            if walls < 2 and not border:
                continue
            if math.dist((x, z), ctx.start) <= MORTAR_START_AWAY:
                continue
            if any(math.dist((x, z), cp) <= CHECKPOINT_AWAY + 1 for cp in ctx.level["checkpoints"]):
                continue
            reach = [c for c in floor if (c[0] - x) ** 2 + (c[1] - z) ** 2 <= reach2]
            if len(reach) < MORTAR_MIN_CELLS:
                continue
            on_path = sum(1 for c in reach if c in ctx.path_set)
            if on_path < 6:
                continue
            # Hacia dónde mira en reposo: donde más suelo tiene delante.
            facing = max(((0, 1), (1, 0), (0, -1), (-1, 0)),
                         key=lambda f: sum(1 for c in reach if (c[0] - x) * f[0] + (c[1] - z) * f[1] >= 1))
            options.append(((x, z), facing, min(on_path, 30) / 10.0 + rng.random() * 2.0))
    options.sort(key=lambda o: -o[2])
    placed = 0
    for c, f, _ in options:
        if placed >= count:
            break
        if all(manhattan(c, o) > MORTAR_GAP for o in ctx.mortars):
            ctx.put(c, "M")
            ctx.mortars[c] = f
            placed += 1
    return placed


def solved(ctx):
    """(giros, giros con el cubito dorado) del mapa tal como está ahora."""
    rows = with_chests(ctx.rows(), ctx.level["chests"])
    a = solve(rows, ctx.level["heading"], buttons=ctx.level["buttons"])
    if a is None:
        return None
    b = solve(rows, ctx.level["heading"], buttons=ctx.level["buttons"], collectible=ctx.level["collectible"]) \
        if ctx.level["collectible"] else (0,)
    return (a[0], b[0] if b else None)


def place_blockers(ctx, rng, count, reference):
    """Deja `count` obstáculos: quita o pone sin cambiar los giros."""
    keep = list(ctx.blockers)
    rng.shuffle(keep)
    while len(keep) > count:
        c = keep.pop()
        ctx.put(c, ".")
        if solved(ctx) != reference:
            ctx.put(c, "z")
            keep.insert(0, c)
            break
    ctx.blockers = keep
    ctx.enemies.extend(keep)
    if len(keep) >= count:
        return len(keep)
    candidates = []
    for c in ctx.plain_cells():
        if not ctx.enemy_spot_ok(c) or ctx.from_start.get(c, 0) < 10 \
                or any(ctx.at(add(c, d)) == "L" for d in DIRS):
            continue
        straight = (ctx.any_floor(add(c, (1, 0))) and ctx.any_floor(add(c, (-1, 0)))
                    and not ctx.any_floor(add(c, (0, 1))) and not ctx.any_floor(add(c, (0, -1)))) or \
                   (ctx.any_floor(add(c, (0, 1))) and ctx.any_floor(add(c, (0, -1)))
                    and not ctx.any_floor(add(c, (1, 0))) and not ctx.any_floor(add(c, (-1, 0))))
        if straight:
            continue
        candidates.append((ctx.score(rng, c), c))
    candidates.sort()
    tries = 0
    for _, c in candidates:
        if len(ctx.blockers) >= count or tries >= 6:
            break
        if not ctx.enemy_spot_ok(c):
            continue
        tries += 1
        ctx.put(c, "z")
        if solved(ctx) == reference:
            ctx.blockers.append(c)
            ctx.enemies.append(c)
        else:
            ctx.put(c, ".")
    return len(ctx.blockers)


# --- Plan ---------------------------------------------------------------------

def budget(number, walk):
    first, last = 17, 200
    t = min(1.0, max(0.0, (number - first) / (last - first)))
    density = DENSITY_FROM + (DENSITY_TO - DENSITY_FROM) * t ** DENSITY_POWER
    b = max(MIN_BUDGET + number * 0.04, density * walk / 100.0)
    return b * WAVE[number % 5] * LIGHT.get(number, 1.0)


def choose(number, rng, history):
    """Amenazas elegidas: [protagonista, otras...]."""
    unlocked = [t for t in TYPES if INTRO[t] <= number]
    intro = [t for t in unlocked if INTRO[t] == number]
    if number < 30:
        k = 2
    elif number < 55:
        k = rng.choice((2, 3, 3))
    elif number < 85:
        k = rng.choice((2, 3, 3, 4))
    else:
        k = rng.choice((3, 3, 4, 4))
    if intro:
        k = 2
    k = min(k, len(unlocked))

    def weight(t):
        w = BASE_WEIGHT[t]
        for back, factor in enumerate(RECENT_WEIGHT, 1):
            if len(history) >= back and t in history[-back]:
                w *= factor
        if 0 < number - INTRO[t] <= INTRO_BOOST:
            w *= 3.0
        return w

    def pick(pool, avoid=()):
        pool = [t for t in pool if t not in avoid]
        total = sum(weight(t) for t in pool)
        r = rng.random() * total
        for t in pool:
            r -= weight(t)
            if r <= 0:
                return t
        return pool[-1]

    if intro:
        chosen = [intro[0]]
    else:
        last_lead = history[-1][0] if history and history[-1] else None
        chosen = [pick(unlocked, avoid=(last_lead,) if len(unlocked) > 1 else ())]
    for _ in range(50):
        if len(chosen) >= k:
            break
        t = pick(unlocked, avoid=chosen)
        chosen.append(t)
    # Que la combinación no sea la misma que la del nivel anterior.
    if history and set(chosen) == set(history[-1]) and len(unlocked) > k:
        spare = [t for t in unlocked if t not in chosen]
        chosen[-1] = pick(spare)
    return chosen, bool(intro)


def plan_counts(chosen, is_intro, total, cap):
    share_lead = INTRO_SHARE if is_intro else PROTAGONIST_SHARE
    if len(chosen) == 1:
        share_lead = 1.0
    shares = {chosen[0]: share_lead}
    for t in chosen[1:]:
        shares[t] = (1.0 - share_lead) / (len(chosen) - 1)
    counts = {}
    for t in chosen:
        counts[t] = max(1, min(cap[t], round(shares[t] * total / COST[t])))
    if is_intro:
        # Compañía ligera en los niveles de presentación.
        for t in chosen[1:]:
            counts[t] = min(counts[t], 1 if COST[t] >= 2 else 3)
    return counts


def add_units(ctx, rng, t, n, letters, runs=False, reference=None):
    """Pone hasta n unidades de t; devuelve cuántas ha podido."""
    if n <= 0:
        return 0
    if t == "z":
        before = len(ctx.blockers)
        return place_blockers(ctx, rng, before + n, reference) - before
    if t == "L":
        return place_lasers(ctx, rng, n)
    if t == "M":
        return place_mortars(ctx, rng, n)
    if t == "^":
        return place_spikes(ctx, rng, n, runs)
    got = 0
    for _ in range(n):
        if t == "pat":
            letter = next(letters, None)
            if not letter or not place_patrol(ctx, rng, letter):
                break
        elif not place_walker(ctx, rng, t):
            break
        got += 1
    return got


def place_all(ctx, rng, counts, chosen, cap, reference, total, unlocked):
    placed = {}
    letters = iter(PATROL_CHARS)
    order = sorted(counts, key=lambda t: ["z", "L", "M", "pat", "T", "x", "P", "^"].index(t))
    for t in order:
        if t == "z":
            placed[t] = place_blockers(ctx, rng, counts[t], reference)
        else:
            placed[t] = add_units(ctx, rng, t, counts[t], letters, runs=(t == chosen[0]))

    def deficit():
        return total - sum(COST[t] * n for t, n in placed.items())

    # Lo que no ha cabido se reparte entre las elegidas que aún caben y, si
    # sigue faltando mucho, en otra amenaza ya presentada.
    for t in [t for t in chosen if t != "z"]:
        n = min(cap[t] - placed.get(t, 0), int(deficit() / COST[t]))
        placed[t] = placed.get(t, 0) + add_units(ctx, rng, t, n, letters)
    others = [t for t in unlocked if t not in chosen and t != "z"]
    rng.shuffle(others)
    for t in others:
        if deficit() < total * 0.25:
            break
        n = min(cap[t], int(deficit() / COST[t]))
        got = add_units(ctx, rng, t, n, letters)
        if got:
            placed[t] = got
            chosen.append(t)
    return placed


def balance(number, level, history):
    rng = random.Random(number * 104729 + 7)
    ctx = Context(level)
    reference = solved(ctx) if ctx.blockers else None
    if ctx.blockers and reference is None:
        raise SystemExit(f"nivel {number}: sin solución")
    chosen, is_intro = choose(number, rng, history)
    cap = caps(ctx.walk)
    total = budget(number, ctx.walk)
    counts = plan_counts(chosen, is_intro, total, cap)
    if ctx.blockers and "z" not in counts:
        # Los que ya hay se intentan quitar; los que no se puedan se quedan.
        counts["z"] = 0
    if "z" in counts and reference is None:
        reference = solved(ctx)
    placed = place_all(ctx, rng, counts, chosen, cap, reference, total,
                       [t for t in TYPES if INTRO[t] <= number])
    if DEBUG:
        print("   elegidas", chosen, "pedidas", counts, "puestas", placed)
    if is_intro and placed.get(chosen[0], 0) == 0:
        raise SystemExit(f"nivel {number}: no cabe {NAMES[chosen[0]]}, que se presenta aquí")
    rows = ctx.rows()
    problems = check_enemies(rows, ctx.patrols) + check_lasers(rows) + \
        check_mortars(rows, {c: {"facing": f} for c, f in ctx.mortars.items()})
    if problems:
        raise SystemExit(f"nivel {number}: " + "; ".join(problems))
    if reference is not None and solved(ctx) != reference:
        raise SystemExit(f"nivel {number}: los obstáculos han cambiado los giros")
    featured = [t for t in chosen if placed.get(t, 0) > 0]
    if ROCKFALL_FROM <= number <= ROCKFALL_TO:
        groups = 5 if number == ROCKFALL_FROM else 2 + (number - ROCKFALL_FROM) // 7
        placed["!"] = place_rockfalls(ctx, random.Random(number * 7919 + 3), groups)
        if not placed["!"]:
            raise SystemExit(f"nivel {number}: no caben desprendimientos")
        featured_out = featured + ["!"]
    else:
        featured_out = featured
    return ctx, placed, featured_out or chosen, total


def place_rockfalls(ctx, rng, groups):
    """Desprendimientos: grupos de 1-3 casillas seguidas del camino, mejor en
    pasillos y puentes (sin sitio a los lados para esquivarlos), lejos de la
    salida, la meta, las casillas de inicio, los enemigos y los géiseres."""
    def ok(c):
        if ctx.at(c) != "." or c in ctx.reserved or c in ctx.routes:
            return False
        if ctx.from_start.get(c, 0) < START_AWAY or c in ctx.near_goal or c in ctx.near_cp:
            return False
        if ctx.near_special(c) or any(manhattan(c, e) <= 2 for e in ctx.enemies):
            return False
        if any(manhattan(c, s) <= 1 for s in ctx.spikes):
            return False
        return not any(ctx.at(add(c, d)) in "&%" for d in DIRS)

    def narrow(c, step):
        side = (step[1], step[0])
        return not ctx.any_floor(add(c, side)) and not ctx.any_floor((c[0] - side[0], c[1] - side[1]))

    options = []
    for i in range(len(ctx.path) - 1):
        a, b = ctx.path[i], ctx.path[i + 1]
        step = (b[0] - a[0], b[1] - a[1])
        if manhattan(a, b) != 1:
            continue
        length = rng.choice((1, 2, 2, 3, 3))
        cells = [ctx.path[j] for j in range(i, min(i + length, len(ctx.path)))]
        if any(manhattan(p, q) != 1 for p, q in zip(cells, cells[1:])):
            continue
        if all(ok(p) for p in cells):
            options.append((-sum(narrow(p, step) for p in cells) // len(cells), rng.random(), cells))
    options.sort()
    placed = []
    for _, _, cells in options:
        if len(placed) >= groups:
            break
        if all(manhattan(p, q) > ROCKFALL_GAP for g in placed for p in cells for q in g) and all(ok(p) for p in cells):
            for p in cells:
                ctx.put(p, "!")
            placed.append(cells)
    return sum(len(g) for g in placed)


# --- Escritura ----------------------------------------------------------------

def vec(c):
    return f"Vector2i({c[0]}, {c[1]})"


def rewrite_block(block, ctx):
    rows = ctx.rows()
    body = "\n".join(f'\t\t\t"{r}",' for r in rows)
    block = re.sub(r'("layout":\s*\[\n)(.*?)(\n\t\t\],)', lambda m: m.group(1) + body + m.group(3), block,
                   count=1, flags=re.S)
    for field in ("patrols", "mortars", "spawners"):
        block = re.sub(r'\n\t\t"' + field + r'":\s*\{(?:[^{}]|\{[^{}]*\})*\},', "", block)
    extra = ""
    if ctx.patrols:
        inner = ", ".join(f'"{k}": "{v}"' for k, v in sorted(ctx.patrols.items()))
        extra += f'\n\t\t"patrols": {{{inner}}},'
    if ctx.mortars:
        inner = ", ".join(f'{vec(c)}: {{"facing": {vec(f)}}}'
                          for c, f in sorted(ctx.mortars.items(), key=lambda kv: (kv[0][1], kv[0][0])))
        extra += f'\n\t\t"mortars": {{{inner}}},'
    return block.rstrip() + extra


def add_rockfalls_only():
    """Pone los desprendimientos en los niveles ROCKFALL_FROM-ROCKFALL_TO sobre
    lo que ya tienen (enemigos, pinchos, cañones), sin volver a repartir."""
    levels = read_levels()
    source = LEVELS_GD.read_text(encoding="utf-8")
    starts = [m.start() for m in re.finditer(r'^\t\{\n\t\t"name":', source, re.M)]
    if len(starts) != len(levels):
        raise SystemExit("no se han encontrado todos los bloques de nivel")
    out, last = [], 0
    for i, level in enumerate(levels):
        number = level["number"]
        if not ROCKFALL_FROM <= number <= ROCKFALL_TO or "!" in "".join(level["layout"]):
            continue
        ctx = Context(level)
        ctx.grid = [list(r) for r in level["layout"]]
        for z, row in enumerate(ctx.grid):
            for x, c in enumerate(row):
                if c in "xzTPV" + PATROL_CHARS:
                    ctx.enemies.append((x, z))
                elif c == "^":
                    ctx.spikes.append((x, z))
        for sym, route in level.get("patrols", {}).items():
            ctx.routes |= set(route_cells(ctx.find(sym), route))
        groups = 5 if number == ROCKFALL_FROM else 2 + (number - ROCKFALL_FROM) // 7
        got = place_rockfalls(ctx, random.Random(number * 7919 + 3), groups)
        if not got:
            raise SystemExit(f"nivel {number}: no caben desprendimientos")
        print(f"{number:3} {level['name']:<24} desprendimientos {got}", flush=True)
        end = source.index("\n\t},", starts[i])
        out.append(source[last:starts[i]])
        out.append(rewrite_layout(source[starts[i]:end], ctx.rows()))
        last = end
    out.append(source[last:])
    LEVELS_GD.write_text("".join(out), encoding="utf-8")
    return 0


def rewrite_layout(block, rows):
    body = "\n".join(f'\t\t\t"{r}",' for r in rows)
    return re.sub(r'("layout":\s*\[\n)(.*?)(\n\t\t\],)', lambda m: m.group(1) + body + m.group(3), block,
                  count=1, flags=re.S)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--dry-run", action="store_true", help="solo muestra el reparto")
    parser.add_argument("--only", type=int, nargs="*", help="solo estos niveles (implica --dry-run)")
    parser.add_argument("--rockfalls", action="store_true",
                        help="solo añade los desprendimientos, sin tocar lo demás (volver a repartir no da lo mismo)")
    args = parser.parse_args()
    if args.rockfalls:
        return add_rockfalls_only()
    global DEBUG
    DEBUG = bool(args.only)
    levels = read_levels()
    source = LEVELS_GD.read_text(encoding="utf-8")
    # Cada nivel es un bloque "\t{\n ... \n\t}," dentro de LIST.
    starts = [m.start() for m in re.finditer(r'^\t\{\n\t\t"name":', source, re.M)]
    if len(starts) != len(levels):
        raise SystemExit("no se han encontrado todos los bloques de nivel")
    ends = []
    for s in starts:
        e = source.index("\n\t},", s)
        ends.append(e)
    history = []
    out, last = [], 0
    for i, level in enumerate(levels):
        number = level["number"]
        if number in FIXED or (args.only and number not in args.only and number < max(args.only)):
            history.append([t for t in TYPES if any(ch in "".join(level["layout"]) for ch in
                                                    (PATROL_CHARS if t == "pat" else t))][:3])
            continue
        if args.only and number > max(args.only):
            break
        ctx, placed, featured, total = balance(number, level, history)
        history.append([t for t in featured if t != "!"])
        summary = "  ".join(f"{NAMES[t]} {placed[t]}" for t in featured if placed.get(t))
        print(f"{number:3} {level['name']:<24} {ctx.walk:5} cas.  peligro {total:5.1f}  {summary}", flush=True)
        out.append(source[last:starts[i]])
        out.append(rewrite_block(source[starts[i]:ends[i]], ctx))
        last = ends[i]
    out.append(source[last:])
    if not args.dry_run and not args.only:
        LEVELS_GD.write_text("".join(out), encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
