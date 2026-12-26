class_name DKDaylight
extends RefCounted
## Gece ve kasvetli gri gündüz. Hangi günün gündüz seferi olduğu days_config.day_service içindedir.
## Lamba ve pencere malzemeleri buradan alınır: gündüz sönük cam gibi görünür, gece ışır.

const NIGHT_LIGHTS := "night_light"   ## yalnızca gece yanan ışık ve parlamaların grubu
const LOOKS := {
	"night": {"sky": Color(0.052, 0.07, 0.108), "ambient": Color(0.4, 0.5, 0.7), "energy": 0.42, "fog": 0.013, "sun": 0.09},
	"day": {"sky": Color(0.5, 0.52, 0.545), "ambient": Color(0.66, 0.67, 0.69), "energy": 0.82, "fog": 0.0105, "sun": 0.34},
}

const HAZE := {      ## garın çevresine çöken sis; yaklaştıkça bu görünüme geçilir
	"night": {"sky": Color(0.092, 0.108, 0.14), "ambient": Color(0.43, 0.5, 0.64), "energy": 0.44, "fog": 0.023},
	"day": {"sky": Color(0.56, 0.575, 0.6), "ambient": Color(0.66, 0.67, 0.69), "energy": 0.8, "fog": 0.019},
}

static var is_day := false
static var _lamps := {}


static func is_day_service(days_config: Dictionary, day: int) -> bool:
	return days_config.get("day_service", {}).get("days", []).has(float(day))


## Seferin kalkış ve varış saati: {"dep": "22:00", "arr": "00:10"}
static func timetable(data: DKDataLoader, day: int) -> Dictionary:
	var settings := data.get_week_for_day(day)
	if settings.has("timetable"):
		return settings["timetable"]
	var week := int(settings["week"])
	var source: Array = data.route_map["weekly_service"]
	if is_day_service(data.days_config, day):
		source = data.days_config["day_service"]["timetable"]
	for row in source:
		if int(row["week"]) == week:
			return row
	return {}


## Gece ışıyan, gündüz sönük duran malzeme.
static func lamp(color: Color, off := Color(0.2, 0.22, 0.25)) -> StandardMaterial3D:
	var key := color.to_html() + off.to_html()
	if not _lamps.has(key):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.set_meta("on", color)
		material.set_meta("off", off)
		material.albedo_color = off if is_day else color
		_lamps[key] = material
	return _lamps[key]


static func night_only(node: Node3D) -> void:
	node.add_to_group(NIGHT_LIGHTS)
	node.visible = not is_day


static func apply(day: bool, environment: Environment, sun: DirectionalLight3D) -> void:
	is_day = day
	var look: Dictionary = LOOKS["day" if day else "night"]
	environment.background_color = look["sky"]
	environment.fog_light_color = look["sky"]
	environment.fog_density = look["fog"]
	environment.ambient_light_color = look["ambient"]
	environment.ambient_light_energy = look["energy"]
	sun.light_energy = look["sun"]
	sun.light_color = Color(0.86, 0.9, 1.0) if day else Color(0.5, 0.64, 1.0)     # gece: ay
	sun.light_cull_mask = 0xFFFFF if day else 1
	sun.visible = true
	for material in _lamps.values():
		material.albedo_color = material.get_meta("off" if day else "on")
	for node in sun.get_tree().get_nodes_in_group(NIGHT_LIGHTS):
		node.visible = not day


## amount 0: hattın havası, 1: garın sisi.
static func haze(environment: Environment, amount: float) -> void:
	var from: Dictionary = LOOKS["day" if is_day else "night"]
	var to: Dictionary = HAZE["day" if is_day else "night"]
	var sky: Color = (from["sky"] as Color).lerp(to["sky"], amount)
	environment.background_color = sky
	environment.fog_light_color = sky
	environment.fog_density = lerpf(from["fog"], to["fog"], amount)
	environment.ambient_light_color = (from["ambient"] as Color).lerp(to["ambient"], amount)
	environment.ambient_light_energy = lerpf(from["energy"], to["energy"], amount)
