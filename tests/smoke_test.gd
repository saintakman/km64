extends SceneTree
## Km 64 — duman testi: veri dosyaları yükleniyor mu, çekirdek sistemler çalışıyor mu?
## Çalıştırma (proje kökünden):
##   godot --headless --import
##   godot --headless --script res://tests/smoke_test.gd

var _failures: int = 0


func _init() -> void:
	var data := DKDataLoader.new()
	data.load_all()

	for key in ["names_pool", "error_excuses", "story_day1", "newspapers",
			"upgrades_and_events", "days_config", "world_arc", "route_map"]:
		_check(not (data.get(key) as Dictionary).is_empty(), "data/%s yüklendi" % key)

	_check(DKCampaignCalendar.date_for_day(data.days_config, 1) == "09.02.1987", "Gün 1 = 09.02.1987")
	_check(DKCampaignCalendar.date_for_day(data.days_config, 30) == "10.03.1987", "Gün 30 = 10.03.1987")
	_check(data.station_km("SEVRAK-6") == 108.0, "Sevrak-6 km 108")

	var gen := DKPassengerGenerator.new(data, 1987)
	var p := gen.generate_passenger(9, "KORVAN", "SEVRAK-6", {
		"owned_upgrades": ["UPG_UV_LAMP"],
		"dark_settlements": ["Lomka"],
		"occupied_berths": ["1:1", "2:1"],
		"blocked_compartments": [],
	})
	_check(p.has("travel_slip"), "yolcu üretildi: %s" % str(p.get("travel_slip", {}).get("passenger_name", "?")))

	var state := DKCampaignState.new(data)
	state.apply_outcome({"money": 150, "suspicion": 1, "bribes_taken": 1, "news_flag": "mila_passed"})
	state.apply_outcome({"yuri_trust": 1, "grants_clue": "CLUE_YURI_VILLAGE_NAME"})
	var flags := state.end_day()
	var paper := gen.build_newspaper_issue(1, "steppe", flags, {"first_name": "Mila", "last_name": "Orska"})
	_check(str(paper.get("main_headline", "")) != "", "gazete manşeti: %s" % str(paper.get("main_headline", "")))
	_check(str(state.resolve_ending()) != "", "final çözümlendi: %s" % str(state.resolve_ending()))

	data.free()
	print("\n%s" % ("TÜM TESTLER GEÇTİ" if _failures == 0 else "%d TEST BAŞARISIZ" % _failures))
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, label: String) -> void:
	print(("  [OK]   " if ok else "  [HATA] ") + label)
	if not ok:
		_failures += 1
