class_name DKCampaignCalendar
extends RefCounted
## Kampanya günü <-> "DD.MM.YYYY" tarih dönüşümü. Başlangıç: days_config.meta (Gün 1 = 09.02.1987).

const SECONDS_PER_DAY := 86400


static func date_for_day(days_config: Dictionary, day_num: int) -> String:
	var meta: Dictionary = days_config.get("meta", {})
	var start := {
		"year": int(meta.get("year", 1987)),
		"month": int(meta.get("start_month", 2)),
		"day": int(meta.get("start_day", 9)),
		"hour": 12, "minute": 0, "second": 0,
	}
	var unix: int = Time.get_unix_time_from_datetime_dict(start) + (day_num - 1) * SECONDS_PER_DAY
	var d: Dictionary = Time.get_datetime_dict_from_unix_time(unix)
	return "%02d.%02d.%04d" % [int(d["day"]), int(d["month"]), int(d["year"])]


static func year_for_day(days_config: Dictionary, day_num: int) -> int:
	return int(date_for_day(days_config, day_num).right(4))
