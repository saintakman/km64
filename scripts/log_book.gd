class_name DKLogBook
extends Node3D
## Seyir defteri: kabindeki defterin kendisi, fark edilen şeyler ve yazılan kayıtlar.
## Pencereden bir şeye ~1 saniye bakılırsa not olur; not kabinde deftere yazılır, yazılmayan not sonraki garda silinir.
## Neyin fark edileceği data/world_arc.json window_observations, kurallar log_book içindedir. Defter oyunla birlikte kaydedilir.

signal noticed(note: Dictionary)
signal open_requested
signal changed

const LAYER := DKTrainCar.INSIDE
const LINES_PER_PAGE := 9
const VILLAGE_SIGHT := 95.0    ## metre
const SMALL_SIGHT := 60.0

var pending: Array[Dictionary] = []   ## {"key", "id", "place", "note", "line", "day"}
var entries: Array[Dictionary] = []   ## aynı biçimde, yazılmış satırlar
var gaze_factor := 1.0         ## dürbün varsa yarıya iner
var gaze := 0.0                ## bakışın bir şeyin üstünde kaldığı süre

var _observations: Array = []
var _gaze_seconds := 1.0
var _gaze_key := ""
var _seen := {}                ## bu seferde not edilmiş anahtarlar
var _slips: Array[Node3D] = []
var _strokes: Array[Node3D] = []
var _voice := AudioStreamPlayer.new()
var _pencil := DKPlaceholderSounds.pencil()
var _tear := DKPlaceholderSounds.tear()


func setup(data: DKDataLoader, at: Vector3) -> void:
	position = at
	_observations = data.world_arc["window_observations"].filter(func(o: Dictionary) -> bool: return o.has("entry"))
	_gaze_seconds = float(data.world_arc["log_book"]["notice_gaze_seconds"])
	_voice.volume_db = -14.0
	add_child(_voice)
	_build()
	_refresh()


## Oyuncunun baktığı yerde kayda değer bir şey var mı? Hareketsiz bakış gerekmez, bakışın üstünde kalması yeter.
func watch(delta: float, camera: Camera3D, world: DKWorldScroller, service: Dictionary) -> void:
	var found := _in_sight(camera, world, service)
	var key: String = found.get("key", "")
	if key != _gaze_key:
		_gaze_key = key
		gaze = 0.0
	if key == "":
		return
	gaze += delta
	if gaze >= _gaze_seconds * gaze_factor:
		_seen[key] = true
		pending.append(found)
		scratch()
		_refresh()
		noticed.emit(found)


## service: {"day", "km", "speed", "clock", "is_day"}
func _in_sight(camera: Camera3D, world: DKWorldScroller, service: Dictionary) -> Dictionary:
	var eye := camera.global_position
	var forward := -camera.global_basis.z
	for spot in world.sights():
		var observation := _observation(spot["id"])
		if observation.is_empty() or service["speed"] > float(observation["max_speed_kmh"]):
			continue
		if service["day"] < int(observation["day_range"][0]) or service["day"] > int(observation["day_range"][1]):
			continue
		var words: Dictionary = observation["entry"]
		var line: String = words.get("day" if service["is_day"] else "night", "")
		var key := "%s/%s/%d" % [spot["id"], spot["place"], service["day"]]
		if line == "" or _seen.has(key):
			continue
		var hit: Variant = (spot["box"] as AABB).intersects_ray(eye, forward)
		if hit == null or eye.distance_to(hit) > (VILLAGE_SIGHT if spot["place"] != "" else SMALL_SIGHT):
			continue
		if not _clear_view(camera, eye, forward):
			return {}
		var values := {"km": spot["km"], "place": spot["place"]}
		return {"key": key, "id": spot["id"], "place": spot["place"], "day": service["day"],
			"note": str(observation["note"]).format(values), "line": "%s — %s" % [service["clock"], line.format(values)]}
	return {}


## Trenin duvarı araya giriyorsa görülmez; cam engel değildir.
func _clear_view(camera: Camera3D, eye: Vector3, forward: Vector3) -> bool:
	var skip: Array[RID] = [(camera.get_parent() as CollisionObject3D).get_rid()]
	for pane in get_tree().get_nodes_in_group(DKTrainCar.GLASS):
		skip.append(pane.get_rid())
	var query := PhysicsRayQueryParameters3D.create(eye, eye + forward * 4.0, 1, skip)
	return camera.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _observation(id: String) -> Dictionary:
	for o in _observations:
		if o["id"] == id:
			return o
	return {}


## Not satıra dönüşür.
func write(note: Dictionary) -> void:
	pending.erase(note)
	entries.append(note)
	_refresh()


## Yeni gara gelindi: yazılmayan notlar unutulur. Silinen sayısını döndürür.
func forget() -> int:
	var lost := pending.size()
	pending.clear()
	_refresh()
	return lost


## Gün baştan başladı: o günün notları ve kayıtları silinir.
func restart(day: int) -> void:
	pending.clear()
	entries = entries.filter(func(e: Dictionary) -> bool: return e["day"] != day)
	for key in _seen.keys():
		if key.ends_with("/%d" % day):
			_seen.erase(key)
	_refresh()


func state() -> Dictionary:
	return {"pending": pending, "entries": entries, "seen": _seen}


func restore(saved: Dictionary) -> void:
	pending.assign(saved["pending"])
	entries.assign(saved["entries"])
	_seen = saved["seen"]
	_refresh()


func page_count() -> int:
	return maxi(1, ceili(entries.size() / float(LINES_PER_PAGE)))


func page(index: int) -> Array[Dictionary]:
	return entries.slice(index * LINES_PER_PAGE, (index + 1) * LINES_PER_PAGE)


## Sayfa yırtılır: üstündeki kayıtlar ve onlardan gelen bilgi gider.
func tear_page(index: int) -> void:
	var gone := page(index)
	entries = entries.filter(func(e: Dictionary) -> bool: return not gone.has(e))
	_voice.stream = _tear
	_voice.play()
	_refresh()


## Karanlık olduğu deftere yazılmış köyler. Yolcu "oradan geldim" derse yalanı ortaya çıkar.
func dark_places() -> Array:
	var out: Array = []
	for e in entries:
		if e["id"] == "OBS_DARK_SETTLEMENT" and not out.has(e["place"]):
			out.append(e["place"])
	return out


func scratch() -> void:
	_voice.stream = _pencil
	_voice.pitch_scale = randf_range(0.92, 1.08)
	_voice.play()


func _refresh() -> void:
	for i in _slips.size():
		_slips[i].visible = i < pending.size()
	for i in _strokes.size():
		_strokes[i].visible = i < entries.size()
	changed.emit()


func _build() -> void:
	var box := DKGreybox.new(self, LAYER)
	var cover := DKGreybox.paint(Color(0.17, 0.2, 0.17))
	var paper := DKGreybox.paint(Color(0.76, 0.72, 0.6), 0.03, 0.01)
	box.box("book", cover, Vector3(0, 0.006, 0), Vector3(0.42, 0.012, 0.29), false)
	for side in [-1, 1]:
		box.box("book", paper, Vector3(side * 0.1, 0.02, 0), Vector3(0.196, 0.018, 0.27), false, Vector3(0, 0, side * -0.05))
	box.box("book", DKGreybox.paint(Color(0.45, 0.1, 0.08)), Vector3(0, 0.026, 0.02), Vector3(0.008, 0.004, 0.3), false)
	# Kalem ve ipi
	box.box("pen", DKGreybox.paint(Color(0.66, 0.48, 0.16), 0.03, 0.01), Vector3(0.1, 0.037, 0.02), Vector3(0.008, 0.008, 0.15), false, Vector3(0, 0.5, 0))
	box.finish()
	for i in 10:
		var stroke := Node3D.new()
		add_child(stroke)
		var ink := DKGreybox.new(stroke, LAYER)
		var side := -1 if i < 5 else 1
		ink.box("ink", DKGreybox.paint(Color(0.12, 0.15, 0.3)), Vector3(side * 0.1, 0.0305, -0.09 + (i % 5) * 0.036), Vector3(0.14 - (i * 37 % 5) * 0.008, 0.002, 0.007), false, Vector3(0, 0, side * -0.05))
		ink.finish()
		_strokes.append(stroke)
	for i in 3:
		var slip := Node3D.new()
		slip.position = Vector3(-0.12 + i * 0.09, 0.034 + i * 0.002, -0.14)
		slip.rotation = Vector3(0.35, -0.12 + i * 0.14, 0)
		add_child(slip)
		var note := DKGreybox.new(slip, LAYER)
		note.box("slip", DKGreybox.paint(Color(0.93, 0.89, 0.72), 0.03, 0.01), Vector3.ZERO, Vector3(0.075, 0.002, 0.09), false)
		note.box("slip", DKGreybox.paint(Color(0.3, 0.3, 0.32)), Vector3(0, 0.002, 0.03), Vector3(0.05, 0.002, 0.005), false)
		note.box("slip", DKGreybox.paint(Color(0.3, 0.3, 0.32)), Vector3(-0.005, 0.002, 0.015), Vector3(0.04, 0.002, 0.005), false)
		note.finish()
		_slips.append(slip)
	var spot := DKInteractable.create(self, Vector3(0, 0.03, 0), Vector3(0.42, 0.08, 0.3), func() -> String:
		return "Seyir defteri: aç" if pending.is_empty() else tr("Seyir defteri: aç · Yazılmamış not: %d") % pending.size())
	spot.used.connect(func(_steps: int) -> void: open_requested.emit())
