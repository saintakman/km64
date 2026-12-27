class_name DKTrainSystems
extends Node3D
## Konsol tuşlarının trende yaptığı iş: farlar, vagon ışıkları, hava basıncı ve fren, kum, silecek, buz, kar küreyici, kapı kilidi, zil, telsiz ve korna.
## Sayılar ve sözler data/train_systems.json içindedir.

signal notice(text: String)
signal spoke(who: String, line: String)

const DATA := "res://data/train_systems.json"
const LAYER := DKTrainCar.INSIDE
const CORD := Vector3(-0.14, 2.27, -8.28)
const FAN := Vector3(1.55, 2.26, -7.0)
const GLASS := Vector3(0, (DKTrainCar.WINDSCREEN[2] + DKTrainCar.WINDSCREEN[3]) * 0.5, -8.625)
const GLASS_SIZE := Vector2(DKTrainCar.WINDSCREEN[1] - DKTrainCar.WINDSCREEN[0], DKTrainCar.WINDSCREEN[3] - DKTrainCar.WINDSCREEN[2])
const WIPER_HOME := 1.32

var pressure := 8.0
var frost_factor := 1.0         ## buz çözücü varsa donma yavaşlar
var frost := 0.0                 ## ön camdaki buz, 0-1
var snow := 0.0                  ## ön camdaki kar, 0-1
var horns := 0                   ## çalınan korna sayısı

var _car: DKTrainCar
var _panel: DKCabPanel
var _drive: DKTrainDrive
var _config: Dictionary
var _sand_left := 0.0
var _wipe := 0.0
var _horn_wait := 0.0
var _call_wait := 0.0
var _fan_speed := 0.0
var _pane := ShaderMaterial.new()
var _wipers: Array[Node3D] = []
var _blades: Node3D
var _cord: Node3D
var _plough: Node3D
var _spray: Array[CPUParticles3D] = []
var _sand: Array[CPUParticles3D] = []
var _horn := AudioStreamPlayer.new()
var _echo := AudioStreamPlayer.new()
var _bell := AudioStreamPlayer3D.new()
var _loops := {}                 ## şalter -> sürekli ses


func setup(car: DKTrainCar, panel: DKCabPanel, drive: DKTrainDrive) -> void:
	_car = car
	_panel = panel
	_drive = drive
	_config = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	pressure = _config["air"]["full"]
	panel.changed.connect(_on_changed)
	_build_glass()
	_build_cord()
	_build_fan()
	_build_plough()
	_horn.stream = DKPlaceholderSounds.horn()
	_horn.volume_db = -5.0
	add_child(_horn)
	_echo.stream = _horn.stream
	_echo.volume_db = -24.0
	_echo.pitch_scale = 0.985
	add_child(_echo)
	_bell.stream = DKPlaceholderSounds.bell()
	_bell.position = Vector3(0.9, 2.3, -6.3)
	_bell.volume_db = -4.0
	add_child(_bell)
	_loop("Kabin havalandırması", DKPlaceholderSounds.fan(), FAN, -24.0)
	_loop("Kompresör", DKPlaceholderSounds.compressor(), Vector3(0.6, -0.4, -4.0), -20.0)
	for id in panel.states:
		_apply(id)


## Bir kez basılıp bırakılan tuşlar.
func _on_changed(id: String, on: bool) -> void:
	_apply(id)
	if not on:
		return
	match id:
		"Kum püskürtme":
			_sand_left = _config["sand"]["seconds"]
			notice.emit("Raya kum dökülüyor: fren kısa süre daha iyi tutar.")
		"Zil sınaması":
			_bell.play()
			_panel.release(id, 1.2)
		"Lamba sınaması":
			_panel.test_lamps(1.6)
			_panel.release(id, 1.6)
		"Merkez çağrısı":
			_call()


func _apply(id: String) -> void:
	var on: bool = _panel.states[id]
	if _loops.has(id):
		_loops[id].playing = on
	match id:
		"Ön far":
			_car.set_headlight(on)
		"Vagon ışıkları":
			_car.set_wagon_lights(on)
		"Kapı kilidi":
			_car.set_door_locked(on)
		"Kompresör":
			if not on:
				notice.emit("Kompresör durdu. Hava basıncı düşerse fren zayıflar.")


func sound_horn() -> void:
	if _horn_wait > 0.0:
		return
	if pressure < 1.0:
		notice.emit("Basınç yok, korna öksürüyor. Kompresörü aç.")
		return
	_horn_wait = 2.0
	horns += 1
	pressure = maxf(pressure - float(_config["air"]["horn_use"]), 0.0)
	_horn.pitch_scale = 1.0
	_horn.play()
	var pull := create_tween()
	pull.tween_property(_cord, "position:y", CORD.y - 0.07, 0.08)
	pull.tween_interval(0.9)
	pull.tween_property(_cord, "position:y", CORD.y, 0.25).set_trans(Tween.TRANS_BACK)
	var here: String = _car.station_here.call() if _car.station_here.is_valid() else ""
	if here == "":
		# Açık arazide ses geri döner
		get_tree().create_timer(2.3, false).timeout.connect(_echo.play)
	elif horns % 2 == 1:
		var lines: Array = _config["horn_replies"].get(here, _config["horn_replies"]["elsewhere"])
		var reply: Array = lines[(horns / 2) % lines.size()]
		get_tree().create_timer(1.7, false).timeout.connect(func() -> void: spoke.emit(reply[0], reply[1]))


func _call() -> void:
	_panel.release("Merkez çağrısı", 2.4)
	if _call_wait > 0.0:
		return
	_call_wait = 5.0
	var lines: Dictionary = _config["headquarters"]
	var kind := "moving"
	if _drive.is_speeding():
		kind = "speeding"
	elif not _panel.states["Vagon ışıkları"]:
		kind = "dark"
	elif _drive.speed_kmh < 0.5:
		kind = "station"
	var pool: Array = lines[kind]
	get_tree().create_timer(1.4, false).timeout.connect(func() -> void: spoke.emit("Merkez", pool.pick_random()))


func _process(delta: float) -> void:
	if _drive == null:
		return
	_horn_wait = maxf(_horn_wait - delta, 0.0)
	_call_wait = maxf(_call_wait - delta, 0.0)
	_update_air(delta)
	_update_glass(delta)
	_fan_speed = move_toward(_fan_speed, 22.0 if _panel.states["Kabin havalandırması"] else 0.0, delta * 9.0)
	_blades.rotate_z(_fan_speed * delta)
	# Küreyici: bıçak iner, kar iki yana savrulur
	var ploughing: bool = _panel.states["Kar küreyici"]
	_plough.position.y = move_toward(_plough.position.y, 0.0 if ploughing else 0.34, delta * 0.5)
	for jet in _spray:
		jet.emitting = ploughing and _drive.speed_kmh > 6.0
		jet.initial_velocity_max = 2.5 + _drive.speed_kmh * 0.1
	for jet in _sand:
		jet.emitting = _sand_left > 0.0


func _update_air(delta: float) -> void:
	var air: Dictionary = _config["air"]
	pressure += (float(air["fill_per_second"]) if _panel.states["Kompresör"] else -float(air["leak_per_second"])) * delta
	if _drive.lever == DKTrainDrive.BRAKE and _drive.speed_kmh > 0.5:
		pressure -= float(air["brake_use_per_second"]) * delta
	pressure = clampf(pressure, 0.0, float(air["full"]))
	var grip := lerpf(float(air["weakest_brake"]), 1.0, clampf(pressure / float(air["weak_below"]), 0.0, 1.0))
	if _sand_left > 0.0:
		_sand_left -= delta
		grip *= float(_config["sand"]["brake_bonus"])
		if _sand_left <= 0.0:
			_panel.release("Kum püskürtme", 0.0)
	_drive.brake_force = grip
	_car.show_pressure(pressure)


func _update_glass(delta: float) -> void:
	var moving := _drive.speed_kmh > 6.0
	if _panel.states["Cam ısıtma"]:
		frost -= delta / float(_config["frost"]["melt_seconds"])
	else:
		frost += delta / float(_config["frost"]["grow_seconds"]) * frost_factor * (0.5 if _panel.states["Kabin havalandırması"] else 1.0)
	frost = clampf(frost, 0.0, 1.0)
	if moving:
		snow += delta / float(_config["snow"]["cover_seconds"]) * (float(_config["snow"]["plough_factor"]) if _panel.states["Kar küreyici"] else 1.0)
	var wiping: bool = _panel.states["Silecek"]
	snow = clampf(snow, 0.0, 0.55 if _panel.states["Cam ısıtma"] else 1.0)
	_wipe = move_toward(_wipe, 1.0 if wiping else 0.0, delta / (float(_config["snow"]["wipe_seconds"]) if wiping else 30.0))
	if wiping or _wipers[0].rotation.z < WIPER_HOME - 0.03:
		_wipers[0].set_meta("clock", float(_wipers[0].get_meta("clock", 0.0)) + delta * 2.6)
		var swing: float = WIPER_HOME * cos(float(_wipers[0].get_meta("clock")))
		if not wiping and swing > WIPER_HOME - 0.05:
			swing = WIPER_HOME
			_wipers[0].set_meta("clock", 0.0)
		for wiper in _wipers:
			wiper.rotation.z = swing
	_pane.set_shader_parameter("frost", frost)
	_pane.set_shader_parameter("snow", snow)
	_pane.set_shader_parameter("wiped", _wipe)
	_pane.set_shader_parameter("tint", Color(0.8, 0.83, 0.88) if DKDaylight.is_day else Color(0.38, 0.44, 0.55))


func state() -> Dictionary:
	return {"switches": _panel.states.duplicate(), "pressure": pressure, "frost": frost, "snow": snow}


func restore(saved: Dictionary) -> void:
	for id in saved["switches"]:
		if _panel.states.has(id) and not DKCabPanel.MOMENTARY.has(id) and _panel.states[id] != saved["switches"][id]:
			_panel.set_state(id, saved["switches"][id])
	pressure = saved["pressure"]
	frost = saved["frost"]
	snow = saved["snow"]


func _loop(id: String, stream: AudioStream, at: Vector3, volume: float) -> void:
	var voice := AudioStreamPlayer3D.new()
	voice.stream = stream
	voice.position = at
	voice.volume_db = volume
	voice.max_distance = 9.0
	add_child(voice)
	_loops[id] = voice


func _build_glass() -> void:
	_pane.shader = preload("res://shaders/on_cam.gdshader")
	var pane := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = GLASS_SIZE
	pane.mesh = quad
	pane.material_override = _pane
	pane.position = GLASS
	pane.layers = LAYER
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pane)
	for x in [-0.8, 0.8]:
		var pivot := Node3D.new()
		pivot.position = GLASS + Vector3(x, -GLASS_SIZE.y * 0.5, -0.02)
		pivot.rotation.z = WIPER_HOME
		add_child(pivot)
		var arm := DKGreybox.new(pivot, LAYER)
		arm.box("arm", DKGreybox.paint(Color(0.2, 0.2, 0.21)), Vector3(0, 0.38, -0.01), Vector3(0.016, 0.76, 0.012), false)
		arm.box("arm", DKGreybox.paint(DKTrainCar.DARK), Vector3(0, 0.66, 0.006), Vector3(0.012, 0.8, 0.016), false)
		arm.finish()
		_wipers.append(pivot)


## Korna ipi: tavandan sarkar, ucunda tahta tutamak.
func _build_cord() -> void:
	_cord = Node3D.new()
	_cord.position = CORD
	add_child(_cord)
	var box := DKGreybox.new(_cord, LAYER)
	box.box("cord", DKGreybox.paint(Color(0.5, 0.42, 0.28)), Vector3(0, 0.08, 0), Vector3(0.009, 0.42, 0.009), false)
	box.box("cord", DKGreybox.paint(Color(0.55, 0.12, 0.09), 0.03), Vector3(0, -0.15, 0), Vector3(0.13, 0.034, 0.034), false)
	box.box("cord", DKGreybox.paint(DKTrainCar.BRASS, 0.03, 0.01), Vector3(0, -0.126, 0), Vector3(0.03, 0.02, 0.03), false)
	box.finish()
	var plate := DKGreybox.new(self, LAYER)
	plate.box("cord", DKGreybox.paint(DKTrainCar.BRASS, 0.03, 0.01), Vector3(CORD.x, DKTrainCar.HEIGHT - 0.012, CORD.z), Vector3(0.09, 0.024, 0.09), false)
	plate.finish()
	var spot := DKInteractable.create(self, CORD + Vector3(0, -0.12, 0), Vector3(0.18, 0.16, 0.12), func() -> String: return "Korna ipi: çek (H)")
	spot.collision_layer = DKInteractable.TALK_LAYER
	spot.used.connect(func(_steps: int) -> void: sound_horn())


## Tavandaki pervane: havalandırma açılınca döner.
func _build_fan() -> void:
	var box := DKGreybox.new(self, LAYER)
	var steel := DKGreybox.paint(Color(0.4, 0.42, 0.42), 0.05)
	box.box("fan", steel, FAN + Vector3(0, 0.15, -0.05), Vector3(0.04, 0.12, 0.04), false)
	box.box("fan", steel, FAN + Vector3(0, 0, -0.06), Vector3(0.08, 0.08, 0.12), false)
	box.finish()
	var cage := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.128
	ring.outer_radius = 0.138
	ring.rings = 24
	ring.ring_segments = 4
	cage.mesh = ring
	cage.material_override = steel
	cage.layers = LAYER
	cage.position = FAN + Vector3(0, 0, 0.03)
	cage.rotation.x = PI * 0.5
	add_child(cage)
	_blades = Node3D.new()
	_blades.position = FAN + Vector3(0, 0, 0.03)
	add_child(_blades)
	for i in 4:
		var blade := Node3D.new()
		blade.rotation.z = TAU * i / 4.0
		_blades.add_child(blade)
		var part := DKGreybox.new(blade, LAYER)
		part.box("blade", DKGreybox.paint(DKTrainCar.BRASS, 0.03, 0.01), Vector3(0, 0.065, 0), Vector3(0.055, 0.11, 0.006), false, Vector3(0, 0.5, 0))
		part.finish()


func _build_plough() -> void:
	_plough = Node3D.new()
	_plough.position = Vector3(0, 0.34, -9.34)
	add_child(_plough)
	var box := DKGreybox.new(_plough)
	for side in [-1, 1]:
		box.box("plough", DKGreybox.paint(Color(0.62, 0.2, 0.12), 0.08), Vector3(side * 0.76, -0.86, 0.16), Vector3(1.6, 0.46, 0.05), false, Vector3(-0.25, side * -0.32, 0))
		box.box("plough", DKGreybox.paint(DKTrainCar.DARK), Vector3(side * 0.5, -0.6, 0.32), Vector3(0.07, 0.07, 0.5), false)
	box.finish()
	for side in [-1.0, 1.0]:
		_spray.append(_jet(Vector3(side * 1.5, -0.95, -9.25), Vector3(side, 0.85, 0.5), Color(0.82, 0.87, 0.95), 90, 0.075, 1.1, 1))
		_sand.append(_jet(Vector3(side * DKTrainCar.GAUGE, -0.85, -7.6), Vector3(side * 0.2, -0.4, 1.0), Color(0.74, 0.62, 0.4), 30, 0.03, 0.5, 1))


func _jet(at: Vector3, way: Vector3, color: Color, amount: int, grain: float, life: float, layers: int) -> CPUParticles3D:
	var out := CPUParticles3D.new()
	out.position = at
	out.emitting = false
	out.amount = amount
	out.lifetime = life
	out.direction = way
	out.spread = 24.0
	out.initial_velocity_min = 2.0
	out.initial_velocity_max = 4.0
	out.gravity = Vector3(0, -5.5, 2.5)
	out.scale_amount_min = 0.6
	out.scale_amount_max = 1.7
	var mesh := QuadMesh.new()
	mesh.size = Vector2(grain, grain)
	var paint := StandardMaterial3D.new()
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	paint.billboard_keep_scale = true
	paint.albedo_color = color
	mesh.material = paint
	out.mesh = mesh
	out.layers = layers
	add_child(out)
	return out
