extends SceneTree
## Km 64 — kayıt: garda otomatik kayıt, yataktan yuvaya kayıt, menülerden yükleme, bozuk dosya. Dış bakış tuşunun kuralı.
## Çalıştırma (proje kökünden):
##   godot --headless --import
##   godot --headless --script res://tests/save_test.gd

var _failures: int = 0


func _initialize() -> void:
	DKSaveSlots.folder = "user://deneme_save"      # oyuncunun kayıtlarına dokunma
	for slot in DKSaveSlots.SLOTS:
		DirAccess.remove_absolute(DKSaveSlots._path(slot))
	_run()


func _run() -> void:
	root.size = Vector2i(640, 360)
	change_scene_to_file(DKTitleScreen.GAME)
	await scene_changed
	await process_frame
	await process_frame
	var scene := current_scene
	_check(DKSaveSlots.read(DKSaveSlots.AUTO).get("place", "") == "KORVAN", "ilk garda otomatik kayıt yazıldı")
	var first: float = DKSaveSlots.read(DKSaveSlots.AUTO)["saved_at"]
	await create_timer(0.3).timeout
	_check(DKSaveSlots.read(DKSaveSlots.AUTO)["saved_at"] == first, "aynı garda ikinci kez kaydetmiyor")
	await _check_outside_key(scene)

	# Korvan'dan yolcu al, eşyaları değiştir, sıradaki gara git
	scene.car._use_door(1)
	await create_timer(1.0).timeout
	var line: int = scene.boarding.waiting.size()
	for i in 2:
		var entry: Dictionary = scene.boarding.waiting.pop_front()
		scene.boarding._stepping_in.append(entry)
	scene.marks.add("question", Vector2(120, 80))
	scene.comforts.cigarettes = 13
	scene.comforts.need = 0.6
	scene.log_book.entries.append({"key": "a/b/3", "id": "OBS_DARK_SETTLEMENT", "place": "Lomka", "note": "", "line": "deneme", "day": 3})
	scene.sidearm.rounds = 2
	_check(line > 2, "Korvan'da sıra kuruldu (%d kişi)" % line)

	await _check_bed(scene)
	var here := DKSaveSlots.read("yuva1")
	_check(here["boarding"]["aboard"].size() == 2 and here["boarding"]["waiting"].size() == line - 2, "sıra ve onaylanan yolcular kayıtta")
	_check(not here["boarding"]["waiting"][0].is_empty() and here["boarding"]["waiting"][0].has("visuals"), "yolcu belgeleriyle birlikte yazılıyor")

	scene._jump_next()
	await process_frame
	await process_frame
	_check(DKSaveSlots.read(DKSaveSlots.AUTO)["place"] == "TEMRA-2", "farklı garda otomatik kayıt yenilendi")
	_check(DKSaveSlots.read(DKSaveSlots.AUTO)["boarding"]["aboard"].size() == 2, "yolcular trende kayıtlı")
	_check(DKSaveSlots.latest() == DKSaveSlots.AUTO, "Devam et en son kaydı buluyor")

	# Esc menüsünden yuvayı yükle
	scene.menu.open()
	scene.menu.press("load")
	_check(scene.menu.saves.visible, "Esc menüsünde kayıtlar açılıyor")
	scene.menu.saves.press("yuva1")
	_check(current_scene == scene and paused, "oyun sürerken yükleme onay istiyor")
	scene.menu.saves.press("yuva1")
	await scene_changed
	await process_frame
	await process_frame
	var loaded := current_scene
	_check(loaded != scene and not paused, "kayıt yeni sahnede açıldı")
	_check(loaded.station_here() == "KORVAN" and loaded.day == 3, "tren Korvan'da")
	_check(loaded.boarding.waiting.size() == line - 2 and loaded.boarding.aboard.size() == 2, "sıra ve yolcular yerinde")
	_check(loaded.marks.items == [{"kind": "question", "at": Vector2(120, 80)}], "harita işareti yerinde")
	_check(loaded.comforts.cigarettes == 13 and loaded.sidearm.rounds == 2, "sigara ve kurşun sayısı yerinde")
	_check(loaded.log_book.dark_places() == ["Lomka"], "seyir defteri yerinde")
	_check(DKSaveSlots.read(DKSaveSlots.AUTO)["place"] == "TEMRA-2", "yükleme otomatik kaydı ezmiyor")
	loaded.car._use_door(1)
	await create_timer(1.0).timeout
	loaded.open_desk()
	await create_timer(9.0).timeout
	_check(loaded.desk.has_documents(), "yüklenen yolcu masaya belgesini bırakıyor")

	# Yolda kayıt
	loaded._finish_desk()
	loaded.car.close_door()
	loaded.jump_to(40.0)
	loaded.drive.lever = 4
	loaded.drive.speed_kmh = 60.0
	await process_frame
	await process_frame
	var road: Dictionary = loaded.state()
	_check(DKSaveSlots.write("yuva2", road), "yolda da kaydediliyor")
	loaded.load_slot("yuva2")
	await scene_changed
	await process_frame
	var moving := current_scene
	_check(absf(moving.drive.km - road["km"]) < 0.5 and moving.drive.speed_kmh > 50.0 and moving.drive.lever == 4, "tren yolda aynı hızla sürüyor")

	_check_files()
	await _check_title()
	print("\n%s" % ("TÜM TESTLER GEÇTİ" if _failures == 0 else "%d TEST BAŞARISIZ" % _failures))
	quit(0 if _failures == 0 else 1)


func _check_outside_key(scene: Node3D) -> void:
	await _press(KEY_V)
	_check(scene.view == scene.View.OUTSIDE, "trendeyken V dışarıdan gösteriyor")
	await _press(KEY_V)
	_check(scene.view == scene.View.WALK, "V içeri döndürüyor")
	var inside: Vector3 = scene.player.position
	scene.player.position = Vector3(5.0, DKStationBuilder.PLATFORM + 0.02, -3.0)
	await _press(KEY_V)
	_check(scene.view == scene.View.WALK and scene._notice.text != "", "perondayken V çalışmıyor, nedeni yazıyor")
	_check(not scene._help.text.contains("V:"), "perondaki tuş satırında V yok")
	scene.player.position = inside
	await process_frame


## Yatağa kabinden bakılır; kart açılır, boş yuva hemen, dolu yuva ikinci tıkta yazılır.
func _check_bed(scene: Node3D) -> void:
	var player: DKPlayerController = scene.player
	player.position = Vector3(-0.35, 0.02, -5.6)
	player.rotation.y = PI * 0.5
	player.camera.rotation.x = -0.9
	for i in 10:
		await physics_frame
	_check(player.target != null and "Yatak" in player.target.prompt.call(), "oyuncu yatağa ulaşıp bakabiliyor")
	if player.target != null:
		player.use(1)
	_check(scene.view == scene.View.SAVE and scene.saves.visible, "yatak kayıt kartını açıyor")
	scene.saves.press(DKSaveSlots.AUTO)
	_check(scene.saves.visible, "otomatik yuvaya elle yazılamıyor")
	scene.saves.press("yuva1")
	_check(not scene.saves.visible and scene.view == scene.View.WALK, "boş yuvaya yazıp oyuna dönüyor")
	var at: float = DKSaveSlots.read("yuva1")["saved_at"]
	scene.open_saves()
	scene.saves.press("yuva1")
	_check(scene.saves.visible and DKSaveSlots.read("yuva1")["saved_at"] == at, "dolu yuva onay istiyor")
	await _press(KEY_ESCAPE)
	_check(not scene.saves.visible and not scene.menu.visible and scene.view == scene.View.WALK, "Esc kartı kapatıyor")


func _check_files() -> void:
	var file := FileAccess.open(DKSaveSlots._path("yuva3"), FileAccess.WRITE)
	file.store_string("bozuk")
	file.close()
	_check(DKSaveSlots.read("yuva3").is_empty(), "bozuk kayıt boş yuva sayılıyor")
	DKSaveSlots.write("yuva3", {"day": 1})
	var record := DKSaveSlots.read("yuva3")
	record["version"] = 99
	file = FileAccess.open(DKSaveSlots._path("yuva3"), FileAccess.WRITE)
	file.store_var(record)
	file.close()
	_check(DKSaveSlots.read("yuva3").is_empty(), "başka sürümün kaydı açılmıyor")


func _check_title() -> void:
	change_scene_to_file("res://scenes/Title.tscn")
	await scene_changed
	await process_frame
	var title := current_scene as DKTitleScreen
	_check(not title._buttons["continue"].disabled, "kayıt varken Devam et açık")
	title.press("new")
	_check(not title._starting, "yeni oyun otomatik kaydı silmeden önce soruyor")
	title.press("load")
	_check(title.saves.visible, "kayıtlı oyunlar açılıyor")
	title.saves.close()
	title.press("continue")
	await scene_changed
	await process_frame
	_check(current_scene.scene_file_path == DKTitleScreen.GAME and current_scene.film == null, "Devam et filmi atlayıp oyunu açıyor")
	_check(current_scene.view == current_scene.View.WALK and current_scene.drive.km > 39.0, "en son kayıttan sürüyor")


func _press(keycode: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
		await process_frame


func _check(ok: bool, label: String) -> void:
	print(("  [OK]   " if ok else "  [HATA] ") + label)
	if not ok:
		_failures += 1
