class_name DKSettings
extends RefCounted
## Oyuncunun ayarları: ses, müzik, fare hızı, bakış açısı, tam ekran ve dil. Ana menü ve Esc menüsü aynı ayarları kullanır.
## Bilgisayarda saklanır (user://settings.cfg). Çeviriler data/translations.json içindedir, anahtar Türkçe metnin kendisidir.

const PATH := "user://settings.cfg"
const TRANSLATIONS := "res://data/translations.json"
const LANGUAGES := {"tr": "Türkçe", "en": "English", "de": "Deutsch"}
## Ayar sırası, sınırları ve adımı. Aralıksız olanlar açık/kapalı ya da dil listesidir.
const ORDER := ["volume", "music", "mouse_speed", "fov", "camera_motion", "fullscreen", "language"]
const RANGES := {"volume": [0, 100, 10], "music": [0, 100, 10], "mouse_speed": [50, 200, 10], "fov": [65, 100, 5], "camera_motion": [0, 100, 25]}
const NAMES := {
	"volume": "Ses", "music": "Müzik", "mouse_speed": "Fare hızı", "fov": "Bakış açısı", "camera_motion": "Kamera sallanması", "fullscreen": "Tam ekran", "language": "Dil"}
const MUSIC_BUS := "Music"

static var values := {"volume": 80, "music": 70, "mouse_speed": 100, "fov": 80, "camera_motion": 100, "fullscreen": false, "language": "tr"}
static var _loaded := false


## İlk çağrıda dosyayı ve çevirileri okur, ayarları uygular.
static func start() -> void:
	if _loaded:
		return
	_loaded = true
	_load_translations()
	if AudioServer.get_bus_index(MUSIC_BUS) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, MUSIC_BUS)
	var file := ConfigFile.new()
	if file.load(PATH) == OK:
		for id in ORDER:
			var value: Variant = file.get_value("settings", id, values[id])
			if RANGES.has(id):
				values[id] = clampi(int(value), RANGES[id][0], RANGES[id][1])
			elif id == "fullscreen":
				values[id] = bool(value)
			elif LANGUAGES.has(str(value)):
				values[id] = str(value)
	apply()


static func save() -> void:
	var file := ConfigFile.new()
	file.load(PATH)
	for id in ORDER:
		file.set_value("settings", id, values[id])
	file.save(PATH)


## Ayarı bir adım ilerletir ya da geriletir. Sayılar sınırda durur, diller başa döner.
static func step(id: String, direction: int) -> void:
	if RANGES.has(id):
		var limits: Array = RANGES[id]
		values[id] = clampi(values[id] + limits[2] * direction, limits[0], limits[1])
	elif id == "fullscreen":
		values[id] = not values[id]
	else:
		var codes := LANGUAGES.keys()
		values[id] = codes[posmod(codes.find(values[id]) + direction, codes.size())]
	apply()


static func value_text(id: String) -> String:
	match id:
		"volume", "music", "camera_motion":
			return "%%%d" % values[id] if values[id] > 0 else TranslationServer.translate("kapalı")
		"mouse_speed":
			return "%%%d" % values[id]
		"fov":
			return "%d°" % values[id]
		"fullscreen":
			return TranslationServer.translate("açık" if values[id] else "kapalı")
	return LANGUAGES[values[id]]


static func apply() -> void:
	AudioServer.set_bus_volume_linear(0, values["volume"] / 80.0)
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(MUSIC_BUS), values["music"] / 70.0)
	if TranslationServer.get_locale() != values["language"]:
		TranslationServer.set_locale(values["language"])
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	if full != values["fullscreen"]:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if values["fullscreen"] else DisplayServer.WINDOW_MODE_WINDOWED)


static func _load_translations() -> void:
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TRANSLATIONS))
	for code in LANGUAGES:
		var translation := Translation.new()
		translation.locale = code
		for source in table:
			translation.add_message(source, source if code == "tr" else table[source][code])
		TranslationServer.add_translation(translation)
