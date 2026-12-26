extends SceneTree
## Km 64 — tren testi: sürüş, akan dünya ve gerçek tuşlarla vagon içinde yürüme.
## Çalıştırma (proje kökünden):
##   godot --headless --import
##   godot --headless --script res://tests/train_test.gd

var _failures: int = 0
var scene: Node3D


func _initialize() -> void:
	DKSaveSlots.folder = "user://deneme_train"      # oyuncunun kayıtlarına dokunma
	_run()


func _run() -> void:
	var data := DKDataLoader.new()
	data.load_all()
	_check_drive(data)
	data.free()

	scene = load("res://scenes/TrainTest.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	var player: DKPlayerController = scene.player
	var drive: DKTrainDrive = scene.drive

	# Akan dünya: sıçrama ve uzun yol sonrası parça sayısı sabit kalmalı
	for km in [14.0, 38.0, 50.0, 64.0, 104.0, 0.0]:
		scene.jump_to(km)
		await process_frame
		_check(scene.world.visible_places() >= 1 and scene.world._chunks.size() <= 11, "Km %d çevresi kuruldu (%d parça)" % [km, scene.world._chunks.size()])

	# Kol: bakıp kullanınca hareket ediyor
	scene.jump_to(20.0)
	drive.lever = DKTrainDrive.COAST
	player.position = Vector3(0.24, 0.02, -7.45)
	player.rotation.y = 0.0
	player.camera.rotation.x = -0.72
	await _physics(5)
	_check(player.target != null and player.target.prompt.call().contains("Hız kolu"), "kola bakınca adı görünüyor")
	for _i in 3:
		player.use(1)
	_check(drive.lever == 4 and drive.lever_label() == "70 km/s", "kol üç kademe ileri: %s" % drive.lever_label())

	# Hareket hâlindeyken kabinden koridorun sonuna yürü
	drive.speed_kmh = 70.0
	player.position = Vector3(0.92, 0.02, -7.2)
	player.rotation.y = PI
	player.camera.rotation.x = 0.0
	_key(KEY_W, true)
	await _physics(1130)
	_key(KEY_W, false)
	_check(player.position.z > DKTrainCar.REAR.x and player.position.z < DKTrainCar.REAR.y, "hareketli trende üç vagon boyunca kabinden arka sahanlığa yüründü: z=%.2f" % player.position.z)
	_check(absf(player.position.y) < 0.1 and drive.km > 20.5, "zeminden düşmedi, tren ilerledi: Km %.1f" % drive.km)

	# Shift ile koşma: aynı sürede iki kattan fazla yol
	var covered: Array[float] = []
	for running in [false, true]:
		player.position = Vector3(0.92, 0.02, 4.6)
		await _physics(20)
		_key(KEY_SHIFT, running)
		_key(KEY_W, true)
		await _physics(100)
		covered.append(player.position.z - 4.6)
		_key(KEY_W, false)
		_key(KEY_SHIFT, false)
	_check(covered[1] > covered[0] * 1.9 and player.position.x < DKTrainCar.HALF, "Shift ile koşuluyor: %.1f m yerine %.1f m" % covered)

	# Duvardan geçilmiyor
	player.position = Vector3(0.95, 0.02, 1.3)
	player.rotation.y = -PI * 0.5
	_key(KEY_W, true)
	await _physics(90)
	_key(KEY_W, false)
	_check(player.position.x < 1.6, "dış duvardan geçilmiyor: x=%.2f" % player.position.x)

	# Kompartıman kapısı: kapalıyken geçilmiyor, açılınca giriliyor
	var door_z: float = scene.car.compartment_z(5) + 1.775
	player.position = Vector3(0.95, 0.02, door_z)
	player.rotation.y = PI * 0.5
	_key(KEY_W, true)
	await _physics(60)
	_check(player.position.x > 0.3, "kapalı kapı durduruyor")
	_check(player.target != null and player.target.prompt.call().contains("6. kompartıman"), "kapının adı görünüyor")
	_key(KEY_E, true)
	_key(KEY_E, false)
	await _physics(90)
	_key(KEY_W, false)
	_check(player.position.x < -0.3, "açılan kapıdan kompartımana girildi: x=%.2f" % player.position.x)

	# Biniş kapısı hareket hâlinde açılmıyor
	player.position = Vector3(0.95, 0.02, -5.55)
	player.rotation.y = -PI * 0.5
	await _physics(5)
	player.use(1)
	_check(not scene.car.is_door_open(), "biniş kapısı hareket hâlinde kapalı")
	drive.speed_kmh = 0.0
	drive.lever = DKTrainDrive.BRAKE
	scene.jump_to(30.0)
	player.use(1)
	_check(scene.car.is_door_open() and scene.car.field, "gar dışında durunca inmek için açılıyor")
	player.use(1)
	_check(scene.view == scene.View.WALK and not scene.car.is_door_open(), "gar dışında masa açılmıyor, kapı kapanıyor")

	scene.queue_free()
	await process_frame
	print("\n%s" % ("TÜM TESTLER GEÇTİ" if _failures == 0 else "%d TEST BAŞARISIZ" % _failures))
	quit(0 if _failures == 0 else 1)


func _check_drive(data: DKDataLoader) -> void:
	var drive := DKTrainDrive.new(data)
	var released: Array = []
	drive.cruise_released.connect(func(zone: Dictionary) -> void: released.append(drive.km))
	drive.km = 0.0
	drive.lever = drive.notches.find(70.0)
	var seconds := 0.0
	while drive.km < 50.0:
		drive.update(0.05)
		seconds += 0.05
	_check(absf(drive.speed_kmh - 70.0) < 0.1, "kol hızı tutuyor")
	_check(seconds > 200.0 and seconds < 280.0, "Korvan–Temra-2 %.0f saniye (hedef 3–4 dk)" % seconds)
	_check(absf(drive.clock_seconds - seconds * 10.0) < 1.0, "oyun saati 10 kat hızlı")
	while drive.km < 59.5 and released.is_empty():
		drive.update(0.05)
	_check(released.size() == 1 and absf(released[0] - 59.0) < 0.05 and drive.lever == DKTrainDrive.COAST, "kol Km 64 makasından önce bıraktı: %s" % str(released))
	drive.lever = DKTrainDrive.BRAKE
	while drive.speed_kmh > 30.0:
		drive.update(0.05)
	_check(drive.km < 62.0, "fren mesafesi yetiyor: Km %.1f" % drive.km)
	drive.lever = drive.notches.find(80.0)
	while drive.km < 63.0:
		drive.update(0.05)
	_check(drive.is_speeding(), "bölgede sınır aşımı fark ediliyor")
	drive.km = 107.0
	drive.end_km = 107.0
	drive.speed_kmh = 80.0
	for _i in 600:
		drive.update(0.05)
	_check(drive.speed_kmh == 0.0 and drive.km < 110.0, "hat sonunda duruyor: Km %.1f" % drive.km)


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
