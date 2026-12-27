class_name DKSnowDrift
extends RefCounted
## Duvarın yere değdiği çizgiye savrulmuş kar: sert birleşim yerini örter. Çarpışması yoktur.
##   drift.along(yer, x0, x1)   yerin x'i duvar boyunca, z'si dışarı doğrudur   ...   drift.finish(kök)

const CELL := 14.0
const STRIDE := 0.45
const NEAR := 70.0

static var _material: ShaderMaterial

var tint := Color(0.66, 0.7, 0.77)
var _tools := {}


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://shaders/savruk.gdshader")
	return _material


## gaps: kapı önleri, [x0, x1] listesi. size: karın bolluğu.
func along(spot: Transform3D, from: float, to: float, gaps: Array = [], size := 1.0) -> void:
	var cursor := from
	var cuts := gaps.duplicate()
	cuts.sort_custom(func(a: Variant, b: Variant) -> bool: return a[0] < b[0])
	for gap in cuts:
		_strip(spot, cursor, minf(gap[0], to), size)
		cursor = maxf(cursor, gap[1])
	_strip(spot, cursor, to, size)


func _strip(spot: Transform3D, from: float, to: float, size: float) -> void:
	if to - from < 0.3:
		return
	var steps := maxi(ceili((to - from) / STRIDE), 2)
	var rows: Array = []
	for i in steps + 1:
		var x := lerpf(from, to, float(i) / steps)
		var foot := spot * Vector3(x, 0, 0)
		var wave := 0.5 + 0.28 * sin(foot.x * 1.7 + foot.z * 1.3) + 0.22 * sin(foot.x * 3.9 - foot.z * 4.7 + 1.0)
		var taper := clampf(minf(x - from, to - x) / 0.7, 0.12, 1.0)      # uçlara doğru incelir
		var high := (0.1 + 0.26 * wave) * size * taper
		var deep := (0.42 + 0.62 * wave) * size * (0.4 + 0.6 * taper)
		rows.append([[Vector3(x, high * 1.25, 0.012), 0.0], [Vector3(x, high, 0.03), 0.8], [Vector3(x, high * 0.42, deep * 0.36), 1.0],
			[Vector3(x, high * 0.1, deep * 0.72), 0.8], [Vector3(x, 0.006, deep), 0.0]])
	var key := (spot * Vector3((from + to) * 0.5, 0, 0) / CELL).round() * Vector3(1, 0, 1)
	if not _tools.has(key):
		_tools[key] = SurfaceTool.new()
		_tools[key].begin(Mesh.PRIMITIVE_TRIANGLES)
	var tool: SurfaceTool = _tools[key]
	for i in steps:
		for j in 4:
			for corner in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]:
				var point: Array = rows[corner[0]][corner[1]]
				var lean: float = [0.5, 0.75, 0.9, 0.97, 1.0][corner[1]]
				tool.set_normal((spot.basis * Vector3(0, lean, 1.0 - lean + 0.05)).normalized())
				tool.set_color(Color(tint.r, tint.g, tint.b, point[1]))
				tool.add_vertex(spot * (point[0] as Vector3))


## İki zeminin birleştiği düz çizgiyi örten alçak, kenarları seyrelen kar.
func seam(from: Vector3, to: Vector3, wide := 0.7) -> void:
	var long := from.distance_to(to)
	if long < 1.0:
		return
	var way := (to - from) / long
	var out := way.cross(Vector3.UP)
	for span in ceili(long / CELL):
		var a := span * CELL
		var b := minf(a + CELL, long)
		var key := (from + way * (a + b) * 0.5) / CELL
		key = key.round() * Vector3(1, 0, 1)
		if not _tools.has(key):
			_tools[key] = SurfaceTool.new()
			_tools[key].begin(Mesh.PRIMITIVE_TRIANGLES)
		var tool: SurfaceTool = _tools[key]
		var steps := maxi(ceili((b - a) / 0.9), 1)
		for i in steps:
			for j in 4:
				for corner in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]:
					var foot := from + way * lerpf(a, b, float(corner[0]) / steps)
					var wave := 0.5 + 0.3 * sin(foot.x * 1.9 + foot.z * 1.4) + 0.2 * sin(foot.x * 4.3 - foot.z * 3.7)
					var side: float = (corner[1] - 2) * 0.5
					tool.set_normal(Vector3.UP)
					tool.set_color(Color(tint.r, tint.g, tint.b, [0.0, 0.72, 1.0, 0.72, 0.0][corner[1]] * (0.75 + 0.25 * wave)))
					tool.add_vertex(foot + out * side * wide * (0.6 + 0.7 * wave) + Vector3(0, (1.0 - absf(side)) * (0.02 + 0.05 * wave), 0))


## Dikdörtgen zeminin dört kenarı.
func rim(rect: Rect2, y: float) -> void:
	var a := Vector3(rect.position.x, y, rect.position.y)
	var c := Vector3(rect.end.x, y, rect.end.y)
	for side in [[a, Vector3(c.x, y, a.z)], [Vector3(c.x, y, a.z), c], [c, Vector3(a.x, y, c.z)], [Vector3(a.x, y, c.z), a]]:
		seam(side[0], side[1])


func finish(root: Node3D) -> void:
	for key in _tools:
		var heap := MeshInstance3D.new()
		heap.mesh = (_tools[key] as SurfaceTool).commit()
		heap.material_override = material()
		heap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		heap.visibility_range_end = NEAR + heap.mesh.get_aabb().size.length() * 0.5
		root.add_child(heap)
	_tools.clear()
