class_name DKLifeDay
extends Node
## Yaşam sisteminin ilk tam günü (GDD v4.3): sabah, vardiya, maaş, Korvan akşamı, uyku ve gazete. Gün gazeteyle biter, 2. güne geçilmez.
## Metinler, fiyatlar ve yerler data/life.json içindedir. Para ve şüphe DKCampaignState'te durur.
##
## Evreler: "" (yaşam günü değil), "shift" (sabah ve vardiya), "return" (isteğe bağlı gece dönüşü), "evening" (serbest akşam), "done" (gün kapandı).

signal ended                       ## son kâğıt da kapandı

const NIGHT := 0.25                ## gazete okunurken kabinin loşluğu
const DATA := "res://data/life.json"
const SOBERING := 0.0045           ## içkinin saniyede geçen payı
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
var night_prize := 0               ## treni Korvan'a kendisi götürdüyse prim
var tips := 0                      ## yolda elden alınan para; maaş pusulasında yazmaz
var lost := 0                      ## bu gece masada kalan para
var drunk := 0.0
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
	home.notebook_used.connect(func() -> void:
		if _scene.view == _scene.View.WALK:
			_scene.encounters.open("switchman", "page1"))
	home.bed_prompt = func() -> String: return "Yatak: uyu ya da kaydet" if phase in ["evening", "return"] else "Yatak: oyunu kaydet"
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
	night_prize = 0
	lost = 0
	tips = 0
	drunk = 0.0
	_scene.player.tipsy = 0.0
	_told_midnight = false
	_curtain.color.a = 0.0
	card.close()
	_scene.car.home.show_letter(false)
	_scene.car.home.clear_items()


func state() -> Dictionary:
	if not is_active():
		return {}
	return {"phase": phase, "stats": campaign.stats.duplicate(), "flags": flags.duplicate(), "items": items.duplicate(), "right": right, "wrong": wrong,
		"earned": earned, "spent": spent, "sent": sent, "turned_away": turned_away.duplicate(), "reports": reports, "taken": taken.duplicate(),
		"night_prize": night_prize, "lost": lost, "tips": tips, "drunk": drunk, "clues": campaign.clues.duplicate()}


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
	night_prize = saved.get("night_prize", 0)
	lost = saved.get("lost", 0)
	tips = saved.get("tips", 0)
	drunk = saved.get("drunk", 0.0)
	campaign.clues.assign(saved.get("clues", []))
	for key in ["right", "wrong", "earned", "spent", "sent"]:
		set(key, saved[key])
	_scene.car.home.show_letter(not flags.has("letter"))
	for id in items:
		_scene.car.home.place(id)


func _process(delta: float) -> void:
	if not is_active():
		return
	drunk = maxf(drunk - SOBERING * delta, 0.0)
	_scene.player.tipsy = move_toward(_scene.player.tipsy, drunk, delta * 0.15)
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
	var here: String = _scene.station_here()
	if phase == "return":
		if here == config["home"]:
			return "night_sign" if can_sign() else "night_unload"
		if here != "":
			return "night_board" if _scene.boarding._visited != here or not _scene.boarding.waiting.is_empty() else "night_depart"
		return "night_drive"
	if phase != "shift":
		return "prints" if _scene.atmosphere.knock_step >= 3 and not flags.has("notebook") else "evening"
	if here == config["home"]:
		if not flags.has("letter"):
			return "letter"
		return "board" if right + wrong == 0 or not _scene.boarding.waiting.is_empty() else "depart"
	if here == _last_call():
		return "sign" if can_sign() else "unload"
	return "drive"


func _last_call() -> String:
	return str(_scene.data.get_week_for_day(_scene.day)["calls"].back())


## Son garda yolcular indikten sonra vardiya kapatılabilir. Gece dönüşünün son garı Korvan'dır.
func can_sign() -> bool:
	if phase == "return":
		return _scene.station_here() == config["home"] and _scene.boarding._visited == config["home"]
	return phase == "shift" and _scene.station_here() == _last_call() and _scene.boarding._visited == _last_call()


# --- Sabah ---

func read_letter() -> void:
	flags["letter"] = true
	var letter: Dictionary = config["letter"]
	_show({"title": letter["title"], "sub": letter["from"], "body": letter["body"], "paper": true, "buttons": [{"id": "close", "text": "Katla, cebine koy"}]})


func use_order() -> void:
	if can_sign() and phase == "return":
		_show({"title": "GECE SEFERİ KAPANIŞI", "paper": true, "body": ["Tren Korvan'da, yolcular indi. Treni sen getirdin; prim de senin."],
			"buttons": [{"id": "sign_night", "text": "İmzala, akşama çık"}, {"id": "close", "text": "Biraz daha kal"}]})
	elif can_sign():
		_show({"title": "VARDİYA KAPANIŞI", "paper": true, "body": ["Yolcular indi. Tren Korvan'a dönecek.",
			tr("Yatarsan yedek makinist götürür, akşama Korvan'da uyanırsın. Beklersen gece seferini kendin sürersin: birkaç yolcu, boş bir hat ve %d R prim.") % int(config["return"]["bonus"])],
			"buttons": [{"id": "sign", "text": "İmzala, yatağa uzan"}, {"id": "drive_back", "text": tr("İmzala, gece seferini sen sür · +%d R") % int(config["return"]["bonus"])}, {"id": "close", "text": "Biraz daha kal"}]})
	elif is_active():
		_show({"title": "GÖREV KÂĞIDI", "paper": true, "sub": tr("Sefer 761 · %s") % DKCampaignCalendar.date_for_day(_scene.data.days_config, _scene.day),
			"body": [goal()], "buttons": [{"id": "close", "text": "Tamam"}]})
	else:
		_scene.notify("Bu seferin görev kâğıdı henüz gelmedi.")


func _on_decided(passenger: Dictionary, decision: String) -> void:
	if not phase in ["shift", "return"]:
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
	if not phase in ["shift", "return"]:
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

## Oyuncu treni Korvan'a kendisi götürür.
func begin_return() -> void:
	phase = "return"
	_curtain.color.a = 1.0
	create_tween().tween_property(_curtain, "color:a", 0.0, 1.6)
	_scene.trip.begin()
	_scene.leave_life()
	_scene.notify(config["return"]["waited"])


## Vardiya kapanır, maaş ödenir, akşam başlar. Dönüş yolu ya atlanmıştır ya da oyuncu treni kendisi getirmiştir (drove).
func finish_shift(drove := false) -> void:
	var began := _seconds(config["evening"])
	if phase == "return":      # gece seferinde yatan yolun kalanını uyuyarak geçer
		began = maxf(_scene.drive.clock_seconds + (0.0 if drove else 1800.0), began)
	phase = "evening"
	var base := int(_scene.data.get_ref(config["salary"]["base_ref"]))
	var bonus := int(config["salary"]["clean_bonus"]) if wrong == 0 and right > 0 else 0
	var cut := wrong * int(config["salary"]["wrong_decision"])
	var handed := reports + (1 if drove and flags.has("stowaway_reported") else 0)
	var prize := handed * int(config["salary"]["report_bonus"])
	night_prize = int(config["return"]["bonus"]) if drove else 0
	earned = base + bonus + cut + prize + night_prize
	campaign.apply_outcome({"money": earned})
	earned += tips
	_scene.begin_evening(config["home"], began)
	_curtain.color.a = 1.0
	create_tween().tween_property(_curtain, "color:a", 0.0, 1.6)
	var rows := [[tr("Vardiya ücreti"), "%d R" % base], [tr("Doğru karar: %d") % right, "+%d R" % bonus], [tr("Yanlış karar: %d") % wrong, "%d R" % cut],
		[tr("İhbar primi: %d") % handed, "+%d R" % prize], [tr("Rötar: ilk gün yazılmaz"), "0 R"]]
	if drove:
		rows.append([tr("Gece seferi primi"), "+%d R" % night_prize])
	rows.append([tr("Eline geçen"), "%d R" % (earned - tips)])
	_show({"title": "MAAŞ PUSULASI", "paper": true, "sub": tr("Korvan · %s") % _scene.drive.clock_text(), "rows": rows, "buttons": [{"id": "close", "text": "Zarfı al"}]})


## Şehirdeki tezgâhlar ve kapılar. Dükkânların içi oyuncu yaklaşınca kurulur; tezgâhı kurulur kurulmaz takılır.
func _open_town() -> void:
	var station: DKStation = _scene.world.station(config["home"])
	if station == null:
		return
	var root := station.get_node_or_null("Life")
	if root == null:
		root = Node3D.new()
		root.name = "Life"
		station.add_child(root)
	for place in config["places"]:
		if root.has_node("Place_" + str(place["id"])):
			continue
		if place.has("shop"):
			var shop := station.shop(place["shop"])
			if shop == null or not shop.furnished:
				continue
			var bar := shop.transform * shop.counter
			_offer_at(root, place, bar.get_center(), bar.size)
		else:
			var at: Array = place["at"]
			var size: Array = place["size"]
			_offer_at(root, place, Vector3(at[0], at[1] + DKStationBuilder.GROUND, at[2]), Vector3(size[0], size[1], size[2]))


func _offer_at(root: Node3D, place: Dictionary, at: Vector3, size: Vector3) -> void:
	var title: String = place["name"]
	var ask := "%s: alışveriş" if place.has("shop") else "%s: gir"
	var spot := DKInteractable.create(root, at, size, func() -> String: return tr(ask) % tr(title))
	spot.name = "Place_" + str(place["id"])
	spot.collision_layer = DKInteractable.TALK_LAYER
	spot.used.connect(func(steps: int) -> void:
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
		var once: bool = offer.has("item") or offer.has("send") or offer.get("once", false)
		var bought: bool = flags.has(offer["id"]) and once
		var words := tr(offer["name"]) if offer.has("send") else "%s · %d R" % [tr(offer["name"]), int(offer["cost"])]
		var full: bool = offer.has("wager") and lost + int(offer["cost"]) > int(config["plan"]["gambling"]["max_loss_per_night"])
		buttons.append({"id": offer["id"], "text": words + (" · " + tr("alındı") if bought and offer.has("item") else ""), "off": bought or full or int(offer["cost"]) > money()})
	buttons.append({"id": "close", "text": "Çık"})
	_show({"title": _place["name"], "sub": tr("Cebinde %d R") % money(), "body": [_place["text"] if said == "" else said], "buttons": buttons})


func buy(id: String) -> void:
	for offer in _place.get("offers", []):
		if offer["id"] != id or int(offer["cost"]) > money():
			continue
		if offer.get("fade", false):
			darken(func() -> void: _serve(offer))
		else:
			_serve(offer)


func _serve(offer: Dictionary) -> void:
	var line: String = offer["line"]
	if offer.has("lines"):
		var turn := int(flags.get("turn_" + str(offer["id"]), 0))
		line = offer["lines"][turn % offer["lines"].size()]
		flags["turn_" + str(offer["id"])] = turn + 1
	if offer.has("wager"):
		line = _play(offer)
		apply({"minutes": offer["minutes"]})
	else:
		apply(offer)
	flags[offer["id"]] = true
	if offer.has("send"):
		sent += int(offer["send"])
		spent -= int(offer["cost"])
	if offer.get("meal", false):
		flags["meal"] = true
	_show_place(line)


## Bir el kâğıt. Kazanma payı masada yazılıdır; bir gecede en çok plan.gambling.max_loss_per_night kaybedilir.
func _play(offer: Dictionary) -> String:
	var stake := int(offer["cost"])
	var wager: Dictionary = offer["wager"]
	if randf() < float(wager["chance"]):
		var win := int(wager["win"]) - stake
		campaign.apply_outcome({"money": win})
		spent -= win
		lost -= win
		return tr(wager["won"]) % win
	campaign.apply_outcome({"money": -stake})
	spent += stake
	lost += stake
	return tr(wager["lost"]) % stake


## Bir seçimin sonucu: para, saat, istatistik, bayrak, ipucu, eşya, içki. Dükkânlar ve karşılaşmalar ortak kullanır.
func apply(result: Dictionary) -> void:
	if result.has("flag"):
		flags[result["flag"]] = true
	if not is_active():
		return
	var change: Dictionary = result.get("stats", {}).duplicate()
	change["money"] = int(result.get("gain", 0)) - int(result.get("cost", 0))
	if result.has("clue"):
		change["grants_clue"] = result["clue"]
	campaign.apply_outcome(change)
	spent += int(result.get("cost", 0))
	if phase == "evening":
		earned += int(result.get("gain", 0))
	else:
		tips += int(result.get("gain", 0))
	if result.has("minutes"):
		_scene.drive.clock_seconds = minf(_scene.drive.clock_seconds + float(result["minutes"]) * 60.0, MIDNIGHT)
	drunk = clampf(drunk + float(result.get("drink", 0.0)), 0.0, 1.0)
	if result.has("item") and not items.has(result["item"]):
		items.append(result["item"])
		_scene.car.home.place(result["item"])


## Ekran kararır, then çalışır, yavaşça açılır.
func darken(then: Callable) -> void:
	card.close()
	var tween := create_tween()
	tween.tween_property(_curtain, "color:a", 1.0, 0.8)
	tween.tween_interval(1.2)
	tween.tween_callback(then)
	tween.tween_property(_curtain, "color:a", 0.0, 0.9)


# --- Gece ---

## Yatak akşam iki işe yarar. true: soruyu bu sınıf sordu.
func ask_bed() -> bool:
	if phase == "return":
		_show({"title": "Yatak", "body": ["Yedek makinist arka vagonda uyukluyor. Yatarsan treni Korvan'a o götürür, prim de onun olur."],
			"buttons": [{"id": "sleep_through", "text": "Uyu, Korvan'da uyan"}, {"id": "save", "text": "Oyunu kaydet"}, {"id": "close", "text": "Daha yatma"}]})
		return true
	if phase != "evening":
		return false
	_show({"title": "Yatak", "body": ["Soba yanıyor. Dışarıda Korvan'ın lambaları tek tek sönüyor."],
		"buttons": [{"id": "sleep", "text": "Uyu, günü bitir"}, {"id": "save", "text": "Oyunu kaydet"}, {"id": "close", "text": "Daha yatma"}]})
	return true


func sleep() -> void:
	phase = "done"
	drunk = 0.0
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
		"notes": [tr(words["ate"] if flags.has("meal") else words["slept_hungry"]), tr(words["sent"]) % sent if sent > 0 else tr(words["not_sent"])] + _afterthoughts(words)},
		"buttons": [{"id": "punch", "text": "Kartı bas"}]})


## Günün iz bırakan işleri; karta en çok ikisi sığar.
func _afterthoughts(words: Dictionary) -> Array:
	var out: Array = []
	if reports > 0 or flags.has("stowaway_reported") and night_prize > 0:
		out.append(tr(words["reported"]))
	for flag in ["notebook", "lantern_passed", "lantern_left", "lantern_aboard", "stowaway_hidden"]:
		if flags.has(flag):
			out.append(tr(words[flag]))
	return out.slice(0, 2)


func _punch_card() -> void:
	card.shift.hit.connect(_scene.desk.play_stamp)
	card.shift.punch()
	card.swap_button({"id": "end", "text": "Ana menüye dön"})


# --- Kart ---

func show_card(words: Dictionary) -> void:
	_show(words)


func close_card() -> void:
	_place = {}
	card.close()
	_scene.leave_life()


func _show(words: Dictionary) -> void:
	_scene.enter_life()
	card.open(words)


func _on_picked(id: String) -> void:
	match id:
		"close":
			close_card()
		"sign", "sleep_through":
			card.close()
			finish_shift()
		"sign_night":
			card.close()
			finish_shift(true)
		"drive_back":
			card.close()
			begin_return()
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
			if _scene.encounters.is_open():
				_scene.encounters.choose(id)
			else:
				buy(id)


func _seconds(clock: String) -> float:
	var parts := clock.split(":")
	return (int(parts[0]) * 60 + int(parts[1])) * 60.0
