"""Gar parçalarının dokuları: hepsi burada kodla boyanır, dışarıdan fotoğraf yoktur. Her biri kendi içinde döşenir.

    python dokular.py <çıktı klasörü>     -> 00_tahta.png ... (512x512)"""
import os, sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, gaussian_filter1d, map_coordinates

S = 512
LAYERS = ["tahta", "boyali_tahta", "demir", "siva", "tugla", "deri", "bavul_yesil", "kareli", "cuval", "kar", "pas", "emaye", "peron", "sandik", "kagit", "cinko",
	"kutuk", "beton", "komur", "tas", "igne", "huskabugu"]
rng = np.random.default_rng(64)


def noise(scale, seed=None, stretch=(1, 1)):
	"""Döşenen yumuşak gürültü, 0-1."""
	r = np.random.default_rng(seed) if seed is not None else rng
	a = gaussian_filter(r.standard_normal((S, S)), (scale * stretch[0], scale * stretch[1]), mode="wrap")
	lo, hi = np.percentile(a, [1, 99])
	return np.clip((a - lo) / (hi - lo), 0, 1)


def cloud(scale):
	return noise(scale) * 0.55 + noise(scale / 3) * 0.3 + noise(scale / 9) * 0.15


def rgb(c):
	return np.array(c, float)[None, None] / 255


def blend(a, b, m):
	return a + (b - a) * np.clip(m, 0, 1)[..., None]


def full(c):
	return np.ones((S, S, 3)) * rgb(c)


def light(height, strength):
	"""Yükseklikten sol üst ışık."""
	gy, gx = np.gradient(np.pad(height, 1, mode="wrap"))
	return 1 - (gx + gy)[1:-1, 1:-1] * strength


def planks(count, base, dark, gap=3, paint=None, wear=0.0):
	"""Dikey tahtalar."""
	y, x = np.mgrid[0:S, 0:S]
	w = S / count
	n = (x / w).astype(int)
	edge = np.minimum(x % w, w - x % w)
	shade = rng.uniform(0.78, 1.12, count)[n]
	warp = noise(24, stretch=(4, 1)) * 26
	rings = np.sin((x + warp) * 0.42 + rng.uniform(0, 9, count)[n] + noise(60, stretch=(3, 1)) * 20)
	fibre = noise(1.0, stretch=(26, 1))
	c = blend(full(base), full(dark), 0.25 + 0.3 * rings * 0.5 + 0.45 * (fibre - 0.35))
	for _ in range(count):
		kx, ky, r = rng.integers(0, S), rng.integers(0, S), rng.uniform(4, 8)
		d = np.hypot((x - kx + S / 2) % S - S / 2, ((y - ky + S / 2) % S - S / 2) * 0.6)
		c = blend(c, full(dark) * 0.6, np.exp(-(d / r) ** 2))
	c *= shade[..., None]
	if paint is not None:
		chip = cloud(14) + 0.25 * fibre
		p = full(paint) * (0.82 + 0.3 * noise(1.2, stretch=(18, 1)))[..., None] * (0.9 + 0.1 * shade[..., None])
		c = blend(p, c, (chip - (1.02 - wear)) * 14)
	c *= np.clip(0.25 + edge / gap, 0.25, 1)[..., None]
	for k in range(count):
		for ny in (30, 286):
			d = np.hypot(x - (k + 0.5) * w, y - ny)
			c = blend(c, full((52, 44, 40)), np.clip(3.2 - d, 0, 1))
	return c


def metal(base, rust, amount, rough=0.12):
	c = full(base) * (1 - rough + 2 * rough * cloud(20))[..., None] * (0.94 + 0.12 * noise(0.8))[..., None]
	m = cloud(26) + 0.25 * noise(2)
	c = blend(c, full(rust) * (0.6 + 0.7 * noise(3))[..., None], (m - (1.05 - amount)) * 7)
	return c


def plaster():
	c = full((148, 132, 104)) * (0.86 + 0.24 * cloud(60))[..., None] * (0.95 + 0.1 * noise(0.9))[..., None]
	c = blend(c, full((116, 104, 86)), noise(5, stretch=(18, 1)) ** 3 * 0.7)          # akıntı
	hole = cloud(34)
	peel = np.clip((hole - 0.71) * 26, 0, 1)
	under = bricks(False)
	c = blend(c, under * 0.85, peel)
	rim = np.clip(1 - np.abs(hole - 0.71) * 60, 0, 1)
	c = blend(c, full((176, 164, 140)), rim * 0.55)
	crack = np.abs(noise(22) - 0.5)
	return blend(c, full((78, 70, 60)), np.clip(1 - crack * 160, 0, 1) * (noise(50) > 0.6) * 0.7)


def bricks(snowy=True):
	y, x = np.mgrid[0:S, 0:S]
	rows, cols = 16, 8
	r = (y * rows // S)
	sx = (x + (r % 2) * S // cols // 2) % S
	k = sx * cols // S
	tone = rng.uniform(0.7, 1.15, (rows, cols))[r, k]
	hue = rng.uniform(0, 1, (rows, cols))[r, k]
	ey = np.minimum(y % (S // rows), S // rows - 1 - y % (S // rows))
	ex = np.minimum(sx % (S // cols), S // cols - 1 - sx % (S // cols))
	c = blend(full((126, 64, 46)), full((104, 72, 60)), hue) * tone[..., None] * (0.75 + 0.45 * noise(2.2))[..., None]
	joint = np.clip(2.6 - np.minimum(ey, ex) + (noise(2) - 0.5) * 1.5, 0, 1)
	c = blend(c, full((112, 104, 94)) * (0.8 + 0.3 * noise(1))[..., None], joint)
	if snowy:
		c = blend(c, full((214, 220, 230)), np.clip((noise(9) - 0.72) * 5, 0, 0.7) * np.clip(4 - ey, 0, 1))
		c = c * (0.75 + 0.3 * cloud(50))[..., None]
	return c


def leather(base, dark, grain=True):
	c = full(base) * (0.75 + 0.4 * cloud(40))[..., None]
	cell = noise(2.2)
	if grain:
		c *= light(cell, 1.4)[..., None]
	c = blend(c, full(dark), np.clip((noise(8) - 0.75) * 3, 0, 0.8))
	scratch = noise(0.7, stretch=(1, 22)) * noise(30)
	return blend(c, full(base) * 1.5, np.clip((scratch - 0.62) * 6, 0, 0.45))


def cloth(kind):
	y, x = np.mgrid[0:S, 0:S]
	weave = 0.86 + 0.14 * (np.sin(x * np.pi / 2) * np.sin(y * np.pi / 2)) + 0.08 * (noise(1) - 0.5)
	if kind == "kareli":
		a, b = (x // 32) % 2, (y // 32) % 2
		c = np.where((a + b == 2)[..., None], full((52, 82, 146)), np.where((a + b == 1)[..., None], full((126, 148, 190)), full((206, 206, 198))))
	else:
		c = full((150, 124, 84)) * (0.8 + 0.35 * cloud(30))[..., None]
		weave = 0.8 + 0.12 * np.sin(x * np.pi / 4) + 0.12 * np.sin(y * np.pi / 4) + 0.1 * (noise(1.2) - 0.5)
	fold = light(noise(26), 6.0)
	return c * weave[..., None] * fold[..., None]


def snow():
	h = noise(30) * 9 + noise(8) * 2.4 + noise(2) * 0.6
	c = full((196, 206, 224)) * np.clip(light(h, 0.32), 0.7, 1.18)[..., None]
	return c * (0.97 + 0.06 * noise(0.6))[..., None]


def footprints(h, count, seed):
	"""Yüksekliğe ayak izi basar: taban ve topuk."""
	r = np.random.default_rng(seed)
	y, x = np.mgrid[0:S, 0:S]
	press = np.zeros((S, S))
	for _ in range(count):
		px, py, a = r.uniform(0, S), r.uniform(0, S), r.choice([0, np.pi]) + r.normal(0, 0.35)
		for step in range(5):
			side = (-1) ** step * 11
			cx = px + np.cos(a) * side + np.sin(a) * step * 62
			cy = py - np.sin(a) * side + np.cos(a) * step * 62
			dx, dy = (x - cx + S / 2) % S - S / 2, (y - cy + S / 2) % S - S / 2
			u, v = dx * np.cos(a) - dy * np.sin(a), dx * np.sin(a) + dy * np.cos(a)
			sole = np.hypot(u / 7.5, (v - 7) / 13) < 1
			heel = np.hypot(u / 6, (v + 13) / 7) < 1
			press = np.maximum(press, (sole | heel) * r.uniform(0.6, 1))
	return gaussian_filter(press, 1.0, mode="wrap")


def platform():
	"""Peron: ıslak beton, çiğnenmiş kar, ayak izleri. Döşeme taşları alttan görünür."""
	y, x = np.mgrid[0:S, 0:S]
	c = full((92, 92, 96)) * (0.75 + 0.4 * cloud(24))[..., None] * (0.92 + 0.16 * noise(0.9))[..., None]
	joint = np.minimum(np.minimum(x % 128, 128 - x % 128), np.minimum(y % 128, 128 - y % 128))
	c = blend(c, full((40, 40, 44)), np.clip(2.2 - joint, 0, 1))
	press = footprints(None, 22, 3)
	cover = cloud(46) * 0.75 + noise(6) * 0.25 - press * 0.42
	depth = np.clip((cover - 0.34) * 5.5, 0, 1)
	h = depth * 5 + noise(5) * 1.4 - press * 4
	s = full((176, 184, 198)) * np.clip(light(gaussian_filter(h, 0.8, mode="wrap"), 0.12), 0.62, 1.2)[..., None]
	slush = blend(c * 0.62, full((112, 114, 122)), noise(3) * 0.6)
	c = blend(c, slush, np.clip((cover - 0.2) * 5, 0, 1))
	return blend(c, s, depth * 0.94)


def crate():
	c = planks(5, (156, 122, 78), (92, 66, 40))
	y, x = np.mgrid[0:S, 0:S]
	return c * (0.85 + 0.2 * cloud(40))[..., None]


def paper():
	c = full((190, 176, 142)) * (0.8 + 0.28 * cloud(50))[..., None]
	y, x = np.mgrid[0:S, 0:S]
	text = ((y % 16) < 6) & (noise(2.2, stretch=(0.4, 1.6)) > 0.36) & (x % 128 > 10)
	c = blend(c, full((62, 56, 52)), text * 0.7)
	return blend(c, full((96, 38, 30)), ((y % 256) < 34) * 0.85)


def zinc():
	x = np.mgrid[0:S, 0:S][1]
	wave = np.cos(x * 2 * np.pi / 64)
	c = metal((104, 110, 114), (104, 62, 40), 0.22)
	return c * (0.82 + 0.25 * wave)[..., None]


def logs():
	"""Yatay kütükler, aralarında kıtık. Sekiz sıra."""
	y, x = np.mgrid[0:S, 0:S]
	h = S / 8
	k = (y / h).astype(int)
	at = (y % h) / h * 2 - 1
	fibre = noise(1.1, stretch=(1, 30))
	c = blend(full((104, 74, 50)), full((54, 38, 28)), 0.2 + 0.6 * fibre + 0.25 * (cloud(40) - 0.5))
	c = blend(c, full((116, 112, 106)), np.clip((noise(6, stretch=(1, 9)) - 0.6) * 2, 0, 0.5))
	c = c * rng.uniform(0.78, 1.12, 8)[k][..., None] * (0.35 + 0.75 * np.sqrt(np.clip(1 - at ** 2, 0, 1)) * (1.05 - 0.22 * at))[..., None]
	crack = np.abs(noise(9, stretch=(1, 9)) - 0.5)
	c = blend(c, full((30, 22, 18)), np.clip(1 - crack * 60, 0, 1) * (noise(30) > 0.55) * 0.7)
	c = blend(c, full((86, 80, 66)), np.clip((np.abs(at) - 0.93) * 20, 0, 0.8))
	return blend(c, full((206, 212, 224)), np.clip((noise(10, stretch=(1, 3)) - 0.74) * 5, 0, 0.8) * (at < -0.55))


def concrete():
	"""Kalıp izli dökme beton: ek yerleri, delikler, su akıntısı, pas."""
	y, x = np.mgrid[0:S, 0:S]
	c = full((120, 122, 122)) * (0.72 + 0.4 * cloud(50))[..., None] * (0.93 + 0.13 * noise(0.8))[..., None]
	c = c * (0.94 + 0.08 * rng.uniform(0, 1, 8)[(y // 64) % 8])[..., None]
	c = blend(c, full((66, 66, 68)), noise(6, stretch=(22, 1)) ** 3 * 0.75)
	joint = np.minimum(np.minimum(x % 256, 256 - x % 256), np.minimum(y % 256, 256 - y % 256))
	c = blend(c, full((44, 45, 48)), np.clip(2.6 - joint, 0, 1))
	for i in (64, 192):
		for j in (64, 192):
			c = blend(c, full((40, 40, 42)), np.clip(4.5 - np.hypot(x % 256 - i, y % 256 - j), 0, 1))
	c = blend(c, full((112, 68, 42)), np.clip((noise(8, stretch=(14, 1)) - 0.8) * 5, 0, 0.6))
	crack = np.abs(noise(26) - 0.5)
	return blend(c, full((48, 48, 50)), np.clip(1 - crack * 150, 0, 1) * (noise(50) > 0.6) * 0.8)


def cells(count, seed):
	"""Döşenen taş hücreleri: (kenara uzaklık, hücre sırası)."""
	r = np.random.default_rng(seed)
	from scipy.spatial import cKDTree
	pts = r.uniform(0, S, (count, 2))
	every = np.concatenate([pts + (i * S, j * S) for i in (-1, 0, 1) for j in (-1, 0, 1)])
	y, x = np.mgrid[0:S, 0:S]
	d, k = cKDTree(every).query(np.stack([x.ravel() + 6 * (noise(8) - 0.5).ravel(), y.ravel()], 1), k=2)
	return (d[:, 1] - d[:, 0]).reshape(S, S), (k[:, 0] % count).reshape(S, S)


def stones():
	edge, k = cells(70, 5)
	tone = rng.uniform(0.62, 1.2, 70)[k]
	c = blend(full((116, 114, 108)), full((112, 98, 82)), rng.uniform(0, 1, 70)[k]) * tone[..., None] * (0.72 + 0.5 * noise(4))[..., None]
	c = c * np.clip(light(gaussian_filter(np.clip(edge, 0, 16), 2, mode="wrap"), 0.16), 0.6, 1.35)[..., None]
	c = blend(c, full((58, 56, 54)), np.clip((5 - edge) / 4, 0, 1))
	return blend(c, full((204, 210, 222)), np.clip((noise(9) - 0.74) * 5, 0, 0.7))


def coal():
	edge, k = cells(420, 6)
	c = full((34, 34, 38)) * rng.uniform(0.5, 1.7, 420)[k][..., None] * np.clip(light(np.clip(edge, 0, 9), 0.3), 0.3, 2.2)[..., None]
	c = blend(c, full((12, 12, 14)), np.clip((3 - edge) / 3, 0, 1))
	return blend(c, full((186, 194, 208)), np.clip((cloud(20) - 0.8) * 7, 0, 0.75))


def needles():
	a, b = noise(1.4, stretch=(7, 1)), noise(1.4, stretch=(1, 5))
	m = np.maximum(a, b * 0.8)
	return blend(full((18, 30, 26)), full((62, 86, 62)), (m - 0.35) * 1.5) * (0.7 + 0.5 * cloud(30))[..., None]


def birch():
	c = full((198, 194, 184)) * (0.8 + 0.28 * cloud(40))[..., None]
	dash = noise(2.4, stretch=(0.8, 7))
	c = blend(c, full((38, 34, 34)), np.clip((dash - 0.76) * 14, 0, 1))
	return blend(c, full((60, 54, 52)), np.clip((noise(16) - 0.82) * 10, 0, 1))


MAKE = {
	"tahta": lambda: planks(6, (112, 78, 50), (58, 38, 25)), "boyali_tahta": lambda: planks(5, (132, 104, 74), (72, 52, 36), paint=(62, 92, 80), wear=0.34),
	"demir": lambda: metal((58, 72, 68), (104, 58, 34), 0.3), "siva": plaster, "tugla": bricks,
	"deri": lambda: leather((122, 68, 36), (54, 30, 18)), "bavul_yesil": lambda: leather((78, 88, 70), (38, 42, 36)),
	"kareli": lambda: cloth("kareli"), "cuval": lambda: cloth("cuval"), "kar": snow, "pas": lambda: metal((92, 58, 40), (138, 70, 32), 0.6, 0.25),
	"emaye": lambda: metal((206, 204, 190), (92, 52, 32), 0.14, 0.05), "peron": platform, "sandik": crate, "kagit": paper, "cinko": zinc,
	"kutuk": logs, "beton": concrete, "komur": coal, "tas": stones, "igne": needles, "huskabugu": birch,
}

if __name__ == "__main__":
	os.makedirs(sys.argv[1], exist_ok=True)
	for i, name in enumerate(LAYERS):
		Image.fromarray((np.clip(MAKE[name](), 0, 1) * 255).astype(np.uint8)).save(f"{sys.argv[1]}/{i:02d}_{name}.png")
