#!/usr/bin/env python3
"""Plantilla del mapa de 200 niveles en 8 zonas de 25 (ver docs/plan_200_niveles.md).

Conserva del mapa original el bosque (II), las montañas (III), la corrupción (VII) y el núcleo (VIII), y
abre huecos grises con el camino, los círculos y los carteles ya puestos para lo que falta. Escribe, junto
a este archivo:
- plantilla_mapa.png: el mapa entero.
- huecos/<nombre>.png: cada hueco al doble de tamaño, con CONTEXT píxeles de lo que tiene arriba y abajo.

Si ya hay un hueco pintado en pintadas/<nombre>.png (mismo encuadre, cualquier tamaño), lo coloca: así el
siguiente sale con su vecino pintado.

Uso (desde la raíz): python3 docs/mapa/hacer_plantilla.py [mapa original]"""
import colorsys
import json
import math
import subprocess
import sys
from io import BytesIO
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).parent
ORIGINAL = "f645207"  # Último commit con el mapa de 115 niveles.
SS, CONTEXT, GREY = 4, 60, (58, 60, 78)
CREAM, EDGE = (250, 232, 208), (226, 128, 40)


def original(path):
    return subprocess.run(["git", "show", f"{ORIGINAL}:ui/level_select/{path}"], cwd=ROOT, check=True,
                          capture_output=True).stdout


src = Image.open(sys.argv[1] if len(sys.argv) > 1 else BytesIO(original("map.png"))).convert("RGB")
old = [(c["x"], c["y"]) for c in json.loads(original("map.json"))["circles"]]
W = src.width
# Cortes del original, donde el camino es un solo trazo: filas que se conservan.
CORE, CORRUPT, WILD = (0, 348), (348, 741), (1030, 1907)

# Huecos, de arriba abajo: alto, número de círculos y camino (de abajo arriba, en píxeles del hueco).
CORE_GAP = (170, 10, [(528, 184), (514, 170), (420, 150), (320, 134), (278, 106), (330, 78), (440, 64), (535, 44), (548, 20), (514, 0), (488, -13)])
ICE = (420, 25, [(592, 434), (592, 420), (560, 388), (450, 374), (310, 360), (200, 336), (166, 296), (210, 258), (330, 244), (450, 232),
                 (560, 208), (592, 168), (550, 130), (440, 116), (350, 96), (308, 62), (312, 26), (333, 0), (365, -18)])
PEAKS = (420, 25, [(592, 434), (592, 420), (560, 388), (450, 374), (330, 362), (226, 338), (194, 302), (236, 266), (340, 254), (450, 242),
                   (540, 222), (570, 190), (530, 158), (430, 146), (320, 130), (272, 100), (320, 70), (430, 58), (550, 42), (592, 0), (592, -14)])
DUNGEON = (420, 25, [(612, 450), (623, 420), (580, 388), (450, 374)] + PEAKS[2][4:])
CUBE = (560, 25, [(130, 452), (152, 424), (179, 395), (280, 370), (400, 356), (520, 340), (590, 300), (550, 258), (430, 244), (300, 230), (196, 204),
                  (170, 168), (230, 138), (340, 126), (450, 112), (535, 74), (563, 0), (578, -26)])
LAYOUT = [(CORE, None), ("8_nucleo", CORE_GAP), (CORRUPT, None), ("6_hielo", ICE), ("5_alturas", PEAKS),
          ("4_mazmorras", DUNGEON), (WILD, None), ("1_cubos", CUBE)]
# Filas del original que se reparten con un círculo menos (extremos, que no se mueven).
THINNED = [(9, 15), (18, 23), (36, 42), (45, 51)]


def spline(points):
    out = []
    for i in range(1, len(points) - 2):
        a, b, c, d = points[i - 1:i + 3]
        for k in range(40):
            t = k / 40
            out.append(tuple(0.5 * (2 * b[j] + (c[j] - a[j]) * t + (2 * a[j] - 5 * b[j] + 4 * c[j] - d[j]) * t * t
                                    + (3 * b[j] - a[j] - 3 * c[j] + d[j]) * t ** 3) for j in (0, 1)))
    return out + [points[-2]]


def draw_path(image, line, box):
    """Pinta el camino, recortado a `box`."""
    x0, y0, x1, y1 = box
    layer = Image.new("RGBA", ((x1 - x0) * SS, (y1 - y0) * SS), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    for drop, color in ((5, EDGE), (0, CREAM)):
        for x, y in line:
            cx, cy = (x - x0) * SS, (y + drop - y0) * SS
            draw.ellipse((cx - 9.5 * SS, cy - 7.6 * SS, cx + 9.5 * SS, cy + 7.6 * SS), fill=color + (255,))
    layer = layer.resize((x1 - x0, y1 - y0), Image.LANCZOS)
    image.paste(layer, (x0, y0), layer)


RX, RY = 17, 12
disc = Image.new("L", (2 * RX * SS, 2 * RY * SS), 0)
ImageDraw.Draw(disc).ellipse((0, 0, 2 * RX * SS - 1, 2 * RY * SS - 1), fill=255)
disc = disc.resize((2 * RX, 2 * RY), Image.LANCZOS)
stamp = src.crop((365 - RX, 724 - RY, 365 + RX, 724 + RY))


def put_circles(image, line, count, first, last):
    """`count` círculos a la misma distancia, del punto `first` al `last` (longitudes del camino)."""
    length = [0.0]
    for a, b in zip(line, line[1:]):
        length.append(length[-1] + math.dist(a, b))
    last = length[-1] + last if last <= 0 else last
    for k in range(count):
        goal = first + (last - first) * k / max(1, count - 1)
        i = next((i for i, s in enumerate(length) if s >= goal), len(line) - 1)
        image.paste(stamp, (round(line[i][0]) - RX, round(line[i][1]) - RY), disc)
    return (last - first) / max(1, count - 1)


# --- Carteles: el morado del original, teñido, con su icono. ---
SIGN_BOX = (0, 738, 238, 834)
SIGN_SHAPE = [(8, 47), (22, 16), (52, 4), (82, 16), (92, 19), (213, 19), (232, 49), (213, 78), (92, 80), (80, 82), (52, 93), (22, 80)]
ICONS = {
    "cube": [[(52, 26), (70, 36), (52, 46), (34, 36)], [(33, 39), (51, 49), (51, 70), (33, 60)], [(71, 39), (53, 49), (53, 70), (71, 60)]],
    "tree": [[(52, 24), (66, 42), (38, 42)], [(52, 34), (70, 54), (34, 54)], [(48, 56), (56, 56), (56, 71), (48, 71)]],
    "torch": [[(47, 46), (57, 46), (54, 73), (50, 73)], [(43, 41), (61, 41), (59, 45), (45, 45)],
              [(52, 22), (59, 32), (58, 39), (46, 39), (44, 33), (49, 30)]],
    "peak": [[(32, 66), (52, 30), (72, 66)], [(30, 46), (40, 41), (44, 44), (36, 49)], [(60, 34), (74, 38), (72, 43), (62, 40)]],
}


def sign(hue, saturation, value, icon):
    art = src.crop(SIGN_BOX)
    px = art.load()
    for y in range(art.height):
        for x in range(art.width):
            _, sat, val = colorsys.rgb_to_hsv(*(v / 255 for v in px[x, y]))
            px[x, y] = tuple(int(v * 255) for v in colorsys.hsv_to_rgb(hue, min(1, sat * saturation), min(1, val * value)))
    big = art.resize((art.width * SS, art.height * SS), Image.LANCZOS)
    draw = ImageDraw.Draw(big)

    def poly(points, color):
        draw.polygon([(x * SS, y * SS) for x, y in points], fill=color)

    dark = tuple(int(v * 255) for v in colorsys.hsv_to_rgb(hue, min(1, 0.9 * saturation), 0.42))
    poly([(52 + 28 * math.cos(math.pi * (k / 4 + 0.125)), 48 + 28 * math.sin(math.pi * (k / 4 + 0.125))) for k in range(8)], dark)
    white = (246, 248, 255)
    if icon == "flake":
        for k in range(6):
            c, s = math.cos(math.pi * k / 3 + math.pi / 6), math.sin(math.pi * k / 3 + math.pi / 6)

            def at(r, side):
                return ((52 + c * r - s * side) * SS, (48 + s * r + c * side) * SS)
            draw.line((at(0, 0), at(23, 0)), fill=white, width=4 * SS)
            for side in (-7, 7):
                draw.line((at(12, 0), at(19, side)), fill=white, width=3 * SS)
    else:
        for shape in ICONS[icon]:
            poly(shape, white)
    return big.resize(art.size, Image.LANCZOS)


shape = Image.new("L", (238 * SS, 96 * SS), 0)
ImageDraw.Draw(shape).polygon([(x * SS, y * SS) for x, y in SIGN_SHAPE], fill=255)
shape = shape.resize((238, 96), Image.LANCZOS)

# --- Círculos de menos en el bosque y las montañas. ---
for a, b in THINNED:
    line = spline([old[a - 2]] + old[a - 1:b] + [old[b]])
    draw_path(src, line, (0, 1030, W, 1907))
    put_circles(src, line, b - a, 0, 0)
src.paste(sign(0.30, 1.0, 0.80, "tree"), (0, 1456), shape)

# --- Montaje. ---
out = Image.new("RGB", (W, sum(g[0] if g else k[1] - k[0] for k, g in LAYOUT)), GREY)
signs = {"6_hielo": (0.53, 0.55, 1.1, "flake"), "5_alturas": (0.46, 1.0, 0.75, "peak"), "4_mazmorras": (0.985, 1.0, 0.8, "torch"),
         "1_cubos": (0.115, 1.0, 1.0, "cube")}
top, gaps = 0, {}
for key, gap in LAYOUT:
    if gap is None:
        out.paste(src.crop((0, key[0], W, key[1])), (0, top))
        top += key[1] - key[0]
        continue
    height, count, points = gap
    line = [(x, y + top) for x, y in spline(points)]
    draw_path(out, line, (0, top, W, top + height))
    first, last = (40, -26) if key == "1_cubos" else (30, -30)
    step = put_circles(out, line, count, first, last)
    print(f"{key}: y {top}-{top + height}, círculos cada {step:.0f} px")
    if key == "1_cubos":
        # La casilla de inicio: el cubo azul en su pedestal.
        hole = Image.new("L", (120, 120), 0)
        ImageDraw.Draw(hole).polygon([(60, 12), (84, 26), (84, 48), (112, 52), (112, 74), (98, 82), (60, 88), (22, 80), (9, 70), (9, 54), (36, 46), (36, 26)], fill=255)
        out.paste(src.crop((70, 1997, 190, 2117)), (70, top + 395 + 3), hole)
    if key in signs:
        out.paste(sign(*signs[key]), (0, top + 10), shape)
    gaps[key] = (top, height)
    top += height

# Lo ya pintado, fundido con lo de arriba y abajo.
for key, (y, height) in gaps.items():
    done = HERE / "pintadas" / f"{key}.png"
    if done.exists():
        a, b = max(0, y - CONTEXT), min(out.height, y + height + CONTEXT)
        art = Image.open(done).convert("RGB").resize((W, b - a), Image.LANCZOS)
        fade = Image.new("L", (1, b - a), 255)
        for row in range(b - a):
            edge = min(row if a > 0 else 999, b - a - 1 - row if b < out.height else 999)
            fade.putpixel((0, row), max(0, min(255, int((edge - CONTEXT + 24) * 255 / 24))))
        out.paste(art, (0, a), fade.resize((W, b - a)))
        print("colocado", done.name)
(HERE / "huecos").mkdir(exist_ok=True)
for key, (y, height) in gaps.items():
    piece = out.crop((0, max(0, y - CONTEXT), W, min(out.height, y + height + CONTEXT)))
    piece.resize((piece.width * 2, piece.height * 2), Image.LANCZOS).save(HERE / "huecos" / f"{key}.png")
    print(key, piece.width * 2, "x", piece.height * 2)
out.save(HERE / "plantilla_mapa.png")
print("mapa", out.size)
