extends SceneTree
## Kalabalık ölçümü: Korvan'da 0, 50 ve 100 ek kişiyle kare hızı. Ekran kartı ister, --headless olmaz:
##   godot --audio-driver Dummy --script res://tools/gar/kalabalik.gd -- <sonuç.txt>
## Dikey eşleme kapalıdır; oyuncunun kayıtlarına dokunmaz.

const SETTLE := 3.0        ## ölçmeden önce beklenen süre
const MEASURE := 8.0

var _scene: Node3D
var _lines: PackedStringArray = []


func _initialize() -> void:
	DKSaveSlots.folder = "user://deneme_kalabalik"
	_run()


func _run() -> void:
	seed(5)
	_scene = load("res://scenes/TrainTest.tscn").instantiate()
	root.add_child(_scene)
	await process_frame
	_scene.start_day(1)
	await create_timer(2.0).timeout
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var camera := Camera3D.new()
	_scene.add_child(camera)
	camera.far = 400.0
	camera.fov = 70.0
	camera.position = Vector3(3.4, 1.5, -15)
	camera.look_at(Vector3(4.6, 0.9, 8))
	camera.make_current()
	_say("%s | %s | Godot %s" % [OS.get_processor_name(), RenderingServer.get_video_adapter_name(), Engine.get_version_info()["string"]])
	_say("pencere %s, görüntü %s" % [DisplayServer.window_get_size(), root.get_visible_rect().size])
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var station: DKStation = _scene.world.station("KORVAN")
	var extra := 0
	for want in [0, 50, 100]:
		while extra < want:
			_add_person(station, rng, extra % 2 == 0)
			extra += 1
		await create_timer(SETTLE).timeout
		await _measure(want)
	var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	file.store_string("\n".join(_lines))
	file.close()
	quit()


func _add_person(station: DKStation, rng: RandomNumberGenerator, walks: bool) -> void:
	var figure := DKFigure.create(DKFigure.role_look("citizen", rng))
	station.add_child(figure)
	figure.position = _spot(rng)
	figure.rotation.y = rng.randf() * TAU
	if walks:
		figure.speed = rng.randf_range(0.7, 1.2)
		figure.patrol([figure.position, _spot(rng)])


func _spot(rng: RandomNumberGenerator) -> Vector3:
	return Vector3(rng.randf_range(2.3, 6.8), DKStationBuilder.PLATFORM, rng.randf_range(-12, 34))


func _measure(people: int) -> void:
	var times: PackedFloat64Array = []
	var start := Time.get_ticks_usec()
	var last := start
	while last - start < MEASURE * 1e6:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	times.sort()
	var total := 0.0
	for time in times:
		total += time
	_say("+%d kişi: ortalama %.0f kare/sn, ortalama kare %.2f ms, en yavaş %%1 %.2f ms, en yavaş kare %.2f ms | %d kare, çizim %d, üçgen %d" % [people, times.size() / total * 1000.0, total / times.size(),
		times[int(times.size() * 0.99)], times[-1], times.size(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])


func _say(line: String) -> void:
	print(line)
	_lines.append(line)
