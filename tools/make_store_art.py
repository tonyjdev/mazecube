#!/usr/bin/env python3
"""Icono (512×512) e imagen de cabecera (1024×500) de la ficha de Google Play.

Google redondea el icono por su cuenta, así que va cuadrado y sin transparencia.
La cabecera es el mapa de niveles con el título y el cubo del icono.

Uso (desde la raíz del repositorio): python3 tools/make_store_art.py
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "docs/play_store"
W, H = 1024, 500

icon = Image.open(ROOT / "icons/launcher_512.png").convert("RGBA")
flat = Image.new("RGBA", icon.size, "#3c3228")
flat.alpha_composite(icon)
flat.convert("RGB").save(OUT / "icono_512.png")

land = Image.open(ROOT / "ui/level_select/map.png").convert("RGB")
crop = land.crop((0, 4030, land.width, 4030 + round(land.width * H / W)))
art = crop.resize((W, H), Image.LANCZOS).convert("RGBA")
# Se oscurece hacia el centro para que se lea el título.
shade = Image.new("L", (W, H), 0)
ImageDraw.Draw(shade).rounded_rectangle((90, 60, W - 90, H - 60), 120, fill=205)
art.paste(Image.new("RGBA", (W, H), "#241c14"), (0, 0), shade.filter(ImageFilter.GaussianBlur(70)))

cube = icon.crop((112, 112, 400, 440))
mask = Image.new("L", cube.size, 0)
hexagon = [(144, 10), (280, 88), (280, 243), (144, 322), (8, 243), (8, 88)]
ImageDraw.Draw(mask).polygon(hexagon, fill=255)
cube.putalpha(mask)
cube = cube.resize((211, 240), Image.LANCZOS)
art.alpha_composite(cube, (110, 130))

draw = ImageDraw.Draw(art)
font = ImageFont.truetype(str(ROOT / "ui/fonts/RussoOne-Regular.ttf"), 74)
for i, line in enumerate(("ROLL TO", "THE END OF", "THE WORLD")):
    at = (360, 118 + i * 88)
    draw.text((at[0], at[1] + 6), line, font=font, fill="#241c14", stroke_width=6, stroke_fill="#241c14")
    draw.text(at, line, font=font, fill="#fad24a", stroke_width=4, stroke_fill="#241c14")
art.convert("RGB").save(OUT / "cabecera_1024x500.png")
