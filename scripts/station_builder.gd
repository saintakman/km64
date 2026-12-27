class_name DKStationBuilder
extends RefCounted
## Garların kutu modelleri: ortak peron ve data/station_life.json içindeki "features" parçaları.
## Yerel düzen: ray x = 0, peron x 1.8–8.8, bina onun arkasında (+X). z = 0 trenin durma noktası, ileri = -Z.

const GROUND := -1.15
const PLATFORM := -0.25                    ## peronun üst yüzü
const EDGE := 1.8
const OFFSET := 0.3                        ## garın tamamı raydan bu kadar doğuda durur: 3,6 metrelik gövde perona sığsın
const BACK := 8.8
const HALF_LENGTH := 45.0
const STALL_SIGN := Vector3(-1.08, 1.92, 0)  ## tezgâh tabelasının yeri: saçağın ve buzların önü
const WIRE_GAP := 1.75                     ## kapının iki yanında telin durduğu uzaklık
const LAMPS := [-34.0, -20.0, 1.0, 16.0, 32.0]
const SODIUM := Color(1.0, 0.56, 0.2)
const WINDOW := Color(1.0, 0.68, 0.28)
const FONT := DKType.SIGN

const CONCRETE := Color(0.44, 0.45, 0.47)
const SNOW := Color(0.62, 0.66, 0.72)
const DARK := Color(0.12, 0.12, 0.13)
const WOOD := Color(0.3, 0.22, 0.16)
const RUST := Color(0.36, 0.22, 0.16)

var root: Node3D
var config: Dictionary
var code: String
var seats: Array[Transform3D] = []         ## oturulacak yerler (kalça noktası)
var stall_spots: Array = []                ## {"id", "at"}: satıcının yeri
var guard_posts: Array[Transform3D] = []   ## nöbet yerleri
var queue_line: Array[Vector3] = []        ## kontrol kapısındaki kuyruk
var clock_hands: Array[Node3D] = []        ## [akrep, yelkovan]
var hall: DKStationHall                    ## binanın içi; içi kapalı garlarda null

var hall_openings: Array = []              ## salonun önündeki boşluklar: [z0, z1, y0, y1]
var _keep := Rect2()                       ## yerleşkenin yeri: garın uzak manzarası buraya konmaz
var town: DKTown                           ## salonun arkasındaki yerleşke; kasabası olmayan garda null
var fires: Array[Vector3] = []             ## yanan varillerin yeri; çevresinde ısınanlar durur

var _box: DKGreybox
var _rooms := DKWindowRooms.new()
var _drift := DKSnowDrift.new()
var _kit: DKStationKit                     ## Blender parçaları; yalnızca "kit": true olan garda
var _flames: Array = []                    ## [ışık, gücü]
var _front := {}                           ## binanın yüzü: low, wall (DKStationKit.WALLS), tint, window, pier, roof
var _lamp_color := SODIUM
var _canopy := false
var _gate := false                         ## şehre peronun arkasındaki geçitten mi çıkılır?


func _init(station_root: Node3D, station_code: String, station_config: Dictionary, stalls: Dictionary, town_config := {}) -> void:
	root = station_root
	code = station_code
	config = station_config
	_box = DKGreybox.new(root)
	_box.occludes = true
	_box.far_model = true
	if config.get("kit", false):
		_kit = DKStationKit.new(root)
		_kit.solid = true
		_front = {"low": "tugla", "wall": "siva", "tint": "#ebe6db", "window": "pencere", "pier": "paye", "roof": "flat"}
		_front.merge(config.get("front", {}), true)
		_lamp_color = Color(str(config.get("lamp", "#ff8f33")))
		_canopy = "canopy" in config.get("features", [])
	if not town_config.is_empty():
		var area: Array = town_config["area"]
		_keep = Rect2(area[0], area[1], area[2] - area[0], area[3] - area[1])
		for b in town_config["buildings"]:
			_keep = _keep.expand(Vector2(b["at"][2], b["at"][3]))
	_platform(_door_z())
	_building()
	for feature in config.get("features", []):
		call("_feature_" + str(feature))
	var rows := _stall_rows()
	for i in rows.size():
		var id := str(config["stalls"][i])
		_stall(id, stalls[id], rows[i])
	if config.has("hall") and hall.exit == null:
		_side_gate()
	_signs()
	# Her garda devletin bayrağı: peronun kuzey ucunda, tren girerken ilk görülen şey
	DKFlag.pole(root, Vector3(8.2, PLATFORM, -38.5), 7.4, 2.8, PI * 0.5 + 0.8)
	if not town_config.is_empty():
		_town(town_config, stalls)
	if _kit != null:
		_lived_in()
		_air()
		_kit.finish()
	_rooms.finish(root)
	_drift.finish(root)
	_box.finish()


## Tezgâhların z'leri. Sundurmalı garda ilk ikisi direğin önünde kalmasın diye geri çekilir.
func _stall_rows() -> Array:
	var rows: Array = []
	var z := -15.5 if _canopy else -13.0
	for i in config.get("stalls", []).size():
		rows.append(z)
		z += 5.2 if z < -8.0 and i == 0 else 7.0
	return rows


func _town(town_config: Dictionary, stalls: Dictionary) -> void:
	town = DKTown.new(root, town_config, float(config["hall"]["town_door"]), rear(), config["building"], _front, _smoke)
	for clock in town.hands:
		var spot: Transform3D = clock[0]
		_clock_hands(spot * Vector3(0, 0, 0.12), clock[1])
	for stall in town.stalls:
		# Tezgâhın üstü perondakiyle aynıdır, yalnızca sokağın yüksekliğinde durur
		var id := str(stall["id"])
		var foot: Vector3 = stall["at"]
		_box.box("townsign" + id, _paint(Color(str(stalls[id]["color"])).darkened(0.2)), foot + STALL_SIGN, Vector3(0.05, 0.3, 1.5), false)
		_text(str(stalls[id]["sign"]), foot + STALL_SIGN - Vector3(0.03, 0, 0), DKType.fit(str(stalls[id]["sign"]), 0.018, 1.3), Color(0.93, 0.9, 0.8))
		_goods(id, foot.x, foot.z, GROUND)
		_light(foot + Vector3(-0.2, 1.9, 0), Color(1.0, 0.76, 0.46), 1.7, 4.6)


func _paint(color: Color) -> StandardMaterial3D:
	return DKGreybox.paint(color)


## Garın arkasındaki manzara parçası burada durabilir mi: yerleşkenin sokağına ve binasına girmez.
func _clear(x: float, z: float, room := 0.0) -> bool:
	return not _keep.has_area() or not _keep.grow(room).has_point(Vector2(x, z))


## Binanın arka yüzü (x).
func rear() -> float:
	return BACK + 0.7 + float(config["building"]["size"][0])


func has_town() -> bool:
	return config.get("hall", {}).has("town_door")


## Salonunda ikinci kapıya yer olmayan garda şehre peronun arkasındaki geçitten çıkılır.
func _side_gate_z() -> float:
	var b: Dictionary = config["building"]
	var z := float(b["z"]) + float(b["size"][2]) * 0.5 + 1.6
	return z if z <= HALF_LENGTH - 4.0 else float(b["z"]) - float(b["size"][2]) * 0.5 - 1.6


func _side_gate() -> void:
	_gate = true
	hall.exit = DKDoorway.create(root, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(BACK - 0.02, PLATFORM, _side_gate_z())), Color(0.34, 0.3, 0.24), "ŞEHİR")


## Garın adını taşıyan levhalar bina kapısının ve şehir geçidinin önünü kesmez.
func _signs() -> void:
	for z in [-26.0, 9.0, 27.0]:
		var spot: float = z if not config.has("hall") or absf(z - _door_z()) > 3.5 else _door_z() + 6.4
		if _gate and absf(spot - _side_gate_z()) < 3.0:
			spot = _side_gate_z() + 3.2
		_sign(Vector3(7.7, PLATFORM + 2.5, spot))


## Yürünebilen yerlerin haritası; gar kurulup bittikten sonra çıkarılır.
func ground_map() -> DKStationMap:
	var places: Array[Rect2] = [Rect2(DKStationMap.FROM.x, DKStationMap.FROM.y, BACK - 0.25 - DKStationMap.FROM.x, -DKStationMap.FROM.y * 2.0)]
	if hall == null:
		return DKStationMap.new(root, places)
	var half := DKStationHall.DOOR.x * 0.5 - 0.3
	var inside := Rect2(hall.space.position.x, hall.space.position.z, hall.space.size.x, hall.space.size.z)
	places.append(Rect2(BACK - 0.6, hall.door_z - half, inside.position.x - BACK + 1.0, half * 2.0))
	places.append(inside.grow(-0.3))
	if town == null:
		return DKStationMap.new(root, places)
	var back := float(config["hall"]["town_door"])
	places.append(Rect2(inside.end.x - 0.6, back - half, rear() - inside.end.x + 4.4, half * 2.0))
	places.append(Rect2(rear() + 3.3, town.area.position.y + 0.6, town.area.end.x - rear() - 3.7, town.area.size.y - 1.2))
	return DKStationMap.new(root, places, rear() + 1.5)


## Bina kapısının z'si.
func _door_z() -> float:
	var b: Dictionary = config["building"]
	var columns := floori(float(b["size"][2]) / 2.6)
	return float(b["z"]) - b["size"][2] * 0.5 + b["size"][2] * (floori(columns / 2.0) + 0.5) / columns


## İçine girilen garda peronun arka çiti kapının önünde kesilir.
func _platform(door_z: float) -> void:
	var open := config.has("hall")
	for i in 9:
		var z := -HALF_LENGTH + 5.0 + i * 10.0
		_box.box("platform%d" % i, _paint(CONCRETE), Vector3((EDGE + BACK) * 0.5, PLATFORM - 0.45, z), Vector3(BACK - EDGE, 0.9, 10.0))
		# Süpürülmüş peron: kar yalnızca arkada ve kenarlarda birikmiş
		if open and absf(z - door_z) < 6.5:
			continue
		if _kit != null:
			_kit.place("kar_yigini", Vector3(BACK - 0.2, PLATFORM - 0.12, z + 3.0), i * 0.9, Vector3(0.7, 0.55, 1.5))
		_box.box("bank%d" % i, _paint(SNOW), Vector3(BACK - 0.45, PLATFORM + 0.05, z), Vector3(0.9, 0.12, 10.0), false)
		_box.box("bank%d" % i, _paint(SNOW), Vector3(BACK - 0.25, PLATFORM + 0.14, z + 2.0), Vector3(0.5, 0.18, 5.0), false)
	_box.box("edge", _paint(Color(0.72, 0.64, 0.36)), Vector3(EDGE + 0.32, PLATFORM + 0.005, 0), Vector3(0.14, 0.02, HALF_LENGTH * 2), false)
	if _kit != null:
		for i in 9:
			_kit.panel(DKStationKit.PERON, Vector3(EDGE, PLATFORM + 0.008, -HALF_LENGTH + 10.0 * (i + 1)), Vector3(BACK - EDGE, 0, 0), Vector3(0, 0, -10), Color(str(config.get("ground", "#ffffff"))))
	for z in LAMPS:
		_lamp(Vector3(6.9, 0, z))
	_loudspeaker(Vector3(7.4, 0, -12.9 if _canopy else -10.4))
	_loudspeaker(Vector3(7.4, 0, 22.0))
	# Peronun arka çiti ve görünmez sınırları
	for z in range(-44, 45, 4):
		if not open or absf(z - door_z) > 1.5:
			_box.box("fence", _paint(DARK), Vector3(BACK + 0.05, PLATFORM + 0.5, z), Vector3(0.08, 1.0, 0.08), false)
	var spans: Array = [Vector2(-HALF_LENGTH, HALF_LENGTH)]
	if open:
		spans = [Vector2(-HALF_LENGTH, door_z - 1.4), Vector2(door_z + 1.4, HALF_LENGTH)]
		for side in [-1, 1]:
			_barrier(Vector3(BACK + 0.45, 0.8, door_z + side * 1.4), Vector3(0.9, 3.0, 0.1))
	for span in spans:
		var middle: float = (span.x + span.y) * 0.5
		for y in [0.35, 0.85]:
			_box.box("fence", _paint(DARK), Vector3(BACK + 0.05, PLATFORM + y, middle), Vector3(0.04, 0.06, span.y - span.x), false)
		_barrier(Vector3(BACK + 0.1, 0.8, middle), Vector3(0.2, 3.0, span.y - span.x))
	for side in [-1, 1]:
		_barrier(Vector3(5.0, 0.8, side * (HALF_LENGTH - 0.3)), Vector3(8.0, 3.0, 0.2))


func _barrier(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.position = at
	body.add_child(shape)
	root.add_child(body)


func _lamp(at: Vector3) -> void:
	if _kit != null:
		var head := Vector3(at.x - 1.15, PLATFORM + 4.08, at.z)
		if _canopy and at.z > -8.0 and at.z < 16.5:
			return      # sundurmanın altını sarkıtlar aydınlatır
		_kit.place("lamba_diregi", Vector3(at.x, PLATFORM, at.z))
		_box.box("bulb", DKDaylight.lamp(_lamp_color.lerp(Color.WHITE, 0.45)), head, Vector3(0.3, 0.05, 0.3), false)
		_kit.halo(head, _lamp_color, 2.6, 0.75)
		_kit.cone(head, _lamp_color, 4.0, 2.6, 0.24)
		_light(head - Vector3(0, 0.2, 0), _lamp_color, 3.6, 13.0)
		return
	var section := "lamp%d" % int(at.z)
	_box.box(section, _paint(DARK), Vector3(at.x, PLATFORM + 2.2, at.z), Vector3(0.13, 4.4, 0.13), false)
	_box.box(section, _paint(DARK), Vector3(at.x - 0.6, PLATFORM + 4.38, at.z), Vector3(1.3, 0.08, 0.08), false)
	_box.box(section, _paint(DARK), Vector3(at.x - 1.15, PLATFORM + 4.32, at.z), Vector3(0.6, 0.1, 0.3), false)
	_box.box("bulb", DKDaylight.lamp(SODIUM), Vector3(at.x - 1.15, PLATFORM + 4.25, at.z), Vector3(0.5, 0.06, 0.22), false)
	_light(Vector3(at.x - 1.15, PLATFORM + 4.0, at.z), SODIUM, 2.1, 11.0)


func _light(at: Vector3, color: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.position = at
	light.light_cull_mask = 1
	root.add_child(light)
	DKDaylight.night_only(light)


func _sign(at: Vector3) -> void:
	_box.box("sign", _paint(Color(0.17, 0.22, 0.28)), at, Vector3(0.1, 0.74, 3.4), false)
	_box.box("sign", _paint(Color(0.72, 0.71, 0.64)), at + Vector3(0.01, 0, 0), Vector3(0.09, 0.84, 3.5), false)
	for z in [-1.4, 1.4]:
		_box.box("sign", _paint(DARK), Vector3(at.x + 0.06, PLATFORM + 1.1, at.z + z), Vector3(0.08, 2.2, 0.08), false)
	_text(code, at + Vector3(-0.06, 0, 0), DKType.fit(code, 0.034, 3.1), Color(0.92, 0.91, 0.84))


## yaw: -PI/2 raya (batıya) bakar.
func _text(text: String, at: Vector3, pixel: float, color: Color, yaw := -PI * 0.5) -> Label3D:
	var label := DKType.sign_label(root, text, at, yaw, pixel, color)
	label.shaded = true
	return label


func _loudspeaker(at: Vector3) -> void:
	_box.box("speaker", _paint(DARK), Vector3(at.x, PLATFORM + 1.8, at.z), Vector3(0.1, 3.6, 0.1), false)
	for side in [-1, 1]:
		_box.box("speaker", _paint(Color(0.42, 0.43, 0.42)), Vector3(at.x - 0.12, PLATFORM + 3.5, at.z + side * 0.28), Vector3(0.3, 0.32, 0.36), false, Vector3(0, side * 0.5, 0))


## Pencereli, saçaklı ana bina. Yüzü raya bakar.
func _building() -> void:
	var b: Dictionary = config["building"]
	var size := Vector3(b["size"][0], b["size"][1], b["size"][2])
	var wall := Color(str(b["wall"]))
	var z0: float = b["z"]
	var face := BACK + 0.7
	var base := GROUND + 0.5
	var inside := Vector2(INF, INF)
	if config.has("hall"):
		inside = Vector2(config["hall"]["z"][0], config["hall"]["z"][1])
		_hall_front(face, base, size, wall, inside)
	var solid: Array = [Vector2(z0 - size.z * 0.5, z0 + size.z * 0.5)]
	if config.has("hall"):
		solid = [Vector2(z0 - size.z * 0.5, inside.x - 0.14), Vector2(inside.y + 0.14, z0 + size.z * 0.5)]
	for span in solid:
		var pieces := ceili((span.y - span.x) / 8.0)
		for i in pieces:
			var length: float = (span.y - span.x) / pieces
			var z: float = span.x + length * (i + 0.5)
			_box.box("wall%d" % int(z), _paint(wall), Vector3(face + size.x * 0.5, base + size.y * 0.5, z), Vector3(size.x, size.y, length), false)
			_box.box("wall%d" % int(z), _paint(wall.darkened(0.3)), Vector3(face - 0.04, base + 0.6, z), Vector3(0.1, 1.2, length), false)
	var trim := _paint(wall.lightened(0.18))
	_box.box("cornice", trim, Vector3(face + size.x * 0.5, base + size.y, z0), Vector3(size.x + 0.6, 0.24, size.z + 0.6), false)
	var rise := 0.0
	if _kit != null:
		_facade(face, base, size, z0, solid, inside)
		rise = _roof(face, base + size.y, size, z0)
	if rise == 0.0:
		_box.box("roof", _paint(SNOW), Vector3(face + size.x * 0.5, base + size.y + 0.22, z0), Vector3(size.x + 0.4, 0.24, size.z + 0.4), false)
	for z in [z0 - size.z * 0.3, z0 + size.z * 0.34]:
		var top := base + size.y + rise * 0.75
		_box.box("chimney", _paint(wall.darkened(0.4)), Vector3(face + size.x * 0.6, top + 0.8, z), Vector3(0.7, 1.6, 0.7), false)
		if _kit != null:
			_kit_box(DKStationKit.TUGLA, Vector3(face + size.x * 0.6, top + 0.8, z), Vector3(0.74, 1.64, 0.74), Color(0.85, 0.82, 0.8))
	_smoke(Vector3(face + size.x * 0.6, base + size.y + rise * 0.75 + 1.7, z0 - size.z * 0.3), 0.5, 10)
	var rows := maxi(1, floori(size.y / 3.2))
	var columns := floori(size.z / 2.6)
	for row in rows:
		for i in columns:
			var z := z0 - size.z * 0.5 + size.z * (i + 0.5) / columns
			if row == 0 and i == columns / 2:
				continue
			var y := base + 2.05 + row * 3.1
			var lit := hash([code, row, i]) % 10 < 6
			if _kit != null:
				_kit.place(str(_front["window"]), Vector3(face, y, z))
			if row == 0 and z > inside.x + 0.7 and z < inside.y - 0.7:
				_hall_window(Vector3(face, y, z), trim)
				continue
			_box.box("frames", trim, Vector3(face - 0.03, y, z), Vector3(0.1, 1.66, 1.2), false)
			_box.box("frames", _paint(DARK), Vector3(face - 0.07, y, z), Vector3(0.076, 1.46, 1.0), false)
			_rooms.add(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(face - 0.111, y, z)), 1.0, 1.46, lit, hash([code, row, i, 5]))
			_box.box("bars", trim, Vector3(face - 0.1, y + 0.2, z), Vector3(0.06, 0.07, 0.99), false)
			_box.box("bars", trim, Vector3(face - 0.1, y, z), Vector3(0.06, 1.45, 0.07), false)
	# Kapı, basamak ve üstündeki yazı
	var door_z := _door_z()
	if _kit != null and not _canopy:
		_entrance(face, door_z)
		if not config.has("hall"):
			_kit.place("kapi", Vector3(face, PLATFORM, door_z))
	elif not config.has("hall"):
		_box.box("door", _paint(WOOD), Vector3(face - 0.05, base + 1.45, door_z), Vector3(0.12, 2.5, 1.7), false)
		_box.box("door", _paint(DARK), Vector3(face - 0.12, base + 1.4, door_z), Vector3(0.05, 2.4, 0.05), false)
	if _kit == null or _canopy:
		_box.box("door", trim, Vector3(face - 0.3, base + 2.85, door_z), Vector3(0.9, 0.1, 2.3), false)
	if _kit == null or _canopy or size.y > 5.0:
		_name_board(Vector3(face, base + size.y - (0.62 if size.y > 5.0 else 0.36), door_z), 0.046 if size.y > 5.0 else 0.03)
	# Pencere aralarında afişler
	for i in range(1, columns):
		var z := z0 - size.z * 0.5 + size.z * i / columns
		if i % 2 == 1 and absf(z - door_z) > 1.2 and not _stall_rows().any(func(row: float) -> bool: return absf(row - z) < 2.0):
			DKPoster.hang(root, DKPoster.POSTERS[(hash(code) + i) % DKPoster.POSTERS.size()], Vector3(face - 0.1, PLATFORM + 1.55, z), -PI * 0.5, 0.78, 1)
	if config.has("slogan"):
		_slogan(str(config["slogan"]), float(config.get("slogan_z", z0 - size.z * 0.5 - 4.5)))


## Garın adı, yarım sütunların önüne asılı kendi levhasında.
func _name_board(at: Vector3, unit: float) -> void:
	var length := DKType.width(DKType.SIGN, code, 100) / 100.0 * unit * 16.0 + 0.5
	var tall := unit * 15.0
	_box.box("nameboard", _paint(Color(0.17, 0.22, 0.28)), at - Vector3(0.3, 0, 0), Vector3(0.06, tall, length), false)
	for side in [-1, 1]:
		_box.box("nameboard", _paint(DARK), at + Vector3(-0.14, 0, side * length * 0.42), Vector3(0.28, 0.06, 0.06), false)
		_box.box("nameboard", _paint(Color(0.72, 0.71, 0.64)), at + Vector3(-0.3, side * tall * 0.5, 0), Vector3(0.08, 0.04, length), false)
	_text(code, at - Vector3(0.345, 0, 0), unit, Color(0.92, 0.91, 0.84))


## Slogan levhası. Çitin direklerine tutunur; dikenli tel olan garda telin raya bakan yüzüne asılır.
func _slogan(words: String, z: float) -> void:
	var unit := DKType.fit(words, 0.026, 6.0)
	var length := DKType.width(DKType.SIGN, words, 100) / 100.0 * unit * 16.0 + 0.8
	var x := BACK - (0.72 if "checkpoint" in config.get("features", []) else 0.1)
	_box.box("slogan", _paint(Color(0.48, 0.13, 0.11)), Vector3(x, PLATFORM + 1.75, z), Vector3(0.06, 0.7, length), false)
	for side in [-1, 1]:
		_box.box("slogan", _paint(DARK), Vector3(x + 0.07, PLATFORM + 1.05, z + side * length * 0.4), Vector3(0.07, 2.1, 0.07), false)
	_text(words, Vector3(x - 0.045, PLATFORM + 1.75, z), unit, Color(0.9, 0.86, 0.74))


## Salonun önü: dış duvar ince bir kabuktur, pencereleri ve kapısı gerçek boşluktur. Tavanın üstü yine doludur.
func _hall_front(face: float, base: float, size: Vector3, wall: Color, inside: Vector2) -> void:
	var b: Dictionary = config["building"]
	var columns := floori(size.z / 2.6)
	var door_z := _door_z()
	var windows: Array = []
	for i in columns:
		var z := float(b["z"]) - size.z * 0.5 + size.z * (i + 0.5) / columns
		if i != columns / 2 and z > inside.x + 0.7 and z < inside.y - 0.7:
			windows.append([z - 0.5, z + 0.5, base + 1.32, base + 2.78])
	hall = DKStationHall.new(root, config["hall"], face, size.x, door_z, windows)
	var openings := hall_openings
	openings.append_array(windows)
	openings.append([door_z - DKStationHall.DOOR.x * 0.5, door_z + DKStationHall.DOOR.x * 0.5, base, PLATFORM + DKStationHall.DOOR.y])
	openings.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	var top := base + size.y
	var ceiling := hall.space.end.y + 0.1
	_box.wall_along_z("hallfront", _paint(wall), face + 0.06, 0.12, inside + Vector2(-0.14, 0.14), Vector2(base, top), openings)
	for span in [Vector2(inside.x, door_z - 1.0), Vector2(door_z + 1.0, inside.y)]:
		_box.box("hallband", _paint(wall.darkened(0.3)), Vector3(face - 0.04, base + 0.6, (span.x + span.y) * 0.5), Vector3(0.1, 1.2, span.y - span.x), false)
	var middle := (inside.x + inside.y) * 0.5
	_box.wall_along_z("hallback", _paint(wall), face + size.x - 0.05, 0.1, inside + Vector2(-0.14, 0.14), Vector2(base, top), hall.town_door())
	if top - ceiling > 0.1:
		_box.box("halltop", _paint(wall), Vector3(face + size.x * 0.5 + 0.06, (ceiling + top) * 0.5, middle), Vector3(size.x - 0.2, top - ceiling, inside.y - inside.x), false)


## İçi görünen pencere: saydam cam, ince çıtalar. Gece salonun ışığı buradan perona sızar.
func _hall_window(at: Vector3, trim: Material) -> void:
	for side in [-1, 1]:
		_box.box("frames", trim, at + Vector3(-0.03, 0, side * 0.56), Vector3(0.1, 1.66, 0.1), false)
		_box.box("frames", trim, at + Vector3(-0.03, side * 0.79, 0), Vector3(0.1, 0.1, 1.2), false)
	_box.box("bars", trim, at + Vector3(0.05, 0.2, 0), Vector3(0.06, 0.07, 1.0), false)
	_box.box("bars", trim, at + Vector3(0.05, 0, 0), Vector3(0.06, 1.46, 0.07), false)
	_box.box("hallglass", DKGreybox.glow(Color(1.0, 0.82, 0.5, 0.1)), at + Vector3(0.06, 0, 0), Vector3(0.02, 1.46, 1.0), false)


func _stall(id: String, stall: Dictionary, z: float) -> void:
	var color := Color(str(stall["color"]))
	var x := 7.3
	if _kit != null:
		_kit_stall(id, color, x, z)
	else:
		_box_stall(id, color, x, z)
	var plate := Vector3(-0.6, 2.12, 0) if _kit == null else STALL_SIGN - Vector3(0.03, 0, 0)
	_text(str(stall["sign"]), Vector3(x, PLATFORM, z) + plate, DKType.fit(str(stall["sign"]), 0.018, 1.3), Color(0.93, 0.9, 0.8))
	_goods(id, x, z)
	if stall.get("steam", false):
		_smoke(Vector3(x, PLATFORM + 1.46, z - 0.4), 0.12, 8)
	_box.box("bulb", DKDaylight.lamp(Color(1.0, 0.8, 0.5)), Vector3(x + 0.1, PLATFORM + 2.05, z), Vector3(0.1, 0.12, 0.1), false)
	_light(Vector3(x - 0.2, PLATFORM + 1.9, z), Color(1.0, 0.76, 0.46), 0.9 if _kit == null else 1.9, 3.4 if _kit == null else 4.6)
	stall_spots.append({"id": id, "at": Vector3(x + 0.72, PLATFORM, z + 0.2)})


## Blender tezgâhı: çarpışma kutusu ortaktır, tabela saçağın önüne asılıdır.
func _kit_stall(id: String, color: Color, x: float, z: float) -> void:
	_barrier(Vector3(x, PLATFORM + 0.45, z), Vector3(0.95, 0.9, 2.5))
	_kit.place("tezgah", Vector3(x, PLATFORM, z))
	_box.box("sign" + id, _paint(color.darkened(0.2)), Vector3(x, PLATFORM, z) + STALL_SIGN, Vector3(0.05, 0.3, 1.5), false)
	_kit.halo(Vector3(x + 0.1, PLATFORM + 2.05, z), Color(1.0, 0.76, 0.46), 1.0, 0.5)
	if id == "tea":
		_kit.place("soba", Vector3(x + 1.0, PLATFORM, z - 1.75), -PI * 0.5)
		_barrier(Vector3(x + 1.0, PLATFORM + 0.6, z - 1.75), Vector3(0.6, 1.2, 0.6))
		_smoke(Vector3(x + 1.0, PLATFORM + 3.0, z - 1.7), 0.2, 9)
	else:
		_kit.place("sandik", Vector3(x + 0.35, PLATFORM, z + 1.75), 0.2)
		_kit.place("sandik", Vector3(x + 0.4, PLATFORM + 0.52, z + 1.72), -0.25, Vector3(0.8, 0.8, 0.8))
		_barrier(Vector3(x + 0.36, PLATFORM + 0.5, z + 1.74), Vector3(0.75, 1.0, 0.62))


func _box_stall(id: String, color: Color, x: float, z: float) -> void:
	_box.box("stall" + id, _paint(WOOD), Vector3(x, PLATFORM + 0.45, z), Vector3(0.75, 0.9, 2.3))
	_box.box("stall" + id, _paint(WOOD.lightened(0.2)), Vector3(x - 0.05, PLATFORM + 0.93, z), Vector3(0.95, 0.06, 2.5), false)
	for dz in [-1.15, 1.15]:
		_box.box("stall" + id, _paint(WOOD.darkened(0.2)), Vector3(x - 0.35, PLATFORM + 1.15, z + dz), Vector3(0.07, 2.3, 0.07), false)
		_box.box("stall" + id, _paint(WOOD.darkened(0.2)), Vector3(x + 1.1, PLATFORM + 1.2, z + dz), Vector3(0.07, 2.4, 0.07), false)
	# Şeritli tente, üstü karlı
	for i in 6:
		var stripe := color if i % 2 == 0 else Color(0.66, 0.63, 0.55)
		_box.box("awning" + id, _paint(stripe), Vector3(x + 0.32, PLATFORM + 2.36, z - 1.04 + i * 0.415), Vector3(1.75, 0.05, 0.415), false, Vector3(0, 0, 0.16))
	_box.box("awning" + id, _paint(SNOW), Vector3(x + 0.55, PLATFORM + 2.45, z), Vector3(1.1, 0.07, 2.4), false, Vector3(0, 0, 0.16))
	_box.box("awning" + id, _paint(color.darkened(0.25)), Vector3(x - 0.56, PLATFORM + 2.12, z), Vector3(0.05, 0.34, 1.5), false)


func _goods(id: String, x: float, z: float, ground := PLATFORM) -> void:
	var goods := ground + 0.96
	match id:
		"tea":
			var brass := _paint(Color(0.62, 0.46, 0.2))
			_box.box("goods" + id, brass, Vector3(x, goods + 0.22, z - 0.4), Vector3(0.26, 0.36, 0.26), false)
			_box.box("goods" + id, brass, Vector3(x, goods + 0.46, z - 0.4), Vector3(0.14, 0.14, 0.14), false)
			for i in 6:
				_box.box("glasses", _paint(Color(0.6, 0.38, 0.2)), Vector3(x - 0.2, goods + 0.05, z + i * 0.16), Vector3(0.06, 0.1, 0.06), false)
		"newspaper":
			for i in 5:
				_box.box("goods" + id, _paint(Color(0.68, 0.66, 0.6)), Vector3(x - 0.1, goods + 0.05, z - 0.9 + i * 0.45), Vector3(0.42, 0.04 + 0.03 * (i % 3), 0.32), false)
				_box.box("goods" + id, _paint(DARK), Vector3(x - 0.22, goods + 0.11, z - 0.9 + i * 0.45), Vector3(0.05, 0.02, 0.26), false)
		"bread":
			for i in 14:
				_box.box("goods" + id, _paint(Color(0.68, 0.46, 0.22)), Vector3(x - 0.2 + (i % 2) * 0.22, goods + 0.05 + (i % 3) * 0.02, z - 0.9 + (i / 2) * 0.28), Vector3(0.18, 0.09, 0.2), false)
		"fish":
			for i in 9:
				_box.box("goods" + id, _paint(Color(0.45, 0.5, 0.54)), Vector3(x - 0.05, goods + 0.03, z - 0.95 + i * 0.23), Vector3(0.46, 0.06, 0.11), false, Vector3(0, 0.25 * (i % 2), 0))
		"hunter":
			for i in 5:
				_box.box("goods" + id, _paint([Color(0.4, 0.28, 0.17), Color(0.5, 0.46, 0.4), Color(0.6, 0.36, 0.18)][i % 3]), Vector3(x - 0.36, ground + 1.7, z - 0.9 + i * 0.44), Vector3(0.05, 0.7, 0.32), false)
				_box.box("goods" + id, _paint(Color(0.42, 0.16, 0.13)), Vector3(x - 0.05, goods + 0.05, z - 0.9 + i * 0.44), Vector3(0.4, 0.1, 0.2), false)
		"craft":
			for i in 6:
				var stone := Color(0.62, 0.6, 0.56).darkened(0.08 * (i % 3))
				_box.box("goods" + id, _paint(stone), Vector3(x - 0.1, goods + 0.08, z - 0.95 + i * 0.38), Vector3(0.2, 0.16, 0.2), false)
				_box.box("goods" + id, _paint(stone.lightened(0.12)), Vector3(x - 0.1, goods + 0.22 + 0.04 * (i % 2), z - 0.95 + i * 0.38), Vector3(0.12, 0.16 + 0.08 * (i % 2), 0.12), false)
		"black":
			for i in 5:
				_box.box("goods" + id, _paint([Color(0.66, 0.2, 0.16), Color(0.86, 0.5, 0.14), Color(0.3, 0.4, 0.56), Color(0.76, 0.72, 0.6)][i % 4]), Vector3(x - 0.1 + 0.16 * (i % 2), goods + 0.07, z - 0.85 + i * 0.4), Vector3(0.24, 0.14, 0.18), false, Vector3(0, 0.2 * i, 0))
		"knitwear":
			for i in 8:
				var wool: Color = [Color(0.55, 0.2, 0.18), Color(0.7, 0.66, 0.56), Color(0.24, 0.32, 0.42), Color(0.5, 0.42, 0.22)][i % 4]
				_box.box("goods" + id, _paint(wool), Vector3(x - 0.38, ground + 1.82, z - 0.9 + i * 0.25), Vector3(0.05, 0.36, 0.18), false)
				_box.box("goods" + id, _paint(wool.darkened(0.15)), Vector3(x, goods + 0.05, z - 0.9 + i * 0.25), Vector3(0.36, 0.1, 0.2), false)


## Duman ve buhar: küçük kareler hâlinde yükselir.
func _smoke(at: Vector3, size: float, amount: int, shade := 0.5) -> void:
	var smoke := CPUParticles3D.new()
	var puff := BoxMesh.new()
	puff.size = Vector3.ONE * size
	smoke.mesh = puff
	smoke.material_override = DKGreybox.glow(Color(shade, shade, shade * 1.04, 0.2))
	if _kit != null:
		var cloud := QuadMesh.new()
		cloud.size = Vector2.ONE * size * 3.4
		smoke.mesh = cloud
		smoke.material_override = _soft(Color(shade, shade * 0.97, shade * 0.95, 0.34))
	smoke.amount = amount
	smoke.local_coords = true
	smoke.lifetime = 4.0
	smoke.preprocess = 4.0
	smoke.direction = Vector3(0.25, 1, 0.3)
	smoke.spread = 9.0
	smoke.gravity = Vector3(0.1, 0.05, 0.12) * size * 4.0
	smoke.initial_velocity_min = size * 1.6
	smoke.initial_velocity_max = size * 2.6
	smoke.scale_amount_min = 0.5
	smoke.scale_amount_max = 1.6
	smoke.angle_min = 0.0
	smoke.angle_max = 90.0
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.position = at
	root.add_child(smoke)


# --- Blender parçalı gar ---

## Yumuşak kenarlı, kameraya dönen duman ve alev malzemesi.
func _soft(color: Color, add := false) -> StandardMaterial3D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	gradient.add_point(0.45, Color(1, 1, 1, 0.5))
	var disc := GradientTexture2D.new()
	disc.gradient = gradient
	disc.width = 64
	disc.height = 64
	disc.fill = GradientTexture2D.FILL_RADIAL
	disc.fill_from = Vector2(0.5, 0.5)
	disc.fill_to = Vector2(1.0, 0.5)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if add else BaseMaterial3D.BLEND_MODE_MIX
	material.albedo_color = color
	material.albedo_texture = disc
	material.vertex_color_use_as_albedo = true
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	return material


## Binanın yüzü: tuğla dip, dökülmüş sıva, yarım ayaklar. Pencere ve kapı boşlukları açık kalır.
func _facade(face: float, base: float, size: Vector3, z0: float, solid: Array, inside: Vector2) -> void:
	var x := face - 0.016
	var spans: Array = []
	for span in solid:
		spans.append([span, []])
	if hall != null:
		spans.append([inside + Vector2(-0.14, 0.14), hall_openings])
	var low := base + 1.2
	var low_layer: int = DKStationKit.WALLS[_front["low"]]
	var wall_layer: int = DKStationKit.WALLS[_front["wall"]]
	var tint := Color(str(_front["tint"]))
	for entry in spans:
		for band in [Vector2(base, low), Vector2(low, base + size.y)]:
			var holes: Array = []
			for o in entry[1]:
				if o[3] > band.x and o[2] < band.y:
					holes.append([o[0], o[1], maxf(o[2], band.x), minf(o[3], band.y)])
			for part in _box._wall_parts(entry[0], band, holes):
				var rect: Rect2 = part
				var brick: bool = band.x < low
				_kit.panel(low_layer if brick else wall_layer, Vector3(x - (0.085 if brick else 0.0), rect.position.y, rect.position.x),
					Vector3(0, 0, rect.size.x), Vector3(0, rect.size.y, 0), Color(0.9, 0.9, 0.92) if brick else tint, 0.5 if brick and rect.position.y < base + 0.1 else 1.0)
	for side in [-1, 1]:      # binanın iki ucu
		var end: float = z0 + side * (size.z * 0.5 + 0.016)
		var start: float = face if side == 1 else face + size.x
		for band in [[low_layer, base, 1.2, 0.5], [wall_layer, low, size.y - 1.2, 1.0]]:
			_kit.panel(band[0], Vector3(start, band[1], end), Vector3(size.x * side, 0, 0), Vector3(0, band[2], 0), tint.darkened(0.08), band[3])
	var columns := floori(size.z / 2.6)
	for i in columns + 1:
		var z := z0 - size.z * 0.5 + size.z * i / columns
		if i % 2 == 0:
			_kit.place(str(_front["pier"]), Vector3(face, base, z), 0.0, Vector3(1, (size.y - 0.15) / 6.68, 1))


## Beşik ya da düz çatı, saçakta kar ve buz. Döndürdüğü: sırtın saçaktan yüksekliği.
func _roof(face: float, top: float, size: Vector3, z0: float) -> float:
	if _canopy:
		return 0.0
	var half := size.z * 0.5
	var steep: bool = _front["roof"] == "gable"
	for i in int(size.z / 2.0):
		_kit.place("kar_sacagi", Vector3(face - (0.52 if steep else 0.2), top + (0.12 if steep else 0.24), z0 - half + 1.0 + i * size.z / int(size.z / 2.0)))
	if not steep:
		return 0.0
	var rise := size.x * 0.34
	var over := 0.55
	var drop := rise / (size.x * 0.5) * over
	var x0 := face - over
	var x1 := face + size.x + over
	var ridge := face + size.x * 0.5
	var slope := Vector3(ridge - x0, rise + drop, 0)
	var low := top + 0.2 - drop
	var long := size.z + 1.1
	_kit.panel(DKStationKit.KAR, Vector3(x0, low, z0 - long * 0.5), Vector3(0, 0, long), slope)
	_kit.panel(DKStationKit.KAR, Vector3(x1, low, z0 + long * 0.5), Vector3(0, 0, -long), slope * Vector3(-1, 1, 1))
	# Aşağıdan görünen çatı tahtası
	_kit.panel(DKStationKit.TAHTA, Vector3(x0, low - 0.06, z0 + long * 0.5), Vector3(0, 0, -long), slope, Color(0.55, 0.53, 0.52))
	_kit.panel(DKStationKit.TAHTA, Vector3(x1, low - 0.06, z0 - long * 0.5), Vector3(0, 0, long), slope * Vector3(-1, 1, 1), Color(0.55, 0.53, 0.52))
	# Saçak altı ve kar örtüsünün kalınlığı
	_kit.panel(DKStationKit.TAHTA, Vector3(face, top - 0.02, z0 - long * 0.5), Vector3(0, 0, long), Vector3(-over, -drop, 0), Color(0.6, 0.58, 0.56))
	for x in [x0, x1]:
		var way := 1.0 if x == x0 else -1.0
		_kit.panel(DKStationKit.KAR, Vector3(x, low - 0.14, z0 - long * 0.5 * way), Vector3(0, 0, long * way), Vector3(0, 0.14, 0))
	var wall: int = DKStationKit.WALLS["boyali_tahta" if _front["wall"] in ["kutuk", "boyali_tahta"] else _front["wall"]]
	for side in [-1, 1]:
		var z: float = z0 + side * (half + 0.02)
		var near := Vector3(face, top, z)
		var far := Vector3(face + size.x, top, z)
		var peak := Vector3(ridge, top + rise, z)
		if side == 1:
			_kit.gable(wall, near, peak, far, Color(str(_front["tint"])))
		else:
			_kit.gable(wall, far, peak, near, Color(str(_front["tint"])))
		for edge in [x0, x1]:      # kalkan tahtası
			var from := Vector3(edge, low - 0.1, z0 + side * long * 0.5)
			var to := Vector3(ridge, top + rise + 0.1, z0 + side * long * 0.5)
			var right := (to - from) if (edge == x0) == (side == 1) else (from - to)
			_kit.panel(DKStationKit.EMAYE, from if (edge == x0) == (side == 1) else to, right, Vector3(0, 0.24, 0), Color(0.75, 0.82, 0.86))
	return rise


## Girişin üstündeki küçük sundurma, garın adı ve lambası.
func _entrance(face: float, z: float) -> void:
	_kit.place("sacak", Vector3(face, PLATFORM, z))
	_box.box("nameboard", _paint(Color(0.17, 0.22, 0.28)), Vector3(face - 0.95, PLATFORM + 2.72, z), Vector3(0.05, 0.34, 1.9), false)
	_text(code, Vector3(face - 0.99, PLATFORM + 2.72, z), 0.018, Color(0.92, 0.91, 0.84))
	var bulb := Vector3(face - 0.45, PLATFORM + 2.62, z)
	_box.box("bulb", DKDaylight.lamp(Color(1.0, 0.84, 0.56)), bulb, Vector3(0.14, 0.1, 0.14), false)
	_kit.halo(bulb, Color(1.0, 0.7, 0.36), 1.6, 0.6)
	_light(bulb - Vector3(0.25, 0.2, 0), Color(1.0, 0.7, 0.4), 1.7, 5.5)


## Kit dokusuyla kaplı kutu.
func _kit_box(layer: int, center: Vector3, size: Vector3, tint := Color.WHITE) -> void:
	var h := size * 0.5
	_kit.panel(layer, center + Vector3(-h.x, -h.y, -h.z), Vector3(0, 0, size.z), Vector3(0, size.y, 0), tint)
	_kit.panel(layer, center + Vector3(h.x, -h.y, h.z), Vector3(0, 0, -size.z), Vector3(0, size.y, 0), tint)
	_kit.panel(layer, center + Vector3(-h.x, -h.y, h.z), Vector3(size.x, 0, 0), Vector3(0, size.y, 0), tint)
	_kit.panel(layer, center + Vector3(h.x, -h.y, -h.z), Vector3(-size.x, 0, 0), Vector3(0, size.y, 0), tint)


## Peronda duran eşya. [parça, x, yükseklik, z, dönüş]
const CLUTTER := {
	"village": [["el_arabasi", 7.5, 0.0, 27.0, -0.2], ["sandik", 7.5, 0.52, 26.6, 1.5], ["cuval", 7.5, 0.52, 27.4, 0.0], ["fici", 8.15, 0.0, -10.5, 0.0], ["fici", 8.2, 0.0, -4.9, 1.0], ["fici", 7.75, 0.0, -4.7, 2.0],
		["odun", 8.3, 0.0, 22.5, 0.0], ["odun", 8.3, 0.0, 24.2, 0.05], ["denk", 7.6, 0.0, 14.2, 0.6], ["denk", 7.85, 0.0, 18.4, 2.0], ["bavul_kahve", 7.75, 0.0, -1.95, 1.7], ["cuval", 8.2, 0.0, -24.0, 0.3], ["cuval", 8.3, 0.0, -23.4, 1.4],
		["cuval", 7.8, 0.0, -23.5, 2.2], ["cop_kovasi", 8.2, 0.0, 10.2, 0.0], ["kar_yigini", 8.0, 0.0, 36.0, 1.2], ["kar_yigini", 8.1, 0.0, -33.0, 0.4], ["sandik", 6.65, 0.0, 9.6, 0.3], ["denk", 6.6, 0.0, 3.2, 0.9]],
	"work": [["el_arabasi", 7.4, 0.0, 26.5, 0.15], ["varil", 7.4, 0.52, 26.0, 0.0], ["varil", 7.4, 0.52, 26.8, 0.0], ["varil", 8.2, 0.0, 29.8, 0.0], ["varil", 8.25, 0.0, 30.5, 1.0], ["varil", 7.65, 0.0, 30.2, 2.0], ["sandik", 8.0, 0.0, -25.0, 0.2],
		["sandik", 8.05, 0.52, -25.0, -0.3], ["sandik", 7.9, 0.0, -24.0, 1.4], ["odun", 8.3, 0.0, 21.5, 0.0], ["cuval", 8.2, 0.0, -1.2, 0.0], ["cuval", 8.25, 0.0, -0.6, 1.0], ["cuval", 7.75, 0.0, -0.9, 2.0], ["cop_kovasi", 8.2, 0.0, 1.0, 0.0],
		["kar_yigini", 8.0, 0.0, 37.0, 1.2], ["kar_yigini", 8.1, 0.0, -32.5, 0.4], ["bavul_kucuk", 6.7, 0.0, 9.6, 0.5]],
	"army": [["sandik", 8.0, 0.0, -25.0, 0.0], ["sandik", 8.0, 0.52, -25.0, 0.05], ["sandik", 8.0, 0.0, -24.3, 0.0], ["sandik", 8.0, 0.52, -24.3, -0.04], ["sandik", 8.0, 0.0, -23.6, 0.0], ["varil", 8.2, 0.0, 27.0, 0.0], ["varil", 8.2, 0.0, 27.7, 1.0],
		["varil", 8.2, 0.0, 28.4, 2.0], ["varil", 7.55, 0.0, 27.35, 2.0], ["varil", 7.55, 0.0, 28.05, 0.5], ["sandik", 8.0, 0.0, -1.0, 0.0], ["sandik", 8.0, 0.0, -0.3, 0.0], ["sandik", 8.0, 0.52, -0.65, 0.0], ["kar_yigini", 8.0, 0.0, 36.0, 1.2], ["kar_yigini", 8.1, 0.0, -33.0, 0.4]],
}


## Bekleyen bir garın bıraktıkları: bavullar, yük arabaları, çuvallar, ateş varili, kürenmiş kar.
func _lived_in() -> void:
	var y := PLATFORM
	if config.has("clutter"):
		for thing in CLUTTER[config["clutter"]]:
			var z: float = thing[3]
			if hall != null and thing[1] > 7.0 and absf(z - _door_z()) < 1.3:
				z = _door_z() + 1.5                      # kapının önü boş kalır
			_kit.place(thing[0], Vector3(thing[1], y + thing[2], z), thing[4])
		_fire(Vector3(5.7, y, 16.5))
		_fire(Vector3(6.6, y, -29.0))
		return
	for spot in [["el_arabasi", 7.3, -23.5, 0.12], ["el_arabasi", 7.5, 27.0, -0.2], ["cop_kovasi", 8.2, -5.0, 0.0], ["cop_kovasi", 8.2, 18.4, 0.0],
		["kar_yigini", 8.1, -28.5, 0.4], ["kar_yigini", 8.0, 38.0, 1.2], ["cuval", 7.0, -23.9, 0.3], ["denk", 7.9, 24.9, 0.6], ["cuval", 8.3, 25.4, 1.0], ["cuval", 8.35, 24.8, 2.0]]:
		_kit.place(spot[0], Vector3(spot[1], y, spot[2]), spot[3])
	# Arabaların üstü
	for load in [["bavul_yesil", 7.35, 0.52, -23.9, 0.2], ["bavul_kahve", 7.2, 0.52, -23.2, 1.4], ["bavul_kucuk", 7.36, 1.02, -23.9, 0.5], ["denk", 7.42, 0.52, -23.0, 0.0],
		["sandik", 7.5, 0.52, 26.6, 1.5], ["sandik", 7.45, 1.03, 26.62, 1.2], ["cuval", 7.55, 0.52, 27.4, 0.0]]:
		_kit.place(load[0], Vector3(load[1], y + load[2], load[3]), load[4], Vector3.ONE * 0.95)
	# Bankların yanında bekleyen eşya
	for seat in [[-3.4, -1.25, "bavul_kahve"], [-3.4, -1.62, "bavul_kucuk"], [-3.4, 1.3, "denk"], [12.6, 1.3, "bavul_yesil"], [12.6, 1.72, "bavul_kahve"], [12.6, -1.35, "cuval"], [20.0, -1.3, "bavul_kucuk"], [20.0, 1.35, "bavul_yesil"]]:
		_kit.place(seat[2], Vector3(7.75, y, seat[0] + seat[1]), PI * 0.5 + 0.35 * sin(seat[1] * 7.0))
	# Grupların ayağının dibinde
	for pile in [[6.6, 2.2, "bavul_yesil", 0.4], [6.75, 2.75, "bavul_kahve", 1.2], [6.65, 9.1, "sandik", 0.3], [6.7, 9.75, "denk", 0.2], [5.1, -15.6, "bavul_kahve", 1.9]]:
		_kit.place(pile[2], Vector3(pile[0], y, pile[1]), pile[3])
	_fire(Vector3(5.7, y, 16.5))
	_fire(Vector3(6.6, y, -29.0))


## Varilde ateş: alev, kıvılcım, titreyen ışık.
func _fire(at: Vector3) -> void:
	fires.append(at)
	_barrier(at + Vector3(0, 0.45, 0), Vector3(0.55, 0.9, 0.55))
	_kit.place("ates_varili", at, at.z)
	var flame := CPUParticles3D.new()
	var tongue := QuadMesh.new()
	tongue.size = Vector2(0.3, 0.42)
	flame.mesh = tongue
	flame.material_override = _soft(Color(1.0, 0.42, 0.1, 0.55), true)
	flame.amount = 16
	flame.lifetime = 0.75
	flame.preprocess = 1.0
	flame.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	flame.emission_sphere_radius = 0.13
	flame.direction = Vector3.UP
	flame.spread = 8.0
	flame.gravity = Vector3(0, 0.7, 0)
	flame.initial_velocity_min = 0.35
	flame.initial_velocity_max = 0.8
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 0.7))
	shrink.add_point(Vector2(0.25, 1.0))
	shrink.add_point(Vector2(1, 0.1))
	flame.scale_amount_curve = shrink
	flame.position = at + Vector3(0, 0.88, 0)
	root.add_child(flame)
	_smoke(at + Vector3(0, 1.6, 0), 0.22, 9, 0.24)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.45, 0.14)
	light.omni_range = 7.0
	light.position = at + Vector3(0, 1.25, 0)
	light.light_cull_mask = 1
	root.add_child(light)
	_flames.append([light, 2.8 if not DKDaylight.is_day else 0.8])
	_kit.halo(at + Vector3(0, 1.0, 0), Color(1.0, 0.42, 0.12), 2.2, 0.55)


## Kar, alçak sis, trenin altından sızan buhar.
func _air() -> void:
	_kit.horizon(Color(str(config.get("glow", "#9e5c33"))), 130.0, 46.0, float(config.get("glow_strength", 0.17)))
	DKStationKit.snowfall(root, int(config.get("snow", 2600)), LAMPS.filter(func(z: float) -> bool: return not _canopy or z < -8.0 or z > 16.5),
		Vector4(4.2, 9.4, -8.0, 16.0) if _canopy else Vector4(BACK + 0.2, BACK + 8.0, -30.0, 30.0), rear() if has_town() else INF)
	var mist := CPUParticles3D.new()
	var bank := QuadMesh.new()
	bank.size = Vector2(9.0, 2.6)
	mist.mesh = bank
	var shade := Color(0.3, 0.34, 0.44, 0.11) if not DKDaylight.is_day else Color(0.72, 0.74, 0.78, 0.16)
	mist.material_override = _soft(shade)
	mist.amount = 14
	mist.lifetime = 22.0
	mist.preprocess = 22.0
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = Vector3(5.0, 0.4, 42.0)
	mist.direction = Vector3(0.2, 0, 1)
	mist.gravity = Vector3.ZERO
	mist.initial_velocity_min = 0.1
	mist.initial_velocity_max = 0.35
	mist.color_ramp = _fade()
	mist.position = Vector3(3.5, PLATFORM + 0.7, 0)
	root.add_child(mist)
	for z in [-7.5, 2.5, 13.0]:
		var steam := CPUParticles3D.new()
		var puff := QuadMesh.new()
		puff.size = Vector2(0.9, 0.9)
		steam.mesh = puff
		steam.material_override = _soft(Color(0.55, 0.55, 0.58, 0.2))
		steam.amount = 12
		steam.lifetime = 3.2
		steam.preprocess = 3.2
		steam.direction = Vector3(1, 0.7, 0.3)
		steam.spread = 22.0
		steam.gravity = Vector3(0, 0.12, 0)
		steam.initial_velocity_min = 0.3
		steam.initial_velocity_max = 0.7
		steam.scale_amount_min = 0.5
		steam.scale_amount_max = 1.5
		steam.color_ramp = _fade()
		steam.position = Vector3(1.66, PLATFORM - 0.25, z)
		root.add_child(steam)


func _fade() -> Gradient:
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.3, Color(1, 1, 1, 1))
	return fade


func has_kit() -> bool:
	return _kit != null


## Ateşin titremesi.
func flicker(time: float) -> void:
	for i in _flames.size():
		_flames[i][0].light_energy = _flames[i][1] * (0.82 + 0.13 * sin(time * 9.0 + i * 2.0) + 0.09 * sin(time * 23.0 + i))


# --- Gara özgü parçalar ---

func _feature_benches() -> void:
	for z in [-3.4, 12.6, 20.0]:
		var x := 7.9
		if _kit != null:
			_barrier(Vector3(x, PLATFORM + 0.3, z), Vector3(0.5, 0.6, 2.0))
			_kit.place("bank", Vector3(x, PLATFORM, z))
			for dz in [-0.8, 0.8]:
				seats.append(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(x + 0.02, PLATFORM + 0.47, z + dz * 0.6)))
			continue
		_box.box("bench", _paint(WOOD.lightened(0.1)), Vector3(x, PLATFORM + 0.44, z), Vector3(0.46, 0.06, 2.0))
		_box.box("bench", _paint(WOOD.lightened(0.1)), Vector3(x + 0.24, PLATFORM + 0.76, z), Vector3(0.05, 0.36, 2.0), false)
		for dz in [-0.8, 0.8]:
			_box.box("bench", _paint(DARK), Vector3(x, PLATFORM + 0.2, z + dz), Vector3(0.42, 0.42, 0.07), false)
			seats.append(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(x + 0.02, PLATFORM + 0.47, z + dz * 0.6)))


func _feature_clock_tower() -> void:
	var at := Vector3(BACK + 3.4, 0, 2.0)
	var stone := _paint(Color(0.46, 0.43, 0.37))
	# Kule salonun tavanından yukarıda başlar
	_box.box("tower", stone, at + Vector3(0, 9.2, 0), Vector3(5.6, 5.4, 6.0), false)
	_box.box("tower", _paint(Color(0.56, 0.53, 0.46)), at + Vector3(0, 12.0, 0), Vector3(6.2, 0.4, 6.6), false)
	_box.box("tower", _paint(SNOW), at + Vector3(0, 12.35, 0), Vector3(5.6, 0.4, 6.0), false)
	_box.box("tower", stone, at + Vector3(0, 13.4, 0), Vector3(2.6, 2.0, 2.8), false)
	_box.box("tower", _paint(DARK), at + Vector3(0, 16.0, 0), Vector3(0.16, 3.4, 0.16), false)
	_clock(at + Vector3(-2.9, 9.6, 0), 1.5)
	_clock(Vector3(6.6, PLATFORM + 3.0, -5.4), 0.34)


## Raya bakan yuvarlak saat. Akrep ve yelkovanı oyun saatini gösterir.
func _clock(at: Vector3, radius: float) -> void:
	var face := CylinderMesh.new()
	face.top_radius = radius
	face.bottom_radius = radius
	face.height = 0.1
	face.radial_segments = 16
	face.rings = 1
	var turn := Basis(Vector3.BACK, PI * 0.5)
	_box.add_mesh("clock", _paint(DARK), face, Transform3D(turn.scaled(Vector3(1, 1.12, 1.12)), at + Vector3(0.03, 0, 0)))
	_box.add_mesh("dial", DKDaylight.lamp(Color(0.95, 0.88, 0.66), Color(0.66, 0.66, 0.62)), face, Transform3D(turn, at))
	for i in 12:
		var a := TAU * i / 12.0
		_box.box("ticks", DKGreybox.glow(DARK), at + Vector3(-0.06, cos(a) * radius * 0.85, sin(a) * radius * 0.85), Vector3(0.02, radius * 0.09, radius * 0.09), false)
	_clock_hands(at + Vector3(-0.08, 0, 0), radius)
	if radius < 1.0:
		_box.box("clockpost", _paint(DARK), Vector3(at.x + 0.12, (PLATFORM + at.y) * 0.5, at.z), Vector3(0.09, at.y - PLATFORM, 0.09), false)


## Batıya bakan kadranın akrebi ve yelkovanı.
func _clock_hands(at: Vector3, radius: float) -> void:
	for length in [0.5, 0.78]:
		var hand := Node3D.new()
		hand.position = at
		root.add_child(hand)
		var box := DKGreybox.new(hand)
		box.box("hand", DKGreybox.glow(DARK), Vector3(0, radius * length * 0.45, 0), Vector3(0.02, radius * length, radius * (0.1 if length < 0.6 else 0.06)), false)
		box.finish()
		clock_hands.append(hand)


func _feature_canopy() -> void:
	for i in 5:
		var z := -8.0 + i * 6.0
		if _kit != null:
			_barrier(Vector3(6.2, PLATFORM + 1.5, z), Vector3(0.36, 3.0, 0.36))
			_kit.place("sundurma_diregi", Vector3(6.2, PLATFORM, z))
			if i < 4:
				_kit.place("sundurma_cati", Vector3(6.2, PLATFORM, z + 3.0))
				var bulb := Vector3(5.4, PLATFORM + 2.76, z + 3.0)
				_kit.place("sarkit_lamba", Vector3(5.4, PLATFORM + 3.4, z + 3.0))
				_box.box("bulb", DKDaylight.lamp(Color(1.0, 0.84, 0.56)), bulb, Vector3(0.16, 0.1, 0.16), false)
				_kit.halo(bulb, Color(1.0, 0.66, 0.32), 1.7, 0.7)
				_kit.cone(bulb, Color(1.0, 0.66, 0.32), 2.7, 1.9, 0.17)
				_light(bulb - Vector3(0, 0.15, 0), Color(1.0, 0.66, 0.34), 2.5, 8.0)
			continue
		var iron := _paint(Color(0.2, 0.25, 0.24))
		_box.box("post", iron, Vector3(6.2, PLATFORM + 1.75, z), Vector3(0.16, 3.5, 0.16))
		_box.box("post", iron, Vector3(6.2, PLATFORM + 3.3, z), Vector3(1.6, 0.1, 0.1), false)
		if i < 4:
			_box.box("roof%d" % i, _paint(Color(0.26, 0.3, 0.29)), Vector3(7.1, PLATFORM + 3.62, z + 3.0), Vector3(4.6, 0.12, 6.0), false)
			_box.box("roof%d" % i, _paint(SNOW), Vector3(7.1, PLATFORM + 3.74, z + 3.0), Vector3(4.4, 0.14, 6.0), false)
			_box.box("valance", iron, Vector3(4.8, PLATFORM + 3.5, z + 3.0), Vector3(0.06, 0.34, 6.0), false)


func _feature_banners() -> void:
	for z in [-17.0, 24.0, 37.0]:
		DKFlag.pole(root, Vector3(8.4, PLATFORM, z), 4.6, 1.7, PI * 0.5)


## Şehir silueti: aynı kalıptan çıkmış apartman blokları.
func _feature_city() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(code)
	for i in 9:
		var size := Vector3(9, rng.randf_range(13, 24), rng.randf_range(14, 20))
		var at := Vector3(rng.randf_range(30, 52), GROUND + size.y * 0.5, -78 + i * 19.0)
		_box.box("block%d" % i, _paint(Color(0.36, 0.37, 0.38).darkened(rng.randf() * 0.2)), at, size, false)
		for floor_index in floori(size.y / 3.0) - 1:
			for column in floori(size.z / 2.6):
				if rng.randf() < 0.6:
					var lit := rng.randf() < 0.45
					_box.box("blockwindow", DKDaylight.lamp(WINDOW.darkened(0.25) if lit else Color(0.05, 0.06, 0.08), Color(0.24, 0.26, 0.28)),
						at + Vector3(-size.x * 0.5 - 0.05, -size.y * 0.5 + 2.4 + floor_index * 3.0, -size.z * 0.5 + 1.6 + column * 2.6), Vector3(0.1, 1.3, 1.2), false)


## Öteki yandaki kör hatta bekleyen yük vagonları.
func _feature_freight() -> void:
	for x in [-8.76, -7.24]:
		_box.box("siding", _paint(Color(0.34, 0.33, 0.36)), Vector3(x, GROUND + 0.12, 0), Vector3(0.07, 0.14, 110), false)
	for i in 5:
		var z := -34.0 + i * 13.0
		var color: Color = [RUST, Color(0.3, 0.33, 0.28), Color(0.34, 0.26, 0.2)][i % 3]
		var section := "wagon%d" % i
		_text("KH %d" % (4100 + i * 37), Vector3(-6.44, GROUND + 1.85, z + 4.0), 0.02, Color(0.75, 0.74, 0.68), PI * 0.5)
		if _kit != null:
			_kit.place("vagon", Vector3(-8, GROUND + 0.2, z), PI * (i % 2))
			continue
		_box.box(section, _paint(DARK), Vector3(-8, GROUND + 0.75, z), Vector3(2.2, 0.5, 11.6), false)
		_box.box(section, _paint(color), Vector3(-8, GROUND + 2.35, z), Vector3(2.8, 2.7, 11.4), false)
		_box.box(section, _paint(color.darkened(0.25)), Vector3(-6.57, GROUND + 2.3, z), Vector3(0.08, 2.4, 2.6), false)
		for dz in [-5.0, -3.0, 3.0, 5.0]:
			_box.box(section, _paint(color.darkened(0.35)), Vector3(-6.57, GROUND + 2.35, z + dz), Vector3(0.06, 2.6, 0.12), false)
		_box.box(section, _paint(SNOW), Vector3(-8, GROUND + 3.78, z), Vector3(2.7, 0.16, 11.3), false)


func _feature_water_tower() -> void:
	if _kit != null:
		var foot := Vector3(14.0, GROUND, -16.0)
		_kit.place("su_kulesi", foot, 0.4)
		_box.box("waterwindow", DKDaylight.lamp(WINDOW), foot + Vector3(-2.0, 3.2, 0), Vector3(0.12, 1.1, 0.7), false)
		_kit.halo(foot + Vector3(-2.2, 3.2, 0), Color(1.0, 0.7, 0.36), 1.8, 0.4)
		return
	var at := Vector3(14.0, GROUND, -16.0)
	var brick := _paint(Color(0.42, 0.27, 0.21))
	_box.box("water", brick, at + Vector3(0, 4.0, 0), Vector3(3.4, 8.0, 3.4), false)
	_box.box("water", _paint(WOOD), at + Vector3(0, 9.6, 0), Vector3(5.0, 3.4, 5.0), false)
	var roof := PrismMesh.new()
	roof.size = Vector3(5.6, 1.7, 5.6)
	_box.add_mesh("waterroof", _paint(SNOW), roof, Transform3D(Basis.IDENTITY, at + Vector3(0, 12.1, 0)))
	_box.box("waterwindow", DKDaylight.lamp(WINDOW), at + Vector3(-1.75, 3.0, 0), Vector3(0.1, 1.2, 0.8), false)


## Ufukta baraj duvarı ve hattı kesen yüksek gerilim direkleri.
func _feature_dam() -> void:
	if _kit != null:
		for i in 8:
			var z := -112.0 + i * 16.0
			_kit.place("baraj", Vector3(62, GROUND, z))
			var lamp := Vector3(61.0, GROUND + 20.4, z)
			_box.box("damlamp", DKDaylight.lamp(Color(1.0, 0.85, 0.6)), lamp, Vector3(0.6, 0.4, 0.6), false)
			_kit.halo(lamp, Color(1.0, 0.8, 0.5), 7.0, 0.7)
			_kit.halo(lamp - Vector3(5, 9, -4), Color(0.7, 0.85, 1.0), 12.0, 0.16)
		for i in 3:
			if _clear(24.0 + i * 13.0, -34.0 - i * 5.0, 3.0):
				_kit.place("pilon", Vector3(24.0 + i * 13.0, GROUND, -34.0 - i * 5.0), 1.2)
		return
	for i in 7:
		var z := -96.0 + i * 16.0
		_box.box("dam%d" % i, _paint(Color(0.42, 0.44, 0.46)), Vector3(74, GROUND + 9, z), Vector3(8, 18, 16), false, Vector3(0, 0, -0.12))
		_box.box("dam%d" % i, _paint(Color(0.3, 0.32, 0.34)), Vector3(70.2, GROUND + 9, z), Vector3(1.2, 17, 1.6), false, Vector3(0, 0, -0.12))
		_box.box("damlamp", DKDaylight.lamp(Color(1.0, 0.85, 0.6)), Vector3(71, GROUND + 18.8, z), Vector3(0.7, 0.5, 0.7), false)
	var steel := _paint(Color(0.24, 0.25, 0.27))
	for i in 3:
		var at := Vector3(26.0 + i * 17.0, GROUND, -30.0 - i * 9.0)
		for x in [-1.3, 1.3]:
			_box.box("pylon", steel, at + Vector3(x * 0.6, 7.5, 0), Vector3(0.2, 15.2, 0.2), false, Vector3(0, 0, x * 0.08))
		for y in [10.5, 13.0]:
			_box.box("pylon", steel, at + Vector3(0, y, 0), Vector3(0.2, 0.2, 7.0), false)


func _feature_sledge() -> void:
	if _kit != null:
		_kit.place("at", Vector3(12.0, GROUND, -3.6), 0.1)
		_kit.place("kizak", Vector3(12.0, GROUND, -0.6), 0.1)
		return
	var at := Vector3(12.2, GROUND, -3.0)
	var hide := _paint(Color(0.3, 0.2, 0.14))
	_box.box("horse", hide, at + Vector3(0, 1.35, 0), Vector3(0.55, 0.65, 1.5), false)
	_box.box("horse", hide, at + Vector3(0, 1.85, -0.85), Vector3(0.28, 0.85, 0.36), false, Vector3(0.5, 0, 0))
	_box.box("horse", hide, at + Vector3(0, 2.2, -1.25), Vector3(0.24, 0.28, 0.62), false, Vector3(0.35, 0, 0))
	_box.box("horse", _paint(DARK), at + Vector3(0, 2.0, -0.62), Vector3(0.1, 0.7, 0.16), false, Vector3(0.5, 0, 0))
	_box.box("horse", _paint(DARK), at + Vector3(0, 1.2, 0.8), Vector3(0.12, 0.8, 0.1), false)
	for x in [-0.18, 0.18]:
		for z in [-0.58, 0.58]:
			_box.box("horse", hide, at + Vector3(x, 0.52, z), Vector3(0.14, 1.05, 0.16), false)
	for x in [-0.5, 0.5]:
		_box.box("sledge", _paint(WOOD), at + Vector3(x, 0.12, 3.0), Vector3(0.08, 0.12, 3.0), false)
		_box.box("sledge", _paint(WOOD), at + Vector3(x * 0.8, 0.9, 0.9), Vector3(0.06, 0.06, 2.6), false)
	_box.box("sledge", _paint(WOOD.lightened(0.1)), at + Vector3(0, 0.5, 3.0), Vector3(1.2, 0.5, 2.4), false)
	for i in 3:
		_box.box("sledge", _paint(Color(0.5, 0.44, 0.32)), at + Vector3(-0.1 + i * 0.1, 0.95, 2.3 + i * 0.65), Vector3(0.8, 0.5, 0.55), false, Vector3(0, i * 0.3, 0))


func _feature_trees() -> void:
	if _kit != null:
		var pick := RandomNumberGenerator.new()
		pick.seed = hash(code) + 1
		var pines: bool = config.get("clutter", "") == "work"
		for i in (54 if pines else 26):
			var at := Vector3(pick.randf_range(18, 46), GROUND, pick.randf_range(-62, 62))
			if absf(at.z - float(config["building"]["z"])) < 11.0 and at.x < 21.0 or not _clear(at.x, at.z, 2.5):
				continue
			_kit.place("cam" if pines or i % 4 == 0 else "hus", at, pick.randf() * TAU, Vector3.ONE * pick.randf_range(0.7, 1.35))
		if pines:      # hattın öbür yanı
			for i in 26:
				_kit.place("cam", Vector3(pick.randf_range(-30, -9), GROUND, pick.randf_range(-62, 62)), pick.randf() * TAU, Vector3.ONE * pick.randf_range(0.7, 1.3))
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(code) + 1
	for i in 16:
		var at := Vector3(rng.randf_range(19, 34), GROUND, -46 + i * 6.0)
		_box.box("birch", _paint(Color(0.58, 0.57, 0.54)), at + Vector3(0, 3.0, 0), Vector3(0.2, 6.0, 0.2), false, Vector3(0, 0, rng.randf_range(-0.05, 0.05)))
		for j in 5:
			_box.box("birch2", _paint(Color(0.2, 0.17, 0.17)), at + Vector3(0, 3.2 + j * 0.6, 0), Vector3(0.06, 1.7 - j * 0.2, 0.06), false, Vector3(rng.randf_range(-0.9, 0.9), 0, rng.randf_range(-0.9, 0.9)))


## Dikenli telli çit, kollu bariyer ve nöbetçi kulübesi. Vardiya kuyruğu buradan geçer.
func _feature_checkpoint() -> void:
	if _kit != null:
		_kit_checkpoint()
		return
	var wire := _paint(Color(0.3, 0.3, 0.32))
	for z in range(-44, 46, 3):
		if absi(z + 14) < 3:
			continue
		_box.box("wire", _paint(CONCRETE.darkened(0.15)), Vector3(BACK - 0.2, PLATFORM + 1.35, z), Vector3(0.14, 2.7, 0.14), false)
		_box.box("wire", _paint(CONCRETE.darkened(0.15)), Vector3(BACK - 0.36, PLATFORM + 2.82, z), Vector3(0.1, 0.5, 0.1), false, Vector3(0, 0, 0.7))
	for part in [Vector2(-44.5, -16.4), Vector2(-11.6, 44.5)]:
		for i in 7:
			var y := PLATFORM + 0.45 + i * 0.38
			_box.box("wire2", wire, Vector3(BACK - 0.2 - maxf(0.0, i - 5) * 0.17, y, (part.x + part.y) * 0.5), Vector3(0.022, 0.022, part.y - part.x), false)
	var gate := -14.0
	_box.box("booth", _paint(Color(0.3, 0.35, 0.3)), Vector3(7.7, PLATFORM + 1.15, gate + 3.2), Vector3(1.3, 2.3, 1.3))
	_box.box("booth", _paint(SNOW), Vector3(7.7, PLATFORM + 2.37, gate + 3.2), Vector3(1.6, 0.14, 1.6), false)
	_box.box("boothwindow", DKDaylight.lamp(WINDOW), Vector3(7.03, PLATFORM + 1.5, gate + 3.2), Vector3(0.06, 0.6, 0.7), false)
	for i in 8:
		_box.box("bar%d" % (i % 2), _paint(Color(0.7, 0.68, 0.62) if i % 2 == 0 else Color(0.55, 0.13, 0.11)), Vector3(BACK - 0.35, PLATFORM + 1.0, gate - 1.9 + i * 0.52), Vector3(0.1, 0.1, 0.52), false)
	_light(Vector3(7.4, PLATFORM + 2.9, gate), Color(0.9, 0.95, 1.0), 1.4, 7.0)
	guard_posts.append(Transform3D(Basis(Vector3.UP, PI), Vector3(7.5, PLATFORM, gate + 1.7)))
	guard_posts.append(Transform3D(Basis(Vector3.UP, 0.0), Vector3(7.9, PLATFORM, gate - 2.3)))
	for i in 9:
		queue_line.append(Vector3(7.6 - minf(i, 2) * 0.75, PLATFORM, gate - 0.1 - maxf(0.0, i - 2) * 0.85))


func _feature_watchtower() -> void:
	if _kit != null:
		var foot := Vector3(13.0, GROUND, -27.0)
		_kit.place("gozetleme", foot)
		var lens := foot + Vector3(-2.15, 8.7, 0.5)
		_box.box("beam", DKDaylight.lamp(Color(0.95, 0.97, 1.0)), lens, Vector3(0.05, 0.44, 0.44), false)
		_kit.halo(lens - Vector3(0.1, 0, 0), Color(0.8, 0.9, 1.0), 3.4, 0.9)
		_searchlight(lens - Vector3(0.1, 0, 0))
		return
	var at := Vector3(13.0, GROUND, -27.0)
	for x in [-1.1, 1.1]:
		for z in [-1.1, 1.1]:
			_box.box("watch", _paint(WOOD.darkened(0.2)), at + Vector3(x, 3.6, z), Vector3(0.22, 7.2, 0.22), false)
	for y in [2.0, 4.6]:
		_box.box("watch", _paint(WOOD.darkened(0.2)), at + Vector3(-1.1, y, 0), Vector3(0.1, 0.14, 3.3), false, Vector3(0.75, 0, 0))
	_box.box("watch", _paint(WOOD), at + Vector3(0, 7.8, 0), Vector3(3.0, 1.3, 3.0), false)
	_box.box("watch", _paint(DARK), at + Vector3(0, 8.9, 0), Vector3(2.6, 0.9, 2.6), false)
	_box.box("watch", _paint(SNOW), at + Vector3(0, 9.6, 0), Vector3(3.5, 0.3, 3.5), false)
	_box.box("beam", DKDaylight.lamp(Color(0.95, 0.97, 1.0)), at + Vector3(-1.55, 8.7, 0.5), Vector3(0.2, 0.5, 0.5), false)
	_searchlight(at + Vector3(-1.6, 8.7, 0.5))


func _searchlight(at: Vector3) -> void:
	var beam := SpotLight3D.new()
	beam.name = "Searchlight"
	beam.position = at
	beam.light_color = Color(0.9, 0.95, 1.0)
	beam.light_energy = 6.0
	beam.spot_range = 45.0
	beam.spot_angle = 11.0
	beam.spot_attenuation = 0.4
	beam.light_cull_mask = 1
	root.add_child(beam)
	beam.look_at_from_position(beam.position, Vector3(4.0, PLATFORM, -8.0) + Vector3.ZERO)
	DKDaylight.night_only(beam)


func _feature_truck() -> void:
	if _kit != null:
		_kit.place("kamyon", Vector3(13.4, GROUND, -4.0), 0.06)
		if config.get("clutter", "") == "army":
			for spot in [[17.2, -6.5, -0.05], [17.6, -16.0, 0.12]]:
				if _clear(spot[0], spot[1], 1.6):
					_kit.place("kamyon", Vector3(spot[0], GROUND, spot[1]), spot[2])
		return
	var at := Vector3(13.4, GROUND, -5.0)
	var green := _paint(Color(0.26, 0.3, 0.22))
	_box.box("truck", _paint(DARK), at + Vector3(0, 0.75, 0), Vector3(2.0, 0.3, 6.4), false)
	_box.box("truck", green, at + Vector3(0, 1.6, -2.2), Vector3(2.1, 1.5, 1.5), false)
	_box.box("truck", green, at + Vector3(0, 1.2, -3.3), Vector3(1.7, 0.8, 1.1), false)
	_box.box("truck", _paint(Color(0.3, 0.32, 0.25)), at + Vector3(0, 2.0, 1.2), Vector3(2.3, 2.1, 4.2), false)
	_box.box("truck", _paint(SNOW), at + Vector3(0, 3.08, 1.2), Vector3(2.2, 0.1, 4.0), false)
	_box.box("truckglass", DKDaylight.lamp(Color(0.05, 0.06, 0.08), Color(0.24, 0.27, 0.3)), at + Vector3(-1.07, 1.95, -2.2), Vector3(0.05, 0.6, 1.0), false)
	var tyre := CylinderMesh.new()
	tyre.top_radius = 0.48
	tyre.bottom_radius = 0.48
	tyre.height = 0.35
	tyre.radial_segments = 8
	tyre.rings = 1
	for x in [-0.95, 0.95]:
		for z in [-2.9, 1.0, 2.3]:
			_box.add_mesh("tyre", _paint(DARK), tyre, Transform3D(Basis(Vector3.BACK, PI * 0.5), at + Vector3(x, 0.48, z)))


func _feature_smelter() -> void:
	if _kit != null:
		for i in 3:
			var at := Vector3(36.0 + i * 8.0, GROUND, -46.0 + i * 25.0)
			if _keep.has_area():      # yerleşkenin arkasına çekilir
				at.x = maxf(at.x, _keep.end.x + 9.0 + i * 3.0)
			_kit.place("fabrika", at + Vector3(5, 0, 0))
			_kit.place("baca", at + Vector3(4, 0, 11.5))
			for z in [-6.0, -2.0, 2.0, 6.0]:
				_box.box("plantfire", DKDaylight.lamp(Color(1.0, 0.42, 0.12), Color(0.5, 0.28, 0.18)), at + Vector3(-1.05, 4.9, z), Vector3(0.16, 1.5, 2.2), false)
			_kit.halo(at + Vector3(-1.6, 4.6, 0), Color(1.0, 0.4, 0.12), 17.0, 0.34)
			_kit.halo(at + Vector3(4, 27, 11.5), Color(1.0, 0.36, 0.12), 9.0, 0.3)
			_smoke(at + Vector3(4, 27, 11.5), 2.2, 14, 0.3)
		return
	var dark := _paint(Color(0.2, 0.19, 0.2))
	for i in 3:
		var at := Vector3(46.0 + i * 9.0, GROUND, -44.0 + i * 24.0)
		_box.box("plant%d" % i, dark, at + Vector3(4, 5.5, 0), Vector3(14, 11, 19), false)
		_box.box("plant%d" % i, _paint(Color(0.3, 0.22, 0.19)), at + Vector3(0, 13, 3), Vector3(2.6, 26, 2.6), false)
		_box.box("plantfire", DKDaylight.lamp(Color(1.0, 0.42, 0.12), Color(0.5, 0.28, 0.18)), at + Vector3(-3.1, 5, -3), Vector3(0.2, 1.6, 9), false)
		_smoke(at + Vector3(0, 27, 3), 2.6, 14, 0.3)


func _feature_logs() -> void:
	if _kit != null:
		for pile in 4:
			_kit.place("tomruk_yigini", Vector3(13.2 + 0.5 * (pile % 2), GROUND, -36.0 + pile * 8.0), 0.05 - 0.1 * (pile % 2))
		for spot in [[18.6, -30.0, 0.2], [18.2, -21.0, -0.1]]:
			if _clear(spot[0], spot[1], 2.5):
				_kit.place("tomruk_yigini", Vector3(spot[0], GROUND, spot[1]), spot[2])
		return
	var log_mesh := CylinderMesh.new()
	log_mesh.top_radius = 0.28
	log_mesh.bottom_radius = 0.28
	log_mesh.height = 6.0
	log_mesh.radial_segments = 6
	log_mesh.rings = 1
	for pile in 3:
		for row in 4:
			for i in 5 - row:
				_box.add_mesh("logs%d" % pile, _paint(Color(0.36, 0.25, 0.16).lightened(0.06 * (i % 2))), log_mesh,
					Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(12.0 + i * 0.58 + row * 0.29, GROUND + 0.3 + row * 0.5, -32.0 + pile * 9.0)))


func _feature_coal() -> void:
	if _kit != null:
		var pick := RandomNumberGenerator.new()
		pick.seed = hash(code)
		var mine := code == "KRASNA-7"
		for i in 7:
			var heap := Vector3(pick.randf_range(19, 30), GROUND - 0.1, -46 + i * 13.0)
			var turn := pick.randf() * TAU
			var size := pick.randf_range(0.8, 1.3)
			if _clear(heap.x, heap.z, 6.0):
				_kit.place("komur_yigini" if mine else "tas_yigini", heap, turn, Vector3.ONE * size)
		if _keep.has_area():
			return      # kuyu kulesi ve elek yerleşkenin kendi verisindedir
		if mine:
			_kit.place("kuyu_kulesi", Vector3(27, GROUND, -13))
			_kit.halo(Vector3(26, GROUND + 13.6, -13), Color(1.0, 0.5, 0.2), 4.0, 0.7)
			_kit.halo(Vector3(24, GROUND + 3.0, -18), Color(1.0, 0.66, 0.34), 4.0, 0.5)
			_light(Vector3(23, GROUND + 4.0, -14), Color(1.0, 0.62, 0.3), 3.0, 14.0)
		else:
			_kit.place("elek", Vector3(21, GROUND, -13), 0.25)
			_kit.halo(Vector3(18.6, GROUND + 4.6, -13), Color(1.0, 0.8, 0.5), 3.4, 0.7)
			_light(Vector3(18, GROUND + 4.2, -13), Color(1.0, 0.78, 0.5), 3.0, 14.0)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(code)
	for i in 6:
		var heap := CylinderMesh.new()
		heap.top_radius = 0.3
		heap.bottom_radius = rng.randf_range(3.5, 6.0)
		heap.height = heap.bottom_radius * 0.6
		heap.radial_segments = 7
		heap.rings = 1
		_box.add_mesh("coal%d" % i, _paint(Color(0.11, 0.11, 0.12) if code == "KRASNA-7" else Color(0.4, 0.39, 0.38)), heap,
			Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(rng.randf_range(20, 34), GROUND + heap.height * 0.5, -48 + i * 13.0)))


## Kütük evler: pencereleri yanan, bacası tüten küçük bir köy.
func _feature_village() -> void:
	if _kit == null:
		return
	var spots := [[21.0, -40.0, 0.12, 1.0], [23.5, -29.0, -0.1, 0.95], [28.0, -6.0, 0.05, 1.05], [23.0, 26.0, -0.12, 1.0], [26.0, 37.0, 0.15, 0.92], [35.0, -20.0, 0.0, 1.0], [34.0, 12.0, 0.1, 1.1]]
	for i in mini(spots.size(), int(config.get("houses", 7))):
		var spot: Array = spots[i]
		if not _clear(spot[0] + 2.6, spot[1], 4.0):
			continue
		var at := Transform3D(Basis(Vector3.UP, spot[2]) * Basis.from_scale(Vector3.ONE * spot[3]), Vector3(spot[0], GROUND, spot[1]))
		_kit.place_at("ev", at)
		for z in [-1.9, 0.0, 1.9]:
			var lit := hash([code, i, z]) % 10 < 7
			var pane := BoxMesh.new()
			pane.size = Vector3(0.06, 1.24, 0.94)
			_box.add_mesh("housepane", DKDaylight.lamp(WINDOW if lit else Color(0.05, 0.06, 0.08), Color(0.24, 0.26, 0.28)), pane, at * Transform3D(Basis.IDENTITY, Vector3(0.09, 1.65, z)))
			_box.add_mesh("housebar", _paint(Color(0.6, 0.62, 0.6)), _bar(Vector3(0.05, 1.24, 0.05)), at * Transform3D(Basis.IDENTITY, Vector3(0.05, 1.65, z)))
			_box.add_mesh("housebar", _paint(Color(0.6, 0.62, 0.6)), _bar(Vector3(0.05, 0.05, 0.94)), at * Transform3D(Basis.IDENTITY, Vector3(0.05, 1.85, z)))
		_kit.halo(at * Vector3(-0.3, 1.6, 0), Color(1.0, 0.66, 0.3), 6.0, 0.3)
		if i % 2 == 0:
			_smoke(at * Vector3(3.4, 6.6, 0.9), 0.5, 9)


func _bar(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


func _kit_checkpoint() -> void:
	var gate := -14.0
	for z in range(-44, 46, 3):
		if absi(z + 14) >= 3 and (hall == null or absf(z - _door_z()) > WIRE_GAP):
			_kit.place("tel_diregi", Vector3(BACK - 0.2, PLATFORM, z))
	var wire := _paint(Color(0.3, 0.3, 0.32))
	var spans: Array = [Vector2(-44.5, -16.4), Vector2(-11.6, 44.5)]
	if hall != null:      # salonun kapısının önünde tel kesilir
		spans = [spans[0], Vector2(-11.6, _door_z() - WIRE_GAP), Vector2(_door_z() + WIRE_GAP, 44.5)]
		for side in [-1, 1]:
			_kit.place("tel_diregi", Vector3(BACK - 0.2, PLATFORM, _door_z() + side * WIRE_GAP))
	for part in spans:
		for i in 7:
			_box.box("wire2", wire, Vector3(BACK - 0.29 - maxf(0.0, i - 5) * 0.17, PLATFORM + 0.45 + i * 0.38, (part.x + part.y) * 0.5), Vector3(0.022, 0.022, part.y - part.x), false)
		_barrier(Vector3(BACK - 0.22, 0.8, (part.x + part.y) * 0.5), Vector3(0.5, 3.0, part.y - part.x))      # tellerin içine girilmez
	_barrier(Vector3(7.7, PLATFORM + 1.15, gate + 3.2), Vector3(1.3, 2.3, 1.3))
	_kit.place("kulube", Vector3(7.7, PLATFORM, gate + 3.2))
	_box.box("boothwindow", DKDaylight.lamp(WINDOW), Vector3(7.02, PLATFORM + 1.5, gate + 3.2), Vector3(0.05, 0.66, 0.78), false)
	_kit.halo(Vector3(6.9, PLATFORM + 1.5, gate + 3.2), Color(1.0, 0.7, 0.36), 1.6, 0.45)
	_kit.place("bariyer", Vector3(BACK - 0.35, PLATFORM, gate - 2.1))
	var lamp := Vector3(7.5, PLATFORM + 3.2, gate)
	_box.box("booth", _paint(DARK), Vector3(BACK - 0.2, PLATFORM + 1.7, gate - 2.5), Vector3(0.1, 3.4, 0.1), false)
	_box.box("booth", _paint(DARK), Vector3(8.05, PLATFORM + 3.36, gate - 1.25), Vector3(1.25, 0.06, 0.06), false, Vector3(0, 1.1, 0))
	_box.box("bulb", DKDaylight.lamp(Color(0.85, 0.94, 1.0)), lamp, Vector3(0.3, 0.08, 0.3), false)
	_kit.halo(lamp, Color(0.8, 0.92, 1.0), 2.4, 0.8)
	_kit.cone(lamp, Color(0.8, 0.92, 1.0), 3.1, 2.2, 0.16)
	_light(lamp - Vector3(0, 0.2, 0), Color(0.9, 0.95, 1.0), 2.6, 9.0)
	guard_posts.append(Transform3D(Basis(Vector3.UP, PI), Vector3(7.5, PLATFORM, gate + 1.7)))
	guard_posts.append(Transform3D(Basis(Vector3.UP, 0.0), Vector3(7.9, PLATFORM, gate - 2.3)))
	for i in 9:
		queue_line.append(Vector3(7.6 - minf(i, 2) * 0.75, PLATFORM, gate - 0.1 - maxf(0.0, i - 2) * 0.85))
