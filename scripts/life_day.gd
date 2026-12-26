class_name DKLifeDay
extends Node
## Yaşam sisteminin ilk tam günü (GDD v4.3): sabah, vardiya, maaş, Korvan akşamı, uyku ve gazete. Gün gazeteyle biter, 2. güne geçilmez.
## Metinler, fiyatlar ve yerler data/life.json içindedir. Para ve şüphe DKCampaignState'te durur.
##
## Evreler: "" (yaşam günü değil), "shift" (sabah ve vardiya), "evening" (serbest akşam), "done" (gün kapandı).

signal ended                       ## son kâğıt da kapandı

const NIGHT := 0.25                ## gazete okunurken kabinin loşluğu
const DATA := "res://data/life.json"
const MIDNIGHT := 86400.0          ## saat burada durur, uyumak için acele yoktur

var config: Dictionary
var phase := ""
var campaign: DKCampaignState
var flags := {}                    ## okunan, yapılan ve alınan her şey
var items: Array = []              ## kabine konan eşya
var right := 0
var wrong := 0
var earned := 0
var spent := 0
var sent := 0
var reports := 0                   ## askerlere bildirilen yolcu
var taken := {}                    ## ihbar edilip götürülen ilk yolcu: {"first_name", "last_name", "item"}
var turned_away := {}              ## haksız yere geri çevrilen ilk yolcunun adı
var card := DKLifeCard.new()

var _scene: Node3D
var _place := {}                   ## açık dükkân
var _curtain := ColorRect.new()    ## dönüş yolu ve uyku için kararan ekran
var _told_midnight := false


func setup(scene: Node3D) -> void:
	_scene = scene
	config = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	add_child(card)
	card.picked.connect(_on_picked)
	var above := CanvasLayer.new()
	above.layer = 7
	add_child(above)
	_curtain.color = Color(0, 0, 0, 0)
	_curtain.size = Vector2(640, 360)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	above.add_child(_curtain)
	var home: DKTrainHome = scene.car.home
	home.letter_used.connect(read_letter)
	home.order_used.connect(use_order)
	home.bed_prompt = func() -> String: return "Yatak: uyu ya da kaydet" if phase == "evening" else "Yatak: oyunu kaydet"
	home.order_prompt = func() -> String: return "Görev kâğıdı: imzala, vardiyayı bitir" if can_sign() else "Görev kâğıdı: bak"
	scene.desk.decided.connect(_on_decided)
	scene.boarding.reported.connect(_on_reported)


func is_active() -> bool:
	return phase != ""


func money() -> int:
	return int(campaign.stats["money"]) if campaign != null else 0


## Sabah: tren Korvan'da, kalkışa daha var.
func begin() -> void:
	stop()
	phase = "shift"
	campaign = DKCampaignState.new(_scene.data)
	campaign.stats["money"] = int(config["start_money"])
	_scene.drive.clock_seconds = _seconds(config["wake"])
	_scene.car.home.show_letter(true)


func stop() -> void:
	phase = ""
	campaign = null
	flags.clear()
	items.clear()
	turned_away.clear()
	taken.clear()
	reports = 0
	right = 0
	wrong = 0
	earned = 0
	spent = 0
	sent = 0
	_told_midnight = false
	_curtain.color.a = 0.0
	card.close()
	_scene.car.home.show_letter(false)
	_scene.car.home.clear_items()


func state() -> Dictionary:
	if not is_active():
		return {}
	return {"phase": phase, "stats": campaign.stats.duplicate(), "flags": flags.duplicate(), "items": items.duplicate(), "right": right, "wrong": wrong,
		"earned": earned, "spent": spent, "sent": sent, "turned_away": turned_away.duplicate(), "reports": reports, "taken": taken.duplicate()}


func restore(saved: Dictionary) -> void:
	stop()
	if saved.is_empty():
		return
	phase = saved["phase"]
	campaign = DKCampaignState.new(_scene.data)
	campaign.stats = saved["stats"].duplicate()
	flags = saved["flags"].duplicate()
	items = saved["items"].duplicate()
	turned_away = saved["turned_away"].duplicate()
	taken = saved.get("taken", {}).duplicate()
	reports = saved.get("reports", 0)
	for key in ["right", "wrong", "earned", "spent", "sent"]:
		set(key, saved[key])
	_scene.car.home.show_letter(not flags.has("letter"))
	for id in items:
		_scene.car.home.place(id)


func _process(_delta: float) -> void:
	if not is_active():
		return
	if phase == "evening":
		if _scene.drive.clock_seconds >= MIDNIGHT:
			_scene.drive.clock_seconds = MIDNIGHT
			if not _told_midnight:
				_told_midnight = true
				_scene.notify("Gece yarısı. Saat bekliyor; istediğin zaman yat.")
		_open_town()


## Sıradaki iş; değişince ve Tab ile saatin altında yazar.
func goal() -> String:
	return config["goals"][_step()]


func _step() -> String:
	if phase != "shift":
		return "evening"
	var here: String = _scene.station_here()
	if here == config["home"]:
		if not flags.has("letter"):
			return "letter"
		return "board" if right + wrong == 0 or not _scene.boarding.waiting.is_empty() else "depart"
	if here == _last_call():
		return "sign" if can_sign() else "unload"
	return "drive"


func _last_call() -> String:
	return str(_scene.data.get_week_for_day(_scene.day)["calls"].back())


## Son garda yolcular indikten sonra vardiya kapatılabilir.
func can_sign() -> bool:
	return phase == "shift" and _scene.station_here() == _last_call() and _scene.boarding._visited == _last_call()


# --- Sabah ---

func read_letter() -> void:
	flags["letter"] = true
	var letter: Dictionary = config["letter"]
	_show({"title": letter["title"], "sub": letter["from"], "body": letter["body"], "paper": true, "buttons": [{"id": "close", "text": "Katla, cebine koy"}]})


func use_order() -> void:
	if can_sign():
		_show({"title": "VARDİYA KAPANIŞI", "paper": true, "body": ["Yolcular indi. Tren Korvan'a boş dönecek; dönüş yolunu görmezsin, akşama Korvan'dasın."],
			"buttons": [{"id": "sign", "text": "İmzala, Korvan'a dön"}, {"id": "close", "text": "Biraz daha kal"}]})
	elif is_active():
		_show({"title": "GÖREV KÂĞIDI", "paper": true, "sub": tr("Sefer 761 · %s") % DKCampaignCalendar.date_for_day(_scene.data.days_config, _scene.day),
			"body": [goal()], "buttons": [{"id": "close", "text": "Tamam"}]})
	else:
		_scene.notify("Bu seferin görev kâğıdı henüz gelmedi.")


func _on_decided(passenger: Dictionary, decision: String) -> void:
	if phase != "shift":
		return
	var clean: bool = passenger.get("errors", []).is_empty()
	if (decision == "approve") == clean:
		right += 1
		return
	wrong += 1
	if clean and turned_away.is_empty():
		turned_away = _full_name(passenger)


## İhbar doğru karardır ve primi vardır; gazete ve gün sonu bunu unutmaz.
func _on_reported(passenger: Dictionary, item: String) -> void:
	if phase != "shift":
		return
	right += 1
	reports += 1
	if taken.is_empty():
		taken = _full_name(passenger)
		taken["item"] = item


func _full_name(passenger: Dictionary) -> Dictionary:
	var paper: Dictionary = passenger.get("residence_card", passenger.get("foreign_permit", {}))
	return {"first_name": str(paper.get("first_name", "")), "last_name": str(paper.get("last_name", "")).to_upper()}


# --- Akşam ---

## Vardiya kapanır: dönüş yolu atlanır, maaş ödenir, akşam başlar.
func finish_shift() -> void:
	phase = "evening"
	var base := int(_scene.data.get_ref(config["salary"]["base_ref"]))
	var bonus := int(config["salary"]["clean_bonus"]) if wrong == 0 and right > 0 else 0
	var cut := wrong * int(config["salary"]["wrong_decision"])
	var prize := reports * int(config["salary"]["report_bonus"])
	earned = base + bonus + cut + prize
	campaign.apply_outcome({"money": earned})
	_scene.begin_evening(config["home"], _seconds(config["evening"]))
	_curtain.color.a = 1.0
	create_tween().tween_property(_curtain, "color:a", 0.0, 1.6)
	_show({"title": "MAAŞ PUSULASI", "paper": true, "sub": tr("Korvan · %s") % _scene.drive.clock_text(), "rows": [
		[tr("Vardiya ücreti"), "%d R" % base], [tr("Doğru karar: %d") % right, "+%d R" % bonus], [tr("Yanlış karar: %d") % wrong, "%d R" % cut],
		[tr("İhbar primi: %d") % reports, "+%d R" % prize], [tr("Rötar: ilk gün yazılmaz"), "0 R"], [tr("Eline geçen"), "%d R" % earned]], "buttons": [{"id": "close", "text": "Zarfı al"}]})


## Şehirdeki kapılar. Gar yeniden kurulunca (gece, gündüz) yeniden takılır.
func _open_town() -> void:
	var station: DKStation = _scene.world.station(config["home"])
	if station == null or station.has_node("Life"):
		return
	var root := Node3D.new()
	root.name = "Life"
	station.add_child(root)
	for place in config["places"]:
		var at: Array = place["at"]
		var size: Array = place["size"]
		var title: String = place["name"]
		var door := DKInteractable.create(root, Vector3(at[0], at[1] + DKStationBuilder.GROUND, at[2]), Vector3(size[0], size[1], size[2]), func() -> String: return tr("%s: gir") % tr(title))
		door.name = "Place_" + str(place["id"])
		door.collision_layer = DKInteractable.TALK_LAYER
		door.used.connect(func(steps: int) -> void:
			if steps > 0:
				visit(place["id"]))


func visit(id: String) -> void:
	if phase != "evening":
		return
	for place in config["places"]:
		if place["id"] == id:
			_place = place
			_show_place("")


func _show_place(said: String) -> void:
	var buttons: Array = []
	for offer in _place["offers"]:
		var bought: bool = flags.has(offer["id"]) and (offer.has("item") or offer.has("send"))
		var words := tr(offer["name"]) if offer.has("send") else "%s · %d R" % [tr(offer["name"]), int(offer["cost"])]
		buttons.append({"id": offer["id"], "text": words + (" · " + tr("alındı") if bought and offer.has("item") else ""), "off": bought or int(offer["cost"]) > money()})
	buttons.append({"id": "close", "text": "Çık"})
	_show({"title": _place["name"], "sub": tr("Cebinde %d R") % money(), "body": [_place["text"] if said == "" else said], "buttons": buttons})


func buy(id: String) -> void:
	for offer in _place.get("offers", []):
		if offer["id"] != id or int(offer["cost"]) > money():
			continue
		campaign.apply_outcome({"money": -int(offer["cost"])})
		flags[id] = true
		_scene.drive.clock_seconds = minf(_scene.drive.clock_seconds + float(offer["minutes"]) * 60.0, MIDNIGHT)
		if offer.has("send"):
			sent += int(offer["send"])
		else:
			spent += int(offer["cost"])
		if offer.get("meal", false):
			flags["meal"] = true
		if offer.has("item"):
			items.append(offer["item"])
			_scene.car.home.place(offer["item"])
		_show_place(offer["line"])


# --- Gece ---

## Yatak akşam iki işe yarar. true: soruyu bu sınıf sordu.
func ask_bed() -> bool:
	if phase != "evening":
		return false
	_show({"title": "Yatak", "body": ["Soba yanıyor. Dışarıda Korvan'ın lambaları tek tek sönüyor."],
		"buttons": [{"id": "sleep", "text": "Uyu, günü bitir"}, {"id": "save", "text": "Oyunu kaydet"}, {"id": "close", "text": "Daha yatma"}]})
	return true


func sleep() -> void:
	phase = "done"
	card.close()
	_scene.enter_life()
	var tween := create_tween()
	tween.tween_property(_curtain, "color:a", 1.0, 1.2)
	tween.tween_interval(0.6)
	tween.tween_callback(func() -> void:
		_scene.get_node("Hud").visible = false
		_show_newspaper())
	tween.tween_property(_curtain, "color:a", NIGHT, 0.8)      # kabin gazetenin arkasında loş görünür


func _show_newspaper() -> void:
	var issue := newspaper()
	_show({"issue": issue, "lead": "Kapının altından bir gazete itildi.", "closable": false, "buttons": [{"id": "sum", "text": "Mesai kartı"}]})


## Bugün ne yaptıysan yarın sabahın gazetesi onu devletin ağzıyla yazar.
func newspaper() -> Dictionary:
	var news: Array = ["day1_report"] if not taken.is_empty() else ["day1_wrong" if not turned_away.is_empty() else "day1_clean"] if right + wrong > 0 and (wrong == 0 or not turned_away.is_empty()) else []
	var issue := DKPassengerGenerator.new(_scene.data).build_newspaper_issue(_scene.day, "steppe", news, taken if not taken.is_empty() else turned_away)
	var page: Dictionary = config["newspaper"]
	issue.merge({"photo": page["photo"], "caption": page["caption"], "shorts": page["shorts"], "strip": page["strip"]})
	issue.merge(page["stories"][news[0] if not news.is_empty() else "other"])
	issue["brief"] = config["briefs"]["money" if sent > 0 else "cinema" if flags.has("film") else "quiet"]
	return issue


func _show_sum() -> void:
	var words: Dictionary = config["day_end"]
	var table := DKDaylight.timetable(_scene.data, _scene.day)
	_show({"closable": false, "lead": "Bugünün kutusunu del, gün kapansın.", "shift": {"day": _scene.day,
		"rows": [[tr("Sefer"), "%s-%s" % [table["dep"], table["arr"]]], [tr("Doğru karar"), str(right)], [tr("Yanlış karar"), str(wrong)],
			[tr("Sabah cebinde"), "%d R" % int(config["start_money"])], [tr("Maaş"), "+%d R" % earned], [tr("Şehirde harcanan"), "-%d R" % spent],
			[tr("Köye gönderilen"), "-%d R" % sent], [tr("Kalan"), "%d R" % money()]],
		"notes": [tr(words["ate"] if flags.has("meal") else words["slept_hungry"]), tr(words["sent"]) % sent if sent > 0 else tr(words["not_sent"])] + ([tr(words["reported"])] if reports > 0 else [])},
		"buttons": [{"id": "punch", "text": "Kartı bas"}]})


func _punch_card() -> void:
	card.shift.hit.connect(_scene.desk.play_stamp)
	card.shift.punch()
	card.swap_button({"id": "end", "text": "Ana menüye dön"})


# --- Kart ---

func _show(words: Dictionary) -> void:
	_scene.enter_life()
	card.open(words)


func _on_picked(id: String) -> void:
	match id:
		"close":
			_place = {}
			card.close()
			_scene.leave_life()
		"sign":
			card.close()
			finish_shift()
		"sleep":
			sleep()
		"save":
			card.close()
			_scene.leave_life()
			_scene.show_saves()
		"sum":
			_show_sum()
		"punch":
			_punch_card()
		"end":
			ended.emit()
		_:
			buy(id)


func _seconds(clock: String) -> float:
	var parts := clock.split(":")
	return (int(parts[0]) * 60 + int(parts[1])) * 60.0
