class_name DKErrands
extends RefCounted
## Gardakilerin işi gücü. Yürüyen herkesin bir gideceği yer vardır: tezgâha bakar, afişi okur, banka oturur, trenin
## gelişine bakar, salonda ısınır, kasabada bir kapıdan girip çıkar. Bir yerde aynı anda tek kişi durur, kimse kimsenin içine girmez.
## Trenden inenler de buradan uğurlanır: salonun kapısından geçer, şehre açılan kapıdan çıkar ya da kasabada bir eve girer.

const ROOM := 0.75                         ## iki kişinin durduğu yerler arasında en az bu kadar aralık olur
const CROSSING := 0.22                     ## peron, salon ve kasaba arasında yer değiştirme olasılığı

var map: DKStationMap
var spots: Array[Dictionary] = []          ## {"at", "yaw", "mode", "stay": Vector2, "zone", "taken"}
var doors: Array[DKDoorway] = []           ## gardan ya da kasabadan çıkılan kapılar

var _station: Node3D
var _builder: DKStationBuilder
var _busy: Array[Dictionary] = []          ## {"figure", "zone", "spot", "left", "sits"}
var _passing: Array[DKFigure] = []         ## uğurlananlar
var _stood: Array[Vector3] = []            ## yerinden kıpırdamayanlar
var _rng: RandomNumberGenerator
var _next_look := 0.0


func _init(station: Node3D, builder: DKStationBuilder, rng: RandomNumberGenerator) -> void:
	_station = station
	_builder = builder
	_rng = rng
	map = builder.ground_map()
	if builder.town != null:
		doors.assign(builder.town.doors)
	elif builder.hall != null and builder.hall.exit != null:
		doors.append(builder.hall.exit)
	_find_spots()


# --- Durulacak yerler ---

func add_spot(zone: String, at: Vector3, yaw: float, mode := "idle", stay := Vector2(8, 18)) -> void:
	if mode != "sit" and (not map.is_open(at) or spots.any(func(s: Dictionary) -> bool: return s["mode"] != "sit" and s["at"].distance_to(at) < ROOM)):
		return
	spots.append({"at": at, "yaw": yaw, "mode": mode, "stay": stay, "zone": zone, "taken": false})


func _find_spots() -> void:
	var y := DKStationBuilder.PLATFORM
	for stall in _builder.stall_spots:
		add_spot("platform", Vector3(stall["at"].x - 1.75, y, stall["at"].z + 0.75), PI * 0.5, "idle", Vector2(7, 15))
		add_spot("platform", Vector3(stall["at"].x - 1.75, y, stall["at"].z - 0.8), PI * 0.5, "idle", Vector2(7, 15))
	for seat in _builder.seats:
		_add_seat("platform", seat)
	# Sarı çizginin gerisinde durup rayın ucuna bakanlar ve duvardaki afişleri okuyanlar
	for z in range(-38, 40, 6):
		if absf(z - DKBoarding.DOOR_Z) > 9.0 or z < DKBoarding.DOOR_Z:
			add_spot("platform", Vector3(5.0 + 0.4 * (absi(z) % 3), y, z + 0.7), -PI * 0.5 + (0.6 if z % 4 == 0 else -0.6), "idle", Vector2(9, 22))
	for z in range(-36, 40, 8):
		add_spot("platform", Vector3(7.9, y, z), PI * 0.5, "idle", Vector2(5, 11))
	for fire in _builder.fires:
		for i in 4:
			var turn := TAU * i / 4.0 + 0.5
			add_spot("platform", Vector3(fire.x + sin(turn) * 0.95, y, fire.z + cos(turn) * 0.95), turn + PI, "warm", Vector2(14, 30))
	var hall := _builder.hall
	if hall != null:
		for view in hall.views:
			add_spot("hall", view.origin, view.basis.get_euler().y, "idle", Vector2(6, 13))
		for stand in hall.stands:
			add_spot("hall", stand.origin, stand.basis.get_euler().y, "idle", Vector2(8, 20))
		for seat in hall.seats:
			_add_seat("hall", seat)
	var town := _builder.town
	if town != null:
		for seat in town.seats:
			_add_seat("town", seat)
		for stop in town.look.get("stops", []):
			add_spot("town", Vector3(stop[0], DKStationBuilder.GROUND, stop[1]), float(stop[2]), "idle", Vector2(6, 16))


func _add_seat(zone: String, seat: Transform3D) -> void:
	var front := seat.origin + seat.basis.z.normalized() * 0.62
	front.y = map.floor_at(front)
	if map.nearest(front) == Vector3.INF:
		return
	spots.append({"at": front, "yaw": seat.basis.get_euler().y, "mode": "sit", "stay": Vector2(25, 60), "zone": zone, "taken": false,
		"hips": seat.origin - Vector3(0, DKFigure.HIP - 0.1, 0)})


## Yerinde duran biri için boş yer: istenen nokta doluysa yanı. Durduğu yeri kapatır.
func claim(at: Vector3, sits := false) -> Vector3:
	var best := at
	if not sits:
		for i in 24:
			var turn := i * 2.4
			var spot := at + Vector3(sin(turn), 0, cos(turn)) * (0.0 if i == 0 else 0.35 + i * 0.07)
			if not _stood.any(func(other: Vector3) -> bool: return Vector2(other.x - spot.x, other.z - spot.z).length() < 0.6) and (i == 0 or map.is_open(spot)):
				best = spot
				break
		map.close(best)
	_stood.append(best)
	for spot in spots:
		var near: Vector3 = spot.get("hips", spot["at"])
		if Vector2(near.x - best.x, near.z - best.z).length() < 0.6:
			spot["taken"] = true
	return best


## Boş bir yer ayırır; yoksa {}.
func reserve(zone: String, from: Vector3, may_sit := true) -> Dictionary:
	var free := spots.filter(func(s: Dictionary) -> bool:
		return not s["taken"] and s["zone"] == zone and (may_sit or s["mode"] != "sit") and s["at"].distance_to(from) > 2.5)
	if free.is_empty():
		return {}
	var spot: Dictionary = free[_rng.randi() % free.size()]
	spot["taken"] = true
	return spot


# --- Gezenler ---

func start(figure: DKFigure, zone: String, spot: Dictionary) -> void:
	figure.ground = map
	var worker := {"figure": figure, "zone": zone, "spot": spot, "left": _rng.randf_range(0.5, 9.0), "sits": not figure.look.has("bag"), "own": figure.mode, "door": null}
	_busy.append(worker)


func update(delta: float) -> void:
	for worker in _busy:
		if worker["left"] < 0.0:
			continue
		worker["left"] -= delta
		if worker["left"] < 0.0:
			_move_on(worker)
	_next_look -= delta
	if _next_look <= 0.0 and _builder.hall != null:
		_next_look = 0.2
		for worker in _busy:
			_light(worker["figure"])
		for i in range(_passing.size() - 1, -1, -1):
			if is_instance_valid(_passing[i]):
				_light(_passing[i])
			else:
				_passing.remove_at(i)


func _light(figure: DKFigure) -> void:
	figure.set_layers(DKStationHall.LAYER if _builder.hall.space.grow(0.05).has_point(figure.position + Vector3(0, 0.3, 0)) else 1)


## İşi biten kalkar ve başka bir işe gider.
func _move_on(worker: Dictionary) -> void:
	var figure: DKFigure = worker["figure"]
	if worker["door"] != null:
		var door: DKDoorway = worker["door"]
		worker["door"] = null
		door.let_out(figure, func() -> void: _go(worker))
		return
	if not worker["spot"].is_empty():
		var spot: Dictionary = worker["spot"]
		worker["spot"] = {}
		spot["taken"] = false
		figure.mode = worker["own"]
		if spot["mode"] == "sit":
			# Önce ayağa kalkar
			var up := figure.create_tween()
			up.tween_property(figure, "position", spot["at"], 0.6).set_trans(Tween.TRANS_SINE)
			up.tween_callback(func() -> void: _go(worker))
			return
	_go(worker)


func _go(worker: Dictionary) -> void:
	var figure: DKFigure = worker["figure"]
	if _rng.randf() < CROSSING and worker["own"] != "sweep":
		worker["zone"] = _other_zone(worker["zone"])
	# Kasabadakiler bazen eve girer, başka bir kapıdan çıkan da olur
	if worker["zone"] == "town" and _rng.randf() < 0.35:
		var door: DKDoorway = doors[_rng.randi() % doors.size()]
		if door.busy == 0 and _walk(figure, door.front(), func() -> void:
				door.take_in(figure, func() -> void:
					worker["door"] = doors[_rng.randi() % doors.size()]
					worker["left"] = _rng.randf_range(6.0, 25.0))):
			return
	var spot := reserve(worker["zone"], figure.position, worker["sits"])
	if spot.is_empty():
		worker["left"] = _rng.randf_range(3.0, 8.0)
		return
	if not _walk(figure, spot["at"], func() -> void: _settle(worker)):
		spot["taken"] = false
		worker["left"] = _rng.randf_range(2.0, 5.0)
		return
	worker["spot"] = spot


func _other_zone(zone: String) -> String:
	if zone == "platform" or zone == "town":
		return "hall" if _builder.hall != null else zone
	return "town" if _builder.town != null and _rng.randf() < 0.5 else "platform"


func _settle(worker: Dictionary) -> void:
	var figure: DKFigure = worker["figure"]
	var spot: Dictionary = worker["spot"]
	figure.face(spot["yaw"])
	worker["left"] = _rng.randf_range(spot["stay"].x, spot["stay"].y)
	if worker["own"] == "sweep":
		return
	if spot["mode"] == "sit":
		var down := figure.create_tween()
		down.tween_interval(0.7)
		down.tween_callback(func() -> void: figure.mode = "sit")
		down.tween_property(figure, "position", spot["hips"], 0.6).set_trans(Tween.TRANS_SINE)
	elif spot["mode"] != "idle":
		figure.mode = spot["mode"]


func _walk(figure: DKFigure, to: Vector3, then: Callable) -> bool:
	var points := map.path(figure.position, to)
	if points.is_empty():
		return false
	figure.arrived.connect(then, CONNECT_ONE_SHOT)
	figure.go_to(points)
	return true


# --- Uğurlananlar ---

## Gardan ayrılan kişi en yakın çıkıştan geçer. figure artık garındır; tren kalksa da yoluna devam eder.
## taken: askerlerle gidenler; nöbetçi odasına götürülür.
func see_off(figure: DKFigure, wait := 0.0, taken := false) -> void:
	figure.reparent(_station)
	figure.ground = map
	figure.speed = clampf(figure.speed, 1.15, 1.5)
	_passing.append(figure)
	if doors.is_empty():
		figure.arrived.connect(figure.queue_free, CONNECT_ONE_SHOT)
		figure.go_to([Vector3(8.2, DKStationBuilder.PLATFORM, 43.0)], wait)
		return
	var door: DKDoorway = _builder.hall.exit if taken and _builder.hall.exit != null else doors[_rng.randi() % doors.size()]
	var points := map.path(figure.position, door.front())
	if points.is_empty():
		push_warning("Çıkışa yol yok: %s" % figure.position)
		points = [door.front()]
	figure.arrived.connect(func() -> void: door.take_in(figure), CONNECT_ONE_SHOT)
	figure.go_to(points, wait)
