extends Node3D
## Tren deneme sahnesi (F5). Bölüm 1 hattında, Varnitsa'dan hemen önce durur hâlde başlar.

const START_KM := 11.0
const JUMPS := [["Varnitsa", 13.0], ["Mavi lamba", 37.0], ["Lomka", 40.0], ["Temra-2", 48.0], ["Km 64 makası", 59.0], ["Sevrak-6", 102.0]]
const JOINT_GAP := 12.5        ## ray ek yerleri arası, metre

var drive: DKTrainDrive

var _outside := false
var _orbit := Vector2(-0.75, 0.16)
var _notice_time := 0.0
var _joint := 0.0

@onready var car: DKTrainCar = $MV761
@onready var world: DKWorldScroller = $WorldScroller
@onready var player: DKPlayerController = $Player
@onready var _outside_camera: Camera3D = $OutsideCamera
@onready var _prompt: Label = $Hud/Prompt
@onready var _notice: Label = $Hud/Notice
@onready var _status: Label = $Hud/Status
@onready var _hum: AudioStreamPlayer = $Hum
@onready var _clack: AudioStreamPlayer = $Clack


func _ready() -> void:
	var data: DKDataLoader = get_node("/root/DataLoader")
	drive = DKTrainDrive.new(data)
	drive.km = START_KM
	drive.clock_seconds = (22 * 60 + 9) * 60.0
	drive.end_km = data.station_km("SEVRAK-6") - 2.0  # 80 km/s'den tam istasyonda durur
	drive.cruise_released.connect(func(zone: Dictionary) -> void:
		notify("Kol bıraktı: Km %d'den sonra sınır %d km/s. Fren yap." % [zone["km_range"][0], zone["limit_kmh"]]))
	world.dark_settlements = ["Lomka"]
	world.setup(data, drive.meters_per_km())
	car.setup(drive)
	world.set_travelled(drive.distance_m())
	_hum.stream = _make_hum()
	_clack.stream = _make_clack()
	_hum.play()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	notify("Kabindesin. Öndeki kırmızı saplı kola bak, tekerleği yukarı çevir.")


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func notify(text: String) -> void:
	_notice.text = text
	_notice_time = 7.0


func jump_to(km: float) -> void:
	drive.km = km
	world.set_travelled(drive.distance_m())


func _process(delta: float) -> void:
	drive.update(delta)
	world.set_travelled(drive.distance_m())
	player.sway = clampf(drive.speed_kmh / 80.0, 0.0, 1.0)
	_update_sound(delta)
	_update_outside_camera()
	_notice_time -= delta
	if drive.is_speeding():
		_notice.text = "Makas bölgesinde sınırı aşıyorsun."
	elif _notice_time <= 0.0:
		_notice.text = ""
	_prompt.text = player.target.prompt.call() if player.target != null and not _outside else ""
	$Hud/Crosshair.visible = not _outside
	_status.text = "%s · Km %.1f · %d km/s · Kol: %s" % [drive.clock_text(), drive.km, roundi(drive.speed_kmh), drive.lever_label()]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _outside:
		_orbit.x -= event.relative.x * 0.004
		_orbit.y = clampf(_orbit.y + event.relative.y * 0.003, -0.02, 1.2)
	if event is InputEventMouseButton and event.pressed and _outside:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			drive.move_lever(1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			drive.move_lever(-1)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_V:
				set_outside(not _outside)
			KEY_N:
				_jump_next()
			KEY_F1:
				get_tree().change_scene_to_file("res://scenes/DoorDeskTest.tscn")


func set_outside(value: bool) -> void:
	_outside = value
	player.set_physics_process(not value)
	player.set_process_unhandled_input(not value)
	(_outside_camera if value else player.camera).make_current()


func _jump_next() -> void:
	for jump in JUMPS:
		if jump[1] > drive.km + 0.5:
			jump_to(jump[1])
			notify("İleri sarıldı: %s yaklaşıyor." % jump[0])
			return
	jump_to(START_KM)
	notify("Başa dönüldü.")


func _update_outside_camera() -> void:
	var center := Vector3(0, 0.6, -1.5)
	var offset := Vector3(sin(_orbit.x) * cos(_orbit.y), sin(_orbit.y), cos(_orbit.x) * cos(_orbit.y)) * 13.0
	_outside_camera.position = center + offset
	_outside_camera.position.y = maxf(_outside_camera.position.y, DKWorldScroller.GROUND_Y + 0.5)
	_outside_camera.look_at(center)


func _update_sound(delta: float) -> void:
	var ratio := clampf(drive.speed_kmh / 80.0, 0.0, 1.0)
	_hum.pitch_scale = 0.7 + ratio * 0.7
	_hum.volume_db = lerpf(-24.0, -13.0, ratio)
	_joint += drive.speed_ms() * delta
	if _joint >= JOINT_GAP:
		_joint = fmod(_joint, JOINT_GAP)
		_clack.volume_db = lerpf(-22.0, -10.0, ratio)
		_clack.pitch_scale = randf_range(0.94, 1.06)
		_clack.play()


## Geçici sesler: dizel uğultusu ve ray ek yeri vuruşu. Faz 1'de gerçek kayıtlarla değişir.
func _make_hum() -> AudioStreamWAV:
	var rate := 22050
	var samples := PackedFloat32Array()
	var smooth := 0.0
	var noise := RandomNumberGenerator.new()
	noise.seed = 761
	for i in rate:
		var t := float(i) / rate
		smooth += (noise.randf_range(-1.0, 1.0) - smooth) * 0.04
		# Tam sayı frekanslar bir saniyelik döngüde dikişsiz kapanır
		samples.append(sin(TAU * 46.0 * t) * 0.35 + sin(TAU * 92.0 * t) * 0.16 + sin(TAU * 23.0 * t) * 0.2 + smooth * 1.1)
	var stream := _to_wav(samples, rate)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = rate
	return stream


func _make_clack() -> AudioStreamWAV:
	var rate := 22050
	var samples := PackedFloat32Array()
	var noise := RandomNumberGenerator.new()
	noise.seed = 64
	for i in int(rate * 0.35):
		var t := float(i) / rate
		var value := 0.0
		for hit in [0.0, 0.11]:
			if t >= hit:
				var u: float = t - hit
				value += (sin(TAU * 88.0 * u) * 0.8 + noise.randf_range(-1, 1) * 0.35) * exp(-u * 45.0)
		samples.append(value)
	return _to_wav(samples, rate)


func _to_wav(samples: PackedFloat32Array, rate: int) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i] * 0.7, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = bytes
	return stream
