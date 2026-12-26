class_name DKAtmosphere
extends Node3D
## Trenin ve peronun havası: adım sesleri, rüzgâr, tahta gıcırtısı, yaklaşınca kesilen kompartıman mırıltısı,
## peronda seni izleyen adam ve akşam vurulan kapı. Sözler data/atmosphere.json içindedir, sesleri tools/tren_sesleri.py üretir.

signal heard(who: String, line: String)
signal noticed(text: String)

const SOUNDS := "res://assets/audio/train/"
const SILENT := -60.0
const DOOR_AT := Vector3(1.75, 0.9, DKBoarding.DOOR_Z)
const HUSH := 1.9                      ## kapının bu kadar yakınına gelince içeridekiler susar (m)
const LISTEN := 5.0                    ## sustuktan sonra kıpırdamadan bu kadar beklenirse bir söz duyulur (sn)
const WATCHER_X := 4.0       ## Kalabalıktan ayrı, sarı çizginin yanında: siste tek başına seçilir
const STRIDE := 0.38                   ## kardaki ayak izlerinin arası (m)

var watcher: DKFigure                  ## perondaki adam; gidince null
var knock_step := 0                    ## 0 bekliyor, 1 kapı kapandı, 2 vuruldu, 3 kapı açıldı ve kimse yok
var arrests := 0                       ## bu seferde götürülen yolcu

var _config: Dictionary
var _scene: Node3D
var _wood: Array[AudioStream] = []
var _snow: Array[AudioStream] = []
var _creaks: Array[AudioStream] = []
var _feet := AudioStreamPlayer.new()
var _wind := AudioStreamPlayer.new()
var _voice := AudioStreamPlayer.new()      ## hoparlör anonsu
var _creak := AudioStreamPlayer3D.new()
var _murmur := AudioStreamPlayer3D.new()
var _knock := AudioStreamPlayer3D.new()
var _next_creak := 6.0
var _quiet := 0.0                      ## kapı önünde geçen sessiz süre
var _told := {}                        ## sözü duyulmuş kompartımanlar
var _was_out := false
var _inside := 0.0
var _wait := 0.0
var _prints: Node3D


func setup(scene: Node3D) -> void:
	_scene = scene
	_config = JSON.parse_string(FileAccess.get_file_as_string("res://data/atmosphere.json"))
	for i in 4:
		_wood.append(load(SOUNDS + "adim_tahta%d.ogg" % (i + 1)))
	for i in 6:
		_snow.append(load(SOUNDS + "adim_kar%d.ogg" % (i + 1)))
	for i in 3:
		_creaks.append(load(SOUNDS + "gicirti%d.ogg" % (i + 1)))
	_loop(_wind, "ruzgar")
	_loop(_murmur, "kapi_ardi")
	_voice.stream = load(SOUNDS + "anons.ogg")
	_voice.volume_db = -20.0
	_knock.stream = DKPlaceholderSounds.knock()
	_knock.position = DOOR_AT
	_feet.max_polyphony = 3
	for player in [_feet, _wind, _voice, _creak, _murmur, _knock]:
		add_child(player)
	for player in [_creak, _murmur, _knock]:
		player.unit_size = 2.2
		player.max_distance = 16.0
	_wind.play()
	_murmur.play()
	scene.player.stepped.connect(_step)
	scene.boarding.reported.connect(func(_passenger: Dictionary, _item: String) -> void: arrests += 1)
	scene.boarding.atmosphere = self


func _loop(player: Node, file: String) -> void:
	var stream: AudioStreamOggVorbis = load(SOUNDS + file + ".ogg")
	stream.loop = true
	player.stream = stream
	player.volume_db = SILENT


## Yeni gün: kimse götürülmedi, kapı vurulmadı.
func reset() -> void:
	arrests = 0
	knock_step = 0
	_was_out = false
	_inside = 0.0
	_told.clear()
	leave_station()
	_clear_prints()


func state() -> Dictionary:
	return {"arrests": arrests, "knock": knock_step}


func restore(saved: Dictionary) -> void:
	arrests = saved.get("arrests", 0)
	knock_step = saved.get("knock", 0)
	_was_out = knock_step > 0


# --- Gar ---

## Tren gara girdi: hoparlör konuşur, peronun ucunda biri bekler.
func arrive() -> void:
	_voice.play(0.0)
	_told.clear()
	leave_station()
	var rng := RandomNumberGenerator.new()
	rng.seed = 64
	var look := DKFigure.role_look("citizen", rng)
	look.erase("bag")
	look["model"] = "memur"
	look["dye"] = Color(0.42, 0.42, 0.46)
	look["hat_dye"] = Color(0.4, 0.4, 0.44)
	watcher = DKFigure.create(look, "guard")
	watcher.position = Vector3(WATCHER_X, DKStationBuilder.PLATFORM, DKBoarding.DOOR_Z + float(_config["watcher"]["from_door"]))
	watcher.speed = 1.25
	add_child(watcher)
	_turn_watcher(1.0)


func leave_station() -> void:
	if is_instance_valid(watcher):
		watcher.queue_free()
	watcher = null
	_clear_prints()


func _turn_watcher(delta: float) -> void:
	var to: Vector3 = _scene.player.global_position - watcher.global_position
	watcher.turn_to(atan2(to.x, to.z), delta)


## Hep oyuncuya bakar. Yanına gelinince acele etmeden döner, gider; seslenilmez, yetişilmez.
func _watch(delta: float) -> void:
	if not is_instance_valid(watcher):
		return
	if watcher.is_walking():
		return
	_turn_watcher(delta * 0.3)
	var away: Vector3 = _scene.player.global_position - watcher.global_position
	if away.length() < float(_config["watcher"]["leaves_at"]):
		var gone := watcher
		watcher = null
		if _scene.boarding.station != null:
			_scene.boarding.station.errands.see_off(gone)
			return
		gone.arrived.connect(gone.queue_free, CONNECT_ONE_SHOT)
		var way := 1.0 if away.z < 0.0 else -1.0
		gone.go_to([gone.position + Vector3(0.6, 0, way * 4.0), gone.position + Vector3(1.2, 0, way * 32.0)])


# --- Akşam vurulan kapı ---

## Şehirden dönüp trende kalınca bir kez olur. Oyuncunun önünü kesmez; açmazsa bir şey kaçırmaz.
func _night(delta: float) -> void:
	if _scene.life.phase != "evening" or knock_step >= 3 or _scene.view != _scene.View.WALK:
		return
	var words: Dictionary = _config["night_knock"]
	if _scene.is_afoot():
		_was_out = true
		_inside = 0.0
		return
	_inside += delta
	_wait -= delta
	match knock_step:
		0:
			if _was_out and _inside > float(words["inside_seconds"]):
				if _scene.car.is_door_open():
					_scene.car.close_door()
					noticed.emit(words["door_slam"])
				knock_step = 1
				_wait = 7.0
		1:
			if _wait <= 0.0:
				knock_step = 2
				_knock.play()
				noticed.emit(words["knock"])
				_wait = 11.0
				_lay_prints()
		2:
			if _scene.car.is_door_open():
				knock_step = 3
				noticed.emit(words["nobody"])
			elif _wait <= 0.0 and _wait > -900.0:
				_knock.play()
				_wait = -1000.0


## Kapının önünden garın salonuna, oradan şehre ve makasçının lojmanına giden tek sıra iz. Salonun içinde ıslaktır.
func _lay_prints() -> void:
	_clear_prints()
	_prints = Node3D.new()
	add_child(_prints)
	var start := Vector3(2.75, DKStationBuilder.PLATFORM, DKBoarding.DOOR_Z)
	var way: Array = [start, start + Vector3(4.7, 0, -0.65)]
	var station: DKStation = _scene.world.station(_scene._last_station) if _scene._last_station != "" else null
	var lodge := station.shop(DKEncounters.LODGE) if station != null else null
	if lodge != null:
		way = [start] + station.route(start, lodge.to_global(lodge.doorstep()))
	var first := (way[1] as Vector3) - start
	# Kapının önüne taze kar yağmış; çiğnenmiş peronda iz ancak böyle seçilir
	var fade := Gradient.new()
	fade.colors = [Color(0.58, 0.61, 0.68, 1), Color(0.58, 0.61, 0.68, 0.9), Color(0.58, 0.61, 0.68, 0)]
	fade.offsets = [0.0, 0.6, 1.0]
	var spread := GradientTexture2D.new()
	spread.gradient = fade
	spread.fill = GradientTexture2D.FILL_RADIAL
	spread.fill_from = Vector2(0.5, 0.5)
	spread.fill_to = Vector2(1.0, 0.5)
	var fresh := StandardMaterial3D.new()
	fresh.albedo_texture = spread
	fresh.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fresh.roughness = 1.0
	var patch := MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(6.0, 1.5)
	patch.mesh = sheet
	patch.material_override = fresh
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.rotation.y = atan2(-first.z, first.x)
	patch.position = start + Vector3(0, 0.013, 0) + first.normalized() * 2.4
	_prints.add_child(patch)
	var steps := {false: [], true: []}      # karda, salonun zemininde
	var side := 1.0
	var left := 0.0
	for i in way.size() - 1:
		var from: Vector3 = way[i]
		var along: Vector3 = way[i + 1] - from
		var heading := Basis(Vector3.UP, atan2(along.x, along.z))
		while left < along.length():
			var at := from + along.normalized() * left + heading * Vector3(0.1 * side, 0.018, 0)
			steps[station != null and station.is_in_hall(at)].append(Transform3D(heading * Basis(Vector3.UP, 0.12 * side) * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(1, 1, 0.05)), at))
			side = -side
			left += STRIDE
		left -= along.length()
	var sole := CapsuleMesh.new()
	sole.radius = 0.05
	sole.height = 0.29
	sole.radial_segments = 10
	sole.rings = 3
	for wet in steps:
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.05, 0.05, 0.06, 0.5) if wet else Color(0.1, 0.12, 0.17, 0.62)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.roughness = 0.15 if wet else 1.0
		material.render_priority = 1
		var trail := MultiMesh.new()
		trail.transform_format = MultiMesh.TRANSFORM_3D
		trail.mesh = sole
		trail.instance_count = steps[wet].size()
		for i in steps[wet].size():
			trail.set_instance_transform(i, steps[wet][i])
		var marks := MultiMeshInstance3D.new()
		marks.name = "Wet" if wet else "Snow"
		marks.multimesh = trail
		marks.material_override = material
		marks.layers = DKStationHall.LAYER if wet else 1
		marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_prints.add_child(marks)


func _clear_prints() -> void:
	if is_instance_valid(_prints):
		_prints.queue_free()
	_prints = null


# --- Yolcular ---

## Kompartımandaki yolcunun sözü: hikâyesi olan kendi sözünü söyler, ötekiler o seferde olana göre konuşur.
func rider_line(passenger: Dictionary, turn: int) -> String:
	var said: Dictionary = passenger.get("dialogue", {})
	var riders: Dictionary = _config["riders"]
	if passenger.get("is_story", false):
		for key in ["onboard_relaxed", "onboard_request", "onboard_tea_hint", "onboard_door_ajar"]:
			if said.has(key):
				return said[key]
	var pool: Array = riders["calm"]
	if passenger.get("bag", {}).get("found", false):
		pool = riders["spared"]
	elif arrests > 0:
		pool = riders["afraid"]
	return pool[(absi(hash(passenger["id"])) + turn) % pool.size()]


## Mırıltı en yakın dolu kompartımandan gelir. Kapısına yaklaşınca kesilir; sessizce beklenirse bir söz kaçar.
func _listen(delta: float) -> void:
	var at: Vector3 = _scene.player.global_position
	var best := -1
	var nearest := INF
	for entry in _scene.boarding.aboard:
		var room: int = entry["seat"] % DKTrainCar.COMPARTMENTS
		var far := at.distance_to(Vector3(DKTrainCar.PARTITION_X, at.y, _scene.car.compartment_z(room) + 1.2))
		if far < nearest:
			nearest = far
			best = room
	var goal := SILENT
	if best >= 0 and _scene.view == _scene.View.WALK and not _scene.is_afoot():
		_murmur.position = Vector3(-0.7, 1.3, _scene.car.compartment_z(best) + 1.2)
		goal = -9.0 if nearest > HUSH else SILENT
	# Susmak ani, yeniden konuşmaya başlamak yavaştır
	_murmur.volume_db = move_toward(_murmur.volume_db, goal, delta * (160.0 if goal == SILENT else 9.0))
	var still: bool = _scene.player.velocity.length() < 0.15
	_quiet = _quiet + delta if best >= 0 and nearest <= HUSH and still and at.x > DKTrainCar.PARTITION_X else 0.0
	if _quiet > LISTEN and not _told.has(best):
		_told[best] = true
		var lines: Array = _config["overheard_afraid" if arrests > 0 else "overheard"]
		heard.emit(tr("Kapının ardından"), lines[(best + _scene.day + _told.size()) % lines.size()])


# --- Sesler ---

func _step(running: bool) -> void:
	var at: Vector3 = _scene.player.global_position
	var outside: bool = _scene.is_afoot()
	var station: DKStation = _scene.world.station(_scene._last_station) if _scene._last_station != "" else null
	var indoors: bool = outside and station != null and (station.is_in_hall(at) or station.is_in_shop(at))
	_feet.stream = (_snow if outside and not indoors else _wood).pick_random()
	_feet.pitch_scale = randf_range(0.94, 1.06) * (1.25 if indoors else 1.0)
	_feet.volume_db = (randf_range(-25.0, -22.0) if outside and not indoors else -17.0) + (3.0 if running else 0.0)
	_feet.play()


func _process(delta: float) -> void:
	if _scene.view == _scene.View.FILM:
		for player in [_wind, _murmur]:
			player.volume_db = SILENT
		return
	_watch(delta)
	_night(delta)
	_listen(delta)
	var pace: float = clampf(_scene.drive.speed_kmh / 80.0, 0.0, 1.0)
	var open: bool = _scene.is_afoot() or _scene.car.is_door_open() or _scene.view == _scene.View.OUTSIDE
	var blow := lerpf(-31.0, -20.0, pace) + (9.0 if open else 0.0)
	if _scene.world.in_tunnel():
		blow = SILENT
	_wind.volume_db = move_toward(_wind.volume_db, blow, delta * 30.0)
	_wind.pitch_scale = 0.92 + pace * 0.3
	_next_creak -= delta * (0.35 + pace)
	if _next_creak <= 0.0:
		_next_creak = randf_range(5.0, 14.0)
		_creak.stream = _creaks.pick_random()
		_creak.position = _scene.player.global_position + Vector3(randf_range(-1.5, 1.5), 1.4, randf_range(-4.0, 4.0))
		_creak.pitch_scale = randf_range(0.85, 1.15)
		_creak.volume_db = lerpf(-22.0, -13.0, pace)
		_creak.play()
