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
			"upgrades_and_events", "days_config", "world_arc", "route_map"]:
		_check(not (data.get(key) as Dictionary).is_empty(), "data/%s yüklendi" % key)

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
	_check(_count_berths(gen, []) == 8, "8 ranza kullanılabilir")
	_check(_count_berths(gen, [1]) == 6, "askerlerle 6 ranza")
	_check(_count_berths(gen, [1, 4]) == 4, "askerler + el koyma: 4 ranza")

	var state := DKCampaignState.new(data)
	state.apply_outcome({"money": 150, "suspicion": 1, "bribes_taken": 1, "news_flag": "mila_passed"})
	state.apply_outcome({"yuri_trust": 1, "grants_clue": "CLUE_YURI_VILLAGE_NAME"})
	var flags := state.end_day()
	var paper := gen.build_newspaper_issue(1, "steppe", flags, {"first_name": "Mila", "last_name": "Orska"})
	_check(str(paper.get("main_headline", "")) != "", "gazete manşeti: %s" % str(paper.get("main_headline", "")))
	_check(str(state.resolve_ending()) != "", "final çözümlendi: %s" % str(state.resolve_ending()))

	state.stats["yuri_trust"] = 3
	state.stats["mystery_clues"] = 5
	state.stats["final_switch"] = "rusted_line"
	_check(state.resolve_ending() == "going_home", "Eve Dönüş finali final_switch ile açılıyor")

	data.free()
	print("\n%s" % ("TÜM TESTLER GEÇTİ" if _failures == 0 else "%d TEST BAŞARISIZ" % _failures))
	quit(0 if _failures == 0 else 1)


func _count_berths(gen: DKPassengerGenerator, blocked: Array) -> int:
	var occupied: Array = []
	while occupied.size() < 8:
		var b := gen.allocate_berth(occupied, blocked)
		if b.x < 0:
			break
		occupied.append("%d:%d" % [b.x, b.y])
	return occupied.size()


func _check(ok: bool, label: String) -> void:
	print(("  [OK]   " if ok else "  [HATA] ") + label)
	if not ok:
		_failures += 1
