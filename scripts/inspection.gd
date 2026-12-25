class_name DKInspection
extends RefCounted
## Kapıda soru ve bavul: yolcunun cevaplarını ve bavulunun içini kurar. Metinler data/inspection.json içindedir.
## Aynı yolcu aynı soruya hep aynı cevabı verir. Hatalar cevaplara sızar, yasak eşya bavul sorusunda kendini belli eder.

const BAG_LIMIT := Vector2i(4, 6)      ## bavuldaki parça sayısı, en az ve en çok

var config: Dictionary


func _init() -> void:
	config = JSON.parse_string(FileAccess.get_file_as_string("res://data/inspection.json"))


## Yolcuya bavulunu verir. Belgeleri temiz olan yolcu, gününe ve türüne göre yasak eşya taşıyabilir.
func prepare(passenger: Dictionary, day: int, allow_contraband := true) -> void:
	if passenger.has("bag"):
		return
	var rng := _rng(passenger, "bag")
	var type := str(passenger["archetype"])
	var kind := str(passenger.get("visuals", {}).get("luggage", "none"))
	var items: Array = []
	if kind != "none":
		var pool: Array = config["packing"].get(type, config["packing"]["citizen"]).duplicate()
		for i in mini(rng.randi_range(BAG_LIMIT.x, BAG_LIMIT.y), pool.size()):
			items.append(pool.pop_at(rng.randi() % pool.size()))
	var rule: Dictionary = config["contraband"]
	var carries: bool = allow_contraband and not items.is_empty() and day >= int(rule["min_day"]) and not passenger.get("is_story", false) \
		and not passenger["has_error"] and not is_exempt(passenger) and rng.randf() < float(rule["chance"].get(type, 0.0))
	if carries:
		var item: String = config["banned"][rng.randi() % config["banned"].size()]
		items.insert(rng.randi() % items.size(), item)
		passenger["has_error"] = true
		passenger["errors"].append({
			"error_id": rule["error_id"], "layer": "luggage", "question": rule["question"], "excuse": rule["excuse"], "expected": "", "actual": item,
			"penalty_if_approved": int(rule["penalty_if_approved"]), "reward_if_rejected": int(rule["reward_if_rejected"]),
			"reward_if_reported": 0, "suspicion_if_approved": int(rule["suspicion_if_approved"])})
	var nervous: bool = carries or (not items.is_empty() and not passenger.get("is_story", false) and rng.randf() < float(rule["nervous_when_clean"]))
	passenger["bag"] = {"kind": kind, "items": items, "nervous": nervous}


## Bakanlık kartı taşıyanın çantası aranmaz.
func is_exempt(passenger: Dictionary) -> bool:
	return passenger.get("ministry_pass", {}).get("baggage_exempt", false)


func can_search(passenger: Dictionary) -> bool:
	return not is_exempt(passenger) and not passenger["bag"]["items"].is_empty()


func answer(passenger: Dictionary, question: String) -> String:
	var said: Dictionary = passenger.get("dialogue", {})
	var lines: Dictionary = config["answers"]
	var card: Dictionary = passenger.get("residence_card", passenger.get("foreign_permit", {}))
	var year := int(str(card.get("dob", "01.01.1950")).get_slice(".", 2))
	var values := {
		"destination": passenger.get("spoken_destination", passenger["exit_station"]),
		"origin": card.get("registered_city", passenger["board_station"]),
		"country": card.get("country", ""), "claimed": passenger.get("claimed_origin", ""), "year": year, "wrong_year": year + (9 if hash(passenger["id"]) % 2 == 0 else -8),
		"bag": config["bags"].get(passenger["bag"]["kind"], "")}
	var options: Array = []
	match question:
		"origin":
			if said.has("ask_registered_city"):
				return said["ask_registered_city"]
			options = lines["origin_claimed" if values["claimed"] != "" else "origin_foreign" if passenger.has("foreign_permit") else "origin"]
		"birth":
			options = lines["birth_wrong" if _has_error(passenger, "ERR_PHOTO_MISMATCH") else "birth"]
		"purpose":
			options = lines["purpose"].get(passenger["archetype"], lines["purpose"]["citizen"])
		"destination":
			if said.has("platform_ask_destination"):
				return said["platform_ask_destination"]
			options = lines["destination"]
		"luggage", "open_bag":
			if question == "open_bag" and said.has("order_open_bag"):
				return said["order_open_bag"]
			var mood := "yes"
			if is_exempt(passenger):
				mood = "exempt"
			elif passenger["bag"]["items"].is_empty():
				mood = "none"
			elif passenger["bag"]["nervous"]:
				mood = "nervous"
			options = lines[question][mood]
	var text := str(options[_rng(passenger, question).randi() % options.size()]).format(values)
	return text.left(1).to_upper() + text.substr(1)


func _has_error(passenger: Dictionary, id: String) -> bool:
	return passenger["errors"].any(func(e: Dictionary) -> bool: return e["error_id"] == id)


func _rng(passenger: Dictionary, salt: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([passenger["id"], passenger["travel_slip"]["serial_no"], salt])
	return rng
