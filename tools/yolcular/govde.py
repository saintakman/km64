"""Kabanlar, pantolon, ayakkabı, eller, atkı ve eşyalar. Zemin z=0, omuz 1.40, göz 1.59."""
from cekirdek import *

EYE = 1.588
SHOULDER, ELBOW, WRIST = (0.172, 0.012, 1.352), (0.250, 0.018, 1.095), (0.300, -0.018, 0.860)
KNEE, ANKLE = (0.098, -0.006, 0.50), (0.102, 0.016, 0.10)

# (z, yarı genişlik, yarı derinlik, y kayması)
CUTS = {
	"kaban": dict(rings=[(0.74, 0.222, 0.158, 0.008), (0.90, 0.212, 0.150, 0.006), (1.06, 0.192, 0.136, 0.004), (1.24, 0.204, 0.140, 0.004), (1.36, 0.190, 0.124, 0.012), (1.43, 0.135, 0.095, 0.022), (1.475, 0.078, 0.072, 0.028)], arm=1.0),
	"yorgan": dict(rings=[(0.80, 0.206, 0.152, 0.008), (0.92, 0.208, 0.156, 0.006), (1.06, 0.202, 0.150, 0.004), (1.24, 0.210, 0.150, 0.004), (1.36, 0.192, 0.130, 0.012), (1.43, 0.138, 0.098, 0.022), (1.475, 0.080, 0.074, 0.028)], arm=1.06),
	"palto": dict(rings=[(0.36, 0.236, 0.178, 0.012), (0.70, 0.216, 0.158, 0.010), (1.02, 0.190, 0.136, 0.006), (1.24, 0.206, 0.140, 0.004), (1.36, 0.194, 0.126, 0.012), (1.43, 0.138, 0.096, 0.022), (1.475, 0.080, 0.074, 0.028)], arm=1.02),
	"kadin": dict(rings=[(0.42, 0.262, 0.212, 0.014), (0.70, 0.222, 0.172, 0.012), (0.92, 0.176, 0.136, 0.008), (1.07, 0.140, 0.108, 0.006), (1.24, 0.170, 0.138, -0.004), (1.36, 0.164, 0.112, 0.010), (1.43, 0.115, 0.086, 0.022), (1.475, 0.068, 0.066, 0.028)], arm=0.82),
	"yunlu": dict(rings=[(0.38, 0.248, 0.196, 0.012), (0.70, 0.236, 0.182, 0.010), (1.02, 0.206, 0.160, 0.002), (1.22, 0.202, 0.160, -0.004), (1.36, 0.178, 0.124, 0.012), (1.43, 0.126, 0.092, 0.024), (1.475, 0.076, 0.072, 0.028)], arm=0.95),
	"kurk": dict(rings=[(0.66, 0.246, 0.186, 0.010), (0.90, 0.236, 0.176, 0.006), (1.06, 0.222, 0.166, 0.004), (1.24, 0.226, 0.162, 0.004), (1.36, 0.204, 0.138, 0.012), (1.43, 0.146, 0.102, 0.022), (1.475, 0.084, 0.076, 0.028)], arm=1.16),
}


def _arm(q, k):
	return join(rod(q, SHOULDER, ELBOW, 0.064 * k, 0.057 * k), rod(q, ELBOW, WRIST, 0.057 * k, 0.049 * k), 0.012)


def _along(q, a, b):
	a, b = V(*a), V(*b)
	return ((q - a) @ (b - a)) / ((b - a) @ (b - a))


def _lapel(q, kind):
	"""Yakanın göğüste kapladığı alan (1 içeride)."""
	x, y, z = q.T
	low = {"kaban": 1.16, "palto": 1.12, "kadin": 1.20}.get(kind)
	if low is None:
		return np.zeros(len(q), np.float32), np.ones(len(q), np.float32)
	t = np.clip((z - low) / (1.45 - low), 0, 1.2)
	inner = 0.066 * t - 0.012
	outer = 0.020 + 0.118 * np.minimum(t / 0.72, 1) - 0.10 * np.maximum(t - 0.72, 0)
	edge = np.minimum(np.minimum(x - inner, outer - x), z - low)
	notch = np.abs((z - 1.375) - 0.25 * (x - 0.10)) - 0.004 - 0.12 * np.maximum(x - 0.095, 0)
	edge = np.where(x > 0.092, np.minimum(edge, notch), edge)
	return np.where(y < 0.0, edge, -1), inner - x


def coat_field(kind):
	c = CUTS[kind]
	low = c["rings"][0][0]
	def f(p):
		q = mirror(p)
		x, y, z = q.T
		d = loft(q, c["rings"], 2.35)
		t = _along(q, ELBOW, WRIST)
		arm = -join(-_arm(q, c["arm"]), -(t - 1.0) * 0.24, 0.014)
		d = join(d, arm, 0.035)
		on_arm = step(0.02, -0.01, arm)
		# kumaş kırışıkları
		folds = noise(q, (9, 9, 26), 2) - 0.5
		d = d - 0.011 * folds * (on_arm * step(0.40, 0.0, np.abs(_along(q, SHOULDER, ELBOW) - 1.0)) + 0.35)
		if low < 0.6:
			a = np.arctan2(q[:, 0], q[:, 1])
			d = d - 0.009 * np.sin(a * 7 + 1.0) * step(0.95, low, z) * (1 - on_arm)
		if kind == "yorgan":
			puff = np.abs(np.sin(_quilt(q, on_arm) * np.pi)) ** 0.5
			d = d - 0.007 * puff + 0.003
		edge, _ = _lapel(q, kind)
		d = d - 0.007 * step(-0.001, 0.003, edge)
		# yaka
		if kind in ("kaban", "palto"):
			ring = loft(q, [(1.405, 0.128, 0.110, 0.022), (1.45, 0.094, 0.090, 0.026), (1.505, 0.080, 0.078, 0.032)], 2.0)
			ring = np.maximum(ring, -loft(q, [(1.38, 0.10, 0.09, 0.026), (1.45, 0.078, 0.074, 0.026), (1.52, 0.066, 0.064, 0.032)], 2.0))
			ring = np.maximum(ring, (-0.030 - y) * 0.8 + 0.4 * (z - 1.44))
			d = join(d, ring, 0.006)
		elif kind == "yorgan":
			ring = loft(q, [(1.42, 0.092, 0.086, 0.022), (1.50, 0.076, 0.074, 0.028)], 2.0)
			d = join(d, np.maximum(ring, 0.007 - x * 1.0 - 10 * (y > 0)), 0.006)
		else:
			fat = {"kadin": 0.030, "yunlu": 0.018, "kurk": 0.040}[kind]
			a = np.arctan2(q[:, 0], -(q[:, 1] - 0.024))
			lift = 1.425 + 0.045 * step(0.3, 1.6, a)
			r = np.hypot(q[:, 0], (q[:, 1] - 0.024) * 1.08)
			ring = np.hypot((r - (0.092 + 0.010 * (kind == "kurk"))) * 0.85, (z - lift) * 0.8) - fat
			ring = np.maximum(ring, 0.006 - x - 10 * (y > 0))
			d = join(d, ring - (0.010 * (noise(q, 90, 2) - 0.5) * 2 if kind != "yunlu" else 0), 0.008)
			if kind == "kurk":
				cuff = np.maximum(arm - 0.012 - 0.008 * noise(q, 90, 2), np.maximum(0.80 - t, t - 1.02) * 0.24)
				cuff = np.where(x > 0.2, cuff, 1)
				hem = np.maximum(loft(q, c["rings"], 2.35) - 0.014 - 0.008 * noise(q, 90, 2), z - low - 0.07)
				d = join(join(d, cuff, 0.006), hem, 0.006)
			if kind == "kadin":
				cuff = np.where(x > 0.2, np.maximum(arm - 0.010 - 0.008 * noise(q, 90, 2), np.maximum(0.74 - t, t - 1.02) * 0.24), 1)
				d = join(d, cuff, 0.006)
		if kind == "kadin":
			belt = np.maximum(loft(q, c["rings"], 2.35) - 0.008, np.abs(z - 1.065) - 0.022)
			d = join(d, belt, 0.003)
			d = join(d, block(p, (0, -0.112, 1.065), (0.026, 0.010, 0.027), 0.006), 0.002)
		if kind in ("kaban", "palto", "yunlu"):
			flap = np.maximum(np.abs(x - 0.125) - 0.052, np.abs(z - 0.955 - 0.12 * (x - 0.12)) - 0.020)
			d = d - 0.006 * step(0.002, -0.003, flap) * (y < 0) * (1 - on_arm)
		if kind == "palto":
			strap = np.maximum(np.abs(z - 1.06) - 0.022, x - 0.10)
			d = d - 0.006 * step(0.002, -0.003, strap) * (y > 0.05)
		return np.maximum(d, z - 1.52)
	return f


def _quilt(q, on_arm):
	x, y, z = q.T
	a = np.arctan2(x, -(y - 0.005))
	return np.where(on_arm > 0.5, np.arctan2(y - 0.01, x - 0.172 - (1.352 - z) * 0.30) * 5 / np.pi, a * 19 / np.pi)


def buttons(kind):
	if kind == "kaban":
		return [(sx * 0.052, z) for sx in (-1, 1) for z in (1.13, 1.01, 0.89)]
	if kind == "palto":
		return [(0.0, z) for z in (1.09, 0.97, 0.85, 0.73)]
	if kind == "yunlu":
		return [(0.012, z) for z in (1.33, 1.20, 1.07, 0.94, 0.81)]
	if kind == "kadin":
		return [(0.014, z) for z in (1.33, 1.24, 1.15, 0.95, 0.84, 0.73)]
	if kind == "yorgan":
		return [(0.012, z) for z in (1.42, 1.31, 1.20, 1.09, 0.98, 0.87)]
	return [(0.03, z) for z in (1.30, 1.14, 0.98, 0.82)]


def coat_colour(kind, rgb, shirt=V(0.52, 0.50, 0.46), trim=None, button=V(0.16, 0.13, 0.11)):
	trim = rgb * 0.8 if trim is None else trim
	c0 = CUTS[kind]
	low = c0["rings"][0][0]
	def f(p, n):
		q = mirror(p)
		x, y, z = q.T
		weave = {"kurk": 60, "yorgan": 160}.get(kind, 240)
		c = rgb * (0.80 + 0.36 * noise(p, weave, 3))[:, None]
		c = c * (0.86 + 0.28 * noise(p, 7, 2))[:, None]
		if kind in ("kaban", "palto", "yunlu"):  # balıksırtı
			c = c * (0.96 + 0.08 * np.sign(np.sin(p[:, 2] * 900 + 6 * np.abs(((p[:, 0] + p[:, 1]) * 60) % 2 - 1))))[:, None]
		arm = _arm(q, c0["arm"])
		on_arm = step(0.02, -0.01, arm)
		t = _along(q, ELBOW, WRIST)
		dark = lambda line, a: c * (1 - a * line)[:, None]
		front = (y < 0) * (1 - on_arm)
		# yıpranma: kol ağzı, etek, dirsek
		c = c * (1 - 0.30 * step(low + 0.10, low, z) * (1 - on_arm) * noise(p, 25, 2))[:, None]
		c = c * (1 + 0.16 * step(0.55, 0.75, noise(p, 16, 3)))[:, None]
		if kind == "yorgan":
			s = np.abs(np.sin(_quilt(q, on_arm) * np.pi))
			c = c * (0.55 + 0.50 * step(0.0, 0.40, s))[:, None]
		centre = {"kaban": 0.052 + 0.034, "kurk": 0.0}.get(kind, 0.030)
		c = dark(np.exp(-((p[:, 0] - centre) / 0.0022) ** 2) * front * step(1.40, 1.36, z) * (z < (1.17 if kind in ("kaban", "palto") else 1.5)), 0.6)
		if kind not in ("kurk", "kadin"):
			back = (y > 0) * (1 - on_arm)
			c = dark(np.exp(-(p[:, 0] / 0.0018) ** 2) * back * (z < 1.40), 0.45)
			c = dark(np.exp(-((z - 1.30 - 0.10 * x) / 0.0022) ** 2) * back, 0.4 if kind != "yorgan" else 0)
		if kind != "yorgan":
			c = dark(np.exp(-((x - 0.196 + 0.12 * (1.4 - z)) / 0.0025) ** 2) * step(1.20, 1.26, z), 0.35)
			c = dark(np.exp(-((t - 0.80) / 0.012) ** 2) * (x > 0.2), 0.35)
			c = dark(np.exp(-((z - low - 0.035) / 0.0018) ** 2) * (1 - on_arm), 0.35)
		edge, gap = _lapel(q, kind)
		if kind in ("kaban", "palto", "kadin"):
			c = dark(np.exp(-((edge + 0.0008) / 0.0018) ** 2), 0.65)
			c = c * (1 + 0.10 * step(0, 0.003, edge))[:, None]
			c = dark(np.exp(-((edge - 0.006) / 0.0011) ** 2), 0.18)
			hole = step(-0.001, 0.002, gap) * (y < 0) * (z > 1.15) * (z < 1.50)
			ribs = 0.80 + 0.25 * np.sin(p[:, 0] * 900)
			c = mix(c, shirt * ribs[:, None], hole)
		if kind in ("kaban", "palto", "yunlu"):
			flap = np.maximum(np.abs(x - 0.125) - 0.052, np.abs(z - 0.955 - 0.12 * (x - 0.12)) - 0.020)
			c = dark(np.exp(-((flap - 0.0015) / 0.002) ** 2) * front, 0.6)
		if kind == "yorgan":
			pocket = np.maximum(np.abs(x - 0.115) - 0.050, np.abs(z - 0.93) - 0.055)
			c = dark(np.exp(-(pocket / 0.0022) ** 2) * front, 0.6)
		fur = (0.45 + 1.05 * noise(p, (110, 110, 80), 3))[:, None]
		if kind in ("kurk", "kadin", "yunlu"):
			a = np.arctan2(q[:, 0], -(q[:, 1] - 0.024))
			lift = 1.425 + 0.045 * step(0.3, 1.6, a)
			r = np.hypot(q[:, 0], (q[:, 1] - 0.024) * 1.08)
			fat = {"kadin": 0.030, "yunlu": 0.018, "kurk": 0.040}[kind]
			ring = np.hypot((r - (0.092 + 0.010 * (kind == "kurk"))) * 0.85, (z - lift) * 0.8) - fat
			m = step(0.014, 0.004, ring)
			c = mix(c, trim * (fur if kind != "yunlu" else (0.8 + 0.4 * noise(p, 200, 2))[:, None]), m)
			if kind != "yunlu":
				c = mix(c, trim * fur, step(0.0, 0.02, t - (0.79 if kind == "kurk" else 0.73)) * (x > 0.2) * on_arm)
			if kind == "kurk":
				c = mix(c, trim * fur, step(low + 0.078, low + 0.066, z) * (1 - on_arm))
				c = mix(c, trim * fur, step(0.020, 0.012, x) * front)
		if kind == "kadin":
			b = step(0.024, 0.021, np.abs(z - 1.065)) * (1 - on_arm)
			c = mix(c, button * (0.8 + 0.4 * noise(p, 120, 2))[:, None], b)
			buckle = np.maximum(np.abs(p[:, 0]) - 0.024, np.abs(z - 1.065) - 0.025)
			c = mix(c, V(0.72, 0.58, 0.30), step(0.001, -0.001, np.abs(buckle + 0.004) - 0.004) * (y < 0) * (1 - on_arm))
		if kind != "kurk":
			for bx, bz in buttons(kind):
				r = np.hypot(p[:, 0] - bx, z - bz)
				size = 0.0125 if kind in ("kaban", "palto", "kadin") else 0.010
				c = c * (1 - 0.45 * np.exp(-((r - size) / 0.003) ** 2) * front)[:, None]
				face = button * (1.0 + 0.9 * step(-size, size, z - bz + (p[:, 0] - bx) * 0.5) - 0.35 * (r < size * 0.35))[:, None]
				c = mix(c, face, step(size, size - 0.002, r) * front)
		return c
	return f


def legs_field(kind):
	def f(p):
		q = mirror(p)
		x, y, z = q.T
		thin = kind in ("corap", "valenki_corap")
		a, b, c = (0.074, 0.050, 0.036) if thin else (0.092, 0.070, 0.040) if kind == "dar" else (0.092, 0.073, 0.066)  # dar: çizme içine giren paça
		d = join(rod(q, (0.088, 0.012, 0.88), KNEE, a, b), rod(q, KNEE, ANKLE, b, c), 0.01)
		if thin:
			d = join(d, egg(q, (0.100, 0.030, 0.36), (0.046, 0.054, 0.11)), 0.02)
		d = join(d, egg(q, (0, 0.012, 0.90), (0.150, 0.110, 0.09)), 0.02)
		if not thin:
			d = d - 0.012 * (noise(q, (10, 10, 24), 2) - 0.5) * (1 + step(0.32, 0.12, z))
		return np.maximum(np.maximum(d, 0.075 - z), z - 0.95)
	return f


def legs_colour(kind, rgb):
	def f(p, n):
		q = mirror(p)
		c = rgb * (0.82 + 0.34 * noise(p, 260, 2))[:, None] * (0.85 + 0.3 * noise(p, 9, 2))[:, None]
		if kind not in ("corap", "valenki_corap"):
			c = c * (1 - 0.35 * np.exp(-((q[:, 0] - 0.10) / 0.0025) ** 2))[:, None]
			c = c * (1 - 0.25 * step(0.30, 0.08, q[:, 2]) * noise(p, 18, 2))[:, None]
		return c
	return f


def shoes_field(kind):
	def f(p):
		q = mirror(p)
		x, y, z = q.T
		top = {"bot": 0.17, "cizme": 0.40, "valenki": 0.36, "topuk": 0.33}[kind]
		slim = kind == "topuk"
		w = {"valenki": 0.058, "topuk": 0.043}.get(kind, 0.050)
		foot = join(egg(q, (0.106, -0.090, 0.052), (w, 0.088, 0.044 if kind != "valenki" else 0.056)), egg(q, (0.102, 0.010, 0.062), (w * 0.88, 0.064, 0.058)), 0.04)
		shaft = rod(q, (0.102, 0.018, 0.08), (0.099, 0.012, top), *{"topuk": (0.047, 0.055), "bot": (0.050, 0.050), "cizme": (0.066, 0.092), "valenki": (0.058, 0.072)}[kind])
		if kind == "valenki":
			shaft = shaft - 0.006
		d = join(foot, np.maximum(shaft, z - top), 0.03)
		d = d - 0.006 * (noise(q, (10, 10, 40), 2) - 0.5)
		d = np.maximum(d, 0.012 - z)
		sole = np.maximum(join(egg(q, (0.106, -0.088, 0.02), (w + 0.004, 0.094, 0.06)), egg(q, (0.102, 0.012, 0.02), (w * 0.92, 0.068, 0.06)), 0.04), np.maximum(z - 0.024, -z))
		return np.minimum(d, sole)
	return f


def shoes_colour(kind, rgb):
	def f(p, n):
		q = mirror(p)
		x, y, z = q.T
		c = rgb * (0.78 + 0.44 * noise(p, 40 if kind != "valenki" else 130, 3))[:, None]
		c = c * (1 + 0.5 * step(0.4, 1.0, n[:, 2]) * (kind != "valenki"))[:, None]
		if kind == "bot":
			for k in range(5):
				h = 0.098 + 0.022 * k
				c = c * (1 - 0.6 * np.exp(-((z - h - 0.2 * np.abs(x - 0.102)) / 0.0025) ** 2) * step(0.028, 0.022, np.abs(x - 0.102)) * (y < 0))[:, None]
		c = mix(c, V(0.10, 0.09, 0.085) if kind != "valenki" else V(0.14, 0.13, 0.13), step(0.026, 0.022, z if kind != "valenki" else z - 0.012))
		snow = step(0.10, 0.02, z) * step(0.50, 0.68, noise(p, 34, 3))
		return mix(c, V(0.78, 0.81, 0.85), 0.55 * snow)
	return f


def _hand_frame():
	a, b = V(*ELBOW), V(*WRIST)
	down = (b - a) / np.linalg.norm(b - a)
	fwd = V(0, -1, 0) - down * (V(0, -1, 0) @ down)
	fwd /= np.linalg.norm(fwd)
	return np.stack([np.cross(fwd, down) * 1.0, fwd, down], 1)


def hand_field(glove=False):
	m = _hand_frame()
	if (m[:, 0] @ V(1, 0, 0)) < 0:
		m[:, 0] *= -1
	fat = 0.0022 if glove else 0.0
	def f(p):
		q = (p - V(*WRIST)) @ m  # x dışa, y öne, z parmak ucuna
		d = block(q, (0, 0.002, 0.050), (0.0145, 0.037, 0.046), 0.013)
		d = join(d, rod(q, (0, 0, -0.03), (0, 0, 0.03), 0.026, 0.026), 0.015)
		for k, (y, length) in enumerate(((0.029, 0.066), (0.010, 0.075), (-0.009, 0.070), (-0.026, 0.056))):
			mid, end = 0.092 + length * 0.52, 0.092 + length * 0.86
			finger = join(rod(q, (0.001, y, 0.088), (-0.009, y * 0.96, mid), 0.0098, 0.0088), rod(q, (-0.009, y * 0.96, mid), (-0.030, y * 0.92, end), 0.0088, 0.0076), 0.003)
			d = join(d, finger, 0.0035)
		d = join(d, join(rod(q, (-0.004, 0.030, 0.026), (-0.014, 0.052, 0.062), 0.014, 0.0105), rod(q, (-0.014, 0.052, 0.062), (-0.022, 0.052, 0.094), 0.0105, 0.008), 0.004), 0.010)
		return d - fat
	return f


def hand_colour(rgb, glove=False):
	m = _hand_frame()
	def f(p, n):
		q = (p - V(*WRIST)) @ m
		c = rgb * (0.92 + 0.16 * noise(p, 90, 2))[:, None]
		if not glove:
			c = c * (1 - (0.35 * step(0.075, 0.10, q[:, 2]) * noise(p, 60, 2))[:, None] * V(0.1, 0.55, 0.5))
		return c
	return f


def neck_scarf_field(p):
	x, y, z = p.T
	a = np.arctan2(x, -(y - 0.026))
	r = np.hypot(x, (y - 0.026) * 1.02)
	def loop(radius, height, fat, tilt):
		return np.hypot(r - radius, (z - height - tilt * np.cos(a)) * 0.62) - fat
	d = np.minimum(loop(0.094, 1.470, 0.022, -0.016), loop(0.110, 1.438, 0.023, -0.030))
	d = join(d, egg(p, (0.022, -0.104, 1.425), (0.032, 0.022, 0.030)), 0.01)
	t = np.clip((1.42 - z) / 0.26, 0, 1)
	tail = block(p, (0.038, 0, 1.29), (0.036, 0.30, 0.135), 0.004)
	tail = np.maximum(tail, np.abs(y + 0.140 - 0.022 * step(1.36, 1.44, z)) - 0.009)
	d = join(d, tail, 0.010)
	return d - 0.004 * np.sin(a * 5 + z * 130) * step(1.40, 1.43, z)


def neck_scarf_colour(rgb, stripe=None):
	def f(p, n):
		x, y, z = p.T
		a = np.arctan2(x, -(y - 0.026))
		rib = np.where(z > 1.41, np.sin(z * 620 + 2 * np.sin(a * 3)), np.sin(x * 620))
		c = rgb * (0.82 + 0.16 * rib + 0.3 * (noise(p, 200, 2) - 0.4))[:, None]
		if stripe is not None:
			for h in (1.19, 1.215):
				c = mix(c, stripe * (0.85 + 0.15 * rib)[:, None], step(0.006, 0.005, np.abs(z - h)))
		return c * (1 - 0.5 * step(1.172, 1.160, z) * (np.sin(x * 500) > 0))[:, None]
	return f


# --- eşyalar (sapın ortası 0,0,0; aşağı doğru asılı) -----------------------------------------------------

def bag_field(kind):
	def f(p):
		x, y, z = p.T
		if kind == "bavul":
			d = block(p, (0, 0, -0.215), (0.070, 0.245, 0.165), 0.018)
			d = np.minimum(d, np.maximum(block(p, (0, 0, -0.215), (0.074, 0.249, 0.169), 0.018), np.abs(np.abs(y) - 0.14) - 0.014))
			handle = np.maximum(np.abs(np.hypot(y / 1.5, z + 0.052) - 0.046) - 0.007, np.abs(x) - 0.010)
			return np.minimum(d, np.maximum(handle, -0.06 - z))
		if kind == "canta":
			d = egg(np.stack([x, y, z * 1.0], 1), (0, 0, -0.29), (0.062, 0.125, 0.092))
			d = join(d, block(p, (0, 0, -0.24), (0.030, 0.10, 0.045), 0.02), 0.03)
			d = np.minimum(d, block(p, (0, 0, -0.198), (0.012, 0.094, 0.009), 0.004))
			handle = np.hypot(np.hypot(y / 0.55, (z + 0.20) / 1.15) - 0.166, x) - 0.007
			return np.minimum(d, np.maximum(handle * 0.7, -0.20 - z))
		if kind == "file":  # kareli pazar çantası
			d = block(p, (0, 0, -0.30), (0.105, 0.185, 0.165), 0.03) - 0.014 * (noise(p, 12, 2) - 0.5)
			handle = np.hypot(np.hypot(y / 0.75, (z + 0.13) / 1.0) - 0.13, np.abs(x) - 0.018) - 0.008
			return np.minimum(d, np.maximum(handle * 0.7, -0.16 - z))
		d = np.maximum(np.hypot(x, z + 0.24) - 0.135, np.abs(y) - 0.27)  # torba
		d = join(d, egg(p, (0, 0, -0.24), (0.14, 0.30, 0.14)), 0.03) - 0.016 * (noise(p, (14, 9, 14), 2) - 0.5)
		handle = np.hypot(np.hypot(y / 0.9, (z + 0.13)) - 0.125, x) - 0.010
		return np.minimum(d, np.maximum(handle * 0.7, -0.14 - z))
	return f


def bag_colour(kind, rgb, second):
	def f(p, n):
		x, y, z = p.T
		c = rgb * (0.70 + 0.55 * noise(p, 45, 3))[:, None]
		if kind == "bavul":
			strap = step(0.0165, 0.0145, np.abs(np.abs(y) - 0.14))
			c = mix(c, second * (0.8 + 0.4 * noise(p, 90, 2))[:, None], strap)
			corner = np.maximum(np.abs(np.abs(y) - 0.245), np.abs(np.abs(z + 0.215) - 0.165))
			c = mix(c, second * 0.9, step(0.045, 0.043, corner))
			c = c * (1 - 0.6 * np.exp(-((x) / 0.0025) ** 2))[:, None]
			lock = np.maximum(np.abs(np.abs(y) - 0.14) - 0.012, np.abs(z + 0.085) - 0.012)
			c = mix(c, V(0.70, 0.62, 0.42), step(0.001, -0.001, lock) * (np.abs(x) > 0.05))
			wear = step(0.55, 0.75, noise(p, 22, 3)) * step(0.05, 0.02, corner)
			c = mix(c, rgb * 1.6, 0.5 * wear)
		elif kind == "canta":
			c = mix(c, V(0.72, 0.60, 0.34), step(-0.209, -0.205, z) * step(-0.186, -0.190, z))
			c = c * (1 + 0.35 * step(0.3, 1.0, n[:, 2]))[:, None]
		elif kind == "file":
			u = np.where(np.abs(n[:, 0]) > 0.6, y, x)
			g = lambda t: ((t * 18) % 1 < 0.5).astype(np.float32)
			c = mix(c, second, 0.55 * g(u))
			c = mix(c, second, 0.55 * g(z))
			c = mix(c, V(0.2, 0.2, 0.22), step(-0.135, -0.125, z))
		else:
			c = c * (1 - 0.35 * np.exp(-((np.abs(y) - 0.13) / 0.004) ** 2))[:, None]
			c = mix(c, second, step(0.022, 0.019, np.abs(np.abs(y) - 0.13)) * 0.9)
		return c
	return f
