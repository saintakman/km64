"""Yolcu parçalarının ortak araçları: biçimler uzaklık alanı (SDF) olarak yontulur, az çokgenli ağa indirilir,
ayrıntı kendi yazdığımız renk işlevleriyle dokuya boyanır. Dışarıdan görsel ya da hazır varlık kullanılmaz.
Eksenler: x yan, y ileri/geri (yüz -y'ye bakar), z yukarı; birim metre."""
import numpy as np
from scipy.ndimage import map_coordinates, distance_transform_edt
from skimage.measure import marching_cubes

V = lambda *a: np.array(a, dtype=np.float32)
_NOISE = np.random.default_rng(64).random((32, 32, 32), dtype=np.float32)


def noise(p, scale, octaves=3):
	"""0..1 arası yumuşak gürültü; scale metredeki dalga sayısıdır (tek sayı ya da eksen başına)."""
	out, gain, total = 0.0, 1.0, 0.0
	for i in range(octaves):
		q = (p * np.asarray(scale, dtype=np.float32) * 2 ** i + 7.3 * i).T
		out = out + gain * map_coordinates(_NOISE, q, order=1, mode="grid-wrap")
		total += gain
		gain *= 0.5
	return out / total


def step(a, b, x):
	t = np.clip((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)


def mix(a, b, t):
	return a + (b - a) * (t[:, None] if np.ndim(t) == 1 and np.ndim(a - b) >= 1 else t)


def join(a, b, k):
	h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
	return b + (a - b) * h - k * h * (1 - h)


def cut(a, b, k):
	return -join(-a, b, k)


def ball(p, c, r):
	return np.linalg.norm(p - V(*c), axis=1) - r


def egg(p, c, r):
	q = p - V(*c)
	r = V(*r)
	a = np.linalg.norm(q / r, axis=1)
	return a * (a - 1) / np.maximum(np.linalg.norm(q / (r * r), axis=1), 1e-6)


def rod(p, a, b, ra, rb=None):
	a, b = V(*a), V(*b)
	d = b - a
	t = np.clip(((p - a) @ d) / (d @ d), 0, 1)
	return np.linalg.norm(p - a - t[:, None] * d, axis=1) - (ra + ((ra if rb is None else rb) - ra) * t)


def block(p, c, half, r=0.0, turn=0.0, axis="x"):
	q = p - V(*c)
	if turn:
		s, k = np.sin(turn), np.cos(turn)
		i, j = {"x": (1, 2), "y": (0, 2), "z": (0, 1)}[axis]
		q = q.copy()
		q[:, i], q[:, j] = k * q[:, i] + s * q[:, j], -s * q[:, i] + k * q[:, j]
	d = np.abs(q) - V(*half) + r
	return np.linalg.norm(np.maximum(d, 0), axis=1) + np.minimum(d.max(1), 0) - r


def loft(p, rings, power=2.0):
	"""rings: (z, rx, ry, y) aşağıdan yukarı. Kesiti elips (power 2) ya da köşeli (power > 2) gövde."""
	r = np.array(rings, dtype=np.float32)
	z = np.clip(p[:, 2], r[0, 0], r[-1, 0])
	from scipy.interpolate import PchipInterpolator
	f = PchipInterpolator(r[:, 0], r[:, 1:])(z).astype(np.float32)
	x, y = p[:, 0] / f[:, 0], (p[:, 1] - f[:, 2]) / f[:, 1]
	a = (np.abs(x) ** power + np.abs(y) ** power) ** (1 / power)
	side = (a - 1) * np.minimum(f[:, 0], f[:, 1])
	cap = np.abs(p[:, 2] - z)
	return np.where(cap > 0, np.sqrt(np.maximum(side, 0) ** 2 + cap ** 2), np.maximum(side, np.maximum(r[0, 0] - p[:, 2], p[:, 2] - r[-1, 0])))


def mirror(p):
	q = p.copy()
	q[:, 0] = np.abs(q[:, 0])
	return q


def sculpt(field, low, high, cell):
	"""Uzaklık alanını sık üçgenli ağa çevirir."""
	low = V(*low) - V(0.37, 0.41, 0.43) * cell  # düz yüzeyler ızgaraya denk gelip kırık üçgen üretmesin
	axes = [np.arange(l, h + cell, cell, dtype=np.float32) for l, h in zip(low, high)]
	shape = [len(a) for a in axes]
	out = np.empty(shape, np.float32)
	yz = np.stack(np.meshgrid(axes[1], axes[2], indexing="ij"), -1).reshape(-1, 2)
	chunk = max(1, 400000 // len(yz))
	for i in range(0, shape[0], chunk):
		xs = axes[0][i:i + chunk]
		p = np.concatenate([np.repeat(xs, len(yz))[:, None], np.tile(yz, (len(xs), 1))], 1)
		out[i:i + chunk] = field(p).reshape(len(xs), shape[1], shape[2])
	v, f, _, _ = marching_cubes(out, 0.0, spacing=(cell,) * 3)
	return v + low, f[:, ::-1]


def grad(field, p, e=0.0015):
	n = np.stack([field(p + V(*(e * (np.arange(3) == i)))) - field(p - V(*(e * (np.arange(3) == i)))) for i in range(3)], 1)
	return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)


def paint(field, colour, verts, faces, uvs, size, reach=0.03, depth=0.75):
	"""Az çokgenli ağın dokusu: her pikselin yüzeydeki yeri bulunur, renk işlevi ve köşe gölgesi yazılır.
	uvs: (üçgen, 3, 2). colour(p, n) -> sRGB 0..1."""
	where = np.zeros((size, size, 3), np.float32)
	filled = np.zeros((size, size), bool)
	for tri, uv in zip(verts[faces], uvs * size - 0.5):
		lo, hi = np.floor(uv.min(0)).astype(int) - 1, np.ceil(uv.max(0)).astype(int) + 2
		lo, hi = np.clip(lo, 0, size), np.clip(hi, 0, size)
		xs, ys = np.meshgrid(np.arange(lo[0], hi[0]), np.arange(lo[1], hi[1]))
		a, b, c = uv
		det = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
		if abs(det) < 1e-9 or not xs.size:
			continue
		s = ((xs - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (ys - a[1])) / det
		t = ((b[0] - a[0]) * (ys - a[1]) - (xs - a[0]) * (b[1] - a[1])) / det
		ok = (s >= -0.02) & (t >= -0.02) & (s + t <= 1.02)
		where[ys[ok], xs[ok]] = tri[0] + s[ok][:, None] * (tri[1] - tri[0]) + t[ok][:, None] * (tri[2] - tri[0])
		filled[ys[ok], xs[ok]] = True
	p = where[filled]
	for _ in range(3):
		p = p - (np.clip(field(p), -0.02, 0.02))[:, None] * grad(field, p)
	n = grad(field, p)
	shade = 0
	for h in (0.15, 0.4, 1.0):
		shade = shade + np.clip((h * reach - field(p + n * h * reach)) / (h * reach), 0, 1) / 3
	rgb = np.clip(colour(p, n), 0, 1) * (1 - depth * shade)[:, None]
	out = np.zeros((size, size, 3), np.float32)
	out[filled] = rgb
	near = distance_transform_edt(~filled, return_distances=False, return_indices=True)
	return out[near[0], near[1]][::-1]
