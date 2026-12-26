extends SceneTree
## Km 64: Korvan akşamı ve isteğe bağlı gece seferi. Dükkânların tezgâhları, kâğıt oyununun sınırı, makasçı ve defter, perondaki teklif,
## yük siperindeki yolcu, fenerli kadın, telsiz ve Korvan'a varış.
## Çalıştırma: godot --headless --script res://tests/evening_test.gd             ikisi
##             godot --headless --script res://tests/evening_test.gd -- town     yalnızca akşam (ya da: trip)
## --fixed-fps 60 ile saniyeler beklenmez, benzetim makinenin hızında akar.

var _failures := 0
var scene: Node3D
var life: DKLifeDay


func _initialize() -> void:
	DKSaveSlots.folder = "user://deneme_evening_%d" % OS.get_process_id()
	_run()


func _run() -> void:
	var only := OS.get_cmdline_user_args()
	if only.is_empty() or "town" in only:
		await _open()
		await _check_town()
		await _check_switchman()
		await _check_offer()
		scene.queue_free()
		await process_frame
	if only.is_empty() or "trip" in only:
		await _open()
		await _check_trip()
	print("\n%s" % ("TÜM TESTLER GEÇTİ" if _failures == 0 else "%d TEST BAŞARISIZ" % _failures))
	quit(0 if _failures == 0 else 1)


func _open() -> void:
	scene = load("res://scenes/TrainTest.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	life = scene.life
	scene.begin_new_game()
	scene.tutorial.stop()


func _check_town() -> void:
	life.finish_shift()
	life._on_picked("close")
	await _seconds(0.5)
	var korvan: DKStation = scene.world.station("KORVAN")
	_check(korvan.shop("lodge") != null and korvan.shop("lodge").locked, "lojmanın kapısı akşamın başında kilitli")
	for shop in korvan._builder.town.shops:
		korvan.furnish(shop)
	await _seconds(0.3)
	for place in life.config["places"]:
		_check(korvan.has_node("Life/Place_" + place["id"]), "%s: tezgâhı var" % place["name"])
	life.campaign.stats["money"] = 500
	for place in life.config["places"]:
		var before: int = life.money()
		life.visit(place["id"])
		_check(scene.view == scene.View.LIFE and not place["offers"].is_empty(), "%s: kart açılıyor" % place["name"])
		var offer: Dictionary = place["offers"].filter(func(o: Dictionary) -> bool: return int(o["cost"]) > 0)[0]
		life._on_picked(offer["id"])
		_check(life.money() != before, "%s: %s parayla alınıyor" % [place["name"], offer["name"]])
		if life.card.visible:
			life._on_picked("close")
	# Kâğıtta bir gecede ancak belli bir para kaybedilir
	var limit: int = life.config["plan"]["gambling"]["max_loss_per_night"]
	life.visit("cards")
	for i in 60:
		if not life.card.visible:
			life.visit("cards")
		var buttons: Array = life.card.shown["buttons"].filter(func(b: Dictionary) -> bool: return b["id"] != "close" and not b.get("off", false))
		if buttons.is_empty():
			break
		life._on_picked(buttons[0]["id"])
	_check(life.lost <= limit, "bir gecede en çok %d R kaybediliyor (%d)" % [limit, life.lost])
	if life.card.visible:
		life._on_picked("close")


func _check_switchman() -> void:
	var korvan: DKStation = scene.world.station("KORVAN")
	var lodge: DKShop = korvan.shop("lodge")
	scene.car.open_door()
	scene.atmosphere.knock_step = 2
	scene.atmosphere._wait = 5
	scene.atmosphere._lay_prints()
	await _seconds(0.5)
	_check(not lodge.locked and lodge.person("switchman") != null, "kapı vurulduktan sonra lojman açık, makasçı içeride")
	_check(korvan.shop("tea").person("makasci") == null, "makasçı aynı anda çay evinde değil")
	lodge.person("switchman").get_node("Talk").used.emit(1)
	var steps := 0
	while scene.encounters.is_open() and steps < 20:
		life._on_picked(life.card.shown["buttons"][0]["id"])
		steps += 1
	_check("notebook" in life.items and "CLUE_DRIVER_NOTEBOOK" in life.campaign.clues, "önceki makinistin defteri alındı")
	_check(scene.view == scene.View.WALK and scene.car.home.has_node("Item_notebook"), "defter yatağın yanındaki masada")


func _check_offer() -> void:
	life.campaign.stats["money"] = 50
	_check(scene.encounters.hustler != null, "Korvan akşamında peronda biri bekliyor")
	scene.encounters.open("hustler")
	var refuse: Dictionary = life.card.shown["buttons"].back()
	life._on_picked(refuse["id"])
	var steps := 0
	while scene.encounters.is_open() and steps < 10:
		life._on_picked(life.card.shown["buttons"][0]["id"])
		steps += 1
	_check(life.money() == 50 and scene.view == scene.View.WALK, "teklif geri çevrilebiliyor, para gitmiyor")
	var saved: Dictionary = scene.state()
	scene.restore(saved)
	_check("notebook" in life.items, "defter kayıtta kalıyor")


func _check_trip() -> void:
	scene._jump_next()
	await _seconds(0.2)
	scene.car.open_door()
	await _seconds(0.3)
	life.use_order()
	_check(life.card.has_button("drive_back") and life.card.has_button("sign"), "Temra-2'de iki seçenek var: yat ya da kendin sür")
	life._on_picked("drive_back")
	await _seconds(0.4)
	_check(life.phase == "return" and scene.calls.back() == "KORVAN", "gece seferi başladı, yol Korvan'a")
	scene.car.open_door()
	await _seconds(0.4)
	var booked: int = life.config["return"]["passengers"]
	_check(scene.boarding.waiting.size() == booked, "peronda %d yolcu" % scene.boarding.waiting.size())
	for entry in scene.boarding.waiting:
		scene.boarding._stepping_in.append(entry)
	scene.boarding.waiting.clear()
	scene.car.close_door()
	scene.drive.lever = scene.drive.notches.size() - 1
	var done: Dictionary = scene.trip.done
	# Km'ler dönüşte geriye sayar; olaylar arasındaki boş yol atlanır
	scene.jump_to(6.5)
	await _until(func() -> bool: return done.has("order"), 25)
	_check(done.has("order") and scene.drive.line_km() > 40.0 and scene.drive.line_km() < 50.0, "Km 43'te telsiz emri (Km %.1f)" % scene.drive.line_km())
	scene.jump_to(13.5)
	await _until(func() -> bool: return done.has("noise"), 25)
	_check(scene.trip.guests.has("stowaway"), "arka kompartımanda biri var")
	scene.encounters.open("stowaway")
	_pick_until_closed(2)
	scene.jump_to(24.4)
	await _until(func() -> bool: return done.has("seen"), 25)
	await _until(func() -> bool: return scene._notice.text.contains(tr("Durmak için: ŞİMDİ FREN")), 40)
	scene.drive.lever = 0
	await _until(func() -> bool: return done.has("stopped"), 40)
	_check(done.has("stopped"), "ipucuyla fren yapınca fenerin yanında duruluyor (Km %.2f)" % scene.drive.line_km())
	scene.car.open_door()
	await _seconds(3.0)
	scene.trip._meet()
	_pick_until_closed(0)
	await _seconds(0.3)
	_check(scene.trip.guests.has("lantern"), "fenerli kadın trende")
	var saved: Dictionary = scene.state()
	scene.restore(saved)
	_check(scene.trip.guests.size() == 2 and life.phase == "return", "yol ortasında kayıt iki konuğu da tutuyor")
	done = scene.trip.done
	scene.car.close_door()
	scene.drive.lever = scene.drive.notches.size() - 1
	await _until(func() -> bool: return done.has("asked"), 30)
	_check(done.has("asked"), "merkez telsizden soruyor")
	_pick_until_closed(0)
	scene.jump_to(47.0)
	await _until(func() -> bool: return scene.station_here() == "KORVAN" and scene.drive.speed_kmh < 0.1, 60)
	_check(scene.station_here() == "KORVAN", "tren Korvan'a yanaştı")
	scene.car.open_door()
	await _seconds(4.0)
	_check(scene.trip.guests.is_empty() and scene.boarding.aboard.is_empty(), "herkes indi (%s, %d)" % [scene.trip.guests.keys(), scene.boarding.aboard.size()])
	var before: int = life.money()
	_check(life.can_sign(), "görev kâğıdı imzalanabiliyor")
	life.use_order()
	life._on_picked("sign_night")
	_check(life.money() > before and life.phase == "evening", "prim ödendi: +%d R" % (life.money() - before))


func _pick_until_closed(first: int) -> void:
	var pick := first
	for i in 12:
		if not scene.encounters.is_open():
			return
		var buttons: Array = life.card.shown["buttons"]
		life._on_picked(buttons[mini(pick, buttons.size() - 1)]["id"])
		pick = 0


func _until(done: Callable, limit: float) -> void:
	var passed := 0.0
	while passed < limit and not done.call():
		await process_frame
		passed += scene.get_process_delta_time()


func _seconds(time: float) -> void:
	var passed := 0.0
	while passed < time:
		await process_frame
		passed += scene.get_process_delta_time()


func _check(ok: bool, text: String) -> void:
	print("  %s %s" % ["[OK]  " if ok else "[HATA]", text])
	if not ok:
		_failures += 1
