"""Yolcuyu oyunun kullanacağı hâle getirir: bütün parçalar tek ağ ve tek doku olur, dört ayrıntı düzeyi çıkar.

    python birlestir.py <kadro klasörü> <çıktı klasörü> [ad ...]
Çıktı: <ad>.png (doku), <ad>_normal.png (yakın yüz ayrıntısı), <ad>.bin (ağlar) ve <ad>.json (eklemler, uzunluklar).
Eksenler Godot'a çevrilir: y yukarı, yüz +z'ye bakar. Kemik sırası DKFigureMesh ile aynıdır."""
from kadro import *
from PIL import Image

ORDER = ["hips", "chest", "head", "arm_R", "fore_R", "arm_L", "fore_L", "leg_R", "shin_R", "leg_L", "shin_L", "foot_R", "foot_L"]
LEVELS = [None, 2200, 700, 220]
SIZE = 1024
PLACES = {"kafa": (0, 0, 512), "kaban": (512, 0, 512), "sapka": (0, 512, 256), "sac": (256, 512, 256), "bacak": (512, 512, 256), "ayakkabi": (768, 512, 256), "atki": (0, 768, 256), "esya": (256, 768, 256),
	"el_L": (512, 768, 128), "el_R": (640, 768, 128), "goz": (512, 896, 128)}


def pixels(image):
	a = np.empty(len(image.pixels), np.float32)
	image.pixels.foreach_get(a)
	return Image.fromarray((np.clip(a.reshape(image.size[1], image.size[0], 4)[::-1, :, :3], 0, 1) * 255 + 0.5).astype(np.uint8))


def merge(name, source, out):
	clear()
	with bpy.data.libraries.load(f"{source}/{name}.blend") as (there, here):
		here.objects = there.objects
	for ob in here.objects:
		bpy.context.scene.collection.objects.link(ob)
	rig = next(o for o in here.objects if o.type == "ARMATURE")
	parts = [o for o in here.objects if o.type == "MESH"]
	o = {**CAST[name], "pose": {}}
	rig.scale = (o.get("build", 1.0), o.get("build", 1.0), 1.0)
	bpy.context.view_layer.update()
	stand(rig, parts, o)
	bpy.context.view_layer.update()
	joints = {b: list(rig.matrix_world @ rig.pose.bones[b].head) for b in ORDER if not b.startswith("foot")}
	for s in "LR":  # ayak bileği: baldır kemiğinin ucuna yakın
		shin = rig.pose.bones["shin_" + s]
		joints["foot_" + s] = list(rig.matrix_world @ shin.head.lerp(shin.tail, 0.88))
	atlas, bumps = Image.new("RGB", (SIZE, SIZE)), Image.new("RGB", (SIZE // 2, SIZE // 2), (128, 128, 255))
	view = bpy.context.evaluated_depsgraph_get()
	for ob in parts:
		n = ob["parca"]
		x, y, s = PLACES[n]
		nodes = ob.data.materials[0].node_tree.nodes
		images = [k.image for k in nodes if k.type == "TEX_IMAGE"]
		colour = next(i for i in images if not i.name.endswith("_normal") and "_normal." not in i.name)
		atlas.paste(pixels(colour).resize((s, s), Image.LANCZOS), (x, y))
		for i in images:
			if i is not colour:
				bumps.paste(pixels(i).resize((s // 2, s // 2), Image.LANCZOS), (x // 2, y // 2))
		# duruşu ağa işle
		world = ob.matrix_world.copy()
		fixed = bpy.data.meshes.new_from_object(ob.evaluated_get(view))
		uv = np.empty(len(fixed.loops) * 2, np.float32)
		fixed.uv_layers.active.data.foreach_get("uv", uv)
		uv = uv.reshape(-1, 2)
		uv[:, 0] = (x + uv[:, 0] * s) / SIZE
		uv[:, 1] = 1 - (y + (1 - uv[:, 1]) * s) / SIZE
		fixed.uv_layers.active.data.foreach_set("uv", uv.ravel())
		fixed.uv_layers.active.name = "UVMap"
		fixed.transform(world)
		_outward(fixed)
		ob.parent = None
		ob.modifiers.clear()
		ob.data = fixed
		ob.matrix_world = Matrix.Identity(4)
		if n == "ayakkabi":
			_ankles(ob, joints)
		if n == "esya":
			ob.vertex_groups.new(name="hand_L").add(list(range(len(fixed.vertices))), 1.0, "REPLACE")
	bpy.ops.object.select_all(action="DESELECT")
	for ob in parts:
		ob.select_set(True)
	bpy.context.view_layer.objects.active = parts[0]
	bpy.ops.object.join()
	whole = parts[0]
	atlas.save(f"{out}/{name}.png")
	bumps.save(f"{out}/{name}_normal.png")
	total = len(whole.data.polygons)
	blob, levels = [], []
	for want in LEVELS:
		ob = whole.copy(); ob.data = whole.data.copy()
		bpy.context.scene.collection.objects.link(ob)
		if want:
			bpy.context.view_layer.objects.active = ob
			m = ob.modifiers.new("az", "DECIMATE"); m.ratio = want / total
			bpy.ops.object.modifier_apply(modifier="az")
		arrays = _arrays(ob)
		levels.append({"vertices": len(arrays[0]), "indices": arrays[-1].size, "triangles": arrays[-1].size // 3})
		blob += [a.astype("<i4" if a.dtype.kind == "i" else "<f4").tobytes() for a in arrays]
	open(f"{out}/{name}.bin", "wb").write(b"".join(blob))
	turned = {b: [p[0], p[2], -p[1]] for b, p in joints.items()}
	json.dump({"joints": [turned[b] for b in ORDER], "levels": levels, "scale": o.get("scale", 1.0), "woman": bool(o["head"].get("woman"))}, open(f"{out}/{name}.json", "w"))
	print("BIRLESTI", name, [l["triangles"] for l in levels], flush=True)


def _ankles(ob, joints):
	"""Bileğin altı ayak kemiğine geçer; koncu baldırda kalır."""
	feet = {s: ob.vertex_groups.new(name="foot_" + s) for s in "LR"}
	for v in ob.data.vertices:
		s = "L" if v.co.x > 0 else "R"
		a = joints["foot_" + s]
		share = min(max((a[2] + 0.055 - v.co.z + 0.5 * max(a[1] - 0.05 - v.co.y, 0)) / 0.075, 0), 1)
		if share > 0:
			for g in list(v.groups):
				ob.vertex_groups[g.group].add([v.index], g.weight * (1 - share), "REPLACE")
			feet[s].add([v.index], share, "REPLACE")


def _outward(mesh):
	"""Oyunda yüzlerin arkası çizilmez; içi dışına dönük parçayı (SDF'ten gelenler) çevirir."""
	mesh.calc_loop_triangles()
	at = np.empty(len(mesh.vertices) * 3, np.float32); mesh.vertices.foreach_get("co", at); at = at.reshape(-1, 3) - at.reshape(-1, 3).mean(0)
	tri = np.empty(len(mesh.loop_triangles) * 3, np.int32); mesh.loop_triangles.foreach_get("vertices", tri); tri = tri.reshape(-1, 3)
	if (at[tri[:, 0]] * np.cross(at[tri[:, 1]], at[tri[:, 2]])).sum() < 0:
		mesh.flip_normals()


def _arrays(ob):
	mesh = ob.data
	mesh.calc_loop_triangles()
	tri = np.empty(len(mesh.loop_triangles) * 3, np.int32); mesh.loop_triangles.foreach_get("loops", tri)
	vert = np.empty(len(mesh.loops), np.int32); mesh.loops.foreach_get("vertex_index", vert)
	co = np.empty(len(mesh.vertices) * 3, np.float32); mesh.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
	no = np.empty(len(mesh.loops) * 3, np.float32); mesh.corner_normals.foreach_get("vector", no); no = no.reshape(-1, 3)
	uv = np.empty(len(mesh.loops) * 2, np.float32); mesh.uv_layers.active.data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
	names = [g.name.replace("hand_", "fore_") for g in ob.vertex_groups]
	weight = np.zeros((len(co), len(ORDER)), np.float32)
	for v in mesh.vertices:
		for g in v.groups:
			weight[v.index, ORDER.index(names[g.group])] += g.weight
	top = np.argsort(-weight, 1)[:, :4]
	share = np.take_along_axis(weight, top, 1)
	share /= np.maximum(share.sum(1, keepdims=True), 1e-6)
	key = np.concatenate([vert[tri][:, None], np.round(uv[tri] * 4096).astype(np.int32), np.round(no[tri] * 24).astype(np.int32)], 1)
	_, first, back = np.unique(key, axis=0, return_index=True, return_inverse=True)
	loop = tri[first]
	v = vert[loop]
	to = lambda a: np.stack([a[:, 0], a[:, 2], -a[:, 1]], 1)
	index = back.reshape(-1, 3)[:, ::-1].astype(np.int32)  # Godot'ta ön yüz saat yönündedir
	flat = uv[loop].copy(); flat[:, 1] = 1 - flat[:, 1]
	return [to(co[v]), to(no[loop]), flat.astype(np.float32), top[v].astype(np.int32), share[v].astype(np.float32), index]


if __name__ == "__main__":
	os.makedirs(sys.argv[2], exist_ok=True)
	for name in sys.argv[3:] or CAST:
		merge(name, sys.argv[1], sys.argv[2])
