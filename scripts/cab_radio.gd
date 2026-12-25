class_name DKCabRadio
extends Node3D
## Kabindeki radyo. Sol tık istasyon arar: ibre kayar, kısa bir cızırtıdan sonra müzik açılır. Sağ tık kapatır.
## İstasyonlar data/days_config.json train.cab_radio içindedir. Yayın saatle birlikte akar: istasyona dönünce müzik kaldığı yerden değil, ilerlemiş hâlde duyulur.

signal notice(text: String)

const LAYER := DKTrainCar.INSIDE
const FOLDER := "res://assets/audio/radio/"
const TUNING := preload("res://assets/audio/radio/ayar.ogg")
const TUNE_SECONDS := 1.7
const MUSIC_DB := -9.0
const SILENT_DB := -50.0
const DIAL := Vector2(-0.13, 0.13)    ## ibrenin x aralığı
const DIAL_KHZ := Vector2(500, 1600)

var stations: Array = []
var current := -1              ## -1 kapalı
var day := 1

var _music_until := 99
var _music := AudioStreamPlayer3D.new()
var _static := AudioStreamPlayer3D.new()
var _needle: Node3D
var _knob: Node3D
var _light: MeshInstance3D
var _tween: Tween
var _on_air := 0.0             ## yayının başından beri geçen saniye
var _fade_in := 0.0            ## sonraki kısa parazite kalan saniye


func setup(data: DKDataLoader, at: Vector3) -> void:
	position = at
	var config: Dictionary = data.days_config["train"]["cab_radio"]
	stations = config["stations"]
	_music_until = int(config["music_until_day"])
	_build()
	for player in [_music, _static]:
		player.unit_size = 1.6
		player.max_distance = 14.0
		player.position.z = 0.12
		add_child(player)
	_static.stream = TUNING
	_static.volume_db = -12.0


func _process(delta: float) -> void:
	_on_air += delta
	if current < 0 or is_tuning() or not _music.playing:
		return
	# Müzik sürerken arada bir yayın kısa süreliğine zayıflar
	_fade_in -= delta
	if _fade_in <= 0.0:
		_fade_in = randf_range(25.0, 60.0)
		var dip := create_tween()
		dip.tween_property(_music, "volume_db", MUSIC_DB - 9.0, 0.35)
		dip.tween_property(_music, "volume_db", MUSIC_DB, 0.7)


func is_tuning() -> bool:
	return _tween != null and _tween.is_running()


func is_playing() -> bool:
	return _music.playing


func has_music() -> bool:
	return day <= _music_until


func prompt() -> String:
	if current < 0:
		return "Radyo: aç"
	var name_text := tr("Radyo · %d kHz") % int(stations[current]["khz"])
	if not is_tuning():
		name_text = "%s, %s" % [stations[current]["name"], stations[current]["title"]] if has_music() else tr("Radyo · yayın yok")
	return tr("%s · Sol tık: istasyon ara · Sağ tık: kapat") % name_text


func use(steps: int) -> void:
	if steps > 0:
		tune((current + 1) % stations.size())
	else:
		switch_off()


func tune(index: int) -> void:
	current = index
	_light.visible = true
	_music.stop()
	_static.play()
	if _tween != null:
		_tween.kill()
	var station: Dictionary = stations[index]
	var goal := remap(float(station["khz"]), DIAL_KHZ.x, DIAL_KHZ.y, DIAL.x, DIAL.y)
	_tween = create_tween()
	# İbre hedefi biraz geçip geri gelir
	_tween.tween_property(_needle, "position:x", goal + 0.02, TUNE_SECONDS * 0.65).set_trans(Tween.TRANS_SINE)
	_tween.parallel().tween_property(_knob, "rotation:z", -goal * 40.0, TUNE_SECONDS * 0.65).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(_needle, "position:x", goal, TUNE_SECONDS * 0.35)
	if not has_music():
		_tween.tween_callback(func() -> void: notice.emit("Yalnızca cızırtı. Müzik yayını yok."))
		return
	_tween.tween_callback(func() -> void:
		var stream: AudioStreamOggVorbis = load(FOLDER + station["track"])
		stream.loop = true
		_music.stream = stream
		_music.volume_db = -30.0
		_music.play(fmod(_on_air + index * 31.0, stream.get_length()))
		_fade_in = randf_range(25.0, 60.0)
		notice.emit("%s · %s" % [station["name"], station["title"]]))
	_tween.tween_property(_music, "volume_db", MUSIC_DB, 1.4)


func switch_off() -> void:
	if current < 0:
		return
	current = -1
	if _tween != null:
		_tween.kill()
	_music.stop()
	_static.stop()
	_light.visible = false


func _build() -> void:
	var box := DKGreybox.new(self, LAYER)
	var wood := DKGreybox.paint(Color(0.3, 0.17, 0.1), 0.06, 0.012)
	var brass := DKGreybox.paint(DKTrainCar.BRASS, 0.03, 0.01)
	var cloth := DKGreybox.paint(Color(0.5, 0.42, 0.28), 0.14, 0.006)
	var dark := DKGreybox.paint(DKTrainCar.DARK)
	box.box("radio", wood, Vector3(0, 0.105, 0), Vector3(0.46, 0.21, 0.18), false)
	box.box("radio", brass, Vector3(0, 0.004, 0.0), Vector3(0.47, 0.012, 0.19), false)
	box.box("radio", cloth, Vector3(-0.08, 0.065, 0.091), Vector3(0.27, 0.085, 0.004), false)
	for i in 4:
		box.box("radio", brass, Vector3(-0.08, 0.035 + i * 0.02, 0.0935), Vector3(0.27, 0.004, 0.003), false)
	box.box("radio", dark, Vector3(0, 0.158, 0.091), Vector3(0.4, 0.062, 0.004), false)
	for i in 11:
		var tall := 0.022 if i % 5 == 0 else 0.012
		box.box("scale", DKGreybox.glow(Color(0.72, 0.62, 0.42)), Vector3(lerpf(DIAL.x, DIAL.y, i / 10.0), 0.142 + tall * 0.5, 0.0945), Vector3(0.003, tall, 0.001), false)
	box.finish()
	_light = MeshInstance3D.new()
	var glass := BoxMesh.new()
	glass.size = Vector3(0.38, 0.046, 0.002)
	_light.mesh = glass
	_light.material_override = DKGreybox.glow(Color(0.78, 0.42, 0.12))
	_light.layers = LAYER
	_light.position = Vector3(0, 0.158, 0.093)
	_light.visible = false
	add_child(_light)
	_needle = Node3D.new()
	_needle.position = Vector3(DIAL.x, 0.158, 0.096)
	add_child(_needle)
	var pin := DKGreybox.new(_needle, LAYER)
	pin.box("pin", DKGreybox.glow(Color(0.7, 0.1, 0.07)), Vector3.ZERO, Vector3(0.005, 0.044, 0.002), false)
	pin.finish()
	_knob = Node3D.new()
	_knob.position = Vector3(0.15, 0.065, 0.1)
	add_child(_knob)
	var turning := DKHandItems.cylinder(0.03, 0.033, 0.026, brass, LAYER, 12)
	turning.rotation.x = PI * 0.5
	_knob.add_child(turning)
	var mark := DKGreybox.new(_knob, LAYER)
	mark.box("mark", dark, Vector3(0, 0.018, 0.014), Vector3(0.005, 0.02, 0.003), false)
	mark.finish()
	var spot := DKInteractable.create(self, Vector3(0, 0.11, 0.02), Vector3(0.46, 0.21, 0.2), prompt)
	spot.used.connect(use)
