extends SceneTree
## Km 64 — Açılış ekranı: motorun yazısı yerine oyunun resmi, sürüm numarası ve oyuna geçiş.
## Çalıştırma (proje kökünden):
##   godot --headless --import
##   godot --headless --script res://tests/title_test.gd

var _failures: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	var splash: String = ProjectSettings.get_setting("application/boot_splash/image")
	_check(FileAccess.file_exists(splash), "motorun açılış resmi oyunun kendi resmi")
	_check(ResourceLoader.exists(ProjectSettings.get_setting("application/config/icon")), "oyun ikonu var")
	_check(FileAccess.file_exists(ProjectSettings.get_setting("application/config/windows_native_icon")), "Windows ikonu var")

	var main: String = ProjectSettings.get_setting("application/run/main_scene")
	change_scene_to_file(main)
	await scene_changed
	var title := current_scene as DKTitleScreen
	_check(title != null, "oyun açılış ekranıyla başlıyor")
	_check(title.get_node("Version").text == "v%s" % ProjectSettings.get_setting("application/config/version"), "sürüm numarası görünüyor")

	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(5, 5)
	root.push_input(motion)
	await create_timer(0.8).timeout
	_check(current_scene == title, "fare oynatmak oyunu başlatmıyor")

	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	root.push_input(key)
	await scene_changed
	_check(current_scene.scene_file_path == DKTitleScreen.GAME, "bir tuş tren sahnesini açıyor")
	await process_frame

	print("\n%s" % ("TÜM TESTLER GEÇTİ" if _failures == 0 else "%d HATA" % _failures))
	quit(_failures)


func _check(ok: bool, label: String) -> void:
	print("  [%s] %s" % ["OK" if ok else "HATA", label])
	if not ok:
		_failures += 1
