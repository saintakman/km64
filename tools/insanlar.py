"""İnsanların doku atlasını (assets/people/insanlar.png) çizer: yüzler, kabanlar, kumaşlar.
Çalıştırma (proje kökünden): python3 tools/insanlar.py, ardından godot --headless --import. Gereken: python3, Pillow, numpy.
Yerleşim scripts/figure_mesh.gd ile aynı olmalı. Yüz ve kabanlar bedenin çevresine sarılır: orta sütun ön,
kenarlar sırttır ve ön yarı genişliğin %70'ini alır. Kaban ve kumaşlar gridir, rengi oyunda köşe renginden gelir."""
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

S = 4                                  # büyük çizip küçültme oranı
K = 2                                  # atlas, scripts/figure_mesh.gd ATLAS ölçüsünün kaç katı
HEAD, COAT, TILE = (128, 96), (128, 128), (64, 64)


def shade(size, base, seed, grain):
    rng = np.random.default_rng(seed)
    size = w, h = size[0] * K, size[1] * K
    noise = rng.normal(0, grain, (h, w, 1)) + np.asarray(
        Image.fromarray((rng.random((h // 8 + 1, w // 8 + 1)) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC), float)[..., None] / 255 * grain * 2 - grain
    return np.clip(np.asarray(base.resize(size, Image.LANCZOS), float) + noise, 0, 255).astype(np.uint8)


class Canvas:
    """Katmanlı çizim: her şekil ayrı bulanıklıkla boyanır. Ölçüler son dokunun pikselidir."""

    def __init__(self, size, color):
        self.size = size
        self.image = Image.new("RGB", (size[0] * S, size[1] * S), color)

    def paint(self, color, blur, amount, draw):
        mask = Image.new("L", self.image.size, 0)
        draw(Pen(ImageDraw.Draw(mask)))
        if blur:
            mask = mask.filter(ImageFilter.GaussianBlur(blur * S))
        self.image.paste(Image.new("RGB", self.image.size, color), (0, 0), mask.point(lambda v: int(v * amount)))

    def both(self, color, blur, amount, draw):
        """Aynı şekli yüzün iki yanına boyar."""
        flipped = Image.new("L", self.image.size, 0)
        draw(Pen(ImageDraw.Draw(flipped)))
        mask = ImageChops.lighter(flipped, flipped.transpose(Image.FLIP_LEFT_RIGHT))
        if blur:
            mask = mask.filter(ImageFilter.GaussianBlur(blur * S))
        self.image.paste(Image.new("RGB", self.image.size, color), (0, 0), mask.point(lambda v: int(v * amount)))


class Pen:
    def __init__(self, draw):
        self.d = draw

    def oval(self, x, y, rx, ry):
        self.d.ellipse([(x - rx) * S, (y - ry) * S, (x + rx) * S, (y + ry) * S], fill=255)

    def rect(self, x0, y0, x1, y1):
        self.d.rectangle([x0 * S, y0 * S, x1 * S, y1 * S], fill=255)

    def shape(self, *points):
        self.d.polygon([(x * S, y * S) for x, y in points], fill=255)

    def line(self, width, *points):
        self.d.line([(x * S, y * S) for x, y in points], fill=255, width=max(1, round(width * S)), joint="curve")


def mix(a, b, t):
    return tuple(int(x + (y - x) * t) for x, y in zip(a, b))


def head(seed, skin, hair, age=0.3, woman=False, iris=(70, 78, 84), beard=None, moustache=False, line=20, stubble=0.0, child=False):
    """Yüz haritası. line: saç çizgisinin yüksekliği."""
    c = Canvas(HEAD, skin)
    dark, light = mix(skin, (58, 28, 22), 0.55), mix(skin, (255, 236, 214), 0.45)
    blush = mix(skin, (190, 84, 66), 0.5)
    # Yanlar ve çene altı gölgede, alın ve elmacık kemikleri ışıkta
    c.both(dark, 7, 0.55, lambda p: p.rect(0, 0, 30, 96))
    c.paint(dark, 3, 0.75, lambda p: p.rect(0, 88, 128, 96))
    c.paint(light, 5, 0.5, lambda p: p.oval(64, 28, 16, 6))
    c.both(light, 3, 0.5, lambda p: p.oval(49, 53, 6, 4))
    c.both(blush, 4, 0.55 if woman or child else 0.35, lambda p: p.oval(47, 58, 7, 6))
    c.paint(light, 2.5, 0.4, lambda p: p.oval(64, 81, 6, 3.5))
    if stubble:
        c.paint((62, 56, 54), 4, stubble, lambda p: p.shape((36, 62), (52, 66), (64, 63), (76, 66), (92, 62), (84, 90), (44, 90)))
    # Göz çukurları ve gözler
    c.both(dark, 2.6, 0.75, lambda p: p.oval(52, 42, 8, 4.5))
    c.both(dark, 1.4, 0.35 + age * 0.5, lambda p: p.line(1.2, (46, 48.5), (52, 50), (57, 48)))
    eye = 1.25 if child else (1.1 if woman else 1.0)
    c.both((206, 198, 186), 0.3, 0.95, lambda p: p.oval(52, 43.4, 4.6, 2.1 * eye))
    c.both(iris, 0.2, 1.0, lambda p: p.oval(52.4, 43.3, 2.1, 2.1 * eye))
    c.both((18, 14, 14), 0.1, 1.0, lambda p: p.oval(52.4, 43.3, 1.0, 1.1))
    c.both((40, 24, 20), 0.35, 0.95 if woman else 0.8, lambda p: p.line(1.3 if woman else 1.1, (46.6, 43.2), (49, 41.3), (53, 40.7), (57.4, 42.6)))
    brow = mix(hair, (30, 22, 20), 0.35)
    c.both(brow, 0.6, 0.95, lambda p: p.line(1.4 if woman else 2.4, (44.5, 37.8), (50, 35.2 if woman else 36), (58.5, 37.4)))
    # Burun
    c.both(dark, 1.6, 0.55, lambda p: p.line(2.0, (59.6, 40), (60.2, 50), (58, 57)))
    c.paint(light, 1.1, 0.75, lambda p: p.line(2.6, (64, 40), (64, 56)))
    c.paint(blush, 1.6, 0.6, lambda p: p.oval(64, 57, 4.4, 2.6))
    c.both((60, 28, 24), 0.5, 0.8, lambda p: p.oval(61, 60, 1.6, 0.8))
    # Ağız
    lips = mix(skin, (150, 52, 50), 0.62 if woman else 0.35)
    c.paint(dark, 1.4, 0.4, lambda p: p.oval(64, 65, 3, 1.6))
    c.paint(lips, 0.6, 0.9, lambda p: p.shape((54.5, 69), (60, 67.2), (64, 68), (68, 67.2), (73.5, 69), (68, 72.4), (60, 72.4)))
    c.paint((66, 26, 26), 0.35, 0.9, lambda p: p.line(0.9, (54, 69.2), (60, 69.4), (64, 69), (68, 69.4), (74, 69.2)))
    c.paint(dark, 1.2, 0.5, lambda p: p.line(1.6, (59, 74.6), (69, 74.6)))
    # Yaş çizgileri
    if age > 0.15:
        c.both(dark, 0.9, age, lambda p: p.line(1.3, (57, 58), (52.5, 65), (51.5, 71)))
        c.both(dark, 0.6, age * 0.8, lambda p: p.line(0.8, (43, 44), (39, 42.5)))
        for y in (24, 28, 32):
            c.paint(dark, 0.7, age * 0.6, lambda p, y=y: p.line(0.9, (50, y + 1), (58, y), (70, y), (78, y + 1)))
    if age > 0.6:
        c.both(dark, 1.4, 0.55, lambda p: p.line(2.4, (47, 60), (45, 70), (50, 80)))
        c.both(dark, 0.6, 0.6, lambda p: p.line(0.9, (46.5, 50.6), (52, 52.4), (57, 50.4)))
    # Kulaklar
    c.both(mix(skin, blush, 0.5), 0.6, 1.0, lambda p: p.oval(20, 50, 3.4, 8))
    c.both(dark, 0.8, 0.8, lambda p: p.oval(20.6, 50, 1.4, 5))
    # Saç: tepe, şakaklar ve ense
    hair_dark = mix(hair, (12, 10, 12), 0.45)
    side = 60 if woman else 46
    def crown(p):
        p.shape((0, 0), (128, 0), (128, 74 if woman else 70), (109, 74 if woman else 70), (108, 58), (104, 38), (100, side), (95, 42), (90, line + 9), (80, line + 1), (64, line - 1), (48, line + 1),
                (38, line + 9), (33, 42), (28, side), (24, 38), (20, 58), (19, 74 if woman else 70), (0, 74 if woman else 70))
    c.paint(hair, 0.9, 1.0, crown)
    rng = np.random.default_rng(seed)
    def strands(p):
        for x in range(2, 127, 3):
            top, bend = rng.uniform(0, 4), rng.uniform(-1.5, 1.5)
            bottom = line - 3 if 34 < x < 94 else (34 if 18 < x < 110 else 68)
            p.line(0.7, (64 + (x - 64) * 0.9, top), (x + bend, bottom))
    c.paint(hair_dark, 0.35, 0.55, strands)
    c.paint(mix(hair, (255, 240, 220), 0.35), 2.5, 0.35, lambda p: p.oval(56, 9, 14, 3))
    if beard:
        c.paint(beard, 1.2, 0.95, lambda p: p.shape((30, 48), (36, 62), (50, 67), (57, 65), (71, 65), (78, 67), (92, 62), (98, 48), (92, 84), (80, 95), (48, 95), (36, 84)))
        c.paint(lips, 0.5, 0.9, lambda p: p.oval(64, 70, 7, 1.6))
        c.paint(mix(beard, (255, 255, 255), 0.25), 1.5, 0.4, lambda p: p.oval(64, 82, 9, 5))
    if moustache or beard:
        c.paint(mix(beard or hair, (20, 16, 16), 0.2), 0.5, 1.0, lambda p: p.shape((50, 68), (56, 63.6), (64, 62.6), (72, 63.6), (78, 68), (70, 67.6), (64, 66.4), (58, 67.6)))
    return shade(HEAD, c.image, seed, 5)


BROWN, BLACK, GREY, BLOND, RUST = (74, 50, 36), (38, 32, 32), (150, 146, 142), (150, 116, 74), (120, 66, 38)
# Sıra ve ten renkleri figure_mesh.gd içindeki HEADS ile aynıdır
HEADS = [
    dict(skin=(196, 152, 122), hair=BROWN, age=0.35, stubble=0.2),
    dict(skin=(200, 148, 124), hair=GREY, age=0.95, line=15, iris=(92, 108, 118)),
    dict(skin=(182, 138, 108), hair=BLACK, age=0.45, moustache=True, stubble=0.15),
    dict(skin=(188, 148, 122), hair=BLACK, age=0.6, stubble=0.42, line=17),
    dict(skin=(208, 164, 136), hair=BLOND, age=0.1, iris=(96, 116, 126)),
    dict(skin=(190, 142, 116), hair=GREY, age=0.8, beard=(142, 136, 130), line=16),
    dict(skin=(206, 162, 134), hair=BROWN, age=0.12, woman=True, iris=(84, 90, 82)),
    dict(skin=(198, 152, 126), hair=GREY, age=0.9, woman=True, iris=(92, 104, 112)),
    dict(skin=(200, 154, 128), hair=BLACK, age=0.45, woman=True, iris=(70, 58, 48)),
    dict(skin=(212, 170, 144), hair=RUST, age=0.05, woman=True, iris=(92, 112, 96)),
    dict(skin=(214, 172, 146), hair=BLOND, age=0.0, child=True),
    dict(skin=(186, 140, 112), hair=RUST, age=0.4, moustache=True, stubble=0.25),
]


def folds(c, rng, count=7, amount=0.3):
    for i in range(count):
        x = 8 + i * 112 / max(count - 1, 1) + rng.uniform(-4, 4)
        c.paint((90, 90, 92), 2.6, amount, lambda p, x=x: p.line(2.5, (x, 62), (x + rng.uniform(-3, 3), 128)))
        c.paint((250, 250, 248), 2.6, amount, lambda p, x=x: p.line(2.0, (x + 5, 66), (x + 6, 128)))


def coat(kind, seed):
    """Kaban haritası: üst kenar omuz, alt kenar etek. x = 64 düğme çizgisi."""
    rng = np.random.default_rng(seed)
    c = Canvas(COAT, (232, 232, 230))
    dark, line, light = (128, 128, 132), (60, 60, 64), (255, 255, 253)
    c.both(dark, 8, 0.5, lambda p: p.rect(12, 14, 24, 128))
    c.paint(light, 8, 0.6, lambda p: p.oval(64, 16, 40, 10))
    long_coat = kind in ("overcoat", "woman", "wool", "uniform", "tailored")
    if kind == "quilt":
        for i in range(-16, 24):
            for direction in (1, -1):
                x = i * 9
                points = ((x, 0), (x + 128 * direction * 0.75, 128)) if direction == 1 else ((x + 40, 0), (x + 40 - 96, 128))
                c.paint(line, 0.45, 0.55, lambda p, a=points: p.line(0.9, *a))
                c.paint(light, 0.8, 0.3, lambda p, a=points: p.line(1.4, (a[0][0] + 2, a[0][1]), (a[1][0] + 2, a[1][1])))
    elif kind == "padded":
        for x in range(4, 128, 8):
            c.paint(dark, 0.8, 0.8, lambda p, x=x: p.line(1.6, (x, 0), (x, 128)))
            c.paint(light, 1.2, 0.5, lambda p, x=x: p.line(2.0, (x + 4, 0), (x + 4, 128)))
    elif kind == "leather":
        for _ in range(26):
            x, y = rng.uniform(4, 124), rng.uniform(10, 120)
            c.paint(light if rng.random() < 0.5 else dark, 1.1, 0.55, lambda p, x=x, y=y: p.line(1.2, (x, y), (x + rng.uniform(-9, 9), y + rng.uniform(2, 9))))
    folds(c, rng, 8 if long_coat else 5, 0.42 if long_coat else 0.22)
    # Kolların bedene değdiği yer
    c.both(line, 3, 0.55, lambda p: p.rect(16, 8, 22, 84 if not long_coat else 60))
    waist = 60 if long_coat else 96
    double = kind in ("wool", "uniform")
    edge = 70 if double else 66
    c.paint(line, 0.4, 0.85, lambda p: p.line(1.0, (edge, 22), (edge, 128)))
    c.paint(dark, 1.4, 0.5, lambda p: p.line(2.4, (edge + 2, 24), (edge + 2, 128)))
    if kind in ("overcoat", "woman", "wool", "tailored", "leather"):
        deep = {"tailored": 46, "wool": 36, "woman": 34, "leather": 34}.get(kind, 38)
        wide = 19 if kind == "woman" else 15
        c.paint((70, 70, 74), 0.6, 0.95, lambda p: p.shape((54, 0), (74, 0), (64, deep)))
        for s in (-1, 1):
            lapel = [(64 + s * 8, 0), (64 + s * wide, 6), (64 + s * (wide + 3), 15), (64 + s * (wide - 4), 17), (64 + s * wide, 21), (64, deep + 2), (64 + s * 5, deep * 0.45)]
            c.paint(line, 0.9, 0.7, lambda p, a=lapel: p.shape(*[(x + s * 1.2, y + 1.4) for x, y in a]))
            c.paint((244, 244, 242), 0.35, 1.0, lambda p, a=lapel: p.shape(*a))
            c.paint(dark, 0.4, 0.6, lambda p, s=s: p.line(0.8, (64 + s * (wide + 3), 15), (64 + s * 9, 13)))
    else:
        for s in (-1, 1):
            collar = [(64 + s * 1, 4), (64 + s * 12, 0), (64 + s * 18, 7), (64 + s * 9, 15)]
            c.paint(line, 0.8, 0.7, lambda p, a=collar: p.shape(*[(x, y + 1.6) for x, y in a]))
            c.paint((244, 244, 242), 0.35, 1.0, lambda p, a=collar: p.shape(*a))
    # Düğmeler
    start, gap = (42, 15) if long_coat else (26, 17)
    for i in range(4 if kind == "woman" else 5):
        for x in ((58, 76) if double else (62.5,)):
            y = start + i * gap
            if y > 116:
                continue
            c.paint(line, 0.4, 0.8, lambda p, x=x, y=y: p.oval(x + 0.4, y + 0.7, 2.0, 2.0))
            c.paint((236, 226, 186) if kind == "uniform" else (58, 56, 58), 0.2, 1.0, lambda p, x=x, y=y: p.oval(x, y, 1.6, 1.6))
    # Cepler
    if kind in ("quilt", "padded", "uniform"):
        for y, h, w in ([(waist - 14, 22, 9)] + ([(36, 15, 7)] if kind == "uniform" else [])):
            c.both(line, 0.5, 0.8, lambda p, y=y, h=h, w=w: p.rect(41 - w - 1, y - 1, 41 + w + 1, y + h + 1))
            c.both((228, 228, 226), 0.4, 1.0, lambda p, y=y, h=h, w=w: p.rect(41 - w, y, 41 + w, y + h))
            c.both(line, 0.4, 0.75, lambda p, y=y, w=w: p.line(1.0, (41 - w, y + 6), (41, y + 7.5), (41 + w, y + 6)))
    else:
        c.both(line, 0.6, 0.85, lambda p: p.line(1.6, (34, waist + 14), (46, waist + 7)))
        c.both(light, 0.6, 0.5, lambda p: p.line(1.2, (34, waist + 16), (46, waist + 9)))
    if kind == "woman":
        c.paint(dark, 2.2, 0.55, lambda p: p.rect(0, waist - 3, 128, waist + 1))
        c.both(dark, 2.4, 0.45, lambda p: p.oval(50, 34, 10, 3))
    # Sırt dikişi ve etek ucu
    c.both(line, 0.5, 0.6, lambda p: p.rect(0, 6, 0.7, 128))
    c.paint(line, 0.7, 0.6, lambda p: p.rect(0, 125.5, 128, 128))
    c.paint(dark, 2, 0.45, lambda p: p.rect(0, 118, 128, 128))
    return shade(COAT, c.image, seed, 5 if kind in ("leather", "tailored") else 8)


COATS = ["quilt", "overcoat", "woman", "wool", "uniform", "leather", "padded", "tailored"]


def tile(kind, seed):
    rng = np.random.default_rng(seed)
    c = Canvas(TILE, (234, 234, 232))
    dark, line, light = (110, 110, 114), (52, 52, 56), (248, 248, 246)
    grain = 7
    if kind.startswith("sleeve") or kind == "trousers":
        c.both(dark, 5, 0.6, lambda p: p.rect(0, 0, 8, 64))
        for _ in range(7):
            y, x = rng.uniform(6, 56), rng.uniform(10, 40)
            c.paint(dark, 1.6, 0.55, lambda p: p.line(1.6, (x, y), (x + rng.uniform(8, 18), y + rng.uniform(-4, 4))))
        if kind == "sleeve_quilt":
            for i in range(-8, 14):
                c.paint(line, 0.4, 0.5, lambda p, i=i: p.line(0.9, (i * 9, 0), (i * 9 + 48, 64)))
                c.paint(line, 0.4, 0.5, lambda p, i=i: p.line(0.9, (i * 9 + 48, 0), (i * 9, 64)))
        elif kind == "sleeve_padded":
            for x in range(4, 64, 8):
                c.paint(dark, 0.7, 0.8, lambda p, x=x: p.line(1.5, (x, 0), (x, 64)))
        if kind == "trousers":
            c.paint(light, 1.6, 0.4, lambda p: p.line(1.6, (32, 0), (32, 60)))
            c.paint(line, 1.0, 0.7, lambda p: p.rect(0, 61, 64, 64))
        else:
            c.paint(line, 0.5, 0.75, lambda p: p.rect(0, 56, 64, 57))
            c.paint(line, 0.8, 0.6, lambda p: p.rect(0, 62.5, 64, 64))
    elif kind == "fur":
        for _ in range(420):
            x, y = rng.uniform(0, 64), rng.uniform(0, 64)
            ImageDraw.Draw(c.image).line([x * S, y * S, (x + rng.uniform(-2, 2)) * S, (y + 4) * S], fill=tuple([int(rng.uniform(110, 250))] * 3), width=3)
    elif kind == "knit":
        for y in range(0, 64, 4):
            c.paint(dark, 0.5, 0.7, lambda p, y=y: p.rect(0, y, 64, y + 1.2))
        for x in range(0, 64, 4):
            c.paint(dark, 0.4, 0.55, lambda p, x=x: p.rect(x, 0, x + 1, 64))
        c.paint(light, 0.6, 0.35, lambda p: p.rect(0, 50, 64, 64))
        c.paint(line, 0.7, 0.6, lambda p: p.rect(0, 49, 64, 50))
    elif kind == "hair":
        for x in range(0, 64, 2):
            c.paint(line if x % 4 else light, 0.5, 0.45, lambda p, x=x: p.line(0.9, (x, 0), (x + rng.uniform(-3, 3), 64)))
    elif kind == "scarf":
        for x in range(8, 64, 16):
            for y in range(8, 64, 16):
                c.paint(dark, 0.4, 0.75, lambda p, x=x, y=y: p.oval(x + (y % 32) / 4, y, 2.6, 2.6))
                c.paint(light, 0.3, 0.9, lambda p, x=x, y=y: p.oval(x + (y % 32) / 4, y, 1.0, 1.0))
        for _ in range(8):
            x = rng.uniform(0, 64)
            c.paint(dark, 1.8, 0.45, lambda p: p.line(2, (x, 0), (x + rng.uniform(-14, 14), 64)))
    elif kind == "suitcase":
        c.paint(line, 0.4, 0.8, lambda p: p.rect(0, 14, 64, 15.5))
        for x in (0, 57):
            c.paint(dark, 0.5, 0.9, lambda p, x=x: p.rect(x, 0, x + 7, 64))
        for x in (14, 44):
            c.paint(line, 0.4, 0.75, lambda p, x=x: p.rect(x, 0, x + 6, 64))
            c.paint((250, 236, 190), 0.3, 1.0, lambda p, x=x: p.rect(x + 0.5, 12, x + 5.5, 18))
        grain = 10
    elif kind == "shoe":
        c.paint(light, 3, 0.8, lambda p: p.oval(32, 20, 16, 6))
        c.paint(line, 0.6, 0.9, lambda p: p.rect(0, 52, 64, 64))
    elif kind == "hand":
        c = Canvas(TILE, (244, 240, 238))
        c.both((170, 130, 120), 4, 0.5, lambda p: p.rect(0, 0, 8, 64))
        for x in (20, 28, 36, 44):
            c.paint((150, 100, 88), 0.6, 0.8, lambda p, x=x: p.line(1.2, (x, 34), (x, 64)))
        c.paint((190, 140, 126), 1.4, 0.6, lambda p: p.rect(14, 31, 50, 33))
        grain = 4
    elif kind == "plain":
        c = Canvas(TILE, (236, 236, 234))
    elif kind == "book":
        c = Canvas(TILE, (238, 232, 214))
        for y in range(8, 58, 5):
            c.paint((110, 104, 96), 0.3, 0.8, lambda p, y=y: (p.line(1.2, (6, y), (27, y)), p.line(1.2, (37, y), (58, y))))
        c.paint((120, 112, 100), 1.6, 0.8, lambda p: p.rect(31, 0, 33, 64))
        grain = 3
    elif kind == "blanket":
        for y in range(0, 64, 16):
            c.paint(dark, 0.5, 0.8, lambda p, y=y: p.rect(0, y, 64, y + 5))
        for x in range(0, 64, 16):
            c.paint(dark, 0.5, 0.5, lambda p, x=x: p.rect(x, 0, x + 5, 64))
        grain = 10
    return shade(TILE, c.image, seed, grain)


TILES = ["sleeve_wool", "sleeve_quilt", "sleeve_padded", "trousers", "fur", "knit", "hair", "scarf",
         "suitcase", "shoe", "hand", "plain", "book", "blanket"]

if __name__ == "__main__":
    atlas = np.zeros(((288 + 256 + 128) * K, 512 * K, 3), np.uint8)

    def put(x, y, pixels):
        atlas[y * K:y * K + pixels.shape[0], x * K:x * K + pixels.shape[1]] = pixels
    for i, spec in enumerate(HEADS):
        put(i % 4 * 128, i // 4 * 96, head(i, **spec))
    for i, kind in enumerate(COATS):
        put(i % 4 * 128, 288 + i // 4 * 128, coat(kind, 40 + i))
    for i, kind in enumerate(TILES):
        put(i % 8 * 64, 544 + i // 8 * 64, tile(kind, 80 + i))
    Image.fromarray(atlas).save("assets/people/insanlar.png")
