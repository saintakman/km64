class_name DKCabPanel
extends Node3D
## Tuşlu konsol: batı duvarı ile hız kolu arasındaki boşluğun tam ortasında durur. Düğmeler basılır, şalterler iner kalkar, lambaları yanar; trende ne yaptıklarını DKTrainSystems yürütür.

signal changed(id: String, on: bool)

const LAYER := DKTrainCar.INSIDE
const PLACE := Vector3(-0.58, 0.9, -8.03)
const TILT := 0.3
const COLUMN := 0.115
const LAMP_ON := {"amber": Color(1.0, 0.62, 0.18), "white": Color(0.95, 0.92, 0.75), "blue": Color(0.45, 0.68, 0.95)}
## Üst sıra şalter, alt sıra düğme.
const SWITCHES := [
	["Ön far", "white", true], ["Kabin havalandırması", "amber", false], ["Cam ısıtma", "amber", true],
	["Vagon ışıkları", "white", true], ["Kompresör", "blue", true], ["Kar küreyici", "amber", false]]
const BUTTONS := [
	["Silecek", "white"], ["Kum püskürtme", "amber"], ["Kapı kilidi", "blue"],
	["Zil sınaması", "amber"], ["Lamba sınaması", "white"], ["Merkez çağrısı", "blue"]]

const MOMENTARY := ["Kum püskürtme", "Zil sınaması", "Lamba sınaması", "Merkez çağrısı"]   ## işi bitince kendiliğinden söner

var states := {}               ## ad -> açık mı

var _lamps := {}
var _moving := {}
var _voice := AudioStreamPlayer3D.new()
var _click := DKPlaceholderSounds.button()


func setup(at: Vector3) -> void:
	position = at
	_voice.volume_db = -10.0
	_voice.stream = _click
	add_child(_voice)
	var body := Node3D.new()
	body.rotation.x = TILT
	body.position.y = 0.075
	add_child(body)
	var box := DKGreybox.new(body, LAYER)
	var steel := DKGreybox.paint(Color(0.36, 0.37, 0.38), 0.07, 0.012)
	var trim := DKGreybox.paint(DKTrainCar.BRASS, 0.03, 0.01)
	box.box("panel", steel, Vector3(0, -0.03, 0), Vector3(0.76, 0.06, 0.3), false)
	box.box("panel", trim, Vector3(0, 0.002, -0.147), Vector3(0.76, 0.008, 0.008), false)
	box.box("panel", trim, Vector3(0, 0.002, 0.147), Vector3(0.76, 0.008, 0.008), false)
	box.box("panel", DKGreybox.paint(Color(0.2, 0.2, 0.21)), Vector3(0, 0.002, 0.012), Vector3(0.72, 0.004, 0.006), false)
	for x in [-0.36, 0.36]:
		for z in [-0.13, 0.13]:
			box.box("panel", trim, Vector3(x, 0.003, z), Vector3(0.014, 0.008, 0.014), false)
	box.finish()
	var foot := DKGreybox.new(self, LAYER)
	foot.box("foot", DKGreybox.paint(DKTrainCar.DARK), Vector3(0, 0.02, -0.02), Vector3(0.72, 0.04, 0.24), false)
	foot.finish()
	for i in SWITCHES.size():
		_control(body, SWITCHES[i][0], SWITCHES[i][1], Vector3((i - 2.5) * COLUMN, 0, -0.075), true, SWITCHES[i][2])
	for i in BUTTONS.size():
		_control(body, BUTTONS[i][0], BUTTONS[i][1], Vector3((i - 2.5) * COLUMN, 0, 0.075), false, false)


func press(id: String) -> void:
	_voice.pitch_scale = randf_range(0.94, 1.08)
	_voice.play()
	if MOMENTARY.has(id) and states[id]:
		return
	set_state(id, not states[id])


func set_state(id: String, on: bool) -> void:
	states[id] = on
	_show(id, true)
	changed.emit(id, on)


## Anlık tuş: işi bitince lambası söner.
func release(id: String, seconds: float) -> void:
	if seconds > 0.0:
		await get_tree().create_timer(seconds, false).timeout
	if states[id]:
		set_state(id, false)


## Bütün lambalar kısa süre yanar; yanmayan varsa ampulü ölmüştür.
func test_lamps(seconds: float) -> void:
	for id in _lamps:
		_lamps[id].visible = true
	await get_tree().create_timer(seconds, false).timeout
	for id in _lamps:
		_lamps[id].visible = states[id]


func _control(body: Node3D, id: String, color: String, at: Vector3, is_switch: bool, on: bool) -> void:
	states[id] = on
	var lamp := DKHandItems.cylinder(0.009, 0.011, 0.01, DKGreybox.paint(DKTrainCar.DARK), LAYER, 8)
	lamp.position = at + Vector3(0, 0.005, -0.048)
	body.add_child(lamp)
	var bulb := DKHandItems.cylinder(0.008, 0.008, 0.004, DKGreybox.glow(LAMP_ON[color]), LAYER, 8)
	bulb.position = lamp.position + Vector3(0, 0.006, 0)
	body.add_child(bulb)
	_lamps[id] = bulb
	var part := Node3D.new()
	part.position = at
	body.add_child(part)
	var box := DKGreybox.new(part, LAYER)
	if is_switch:
		box.box("lever", DKGreybox.paint(Color(0.7, 0.7, 0.68), 0.03, 0.01), Vector3(0, 0.02, 0), Vector3(0.011, 0.04, 0.011), false)
		box.box("lever", DKGreybox.paint(DKTrainCar.DARK), Vector3(0, 0.042, 0), Vector3(0.017, 0.014, 0.017), false)
	else:
		var cap: Color = {"amber": Color(0.72, 0.5, 0.2), "white": Color(0.74, 0.71, 0.62), "blue": Color(0.24, 0.3, 0.38)}[color]
		box.box("cap", DKGreybox.paint(cap, 0.03, 0.01), Vector3(0, 0.009, 0), Vector3(0.05, 0.022, 0.044), false)
	box.finish()
	_moving[id] = {"node": part, "switch": is_switch}
	_show(id, false)
	var spot := DKInteractable.create(body, at + Vector3(0, 0.02, -0.01), Vector3(COLUMN - 0.01, 0.06, 0.12), func() -> String:
		if MOMENTARY.has(id):
			return tr("%s: bas") % tr(id)
		return "%s: %s" % [tr(id), tr("açık") if states[id] else tr("kapalı")])
	spot.used.connect(func(_steps: int) -> void: press(id))


func _show(id: String, animate: bool) -> void:
	_lamps[id].visible = states[id]
	var part: Node3D = _moving[id]["node"]
	if _moving[id]["switch"]:
		var lean := -0.5 if states[id] else 0.5
		if animate:
			create_tween().tween_property(part, "rotation:x", lean, 0.08)
		else:
			part.rotation.x = lean
	elif animate:
		var tween := create_tween()
		tween.tween_property(part, "position:y", -0.009, 0.05)
		tween.tween_property(part, "position:y", 0.0, 0.1)
