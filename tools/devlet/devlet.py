"""KBİC'in resmî görselleri: bayrak, amblem, arma, başkan portresi ve duvar haritası (assets/state/*.png).
Çalıştırma (proje kökünden): python3 tools/devlet/devlet.py, ardından godot --headless --import. Gereken: python3, Pillow, numpy, scipy.
Bayrağın düzeni ve renkleri atlastaki haritadan gelir; amblem bu oyun içindir: çapraz duran yol çekici ve makas anahtarı,
yarım dişli ve sekiz köşeli birlik yıldızı. Portre ve harita kişinin atlasındaki resimdir (atlas_haritasi.png);
haritada bayrak yenilenir, yanlış km ve adlar düzeltilir. Resmî haritada Km 64 yoktur."""
import math

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy import ndimage

SOURCE = "tools/devlet/atlas_haritasi.png"
OUT = "assets/state/"
RED, CREAM, BLUE, INK = (138, 38, 28), (232, 215, 180), (44, 70, 92), (32, 28, 26)
SERIF = "assets/fonts/OldStandard-Bold.ttf"
ITALIC = "assets/fonts/OldStandard-Regular.ttf"
SIGN = "assets/fonts/Barlow-SemiBold.ttf"


def star(d, x, y, r, color, points=8, inner=0.44):
    d.polygon([(x + math.sin(math.pi * i / points) * (r if i % 2 == 0 else r * inner), y - math.cos(math.pi * i / points) * (r if i % 2 == 0 else r * inner))
               for i in range(points * 2)], fill=color)


def turned(points, angle, x, y, s):
    c, k = math.cos(angle), math.sin(angle)
    return [(x + (px * c - py * k) * s, y + (px * k + py * c) * s) for px, py in points]


def emblem(size, color=CREAM, knock=None):
    """Saydam zeminde amblem. knock: üst üste binen saplar arasındaki ince boşluğun rengi yerine saydamlık kullanılır."""
    n = size * 4
    im = Image.new("L", (n, n), 0)
    d = ImageDraw.Draw(im)
    s = n / 200
    x, y = 100 * s, 116 * s
    # Yarım dişli: altı saran, üstü açık yay
    ring, teeth = 66, 9
    d.arc([x - ring * s, y - ring * s, x + ring * s, y + ring * s], 8, 172, 255, int(11 * s))
    for i in range(teeth):
        a = math.radians(14 + 152 * i / (teeth - 1))
        d.polygon(turned([(-6.5, ring - 3), (6.5, ring - 3), (4.6, ring + 9), (-4.6, ring + 9)], a - math.pi / 2, x, y, s), fill=255)
    # Çapraz takımlar; üstteki, alttakinin çevresinde ince bir boşluk bırakır
    def tool(shapes, angle):
        for grow, value in ((3.4, 0), (0, 255)):
            layer = Image.new("L", (n, n), 0)
            q = ImageDraw.Draw(layer)
            for shape in shapes:
                q.polygon(turned(shape, angle, x, y, s), fill=255)
            if grow:
                layer = layer.filter(ImageFilter.MaxFilter(int(grow * s) // 2 * 2 + 1))
            im.paste(value, (0, 0), layer)
    # Makas anahtarı: uzun kol, ucunda açık ağız
    key = [[(-4.2, 62), (4.2, 62), (4.2, -44), (-4.2, -44)], [(-4.2, -40), (-13, -50), (-13, -70), (-5.5, -70), (-5.5, -57), (5.5, -57), (5.5, -70), (13, -70), (13, -50), (4.2, -40)]]
    # Yol çekici: uzun sap, bir yanı küt bir yanı kama
    hammer = [[(-4.2, 62), (4.2, 62), (4.2, -60), (-4.2, -60)], [(-22, -66), (7, -66), (7, -46), (-22, -46)], [(7, -66), (30, -58), (30, -53), (7, -46)]]
    tool(key, math.radians(43))
    tool(hammer, math.radians(-43))
    star(d, x, 30 * s, 21 * s, 255)
    im = im.resize((size, size), Image.LANCZOS)
    out = Image.new("RGBA", (size, size), color + (0,))
    out.putalpha(im)
    return out


def cloth(image, seed, strength=7):
    rng = np.random.default_rng(seed)
    px = np.asarray(image.convert("RGB"), np.float32)
    h, w = px.shape[:2]
    weave = rng.normal(0, strength * 0.5, (h, w)) + ndimage.zoom(rng.normal(0, 1, (h // 24 + 2, w // 24 + 2)), 24, order=1)[:h, :w] * strength * 0.45
    return Image.fromarray(np.clip(px + weave[..., None], 0, 255).astype(np.uint8))


def flag(w, seed=5):
    h = w * 2 // 3 * 19 // 20
    im = Image.new("RGB", (w, h), RED)
    d = ImageDraw.Draw(im)
    d.rectangle([0, h * 0.715, w, h], fill=CREAM)
    d.rectangle([0, h * 0.83, w, h], fill=BLUE)
    size = int(h * 0.6)
    mark = emblem(size)
    im.paste(mark, (int(w * 0.1), int(h * 0.055)), mark)
    return cloth(im, seed)


def arc_text(im, words, center, radius, middle, font, color):
    """Çembere yazı; middle: yazının ortasının açısı (derece, aşağısı 90)."""
    total = sum(font.getlength(c) for c in words)
    at = math.radians(middle) + total / radius / 2
    for c in words:
        wide = font.getlength(c)
        at -= wide / radius / 2
        tile = Image.new("L", (int(font.size * 2),) * 2, 0)
        ImageDraw.Draw(tile).text((font.size, font.size), c, 255, font, "mm")
        tile = tile.rotate(90 - math.degrees(at), Image.BICUBIC)
        x, y = center[0] + math.cos(at) * radius, center[1] + math.sin(at) * radius
        im.paste(color, (int(x - font.size), int(y - font.size)), tile)
        at -= wide / radius / 2


def arms(size):
    """Devlet arması: çam dalları arasında dişli çember, içinde kuzeye giden hat ve doğan ışık; altta şerit."""
    n = size * 2
    im = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    s = n / 400
    x, y = 200 * s, 190 * s
    # Dallar
    for side in (-1, 1):
        for i in range(17):
            a = math.radians(90 + side * (12 + i * 8.2))
            px, py = x + math.cos(a) * 164 * s, y + math.sin(a) * 164 * s
            for lean in (-0.7, 0.7):
                b = a - side * math.pi / 2 * 1.0 + lean
                tip = (px - math.cos(b) * 34 * s * -1, py + math.sin(b) * 34 * s)
                d.line([px, py, *tip], (62, 84, 66), int(6 * s))
        d.arc([x - 164 * s, y - 164 * s, x + 164 * s, y + 164 * s], *((102, 236) if side < 0 else (-56, 78)), (62, 84, 66), int(6 * s))
    # Dişli
    for i in range(24):
        a = 2 * math.pi * i / 24
        d.polygon(turned([(-11, -148), (11, -148), (14, -128), (-14, -128)], a, x, y, s), fill=(196, 158, 88))
    d.ellipse([x - 134 * s, y - 134 * s, x + 134 * s, y + 134 * s], (196, 158, 88))
    d.ellipse([x - 114 * s, y - 114 * s, x + 114 * s, y + 114 * s], RED)
    disc = Image.new("L", (n, n), 0)
    ImageDraw.Draw(disc).ellipse([x - 114 * s, y - 114 * s, x + 114 * s, y + 114 * s], fill=255)
    inside = Image.new("RGB", (n, n), RED)
    q = ImageDraw.Draw(inside)
    for i in range(18):
        a, b = math.pi * 2 * i / 18, math.pi * 2 * (i + 0.5) / 18
        q.polygon([(x, y + 34 * s), (x + math.cos(a) * 300 * s, y + 34 * s + math.sin(a) * 300 * s), (x + math.cos(b) * 300 * s, y + 34 * s + math.sin(b) * 300 * s)], fill=(158, 52, 36))
    q.rectangle([0, y + 34 * s, n, n], fill=BLUE)
    q.line([0, y + 34 * s, n, y + 34 * s], CREAM, int(5 * s))
    q.polygon([(x - 7 * s, y + 34 * s), (x + 7 * s, y + 34 * s), (x + 52 * s, y + 120 * s), (x - 52 * s, y + 120 * s)], fill=INK)
    for side in (-1, 1):
        q.line([x + side * 4 * s, y + 34 * s, x + side * 36 * s, y + 118 * s], CREAM, int(6 * s))
    for i, at in enumerate((44, 56, 72, 92)):
        wide = 9 + (at - 34) * 0.46
        q.line([x - wide * s, y + at * s, x + wide * s, y + at * s], (150, 112, 70), int((3 + i) * s))
    im.paste(inside, (0, 0), disc)
    mark = emblem(int(150 * s))
    im.paste(mark, (int(x - 75 * s), int(y - 108 * s)), mark)
    # Şerit
    d.polygon([(52 * s, 318 * s), (18 * s, 322 * s), (34 * s, 342 * s), (18 * s, 362 * s), (70 * s, 358 * s)], fill=(104, 28, 22))
    d.polygon([(348 * s, 318 * s), (382 * s, 322 * s), (366 * s, 342 * s), (382 * s, 362 * s), (330 * s, 358 * s)], fill=(104, 28, 22))
    d.rounded_rectangle([46 * s, 312 * s, 354 * s, 354 * s], 6 * s, RED, CREAM, int(3 * s))
    d.text((200 * s, 333 * s), "BİRLİKTE ÜRETİR, BİRLİKTE YAŞARIZ", CREAM, ImageFont.truetype(SIGN, int(17.5 * s)), "mm")
    return im.resize((size, size), Image.LANCZOS)


def portrait(source):
    """Atlastaki başkan portresi: büyütülür, baskı taneciği eklenir, altına ad plakası gelir."""
    face = source.crop((1349, 24, 1505, 191)).convert("L").resize((384, 411), Image.LANCZOS).filter(ImageFilter.UnsharpMask(3, 90, 2))
    px = np.asarray(face, np.float32) / 255
    rng = np.random.default_rng(1978)
    px = np.clip((px - 0.08) * 1.12 + ndimage.gaussian_filter(rng.normal(0, 0.09, px.shape), 0.8), 0, 1)[..., None]
    tone = np.array([26, 22, 20]) * (1 - px) + np.array([226, 206, 168]) * px
    im = Image.new("RGB", (384, 500), (214, 196, 158))
    im.paste(Image.fromarray(tone.astype(np.uint8)), (0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 411, 384, 414], fill=INK)
    d.text((192, 440), "YOLDAŞ PAVEL MAKAROV", INK, ImageFont.truetype(SERIF, 26), "mm")
    d.text((192, 472), "Devlet Konseyi Başkanı", INK, ImageFont.truetype(ITALIC, 22), "mm")
    return im


# --- Harita ---

def clone(px, box, shift, soft=7):
    """Kutunun üstüne yakındaki araziyi yumuşak kenarla kopyalar."""
    x0, y0, x1, y1 = box
    mask = np.zeros(px.shape[:2], np.float32)
    mask[y0:y1, x0:x1] = 1
    mask = np.clip(ndimage.gaussian_filter(ndimage.maximum_filter(mask, soft), soft / 2), 0, 1)[..., None]
    moved = np.roll(px, (-shift[1], -shift[0]), (0, 1))
    return px * (1 - mask) + moved * mask


def plate(d, x, y, name, km, size=21):
    big, small = ImageFont.truetype(SERIF, size), ImageFont.truetype(ITALIC, 17)
    wide = big.getlength(name) + 20
    d.rounded_rectangle([x - wide / 2, y - 23, x + wide / 2, y + 23], 5, (222, 196, 150), (74, 58, 42), 1)
    d.text((x, y - 9), name, INK, big, "mm")
    d.text((x, y + 12), "(km %d)" % km, INK, small, "mm")


def wall_map(source, mark):
    px = np.asarray(source.convert("RGB"), np.float32).copy()
    fixes = [((778, 302, 882, 352), (-120, 10)), ((872, 306, 1042, 366), (176, 76)), ((546, 586, 684, 634), (-150, -26)), ((676, 598, 762, 622), (110, -4)),
             ((448, 710, 556, 766), (-132, 6)), ((424, 772, 536, 822), (-124, -8)), ((462, 650, 594, 702), (-150, 24)),
             ((586, 652, 772, 694), (20, 58)), ((768, 644, 980, 694), (-30, 90)), ((604, 524, 712, 572), (-140, 30)), ((736, 542, 812, 570), (100, 28))]
    for box, shift in fixes:
        px = clone(px, box, shift)
    # Lejanttaki "Terk Edilmiş Hat" satırı kâğıda karışır: resmî haritada öyle bir hat yoktur
    for i in range(26):
        px[867 + i, 1164:1414] = px[894 + i % 3, 1164:1414]
    im = Image.fromarray(px.astype(np.uint8))
    d = ImageDraw.Draw(im)
    # Hat yeniden çizilir; duraklar gerçek yerlerinde
    way = [(510, 873), (513, 838), (526, 800), (545, 738), (574, 675), (600, 648), (662, 612), (690, 580), (720, 547), (760, 520), (786, 476), (812, 440), (840, 400), (868, 366), (891, 326), (925, 290), (959, 243), (980, 205), (1010, 161)]
    d.line(way, (226, 204, 160), 9, "curve")
    d.line(way, INK, 5, "curve")
    for x, y, r in ((510, 873, 13), (574, 675, 9), (720, 547, 9), (786, 476, 9), (840, 400, 9), (959, 243, 9), (1010, 161, 9)):
        d.ellipse([x - r, y - r, x + r, y + r], (236, 220, 184), INK, 4)
    plate(d, 508, 676, "TEMRA-2", 50)
    plate(d, 640, 547, "SEVRAK-6", 108)
    small = ImageFont.truetype(SERIF, 16)
    for x, y, name in ((536, 784, "LOMKA"), (686, 612, "ZARECHYE"), (742, 566, "UST-BELO")):
        d.text((x, y), name, INK, small, "lm")
    for x, y, old in ((1477, 829, "K"), (1477, 926, "G"), (1515, 877, "D"), (1439, 877, "B")):
        d.rectangle([x - 9, y - 10, x + 9, y + 9], fill=tuple(int(c) for c in px[935:950, 1440:1500].mean((0, 1))))
        d.text((x, y), old, INK, ImageFont.truetype(SERIF, 20), "mm")
    banner = flag(516).resize((171, 136), Image.LANCZOS)
    im.paste(banner, (27, 24))
    d.rectangle([26, 23, 198, 160], outline=INK, width=2)
    return im


def poster(kind):
    """Bayrak renginde iki afiş: birlik (1-7. günler ve sonrası), kapilar (dışa açılma)."""
    im = Image.new("RGB", (384, 544), RED if kind == "birlik" else CREAM)
    d = ImageDraw.Draw(im)
    if kind == "birlik":
        for i in range(20):
            a, b = math.tau * i / 20, math.tau * (i + 0.5) / 20
            d.polygon([(192, 190), (192 + 700 * math.cos(a), 190 + 700 * math.sin(a)), (192 + 700 * math.cos(b), 190 + 700 * math.sin(b))], fill=(156, 50, 36))
        mark = emblem(300)
        im.paste(mark, (42, 28), mark)
        d.rectangle([0, 384, 384, 400], fill=CREAM)
        d.rectangle([0, 400, 384, 544], fill=BLUE)
        lines, color = ("BİRLİKTE ÜRETİR", "BİRLİKTE YAŞARIZ"), CREAM
    else:
        d.rectangle([0, 0, 384, 400], fill=BLUE)
        d.polygon([(0, 330), (384, 270), (384, 400), (0, 400)], fill=(206, 212, 216))
        d.rectangle([86, 60, 298, 372], fill=INK)
        d.rectangle([98, 72, 286, 372], fill=(236, 196, 110))
        d.polygon([(98, 72), (168, 104), (168, 372), (98, 372)], fill=RED)
        d.polygon([(286, 72), (216, 104), (216, 372), (286, 372)], fill=RED)
        d.polygon([(186, 230), (198, 230), (262, 400), (122, 400)], fill=INK)
        for at in (250, 276, 310, 352):
            wide = 8 + (at - 230) * 0.4
            d.line([192 - wide, at, 192 + wide, at], (196, 158, 88), 6)
        star(d, 192, 36, 20, CREAM)
        lines, color = ("KAPILAR AÇIK", "GÖZLER AÇIK"), RED
    for i, line in enumerate(lines):
        size = 60
        while ImageFont.truetype(SIGN, size).getlength(line) > 350:
            size -= 1
        d.text((192, 440 + i * 56), line, color, ImageFont.truetype(SIGN, size), "mm")
    return cloth(im, len(kind), 9)


if __name__ == "__main__":
    source = Image.open(SOURCE).convert("RGB")
    flag(768).save(OUT + "bayrak.png")
    emblem(256).save(OUT + "amblem.png")
    arms(512).save(OUT + "arma.png")
    portrait(source).save("assets/posters/baskan.png")
    wall_map(source, None).save("assets/posters/atlas.png")
    for kind in ("birlik", "kapilar"):
        poster(kind).save("assets/posters/%s.png" % kind)
