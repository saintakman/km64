class_name DKDaylight
extends RefCounted
## Gece ve kasvetli gri gündüz. Hangi günün gündüz seferi olduğu days_config.day_service içindedir.
## Lamba ve pencere malzemeleri buradan alınır: gündüz sönük cam gibi görünür, gece ışır.

const NIGHT_LIGHTS := "night_light"   ## yalnızca gece yanan ışık ve parlamaların grubu
const LOOKS := {
	"night": {"sky": Color(0.05, 0.07, 0.105), "ambient": Color(0.4, 0.5, 0.7), "energy": 0.42, "fog": 0.011, "sun": 0.0},
	"day": {"sky": Color(0.5, 0.52, 0.545), "ambient": Color(0.66, 0.67, 0.69), "energy": 0.82, "fog": 0.0105, "sun": 0.34},
}

static var is_day := false
static var _lamps := {}


static func is_day_service(days_config: Dictionary, day: int) -> bool:
	return days_config.get("day_service", {}).get("days", []).has(float(day))


## Seferin kalkış ve varış saati: {"dep": "22:00", "arr": "00:10"}
static func timetable(data: DKDataLoader, day: int) -> Dictionary:
	var week := int(data.get_week_for_day(day)["week"])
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
	sun.visible = day
	for material in _lamps.values():
		material.albedo_color = material.get_meta("off" if day else "on")
	for node in sun.get_tree().get_nodes_in_group(NIGHT_LIGHTS):
		node.visible = not day
