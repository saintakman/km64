"""Kafalar, saçlar ve şapkalar. Hepsinin kafatası aynıdır; her şapka ve saç her kafaya oturur."""
from cekirdek import *

SKIN = V(0.80, 0.60, 0.49)
BASE = {"jaw": 1.0, "cheek": 1.0, "nose": 1.0, "nose_w": 1.0, "brow": 1.0, "chin": 1.0, "lips": 1.0, "age": 0.0, "eye": 1.0, "long": 0.0,
	"skin": SKIN, "red": 0.5, "hair": V(0.22, 0.16, 0.12), "stubble": 0.0, "beard": 0.0, "moustache": 0.0, "iris": V(0.30, 0.36, 0.38), "woman": False, "ears": True, "tilt": 0.0}


def skull(p, grow=0.0):
	return join(egg(p, (0, 0.016, 0.036), (0.077 + grow, 0.096 + grow, 0.086 + grow)), egg(p, (0, -0.02, 0.01), (0.068 + grow, 0.074 + grow, 0.075 + grow)), 0.02)


def head_field(o):
	o = {**BASE, **o}
	w = o["woman"]
	def f(p):
		q = mirror(p)
		drop = o["long"]
		d = skull(q)
		d = join(d, egg(q, (0, -0.026, -0.046 - drop), (0.055 * o["jaw"], 0.062, 0.070)), 0.03)
		d = join(d, ball(q, (0.040 * o["jaw"], -0.010, -0.062 - drop), 0.021), 0.035)
		d = join(d, egg(q, (0, -0.074, -0.098 - drop), (0.024 * o["chin"], 0.018, 0.017 * o["chin"])), 0.024)
		d = join(d, egg(q, (0.044, -0.062, -0.022), (0.021 * o["cheek"], 0.022, 0.016)), 0.022)
		d = join(d, rod(q, (0.010, -0.088, 0.021), (0.046, -0.072, 0.024), 0.0085 * o["brow"], 0.006), 0.014)
		d = cut(d, egg(q, (0.032, -0.107, 0.001), (0.021, 0.021, 0.013)), 0.012)
		d = join(d, egg(q, (0.0315, -0.074, 0.001), (0.0175, 0.0145, 0.0125)), 0.004)
		if o["age"] > 0:
			d = join(d, egg(q, (0.032, -0.084, -0.013), (0.015, 0.007, 0.005)), 0.006)
			d = cut(d, rod(q, (0.019, -0.103, -0.033), (0.035, -0.088, -0.068 - drop), 0.0028 * o["age"]), 0.009)
		n = o["nose"]
		nose = rod(q, (0, -0.086, 0.014), (0, -0.092 - 0.020 * n, -0.028), 0.0065 * o["nose_w"], 0.0100 * o["nose_w"])
		nose = join(nose, egg(q, (0.0115 * o["nose_w"], -0.093 - 0.004 * n, -0.033), (0.0075, 0.012, 0.0078)), 0.006)
		d = join(d, nose, 0.010)
		z = -0.060 - drop
		d = join(d, egg(q, (0, -0.079, z), (0.030, 0.014, 0.020)), 0.016)
		d = join(d, egg(q, (0.006, -0.0925, z + 0.0055), (0.018, 0.0075, 0.0050 * o["lips"])), 0.004)
		d = join(d, egg(q, (0, -0.0910, z - 0.0060), (0.018, 0.0080, 0.0060 * o["lips"])), 0.004)
		d = cut(d, rod(q, (0, -0.1015, z), (0.025, -0.087, z - 0.001 - 0.003 * o["age"]), 0.0016), 0.003)
		ear = join(egg(q, (0.080, 0.016, -0.006), (0.008, 0.019, 0.031)), egg(q, (0.076, 0.006, -0.026), (0.007, 0.009, 0.012)), 0.006)
		ear = cut(ear, egg(q, (0.089, 0.010, -0.003), (0.007, 0.011, 0.019)), 0.004)
		if o["ears"]:
			d = join(d, ear, 0.006)
		neck = rod(p, (0, 0.020, -0.06), (0, 0.034, -0.21), 0.043 if w else 0.051, 0.050 if w else 0.060)
		if not w:
			neck = join(neck, ball(p, (0, -0.030, -0.135), 0.008), 0.02)
		d = join(d, neck, 0.022)
		if o["beard"]:
			hairy = _beard(q, drop, o["beard"])
			d = join(d, hairy, 0.006)
		if o["moustache"]:
			d = join(d, _moustache(q, z, o["moustache"]), 0.003)
		return np.maximum(d, -0.19 - p[:, 2])
	return f


def _strands(p, amount=0.0014):
	return amount * (noise(p, (170, 170, 28), 2) - 0.5) * 2


def _beard(q, drop, size):
	d = egg(q, (0, -0.042, -0.092 - drop), (0.060, 0.058, 0.040 + 0.020 * size))
	d = np.maximum(d, q[:, 2] - (-0.050 - 0.55 * np.maximum(-(q[:, 1] + 0.055), -0.09)))
	d = join(d, rod(q, (0.066, -0.012, -0.01), (0.052, -0.030, -0.07 - drop), 0.010, 0.016), 0.02)
	d = cut(d, egg(q, (0, -0.104, -0.0615 - drop), (0.023, 0.020, 0.010)), 0.006)
	return d + _strands(q, 0.002)


def _moustache(q, z, size):
	return join(rod(q, (0.002, -0.105, z + 0.014), (0.021, -0.098, z + 0.009), 0.0062 * size, 0.0052 * size), rod(q, (0.021, -0.098, z + 0.009), (0.033, -0.084, z - 0.004 * size), 0.0052 * size, 0.0025), 0.004) + _strands(q, 0.001)


def head_colour(o):
	o = {**BASE, **o}
	def f(p, n):
		q = mirror(p)
		x, y, z = q.T
		drop = o["long"]
		c = np.tile(o["skin"], (len(p), 1))
		c = c * (0.95 + 0.10 * noise(p, 60, 3))[:, None]
		spot = lambda cx, cy, cz, r: np.exp(-(((x - cx) ** 2 + (y - cy) ** 2 + (z - cz) ** 2) / r ** 2))
		warm = np.clip(spot(0, -0.112, -0.030, 0.016) + 0.45 * spot(0.045, -0.076, -0.028, 0.024) + 0.9 * spot(0.084, 0.012, 0, 0.026) + 0.35 * spot(0, -0.09, -0.10, 0.02), 0, 1)
		c = c * (1 - warm[:, None] * o["red"] * V(0.0, 0.16, 0.15))
		c = c * (1 - (0.42 * spot(0.026, -0.090, 0.004, 0.017))[:, None] * V(0.45, 0.6, 0.55))
		c = c * (1 - (0.22 + 0.4 * o["age"]) * spot(0.030, -0.088, -0.014, 0.010)[:, None] * V(0.5, 0.65, 0.5))
		front = step(-0.05, -0.065, y)
		if o["age"]:
			for k, h in enumerate((0.047, 0.058, 0.069)):
				line = np.exp(-((z - h - 0.003 * np.cos(x * 60) - 0.004 * (noise(p, 40, 1) - 0.5)) / 0.0011) ** 2) * step(0.045, 0.025, x)
				c = c * (1 - 0.26 * o["age"] * line * front)[:, None]
			for a in (-0.5, 0.0, 0.5):
				u, v = x - 0.053, z - 0.002
				line = np.exp(-((v - a * u) / 0.0009) ** 2) * step(0.0, 0.004, u) * step(0.015, 0.006, u) * step(-0.03, -0.05, y)
				c = c * (1 - 0.16 * o["age"] * line)[:, None]
			line = np.exp(-((x - 0.006) / 0.0011) ** 2) * step(0.014, 0.02, z) * step(0.04, 0.032, z)
			c = c * (1 - 0.3 * o["age"] * line * front)[:, None]
		c = c * (1 - 0.6 * np.exp(-(((x - 0.0065 * o["nose_w"]) / 0.0032) ** 2 + ((z + 0.0405) / 0.0022) ** 2)) * step(-0.088, -0.094, y))[:, None]
		# kıllı bölge
		low = step(-0.030, -0.046, z + 0.25 * (y + 0.09)) * step(0.045, 0.0, y) * step(-0.150, -0.118, z + drop)
		side = step(0.052, 0.062, x) * step(0.012, 0.004, y) * step(-0.030, -0.018, y) * step(-0.034, -0.016, z)
		grain = 0.6 + 0.8 * noise(p, 520, 1)
		hair = o["hair"]
		if o["stubble"]:
			t = np.clip(np.maximum(low, 0.8 * side) * o["stubble"] * grain, 0, 1)
			c = mix(c, c * 0.35 + hair * 0.3 + V(0.05, 0.06, 0.07), 0.75 * t)
		strand = (0.72 + 0.6 * noise(p, (230, 230, 40), 2))[:, None]
		if o["beard"]:
			t = step(0.0035, 0.0005, _beard(q, drop, o["beard"]))
			c = mix(c, hair * strand, np.clip(t, 0, 1))
		if not o["woman"]:
			c = mix(c, hair * strand, 0.85 * side)
		zm = -0.060 - drop
		# dudaklar
		wide = 0.0245
		up = 0.0065 * o["lips"] * (1 - (x / wide) ** 2) ** 1 + 0.0012 * np.cos(x * 420) * step(0.012, 0.0, x)
		dn = 0.0095 * o["lips"] * (1 - (x / wide) ** 2)
		lip = step(0.0012, -0.0006, np.maximum(z - zm - up, zm - dn - z)) * step(wide, wide - 0.004, x) * step(-0.07, -0.08, y)
		tone = V(0.66, 0.30, 0.28) if o["woman"] else o["skin"] * V(0.84, 0.64, 0.62)
		c = mix(c, tone * np.where(z > zm, 0.88, 1.05)[:, None], lip * (0.8 if o["woman"] else 0.7))
		c = c * (1 - 0.72 * np.exp(-((z - zm + 0.003 * o["age"] * (x / wide)) / 0.0010) ** 2) * step(wide + 0.002, wide - 0.003, x) * step(-0.07, -0.08, y))[:, None]
		if o["moustache"]:
			c = mix(c, hair * strand, step(0.0022, 0.0004, _moustache(q, zm, o["moustache"])))
		# gözler
		u, v = (x - 0.0315) / 0.0155, z - 0.0005 - 0.05 * (x - 0.0315)
		lid = 0.0062 * o["eye"] * np.sqrt(np.clip(1 - np.abs(u) ** 2.2, 0, 1))
		bottom = -0.0046 * np.sqrt(np.clip(1 - np.abs(u) ** 2.4, 0, 1))
		inside = np.minimum(lid - v, v - bottom)
		inside = np.where(np.abs(u) < 1, inside, -0.01)
		face = step(-0.05, -0.06, y)
		eye = step(-0.0004, 0.0005, inside) * face
		white = V(0.82, 0.79, 0.75) * (1 - 0.35 * np.abs(u) ** 3)[:, None] * (0.62 + 0.38 * step(0.0, 0.0045, lid - v))[:, None]
		r = np.hypot(x - 0.0310, z - 0.0008)
		iris = mix(white, o["iris"] * (0.75 + 0.7 * step(0.0, 0.006, 0.0008 - z + 0.003))[:, None], step(0.0062, 0.0054, r))
		iris = iris * (1 - 0.6 * np.exp(-((r - 0.0057) / 0.0007) ** 2))[:, None]
		iris = mix(iris, V(0.03, 0.03, 0.035), step(0.0030, 0.0023, r))
		glint = step(0.0016, 0.0009, np.hypot(p[:, 0] - np.sign(p[:, 0]) * 0.031 + 0.0024, z - 0.0032))
		iris = mix(iris, V(1, 1, 1), 0.9 * glint)
		c = mix(c, iris, eye)
		lash = np.exp(-((v - lid - 0.0004) / (0.0013 if o["woman"] else 0.0010)) ** 2) * step(1.12, 0.98, np.abs(u)) * face
		c = mix(c, V(0.10, 0.07, 0.06), (0.95 if o["woman"] else 0.8) * lash)
		c = c * (1 - 0.35 * np.exp(-((v - lid - 0.0042) / 0.0009) ** 2) * step(1.0, 0.8, np.abs(u)) * face)[:, None]
		c = c * (1 - 0.35 * np.exp(-((v - bottom + 0.0006) / 0.0008) ** 2) * step(1.0, 0.85, np.abs(u)) * face)[:, None]
		# kaşlar
		b = (x - 0.010) / 0.042
		mid = 0.0185 + 0.0065 * np.sin(np.clip(b, 0, 1) * 2.4) + o["tilt"] * (b - 0.4) * 0.01
		thick = (0.0022 if o["woman"] else 0.0042) * o["brow"] * (1 - 0.65 * np.clip(b, 0, 1) ** 2)
		t = step(1.25, 0.55, np.abs(z - mid) / thick + 0.5 * (noise(p, (400, 100, 160), 1) - 0.5)) * step(-0.04, 0.05, b) * step(1.04, 0.92, b) * face
		c = mix(c, hair * 0.85, 0.88 * t)
		return c
	return f


# --- saç -------------------------------------------------------------------------------------------------

def bob_field(p):
	"""Kulakları örten küt saçın yan ve arka hacmi; tepeyi baş ağı kendisi taşır."""
	q = mirror(p)
	x, y, z = q.T
	d = join(skull(q, 0.010), egg(q, (0, 0.022, -0.045), (0.095, 0.086, 0.085)), 0.03)
	start = np.interp(z, [-0.12, -0.06, 0.0, 0.03, 0.06, 0.09], [-0.026, -0.024, -0.020, -0.030, -0.030, 0.0])
	d = -join(-d, -(start - y) * 0.8, 0.008)
	d = np.maximum(d, -0.098 - z + 0.05 * y)
	return d + _strands(p, 0.0022)


def bun_field(p):
	return egg(p, (0, 0.122, 0.040), (0.036, 0.032, 0.034)) + _strands(p, 0.002)


def hair_field(kind, under=False):
	"""under: şapka altında kalan tepe kesilir, kumaştan dışarı çıkmaz."""
	# saç çizgisi: her yükseklikte saçın başladığı y
	heights = [-0.10, -0.045, -0.02, 0.005, 0.03, 0.055, 0.074, 0.088, 0.13]
	lines = {"short": [0.05, 0.036, 0.030, -0.008, -0.030, -0.046, -0.072, -0.13, -0.2],
		"side": [0.05, 0.036, 0.028, -0.014, -0.034, -0.054, -0.080, -0.13, -0.2],
		"ring": [0.05, 0.036, 0.030, -0.006, -0.022, 0.000, 0.060, 0.12, 0.2],
		"bun": [0.05, 0.036, 0.024, -0.016, -0.036, -0.056, -0.080, -0.13, -0.2],
		"bob": [-0.030, -0.046, -0.050, -0.056, -0.062, -0.074, -0.092, -0.13, -0.2]}[kind]
	thick = {"short": 0.009, "side": 0.011, "ring": 0.006, "bun": 0.008, "bob": 0.012}[kind]
	floor = {"short": -0.070, "side": -0.066, "ring": -0.066, "bun": -0.060, "bob": -0.105}[kind]

	def f(p):
		q = mirror(p)
		x, y, z = q.T
		d = join(skull(q, thick), egg(q, (0, 0.030, -0.020), (0.064 + thick, 0.074 + thick, 0.062)), 0.02)
		if kind in ("short", "side"):
			lift = 0.010 if kind == "short" else 0.016
			d = join(d, egg(q, (0, -0.010, 0.082), (0.066, 0.080, 0.036 + lift)), 0.02)
		if kind == "bob":
			d = join(d, egg(q, (0, 0.018, -0.050), (0.103, 0.092, 0.080)), 0.035)
			d = join(d, egg(p, (-0.012, -0.030, 0.092), (0.062, 0.062, 0.030)), 0.02)
		start = np.interp(z + (0.10 * p[:, 0] if kind in ("side", "bob") else 0), heights, lines)
		d = -join(-d, -(start - y) * 0.75, 0.004)
		d = np.maximum(d, floor - z)
		if kind != "bob":
			d = cut(d, egg(q, (0.086, 0.008, -0.010), (0.018, 0.021, 0.034)), 0.004)
		if kind == "bun":
			d = join(d, egg(q, (0, 0.124, 0.022), (0.036, 0.030, 0.034)), 0.008)
		if under:
			d = np.maximum(d, np.maximum(z + 0.18 * y - 0.050, skull(q, 0.0085)))
		return d + _strands(p, 0.0016)
	return f


def hair_colour(rgb):
	def f(p, n):
		s = noise(p, (260, 200, 26), 2)
		lock = np.abs(np.sin(np.arctan2(p[:, 0], p[:, 1] - 0.01) * 15 + 5 * noise(p, 14, 1)))
		return rgb * ((0.45 + 1.0 * s) * (0.72 + 0.4 * lock))[:, None] * (0.9 + 0.35 * np.clip(n[:, 2], 0, 1))[:, None]
	return f


# --- şapkalar ---------------------------------------------------------------------------------------------

def hat_field(kind):
	def f(p):
		q = mirror(p)
		x, y, z = q.T
		if kind == "cap":  # sekiz köşe kasket
			t = z + 0.20 * y
			d = egg(np.stack([x, y, t], 1), (0, 0.012, 0.092), (0.112, 0.130, 0.048))
			a = np.arctan2(q[:, 0], q[:, 1] - 0.012)
			d = d - 0.0022 * np.abs(np.cos(a * 4)) * step(0.02, 0.06, np.hypot(x, y))
			band = np.maximum(skull(q, 0.010), np.maximum(t - 0.085, 0.050 - t))
			d = join(d, band, 0.008)
			visor = np.maximum(np.abs(z - (0.052 - 0.55 * (-y - 0.095) - 1.8 * x * x)) - 0.0035, np.hypot(x / 0.074, (y + 0.082) / 0.066) * 0.066 - 0.066)
			visor = np.maximum(visor, y + 0.070)
			d = np.minimum(d, visor)
			d = join(d, ball(q, (0, 0.010, 0.139), 0.007), 0.003)
			return d
		if kind == "beanie":
			d = join(skull(q, 0.013), egg(q, (0, 0.028, 0.078), (0.070, 0.082, 0.062)), 0.02)
			t = z + 0.18 * y
			d = np.maximum(d, 0.032 - t)
			d = np.minimum(d, np.maximum(skull(q, 0.019) - 0.002, np.abs(t - 0.045) - 0.018)) 
			a = np.arctan2(q[:, 0], q[:, 1] - 0.014)
			return d - 0.0012 * np.cos(a * 34)
		if kind == "ushanka":
			t = z + 0.10 * y
			d = np.maximum(join(skull(q, 0.016), egg(q, (0, 0.014, 0.090), (0.080, 0.095, 0.050)), 0.02), 0.030 - t)
			fur = noise(p, 62, 2) - 0.5
			flap = block(q, (0, -0.098, 0.082), (0.058, 0.011, 0.030), 0.010, -0.12)
			flap = np.maximum(flap, -0.2 - z)
			side = np.maximum(np.maximum(skull(q, 0.034), -skull(q, 0.010)), np.maximum(t - 0.106 - 0.02 * np.cos(y * 25), 0.030 - t))
			side = np.maximum(side, -(y + 0.070))
			d2 = join(side, flap, 0.016) - 0.006 * fur * 2
			return np.minimum(d, d2)
		if kind == "scarf":  # başörtüsü
			d = join(skull(q, 0.013), egg(q, (0, 0.030, -0.02), (0.099, 0.092, 0.110)), 0.03)
			d = join(d, egg(q, (0, -0.012, -0.075), (0.070, 0.074, 0.050)), 0.02)
			d = join(d, loft(q, [(-0.215, 0.120, 0.085, 0.045), (-0.15, 0.085, 0.075, 0.035), (-0.09, 0.07, 0.07, 0.03)]), 0.03)
			fold = 0.0025 * np.sin(95 * (z * 0.8 + y * 0.9) + 5 * noise(p, 18, 2)) * step(0.02, 0.05, x)
			d = d - fold
			opening = egg(q, (0, -0.105, -0.018), (0.058, 0.075, 0.084))
			d = cut(d, opening, 0.014)
			d = join(d, egg(q, (0, -0.070, -0.118), (0.040, 0.026, 0.016)), 0.012)
			d = join(d, egg(q, (0, -0.092, -0.126), (0.017, 0.014, 0.014)), 0.006)
			tail = rod(q, (0.004, -0.092, -0.130), (0.026, -0.108, -0.172), 0.009, 0.013)
			return join(d, tail, 0.004)
		if kind == "papakha":
			d = loft(q, [(0.040, 0.100, 0.116, 0.004), (0.07, 0.106, 0.122, 0.010), (0.135, 0.098, 0.112, 0.016), (0.150, 0.080, 0.092, 0.016)])
			return d - 0.012 * (noise(p, 130, 2) - 0.45)
	return f


def hat_colour(kind, rgb, second=None):
	def f(p, n):
		q = mirror(p)
		c = np.tile(rgb, (len(p), 1))
		x, y, z = q.T
		if kind == "cap":
			c = c * (0.72 + 0.55 * noise(p, 420, 2))[:, None]
			a = np.arctan2(q[:, 0], q[:, 1] - 0.012)
			seam = np.exp(-((np.abs(np.cos(a * 4))) / 0.05) ** 2) * step(0.05, 0.06, z + 0.2 * y)
			c = c * (1 - 0.4 * seam)[:, None]
		elif kind == "beanie":
			a = np.arctan2(q[:, 0], q[:, 1] - 0.014)
			c = c * (0.62 + 0.38 * (0.5 + 0.5 * np.cos(a * 34)) + 0.25 * (noise(p, 380, 1) - 0.4))[:, None]
			t = z + 0.18 * y
			if second is not None:
				c = mix(c, c / np.maximum(rgb, 0.02) * second, step(0.0015, 0, np.abs(t - 0.078) - 0.008))
		elif kind in ("ushanka", "papakha"):
			fur = noise(p, 95 if kind == "ushanka" else 130, 3)
			c = c * (0.35 + 1.25 * fur)[:, None]
			if kind == "ushanka" and second is not None:
				t = z + 0.10 * y
				dome = step(0.004, 0.0005, np.maximum(join(skull(q, 0.016), egg(q, (0, 0.014, 0.090), (0.080, 0.095, 0.050)), 0.02), 0.030 - t)) * step(0.09, 0.102, z)
				c = mix(c, second * (0.75 + 0.5 * noise(p, 400, 1))[:, None], dome)
		elif kind == "scarf":
			c = c * (0.80 + 0.35 * noise(p, 300, 2))[:, None]
			main = np.abs(n).argmax(1)
			u = np.where(main == 0, p[:, 1], p[:, 0]) * 26 + 0.3
			v = np.where(main == 2, p[:, 1], p[:, 2]) * 26
			gx, gy = u - np.round(u), v - np.round(v)
			r, a = np.hypot(gx, gy), np.arctan2(gy, gx)
			odd = (np.round(u) + np.round(v)) % 2 == 0
			petal = step(0.02, -0.02, r - 0.24 - 0.09 * np.cos(5 * a)) * odd
			if second is not None:
				c = mix(c, second * (0.8 + 0.3 * noise(p, 200, 1))[:, None], petal)
				c = mix(c, V(0.80, 0.66, 0.34), step(0.09, 0.06, r) * odd)
				c = mix(c, V(0.30, 0.36, 0.24), step(0.10, 0.06, r) * ~odd)
		return c
	return f
