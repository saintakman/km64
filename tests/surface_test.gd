extends SceneTree
## Trenin içinde aynı düzlemde üst üste binen, farklı malzemeli yüzeyleri arar: ekran kartı hangisini çizeceğini seçemez, yüzey titreşir.
## Kapılar kapalıyken, yarı açıkken ve açıkken bakılır. Çekmecedeki tabancanın çekmeceden taşmadığı da ölçülür.
##   godot --headless --script res://tests/surface_test.gd

const SKIN := 0.0015      ## bundan yakın iki yüzey aynı düzlemde sayılır
const AREA := 0.0004      ## metrekare; daha küçük örtüşme görünmez

var _failures := 0


func _initialize() -> void:
	DKSaveSlots.folder = "user://deneme_surface"
	_run()


func _run() -> void:
	var scene: Node3D = load("res://scenes/TrainTest.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.stop_at("KORVAN")
	await process_frame
	_audit(scene.car, "kapılar kapalı")
	for item in scene.car.find_children("*", "", true, false):
		if item is DKInteractable and (str(item.prompt.call()).contains("ompartıman") or str(item.prompt.call()).contains("Tuvalet:")):
			item.used.emit(1)
	scene.car.open_door()
	await create_timer(0.25).timeout
	_audit(scene.car, "kapılar açılırken")
	await create_timer(1.2).timeout
	_audit(scene.car, "kapılar açık")
	_check_gun(scene.sidearm)
	print("Yüzey denetimi: %s" % ("TAMAM" if _failures == 0 else "%d HATA" % _failures))
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["ok   " if ok else "HATA ", what])
	if not ok:
		_failures += 1


func _check_gun(sidearm: DKSidearm) -> void:
	var into: Transform3D = sidearm._tray.global_transform.affine_inverse()
	var gun := AABB()
	for mesh in sidearm._stored.find_children("*", "MeshInstance3D", true, false):
		var part: AABB = into * mesh.global_transform * mesh.get_aabb()
		gun = part if gun.size == Vector3.ZERO else gun.merge(part)
	var side := DKSidearm.SIZE.x * 0.5 - 0.026
	_check(gun.position.x > -side and gun.end.x < side, "tabanca çekmecenin yanlarından taşmıyor")
	_check(gun.position.z > -DKSidearm.SIZE.z and gun.end.z < 0.0, "tabanca çekmecenin önünden ve arkasından taşmıyor")
	_check(gun.end.y < DKSidearm.SIZE.y * 0.5, "tabanca çekmecenin üstünden taşmıyor")


func _audit(car: Node3D, when: String) -> void:
	var planes := {}
	for mesh in car.find_children("*", "MeshInstance3D", true, false):
		if mesh.is_visible_in_tree() and mesh.mesh != null:
			_collect(mesh, planes)
	var spots := {}
	for key in planes:
		var axis: int = key.x
		for offset in 2:       # komşu dilime düşen yüzeyler de karşılaştırılır
			var others: Array = planes.get(key + Vector3i(0, 0, offset), [])
			for i in planes[key].size():
				var a: Dictionary = planes[key][i]
				for j in range(i + 1 if offset == 0 else 0, others.size()):
					var b: Dictionary = others[j]
					if a["paint"] == b["paint"] or a["layers"] & b["layers"] == 0 or absf(a["at"] - b["at"]) > SKIN or not a["box"].intersects(b["box"]):
						continue
					var area := 0.0
					var middle := Vector2.ZERO
					for shape in Geometry2D.intersect_polygons(a["shape"], b["shape"]):
						area += absf(_area(shape))
						middle = shape[0]
					if area > AREA:
						var at := Vector3.ZERO
						at[axis] = a["at"]
						at[(axis + 1) % 3] = middle.x
						at[(axis + 2) % 3] = middle.y
						spots["%s / %s, eksen %s" % [a["name"], b["name"], "xyz"[axis]]] = "%.3f %.3f %.3f, %.1f cm²" % [at.x, at.y, at.z, area * 10000.0]
	for pair in spots:
		print("        %s: %s" % [pair, spots[pair]])
	_check(spots.is_empty(), "%s: titreşen yüzey yok (%d çift)" % [when, spots.size()])


func _area(shape: PackedVector2Array) -> float:
	var out := 0.0
	for i in shape.size():
		out += shape[i].cross(shape[(i + 1) % shape.size()])
	return out * 0.5


## Eksene paralel üçgenler: (eksen, yön, dilim) -> üçgenler.
func _collect(mesh: MeshInstance3D, planes: Dictionary) -> void:
	for surface in mesh.mesh.get_surface_count():
		var arrays := mesh.mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var tint = arrays[Mesh.ARRAY_COLOR]      # boya rengi köşelerdedir
		var order := PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] != null:
			order = arrays[Mesh.ARRAY_INDEX]
		else:
			order = PackedInt32Array(range(points.size()))
		for i in range(0, order.size() - 2, 3):
			var a := mesh.global_transform * points[order[i]]
			var b := mesh.global_transform * points[order[i + 1]]
			var c := mesh.global_transform * points[order[i + 2]]
			var normal := (c - a).cross(b - a).normalized()
			var axis := normal.abs().max_axis_index()
			if absf(normal[axis]) < 0.9999 or (axis == 1 and (a.y < 0.02 if normal.y < 0.0 else a.y > DKTrainCar.HEIGHT - 0.01)):
				continue               # yere bakan altlar ve tavana dayanan üstler görünmez
			var shape := PackedVector2Array()
			for p in [a, b, c]:
				shape.append(Vector2(p[(axis + 1) % 3], p[(axis + 2) % 3]))
			var box := Rect2(shape[0], Vector2.ZERO).expand(shape[1]).expand(shape[2])
			var key := Vector3i(axis, int(signf(normal[axis])), floori(a[axis] / SKIN))
			if not planes.has(key):
				planes[key] = []
			planes[key].append({"at": a[axis], "shape": shape, "box": box, "layers": mesh.layers, "name": "%s/%s#%d" % [mesh.get_parent().name, mesh.name, surface],
				"paint": [mesh.get_active_material(surface), tint[order[i]] if tint != null else Color.WHITE]})
