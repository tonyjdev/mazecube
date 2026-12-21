"""Sombra de las ramas del claro de El Devorador (ver docs/jefe_devorador.md).

Genera textures/devourer_shade.png: blanca con alfa, para un plano que cubre la
zona del jefe (13x9 casillas) con una casilla de margen por cada lado, con dos
árboles en las esquinas de arriba de la zona. Cada árbol abre sus ramas hacia
el centro y entre los dos cubren todo el claro, con racimos de hojas.

Uso: uv run -q --with pillow --with numpy python tools/make_branch_shade.py
"""

import math
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

# Casillas que cubre el plano y píxeles por casilla.
CELLS = (15, 11)
PX = 24
# Troncos, en casillas desde la esquina del plano (centro de la casilla).
TREES = [(1.5, 1.5), (13.5, 1.5)]
OUT = Path(__file__).resolve().parent.parent / "textures" / "devourer_shade.png"
SCALE = 4  # se dibuja a más resolución y se reduce, para suavizar


def branch(draw, rng, x, y, angle, length, width, depth, leaves):
    """Rama recta desde (x, y) hacia `angle` (radianes, 0 = +x, en píxeles)."""
    steps = 4
    px, py = x, y
    for i in range(steps):
        a = angle + rng.uniform(-0.12, 0.12)
        nx = px + math.cos(a) * length / steps
        ny = py + math.sin(a) * length / steps
        w = width * (1.0 - 0.25 * (i + 1) / steps)
        draw.line([(px, py), (nx, ny)], fill=255, width=max(1, int(w)))
        draw.ellipse([nx - w / 2, ny - w / 2, nx + w / 2, ny + w / 2], fill=255)
        px, py = nx, ny
    if depth == 0:
        leaves.append((px, py))
        return
    children = 3 if depth >= 3 else 2
    for k in range(children):
        spread = 1.0 if depth >= 2 else 0.8
        t = (k / (children - 1) - 0.5) * spread if children > 1 else 0.0
        branch(draw, rng, px, py, angle + t + rng.uniform(-0.2, 0.2),
               length * rng.uniform(0.62, 0.74), width * 0.62, depth - 1, leaves)
    # Ramitas que salen del medio.
    if depth >= 2:
        mx, my = (x + px) / 2, (y + py) / 2
        side = rng.choice([-1, 1])
        branch(draw, rng, mx, my, angle + side * rng.uniform(0.7, 1.1),
               length * 0.45, width * 0.5, depth - 2, leaves)


def main():
    rng = random.Random(11)
    w, h = CELLS[0] * PX * SCALE, CELLS[1] * PX * SCALE
    img = Image.new("L", (w, h), 0)
    draw = ImageDraw.Draw(img)
    leaves = []
    center = (CELLS[0] / 2, CELLS[1] / 2 + 1.0)
    for tx, ty in TREES:
        x, y = tx * PX * SCALE, ty * PX * SCALE
        toward = math.atan2(center[1] - ty, center[0] - tx)
        # Ramas principales en abanico hacia el centro.
        for k in range(4):
            a = toward + (k - 1.5) * 0.4 + rng.uniform(-0.08, 0.08)
            length = PX * SCALE * rng.uniform(3.0, 4.0)
            branch(draw, rng, x, y, a, length, PX * SCALE * 0.42, 3, leaves)
    # Hojas: racimos de manchas redondas en las puntas.
    for lx, ly in leaves:
        for _ in range(3):
            r = PX * SCALE * rng.uniform(0.12, 0.26)
            cx = lx + rng.uniform(-1, 1) * PX * SCALE * 0.4
            cy = ly + rng.uniform(-1, 1) * PX * SCALE * 0.4
            draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=170)
    img = img.filter(ImageFilter.GaussianBlur(SCALE * 1.6))
    img = img.resize((CELLS[0] * PX, CELLS[1] * PX), Image.LANCZOS)
    alpha = np.asarray(img, dtype=np.float32) / 255.0
    # Se apaga en el margen de fuera.
    ys, xs = np.mgrid[0:alpha.shape[0], 0:alpha.shape[1]] / PX
    edge = np.minimum.reduce([xs, ys, CELLS[0] - xs, CELLS[1] - ys])
    alpha *= np.clip(edge / 1.0, 0.0, 1.0)
    rgba = np.zeros(alpha.shape + (4,), dtype=np.uint8)
    rgba[..., :3] = 255
    rgba[..., 3] = (np.clip(alpha, 0, 1) * 255).astype(np.uint8)
    Image.fromarray(rgba, "RGBA").save(OUT)
    print(f"{OUT} ({rgba.shape[1]}x{rgba.shape[0]})")


if __name__ == "__main__":
    main()
