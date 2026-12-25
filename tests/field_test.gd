extends SceneTree
## Km 64 — gar dışında durup trenden inme: basamak, zemin, sınır ve geri binme (gerçek yürüme tuşlarıyla).
## Çalıştırma (proje kökünden):
##   godot --headless --import
##   godot --headless --script res://tests/field_test.gd

const GROUND := DKWorldScroller.GROUND_Y

var _failures: int = 0
var scene: Node3D
var player: DKPlayerController


func _initialize() -> void:
	DKSaveSlots.folder = "user://deneme_field"      # oyuncunun kayıtlarına dokunma
	_run()


func _run() -> void:
	scene = load("res://scenes/TrainTest.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	player = scene.player
	var car: DKTrainCar = scene.car
	_stop(0.45)
	car._use_door(1)
	_check(not car.is_door_open(), "peronun ucunda kapı açılmıyor: %s" % car._door_prompt())
	_stop(20.0)
	scene.drive.lever = DKTrainDrive.COAST
	car._use_door(1)
	_check(not car.is_door_open(), "fren basılı değilken inilmiyor")
	scene.drive.lever = DKTrainDrive.BRAKE

	car._use_door(1)
	_check(car.is_door_open() and scene.boarding.waiting.is_empty(), "kırda kapı açıldı, yolcu gelmedi")
	player.position = Vector3(0.95, 0.02, -5.55)
	player.rotation.y = -PI * 0.5
	await _physics(60)
	await _walk(150)
	_check(player.position.x > 3.2 and absf(player.position.y - GROUND) < 0.08, "basamaktan kara inildi: x=%.2f y=%.2f" % [player.position.x, player.position.y])

	# Trenin arkasından dolaş, gövdeden geçme
	player.position = Vector3(3.0, GROUND + 0.02, 5.0)
	player.rotation.y = PI * 0.5
	await _walk(150)
	_check(player.position.x > 1.55, "dışarıdan vagonun içine geçilmiyor: x=%.2f" % player.position.x)
	player.position = Vector3(2.4, GROUND + 0.02, 24.0)
	player.rotation.y = PI
	await _walk(120)
	player.rotation.y = PI * 0.5
	await _walk(160)
	_check(player.position.x < -1.5 and absf(player.position.y - GROUND) < 0.1, "trenin arkasından öbür yana geçildi: x=%.2f" % player.position.x)

	player.position = Vector3(44.9, GROUND + 0.02, 10.0)
	player.rotation.y = -PI * 0.5
	await _walk(40)
	_check(player.position.x <= 45.1, "sınırdan öteye gidilmiyor: x=%.2f" % player.position.x)

	# Geri bin
	player.position = Vector3(4.0, GROUND + 0.02, -5.55)
	player.rotation.y = PI * 0.5
	await _walk(150)
	_check(player.position.x < 1.0 and player.position.y > -0.05, "basamaktan geri binildi: x=%.2f y=%.2f" % [player.position.x, player.position.y])
	scene.drive.lever = 4
	await create_timer(1.5).timeout
	_check(not car.field and not car.is_door_open() and scene.drive.speed_kmh > 2.0, "tren kalkınca kapı kapandı")

	# Dışarıdayken sonraki gara geçilirse oyuncu içeri alınır, gar eskisi gibi çalışır
	_stop(30.0)
	car._use_door(1)
	player.position = Vector3(5, GROUND + 0.02, 0)
	scene._jump_next()
	_check(player.position.y > -0.1 and player.position.x < 1.4 and scene.station_here() == "TEMRA-2", "gara geçince oyuncu vagonda")
	car._use_door(1)
	_check(car.is_door_open() and not car.field, "garda kapı peron için açılıyor")
	player.position = Vector3(0.95, 0.02, -5.55)
	player.rotation.y = -PI * 0.5
	await _physics(60)
	await _walk(90)
	_check(player.position.x > 2.2 and absf(player.position.y + 0.25) < 0.08, "perona iniliyor: y=%.2f" % player.position.y)

	scene.queue_free()
	await process_frame
	print("\n%s" % ("TÜM TESTLER GEÇTİ" if _failures == 0 else "%d TEST BAŞARISIZ" % _failures))
	quit(0 if _failures == 0 else 1)


func _stop(km: float) -> void:
	scene._leave_station()
	scene.drive.speed_kmh = 0.0
	scene.drive.lever = DKTrainDrive.BRAKE
	scene.jump_to(km)


func _walk(frames: int) -> void:
	_key(KEY_W, true)
	await _physics(frames)
	_key(KEY_W, false)
	await _physics(3)


func _physics(frames: int) -> void:
	for _i in frames:
		await physics_frame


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
