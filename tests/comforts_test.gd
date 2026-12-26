extends SceneTree
## Km 64 — makinistin eşyaları: katlı masa ile kapı, sandalye, bardak, sigara, tuvalet, harita ve işaretler.
## Çalıştırma (proje kökünden):
##   godot --headless --import
##   godot --headless --script res://tests/comforts_test.gd

var _failures: int = 0
var scene: Node3D
var player: DKPlayerController
var comforts: DKComforts


func _initialize() -> void:
	DKSaveSlots.folder = "user://deneme_comforts"      # oyuncunun kayıtlarına dokunma
	_run()


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DKComforts.LAYOUT))
	scene = load("res://scenes/TrainTest.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	player = scene.player
	comforts = scene.comforts
	await _check_desk_and_door()
	await _check_chair_and_mug()
	await _check_smoking()
	await _check_toilet()
	await _check_map()
	scene.queue_free()
	await process_frame
	print("\n%s" % ("TÜM TESTLER GEÇTİ" if _failures == 0 else "%d TEST BAŞARISIZ" % _failures))
	quit(0 if _failures == 0 else 1)


## Kapı açılıp kapanırken katlı masaya hiç değmemeli.
func _check_desk_and_door() -> void:
	var car: DKTrainCar = scene.car
	_check(_desk_bounds().end.x < DKTrainCar.HALF, "katlı masa vagonun içinde: x=%.3f" % _desk_bounds().end.x)
	var touched := _desk_bounds().intersects(_door_bounds())
	car._use_door(1)
	for _i in 60:
		await process_frame
		touched = touched or _desk_bounds().intersects(_door_bounds())
	_check(car.is_door_open(), "kapı garda açıldı")
	car.close_door()
	for _i in 60:
		await process_frame
		touched = touched or _desk_bounds().intersects(_door_bounds())
	_check(not touched, "kapı açılıp kapanırken katlı masanın içinden geçmiyor")


func _desk_bounds() -> AABB:
	return _bounds(scene.desk.get_node("Leaf"))


func _door_bounds() -> AABB:
	return _bounds(scene.car._door)


func _bounds(node: Node3D) -> AABB:
	var out := AABB()
	for mesh in node.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = mesh.global_transform * mesh.get_aabb()
		out = box if out.size == Vector3.ZERO else out.merge(box)
	return out


func _check_chair_and_mug() -> void:
	await _look_at(Vector3(0.35, 0.02, -6.9), DKComforts.CHAIR + Vector3(0, 0.8, 0.1))
	_check(_prompt().contains("sandalye"), "sandalye bulunuyor: %s" % _prompt())
	player.use(1)
	await _physics(90)
	_check(player.seated and absf(player.camera.position.y - DKComforts.SEATED_EYE) < 0.05, "sandalyeye oturuldu")
	await _aim(DKComforts.HOLDER + Vector3(0, 0.06, 0))
	_check(_prompt().begins_with("Kupa"), "oturunca bardağa uzanılıyor: %s" % _prompt())
	player.use(1)
	_check(comforts.hands.has_mug and not comforts.mug_home, "bardak elde")
	await _aim(Vector3(0.35, 1.05, -8.02))
	var before: int = scene.drive.lever
	player.use(1)
	_check(scene.drive.lever == before + 1, "oturarak hız kolu kullanılıyor")
	scene.drive.lever = DKTrainDrive.BRAKE
	comforts.hands.sip()
	_check(not comforts.hands.busy, "boş bardaktan içilmiyor")
	_key(KEY_W, true)
	await _physics(4)
	_key(KEY_W, false)
	_check(not player.seated, "yürüyünce kalkılıyor")

	for drink in ["çay", "kahve"]:
		await _look_at(Vector3(-0.6, 0.02, -2.0), DKComforts.POTS[drink] + Vector3(0, 0.12, 0))
		_check(_prompt().to_lower().contains(drink) and _prompt().contains("doldur"), "demlik bulunuyor: %s" % _prompt())
		player.use(1)
		await create_timer(1.8).timeout
		_check(comforts.hands.drink == drink and comforts.hands.fill > 0.98 and not comforts.hands.busy, "bardak %s doldu" % drink)
	var need: float = comforts.need
	for _i in comforts.hands.sips_per_mug:
		comforts.hands.click(1)
		await create_timer(1.3).timeout
	_check(comforts.hands.fill == 0.0, "altı yudumda bardak bitti")
	_check(comforts.need > need + 0.4, "içtikçe tuvalet ihtiyacı artıyor: %.2f" % comforts.need)


func _check_smoking() -> void:
	player.position = Vector3(0.3, 0.02, -7.45)
	await _aim(DKComforts.PACK + Vector3(0, 0.05, 0))
	_check(_prompt().contains("bir tane al (20)"), "paket bulunuyor: %s" % _prompt())
	player.use(1)
	_check(comforts.hands.has_cigarette and comforts.cigarettes == 19 and not comforts.hands.lit, "yanmamış sigara elde")
	await _aim(DKComforts.LIGHTER + Vector3(0, 0.035, 0))
	_check(_prompt().contains("sigarayı yak"), "çakmak bulunuyor: %s" % _prompt())
	player.use(1)
	await create_timer(2.2).timeout
	_check(comforts.hands.lit and not comforts.hands.busy, "çakmak sigarayı yaktı")
	var paper: float = comforts.hands.paper
	comforts.hands.click(-1)
	await create_timer(1.9).timeout
	_check(comforts.hands.paper < paper - 0.06, "nefes sigarayı kısaltıyor")
	await _aim(DKComforts.ASHTRAY + Vector3(0, 0.04, 0))
	player.use(1)
	_check(not comforts.hands.has_cigarette and comforts.butts == 1, "küllükte söndü")
	player.position = Vector3(-1.0, 0.02, -7.45)
	await _physics(4)
	await _aim(DKComforts.HOLDER + Vector3(0, 0.06, 0))
	player.use(1)
	_check(comforts.mug_home and not comforts.hands.has_mug, "bardak bardaklığa döndü")


func _check_toilet() -> void:
	comforts.need = 0.0
	comforts.use_toilet()
	_check(not player.seated, "ihtiyaç yokken oturulmuyor")
	comforts.need = 0.5
	await _look_at(Vector3(-0.75, 0.02, -2.55), DKComforts.TOILET + Vector3(0, 0.3, 0))
	_check(_prompt().contains("Tuvalet"), "tuvalet bulunuyor: %s" % _prompt())
	player.use(1)
	await create_timer(3.6).timeout
	_check(comforts.on_toilet and comforts.need == 0.0, "ihtiyaç giderildi")
	player.stand_up()
	await _physics(20)
	_check(not comforts.on_toilet and player.position.y > -0.1 and player.position.z > DKTrainCar.WC.x and player.position.z < DKTrainCar.WC.y, "tuvaletten kalkıldı")


func _check_map() -> void:
	# Hat dört sırada kesintisiz; Km 64 yerleşkesi resmî haritada yok
	_check(DKRouteChart.point_at(0).x == DKRouteChart.LEFT and DKRouteChart.point_at(108).x == DKRouteChart.RIGHT, "ilk sıra Korvan'dan Sevrak-6'ya")
	_check(absf(DKRouteChart.km_near(DKRouteChart.point_at(176)) - 176.0) < 0.01, "ters akan sırada km doğru")
	await _look_at(Vector3(-0.7, 0.02, 1.5), DKComforts.WALL_MAP)
	_check(_prompt().contains("Hat haritası"), "duvardaki harita bulunuyor: %s" % _prompt())
	player.use(1)
	_check(scene.view == scene.View.MAP and scene.map.visible, "duvardaki harita menüyü açıyor")
	scene.jump_to(33.0)
	await process_frame
	await process_frame
	_check(absf(scene.map.chart.km - 33.0) < 0.01 and absf(comforts.chart.km - 33.0) < 0.3, "iki haritada da canlı konum")
	_click(Vector2(200, 120), MOUSE_BUTTON_LEFT)
	_key(KEY_3, true)
	await process_frame
	await process_frame
	_click(Vector2(300, 206), MOUSE_BUTTON_LEFT)
	await process_frame
	_check(scene.marks.items.size() == 2 and scene.marks.items[1]["kind"] == "question", "iki işaret kondu")
	_check(comforts.chart.marks == scene.map.chart.marks, "işaretler duvardaki haritayla ortak")
	_click(Vector2(202, 122), MOUSE_BUTTON_RIGHT)
	await process_frame
	_check(scene.marks.items.size() == 1, "sağ tık işareti siliyor")
	_key(KEY_M, true)
	await process_frame
	_check(scene.view == scene.View.WALK and not scene.map.visible, "M haritayı kapatıyor")
	_key(KEY_M, false)


func _look_at(from: Vector3, goal: Vector3) -> void:
	player.position = from
	await _physics(30)
	await _aim(goal)


## Oyuncunun gözünü hedefe çevirir ve ışının bulmasını bekler.
func _aim(goal: Vector3) -> void:
	var to: Vector3 = goal - player.camera.global_position
	player.rotation.y = atan2(-to.x, -to.z)
	player.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	await _physics(4)


func _prompt() -> String:
	return player.target.prompt.call().replace("\n", " ") if player.target != null else "(yok)"


func _physics(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _click(at: Vector2, button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = at
	event.pressed = true
	scene.map._input(event)


func _key(keycode: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = pressed
	Input.parse_input_event(event)


func _check(ok: bool, label: String) -> void:
	print(("  [OK]   " if ok else "  [HATA] ") + label)
	if not ok:
		_failures += 1
