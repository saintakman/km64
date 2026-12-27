class_name DKBoarding
extends Node3D
## Garda biniş: kapının önündeki sıra, masaya gelen yolcu, karar ve kompartımanlara yerleşme.
## Dünya koordinatlarında çalışır, tren garda dururken etkindir.

signal called(passenger: Dictionary, line: String)   ## yolcu kapıya vardı ve konuştu
signal judged(text: String)
signal queue_finished
signal spoke(who: String, line: String)              ## karardan sonra yolcu, sıradakiler ya da askerler
signal reported(passenger: Dictionary, item: String) ## yolcu yasak eşyayla askerlere bildirildi

const DOOR_Z := -5.55
const FLOOR := DKStationBuilder.PLATFORM
const STAND := Vector3(2.92, FLOOR, DOOR_Z)
const LINE_START := Vector3(3.8, FLOOR, DOOR_Z + 1.0)
const BESIDE := 2.62           ## vagonun yanından yürünen çizgi: sıranın dışında
const JOINT_Z := 3.2           ## yönetim vagonuyla ilk yataklı vagonun arası
const EXIT := Vector3(8.0, FLOOR, DOOR_Z + 13.0)
const ORIGIN_CHANCE := 0.3     ## temiz yolcunun da geldiği köyü söyleme olasılığı
const WOMEN_SHARE := 0.45      ## her garda binenlerin en az bu kadarı kadındır
const SEATS_PER_ROOM := 2
const CLOSES_DOOR := 0.45      ## yerine geçen yolcunun kompartıman kapısını kapatma olasılığı
const RESTLESS := 0.4          ## yolcunun gardan kalkarken duruş değiştirme olasılığı
const ARREST_FROM := [Vector3(5.6, FLOOR, DOOR_Z - 7.5), Vector3(6.4, FLOOR, DOOR_Z - 8.3)]   ## askerler buradan gelir
const ARREST_BY := [Vector3(3.62, FLOOR, DOOR_Z - 0.62), Vector3(3.7, FLOOR, DOOR_Z + 0.5)]   ## yolcunun iki yanı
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
	"ERR_VOID_CARD": "karnesi bu sabahki genelgeyle geçersiz",
	"ERR_BACK_SYMBOL": "fişin arkasında yasak bir işaret var",
}

var waiting: Array[Dictionary] = []    ## {"passenger", "figure"}
var aboard: Array[Dictionary] = []     ## {"passenger", "figure", "seat"}
var current: Dictionary = {}
var inspection := DKInspection.new()
var arrest: Dictionary = {}            ## askerlerin götürmekte olduğu yolcu

var _stepping_in: Array[Dictionary] = []   ## onaylandı, henüz oturmadı
var _data: DKDataLoader
var _generator: DKPassengerGenerator
var _desk: DKDoorDesk
var _car: DKTrainCar
var atmosphere: DKAtmosphere          ## kompartımandaki yolcunun ne diyeceğini bilir
var log_book: DKLogBook               ## karanlık köy kayıtları yolcunun yalanını kurar
var dark_settlements: Array = []
var station: DKStation               ## trenin durduğu gar; inenler ve geri çevrilenler onun kapılarından çıkar
var crowd := -1                       ## gece dönüşünde binecek yolcu; -1 ise günün ayarı
var blocked: Array = []               ## askerin ve yol insanlarının oturduğu yerler
var story := Callable()               ## (gar, gün) -> o garda binecek hikâye yolcuları
var player: Node3D                     ## eşikteyse kapı üstüne kapanmaz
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
	arrest = {}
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
			_leave(_figure(entry["passenger"], STAND + Vector3(0, 0, left * -0.7)), left * 0.8)
			left += 1
	if next_calls.is_empty():
		return left
	var boarders := _passengers_for(code, day, next_calls)
	for passenger in boarders:
		inspection.prepare(passenger, day)
	inspection.plant_first_find(boarders, day, code)
	for passenger in boarders:
		var figure := _figure(passenger, _entrance(waiting.size()))
		waiting.append({"passenger": passenger, "figure": figure})
	_close_ranks()
	return left


## Tren gardan ayrıldı: peronda kalanlar silinir, onaylanıp kapıya yürüyenler yerine oturur.
func depart() -> void:
	station = null
	waiting.clear()
	arrest = {}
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
	if crowd < 0 and story.is_valid():
		out = story.call(code, day)
	var week := _data.get_week_for_day(day)
	var limits: Array = week["passengers_per_day"]
	# Günün yolcuları biniş yapılan iki gara bölünür, ilk garda bir kişi fazla olabilir
	var count := ceili(float(limits[1]) / 2.0) if next_calls.size() > 1 else floori(float(limits[1]) / 2.0)
	if week.has("boarding_split"):
		count = int(week["boarding_split"][0 if next_calls.size() > 1 else 1])
	if crowd >= 0:
		count = crowd
	count = mini(maxi(count, 1), _car.seat_count() - aboard.size() - blocked.size())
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
	if not _open or not current.is_empty() or not arrest.is_empty():
		return
	if waiting.is_empty():
		queue_finished.emit()
		return
	current = waiting.pop_front()
	_desk.present_passenger(current["passenger"])
	var figure: DKFigure = current["figure"]
	var entry := current
	figure.arrived.connect(func() -> void: _on_arrived(entry), CONNECT_ONE_SHOT)
	_send(figure, [STAND])
	_close_ranks()


func _on_arrived(entry: Dictionary) -> void:
	if current != entry or not _open:
		return
	var figure: DKFigure = entry["figure"]
	create_tween().tween_property(figure, "rotation:y", wrapf(-PI * 0.5, figure.rotation.y - PI, figure.rotation.y + PI), 0.2)
	_desk.drop_documents()
	var passenger: Dictionary = entry["passenger"]
	if passenger["bag"]["nervous"]:
		figure.mode = "nervous"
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
	var said: Dictionary = inspection.config["reactions"]
	var mood := ("approve" if approved else "reject") + ("_guilty" if problem != "" else "")
	spoke.emit(name_of(passenger), inspection.pick(passenger, said[mood], mood))
	figure.mode = "idle"
	if approved:
		# Yataklı vagonun kapısına yürür; vagonların arasında gözden kaybolunca kompartımanında belirir
		_stepping_in.append(entry)
		figure.arrived.connect(func() -> void: _seat(entry), CONNECT_ONE_SHOT)
		figure.go_to([Vector3(BESIDE, FLOOR, DOOR_Z - 0.75), Vector3(BESIDE, FLOOR, JOINT_Z), Vector3(1.5, FLOOR, JOINT_Z)])
	else:
		# Bir an inanamaz, sonra gider
		figure.mode = "plead"
		await _wait(1.5)
		if not is_instance_valid(figure):
			return
		figure.mode = "idle"
		figure.speed = 1.15
		_leave(figure)
	await _wait(0.9)
	_call_next()


## Yolcunun adı; kâğıdında yazmıyorsa "Yolcu".
static func name_of(passenger: Dictionary) -> String:
	for key in ["residence_card", "foreign_permit"]:
		if passenger.has(key) and passenger[key].has("first_name"):
			return str(passenger[key]["first_name"])
	return "Yolcu"


func _wait(seconds: float) -> Signal:
	return get_tree().create_timer(seconds, false).timeout


## Kapıdaki yolcuyu askerlere bildirir: belgeleri masadan kalkar, iki asker gelir, yolcu bavulunu bırakıp onlarla gider.
## Götürülünceye kadar sıradaki yolcu gelmez.
func report(item: String) -> void:
	if current.is_empty() or not arrest.is_empty():
		return
	var entry := current
	current = {}
	arrest = entry
	var passenger: Dictionary = entry["passenger"]
	var figure: DKFigure = entry["figure"]
	_desk.present_passenger({})
	reported.emit(passenger, item)
	judged.emit(tr("Askerlere haber verildi. Geliyorlar."))
	var words: Dictionary = inspection.config["arrest"]
	figure.mode = "plead"
	spoke.emit(name_of(passenger), inspection.pick(passenger, inspection.config["contraband"]["plea"], "plea"))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(passenger["id"])
	var guards: Array[DKFigure] = []
	for i in 2:
		var guard := DKFigure.create(DKFigure.role_look("officer" if i == 0 else "soldier", rng), "idle")
		guard.position = ARREST_FROM[i] if station == null else _entrance(i)
		guard.speed = 2.1 if station == null else 2.7
		add_child(guard)
		_send(guard, [Vector3(4.6, FLOOR, DOOR_Z - 2.6 + i * 0.5), ARREST_BY[i]])
		guards.append(guard)
	await guards[1].arrived
	if arrest != entry:
		return
	for i in 2:
		_face(guards[i], figure.position)
	spoke.emit(tr("Subay"), inspection.pick(passenger, words["soldiers"], "soldiers"))
	figure.mode = "taken"
	await _wait(1.7)
	if arrest != entry:
		return
	var left := figure.drop_bag()
	_face(figure, ARREST_BY[0])
	if not waiting.is_empty():
		waiting[0]["figure"].mode = "nervous"
	await _wait(1.1)
	if arrest != entry:
		return
	spoke.emit(name_of(passenger), inspection.pick(passenger, words["last"], "last"))
	# Subay önde, yolcu ortada, asker arkada bavulla
	guards[0].speed = 1.2
	guards[1].speed = 1.2
	figure.speed = 1.15
	_leave(guards[0], 0.0, true)
	_leave(figure, 0.5, true)
	await _wait(0.9)
	if arrest != entry:
		return
	if left != null:
		left.queue_free()
	_leave(guards[1], 0.0, true)
	await _wait(3.2)
	if arrest != entry:
		return
	if not waiting.is_empty():
		var witness: Dictionary = waiting[0]
		spoke.emit(name_of(witness["passenger"]), inspection.pick(witness["passenger"], words["queue"], "queue"))
	await _wait(2.6)
	if arrest != entry:
		return
	arrest = {}
	_call_next()


func _face(figure: DKFigure, at: Vector3) -> void:
	var to := at - figure.position
	create_tween().tween_property(figure, "rotation:y", figure.rotation.y + angle_difference(figure.rotation.y, atan2(to.x, to.z)), 0.4).set_trans(Tween.TRANS_SINE)


func _seat(entry: Dictionary) -> void:
	if not _stepping_in.has(entry):
		return
	_stepping_in.erase(entry)
	entry["figure"].queue_free()
	_take_seat(entry["passenger"])
	_shut_door(aboard.back())


## Yerine geçen yolcu kapıyı açık bulur. Yarıya yakını biraz sonra arkasından çeker.
func _shut_door(entry: Dictionary) -> void:
	var room: int = entry["seat"] % DKTrainCar.COMPARTMENTS
	_car.move_room_door(room, true)
	if randf() > CLOSES_DOOR:
		return
	await get_tree().create_timer(randf_range(1.5, 6.0)).timeout
	if is_instance_valid(_car) and entry in aboard:
		_car.move_room_door(room, false, player)


## seat -1 ise ilk boş yer, pose "" ise rastgele bir duruş seçilir.
func _take_seat(passenger: Dictionary, seat := -1, pose := "") -> void:
	var taken := aboard.map(func(e: Dictionary) -> int: return e["seat"])
	if seat < 0:
		seat = 0
		while taken.has(seat) or blocked.has(seat):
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
	_let_talk(entry)


## Kompartımandaki yolcuyla konuşulabilir. Yatan yolcunun kutusu gövdesi boyuncadır.
func _let_talk(entry: Dictionary) -> void:
	var figure: DKFigure = entry["figure"]
	var tall: bool = entry["pose"] in ["lie", "window"]
	var talk := DKInteractable.create(figure, Vector3(0, 0.9 if tall else DKFigure.HIP + 0.36, 0.05 if tall else 0.14), Vector3(0.5, 1.7 if tall else 0.86, 0.42 if tall else 0.6), func() -> String:
		return tr("%s: konuş") % name_of(entry["passenger"]))
	talk.collision_layer = DKInteractable.TALK_LAYER
	talk.wait = DKInteractable.TALK_WAIT
	talk.used.connect(func(_steps: int) -> void:
		if atmosphere != null:
			entry["said"] = int(entry.get("said", -1)) + 1
			spoke.emit(name_of(entry["passenger"]), atmosphere.rider_line(entry["passenger"], entry["said"])))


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
		_send(figure, [LINE_START + Vector3(0.12 * (i % 2), 0, i * 0.85), LINE_START + Vector3(0.1 * (i % 2), 0, i * 0.85 - 0.1)])


## Binecekler salonun kapısından çıkar; garsız denemede peronda belirir.
func _entrance(index: int) -> Vector3:
	if station == null or station.gate() == Vector3.INF:
		return Vector3(randf_range(6.0, 8.0), FLOOR, DOOR_Z + randf_range(5.0, 14.0))
	return station.gate() + Vector3(-0.55 * index, 0, 0.5 * (index % 2) - 0.25)


## Uzaktaki kişi eşyaların çevresinden dolaşarak gelir, yakındaki doğruca yürür.
func _send(figure: DKFigure, points: Array) -> void:
	var way: Array = points
	if station != null and figure.position.distance_to(points[0]) > 4.0:
		way = station.route(figure.position, points[0]) + points.slice(1)
	figure.go_to(way)


## Trenle işi biten kişi garın çıkışına yürür ve bir kapıdan geçer.
func _leave(figure: DKFigure, wait := 0.0, taken := false) -> void:
	if station != null:
		station.errands.see_off(figure, wait, taken)
	else:
		figure.arrived.connect(figure.queue_free, CONNECT_ONE_SHOT)
		figure.go_to([STAND + Vector3(1.9, 0, -1.2), EXIT], wait)


func _figure(passenger: Dictionary, at: Vector3) -> DKFigure:
	var look := DKFigure.passenger_look(passenger["visuals"])
	if not passenger.get("bag", {}).get("items", []).is_empty():
		look["bag"] = DKFigure.LUGGAGE[absi(hash(passenger["id"])) % DKFigure.LUGGAGE.size()]
	var figure := DKFigure.create(look)
	figure.position = at
	figure.speed = 1.6
	add_child(figure)
	return figure
