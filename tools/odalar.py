"""Üst kat pencerelerinin arkasındaki oda resimlerini çizer: assets/odalar/odalar.jpg (4 x 4 oda).
Çalıştır: python tools/odalar.py"""
import os
import random

from PIL import Image, ImageDraw, ImageFilter

ROOM = 256
SMALL = 128
GRID = 4
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "odalar", "odalar.jpg")
WALLS = [(176, 150, 108), (128, 146, 118), (150, 118, 100), (120, 136, 150), (188, 170, 134), (146, 132, 140)]
WOOD = [(96, 62, 38), (74, 48, 32), (120, 82, 50)]


def shade(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in c)


def wallpaper(d, rng, wall):
    kind = rng.randrange(4)
    for x in range(0, SMALL, 8):
        if kind == 0:
            d.rectangle([x, 0, x + 3, 96], fill=shade(wall, 0.92))
        elif kind == 1:
            for y in range((x // 8 % 2) * 5, 96, 10):
                d.point([(x + 3, y), (x + 4, y + 1), (x + 2, y + 1), (x + 3, y + 2)], fill=shade(wall, 0.76))
        elif kind == 2:
            d.line([x, 0, x, 96], fill=shade(wall, 0.86))
    if kind == 3:      # yağlıboya yarım duvar
        d.rectangle([0, 58, SMALL, 96], fill=shade((96, 122, 112), 0.9))
        d.line([0, 58, SMALL, 58], fill=(60, 70, 66))


def lamp(d, x, color):
    d.line([x, 0, x, 16], fill=(40, 32, 26))
    d.polygon([(x - 11, 26), (x + 11, 26), (x + 5, 15), (x - 5, 15)], fill=color)
    d.rectangle([x - 6, 26, x + 6, 28], fill=(255, 244, 206))


def books(d, rng, x, y, w, h):
    wood = rng.choice(WOOD)
    d.rectangle([x, y, x + w, y + h], fill=shade(wood, 0.6))
    for shelf in range(y + 3, y + h - 8, 14):
        at = x + 3
        while at < x + w - 4:
            wide = rng.randint(2, 4)
            if rng.random() < 0.86:
                d.rectangle([at, shelf + rng.randint(0, 3), at + wide - 1, shelf + 11], fill=rng.choice([(142, 48, 40), (52, 74, 98), (92, 98, 58), (170, 146, 96), (70, 50, 44)]))
            at += wide
        d.rectangle([x, shelf + 11, x + w, shelf + 13], fill=wood)


def cupboard(d, rng, x, y, w, h):
    wood = rng.choice(WOOD)
    d.rectangle([x, y, x + w, y + h], fill=wood)
    d.rectangle([x, y, x + w, y + 2], fill=shade(wood, 1.35))
    for i in range(2):
        a = x + 3 + i * w // 2
        d.rectangle([a, y + 6, a + w // 2 - 6, y + h - 4], outline=shade(wood, 0.62))
    d.point([(x + w // 2 - 3, y + h // 2), (x + w // 2 + 3, y + h // 2)], fill=(210, 180, 110))
    if rng.random() < 0.7:
        d.rectangle([x + 6, y - 9, x + 11, y], fill=(150, 170, 160))
        d.ellipse([x + w - 16, y - 10, x + w - 6, y], fill=(176, 92, 62))


def table(d, rng, x):
    wood = rng.choice(WOOD)
    cloth = rng.choice([(196, 188, 170), (150, 60, 52), (92, 116, 128)])
    d.rectangle([x, 84, x + 46, 88], fill=cloth)
    for i in range(0, 46, 6):
        d.rectangle([x + i, 88, x + i + 2, 91], fill=shade(cloth, 0.75))
    for leg in (x + 4, x + 40):
        d.rectangle([leg, 90, leg + 3, 116], fill=wood)
    d.rectangle([x + 16, 76, x + 22, 84], fill=(188, 186, 176))
    d.ellipse([x + 28, 80, x + 38, 85], fill=(214, 208, 190))


def sofa(d, rng, x):
    c = rng.choice([(118, 52, 44), (78, 92, 66), (92, 76, 98)])
    d.rectangle([x, 78, x + 58, 98], fill=c)
    d.rectangle([x - 4, 88, x + 62, 112], fill=shade(c, 0.8))
    d.rectangle([x + 28, 80, x + 29, 98], fill=shade(c, 0.6))
    d.rectangle([x + 6, 84, x + 18, 94], fill=(190, 166, 110))


def rug_on_wall(d, rng, x, y):
    d.rectangle([x, y, x + 50, y + 30], fill=(122, 38, 34))
    d.rectangle([x + 3, y + 3, x + 47, y + 27], outline=(198, 162, 96))
    for i in range(3):
        cx = x + 11 + i * 14
        d.polygon([(cx, y + 7), (cx + 6, y + 15), (cx, y + 23), (cx - 6, y + 15)], fill=(206, 170, 104))
        d.point((cx, y + 15), fill=(40, 40, 70))


def frame(d, x, y, w, h, fill):
    d.rectangle([x - 2, y - 2, x + w + 2, y + h + 2], fill=(84, 58, 34))
    d.rectangle([x, y, x + w, y + h], fill=fill)
    d.polygon([(x, y + h), (x + w // 2, y + h // 2), (x + w, y + h)], fill=shade(fill, 0.7))


def bed(d, rng, x):
    d.rectangle([x, 70, x + 4, 112], fill=(110, 112, 114))
    d.rectangle([x + 4, 90, x + 66, 106], fill=rng.choice([(126, 60, 54), (92, 108, 132)]))
    d.rectangle([x + 5, 84, x + 22, 92], fill=(214, 210, 198))


def stove(d, x):
    d.rectangle([x, 74, x + 26, 114], fill=(204, 200, 188))
    d.rectangle([x + 4, 90, x + 22, 106], fill=(60, 58, 56))
    d.rectangle([x + 7, 66, x + 19, 74], fill=(150, 62, 44))
    d.rectangle([x + 2, 72, x + 24, 74], fill=(50, 50, 50))


def tv(d, x):
    d.rectangle([x, 74, x + 30, 96], fill=(70, 46, 30))
    d.rectangle([x + 3, 77, x + 22, 93], fill=(176, 206, 224))
    d.rectangle([x + 6, 96, x + 24, 112], fill=(60, 42, 30))


def plant(d, rng, x):
    d.polygon([(x, 112), (x + 12, 112), (x + 14, 100), (x - 2, 100)], fill=(150, 82, 56))
    for i in range(12):
        d.line([x + 6, 100, x + 6 + rng.randint(-12, 12), rng.randint(70, 94)], fill=rng.choice([(58, 88, 52), (78, 108, 60)]), width=2)


def draw(index):
    rng = random.Random(6400 + index)
    wall = WALLS[index % len(WALLS)]
    image = Image.new("RGB", (SMALL, SMALL), wall)
    d = ImageDraw.Draw(image)
    wallpaper(d, rng, wall)
    floor = shade(rng.choice(WOOD), 0.9)
    d.rectangle([0, 110, SMALL, SMALL], fill=floor)
    for x in range(-40, SMALL + 40, 12):
        d.line([x, SMALL, 64 + (x - 64) * 0.8, 110], fill=shade(floor, 0.7))
    d.rectangle([0, 107, SMALL, 110], fill=shade(wall, 0.55))
    left, right = [(cupboard, (6, 66, 34, 46)), (books, (4, 40, 36, 72))][index % 2], index // 2 % 4
    left[0](d, rng, *left[1])
    if right == 0:
        sofa(d, rng, 58)
        rug_on_wall(d, rng, 62, 36)
    elif right == 1:
        table(d, rng, 58)
        frame(d, 74, 40, 22, 16, (126, 146, 150))
        stove(d, 106) if index % 3 else plant(d, rng, 110)
    elif right == 2:
        bed(d, rng, 54)
        frame(d, 72, 42, 14, 18, (172, 150, 116))
        frame(d, 96, 46, 12, 12, (110, 120, 92))
    else:
        tv(d, 62)
        plant(d, rng, 106)
        frame(d, 66, 42, 18, 14, (150, 126, 90))
    lamp(d, 60 + rng.randint(-8, 8), rng.choice([(206, 116, 60), (212, 186, 120), (120, 150, 120)]))
    # Lambanın ışığı ortada, köşeler ve tavan altı karanlık
    light = Image.new("L", (SMALL, SMALL), 70)
    ImageDraw.Draw(light).ellipse([4, -6, SMALL - 4, 122], fill=255)
    light = light.filter(ImageFilter.GaussianBlur(20))
    image = Image.composite(image, Image.new("RGB", image.size, (18, 13, 12)), light)
    noise = Image.effect_noise(image.size, 14).convert("RGB")
    image = Image.blend(image, noise, 0.06)
    return image.resize((ROOM, ROOM), Image.NEAREST)


random.seed(64)
sheet = Image.new("RGB", (ROOM * GRID, ROOM * GRID))
for i in range(GRID * GRID):
    sheet.paste(draw(i), (i % GRID * ROOM, i // GRID * ROOM))
os.makedirs(os.path.dirname(OUT), exist_ok=True)
sheet.save(OUT, quality=88)
