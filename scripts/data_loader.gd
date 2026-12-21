class_name DKDataLoader
extends Node
## Km 64 — res://data/*.json dosyalarını yükleyen Autoload.
## Project Settings → Globals → Autoload: res://scripts/data_loader.gd, ad: DataLoader

const DATA_DIR := "res://data/"

var names_pool: Dictionary = {}
var error_excuses: Dictionary = {}
var story_intro: Dictionary = {}
var newspapers: Dictionary = {}
var upgrades_and_events: Dictionary = {}
var days_config: Dictionary = {}
var world_arc: Dictionary = {}
var route_map: Dictionary = {}


func _ready() -> void:
	load_all()


func load_all() -> void:
	names_pool = _load_json("names_pool.json")
	error_excuses = _load_json("error_excuses.json")
	story_intro = _load_json("passengers_story_intro.json")
	newspapers = _load_json("newspapers.json")
	upgrades_and_events = _load_json("upgrades_and_events.json")
	days_config = _load_json("days_config.json")
	world_arc = _load_json("world_arc.json")
	route_map = _load_json("route_map.json")


## "economy_defaults.suspicion_thresholds.arrest" gibi noktalı yolları upgrades_and_events içinde çözer.
func get_ref(path: String, root: Dictionary = {}) -> Variant:
	var node: Variant = root if not root.is_empty() else upgrades_and_events
	for key in path.split("."):
		if typeof(node) != TYPE_DICTIONARY or not (node as Dictionary).has(key):
			push_warning("Km 64 DataLoader: referans bulunamadı -> %s" % path)
			return null
		node = (node as Dictionary)[key]
	return node


## Bir hafta için hattaki köyler arasından [from_km, to_km] aralığında olanları döndürür (ERR_ORIGIN_CLAIM).
func settlements_between(from_km: float, to_km: float) -> Array:
	var out: Array = []
	for s in route_map.get("trackside_settlements", []):
		var km: float = float(s.get("km", -1))
		if km >= minf(from_km, to_km) and km <= maxf(from_km, to_km):
			out.append(s)
	return out


func station_km(code: String) -> float:
	for st in route_map.get("stations", []):
		if str(st.get("code", "")) == code:
			return float(st.get("km", 0))
	return -1.0


## Haftanın config sözlüğü (days_config.weeks içinden).
func get_week(week_num: int) -> Dictionary:
	for w in days_config.get("weeks", []):
		if int(w.get("week", -1)) == week_num:
			return w
	return {}


## Günün bölüm ayarı. days_config.day_overrides (ör. öğrenme günleri) varsa üzerine yazılır.
func get_week_for_day(day_num: int) -> Dictionary:
	var weeks: Array = days_config.get("weeks", [])
	var base: Dictionary = weeks.back() if not weeks.is_empty() else {}
	for w in weeks:
		if _day_in_range(day_num, w.get("days", [1, 7])):
			base = w
			break
	var result: Dictionary = base.duplicate(true)
	for o in days_config.get("day_overrides", []):
		if _day_in_range(day_num, o.get("days", [0, 0])):
			for key in o.keys():
				if key != "days" and key != "title":
					result[key] = o[key]
	return result


## İlk 6 günün elle yazılmış günü (genelge, hikâye yolcusu). Yoksa boş sözlük.
func get_story_day(day_num: int) -> Dictionary:
	for d in story_intro.get("days", []):
		if int(d.get("day", -1)) == day_num:
			return d
	return {}


func _day_in_range(day_num: int, day_range: Array) -> bool:
	return day_num >= int(day_range[0]) and day_num <= int(day_range[1])


func _load_json(filename: String) -> Dictionary:
	var path: String = DATA_DIR + filename
	if not FileAccess.file_exists(path):
		push_error("Km 64 DataLoader: dosya bulunamadı -> %s" % path)
		return {}

	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Km 64 DataLoader: dosya açılamadı -> %s (err=%d)" % [path, FileAccess.get_open_error()])
		return {}

	var raw_text: String = file.get_as_text()
	file.close()

	var json := JSON.new()
	var err: Error = json.parse(raw_text)
	if err != OK:
		push_error("JSON hatası (%s) satır %d: %s" % [filename, json.get_error_line(), json.get_error_message()])
		return {}

	if typeof(json.data) != TYPE_DICTIONARY:
		push_error("JSON kökü Dictionary değil: %s" % filename)
		return {}

	return json.data
