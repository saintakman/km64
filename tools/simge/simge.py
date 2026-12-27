"""Masaüstü simgesi: karlı "64" levhalı kilometre direği (assets/icon/km64.png ve km64.ico).
Çizim km64.svg içindedir. 32 pikselden küçükte kar taneleri kalkar, levha büyür; rakam okunur kalsın diye.
Çalıştırma (proje kökünden): python3 tools/simge/simge.py  (cairosvg ve pillow ister)"""
import io

import cairosvg
from PIL import Image

SOURCE = "tools/simge/km64.svg"
OUT = "assets/icon/km64"
SIZES = (16, 24, 32, 48, 64, 128, 256)


def draw(size):
    svg = open(SOURCE, encoding="utf-8").read()
    if size <= 32:
        svg = svg.replace('<g id="kar"', '<g display="none"')
    if size < 32:
        svg = svg.replace('<g id="levha"', '<g transform="translate(128 86) scale(1.26) translate(-128 -82)"')
    # Büyük çizilip küçültülür: kenarlar temiz kalır
    big = Image.open(io.BytesIO(cairosvg.svg2png(bytestring=svg.encode(), output_width=size * 4, output_height=size * 4)))
    return big.convert("RGBA").resize((size, size), Image.LANCZOS)


images = [draw(size) for size in SIZES]
images[-1].save(OUT + ".png")
images[-1].save(OUT + ".ico", sizes=[(size, size) for size in SIZES], append_images=images[:-1])
