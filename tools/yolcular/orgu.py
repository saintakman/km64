"""Blender tarafı: sık ağı az çokgene indirir, UV açar, dokuyu boyar."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from cekirdek import *


def clear():
	bpy.ops.wm.read_factory_settings(use_empty=True)


def _reduce(name, field, low, high, cell, tris, symmetric):
	v, f = sculpt(field, low, high, cell)
	mesh = bpy.data.meshes.new(name)
	mesh.from_pydata(v.tolist(), [], f.tolist())
	ob = bpy.data.objects.new(name, mesh)
	bpy.context.scene.collection.objects.link(ob)
	bpy.context.view_layer.objects.active = ob
	bpy.ops.object.select_all(action="DESELECT")
	ob.select_set(True)
	m = ob.modifiers.new("az", "DECIMATE")
	m.ratio = min(1.0, tris / len(f))
	m.use_symmetry = symmetric
	bpy.ops.object.modifier_apply(modifier="az")
	return ob


def weave(name, field, colour, low, high, cell, tris, size=256, symmetric=False, rough=0.85, angle=66.0, reach=0.03, depth=0.75):
	best = None
	for attempt in range(4):  # indirgeme bazen üçgeni ters katlar; temiz çıkana kadar ızgarayı azıcık değiştir
		ob = _reduce(name, field, low, high, cell * (1 - 0.06 * attempt), tris, symmetric)
		mid = np.array([t.center for t in ob.data.polygons], np.float32)
		face = np.array([t.normal for t in ob.data.polygons], np.float32)
		area = np.array([t.area for t in ob.data.polygons], np.float32)
		bad = area[(face * grad(field, mid)).sum(1) < 0.1].sum() / area.sum()
		if best is None or bad < best[0]:
			if best:
				bpy.data.objects.remove(best[1])
			best = (bad, ob)
		else:
			bpy.data.objects.remove(ob)
		if bad < 0.004:
			break
	ob = best[1]
	ob.name = name
	bpy.context.view_layer.objects.active = ob
	bpy.ops.object.select_all(action="DESELECT")
	ob.select_set(True)
	bpy.ops.object.mode_set(mode="EDIT")
	bpy.ops.mesh.select_all(action="SELECT")
	bpy.ops.mesh.quads_convert_to_tris()
	bpy.ops.uv.smart_project(angle_limit=np.radians(angle), island_margin=0.006, area_weight=0.3)
	bpy.ops.object.mode_set(mode="OBJECT")
	mesh = ob.data
	for poly in mesh.polygons:
		poly.use_smooth = True
	verts = np.empty(len(mesh.vertices) * 3, np.float32); mesh.vertices.foreach_get("co", verts)
	idx = np.empty(len(mesh.loops), np.int32); mesh.loops.foreach_get("vertex_index", idx)
	uv = np.empty(len(mesh.loops) * 2, np.float32); mesh.uv_layers.active.data.foreach_get("uv", uv)
	verts, faces, uvs = verts.reshape(-1, 3), idx.reshape(-1, 3), uv.reshape(-1, 3, 2)
	rgb = paint(field, colour, verts, faces, uvs, size, reach, depth)
	image = bpy.data.images.new(name, size, size)
	full = np.ones((size, size, 4), np.float32)
	full[..., :3] = rgb[::-1]
	image.pixels.foreach_set(full.ravel())
	image.pack()
	mat = bpy.data.materials.new(name)
	mat.use_nodes = True
	bsdf = mat.node_tree.nodes["Principled BSDF"]
	bsdf.inputs["Roughness"].default_value = rough
	bsdf.inputs["Specular IOR Level"].default_value = 0.25
	tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
	tex.image = image
	mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
	mesh.materials.append(mat)
	return ob


def studio(width, height, samples=24, back=(0.16, 0.175, 0.19)):
	s = bpy.context.scene
	s.render.engine = "CYCLES"
	s.cycles.device = "CPU"
	s.cycles.samples = samples
	s.cycles.use_denoising = True
	s.cycles.max_bounces = 3
	s.render.resolution_x, s.render.resolution_y = width, height
	s.view_settings.view_transform = "Standard"
	s.world = bpy.data.worlds.new("w")
	s.world.use_nodes = True
	s.world.node_tree.nodes["Background"].inputs[0].default_value = (0.42, 0.50, 0.60, 1)
	s.world.node_tree.nodes["Background"].inputs[1].default_value = 0.55
	def lamp(at, to, power, size, colour):
		from mathutils import Vector
		l = bpy.data.lights.new("l", "AREA"); l.energy = power; l.size = size; l.color = colour
		o = bpy.data.objects.new("l", l); o.location = at
		o.rotation_euler = (Vector(to) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
		s.collection.objects.link(o)
	return lamp


def camera(at, to, lens=60):
	from mathutils import Vector
	c = bpy.data.cameras.new("c"); c.lens = lens
	o = bpy.data.objects.new("c", c); o.location = at
	o.rotation_euler = (Vector(to) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
	bpy.context.scene.collection.objects.link(o)
	bpy.context.scene.camera = o
	return o


def shoot(path):
	bpy.context.scene.render.filepath = path
	bpy.ops.render.render(write_still=True)
