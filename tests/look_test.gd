extends SceneTree
## Km 64 — görüntü: LOD ve gizleme sınırları, yolcuların görünüşü, Gün 1 yolcuları ve afişler.
## Çalıştırma (proje kökünden):
##   godot --headless --import
##   godot --headless --script res://tests/look_test.gd

var _failures: int = 0


func _initialize() -> void:
	DKSaveSlots.folder = "user://deneme_look"      # oyuncunun kayıtlarına dokunma
	_run()


func _run() -> void:
	_check_figures()
	var scene: Node3D = load("res://scenes/TrainTest.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	_check(ProjectSettings.get_setting("rendering/occlusion_culling/use_occlusion_culling"), "duvar arkası gizleme açık")
	var occluders := scene.find_children("*", "OccluderInstance3D", true, false)
	_check(occluders.size() >= 3, "trende ve garda engel yüzeyleri var (%d)" % occluders.size())
	_check_day_one(scene)
	_check_posters(scene)
	scene.queue_free()
	await process_frame
	print("\n%s" % ("TÜM TESTLER GEÇTİ" if _failures == 0 else "%d TEST BAŞARISIZ" % _failures))
	quit(0 if _failures == 0 else 1)


## Uzaklaştıkça geometri azalır, silüet (boy ve en) korunur.
func _check_figures() -> void:
	var look := DKFigure.passenger_look({"sex": "female"})
	var counts: Array[int] = []
	var tall: Array[float] = []
	for lod in 4:
		var arrays := DKFigureMesh.build(look, "stand", lod)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var index: Variant = arrays[Mesh.ARRAY_INDEX]
		counts.append((index.size() if index != null else points.size()) / 3)
		var box := AABB(points[0], Vector3.ZERO)
		for p in points:
			box = box.expand(p)
		tall.append(box.size.y)
	print("  insan üçgenleri: %s, boylar: %s" % [counts, tall])
	_check(counts[1] <= counts[0] * 0.75 and counts[2] <= counts[0] * 0.42 and counts[3] <= counts[0] * 0.2, "dört LOD giderek hafifliyor")
	_check(tall.max() - tall.min() < 0.06, "silüetin boyu LOD'larda aynı")


func _check_day_one(scene: Node3D) -> void:
	scene.start_day(1)
	var total := 0
	var women := 0
	for i in scene.calls.size() - 1:
		scene.stop_at(scene.calls[i])
		scene.boarding.open_doors(scene.calls[i], 1, scene.calls.slice(i + 1))
		total += scene.boarding.waiting.size()
		for entry in scene.boarding.waiting:
			women += int(DKFigure.is_woman(entry["passenger"]["visuals"]))
	_check(total in [4, 5], "ilk gün %d yolcu biniyor" % total)
	_check(women >= 1 and women < total, "aralarında %d kadın var" % women)


func _check_posters(scene: Node3D) -> void:
	_check(DKPoster.POSTERS.size() >= 20, "%d afiş var" % DKPoster.POSTERS.size())
	for id in DKPoster.POSTERS:
		if not ResourceLoader.exists(DKPoster.FOLDER + id + ".png"):
			_check(false, "%s afişinin resmi var" % id)
	var seen := {}
	for holder in scene.car.find_children("Poster_*", "", true, false):
		var id := str(holder.name).trim_prefix("Poster_").rstrip("0123456789")
		if DKPoster.POSTERS.has(id):
			seen[id] = seen.get(id, 0) + 1
	_check(seen.size() >= 10 and seen.values().max() == 1, "trende %d farklı afiş asılı, hiçbiri tekrar etmiyor" % seen.size())


func _check(ok: bool, label: String) -> void:
	print(("  [OK]   " if ok else "  [HATA] ") + label)
	if not ok:
		_failures += 1
