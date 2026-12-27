class_name DKPassengerGenerator
extends RefCounted
## "Önce gerçek, sonra hata" hibrit prosedürel yolcu üreticisi + Kuzeyin Sesi gazete oluşturucu.
##
## ctx (isteğe bağlı) alanları:
##   owned_upgrades: Array[String]     -> ör. ["UPG_UV_LAMP"]; requires_upgrade kontrolü
##   dark_settlements: Array[String]   -> seyir defterinde karanlık/terk edilmiş kayıtlı, istasyonu olmayan hat kenarı köyleri
##                                        (o geceden ya da önceki gecelerden). Yolcu 'oradan geldim' der; biniş yeri değildir.
##   occupied_berths: Array[String]    -> "kompartıman:ranza" ör. ["1:1", "3:2"]; boş ranza seçimi
##   blocked_compartments: Array[int]  -> ör. [1] (Gün 29+ askerler), [4] (devletin el koyduğu geceler, Gün 15+); bu kompartımanlara yolcu yerleştirilmez

##   sex: "female" / "male"            -> yolcunun cinsiyetini belirler; yoksa rastgele
##   clean: bool                       -> hata eklenmez (hikâye yolcuları)
##   archetype: String                 -> yolcu türünü belirler
##   force_foreign: bool               -> yabancı yolcu üretir (documents.changes[].guarantee günleri için)

var data: DKDataLoader
var rng := RandomNumberGenerator.new()
var _id_counter: int = 0


func _init(data_loader: DKDataLoader, run_seed: int = -1) -> void:
	data = data_loader
	if run_seed >= 0:
		rng.seed = run_seed
	else:
		rng.randomize()


func generate_passenger(day_num: int, board_code: String, exit_code: String, ctx: Dictionary = {}) -> Dictionary:
	var week: Dictionary = data.get_week_for_day(day_num)
	var week_num: int = int(week.get("week", 1))
	var active_docs: Array = week.get("active_docs", ["travel_slip", "residence_card"])
	var date_str: String = DKCampaignCalendar.date_for_day(data.days_config, day_num)
	var year: int = DKCampaignCalendar.year_for_day(data.days_config, day_num)
	var archetype: String = _pick_archetype(week_num, week.get("archetype_weights", {}))
	archetype = str(ctx.get("archetype", archetype))
	var is_male: bool = ctx["sex"] == "male" if ctx.has("sex") else rng.randf() < 0.52

	var doc_meta: Dictionary = data.documents.get("meta", {})
	var foreign_ok: Array = doc_meta.get("foreign_archetypes", [])
	var is_foreign := false
	if active_docs.has("foreign_permit"):
		if bool(ctx.get("force_foreign", false)):
			is_foreign = true
			if not foreign_ok.has(archetype):
				archetype = "citizen"
		elif foreign_ok.has(archetype):
			is_foreign = not ctx.get("clean", false) and rng.randf() < float(doc_meta.get("foreign_share", 0.0))

	# 1) Temiz kayıt
	var names: Dictionary = data.names_pool.get("foreign", {}) if is_foreign else data.names_pool
	var first_names: Array = names.get("first_names_male" if is_male else "first_names_female", [])
	var last_names: Array = names.get("last_names", [])
	var reserved: Array = data.names_pool.get("reserved_story_names", [])
	var first_name: String = "Pavel"
	var last_name: String = "Novik"
	for _i in range(20):
		var f: String = str(_pick(first_names))
		var l: String = str(_pick(last_names))
		if not reserved.has("%s %s" % [f, l]):
			first_name = f
			last_name = l
			break

	var berth: Vector2i = allocate_berth(ctx.get("occupied_berths", []), ctx.get("blocked_compartments", []))
	_id_counter += 1

	var passenger := {
		"id": "PROC_D%02d_%03d" % [day_num, _id_counter],
		"is_story": false,
		"is_foreign": is_foreign,
		"archetype": archetype,
		"board_station": board_code,
		"exit_station": exit_code,
		"compartment": berth.x,
		"seat": berth.y,
		"has_error": false,
		"errors": [],
		"travel_slip": {
			"form": str(data.current_form("travel_slip", day_num).get("form", "")),
			"train_no": str(data.days_config.get("train", {}).get("id", "MV-761")).trim_prefix("MV-"),
			"car": 1,
			"compartment": berth.x,
			"seat": berth.y,
			"date": date_str,
			"route": "%s-%s" % [board_code, exit_code],
			"fare": "%.2f R" % _fare_for(board_code, exit_code),
			"passenger_name": _to_latin_slip_name(last_name, first_name),
			"serial_no": _make_serial(board_code),
			"back_symbol": null
		},
		"residence_card": {
			"last_name": last_name,
			"first_name": first_name,
			"dob": "%02d.%02d.%d" % [rng.randi_range(1, 28), rng.randi_range(1, 12), rng.randi_range(year - 57, year - 21)],
			"registered_city": board_code,
			"valid_until": "31.12.%d" % rng.randi_range(year + 1, year + 5),
			"stamp_status": "clean",
			"portrait_matches": true
		},
		"visuals": _roll_visuals(archetype, is_male),
		"spoken_destination": exit_code,
		"claimed_origin": "",
		"bribe_amount": 0
	}

	if is_foreign:
		var card: Dictionary = passenger["residence_card"]
		passenger.erase("residence_card")
		passenger["foreign_permit"] = {
			"form": str(data.current_form("foreign_permit", day_num).get("form", "")),
			"country": str(_pick(names.get("countries", ["Yabancı"]))),
			"last_name": last_name,
			"first_name": first_name,
			"dob": card["dob"],
			"permitted_station": exit_code,
			"stamp_status": "clean",
			"portrait_matches": true
		}

	if active_docs.has("zone_permit") and archetype != "diplomat" \
			and data.get_document("zone_permit").get("exit_stations", []).has(exit_code):
		passenger["zone_permit"] = {"zone_code": exit_code, "date": date_str, "stamp_status": "clean"}

	if archetype == "worker" and active_docs.has("duty_permit"):
		passenger["duty_permit"] = _build_duty_permit(exit_code, year)
	elif archetype == "diplomat" and active_docs.has("ministry_pass"):
		passenger["ministry_pass"] = _build_ministry_pass(year)

	# 2) Kontrollü hata enjeksiyonu
	if not ctx.get("clean", false) and rng.randf() < float(week.get("error_rate", 0.45)):
		var prev_date: String = DKCampaignCalendar.date_for_day(data.days_config, day_num - 1)
		_inject_error(passenger, day_num, prev_date, year, active_docs, ctx, bool(week.get("bribes_enabled", true)))

	return passenger


## İlk boş ranzayı döndürür (reserved_compartment ve blocked listesi hariç). Yer yoksa Vector2i(-1, -1).
func allocate_berth(occupied: Array, blocked: Array = []) -> Vector2i:
	var train: Dictionary = data.days_config.get("train", {})
	var comps: int = int(train.get("compartments", 4))
	var berths: int = int(train.get("berths_per_compartment", 2))
	var reserved: int = int(train.get("reserved_compartment", 4))
	for s in range(1, berths + 1):
		for c in range(1, comps + 1):
			if c == reserved or blocked.has(c):
				continue
			if not occupied.has("%d:%d" % [c, s]):
				return Vector2i(c, s)
	push_warning("Km 64: boş ranza kalmadı; yolcu sayısını days_config ile sınırla.")
	return Vector2i(-1, -1)


func build_newspaper_issue(day_num: int, biome: String, todays_flags: Array, context: Dictionary) -> Dictionary:
	var chosen_main: Dictionary = _pick_weighted_entry(data.newspapers.get("main_headlines", []), todays_flags)
	var chosen_side: Dictionary = _pick_weighted_entry(data.newspapers.get("side_boxes", []), todays_flags)
	if chosen_side.get("trigger_flag", null) == null:
		for notice in data.newspapers.get("document_notices", {}).get("items", []):
			if int(notice.get("day", -1)) == day_num:
				chosen_side = notice
	var weather_list: Array = data.newspapers.get("weather_reports_by_biome", {}).get(biome, ["Hat durumu stabil."])
	var meta: Dictionary = data.newspapers.get("meta", {})
	return {
		"title": str(meta.get("paper_title", "KUZEYİN SESİ")),
		"issue": int(meta.get("issue_start_number", 4108)) + (day_num - 1),
		"date": DKCampaignCalendar.date_for_day(data.days_config, day_num + 1),
		"price": str(meta.get("price_label", "5 KOPEK")),
		"main_headline": _fill_tokens(str(chosen_main.get("headline", "")), context),
		"main_body": _fill_tokens(str(chosen_main.get("body", "")), context),
		"side_label": str(chosen_side.get("label", "Bilgi")),
		"side_body": _fill_tokens(str(chosen_side.get("body", "")), context),
		"weather": str(_pick(weather_list))
	}


func _inject_error(p: Dictionary, day_num: int, prev_date_str: String, year: int, active_docs: Array, ctx: Dictionary, bribes_enabled: bool = true) -> void:
	var owned: Array = ctx.get("owned_upgrades", [])
	var dark: Array = ctx.get("dark_settlements", [])
	var candidates: Array = []
	for e in data.error_excuses.get("error_types", []):
		if int(e.get("min_day", 99)) > day_num:
			continue
		var doc_name: String = str(e.get("target_doc", ""))
		if doc_name == "changed_doc":
			if _voided_docs_of(p, day_num).is_empty():
				continue
		elif doc_name == "residence_card" and p.has("foreign_permit"):
			# Mavi izin fotoğrafsızdır
			if str(e.get("id", "")) == "ERR_PHOTO_MISMATCH" and p["foreign_permit"]["form"] == "MAVI":
				continue
		elif not active_docs.has(doc_name) or not p.has(doc_name):
			continue
		var needs: String = str(e.get("requires_upgrade", ""))
		if needs != "" and not owned.has(needs):
			continue
		if bool(e.get("requires_observation", false)) and dark.is_empty():
			continue
		candidates.append(e)
	if candidates.is_empty():
		return

	var err: Dictionary = _pick(candidates)
	# Geçiş gecelerinde eski form öne çıkar
	for e in candidates:
		if str(e.get("id", "")) == "ERR_OBSOLETE_FORM" \
				and rng.randf() < float(data.documents.get("meta", {}).get("transition_error_share", 0.5)):
			err = e
			break
	var err_id: String = str(err.get("id", ""))
	var slip: Dictionary = p["travel_slip"]
	var card: Dictionary = p["foreign_permit"] if p.has("foreign_permit") else p["residence_card"]
	var expected := ""
	var actual := ""

	match err_id:
		"ERR_DATE_EXPIRED":
			expected = str(slip["date"])
			actual = prev_date_str
			slip["date"] = actual
		"ERR_NAME_TYPO":
			expected = str(slip["passenger_name"])
			actual = _mutate_latin_name(expected)
			slip["passenger_name"] = actual
		"ERR_WRONG_TRAIN":
			expected = str(slip["train_no"])
			actual = str(_pick(err.get("wrong_numbers", ["759", "763"])))
			slip["train_no"] = actual
		"ERR_PASS_EXPIRED":
			expected = "%d+" % year
			actual = "31.12.%d" % (year - 1)
			p["duty_permit"]["valid_until"] = actual
		"ERR_PLANT_MISMATCH":
			expected = str(p["exit_station"])
			actual = "KORVAN" if expected != "KORVAN" else "TEMRA-2"
			p["duty_permit"]["city_code"] = actual
		"ERR_FORGED_STAMP":
			expected = "clean"
			actual = "forged"
			card["stamp_status"] = actual
		"ERR_PHOTO_MISMATCH":
			expected = "true"
			actual = "false"
			card["portrait_matches"] = false
		"ERR_VERBAL_DESTINATION":
			expected = str(p["exit_station"])
			actual = "TEMRA-2" if expected != "TEMRA-2" else "KORVAN"
			p["spoken_destination"] = actual
		"ERR_OBSOLETE_FORM":
			var doc_key: String = str(_pick(_voided_docs_of(p, day_num)))
			expected = str(p[doc_key]["form"])
			actual = str(data.recently_voided_form(doc_key, day_num).get("form", ""))
			p[doc_key]["form"] = actual
		"ERR_FOREIGN_STATION":
			expected = str(p["exit_station"])
			actual = "KORVAN" if expected != "KORVAN" else "TEMRA-2"
			p["foreign_permit"]["permitted_station"] = actual
		"ERR_ZONE_DATE":
			expected = str(p["zone_permit"]["date"])
			actual = prev_date_str
			p["zone_permit"]["date"] = actual
		"ERR_ORIGIN_CLAIM":
			expected = "lit_settlement"
			actual = str(_pick(dark))
			p["claimed_origin"] = actual

	var arch: String = str(p["archetype"])
	var question: String = str(err.get("player_question", ""))
	if p.has("foreign_permit"):
		question = str(err.get("player_question_foreign", question))
	var excuses_map: Dictionary = err.get("excuses", {})
	var lines: Array = excuses_map.get(arch, excuses_map.get("citizen", ["Bir yanlışlık olmuş olmalı."]))

	p["has_error"] = true
	p["errors"].append({
		"error_id": err_id,
		"layer": str(err.get("layer", "paper_vs_paper")),
		"question": _fill_tokens(question, {"claimed_origin": p["claimed_origin"]}),
		"excuse": str(_pick(lines)),
		"expected": expected,
		"actual": actual,
		"penalty_if_approved": int(err.get("penalty_if_approved", -40)),
		"reward_if_rejected": int(err.get("reward_if_rejected", 25)),
		"reward_if_reported": int(err.get("reward_if_reported", 0)),
		"suspicion_if_approved": int(err.get("suspicion_if_approved", 0))
	})

	if bribes_enabled and bool(err.get("can_offer_bribe", false)) and (arch == "smuggler" or rng.randf() < 0.25):
		var br: Array = err.get("bribe_range", [90, 150])
		p["bribe_amount"] = rng.randi_range(int(br[0]), int(br[1]))


## Yolcunun taşıdığı ve eski formu yeni geçersiz olmuş belgeler.
func _voided_docs_of(p: Dictionary, day_num: int) -> Array:
	var out: Array = []
	for key in ["travel_slip", "foreign_permit"]:
		if p.has(key) and not data.recently_voided_form(key, day_num).is_empty():
			out.append(key)
	return out


func _build_duty_permit(city_code: String, year: int) -> Dictionary:
	var chosen := {"name": "Bölge İşçi İdaresi", "workshop": "Atölye 1"}
	var matches: Array = []
	for pl in data.names_pool.get("plants_and_ministries", []):
		if str(pl.get("type", "")) == "work" and str(pl.get("city_code", "")) == city_code:
			matches.append(pl)
	if not matches.is_empty():
		chosen = _pick(matches)
	return {
		"agency": str(chosen.get("name", "")),
		"workshop": str(chosen.get("workshop", "")),
		"city_code": city_code,
		"valid_until": "31.12.%d" % year,
		"stamp_status": "clean"
	}


func _build_ministry_pass(year: int) -> Dictionary:
	var diplomatic: Array = []
	for pl in data.names_pool.get("plants_and_ministries", []):
		if str(pl.get("type", "")) == "diplomatic":
			diplomatic.append(pl)
	var chosen: Dictionary = _pick(diplomatic) if not diplomatic.is_empty() else {"name": "Ağır Sanayi Bakanlığı"}
	return {
		"agency": str(chosen.get("name", "")),
		"clearance_class": "A" if rng.randf() < 0.3 else "B",
		"baggage_exempt": true,
		"valid_until": "30.06.%d" % year,
		"stamp_status": "clean"
	}


func _roll_visuals(archetype: String, is_male: bool) -> Dictionary:
	var parts: Dictionary = data.names_pool.get("modular_visual_parts", {})
	var palettes: Array = parts.get("clothing_palettes", [])
	return {
		"sex": "male" if is_male else "female",
		"head_type": str(_pick(parts.get("head_types", ["head_round"]))),
		"hat": str(_pick(parts.get("hats_male" if is_male else "hats_female", ["ushanka_grey"]))),
		"coat": str(_pick(parts.get("coats_by_archetype", {}).get(archetype, ["coat_wool_navy"]))),
		"accessory": str(_pick(parts.get("accessories", ["none"]))),
		"luggage": str(_pick(parts.get("luggage_by_archetype", {}).get(archetype, ["cloth_satchel"]))),
		"palette": _pick(palettes) if not palettes.is_empty() else {"id": "ash_grey", "hex": "#64696C"}
	}


func _pick_archetype(week_num: int, override: Dictionary = {}) -> String:
	var table: Dictionary = override if not override.is_empty() else data.names_pool.get("archetype_weights_by_week", {}).get(str(week_num), {})
	if table.is_empty():
		return "citizen"
	var total := 0.0
	for k in table.keys():
		total += float(table[k])
	var roll: float = rng.randf() * total
	var acc := 0.0
	for k in table.keys():
		acc += float(table[k])
		if roll <= acc:
			return str(k)
	return "citizen"


func _fare_for(board_code: String, exit_code: String) -> float:
	var table: Dictionary = data.names_pool.get("fare_table", {})
	for key in ["%s|%s" % [board_code, exit_code], "%s|%s" % [exit_code, board_code]]:
		if table.has(key):
			return float(table[key])
	return snappedf(rng.randf_range(1.10, 2.50), 0.05)


func _make_serial(board_code: String) -> String:
	var cfg: Dictionary = data.names_pool.get("slip_serial", {})
	var prefix: String = str(cfg.get("prefixes", {}).get(board_code, cfg.get("default_prefix", "KV")))
	return str(cfg.get("format", "%s-%02d/%04d")) % [prefix, rng.randi_range(1, 12), rng.randi_range(1, 9999)]


func _to_latin_slip_name(last_name: String, first_name: String) -> String:
	var map := {
		"ç": "c", "Ç": "C", "ğ": "g", "Ğ": "G", "ı": "i", "İ": "I",
		"ö": "o", "Ö": "O", "ş": "s", "Ş": "S", "ü": "u", "Ü": "U"
	}
	var clean_last := last_name
	var clean_first := first_name
	for k in map.keys():
		clean_last = clean_last.replace(k, map[k])
		clean_first = clean_first.replace(k, map[k])
	return "%s %s." % [clean_last.to_upper(), clean_first.substr(0, 1).to_upper()]


func _mutate_latin_name(slip_name: String) -> String:
	var parts := slip_name.split(" ")
	var surname: String = parts[0]
	var initial: String = parts[1] if parts.size() > 1 else "A."
	var swaps := {"A": "O", "E": "I", "K": "G", "S": "Z", "O": "A", "I": "E"}
	for idx in range(surname.length() - 1, -1, -1):
		var ch: String = surname.substr(idx, 1)
		if swaps.has(ch):
			surname = surname.substr(0, idx) + str(swaps[ch]) + surname.substr(idx + 1)
			break
	if surname == parts[0]:
		surname += "N"
	return "%s %s" % [surname, initial]


func _pick_weighted_entry(entries: Array, active_flags: Array) -> Dictionary:
	var matched: Array = []
	var best_priority := -1
	var fillers: Array = []
	for item in entries:
		var flag: Variant = item.get("trigger_flag", null)
		if flag == null:
			fillers.append(item)
		elif active_flags.has(flag):
			var pr: int = int(item.get("priority", 0))
			if pr > best_priority:
				best_priority = pr
				matched = [item]
			elif pr == best_priority:
				matched.append(item)
	if not matched.is_empty():
		return _pick(matched)
	if not fillers.is_empty():
		return _pick(fillers)
	return {}


func _fill_tokens(text: String, ctx: Dictionary) -> String:
	var result := text
	for k in ctx.keys():
		result = result.replace("{%s}" % str(k), str(ctx[k]))
	return result


func _pick(arr: Array) -> Variant:
	if arr.is_empty():
		return null
	return arr[rng.randi_range(0, arr.size() - 1)]
