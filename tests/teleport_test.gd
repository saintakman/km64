extends SceneTree
## Haritadan garlara ışınlanma, öğreticinin sığması, kayması ve geçilmesi, Esc menüsünün boyu.
##   godot --headless --script res://tests/teleport_test.gd

var scene: Node3D
var _failures := 0


func _initialize() -> void:
	DKSaveSlots.folder = "user://deneme_teleport"
	_run()


func _run() -> void:
	scene = load("res://scenes/TrainTest.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.begin_new_game()
	await process_frame
	await _check_tutorial()
	await _check_travel()
	await _check_menu()
	print("Işınlanma denetimi: %s" % ("TAMAM" if _failures == 0 else "%d HATA" % _failures))
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["ok   " if ok else "HATA ", what])
	if not ok:
		_failures += 1


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
	await process_frame


func _check_tutorial() -> void:
	var tutorial: DKTutorial = scene.tutorial
	var before := TranslationServer.get_locale()
	for language in ["tr", "en", "de"]:
		TranslationServer.set_locale(language)
		var spilled := PackedStringArray()
		for i in tutorial.steps.size():
			tutorial._go(i)
			await process_frame
			var lines := tutorial._text.get_line_count()
			var room := tutorial._window.position.y + tutorial._window.size.y
			var line := float(tutorial._text.get_line_height() + tutorial._text.get_theme_constant("line_spacing"))
			if tutorial._window.size.y < mini(lines, DKTutorial.MAX_LINES) * line - 0.5 or room > tutorial._hint.position.y or tutorial._hint.position.y + tutorial._hint.get_combined_minimum_size().y > tutorial._card.size.y + 1.0 \
					or tutorial._hint.get_combined_minimum_size().x > DKTutorial.WIDTH - DKTutorial.MARGIN * 2.0 or tutorial._title.get_combined_minimum_size().x > 124.0:
				spilled.append(tutorial.current())
			tutorial.scroll(99)
			if tutorial._scrolled + DKTutorial.MAX_LINES < lines:
				spilled.append(tutorial.current() + " kaymıyor")
		_check(spilled.is_empty(), "öğretici %s: bütün adımlar kutuya sığıyor %s" % [language, spilled])
	TranslationServer.set_locale(before)
	tutorial._go(0)
	_key(KEY_ENTER)
	_check(tutorial.index > 0, "Enter adımı geçiyor")
	_key(KEY_BACKSPACE)
	_check(tutorial.index == -1 and not tutorial.visible, "Backspace öğreticiyi kapatıyor")


func _check_travel() -> void:
	var service: Array = scene.data.route_map["weekly_service"][0]["calls"]
	var planned := service.duplicate()
	var stations: Array = scene.data.route_map["stations"].duplicate()
	stations.reverse()          # sondan başa: geriye gitmek de çalışmalı
	for station in stations:
		var code := str(station["code"])
		_key(KEY_M)
		await _frames(1)
		_check(scene.view == scene.View.MAP, "%s: harita açık" % code)
		var marks: int = scene.marks.items.size()
		scene.map.click(DKRouteChart.point_at(station["km"]))
		await _frames(30)
		_check(scene.station_here() == code and scene.view == scene.View.WALK and not scene.map.visible, "%s: tren garda" % code)
		_check(scene.is_afoot() and absf(scene.player.position.y - DKStationBuilder.PLATFORM) < 0.15, "%s: oyuncu peronda" % code)
		_check(scene.car.is_door_open() and scene.marks.items.size() == marks, "%s: kapı açık, haritaya işaret konmadı" % code)
	_check(service == planned, "haftalık sefer verisi değişmedi")
	# Kayıt, ışınlanılan garı da geri getirir
	var saved: Dictionary = scene.state()
	scene.restore(saved)
	await _frames(3)
	_check(scene.station_here() == str(stations.back()["code"]) and scene.calls.size() == stations.size(), "kayıt ışınlanılan garları hatırlıyor")
	var empty := Vector2(300, 118)
	while scene.map.chart.station_at(empty) != "":
		empty.x += 10.0
	scene.map.click(empty)
	_check(scene.marks.items.size() == 1, "boş yere tıklamak hâlâ işaret koyuyor")


func _check_menu() -> void:
	scene.menu.open()
	var before := TranslationServer.get_locale()
	for language in ["tr", "en", "de"]:
		TranslationServer.set_locale(language)
		await process_frame
		var spilled := PackedStringArray()
		var bottom := 0.0
		for id in scene.menu._buttons:
			var button: Button = scene.menu._buttons[id]
			if button.position.y < bottom or button.position.y + button.size.y > 360.0 or button.get_combined_minimum_size().x > button.size.x + 0.5:
				spilled.append(id)
			bottom = button.position.y + button.size.y
		_check(spilled.is_empty(), "Esc menüsü %s: satırlar sığıyor, üst üste binmiyor %s" % [language, spilled])
	TranslationServer.set_locale(before)
	scene.menu.close()
