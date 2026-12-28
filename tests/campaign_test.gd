extends SceneTree
## Km 64 — 35 günün tutarlılığı: her günün mektubu, haberi ve seferi var mı, adı geçen sahne, adım, kişi, gar ve fotoğraf bulunuyor mu,
## istenen bayrağı bir yerde veren var mı, tek finalin sahnesi ve son gazetesi hazır mı,
## Yeni Şehir zinciri (yeni_sehir.json) akışla tutuyor mu?
## Çalıştırma (proje kökünden): godot --headless --script res://tests/campaign_test.gd

var _failures := 0
var _given := {}
var _wanted := {}


func _initialize() -> void:
	var book: Dictionary = _json("campaign")
	var scenes: Dictionary = _json("story_scenes")
	var loader := DKDataLoader.new()
	loader.load_all()
	var used := {"warning": true, "inspector": true}
	for file in ["campaign", "story_scenes", "road_meetings", "encounters", "town_life", "life", "upgrades_and_events", "error_excuses", "passengers_story_intro"]:
		if FileAccess.file_exists("res://data/%s.json" % file):
			_flags(_json(file), file)
	for day in range(1, 36):
		var today: Dictionary = book["days"].get(str(day), {})
		var calls := _calls(loader, day)
		_check(not calls.is_empty(), "Gün %d: sefer yok" % day)
		_check(day == 1 or today.has("letter") or book["days"].get(str(day - 1), {}).has("letter") or day == 2, "Gün %d: iki gündür mektup yok" % day)
		_check(day == 1 or not today.get("news", []).is_empty(), "Gün %d: haber yok" % day)
		for entry in today.get("scenes", []):
			used[entry["id"]] = true
			_check(scenes.has(entry["id"]), "Gün %d: %s sahnesi yazılmamış" % [day, entry["id"]])
			_check(not entry.has("station") or calls.has(entry["station"]) or entry["station"] == "KORVAN", "Gün %d: %s sahnesinin garı %s seferde yok" % [day, entry["id"], entry.get("station", "")])
		for entry in today.get("passengers", []):
			_check(book["people"].has(entry["person"]), "Gün %d: %s kim, yazmıyor" % [day, entry["person"]])
			_check(calls.has(entry["board"]) and calls.has(entry["exit"]) and calls.find(entry["board"]) < calls.find(entry["exit"]), "Gün %d: %s %s garından %s garına gidemez" % [day, entry["person"], entry["board"], entry["exit"]])
		for news in today.get("news", []):
			_check(not news.has("photo") or ResourceLoader.exists("res://assets/newspaper/%s.png" % news["photo"]), "Gün %d: gazete fotoğrafı %s yok" % [day, news.get("photo", "")])
	for file in ["story_scenes", "road_meetings"]:
		var all := _json(file)
		for id in all:
			if id != "meta" and all[id] is Dictionary and all[id].has("start"):
				_steps(id, all[id])
	for ending in _json("upgrades_and_events")["endings"]:
		used["end_" + ending["id"]] = true
		_check(scenes.has("end_" + ending["id"]), "%s finalinin sahnesi yok" % ending["id"])
		_check(_json("newspapers").values().any(func(part: Variant) -> bool: return part is Dictionary and part.has(ending["id"])), "%s finalinin gazetesi yok" % ending["id"])
	_new_city(book, scenes)
	for id in scenes:
		if id != "meta" and not used.has(id):
			print("  not: %s sahnesi gün listesinde geçmiyor" % id)
	for flag in _wanted:
		_check(_given.has(flag) or _in_code(flag), "%s bayrağı isteniyor (%s) ama hiçbir yerde verilmiyor" % [flag, _wanted[flag]])
	loader.free()
	print("\n%s" % ("TÜM TESTLER GEÇTİ" if _failures == 0 else "%d TEST BAŞARISIZ" % _failures))
	quit(0 if _failures == 0 else 1)


## Kura vagonlarının toplamı tutuyor mu; her iz ve baskı yazıldığı günün akışında var mı, sırası geriye gidiyor mu?
func _new_city(book: Dictionary, scenes: Dictionary) -> void:
	var city := _json("yeni_sehir")
	var total := 0
	for wagon in city["lottery_wagons"]:
		total += int(wagon["count"])
		_check(scenes.has(wagon["scene"]), "Yeni Şehir: %s sahnesi yok" % wagon["scene"])
		if not wagon.get("final", false):
			_check(int(wagon["total"]) == total, "Yeni Şehir: %d. kura vagonunda toplam %d olmalı" % [wagon["n"], total])
			_on_day(book, wagon)
	var last := 0
	for clue in city["trail"]:
		_check(int(clue["day"]) > last and int(clue["pressure"]["day"]) >= int(clue["day"]), "Yeni Şehir: %s izinin sırası bozuk" % clue["id"])
		last = int(clue["day"])
		_on_day(book, clue)
		_on_day(book, clue["pressure"])


func _on_day(book: Dictionary, part: Dictionary) -> void:
	var listed: Array = book["days"][str(int(part["day"]))].get("scenes", [])
	_check(listed.any(func(entry: Dictionary) -> bool: return entry["id"] == part["scene"]), "Yeni Şehir: %s Gün %d akışında yok" % [part["scene"], part["day"]])


## Her adımın seçimi var, her "to" bir adıma gider, her adıma ulaşılır.
func _steps(id: String, steps: Dictionary) -> void:
	var reached := {"start": true}
	for name in steps:
		var step: Variant = steps[name]
		if not step is Dictionary or not step.has("choices"):
			continue
		_check(not step["choices"].is_empty(), "%s/%s: seçim yok" % [id, name])
		_check(step["choices"].any(func(c: Dictionary) -> bool: return not c.has("if") and not c.has("stat") and not c.has("owns") and int(c.get("cost", 0)) == 0), "%s/%s: parasız ve koşulsuz çıkış yok" % [id, name])
		for choice in step["choices"]:
			if choice.has("to"):
				reached[choice["to"]] = true
				_check(steps.has(choice["to"]), "%s/%s: %s adımı yok" % [id, name, choice["to"]])
	for name in steps:
		if steps[name] is Dictionary and steps[name].has("choices"):
			_check(reached.has(name), "%s/%s adımına ulaşılmıyor" % [id, name])


func _flags(value: Variant, from: String) -> void:
	if value is Array:
		for part in value:
			_flags(part, from)
	elif value is Dictionary:
		for key in value:
			if key in ["flag", "news_flag", "clue", "grants_clue", "item", "reward_keepsake"]:
				for flag in value[key] if value[key] is Array else [value[key]]:
					_given[str(flag)] = true
			elif key in ["if", "unless"]:
				for flag in value[key] if value[key] is Array else [value[key]]:
					_wanted[str(flag)] = from
			else:
				_flags(value[key], from)


## Bayrağı koddaki bir olay da verebilir (ihtar, müfettiş, makas).
func _in_code(flag: String) -> bool:
	for path in DirAccess.get_files_at("res://scripts"):
		if path.ends_with(".gd") and FileAccess.get_file_as_string("res://scripts/" + path).contains("\"%s\"" % flag):
			return true
	return false


func _calls(loader: DKDataLoader, day: int) -> Array:
	var week: Dictionary = loader.get_week_for_day(day)
	if week.has("calls"):
		return week["calls"]
	for service in loader.route_map["weekly_service"]:
		if int(service["week"]) == int(week["week"]):
			return service["calls"]
	return []


func _json(file: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % file))


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("  HATA  ", what)
