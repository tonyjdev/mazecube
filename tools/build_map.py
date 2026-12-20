#!/usr/bin/env python3
"""Camino, círculos y carteles del mapa de niveles.

La imagen (ui/level_select/map.png) es solo el paisaje: el camino, los círculos y
los carteles los dibuja LevelMap encima, donde dice ui/level_select/map.json, que
genera este programa:
- "circles": centro (x, y) y tamaño (w, h) de cada círculo, en píxeles de la
  imagen y en el orden de los niveles, y su zona.
- "path": el tramo de camino que llega a cada círculo (el primero, desde la
  salida): [x, y, x, y...].
- "signs": el sitio del cartel de cada zona.
- "start": la casilla de salida y el hueco de «INICIO».

Para mover el camino se cambian los puntos de ZONES: pasa por todos, suavizado, y
cada zona reparte sus PER_ZONE círculos a la misma distancia.

Uso (desde la raíz del repositorio): python3 tools/build_map.py [--check salida.png]
"""
import argparse
import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
IMAGE = ROOT / "ui" / "level_select" / "map.png"
OUTPUT = ROOT / "ui" / "level_select" / "map.json"
SIZE = (724, 5400)
PER_ZONE = 25
CIRCLE = (32, 21)
SIGN = (250, 100)
START = (131, 5238)
START_LABEL = (83, 5266, 96, 30)
STEP = 5.0

# De abajo arriba: puntos del camino y esquina superior izquierda del cartel.
ZONES = [
    {"name": "cubos", "sign": (462, 5280), "path": [
        (190, 5215), (250, 5160), (200, 5115), (280, 5090), (380, 5070), (480, 5080), (570, 5050), (600, 4985),
        (540, 4940), (450, 4890), (350, 4888), (265, 4872), (300, 4838), (385, 4805), (375, 4750), (440, 4710)]},
    {"name": "bosque", "sign": (15, 4555), "path": [
        (530, 4700), (610, 4650), (530, 4580), (540, 4520), (600, 4480), (520, 4450), (420, 4440),
        (370, 4390), (400, 4320), (400, 4245), (480, 4225), (560, 4195), (520, 4140), (430, 4170), (330, 4150), (265, 4130),
        (200, 4165), (100, 4165), (60, 4110), (180, 4060), (290, 4045), (260, 3985), (150, 3960), (200, 3915), (320, 3920), (420, 3930)]},
    {"name": "montanas", "sign": (15, 3790), "path": [
        (460, 3870), (370, 3830), (270, 3790), (350, 3765), (440, 3750), (530, 3700), (640, 3650), (570, 3610), (480, 3615),
        (390, 3640), (300, 3655), (190, 3690), (80, 3670), (50, 3600), (90, 3545), (190, 3545), (290, 3515), (350, 3470),
        (440, 3470), (540, 3500), (620, 3465), (560, 3410), (460, 3400), (420, 3340)]},
    {"name": "mazmorras", "sign": (15, 3262), "path": [
        (480, 3290), (570, 3240), (560, 3180), (460, 3190), (360, 3210), (250, 3235), (150, 3190), (130, 3130), (220, 3090), (270, 3035),
        (220, 2995), (130, 2985), (85, 2950), (170, 2925), (310, 2920), (380, 3000), (490, 2985), (600, 2985), (660, 2930), (600, 2890), (625, 2835),
        (520, 2815), (400, 2845), (300, 2835), (260, 2760), (225, 2690), (270, 2640), (215, 2595)]},
    {"name": "alturas", "sign": (462, 2262), "path": [
        (270, 2560), (380, 2550), (500, 2550), (600, 2510), (560, 2450), (450, 2440), (370, 2390), (270, 2430), (220, 2385), (310, 2350),
        (400, 2310), (350, 2250), (270, 2255), (180, 2285), (120, 2240), (210, 2190), (310, 2180), (390, 2140), (450, 2110),
        (560, 2150), (660, 2170), (600, 2090), (500, 2060), (420, 2020), (330, 1995), (220, 1990), (120, 1970)]},
    {"name": "hielo", "sign": (466, 1826), "path": [
        (200, 1930), (320, 1930), (430, 1930), (400, 1880), (280, 1860), (160, 1830), (110, 1790), (200, 1755), (310, 1780), (420, 1790),
        (530, 1790), (620, 1740), (640, 1690), (540, 1690), (430, 1730), (330, 1690), (280, 1640), (380, 1620), (490, 1640),
        (590, 1610), (560, 1555), (450, 1545), (340, 1540), (220, 1520), (270, 1470), (390, 1440), (500, 1460)]},
    {"name": "corrupcion", "sign": (10, 1335), "path": [
        (560, 1410), (520, 1340), (430, 1290), (300, 1290), (180, 1270), (110, 1220), (220, 1205), (350, 1220), (490, 1235),
        (600, 1200), (610, 1120), (500, 1150), (390, 1130), (400, 1060), (500, 1010), (570, 960), (450, 950), (340, 1000),
        (220, 1010), (110, 980), (90, 900), (190, 850), (330, 800), (470, 820), (560, 780), (470, 720), (330, 740), (200, 720)]},
    {"name": "nucleo", "sign": (8, 566), "path": [
        (270, 660), (400, 640), (540, 650), (630, 600), (530, 555), (400, 540), (260, 550), (130, 510), (180, 450), (310, 460), (440, 470),
        (570, 460), (640, 400), (520, 380), (390, 395), (260, 400), (150, 350), (220, 300), (320, 330), (440, 330), (540, 290),
        (480, 240), (385, 245)]},
]


def smooth(points):
    """Curva de Catmull-Rom (centrípeta, sin lazos) por todos los puntos, muestreada cada píxel más o menos."""
    pts = [tuple(2 * a - b for a, b in zip(points[0], points[1]))] + points + [tuple(2 * a - b for a, b in zip(points[-1], points[-2]))]
    out = [points[0]]
    marks = [0]
    for i in range(1, len(pts) - 2):
        p = pts[i - 1:i + 3]
        t = [0.0]
        for a, b in zip(p, p[1:]):
            t.append(t[-1] + math.dist(a, b) ** 0.5)
        n = max(2, int(math.dist(p[1], p[2])))
        for k in range(1, n + 1):
            u = t[1] + (t[2] - t[1]) * k / n
            mix = lambda a, b, ta, tb: tuple(((tb - u) * x + (u - ta) * y) / (tb - ta) for x, y in zip(a, b))
            a1, a2, a3 = mix(p[0], p[1], t[0], t[1]), mix(p[1], p[2], t[1], t[2]), mix(p[2], p[3], t[2], t[3])
            b1, b2 = mix(a1, a2, t[0], t[2]), mix(a2, a3, t[1], t[3])
            out.append(mix(b1, b2, t[1], t[2]))
        marks.append(len(out) - 1)
    return out, marks


def build():
    points = [START] + [p for zone in ZONES for p in zone["path"]]
    curve, marks = smooth(points)
    far = [0.0]
    for a, b in zip(curve, curve[1:]):
        far.append(far[-1] + math.dist(a, b))

    def at(d):
        lo, hi = 0, len(far) - 1
        while hi - lo > 1:
            mid = (lo + hi) // 2
            lo, hi = (mid, hi) if far[mid] <= d else (lo, mid)
        k = (d - far[lo]) / max(far[hi] - far[lo], 1e-9)
        return tuple(a + (b - a) * min(k, 1.0) for a, b in zip(curve[lo], curve[hi]))

    stops, first = [], 1
    for z, zone in enumerate(ZONES):
        last = first + len(zone["path"]) - 1
        begin, end = far[marks[first]], far[marks[last]]
        # La siguiente zona empieza a un paso de la última parada de esta.
        final = z == len(ZONES) - 1
        gap = (end - begin) / (PER_ZONE - 1 if final else PER_ZONE - 0.5)
        stops += [(begin + gap * i, z) for i in range(PER_ZONE)]
        first = last + 1
    circles, path, before = [], [], 0.0
    for d, z in stops:
        x, y = at(d)
        circles.append({"x": round(x, 1), "y": round(y, 1), "w": CIRCLE[0], "h": CIRCLE[1], "zone": z})
        n = max(2, round((d - before) / STEP))
        path.append([round(v, 1) for k in range(n + 1) for v in at(before + (d - before) * k / n)])
        before = d
    signs = [{"x": z["sign"][0], "y": z["sign"][1], "w": SIGN[0], "h": SIGN[1]} for z in ZONES]
    label = dict(zip("xywh", START_LABEL))
    return {"size": list(SIZE), "circles": circles, "path": path, "signs": signs,
            "start": {"x": START[0], "y": START[1], "label": label}}


def review(data):
    """Avisa de los círculos que se pisan o quedan bajo un cartel."""
    c = data["circles"]
    for i, a in enumerate(c):
        for j in range(i + 1, len(c)):
            dx, dy = a["x"] - c[j]["x"], (a["y"] - c[j]["y"]) * 0.9
            if math.hypot(dx, dy) < 37:
                print(f"AVISO: los círculos {i + 1} y {j + 1} están muy juntos ({dx:.0f}, {dy:.0f})")
        for z, s in enumerate(data["signs"]):
            if s["x"] - 14 < a["x"] < s["x"] + s["w"] + 10 and s["y"] - 24 < a["y"] < s["y"] + s["h"] + 8:
                print(f"AVISO: el cartel {z + 1} tapa el círculo {i + 1}")
        if not 22 < a["x"] < SIZE[0] - 22:
            print(f"AVISO: el círculo {i + 1} se sale por un lado")


def check(data, target):
    from PIL import Image, ImageDraw
    image = Image.open(IMAGE).convert("RGB")
    draw = ImageDraw.Draw(image)
    for part in data["path"]:
        pts = list(zip(part[::2], part[1::2]))
        draw.line(pts, fill=(60, 40, 20), width=15)
        draw.line(pts, fill=(240, 220, 170), width=10)
    for i, c in enumerate(data["circles"]):
        box = (c["x"] - c["w"] / 2, c["y"] - c["h"] / 2, c["x"] + c["w"] / 2, c["y"] + c["h"] / 2)
        draw.ellipse(box, fill=(150, 150, 160), outline=(30, 30, 40), width=2)
        draw.text((c["x"], c["y"]), str(i + 1), fill=(255, 255, 255), anchor="mm", stroke_width=1, stroke_fill=(0, 0, 0))
    for sign, file in zip(data["signs"], sorted((ROOT / "ui/level_select/signs").glob("*.png"))):
        art = Image.open(file).resize((sign["w"], sign["h"]))
        image.paste(art, (sign["x"], sign["y"]), art)
    image.save(target)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--check")
    args = parser.parse_args()
    result = build()
    review(result)
    OUTPUT.write_text(json.dumps(result, separators=(",", ":")) + "\n")
    print(f"{len(result['circles'])} círculos -> {OUTPUT}")
    if args.check:
        check(result, args.check)
