"""Parçalardan yolcu kurar. Her parça tek başına da kullanılabilir; iskelet oyundakiyle aynı eklem düzenindedir.

    python kadro.py <çıktı klasörü> [ad ...]     # bpy kurulu Python 3.11 ister: pip install bpy numpy scipy scikit-image
"""
import json, time
from orgu import *
import kafalar as K, govde as G, insan as I
from mathutils import Vector, Matrix

HEAD_SCALE = 1.05
BONES = {  # ad: (üst kemik, baş, uç)
	"hips": (None, (0, 0.01, 0.92), (0, 0.01, 1.04)), "chest": ("hips", (0, 0.01, 1.04), (0, 0.02, 1.46)), "head": ("chest", (0, 0.03, 1.48), (0, 0.02, 1.75)),
	**{f"{n}_{s}": (p and (p if p in ("hips", "chest") else f"{p}_{s}"), (k * a[0], *a[1:]), (k * b[0], *b[1:])) for s, k in (("L", 1), ("R", -1)) for n, p, a, b in (
		("arm", "chest", G.SHOULDER, G.ELBOW), ("fore", "arm", G.ELBOW, G.WRIST), ("hand", "fore", G.WRIST, (0.325, -0.036, 0.74)),
		("leg", "hips", (0.092, 0.01, 0.90), G.KNEE), ("shin", "leg", G.KNEE, (0.102, 0.016, 0.03)))}}

CAST = {
	"isci": dict(head=dict(age=0.45, stubble=0.8, brow=1.15, hair=V(0.15, 0.11, 0.09), cut="short", set={"eyes/eye-height2-incr": 0.4, "head/head-square": 0.4, "nose/nose-hump-incr": 0.5, "cheek/cheek-bones-incr": 0.4}), hat=("cap", V(0.17, 0.165, 0.16)),
		coat=("kaban", V(0.19, 0.225, 0.17)), shirt=V(0.45, 0.40, 0.33), scarf=(V(0.46, 0.12, 0.10), None), legs=("pantolon", V(0.17, 0.17, 0.18)), shoes=("bot", V(0.20, 0.13, 0.09)), bag=("bavul", V(0.36, 0.20, 0.11), V(0.20, 0.12, 0.08)), pose=dict(yaw=0.0)),
	"dede": dict(head=dict(age=1, moustache=1, hair=V(0.62, 0.60, 0.57), cut="ring", red=0.9, brow=1.3, set={"head/head-age-incr": 0.4, "eyes/eye-height2-incr": 0.5, "nose/nose-scale-horiz-incr": 0.5, "ears/ear-scale-incr": 0.5}), hat=("ushanka", V(0.30, 0.24, 0.19), V(0.23, 0.25, 0.23)),
		coat=("palto", V(0.30, 0.30, 0.31)), shirt=V(0.34, 0.20, 0.18), legs=("pantolon", V(0.24, 0.21, 0.18)), shoes=("bot", V(0.13, 0.11, 0.10)), bag=("torba", V(0.40, 0.38, 0.26), V(0.28, 0.20, 0.12)), scale=0.98, build=1.05, pose=dict(stoop=0.10)),
	"genc_kadin": dict(head=dict(woman=True, age=0.05, hair=V(0.26, 0.14, 0.08), skin=V(0.80, 0.62, 0.53), lip=V(0.62, 0.30, 0.28), cut="bob", set={"eyes/eye-height2-incr": 0.3, "eyes/eye-scale-incr": 0.2, "head/head-oval": 0.4}),
		coat=("kadin", V(0.36, 0.13, 0.14)), shirt=V(0.72, 0.68, 0.60), trim=V(0.40, 0.31, 0.24), button=V(0.17, 0.11, 0.08), legs=("corap", V(0.20, 0.18, 0.18)), shoes=("topuk", V(0.16, 0.10, 0.08)), bag=("canta", V(0.24, 0.12, 0.08), V(0.2, 0.1, 0.07)), scale=0.95, pose=dict(hip=0.5)),
	"nine": dict(head=dict(woman=True, age=1, hair=V(0.60, 0.58, 0.55), weight=-0.6, red=0.8, brow=0.8, cut="bun", set={"head/head-age-incr": 1.0, "cheek/cheek-volume-decr": 0.6, "eyes/eye-bag-incr": 0.6, "mouth/mouth-laugh-lines-in": 0.8, "nose/nose-hump-incr": 0.4, "eyes/eye-height2-incr": 0.4, "head/head-round": 0.5}), hat=("scarf", V(0.56, 0.15, 0.13), V(0.84, 0.76, 0.64)),
		coat=("yunlu", V(0.20, 0.235, 0.29)), trim=V(0.16, 0.19, 0.26), button=V(0.10, 0.09, 0.09), legs=("valenki_corap", V(0.30, 0.25, 0.22)), shoes=("valenki", V(0.37, 0.35, 0.33)), bag=("file", V(0.72, 0.70, 0.66), V(0.20, 0.32, 0.55)), scale=0.89, build=1.08, pose=dict(stoop=0.16)),
	"madenci": dict(head=dict(age=0.3, beard=1, moustache=1, hair=V(0.22, 0.13, 0.07), weight=0.2, cut="short", set={"eyes/eye-height2-incr": 0.4, "head/head-rectangular": 0.5}), hat=("beanie", V(0.22, 0.29, 0.38), V(0.68, 0.64, 0.55)),
		coat=("yorgan", V(0.40, 0.32, 0.22)), legs=("pantolon", V(0.21, 0.23, 0.26)), shoes=("cizme", V(0.12, 0.11, 0.11)), bag=("torba", V(0.24, 0.28, 0.21), V(0.30, 0.22, 0.13)), scale=1.03, build=1.05, pose=dict(yaw=0.1)),
}


def _mix(head_of, body_of, /, **over):
	"""Bir yolcunun kafası, ötekinin gövdesi; renkler değişir. Yeni model gerekmez."""
	a, b = CAST[head_of], CAST[body_of]
	out = {k: v for k, v in b.items() if k not in ("head", "hat", "scarf")}
	out.update({k: a[k] for k in ("head", "hat") if k in a})
	out.update(over)
	return {k: v for k, v in out.items() if v is not None}


CAST.update({  # aynı parçalardan ikinci kadro
	"memur": _mix("isci", "dede", head=dict(age=0.7, weight=0.5, hair=V(0.30, 0.28, 0.26), iris=V(0.22, 0.15, 0.09), cut="short", stubble=0.2, set={"head/head-fat-incr": 0.4, "nose/nose-curve-convex": 0.5, "chin/chin-width-incr": 0.3}), hat=("papakha", V(0.20, 0.19, 0.19)), coat=("palto", V(0.17, 0.19, 0.24)), shirt=V(0.62, 0.62, 0.60), bag=("bavul", V(0.15, 0.13, 0.12), V(0.10, 0.09, 0.08)), scarf=(V(0.42, 0.40, 0.36), V(0.2, 0.2, 0.22)), pose=dict()),
	"ogretmen": _mix("genc_kadin", "nine", head=dict(woman=True, age=0.40, weight=-0.3, hair=V(0.12, 0.09, 0.08), iris=V(0.24, 0.15, 0.09), lip=V(0.56, 0.30, 0.28), cut="bun", set={"nose/nose-hump-incr": 0.4, "head/head-rectangular": 0.4, "eyes/eye-height2-incr": 0.3}), coat=("yunlu", V(0.30, 0.31, 0.24)), trim=V(0.22, 0.23, 0.18), shoes=("topuk", V(0.12, 0.09, 0.08)), legs=("corap", V(0.26, 0.21, 0.19)), scarf=(V(0.66, 0.58, 0.42), None), bag=("bavul", V(0.24, 0.27, 0.22), V(0.14, 0.12, 0.10)), scale=0.96, build=0.94, pose=dict()),
	"balikci": _mix("dede", "madenci", head=dict(age=0.85, beard=1, moustache=1, hair=V(0.50, 0.47, 0.44), red=1.0, cut="ring", iris=V(0.30, 0.37, 0.40), set={"head/head-diamond": 0.4, "nose/nose-scale-depth-incr": 0.4, "eyes/eye-height2-incr": 0.4}), hat=("beanie", V(0.38, 0.14, 0.12), None), coat=("kurk", V(0.34, 0.23, 0.15)), trim=V(0.56, 0.50, 0.40), shoes=("valenki", V(0.30, 0.28, 0.26)), bag=("file", V(0.60, 0.56, 0.48), V(0.45, 0.16, 0.14)), scale=0.99, build=1.05, pose=dict(stoop=0.06)),
	"koylu": _mix("nine", "genc_kadin", head=dict(woman=True, age=0.55, weight=0.6, hair=V(0.35, 0.24, 0.15), iris=V(0.28, 0.20, 0.12), cut="bun", red=0.9, set={"cheek/cheek-volume-incr": 0.5, "nose/nose-point-up": 0.4, "eyes/eye-height2-incr": 0.4}), hat=("scarf", V(0.62, 0.60, 0.54), V(0.32, 0.40, 0.55)), coat=("yorgan", V(0.25, 0.30, 0.33)), shoes=("cizme", V(0.10, 0.10, 0.10)), legs=("pantolon", V(0.26, 0.20, 0.18)), bag=("torba", V(0.45, 0.35, 0.24), V(0.25, 0.16, 0.10)), scale=0.93, pose=dict()),
	"asker": _mix("madenci", "isci", head=dict(age=0.0, stubble=0.25, hair=V(0.36, 0.26, 0.16), skin=V(0.78, 0.60, 0.50), cut="short", set={"head/head-oval": 0.5, "ears/ear-wing-incr": 0.5, "nose/nose-point-up": 0.5, "eyes/eye-height2-incr": 0.5}), hat=("ushanka", V(0.36, 0.34, 0.31), V(0.24, 0.26, 0.19)), coat=("yunlu", V(0.27, 0.28, 0.20)), trim=V(0.22, 0.23, 0.17), button=V(0.45, 0.36, 0.16), shoes=("cizme", V(0.08, 0.08, 0.08)), legs=("pantolon", V(0.22, 0.23, 0.17)), bag=("torba", V(0.27, 0.27, 0.19), V(0.20, 0.17, 0.11)), pose=dict()),
})


CAST.update({  # üçüncü kadro: şapkasızlar, gençler, çocuk
	"demirci": _mix("isci", "isci", head=dict(age=0.55, weight=0.55, moustache=1.1, stubble=0.7, brow=1.3, hair=V(0.16, 0.13, 0.11), iris=V(0.20, 0.14, 0.09), cut="ring", red=0.9, set={"head/head-square": 0.7, "nose/nose-scale-horiz-incr": 0.6, "neck/neck-scale-horiz-incr": 0.4, "eyes/eye-height2-incr": 0.3}), hat=None, coat=("yorgan", V(0.20, 0.22, 0.25)), shoes=("cizme", V(0.11, 0.10, 0.10)), legs=("pantolon", V(0.23, 0.20, 0.17)), bag=("torba", V(0.33, 0.29, 0.22), V(0.24, 0.16, 0.10)), scale=1.02, build=1.12, pose=dict()),
	"ogrenci": _mix("isci", "dede", head=dict(age=0.0, weight=-0.4, hair=V(0.30, 0.19, 0.11), skin=V(0.80, 0.62, 0.52), cut="swept", brow=0.9, set={"head/head-oval": 0.6, "nose/nose-scale-vert-incr": 0.3, "eyes/eye-height2-incr": 0.3, "ears/ear-wing-incr": 0.3}), hat=None, coat=("palto", V(0.36, 0.29, 0.20)), shirt=V(0.66, 0.64, 0.58), legs=("pantolon", V(0.20, 0.21, 0.24)), scarf=(V(0.24, 0.32, 0.42), V(0.62, 0.58, 0.48)), bag=("canta", V(0.30, 0.19, 0.11), V(0.22, 0.13, 0.08)), scale=1.0, build=0.94, pose=dict()),
	"sofor": _mix("isci", "balikci", head=dict(age=0.4, weight=0.15, stubble=1.0, moustache=0.8, brow=1.25, hair=V(0.10, 0.08, 0.07), skin=V(0.67, 0.48, 0.38), iris=V(0.18, 0.12, 0.08), cut="short", set={"nose/nose-hump-incr": 0.7, "nose/nose-scale-depth-incr": 0.4, "head/head-triangular": 0.3, "eyes/eye-height2-incr": 0.35}), hat=("cap", V(0.27, 0.22, 0.16)), coat=("kurk", V(0.23, 0.15, 0.10)), trim=V(0.42, 0.33, 0.23), legs=("pantolon", V(0.19, 0.20, 0.22)), shoes=("bot", V(0.13, 0.10, 0.08)), bag=("bavul", V(0.22, 0.24, 0.26), V(0.13, 0.13, 0.13)), scale=0.99, build=1.0, pose=dict()),
	"doktor": _mix("dede", "isci", head=dict(age=0.75, weight=-0.3, beard=0.8, moustache=1, hair=V(0.42, 0.40, 0.38), cut="swept", red=0.5, iris=V(0.30, 0.38, 0.42), set={"head/head-rectangular": 0.5, "nose/nose-width2-decr": 0.4, "eyes/eye-height2-incr": 0.35}), hat=None, coat=("palto", V(0.16, 0.165, 0.18)), shirt=V(0.70, 0.69, 0.66), legs=("pantolon", V(0.17, 0.17, 0.19)), scarf=(V(0.40, 0.13, 0.14), None), shoes=("bot", V(0.09, 0.08, 0.08)), bag=("canta", V(0.13, 0.10, 0.09), V(0.09, 0.08, 0.08)), scale=1.01, build=0.97, pose=dict()),
	"coban": _mix("dede", "balikci", head=dict(age=0.9, weight=-0.5, moustache=1.2, stubble=0.9, hair=V(0.36, 0.33, 0.30), skin=V(0.66, 0.46, 0.36), red=1.0, brow=1.35, cut="short", set={"head/head-age-incr": 0.6, "cheek/cheek-bones-incr": 0.6, "nose/nose-curve-convex": 0.6, "eyes/eye-height2-incr": 0.4}), hat=("papakha", V(0.38, 0.33, 0.27)), coat=("kurk", V(0.42, 0.34, 0.25)), trim=V(0.62, 0.57, 0.48), legs=("pantolon", V(0.22, 0.19, 0.16)), shoes=("valenki", V(0.27, 0.24, 0.21)), bag=("torba", V(0.50, 0.42, 0.30), V(0.28, 0.18, 0.11)), scale=0.97, build=1.0, pose=dict(stoop=0.05)),
	"hemsire": _mix("genc_kadin", "genc_kadin", head=dict(woman=True, age=0.15, hair=V(0.52, 0.38, 0.21), skin=V(0.82, 0.64, 0.55), lip=V(0.60, 0.32, 0.30), iris=V(0.30, 0.42, 0.46), cut="bun", set={"head/head-round": 0.4, "nose/nose-point-up": 0.4, "eyes/eye-height2-incr": 0.2}), hat=None, coat=("kadin", V(0.17, 0.23, 0.31)), trim=V(0.52, 0.49, 0.44), button=V(0.45, 0.38, 0.24), legs=("corap", V(0.30, 0.25, 0.23)), shoes=("topuk", V(0.10, 0.08, 0.08)), bag=("canta", V(0.36, 0.22, 0.13), V(0.24, 0.14, 0.09)), scale=0.94, pose=dict()),
	"makasci": _mix("ogretmen", "genc_kadin", head=dict(woman=True, age=0.35, weight=0.3, hair=V(0.10, 0.08, 0.075), skin=V(0.70, 0.51, 0.41), iris=V(0.19, 0.12, 0.08), cut="bob", brow=1.1, set={"cheek/cheek-bones-incr": 0.5, "nose/nose-scale-horiz-incr": 0.3, "eyes/eye-height2-incr": 0.2, "head/head-diamond": 0.3}), hat=None, coat=("kaban", V(0.40, 0.20, 0.14)), shirt=V(0.62, 0.58, 0.50), scarf=(V(0.72, 0.62, 0.38), V(0.40, 0.20, 0.14)), legs=("pantolon", V(0.20, 0.19, 0.21)), shoes=("cizme", V(0.15, 0.09, 0.07)), bag=("torba", V(0.36, 0.33, 0.26), V(0.24, 0.15, 0.10)), scale=0.95, build=0.93, pose=dict()),
	"terzi": _mix("ogretmen", "nine", head=dict(woman=True, age=0.75, weight=0.2, hair=V(0.44, 0.40, 0.36), lip=V(0.55, 0.30, 0.28), iris=V(0.27, 0.32, 0.30), cut="bun", red=0.6, set={"nose/nose-hump-incr": 0.5, "cheek/cheek-volume-decr": 0.3, "eyes/eye-height2-incr": 0.3, "chin/chin-prominent-incr": 0.3}), hat=("papakha", V(0.26, 0.20, 0.16)), coat=("kadin", V(0.26, 0.20, 0.26)), trim=V(0.30, 0.23, 0.18), button=V(0.12, 0.10, 0.10), legs=("corap", V(0.18, 0.16, 0.17)), shoes=("cizme", V(0.12, 0.08, 0.07)), bag=("bavul", V(0.40, 0.27, 0.16), V(0.22, 0.14, 0.09)), scale=0.93, build=1.06, pose=dict(stoop=0.04)),
	"dokumaci": _mix("koylu", "madenci", head=dict(woman=True, age=0.25, weight=0.1, hair=V(0.42, 0.20, 0.09), skin=V(0.80, 0.61, 0.52), iris=V(0.28, 0.36, 0.26), cut="bun", red=0.8, set={"head/head-oval": 0.5, "nose/nose-point-width-incr": 0.3, "mouth/mouth-scale-horiz-incr": 0.4, "eyes/eye-height2-incr": 0.25}), hat=("scarf", V(0.30, 0.36, 0.24), V(0.72, 0.60, 0.34)), coat=("yorgan", V(0.42, 0.24, 0.20)), legs=("pantolon", V(0.22, 0.22, 0.25)), shoes=("valenki", V(0.24, 0.23, 0.23)), bag=("file", V(0.64, 0.60, 0.54), V(0.30, 0.40, 0.26)), scale=0.95, build=0.93, pose=dict()),
	"ebe": _mix("nine", "nine", head=dict(woman=True, age=0.65, weight=0.9, hair=V(0.24, 0.17, 0.12), iris=V(0.24, 0.17, 0.10), cut="bun", red=1.0, set={"head/head-fat-incr": 0.4, "nose/nose-volume-incr": 0.4, "mouth/mouth-laugh-lines-in": 0.4, "eyes/eye-height2-incr": 0.35}), hat=("scarf", V(0.70, 0.68, 0.62), V(0.50, 0.18, 0.18)), coat=("yunlu", V(0.34, 0.25, 0.17)), trim=V(0.27, 0.19, 0.13), legs=("valenki_corap", V(0.22, 0.20, 0.20)), shoes=("bot", V(0.15, 0.10, 0.08)), bag=("canta", V(0.20, 0.15, 0.12), V(0.14, 0.10, 0.09)), scale=0.92, build=1.14, pose=dict()),
	"cocuk": _mix("isci", "madenci", head=dict(child=True, age=0.0, hair=V(0.32, 0.20, 0.11), skin=V(0.82, 0.63, 0.54), red=1.0, brow=0.7, cut="short", set={"cheek/cheek-volume-incr": 0.3}), hat=("beanie", V(0.50, 0.16, 0.13), V(0.74, 0.70, 0.60)), coat=("yorgan", V(0.22, 0.32, 0.42)), scarf=(V(0.62, 0.48, 0.20), None), legs=("pantolon", V(0.24, 0.21, 0.19)), shoes=("valenki", V(0.30, 0.28, 0.26)), bag=("canta", V(0.36, 0.22, 0.13), V(0.24, 0.14, 0.09)), scale=0.68, build=1.04, head_scale=1.30, head_lift=0.025, pose=dict()),
})


def pieces(o):
	"""(ad, alan, renk, kutu altı, kutu üstü, hücre, üçgen, doku, kemik)"""
	h = {**I.FACE, **o["head"], "under": "hat" in o}
	up = V(0, 0, G.EYE + o.get("head_lift", 0))
	S = o.get("head_scale", HEAD_SCALE)
	at = lambda f: (lambda p: f((p - up) / S) * S)
	tint_at = lambda f: (lambda p, n: f((p - up) / S, n))
	head = []
	if h["cut"] in ("bob", "bun") and not h["under"]:
		head.append(("sac", K.bob_field if h["cut"] == "bob" else K.bun_field, K.hair_colour(h["hair"]), (-0.13, -0.13, -0.12), (0.13, 0.17, 0.16), 0.003, 600 if h["cut"] == "bob" else 120, 256))
	if o.get("hat"):
		head.append(("sapka", K.hat_field(o["hat"][0]), K.hat_colour(*o["hat"]), (-0.16, -0.19, -0.23), (0.16, 0.17, 0.18), 0.003, 900, 512))
	for n, f, c, lo, hi, cell, tris, size in head:
		yield n, at(f), tint_at(c), V(*lo) * S + up, V(*hi) * S + up, cell, tris, size, "head"
	kind, rgb = o["coat"]
	legs = o["legs"]
	if legs[0] == "pantolon" and o["shoes"][0] != "bot":
		legs = ("dar", legs[1])
	low = G.CUTS[kind]["rings"][0][0]
	extra = {k: o[k] for k in ("shirt", "trim", "button") if k in o}
	yield "kaban", G.coat_field(kind), G.coat_colour(kind, rgb, **extra), (-0.42, -0.27, low - 0.03), (0.42, 0.27, 1.55), 0.006, 1900, 1024, None
	yield "bacak", G.legs_field(legs[0]), G.legs_colour(*legs), (-0.21, -0.14, 0.05), (0.21, 0.15, 1.0), 0.007, 420, 256, None
	yield "ayakkabi", G.shoes_field(o["shoes"][0]), G.shoes_colour(*o["shoes"]), (-0.19, -0.21, -0.02), (0.19, 0.12, 0.45), 0.005, 560, 256, None
	glove = o.get("gloves")
	hand, tint = G.hand_field(glove is not None), G.hand_colour(h["skin"] * 0.95 if glove is None else glove, glove is not None)
	for side, k in (("L", 1), ("R", -1)):
		m = V(k, 1, 1)
		yield "el_" + side, (lambda p, m=m: hand(p * m)), (lambda p, n, m=m: tint(p * m, n * m)), tuple(np.minimum(V(0.22, -0.13, 0.66) * m, V(0.41, 0.05, 0.92) * m)), tuple(np.maximum(V(0.22, -0.13, 0.66) * m, V(0.41, 0.05, 0.92) * m)), 0.0026, 330, 128, "hand_" + side
	if o.get("scarf"):
		yield "atki", G.neck_scarf_field, G.neck_scarf_colour(*o["scarf"]), (-0.15, -0.19, 1.13), (0.15, 0.17, 1.54), 0.004, 620, 256, "chest"


def skeleton(name):
	arm = bpy.data.armatures.new(name)
	ob = bpy.data.objects.new(name, arm)
	bpy.context.scene.collection.objects.link(ob)
	bpy.context.view_layer.objects.active = ob
	bpy.ops.object.mode_set(mode="EDIT")
	for n, (parent, a, b) in BONES.items():
		e = arm.edit_bones.new(n)
		e.head, e.tail = a, b
		if parent:
			e.parent = arm.edit_bones[parent]
	bpy.ops.object.mode_set(mode="OBJECT")
	return ob


def bind(ob, rig, bone):
	v = np.array([x.co for x in ob.data.vertices], np.float32)
	if bone:
		weights = {bone: np.ones(len(v), np.float32)}
	else:
		use = [b for b in BONES if b != "head" and not b.startswith("hand")]
		if ob["parca"] != "kaban":
			use = [b for b in use if b == "hips" or b.startswith(("leg", "shin"))]
		reach = {b: np.maximum(rod(v, *BONES[b][1:], 0.0), 0.004) for b in use}
		for b in use:  # gövde kemikleri kalın, kollar ince
			if b in ("hips", "chest"):
				reach[b] = np.maximum(reach[b] - 0.10, 0.004)
			if b[-2:] in ("_L", "_R"):
				reach[b] = reach[b] + 10 * (v[:, 0] * (1 if b[-1] == "L" else -1) < -0.0)
		w = np.stack([1 / reach[b] ** 4 for b in use], 1)
		w /= w.sum(1, keepdims=True)
		w[w < 0.04] = 0
		w /= w.sum(1, keepdims=True)
		weights = {b: w[:, i] for i, b in enumerate(use)}
	for b, w in weights.items():
		g = ob.vertex_groups.new(name=b)
		for i in np.nonzero(w)[0]:
			g.add([int(i)], float(w[i]), "REPLACE")
	ob.parent = rig
	m = ob.modifiers.new("iskelet", "ARMATURE")
	m.object = rig


def build(name, o):
	rig = skeleton(name)
	parts = []
	for n, field, colour, lo, hi, cell, tris, size, bone in pieces(o):
		ob = weave(f"{name}_{n}", field, colour, lo, hi, cell, tris, size)
		ob["parca"] = n
		bind(ob, rig, bone)
		parts.append(ob)
	for n, ob in zip(("kafa", "goz"), I.head(name + "_kafa", {**o["head"], "under": "hat" in o})[:2]):
		for v in ob.data.vertices:
			v.co = v.co * o.get("head_scale", HEAD_SCALE) + Vector((0, 0, G.EYE + o.get("head_lift", 0)))
		ob["parca"] = n
		bind(ob, rig, "head")
		parts.append(ob)
	if o.get("bag"):
		kind = o["bag"][0]
		ob = weave(f"{name}_esya", G.bag_field(kind), G.bag_colour(*o["bag"]), (-0.17, -0.33, -0.50), (0.17, 0.33, 0.05), 0.005, 420, 256)
		ob["parca"] = "esya"
		parts.append(ob)
	b = o.get("build", 1.0)
	s = o.get("scale", 1.0)
	rig.scale = (s * b, s * b, s)
	return rig, parts


def turn(rig, bone, axis, angle):
	"""Kemiği dünya ekseninde (x yan, y ileri/geri, z dikey) döndürür."""
	p = rig.pose.bones[bone]
	r = p.bone.matrix_local.to_3x3()
	p.rotation_mode = "QUATERNION"
	p.rotation_quaternion = p.rotation_quaternion @ (r.inverted() @ Matrix.Rotation(angle, 3, axis) @ r).to_quaternion()


def stand(rig, parts, o, carry="L", seed=0):
	pose = o.get("pose", {})
	rng = np.random.default_rng(seed)
	stoop = pose.get("stoop", 0.0)
	turn(rig, "chest", "X", stoop)
	turn(rig, "head", "X", -stoop * 0.7)
	turn(rig, "head", "Z", pose.get("yaw", 0.0))
	for s, k in (("L", 1), ("R", -1)):
		turn(rig, "arm_" + s, "Y", k * (0.13 if carry != s else 0.08))
		turn(rig, "arm_" + s, "X", -stoop + (0.05 if s == "R" else 0))
		turn(rig, "fore_" + s, "X", -0.20 if s != carry else -0.02)
		turn(rig, "fore_" + s, "Y", k * 0.10)
	turn(rig, "leg_L", "X", -0.05); turn(rig, "leg_R", "X", 0.03); turn(rig, "shin_L", "X", 0.05)
	bpy.context.view_layer.update()
	for ob in parts:
		if ob["parca"] == "esya":
			hand = rig.pose.bones["hand_" + carry]
			grip = hand.head.lerp(hand.tail, 0.92)
			ob.parent = rig
			ob.rotation_euler = (0, 0, 0.12)
			ob.location = grip + Vector((-0.012, 0, 0.018))


def triangles(parts):
	return sum(len(p.data.polygons) for p in parts)


if __name__ == "__main__":
	out = sys.argv[1]
	os.makedirs(out, exist_ok=True)
	for name in sys.argv[2:] or CAST:
		t = time.time()
		clear()
		rig, parts = build(name, CAST[name])
		bpy.ops.wm.save_as_mainfile(filepath=f"{out}/{name}.blend")
		bpy.ops.export_scene.gltf(filepath=f"{out}/{name}.glb", export_format="GLB")
		print("KADRO", name, triangles(parts), {p["parca"]: len(p.data.polygons) for p in parts}, round(time.time() - t, 1), flush=True)
