#!/usr/bin/env python3
"""Kabin konsolunun kadranlarını (hız, saat, basınç) ve tuş simgelerini çizer: assets/train/kadran_*.png, assets/train/simgeler.png.
Çalıştırma: python3 tools/konsol_simgeleri.py  (pillow ister)"""
import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

KOK = Path(__file__).resolve().parent.parent
CIKTI = KOK / "assets/train"
YAZI = str(KOK / "assets/fonts/Barlow-SemiBold.ttf")
KAT = 4                      # büyük çizilip küçültülür
KREM, KOYU, KIRMIZI = (222, 212, 184, 255), (28, 26, 27, 255), (168, 44, 34, 255)


def kadran(ad, ust, adim, tarama, etiket, bolum, kirmizi=None, saat=False):
    boy = 320 * KAT
    r = boy / 2
    im = Image.new("RGBA", (boy, boy), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse((2, 2, boy - 2, boy - 2), fill=KOYU)
    d.ellipse((r * .05, r * .05, boy - r * .05, boy - r * .05), fill=KREM)

    def yer(aci, uzak):
        return r + math.sin(aci) * uzak * r, r - math.cos(aci) * uzak * r

    if kirmizi:
        a, b = [math.radians(-tarama / 2 + tarama * k / ust) for k in kirmizi]
        d.arc((r * .13, r * .13, boy - r * .13, boy - r * .13), math.degrees(a) - 90, math.degrees(b) - 90, fill=KIRMIZI, width=int(r * .07))
    adet = 60 if saat else ust * bolum // adim
    for i in range(adet if saat else adet + 1):
        aci = math.tau * i / 60 if saat else math.radians(-tarama / 2 + tarama * i / adet)
        buyuk = i % (5 if saat else bolum) == 0
        d.line((*yer(aci, .87), *yer(aci, .73 if buyuk else .80)), fill=KOYU, width=int(r * (.03 if buyuk else .013)))
        if buyuk:
            yazi = str(i // 5 or 12) if saat else str(i // bolum * adim)
            d.text(yer(aci, .59), yazi, font=ImageFont.truetype(YAZI, int(r * .2)), fill=KOYU, anchor="mm")
    d.text((r, r * 1.42), etiket, font=ImageFont.truetype(YAZI, int(r * .15)), fill=KOYU, anchor="mm")
    im.resize((320, 320), Image.LANCZOS).save(CIKTI / f"kadran_{ad}.png")


def simge(ad):
    """64 birimlik kutuda beyaz çizgi."""
    s = 128 * KAT / 64
    im = Image.new("RGBA", (128 * KAT, 128 * KAT), (255, 255, 255, 0))
    d = ImageDraw.Draw(im)
    w = lambda k=5: int(k * s)
    B = (255, 255, 255, 255)

    def cizgi(*n, k=5):
        p = [(x * s, y * s) for x, y in n]
        d.line(p, fill=B, width=w(k), joint="curve")
        for x, y in (p[0], p[-1]):
            d.ellipse((x - w(k) / 2, y - w(k) / 2, x + w(k) / 2, y + w(k) / 2), fill=B)

    def yay(x0, y0, x1, y1, a, b, k=5):
        d.arc((x0 * s, y0 * s, x1 * s, y1 * s), a, b, fill=B, width=w(k))

    def dolu(*n):
        d.polygon([(x * s, y * s) for x, y in n], fill=B)

    def kutu(x0, y0, x1, y1, r=4, k=5):
        d.rounded_rectangle((x0 * s, y0 * s, x1 * s, y1 * s), r * s, outline=B, width=w(k))

    def nokta(x, y, r):
        d.ellipse(((x - r) * s, (y - r) * s, (x + r) * s, (y + r) * s), fill=B)

    if ad == "far":
        d.pieslice((22 * s, 12 * s, 62 * s, 52 * s), 270, 90, fill=B)
        for y in (17, 27, 37, 47):
            cizgi((34, y), (8, y + 5), k=4)
    elif ad == "vagon_isik":
        kutu(6, 26, 58, 52)
        for x in (18, 32, 46):
            cizgi((x, 34), (x, 42), k=6)
        for x0, x1 in ((18, 14), (32, 32), (46, 50)):
            cizgi((x0, 18), (x1, 8), k=4)
    elif ad == "lamba_sina":
        yay(14, 6, 50, 42, 130, 410)
        cizgi((21, 38), (25, 46)); cizgi((43, 38), (39, 46))
        cizgi((25, 48), (39, 48)); cizgi((27, 56), (37, 56))
        cizgi((25, 24), (31, 30), (40, 18), k=4)
    elif ad == "silecek":
        cizgi((8, 20), (56, 20), (50, 52), (14, 52), (8, 20), k=4)
        cizgi((30, 52), (46, 26), k=6)
        yay(12, 30, 48, 66, 200, 262, k=3)
    elif ad == "cam_isit":
        cizgi((8, 34), (56, 34), (51, 56), (13, 56), (8, 34), k=4)
        for x in (18, 32, 46):
            cizgi((x, 28), (x + 4, 21), (x - 4, 14), (x, 7), k=4)
    elif ad == "pervane":
        for i in range(4):
            a = i * math.pi / 2 + .3
            x, y = 32 + math.cos(a) * 14, 32 + math.sin(a) * 14
            nokta(x, y, 9)
            cizgi((32, 32), (x, y), k=6)
        yay(4, 4, 60, 60, 0, 360, k=4)
    elif ad == "kompresor":
        yay(8, 12, 56, 60, 150, 390)
        cizgi((32, 36), (46, 22), k=5); nokta(32, 36, 5)
        cizgi((18, 58), (46, 58), k=5); cizgi((32, 5), (32, 14), k=5)
    elif ad == "kum":
        dolu((14, 6), (50, 6), (37, 26), (27, 26))
        for x, y in ((32, 32), (26, 38), (37, 39), (30, 45), (41, 46), (22, 47)):
            nokta(x, y, 2.6)
        cizgi((6, 56), (58, 56), k=6)
    elif ad == "kureyici":
        dolu((8, 18), (24, 12), (24, 50), (4, 50))
        cizgi((24, 32), (56, 32), k=6)
        for x, y in ((38, 12), (50, 18), (42, 46), (54, 48)):
            for a in range(3):
                q = a * math.pi / 3
                cizgi((x - math.cos(q) * 6, y - math.sin(q) * 6), (x + math.cos(q) * 6, y + math.sin(q) * 6), k=2.4)
    elif ad == "kilit":
        d.rounded_rectangle((12 * s, 28 * s, 52 * s, 58 * s), 4 * s, fill=B)
        yay(19, 7, 45, 45, 180, 360, k=6)
        d.ellipse((28 * s, 37 * s, 36 * s, 45 * s), fill=(0, 0, 0, 0)); d.rectangle((30 * s, 41 * s, 34 * s, 51 * s), fill=(0, 0, 0, 0))
    elif ad == "zil":
        d.pieslice((14 * s, 8 * s, 50 * s, 48 * s), 180, 360, fill=B)
        dolu((14, 27), (50, 27), (56, 46), (8, 46))
        nokta(32, 52, 5); nokta(32, 7, 4)
    elif ad == "telsiz":
        cizgi((32, 24), (32, 58), k=5); cizgi((20, 58), (44, 58), k=5); nokta(32, 22, 5)
        for q in (11, 20):
            yay(32 - q, 22 - q, 32 + q, 22 + q, -50, 50, k=4); yay(32 - q, 22 - q, 32 + q, 22 + q, 130, 230, k=4)
    return im.resize((128, 128), Image.LANCZOS)


SIRA = ["far", "vagon_isik", "lamba_sina", "silecek", "cam_isit", "pervane", "kompresor", "kum", "kureyici", "kilit", "zil", "telsiz"]

if __name__ == "__main__":
    CIKTI.mkdir(parents=True, exist_ok=True)
    kadran("hiz", 100, 10, 270, "km/s", 5, (80, 100))
    kadran("saat", 60, 5, 360, "", 5, saat=True)
    kadran("basinc", 10, 2, 270, "bar", 4, (0, 3))
    tablo = Image.new("RGBA", (128 * 4, 128 * 3), (255, 255, 255, 0))
    for i, ad in enumerate(SIRA):
        tablo.paste(simge(ad), (i % 4 * 128, i // 4 * 128))
    tablo.save(CIKTI / "simgeler.png")
