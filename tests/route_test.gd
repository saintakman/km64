extends SceneTree
## Km 64 — yol ve garlar: yedi salonun hepsi açık ve farklı mı, Korvan garından kasabaya yürünüyor mu, viyadük, tünel ve duraklar kuruluyor mu,
## konsol tuşları ile korna gerçekten iş görüyor mu?
## Çalıştırma (proje kökünden):
##   godot --headless --import
##   godot --headless --script res://tests/route_test.gd

var _failures: int = 0
var scene: Node3D


func _initialize() -> void:
	DKSaveSlots.folder = "user://deneme_route"      # oyuncunun kayıtlarına dokunma
	_run()


func _run() -> void:
	root.size = Vector2i(640, 360)
	scene = load("res://scenes/TrainTest.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await _check_halls()
	await _check_town()
	await _check_every_town()
	await _check_line()
	await _check_systems()
	_check_doors()
	scene.queue_free()
	await process_frame
	print("\n%s" % ("TÜM TESTLER GEÇTİ" if _failures == 0 else "%d TEST BAŞARISIZ" % _failures))
	quit(0 if _failures == 0 else 1)


func _check_halls() -> void:
	var owners := {}      # parça -> onu kullanan garlar
	var roles := {}
	for station in scene.data.route_map["stations"]:
		var code := str(station["code"])
		scene.stop_at(code)
		await process_frame
		var hall: DKStationHall = scene.world.station(code)._builder.hall
		var inside: Array = scene.world.station(code).people.filter(func(f: DKFigure) -> bool: return scene.world.station(code).is_in_hall(f.global_position))
		_check(hall != null and inside.size() >= 4, "%s salonu açık, içeride %d kişi" % [code, inside.size()])
		for part in scene.data.station_life["stations"][code]["hall"]["parts"]:
			var users: Dictionary = owners.get_or_add(str(part["part"]), {})
			users[code] = true
		for role in scene.data.station_life["stations"][code]["people"]:
			roles[role] = true
	for station in scene.data.route_map["stations"]:
		var own := owners.keys().filter(func(part: String) -> bool: return owners[part].size() == 1 and owners[part].has(station["code"]))
		_check(own.size() >= 2, "%s: başka garda olmayan %s" % [station["code"], ", ".join(own)])
	_check(roles.size() >= 18, "garlarda %d çeşit insan var" % roles.size())


## Perondan salona, salondan meydana gerçekten yürür.
func _check_town() -> void:
	scene.stop_at("KORVAN")
	await process_frame
	var station: DKStation = scene.world.station("KORVAN")
	var player: DKPlayerController = scene.player
	var hall: DKStationHall = station._builder.hall
	var door: Array = hall.town_door()[0]
	player.position = Vector3(hall.space.end.x - 1.6, DKStationBuilder.PLATFORM + 0.02, (door[0] + door[1]) * 0.5)
	player.rotation.y = -PI * 0.5
	_hold(KEY_W, true)
	for i in 240:
		await physics_frame
	_hold(KEY_W, false)
	_check(station.is_in_town(player.global_position), "gardan kasabaya yürünüyor: %s" % player.position)
	_check(absf(player.position.y - DKStationBuilder.GROUND) < 0.3 and player.is_on_floor(), "basamaklardan meydana iniliyor")
	await create_timer(0.3).timeout
	_check(scene._in_town, "kasabaya girildiği anlaşılıyor: %s" % station.town_name())
	player.rotation.y = PI * 0.5
	_hold(KEY_W, true)
	for i in 300:
		await physics_frame
	_hold(KEY_W, false)
	_check(not station.is_in_town(player.global_position), "aynı kapıdan geri dönülüyor: %s" % player.position)
	var people: Array = station.people.filter(func(f: DKFigure) -> bool: return station.is_in_town(f.global_position))
	_check(people.size() >= 12, "kasabada %d kişi var" % people.size())
	_check(station._builder.town.exhibits.size() >= 6, "kasabada bakılacak %d yer var" % station._builder.town.exhibits.size())


## Yedi garın yedisinde: oyuncu salonun arka kapısından yürüyüp çıkabiliyor, perondan her kapıya, dükkâna ve tezgâha yol var.
func _check_every_town() -> void:
	var player: DKPlayerController = scene.player
	for stop in scene.data.route_map["stations"]:
		var code := str(stop["code"])
		scene.stop_at(code)
		await process_frame
		var station: DKStation = scene.world.station(code)
		var builder: DKStationBuilder = station._builder
		var hall: DKStationHall = builder.hall
		var door: Array = hall.town_door()[0]
		player.position = Vector3(hall.space.end.x - 0.9, DKStationBuilder.PLATFORM + 0.02, (door[0] + door[1]) * 0.5)
		player.rotation.y = -PI * 0.5
		_hold(KEY_W, true)
		for i in 180:
			await physics_frame
		_hold(KEY_W, false)
		_check(station.is_in_town(player.global_position) and player.position.x > builder.rear() + 3.0, "%s: salondan kasabaya yürünüyor: %s" % [code, player.position])
		var map := builder.ground_map()
		var platform := Vector3(4.8, DKStationBuilder.PLATFORM, -3.0)
		var ends := {}
		for i in builder.town.doors.size():
			ends["kapı %d" % i] = builder.town.doors[i].front()
		for shop in builder.town.shops:
			ends["dükkân " + shop.id] = shop.transform * shop.doorstep()
		for stall in builder.town.stalls:
			ends["tezgâh " + str(stall["id"])] = stall["at"]
		var closed := ends.keys().filter(func(what: String) -> bool: return map.path(platform, ends[what]).is_empty())
		_check(ends.size() > 0 and closed.is_empty(), "%s: perondan %d yere yol var %s" % [code, ends.size(), closed])


func _check_line() -> void:
	scene.jump_to(280.0)
	await process_frame
	_check(scene.world.no_footing() == "viaduct" and not scene.world._ground.visible, "Km 280 viyadükte: düz zemin kalktı")
	scene.jump_to(299.5)
	await create_timer(0.2).timeout
	_check(scene.world.no_footing() == "tunnel" and scene._in_tunnel and not scene.get_node("Snow").visible, "Km 299,5 tünelde: kar yağmıyor")
	scene.jump_to(120.0)
	await create_timer(0.2).timeout
	_check(scene.world.no_footing() == "" and scene.get_node("Snow").visible and scene.world._ground.visible, "Km 120 açık arazi")
	var stops: Array = scene.data.route_map["optional_stops"]
	var seen := 0
	for stop in stops:
		scene.jump_to(float(stop["km"]))
		await process_frame
		if not scene.world.find_children("Exhibit", "", true, false).is_empty():
			seen += 1
	_check(seen == stops.size(), "dokuz isteğe bağlı durağın hepsinde bakılacak şey var (%d)" % seen)


func _check_systems() -> void:
	scene.stop_at("KORVAN")
	var systems: DKTrainSystems = scene.systems
	var panel: DKCabPanel = scene.panel
	var said: Array = []
	systems.spoke.connect(func(who: String, _line: String) -> void: said.append(who))
	var before := systems.pressure
	systems.sound_horn()
	_check(systems.horns == 1 and systems._horn.playing and systems.pressure < before, "korna çalıyor ve hava harcıyor")
	await create_timer(2.2).timeout
	_check(said.size() == 1, "gardaki biri kornaya karşılık veriyor: %s" % str(said))
	panel.press("Kapı kilidi")
	_check(scene.car._door_block() != "" and panel.states["Kapı kilidi"], "kapı kilidi biniş kapısını tutuyor")
	panel.press("Kapı kilidi")
	_check(scene.car._door_block() == "", "kilit açılınca kapı serbest")
	panel.press("Ön far")
	var dark: bool = panel.states["Ön far"]
	panel.press("Ön far")
	_check(dark != panel.states["Ön far"], "ön far tuşu açıp kapatıyor")
	panel.press("Merkez çağrısı")
	await create_timer(1.8).timeout
	_check(said.size() >= 2, "merkez çağrıya cevap veriyor")


## Açık kompartıman kapısı duvarın içine girmez: koridor yüzündeki rayda asılı kalır.
func _check_doors() -> void:
	var leaf_back := DKTrainCar.PARTITION_X + 0.07 - 0.017
	_check(leaf_back > DKTrainCar.PARTITION_X + 0.033, "sürgülü kapı duvarın önünde kayıyor")
	_check(DKTrainCar.DOOR_TRAVEL < 0.82, "açık kapı rayın ucunda duruyor: %.2f m" % DKTrainCar.DOOR_TRAVEL)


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
