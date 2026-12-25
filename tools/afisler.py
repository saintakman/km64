"""Afişleri, tabloları (assets/posters/*.png) ve bavul eşyalarının ikonlarını (assets/items/esyalar.png) çizer.
Çalıştırma (proje kökünden): python3 tools/afisler.py, ardından godot --headless --import. Gereken: python3, Pillow, numpy.
Çizimler 96x136 birimlik kâğıtta düşünülür, kalem() hepsini K kat büyük ve yumuşak kenarlı basar.
Bütün çizimler bu oyun içindir. Resmî afişlerde kırık makas (Kuzey Hattı işareti) ve üçgen amblem kullanılmaz."""
import math
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFont

K = 4
FACE = "assets/fonts/IBMPlexSansCondensed-Medium.ttf"
FONT = ImageFont.truetype(FACE, 14 * K)
SMALL = ImageFont.truetype(FACE, 12 * K)
CREAM, RED, INK = (232, 220, 190), (172, 34, 28), (34, 32, 34)
NAVY, OCHRE, TEAL, GREY = (32, 46, 74), (204, 148, 52), (54, 96, 92), (120, 118, 112)
W, H = 96, 136


class Pen:
    """ImageDraw ile aynı çağrılar; birimler K katına çıkar, dikdörtgenin son birimi dahildir."""
    def __init__(self, image):
        self.d = ImageDraw.Draw(image)

    def _at(self, points):
        flat = [c for p in points for c in p] if isinstance(points[0], (tuple, list)) else points
        return [c * K for c in flat]

    def _box(self, points):
        x0, y0, x1, y1 = self._at(points)
        return [min(x0, x1), min(y0, y1), max(x0, x1) + K - 1, max(y0, y1) + K - 1]

    def rectangle(self, box, fill=None, outline=None, width=1): self.d.rectangle(self._box(box), fill, outline, width * K)
    def ellipse(self, box, fill=None, outline=None, width=1): self.d.ellipse(self._box(box), fill, outline, width * K)
    def arc(self, box, a, b, fill=None, width=1): self.d.arc(self._box(box), a, b, fill, int(width * K))
    def pieslice(self, box, a, b, fill=None): self.d.pieslice(self._box(box), a, b, fill)
    def polygon(self, points, fill=None): self.d.polygon([c + K / 2 for c in self._at(points)], fill)
    def line(self, points, fill=None, width=1): self.d.line([c + K / 2 for c in self._at(points)], fill, int(width * K), "curve")

    def point(self, points, fill=None):
        for x, y in [points] if isinstance(points, tuple) else points:
            self.rectangle([x, y, x, y], fill)

    def text(self, at, words, fill, font): self.d.text((at[0] * K, at[1] * K), words, fill, font)


def sheet(size, color, mode="RGB"):
    im = Image.new(mode, (size[0] * K, size[1] * K), color)
    return im, Pen(im)


def text(d, y, words, color, font=FONT, width=W):
    for i, line in enumerate(words.split("\n")):
        fit = font
        while fit.getlength(line) > (width - 6) * K:
            fit = fit.font_variant(size=fit.size - 1)
        d.d.text((width * K / 2, (y + 8 + i * 14) * K), line, color, fit, "mm")


def rays(d, cx, cy, colors, count=24, reach=200):
    for i in range(count):
        a, b = 2 * math.pi * i / count, 2 * math.pi * (i + 1) / count
        d.polygon([(cx, cy), (cx + reach * math.cos(a), cy + reach * math.sin(a)), (cx + reach * math.cos(b), cy + reach * math.sin(b))], fill=colors[i % 2])


def aged(image, seed, strength=9):
    """Basılı kâğıt: hafif lekeler, solmuş kenar, kat izi."""
    rng = np.random.default_rng(seed)
    w, h = image.size
    px = np.asarray(image, np.float32).copy()
    blot = Image.fromarray(rng.integers(0, 255, (h // 16, w // 16), np.uint8)).resize((w, h), Image.BICUBIC)
    shade = rng.normal(0, strength * 0.35, (h, w)) + (np.asarray(blot, np.float32) / 255 - 0.5) * strength * 1.6
    fold = int(rng.integers(h // 3, 2 * h // 3))
    shade[fold:fold + K // 2] -= 9
    y, x = np.mgrid[0:h, 0:w]
    shade -= 14 * np.clip(1 - np.minimum.reduce([x, y, w - 1 - x, h - 1 - y]) / (1.5 * K), 0, 1)
    return Image.fromarray(np.clip(px + shade[..., None], 0, 255).astype(np.uint8))


def train_front(d, cx, y, s, body, stripe, dark):
    d.polygon([(cx - 20 * s, y), (cx - 22 * s, y - 34 * s), (cx - 14 * s, y - 46 * s), (cx + 14 * s, y - 46 * s), (cx + 22 * s, y - 34 * s), (cx + 20 * s, y)], fill=body)
    d.rectangle([cx - 18 * s, y - 34 * s, cx - 2 * s, y - 20 * s], fill=dark)
    d.rectangle([cx + 2 * s, y - 34 * s, cx + 18 * s, y - 20 * s], fill=dark)
    d.rectangle([cx - 21 * s, y - 16 * s, cx + 21 * s, y - 10 * s], fill=stripe)
    d.ellipse([cx - 5 * s, y - 52 * s, cx + 5 * s, y - 42 * s], fill=CREAM)


def tarife():
    im, d = sheet((W, H), RED)
    d.ellipse([14, 12, 82, 80], fill=CREAM); d.ellipse([18, 16, 78, 76], outline=INK, width=2)
    for i in range(12):
        a = math.pi * i / 6
        d.line([48 + 26 * math.sin(a), 46 - 26 * math.cos(a), 48 + 29 * math.sin(a), 46 - 29 * math.cos(a)], fill=INK, width=2)
    d.line([48, 46, 48, 24], fill=INK, width=3); d.line([48, 46, 33, 38], fill=RED, width=4)
    # Saatten çıkan raylar
    d.polygon([(44, 80), (52, 80), (74, 136), (22, 136)], fill=INK)
    for i in range(5):
        y = 86 + i * 5
        d.line([42 - i * 2.4, y, 54 + i * 2.4, y], fill=OCHRE, width=2)
    d.rectangle([0, 108, W, H], fill=INK); text(d, 107, "TARİFE\nDİSİPLİNDİR", CREAM)
    return im


def kagit():
    im, d = sheet((W, H), TEAL)
    d.polygon([(30, 14), (74, 22), (66, 84), (22, 76)], fill=CREAM)
    for i in range(6):
        d.line([34 - i, 26 + i * 7, 64 - i, 31 + i * 7], fill=GREY, width=2)
    d.rectangle([48, 66, 62, 78], fill=RED)
    d.polygon([(96, 60), (62, 66), (56, 74), (60, 86), (96, 104)], fill=(210, 164, 128))
    for i in range(3):
        d.rectangle([50 + i * 2, 70 + i * 7, 66, 75 + i * 7], fill=(196, 148, 112))
    d.polygon([(96, 56), (84, 58), (84, 104), (96, 108)], fill=NAVY)
    d.rectangle([0, 106, W, H], fill=CREAM); text(d, 105, "KÂĞIDINI\nHAZIR TUT", INK)
    return im


def goz():
    im, d = sheet((W, H), INK)
    rays(d, 48, 50, (INK, (62, 28, 28)), 28)
    d.polygon([(6, 50), (28, 30), (48, 24), (68, 30), (90, 50), (68, 70), (48, 76), (28, 70)], fill=CREAM)
    d.ellipse([28, 30, 68, 70], fill=OCHRE); d.ellipse([37, 39, 59, 61], fill=INK); d.rectangle([52, 41, 56, 45], fill=CREAM)
    text(d, 86, "UYANIK OL", RED); text(d, 102, "Tren uyumaz.\nSen de uyuma.", CREAM, SMALL)
    return im


def baraj():
    im, d = sheet((W, H), OCHRE)
    rays(d, 48, 34, (OCHRE, (224, 178, 88)), 26)
    d.ellipse([34, 14, 62, 42], fill=CREAM); d.rectangle([42, 42, 54, 50], fill=INK)
    d.line([42, 30, 46, 24, 50, 30, 54, 24], fill=RED, width=2)
    d.polygon([(0, 62), (96, 54), (96, 104), (0, 104)], fill=NAVY)
    for i in range(8):
        d.polygon([(4 + i * 12, 62 - i), (10 + i * 12, 62 - i), (12 + i * 12, 104), (2 + i * 12, 104)], fill=(70, 92, 124))
    for i in range(3):
        d.rectangle([20 + i * 24, 82, 28 + i * 24, 104], fill=CREAM)
    d.rectangle([0, 104, W, H], fill=RED); text(d, 111, "BARAJ IŞIKTIR", CREAM, SMALL)
    return im


def komur():
    im, d = sheet((W, H), CREAM)
    d.polygon([(0, 106), (24, 70), (52, 84), (78, 60), (96, 80), (96, 106)], fill=INK)
    d.line([24, 84, 66, 22], fill=(120, 74, 40), width=5)
    d.polygon([(44, 14), (62, 16), (84, 36), (80, 40), (60, 26), (46, 20)], fill=GREY)
    d.pieslice([14, 26, 50, 62], 180, 360, fill=RED); d.rectangle([10, 43, 54, 47], fill=RED); d.ellipse([28, 30, 38, 40], fill=OCHRE)
    d.rectangle([0, 104, W, H], fill=RED); text(d, 104, "KÖMÜR\nNÖBET TUTAR", CREAM)
    return im


def rapor():
    im, d = sheet((W, H), (206, 196, 168))
    d.polygon([(20, 96), (20, 44), (34, 22), (60, 20), (74, 40), (76, 58), (70, 62), (72, 72), (62, 80), (60, 96)], fill=NAVY)
    d.polygon([(16, 34), (30, 12), (64, 12), (80, 34), (80, 38), (16, 40)], fill=INK); d.rectangle([42, 18, 50, 26], fill=OCHRE)
    d.rectangle([68, 52, 76, 92], fill=(210, 164, 128)); d.rectangle([66, 78, 86, 104], fill=(196, 148, 112))
    d.rectangle([0, 100, W, H], fill=INK); text(d, 100, "SÖZ GÜMÜŞ", CREAM); text(d, 115, "RAPOR ALTIN", OCHRE)
    return im


def harita():
    im, d = sheet((W, H), CREAM)
    d.rectangle([10, 10, 86, 84], fill=(196, 206, 178)); d.rectangle([10, 10, 86, 84], outline=INK, width=2)
    d.line([16, 24, 74, 24, 80, 36, 74, 44, 22, 44, 16, 56, 22, 66, 80, 66], fill=RED, width=3)
    for x, y in ((16, 24), (52, 24), (74, 44), (30, 44), (22, 66), (58, 66)):
        d.ellipse([x - 4, y - 4, x + 4, y + 4], fill=INK); d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=CREAM)
    text(d, 88, "HARİTADA\nOLMAYAN YER", INK, SMALL); d.rectangle([0, 118, W, H], fill=RED); text(d, 119, "YOKTUR", CREAM)
    return im


def kuzey():
    im, d = sheet((W, H), RED)
    rays(d, 48, 78, (RED, (198, 62, 40)), 30)
    d.polygon([(0, 104), (0, 80), (20, 66), (40, 82), (60, 62), (80, 80), (96, 70), (96, 104)], fill=CREAM)
    train_front(d, 48, 104, 1.25, TEAL, OCHRE, INK)
    d.rectangle([0, 104, W, H], fill=INK); text(d, 104, "KUZEYE EMEK\nGÜNEYE IŞIK", CREAM)
    return im


def cay():
    im, d = sheet((W, H), NAVY)
    for i in range(3):
        for y in range(8, 34):
            x = 38 + i * 10 + 3 * math.sin(y / 4 + i)
            d.point([(x, y), (x + 1, y)], fill=GREY)
    d.polygon([(28, 38), (68, 38), (62, 86), (34, 86)], fill=(176, 84, 30)); d.rectangle([28, 36, 68, 44], fill=(206, 200, 184))
    d.rectangle([30, 62, 66, 88], fill=GREY); d.rectangle([26, 86, 70, 92], fill=OCHRE); d.arc([60, 56, 82, 82], 270, 90, fill=GREY, width=4)
    text(d, 98, "SICAK ÇAY", OCHRE); text(d, 114, "SOĞUK AKIL", CREAM)
    return im


def memur():
    im, d = sheet((W, H), (214, 170, 84))
    rays(d, 48, 44, ((214, 170, 84), (226, 192, 118)), 22)
    d.polygon([(10, 104), (16, 76), (36, 66), (60, 66), (80, 76), (86, 104)], fill=NAVY)
    d.polygon([(40, 66), (56, 66), (48, 84)], fill=CREAM); d.line([48, 72, 48, 104], fill=INK, width=2)
    d.polygon([(34, 36), (62, 36), (60, 60), (48, 70), (36, 60)], fill=(204, 156, 120)); d.rectangle([37, 44, 44, 47], fill=INK); d.rectangle([52, 44, 59, 47], fill=INK)
    d.rectangle([42, 59, 54, 61], fill=(140, 88, 66)); d.polygon([(26, 24), (70, 24), (64, 36), (32, 36)], fill=RED); d.rectangle([32, 35, 64, 40], fill=INK); d.ellipse([44, 26, 52, 34], fill=OCHRE)
    d.rectangle([0, 104, W, H], fill=RED); text(d, 104, "İYİ MEMUR\nMERAK ETMEZ", CREAM)
    return im


def person(d, x, y, s, coat, skin, hair, scarf=None):
    """Geniş omuzlu, düz çizilmiş büst. x orta, y omuz altı."""
    d.polygon([(x - 17 * s, y), (x - 14 * s, y - 20 * s), (x - 6 * s, y - 25 * s), (x + 6 * s, y - 25 * s), (x + 14 * s, y - 20 * s), (x + 17 * s, y)], fill=coat)
    d.polygon([(x - 7 * s, y - 42 * s), (x + 7 * s, y - 42 * s), (x + 6 * s, y - 30 * s), (x, y - 24 * s), (x - 6 * s, y - 30 * s)], fill=skin)
    if scarf:
        d.polygon([(x - 9 * s, y - 27 * s), (x - 10 * s, y - 40 * s), (x, y - 50 * s), (x + 10 * s, y - 40 * s), (x + 9 * s, y - 27 * s), (x + 6 * s, y - 38 * s), (x, y - 43 * s), (x - 6 * s, y - 38 * s)], fill=scarf)
    else:
        d.polygon([(x - 8 * s, y - 36 * s), (x - 8 * s, y - 45 * s), (x, y - 49 * s), (x + 8 * s, y - 45 * s), (x + 8 * s, y - 36 * s), (x + 5 * s, y - 42 * s), (x - 5 * s, y - 42 * s)], fill=hair)
    for side in (-1, 1):
        d.rectangle([x + side * 3 * s - s, y - 37 * s, x + side * 3 * s + s, y - 36 * s], fill=INK)
    d.rectangle([x - 2 * s, y - 30 * s, x + 2 * s, y - 29 * s], fill=(142, 82, 66))


def omuz():
    im, d = sheet((W, H), CREAM)
    rays(d, 48, 100, (CREAM, (222, 196, 150)), 26)
    person(d, 24, 104, 1.05, TEAL, (204, 156, 120), INK, OCHRE); person(d, 72, 104, 1.05, NAVY, (190, 140, 106), (84, 58, 40))
    person(d, 48, 104, 1.35, RED, (214, 168, 134), INK)
    d.rectangle([0, 104, W, H], fill=NAVY); text(d, 104, "OMUZ OMUZA\nAYNI RAYDA", CREAM)
    return im


def fisilti():
    im, d = sheet((W, H), (58, 40, 52))
    skin, dark = (206, 160, 126), (160, 112, 86)
    d.polygon([(0, 18), (26, 14), (34, 30), (32, 40), (42, 50), (34, 56), (36, 64), (32, 74), (16, 80), (14, 98), (0, 98)], fill=skin)
    d.polygon([(0, 6), (24, 8), (30, 20), (12, 26), (8, 50), (0, 52)], fill=INK); d.rectangle([22, 38, 29, 40], fill=INK)
    d.polygon([(34, 62), (40, 56), (40, 72)], fill=(150, 60, 50))
    d.ellipse([62, 32, 96, 84], fill=dark); d.ellipse([68, 40, 96, 76], fill=skin); d.ellipse([76, 48, 94, 66], fill=dark)
    for i in range(3):
        d.arc([38 + i * 8, 52 - i * 3, 50 + i * 8, 70 + i * 3], 300, 60, fill=OCHRE, width=2)
    d.rectangle([0, 98, W, H], fill=OCHRE); text(d, 101, "FISILTI", INK); text(d, 116, "DONDURUR", RED)
    return im


def sicak():
    im, d = sheet((W, H), (104, 132, 150)); rng = random.Random(8)
    for _ in range(46):
        x, y = rng.randrange(W), rng.randrange(100); d.rectangle([x, y, x + 1, y + 1], fill=CREAM)
    d.polygon([(14, 62), (48, 30), (82, 62)], fill=CREAM); d.rectangle([20, 60, 76, 104], fill=(116, 74, 48))
    for y in range(66, 104, 8):
        d.line([20, y, 76, y], fill=(92, 56, 38))
    d.rectangle([28, 68, 48, 88], fill=OCHRE); d.line([38, 68, 38, 88], fill=INK, width=2); d.line([28, 78, 48, 78], fill=INK, width=2)
    d.rectangle([54, 72, 68, 104], fill=RED); d.rectangle([62, 34, 70, 48], fill=INK)
    for i in range(4):
        d.ellipse([62 + i * 5, 24 - i * 6, 72 + i * 6, 32 - i * 5], fill=GREY)
    d.rectangle([0, 104, W, H], fill=INK); text(d, 104, "BİR ODUN AZ\nBİR EV ÇOK", OCHRE)
    return im


def makas():
    im, d = sheet((W, H), OCHRE)
    for x0, x1 in ((40, 20), (56, 36)):
        d.line([x0 + 16, 106, x1 + 28, 10], fill=INK, width=3)
    for i in range(11):
        y = 104 - i * 9; d.line([50 - i * 0.6, y, 78 - i * 0.6, y], fill=(130, 82, 40), width=3)
    d.line([56, 106, 48, 10], fill=INK, width=3); d.line([72, 106, 64, 10], fill=INK, width=3)
    d.rectangle([12, 60, 22, 104], fill=GREY); d.line([17, 62, 34, 26], fill=INK, width=4); d.ellipse([28, 16, 42, 30], fill=RED)
    d.rectangle([4, 96, 30, 104], fill=INK)
    d.rectangle([0, 106, W, H], fill=TEAL); text(d, 105, "TEK HAT\nTEK YÖN", CREAM)
    return im


def cocuk():
    im, d = sheet((W, H), (124, 158, 164))
    rays(d, 48, 96, ((124, 158, 164), (146, 178, 178)), 24)
    person(d, 34, 104, 1.5, RED, (218, 174, 142), (120, 78, 44))
    d.polygon([(44, 80), (66, 48), (72, 52), (56, 92)], fill=RED); d.ellipse([64, 40, 74, 52], fill=(218, 174, 142))
    d.rectangle([58, 30, 88, 42], fill=TEAL); d.rectangle([76, 20, 88, 32], fill=TEAL); d.rectangle([62, 22, 67, 31], fill=INK); d.rectangle([79, 23, 85, 28], fill=CREAM)
    for x in (60, 70, 80):
        d.ellipse([x, 38, x + 8, 46], fill=INK)
    d.rectangle([0, 104, W, H], fill=CREAM); text(d, 104, "BÜYÜYÜNCE\nMAKİNİST", RED)
    return im


def yildiz():
    im, d = sheet((W, H), NAVY); rng = random.Random(21)
    for _ in range(50):
        x, y = rng.randrange(W), rng.randrange(80); d.point((x, y), fill=CREAM)
    d.ellipse([62, 12, 80, 30], fill=CREAM); d.ellipse([57, 9, 74, 26], fill=NAVY)
    d.polygon([(0, 104), (0, 82), (30, 70), (62, 80), (96, 66), (96, 104)], fill=(196, 204, 212))
    d.polygon([(34, 104), (44, 72), (48, 72), (62, 104)], fill=INK)
    for i in range(5):
        d.line([42 - i, 78 + i * 6, 50 + i * 2, 78 + i * 6], fill=GREY)
    d.rectangle([18, 40, 21, 92], fill=INK); d.rectangle([13, 34, 26, 58], fill=INK); d.ellipse([15, 36, 24, 45], fill=(92, 30, 28)); d.ellipse([15, 47, 24, 56], fill=(108, 214, 128))
    d.rectangle([0, 104, W, H], fill=TEAL); text(d, 104, "GECE DE\nYOL AÇIK", CREAM)
    return im


def ekmek():
    im, d = sheet((W, H), (186, 74, 44))
    rays(d, 48, 60, ((186, 74, 44), (202, 98, 54)), 20)
    for side in (-1, 1):
        for i in range(8):
            x, y = 48 + side * (36 - i * 0.6), 94 - i * 10; d.ellipse([x - 4, y - 5, x + 4, y + 5], fill=OCHRE)
        d.line([48 + side * 36, 102, 48 + side * 32, 16], fill=(150, 100, 34), width=2)
    d.ellipse([20, 36, 76, 84], fill=(150, 92, 42)); d.ellipse([24, 38, 72, 76], fill=(196, 136, 70))
    for i in range(3):
        d.line([36 + i * 12, 46, 30 + i * 12, 66], fill=CREAM, width=3)
    d.rectangle([0, 104, W, H], fill=CREAM); text(d, 106, "EKMEĞİN YOLU\nTRENDEN GEÇER", INK, SMALL)
    return im


def bavul():
    im, d = sheet((W, H), (222, 206, 168))
    d.rectangle([14, 42, 82, 92], fill=(128, 78, 46)); d.rectangle([14, 42, 82, 92], outline=INK, width=2); d.arc([36, 26, 60, 54], 180, 360, fill=INK, width=4)
    for x in (26, 66):
        d.rectangle([x, 42, x + 5, 92], fill=(92, 54, 34)); d.rectangle([x - 1, 58, x + 6, 64], fill=OCHRE)
    d.ellipse([30, 46, 70, 86], outline=INK, width=4); d.ellipse([34, 50, 66, 82], fill=(196, 214, 210)); d.line([66, 82, 84, 100], fill=INK, width=6)
    d.rectangle([44, 58, 56, 76], fill=RED); d.rectangle([46, 62, 54, 64], fill=CREAM); d.rectangle([46, 67, 54, 69], fill=CREAM)
    text(d, 8, "NE TAŞIYOR?", RED); d.rectangle([0, 104, W, H], fill=NAVY); text(d, 104, "SOR.\nAÇTIR. YAZ.", CREAM)
    return im


def telsiz():
    im, d = sheet((W, H), TEAL)
    d.polygon([(44, 100), (47, 26), (50, 26), (53, 100)], fill=INK)
    for i in range(7):
        y = 36 + i * 10; w = 2 + i * 0.9; d.line([48 - w, y, 48 + w, y + 8], fill=CREAM); d.line([48 + w, y, 48 - w, y + 8], fill=CREAM)
    for i in range(4):
        r = 10 + i * 10
        d.arc([48 - r, 24 - r, 48 + r, 24 + r], 300, 60, fill=OCHRE, width=3); d.arc([48 - r, 24 - r, 48 + r, 24 + r], 120, 240, fill=OCHRE, width=3)
    d.ellipse([44, 20, 52, 28], fill=RED); d.polygon([(0, 104), (30, 92), (66, 92), (96, 104)], fill=(34, 62, 60))
    d.rectangle([0, 104, W, H], fill=RED); text(d, 104, "BAŞKENTİ\nDİNLE", CREAM)
    return im


def kar():
    im, d = sheet((W, H), (72, 96, 126)); rng = random.Random(3)
    train_front(d, 48, 92, 1.1, RED, CREAM, INK)
    d.polygon([(10, 104), (48, 66), (86, 104)], fill=GREY); d.polygon([(48, 66), (48, 104), (86, 104)], fill=(88, 88, 88))
    for side in (-1, 1):
        for i in range(9):
            x, y = 48 + side * (22 + i * 4), 88 - abs(4 - i) * -3 - rng.randint(4, 20); d.ellipse([x - 7, y - 7, x + 7, y + 7], fill=CREAM)
    d.polygon([(0, 104), (0, 88), (18, 104)], fill=CREAM); d.polygon([(96, 104), (96, 88), (78, 104)], fill=CREAM)
    d.rectangle([0, 104, W, H], fill=INK); text(d, 106, "KIŞ BEKLER\nTREN BEKLEMEZ", CREAM, SMALL)
    return im


def ihbar():
    im, d = sheet((W, H), CREAM)
    d.rectangle([10, 10, 60, 92], fill=(70, 52, 44)); d.rectangle([14, 14, 56, 92], fill=OCHRE)
    d.polygon([(24, 92), (24, 56), (30, 46), (40, 46), (46, 56), (46, 92)], fill=INK); d.ellipse([28, 28, 42, 46], fill=INK); d.rectangle([24, 30, 46, 34], fill=INK)
    d.polygon([(56, 14), (74, 6), (74, 100), (56, 92)], fill=(104, 72, 52)); d.ellipse([66, 52, 71, 58], fill=OCHRE)
    d.polygon([(24, 92), (46, 92), (72, 104), (30, 104)], fill=(120, 104, 74))
    d.rectangle([0, 104, W, H], fill=RED); text(d, 106, "KOMŞUNU TANI\nBİZE DE TANIT", CREAM, SMALL)
    return im


def maden():
    im, d = sheet((W, H), INK)
    d.polygon([(48, 34), (0, 104), (96, 104)], fill=(120, 96, 52)); d.polygon([(48, 34), (22, 104), (74, 104)], fill=(178, 142, 70))
    person(d, 48, 104, 1.6, (72, 78, 84), (190, 142, 108), INK)
    d.pieslice([32, 20, 64, 56], 180, 360, fill=OCHRE); d.rectangle([28, 37, 68, 41], fill=OCHRE); d.ellipse([43, 24, 53, 34], fill=CREAM)
    d.rectangle([0, 104, W, H], fill=OCHRE); text(d, 104, "YERİN ALTI\nYURDUN SIRTI", INK)
    return im


# --- Tablolar ---

def sky(size, top, bottom):
    im, d = sheet(size, INK)
    for y in range(size[1]):
        t = y / size[1]
        d.line([0, y, size[0], y], fill=tuple(int(a + (b - a) * t) for a, b in zip(top, bottom)))
    return im, d


def huslar():
    im, d = sky((144, 96), (96, 112, 132), (206, 176, 150)); rng = random.Random(4)
    d.ellipse([92, 44, 108, 60], fill=(232, 196, 140)); d.polygon([(0, 70), (60, 62), (144, 68), (144, 96), (0, 96)], fill=(206, 210, 216))
    for i in range(15):
        x = i * 10 + rng.randint(-3, 3); w = rng.choice((2, 3, 4)); b = 74 + rng.randint(0, 18)
        d.rectangle([x, 0, x + w, b], fill=(222, 218, 208))
        for _ in range(9):
            y = rng.randrange(0, b); d.line([x, y, x + rng.randint(1, w), y], fill=(54, 50, 50))
        d.line([x + w, b, x + w + 26, b + 5], fill=(168, 174, 188))
    return im


def gol():
    im, d = sky((144, 96), (58, 72, 104), (150, 146, 156))
    d.polygon([(0, 52), (30, 34), (58, 48), (92, 28), (126, 46), (144, 40), (144, 60), (0, 60)], fill=(92, 104, 128))
    d.rectangle([0, 58, 144, 96], fill=(176, 188, 202))
    for i, x in enumerate((14, 34, 50, 104, 122)):
        d.rectangle([x, 50, x + 12, 60], fill=(74, 56, 48)); d.polygon([(x - 2, 50), (x + 6, 42), (x + 14, 50)], fill=(224, 228, 234)); d.rectangle([x + 4, 53, x + 7, 56], fill=(244, 196, 96) if i != 3 else (40, 38, 44))
    d.polygon([(52, 96), (70, 60), (76, 60), (92, 96)], fill=(204, 212, 222)); d.ellipse([84, 70, 96, 74], fill=(60, 76, 98)); d.line([98, 58, 90, 71], fill=INK)
    d.rectangle([97, 56, 101, 68], fill=(48, 44, 48))
    return im


def viyaduk():
    im, d = sky((144, 96), (120, 132, 146), (212, 206, 196))
    d.polygon([(0, 60), (24, 18), (48, 52), (80, 12), (112, 50), (144, 24), (144, 96), (0, 96)], fill=(142, 152, 168)); d.polygon([(70, 24), (80, 12), (92, 26), (82, 30)], fill=(236, 238, 242))
    d.rectangle([0, 50, 144, 56], fill=(104, 78, 62))
    for x in range(4, 144, 22):
        d.rectangle([x, 56, x + 6, 96], fill=(116, 88, 70)); d.arc([x + 6, 56, x + 22, 78], 180, 360, fill=(104, 78, 62), width=3)
    for i in range(3):
        d.rectangle([28 + i * 28, 38, 54 + i * 28, 50], fill=(46, 88, 64)); d.rectangle([28 + i * 28, 45, 54 + i * 28, 47], fill=(204, 98, 48))
        for j in range(4):
            d.rectangle([31 + i * 28 + j * 6, 40, 34 + i * 28 + j * 6, 43], fill=(246, 206, 120))
    return im


def semaver():
    im, d = sky((144, 96), (58, 42, 38), (88, 62, 48))
    d.rectangle([0, 70, 144, 96], fill=(124, 44, 38)); d.line([0, 70, 144, 70], fill=(160, 72, 56), width=2)
    d.ellipse([54, 26, 90, 66], fill=(190, 142, 62)); d.ellipse([60, 30, 70, 56], fill=(226, 190, 110)); d.rectangle([64, 14, 80, 28], fill=(170, 124, 52)); d.rectangle([60, 64, 84, 76], fill=(150, 106, 44)); d.rectangle([88, 48, 98, 52], fill=(150, 106, 44))
    d.ellipse([18, 62, 48, 80], fill=(170, 112, 56)); d.ellipse([24, 64, 40, 70], fill=(204, 150, 84))
    d.rectangle([104, 60, 116, 78], fill=(182, 92, 40)); d.rectangle([102, 78, 118, 80], fill=(210, 206, 196)); d.ellipse([122, 70, 132, 80], fill=(196, 62, 44))
    return im


def baskan():
    im, d = sky((W, H), (74, 58, 50), (112, 86, 66))
    d.polygon([(6, 136), (12, 96), (36, 82), (60, 82), (84, 96), (90, 136)], fill=(48, 50, 56)); d.polygon([(38, 82), (58, 82), (48, 108)], fill=(222, 214, 196)); d.polygon([(45, 88), (51, 88), (50, 116), (46, 116)], fill=RED)
    d.polygon([(28, 36), (34, 24), (62, 24), (68, 36), (66, 64), (56, 82), (40, 82), (30, 64)], fill=(200, 158, 126)); d.polygon([(26, 42), (28, 18), (48, 12), (66, 16), (70, 42), (66, 30), (48, 24), (32, 28)], fill=(152, 148, 142))
    d.rectangle([34, 44, 44, 47], fill=(70, 56, 50)); d.rectangle([52, 44, 62, 47], fill=(70, 56, 50)); d.rectangle([37, 49, 41, 52], fill=INK); d.rectangle([55, 49, 59, 52], fill=INK)
    d.polygon([(46, 50), (50, 50), (53, 62), (44, 62)], fill=(178, 132, 104)); d.rectangle([38, 67, 58, 70], fill=(138, 134, 128)); d.rectangle([42, 72, 54, 73], fill=(130, 80, 66))
    d.ellipse([66, 104, 74, 112], fill=OCHRE)
    return im


def cocuk_cizimi():
    """Memurun çocuğundan: tren, ev, güneş ve el ele üç kişi. Boya kalemi."""
    im, d = sheet((144, 108), (226, 220, 202)); rng = random.Random(12)
    def scrawl(x0, y0, x1, y1, color, step=2.2):
        y = y0
        while y < y1:
            d.line([x0 + rng.uniform(-1, 1), y, x1 + rng.uniform(-1, 1), y + rng.uniform(-1.4, 1.4)], fill=color, width=1.3); y += step
    red, green, blue, brown, yellow = (186, 52, 44), (62, 116, 74), (58, 86, 150), (122, 80, 46), (214, 164, 44)
    d.arc([112, 6, 134, 28], 0, 360, fill=yellow, width=2)
    for i in range(9):
        a = 2 * math.pi * i / 9; d.line([123 + 14 * math.cos(a), 17 + 14 * math.sin(a), 123 + 20 * math.cos(a), 17 + 20 * math.sin(a)], fill=yellow, width=1.4)
    scrawl(8, 74, 78, 88, green); scrawl(14, 66, 26, 73, green)
    for x in (32, 46, 60):
        d.rectangle([x, 75, x + 7, 80], fill=(238, 204, 96))
    for x in (14, 32, 52, 68):
        d.arc([x, 85, x + 9, 94], 0, 360, fill=INK, width=1.6)
    d.line([4, 95, 140, 94], fill=INK, width=1.2)
    for i in range(3):
        d.arc([16 + i * 9, 52 - i * 9, 26 + i * 11, 62 - i * 8], 0, 360, fill=GREY, width=1.2)
    for x, tall, color in ((92, 34, blue), (106, 22, red), (120, 32, brown)):
        top = 93 - tall
        d.arc([x - 4, top - 8, x + 4, top], 0, 360, fill=INK, width=1.3); d.line([x, top, x, 82], fill=color, width=3); d.line([x, 82, x - 3, 93], fill=color, width=1.6); d.line([x, 82, x + 3, 93], fill=color, width=1.6)
    d.line([92, 72, 106, 78, 120, 72], fill=INK, width=1.2)
    return im


# --- Bavul eşyaları: 24x24 birimlik ikonlar, tek sıra ---

ITEMS = ["kazak", "corap", "ekmek", "konserve", "kitap", "termos", "fotograf", "sabun", "oyuncak", "alet", "cay", "iplik", "dosya", "vida",
         "gazete", "telsiz", "doviz", "muhur", "harita", "bildiri", "fisek", "ilac"]


def icon(name):
    im, d = sheet((24, 24), (0, 0, 0, 0), "RGBA"); r, e, p = d.rectangle, d.ellipse, d.polygon
    if name == "kazak": p([(6, 4), (18, 4), (23, 9), (20, 13), (18, 11), (18, 21), (6, 21), (6, 11), (4, 13), (1, 9)], fill=(110, 58, 62)); r([6, 13, 18, 15], fill=CREAM)
    elif name == "corap": p([(5, 3), (12, 3), (12, 14), (20, 17), (20, 21), (5, 21)], fill=GREY); r([5, 3, 12, 6], fill=RED)
    elif name == "ekmek": e([2, 7, 22, 20], fill=(176, 116, 56)); [d.line([7 + i * 4, 9, 9 + i * 4, 13], fill=(222, 178, 112), width=2) for i in range(3)]
    elif name == "konserve": r([5, 5, 19, 20], fill=GREY); r([5, 9, 19, 16], fill=OCHRE); e([5, 3, 19, 8], fill=(190, 188, 180))
    elif name == "kitap": r([4, 4, 20, 21], fill=TEAL); r([6, 18, 20, 20], fill=CREAM); r([8, 8, 16, 10], fill=OCHRE)
    elif name == "termos": r([8, 6, 16, 22], fill=(70, 88, 70)); r([9, 2, 15, 6], fill=GREY); r([8, 10, 16, 11], fill=CREAM)
    elif name == "fotograf": r([3, 4, 21, 20], fill=CREAM); r([5, 6, 19, 17], fill=(120, 104, 84)); e([7, 8, 11, 12], fill=CREAM); e([13, 9, 17, 13], fill=CREAM); r([7, 13, 17, 17], fill=(70, 60, 52))
    elif name == "sabun": r([4, 9, 20, 18], fill=(206, 214, 190)); d.text((6, 5), "TS", fill=TEAL, font=SMALL.font_variant(size=9 * K))
    elif name == "oyuncak": r([4, 10, 18, 17], fill=RED); r([13, 5, 18, 10], fill=RED); r([6, 6, 9, 10], fill=INK); [e([4 + i * 6, 15, 8 + i * 6, 20], fill=OCHRE) for i in range(3)]
    elif name == "alet": d.line([5, 19, 16, 8], fill=GREY, width=4); e([13, 2, 22, 11], fill=GREY); e([16, 3, 22, 8], fill=(0, 0, 0, 0))
    elif name == "cay": r([4, 6, 20, 20], fill=(140, 70, 40)); r([6, 10, 18, 16], fill=CREAM); d.text((9, 5), "Ç", fill=INK, font=SMALL.font_variant(size=9 * K))
    elif name == "iplik": e([3, 6, 15, 18], fill=(170, 74, 66)); d.arc([5, 8, 13, 16], 0, 300, fill=CREAM); d.line([14, 14, 22, 20], fill=(170, 74, 66)); d.line([10, 2, 20, 12], fill=GREY, width=2)
    elif name == "dosya": r([4, 3, 19, 21], fill=(196, 168, 112)); r([6, 5, 17, 19], fill=CREAM); [d.line([8, 8 + i * 3, 15, 8 + i * 3], fill=GREY) for i in range(4)]
    elif name == "vida": [(e([3 + (i % 3) * 7, 4 + i // 3 * 9, 8 + (i % 3) * 7, 9 + i // 3 * 9], fill=GREY), d.line([5 + (i % 3) * 7, 8 + i // 3 * 9, 5 + (i % 3) * 7, 12 + i // 3 * 9], fill=GREY, width=2)) for i in range(6)]
    elif name == "gazete": r([2, 5, 22, 20], fill=(224, 220, 208)); r([4, 7, 20, 10], fill=NAVY); [d.line([4, 12 + i * 2, 11, 12 + i * 2], fill=GREY) for i in range(4)]; r([13, 12, 20, 18], fill=GREY)
    elif name == "telsiz": r([3, 9, 21, 20], fill=(58, 62, 56)); d.line([18, 9, 21, 1], fill=GREY, width=1); e([5, 11, 12, 18], fill=GREY); r([14, 11, 19, 13], fill=OCHRE)
    elif name == "doviz": r([2, 7, 20, 17], fill=(120, 150, 118)); r([4, 9, 22, 19], fill=(146, 176, 140)); e([10, 11, 16, 17], fill=(88, 116, 88)); r([11, 7, 14, 19], fill=CREAM)
    elif name == "muhur": e([7, 2, 17, 10], fill=(134, 84, 46)); r([10, 9, 14, 14], fill=(110, 66, 36)); r([4, 14, 20, 18], fill=(134, 84, 46)); r([5, 18, 19, 20], fill=RED)
    elif name == "harita": p([(2, 6), (9, 3), (15, 6), (22, 3), (22, 18), (15, 21), (9, 18), (2, 21)], fill=(196, 206, 178)); d.line([4, 16, 9, 10, 15, 14, 20, 7], fill=RED, width=2)
    elif name == "bildiri": [r([3 + i * 2, 3 + i * 2, 16 + i * 2, 17 + i * 2], fill=CREAM, outline=INK) for i in range(3)]; r([9, 9, 18, 11], fill=INK); [d.line([9, 13 + i * 3, 18, 13 + i * 3], fill=GREY) for i in range(2)]
    elif name == "fisek": [(r([4 + i * 6, 9, 8 + i * 6, 20], fill=OCHRE), p([(4 + i * 6, 9), (6 + i * 6, 3), (8 + i * 6, 9)], fill=(150, 88, 58))) for i in range(3)]
    elif name == "ilac": r([7, 7, 17, 21], fill=(150, 92, 40)); r([8, 3, 16, 7], fill=CREAM); r([8, 11, 16, 17], fill=CREAM); r([11, 12, 13, 16], fill=RED); r([10, 13, 14, 15], fill=RED)
    return im


if __name__ == "__main__":
    for index, make in enumerate([tarife, kagit, goz, baraj, komur, rapor, harita, kuzey, cay, memur]):
        aged(make(), index).save("assets/posters/%s.png" % make.__name__)
    for index, make in enumerate([omuz, fisilti, sicak, makas, cocuk, yildiz, ekmek, bavul, telsiz, kar, ihbar, maden]):
        aged(make(), 10 + index).save("assets/posters/%s.png" % make.__name__)
    for index, make in enumerate([huslar, gol, viyaduk, semaver, baskan, cocuk_cizimi]):
        aged(make(), 50 + index, 5).save("assets/posters/%s.png" % make.__name__)
    strip = Image.new("RGBA", (24 * K * len(ITEMS), 24 * K), (0, 0, 0, 0))
    for index, name in enumerate(ITEMS):
        strip.paste(icon(name), (24 * K * index, 0))
    strip.save("assets/items/esyalar.png")
