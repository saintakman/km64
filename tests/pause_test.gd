extends SceneTree
## Km 64 — Esc menüsü oyunu durdurur; eşya sesleri düz gürültü değildir.
## Çalıştırma (proje kökünden):
##   godot --headless --import
##   godot --headless --script res://tests/pause_test.gd

var _failures: int = 0


func _initialize() -> void:
	DKSaveSlots.folder = "user://deneme_pause"      # oyuncunun kayıtlarına dokunma
	_run()


func _run() -> void:
	_check_sounds()
	var scene: Node3D = load("res://scenes/TrainTest.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	var menu: DKPauseMenu = scene.menu
	scene.jump_to(20.0)
	scene.drive.lever = DKTrainDrive.COAST
	scene.drive.speed_kmh = 70.0
	await _press(KEY_ESCAPE)
	_check(menu.visible and paused, "Esc menüyü açıyor, oyun duruyor")
	_check(menu._words["clock"].text == scene.drive.clock_text() and menu._words["day"].text != "" and menu._words["place"].text != "", "solda saat, gün ve yer yazıyor")
	menu._buttons["settings"].grab_focus()
	await create_timer(0.8).timeout
	_check(menu._track.train.is_equal_approx(menu._track.stops[2]), "kırmızı tren seçilen durağa kayıyor")
	for id in menu._buttons:
		_check(menu._buttons[id].position.x > menu.LINE.x + 5.0, "%s yazısı çizginin üstüne binmiyor" % id)
	var km: float = scene.drive.km
	var clock: float = scene.drive.clock_seconds
	await create_timer(0.6).timeout
	_check(scene.drive.km == km and scene.drive.clock_seconds == clock, "tren ve saat ilerlemiyor")
	menu.press("settings")
	_check(menu.settings.visible, "ayarlar Esc menüsünden açılıyor")
	var before: Dictionary = DKSettings.values.duplicate()
	menu.settings.step("mouse_speed", 1)
	menu.settings.step("fov", 1)
	_check(is_equal_approx(scene.player.look_scale, DKSettings.values["mouse_speed"] / 100.0) and DKSettings.values["mouse_speed"] != before["mouse_speed"], "fare hızı değişiyor")
	_check(is_equal_approx(scene.player.camera.fov, DKSettings.values["fov"]) and DKSettings.values["fov"] != before["fov"], "bakış açısı değişiyor")
	_check(menu._spine.visible and not menu._card.visible, "ayarlar açıkken duraklar gizli, çizgi yerinde")
	menu.settings.step("mouse_speed", -1)
	menu.settings.step("fov", -1)
	await _press(KEY_ESCAPE)
	_check(menu.visible and not menu.settings.visible, "Esc önce ayarları kapatıyor")
	await _press(KEY_ESCAPE)
	_check(not menu.visible and not paused, "Esc yeniden devam ettiriyor")
	await create_timer(0.4).timeout
	_check(scene.drive.km > km, "tren kaldığı yerden sürüyor")

	await _press(KEY_M)
	await _press(KEY_ESCAPE)
	_check(scene.view == scene.View.WALK and not menu.visible, "haritada Esc önce haritayı kapatıyor")

	menu.open()
	menu.press("restart")
	_check(paused and menu.visible, "baştan başlatma önce onay istiyor")
	menu.press("restart")
	await process_frame
	_check(not paused and scene.station_here() == "KORVAN", "onayla gün ilk gardan başlıyor")

	scene.car._use_door(1)
	scene.open_desk()
	await create_timer(1.2).timeout
	await _press(KEY_ESCAPE)
	_check(menu.visible and scene.view == scene.View.DESK, "masada da menü açılıyor")
	await _press(KEY_ESCAPE)
	_check(scene.view == scene.View.DESK and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, "masaya geri dönülüyor")

	scene.queue_free()
	await process_frame
	print("\n%s" % ("TÜM TESTLER GEÇTİ" if _failures == 0 else "%d TEST BAŞARISIZ" % _failures))
	quit(0 if _failures == 0 else 1)


## Beyaz gürültüde ardışık örnekler ilişkisizdir (0'a yakın); perdeli seste birbirini izler (1'e yakın).
func _check_sounds() -> void:
	var sounds := {
		"çay kahve": DKPlaceholderSounds.pour(), "sifon": DKPlaceholderSounds.flush(), "musluk": DKPlaceholderSounds.tap(),
		"tuvalet": DKPlaceholderSounds.toilet(), "yudum": DKPlaceholderSounds.sip(),
	}
	for title in sounds:
		var bytes: PackedByteArray = sounds[title].data
		var product := 0.0
		var energy := 0.0
		var peak := 0.0
		var last := 0.0
		for i in bytes.size() / 2:
			var value := bytes.decode_s16(i * 2) / 32767.0
			product += value * last
			energy += value * value
			peak = maxf(peak, absf(value))
			last = value
		_check(product / energy > 0.93 and peak > 0.1 and peak < 0.99, "%s sesi hışırtı değil (%.2f), patlamıyor (tepe %.2f)" % [title, product / energy, peak])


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
