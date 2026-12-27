extends SceneTree
## Km 64 — çeviriler: ekrana yazılan her metnin İngilizcesi ve Almancası var mı, biçim işaretleri aynı mı?
## Dünyanın içindeki yazılar (belgeler, tabelalar, insanların sözleri) bilerek Türkçedir.
## Çalıştırma: godot --headless --script res://tests/language_test.gd

const SCREENS := ["train_test_scene", "comforts", "hand_items", "train_car", "cab_radio", "cab_panel", "sidearm", "pause_menu", "settings", "settings_card",
	"title_screen", "map_menu", "desk_papers", "question_menu", "stamp_menu", "station", "boarding", "train_drive", "tutorial", "newsreel", "train_home", "train_systems", "line_scenery", "life_day", "life_card", "shift_card", "quiet_hud", "save_card",
	"aim_ring", "bag_view", "inspect_view", "atmosphere", "curtain", "shop", "encounters", "return_trip"]
const IN_WORLD := ["Sol tık: ", "Sayı %d", "%s, lütfen.", " %s köyünden kızakla geldim.", "MV-761 İDARESİ", "Onaylı nüsha. Haritada olmayan yer yoktur.", "ÇAY · KAHVE", "Türkçe", "TÜNEL · 300 m", "Memur bey! Soban yanıyor mu? Benimki söndü.", "Korvan'a daha var mı?", "Ellerimi ısıtıyorum. Orada lazım olacaklar.", "GÜZEL MANZARA\\n→", "ŞUBAT\\n1977"]

var _failures: int = 0


func _initialize() -> void:
	var table: Dictionary = _json("translations")
	var needed := {}
	var called := RegEx.create_from_string("\\btr\\(\"([^\"]+)\"")
	var turkish := RegEx.create_from_string("\"([^\"]*[çğıöşüÇĞİÖŞÜ][^\"]*)\"")
	for file in DirAccess.get_files_at("res://scripts"):
		if not file.ends_with(".gd"):
			continue
		for line in FileAccess.get_file_as_string("res://scripts/" + file).split("\n"):
			if line.strip_edges().begins_with("#"):
				continue
			for found in called.search_all(line):
				needed[found.get_string(1)] = file
			if SCREENS.has(file.get_basename()):
				for found in turkish.search_all(line.get_slice(" ## ", 0)):
					needed[found.get_string(1)] = file
	for row in DKRouteChart.ROWS:
		needed[row["name"]] = "route_chart"
	for text in DKSettings.NAMES.values() + DKTitleScreen.ENTRIES.values() + DKPauseMenu.LABELS.values() + DKMapMenu.NAMES.values() + DKStation.NAMES.values():
		needed[text] = "menü"
	for shot in _json("newsreel")["shots"]:
		if shot.has("text"):
			needed[shot["text"]] = "newsreel.json"
		for line in shot.get("lines", []):
			needed[line["text"]] = "newsreel.json"
		for text in shot.get("body", []) + [shot.get("title", ""), shot.get("office", ""), shot.get("stamp", "")]:
			if text != "":
				needed[text] = "newsreel.json"
	# Yaşam günü: mektup ve gazete Türkçe kalır, gerisi çevrilir
	var life := _json("life")
	for text in life["goals"].values() + life["day_end"].values():
		needed[text] = "life.json"
	for place in life["places"]:
		for text in [place["name"], place["text"]] + place["offers"].map(func(o: Dictionary) -> String: return o["name"]) + place["offers"].map(func(o: Dictionary) -> String: return o["line"]):
			if text != "":
				needed[text] = "life.json"
		for offer in place["offers"]:
			for text in offer.get("lines", []) + [offer["wager"]["won"], offer["wager"]["lost"]] if offer.has("wager") else offer.get("lines", []):
				needed[text] = "life.json"
	for key in ["waited", "noise", "seen", "stopped", "passed"]:
		needed[life["return"][key]] = "life.json"
	for step in _json("tutorial")["steps"]:
		needed[step["title"]] = "tutorial.json"
		needed[step["text"]] = "tutorial.json"
	# Bakılan şeylerin adı istemde çevrilir, okunan cümle Türkçe kalır
	var halls: Array = _json("station_life")["stations"].values().map(func(s: Dictionary) -> Dictionary: return s["hall"])
	var towns := _json("towns")
	for code in towns:
		if towns[code] is Dictionary and towns[code].has("exhibits"):
			halls.append(towns[code])
	for places in _json("town_life")["towns"].values():
		for place in places:
			for thing in [place] + place["offers"]:
				needed[thing["name"]] = "town_life.json"
	for place in halls:
		for exhibit in place.get("exhibits", {}).values():
			needed[exhibit[0]] = "bakılan"
	for group in ["home", "pictures"]:
		for thing in _json("inspectables")[group].values():
			needed[thing[0]] = "inspectables.json"
	var knock: Dictionary = _json("atmosphere")["night_knock"]
	for key in ["door_slam", "knock", "nobody"]:
		needed[knock[key]] = "atmosphere.json"
	for place in _json("route_map")["optional_stops"] + _json("route_map")["landmarks"]:
		if place.has("sign"):
			needed[place["sign"]] = "durak"
	var inspection := _json("inspection")
	for text in inspection["questions"].map(func(q: Dictionary) -> String: return q["text"]) + inspection["items"].values() \
			+ inspection["rulebook"]["asking"] + inspection["rulebook"]["checks"].map(func(c: Dictionary) -> String: return c["text"]):
		needed[text] = "inspection.json"
	for type in _json("documents")["types"]:
		needed[type["who"]] = "documents.json"
		for form in type["forms"]:
			needed[form["name"]] = "documents.json"
	for change in _json("documents")["changes"]:
		needed[change["directive_text"]] = "documents.json"
	for id in IN_WORLD:
		needed.erase(id)
	var missing: Array = needed.keys().filter(func(text: String) -> bool: return not table.has(text))
	_check(missing.is_empty(), "%d metnin hepsi çevrili %s" % [needed.size(), missing])

	var marks := RegEx.create_from_string("%[\\d.]*[sdf]")
	var broken: Array = []
	for source in table:
		for code in ["en", "de"]:
			var a := marks.search_all(source).map(func(m: RegExMatch) -> String: return m.get_string())
			var b := marks.search_all(table[source].get(code, "")).map(func(m: RegExMatch) -> String: return m.get_string())
			if a != b or table[source].get(code, "") == "":
				broken.append(source)
	_check(broken.is_empty(), "biçim işaretleri çeviride korunuyor %s" % str(broken))
	print("\n%s" % ("TÜM TESTLER GEÇTİ" if _failures == 0 else "%d TEST BAŞARISIZ" % _failures))
	quit(_failures)


func _json(name: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % name))


func _check(ok: bool, label: String) -> void:
	print(("  [OK]   " if ok else "  [HATA] ") + label)
	if not ok:
		_failures += 1
