"""İnsan başı: MakeHuman'ın CC0 baş ağı (makehuman_kafa.npz) ayarlarla biçimlenir, sakal/bıyık/saç hacmi yüzeyden kabartılır,
az üçgene indirilir ve kendi boyadığımız doku ile ışık ayrıntısı (normal) haritası verilir. Göz orta noktası 0,0,0 hizasındadır."""
from orgu import *
from mathutils import Vector
from mathutils.bvhtree import BVHTree

DATA = dict(np.load(os.path.join(os.path.dirname(os.path.abspath(__file__)), "makehuman_kafa.npz")))
FACE = {"woman": False, "age": 0.3, "weight": 0.0, "set": {}, "skin": V(0.74, 0.55, 0.45), "red": 0.6, "hair": V(0.2, 0.15, 0.11), "brow": 1.0, "brow_z": 0.0, "stubble": 0.0,
	"beard": 0.0, "moustache": 0.0, "iris": V(0.27, 0.33, 0.36), "lip": None, "cut": "short", "under": False, "child": False}

HEIGHTS = [-0.11, -0.06, -0.035, -0.012, 0.012, 0.034, 0.055, 0.072, 0.086, 0.14]
LINES = {  # saçın her yükseklikte başladığı y
	"short": [0.09, 0.062, 0.040, -0.012, -0.024, -0.038, -0.052, -0.068, -0.110, -0.2],
	"swept": [0.09, 0.060, 0.036, -0.004, -0.022, -0.038, -0.056, -0.074, -0.110, -0.2],
	"bun": [0.09, 0.060, 0.034, -0.012, -0.030, -0.044, -0.058, -0.074, -0.100, -0.2],
	"ring": [0.09, 0.062, 0.040, -0.008, -0.018, -0.016, 0.060, 0.13, 0.2, 0.3]}


def shape(o):
	"""Ayarlardan baş ağı: köşeler, dörtgenler ve anlamlı bölge ağırlıkları."""
	v = DATA["verts"].copy()
	def push(name, amount):
		t = DATA.get("t:" + name)  # ortalama genç ağın kendisidir, ayarı yoktur
		if t is None:
			return
		v[t[:, 0].astype(int)] += amount * t[:, 1:]
	sex = "female" if o["woman"] else "male"
	for age, share in (("child", 1.0),) if o["child"] else (("young", 1 - o["age"]), ("old", o["age"])):
		if share > 0:
			push(f"macrodetails/caucasian-{sex}-{age}", share)
			w = o["weight"]
			for size, part in (("average", 1 - abs(w)), ("max", max(w, 0)), ("min", max(-w, 0))):
				if part > 0:
					push(f"macrodetails/universal-{sex}-{age}-averagemuscle-{size}weight", share * part)
	for name, amount in o["set"].items():
		found = [n for n in (name, name.replace("/", "/l-"), name.replace("/", "/r-")) if "t:" + n in DATA]
		assert found, name
		for n in found:
			push(n, amount)
	p = np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1) / 10
	l, r = p[DATA["eye_l"]], p[DATA["eye_r"]]
	p -= (l.mean(0) + r.mean(0)) / 2
	top = p[p[:, 2] > 0.03]
	k = 0.148 / (top[:, 0].max() - top[:, 0].min())
	p *= k
	top = p[p[:, 2] > 0.045]
	p[:, 1] -= (top[:, 1].max() + top[:, 1].min()) / 2 - 0.012
	mask = {}
	for key, names in {"lips": ("mouth/mouth-upperlip-volume-incr", "mouth/mouth-lowerlip-volume-incr"), "nose": ("nose/nose-point-width-incr",), "cheek": ("cheek/l-cheek-volume-incr", "cheek/r-cheek-volume-incr"), "ear": ("ears/l-ear-scale-incr", "ears/r-ear-scale-incr")}.items():
		m = np.zeros(len(p), np.float32)
		for n in names:
			t = DATA["t:" + n]
			d = np.linalg.norm(t[:, 1:], axis=1)
			m[t[:, 0].astype(int)] = np.maximum(m[t[:, 0].astype(int)], d / d.max())
		mask[key] = m
	return p.astype(np.float32), DATA["quads"], mask


def landmarks(p, mask):
	eye = p[DATA["eye_l"]]
	mark = {"eye": (eye.min(0) + eye.max(0)) / 2, "ball": (eye.max(0)[0] - eye.min(0)[0]) / 2}
	lips = p[mask["lips"] > 0.35]
	front = lips[np.abs(lips[:, 0]) < 0.004]
	mark["mouth"] = V(0, front[:, 1].min(), 0)
	# ağız çizgisi: ortada alt ve üst dudak arasındaki en geride kalan yer
	near = p[(np.abs(p[:, 0]) < 0.003) & (p[:, 2] < front[:, 2].max() + 0.004) & (p[:, 2] > front[:, 2].min() - 0.004) & (p[:, 1] < mark["mouth"][1] + 0.006)]
	mark["mouth"][2] = np.median(near[:, 2])
	mark["width"] = lips[:, 0].max()
	nose = p[mask["nose"] > 0.3]
	mark["nose"] = nose[nose[:, 1].argmin()].copy()
	mark["nose_low"] = nose[:, 2].min()
	chin = p[(np.abs(p[:, 0]) < 0.004) & (p[:, 1] < mark["mouth"][1] + 0.03) & (p[:, 2] < mark["mouth"][2] - 0.02)]
	mark["chin"] = chin[chin[:, 1].argmin()].copy()
	return mark


def scalp(p, o):
	"""Saç çizgisinden uzaklık (m); artı saçlı deri, eksi yüz."""
	z = p[:, 2]
	side = 0.12 * p[:, 0] if o["cut"] == "swept" else 0
	line = np.interp(z + side + 0.008 * (noise(p, (60, 60, 30), 2) - 0.5), HEIGHTS, LINES["swept" if o["cut"] == "bob" else o["cut"]])
	d = np.minimum(p[:, 1] - line, (z + 0.088) * 1.5)
	if o["woman"] and o["cut"] == "bun" or o["child"]:  # şakakta köşe kalmaz, alın yuvarlak açılır
		oval = (np.hypot(p[:, 0] / 0.064, (z + 0.004) / 0.066) - 1) * 0.06 + 0.004 * (noise(p, (120, 120, 30), 2) - 0.5)
		d = np.minimum(d, np.where(p[:, 1] < 0.0, oval, 1.0))
	return d


def whiskers(p, m, o):
	"""Sakal ve bıyık sınırından uzaklık (m); artı içeride."""
	x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
	mz, my, w = m["mouth"][2], m["mouth"][1], m["width"]
	rough = 0.006 * (noise(p, (240, 240, 60), 2) - 0.5)
	upper = np.interp(x, [0, w, w + 0.012, 0.055, 0.075], [mz - 0.012, mz - 0.006, mz + 0.006, mz + 0.022, mz + 0.055])
	beard = np.minimum(np.minimum(upper - z, 0.024 - y), (z - m["chin"][2] + 0.030 + 0.25 * np.maximum(y + 0.03, 0)) * 0.8) + rough
	top = m["nose_low"] - 0.001 - 0.16 * x - 9.0 * x * x
	low = mz + 0.0035 - 0.45 * np.maximum(x - w * 0.6, 0)
	tache = np.minimum(np.minimum(top - z, z - low), (w + 0.010 - x) * 0.6) + 0.15 * rough
	tache = np.where(y < my + 0.030, tache, -0.02)
	return beard, tache


def head(name, o, tris=2200, size=512):
	o = {**FACE, **o}
	p, quads, mask = shape(o)
	m = landmarks(p, mask)
	mesh = bpy.data.meshes.new(name + "_ust")
	mesh.from_pydata(p.tolist(), [], quads.tolist())
	for key in mask:
		mesh.attributes.new(key, "FLOAT", "POINT").data.foreach_set("value", mask[key])
	high = bpy.data.objects.new(name + "_ust", mesh)
	bpy.context.scene.collection.objects.link(high)
	bpy.context.view_layer.objects.active = high
	bpy.ops.object.select_all(action="DESELECT")
	high.select_set(True)
	# kapalı yerleri (ağız içi, göz çukuru) at
	tree = BVHTree.FromPolygons(p.tolist(), quads.tolist())
	rays = np.random.default_rng(1).normal(size=(40, 3))
	rays /= np.linalg.norm(rays, axis=1, keepdims=True)
	def openness(at, n, far):
		up = rays * np.sign(rays @ n)[:, None]
		start = Vector(at + n * 0.0015)
		return np.mean([tree.ray_cast(start, Vector(d), far)[0] is None for d in up])
	bm = bmesh.new()
	bm.from_mesh(mesh)
	bm.normal_update()
	gone = [f for f in bm.faces if abs(f.calc_center_median()[0]) < 0.05 and f.calc_center_median()[1] < -0.02 and f.normal.length > 0.5 and openness(np.array(f.calc_center_median()), np.array(f.normal), 0.3) < 0.08]
	bmesh.ops.delete(bm, geom=gone, context="FACES")
	# tepeye bağlı kalmayan her şey iç yüzeydir
	bm.faces.ensure_lookup_table()
	seen, queue = set(), [max(bm.faces, key=lambda f: f.calc_center_median()[2])]
	while queue:
		f = queue.pop()
		if f not in seen:
			seen.add(f)
			queue += [g for e in f.edges for g in e.link_faces if g not in seen]
	bmesh.ops.delete(bm, geom=[f for f in bm.faces if f not in seen], context="FACES")
	bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
	bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, -0.158), plane_no=(0, 0, -1), clear_outer=True)
	# dudak aralığından başın arkası görünmesin
	slit = [e for e in bm.edges if e.is_boundary and all(abs(v.co.x) < m["width"] + 0.01 and abs(v.co.z - m["mouth"][2]) < 0.014 and v.co.y < -0.04 for v in e.verts)]
	bmesh.ops.holes_fill(bm, edges=slit, sides=0)
	bm.to_mesh(mesh)
	bm.free()
	s = high.modifiers.new("s", "SUBSURF"); s.levels = 2; s.render_levels = 2
	bpy.ops.object.modifier_apply(modifier="s")
	mesh = high.data
	v = np.empty(len(mesh.vertices) * 3, np.float32); mesh.vertices.foreach_get("co", v); v = v.reshape(-1, 3)
	n = np.empty(len(v) * 3, np.float32); mesh.vertices.foreach_get("normal", n); n = n.reshape(-1, 3)
	# boyun kabanın yakasına sığsın
	low = step(-0.095, -0.150, v[:, 2])
	q = v[:, :2] - V(0, 0.030)
	r = np.linalg.norm(q, axis=1)
	limit = 0.050 if o["woman"] else 0.057
	v[:, :2] = V(0, 0.030) + q * (1 + low * (np.minimum(limit / np.maximum(r, 1e-6), 1) - 1))[:, None]
	hair = scalp(v, o)
	beard, tache = whiskers(v, m, o)
	ear = v[(mask_of(mesh, "ear") > 0.5) & (v[:, 0] > 0)]
	mid, half = (ear.max(0) + ear.min(0)) / 2, (ear.max(0) - ear.min(0)) / 2
	calm = 1 - step(0.80, 0.68, np.hypot((v[:, 1] - mid[1]) / half[1], (v[:, 2] - mid[2]) / half[2])) * step(0.050, 0.058, np.abs(v[:, 0]))
	for key, value in (("hair", np.where(calm > 0.5, hair, -0.02)), ("beard", np.where(calm > 0.5, beard, -0.02)), ("tache", tache)):
		mesh.attributes.new(key, "FLOAT", "POINT").data.foreach_set("value", value.astype(np.float32))
	strand = noise(v, (200, 30, 200) if o["cut"] == "bun" else (200, 200, 30), 2) - 0.5
	thick = {"short": 0.008, "swept": 0.012, "ring": 0.005, "bun": 0.010, "bob": 0.010}[o["cut"]]
	if o["under"]:
		thick = thick * step(0.060, 0.035, v[:, 2] + 0.18 * v[:, 1])
	else:
		thick = thick * (1 + 0.6 * step(0.03, 0.10, v[:, 2]) * step(0.05, -0.05, v[:, 1]))
	full = step(-0.002, 0.034 if o["cut"] == "bun" else 0.020, hair) * calm
	grow = full * (thick + 0.004 * strand * (0.0 if o["under"] else 1.0))
	below = step(m["mouth"][2] - 0.010, m["chin"][2], v[:, 2])
	bushy = step(-0.001, 0.014, beard) * o["beard"] * calm
	grow = grow + bushy * (0.007 + 0.008 * below + 0.006 * strand)
	grow = grow + step(-0.001, 0.005, tache) * o["moustache"] * (0.0050 + 0.0012 * strand)
	v = v + n * grow[:, None]
	v[:, 2] -= bushy * 0.010 * below
	mesh.vertices.foreach_set("co", v.ravel())
	mesh.update()
	for poly in mesh.polygons:
		poly.use_smooth = True
	# az üçgenli kopya
	ob = high.copy(); ob.data = mesh.copy(); ob.name = name; ob.data.name = name
	bpy.context.scene.collection.objects.link(ob)
	bpy.ops.object.select_all(action="DESELECT")
	ob.select_set(True); bpy.context.view_layer.objects.active = ob
	d = ob.modifiers.new("az", "DECIMATE")
	d.ratio = tris / sum(len(f.vertices) - 2 for f in mesh.polygons)
	bpy.ops.object.modifier_apply(modifier="az")
	bpy.ops.object.mode_set(mode="EDIT")
	bpy.ops.mesh.select_all(action="SELECT")
	bpy.ops.mesh.quads_convert_to_tris()
	bpy.ops.object.mode_set(mode="OBJECT")
	_unwrap(ob)
	rgb = _skin(ob, high, o, m, size)
	_dress(ob, high, rgb, name, size)
	bpy.data.objects.remove(high)
	return ob, eyes(name + "_goz", m, o), m


def mask_of(mesh, key):
	out = np.empty(len(mesh.vertices), np.float32)
	mesh.attributes[key].data.foreach_get("value", out)
	return out


def _unwrap(ob):
	"""Yüzü önden, bütün hâlde açar: silindir açılımı, dikiş ensede. Yüz dokunun çoğunu alır."""
	mesh = ob.data
	while mesh.uv_layers:
		mesh.uv_layers.remove(mesh.uv_layers[0])
	layer = mesh.uv_layers.new(name="UVMap")
	co = np.empty(len(mesh.vertices) * 3, np.float32); mesh.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
	idx = np.empty(len(mesh.loops), np.int32); mesh.loops.foreach_get("vertex_index", idx)
	a = np.arctan2(co[:, 0], -(co[:, 1] - 0.012))
	tri = a[idx].reshape(-1, 3)
	wrap = (tri.max(1) - tri.min(1)) > np.pi
	tri[wrap] = np.where(tri[wrap] < 0, tri[wrap] + 2 * np.pi, tri[wrap])
	z = co[idx, 2].reshape(-1, 3)
	# tepe üçgenlerinde açı bozulur; açıklığı yüksekliğe göre daralt
	u = np.sign(tri) * np.abs(tri / np.pi) ** 0.80 * 0.5 + 0.5
	slope = np.interp(z, [-0.17, -0.10, 0.06, 0.135], [0.0, 0.16, 0.86, 1.0])
	uv = np.stack([np.clip(u * 0.90 + 0.05, 0.003, 0.997), slope * 0.98 + 0.01], -1)
	layer.data.foreach_set("uv", uv.astype(np.float32).ravel())


def _skin(ob, high, o, m, size):
	mesh, fine = ob.data, high.data
	co = np.empty(len(mesh.vertices) * 3, np.float32); mesh.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
	idx = np.empty(len(mesh.loops), np.int32); mesh.loops.foreach_get("vertex_index", idx)
	uv = np.empty(len(mesh.loops) * 2, np.float32); mesh.uv_layers.active.data.foreach_get("uv", uv)
	fv = np.empty(len(fine.vertices) * 3, np.float32); fine.vertices.foreach_get("co", fv); fv = fv.reshape(-1, 3)
	fn = np.empty(len(fv) * 3, np.float32); fine.vertices.foreach_get("normal", fn); fn = fn.reshape(-1, 3)
	from scipy.spatial import cKDTree
	tree = cKDTree(fv)
	# oyuklar: komşuların ortalamasına göre ne kadar içeride
	hollow = 0
	for radius, gain in ((24, 1.0), (90, 0.6), (300, 0.35)):
		sample = tree.query(fv, k=radius, workers=-1)[1][:, ::max(1, radius // 24)]
		depth = ((fv[sample].mean(1) - fv) * fn).sum(1)
		hollow = hollow + gain * np.clip(depth / (0.0011 * (radius / 24) ** 0.5), -0.6, 1.2)
	# kulak ardı ve saç dibi: çukur gölgesi deriyi kızartmasın
	beside = step(0.050, 0.060, np.abs(fv[:, 0])) * step(-0.030, -0.015, fv[:, 1])
	hollow = hollow * (1 - 0.65 * beside)
	masks = {k: mask_of(fine, k) for k in ("lips", "nose", "cheek", "ear", "hair", "beard", "tache")}
	def colour(p, _):
		dist, near = tree.query(p, k=4, workers=-1)
		w = 1 / (dist + 1e-5) ** 2
		w /= w.sum(1, keepdims=True)
		get = lambda a: (a[near] * w).sum(1)
		q = np.stack([(fv[near][:, :, i] * w).sum(1) for i in range(3)], 1)
		c = _colour(q, {k: get(a) for k, a in masks.items()}, o, m)
		h = get(hollow) * (1 - 0.8 * step(-0.012, -0.002, get(masks["hair"])))  # saç dibi kızarmasın
		return c * (1 - np.clip(h, 0, 1.6)[:, None] * (0.9 + 0.7 * o["age"]) * V(0.24, 0.33, 0.33) + 0.09 * np.clip(-h, 0, 1)[:, None])
	return paint_plain(colour, co, idx.reshape(-1, 3), uv.reshape(-1, 3, 2), size)


def paint_plain(colour, verts, faces, uvs, size):
	return paint(lambda p: np.full(len(p), 1.0, np.float32) * 0, colour, verts, faces, uvs, size, depth=0.0)


def _colour(p, mask, o, m):
	x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
	e, mz, my, w = m["eye"], m["mouth"][2], m["mouth"][1], m["width"]
	spot = lambda a, r: np.exp(-((x - abs(a[0])) ** 2 + (y - a[1]) ** 2 + (z - a[2]) ** 2) / r ** 2)
	front = step(-0.03, -0.055, y)
	c = np.tile(o["skin"], (len(p), 1))
	c = c * (0.93 + 0.14 * noise(p, 45, 3))[:, None]
	c = c * (0.965 + 0.07 * noise(p, 420, 2))[:, None]
	warm = np.clip(0.9 * spot(m["nose"], 0.016) + 0.7 * spot((0.040, my + 0.022, m["nose"][2] + 0.004), 0.021) + 0.22 * mask["ear"] + 0.4 * spot(m["chin"], 0.016), 0, 1)
	c = c * (1 - (warm * o["red"] * (0.7 + 0.6 * noise(p, 130, 2)))[:, None] * V(0.02, 0.24, 0.23))
	forehead = step(0.02, 0.05, z) * front
	c = c * (1 + 0.05 * forehead)[:, None] * mix(np.ones((len(p), 3), np.float32), np.tile(V(1.02, 1.01, 0.94), (len(p), 1)), forehead)
	# göz çevresi: morluk ve sıcaklık
	ring = np.exp(-(((x - e[0]) / 0.021) ** 2 + ((z + 0.004) / 0.014) ** 2)) * front
	c = c * (1 - ring[:, None] * V(0.07, 0.12, 0.09) * (0.8 + 0.8 * o["age"]))
	bag = np.exp(-(((x - e[0] + 0.002) / 0.014) ** 2 + ((z + 0.0135) / 0.0045) ** 2)) * front
	c = c * (1 - bag[:, None] * V(0.10, 0.14, 0.09) * (0.4 + o["age"]))
	# yaş: ince çizgiler ve lekeler
	if o["age"] > 0.3:
		a = (o["age"] - 0.3) / 0.7
		for k, h in enumerate((0.040, 0.050, 0.060)):
			line = np.exp(-((z - h - 0.003 * np.cos(x * 55 + k) - 0.005 * (noise(p, 35, 1) - 0.5)) / 0.0011) ** 2) * step(0.040, 0.022, x)
			c = c * (1 - 0.24 * a * line * front)[:, None]
		u = x - (e[0] + 0.020)
		for g in (-0.55, -0.1, 0.4):
			line = np.exp(-((z + 0.001 - g * u) / 0.0008) ** 2) * step(0, 0.003, u) * step(0.016, 0.006, u) * step(-0.02, -0.04, y)
			c = c * (1 - 0.24 * a * line)[:, None]
		fleck = step(0.60, 0.85, noise(p, 150, 2)) * step(0.0, 0.05, z)
		c = c * (1 - (0.16 * a * fleck)[:, None] * V(0.6, 0.9, 1.0))
	# dudak
	lip = step(0.30, 0.52, mask["lips"]) * step(my + 0.022, my + 0.014, y)
	tone = o["lip"] if o["lip"] is not None else o["skin"] * V(0.86, 0.66, 0.63)
	c = mix(c, tone * (0.92 + 0.16 * noise(p, (500, 500, 90), 1))[:, None] * np.where(z > mz, 0.88, 1.04)[:, None], 0.85 * lip)
	seam = np.exp(-((z - mz - 0.0016 * np.cos(x / w * 5)) / 0.0011) ** 2) * step(w + 0.001, w - 0.004, x) * step(my + 0.026, my + 0.014, y)
	c = c * (1 - 0.55 * seam)[:, None]
	nostril = np.exp(-(((x - 0.0068) / 0.0034) ** 2 + ((z - m["nose_low"] - 0.0015) / 0.0020) ** 2)) * front
	c = c * (1 - 0.55 * nostril)[:, None]
	# kirpik dibi: göz küresine değen kapak kenarı
	gap = np.sqrt((x - e[0]) ** 2 + (y - e[1]) ** 2 + (z - e[2]) ** 2) - m["ball"]
	rim = step(0.0026, 0.0008, gap) * step(-0.01, -0.03, y) * step(0.0088, 0.0070, np.abs(z - e[2])) * step(0.0185, 0.0165, np.abs(x - e[0]))
	c = mix(c, V(0.13, 0.085, 0.07) if o["woman"] else V(0.20, 0.13, 0.11), rim * np.where(z > e[2] - 0.001, 0.92 if o["woman"] else 0.75, 0.42))
	hair = o["hair"]
	strand = (0.60 + 0.85 * noise(p, (260, 260, 40), 2))[:, None]
	# kaş
	b = (x - (e[0] - 0.0175)) / 0.0405
	mid = 0.0185 + o["brow_z"] + 0.0052 * np.sin(np.clip(b, 0, 1) * 2.5) - (0.0015 if not o["woman"] else 0)
	thick = (0.0021 if o["woman"] else 0.0037) * o["brow"] * (1 - 0.62 * np.clip(b, 0, 1) ** 2)
	brow = step(1.5, 0.45, np.abs(z - mid) / thick + 0.9 * (noise(p, (520, 200, 260), 2) - 0.5)) * step(-0.03, 0.10, b) * step(1.05, 0.85, b) * front
	c = mix(c, hair * 0.9 * strand, 0.80 * brow)
	# sakal gölgesi, sakal, bıyık, saç
	edge = 0.006 * (noise(p, (420, 420, 70), 2) - 0.5)
	beard, tache = mask["beard"] + edge, mask["tache"] + 0.5 * edge
	grain = 0.45 + 1.1 * noise(p, 620, 1)
	if o["stubble"]:
		t = np.clip(np.maximum(step(-0.004, 0.012, beard), step(-0.002, 0.004, tache)) * o["stubble"] * grain, 0, 1)
		c = mix(c, c * 0.42 + hair * 0.25 + V(0.03, 0.035, 0.04), 0.62 * t)
	lock = hair * strand
	if o["beard"]:
		c = mix(c, lock, step(-0.003, 0.002, beard))
	if o["moustache"]:
		c = mix(c, lock * 0.8 + hair * 0.2, step(-0.0015, 0.001, tache))
	way = np.arctan2(p[:, 0], z + 0.02) * 13 if o["cut"] == "bun" else np.arctan2(p[:, 0], p[:, 1]) * 16
	comb = (0.80 + 0.35 * np.abs(np.sin(way + 4 * noise(p, 16, 1))))[:, None]
	if o["cut"] == "bun":
		parting = np.exp(-((p[:, 0] - 0.004) / 0.0016) ** 2) * step(0.055, 0.075, z) * step(0.02, -0.01, y)
		comb = comb * (1 - 0.45 * parting)[:, None]
	c = mix(c, lock * comb, step(-0.006, 0.002, mask["hair"] + 1.6 * edge))
	return c


def eyes(name, m, o, size=128):
	"""İki göz küresinin yalnızca görünen ön yüzü."""
	verts, faces, uvs = [], [], []
	rings, sides = 4, 10
	for side in (1, -1):
		at = m["eye"] * V(side, 1, 1)
		base = len(verts)
		pts = [(0, 0)] + [(r / rings * 1.15, s / sides * 2 * np.pi) for r in range(1, rings + 1) for s in range(sides)]
		for a, t in pts:
			verts.append(at + m["ball"] * 0.985 * V(np.sin(a) * np.cos(t), -np.cos(a), np.sin(a) * np.sin(t)))
			uvs.append((0.5 + 0.49 * a / 1.15 * np.cos(t), 0.5 + 0.49 * a / 1.15 * np.sin(t)))
		for s in range(sides):
			n = (s + 1) % sides
			faces.append((base, base + 1 + s, base + 1 + n))
			for r in range(rings - 1):
				i, j = base + 1 + r * sides + s, base + 1 + r * sides + n
				faces += [(i, i + sides, j + sides), (i, j + sides, j)]
	mesh = bpy.data.meshes.new(name)
	mesh.from_pydata([v.tolist() for v in verts], [], faces)
	layer = mesh.uv_layers.new(name="UVMap")
	for loop in mesh.loops:
		layer.data[loop.index].uv = uvs[loop.vertex_index]
	for poly in mesh.polygons:
		poly.use_smooth = True
	ob = bpy.data.objects.new(name, mesh)
	bpy.context.scene.collection.objects.link(ob)
	g = (np.arange(size) + 0.5) / size * 2 - 1
	u, v = np.meshgrid(g, g[::-1])
	a = np.hypot(u, v).ravel() * 1.15 / 0.98
	t = np.arctan2(v, u).ravel()
	q = np.stack([u.ravel(), v.ravel(), 0 * a], 1).astype(np.float32)
	c = V(0.74, 0.70, 0.66) * (1 - 0.30 * step(0.5, 1.1, a))[:, None]
	c = c * (1 - (step(0.55, 1.0, a) * step(0.5, 0.75, noise(q, 7, 2)))[:, None] * V(0, 0.16, 0.16))
	fibre = 0.75 + 0.5 * noise(np.stack([np.cos(t) * 3, np.sin(t) * 3, a], 1).astype(np.float32), 3, 2)
	iris = o["iris"] * (fibre * (0.75 + 0.5 * step(0.15, 0.42, a)) * (0.80 + 0.45 * step(0.2, -0.3, v.ravel())))[:, None]
	c = mix(c, iris, step(0.46, 0.42, a))
	c = c * (1 - 0.65 * np.exp(-((a - 0.44) / 0.05) ** 2))[:, None]
	c = mix(c, V(0.02, 0.02, 0.025), step(0.20, 0.16, a))
	c = c * (1 - 0.45 * step(0.12, 0.42, v.ravel()))[:, None]  # üst kapağın gölgesi
	c = mix(c, V(1, 1, 1), 0.85 * step(0.075, 0.045, np.hypot(u.ravel() + 0.12, v.ravel() - 0.15)))
	mesh.materials.append(material(name, np.clip(c, 0, 1).reshape(size, size, 3), 0.25))
	return ob


def material(name, rgb, rough):
	image = bpy.data.images.new(name, rgb.shape[1], rgb.shape[0])
	full = np.ones((*rgb.shape[:2], 4), np.float32)
	full[..., :3] = rgb[::-1]
	image.pixels.foreach_set(full.ravel())
	image.pack()
	mat = bpy.data.materials.new(name)
	mat.use_nodes = True
	bsdf = mat.node_tree.nodes["Principled BSDF"]
	bsdf.inputs["Roughness"].default_value = rough
	bsdf.inputs["Specular IOR Level"].default_value = 0.3
	tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
	tex.image = image
	mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
	return mat


def _dress(ob, high, rgb, name, size):
	"""Dokuyu bağlar, sık ağdaki ince biçimi normal haritasına alır."""
	mat = material(name, rgb, 0.62)
	ob.data.materials.clear()
	ob.data.materials.append(mat)
	high.data.materials.clear()
	tree = mat.node_tree
	image = bpy.data.images.new(name + "_normal", size, size)
	image.colorspace_settings.name = "Non-Color"
	node = tree.nodes.new("ShaderNodeTexImage"); node.image = image
	tree.nodes.active = node
	s = bpy.context.scene
	s.render.engine = "CYCLES"; s.cycles.samples = 1
	bpy.ops.object.select_all(action="DESELECT")
	high.select_set(True); ob.select_set(True)
	bpy.context.view_layer.objects.active = ob
	bpy.ops.object.bake(type="NORMAL", use_selected_to_active=True, cage_extrusion=0.004, max_ray_distance=0.010, margin=6)
	image.pack()
	bump = tree.nodes.new("ShaderNodeNormalMap")
	bump.inputs["Strength"].default_value = 0.9
	tree.links.new(node.outputs["Color"], bump.inputs["Color"])
	tree.links.new(bump.outputs["Normal"], tree.nodes["Principled BSDF"].inputs["Normal"])
