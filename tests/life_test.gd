extends SceneTree
## Km 64 — yaşam sisteminin ilk tam günü: sabah mektubu, vardiya, maaş, Korvan akşamı, havale, kayıt, uyku, gazete. 2. güne geçiş.
## Çalıştırma: godot --headless --script res://tests/life_test.gd

var _failures := 0
var scene: Node3D
var life: DKLifeDay


func _initialize() -> void:
	DKSaveSlots.folder = "user://deneme_life"
	_run()


func _run() -> void:
	root.size = Vector2i(640, 360)
	DKNewsreel.requested = true
	change_scene_to_file(DKTitleScreen.GAME)
	await scene_changed
	await process_frame
	scene = current_scene
	life = scene.life
	scene.film.skip()          # plato daha kurulurken geçmek de sorun çıkarmamalı
	await _frames(5)
	_check(scene.view == scene.View.WALK and life.phase == "shift", "film erken geçilince sabah başlıyor")
	scene.tutorial.stop()
	await _check_morning()
	await _check_shift()
	await _check_evening()
	await _check_save()
	await _check_night()
	print("\n%s" % ("TÜM TESTLER GEÇTİ" if _failures == 0 else "%d TEST BAŞARISIZ" % _failures))
	quit(_failures)


func _check_morning() -> void:
	var player: DKPlayerController = scene.player
	_check(scene.drive.clock_text() == "07:10" and life.money() == 12 and DKDaylight.is_day, "07:10, cepte 12 R, gündüz")
	_check(scene.calls == ["KORVAN", "TEMRA-2"], "ilk gün Korvan'dan Temra-2'ye")
	# Mektuba ve görev kâğıdına bakılabiliyor
	for spot in [[-0.02, "Görev"], [-0.36, "mektup"]]:
		player.position = Vector3(1.0, 0.02, DKTrainHome.BOARD_Z)
		player.rotation.y = PI * 0.5
		player.camera.rotation.x = spot[0]
		await _frames(8)
		_check(player.target != null and spot[1] in player.target.prompt.call(), "kapının karşısında: %s" % (player.target.prompt.call() if player.target != null else "yok"))
	player.use(1)
	_check(scene.view == scene.View.LIFE and life.card.visible, "mektup açılıyor")
	await _key(KEY_ESCAPE)
	_check(scene.view == scene.View.WALK and not scene.menu.visible, "Esc mektubu kapatıyor, menüyü açmıyor")
	_check(life.goal() == life.config["goals"]["board"], "sıradaki iş yolcuları almak")


func _check_shift() -> void:
	scene.car._use_door(1)
	await create_timer(1.0).timeout
	var line: int = scene.boarding.waiting.size()
	_check(line == 5, "Korvan'da %d kişi biniyor" % line)
	var generator := DKPassengerGenerator.new(scene.data, 5)
	var carriers := 0
	var wronged: Dictionary = scene.boarding.waiting.filter(func(e: Dictionary) -> bool: return e["passenger"]["errors"].is_empty())[0]
	for i in line:
		var entry: Dictionary = scene.boarding.waiting.pop_front()
		var item: String = scene.boarding.inspection.contraband_of(entry["passenger"])
		carriers += int(item != "")
		if item != "":
			life._on_reported(entry["passenger"], item)
			entry["figure"].queue_free()
			continue
		life._on_decided(entry["passenger"], "reject" if entry == wronged else "approve")
		if entry != wronged:
			scene.boarding._take_seat(entry["passenger"])
		else:
			entry["figure"].queue_free()
	_check(carriers == 1 and life.reports == 1 and life.taken["last_name"] != "", "Korvan'da tam bir kişi yasak eşya taşıyor, askerlere verildi: %s" % life.taken)
	_check(life.right == 4 and life.wrong == 1 and life.turned_away["last_name"] != "", "bir yolcu haksız geri çevrildi: %s" % life.turned_away)
	_check(generator != null and life.goal() == life.config["goals"]["depart"], "sıradaki iş kalkmak")
	scene.car.close_door()
	scene._jump_next()
	await _frames(3)
	_check(scene.station_here() == "TEMRA-2" and not life.can_sign(), "Temra-2: yolcular inmeden kâğıt imzalanmıyor")
	scene.car._use_door(1)
	await create_timer(1.0).timeout
	_check(scene.boarding.aboard.is_empty() and scene.boarding.waiting.is_empty() and life.can_sign(), "yolcular indi, kimse binmedi")
	life.use_order()
	life.card.press("sign")
	await _frames(3)


func _check_evening() -> void:
	_check(life.phase == "evening" and scene.station_here() == "KORVAN" and scene.drive.clock_text() == "17:40" and not DKDaylight.is_day, "akşam 17:40, Korvan, hava karardı")
	_check(life.earned == 67 and life.money() == 79, "maaş 60 - 8 + 15 ihbar primi = %d R, cepte %d R" % [life.earned, life.money()])
	life.card.press("close")
	var station: DKStation = scene.world.station("KORVAN")
	await _frames(3)
	for shop in station._builder.town.shops:
		station.furnish(shop)
	await _frames(4)
	_check(station.has_node("Life") and life.config["places"].all(func(p: Dictionary) -> bool: return station.has_node("Life/Place_" + p["id"])), "şehirde %d yer açık" % life.config["places"].size())
	scene.car._use_door(1)
	await create_timer(1.0).timeout
	_check(scene.boarding.waiting.is_empty(), "akşam kimse binmiyor")
	# Her kapıya yürünebilen bir yerden bakılıyor
	for place in life.config["places"].filter(func(p: Dictionary) -> bool: return not p.has("shop")):
		var door: DKInteractable = station.get_node("Life/Place_" + place["id"])
		var size: Array = place["size"]
		var out := Vector3(-1.4, 0, 0) if size[0] < size[2] else Vector3(0, 0, -1.4)
		var player: DKPlayerController = scene.player
		player.position = Vector3(door.global_position.x, DKStationBuilder.GROUND + 0.05, door.global_position.z) + out
		if place["id"] == "cinema":
			player.position.x += 1.9        # bilet kuyruğunun yanından
		player.velocity = Vector3.ZERO
		player.rotation.y = atan2(out.x, out.z)
		player.camera.rotation.x = -0.45 if place["id"] == "wool" else 0.0
		await _frames(8)
		_check(player.target == door, "%s: bakılıyor (%s)" % [place["name"], player.target.prompt.call() if player.target != null else "hiçbir şey"])
	life.visit("wool")
	life.card.press("blanket")
	_check(life.money() == 53 and scene.car.home.has_node("Item_blanket"), "battaniye alındı, yatağa serildi")
	_check(not life.card.has_button("blanket"), "aynı battaniye ikinci kez alınamıyor")
	life.card.press("close")
	life.visit("tea")
	life.card.press("soup")
	life.card.press("close")
	life.visit("post")
	life.card.press("send30")
	_check(life.sent == 30 and life.money() == 17 and not life.card.has_button("send20"), "köye 30 R gitti, 17 R kaldı, fazlası gönderilemiyor")
	life.card.press("close")
	var total := 0
	for place in life.config["places"]:
		for offer in place["offers"]:
			total += int(offer["cost"])
	_check(total > 79, "her şey bir akşamda alınamıyor (%d R)" % total)
	scene._jump_next()
	_check(scene.day == 1 and life.phase == "evening", "N tuşu 2. güne geçirmiyor")
	scene.drive.clock_seconds = 86390.0
	await create_timer(1.6).timeout
	_check(scene.drive.clock_text() == "00:00" and life.phase == "evening", "saat gece yarısında duruyor, gün zorla bitmiyor")


func _check_save() -> void:
	scene.player.position = scene.INSIDE_SPOT
	DKSaveSlots.write("yuva1", scene.state())
	scene.load_slot("yuva1")
	await scene_changed
	await _frames(4)
	scene = current_scene
	life = scene.life
	_check(life.phase == "evening" and life.money() == 17 and life.reports == 1 and life.sent == 30 and scene.car.home.has_node("Item_blanket"), "akşam kayıttan aynen dönüyor")
	_check(scene.calls == ["KORVAN"] and scene.station_here() == "KORVAN", "tren Korvan'da kalıyor")


func _check_night() -> void:
	scene.open_saves()
	_check(life.card.has_button("sleep") and life.card.has_button("save"), "yatak uykuyu ve kaydı soruyor")
	life.card.press("save")
	_check(scene.view == scene.View.SAVE, "kayıt yuvaları açılıyor")
	scene.saves.close()
	scene.open_saves()
	life.card.press("sleep")
	await create_timer(2.4).timeout
	var issue: Dictionary = life.card.shown.get("issue", {})
	_check(issue.get("main_headline", "") == "UYANIK MEMUR, KISA SORUŞTURMA" and not str(issue["main_body"]).contains("{"), "gazete o günün kararını yazıyor: %s" % issue.get("main_body", ""))
	var kept := life.taken
	life.taken = {}
	_check(life.newspaper()["main_headline"] == "BELGESİ TAMDI, TRENE ALINMADI", "ihbar yoksa haksız geri çevrilen yazılıyor")
	life.taken = kept
	_check(str(issue["side_body"]).contains("Böyle biri hiç olmamıştır"), "eski makinist gazetede siliniyor")
	_check(str(issue["brief"]).contains("havale"), "havale gazeteye geçiyor")
	_check_pages(issue)
	await _key(KEY_ESCAPE)
	_check(life.card.visible, "gazete Esc ile kapanmıyor")
	life.card.press("sum")
	_check(life.card.shift != null and life.card.has_button("punch") and not life.card.has_button("end"), "mesai kartı basılmayı bekliyor")
	life.card.press("punch")
	await create_timer(0.4).timeout
	_check(life.card.shift.is_punched() and life.card.has_button("end"), "kutu delindi, damga indi")
	life.card.press("end")
	await _frames(6)
	_check(scene.day == 2 and life.phase != "evening" and life.money() == 17 and scene.car.home.has_node("Item_blanket"), "2. güne geçildi; para ve battaniye duruyor")
	_check(scene.calls[0] == "KORVAN" and scene.station_here() == "KORVAN", "ikinci gün Korvan'dan başlıyor")


## Hangi haber çıkarsa çıksın yazılar sayfaya sığmalı.
func _check_pages(issue: Dictionary) -> void:
	var lowest := 0.0
	for entry in scene.data.newspapers["main_headlines"].filter(func(e: Dictionary) -> bool: return str(e.get("trigger_flag", "")) in ["day1_clean", "day1_wrong", "day1_report", "<null>"]):
		for kind in life.config["newspaper"]["stories"].values():
			for brief in life.config["briefs"].values():
				for weather in scene.data.newspapers["weather_reports_by_biome"]["steppe"]:
					var page := issue.duplicate()
					page.merge(kind, true)
					page.merge({"main_headline": entry["headline"], "main_body": entry["body"], "brief": brief, "weather": weather}, true)
					var sheet := DKNewspaperSheet.new()
					life.card.add_child(sheet)
					sheet.fill(page)
					lowest = maxf(lowest, sheet.lowest)
					sheet.free()
	_check(lowest > 200.0 and lowest < DKNewspaperSheet.STRIP - 3.0, "bütün haberler sayfaya sığıyor (en alt %.0f)" % lowest)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
	await process_frame


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)
	await process_frame


func _check(ok: bool, label: String) -> void:
	print(("  [OK]   " if ok else "  [HATA] ") + label)
	if not ok:
		_failures += 1
