extends SceneTree
## Km 64 — Ana menü: motorun yazısı yerine oyunun resmi, müzik, ayarlar, dil ve yeni oyun.
## Çalıştırma (proje kökünden):
##   godot --headless --import
##   godot --headless --script res://tests/title_test.gd

var _failures: int = 0


func _initialize() -> void:
	DKSaveSlots.folder = "user://deneme_title"      # oyuncunun kayıtlarına dokunma
	_run()


func _run() -> void:
	var splash: String = ProjectSettings.get_setting("application/boot_splash/image")
	_check(FileAccess.file_exists(splash), "motorun açılış resmi oyunun kendi resmi")
	_check(ResourceLoader.exists(ProjectSettings.get_setting("application/config/icon")), "oyun ikonu var")
	_check(FileAccess.file_exists(ProjectSettings.get_setting("application/config/windows_native_icon")), "Windows ikonu var")

	for slot in DKSaveSlots.SLOTS:
		DirAccess.remove_absolute(DKSaveSlots._path(slot))
	var main: String = ProjectSettings.get_setting("application/run/main_scene")
	change_scene_to_file(main)
	await scene_changed
	var title := current_scene as DKTitleScreen
	_check(title != null, "oyun açılış ekranıyla başlıyor")
	_check(title.get_node("Version").text == "v%s" % ProjectSettings.get_setting("application/config/version"), "sürüm numarası görünüyor")

	_check(title._music.playing and title._music.stream.loop, "menü müziği çalıyor")
	_check(title._buttons["continue"].disabled and title._buttons["load"].disabled, "kayıt yokken Devam et ve Kayıtlı oyunlar kapalı")
	_check(title._track.faint == [0, 2] and title._track.stops.size() == DKTitleScreen.ENTRIES.size(), "kapalı seçeneklerin durağı soluk")
	title.press("settings")
	_check(title.settings.visible, "ayarlar açılıyor")
	var language: String = DKSettings.values["language"]
	while DKSettings.values["language"] != "en":
		title.settings.step("language", 1)
	_check(title.tr("Yeni oyun") == "New game", "dil İngilizceye geçiyor")
	while DKSettings.values["language"] != language:
		title.settings.step("language", 1)
	title.settings.close()
	title.press("credits")
	_check(title.credits.visible, "emeği geçenler açılıyor")
	title._close_credits()
	_check(current_scene == title, "menüde gezinmek oyunu başlatmıyor")

	title.press("new")
	await scene_changed
	_check(current_scene.scene_file_path == DKTitleScreen.GAME, "Yeni oyun tren sahnesini açıyor")
	await process_frame
	_check(current_scene.film != null and current_scene.view == current_scene.View.FILM, "oyun haber filmiyle başlıyor")

	print("\n%s" % ("TÜM TESTLER GEÇTİ" if _failures == 0 else "%d HATA" % _failures))
	quit(_failures)


func _check(ok: bool, label: String) -> void:
	print("  [%s] %s" % ["OK" if ok else "HATA", label])
	if not ok:
		_failures += 1
