"""Dokulu retro görünümün dokularını tools/kaynak/ içindeki resimlerden yapar (saintakman'ın görünüm denemesi).
Çalıştırma (proje kökünden): python3 tools/insanlar.py && python3 tools/dokulu_retro.py, ardından godot --headless --import.
Gereken: Pillow, numpy. İki çıktı:
  assets/people/insanlar.png     yüzler ve kabanlar önden çekilmiş resimden silindire sarılır, kumaşlar çizimden gelir
  assets/textures/<ad>.png       döşenebilir yüzeyler; ortalaması sabittir ki oyundaki renk boyadan gelsin"""
import numpy as np
from PIL import Image, ImageFilter

SOURCE = "tools/kaynak/"
K = 2                                  # atlasın scripts/figure_mesh.gd ATLAS ölçüsüne oranı
SURFACES = ["ahsap", "metal", "duvar", "beton", "siva", "kar", "yun"]
MEAN = 0.25                            # yüzeylerin doğrusal ortalaması; shaders/world.gdshader bunu 4 ile çarpar


def load(name):
    return np.asarray(Image.open(SOURCE + name + ".jpg").convert("RGB"), float) / 255


def linear(a):
    return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)


def display(a):
    a = np.clip(a, 0, 1)
    return np.where(a <= 0.0031308, a * 12.92, 1.055 * a ** (1 / 2.4) - 0.055)


def sample(image, x, y):
    """Çift doğrusal örnekleme; sınır dışı kenara yapışır."""
    h, w = image.shape[:2]
    x, y = np.clip(x, 0, w - 1.001), np.clip(y, 0, h - 1.001)
    x0, y0 = x.astype(int), y.astype(int)
    fx, fy = (x - x0)[..., None], (y - y0)[..., None]
    return ((image[y0, x0] * (1 - fx) + image[y0, x0 + 1] * fx) * (1 - fy)
            + (image[y0 + 1, x0] * (1 - fx) + image[y0 + 1, x0 + 1] * fx) * fy)


def grid(w, h):
    """Dokunun her pikselinin açısı (0 ön, ±pi sırt) ve yüksekliği. Ön yarı genişliğin %70'idir."""
    u = np.abs((np.arange(w) + 0.5) / w - 0.5)
    angle = np.where(u <= 0.35, u / 0.7 * np.pi, np.pi / 2 + (u - 0.35) / 0.3 * np.pi)
    return np.broadcast_to(angle * np.sign(np.arange(w) - w / 2 + 0.5), (h, w)), np.broadcast_to(((np.arange(h) + 0.5) / h)[:, None], (h, w))


def head(sheet, index):
    cell = sheet[index // 4 * 400:index // 4 * 400 + 400, index % 4 * 400:index % 4 * 400 + 400]
    background = cell[200:380, 4:30].mean((0, 1))
    solid = np.abs(cell - background).max(2) > 0.07
    # Yüzün yarı genişliği: kulaklar ve saç telleri sayılmaz
    half = np.array([max((solid[y, 200:].argmin() or 1), (solid[y, 199::-1].argmin() or 1)) for y in range(400)], float)
    half = np.clip(half, 40, 90)
    half = np.convolve(np.pad(half, 8, "edge"), np.ones(17) / 17, "valid")
    angle, v = grid(128 * K, 96 * K)
    y = np.interp(v, [0.0, 0.05, 0.45, 0.72, 0.9, 1.0], [38, 48, 186, 281, 334, 352])
    reach = half[np.clip(y, 0, 399).astype(int)] * 0.95
    front = sample(cell, 200 + np.sin(np.clip(angle, -np.pi / 2, np.pi / 2)) * reach, y)
    # Sırt: tepedeki saç, enseden aşağısı ten
    rng = np.random.default_rng(index)
    hair = sample(cell, 200 + np.sin(angle * 5) * 45, 46 + (v * 97 % 1) * 16)
    skin = cell[215:235, 145:165].mean((0, 1)) * 0.82
    nape = np.clip((v - 0.74) / 0.05, 0, 1)[..., None]
    back = hair * (1 - nape) + skin * nape
    t = np.clip((np.abs(angle) - 1.28) / 0.3, 0, 1)[..., None]
    out = front * (1 - t) + back * t
    return np.clip(out + rng.normal(0, 0.012, out.shape[:2])[..., None], 0, 1), skin / 0.82, cell[46:62, 170:230].mean((0, 1))


LONG = [1, 2, 3, 4, 7]                 # overcoat, woman, wool, uniform, tailored


def coat(sheet, index, wool):
    cell = sheet[index // 4 * 450 + 3:index // 4 * 450 + 445, index % 4 * 400 + 3:index % 4 * 400 + 397]
    grey = cell.mean(2, keepdims=True)
    angle, v = grid(128 * K, 128 * K)
    long = index in LONG
    # Resim kalçada biter. Uzun kabanda altı, kalça satırlarının kumaşıyla uzar
    y = np.interp(v, [0, 0.6, 1.0], [2, 425, 438]) if long else v * 436
    folded = np.where(np.abs(angle) > np.pi / 2, np.sign(angle) * (np.pi - np.abs(angle)) * 0.45 + np.sign(angle) * 0.85, angle)
    out = sample(grey, 197 + np.sin(folded) * 98, y)[..., 0]
    middle = np.median(grey[150:420, 90:300])
    out = 0.74 * (out / middle) ** 0.85
    if long:
        t = np.clip((v - 0.58) / 0.06, 0, 1)
        weave = np.tile(wool, (2, 2))[:128 * K, :128 * K]
        folds = 1 + 0.12 * np.sin(angle * 7 + np.sin(angle * 3) * 2) * np.clip((v - 0.5) * 3, 0, 1)
        plain = np.asarray(Image.fromarray((np.clip(out[int(0.6 * 128 * K):], 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2)), float).mean(0)[None] / 255
        out = out * (1 - t) + plain * weave ** 1.3 * t
        out = out * folds
    # Kol altları ve etek ucu gölgede
    out *= 1 - 0.3 * np.exp(-((np.abs(angle) - 1.5) / 0.28) ** 2) * (v < 0.62)
    out *= 1 - 0.25 * np.clip((v - 0.93) / 0.07, 0, 1)
    return np.repeat(np.clip(out, 0, 1)[..., None], 3, 2)


def seamless(a, margin=48):
    """Kenarları karşı kenarla eriterek döşenebilir yapar."""
    for axis in (0, 1):
        a = np.moveaxis(a, axis, 0)
        n = len(a) - margin
        t = (np.arange(margin) / margin)[:, None, None]
        body = a[:n].copy()
        body[:margin] = a[:margin] * t + a[n:] * (1 - t)
        a = np.moveaxis(body, 0, axis)
    return a


def surface(name, size=256):
    a = seamless(load(name))
    a = np.asarray(Image.fromarray((a * 255).astype(np.uint8)).resize((size, size), Image.LANCZOS), float) / 255
    a = linear(a)
    light = a.mean(2, keepdims=True)
    # Kendi rengi yarıya iner: ton boyadan, pas ve kir resimden gelir
    chroma = a / a.mean((0, 1)) * light.mean()
    a = light * 0.45 + chroma * 0.55
    # Büyük lekeler azalır, döşeme tekrarı göze batmaz
    blur = np.asarray(Image.fromarray((np.clip(np.tile(a.mean(2), (3, 3)), 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(40)), float)[size:2 * size, size:2 * size, None] / 255
    a = a / (blur * 0.6 + a.mean() * 0.4)
    return display(a / a.mean() * MEAN)


if __name__ == "__main__":
    for name in SURFACES:
        Image.fromarray((surface(name) * 255).astype(np.uint8)).save("assets/textures/%s.png" % name)
    Image.fromarray((seamless(load("ahsap")) * 255).astype(np.uint8)).resize((512, 512), Image.LANCZOS).save("assets/textures/masa.png")   # masanın tablası kendi rengiyle
    wool = np.asarray(Image.fromarray((load("yun") * 255).astype(np.uint8)).convert("L").resize((64 * K, 64 * K), Image.LANCZOS), float)
    wool = wool / wool.mean()
    atlas = Image.open("assets/people/insanlar.png").convert("RGB")
    assert atlas.size == (512 * K, 672 * K), "önce tools/insanlar.py çalıştırılmalı"
    atlas = np.asarray(atlas, float) / 255
    faces, coats = load("yuzler"), load("kabanlar")
    for i in range(12):
        x, y = i % 4 * 128 * K, i // 4 * 96 * K
        pixels, skin, hair = head(faces, i)
        atlas[y:y + 96 * K, x:x + 128 * K] = pixels
        print("[Color8(%d, %d, %d), Color8(%d, %d, %d)]," % (*(skin * 255).astype(int), *(hair * 255).astype(int)))
    for i in range(8):
        x, y = i % 4 * 128 * K, (288 + i // 4 * 128) * K
        atlas[y:y + 128 * K, x:x + 128 * K] = coat(coats, i, wool)
    # Yünlü kol, pantolon ve atkı gerçek kumaşın dokusunu alır
    for i in (0, 1, 2, 3, 5, 7, 13):
        x, y = i % 8 * 64 * K, (544 + i // 8 * 64) * K
        atlas[y:y + 64 * K, x:x + 64 * K] *= wool[..., None] ** 1.4
    Image.fromarray((np.clip(atlas, 0, 1) * 255).astype(np.uint8)).save("assets/people/insanlar.png")
