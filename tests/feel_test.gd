extends SceneTree
## Yürüyüş ve dokunuş: insanın içinden geçilmez, basamağa yandan çıkılır, eğilinir, mermi doldurulur, kapı ve konuşma beklemesi, dış kameranın sınırı.
##   godot --headless --script res://tests/feel_test.gd

var _failures := 0
var scene: Node3D


func _initialize() -> void:
	DKSaveSlots.folder = "user://deneme_feel"
	_run()


func _run() -> void:
	scene = load("res://scenes/TrainTest.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.stop_at("KORVAN")
	await physics_frame
	await _check_step()
	await _check_person()
	await _check_crouch()
	await _check_reload()
	await _check_doors()
	_check_camera()
	_check_land()
	print("Yürüyüş denetimi: %s" % ("TAMAM" if _failures == 0 else "%d HATA" % _failures))
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["ok   " if ok else "HATA ", what])
	if not ok:
		_failures += 1


func _key(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _walk(from: Vector3, yaw: float, frames: int) -> void:
	scene.player.velocity = Vector3.ZERO
	scene.player.position = from
	scene.player.rotation.y = yaw
	_key(KEY_W, true)
	for _i in frames:
		await physics_frame
	_key(KEY_W, false)
	await physics_frame


func _check_step() -> void:
	scene.car.open_door()
	await create_timer(1.0).timeout
	var y := DKStationBuilder.PLATFORM + 0.02
	for side in [-1.0, 1.0]:
		# Vagonun dibinden, kapıya yandan yaklaşır; basamağın üstünde yükselmiş olmalıdır
		await _walk(Vector3(2.12, y, -5.55 + side * 1.5), 0.0 if side > 0.0 else PI, 45)
		_check(absf(scene.player.position.z + 5.55) < 0.6, "basamağa yandan çıkılıyor (%+d): %s" % [side, scene.player.position])
	await _walk(Vector3(2.9, y, -5.55), PI * 0.5, 80)
	_check(scene.player.position.x < 1.5, "kapıdan trene giriliyor: x=%.2f" % scene.player.position.x)


func _check_person() -> void:
	var station: DKStation = scene.world.station("KORVAN")
	var figure := DKFigure.create(DKFigure.role_look("citizen", RandomNumberGenerator.new()))
	station.add_child(figure)
	figure.global_position = Vector3(5.0, DKStationBuilder.PLATFORM, -36.0)
	await physics_frame
	await _walk(Vector3(5.0, DKStationBuilder.PLATFORM + 0.02, -34.6), 0.0, 90)
	_check(scene.player.position.z > -35.8, "insanın içinden geçilmiyor: z=%.2f" % scene.player.position.z)
	figure.free()


func _check_crouch() -> void:
	var player: DKPlayerController = scene.player
	player.position = Vector3(0.9, 0.02, 1.0)
	_key(KEY_CTRL, true)
	for _i in 40:
		await physics_frame
	_check(player.crouching and player.camera.position.y < 1.05, "Ctrl ile eğiliyor: göz %.2f" % player.camera.position.y)
	var roof := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	roof.add_child(shape)
	scene.add_child(roof)
	roof.position = player.position + Vector3(0, 1.85, 0)
	await physics_frame
	_key(KEY_CTRL, false)
	for _i in 10:
		await physics_frame
	_check(player.crouching, "başının üstü kapalıyken doğrulmuyor")
	roof.free()
	for _i in 50:
		await physics_frame
	_check(not player.crouching and player.camera.position.y > 1.5, "bırakınca doğruluyor: göz %.2f" % player.camera.position.y)


func _check_reload() -> void:
	var gun: DKSidearm = scene.sidearm
	_check(gun.boxed == DKSidearm.ROUNDS * 2, "çekmecede iki doldurmalık mermi var")
	gun._use(1)
	await create_timer(0.6).timeout
	gun._take_shells(1)
	_check(gun.boxed == 0 and gun.spare == 12, "mermi kutusu alınıyor")
	gun._use(1)
	await create_timer(0.6).timeout
	for turn in 3:
		gun.rounds = 0
		gun.reload()
		await create_timer(DKSidearm.RELOAD_SECONDS + 0.2).timeout
		_check(gun.rounds == (6 if turn < 2 else 0), "%d. doldurma: tamburda %d" % [turn + 1, gun.rounds])


func _check_doors() -> void:
	var handle: DKInteractable
	for item in scene.car.find_children("*", "", true, false):
		if item is DKInteractable and str(item.prompt.call()).begins_with("6. kompart"):
			handle = item
	handle.use(1)
	handle.use(-1)
	handle.use(1)
	_check(scene.car.is_room_open(5), "art arda tıklama kapıyı geri çevirmiyor")
	await create_timer(0.6).timeout
	handle.use(1)
	_check(not scene.car.is_room_open(5), "yarım saniye sonra kapı yine oynuyor")
	var talk := DKInteractable.create(scene, Vector3.ZERO, Vector3.ONE, func() -> String: return "")
	talk.wait = DKInteractable.TALK_WAIT
	var lines := [0]
	talk.used.connect(func(_steps: int) -> void: lines[0] += 1)
	for _i in 5:
		talk.use(1)
	_check(lines[0] == 1, "konuşma satırları bir saniye bekliyor")
	talk.free()


## Tümsekli zemin garda ve köyde düz, açık arazide tümseklidir; yüksekliği gölgelendiricidekiyle aynı formüldür.
func _check_land() -> void:
	var field: DKSnowField = scene.world._field
	var flat := true
	for place in scene.world._places:
		flat = flat and field.height(40.0, place["m"]) == 0.0
	_check(flat, "garların ve köylerin altı düz")
	var tallest := 0.0
	var by_rail := 0.0
	for i in 400:
		tallest = maxf(tallest, field.height(60.0, i * 40.0))
		by_rail = maxf(by_rail, field.height(4.0, i * 40.0))
	_check(tallest > 0.6 and by_rail == 0.0, "açık arazi tümsekli (%.2f m), ray boyu düz" % tallest)
	var shader: String = load("res://scripts/snow_ground.gdshader").code
	var own: String = load("res://scripts/snow_field.gd").source_code
	var same := true
	for part in ["290.0 + x * 0.37", "170.0 - x * 0.21 + 1.3", "47.0 + x * 0.05", "81.0 - x * 0.034 + 2.1", "small * 0.34 * smoothstep(4.8, 13.0, side) + large * 3.2 * smoothstep(16.0, 95.0, side)"]:
		same = same and shader.contains(part) and own.contains(part)
	_check(same, "zeminin çizimi ile yürünen yüzeyi aynı")


func _check_camera() -> void:
	scene.set_outside(true)
	var inside := 0
	var hull := AABB(Vector3(-1.95, -1.0, -9.3), Vector3(3.9, 4.2, 35.5))
	for pitch in [0.0, 0.1, 0.3, 0.6]:
		scene._orbit = Vector2(0.75, pitch)
		scene._update_outside_camera()
		for i in 200:
			scene._orbit.x -= 0.02
			scene._update_outside_camera()
			inside += int(hull.has_point(scene._outside_camera.position))
		for i in 400:
			scene._orbit.x += 0.02
			scene._update_outside_camera()
			inside += int(hull.has_point(scene._outside_camera.position))
	_check(inside == 0, "dış kamera trenin içine girmiyor (%d kare)" % inside)
	scene.set_outside(false)
