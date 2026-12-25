"""Garların modüler parçaları. Ölçüler oyunun eksenlerindedir: y yukarı, metre; her parçanın dibi y = 0.

    python parcalar.py <çıktı klasörü> [görüntü.png]
Çıktı: gar.json (parça -> sayılar) ve gar.bin. Köşe başına: konum, normal, uv (metreden, döşenir), renk (rgb = boya x ortam gölgesi, a = doku sırası / 255)."""
import json, math, os, sys
import bpy, bmesh
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from dokular import LAYERS

SPAN = {"tahta": 1.2, "boyali_tahta": 1.1, "demir": 1.4, "siva": 3.0, "tugla": 1.6, "deri": 0.8, "bavul_yesil": 0.8, "kareli": 0.7, "cuval": 0.7,
	"kar": 1.6, "pas": 1.0, "emaye": 1.0, "peron": 3.6, "sandik": 0.9, "kagit": 0.5, "cinko": 0.9,
	"kutuk": 2.4, "beton": 3.0, "komur": 2.2, "tas": 2.4, "igne": 1.0, "huskabugu": 0.8}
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


# --- Taşra garları ---

WHITE = (1.0, 1.0, 1.0)
TIN = (0.8, 0.8, 0.8)


def poly(p, layer, points, faces, tint=WHITE, along=None):
	"""Elle verilen yüzeyler; oyun eksenleri. Yüzler dışa döndürülür."""
	m = bmesh.new()
	v = [m.verts.new(g(*q)) for q in points]
	for f in faces:
		m.faces.new([v[i] for i in f])
	bmesh.ops.recalc_face_normals(m, faces=m.faces[:])
	p._take(m, layer, tint, along)


def gable(p, layer, x0, x1, y, half, rise, tint=WHITE, along=1):
	"""Alınlık: x0-x1 arası üçgen prizma, sırtı x boyunca."""
	poly(p, layer, [(x0, y, -half), (x0, y, half), (x0, y + rise, 0), (x1, y, -half), (x1, y, half), (x1, y + rise, 0)],
		[(0, 1, 2), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)], tint, along)


def pitched(p, x0, x1, y, half, rise, over=0.35, thick=0.05, snow=0.2):
	"""Sırtı x boyunca giden beşik çatı: tahta, üstünde kalın kar, saçakta buz."""
	a = math.atan2(rise, half); long = math.hypot(half, rise) + over
	mid, wide = (x0 + x1) / 2, x1 - x0
	for side in (-1, 1):
		c, s = math.cos(a), math.sin(a)
		z, h = side * long / 2 * c, y + rise - long / 2 * s
		p.box("tahta", (mid, h + 0.03, z), (wide, thick, long), (0.7, 0.68, 0.66), 0, turn=(side * a, 0, 0), along=0)
		p.box("kar", (mid, h + 0.03 + (thick + snow) / 2 / c, z), (wide - 0.06, snow, long - 0.02), SNOW, snow * 0.38, turn=(side * a, 0, 0))
		for i in range(int(wide / 0.5)):
			p.lathe("emaye", (x0 + 0.25 + i * 0.5, y - over * s + 0.02, side * (half + over * c)), [(0.003, -0.08 - 0.05 * ((i * 7) % 4)), (0.018, 0)], (0.75, 0.88, 1.05), 4)


def pencere_ahsap():
	"""Oyma söveli ahşap pencere; ölçüler pencere() ile aynı."""
	p = Part("pencere_ahsap")
	for z in (-0.68, 0.68):
		p.box("emaye", (-0.04, 0, z), (0.07, 1.7, 0.16), (0.9, 0.95, 1.0), 0.01)
		p.box("emaye", (-0.05, -0.98, z), (0.06, 0.24, 0.1), (0.9, 0.95, 1.0), 0.02)
	p.box("emaye", (-0.05, 0.92, 0), (0.09, 0.2, 1.62), (0.9, 0.95, 1.0), 0.012)
	poly(p, "emaye", [(-0.08, 1.02, -0.72), (-0.08, 1.02, 0.72), (-0.08, 1.3, 0), (0, 1.02, -0.72), (0, 1.02, 0.72), (0, 1.3, 0)], [(0, 1, 2), (3, 4, 5), (1, 2, 5, 4), (2, 0, 3, 5)], (0.8, 0.88, 0.95))
	for i in range(7):
		p.box("emaye", (-0.1, 0.83, -0.66 + i * 0.22), (0.03, 0.1, 0.1), (0.85, 0.9, 0.95), 0.02, turn=(math.pi / 4, 0, 0))
	p.box("emaye", (-0.09, -0.87, 0), (0.18, 0.06, 1.64), (0.9, 0.95, 1.0), 0.012)
	p.lump("kar", (-0.1, -0.845, 0), (0.09, 0.08, 0.76), SNOW, 0.1, detail=3)
	p.tube("kar", [(-0.05, 1.04, -0.74), (-0.05, 1.33, 0), (-0.05, 1.04, 0.74)], [0.04, 0.065, 0.04], SNOW, 6)


def pencere_beton():
	p = Part("pencere_beton")
	for z in (-0.7, 0.7):
		p.box("beton", (-0.06, 0, z), (0.12, 1.9, 0.2), (1.25, 1.25, 1.25), 0.01)
	p.box("beton", (-0.1, 0.96, 0), (0.2, 0.16, 1.7), (1.3, 1.3, 1.3), 0.012, along=2)
	p.box("beton", (-0.1, -0.9, 0), (0.22, 0.1, 1.64), (1.2, 1.2, 1.2), 0.012, along=2)
	p.lump("kar", (-0.12, -0.855, 0), (0.1, 0.08, 0.76), SNOW, 0.1, detail=3)
	p.lump("kar", (-0.1, 1.035, 0), (0.1, 0.07, 0.86), SNOW, 0.1, detail=3)
	for i in range(5):      # parmaklık
		p.tube("demir", [(-0.09, -0.8, -0.44 + i * 0.22), (-0.09, 0.86, -0.44 + i * 0.22)], 0.011, DARK, 4)


def paye_beton():
	p = Part("paye_beton")
	p.box("beton", (-0.1, 0.5, 0), (0.26, 1.0, 0.56), (0.9, 0.9, 0.9), 0.02, along=1)
	p.box("beton", (-0.06, 3.7, 0), (0.16, 5.6, 0.4), (1.1, 1.1, 1.1), 0.015, along=1)
	p.box("beton", (-0.1, 6.58, 0), (0.28, 0.2, 0.6), (1.2, 1.2, 1.2), 0.02)
	p.lump("kar", (-0.16, 1.0, 0), (0.07, 0.06, 0.24), SNOW, 0.08)


def paye_ahsap():
	p = Part("paye_ahsap")
	p.box("emaye", (-0.03, 3.3, 0), (0.07, 6.6, 0.2), (0.8, 0.88, 0.92), 0.01, along=1)


def kapi():
	"""İki kanatlı tahta kapı, üstünde teneke siperli lamba. Duvar yüzü x = 0, dibi y = 0."""
	p = Part("kapi")
	for side in (-1, 1):
		z = side * 0.42
		p.box("boyali_tahta", (-0.04, 1.2, z), (0.07, 2.4, 0.82), (0.95, 0.85, 0.75), 0.012, along=1)
		for y in (0.5, 1.75):
			p.box("boyali_tahta", (-0.085, y, z), (0.03, 0.75 if y < 1 else 1.0, 0.56), (0.75, 0.68, 0.6), 0.012, along=1)
		p.box("demir", (-0.1, 1.15, side * 0.1), (0.05, 0.26, 0.03), (1.4, 1.2, 0.8), 0.008)
		p.box("tahta", (-0.05, 1.24, side * 0.92), (0.12, 2.5, 0.16), (1.2, 1.15, 1.05), 0.012, along=1)
	p.box("tahta", (-0.06, 2.54, 0), (0.15, 0.17, 2.04), (1.2, 1.15, 1.05), 0.015, along=2)
	p.box("beton", (-0.35, 0.02, 0), (0.7, 0.16, 2.2), (0.8, 0.8, 0.82), 0.02, along=2)


def sacak():
	"""Kapının üstündeki küçük beşik sundurma; duvardan -x'e çıkar, dibi kapıyla aynı yerde."""
	p = Part("sacak")
	pitched(p, -1.0, 0.0, 2.85, 1.35, 0.62, 0.2, 0.05, 0.16)
	gable(p, "boyali_tahta", -0.92, -0.86, 2.86, 1.25, 0.56, (0.95, 1, 0.95))
	for z in (-1.2, 1.2):
		p.box("tahta", (-0.5, 2.82, z), (0.95, 0.1, 0.1), (0.9, 0.85, 0.8), 0.01)
		p.tube("tahta", arc((-0.02, 2.05, z), (-0.8, 2.78, z), (-0.05, -0.1, 0), 5), 0.04, (0.8, 0.75, 0.7), 6)


def kar_sacagi():
	"""Çatı kenarından sarkan kar ve buz; boyu z = 2."""
	p = Part("kar_sacagi")
	r = np.random.default_rng(3)
	for i in range(4):
		p.lump("kar", (0, 0, -0.75 + i * 0.5), (0.2, 0.15 + 0.03 * (i % 2), 0.36), SNOW, 0.05, False, i)
	for i in range(7):
		h = r.uniform(0.1, 0.42)
		p.lathe("emaye", (-0.1 + r.uniform(-0.03, 0.05), -0.08, -0.9 + i * 0.29), [(0.004, -h), (0.024, 0)], (0.75, 0.88, 1.05), 4)


def cam():
	"""Karlı çam, 9 m."""
	p = Part("cam")
	p.tube("tahta", [(0, 0, 0), (0.02, 4.5, 0), (0, 8.4, 0)], [0.2, 0.11, 0.03], (0.55, 0.5, 0.5), 6)
	r = np.random.default_rng(8)
	n = 9
	for k in range(7):
		y, reach = 1.3 + k * 1.08, 2.15 * (1 - k / 7.6) ** 0.85
		turn = r.uniform(0, 6)
		for layer, lift, grow, tint in (("igne", 0.0, 1.0, (1, 1, 1)), ("kar", 0.1, 0.74, (0.95, 0.97, 1))):
			pts = [(0, y + reach * 0.62 + lift, 0)]
			for i in range(n * 2):
				a = turn + i * math.pi / n
				q = reach * grow * (1.0 if i % 2 == 0 else 0.58) * r.uniform(0.88, 1.1)
				pts.append((q * math.cos(a), y - q * 0.2 + lift + (0.0 if i % 2 == 0 else 0.12) + (1 - grow) * reach * 0.3, q * math.sin(a)))
			faces = [(0, i + 1, (i + 1) % (n * 2) + 1) for i in range(n * 2)]
			if layer == "igne":
				pts.append((0, y + 0.1, 0)); last = len(pts) - 1
				faces += [(last, i + 1, (i + 1) % (n * 2) + 1) for i in range(n * 2)]
				poly(p, layer, pts, faces, tint, 1)
			else:
				m = bmesh.new(); v = [m.verts.new(g(*q)) for q in pts]
				for f in faces:
					m.faces.new([v[i] for i in f][::-1])
				m.normal_update()
				m.faces.ensure_lookup_table()
				if m.faces[0].normal.z < 0:
					bmesh.ops.reverse_faces(m, faces=m.faces[:])
				p._take(m, layer, tint)
	p.lump("kar", (0, 0, 0), (0.8, 0.2, 0.8), SNOW, 0.08)


def hus():
	"""Çıplak huş, 7 m."""
	p = Part("hus")
	r = np.random.default_rng(12)
	p.tube("huskabugu", [(0, 0, 0), (0.08, 2.4, 0.03), (0.0, 4.6, -0.05), (0.1, 7.0, 0)], [0.13, 0.1, 0.065, 0.02], WHITE, 7)
	for i in range(13):
		h = 2.4 + i * 0.34; a = i * 2.4 + r.uniform(-0.4, 0.4); long = (7.6 - h) * 0.36
		tip = (long * math.cos(a), h + long * 0.85, long * math.sin(a))
		p.tube("huskabugu", arc((0.03, h, 0), tip, (0, 0.12, 0), 3), [0.03, 0.018, 0.007], (0.6, 0.55, 0.55), 4)
		for k in (-0.7, 0.7):
			q = (tip[0] + 0.4 * long * math.cos(a + k), tip[1] - 0.05, tip[2] + 0.4 * long * math.sin(a + k))
			p.tube("tahta", [tuple(0.55 * np.array(tip) + 0.45 * np.array((0.03, h, 0))), q], [0.013, 0.004], (0.35, 0.3, 0.32), 3)
	p.lump("kar", (0, 0, 0), (0.5, 0.15, 0.5), SNOW, 0.08)


def tomruk_yigini():
	"""Kesilmiş tomruklar; boyu z = 6."""
	p = Part("tomruk_yigini")
	r = np.random.default_rng(4)
	for row in range(4):
		for i in range(6 - row):
			x, y, q = -1.5 + i * 0.6 + row * 0.3, 0.32 + row * 0.51, r.uniform(0.25, 0.31)
			p.lathe("tahta", (x, y, r.uniform(-0.2, 0.2) - 3), [(q, 0), (q * 0.97, 6)], (0.62, 0.55, 0.5), 9, turn=(math.pi / 2, 0, 0))
			for side in (-1, 1):
				p.lathe("sandik", (x, y, side * 3.21), [(q * 0.93, -0.012), (q * 0.9, 0.012)], (1.25, 1.15, 1.0), 9, turn=(math.pi / 2, 0, 0))
	for z in (-2.2, 0, 2.2):
		p.lump("kar", (0, 2.02, z), (0.85, 0.16, 1.25), SNOW, 0.06, detail=2, seed=int(z * 3) + 9)
	for x in (-1.95, 1.95):
		for z in (-1.8, 1.8):
			p.tube("tahta", [(x, 0, z), (x * 1.02, 1.7, z)], 0.07, (0.7, 0.62, 0.55), 6)


def ev():
	"""Kütük ev: kalkanı -x'e (hatta) bakar. Pencereler z = -1.9, 0, 1.9; y = 1.65."""
	p = Part("ev")
	p.box("tas", (2.6, 0.2, 0), (5.3, 0.5, 6.5), (0.9, 0.9, 0.9), 0.03, along=1)
	p.box("kutuk", (2.6, 1.75, 0), (5.0, 2.7, 6.2), WHITE, 0.01, along=1)
	for x in (0.02, 5.18):
		for z in (-3.18, 3.18):
			for i in range(5):
				p.lathe("sandik", (x, 0.7 + i * 0.55, z - 0.17), [(0.13, 0), (0.13, 0.34)], (0.9, 0.8, 0.7), 7, turn=(math.pi / 2, 0, 0))
	gable(p, "boyali_tahta", -0.02, 5.1, 3.1, 3.1, 2.1, (0.9, 0.95, 0.9))
	pitched(p, -0.7, 5.5, 3.1, 3.2, 2.2, 0.5, 0.06, 0.3)
	for z in (-1.9, 0, 1.9):
		for side in (-0.52, 0.52):
			p.box("emaye", (0.06, 1.65, z + side), (0.08, 1.3, 0.14), (0.85, 0.95, 1.05), 0.01)
			p.box("boyali_tahta", (0.05, 1.65, z + side * 1.55), (0.05, 1.2, 0.36), (1.1, 1.0, 0.8), 0.01, along=1)
		p.box("emaye", (0.05, 2.36, z), (0.1, 0.16, 1.3), (0.85, 0.95, 1.05), 0.012)
		p.box("emaye", (0.04, 0.98, z), (0.14, 0.08, 1.26), (0.85, 0.95, 1.05), 0.012)
		p.lump("kar", (0.02, 1.01, z), (0.07, 0.06, 0.55), SNOW, 0.08)
	p.box("emaye", (-0.05, 4.1, 0), (0.06, 0.62, 0.62), (0.85, 0.95, 1.05), 0.02)
	p.box("tugla", (3.4, 5.4, 0.9), (0.6, 1.8, 0.6), WHITE, 0.02, along=1)
	p.lump("kar", (3.4, 6.28, 0.9), (0.34, 0.12, 0.34), SNOW, 0.05)
	for z in (-2.6, 2.4):
		p.lump("kar", (-0.25, 0, z), (0.55, 0.5, 1.1), SNOW, 0.08, detail=2, seed=int(z * 2) + 9)


def odun():
	"""İstiflenmiş yakacak odun; boyu z = 1.6."""
	p = Part("odun")
	r = np.random.default_rng(6)
	for row in range(5):
		for i in range(9 - row % 2):
			q = r.uniform(0.075, 0.095)
			p.lathe("sandik" if (row + i) % 3 else "tahta", (-0.22, 0.09 + row * 0.165, -0.7 + i * 0.175 + 0.08 * (row % 2)), [(q, 0), (q, -0.44)], (0.95, 0.85, 0.75), 6, turn=(0, 0, math.pi / 2))
	p.lump("kar", (0, 0.86, 0), (0.24, 0.1, 0.78), SNOW, 0.08)


def fici():
	p = Part("fici")
	p.lathe("tahta", (0, 0, 0), [(0.23, 0), (0.29, 0.22), (0.3, 0.42), (0.29, 0.62), (0.23, 0.84), (0.2, 0.84), (0.2, 0.8)], (1.05, 1, 0.95), 14)
	for y, r in ((0.12, 0.27), (0.28, 0.3), (0.58, 0.3), (0.73, 0.268)):
		p.lathe("demir", (0, y - 0.02, 0), [(r, 0), (r + 0.004, 0.045)], DARK, 14)
	p.lump("kar", (0, 0.8, 0), (0.2, 0.08, 0.2), SNOW, 0.06)


def varil():
	p = Part("varil")
	p.lathe("pas", (0, 0, 0), [(0.28, 0), (0.29, 0.02), (0.28, 0.28), (0.295, 0.3), (0.28, 0.32), (0.28, 0.58), (0.295, 0.6), (0.28, 0.62), (0.29, 0.88), (0.27, 0.88), (0.26, 0.86)], (0.6, 0.75, 0.85), 14)
	p.lump("kar", (0, 0.86, 0), (0.25, 0.09, 0.25), SNOW, 0.06)


def su_kulesi():
	"""Tuğla ayak, tahta kazan, sivri çatı; 14 m."""
	p = Part("su_kulesi")
	p.lathe("tugla", (0, 0, 0), [(2.35, 0), (2.3, 0.6), (2.05, 0.7), (1.8, 7.4), (2.0, 7.6), (2.35, 8.1)], (0.9, 0.88, 0.88), 14)
	p.lathe("boyali_tahta", (0, 8.1, 0), [(2.5, 0), (2.75, 0.1), (2.7, 3.2), (2.8, 3.3)], (0.95, 0.9, 0.8), 14)
	for y in (8.4, 9.7, 11.0):
		p.lathe("demir", (0, y, 0), [(2.76, 0), (2.78, 0.1), (2.74, 0.1)], DARK, 14)
	p.lathe("tahta", (0, 11.35, 0), [(3.2, 0), (3.15, 0.08), (0.3, 2.3)], (0.6, 0.58, 0.56), 14)
	p.lathe("kar", (0, 11.45, 0), [(3.1, 0), (3.12, 0.18), (1.6, 1.45), (0.2, 2.45)], SNOW, 14)
	for a in np.linspace(0, math.tau, 14, endpoint=False):
		p.tube("tahta", [(1.95 * math.cos(a), 7.3, 1.95 * math.sin(a)), (2.6 * math.cos(a), 8.2, 2.6 * math.sin(a))], 0.07, (0.7, 0.65, 0.6), 5)
	p.tube("demir", [(-2.0, 7.9, 0.9), (-2.3, 6.4, 1.0), (-2.4, 3.4, 1.0), (-3.0, 3.1, 1.0)], 0.12, DARK, 8)
	for i in range(18):      # merdiven
		p.box("demir", (-0.2, 0.6 + i * 0.4, 2.22 - i * 0.015), (0.5, 0.03, 0.03), DARK, 0)
	p.lump("kar", (0, 0, 0), (3.1, 0.5, 3.1), SNOW, 0.05, detail=3)


def tel_diregi():
	"""Dikenli tel direği: beton, ucu perona (-x) eğik. Teller y = 0.45 + 0.38 i."""
	p = Part("tel_diregi")
	p.box("beton", (0, 1.35, 0), (0.15, 2.7, 0.15), (1.0, 1.0, 1.02), 0.02, along=1)
	p.box("beton", (-0.17, 2.88, 0), (0.11, 0.56, 0.12), (1.0, 1.0, 1.02), 0.015, turn=(0, 0, 0.7), along=1)
	for i in range(6):
		p.lathe("emaye", (-0.09, 0.42 + i * 0.38, 0), [(0.03, 0), (0.045, 0.03), (0.03, 0.06)], WHITE, 6)
	p.lump("kar", (0, 0, 0), (0.26, 0.16, 0.26), SNOW, 0.08)


def kulube():
	"""Nöbetçi kulübesi: çizgili boyalı tahta, penceresi -x'e bakar."""
	p = Part("kulube")
	for i in range(6):
		p.box("boyali_tahta" if i % 2 else "emaye", (0, 0.2 + i * 0.35, 0), (1.3, 0.35, 1.3), (0.9, 0.95, 0.8) if i % 2 else (0.62, 0.16, 0.14), 0.01, along=1)
	for z in (-0.42, 0.42):
		p.box("tahta", (-0.67, 1.5, z), (0.06, 0.78, 0.08), (1.1, 1.05, 1), 0.01)
	for y in (1.13, 1.87):
		p.box("tahta", (-0.68, y, 0), (0.08, 0.08, 0.92), (1.1, 1.05, 1), 0.01)
	p.box("tahta", (0, 2.2, 0), (1.7, 0.08, 1.7), (0.7, 0.65, 0.6), 0.02)
	p.box("kar", (0, 2.33, 0), (1.66, 0.2, 1.66), SNOW, 0.07)
	p.lathe("demir", (0.35, 2.3, 0.3), [(0.07, 0), (0.07, 0.6), (0.12, 0.62), (0.02, 0.75)], DARK, 8)
	p.lump("kar", (0.6, 0, 0.6), (0.4, 0.3, 0.5), SNOW, 0.08)


def bariyer():
	"""Kollu bariyer; kol z = 0'dan +z'ye 4.2 m, y = 1."""
	p = Part("bariyer")
	p.box("beton", (0, 0.5, -0.15), (0.3, 1.0, 0.3), (1, 1, 1), 0.02, along=1)
	for i in range(9):
		p.box("emaye", (-0.02, 1.02, -0.05 + i * 0.49), (0.09, 0.11, 0.49), WHITE if i % 2 else (0.75, 0.16, 0.13), 0)
	p.box("pas", (0, 1.02, -0.62), (0.26, 0.34, 0.5), (0.6, 0.6, 0.6), 0.03)
	p.box("demir", (0, 0.5, 4.25), (0.08, 1.0, 0.08), DARK, 0.01)


def gozetleme():
	"""Gözetleme kulesi: çapraz direkler, kapalı balkon, projektör yeri (-1.55, 8.7, 0.5)."""
	p = Part("gozetleme")
	wood = (0.75, 0.7, 0.66)
	for x in (-1, 1):
		for z in (-1, 1):
			p.tube("tahta", [(x * 1.45, 0, z * 1.45), (x * 1.1, 7.3, z * 1.1)], 0.13, wood, 6)
	for y, w in ((2.4, 1.34), (4.8, 1.22)):
		for k in (-1, 1):
			p.box("tahta", (k * w, y, 0), (0.09, 0.14, w * 2), wood, 0)
			p.box("tahta", (0, y, k * w), (w * 2, 0.14, 0.09), wood, 0)
			for low, high in ((0.1, 2.3), (2.5, 4.7)):
				if low < y < high + 0.2:
					p.tube("tahta", [(k * w, low, -w), (k * w, high, w)], 0.05, wood, 5)
					p.tube("tahta", [(-w, low, k * w), (w, high, k * w)], 0.05, wood, 5)
	p.box("tahta", (0, 7.25, 0), (3.3, 0.14, 3.3), wood, 0.01)
	for k in (-1, 1):
		p.box("boyali_tahta", (k * 1.5, 7.85, 0), (0.07, 1.15, 3.0), WHITE, 0, along=1)
		p.box("boyali_tahta", (0, 7.85, k * 1.5), (3.0, 1.15, 0.07), WHITE, 0, along=1)
		for j in (-1, 1):
			p.box("tahta", (k * 1.48, 8.8, j * 1.48), (0.12, 3.1, 0.12), wood, 0.01)
	pitched(p, -2.0, 2.0, 9.95, 1.7, 0.75, 0.35, 0.05, 0.22)
	gable(p, "boyali_tahta", -1.5, 1.5, 9.95, 1.6, 0.7, (0.8, 0.85, 0.8))
	p.lathe("demir", (-1.75, 8.7, 0.5), [(0.2, 0), (0.32, 0.36), (0.3, 0.36), (0.24, 0.3)], DARK, 12, turn=(0, 0, math.pi / 2))
	for i in range(18):
		p.box("tahta", (1.42 - i * 0.012, 0.3 + i * 0.4, 0), (0.05, 0.05, 0.55), wood, 0)
	for z in (-0.28, 0.28):
		p.tube("tahta", [(1.5, 0, z), (1.24, 7.3, z)], 0.035, wood, 4)
	p.lump("kar", (0, 0, 0), (1.9, 0.35, 1.9), SNOW, 0.06, detail=2)


def kamyon():
	"""Brandalı askerî kamyon; burnu -z, tekerler y = 0."""
	p = Part("kamyon")
	paint, dim = (1.05, 1.0, 0.7), (0.8, 0.78, 0.55)
	green = "demir"
	for x in (-0.42, 0.42):
		p.box("demir", (x, 0.78, 0), (0.14, 0.2, 6.6), DARK, 0)
	p.box(green, (0, 1.72, -2.05), (2.05, 1.5, 1.35), paint, 0.12)
	p.box(green, (0, 1.28, -3.1), (1.45, 0.82, 1.25), paint, 0.14)
	p.box("demir", (0, 1.22, -3.74), (1.1, 0.62, 0.05), DARK, 0.02)
	for i in range(6):
		p.box("demir", (-0.42 + i * 0.17, 1.22, -3.78), (0.05, 0.56, 0.03), paint, 0)
	p.box("demir", (0, 0.72, -3.95), (2.1, 0.2, 0.12), DARK, 0.03)
	for x in (-1, 1):
		p.tube(green, arc((x * 0.92, 0.75, -3.85), (x * 0.92, 0.8, -2.1), (0, 0.62, 0), 7), 0.13, paint, 6)
		p.lathe("emaye", (x * 0.82, 1.32, -3.8), [(0.15, 0), (0.17, 0.04), (0.1, 0.16)], (0.9, 0.85, 0.7), 10, turn=(math.pi / 2, 0, 0))
	for z in range(5):
		p.box("tahta", (0, 1.08, -1.1 + z * 0.9), (2.3, 0.1, 0.14), DARK, 0)
	for x in (-1.14, 1.14):
		for y in (1.25, 1.5, 1.75):
			p.box("boyali_tahta", (x, y, 1.05), (0.06, 0.21, 4.5), (1.0, 0.95, 0.7), 0.01, along=2)
	p.box("boyali_tahta", (0, 1.5, 3.3), (2.3, 0.75, 0.06), (1.0, 0.95, 0.7), 0.01, along=0)
	bow = [(-1.13, 1.8), (-1.1, 2.5), (-0.85, 2.9), (-0.4, 3.08), (0, 3.12), (0.4, 3.08), (0.85, 2.9), (1.1, 2.5), (1.13, 1.8)]
	zs = np.linspace(-1.2, 3.3, 11)
	pts = [(x * (1 - 0.03 * (j % 2)), y - 0.05 * (j % 2), z) for j, z in enumerate(zs) for x, y in bow]
	n = len(bow)
	faces = [(j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i) for j in range(10) for i in range(n - 1)]
	faces += [tuple(range(n)), tuple(range(10 * n, 11 * n))]
	poly(p, "cuval", pts, faces, (0.62, 0.72, 0.52))
	p.lump("kar", (0, 3.06, 1.05), (0.85, 0.12, 2.2), SNOW, 0.04, detail=3)
	p.lump("kar", (0, 1.66, -3.1), (0.6, 0.08, 0.5), SNOW, 0.06)
	p.lump("kar", (0, 2.45, -2.05), (0.9, 0.1, 0.55), SNOW, 0.06)
	for z in (-3.0, 1.2, 2.5):
		for x in (-0.98, 0.98):
			p.lathe("deri", (x - 0.17, 0.5, z), [(0.3, 0), (0.48, 0.02), (0.5, 0.08), (0.5, 0.26), (0.48, 0.32), (0.3, 0.34)], (0.2, 0.22, 0.26), 14, turn=(0, 0, -math.pi / 2))
			p.lathe("demir", (x + (0.16 if x > 0 else -0.2), 0.5, z), [(0.26, 0), (0.2, 0.04)], paint, 10, turn=(0, 0, -math.pi / 2))


def vagon():
	"""Kapalı yük vagonu; boyu z = 11.4, raya oturur."""
	p = Part("vagon")
	p.box("demir", (0, 1.02, 0), (2.3, 0.26, 11.4), DARK, 0)
	for i in range(19):
		z = -5.4 + i * 0.6
		if abs(z) > 1.4:
			for x in (-1.38, 1.38):
				p.box("tahta", (x, 2.45, z), (0.06, 2.6, 0.585), (1.0, 0.62, 0.5) if i % 3 else (0.85, 0.52, 0.42), 0, along=1)
	for z in (-5.7, 5.7):
		p.box("tahta", (0, 2.45, z), (2.8, 2.6, 0.06), (0.85, 0.52, 0.42), 0, along=1)
	for x in (-1, 1):
		for z in (-5.6, -3.5, -1.45, 1.45, 3.5, 5.6):
			p.box("demir", (x * 1.44, 2.45, z), (0.08, 2.7, 0.12), DARK, 0)
		for y in (1.2, 3.72):
			p.box("demir", (x * 1.45, y, 0), (0.08, 0.12, 11.4), DARK, 0)
		p.box("tahta", (x * 1.45, 2.42, 0.1), (0.07, 2.4, 2.7), (0.95, 0.7, 0.55), 0.01, along=1)
		p.tube("demir", [(x * 1.5, 1.3, -1.2), (x * 1.5, 3.55, 1.35)], 0.035, DARK, 4)
		p.box("demir", (x * 1.51, 2.3, -1.1), (0.05, 0.4, 0.06), (1.2, 1.1, 0.9), 0)
		p.tube("kar", [(x * 1.42, 3.86, -5.7), (x * 1.42, 3.86, 5.7)], 0.09, SNOW, 6)
	for (x0, y0), (x1, y1) in zip([(-1.46, 3.78), (-0.8, 4.08), (0, 4.18), (0.8, 4.08)], [(-0.8, 4.08), (0, 4.18), (0.8, 4.08), (1.46, 3.78)]):
		p.box("kar", ((x0 + x1) / 2, (y0 + y1) / 2, 0), (math.hypot(x1 - x0, y1 - y0) + 0.05, 0.16, 11.5), SNOW, 0.03, turn=(0, 0, math.atan2(y1 - y0, x1 - x0)))
	p.box("tahta", (0, 3.9, 0), (2.6, 0.28, 11.3), DARK, 0)
	for z in (-4.2, -3.0, 3.0, 4.2):
		for x in (-0.76, 0.76):
			p.lathe("pas", (x - 0.06, 0.46, z), [(0.44, 0), (0.46, 0.03), (0.42, 0.12)], (0.5, 0.5, 0.55), 14, turn=(0, 0, -math.pi / 2))
	for z in (-3.6, 3.6):
		for x in (-0.95, 0.95):
			p.box("demir", (x, 0.62, z), (0.12, 0.3, 1.9), DARK, 0.02)


def at():
	"""Koşumlu at; yüzü -z."""
	p = Part("at")
	coat, dark = (0.55, 0.5, 0.48), (0.28, 0.24, 0.24)
	p.tube("deri", [(0, 1.38, 0.98), (0, 1.4, 0.82), (0, 1.36, 0.45), (0, 1.3, 0.0), (0, 1.32, -0.45), (0, 1.36, -0.72), (0, 1.4, -0.86)], [0.12, 0.27, 0.32, 0.33, 0.31, 0.27, 0.14], coat, 10)
	p.tube("deri", [(0, 1.38, -0.6), (0, 1.72, -0.95), (0, 2.05, -1.2), (0, 2.2, -1.28)], [0.26, 0.18, 0.13, 0.1], coat, 8)
	p.tube("deri", [(0, 2.24, -1.16), (0, 2.18, -1.32), (0, 1.98, -1.58), (0, 1.86, -1.74), (0, 1.84, -1.78)], [0.09, 0.125, 0.09, 0.075, 0.04], coat, 8)
	for x in (-1, 1):
		p.tube("deri", [(x * 0.06, 2.28, -1.2), (x * 0.085, 2.42, -1.18)], [0.035, 0.008], coat, 4)
		p.tube("deri", [(x * 0.16, 1.3, -0.62), (x * 0.17, 0.98, -0.66), (x * 0.17, 0.58, -0.62), (x * 0.17, 0.52, -0.62), (x * 0.17, 0.12, -0.64), (x * 0.17, 0, -0.7)], [0.15, 0.1, 0.06, 0.066, 0.045, 0.07], coat, 6)
		p.tube("deri", [(x * 0.17, 1.35, 0.68), (x * 0.18, 0.98, 0.6), (x * 0.18, 0.62, 0.86), (x * 0.18, 0.54, 0.86), (x * 0.18, 0.12, 0.76), (x * 0.18, 0, 0.7)], [0.2, 0.14, 0.065, 0.066, 0.045, 0.07], coat, 6)
	p.tube("kagit", [(0, 2.36, -1.2), (0, 2.12, -1.04), (0, 1.8, -0.78), (0, 1.62, -0.55)], [0.05, 0.075, 0.07, 0.03], dark, 5)
	p.tube("kagit", arc((0, 1.5, 0.95), (0, 0.62, 1.12), (0, 0, 0.14), 5), [0.04, 0.07, 0.08, 0.06, 0.02], dark, 6)
	ring = [(0.3 * math.cos(a), 1.5 + 0.36 * math.sin(a), -0.68 - 0.2 * math.sin(a)) for a in np.linspace(0, math.tau, 13)]
	p.tube("deri", ring, 0.055, (0.45, 0.4, 0.4), 6)
	p.box("kareli", (0, 1.62, 0.12), (0.5, 0.05, 0.75), (1.1, 0.5, 0.45), 0.02)
	for x in (-1, 1):
		p.box("kareli", (x * 0.33, 1.38, 0.12), (0.03, 0.46, 0.75), (1.1, 0.5, 0.45), 0.01, turn=(0, 0, x * 0.12))
	arch = [(0.42 * math.cos(a), 1.55 + 0.9 * math.sin(a), -0.72) for a in np.linspace(0, math.pi, 9)]
	p.tube("tahta", arch, 0.032, (0.9, 0.45, 0.35), 6)


def kizak():
	"""Yük kızağı; oku -z'ye uzanır, at 3 m öndedir."""
	p = Part("kizak")
	for x in (-0.5, 0.5):
		p.tube("tahta", [(x, 0.42, -1.65), (x, 0.16, -1.45), (x, 0.05, -1.1), (x, 0.05, 1.5)], 0.045, WHITE, 6)
		p.tube("tahta", [(x * 0.84, 0.55, -1.3), (x * 0.84, 1.42, -3.7)], 0.032, WHITE, 5)
		for z in (-0.9, 0, 0.9):
			p.tube("tahta", [(x, 0.06, z), (x * 0.92, 0.42, z)], 0.035, WHITE, 5)
	for i in range(6):
		p.box("tahta", (-0.5 + i * 0.2, 0.45, 0), (0.18, 0.04, 2.6), WHITE, 0.008, along=2)
	for z in (-1.2, 1.25):
		p.box("tahta", (0, 0.68, z), (1.15, 0.4, 0.05), (0.9, 0.85, 0.8), 0.01, along=0)
	for x, z, k in ((-0.2, -0.75, 0), (0.25, -0.2, 1), (-0.15, 0.4, 2), (0.2, 0.9, 3)):
		p.lump("cuval", (x, 0.62, z), (0.36, 0.26, 0.34), WHITE, 0.05, False, k)
	p.lump("kar", (0, 0.82, 0.1), (0.4, 0.08, 0.8), SNOW, 0.08)


def yigin(name, layer, seed, snow):
	"""Dökülmüş kömür ya da taş yığını; yarıçapı 5, boyu 3."""
	p = Part(name)
	r = np.random.default_rng(seed)
	rings, n = 7, 20
	pts = [(0.3, 3.0, 0.1)]
	for k in range(1, rings + 1):
		for i in range(n):
			a = math.tau * (i + 0.5 * (k % 2)) / n
			q = 5 * k / rings * (1 + r.normal(0, 0.04))
			h = max(0.0, 3.0 * (1 - (k / rings)) ** 1.15 + r.normal(0, 0.1) * (k < rings))
			pts.append((q * math.cos(a), h, q * math.sin(a)))
	at_ = lambda k, i: 1 + (k - 1) * n + i % n
	faces = [(0, at_(1, i + 1), at_(1, i)) for i in range(n)]
	for k in range(1, rings):
		for i in range(n):
			s = k % 2
			faces += [(at_(k, i), at_(k, i + 1), at_(k + 1, i + s)), (at_(k, i + 1), at_(k + 1, i + 1 + s), at_(k + 1, i + s))] if s else [(at_(k, i), at_(k, i + 1), at_(k + 1, i)), (at_(k, i + 1), at_(k + 1, i + 1), at_(k + 1, i))]
	m = bmesh.new(); v = [m.verts.new(g(*q)) for q in pts]
	white = bmesh.new(); w = [white.verts.new(g(*q)) for q in pts]
	drift = noise_field(pts, seed)
	for f in faces:
		cold = np.mean([drift[i] for i in f]) > 1 - snow
		(white.faces.new([w[i] for i in f]) if cold else m.faces.new([v[i] for i in f]))
	for part, tex, tint in ((m, layer, WHITE), (white, "kar", SNOW)):
		part.normal_update()
		turn = [f for f in part.faces if f.normal.z < 0]
		bmesh.ops.reverse_faces(part, faces=turn)
		bmesh.ops.delete(part, geom=[q for q in part.verts if not q.link_faces], context="VERTS")
		p._take(part, tex, tint)
	for i in range(14):
		a, q = r.uniform(0, 6.3), r.uniform(4.2, 5.6)
		p.lump(layer, (q * math.cos(a), 0, q * math.sin(a)), (0.3, 0.26, 0.26), WHITE, 0.16, seed=i, detail=1)


def noise_field(points, seed):
	"""Noktalara yumuşak rastgele 0-1 değer (karın tuttuğu yerler)."""
	r = np.random.default_rng(seed + 40)
	p = np.array(points)
	v = sum(np.sin(p[:, 0] * r.uniform(0.5, 1.6) + p[:, 2] * r.uniform(-1.6, 1.6) + r.uniform(0, 6)) for _ in range(5))
	return np.argsort(np.argsort(v)) / len(v)


def baca():
	"""Fabrika bacası, 26 m."""
	p = Part("baca")
	p.box("tugla", (0, 1.6, 0), (4.4, 3.2, 4.4), (0.8, 0.78, 0.78), 0.05, along=1)
	p.lathe("tugla", (0, 3.2, 0), [(1.75, 0), (1.6, 0.6), (1.05, 21.4), (1.25, 21.7), (1.25, 22.4), (0.85, 22.4), (0.8, 21.6)], (0.8, 0.76, 0.74), 14)
	for y in (6, 11, 16, 21):
		p.lathe("demir", (0, 3.2 + y, 0), [(1.62 - y * 0.026, 0), (1.64 - y * 0.026, 0.16), (1.6 - y * 0.026, 0.16)], DARK, 14)


def fabrika():
	"""Testere dişi çatılı işlik: 16 (z) x 12 (x) x 9; ocak ağızları -x yüzünde."""
	p = Part("fabrika")
	p.box("beton", (0, 1.0, 0), (12.2, 2.0, 16.2), (0.8, 0.8, 0.8), 0.03, along=1)
	p.box("tugla", (0, 4.5, 0), (12, 5.2, 16), (0.75, 0.72, 0.72), 0.03, along=1)
	for z in (-8, -4, 0, 4, 8):
		p.box("beton", (-6.05, 3.6, z), (0.35, 7.2, 0.5), (0.9, 0.9, 0.9), 0.02, along=1)
	for i in range(4):
		z = -8 + i * 4
		poly(p, "beton", [(-6, 7.1, z), (-6, 7.1, z + 4), (-6, 9.2, z + 0.3), (6, 7.1, z), (6, 7.1, z + 4), (6, 9.2, z + 0.3)], [(0, 1, 2), (3, 4, 5), (1, 2, 5, 4), (2, 0, 3, 5)], (0.75, 0.75, 0.75), 1)
		a = math.atan2(2.1, 3.7)
		p.box("kar", (0, 8.27, z + 2.2), (12.1, 0.24, 4.2), SNOW, 0.08, turn=(a, 0, 0))
	p.tube("pas", [(-6.4, 6.2, -7.5), (-6.4, 6.2, 7.5)], 0.28, (0.7, 0.7, 0.7), 8)
	for z in (-5, 3):
		p.tube("pas", [(-6.4, 6.2, z), (-6.4, 0, z)], 0.18, (0.7, 0.7, 0.7), 8)


def pilon():
	"""Yüksek gerilim direği, 17 m; kolları z boyunca."""
	p = Part("pilon")
	steel = (0.85, 0.9, 0.95)
	levels = [(0, 1.5), (3.5, 1.15), (7, 0.8), (10.5, 0.48), (14, 0.36), (17, 0.08)]
	for (y0, a), (y1, b) in zip(levels, levels[1:]):
		for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
			p.tube("demir", [(x * a, y0, z * a), (x * b, y1, z * b)], 0.055, steel, 4)
			nx, nz = -z, x
			p.tube("demir", [(x * a, y0, z * a), (nx * b, y1, nz * b)], 0.03, steel, 3)
			p.tube("demir", [(x * b, y1, z * b), (nx * b, y1, nz * b)], 0.03, steel, 3)
	for y, reach in ((11, 3.4), (14, 2.6)):
		for side in (-1, 1):
			for x in (-0.35, 0.35):
				p.tube("demir", [(x, y, 0), (0, y + 0.1, side * reach)], 0.04, steel, 4)
			p.tube("demir", [(0, y + 1.4, 0), (0, y + 0.1, side * reach)], 0.03, steel, 4)
			p.lathe("emaye", (0, y - 0.75, side * reach), [(0.05, 0), (0.12, 0.1), (0.05, 0.2), (0.12, 0.35), (0.05, 0.45), (0.12, 0.6), (0.03, 0.8)], (0.6, 0.7, 0.75), 6)


def baraj():
	"""Baraj duvarının 16 m'lik dilimi (z boyunca); yüzü -x."""
	p = Part("baraj")
	poly(p, "beton", [(-7, 0, -8), (-7, 0, 8), (-1.5, 18, 8), (-1.5, 18, -8), (6, 0, -8), (6, 0, 8), (3, 18, 8), (3, 18, -8)], [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (0, 3, 7, 4), (1, 2, 6, 5)], (0.95, 0.97, 1), 1)
	for z in (-8, 0):
		poly(p, "beton", [(-9.2, 0, z - 0.8), (-9.2, 0, z + 0.8), (-2.6, 19, z + 0.8), (-2.6, 19, z - 0.8), (-6, 0, z - 0.8), (-6, 0, z + 0.8), (-1, 19, z + 0.8), (-1, 19, z - 0.8)], [(0, 1, 2, 3), (0, 3, 7, 4), (1, 2, 6, 5), (2, 3, 7, 6)], (1.1, 1.1, 1.12), 1)
	p.box("beton", (0.5, 18.9, 0), (4.4, 0.3, 16), (1.1, 1.1, 1.1), 0.03, along=2)
	p.box("kar", (0.5, 19.15, 0), (4.2, 0.24, 16), SNOW, 0.05)
	poly(p, "emaye", [(-6.7, 1.5, 2.2), (-6.7, 1.5, 5.8), (-1.7, 18, 5.8), (-1.7, 18, 2.2)], [(0, 1, 2, 3)], (0.7, 0.85, 1.05), 1)


def kuyu_kulesi():
	"""Maden kuyusunun kulesi: çarklar, eğik destek, tahta kapalı bant. Yüzü -x, 15 m."""
	p = Part("kuyu_kulesi")
	steel = (0.7, 0.62, 0.6)
	for z in (-1.4, 1.4):
		p.tube("pas", [(-1.2, 0, z), (-0.8, 13, z * 0.7)], 0.17, steel, 6)
		p.tube("pas", [(1.2, 0, z), (0.8, 13, z * 0.7)], 0.17, steel, 6)
		p.tube("pas", [(7.5, 0, z * 1.4), (0.8, 13, z * 0.7)], 0.2, steel, 6)
		for i in range(5):
			y = i * 2.6
			p.tube("pas", [(-1.2 + y * 0.03, y, z * (1 - y * 0.023)), (1.2 - (y + 2.6) * 0.03, y + 2.6, z * (1 - (y + 2.6) * 0.023))], 0.07, steel, 4)
	for i in range(1, 6):
		y = i * 2.6; k = 1.4 * (1 - y * 0.023)
		for x in (-1, 1):
			p.tube("pas", [(x * (1.2 - y * 0.03), y, -k), (x * (1.2 - y * 0.03), y, k)], 0.07, steel, 4)
	p.box("tahta", (0, 13.1, 0), (3.0, 0.16, 3.4), (0.7, 0.65, 0.6), 0)
	for z in (-0.55, 0.55):
		ring = [(1.15 * math.cos(a), 14.3 + 1.15 * math.sin(a), z) for a in np.linspace(0, math.tau, 17)]
		p.tube("pas", ring, 0.09, steel, 5)
		for a in np.linspace(0, math.pi, 4, endpoint=False):
			p.tube("pas", [(1.1 * math.cos(a), 14.3 + 1.1 * math.sin(a), z), (-1.1 * math.cos(a), 14.3 - 1.1 * math.sin(a), z)], 0.035, steel, 4)
	p.tube("demir", [(1.1, 14.6, 0.55), (13, 2.5, 0.55)], 0.03, DARK, 4)
	p.box("tugla", (0, 2.0, -5.2), (6, 4.0, 6.5), (0.8, 0.76, 0.76), 0.03, along=1)
	p.box("kar", (0, 4.15, -5.2), (6.3, 0.35, 6.8), SNOW, 0.1)


def elek():
	"""Taşocağının kırma eleme kulesi: beton ayaklar, tahta ambar, eğik bant. Yüzü -x, 11 m."""
	p = Part("elek")
	for x in (-1.8, 1.8):
		for z in (-2.2, 2.2):
			p.box("beton", (x, 2.2, z), (0.6, 4.4, 0.6), WHITE, 0.03, along=1)
	p.box("beton", (0, 4.5, 0), (4.6, 0.5, 5.4), WHITE, 0.03)
	for i in range(9):
		p.box("tahta", (-2.15, 6.7, -2.4 + i * 0.6), (0.08, 4.0, 0.585), (0.9, 0.85, 0.8) if i % 2 else (0.78, 0.74, 0.7), 0, along=1)
	p.box("tahta", (0.05, 6.7, 0), (4.2, 4.0, 5.3), (0.8, 0.75, 0.7), 0, along=1)
	p.box("cinko", (0, 9.0, 0), (5.0, 0.12, 6.0), TIN, 0, turn=(0, 0, 0.12))
	p.box("kar", (0, 9.2, 0), (4.9, 0.3, 5.9), SNOW, 0.09, turn=(0, 0, 0.12))
	p.lathe("pas", (0, 2.9, 0), [(0.35, 0), (1.3, 1.4)], (0.7, 0.7, 0.7), 8)
	a = math.atan2(7.6, 15)
	p.box("tahta", (9.2, 4.4, 1.0), (16.5, 1.3, 1.5), (0.75, 0.7, 0.66), 0, turn=(0, 0, -a), along=0)
	p.box("kar", (9.5, 5.22, 1.0), (16.4, 0.26, 1.5), SNOW, 0.07, turn=(0, 0, -a))
	for x, h in ((6, 5.2), (11, 2.6)):
		for z in (0.4, 1.6):
			p.tube("tahta", [(x, 0, z), (x, h, z)], 0.13, (0.7, 0.65, 0.6), 5)


MAKE = [sundurma_diregi, sundurma_cati, sarkit_lamba, lamba_diregi, bank, denk, cuval, sandik, el_arabasi, ates_varili, pencere, paye, kar_yigini, cop_kovasi, tezgah, soba,
	lambda: bavul("bavul_kahve", "deri", (0.62, 0.42, 0.2), (1, 1, 1), (-0.28, 0.28)),
	lambda: bavul("bavul_yesil", "bavul_yesil", (0.74, 0.5, 0.24), (1, 1, 1), (-0.3, 0.3)),
	lambda: bavul("bavul_kucuk", "deri", (0.46, 0.32, 0.16), (0.6, 0.45, 0.45), (0.0,), False),
	pencere_ahsap, pencere_beton, paye_beton, paye_ahsap, kapi, sacak, kar_sacagi, cam, hus, tomruk_yigini, ev, odun, fici, varil, su_kulesi, tel_diregi, kulube, bariyer, gozetleme,
	kamyon, vagon, at, kizak, lambda: yigin("komur_yigini", "komur", 1, 0.26), lambda: yigin("tas_yigini", "tas", 2, 0.34), baca, fabrika, pilon, baraj, kuyu_kulesi, elek]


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
		part.grounded = name not in ("sarkit_lamba", "sundurma_cati", "pencere", "pencere_ahsap", "pencere_beton", "kar_sacagi")
		rows, index = _finish(part)
		about[name] = [len(rows), len(index)]
		blob += [rows.tobytes(), index.tobytes()]
		print(name, len(rows), len(index) // 3, flush=True)
	os.makedirs(sys.argv[1], exist_ok=True)
	open(f"{sys.argv[1]}/gar.bin", "wb").write(b"".join(blob))
	json.dump(about, open(f"{sys.argv[1]}/gar.json", "w"))
