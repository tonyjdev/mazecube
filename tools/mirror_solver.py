#!/usr/bin/env python3
"""Comprueba salas con espejos y rayos fijos (ver scripts/light_beam.gd).

Recorre todos los estados a los que puede llegar el cubo solo girando (casilla,
rumbo, espejos, receptores encendidos y edad de cada tramo del rayo) y exige:
- que se pueda ganar, también si se muere y se vuelve a la salida con los
  espejos como hayan quedado;
- que nunca se quede encerrado: si ya no puede ganar, es porque va de cabeza
  a un rayo, no porque dé vueltas sin salida;
- que después de girar un espejo siempre haya forma de apartarse del rayo.

Mapa: '#' muro, '*' emisor, 'X' receptor, 'S' espejo en \\, 'Z' espejo en /,
'C' barrotes que se abren al encender todos los receptores, 'A' y 'B'.

  python3 tools/mirror_solver.py              comprueba la arena «espejos»
  python3 tools/mirror_solver.py compare [PARTIDAS] [SEGUNDOS]   juego real contra este modelo
  python3 tools/mirror_solver.py search [N] [SEMILLA]   busca salas nuevas
"""
import random
import re
import subprocess
import sys
from collections import Counter, deque
from pathlib import Path

# Un tramo nuevo mata a los 1,4 s (LightBeam.WARN_TIME): durante el cuarto vuelco.
LIVE = 4
UP, RIGHT, DOWN, LEFT = (0, -1), (1, 0), (0, 1), (-1, 0)
DIRS = (UP, RIGHT, DOWN, LEFT)


class Room:
    def __init__(self, rows, heading):
        self.rows, self.heading = rows, heading
        self.mirrors, self.emitters, self.receivers = [], [], []
        self.initial = 0
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                c = (x, y)
                if ch in "SZ":
                    self.initial |= (ch == "Z") << len(self.mirrors)
                    self.mirrors.append(c)
                elif ch == "*":
                    self.emitters.append(c)
                elif ch == "X":
                    self.receivers.append(c)
                elif ch == "A":
                    self.start = c
                elif ch == "B":
                    self.goal = c
        self.index = {c: i for i, c in enumerate(self.mirrors)}
        self.all_lit = (1 << len(self.receivers)) - 1
        self._beams = {}

    def at(self, c):
        return self.rows[c[1]][c[0]]

    def free(self, c, lit):
        ch = self.at(c)
        return ch not in "#*XSZ" and (ch != "C" or lit == self.all_lit)

    def beams(self, mirrors, lit):
        """Tramos: (inicio, fin, casillas libres, receptor o None)."""
        key = (mirrors, lit == self.all_lit)
        if key in self._beams:
            return self._beams[key]
        out = []
        for e in self.emitters:
            d = next(d for d in DIRS if 0 <= e[1] + d[1] < len(self.rows) and 0 <= e[0] + d[0] < len(self.rows[0])
                     and self.at((e[0] + d[0], e[1] + d[1])) not in "#*X")
            a, c, cells, seen = e, (e[0] + d[0], e[1] + d[1]), [], set()
            while (c, d) not in seen:
                seen.add((c, d))
                if c in self.index:
                    out.append((a, c, frozenset(cells), None))
                    d = (-d[1], -d[0]) if mirrors >> self.index[c] & 1 else (d[1], d[0])
                    a, cells = c, []
                elif not self.free(c, lit):
                    out.append((a, c, frozenset(cells), c if c in self.receivers else None))
                    break
                else:
                    cells.append(c)
                c = (c[0] + d[0], c[1] + d[1])
        self._beams[key] = out
        return out

    def first(self, mirrors, lit):
        return self.settle((self.start, self.heading, mirrors, lit, (LIVE,) * len(self.beams(mirrors, lit))))

    def settle(self, state):
        """Enciende los receptores a los que llega un tramo vivo."""
        c, h, m, lit, ages = state
        segs = self.beams(m, lit)
        new = lit
        for s, age in zip(segs, ages):
            if s[3] and age >= LIVE:
                new |= 1 << self.receivers.index(s[3])
        return (c, h, m, new, self.carry(segs, ages, m, new)) if new != lit else state

    def carry(self, segs, ages, m, lit):
        old = {s[:2]: a for s, a in zip(segs, ages)}
        return tuple(old.get(s[:2], 0) for s in self.beams(m, lit))

    def step(self, state, turn):
        """Siguiente estado (None si muere) y si ha girado un espejo."""
        c, h, m, lit, ages = state
        bumped = False
        if turn:
            t = (-h[1], h[0]) if turn > 0 else (h[1], -h[0])
            n = (c[0] + t[0], c[1] + t[1])
            if not (self.free(n, lit) or n in self.index):
                return False, False
            h = t
        n = (c[0] + h[0], c[1] + h[1])
        if not self.free(n, lit):
            if n in self.index:
                bumped = True
                segs = self.beams(m, lit)
                m ^= 1 << self.index[n]
                ages = self.carry(segs, ages, m, lit)
            h = (-h[0], -h[1])
            n = (c[0] + h[0], c[1] + h[1])
            if not self.free(n, lit):
                n = c
        segs = self.beams(m, lit)
        ages = tuple(min(a + 1, LIVE + 1) for a in ages)
        for s, a in zip(segs, ages):
            if a >= LIVE and (n in s[2] or (a == LIVE and c in s[2])):
                return None, bumped
        return self.settle((n, h, m, lit, tuple(min(a, LIVE) for a in ages))), bumped

    def check(self, limit=400000):
        """(error o None, datos)."""
        begin = self.first(self.initial, 0)
        parent, queue, starts = {begin: None}, deque([begin]), {(begin[2], begin[3])}
        nexts, after, win = {}, set(), None
        while queue:
            s = queue.popleft()
            if s[0] == self.goal:
                nexts[s] = []
                win = win or s
                continue
            out = []
            for turn in ((0,) if s[0] == self.start and s[1] == self.heading else (0, 1, -1)):
                n, bumped = self.step(s, turn)
                if not n:
                    continue
                # Si ya había un tramo en aviso, se ha metido él solo en el lío.
                if bumped and min(s[4]) == LIVE:
                    after.add(n)
                out.append(n)
                if n not in parent:
                    parent[n] = (s, turn, bumped)
                    queue.append(n)
            nexts[s] = out
            if (s[2], s[3]) not in starts:
                starts.add((s[2], s[3]))
                r = self.first(s[2], s[3])
                if any(self.start in b[2] for b in self.beams(s[2], s[3])):
                    return "un rayo pasa por la salida", None
                if r not in parent:
                    parent[r] = (s, "muere", False)
                    queue.append(r)
            if len(parent) > limit:
                return "demasiados estados", None
        if not win:
            return "no se puede ganar", None
        back = {}
        for s, out in nexts.items():
            for n in out:
                back.setdefault(n, []).append(s)
        good = {s for s in nexts if s[0] == self.goal}
        queue = deque(good)
        while queue:
            for p in back.get(queue.popleft(), []):
                if p not in good:
                    good.add(p)
                    queue.append(p)
        bad = set(nexts) - good
        if after & bad:
            s = next(iter(after & bad))
            return "sin salida tras girar un espejo: %s" % (s,), None
        if any(self.first(m, l) not in good for m, l in starts):
            return "no se puede ganar al reaparecer", None
        # Los condenados tienen que morir pronto: sin ciclos entre ellos.
        left = {s: sum(n in bad for n in nexts[s]) for s in bad}
        queue = deque(s for s in bad if not left[s])
        done = 0
        while queue:
            done += 1
            for p in back.get(queue.popleft(), []):
                if p in bad:
                    left[p] -= 1
                    if not left[p]:
                        queue.append(p)
        if done != len(bad):
            return "el cubo se puede quedar encerrado", None
        path, s = [], win
        while parent[s]:
            path.append((parent[s][1], parent[s][2], s[0], s[3]))
            s = parent[s][0]
        path.reverse()
        return None, {"estados": len(nexts), "pasos": len(path), "giros": sum(p[0] in (1, -1) for p in path),
                      "espejos": [i for i, p in enumerate(path, 1) if p[1]], "condenados": len(bad), "camino": path}


# Salas al azar: pasillos sobre una retícula de casillas impares.
WIDTH, HEIGHT = 15, 11


def carve(rnd):
    w, h = WIDTH - 2, HEIGHT
    rows = [["#"] * (WIDTH + 2) for _ in range(h)]
    nodes = [(x, y) for y in range(1, h, 2) for x in range(1, w, 2)]
    seen, stack = {nodes[0]}, [rnd.choice(nodes)]
    seen = {stack[0]}
    rows[stack[0][1]][stack[0][0]] = "."
    while stack:
        x, y = stack[-1]
        ways = [d for d in DIRS if (x + 2 * d[0], y + 2 * d[1]) in nodes and (x + 2 * d[0], y + 2 * d[1]) not in seen]
        if not ways:
            stack.pop()
            continue
        d = rnd.choice(ways)
        n = (x + 2 * d[0], y + 2 * d[1])
        rows[y + d[1]][x + d[0]] = rows[n[1]][n[0]] = "."
        seen.add(n)
        stack.append(n)
    walls = [(x, y) for y in range(1, h - 1) for x in range(1, w - 1) if (x + y) % 2 and rows[y][x] == "#"]
    for x, y in rnd.sample(walls, rnd.randint(4, 12)):
        rows[y][x] = "."
    # Rayo: emisor arriba o abajo, primer espejo en su columna, segundo en la
    # misma fila y receptor en la columna del segundo.
    inner = [n for n in nodes if 1 < n[0] < w - 2]
    m1 = rnd.choice(inner)
    m2 = rnd.choice([n for n in nodes if n[1] == m1[1] and abs(n[0] - m1[0]) >= 4] or [None])
    if not m2:
        return None
    ey, ry = rnd.choice((0, h - 1)), rnd.choice((0, h - 1))
    for y in range(min(ey, m1[1]) + 1, max(ey, m1[1])):
        rows[y][m1[0]] = "."
    for y in range(min(ry, m2[1]) + 1, max(ry, m2[1])):
        rows[y][m2[0]] = "."
    for x in range(min(m1[0], m2[0]), max(m1[0], m2[0])):
        rows[m1[1]][x] = "."
    rows[m1[1]][m1[0]], rows[m2[1]][m2[0]] = rnd.choice("SZ"), rnd.choice("SZ")
    rows[ey][m1[0]], rows[ry][m2[0]] = "*", "X"
    start = rnd.choice([(1, 1), (1, h - 2)])
    if rows[start[1]][start[0]] != ".":
        return None
    rows[start[1]][start[0]] = "A"
    y = rnd.choice(range(1, h, 2))
    rows[y][w - 1], rows[y][w], rows[y][w + 1] = "C", ".", "B"
    for r in rows:
        r.append("#")
    return ["".join(r) for r in rows], (DOWN if start[1] == 1 else UP)


def search(tries, seed):
    rnd = random.Random(seed)
    best, errors = [], Counter()
    for _ in range(tries):
        made = carve(rnd)
        if not made:
            continue
        error, data = Room(*made).check()
        if error:
            errors[error.split(":")[0]] += 1
            continue
        bumps = len(data["espejos"])
        best.append((bumps * 10 - abs(data["pasos"] - 45) * 0.3 - data["condenados"] * 0.05, made, data))
    best.sort(key=lambda b: -b[0])
    print(len(best), "válidas;", dict(errors))
    for score, made, data in best[:6]:
        print(round(score, 1), made[1], {k: v for k, v in data.items() if k != "camino"})
        print("\n".join(made[0]))


def arena():
    source = (Path(__file__).parent.parent / "scripts/boss_arena.gd").read_text()
    body = source[source.index('"espejos": {'):]
    rows = re.findall(r'^\t\t\t"(.+)",$', body[:body.index("],")], re.M)
    heading = re.search(r'"start_heading": Vector2i\((-?\d), (-?\d)\)', body)
    return rows, (int(heading[1]), int(heading[2]))


def compare(games, secs):
    """Juega al azar en Godot (tools/boss_sim/mirrors.gd) y sigue cada partida
    con el modelo: casilla, rumbo, espejos, receptor y muertes."""
    room, total = Room(*arena()), Counter()
    run = Path(__file__).parent / "boss_sim/run.sh"
    solution = ",".join(str(p[0]) for p in room.check()[1]["camino"])
    for seed in range(games + 1):
        args = [str(run), "mirrors", str(secs), str(seed)] + ([solution] if seed == 0 else [])
        out = subprocess.run(args, capture_output=True, text=True).stdout
        state, dead, mirrors, lit = room.first(room.initial, 0), False, room.initial, 0
        for line in out.splitlines():
            if not line.startswith("RES"):
                print("error:", line)
                total["errores"] += 1
                continue
            w = line.split()[1:]
            if w[0] == "meta":
                total["metas"] += 1
                if seed == 0:
                    print("solución en", w[1], "s")
                continue
            if w[0] == "muere":
                total["muertes"] += 1
                total["muertes que el modelo no ve"] += state is not None
                dead = True
                continue
            cell, heading = (tuple(map(int, p.split(","))) for p in w[:2])
            if dead:
                state, dead = room.first(mirrors, lit), False
            if state is None:
                total["el modelo mata y el juego no"] += 1
                break
            real = (cell, heading, "".join("Z" if state[2] >> i & 1 else "S" for i in range(len(room.mirrors))))
            if real != (state[0], state[1], w[3]) or int(w[4]) != state[3]:
                total["distintos"] += 1
                print("distinto:", seed, line, state)
                break
            total["pasos"] += 1
            before = state
            state = room.step(state, int(w[2]))[0]
            if state is False:  # giro descartado
                state = room.step(before, 0)[0]
            if state:
                mirrors, lit = state[2], state[3]
            else:  # muere, pero el espejo puede haber girado justo antes
                mirrors, lit = before[2], before[3]
    print(dict(total))
    return total["distintos"] + total["errores"] + total["muertes que el modelo no ve"]


if __name__ == "__main__":
    if sys.argv[1:2] == ["compare"]:
        sys.exit(1 if compare(*(int(a) for a in (sys.argv[2:4] + ["8", "120"][len(sys.argv) - 2:]))) else 0)
    if sys.argv[1:2] == ["search"]:
        search(int(sys.argv[2]) if len(sys.argv) > 2 else 2000, int(sys.argv[3]) if len(sys.argv) > 3 else 1)
    else:
        error, data = Room(*arena()).check()
        print(error or data)
        sys.exit(1 if error else 0)
