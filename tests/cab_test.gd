extends SceneTree
## Km 64 — kabin: radyo, tuşlu konsol, eşyaların yerini değiştirme, kadranlar ve bölmelerin vagonları doldurması.
## Çalıştırma (proje kökünden):
##   godot --headless --import
##   godot --headless --script res://tests/cab_test.gd

var _failures: int = 0
var scene: Node3D
var player: DKPlayerController


func _initialize() -> void:
	DKSaveSlots.folder = "user://deneme_cab"      # oyuncunun kayıtlarına dokunma
	_run()


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DKComforts.LAYOUT))
	scene = load("res://scenes/TrainTest.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	player = scene.player
	_check_layout()
	await _check_radio()
	await _check_panel()
	await _check_items()
	scene.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DKComforts.LAYOUT))
	print("\n%s" % ("TÜM TESTLER GEÇTİ" if _failures == 0 else "%d TEST BAŞARISIZ" % _failures))
	quit(0 if _failures == 0 else 1)


func _check_layout() -> void:
	_check(DKCabConsole.SPEED_SIZE < DKCabConsole.DIALS_DEPTH, "göstergeler konsolun yüzüne sığıyor")
	# Oturan gözden konsolun üstünden geçen çizgi yere nerede iner? Raylar 1,2 metre aşağıdadır.
	var back := DKComforts.CHAIR.z - DKCabConsole.WALL
	var ahead := back * (DKComforts.SEATED_EYE + 1.2) / (DKComforts.SEATED_EYE - DKCabConsole.top())
	_check(ahead < 14.0, "oturunca ray %.1f metreden sonra görünüyor" % ahead)
	_check(DKCabPanel.GROUPS.size() == 4 and DKCabPanel.GROUPS.all(func(g: Array) -> bool: return g[1].size() == 3), "tuşlar dört öbekte")
	# Sandalyede oturan makinist radyoya uzanabilir
	var eye := DKComforts.CHAIR + Vector3(0, DKComforts.SEATED_EYE, 0)
	_check(eye.distance_to(scene.radio.position + Vector3(0, 0.1, 0)) < DKPlayerController.REACH, "radyo otururken el altında")
	for i in 2:
		var wagon: Vector2 = DKTrainCar.WAGONS[i + 1]
		var last: float = scene.car.compartment_z(i * 4 + 3) + DKTrainCar.COMPARTMENT_LENGTH
		var goal: float = wagon.y if i == 0 else DKTrainCar.REAR.x
		_check(is_equal_approx(scene.car.compartment_z(i * 4), wagon.x) and is_equal_approx(last, goal), "%d. vagonda bölmeler arasında boşluk yok" % (i + 2))
	_check(ProjectSettings.get_setting("application/config/version") != "", "sürüm numarası var")


func _check_radio() -> void:
	var radio: DKCabRadio = scene.radio
	await _look_at(Vector3(0.5, 0.02, -7.45), radio.position + Vector3(0, 0.12, 0.05))
	_check(_prompt() == "Radyo: aç", "radyo bulunuyor: %s" % _prompt())
	player.use(1)
	_check(radio.is_tuning() and radio._static.playing and not radio.is_playing(), "önce cızırtı duyuluyor")
	await create_timer(2.0).timeout
	_check(radio.is_playing() and radio.current == 0, "sonra müzik açılıyor: %s" % radio.stations[0]["title"])
	var tracks := {}
	for i in radio.stations.size():
		var stream: AudioStream = load(DKCabRadio.FOLDER + radio.stations[i]["track"])
		tracks[radio.stations[i]["track"]] = stream.get_length()
	_check(tracks.size() == 5 and tracks.values().all(func(s: float) -> bool: return s > 60.0), "beş ayrı müzik: %s" % str(tracks.values()))
	player.use(1)
	_check(radio.current == 1 and not radio.is_playing(), "ikinci tık sonraki istasyonu arıyor")
	player.use(-1)
	_check(radio.current == -1 and not radio._static.playing, "sağ tık kapatıyor")
	await create_timer(2.0).timeout
	_check(not radio.is_playing(), "kapanınca müzik sonradan başlamıyor")
	radio.day = 25
	radio.tune(0)
	await create_timer(2.0).timeout
	_check(not radio.is_playing(), "Gün 25'ten sonra müzik yok")
	radio.switch_off()


func _check_panel() -> void:
	var panel: DKCabPanel = scene.panel
	_check(panel.states.size() == 12, "on iki tuş ve şalter")
	await _look_at(Vector3(0.1, 0.02, -7.45), panel._moving["Kapı kilidi"]["node"].global_position)
	_check(_prompt() == "Kapı kilidi: kapalı", "tuş bulunuyor: %s" % _prompt())
	player.use(1)
	_check(panel.states["Kapı kilidi"] and panel._lamps["Kapı kilidi"].visible, "tuşa basınca lambası yanıyor")


func _check_items() -> void:
	var comforts: DKComforts = scene.comforts
	await _look_at(Vector3(0.5, 0.02, -7.45), DKComforts.ASHTRAY + Vector3(0, 0.03, 0))
	_check(_prompt().contains("yerini değiştir"), "küllük bulunuyor: %s" % _prompt())
	player.use(-1)
	_check(comforts.is_moving(), "sağ tık küllüğü kaldırıyor")
	var goal := Vector3(1.48, 0.9, -8.05)
	await _aim(goal)
	player.use(1)
	_check(not comforts.is_moving() and comforts.item_position("ashtray").distance_to(goal) < 0.06, "küllük yeni yerinde: %s" % comforts.item_position("ashtray"))
	await _look_at(Vector3(1.1, 0.02, -7.45), goal + Vector3(0, 0.03, 0))
	_check(_prompt().contains("Küllük"), "yeni yerinde kullanılıyor")
	player.use(-1)
	await _aim(DKComforts.HOLDER)
	player.use(1)
	_check(comforts.is_free("ashtray", Vector2(comforts.item_position("ashtray").x, comforts.item_position("ashtray").z)), "bardaklığın üstüne konmuyor")
	var kept := comforts.item_position("ashtray")
	comforts.lift("ashtray")
	await _aim(Vector3(0.45, 0.9, -7.95))
	player.use(-1)
	_check(comforts.item_position("ashtray").is_equal_approx(kept), "sağ tık vazgeçiyor")
	var file := ConfigFile.new()
	file.load(DKComforts.LAYOUT)
	_check((file.get_value("items", "ashtray") as Vector2).is_equal_approx(Vector2(kept.x, kept.z)), "yeri saklanıyor")


func _look_at(from: Vector3, goal: Vector3) -> void:
	player.position = from
	await _aim(goal)


func _aim(goal: Vector3) -> void:
	for _i in 2:
		var way := goal - player.camera.global_position
		player.rotation.y = atan2(-way.x, -way.z)
		player.camera.rotation.x = atan2(way.y, Vector2(way.x, way.z).length())
		for _j in 3:
			await physics_frame
	await process_frame
	await process_frame


func _prompt() -> String:
	return player.target.prompt.call() if player.target != null else "(yok)"


func _check(ok: bool, text: String) -> void:
	print("  %s %s" % ["[OK]  " if ok else "[HATA]", text])
	if not ok:
		_failures += 1
