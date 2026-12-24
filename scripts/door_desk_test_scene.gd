extends Node3D
## Kapı masası deneme sahnesi. F2 tren sahnesine geçer. Peron ve yolcu geçici kutulardır, oyunun kendi sahneleri gelince kalkar.
## Sırayla Brodek (Gün 1), Nadia (Gün 2), sonra üreticiden yolcular gelir.

const STAND := Vector3(0.0, -1.5, -1.15)
const QUEUE_SIDE := Vector3(-2.2, -1.5, -1.7)
const TRAIN_SIDE := Vector3(1.6, -1.5, -0.7)
const COATS := {
	"olive": "#4A5240", "navy": "#334155", "ochre": "#7A6034", "beige": "#8C7B60", "brown": "#5E4637",
	"black": "#232528", "charcoal": "#3A3C40", "burgundy": "#5A2A2E", "rust": "#7A432A", "leather": "#4A3424",
}
const ERROR_NAMES := {
	"ERR_DATE_EXPIRED": "fişin tarihi geçmiş",
	"ERR_NAME_TYPO": "fişteki ad belgeyle uyuşmuyor",
	"ERR_WRONG_TRAIN": "fiş başka sefere kesilmiş",
	"ERR_PASS_EXPIRED": "sevk kâğıdının süresi dolmuş",
	"ERR_PLANT_MISMATCH": "tesis kodu varış yeriyle uyuşmuyor",
	"ERR_PHOTO_MISMATCH": "fotoğraf yolcuya ait değil",
	"ERR_VERBAL_DESTINATION": "söylediği yer fişteki varışla uyuşmuyor",
	"ERR_OBSOLETE_FORM": "belgenin formu artık geçersiz",
	"ERR_FOREIGN_STATION": "izinli istasyon varışla uyuşmuyor",
	"ERR_ZONE_DATE": "bölge izninin tarihi geçmiş",
}
const REFUSALS := {
	"only_slip": "Karar damgası yalnızca Yol Fişine basılır.",
	"front_only": "Damga fişin ön yüzüne basılır.",
	"already_stamped": "Bu fiş zaten damgalı.",
	"not_stamped": "Önce Yol Fişini damgala.",
}
## Üretici yolcularının günleri: yabancı, sevk kâğıdı, form değişimi ve bölge izni görülsün diye
const GENERATED := [[4, "SEVRAK-6"], [9, "SEVRAK-6"], [13, "SEVRAK-6"], [17, "SEVRAK-6"], [23, "KRASNA-7"], [28, "SEKTOR-9"]]

var data: DKDataLoader
var generator: DKPassengerGenerator
var passenger: Dictionary = {}
var day := 1

var _index := -1
var _busy := false
var _figure: Node3D

@onready var desk: DKDoorDesk = $DoorDesk
@onready var _day_label: Label = $Hud/Day
@onready var _speech: Label = $Hud/Speech
@onready var _result: Label = $Hud/Result


func _ready() -> void:
	data = get_node_or_null("/root/DataLoader")
	generator = DKPassengerGenerator.new(data)
	desk.decided.connect(_on_decided)
	desk.documents_dropped.connect(func(_p: Dictionary) -> void:
		_speech.text = _spoken_line()
		_result.text = "")
	desk.action_refused.connect(func(reason: String) -> void: _result.text = REFUSALS[reason])
	next_passenger()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and event.physical_keycode == KEY_F2:
		get_tree().change_scene_to_file("res://scenes/TrainTest.tscn")


func next_passenger() -> void:
	_index += 1
	if _index < 2:
		day = _index + 1
		passenger = data.get_story_day(day)["passengers"][0]
	else:
		var pick: Array = GENERATED[(_index - 2) % GENERATED.size()]
		day = pick[0]
		passenger = generator.generate_passenger(day, "TEMRA-2", pick[1], {"force_foreign": day in [9, 17]})
	_day_label.text = "Gün %d · %s" % [day, DKCampaignCalendar.date_for_day(data.days_config, day)]
	_speech.text = ""
	desk.present_passenger(passenger)
	_figure = _build_figure(passenger["visuals"])
	_figure.position = QUEUE_SIDE
	add_child(_figure)
	var tween := create_tween()
	tween.tween_property(_figure, "position", STAND, 0.9).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(desk.drop_documents)


func _spoken_line() -> String:
	var line: String = passenger.get("dialogue", {}).get("platform_ask_destination", "")
	return line if line != "" else "%s, lütfen." % passenger.get("spoken_destination", passenger["exit_station"])


func _on_decided(_passenger: Dictionary, decision: String) -> void:
	if _busy:
		return
	_busy = true
	var approved := decision == "approve"
	var problem := ""
	for error in passenger.get("errors", []):
		problem = ERROR_NAMES.get(error["error_id"], str(error["error_id"]))
	var correct := approved == (problem == "")
	_result.text = "%s karar: %s" % ["Doğru" if correct else "Yanlış", problem if problem != "" else "belgeleri temizdi"]
	_speech.text = ""
	await get_tree().create_timer(0.5).timeout
	var tween := create_tween()
	tween.tween_property(_figure, "position", TRAIN_SIDE if approved else QUEUE_SIDE, 0.9).set_trans(Tween.TRANS_SINE)
	await tween.finished
	_figure.queue_free()
	_busy = false
	next_passenger()


func _build_figure(visuals: Dictionary) -> Node3D:
	var figure := Node3D.new()
	var coat := Color("#64696C")
	for key in COATS:
		if str(visuals.get("coat", "")).contains(key):
			coat = Color(COATS[key])
	var skin := Color(0.72, 0.58, 0.47)
	var dark := Color(0.16, 0.15, 0.17)
	var half: float = {"head_broad": 0.105, "head_gaunt": 0.075, "head_angular": 0.085}.get(str(visuals.get("head_type", "")), 0.092)
	_box(figure, Vector3(0.44, 0.75, 0.26), Vector3(0, 1.02, 0), coat)
	_box(figure, Vector3(0.36, 0.7, 0.22), Vector3(0, 0.35, 0), dark)
	_box(figure, Vector3(0.12, 0.6, 0.14), Vector3(-0.29, 1.07, 0.02), coat.darkened(0.15))
	_box(figure, Vector3(0.12, 0.6, 0.14), Vector3(0.29, 1.07, 0.02), coat.darkened(0.15))
	_box(figure, Vector3(half * 2, 0.23, 0.19), Vector3(0, 1.54, 0), skin)
	_box(figure, Vector3(0.03, 0.05, 0.03), Vector3(0, 1.53, 0.105), skin.darkened(0.15))
	for x in [-0.04, 0.04]:
		_box(figure, Vector3(0.022, 0.018, 0.01), Vector3(x, 1.565, 0.096), dark)
	var hat := str(visuals.get("hat", ""))
	var hat_color := dark
	if hat.contains("grey"):
		hat_color = Color(0.42, 0.42, 0.44)
	elif hat.contains("blue") or hat.contains("navy"):
		hat_color = Color(0.2, 0.28, 0.42)
	if hat.contains("scarf") or hat.contains("ushanka"):
		_box(figure, Vector3(half * 2 + 0.05, 0.1, 0.24), Vector3(0, 1.67, 0), hat_color)
		for x in [-half - 0.012, half + 0.012]:
			_box(figure, Vector3(0.03, 0.2, 0.18), Vector3(x, 1.55, -0.01), hat_color)
	elif hat.contains("fedora"):
		_box(figure, Vector3(half * 2, 0.11, 0.18), Vector3(0, 1.7, 0), hat_color)
		_box(figure, Vector3(half * 2 + 0.12, 0.02, 0.32), Vector3(0, 1.65, 0), hat_color)
	else:
		_box(figure, Vector3(half * 2 + 0.02, 0.07, 0.22), Vector3(0, 1.675, 0.01), hat_color)
	if str(visuals.get("accessory", "")).contains("scarf"):
		_box(figure, Vector3(0.24, 0.08, 0.25), Vector3(0, 1.41, 0.01), Color(0.42, 0.16, 0.14))
	return figure


func _box(parent: Node3D, box_size: Vector3, at: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = box_size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	parent.add_child(instance)
