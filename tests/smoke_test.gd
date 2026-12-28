extends SceneTree
## Km 64 — duman testi: veri dosyaları yükleniyor mu, çekirdek sistemler çalışıyor mu?
## Çalıştırma (proje kökünden):
##   godot --headless --import
##   godot --headless --script res://tests/smoke_test.gd

var _failures: int = 0


func _init() -> void:
	var data := DKDataLoader.new()
	data.load_all()

	for key in ["names_pool", "error_excuses", "story_intro", "newspapers",
			"upgrades_and_events", "days_config", "world_arc", "route_map", "documents", "station_life", "towns"]:
		_check(not (data.get(key) as Dictionary).is_empty(), "data/%s yüklendi" % key)

	var new_city: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/yeni_sehir.json"))
	_check(new_city is Dictionary and not (new_city as Dictionary).is_empty(), "data/yeni_sehir yüklendi")

	_check(DKCampaignCalendar.date_for_day(data.days_config, 1) == "09.02.1987", "Gün 1 = 09.02.1987")
	_check(DKCampaignCalendar.date_for_day(data.days_config, 35) == "15.03.1987", "Gün 35 = 15.03.1987")
	_check(data.station_km("SEVRAK-6") == 108.0, "Sevrak-6 km 108")

	var gen := DKPassengerGenerator.new(data, 1987)
	var p := gen.generate_passenger(9, "KORVAN", "SEVRAK-6", {
		"owned_upgrades": ["UPG_UV_LAMP"],
		"dark_settlements": ["Lomka"],
		"occupied_berths": ["1:1", "2:1"],
		"blocked_compartments": [],
	})
	_check(p.has("travel_slip"), "yolcu üretildi: %s" % str(p.get("travel_slip", {}).get("passenger_name", "?")))

	# Bölümler 35 günü boşluksuz kaplıyor mu?
	var next_day := 1
	for w in data.days_config["weeks"]:
		if int(w["days"][0]) == next_day:
			next_day = int(w["days"][1]) + 1
	_check(next_day == int(data.days_config["meta"]["total_days"]) + 1 and next_day == 36, "bölümler 35 günü kaplıyor")

	# Öğrenme günleri: diplomat, kaçakçı, ajan ve rüşvet yok; Gün 1-2'de rastgele hata yok
	var calm := true
	var no_bribe := true
	for d in [1, 2, 3, 4, 5]:
		for _i in range(200):
			var q := gen.generate_passenger(d, "KORVAN", "SEVRAK-6")
			if d <= 3 and not ["citizen", "worker"].has(q["archetype"]):
				calm = false
			if d <= 2 and q["has_error"]:
				calm = false
			if q["bribe_amount"] > 0:
				no_bribe = false
	_check(calm, "öğrenme günleri sade")
	_check(no_bribe, "Gün 6'dan önce rüşvet yok")

	var story_ids: Array = []
	for d in range(1, 7):
		for sp in data.get_story_day(d).get("passengers", []):
			story_ids.append("%d:%s" % [d, sp["residence_card"]["last_name"]])
	_check(story_ids == ["1:Brodek", "2:Kova", "4:Salov", "5:Demski", "6:Orska"], "hikâye yolcuları: %s" % str(story_ids))

	# 4. Kompartıman açık: 8 ranza; askerler ya da el koyma 2 ranza düşürür
	_check(_count_berths(gen, []) == 16, "16 ranza kullanılabilir")
	_check(_count_berths(gen, [1]) == 14, "askerlerle 14 ranza")
	_check(_count_berths(gen, [1, 4]) == 12, "askerler + el koyma: 12 ranza")

	# Yuri'nin bileti, o bölümün seferinin durduğu bir istasyona kesilmiş mi?
	var yuri_exits := {}
	var yuri_stops := true
	for v in data.world_arc["yuri_thread"]["visits"]:
		if not v.has("exit"):
			continue
		yuri_exits[int(v["day"])] = v["exit"]
		var calls: Array = []
		for s in data.route_map["weekly_service"]:
			if int(s["week"]) == int(data.get_week_for_day(int(v["day"]))["week"]):
				calls = s["calls"]
		if not calls.has(v["board"]) or calls.find(v["exit"]) <= calls.find(v["board"]):
			yuri_stops = false
	_check(yuri_exits == {21: "KRASNA-7", 25: "KRASNA-7"} and yuri_stops, "Yuri'nin Bölüm 3 bileti Krasna-7, tren orada duruyor")

	_check_documents(data, gen)

	var state := DKCampaignState.new(data)
	state.apply_outcome({"money": 150, "suspicion": 1, "bribes_taken": 1, "news_flag": "mila_passed"})
	state.apply_outcome({"yuri_trust": 1, "grants_clue": "CLUE_YURI_VILLAGE_NAME"})
	var flags := state.end_day()
	var paper := gen.build_newspaper_issue(1, "steppe", flags, {"first_name": "Mila", "last_name": "Orska"})
	_check(str(paper.get("main_headline", "")) != "", "gazete manşeti: %s" % str(paper.get("main_headline", "")))
	_check(str(state.resolve_ending()) != "", "final çözümlendi: %s" % str(state.resolve_ending()))

	state.stats["suspicion"] = 50
	_check(not state.is_arrested(), "şüphe dolunca tutuklanma yok")
	state.stats["yuri_trust"] = 3
	state.stats["mystery_clues"] = 5
	state.stats["final_switch"] = "rusted_line"
	_check(state.resolve_ending() == "son_kura", "her durumda tek final: son kura")

	data.free()
	print("\n%s" % ("TÜM TESTLER GEÇTİ" if _failures == 0 else "%d TEST BAŞARISIZ" % _failures))
	quit(0 if _failures == 0 else 1)


func _check_documents(data: DKDataLoader, gen: DKPassengerGenerator) -> void:
	_check(data.active_docs_for_day(1) == ["travel_slip", "residence_card"], "Gün 1'de 2 belge")
	_check(data.active_docs_for_day(28).size() == 6, "Gün 28'de 6 belge türü")

	# Değişimler arasında yeterli gün var mı, forms ile uyuşuyor mu?
	var prev := -99
	var paced := true
	var gap: int = int(data.documents["meta"]["pacing"]["min_days_between_changes"])
	for c in data.documents["changes"]:
		if int(c["day"]) - prev < gap or data.current_form(c["doc"], int(c["day"])).get("form") != c["form"]:
			paced = false
		prev = int(c["day"])
	_check(paced, "belge değişimleri seyrek ve tutarlı")

	var consistent := true
	var seen := {}
	var foreign_seen := {}
	for d in range(1, 36):
		for i in range(150):
			var q := gen.generate_passenger(d, "TEMRA-2", "SEKTOR-9", {"force_foreign": i < 40, "owned_upgrades": ["UPG_UV_LAMP"]})
			var err_id: String = q["errors"][0]["error_id"] if q["has_error"] else ""
			if err_id != "":
				seen[err_id] = seen.get(err_id, []) + [d]
			if q["is_foreign"]:
				foreign_seen[d] = true
			if q.has("foreign_permit") == q.has("residence_card") or q["is_foreign"] != q.has("foreign_permit"):
				consistent = false
			if q.has("zone_permit") != (d >= 28 and q["archetype"] != "diplomat"):
				consistent = false
			for key in ["travel_slip", "foreign_permit"]:
				if q.has(key) and err_id != "ERR_OBSOLETE_FORM" and q[key]["form"] != data.current_form(key, d).get("form"):
					consistent = false
			if err_id == "ERR_PHOTO_MISMATCH" and q["is_foreign"] and d < 17:
				consistent = false
	_check(consistent, "yolcuların belgeleri güne uyuyor")
	_check(foreign_seen.keys().min() == 9, "yabancı yolcular Gün 9'da başlıyor")
	var obsolete_days := {}
	for d in seen.get("ERR_OBSOLETE_FORM", []):
		obsolete_days[d] = true
	_check(obsolete_days.keys() == [17, 18, 19, 23, 24, 25], "eski form yalnızca geçiş gecelerinde: %s" % str(obsolete_days.keys()))
	_check(seen.has("ERR_FOREIGN_STATION") and seen.has("ERR_ZONE_DATE") and seen["ERR_ZONE_DATE"].min() >= 28, "yeni hatalar üretiliyor")
	var notice := gen.build_newspaper_issue(16, "taiga", [], {})
	_check(str(notice["side_body"]).contains("mavi"), "belge değişimi bir gece önce gazetede")


func _count_berths(gen: DKPassengerGenerator, blocked: Array) -> int:
	var occupied: Array = []
	while true:
		var b := gen.allocate_berth(occupied, blocked)
		if b.x < 0:
			break
		occupied.append("%d:%d" % [b.x, b.y])
	return occupied.size()


func _check(ok: bool, label: String) -> void:
	print(("  [OK]   " if ok else "  [HATA] ") + label)
	if not ok:
		_failures += 1
