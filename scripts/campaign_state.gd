class_name DKCampaignState
extends RefCounted
## Kampanya istatistikleri, ipucu defteri, şüphe azalması ve final seçimi.

var data: DKDataLoader
var day: int = 1
var stats := {
	"money": 0,
	"suspicion": 0,
	"state_trust": 0,
	"north_line_trust": 0,
	"humanity": 0,
	"yuri_trust": 0,
	"bribes_taken": 0,
	"saboteurs_approved": 0,
	"mystery_clues": 0,
	"final_switch": ""
}
var clues: Array[String] = []            ## kazanılmış ipucu ID'leri (aynı ID iki kez sayılmaz)
var persistent_flags: Array[String] = [] ## kampanya boyu bayraklar
var todays_flags: Array[String] = []     ## yalnızca bugünün gazetesi için
var _clean_days: int = 0
var _suspicion_raised_today: bool = false


func _init(data_loader: DKDataLoader) -> void:
	data = data_loader


## Bir karar sonucunu uygular: {"money": 20, "suspicion": 1, "news_flag": "...", "grants_clue": "...", "revokes_clue": "..."}
func apply_outcome(outcome: Dictionary) -> void:
	for key in outcome.keys():
		match key:
			"news_flag":
				var f: String = str(outcome[key])
				if not todays_flags.has(f):
					todays_flags.append(f)
				if not persistent_flags.has(f):
					persistent_flags.append(f)
			"grants_clue":
				grant_clue(str(outcome[key]))
			"revokes_clue":
				revoke_clue(str(outcome[key]))
			_:
				if stats.has(key) and typeof(outcome[key]) in [TYPE_INT, TYPE_FLOAT]:
					stats[key] = int(stats[key]) + int(outcome[key])
					if key == "suspicion" and int(outcome[key]) > 0:
						_suspicion_raised_today = true
	stats["suspicion"] = maxi(0, int(stats["suspicion"]))


func grant_clue(clue_id: String) -> void:
	if clue_id == "" or clues.has(clue_id):
		return
	clues.append(clue_id)
	stats["mystery_clues"] = clues.size()


func revoke_clue(clue_id: String) -> void:
	clues.erase(clue_id)
	stats["mystery_clues"] = clues.size()


## Gün sonu: şüphe azalması uygulanır, bugünün bayrakları döndürülür ve sıfırlanır.
func end_day() -> Array[String]:
	var decay: Dictionary = data.get_ref("economy_defaults.suspicion_decay")
	if _suspicion_raised_today:
		_clean_days = 0
	else:
		_clean_days += 1
		if _clean_days >= int(decay.get("clean_days_required", 3)):
			stats["suspicion"] = maxi(int(decay.get("min", 0)), int(stats["suspicion"]) - int(decay.get("amount", 1)))
			_clean_days = 0
	_suspicion_raised_today = false
	var flags: Array[String] = []
	flags.assign(todays_flags)
	todays_flags.clear()
	day += 1
	return flags


## Tutuklama eşiği kampanya ortasında da kontrol edilmeli.
func is_arrested() -> bool:
	return int(stats["suspicion"]) >= int(data.get_ref("economy_defaults.suspicion_thresholds.arrest"))


## upgrades_and_events.endings listesini öncelik sırasıyla değerlendirir.
func resolve_ending() -> String:
	var endings: Array = data.upgrades_and_events.get("endings", []).duplicate()
	endings.sort_custom(func(a, b): return int(a.get("priority", 0)) > int(b.get("priority", 0)))
	for ending in endings:
		var ok := true
		for cond in ending.get("all", []):
			if not _check(cond):
				ok = false
				break
		if ok:
			return str(ending.get("id", "endless_shift"))
	return "endless_shift"


func _check(cond: Dictionary) -> bool:
	var left: Variant = stats.get(str(cond.get("stat", "")), null)
	var right: Variant = data.get_ref(str(cond["ref"])) if cond.has("ref") else cond.get("value", null)
	if left == null or right == null:
		return false
	match str(cond.get("op", "==")):
		">=":
			return float(left) >= float(right)
		"<=":
			return float(left) <= float(right)
		">":
			return float(left) > float(right)
		"<":
			return float(left) < float(right)
		"!=":
			return str(left) != str(right)
		_:
			return str(left) == str(right)
