class_name DKBoarding
extends Node3D
## Garda biniş: kapının önündeki sıra, masaya gelen yolcu, karar ve kompartımanlara yerleşme.
## Dünya koordinatlarında çalışır, tren garda dururken etkindir.

signal called(passenger: Dictionary, line: String)   ## yolcu kapıya vardı ve konuştu
signal judged(text: String)
signal queue_finished

const DOOR_Z := -5.55
const FLOOR := DKStationBuilder.PLATFORM
const STAND := Vector3(2.92, FLOOR, DOOR_Z)
const LINE_START := Vector3(3.8, FLOOR, DOOR_Z + 1.0)
const EXIT := Vector3(8.0, FLOOR, DOOR_Z + 13.0)
const ORIGIN_CHANCE := 0.3     ## temiz yolcunun da geldiği köyü söyleme olasılığı
const WOMEN_SHARE := 0.45      ## her garda binenlerin en az bu kadarı kadındır
const SEATS_PER_ROOM := 2
const RESTLESS := 0.4          ## yolcunun gardan kalkarken duruş değiştirme olasılığı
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
	"ERR_ORIGIN_CLAIM": "geldiğini söylediği köy karanlıktı, defterinde yazıyor",
	"ERR_ZONE_DATE": "bölge izninin tarihi geçmiş",
	"ERR_CONTRABAND": "bavulunda yasak eşya var",
}

var waiting: Array[Dictionary] = []    ## {"passenger", "figure"}
var aboard: Array[Dictionary] = []     ## {"passenger", "figure", "seat"}
var current: Dictionary = {}
var inspection := DKInspection.new()

var _stepping_in: Array[Dictionary] = []   ## onaylandı, henüz oturmadı
var _data: DKDataLoader
var _generator: DKPassengerGenerator
var _desk: DKDoorDesk
var _car: DKTrainCar
var log_book: DKLogBook               ## karanlık köy kayıtları yolcunun yalanını kurar
var dark_settlements: Array = []
var _visited := ""                     ## sırası kurulmuş gar
var _open := false


func setup(data: DKDataLoader, desk: DKDoorDesk, car: DKTrainCar) -> void:
	_data = data
	_generator = DKPassengerGenerator.new(data)
	_desk = desk
	_car = car
	_desk.decided.connect(_on_decided)


func clear() -> void:
	for child in get_children():
		child.queue_free()
	waiting.clear()
	_stepping_in.clear()
	aboard.clear()
	current = {}
	_visited = ""


## Kayda giren hâl: sıradakiler, kompartımanlardakiler ve sırası kurulmuş gar.
func state() -> Dictionary:
	var riders := aboard.map(func(e: Dictionary) -> Dictionary: return {"passenger": e["passenger"], "seat": e["seat"], "pose": e["pose"]})
	for entry in _stepping_in:
		riders.append({"passenger": entry["passenger"], "seat": -1, "pose": ""})
	var line := waiting.map(func(e: Dictionary) -> Dictionary: return e["passenger"])
	if not current.is_empty():
		line.push_front(current["passenger"])
	return {"aboard": riders, "waiting": line, "visited": _visited, "count": _generator._id_counter}


func restore(saved: Dictionary) -> void:
	clear()
	_visited = saved["visited"]
	_generator._id_counter = saved["count"]
	for rider in saved["aboard"]:
		_take_seat(rider["passenger"], rider["seat"], rider["pose"])
	for i in saved["waiting"].size():
		var passenger: Dictionary = saved["waiting"][i]
		waiting.append({"passenger": passenger, "figure": _figure(passenger, LINE_START + Vector3(0, 0, i * 0.85))})
	_close_ranks()


## Biniş kapısı bir garda ilk kez açıldı: inecekler iner, binecekler sıraya girer. İnen sayısını döndürür.
func open_doors(code: String, day: int, next_calls: Array) -> int:
	if _visited == code:
		return 0
	_visited = code
	var left := 0
	for entry in aboard.duplicate():
		if entry["passenger"]["exit_station"] == code:
			aboard.erase(entry)
			entry["figure"].queue_free()
			var walker := _figure(entry["passenger"], STAND + Vector3(0, 0, left * -0.7))
			walker.arrived.connect(walker.queue_free)
			walker.go_to([STAND + Vector3(1.6, 0, -1.5 - left), Vector3(8.0, FLOOR, DOOR_Z - 9.0 - left)])
			left += 1
	if next_calls.is_empty():
		return left
	for passenger in _passengers_for(code, day, next_calls):
		inspection.prepare(passenger, day)
		var figure := _figure(passenger, Vector3(randf_range(6.0, 8.0), FLOOR, DOOR_Z + randf_range(5.0, 14.0)))
		waiting.append({"passenger": passenger, "figure": figure})
	_close_ranks()
	return left


## Tren gardan ayrıldı: peronda kalanlar silinir, onaylanıp kapıya yürüyenler yerine oturur.
func depart() -> void:
	waiting.clear()
	for entry in _stepping_in.duplicate():
		_seat(entry)
	# Her kalkışta bazıları duruş değiştirir
	for entry in aboard:
		if randf() < RESTLESS:
			_settle(entry)
	var seated := aboard.map(func(e: Dictionary) -> DKFigure: return e["figure"])
	for child in get_children():
		if not seated.has(child):
			child.queue_free()


func open_desk() -> void:
	_open = true
	if current.is_empty():
		_call_next()


## Masada belge varken kapatılamaz.
func can_close() -> bool:
	return not _desk.has_documents()


func close_desk() -> void:
	_open = false
	if not current.is_empty():
		waiting.push_front(current)
		current = {}
		_close_ranks()


func _passengers_for(code: String, day: int, next_calls: Array) -> Array:
	var out: Array = []
	for passenger in _data.get_story_day(day).get("passengers", []):
		if passenger["board_station"] == code:
			out.append(passenger)
	var week := _data.get_week_for_day(day)
	var limits: Array = week["passengers_per_day"]
	# Günün yolcuları biniş yapılan iki gara bölünür, ilk garda bir kişi fazla olabilir
	var count := ceili(float(limits[1]) / 2.0) if next_calls.size() > 1 else floori(float(limits[1]) / 2.0)
	if week.has("boarding_split"):
		count = int(week["boarding_split"][0 if next_calls.size() > 1 else 1])
	count = mini(maxi(count, 1), _car.seat_count() - aboard.size())
	var women := out.filter(func(p: Dictionary) -> bool: return DKFigure.is_woman(p["visuals"])).size()
	while out.size() < count:
		var known: Array = log_book.dark_places() if log_book != null else []
		var passenger := _generator.generate_passenger(day, code, next_calls[randi() % next_calls.size()], {"dark_settlements": known}.merged(
			{"sex": "female"} if women < roundi(count * WOMEN_SHARE) else {}))
		women += 1 if DKFigure.is_woman(passenger["visuals"]) else 0
		# Köy adı yalnızca yalanda geçmesin: ışığı yanan bir köyden gelenler de söyler
		if passenger["claimed_origin"] == "" and not known.is_empty() and randf() < ORIGIN_CHANCE:
			var lit: Array = _data.route_map["trackside_settlements"].filter(func(s: Dictionary) -> bool: return not dark_settlements.has(s["name"]))
			passenger["claimed_origin"] = lit[randi() % lit.size()]["name"]
		out.append(passenger)
	return out


func _call_next() -> void:
	if not _open or not current.is_empty():
		return
	if waiting.is_empty():
		queue_finished.emit()
		return
	current = waiting.pop_front()
	_desk.present_passenger(current["passenger"])
	var figure: DKFigure = current["figure"]
	var entry := current
	figure.arrived.connect(func() -> void: _on_arrived(entry), CONNECT_ONE_SHOT)
	figure.go_to([STAND])
	_close_ranks()


func _on_arrived(entry: Dictionary) -> void:
	if current != entry or not _open:
		return
	var figure: DKFigure = entry["figure"]
	create_tween().tween_property(figure, "rotation:y", wrapf(-PI * 0.5, figure.rotation.y - PI, figure.rotation.y + PI), 0.2)
	_desk.drop_documents()
	var passenger: Dictionary = entry["passenger"]
	var line: String = passenger.get("dialogue", {}).get("platform_ask_destination", "")
	if line == "":
		line = "%s, lütfen." % passenger.get("spoken_destination", passenger["exit_station"])
	if passenger.get("claimed_origin", "") != "":
		line += " %s köyünden kızakla geldim." % passenger["claimed_origin"]
	called.emit(passenger, line)


func _on_decided(passenger: Dictionary, decision: String) -> void:
	if current.is_empty():
		return
	var entry := current
	current = {}
	var approved := decision == "approve"
	var problem := ""
	for error in passenger.get("errors", []):
		problem = ERROR_NAMES.get(error["error_id"], str(error["error_id"]))
	judged.emit("%s: %s" % [tr("Doğru karar") if approved == (problem == "") else tr("Yanlış karar"), tr(problem if problem != "" else "belgeleri ve bavulu temizdi")])
	var figure: DKFigure = entry["figure"]
	if approved:
		# Vagonun yanından geçip gözden kaybolur, kompartımanında belirir
		_stepping_in.append(entry)
		figure.arrived.connect(func() -> void: _seat(entry), CONNECT_ONE_SHOT)
		figure.go_to([Vector3(2.45, FLOOR, DOOR_Z + 2.4)])
	else:
		figure.arrived.connect(figure.queue_free, CONNECT_ONE_SHOT)
		figure.go_to([STAND + Vector3(1.9, 0, -1.2), EXIT])
	await get_tree().create_timer(0.9, false).timeout
	_call_next()


func _seat(entry: Dictionary) -> void:
	if not _stepping_in.has(entry):
		return
	_stepping_in.erase(entry)
	entry["figure"].queue_free()
	_take_seat(entry["passenger"])


## seat -1 ise ilk boş yer, pose "" ise rastgele bir duruş seçilir.
func _take_seat(passenger: Dictionary, seat := -1, pose := "") -> void:
	var taken := aboard.map(func(e: Dictionary) -> int: return e["seat"])
	if seat < 0:
		seat = 0
		while taken.has(seat):
			seat += 1
	var settled := {"passenger": passenger, "figure": null, "seat": seat, "pose": ""}
	aboard.append(settled)
	_settle(settled, pose)


## Yolcu kompartımanında bir duruş seçer: oturur, okur, yatar ya da pencereden bakar.
func _settle(entry: Dictionary, pose := "") -> void:
	if entry["figure"] != null:
		entry["figure"].queue_free()
	if pose == "":
		pose = _poses_for(entry).pick_random()
	var figure := DKFigure.create(DKFigure.passenger_look(entry["passenger"]["visuals"]), pose, DKTrainCar.INSIDE)
	figure.transform = _car.seat_transform(entry["seat"], pose)
	add_child(figure)
	entry["figure"] = figure
	entry["pose"] = pose


## İki yolcu aynı ranzanın kenarını paylaşır: biri orada oturuyorken öteki alt ranzaya yatamaz, biri yatıyorken öteki oraya oturamaz.
func _poses_for(entry: Dictionary) -> Array:
	var seat: int = entry["seat"]
	var upper := seat >= DKTrainCar.COMPARTMENTS
	var other := ""
	for neighbour in aboard:
		if neighbour != entry and neighbour["seat"] % DKTrainCar.COMPARTMENTS == seat % DKTrainCar.COMPARTMENTS:
			other = neighbour["pose"]
	var poses := ["sit", "read", "lie", "window"]
	if other == "window":
		poses.erase("window")
	if upper and other == "lie":
		return ["lie", "window"]
	if not upper and other in ["sit", "read"]:
		poses.erase("lie")
	return poses


func _close_ranks() -> void:
	for i in waiting.size():
		var figure: DKFigure = waiting[i]["figure"]
		figure.go_to([LINE_START + Vector3(0.12 * (i % 2), 0, i * 0.85), LINE_START + Vector3(0.1 * (i % 2), 0, i * 0.85 - 0.1)])


func _figure(passenger: Dictionary, at: Vector3) -> DKFigure:
	var look := DKFigure.passenger_look(passenger["visuals"])
	if not passenger.get("bag", {}).get("items", []).is_empty():
		look["bag"] = DKFigure.LUGGAGE[absi(hash(passenger["id"])) % DKFigure.LUGGAGE.size()]
	var figure := DKFigure.create(look)
	figure.position = at
	figure.speed = 1.6
	add_child(figure)
	return figure
