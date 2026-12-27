extends SceneTree
## Km 64 — yeni oyun: açılış filmi, ilk sabah, öğretici adımları, sorular, bavul, kural kitapçığı, gar salonu ve yolcu duruşları.
## Çalıştırma (proje kökünden):
##   godot --headless --import
##   godot --headless --script res://tests/newgame_test.gd

var _failures: int = 0
var scene: Node3D


func _initialize() -> void:
	DKSaveSlots.folder = "user://deneme_newgame"      # oyuncunun kayıtlarına dokunma
	_run()


func _run() -> void:
	root.size = Vector2i(640, 360)
	DKNewsreel.requested = true
	scene = load("res://scenes/TrainTest.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await _check_film()
	await _check_tutorial()
	await _check_hall()
	_check_poses()
	_check_contraband()
	await _check_sidearm()
	scene.queue_free()
	await process_frame
	print("\n%s" % ("TÜM TESTLER GEÇTİ" if _failures == 0 else "%d TEST BAŞARISIZ" % _failures))
	quit(0 if _failures == 0 else 1)


func _check_film() -> void:
	var film: DKNewsreel = scene.film
	_check(film != null and not scene.get_node("Hud").visible, "film açılıyor, oyun yazıları gizli")
	_check(film.shots[0]["set"] == "static" and float(film.shots[0]["seconds"]) >= 2.0 and float(film.shots[0]["seconds"]) <= 3.0, "film 2-3 saniye tüplü televizyon karlanmasıyla açılıyor")
	await _until(func() -> bool: return film.ready_to_roll)
	_check(film.ready_to_roll and film.index == 0, "plato karlanma sürerken kuruldu")
	var march := 0.0
	var playing := false
	var sets := []
	for shot in film.shots:
		playing = (playing or shot.get("sound", "") == "march") and shot.get("sound", "") != "cut"
		march += float(shot["seconds"]) if playing else 0.0
		if not sets.has(shot["set"]):
			sets.append(shot["set"])
	_check(march > 20.0 and march <= DKNewsreel.MUSIC.get_length(), "devletin filmi (%.1f sn) marşa sığıyor" % march)
	_check(sets == ["static", "home", "land", "real"], "sıra: karlanma, ev, güneşli ülke, gerçek gar")
	for i in film.shots.size() - 1:
		film._next()
		await process_frame
	_check(film.index == film.shots.size() - 1 and not root.disable_3d, "son çekim oyunun kendi garı")
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	root.push_input(key, true)
	await process_frame
	_check(scene.view == scene.View.WALK and scene.day == 1 and DKDaylight.is_day and not root.disable_3d, "Boşluk filmi geçiyor, Gün 1 sabahı başlıyor")
	_check(scene.station_here() == "KORVAN" and scene.life.phase == "shift" and not scene.player.seated, "oyuncu Korvan'da duran trende uyanıyor: %s" % scene.drive.clock_text())


func _check_tutorial() -> void:
	var tutorial: DKTutorial = scene.tutorial
	var player: DKPlayerController = scene.player
	var desk: DKDoorDesk = scene.desk
	_check(tutorial.current() == "look", "öğretici yatağın yanında başlıyor")
	tutorial._time = 3.0
	player.look(Vector2(500, 0))
	await _step("letter")
	scene.life.read_letter()
	scene.life.card.press("close")
	await _step("door")
	player.position = scene.INSIDE_SPOT
	scene.car._use_door(1)
	await _step("desk")
	scene.open_desk()
	await _until(func() -> bool: return desk.active)
	await _step("document")
	await _until(func() -> bool: return desk.has_documents())
	desk.toggle_held(desk.documents[0])
	await _step("rules")

	scene.open_rule_book()
	var papers: DKDeskPapers = scene.papers
	_check(papers.showing == "book" and not desk.active, "kural kitapçığı açılıyor")
	var text := papers.book_text()
	_check(text.contains("Yol Fişi (Form Y-7)") and not text.contains("Görev Sevk Kâğıdı") and text.contains("El telsizi"), "kitapçık o günün belgelerini ve yasakları yazıyor")
	papers.close()
	_check(desk.active, "kitapçık kapanınca masa kullanılıyor")
	await _step("question")

	await process_frame
	_check(scene.questions.shown, "belgeler masadayken sorular görünüyor")
	var passenger: Dictionary = scene.boarding.current["passenger"]
	for question in scene.boarding.inspection.config["questions"]:
		var answer: String = scene.boarding.inspection.answer(passenger, question["id"])
		_check(answer != "" and not answer.contains("{"), "%s → %s" % [question["text"], answer])
	scene.questions.asked.emit("open_bag")
	_check(scene.bag.is_open() and not scene.bag.things.is_empty(), "bavul açılıyor: %d eşya" % scene.bag.things.size())
	scene.bag.close()
	await _step("stamp")

	while scene.boarding.waiting.size() > 0 or not scene.boarding.current.is_empty():
		await _until(func() -> bool: return desk.has_documents())
		var slip: DKDeskDocument = desk.documents.filter(func(d: DKDeskDocument) -> bool: return d.doc_key == "travel_slip")[0]
		desk.stamp_document(slip, slip.size_px / 2, "approve")
		desk.hand_back_all()
		await create_timer(1.1).timeout
	scene.close_desk()
	await _step("close")
	scene.car._use_door(-1)
	await _step("depart")
	scene.drive.speed_kmh = 40.0
	await _step("map")
	scene.open_map()
	await _step("brake")
	scene.map.close()
	scene.drive.km = 49.2
	scene.drive.lever = 5
	# Hiç dokunulmasa da tren son garda durur
	await _until(func() -> bool: return scene.station_here() != "")
	_check(scene.station_here() == "TEMRA-2" and scene.drive.speed_kmh <= 0.5, "tren Temra-2'de duruyor: Km %.2f" % scene.drive.km)
	await _step("unload")
	scene.car._use_door(1)
	await _step("sign")
	scene.life.finish_shift()
	scene.life.card.press("close")
	await _step("end")
	tutorial.stop()


func _check_hall() -> void:
	# Vardiya bitince ışınlanma kapanır; iki garın salonu da görülsün diye gündüze dönülür
	scene.life.phase = "shift"
	for code in ["KORVAN", "TEMRA-2"]:
		scene.travel_to(code)
		await process_frame
		var station: DKStation = scene.world.station(code)
		var door_z: float = station._builder._door_z()
		var player: DKPlayerController = scene.player
		# Kapının önündeki gezinenler yolu kesmesin
		player.position = Vector3(7.2, DKStationBuilder.PLATFORM + 0.02, door_z)
		player.rotation.y = -PI * 0.5
		_hold(KEY_W, true)
		for _i in 130:
			await physics_frame
		_hold(KEY_W, false)
		_check(station.is_in_hall(player.global_position) and absf(player.position.y - DKStationBuilder.PLATFORM) < 0.06, "%s salonuna yürünüyor: %s" % [code, player.position])
		await create_timer(1.6).timeout
		_check(scene._hall.volume_db > -20.0 and scene._crowd.volume_db < -25.0, "salonun kendi sesi var")
		var inside: Array = station.people.filter(func(f: DKFigure) -> bool: return station.is_in_hall(f.global_position))
		_check(inside.size() >= 8 and inside.any(func(f: DKFigure) -> bool: return f.mode == "read"), "%s salonunda %d kişi var" % [code, inside.size()])


func _check_poses() -> void:
	var boarding: DKBoarding = scene.boarding
	var seen := {}
	var clash := false
	var generator := DKPassengerGenerator.new(scene.data, 64)
	boarding.clear()
	for round_index in 12:
		boarding.aboard.clear()
		for seat in 16:
			var entry := {"passenger": generator.generate_passenger(3, "KORVAN", "SEVRAK-6"), "figure": null, "seat": seat, "pose": ""}
			boarding.aboard.append(entry)
			boarding._settle(entry)
			seen[entry["pose"]] = true
		for room in 8:
			var low: String = boarding.aboard[room]["pose"]
			var high: String = boarding.aboard[room + 8]["pose"]
			clash = clash or (low == "lie" and high in ["sit", "read"]) or (low == "window" and high == "window")
	_check(seen.size() == 4, "yolcular oturuyor, okuyor, yatıyor, pencereden bakıyor: %s" % str(seen.keys()))
	_check(not clash, "aynı kompartımanda duruşlar çakışmıyor")
	boarding.clear()


func _check_contraband() -> void:
	var inspection: DKInspection = scene.boarding.inspection
	var generator := DKPassengerGenerator.new(scene.data, 7)
	var found := 0
	var early := 0
	var honest := true
	for i in 400:
		var day := 1 + i % 8
		var passenger := generator.generate_passenger(day, "KORVAN", "SEVRAK-6")
		inspection.prepare(passenger, day)
		var banned: Array = passenger["bag"]["items"].filter(func(id: String) -> bool: return inspection.config["banned"].has(id))
		if banned.is_empty():
			continue
		found += 1
		early += int(day < 3)
		honest = honest and passenger["bag"]["nervous"] and passenger["errors"].size() == 1 and passenger["errors"][0]["error_id"] == "ERR_CONTRABAND" and inspection.can_search(passenger)
	_check(found > 5 and early == 0, "rastgele yasak eşya 3. günden sonra çıkıyor (%d)" % found)
	_check(honest, "yasak eşya taşıyan hep ipucu veriyor ve aranabiliyor")
	for id in inspection.config["items"]:
		_check(DKItemModels.has_model(id) and inspection.config["notes"].has(id), "üç boyutlu modeli ve cümlesi var: %s" % id)
	for id in inspection.config["banned"]:
		_check(inspection.config["contraband"]["lines"].get(id, []).size() == 2, "sorulunca iki cevabı var: %s" % id)


func _check_sidearm() -> void:
	var sidearm: DKSidearm = scene.sidearm
	var comforts: DKComforts = scene.comforts
	scene.player.position = scene.INSIDE_SPOT
	sidearm._use(1)
	await create_timer(0.5).timeout
	sidearm._use(1)
	await create_timer(0.5).timeout
	_check(sidearm.in_hand, "tabanca çekmeceden alınıyor")
	var rounds := sidearm.rounds
	sidearm.fire()
	_check(rounds == 6 and sidearm.rounds == 5, "dolu tabanca ateş ediyor")
	comforts.hands.take_cigarette()
	await create_timer(0.6).timeout
	comforts.throw_cigarette()
	_check(comforts.thrown_count() == 1, "sigara yere atılıyor")


## Öğreticinin bu adıma geçmesini bekler.
func _step(id: String) -> void:
	await _until(func() -> bool: return scene.tutorial.current() == id)
	_check(scene.tutorial.current() == id, "öğretici adımı: %s" % id)


func _until(condition: Callable) -> void:
	var limit := Time.get_ticks_msec() + 25000
	while not condition.call() and Time.get_ticks_msec() < limit:
		await process_frame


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
