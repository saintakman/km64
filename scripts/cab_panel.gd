class_name DKCabPanel
extends Node3D
## Tuşların yüzü: konsolun ön eğiminde, dört işlik gruplar hâlinde tek sıra. Her tuşun üstünde simgesi, altında adı vardır; açık olanın simgesi yanar.
## Şalterler iner kalkar, düğmeler basılır. Trende ne yaptıklarını DKTrainSystems yürütür.

signal changed(id: String, on: bool)

const LAYER := DKTrainCar.INSIDE
const COLUMN := 0.098                ## yan yana iki tuşun arası
const GAP := 0.031                   ## gruplar arasındaki ek boşluk
const LAMP_ON := {"amber": Color(1.0, 0.66, 0.22), "white": Color(0.97, 0.94, 0.78), "blue": Color(0.5, 0.74, 1.0)}
const ICONS := preload("res://assets/train/simgeler.png")
## [grubun adı, [ad, kısa yazı, simge, lamba rengi, şalter mi, başta açık mı]…]. simge: assets/train/simgeler.png içindeki sıra.
const GROUPS := [
	["IŞIK", [["Ön far", "ÖN FAR", 0, "white", true, true], ["Vagon ışıkları", "VAGON", 1, "white", true, true], ["Lamba sınaması", "SINAMA", 2, "white", false, false]]],
	["CAM · HAVA", [["Silecek", "SİLECEK", 3, "white", false, false], ["Cam ısıtma", "ISITMA", 4, "amber", true, true], ["Kabin havalandırması", "VANTİLATÖR", 5, "amber", true, false]]],
	["FREN · RAY", [["Kompresör", "KOMPRESÖR", 6, "blue", true, true], ["Kum püskürtme", "KUM", 7, "amber", false, false], ["Kar küreyici", "KÜREYİCİ", 8, "amber", true, false]]],
	["KAPI · MERKEZ", [["Kapı kilidi", "KİLİT", 9, "blue", false, false], ["Zil sınaması", "ZİL", 10, "amber", false, false], ["Merkez çağrısı", "MERKEZ", 11, "blue", false, false]]]]

const MOMENTARY := ["Kum püskürtme", "Zil sınaması", "Lamba sınaması", "Merkez çağrısı"]   ## işi bitince kendiliğinden söner

var states := {}               ## ad -> açık mı

var _lamps := {}
var _moving := {}
var _voice := AudioStreamPlayer3D.new()
var _click := DKPlaceholderSounds.button()


func setup() -> void:
	var middle := (DKCabConsole.UNIT.x + DKCabConsole.UNIT.y) * 0.5
	position = Vector3(middle, DKCabConsole.DESK + 0.008, DKCabConsole.KEYS_FROM)
	_voice.volume_db = -10.0
	_voice.stream = _click
	add_child(_voice)
	# Yüzün kökü ortasındadır: -Z arkaya, göstergelere doğru
	var body := Node3D.new()
	body.rotation.x = DKCabConsole.KEYS_TILT
	add_child(body)
	var deep := DKCabConsole.KEYS_DEPTH
	var across := DKCabConsole.UNIT.y - DKCabConsole.UNIT.x
	var box := DKGreybox.new(body, LAYER)
	var steel := DKGreybox.paint(Color(0.36, 0.39, 0.38), 0.07, 0.012)
	var trim := DKGreybox.paint(DKTrainCar.BRASS, 0.03, 0.01)
	var inset := DKGreybox.paint(Color(0.17, 0.19, 0.19), 0.05, 0.012)
	box.box("panel", trim, Vector3(0, 0.0005, -deep * 0.5), Vector3(across - 0.036, 0.005, deep - 0.012), false)
	box.box("panel", steel, Vector3(0, 0.0015, -deep * 0.5), Vector3(across - 0.046, 0.006, deep - 0.022), false)
	var step := COLUMN * 3.0 + GAP
	for g in GROUPS.size():
		var x := (g - (GROUPS.size() - 1) * 0.5) * step
		# Her grubun kendi koyu yatağı ve başlığı var: hangi tuş ne işe yarar, uzaktan ayrılır
		box.box("panel", inset, Vector3(x, 0.0035, -deep * 0.5), Vector3(COLUMN * 3.0 + 0.004, 0.005, deep - 0.05), false)
		_words(body, GROUPS[g][0], Vector3(x, 0.0066, -deep + 0.043), 0.0165, Color(0.95, 0.79, 0.45))
		box.box("panel", trim, Vector3(x, 0.0065, -deep + 0.06), Vector3(COLUMN * 3.0 - 0.03, 0.002, 0.0022), false)
		for i in 3:
			_control(body, GROUPS[g][1][i], Vector3(x + (i - 1) * COLUMN, 0.006, -deep * 0.5))
	box.finish()


func _words(body: Node3D, text: String, at: Vector3, height: float, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.font = DKType.SIGN
	label.font_size = 64
	label.outline_size = 0
	label.pixel_size = height / 64.0
	label.modulate = color
	label.position = at
	label.rotation.x = -PI * 0.5
	label.layers = LAYER
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	body.add_child(label)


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


func _control(body: Node3D, key: Array, at: Vector3) -> void:
	var id: String = key[0]
	var is_switch: bool = key[4]
	states[id] = key[5]
	# Simge penceresi: sönükken koyu camda açık renk, yanınca aydınlık camda koyu
	var window := at + Vector3(0, 0.002, -0.052)
	_icon(body, key[2], window, Color(0.86, 0.82, 0.7), Color(0.1, 0.11, 0.12))
	var lit := Node3D.new()
	body.add_child(lit)
	_icon(lit, key[2], window + Vector3(0, 0.0018, 0), Color(0.12, 0.09, 0.06), LAMP_ON[key[3]])
	_lamps[id] = lit
	_words(body, key[1], at + Vector3(0, 0.0012, 0.098), 0.0128, Color(0.93, 0.9, 0.8))
	var part := Node3D.new()
	part.position = at + Vector3(0, 0, 0.034)
	body.add_child(part)
	var box := DKGreybox.new(part, LAYER)
	var fixed := DKGreybox.new(body, LAYER)
	var trim := DKGreybox.paint(DKTrainCar.BRASS, 0.03, 0.01)
	if is_switch:
		fixed.box("seat", trim, part.position + Vector3(0, 0.002, 0), Vector3(0.036, 0.004, 0.046), false)
		box.box("lever", DKGreybox.paint(Color(0.74, 0.74, 0.72), 0.03, 0.01), Vector3(0, 0.017, 0), Vector3(0.011, 0.034, 0.011), false)
		box.box("lever", DKGreybox.paint(DKTrainCar.DARK), Vector3(0, 0.04, 0), Vector3(0.02, 0.018, 0.018), false)
	else:
		var cap: Color = {"amber": Color(0.74, 0.5, 0.18), "white": Color(0.78, 0.75, 0.66), "blue": Color(0.26, 0.37, 0.5)}[key[3]]
		fixed.box("seat", trim, part.position + Vector3(0, 0.002, 0), Vector3(0.056, 0.004, 0.05), false)
		box.box("cap", DKGreybox.paint(cap, 0.03, 0.01), Vector3(0, 0.011, 0), Vector3(0.046, 0.02, 0.04), false)
		box.box("cap", DKGreybox.paint(cap.lightened(0.12), 0.03, 0.01), Vector3(0, 0.0215, 0), Vector3(0.036, 0.003, 0.03), false)
	box.finish()
	fixed.finish()
	_moving[id] = {"node": part, "switch": is_switch}
	_show(id, false)
	var spot := DKInteractable.create(body, at + Vector3(0, 0.02, 0.0), Vector3(COLUMN - 0.004, 0.05, 0.2), func() -> String:
		if MOMENTARY.has(id):
			return tr("%s: bas") % tr(id)
		return "%s: %s" % [tr(id), tr("açık") if states[id] else tr("kapalı")])
	spot.used.connect(func(_steps: int) -> void: press(id))


func _icon(parent: Node3D, index: int, at: Vector3, ink: Color, glass: Color) -> void:
	var plate := MeshInstance3D.new()
	var back := PlaneMesh.new()
	back.size = Vector2(0.056, 0.056)
	plate.mesh = back
	plate.material_override = DKGreybox.glow(glass)
	plate.position = at
	var sign_plate := MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(0.046, 0.046)
	sign_plate.mesh = quad
	sign_plate.position = at + Vector3(0, 0.0009, 0)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.alpha_scissor_threshold = 0.4
	material.albedo_texture = ICONS
	material.albedo_color = ink
	material.uv1_scale = Vector3(0.25, 1.0 / 3.0, 1)
	material.uv1_offset = Vector3(index % 4 * 0.25, index / 4 / 3.0, 0)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	sign_plate.material_override = material
	for piece in [plate, sign_plate]:
		piece.layers = LAYER
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(piece)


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
