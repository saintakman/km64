"""Korvan garının modüler parçaları. Ölçüler oyunun eksenlerindedir: y yukarı, metre; her parçanın dibi y = 0.

    python parcalar.py <çıktı klasörü> [görüntü.png]
Çıktı: gar.json (parça -> sayılar) ve gar.bin. Köşe başına: konum, normal, uv (metreden, döşenir), renk (rgb = boya x ortam gölgesi, a = doku sırası / 255)."""
import json, math, os, sys
import bpy, bmesh
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from dokular import LAYERS

SPAN = {"tahta": 1.2, "boyali_tahta": 1.1, "demir": 1.4, "siva": 3.0, "tugla": 1.6, "deri": 0.8, "bavul_yesil": 0.8, "kareli": 0.7, "cuval": 0.7,
	"kar": 1.6, "pas": 1.0, "emaye": 1.0, "peron": 3.6, "sandik": 0.9, "kagit": 0.5, "cinko": 0.9}
PARTS = {}


def g(x, y, z):
	return Vector((x, -z, y))


class Part:
	"""Yüzeyler tek ağda toplanır; her yüzün dokusu ve boyası vardır."""

	def __init__(self, name):
		self.mesh, self.turn, self.rng = bmesh.new(), Matrix.Identity(4), np.random.default_rng(len(PARTS) + 7)
		self.layer = self.mesh.faces.layers.int.new("doku")
		self.tint = self.mesh.faces.layers.float_vector.new("boya")
		self.uv = self.mesh.loops.layers.uv.new("UVMap")
		PARTS[name] = self

	def _take(self, piece, layer, tint, along=None):
		"""Parçayı ekler; doku her yüze en yakın eksenden, metreyle serilir. along: dokunun boyuna gideceği eksen (0 x, 1 y, 2 z)."""
		piece.normal_update()
		shift = self.rng.uniform(0, 1, 2)
		at = {}
		for v in piece.verts:
			at[v] = self.mesh.verts.new(self.turn @ v.co)
		for f in piece.faces:
			n = [abs(f.normal.x), abs(f.normal.z), abs(f.normal.y)]        # oyun ekseni
			axis = n.index(max(n))
			others = [a for a in (0, 1, 2) if a != axis]
			up = along if along in others else (1 if 1 in others else 2)
			side = next(a for a in others if a != up)
			try:
				new = self.mesh.faces.new([at[v] for v in f.verts])
			except ValueError:
				continue
			new[self.layer] = LAYERS.index(layer)
			new[self.tint] = tint
			new.smooth = True
			for loop, old in zip(new.loops, f.verts):
				p = (old.co.x, old.co.z, -old.co.y)
				loop[self.uv].uv = (p[side] / SPAN[layer] + shift[0], -p[up] / SPAN[layer] + shift[1])
		piece.free()

	def box(self, layer, at, size, tint=(1, 1, 1), bevel=0.012, turn=(0, 0, 0), along=None):
		m = bmesh.new()
		bmesh.ops.create_cube(m, size=1.0)
		for v in m.verts:
			v.co = Vector((v.co.x * size[0], v.co.y * size[2], v.co.z * size[1]))
		if bevel:
			bmesh.ops.bevel(m, geom=m.edges[:], offset=min(bevel, min(size) * 0.4), segments=1, affect="EDGES")
		if along is None:
			along = int(np.argmax(size))
		# uzun parça bölünür: ortam gölgesi yalnızca birleşme yerinde kalsın
		way = [Vector((1, 0, 0)), Vector((0, 0, 1)), Vector((0, 1, 0))][int(np.argmax(size))]
		long = max(size)
		if long > 0.9 and bevel:
			for cut in [-long / 2 + 0.16, long / 2 - 0.16] + list(np.linspace(-long / 2, long / 2, int(long / 0.8) + 2)[1:-1]):
				bmesh.ops.bisect_plane(m, geom=m.verts[:] + m.edges[:] + m.faces[:], plane_co=way * float(cut), plane_no=way)
		self._place(m, at, turn, layer, tint, along)

	def _place(self, m, at, turn, layer, tint, along):
		# önce dokuyu ser, sonra çevir: eğik parçada doku parçayla döner
		keep = self.turn
		self.turn = keep @ Matrix.Translation(g(*at)) @ (Matrix.Rotation(turn[1], 4, "Z") @ Matrix.Rotation(-turn[2], 4, "Y") @ Matrix.Rotation(turn[0], 4, "X"))
		self._take(m, layer, tint, along)
		self.turn = keep

	def lathe(self, layer, at, profile, tint=(1, 1, 1), sides=10, turn=(0, 0, 0)):
		"""profile: [(yarıçap, yükseklik)]"""
		m = bmesh.new()
		rings = [[m.verts.new((r * math.cos(a), r * math.sin(a), h)) for a in np.linspace(0, math.tau, sides, endpoint=False)] for r, h in profile]
		for a, b in zip(rings, rings[1:]):
			for i in range(sides):
				j = (i + 1) % sides
				m.faces.new((a[i], a[j], b[j], b[i]))
		m.faces.new(rings[-1])
		m.faces.new(rings[0][::-1])
		self._place(m, at, turn, layer, tint, 1)

	def tube(self, layer, path, radius, tint=(1, 1, 1), sides=6):
		points = [g(*p) for p in path]
		m = bmesh.new()
		rings, up = [], Vector((0.13, 0.97, 0.21))
		for i, p in enumerate(points):
			d = (points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]).normalized()
			u = d.cross(up).normalized(); v = d.cross(u)
			r = radius[i] if isinstance(radius, (list, tuple)) else radius
			rings.append([m.verts.new(p + u * r * math.cos(a) + v * r * math.sin(a)) for a in np.linspace(0, math.tau, sides, endpoint=False)])
		for a, b in zip(rings, rings[1:]):
			for i in range(sides):
				j = (i + 1) % sides
				m.faces.new((a[i], a[j], b[j], b[i]))
		m.faces.new(rings[-1]); m.faces.new(rings[0][::-1])
		bmesh.ops.recalc_face_normals(m, faces=m.faces[:])
		self._take(m, layer, tint)

	def lump(self, layer, at, size, tint=(1, 1, 1), rough=0.12, flat=True, seed=0, detail=2):
		"""Kar yığını, denk, çuval."""
		m = bmesh.new()
		bmesh.ops.create_icosphere(m, subdivisions=detail, radius=1.0)
		r = np.random.default_rng(seed + 11)
		for v in m.verts:
			k = 1 + r.normal(0, rough)
			v.co = Vector((v.co.x * size[0] * k, v.co.y * size[2] * k, v.co.z * size[1] * k))
			if flat and v.co.z < 0:
				v.co.z *= 0.1
		self._place(m, at, (0, 0, 0), layer, tint, 1)


def arc(start, end, bend, steps=6):
	"""İki nokta arasında kavis; bend orta noktanın kayması."""
	a, b, c = np.array(start, float), np.array(end, float), np.array(bend, float)
	return [tuple(a + (b - a) * t + c * 4 * t * (1 - t)) for t in np.linspace(0, 1, steps)]


GREEN, DARK, SNOW = (0.95, 1.0, 0.95), (0.5, 0.5, 0.52), (1, 1, 1)


def sundurma_diregi():
	p = Part("sundurma_diregi")
	p.box("demir", (0, 0.16, 0), (0.4, 0.32, 0.4), DARK, 0.03)
	p.lathe("demir", (0, 0.32, 0), [(0.17, 0), (0.17, 0.05), (0.12, 0.1), (0.1, 0.4), (0.12, 0.44), (0.09, 0.5), (0.075, 2.5), (0.1, 2.55), (0.085, 2.6), (0.14, 2.76), (0.14, 2.82)], GREEN, 10)
	p.box("demir", (0.35, 3.24, 0), (4.3, 0.16, 0.12), GREEN)
	for side, reach in ((-1, 1.35), (1, 1.6)):
		p.tube("demir", arc((0.07 * side, 2.2, 0), (reach * side, 3.16, 0), (-0.3 * side, 0.16, 0)), 0.032, GREEN)
		p.tube("demir", arc((0.07 * side, 2.62, 0), (reach * 0.62 * side, 3.16, 0), (-0.14 * side, 0.1, 0)), 0.022, GREEN)
		ring = [(side * (0.42 + 0.13 * math.cos(a)), 2.98 + 0.13 * math.sin(a), 0) for a in np.linspace(0, math.tau, 9)]
		p.tube("demir", ring, 0.018, GREEN, 5)
	for side in (-1, 1):
		p.tube("demir", arc((0, 2.4, 0.07 * side), (0, 3.16, 1.1 * side), (0, 0.12, -0.24 * side)), 0.026, GREEN)
	p.lump("kar", (0, 0.32, 0), (0.24, 0.07, 0.24), SNOW, 0.1)


def sundurma_cati():
	"""Altı metrelik açıklık. z = 0 ortası; x direğe göredir."""
	p = Part("sundurma_cati")
	for z in (-3, -1.5, 0, 1.5):
		p.box("demir", (0.35, 3.36, z), (4.3, 0.1, 0.07), GREEN, 0)
	for x in (-1.5, -0.2, 1.1, 2.3):
		p.box("tahta", (x, 3.42, 0), (0.09, 0.07, 6.0), (0.8, 0.8, 0.8), 0, along=2)
	p.box("boyali_tahta", (0.35, 3.475, 0), (4.5, 0.04, 6.0), (0.95, 0.98, 0.92), 0, along=0)
	p.box("cinko", (0.35, 3.52, 0), (4.7, 0.05, 6.0), (0.8, 0.8, 0.8), 0, along=0)
	# saçak: dişli tahta
	n = 30
	for i in range(n):
		z = -3 + (i + 0.5) * 6 / n
		drop = 0.3 if i % 2 else 0.22
		p.box("boyali_tahta", (-1.93, 3.5 - drop / 2, z), (0.03, drop, 6 / n - 0.012), (0.95, 1.0, 0.95) if i % 2 else (0.85, 0.9, 0.86), 0, along=1)
	p.box("demir", (-1.95, 3.52, 0), (0.09, 0.08, 6.0), GREEN, 0.02)
	# kar örtüsü: kenarı yumuşak, taşar
	m = bmesh.new()
	r = np.random.default_rng(5)
	xs = [-2.04, -2.0, -1.7, -0.6, 0.6, 1.7, 2.6]
	hs = [0.0, 0.15, 0.24, 0.27, 0.24, 0.27, 0.22]
	rows = 13
	grid = [[m.verts.new(g(x, 3.545 + h * (1 + (r.normal(0, 0.12) if 0 < j < rows - 1 and h else 0)), -3 + 6 * j / (rows - 1))) for x, h in zip(xs, hs)] for j in range(rows)]
	for a, b in zip(grid, grid[1:]):
		for i in range(len(xs) - 1):
			m.faces.new((a[i], b[i], b[i + 1], a[i + 1]))
	p._take(m, "kar", SNOW)
	# buz sarkıtları
	for i in range(15):
		z = r.uniform(-2.9, 2.9); h = r.uniform(0.06, 0.26)
		p.lathe("emaye", (-1.99, 3.5, z), [(0.004, -h), (0.02, 0)], (0.75, 0.88, 1.05), 4)


def sarkit_lamba():
	p = Part("sarkit_lamba")          # y = 0 asılma noktası
	p.tube("demir", [(0, 0, 0), (0, -0.42, 0)], 0.012, DARK, 5)
	p.lathe("demir", (0, -0.62, 0), [(0.25, 0), (0.24, 0.02), (0.13, 0.13), (0.05, 0.18), (0.04, 0.24)], GREEN, 12)


def lamba_diregi():
	p = Part("lamba_diregi")
	p.lathe("demir", (0, 0, 0), [(0.2, 0), (0.2, 0.12), (0.13, 0.2), (0.12, 0.7), (0.14, 0.75), (0.08, 0.86), (0.06, 3.6), (0.08, 3.64), (0.05, 3.7), (0.045, 4.1)], DARK, 10)
	p.tube("demir", arc((0, 3.75, 0), (-1.12, 4.28, 0), (-0.05, 0.28, 0), 9), 0.03, DARK)
	p.tube("demir", arc((0, 3.3, 0), (-0.6, 4.2, 0), (0.16, -0.08, 0), 7), 0.018, DARK)
	p.lathe("demir", (-1.15, 4.1, 0), [(0.3, 0), (0.29, 0.03), (0.16, 0.13), (0.06, 0.2), (0.03, 0.26)], GREEN, 12)
	p.lump("kar", (-1.15, 4.23, 0), (0.17, 0.09, 0.17), SNOW, 0.06)
	p.lump("kar", (0.03, 0, 0.02), (0.42, 0.16, 0.4), SNOW, 0.12)


def bank():
	p = Part("bank")        # oturan -x'e bakar; oturak üstü 0.47
	for i, x in enumerate((-0.2, -0.07, 0.06, 0.18)):
		p.box("tahta", (x, 0.445, 0), (0.115, 0.045, 2.0), (1.15, 1.1, 1.05), 0.012, along=2)
	for i, (x, y) in enumerate(((0.25, 0.6), (0.285, 0.74), (0.32, 0.88))):
		p.box("tahta", (x, y, 0), (0.035, 0.115, 2.0), (1.1, 1.05, 1.0), 0.01, turn=(0, 0, -0.24), along=2)
	for z in (-0.86, 0.86):
		p.tube("demir", arc((-0.25, 0.0, z), (-0.2, 0.42, z), (0.09, 0, 0)), 0.026, DARK)
		p.tube("demir", arc((0.28, 0.0, z), (0.2, 0.42, z), (-0.1, 0, 0)), 0.026, DARK)
		p.tube("demir", [(0.2, 0.41, z), (0.27, 0.62, z), (0.36, 0.95, z)], 0.024, DARK)
		p.box("demir", (0, 0.405, z), (0.5, 0.035, 0.05), DARK, 0)
		p.tube("demir", arc((-0.24, 0.42, z), (0.29, 0.68, z), (-0.1, 0.14, 0)), 0.02, DARK)
	p.lump("kar", (0.14, 0.462, 0.92), (0.13, 0.05, 0.1), SNOW, 0.1)


def bavul(name, layer, size, tint, straps, corners=True):
	"""Ayakta duran bavul; sapı yukarıda."""
	p = Part(name)
	w, h, d = size
	p.box(layer, (0, h / 2, 0), (w, h, d), tint, 0.03)
	p.box(layer, (0, h / 2, d * 0.12), (w + 0.008, h + 0.008, 0.012), tuple(t * 0.45 for t in tint), 0)
	for x in straps:
		p.box("deri", (x * w, h / 2, 0), (0.04, h + 0.02, d + 0.02), (0.55, 0.5, 0.5), 0.006)
		p.box("emaye", (x * w, h * 0.78, d / 2 + 0.014), (0.05, 0.045, 0.012), (0.8, 0.62, 0.3), 0.004)
	if corners:
		for x in (-1, 1):
			for y in (0, 1):
				p.box("deri", (x * (w / 2 - 0.035), 0.035 + y * (h - 0.07), 0), (0.08, 0.08, d + 0.012), (0.45, 0.42, 0.42), 0.015)
	p.tube("deri", arc((-0.08, h, 0), (0.08, h, 0), (0, 0.05, 0), 5), 0.013, (0.5, 0.45, 0.45), 5)
	p.box("kagit", (w * 0.2, h * 0.45, d / 2 + 0.003), (w * 0.22, h * 0.2, 0.004), (1.1, 1.05, 0.95), 0)


def denk():
	p = Part("denk")
	p.lump("kareli", (0, 0.24, 0), (0.34, 0.26, 0.27), (1, 1, 1), 0.06, False, 3)
	for a in (0.5, 2.1, 3.9, 5.2):
		p.tube("kareli", arc((0, 0.44, 0), (0.17 * math.cos(a), 0.55, 0.17 * math.sin(a)), (0, 0.05, 0), 4), [0.05, 0.05, 0.04, 0.02], (0.9, 0.9, 0.9), 5)


def cuval():
	p = Part("cuval")
	p.lathe("cuval", (0, 0, 0), [(0.2, 0), (0.27, 0.08), (0.28, 0.3), (0.24, 0.52), (0.1, 0.64), (0.07, 0.68), (0.13, 0.76)], (1, 1, 1), 9)
	p.tube("deri", [(0.075 * math.cos(a), 0.675, 0.075 * math.sin(a)) for a in np.linspace(0, math.tau, 9)], 0.014, (0.7, 0.6, 0.5), 5)


def sandik():
	p = Part("sandik")
	p.box("sandik", (0, 0.27, 0), (0.78, 0.5, 0.5), (0.85, 0.82, 0.8), 0.008)
	for z in (-0.255, 0.255):
		for y in (0.07, 0.47):
			p.box("sandik", (0, y, z), (0.82, 0.09, 0.025), (1.05, 1, 0.95), 0.005)
		for x in (-0.36, 0.36):
			p.box("sandik", (x, 0.27, z * 1.03), (0.09, 0.5, 0.022), (1.05, 1, 0.95), 0.005, along=1)
	for x in (-0.395, 0.395):
		p.box("demir", (x, 0.36, 0), (0.03, 0.03, 0.18), DARK, 0.008)
	p.box("kagit", (0.05, 0.28, 0.258), (0.2, 0.14, 0.004), (1.1, 1.05, 1), 0)


def el_arabasi():
	p = Part("el_arabasi")      # boyu z
	for x in (-0.32, -0.16, 0, 0.16, 0.32):
		p.box("boyali_tahta", (x, 0.5, 0), (0.15, 0.04, 1.7), (1, 0.95, 0.85), 0.008, along=2)
	for z in (-0.72, 0.72):
		p.box("tahta", (0, 0.455, z), (0.84, 0.07, 0.09), (0.8, 0.8, 0.8), 0.008, along=0)
	for x in (-0.4, 0.4):
		p.box("demir", (x, 0.44, 0), (0.04, 0.09, 1.72), DARK, 0.006)
	for z in (-0.52, 0.52):
		p.tube("demir", [(-0.44, 0.2, z), (0.44, 0.2, z)], 0.02, DARK)
		for x in (-0.42, 0.42):
			ring = [(x, 0.2 + 0.18 * math.sin(a), z + 0.18 * math.cos(a)) for a in np.linspace(0, math.tau, 13)]
			p.tube("demir", ring, 0.024, DARK, 5)
			for a in (0, math.pi / 3, 2 * math.pi / 3):
				c, s = 0.17 * math.cos(a), 0.17 * math.sin(a)
				p.tube("demir", [(x, 0.2 + s, z + c), (x, 0.2 - s, z - c)], 0.012, DARK, 4)
			p.box("demir", (x * 0.9, 0.31, z), (0.03, 0.2, 0.05), DARK, 0)
	for x in (-0.3, 0.3):
		p.tube("demir", arc((x, 0.5, 0.82), (x, 1.05, 1.02), (0, 0, 0.05), 5), 0.018, DARK)
	p.tube("tahta", [(-0.34, 1.05, 1.02), (0.34, 1.05, 1.02)], 0.022, (1, 1, 1))


def ates_varili():
	p = Part("ates_varili")
	p.lathe("pas", (0, 0, 0), [(0.27, 0.02), (0.285, 0.04), (0.28, 0.27), (0.295, 0.29), (0.28, 0.31), (0.28, 0.56), (0.295, 0.58), (0.28, 0.6), (0.28, 0.84), (0.295, 0.86), (0.26, 0.86), (0.25, 0.74)], (0.75, 0.72, 0.72), 14)
	for i, a in enumerate((0.2, 1.4, 2.7, 4.0, 5.3)):
		p.tube("tahta", [(0.16 * math.cos(a), 0.7, 0.16 * math.sin(a)), (0.2 * math.cos(a + 2.4), 1.0 + 0.05 * i, 0.2 * math.sin(a + 2.4))], 0.026, (0.35, 0.3, 0.3), 5)


def pencere():
	"""Pencere çerçevesi: söve, denizlik, üst silme, denizlikte kar. Orta y = 0, duvar yüzü x = 0, dışarısı -x."""
	p = Part("pencere")
	for z in (-0.68, 0.68):
		p.box("siva", (-0.05, 0.02, z), (0.1, 1.76, 0.17), (1.35, 1.32, 1.25), 0.012)
	p.box("siva", (-0.07, 0.95, 0), (0.14, 0.16, 1.7), (1.35, 1.32, 1.25), 0.012, along=2)
	p.box("siva", (-0.1, 1.06, 0), (0.22, 0.07, 1.86), (1.4, 1.36, 1.3), 0.015, along=2)
	p.box("siva", (-0.075, 0.95, 0), (0.17, 0.24, 0.2), (1.4, 1.36, 1.3), 0.02)
	p.box("siva", (-0.11, -0.9, 0), (0.24, 0.09, 1.7), (1.3, 1.26, 1.2), 0.015, along=2)
	p.lump("kar", (-0.13, -0.865, 0), (0.1, 0.09, 0.78), SNOW, 0.1, detail=3)
	p.lump("kar", (-0.12, 1.09, 0), (0.1, 0.07, 0.9), SNOW, 0.1, detail=3)


def paye():
	"""Pencere aralarındaki yarım ayak: tuğla dip, sıvalı gövde, başlık. Boy 6.6."""
	p = Part("paye")
	p.box("tugla", (-0.07, 0.6, 0), (0.18, 1.2, 0.5), (0.95, 0.95, 0.95), 0.012)
	p.box("siva", (-0.09, 1.24, 0), (0.24, 0.1, 0.58), (1.3, 1.26, 1.2), 0.02)
	p.box("siva", (-0.045, 3.9, 0), (0.12, 5.3, 0.4), (1.15, 1.12, 1.08), 0.015)
	p.box("siva", (-0.08, 6.6, 0), (0.22, 0.16, 0.54), (1.3, 1.26, 1.2), 0.03)
	p.lump("kar", (-0.13, 1.28, 0), (0.08, 0.06, 0.26), SNOW, 0.08)


def kar_yigini():
	p = Part("kar_yigini")
	for i, (x, z, s) in enumerate(((0, 0, 0.75), (0.3, 0.7, 0.55), (-0.2, -0.65, 0.5))):
		p.lump("kar", (x, 0, z), (s, s * 0.62, s * 0.95), (0.96, 0.97, 1), 0.07, seed=i, detail=3)
	p.tube("tahta", [(0.1, 0.3, 0.1), (-0.25, 1.45, -0.15)], 0.017, (1.1, 1, 0.9))
	p.box("cinko", (0.13, 0.33, 0.12), (0.26, 0.34, 0.02), (1, 1, 1), 0.004, turn=(0, 0.6, -0.3))


def cop_kovasi():
	p = Part("cop_kovasi")
	p.lathe("cinko", (0, 0, 0), [(0.15, 0), (0.2, 0.5), (0.215, 0.51), (0.215, 0.54), (0.18, 0.54), (0.17, 0.4)], (0.8, 0.8, 0.8), 12)
	p.lump("kagit", (0.02, 0.46, 0.01), (0.14, 0.09, 0.13), (0.9, 0.9, 0.9), 0.2, seed=2)


def tezgah():
	"""Kulübe gövdesi: tahta kaplama, yan duvarlar, raf, kavisli çinko saçak, karı. Satıcı +x tarafta durur; boyu z = 2.5."""
	p = Part("tezgah")
	for i in range(8):
		p.box("boyali_tahta", (-0.4, 0.46, -1.05 + i * 0.3), (0.04, 0.88, 0.285), (1, 1, 1) if i % 2 else (0.88, 0.92, 0.88), 0.01, along=1)
	p.box("tahta", (-0.42, 0.08, 0), (0.06, 0.16, 2.44), (0.6, 0.6, 0.6), 0.01, along=2)
	p.box("tahta", (-0.05, 0.93, 0), (0.96, 0.055, 2.56), (1.35, 1.25, 1.1), 0.014, along=2)
	for z in (-1.22, 1.22):
		p.box("boyali_tahta", (0.35, 0.46, z), (1.5, 0.92, 0.05), (0.9, 0.94, 0.9), 0.008, along=1)
		for x in (-0.38, 1.12):
			p.box("tahta", (x, 1.18, z), (0.08, 2.36, 0.08), (0.8, 0.75, 0.7), 0.012, along=1)
		p.tube("demir", arc((-0.38, 1.72, z), (-0.92, 2.1, z), (-0.04, -0.1, 0), 5), 0.016, DARK, 5)
	p.box("boyali_tahta", (1.14, 1.75, 0), (0.04, 1.2, 2.44), (0.8, 0.84, 0.8), 0, along=1)
	for y in (1.35, 1.75):
		p.box("tahta", (1.0, y, 0), (0.24, 0.03, 2.3), (1, 0.95, 0.9), 0.006, along=2)
	curve = [(-1.0, 2.06), (-0.7, 2.27), (-0.2, 2.44), (0.4, 2.5), (1.25, 2.46)]
	for (x0, y0), (x1, y1) in zip(curve, curve[1:]):
		a = math.atan2(y1 - y0, x1 - x0); long = math.hypot(x1 - x0, y1 - y0)
		p.box("cinko", ((x0 + x1) / 2, (y0 + y1) / 2, 0), (long + 0.02, 0.03, 2.8), (0.95, 0.95, 0.95), 0, turn=(0, 0, a), along=0)
		if x1 > -0.6:
			p.box("kar", ((x0 + x1) / 2, (y0 + y1) / 2 + 0.07, 0), (long + 0.03, 0.12, 2.74), SNOW, 0.04, turn=(0, 0, a))
	for i in range(9):
		z = -1.3 + i * 0.325; h = 0.05 + 0.13 * ((i * 7) % 5) / 5
		p.lathe("emaye", (-1.0, 2.05, z), [(0.003, -h), (0.016, 0)], (0.75, 0.88, 1.05), 4)


def soba():
	"""Tezgâhın yanındaki teneke soba ve borusu."""
	p = Part("soba")
	p.box("pas", (0, 0.42, 0), (0.44, 0.5, 0.5), (0.45, 0.42, 0.42), 0.02)
	for x in (-0.17, 0.17):
		for z in (-0.2, 0.2):
			p.box("demir", (x, 0.09, z), (0.04, 0.18, 0.04), DARK, 0)
	p.tube("pas", [(0.06, 0.66, 0), (0.06, 2.75, 0)], 0.055, (0.5, 0.48, 0.48), 8)
	p.lathe("pas", (0.06, 2.75, 0), [(0.05, 0), (0.1, 0.06), (0.02, 0.14)], (0.5, 0.48, 0.48), 8)
	p.lathe("cinko", (-0.06, 0.67, 0.1), [(0.1, 0), (0.12, 0.05), (0.1, 0.16), (0.04, 0.19), (0.02, 0.22)], (1.1, 1.1, 1.1), 10)


MAKE = [sundurma_diregi, sundurma_cati, sarkit_lamba, lamba_diregi, bank, denk, cuval, sandik, el_arabasi, ates_varili, pencere, paye, kar_yigini, cop_kovasi, tezgah, soba,
	lambda: bavul("bavul_kahve", "deri", (0.62, 0.42, 0.2), (1, 1, 1), (-0.28, 0.28)),
	lambda: bavul("bavul_yesil", "bavul_yesil", (0.74, 0.5, 0.24), (1, 1, 1), (-0.3, 0.3)),
	lambda: bavul("bavul_kucuk", "deri", (0.46, 0.32, 0.16), (0.6, 0.45, 0.45), (0.0,), False)]


def _finish(part):
	"""Kenarları keskinleştirir, köşelere ortam gölgesi hesaplar."""
	bm = part.mesh
	bm.normal_update(); bm.edges.index_update()
	mesh = bpy.data.meshes.new("p")
	bm.to_mesh(mesh)
	mesh.set_sharp_from_angle(angle=math.radians(42))
	soft = LAYERS.index("kar")
	snowy = {}
	for f in bm.faces:
		for e in f.edges:
			snowy[e.index] = snowy.get(e.index, True) and f[part.layer] == soft
	for e in mesh.edges:
		if snowy.get(e.index):
			e.use_edge_sharp = False
	tree = BVHTree.FromBMesh(bm, epsilon=0.0)
	mesh.calc_loop_triangles()
	r = np.random.default_rng(1)
	rays = r.normal(size=(40, 3)); rays /= np.linalg.norm(rays, axis=1)[:, None]
	normals = np.empty(len(mesh.loops) * 3, np.float32); mesh.corner_normals.foreach_get("vector", normals); normals = normals.reshape(-1, 3)
	layer, tint = mesh.attributes["doku"].data, mesh.attributes["boya"].data
	uv = mesh.uv_layers.active.data
	out, index = {}, []
	rows = []
	seen = {}
	for t in mesh.loop_triangles:
		face = t.polygon_index
		for loop in reversed(t.loops):          # Godot'ta ön yüz saat yönündedir
			v = mesh.loops[loop].vertex_index
			n = Vector(normals[loop])
			key = (v, tuple(np.round(normals[loop] * 40).astype(int)), layer[face].value, tuple(np.round(uv[loop].uv, 3)), tuple(tint[face].vector))
			if key not in out:
				k = (v, key[1])
				if k not in seen:
					at = mesh.vertices[v].co + n * 0.015
					hit = 0.0
					total = 0.0
					for ray in rays:
						d = Vector(ray)
						w = d.dot(n)
						if w <= 0.05:
							continue
						total += w
						far = tree.ray_cast(at, d, 0.7)[3]
						ground = at.z / -d.z if d.z < -0.05 and at.z > -0.02 else 9
						near = min(far if far is not None else 9, ground if part.grounded else 9)
						if near < 0.7:
							hit += w * (1 - near / 0.7) ** 0.6
					seen[k] = 1 - 0.72 * hit / max(total, 1e-6)
				ao = seen[k]
				c = np.array(tint[face].vector) * ao
				out[key] = len(rows)
				p = mesh.vertices[v].co
				rows.append([p.x, p.z, -p.y, n.x, n.z, -n.y, uv[loop].uv[0], uv[loop].uv[1], *(c * 0.5), layer[face].value / 255])
			index.append(out[key])
	return np.array(rows, "<f4"), np.array(index, "<i4")


if __name__ == "__main__":
	for make in MAKE:
		make()
	blob, about = [], {}
	for name, part in PARTS.items():
		part.grounded = name not in ("sarkit_lamba", "sundurma_cati", "pencere")
		rows, index = _finish(part)
		about[name] = [len(rows), len(index)]
		blob += [rows.tobytes(), index.tobytes()]
		print(name, len(rows), len(index) // 3, flush=True)
	os.makedirs(sys.argv[1], exist_ok=True)
	open(f"{sys.argv[1]}/gar.bin", "wb").write(b"".join(blob))
	json.dump(about, open(f"{sys.argv[1]}/gar.json", "w"))
