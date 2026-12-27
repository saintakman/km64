extends SceneTree
## Km 64 — oyunu baştan sona oynayan bot. Belge kontrolü, telsiz, karşılaşma, arıza, imza, akşam ve uyku oyuncunun kullandığı
## düğme ve kartlardan geçer; hata, takılma ve boş kalan metin raporlanır.
## Çalıştırma: godot --headless --fixed-fps 10 --script res://tools/oyun_botu.gd -- huy=memur [gun=35] [sur=1] [tohum=1] [yaz=/tmp/rapor.json]
## huy: memur (kurala uyar), merhamet (herkesi alır), kacakci (rüşvet), kuzey, iz (ipucu), safdil (hikâyedekileri geçirir), siradan (arada yanılır), umursamaz. sur=1: garların arasını atlamadan sürer.

const PATIENCE := 900                ## bir adımın ilerlemeden sürebileceği kare
## Huyların tartısı: seçimlerin sonuçlarına verilen ağırlık.
const TASTES := {
	"memur": {"state_trust": 4, "suspicion": -6, "money": 0.02, "north_line_trust": -2, "switch": "main_line"},
	"merhamet": {"humanity": 5, "north_line_trust": 1, "yuri_trust": 1, "switch": "main_line"},
	"kacakci": {"money": 0.3, "suspicion": -3, "switch": "main_line"},
	"kuzey": {"north_line_trust": 6, "clue": 3, "suspicion": -3, "switch": "side_line"},
	"iz": {"clue": 9, "yuri_trust": 6, "suspicion": -4, "switch": "rusted_line"},
	"umursamaz": {"switch": "main_line"},
	"safdil": {"humanity": 3, "suspicion": -6, "switch": "main_line"},
	"siradan": {"suspicion": -3, "switch": "main_line"},
}

var scene: Node3D
var life: DKLifeDay
var taste: Dictionary
var args := {"huy": "memur", "gun": "35", "sur": "0", "tohum": "1", "yaz": ""}
var report := {"days": [], "problems": [], "scenes": {}, "met": [], "ending": ""}
var rng := RandomNumberGenerator.new()
var _today := {}
var _asked := {}
var _clicks := 0


func _initialize() -> void:
	for word in OS.get_cmdline_user_args():
		if word.contains("="):
			args[word.get_slice("=", 0)] = word.get_slice("=", 1)
	DKSaveSlots.folder = "user://bot_%s_%s" % [args["huy"], args["tohum"]]
	taste = TASTES[args["huy"]]
	rng.seed = int(args["tohum"])
	seed(int(args["tohum"]))
	_run()


func _run() -> void:
	DKNewsreel.requested = true
	change_scene_to_file(DKTitleScreen.GAME)
	await scene_changed
	await process_frame
	scene = current_scene
	life = scene.life
	scene.film.skip()
	await _frames(5)
	scene.tutorial.stop()
	while scene.day <= int(args["gun"]) and report["ending"] == "":
		var day: int = scene.day
		_today = {"day": day, "calls": scene.calls.duplicate(), "money_in": life.money(), "scenes": [], "riders": 0, "wrong": 0}
		await _play_day()
		if report["ending"] == "" and scene.day == day:
			_problem("gün %d bitmedi, bot durdu" % day)
			break
	_finish()


func _play_day() -> void:
	await _settle()
	if life.letter().is_empty() == false:
		life.read_letter()
		await _settle()
	life.use_order()
	await _frames(2)
	if life.card.has_button("depot"):
		await _pick("depot")
		for upgrade in scene.campaign.shop_list():
			if life.money() > int(upgrade["cost"]) + 90 and life.card.has_button("up_" + upgrade["id"]) and args["huy"] != "kacakci":
				await _pick("up_" + upgrade["id"])
	await _settle()
	if life.phase == "free":
		_check_town()
		await _shop()
		life.use_order()
		await _pick("start")
		await _settle()
	var last: String = life._last_call()
	while life.phase == "shift":
		var here: String = scene.station_here()
		if here != "":
			await _work_station(here)
		if report["ending"] != "" or life.phase != "shift":
			break
		if here == last:
			if not life.can_sign():
				_problem("%s garında imza açılmıyor" % here)
				return
			life.use_order()
			await _frames(2)
			await _pick("sign_home" if life.card.has_button("sign_home") and scene.day % 3 == 0 else "sign")
			break
		if not await _drive(scene.next_call()):
			return
		if report["ending"] != "" or life._ending != "":
			break
	if life._ending == "":
		await _settle()
		if not life.phase in ["evening", "night"]:
			_problem("vardiyadan sonra evre: %s" % life.phase)
			return
		if life.phase == "evening":
			_check_town()
			await _shop()
		scene.life.ask_bed()
		await _pick("sleep")
		if not await _until(func() -> bool: return life.card.has_button("sum"), "gazete açılmadı"):
			return
		_check_words(life.card.shown)
		await _pick("sum")
		_today["money_out"] = life.money()
		_today["stats"] = life.campaign.stats.duplicate()
		_today["right"] = life.right
		_today["wrong"] = life.wrong
		_today["paid"] = life.earned
		_today["goal"] = life.goal()
		report["days"].append(_today)
		await _pick("punch")
		await _frames(10)
		await _pick("end")
		await _frames(4)
	if life._ending != "":
		await _end()


func _end() -> void:
	report["ending"] = life._ending
	if not await _until(func() -> bool:
		_answer()
		return life.card.has_button("count"), "son gazete açılmadı"):
		return
	_check_words(life.card.shown)
	report["last_paper"] = life.card.shown.get("issue", {}).get("main_headline", "")
	await _pick("count")
	_check_words(life.card.shown)
	report["count"] = life.card.shown.get("rows", [])
	if not life.card.has_button("title"):
		_problem("sonda ana menü düğmesi yok")


# --- Gar ---

func _work_station(code: String) -> void:
	if not scene.car.is_door_open():
		scene.car._use_door(1)
	await _frames(12)
	await _settle()
	if life._ending != "":
		return
	if is_instance_valid(scene.campaign.visitor) and scene.view == scene.View.WALK and not scene.encounters.is_open():
		scene.campaign.visitor.get_node("Talk").used.emit(1)
		await _settle()
	if not scene.boarding.waiting.is_empty():
		scene.player.position = scene.INSIDE_SPOT
		scene.open_desk()
		if not await _until(func() -> bool: return scene.desk.active, "%s: masa açılmadı" % code):
			return
		while not scene.boarding.waiting.is_empty() or not scene.boarding.current.is_empty() or not scene.boarding.arrest.is_empty():
			if not await _until(func() -> bool: return scene.desk.has_documents() or scene.boarding.waiting.is_empty() and scene.boarding.current.is_empty() and scene.boarding.arrest.is_empty(), "%s: sıradaki yolcu gelmedi" % code):
				return
			if scene.desk.has_documents():
				await _judge(scene.boarding.current["passenger"])
		scene.close_desk()
		await _until(func() -> bool: return scene.view == scene.View.WALK, "%s: masadan kalkılamadı" % code)
	await _settle()
	if scene.day > 1 and life.phase == "shift" and rng.randf() < 0.35:      # durakta kasabaya inmek
		_check_town()
		await _shop()


func _judge(passenger: Dictionary) -> void:
	_today["riders"] += 1
	for question in scene.questions.questions:
		scene.ask(question["id"]) if not question["id"] in ["open_bag", "report", "contraband", "bribe"] else null
	if scene.questions.questions.size() > 11:
		_problem("soru listesi taştı: %d" % scene.questions.questions.size())
	if int(passenger.get("bribe_amount", 0)) > 0 and args["huy"] == "kacakci" and int(life.campaign.stats["suspicion"]) < 5:
		scene.ask("bribe")
	var clean: bool = passenger.get("errors", []).is_empty()
	var item: String = scene.boarding.inspection.contraband_of(passenger)
	var decision := "approve" if clean and item == "" else "reject"
	match args["huy"]:
		"merhamet":
			decision = "approve"
		"kuzey", "iz", "kacakci":
			if passenger.get("is_story", false) or passenger.get("bribed", false):
				decision = _best_outcome(passenger)
		"safdil":
			if passenger.get("is_story", false):
				decision = "approve"
		"siradan":
			if rng.randf() < 0.12:
				decision = "reject" if decision == "approve" else "approve"
		"umursamaz":
			decision = "approve" if rng.randf() < 0.6 else "reject"
		"memur":
			if item != "":
				scene.boarding.report(item)
				await _frames(20)
				return
	for document in scene.desk.documents:
		if document.doc_key == "travel_slip":      # yalnızca sefer fişi damgalanır
			document.set("decision", decision)
	var was: Dictionary = scene.boarding.current
	scene.desk.hand_back_all()
	if not await _until(func() -> bool: return scene.boarding.current != was, "yolcu belgesini almadı"):
		return


func _best_outcome(passenger: Dictionary) -> String:
	var out := "approve"
	var best := -INF
	for key in passenger.get("outcomes", {}):
		var decision: String = "approve" if str(key).begins_with("approve") else "reject"
		var worth := _worth(passenger["outcomes"][key])
		if worth > best and key != "report":
			best = worth
			out = decision
	return out


# --- Yol ---

func _drive(to: String) -> bool:
	scene.car.close_door()
	await _frames(2)
	if args["sur"] == "0":
		for hop in 4:
			scene._jump_next()
			await _frames(4)
			if scene.station_here() == to:
				await _settle()
				return true
			if not await _mend():
				return false
			if life._ending != "":
				return true
		_problem("%s garına atlanamadı (Km %.1f)" % [to, scene.drive.km])
		return false
	var waited := 0
	var last_km: float = scene.drive.km
	while scene.station_here() != to:
		_answer()
		var drive: DKTrainDrive = scene.drive
		var goal := _next_halt(to)
		var gap: float = (goal - drive.km) * drive.meters_per_km()
		if gap <= scene._brake_distance() + 4.0:
			drive.lever = DKTrainDrive.BRAKE
		elif drive.lever <= DKTrainDrive.COAST or drive.is_speeding():
			drive.lever = 3 if not drive.current_zone().is_empty() else drive.notches.size() - 1
		if drive.speed_kmh < 0.3 and drive.lever == DKTrainDrive.BRAKE and gap < 45.0:
			if not await _halt():
				return false
			if life._ending != "":
				return true
		await process_frame
		waited = waited + 1 if absf(drive.km - last_km) < 0.02 else 0
		if waited == 0:
			last_km = drive.km
		if waited > PATIENCE:
			_problem("tren Km %.1f'de kaldı (kol %d, evre %s, görünüm %d)" % [drive.km, drive.lever, life.phase, scene.view])
			return false
	await _settle()
	return true


## Sıradaki duracak yer: arıza, el sallayan, durak ya da gar.
func _next_halt(to: String) -> float:
	var goal: float = scene._track_km(to)
	var book: DKCampaign = scene.campaign
	if book.hold_km() > scene.drive.km - 0.4:
		goal = minf(goal, book.hold_km())
	for entry in book.plan:
		if not book.done.has("met_" + entry["id"]) and not book.done.has("passed_" + entry["id"]) and float(entry["km"]) > scene.drive.km - 0.3 and not _asked.has(entry["id"]):
			goal = minf(goal, float(entry["km"]))
	for stop in scene.data.upgrades_and_events["optional_roadside_stops"]:
		if scene.day < int(stop["day_range"][0]) or scene.day > int(stop["day_range"][1]) or _asked.has(stop["id"]) or book.has_flag(stop["id"]):
			continue
		for place in scene.data.route_map["optional_stops"]:
			if place["id"] == stop["id"] and float(place["km"]) > scene.drive.km - 0.3:
				goal = minf(goal, float(place["km"]))
	return goal


func _halt() -> bool:
	var book: DKCampaign = scene.campaign
	await _settle()
	if book.hold_km() != INF and absf(book.hold_km() - scene.drive.km) < 0.4:
		return await _mend()
	for entry in book.plan:
		if absf(float(entry["km"]) - scene.drive.km) < 0.45 and not _asked.has(entry["id"]):
			_asked[entry["id"]] = true
			await _step_down()
			var man: Variant = book._waiting.get(entry["id"])
			if not is_instance_valid(man):
				_problem("%s yerinde yok (Km %.1f)" % [entry["id"], entry["km"]])
				continue
			man.get_node("Talk").used.emit(1)
			await _settle()
			if not book.done.has("met_" + entry["id"]):
				_problem("%s ile konuşulamadı" % entry["id"])
			report["met"].append(entry["id"])
	for stop in scene.data.upgrades_and_events["optional_roadside_stops"]:
		for place in scene.data.route_map["optional_stops"]:
			if place["id"] == stop["id"] and absf(float(place["km"]) - scene.drive.km) < 0.45 and not _asked.has(stop["id"]) and scene.day >= int(stop["day_range"][0]) and scene.day <= int(stop["day_range"][1]):
				_asked[stop["id"]] = true
				await _step_down()
				await _frames(20)
				await _settle()
				if not book.done.has("scene_" + stop["id"]) and not book.has_flag(stop["id"]):
					_problem("durak açılmadı: %s Km %.1f (%s)" % [stop["id"], scene.drive.km, scene._step_down_block()])
	scene.player.position = scene.INSIDE_SPOT
	scene.car.close_door()
	await _frames(3)
	scene.drive.lever = 4
	await _frames(20)
	return true


func _step_down() -> void:
	if not scene.car.is_door_open():
		scene.car._use_door(1)
	await _frames(6)
	if not scene.car.is_door_open():
		_problem("Km %.1f'de kapı açılmıyor: %s" % [scene.drive.km, scene._step_down_block()])
	scene.player.position = Vector3(3.6, DKWorldScroller.GROUND_Y + 0.05, -5.0)
	await _frames(6)


func _mend() -> bool:
	var book: DKCampaign = scene.campaign
	if book.fault.is_empty():
		_problem("Km %.1f'de duruldu ama arıza yok" % scene.drive.km)
		return false
	await _frames(6)
	await _step_down()
	for turn in 9:
		if book.fault.is_empty():
			break
		book.turn_lever()
		await _frames(6)
		await _settle()
	if not book.fault.is_empty():
		_problem("Gün %d Km %.1f makası çevrilemedi" % [scene.day, scene.drive.km])
		return false
	scene.player.position = scene.INSIDE_SPOT
	scene.car.close_door()
	await _frames(4)
	if args["sur"] == "1":
		scene.drive.lever = 4
	return true


# --- Kasaba ---

func _check_town() -> void:
	if not life.is_town_open():
		_problem("%s kasabası kapalı" % life.town)
	if life.places().is_empty():
		_problem("%s kasabasında açık yer yok" % life.town)
	_today["town"] = life.town
	_today["places"] = life.places().map(func(p: Dictionary) -> String: return p["id"])


## Karnını doyurur, köye para yollar, gerisini huyuna göre harcar.
func _shop() -> void:
	for place in life.places():
		life.visit(place["id"])
		await _frames(1)
		_check_words(life.card.shown)
		for offer in place["offers"]:
			if not life._is_on_sale(offer) or offer.has("wager") or not life.card.has_button(offer["id"]):
				continue
			var cost := int(offer["cost"])
			var wanted: bool = offer.get("meal", false) and not life.flags.has("meal") or offer.has("send") and life.money() > 60 and life.sent == 0 and args["huy"] != "kacakci" or offer.has("clue") or offer.has("item") and life.money() > 160
			if wanted and life.money() >= cost:
				life.buy(offer["id"])
				await _until(func() -> bool: return life.card.visible, "%s: satın alınca kart kapandı" % offer["id"])
		life.close_card()
		await _frames(1)


# --- Kartlar ---

## Açık kart, bekleyen sahne ve kararan ekran bitene kadar bekler; karşılaşmalara cevap verir.
func _settle() -> void:
	var waited := 0
	var still := 0
	while still < 4:
		await process_frame
		waited += 1
		if waited > PATIENCE:
			_problem("kart kapanmadı: %s" % str(life.card.shown.get("title", "?")))
			return
		_answer()
		if life._ending != "" and life.card.has_button("count"):
			return
		still = still + 1 if not scene.campaign.is_busy() and scene.view == scene.View.WALK and not life.card.visible and life._curtain.color.a < 0.05 else 0


func _answer() -> void:
	if not life.card.visible:
		return
	if scene.encounters.is_open():
		_choose()
	elif life.card.has_button("close"):
		_check_words(life.card.shown)
		life.card.press("close")


func _choose() -> void:
	var id: String = scene.encounters.scene_id
	var step: Dictionary = scene.encounters._step
	_check_words(life.card.shown)
	if not _today["scenes"].has(id):
		_today["scenes"].append(id)
		report["scenes"][id] = scene.day
		_clicks = 0
	_clicks += 1
	if _clicks > 30:
		_problem("%s sahnesi bitmiyor" % id)
	var best := -1
	var worth := -INF
	for i in step["choices"].size():
		var button := "choice%d" % i
		if not life.card.has_button(button) or int(step["choices"][i].get("cost", 0)) > life.money():
			continue
		var value := _choice_worth(id, step["choices"][i], 0) + rng.randf() * 0.5 - (4.0 if _clicks > 8 and step["choices"][i].has("to") else 0.0)
		if value > worth:
			worth = value
			best = i
	if best < 0:
		_problem("%s sahnesinde basılacak düğme yok" % id)
		life.card.press("choice0")
		return
	life.card.press("choice%d" % best)


## Seçimin ve götürdüğü adımların en iyi sonucu.
func _choice_worth(id: String, choice: Dictionary, depth: int) -> float:
	var value := _worth(choice)
	if choice.has("switch"):
		value += 100.0 if choice["switch"] == taste.get("switch", "") else 0.0
	if choice.has("to") and depth < 4:
		var best := -INF
		for next in scene.encounters.config[id][choice["to"]]["choices"]:
			if scene.encounters._fits(next):
				best = maxf(best, _choice_worth(id, next, depth + 1))
		value += best if best > -INF else 0.0
	return value


func _worth(result: Dictionary) -> float:
	var value := 0.0
	for key in taste:
		if key is String and key != "switch" and key != "clue":
			value += float(result.get(key, 0)) * float(taste[key]) + float(result.get("stats", {}).get(key, 0)) * float(taste[key])
	value += (float(result.get("gain", 0)) - float(result.get("cost", 0))) * float(taste.get("money", 0.0))
	if result.has("clue") or result.has("grants_clue"):
		value += float(taste.get("clue", 0))
	return value


func _pick(button: String) -> void:
	if not await _until(func() -> bool: return life.card.visible and life.card.has_button(button), "'%s' düğmesi çıkmadı" % button):
		return
	life.card.press(button)
	await _frames(2)


## Kartta doldurulmamış kalıp ya da boş satır kalmasın; gazete şeride taşmasın.
func _check_words(shown: Dictionary) -> void:
	var text := JSON.stringify(shown)
	for bad in ["{", "%d", "%s", "<null>"]:
		if bad == "{":
			for part in ["{last", "{first", "{origin", "{destination", "{item", "{name"]:
				if text.contains(part):
					_problem("doldurulmamış kalıp %s: %s" % [part, str(shown.get("title", shown.get("issue", {}).get("main_headline", "?")))])
		elif text.contains(bad):
			_problem("kartta %s kaldı: %s" % [bad, str(shown.get("title", "?"))])


# --- Yardımcı ---

func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _until(ready: Callable, complaint: String) -> bool:
	for i in PATIENCE:
		if ready.call():
			return true
		await process_frame
	_problem(complaint)
	return false


func _problem(text: String) -> void:
	var line := "Gün %d: %s" % [scene.day, text]
	if not report["problems"].has(line):
		report["problems"].append(line)
		print("  [SORUN] ", line)


func _finish() -> void:
	for day in report["days"]:
		print("Gün %2d %-26s %3d R → %3d R  maaş %3d  yolcu %d/%d  şüphe %d devlet %d kuzey %d insan %d yuri %d ipucu %d  %s  %s" % [day["day"], " ".join(day["calls"]), day["money_in"], day["money_out"], day["paid"],
			day["right"], day["wrong"], day["stats"]["suspicion"], day["stats"]["state_trust"], day["stats"]["north_line_trust"], day["stats"]["humanity"], day["stats"]["yuri_trust"], day["stats"]["mystery_clues"], day.get("town", ""), ",".join(day["scenes"])])
	print("FİNAL: %s · %s" % [report["ending"], report.get("last_paper", "")])
	print("SORUN: %d" % report["problems"].size())
	if args["yaz"] != "":
		FileAccess.open(args["yaz"], FileAccess.WRITE).store_string(JSON.stringify(report, " "))
	quit(mini(report["problems"].size(), 100))
