extends SceneTree
## Km 64 — gar testi: garlar kuruluyor mu, masa yalnızca garda ve aynı sahnede açılıyor mu, yolcular biniyor mu?
## Çalıştırma (proje kökünden):
##   godot --headless --import
##   godot --headless --script res://tests/station_test.gd

var _failures: int = 0
var scene: Node3D
var player: DKPlayerController
var desk: DKDoorDesk


func _initialize() -> void:
	DKSaveSlots.folder = "user://deneme_station"      # oyuncunun kayıtlarına dokunma
	_run()


func _run() -> void:
	root.size = Vector2i(640, 360)
	scene = load("res://scenes/TrainTest.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	player = scene.player
	desk = scene.desk
	var data: DKDataLoader = scene.data

	# Gündüz seferi: takvim, ışık ve saat
	_check(scene.day == 3 and DKDaylight.is_day and scene.drive.clock_text() == "11:50", "Gün 3 gündüz başlıyor: %s" % scene.drive.clock_text())
	var story_nights := [2, 4, 5, 6, 10, 14, 18, 21, 25, 30, 35]
	_check(story_nights.all(func(d: int) -> bool: return not DKDaylight.is_day_service(data.days_config, d)), "hikâye geceleri gece kaldı")
	_check(DKDaylight.is_day_service(data.days_config, 1), "Gün 1 vardiyası gündüz, akşam oyuncunun")
	_check(range(1, 36).all(func(d: int) -> bool: return DKDaylight.timetable(data, d).has("dep")), "her günün tarifesi var")

	# Bütün garlar gece ve gündüz kuruluyor
	for code in data.station_life["stations"]:
		scene.stop_at(code)
		await process_frame
		var people: Array = scene.world.station(code).people
		var soldiers: int = int(data.station_life["stations"][code]["people"]["soldier"])
		_check(people.size() >= soldiers + 3, "%s kuruldu, peronda %d kişi" % [code, people.size()])
	scene.stop_at("KORVAN")
	var by_day: int = scene.world.station("KORVAN").people.size()
	scene.set_daylight(false)
	_check(scene.world.station("KORVAN").people.size() < by_day and scene.get_node("Sun").light_energy < 0.2, "gece peron daha tenha")
	scene.set_daylight(true)

	# Kapı ve masa: aynı sahnede, gerçek fareyle
	player.position = Vector3(0.95, 0.02, -5.55)
	player.rotation.y = -PI * 0.5
	player.camera.rotation.x = 0.0
	await _physics(5)
	_check(player.target.prompt.call().contains("aç"), "garda kapı açılabiliyor")
	player.use(1)
	_check(scene.car.is_door_open() and scene.boarding.waiting.size() >= 1, "kapı açılınca %d yolcu sıraya girdi" % scene.boarding.waiting.size())
	var queue: int = scene.boarding.waiting.size()
	await _physics(70)
	_check(player.target.prompt.call().contains("masayı aç"), "açık kapıda masa etkileşimi")
	player.use(1)
	_check(scene.view == scene.View.DESK and not desk.active, "kamera masaya kayıyor")
	await create_timer(1.0).timeout
	_check(current_scene == null and scene.is_inside_tree() and desk.active and desk.camera.current and desk.unfolded == 1.0, "masa aynı sahnede açıldı")

	var decisions: Array[String] = []
	desk.decided.connect(func(_p: Dictionary, decision: String) -> void: decisions.append(decision))
	for i in queue:
		await _until(func() -> bool: return desk.has_documents())
		_check(desk.has_documents(), "%d. yolcu belgelerini bıraktı" % (i + 1))
		await create_timer(0.6).timeout
		if i == 0:
			_key(KEY_E)
			_check(scene.view == scene.View.DESK and desk.active, "belge masadayken kalkılamıyor")
		var slip: DKDeskDocument = desk.documents.filter(func(d: DKDeskDocument) -> bool: return d.doc_key == "travel_slip")[0]
		_key(KEY_1 if i == 0 else KEY_2)
		_click(desk.camera.unproject_position(slip.global_from_pixel(slip.size_px / 2)))
		await create_timer(0.6).timeout
		_key(KEY_SPACE)
		await process_frame
	_check(decisions.size() == queue and decisions[0] == "approve" and (queue < 2 or decisions[1] == "reject"), "kararlar: %s" % str(decisions))
	await create_timer(2.5).timeout
	_check(scene.boarding.aboard.size() == 1, "onaylanan yolcu kompartımanında")
	_key(KEY_E)
	await create_timer(0.9).timeout
	_check(scene.view == scene.View.WALK and player.camera.current and desk.unfolded == 0.0, "E ile masadan kalkıldı")

	# Açık kapıdan perona inip geri dönmek
	_hold(KEY_W, true)
	await _physics(130)
	_hold(KEY_W, false)
	_check(player.position.x > 2.2 and absf(player.position.y - DKStationBuilder.PLATFORM) < 0.05, "perona inildi: %s" % player.position)
	player.rotation.y = PI * 0.5
	_hold(KEY_W, true)
	await _physics(210)
	_hold(KEY_W, false)
	_check(player.position.x < 1.2 and absf(player.position.y) < 0.05, "vagona geri binildi: %s" % player.position)

	# Yolda masa ve kapı kapalı
	scene.jump_to(20.0)
	scene.drive.speed_kmh = 60.0
	scene.drive.lever = 4
	await _physics(4)
	_check(not scene.car.is_door_open() and scene.station_here() == "", "tren kalkınca kapı kapandı")
	_check(scene.boarding.get_child_count() == 1, "peronda kalanlar trenle sürüklenmiyor")

	# Uyarı gelince frene basan oyuncu peronda durabiliyor mu?
	for speed in [80.0, 50.0]:
		scene.drive.km = 44.0
		scene.drive.speed_kmh = speed
		scene.drive.lever = scene.drive.notches.find(speed)
		while scene.drive.speed_kmh > 0.0:
			if scene._driving_hint().contains("FREN"):
				scene.drive.lever = DKTrainDrive.BRAKE
			scene.drive.update(0.02)
		_check(scene.station_here() == "TEMRA-2", "%d km/s'den Temra-2 peronunda durdu: Km %.2f" % [speed, scene.drive.km])
	scene.drive.km = 100.0
	scene.drive.speed_kmh = 30.0
	scene.drive.lever = 2
	for _i in 6000:
		scene.drive.end_km = 108.0 - scene._brake_distance() / 100.0
		scene.drive.update(0.05)
	_check(scene.station_here() == "SEVRAK-6", "son garda kendiliğinden durdu: Km %.2f" % scene.drive.km)

	# İnecek yolcu son garda iner
	var exits: String = scene.boarding.aboard[0]["passenger"]["exit_station"]
	scene.stop_at(exits)
	await process_frame
	scene.car._use_door(1)
	_check(scene.boarding.aboard.is_empty(), "yolcu %s garında indi" % exits)
	scene.stop_at("SEVRAK-6")
	await process_frame
	scene._jump_next()
	_check(scene.day == 4 and not DKDaylight.is_day and scene.drive.clock_text() == "21:50", "ertesi gün gece seferi: %s" % scene.drive.clock_text())

	scene.queue_free()
	await process_frame
	print("\n%s" % ("TÜM TESTLER GEÇTİ" if _failures == 0 else "%d TEST BAŞARISIZ" % _failures))
	quit(0 if _failures == 0 else 1)


func _until(condition: Callable) -> void:
	var limit := Time.get_ticks_msec() + 15000
	while not condition.call() and Time.get_ticks_msec() < limit:
		await process_frame


func _physics(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _click(at: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)


func _key(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = true
	root.push_input(event, true)


func _hold(keycode: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = pressed
	Input.parse_input_event(event)


func _check(ok: bool, label: String) -> void:
	print(("  [OK]   " if ok else "  [HATA] ") + label)
	if not ok:
		_failures += 1
