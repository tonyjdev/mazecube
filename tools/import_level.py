#!/usr/bin/env python3
"""Importa un nivel diseñado a mano (archivo .nivel o .csv) a scripts/levels.gd.

El formato del archivo está en docs/diseno_de_niveles.md. Resumen:

    nombre: El cruce
    nombre_en: The Crossing        // opcional: traducción al inglés
    posicion: sustituye 42         // o «despues 42» (inserta tras el 42; pide --insertar)
    rumbo: derecha                 // derecha, izquierda, arriba, abajo
    giros: 16                      // opcional: los que esperas (avisa si no cuadran)
    amenazas: a mano               // «a mano» (por defecto) o «auto» (balance_threats.py)
    tema: sand / sandstone         // opcional: suelo / muro [/ base]
    camara: 14                     // opcional
    cubito: 3,5                    // opcional (si no, place_collectibles.py)
    cofres: 7,3  15,1              // opcional (si no, place_extras.py)
    inicios: 20,4                  // opcional (si no, place_extras.py)

    mapa:
    #######
    #A...B#
    #######
    fin

    botones:       p = cd
    patrullas:     i = R3 D2 L3 U2
    bombas:        19,13 = mira abajo, alcance 8
    zonas:         0,0 14x16 = grass / stone_bricks
    notas:         texto libre (mejor al final)

Las líneas que empiezan por // (y lo que va tras // en cualquier línea) son
comentarios. En un .csv (separado por ; o ,), cada fila de la cabecera es
«clave;valor», el mapa va desde una fila «mapa» hasta una fila «fin» con un
carácter por celda (celda vacía = suelo '.') y las secciones son una fila con
su nombre seguida de filas «izquierda;derecha» (p;cd, i;R3 D2...).

Qué hace:
1. Comprueba el formato y las reglas del validador (botones, barrotes,
   patrulleros, puentes, teletransportes, cañones...).
2. Resuelve el nivel: giros mínimos, pasos y casillas donde girar, y dice qué
   mecanismos son imprescindibles, cuáles son atajos y cuáles no cambian nada.
3. Con --comprobar se para aquí. Si no, escribe el nivel en Levels.LIST, con
   "turns" calculado; coloca el cubito y la estrella (place_collectibles.py) y
   los cofres, las casillas de inicio y la tienda (place_extras.py), respetando
   lo que el archivo fije a mano; añade la traducción del nombre en
   scripts/translations.gd; con «amenazas: a mano» lo añade a FIXED de
   balance_threats.py (para que no reparta amenazas encima) y con «auto» las
   reparte para ese nivel.
4. Al insertar («despues N», solo con --insertar): desplaza los tramos de
   THEMES y los números de nivel de balance_threats.py (FIXED, INTRO, LIGHT) y
   recoloca la tienda de los niveles que entran o salen de un múltiplo de 10.
   Avisa de lo que no puede arreglar solo (los círculos del mapa del selector
   y el progreso guardado van por número de nivel).
5. Valida todos los niveles (level_solver.py validate).

Si algo falla al escribir, deja los archivos como estaban.

Uso (desde la raíz del repositorio):
  python3 tools/import_level.py docs/niveles/el-cruce.nivel --comprobar
  python3 tools/import_level.py docs/niveles/el-cruce.nivel
  python3 tools/import_level.py docs/niveles/el-cruce.nivel --insertar   # para «despues N»
"""
import argparse
import ast
import importlib
import contextlib
import csv
import io
import json
import re
import sys
import unicodedata
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import balance_threats as bt  # noqa: E402
import level_solver as ls  # noqa: E402
import place_collectibles as pc  # noqa: E402
import place_extras as pe  # noqa: E402

ROOT = ls.LEVELS_GD.parent.parent
TRANSLATIONS_GD = ROOT / "scripts" / "translations.gd"
BLOCKS_GD = ROOT / "scripts" / "blocks" / "block_catalog.gd"
BALANCE_PY = Path(bt.__file__).resolve()
MAP_JSON = ROOT / "ui" / "level_select" / "map.json"

FIELDS = {"nombre", "nombre_en", "posicion", "rumbo", "giros", "amenazas", "tema", "camara",
          "cubito", "cofres", "inicios"}
SECTIONS = {"mapa", "botones", "patrullas", "bombas", "zonas", "notas"}
HEADINGS = {"derecha": (1, 0), "izquierda": (-1, 0), "arriba": (0, -1), "abajo": (0, 1)}
HEADING_NAMES = {v: k for k, v in HEADINGS.items()}
ROUTE_RE = re.compile(r"^[RLUD]\d+(\s+[RLUD]\d+)*$")
CELL_RE = re.compile(r"^\s*(\d+)\s*,\s*(\d+)\s*$")


class DesignError(Exception):
    """Errores del archivo de diseño (lista de textos)."""

    def __init__(self, problems):
        super().__init__("\n".join(problems))
        self.problems = problems


def norm(text):
    """Clave sin tildes, en minúsculas y con _ en lugar de espacios."""
    text = unicodedata.normalize("NFD", text.strip().lower())
    text = "".join(c for c in text if unicodedata.category(c) != "Mn")
    return re.sub(r"\s+", "_", text)


# ---------------------------------------------------------------------------
# Lectura del archivo
# ---------------------------------------------------------------------------

def csv_to_text(raw):
    """Convierte la hoja de cálculo exportada a CSV al formato de texto."""
    sample = raw[:4096]
    delimiter = ";" if sample.count(";") >= sample.count(",") else ","
    out, in_map = [], False
    for cells in csv.reader(io.StringIO(raw), delimiter=delimiter):
        first = cells[0].strip() if cells else ""
        rest = [c.strip() for c in cells[1:]]
        key = norm(first) if first else ""
        if in_map:
            if key == "fin":
                out.append("fin")
                in_map = False
            elif any(c.strip() for c in cells):
                out.append("".join(c.strip()[:1] or "." for c in cells))
            continue
        if not any(c.strip() for c in cells):
            continue
        if key == "mapa":
            out.append("mapa:")
            in_map = True
        elif key in SECTIONS:
            out.append(f"{first}:")
        elif key in FIELDS:
            out.append(f"{first}: {' '.join(c for c in rest if c)}")
        else:
            value = " ".join(c for c in rest if c)
            out.append(f"{first} = {value}" if value else first)
    if in_map:
        out.append("fin")
    return "\n".join(out)


def read_design(path):
    raw = path.read_text(encoding="utf-8-sig")
    text = csv_to_text(raw) if path.suffix.lower() == ".csv" else raw
    fields, sections, problems = {}, {}, []
    current = None
    for number, raw_line in enumerate(text.splitlines(), 1):
        line = raw_line.split("//", 1)[0].rstrip()
        if current == "mapa":
            if line.strip().lower() == "fin":
                current = None
            elif line.strip():
                sections["mapa"].append((number, line.strip()))
            continue
        if not line.strip():
            continue
        match = re.match(r"^\s*([^\W\d][\w ]*?)\s*:\s*(.*)$", line)
        key = norm(match.group(1)) if match else None
        if key in SECTIONS:
            if key in sections:
                problems.append(f"línea {number}: la sección «{key}» está repetida")
            sections[key] = []
            current = key
            if match.group(2).strip():
                if key == "notas":
                    sections[key].append((number, match.group(2).strip()))
                else:
                    problems.append(f"línea {number}: el contenido de «{key}:» va en las líneas siguientes")
        elif key in FIELDS:
            if key in fields:
                problems.append(f"línea {number}: el campo «{key}» está repetido")
            fields[key] = (number, match.group(2).strip())
            current = None
        elif current is None:
            problems.append(f"línea {number}: no se entiende «{line.strip()}»")
        else:
            sections[current].append((number, line.strip()))
    if current == "mapa":
        problems.append("falta la línea «fin» al final del mapa")
    return fields, sections, problems


def block_names():
    source = BLOCKS_GD.read_text(encoding="utf-8")
    block = source[source.index("const BLOCKS"):]
    block = block[:block.index("\n}")]
    return set(re.findall(r'^\t"(\w+)":', block, re.M))


def parse_cell(text):
    match = CELL_RE.match(text)
    return (int(match.group(1)), int(match.group(2))) if match else None


def parse_cells(text):
    cells = re.findall(r"(\d+)\s*,\s*(\d+)", text)
    leftover = re.sub(r"\d+\s*,\s*\d+", "", text)
    if re.sub(r"[\s;]", "", leftover):
        return None
    return [(int(a), int(b)) for a, b in cells]


def parse_theme(text, blocks, where, problems):
    names = [n.strip() for n in text.split("/")]
    if len(names) not in (2, 3) or not all(names):
        problems.append(f"{where}: el tema es «suelo / muro» o «suelo / muro / base»")
        return None
    for n in names:
        if n not in blocks:
            problems.append(f"{where}: «{n}» no es un material (ver docs/diseno_de_niveles.md, apartado 5)")
    theme = {"floor": names[0], "wall": names[1]}
    if len(names) == 3:
        theme["foundation"] = names[2]
    return theme


def build_design(fields, sections, level_count, problems=()):
    """Diccionario del nivel a partir del archivo (o DesignError con todos
    los problemas, también los de lectura que se le pasan)."""
    problems = list(problems)
    design = {"buttons": {}, "patrols": {}, "mortars": {}, "zones": [], "notes": []}

    def field(key, required=False):
        if key in fields:
            return fields[key]
        if required:
            problems.append(f"falta el campo «{key}»")
        return None, None

    _, name = field("nombre", True)
    if name is not None:
        if not name or '"' in name or "\\" in name:
            problems.append("el nombre no puede estar vacío ni llevar comillas o barras invertidas")
        design["name"] = name
    line, name_en = field("nombre_en")
    if name_en is not None:
        if not name_en or '"' in name_en or "\\" in name_en:
            problems.append(f"línea {line}: nombre_en no puede estar vacío ni llevar comillas o barras invertidas")
        design["name_en"] = name_en

    line, position = field("posicion", True)
    if position is not None:
        match = re.match(r"^(sustituye|despues|después)\s+(\d+)$", position.strip().lower())
        if not match:
            problems.append(f"línea {line}: posicion es «sustituye N» o «despues N»")
        else:
            mode, n = norm(match.group(1)), int(match.group(2))
            if mode == "sustituye" and not 1 <= n <= level_count:
                problems.append(f"línea {line}: solo hay niveles del 1 al {level_count}")
            elif mode == "despues" and not 0 <= n <= level_count:
                problems.append(f"línea {line}: «despues» va del 0 (al principio) al {level_count}")
            design["position"] = (mode, n)

    line, heading = field("rumbo", True)
    if heading is not None:
        if norm(heading) not in HEADINGS:
            problems.append(f"línea {line}: el rumbo es derecha, izquierda, arriba o abajo")
        else:
            design["heading"] = HEADINGS[norm(heading)]

    line, turns = field("giros")
    if turns is not None:
        if not turns.isdigit():
            problems.append(f"línea {line}: giros es un número")
        else:
            design["expected_turns"] = int(turns)

    line, threats = field("amenazas")
    design["manual"] = True
    if threats is not None:
        if norm(threats) in ("a_mano", "mano", "manual"):
            design["manual"] = True
        elif norm(threats) in ("auto", "automaticas", "automatico"):
            design["manual"] = False
        else:
            problems.append(f"línea {line}: amenazas es «a mano» o «auto»")

    blocks = block_names()
    line, theme = field("tema")
    if theme is not None:
        design["theme"] = parse_theme(theme, blocks, f"línea {line}", problems)

    line, camera = field("camara")
    if camera is not None:
        try:
            design["camera"] = float(camera.replace(",", "."))
            if design["camera"] <= 0:
                raise ValueError
        except ValueError:
            problems.append(f"línea {line}: camara es un número positivo")

    line, collectible = field("cubito")
    if collectible is not None:
        design["collectible"] = parse_cell(collectible)
        if design["collectible"] is None:
            problems.append(f"línea {line}: cubito es una casilla «x,z»")
    for key, target in (("cofres", "chests"), ("inicios", "checkpoints")):
        line, value = field(key)
        if value is not None:
            design[target] = parse_cells(value)
            if design[target] is None:
                problems.append(f"línea {line}: {key} es una lista de casillas «x,z  x,z ...»")

    # Mapa.
    rows = [row for _, row in sections.get("mapa", [])]
    if not rows:
        problems.append("falta el mapa (entre «mapa:» y «fin»)")
    for number, row in sections.get("mapa", []):
        bad = sorted({c for c in row if c not in ls.LEVEL_CHARS})
        if bad:
            problems.append(f"línea {number}: caracteres desconocidos en el mapa: {' '.join(bad)}")
    if rows and len({len(r) for r in rows}) != 1:
        widths = ", ".join(f"línea {n}: {len(r)}" for n, r in sections["mapa"])
        problems.append(f"las filas del mapa tienen distinta longitud ({widths})")
    text = "".join(rows)
    for char, label in (("A", "salida"), ("B", "meta")):
        if rows and text.count(char) != 1:
            problems.append(f"el mapa debe tener exactamente una {label} «{char}» (tiene {text.count(char)})")
    design["rows"] = rows

    def split_pair(number, entry, section):
        if "=" not in entry:
            problems.append(f"línea {number}: en «{section}» cada línea es «izquierda = derecha»")
            return None, None
        left, right = entry.split("=", 1)
        return left.strip(), right.strip()

    for number, entry in sections.get("botones", []):
        left, right = split_pair(number, entry, "botones")
        if left is None:
            continue
        left, right = left.lower(), right.lower().replace(" ", "")
        if len(left) != 1 or left not in ls.BUTTON_CHARS:
            problems.append(f"línea {number}: «{left}» no es un botón ({' '.join(ls.BUTTON_CHARS)})")
        elif left not in text:
            problems.append(f"línea {number}: el botón «{left}» no está en el mapa")
        if not right or any(c not in ls.BAR_CHARS for c in right):
            problems.append(f"línea {number}: los barrotes son grupos de {' '.join(ls.BAR_CHARS)} (p. ej. p = cd)")
        else:
            for group in right:
                if group not in text.lower():
                    problems.append(f"línea {number}: no hay barrotes «{group}» en el mapa")
        design["buttons"][left] = right

    for number, entry in sections.get("patrullas", []):
        left, right = split_pair(number, entry, "patrullas")
        if left is None:
            continue
        route = re.sub(r"\s+", " ", right.upper())
        if len(left) != 1 or left not in ls.PATROL_CHARS:
            problems.append(f"línea {number}: «{left}» no es un patrullero ({' '.join(ls.PATROL_CHARS)})")
        elif left not in text:
            problems.append(f"línea {number}: el patrullero «{left}» no está en el mapa")
        if not ROUTE_RE.match(route):
            problems.append(f"línea {number}: la ruta son tramos como «R3 D2 L3 U2»")
        design["patrols"][left] = route

    for number, entry in sections.get("bombas", []):
        left, right = split_pair(number, entry, "bombas")
        if left is None:
            continue
        cell = parse_cell(left)
        if cell is None:
            problems.append(f"línea {number}: el cañón se indica con su casilla «x,z»")
            continue
        x, z = cell
        if not (0 <= z < len(rows) and 0 <= x < len(rows[z])) or rows[z][x] != ls.MORTAR_CHAR:
            problems.append(f"línea {number}: en {x},{z} no hay un cañón de bombas «M»")
        settings = {}
        for part in filter(None, (p.strip() for p in right.split(","))):
            words = norm(part).split("_")
            if words[0] == "mira" and len(words) == 2 and words[1] in HEADINGS:
                settings["facing"] = HEADINGS[words[1]]
            elif words[0] == "alcance" and len(words) == 2 and words[1].isdigit() and int(words[1]) > 0:
                settings["range"] = int(words[1])
            else:
                problems.append(f"línea {number}: «{part}» no se entiende (mira <rumbo>, alcance <N>)")
        design["mortars"][cell] = settings

    for number, entry in sections.get("zonas", []):
        left, right = split_pair(number, entry, "zonas")
        if left is None:
            continue
        match = re.match(r"^(\d+)\s*,\s*(\d+)\s+(\d+)\s*x\s*(\d+)$", left.lower())
        if not match:
            problems.append(f"línea {number}: la zona es «x,z anchoxalto» (p. ej. 0,0 14x16)")
            continue
        rect = tuple(int(v) for v in match.groups())
        if rect[2] == 0 or rect[3] == 0:
            problems.append(f"línea {number}: la zona no puede tener ancho o alto 0")
        theme = parse_theme(right, blocks, f"línea {number}", problems)
        if theme:
            design["zones"].append((rect, theme))

    design["notes"] = [entry for _, entry in sections.get("notas", [])]

    # Casillas fijadas a mano.
    def floor(cell):
        x, z = cell
        return 0 <= z < len(rows) and 0 <= x < len(rows[z]) and rows[z][x] == "."

    if design.get("collectible") and rows and not floor(design["collectible"]):
        problems.append(f"cubito: {design['collectible']} no es una casilla de suelo '.'")
    for key, target in (("cofres", "chests"), ("inicios", "checkpoints")):
        for cell in design.get(target) or []:
            if rows and not floor(cell):
                problems.append(f"{key}: {cell} no es una casilla de suelo '.'")
            elif cell == design.get("collectible"):
                problems.append(f"{key}: {cell} es la casilla del cubito")

    # Reglas del validador.
    if rows and not problems:
        mortars = {c: dict(s) for c, s in design["mortars"].items()}
        problems += ls.check_buttons(rows, design["buttons"])
        problems += ls.check_enemies(rows, design["patrols"])
        problems += ls.check_bridges(rows)
        problems += ls.check_teleports(rows)
        problems += ls.check_lasers(rows)
        problems += ls.check_mortars(rows, mortars)
    if problems:
        raise DesignError(problems)
    return design


# ---------------------------------------------------------------------------
# Resolución y análisis
# ---------------------------------------------------------------------------

def solve_design(design, rows=None, **kwargs):
    rows = ls.with_chests(rows or design["rows"], design.get("chests") or [])
    return ls.solve(rows, design["heading"], buttons=design["buttons"], **kwargs)


def replace_chars(rows, mapping):
    return ["".join(mapping.get(c, c) for c in row) for row in rows]


def analyse(design, turns):
    """Qué pasa si se quita cada mecanismo: lista de (descripción, resultado)."""
    rows = design["rows"]
    text = "".join(rows)
    checks = []
    for key in ls.KEY_CHARS:
        if key in text or key.upper() in text:
            checks.append((f"llave y puerta «{key}/{key.upper()}»",
                           replace_chars(rows, {key: ".", key.upper(): "#"})))
    for button in ls.BUTTON_CHARS:
        if button in text:
            checks.append((f"botón «{button}»", replace_chars(rows, {button: "#"})))
    for number in ls.TELEPORT_CHARS:
        if number in text:
            checks.append((f"teletransporte «{number}»", replace_chars(rows, {number: "#"})))
    for z, row in enumerate(rows):
        for x, c in enumerate(row):
            if c in ls.BREAKABLE_CHARS:
                trial = [list(r) for r in rows]
                trial[z][x] = "#"
                checks.append((f"muro destructible en {x},{z}", ["".join(r) for r in trial]))
    out = []
    for label, trial in checks:
        result = solve_design(design, trial)
        if result is None:
            verdict = "imprescindible"
        elif result[0] > turns:
            verdict = f"atajo: sin él harían falta {result[0]} giros"
        else:
            verdict = "no cambia nada (sin él también se resuelve con los mismos giros)"
        out.append((label, verdict))
    return out


def report(design, result):
    turns, steps, path = result
    rows = design["rows"]
    print(f"Nivel «{design['name']}»: {len(rows[0])}x{len(rows)}, rumbo {HEADING_NAMES[design['heading']]}")
    print(f"Giros mínimos: {turns}   Pasos: {steps}")
    expected = design.get("expected_turns")
    if expected is not None and expected != turns:
        print(f"AVISO: esperabas {expected} giros, pero el mínimo es {turns}")
    print("Recorrido óptimo:")
    for cell, turn in path:
        if turn:
            print(f"  en {cell[0]},{cell[1]}: {'izquierda' if turn < 0 else 'derecha'}")
    found = analyse(design, turns)
    if found:
        print("Mecanismos:")
        for label, verdict in found:
            print(f"  {label}: {verdict}")
    if design.get("collectible"):
        with_cube = solve_design(design, collectible=design["collectible"])
        if with_cube is None:
            raise DesignError([f"el cubito {design['collectible']} no se puede coger"])
        print(f"Con el cubito en {design['collectible']}: {with_cube[0]} giros")


# ---------------------------------------------------------------------------
# Escritura
# ---------------------------------------------------------------------------

def vec(cell):
    return f"Vector2i({cell[0]}, {cell[1]})"


def gd_theme(theme):
    return ", ".join(f'"{k}": "{theme[k]}"' for k in ("floor", "wall", "foundation") if k in theme)


def gd_block(design, turns):
    lines = ["\t{",
             f'\t\t"name": "{design["name"]}",',
             f'\t\t"turns": {turns},',
             f'\t\t"start_heading": {vec(design["heading"])},',
             '\t\t"layout": [']
    lines += [f'\t\t\t"{row}",' for row in design["rows"]]
    lines.append("\t\t],")
    if design["buttons"]:
        inner = ", ".join(f'"{k}": "{v}"' for k, v in sorted(design["buttons"].items()))
        lines.append(f'\t\t"buttons": {{{inner}}},')
    if design["patrols"]:
        inner = ", ".join(f'"{k}": "{v}"' for k, v in sorted(design["patrols"].items()))
        lines.append(f'\t\t"patrols": {{{inner}}},')
    mortars = {c: s for c, s in design["mortars"].items() if s}
    if mortars:
        items = []
        for cell, settings in sorted(mortars.items(), key=lambda kv: (kv[0][1], kv[0][0])):
            parts = []
            if "facing" in settings:
                parts.append(f'"facing": {vec(settings["facing"])}')
            if "range" in settings:
                parts.append(f'"range": {settings["range"]}')
            items.append(f'{vec(cell)}: {{{", ".join(parts)}}}')
        lines.append(f'\t\t"mortars": {{{", ".join(items)}}},')
    if design.get("theme"):
        lines.append(f'\t\t"theme": {{{gd_theme(design["theme"])}}},')
    if design["zones"]:
        lines.append('\t\t"theme_regions": [')
        for (x, z, w, h), theme in design["zones"]:
            lines.append(f'\t\t\t{{"rect": Rect2i({x}, {z}, {w}, {h}), {gd_theme(theme)}}},')
        lines.append("\t\t],")
    if design.get("camera"):
        lines.append(f'\t\t"camera_distance": {design["camera"]!r},')
    lines.append("\t},")
    return "\n".join(lines) + "\n"


def level_blocks(source):
    """(inicio, fin) de cada bloque «\\t{ ... \\t},\\n» de Levels.LIST."""
    starts = [m.start() for m in re.finditer(r'^\t\{\n\t\t"name":', source, re.M)]
    return [(s, source.index("\n\t},", s) + len("\n\t},\n")) for s in starts]


def shift_themes(source, index):
    """Desplaza los tramos de THEMES que empiezan en `index` o después (el
    nivel insertado se queda con el tema del anterior; el primero, siempre 0)."""
    start = source.index("const THEMES := [")
    end = source.index("\n]", start)
    body = re.sub(r"^(\t\[)(\d+)(,)",
                  lambda m: m.group(1) + str(int(m.group(2)) + (int(m.group(2)) >= max(index, 1))) + m.group(3),
                  source[start:end], flags=re.M)
    return source[:start] + body + source[end:]


def format_number_set(numbers):
    """FIXED como uniones de range(...) y números sueltos."""
    numbers = sorted(numbers)
    parts, singles, i = [], [], 0
    while i < len(numbers):
        j = i
        while j + 1 < len(numbers) and numbers[j + 1] == numbers[j] + 1:
            j += 1
        if j - i >= 2:
            parts.append(f"set(range({numbers[i]}, {numbers[j] + 1}))")
        else:
            singles += numbers[i:j + 1]
        i = j + 1
    if singles:
        parts.append("{" + ", ".join(str(n) for n in singles) + "}")
    return " | ".join(parts) if parts else "set()"


def update_balance(source, number, manual, inserted):
    """FIXED, INTRO y LIGHT de balance_threats.py tras importar el nivel `number`."""
    match = re.search(r"^FIXED = (.*)$", source, re.M)
    fixed = eval(match.group(1), {"__builtins__": {}}, {"set": set, "range": range})  # noqa: S307
    if inserted:
        fixed = {n + (n >= number) for n in fixed}
    if manual:
        fixed.add(number)
    else:
        fixed.discard(number)
    source = source[:match.start(1)] + format_number_set(fixed) + source[match.end(1):]
    if inserted:
        match = re.search(r"^INTRO = (\{.*\})$", source, re.M)
        intro = ast.literal_eval(match.group(1))
        intro = {k: v + (v >= number) for k, v in intro.items()}
        source = source[:match.start(1)] + json.dumps(intro) + source[match.end(1):]
        match = re.search(r"^LIGHT = (\{.*\})$", source, re.M)
        light = ast.literal_eval(match.group(1))
        light = {k + (k >= number): v for k, v in light.items()}
        source = source[:match.start(1)] + "{" + ", ".join(f"{k}: {v!r}" for k, v in light.items()) + "}" \
            + source[match.end(1):]
    return source


def update_translations(source, new_name, name_en, old_name, previous_name, names_in_use):
    """Traducción del nombre en el diccionario "en" de translations.gd."""
    start = source.index('\t"en": {')
    end = source.index("\n\t},", start) + 1
    section = source[start:end]
    notes = []

    def entry_re(name):
        return re.compile(r'^\t\t"' + re.escape(name) + r'": "[^"\n]*",\n', re.M)

    if old_name and old_name != new_name and old_name not in names_in_use:
        if entry_re(old_name).search(section):
            notes.append(f"quitada la traducción de «{old_name}» (ya no la usa ningún nivel)")
            if name_en is not None and not entry_re(new_name).search(section):
                section = entry_re(old_name).sub(f'\t\t"{new_name}": "{name_en}",\n', section, count=1)
                notes.append(f"traducción: «{new_name}» → «{name_en}»")
                name_en = None
            else:
                section = entry_re(old_name).sub("", section, count=1)
    if name_en is not None:
        line = f'\t\t"{new_name}": "{name_en}",\n'
        existing = entry_re(new_name).search(section)
        if existing:
            section = section[:existing.start()] + line + section[existing.end():]
        else:
            anchor = entry_re(previous_name).search(section) if previous_name else None
            at = anchor.end() if anchor else len(section)
            section = section[:at] + line + section[at:]
        notes.append(f"traducción: «{new_name}» → «{name_en}»")
    elif not entry_re(new_name).search(section):
        notes.append(f"AVISO: falta «nombre_en»; en inglés el nivel se llamará «{new_name}»")
    return source[:start] + section + source[end:], notes


def run_quiet(function, *args):
    """Ejecuta una función de las herramientas y devuelve lo que imprime."""
    buffer = io.StringIO()
    with contextlib.redirect_stdout(buffer):
        result = function(*args)
    return result, buffer.getvalue()


def write_level(design, turns, allow_insert):
    mode, n = design["position"]
    inserted = mode == "despues"
    if inserted and not allow_insert:
        raise DesignError([
            f"«despues {n}» inserta un nivel y desplaza los siguientes: el mapa del selector tiene un "
            "círculo por nivel y el progreso guardado va por número de nivel. Si es lo que quieres, "
            "vuelve a ejecutarlo con --insertar (o usa «sustituye N»)"])
    index = n if inserted else n - 1
    number = index + 1
    notes = []

    source = ls.LEVELS_GD.read_text(encoding="utf-8")
    blocks = level_blocks(source)
    old_levels = ls.read_levels()
    old_name = None if inserted else old_levels[index]["name"]
    if inserted:
        at = blocks[index][0] if index < len(blocks) else blocks[-1][1]
        source = source[:at] + gd_block(design, turns) + source[at:]
        source = shift_themes(source, index)
    else:
        start, end = blocks[index]
        source = source[:start] + gd_block(design, turns) + source[end:]
    ls.LEVELS_GD.write_text(source, encoding="utf-8")

    # Cubito dorado y estrella de giros.
    levels = ls.read_levels()
    level = levels[index]
    placements = pc.read_existing()
    if design.get("collectible"):
        cell = design["collectible"]
        with_turns = ls.solve(level["layout"], level["heading"], buttons=level["buttons"], collectible=cell)[0]
    else:
        (cell, _, with_turns), _ = run_quiet(pc.place, level)
    placements[index] = (cell, pc.star_turns(with_turns))
    pc.write(placements)
    notes.append(f"cubito en {cell[0]},{cell[1]}; estrella de giros con {pc.star_turns(with_turns)} giros o menos")

    # Cofres, casillas de inicio y tienda (de este nivel y, al insertar, de los
    # que entran o salen de un múltiplo de SHOP_EVERY).
    levels = ls.read_levels()
    targets = {index}
    if inserted:
        targets |= {j for j in range(index + 1, len(levels))
                    if (j + 1) % pe.SHOP_EVERY == 0 or j % pe.SHOP_EVERY == 0}
    placements = {j: pe.existing(lvl) for j, lvl in enumerate(levels)}
    for j in sorted(targets):
        placements[j], _ = run_quiet(pe.place, j, levels[j])
    for key in ("chests", "checkpoints"):
        if design.get(key) is not None:
            placements[index][key] = design[key]
    pe.write(placements)
    extra = placements[index]
    notes.append(f"cofres: {len(extra['chests'])}; casillas de inicio extra: {len(extra['checkpoints'])}"
                 + (f"; tienda en {extra['shop'][0]}" if "shop" in extra else ""))
    moved = sorted(j + 1 for j in targets if j != index)
    if moved:
        notes.append(f"recolocados tienda y cofres de los niveles {', '.join(map(str, moved))}")

    # Amenazas.
    manual = design["manual"]
    if not manual and number < min(bt.INTRO.values()):
        notes.append(f"AVISO: antes del nivel {min(bt.INTRO.values())} no se reparten amenazas; queda «a mano»")
        manual = True
    was_fixed = number in bt.FIXED and not inserted
    balance_source = BALANCE_PY.read_text(encoding="utf-8")
    BALANCE_PY.write_text(update_balance(balance_source, number, manual, inserted), encoding="utf-8")
    if manual:
        notes.append(f"amenazas a mano: el nivel {number} {'ya estaba' if was_fixed else 'añadido'} "
                     "en FIXED de balance_threats.py (no reparte amenazas en él)")
    else:
        importlib.reload(bt)  # con FIXED, INTRO y LIGHT ya actualizados
        levels = ls.read_levels()
        history = [[t for t in bt.TYPES if any(ch in "".join(lvl["layout"]) for ch in
                                               (ls.PATROL_CHARS if t == "pat" else t))][:3]
                   for lvl in levels[:index]]
        (ctx, placed, featured, total), _ = run_quiet(bt.balance, number, levels[index], history)
        source = ls.LEVELS_GD.read_text(encoding="utf-8")
        start, end = level_blocks(source)[index]
        block_end = source.index("\n\t},", start)
        source = source[:start] + bt.rewrite_block(source[start:block_end], ctx) + source[block_end:]
        ls.LEVELS_GD.write_text(source, encoding="utf-8")
        summary = ", ".join(f"{bt.NAMES[t]} {placed[t]}" for t in featured if placed.get(t)) or "ninguna"
        notes.append(f"amenazas repartidas (peligro {total:.1f}): {summary}")

    # Traducción.
    levels = ls.read_levels()
    names_in_use = {lvl["name"] for j, lvl in enumerate(levels) if j != index}
    if design["name"] in names_in_use:
        notes.append(f"AVISO: otro nivel ya se llama «{design['name']}» (compartirán traducción)")
    previous_name = levels[index - 1]["name"] if index > 0 else None
    tr_source, tr_notes = update_translations(TRANSLATIONS_GD.read_text(encoding="utf-8"), design["name"],
                                              design.get("name_en"), old_name, previous_name, names_in_use)
    TRANSLATIONS_GD.write_text(tr_source, encoding="utf-8")
    notes += tr_notes

    if inserted:
        circles = len(json.loads(MAP_JSON.read_text(encoding="utf-8"))["circles"])
        if len(levels) > circles:
            notes.append(f"AVISO: ahora hay {len(levels)} niveles y el mapa del selector solo tiene {circles} "
                         "círculos (ui/level_select/map.png y tools/find_level_circles.py)")
        notes.append(f"AVISO: los niveles {number + 1}-{len(levels)} han cambiado de número: el progreso "
                     "guardado (estrellas, cofres abiertos) va por número de nivel, y los textos que citan "
                     "números de nivel (comentarios de levels.gd, enciclopedia) pueden haber quedado mal")
    return number, notes


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("archivo", type=Path, help="archivo .nivel (o .csv) con el diseño")
    parser.add_argument("--comprobar", action="store_true", help="solo comprueba y resuelve; no escribe nada")
    parser.add_argument("--insertar", action="store_true", help="permite «despues N» (desplaza los niveles)")
    args = parser.parse_args()
    if not args.archivo.is_file():
        print(f"No existe el archivo {args.archivo}")
        return 1

    try:
        fields, sections, problems = read_design(args.archivo)
        design = build_design(fields, sections, len(ls.read_levels()), problems)
        result = solve_design(design)
        if result is None:
            raise DesignError(["el nivel no tiene solución (con los obstáculos «z», cañones y cofres como muros)"])
        report(design, result)
    except DesignError as error:
        print(f"El archivo {args.archivo} tiene errores:")
        for problem in error.problems:
            print(f"  - {problem}")
        return 1
    if args.comprobar:
        return 0

    files = [ls.LEVELS_GD, TRANSLATIONS_GD, BALANCE_PY]
    backup = {f: f.read_text(encoding="utf-8") for f in files}
    try:
        number, notes = write_level(design, result[0], args.insertar)
    except DesignError as error:
        for f, text in backup.items():
            f.write_text(text, encoding="utf-8")
        print("No se ha escrito nada:")
        for problem in error.problems:
            print(f"  - {problem}")
        return 1
    except BaseException:
        for f, text in backup.items():
            f.write_text(text, encoding="utf-8")
        print("Ha fallado la importación; los archivos se han dejado como estaban.")
        raise

    mode, n = design["position"]
    print(f"\nNivel {number} escrito en scripts/levels.gd "
          f"({'sustituye al anterior' if mode == 'sustituye' else 'insertado'}):")
    for note in notes:
        print(f"  - {note}")

    ok, output = run_quiet(ls.cmd_validate, None)
    lines = output.splitlines()
    print("\nValidación de todos los niveles:")
    for line in lines[:-1]:
        if "ERROR" in line or re.match(rf"^\s*{number}\s", line):
            print(f"  {line}")
    print(f"  {lines[-1]}")
    return ok


if __name__ == "__main__":
    sys.exit(main())
