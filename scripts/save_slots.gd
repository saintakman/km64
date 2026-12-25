class_name DKSaveSlots
extends RefCounted
## Kayıt yuvaları: bir otomatik, üç elle kayıt. Her yuva user://kayitlar içinde bir dosyadır.
## Oyunun durumunu DKTrainTestScene.state() toplar ve restore() geri kurar; burası yalnızca dosyaya yazar ve okur.

const AUTO := "oto"
const SLOTS := [AUTO, "yuva1", "yuva2", "yuva3"]
const VERSION := 1

static var folder := "user://kayitlar"
static var pending: Dictionary = {}    ## sahne açılınca kurulacak kayıt


## Önce yanına yazar, sonra yerine geçirir: yarım kalan yazım eski kaydı bozmaz.
static func write(slot: String, state: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(folder)
	var path := _path(slot)
	var file := FileAccess.open(path + ".yeni", FileAccess.WRITE)
	if file == null:
		return false
	var record := state.duplicate()
	record["version"] = VERSION
	record["saved_at"] = Time.get_unix_time_from_system()
	file.store_var(record)
	var ok := file.get_error() == OK
	file.close()
	return ok and DirAccess.rename_absolute(path + ".yeni", path) == OK


## Boş, bozuk ya da başka sürümden kalmış yuva için boş sözlük döner.
static func read(slot: String) -> Dictionary:
	var path := _path(slot)
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 8:
		return {}
	var record: Variant = file.get_var()
	if not record is Dictionary or record.get("version", 0) != VERSION:
		return {}
	return record


## En son yazılmış yuva, kayıt yoksa "".
static func latest() -> String:
	var best := ""
	var newest := 0.0
	for slot in SLOTS:
		var at := float(read(slot).get("saved_at", 0.0))
		if at > newest:
			newest = at
			best = slot
	return best


static func title(slot: String) -> String:
	if slot == AUTO:
		return TranslationServer.translate("Otomatik kayıt")
	return TranslationServer.translate("Yuva %d") % SLOTS.find(slot)


## "Gün 2 · TEMRA-2 · 23:14" ve kaydın bilgisayar saatiyle yazıldığı an.
static func describe(record: Dictionary) -> PackedStringArray:
	if record.is_empty():
		return [TranslationServer.translate("Boş"), ""]
	var bias := int(Time.get_time_zone_from_system()["bias"]) * 60
	var at := Time.get_datetime_dict_from_unix_time(int(record["saved_at"]) + bias)
	var place: String = record["place"] if record["place"] != "" else "Km %d" % int(record["km"])
	return [
		"%s · %s · %s" % [TranslationServer.translate("Gün %d") % int(record["day"]), place, record["clock"]],
		"%02d.%02d.%d %02d:%02d" % [at["day"], at["month"], at["year"], at["hour"], at["minute"]]]


static func _path(slot: String) -> String:
	return "%s/%s.kayit" % [folder, slot]
