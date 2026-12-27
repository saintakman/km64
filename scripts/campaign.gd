class_name DKCampaign
extends Node
## 35 günün hikâyesi: her günün mektubu, genelgesi, telsizi, hikâye yolcuları, perondaki ziyaretçileri, hat boyunda el sallayanlar,
## arızalar, Km 64 makası, finaller ve gazete. Sözler ve sıra data/campaign.json içindedir; seçimli sahneler data/story_scenes.json
## ve data/road_meetings.json dosyalarındadır, DKEncounters oynatır. Para ve istatistikler DKLifeDay.campaign içinde durur.

const DATA := "res://data/campaign.json"
const NEAR := 45.0                    ## hat boyunda bekleyenin bu kadar yakınında durulursa konuşulur (m)
const BY_TRACK := Vector3(4.4, DKWorldScroller.GROUND_Y, 0.0)
const LEVER := Vector3(3.5, DKWorldScroller.GROUND_Y, -9.5)      ## makas kolu, kapıdan inince solda
const PLATFORM_SPOT := Vector3(5.1, DKStationBuilder.PLATFORM, -8.4)
const CALLS_AT := 4.8
const STALE_KM := 6.0                 ## bu kadar geride kalan telsiz sözü artık söylenmez
const TRACKS_ON := ["shift"]

signal faulted                        ## tren arıza yerinde durdu

var config: Dictionary
var done := {}                        ## bugün olup bitenler
var seen: Array = []                  ## daha önce karşılaşılan yol insanları
var owned: Array = []                 ## depodan alınan donanım
var plan: Array = []                  ## bugün hat boyunda bekleyenler: {"id", "km"}
var fault := {}                       ## {"km", "turns", "minutes", "must", "final"}
var guests := {}                      ## trene alınan yol insanları ve askerler: ad -> DKFigure
var visitor: DKFigure                 ## perondaki ziyaretçi
var idle_minutes := 0.0               ## bugün gar dışında durulan oyun dakikası
var totals := {"right": 0, "wrong": 0, "sent": 0}
var checks := 0                       ## bugün Merkez'e sorulan yolcu

var _scene: Node3D
var _queue: Array = []                ## sırasını bekleyen sahneler
var _last_km := 0.0
var _visit := {}
var _hello := false
var _waiting := {}                    ## yol insanı id -> DKFigure
var _bell := AudioStreamPlayer.new()
var _bell_for := ""


func setup(scene: Node3D) -> void:
	_scene = scene
	config = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	for file in ["story_scenes", "road_meetings"]:
		var more: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % file))
		more.erase("meta")
		scene.encounters.config.merge(more)
	scene.encounters.finished.connect(_on_scene_closed)
	scene.desk.decided.connect(_on_decided)
	scene.boarding.reported.connect(func(passenger: Dictionary, _item: String) -> void: _outcome(passenger, "report"))
	_bell.stream = DKPlaceholderSounds.chime()
	_bell.volume_db = -6.0
	add_child(_bell)


func today() -> Dictionary:
	return config["days"].get(str(_scene.day), {})


## Yaşam sistemi yürüyorsa hikâye de yürür. Gün 1'in kendi akışı vardır, buradan yalnızca telsizi ve yolcusu gelir.
func is_on() -> bool:
	return _scene.life.is_active()


# --- Gün ---

func reset() -> void:
	seen.clear()
	owned.clear()
	totals = {"right": 0, "wrong": 0, "sent": 0}
	_apply_upgrades()
	clear_day()


func clear_day() -> void:
	done.clear()
	plan.clear()
	fault = {}
	_queue.clear()
	idle_minutes = 0.0
	checks = 0
	_bell_for = ""
	_last_km = 0.0
	leave_platform()
	for id in guests:
		if is_instance_valid(guests[id]):
			guests[id].queue_free()
	guests.clear()
	_waiting.clear()
	_scene.boarding.blocked.clear()
	_scene.world.drop_guests()


## Yeni gün: yol insanları, arıza ve el konan kompartımanlar belli olur.
func begin_day() -> void:
	clear_day()
	_apply_upgrades()
	_plan_road()
	_plan_fault()
	_requisition()
	_place_all()
	_last_km = _scene.drive.km


func state() -> Dictionary:
	return {"done": done.duplicate(), "seen": seen.duplicate(), "owned": owned.duplicate(), "plan": plan.duplicate(true), "fault": fault.duplicate(),
		"idle": idle_minutes, "totals": totals.duplicate(), "checks": checks, "last_km": _last_km, "queue": _queue.duplicate(),
		"aboard": guests.keys().filter(func(id: String) -> bool: return not id.begins_with("guard"))}


func restore(saved: Dictionary) -> void:
	reset()
	if saved.is_empty():
		return
	seen = saved["seen"].duplicate()
	owned = saved["owned"].duplicate()
	_apply_upgrades()
	done = saved["done"].duplicate()
	plan = saved["plan"].duplicate(true)
	fault = saved["fault"].duplicate()
	idle_minutes = saved["idle"]
	totals = saved["totals"].duplicate()
	checks = saved["checks"]
	_last_km = saved["last_km"]
	_queue = saved["queue"].duplicate()
	_requisition()
	_place_all()
	for id in saved["aboard"]:
		_seat_meeting(id)


## Koşul: "if" (hepsi), "unless" (hiçbiri), "stat" (en az), "below" (en çok), "aboard" (trende), "owns" (donanım), "sent" / "sent_below" (köye giden toplam).
func fits(rule: Dictionary) -> bool:
	var life: DKLifeDay = _scene.life
	for flag in _list(rule.get("if", [])):
		if not has_flag(flag):
			return false
	for flag in _list(rule.get("unless", [])):
		if has_flag(flag):
			return false
	if life.campaign != null:
		for key in rule.get("stat", {}):
			if int(life.campaign.stats[key]) < int(rule["stat"][key]):
				return false
		for key in rule.get("below", {}):
			if int(life.campaign.stats[key]) > int(rule["below"][key]):
				return false
	if rule.has("aboard") and not is_aboard(rule["aboard"]):
		return false
	if rule.has("owns") and not owned.has(rule["owns"]):
		return false
	var sent: int = int(totals["sent"]) + life.sent
	return sent >= int(rule.get("sent", 0)) and (not rule.has("sent_below") or sent < int(rule["sent_below"]))


func has_flag(flag: String) -> bool:
	var life: DKLifeDay = _scene.life
	return life.flags.has(flag) or life.campaign != null and (life.campaign.persistent_flags.has(flag) or life.campaign.clues.has(flag))


func _list(value: Variant) -> Array:
	return value if value is Array else [value]


# --- Sahneler ---

## Sahne sıraya girer; oyuncunun eli boşalınca açılır.
func play(id: String) -> void:
	if not _queue.has(id):
		_queue.append(id)


func is_busy() -> bool:
	return not _queue.is_empty() or _scene.encounters.is_open()


func _open_next() -> void:
	if _queue.is_empty() or _scene.view != _scene.View.WALK or _scene.encounters.is_open():
		return
	var id: String = _queue.pop_front()
	done["scene_" + id] = true
	_scene.encounters.open(id)


func _on_scene_closed(id: String, choice: Dictionary) -> void:
	if id.begins_with("end_"):
		_scene.life._show_last_paper()
		return
	if choice.get("strip", false):
		_scene.life.items.clear()
		_scene.car.home.clear_items()
	for entry in plan:
		if entry["id"] == id:
			_after_meeting(id, choice)
	if not _visit.is_empty() and _visit["id"] == id:
		done["visit_" + id] = true
		leave_platform()
	if choice.has("switch"):
		_scene.life.campaign.stats["final_switch"] = choice["switch"]
		_repaired()
		if choice["switch"] != "main_line":
			_scene.life.finale()


## Yolda, km sırasıyla: telsiz sözleri, sahneler, durak anları.
func _run_line(from: float, to: float) -> void:
	for i in today().get("radio", []).size():
		var word: Dictionary = today()["radio"][i]
		var key := "radio%d" % i
		if done.has(key) or not _passed(word, from, to) or not fits(word):
			continue
		done[key] = true
		if to - float(word["km"]) < STALE_KM:
			_scene.hq(word["line"], word.get("who", ""))
	for entry in today().get("scenes", []):
		if entry.has("km") and not done.has("scene_" + entry["id"]) and _passed(entry, from, to) and fits(entry):
			done["scene_" + entry["id"]] = true
			play(entry["id"])


func _passed(entry: Dictionary, from: float, to: float) -> bool:
	return entry.has("km") and float(entry["km"]) > from and float(entry["km"]) <= to


## Sabah uyanınca ya da serbest zamanın başında açılan sahneler; ihtar ve müfettiş de buradan gelir.
func morning() -> void:
	var life: DKLifeDay = _scene.life
	var limits: Dictionary = _scene.data.get_ref("economy_defaults.suspicion_thresholds")
	var suspicion := int(life.campaign.stats["suspicion"])
	if suspicion >= int(limits["inspector"]) and not has_flag("inspected"):
		play("inspector")
	elif suspicion >= int(limits["warning"]) and not has_flag("warned"):
		play("warning")
	for entry in today().get("scenes", []):
		if entry.get("wake", false) and fits(entry):
			play(entry["id"])


## Son garda vardiya imzalanınca açılacak sahne.
func evening() -> void:
	for entry in today().get("scenes", []):
		if entry.get("night", false) and fits(entry):
			play(entry["id"])


# --- Perondaki ziyaretçi ---

func arrive(code: String) -> void:
	leave_platform()
	if not is_on():
		return
	for id in guests.keys():
		if not id.begins_with("guard"):
			_drop_guest(id)
	for entry in today().get("scenes", []):
		if entry.get("station", "") != code or not entry.get("at", ["shift"]).has(_scene.life.phase) or done.has("visit_" + entry["id"]) or not fits(entry):
			continue
		_visit = entry
		_hello = false
		visitor = DKFigure.create(_look(entry["person"]), entry["person"].get("pose", "idle"))
		visitor.position = PLATFORM_SPOT
		visitor.rotation.y = -PI * 0.5
		add_child(visitor)
		_talk_box(visitor, entry["person"]["name"], func() -> void: _scene.encounters.open(_visit["id"]))
		return


## Ziyaretçinin işi bitti ya da tren kalktı.
func leave_platform() -> void:
	_visit = {}
	if not is_instance_valid(visitor):
		visitor = null
		return
	var gone := visitor
	visitor = null
	gone.mode = "idle"
	gone.get_node("Talk").queue_free()
	if _scene.boarding.station != null and is_instance_valid(_scene.boarding.station) and _scene.drive.speed_kmh < 0.5:
		_scene.boarding.station.errands.see_off(gone)
	else:
		gone.queue_free()


func _greet() -> void:
	if not is_instance_valid(visitor) or _hello or _scene.view != _scene.View.WALK or not _scene.car.is_door_open():
		return
	var to: Vector3 = _scene.player.global_position - visitor.global_position
	if to.length() < CALLS_AT:
		_hello = true
		visitor.mode = "idle"
		visitor.face(atan2(to.x, to.z))
		_scene.say(_visit["person"]["name"], _visit["hello"])


func _talk_box(figure: DKFigure, who: String, start: Callable) -> void:
	var talk := DKInteractable.create(figure, Vector3(0, 0.88, 0), Vector3(0.6, 1.8, 0.5), func() -> String: return tr("%s: konuş") % who)
	talk.name = "Talk"
	talk.collision_layer = DKInteractable.TALK_LAYER | 1
	talk.wait = DKInteractable.TALK_WAIT
	talk.used.connect(func(steps: int) -> void:
		if steps > 0 and _scene.view == _scene.View.WALK:
			start.call())


func _look(person: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(person["name"])
	var look := DKFigure.role_look(person.get("role", "citizen"), rng)
	for key in ["model", "tool"]:
		if person.has(key):
			look[key] = person[key]
	return look


# --- Hat boyunda el sallayanlar ---

## Her vardiyada bir ya da iki kişi: önce hiç görülmeyenler. Köy, gar, köprü ve günün kendi sahnelerinden uzak dururlar.
func _plan_road() -> void:
	if _scene.day < int(config["road"]["from_day"]):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("yol/%d" % _scene.day)
	var able: Array = []
	for id in config["road"]["people"]:
		var who: Dictionary = config["road"]["people"][id]
		if _scene.day >= int(who["days"][0]) and _scene.day <= int(who["days"][1]) and not seen.has(id) and fits(who):
			able.append(id)
	for leg in _scene.calls.size() - 1:
		if leg > 0 and rng.randf() > float(config["road"]["second_chance"]):
			continue
		var from: float = _scene.data.station_km(_scene.calls[leg])
		var to: float = _scene.data.station_km(_scene.calls[leg + 1])
		for attempt in 40:
			if able.is_empty():
				return
			var km := rng.randf_range(from + 7.0, to - 7.0)
			var id: String = able[rng.randi() % able.size()]
			if not _is_quiet(km) or not config["road"]["people"][id].get("biomes", [_scene.world.biome_at(km)]).has(_scene.world.biome_at(km)):
				continue
			able.erase(id)
			seen.append(id)
			plan.append({"id": id, "km": snappedf(km, 0.1)})
			break


func _is_quiet(km: float) -> bool:
	var busy: Array = [float(_scene.data.route_map["km64"]["km"])]
	for list in ["trackside_settlements", "optional_stops", "stations"]:
		for place in _scene.data.route_map[list]:
			busy.append(float(place["km"]))
	for entry in today().get("scenes", []) + today().get("radio", []):
		if entry.has("km"):
			busy.append(float(entry["km"]))
	return busy.all(func(at: float) -> bool: return absf(at - km) > 3.0) and _scene.world.is_open_km(km)


func _place_all() -> void:
	for entry in plan:
		_scene.world.add_guest(float(entry["km"]), _build_person.bind(entry["id"]))
	if not fault.is_empty():
		_scene.world.add_guest(float(fault["km"]), _build_lever)


func _build_person(root: Node3D, id: String) -> void:
	if done.has("met_" + id) and guests.has(id):
		return
	var who: Dictionary = config["road"]["people"][id]
	var figure := DKFigure.create(_look(who["person"]), "idle" if done.has("met_" + id) else "wave")
	figure.position = BY_TRACK
	figure.rotation.y = -PI * 0.5
	root.add_child(figure)
	_waiting[id] = figure
	if not DKDaylight.is_day:
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.68, 0.34)
		light.light_energy = 2.0
		light.omni_range = 8.0
		light.position = BY_TRACK + Vector3(-0.35, 0.7, -0.24)
		root.add_child(light)
		var flame := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.06
		ball.height = 0.12
		flame.mesh = ball
		flame.material_override = DKGreybox.glow(Color(1.0, 0.78, 0.42))
		flame.position = BY_TRACK + Vector3(-0.1, 0.6, -0.24)
		root.add_child(flame)
	_talk_box(figure, who["person"]["name"], func() -> void:
		if done.has("met_" + id):
			_scene.say(who["person"]["name"], who["bye"])
		else:
			_scene.encounters.open(id))


## Yol insanına yaklaşma, durma ve geçip gitme.
func _watch_road() -> void:
	for entry in plan:
		var id: String = entry["id"]
		if done.has("met_" + id) or done.has("passed_" + id):
			continue
		var who: Dictionary = config["road"]["people"][id]
		var gap: float = (float(entry["km"]) - _scene.drive.km) * _scene.drive.meters_per_km()
		if gap > float(config["road"]["seen_m"]):
			continue
		if gap < -NEAR - 6.0:
			done["passed_" + id] = true
			if done.has("seen_" + id) and gap > -400.0:
				_scene.notify(who["passed"])
				_scene.life.flags["passed_" + id] = true
			continue
		if not done.has("seen_" + id):
			done["seen_" + id] = true
			_scene.notify(tr("%s Duracaksan şimdi fren yap.") % who["seen"])
		if not done.has("stopped_" + id) and _scene.drive.speed_kmh < 1.0 and absf(gap) < NEAR:
			done["stopped_" + id] = true
			_scene.notify("Yanında durdun. Kapıyı açabilirsin.")


## Fren anı ve kalan uzaklık; yoksa "".
func hint(brake: float) -> String:
	for entry in plan:
		var id: String = entry["id"]
		if not done.has("seen_" + id) or done.has("stopped_" + id) or done.has("passed_" + id) or done.has("met_" + id):
			continue
		var gap: float = (float(entry["km"]) - _scene.drive.km) * _scene.drive.meters_per_km()
		if gap < 0.0:
			continue
		if _scene.drive.lever != DKTrainDrive.BRAKE and gap < brake + 12.0:
			return tr("Durmak için: ŞİMDİ FREN")
		return tr("%s: %d m") % [config["road"]["people"][id]["person"]["name"], int(gap)]
	return ""


## Trenden inilecek kapı açıldı: bekleyen kişi basamağa gelir.
func door_opened() -> void:
	for id in _waiting:
		var figure: Variant = _waiting[id]
		if is_instance_valid(figure) and done.has("stopped_" + id) and not done.has("met_" + id):
			figure.mode = "idle"
			figure.go_to([Vector3(3.7, DKWorldScroller.GROUND_Y, DKBoarding.DOOR_Z - figure.get_parent().position.z)])


func _after_meeting(id: String, choice: Dictionary) -> void:
	done["met_" + id] = true
	var figure: Variant = _waiting.get(id)
	if choice.get("board", false):
		if is_instance_valid(figure):
			figure.queue_free()
		_waiting.erase(id)
		_seat_meeting(id)
	elif is_instance_valid(figure):
		figure.mode = "idle"


## Yol insanı boş bir kompartımana oturur, sıradaki garda iner.
func _seat_meeting(id: String) -> void:
	var who: Dictionary = config["road"]["people"].get(id, {})
	if who.is_empty():
		return
	_seat(id, _look(who["person"]), DKTrainCar.COMPARTMENTS - 1 + (DKTrainCar.COMPARTMENTS if _scene.boarding.blocked.has(DKTrainCar.COMPARTMENTS - 1) else 0), who["person"]["name"], who.get("ride", who["bye"]))


func _seat(id: String, look: Dictionary, seat: int, who: String, line: String) -> void:
	for key in ["tool", "bag"]:
		look.erase(key)
	var figure := DKFigure.create(look, "sit", DKTrainCar.INSIDE)
	figure.transform = _scene.car.seat_transform(seat, "sit")
	add_child(figure)
	guests[id] = figure
	_scene.boarding.blocked.append(seat)
	var talk := DKInteractable.create(figure, Vector3(0, DKFigure.HIP + 0.36, 0.14), Vector3(0.5, 0.86, 0.6), func() -> String: return tr("%s: konuş") % who)
	talk.collision_layer = DKInteractable.TALK_LAYER
	talk.wait = DKInteractable.TALK_WAIT
	talk.used.connect(func(_steps: int) -> void:
		if _scene.view == _scene.View.WALK:
			_scene.say(who, line))


func _drop_guest(id: String) -> void:
	var figure: DKFigure = guests[id]
	guests.erase(id)
	var look := figure.look
	figure.queue_free()
	_scene.boarding.blocked.erase(DKTrainCar.COMPARTMENTS - 1)
	_scene.boarding.blocked.erase(DKTrainCar.COMPARTMENTS * 2 - 1)
	var who: Dictionary = config["road"]["people"][id]
	if who.has("thanks"):
		_scene.say(who["person"]["name"], who["thanks"])
	var out := DKFigure.create(look, "idle")
	out.position = DKBoarding.STAND
	_scene.boarding.add_child(out)
	_scene.boarding._leave(out, 1.0)


# --- El konan kompartımanlar ---

## Gün 15'ten sonra bazı geceler 4. kompartıman, Gün 29'dan sonra her gün 1. kompartıman askerindir.
func _requisition() -> void:
	for rule in config["requisition"]:
		if not _scene.day in range(int(rule["from_day"]), 36) or rule.has("days") and not rule["days"].any(func(d: float) -> bool: return int(d) == _scene.day):
			continue
		for i in 2:
			var person: Dictionary = rule["people"][i]
			_seat("guard%d_%d" % [int(rule["compartment"]), i], _look(person), int(rule["compartment"]) - 1 + i * DKTrainCar.COMPARTMENTS, person["name"], person["line"])


# --- Arıza ve makas ---

func _plan_fault() -> void:
	var own: Dictionary = today().get("fault", {})
	if not own.is_empty():
		fault = own.duplicate()
	else:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("ariza/%d" % _scene.day)
		if _scene.day < 6 or rng.randf() > float(_scene.data.get_week_for_day(_scene.day)["fault_chance"]) * float(config["faults"]["share"]):
			return
		for attempt in 40:
			var km := rng.randf_range(_scene.data.station_km(_scene.calls[0]) + 8.0, _scene.data.station_km(_scene.calls.back()) - 8.0)
			if _is_quiet(km) and plan.all(func(p: Dictionary) -> bool: return absf(float(p["km"]) - km) > 4.0):
				fault = {"km": snappedf(km, 0.1), "minutes": config["faults"]["minutes"], "line": config["faults"]["lines"][rng.randi() % config["faults"]["lines"].size()]}
				break
	if fault.is_empty():
		return
	fault["turns"] = 1 if owned.has("UPG_THERMAL_FLASHLIGHT") or fault.get("final", false) else int(config["faults"]["turns"])
	if owned.has("UPG_TRACK_SENSOR"):
		fault["minutes"] = int(fault["minutes"]) / 2


## Trenin geçemeyeceği yer; engel yoksa INF.
func hold_km() -> float:
	return float(fault["km"]) if not fault.is_empty() and is_on() and _scene.life.phase in TRACKS_ON else INF


## İleri sarma buradan öteye geçemez.
func must_stop_before(km: float) -> float:
	return hold_km() if fault.get("must", false) and hold_km() > _scene.drive.km + 0.05 and hold_km() < km else INF


## Aynı şey, tren zaten arızanın önündeyken: kol çevrilmeden gidilmez.
func is_held() -> bool:
	return fault.get("must", false) and absf(hold_km() - _scene.drive.km) < 0.4


func _watch_fault() -> void:
	if hold_km() == INF:
		return
	var gap: float = (hold_km() - _scene.drive.km) * _scene.drive.meters_per_km()
	if not done.has("fault_called") and gap < (900.0 if owned.has("UPG_TRACK_SENSOR") else 420.0) and gap > -10.0:
		done["fault_called"] = true
		_scene.hq(fault["line"])
	if not done.has("fault_stop") and _scene.drive.speed_kmh < 0.5 and absf(gap) < 40.0:
		done["fault_stop"] = true
		_scene.notify("Makas donmuş. Kapıyı aç, in, rayın yanındaki kolu çevir." if not fault.get("final", false) else "Makasın önündesin. Kapıyı aç, in, kol seni bekliyor.")
		faulted.emit()


func _build_lever(root: Node3D) -> void:
	if fault.is_empty():
		return
	var box := DKGreybox.new(root)
	var iron := DKGreybox.paint(Color(0.13, 0.13, 0.14))
	box.box("lever", iron, LEVER + Vector3(0, 0.12, 0), Vector3(0.5, 0.24, 0.7), true)
	box.box("disc", DKGreybox.paint(Color(0.72, 0.18, 0.13)), LEVER + Vector3(0.0, 1.62, 0.2), Vector3(0.4, 0.4, 0.05), false, Vector3(0, 0, PI * 0.25))
	box.box("lever", iron, LEVER + Vector3(0, 0.8, 0.2), Vector3(0.07, 1.5, 0.07), false)
	box.finish()
	var arm := Node3D.new()
	arm.position = LEVER + Vector3(0, 0.24, -0.12)
	arm.rotation.x = -0.6
	root.add_child(arm)
	var rod := DKGreybox.new(arm)
	rod.box("arm", iron, Vector3(0, 0.45, 0), Vector3(0.06, 0.9, 0.06), false)
	rod.box("grip", DKGreybox.paint(Color(0.85, 0.72, 0.3)), Vector3(0, 0.92, 0), Vector3(0.09, 0.18, 0.09), false)
	rod.finish()
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.5, 0.3)
	light.light_energy = 1.4
	light.omni_range = 7.0
	light.position = LEVER + Vector3(0, 2.0, 0)
	root.add_child(light)
	var talk := DKInteractable.create(root, LEVER + Vector3(0, 0.75, -0.1), Vector3(0.7, 1.5, 0.9), func() -> String:
		return tr("Makas kolu: çevir (%d)") % int(fault["turns"]) if not fault.is_empty() else tr("Makas kolu: yerinde"))
	talk.name = "Lever"
	talk.used.connect(func(_steps: int) -> void: turn_lever(arm))


func turn_lever(arm: Node3D = null) -> void:
	if fault.is_empty() or _scene.view != _scene.View.WALK:
		return
	if fault.get("final", false):
		_scene.encounters.open("final_switch")
		return
	fault["turns"] = int(fault["turns"]) - 1
	if arm != null:
		create_tween().tween_property(arm, "rotation:x", arm.rotation.x + 0.4, 0.5).set_trans(Tween.TRANS_BACK)
	if int(fault["turns"]) <= 0:
		_repaired()
	else:
		_scene.notify("Buz çatırdadı. Biraz daha.")


func _repaired() -> void:
	_scene.drive.clock_seconds += float(fault.get("minutes", 0)) * 60.0
	var scene_after: String = fault.get("scene", "")
	fault = {}
	done["repaired"] = true
	_scene.life.flags["repaired"] = true
	_scene.notify("Makas oturdu. Trene bin, kapıyı kapat, yola devam.")
	if scene_after != "" and fits(_scene.encounters.config[scene_after].get("needs", {})):
		play(scene_after)


# --- Duraklar ---

## İsteğe bağlı dokuz durak: günü geldiyse, tren yanında durup inilince sahnesi açılır.
func _watch_stops() -> void:
	for stop in _scene.data.upgrades_and_events["optional_roadside_stops"]:
		var id: String = stop["id"]
		if has_flag(id) or done.has("scene_" + id) or _scene.day < int(stop["day_range"][0]) or _scene.day > int(stop["day_range"][1]):
			continue
		var km := 0.0
		for place in _scene.data.route_map["optional_stops"]:
			if place["id"] == id:
				km = float(place["km"])
		var gap: float = (km - _scene.drive.km) * _scene.drive.meters_per_km()
		if absf(gap) > 340.0:
			continue
		if not done.has("near_" + id) and gap > 60.0 and _scene.drive.speed_kmh > 3.0:
			done["near_" + id] = true
			_scene.notify(tr("İleride: %s. İstersen dur.") % stop["title"].get_slice(": ", 1 if stop["title"].contains(": ") else 0))
		if absf(gap) < NEAR and _scene.drive.speed_kmh < 0.5 and _scene.is_afoot():
			done["scene_" + id] = true
			play(id)


# --- Hikâye yolcuları ---

func is_aboard(person: String) -> bool:
	return (_scene.boarding.aboard + _scene.boarding._stepping_in).any(func(e: Dictionary) -> bool: return e["passenger"].get("person", "") == person)


## Bugün bu garda binecek hikâye yolcuları. İlk altı günün belgeleri passengers_story_intro.json'dadır, ötekiler kişinin künyesinden kurulur.
func boarders(code: String, day: int) -> Array:
	var out: Array = []
	for passenger in _scene.data.get_story_day(day).get("passengers", []):
		if passenger["board_station"] == code:
			var copy: Dictionary = passenger.duplicate(true)
			copy["person"] = str(copy["id"]).get_slice("_", 2)
			_fill_errors(copy)
			out.append(copy)
	if not is_on():
		return out
	for entry in today().get("passengers", []):
		if entry["board"] == code and fits(entry):
			out.append(_make(entry, day))
	return out


func _make(entry: Dictionary, day: int) -> Dictionary:
	var who: Dictionary = config["people"][entry["person"]]
	var out: Dictionary = _scene.boarding._generator.generate_passenger(day, entry["board"], entry["exit"], {"sex": who["sex"], "clean": true, "force_foreign": who.has("country"), "archetype": who.get("archetype", "citizen")})
	out["id"] = "STORY_D%d_%s" % [day, entry["person"]]
	out["is_story"] = true
	out["person"] = entry["person"]
	var paper: Dictionary = out.get("residence_card", out.get("foreign_permit", {}))
	for key in ["last_name", "first_name", "dob", "registered_city", "country"]:
		if who.has(key) and paper.has(key):
			paper[key] = who[key]
	out["travel_slip"]["passenger_name"] = _scene.boarding._generator._to_latin_slip_name(who["last_name"], who["first_name"])
	out["visuals"].merge(who["visuals"], true)
	out["dialogue"] = entry.get("dialogue", {}).duplicate()
	out["outcomes"] = entry.get("outcomes", {}).duplicate(true)
	out["bribe_amount"] = int(entry.get("bribe", 0))
	for key in entry.get("slip", {}):
		out["travel_slip"][key] = entry["slip"][key]
	for error in entry.get("errors", []):
		out["has_error"] = true
		out["errors"].append({"error_id": error})
	_fill_errors(out)
	return out


func _fill_errors(passenger: Dictionary) -> void:
	for error in passenger["errors"]:
		error.merge({"suspicion_if_approved": 0})


## Kapıdaki kararın hikâyedeki karşılığı. Para maaş pusulasında hesaplanır; burada yalnızca güven, şüphe ve haber değişir.
func _on_decided(passenger: Dictionary, decision: String) -> void:
	if not is_on():
		return
	if decision != "approve":
		_outcome(passenger, "reject")
		if passenger.get("bribed", false):
			_scene.life.campaign.apply_outcome({"suspicion": 1})
			_scene.notify("Parasını aldın, yine de geri çevirdin. Bunu birine anlatacak.")
		return
	_outcome(passenger, "approve")
	for error in passenger.get("errors", []):
		if int(error.get("suspicion_if_approved", 0)) > 0 and not passenger.get("is_story", false):
			_log_mistake()
	if passenger.get("archetype", "") == "smuggler" and not passenger.get("errors", []).is_empty() and not passenger.get("is_story", false):
		_scene.life.campaign.apply_outcome({"news_flag": "missing_courier"})


## Merkez gün sonunda tek rapor yazar: aynı gün kaçan belge hataları şüpheyi en çok config.mistakes.per_day artırır.
func _log_mistake() -> void:
	var logged := int(done.get("mistakes", 0))
	if logged < int(config["mistakes"]["per_day"]):
		done["mistakes"] = logged + 1
		_scene.life.campaign.apply_outcome({"suspicion": 1})


func _outcome(passenger: Dictionary, decision: String) -> void:
	if not is_on() or not passenger.has("outcomes"):
		return
	var results: Dictionary = passenger["outcomes"]
	var key := decision
	if decision == "approve" and results.has("approve_with_bribe"):
		key = "approve_with_bribe" if passenger.get("bribed", false) else "approve_no_bribe"
	var result: Dictionary = results.get(key, {}).duplicate()
	result.erase("money")
	_scene.life.campaign.apply_outcome(result)


## Belgelerin arasındaki para.
func take_bribe(passenger: Dictionary) -> void:
	if passenger.get("bribed", false) or not is_on():
		return
	passenger["bribed"] = true
	_scene.life.apply({"gain": int(passenger["bribe_amount"]), "stats": {"bribes_taken": 1, "suspicion": 1}})


# --- Donanım ---

func shop_list() -> Array:
	return _scene.data.upgrades_and_events["upgrades"].filter(func(u: Dictionary) -> bool:
		return config["depot"].has(u["id"]) and int(u["unlock_day"]) <= _scene.day)


func buy_upgrade(id: String) -> void:
	for upgrade in shop_list():
		if upgrade["id"] == id and not owned.has(id) and _scene.life.money() >= int(upgrade["cost"]):
			owned.append(id)
			_scene.life.apply({"cost": int(upgrade["cost"])})
			_apply_upgrades()


func _apply_upgrades() -> void:
	_scene.log_book.gaze_factor = 0.5 if owned.has("UPG_BINOCULARS") else 1.0
	_scene.systems.frost_factor = 0.35 if owned.has("UPG_DEFROSTER") else 1.0


## Sıcak vagonun bahşişi: trene binen her yolcu birkaç kopek bırakır.
func comfort_tips(riders: int) -> int:
	return int(riders * (float(config["depot"]["UPG_SAMOVAR"]["tip"]) if owned.has("UPG_SAMOVAR") else 0.0) + riders * (float(config["depot"]["UPG_HEATING_CURTAINS"]["tip"]) if owned.has("UPG_HEATING_CURTAINS") else 0.0))


## Fihrist hatanın hangi belgede olduğunu, Merkez belgenin temiz olup olmadığını söyler.
func look_up(passenger: Dictionary) -> String:
	if passenger.get("errors", []).is_empty():
		return "Fihriste aykırı bir şey yok."
	return config["ledger"].get(passenger["errors"][0]["error_id"], config["ledger"]["other"])


func ask_centre(passenger: Dictionary) -> void:
	if checks >= int(config["depot"]["UPG_RADIO_VERIFY"]["per_day"]):
		_scene.hq("Bugünlük soru hakkın bitti, 761. Kendi gözün yok mu?")
		return
	checks += 1
	_scene.hq("Kayıtlarımızda bu kişi temiz." if passenger.get("errors", []).is_empty() else "Kayıtlarımızda uyuşmazlık var. Hangisi olduğunu sen bul.")


# --- Rötar ---

## Rötar yazılmasına kalan dakika.
func slack() -> float:
	return float(config["delay"]["slack_minutes"]) - idle_minutes


func is_late() -> bool:
	return slack() < 0.0


# --- Yürütme ---

func _process(delta: float) -> void:
	if _scene == null or not is_on():
		return
	var km: float = _scene.drive.km
	if _scene.life.phase in TRACKS_ON:
		if km != _last_km:
			_run_line(minf(_last_km, km), km)
			_last_km = km
		if _scene.station_here() == "" and _scene.drive.speed_kmh < 1.0 and hold_km() == INF and _scene.view != _scene.View.LIFE:
			idle_minutes += delta * 10.0 / 60.0
		if _scene.view == _scene.View.WALK:
			_watch_road()
			_watch_fault()
			_watch_stops()
			_ring_bell()
	_greet()
	_open_next()


func _ring_bell() -> void:
	var next: String = _scene.next_call()
	if not owned.has("UPG_APPROACH_BELL") or next == "" or next == _bell_for:
		return
	if (_scene._track_km(next) - _scene.drive.km) * _scene.drive.meters_per_km() < 800.0:
		_bell_for = next
		_bell.play()
		_scene.notify(tr("Yaklaşma zili: %s") % next)


# --- Gazete ---

## Bugünün sayfası: önce günün kararı, yoksa günün kendi manşeti.
func newspaper(issue: Dictionary, flagged: bool) -> Dictionary:
	var page: Dictionary = {}
	for story in today().get("news", []):
		if fits(story):
			page = story
			break
	var pool: Array = config["paper"]["shorts"]
	var shorts: Array = []
	for i in 3:
		shorts.append(pool[(_scene.day * 3 + i) % pool.size()])
	issue["shorts"] = shorts
	issue["strip"] = {"left": config["paper"]["left"][_scene.day % config["paper"]["left"].size()], "right": config["paper"]["right"][_scene.day % config["paper"]["right"].size()],
		"slogan": config["paper"]["slogans"][_scene.day % config["paper"]["slogans"].size()]}
	var photo: Array = config["paper"]["photos"][_scene.day % config["paper"]["photos"].size()]
	issue["photo"] = photo[0]
	issue["caption"] = photo[1]
	issue["subhead"] = page.get("subhead", "")
	issue["more"] = page.get("more", "")
	if not flagged or page.get("first", false):
		issue["main_headline"] = page.get("headline", issue["main_headline"])
		issue["main_body"] = page.get("body", issue["main_body"])
	else:
		issue["subhead"] = config["paper"]["flagged"]["subhead"]
		issue["more"] = config["paper"]["flagged"]["more"]
	return issue
