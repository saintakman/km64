class_name DKStationBuilder
extends RefCounted
## Garların kutu modelleri: ortak peron ve data/station_life.json içindeki "features" parçaları.
## Yerel düzen: ray x = 0, peron x 1.8–8.8, bina onun arkasında (+X). z = 0 trenin durma noktası, ileri = -Z.

const GROUND := -1.15
const PLATFORM := -0.25                    ## peronun üst yüzü
const EDGE := 1.8
const BACK := 8.8
const HALF_LENGTH := 45.0
const SODIUM := Color(1.0, 0.66, 0.36)
const WINDOW := Color(1.0, 0.68, 0.28)
const FONT := preload("res://assets/fonts/unifont-latin.otf")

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

var _box: DKGreybox


func _init(station_root: Node3D, station_code: String, station_config: Dictionary, stalls: Dictionary) -> void:
	root = station_root
	code = station_code
	config = station_config
	_box = DKGreybox.new(root)
	_box.occludes = true
	_box.far_model = true
	_platform(_door_z())
	_building()
	for feature in config.get("features", []):
		call("_feature_" + str(feature))
	var z := -13.0
	for id in config.get("stalls", []):
		_stall(str(id), stalls[id], z)
		z += 5.2 if z < -8.0 else 7.0
	_box.finish()


func _paint(color: Color) -> StandardMaterial3D:
	return DKGreybox.paint(color)


## Binanın dışı: dökülmüş sıva, altında tuğla.
func _plaster(color: Color) -> StandardMaterial3D:
	return DKGreybox.paint(color, 0.035, 0.03, "siva")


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
		_box.box("bank%d" % i, _paint(SNOW), Vector3(BACK - 0.45, PLATFORM + 0.05, z), Vector3(0.9, 0.12, 10.0), false)
		_box.box("bank%d" % i, _paint(SNOW), Vector3(BACK - 0.25, PLATFORM + 0.14, z + 2.0), Vector3(0.5, 0.18, 5.0), false)
	_box.box("edge", _paint(Color(0.72, 0.64, 0.36)), Vector3(EDGE + 0.32, PLATFORM + 0.005, 0), Vector3(0.14, 0.02, HALF_LENGTH * 2), false)
	for z in [-34.0, -20.0, 1.0, 16.0, 32.0]:
		_lamp(Vector3(6.9, 0, z))
	for z in [-26.0, 9.0, 27.0]:
		_sign(Vector3(7.7, PLATFORM + 2.5, z if not open or absf(z - door_z) > 3.5 else door_z + 6.4))
	_loudspeaker(Vector3(7.4, 0, -9.0))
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
	_text(code, at + Vector3(-0.06, 0, 0), 0.034, Color(0.92, 0.91, 0.84))


## yaw: -PI/2 raya (batıya) bakar.
func _text(text: String, at: Vector3, pixel: float, color: Color, yaw := -PI * 0.5) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = FONT
	label.font_size = 16
	label.outline_size = 0
	label.pixel_size = pixel
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	label.modulate = color
	label.shaded = true
	label.position = at
	label.rotation.y = yaw
	root.add_child(label)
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
			_box.box("wall%d" % int(z), _plaster(wall), Vector3(face + size.x * 0.5, base + size.y * 0.5, z), Vector3(size.x, size.y, length), false)
			_box.box("wall%d" % int(z), _plaster(wall.darkened(0.3)), Vector3(face - 0.04, base + 0.6, z), Vector3(0.1, 1.2, length), false)
	var trim := _plaster(wall.lightened(0.18))
	_box.box("cornice", trim, Vector3(face + size.x * 0.5, base + size.y, z0), Vector3(size.x + 0.6, 0.24, size.z + 0.6), false)
	_box.box("roof", _paint(SNOW), Vector3(face + size.x * 0.5, base + size.y + 0.22, z0), Vector3(size.x + 0.4, 0.24, size.z + 0.4), false)
	for z in [z0 - size.z * 0.3, z0 + size.z * 0.34]:
		_box.box("chimney", _plaster(wall.darkened(0.4)), Vector3(face + size.x * 0.6, base + size.y + 0.8, z), Vector3(0.7, 1.6, 0.7), false)
	_smoke(Vector3(face + size.x * 0.6, base + size.y + 1.7, z0 - size.z * 0.3), 0.5, 10)
	var rows := maxi(1, floori(size.y / 3.2))
	var columns := floori(size.z / 2.6)
	for row in rows:
		for i in columns:
			var z := z0 - size.z * 0.5 + size.z * (i + 0.5) / columns
			if row == 0 and i == columns / 2:
				continue
			var y := base + 2.05 + row * 3.1
			var lit := hash([code, row, i]) % 10 < 6
			if row == 0 and z > inside.x + 0.7 and z < inside.y - 0.7:
				_hall_window(Vector3(face, y, z), trim)
				continue
			_box.box("frames", trim, Vector3(face - 0.03, y, z), Vector3(0.1, 1.66, 1.2), false)
			_box.box("panes", DKDaylight.lamp(WINDOW if lit else Color(0.05, 0.06, 0.08), Color(0.25, 0.28, 0.31)), Vector3(face - 0.07, y, z), Vector3(0.08, 1.46, 1.0), false)
			_box.box("bars", trim, Vector3(face - 0.1, y + 0.2, z), Vector3(0.06, 0.07, 1.0), false)
			_box.box("bars", trim, Vector3(face - 0.1, y, z), Vector3(0.06, 1.46, 0.07), false)
	# Kapı, basamak ve üstündeki yazı
	var door_z := _door_z()
	if not config.has("hall"):
		_box.box("door", _paint(WOOD), Vector3(face - 0.05, base + 1.45, door_z), Vector3(0.12, 2.5, 1.7), false)
		_box.box("door", _paint(DARK), Vector3(face - 0.12, base + 1.4, door_z), Vector3(0.05, 2.4, 0.05), false)
	_box.box("door", trim, Vector3(face - 0.3, base + 2.85, door_z), Vector3(0.9, 0.1, 2.3), false)
	_text(code, Vector3(face - 0.12, base + size.y - (0.55 if size.y > 5.0 else 0.36), door_z), 0.05 if size.y > 5.0 else 0.034, Color(0.85, 0.83, 0.74))
	# Pencere aralarında afişler
	for i in range(1, columns):
		var z := z0 - size.z * 0.5 + size.z * i / columns
		if i % 2 == 1 and absf(z - door_z) > 1.2:
			DKPoster.hang(root, DKPoster.POSTERS[(hash(code) + i) % DKPoster.POSTERS.size()], Vector3(face - 0.1, PLATFORM + 1.55, z), -PI * 0.5, 0.78, 1)
	if config.has("slogan"):
		_box.box("slogan", _paint(Color(0.48, 0.13, 0.11)), Vector3(BACK - 0.05, PLATFORM + 1.75, z0 - size.z * 0.5 - 4.5), Vector3(0.08, 0.7, 6.4), false)
		_text(str(config["slogan"]), Vector3(BACK - 0.11, PLATFORM + 1.75, z0 - size.z * 0.5 - 4.5), 0.026, Color(0.9, 0.86, 0.74))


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
	var openings := windows.duplicate()
	openings.append([door_z - DKStationHall.DOOR.x * 0.5, door_z + DKStationHall.DOOR.x * 0.5, base, PLATFORM + DKStationHall.DOOR.y])
	openings.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	var top := base + size.y
	var ceiling := hall.space.end.y + 0.1
	_box.wall_along_z("hallfront", _plaster(wall), face + 0.06, 0.12, inside + Vector2(-0.14, 0.14), Vector2(base, top), openings)
	for span in [Vector2(inside.x, door_z - 1.0), Vector2(door_z + 1.0, inside.y)]:
		_box.box("hallband", _plaster(wall.darkened(0.3)), Vector3(face - 0.04, base + 0.6, (span.x + span.y) * 0.5), Vector3(0.1, 1.2, span.y - span.x), false)
	var middle := (inside.x + inside.y) * 0.5
	_box.box("hallback", _plaster(wall), Vector3(face + size.x - 0.05, (base + top) * 0.5, middle), Vector3(0.1, size.y, inside.y - inside.x + 0.28), false)
	if top - ceiling > 0.1:
		_box.box("halltop", _plaster(wall), Vector3(face + size.x * 0.5 + 0.06, (ceiling + top) * 0.5, middle), Vector3(size.x - 0.2, top - ceiling, inside.y - inside.x), false)


## İçi görünen pencere: saydam cam, ince çıtalar. Gece salonun ışığı buradan perona sızar.
func _hall_window(at: Vector3, trim: Material) -> void:
	for side in [-1, 1]:
		_box.box("frames", trim, at + Vector3(-0.03, 0, side * 0.55), Vector3(0.1, 1.66, 0.1), false)
		_box.box("frames", trim, at + Vector3(-0.03, side * 0.78, 0), Vector3(0.1, 0.1, 1.2), false)
	_box.box("bars", trim, at + Vector3(0.05, 0.2, 0), Vector3(0.06, 0.07, 1.0), false)
	_box.box("bars", trim, at + Vector3(0.05, 0, 0), Vector3(0.06, 1.46, 0.07), false)
	_box.box("hallglass", DKGreybox.glow(Color(1.0, 0.82, 0.5, 0.1)), at + Vector3(0.06, 0, 0), Vector3(0.02, 1.46, 1.0), false)


func _stall(id: String, stall: Dictionary, z: float) -> void:
	var color := Color(str(stall["color"]))
	var x := 7.3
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
	_text(str(stall["sign"]), Vector3(x - 0.6, PLATFORM + 2.12, z), 0.018, Color(0.93, 0.9, 0.8))
	var goods := PLATFORM + 0.96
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
		"knitwear":
			for i in 8:
				var wool: Color = [Color(0.55, 0.2, 0.18), Color(0.7, 0.66, 0.56), Color(0.24, 0.32, 0.42), Color(0.5, 0.42, 0.22)][i % 4]
				_box.box("goods" + id, _paint(wool), Vector3(x - 0.38, PLATFORM + 1.82, z - 0.9 + i * 0.25), Vector3(0.05, 0.36, 0.18), false)
				_box.box("goods" + id, _paint(wool.darkened(0.15)), Vector3(x, goods + 0.05, z - 0.9 + i * 0.25), Vector3(0.36, 0.1, 0.2), false)
	if stall.get("steam", false):
		_smoke(Vector3(x, goods + 0.5, z - 0.4), 0.12, 8)
	_box.box("bulb", DKDaylight.lamp(Color(1.0, 0.8, 0.5)), Vector3(x + 0.1, PLATFORM + 2.05, z), Vector3(0.1, 0.12, 0.1), false)
	_light(Vector3(x - 0.2, PLATFORM + 1.9, z), Color(1.0, 0.76, 0.46), 0.9, 3.4)
	stall_spots.append({"id": id, "at": Vector3(x + 0.72, PLATFORM, z + 0.2)})


## Duman ve buhar: küçük kareler hâlinde yükselir.
func _smoke(at: Vector3, size: float, amount: int, shade := 0.5) -> void:
	var smoke := CPUParticles3D.new()
	var puff := BoxMesh.new()
	puff.size = Vector3.ONE * size
	smoke.mesh = puff
	smoke.material_override = DKGreybox.glow(Color(shade, shade, shade * 1.04, 0.2))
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


# --- Gara özgü parçalar ---

func _feature_benches() -> void:
	for z in [-3.4, 12.6, 20.0]:
		var x := 7.9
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
	for length in [0.5, 0.78]:
		var hand := Node3D.new()
		hand.position = at + Vector3(-0.08, 0, 0)
		root.add_child(hand)
		var box := DKGreybox.new(hand)
		box.box("hand", DKGreybox.glow(DARK), Vector3(0, radius * length * 0.45, 0), Vector3(0.02, radius * length, radius * (0.1 if length < 0.6 else 0.06)), false)
		box.finish()
		clock_hands.append(hand)
	if radius < 1.0:
		_box.box("clockpost", _paint(DARK), Vector3(at.x + 0.12, (PLATFORM + at.y) * 0.5, at.z), Vector3(0.09, at.y - PLATFORM, 0.09), false)


func _feature_canopy() -> void:
	for i in 5:
		var z := -8.0 + i * 6.0
		var iron := _paint(Color(0.2, 0.25, 0.24))
		_box.box("post", iron, Vector3(6.2, PLATFORM + 1.75, z), Vector3(0.16, 3.5, 0.16))
		_box.box("post", iron, Vector3(6.2, PLATFORM + 3.3, z), Vector3(1.6, 0.1, 0.1), false)
		if i < 4:
			_box.box("roof%d" % i, _paint(Color(0.26, 0.3, 0.29)), Vector3(7.1, PLATFORM + 3.62, z + 3.0), Vector3(4.6, 0.12, 6.0), false)
			_box.box("roof%d" % i, _paint(SNOW), Vector3(7.1, PLATFORM + 3.74, z + 3.0), Vector3(4.4, 0.14, 6.0), false)
			_box.box("valance", iron, Vector3(4.8, PLATFORM + 3.5, z + 3.0), Vector3(0.06, 0.34, 6.0), false)


func _feature_banners() -> void:
	for z in [-17.0, 24.0, 37.0]:
		_box.box("banner", _paint(DARK), Vector3(8.4, PLATFORM + 2.3, z), Vector3(0.1, 4.6, 0.1), false)
		_box.box("banner", _paint(Color(0.5, 0.12, 0.1)), Vector3(8.35, PLATFORM + 3.3, z - 0.6), Vector3(0.05, 2.2, 1.0), false)
		_box.box("banner", _paint(Color(0.72, 0.58, 0.26)), Vector3(8.32, PLATFORM + 3.5, z - 0.6), Vector3(0.03, 0.5, 0.12), false, Vector3(0.6, 0, 0))
		_box.box("banner", _paint(Color(0.72, 0.58, 0.26)), Vector3(8.32, PLATFORM + 3.5, z - 0.6), Vector3(0.03, 0.5, 0.12), false, Vector3(-0.6, 0, 0))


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
		_box.box(section, _paint(DARK), Vector3(-8, GROUND + 0.75, z), Vector3(2.2, 0.5, 11.6), false)
		_box.box(section, _paint(color), Vector3(-8, GROUND + 2.35, z), Vector3(2.8, 2.7, 11.4), false)
		_box.box(section, _paint(color.darkened(0.25)), Vector3(-6.57, GROUND + 2.3, z), Vector3(0.08, 2.4, 2.6), false)
		for dz in [-5.0, -3.0, 3.0, 5.0]:
			_box.box(section, _paint(color.darkened(0.35)), Vector3(-6.57, GROUND + 2.35, z + dz), Vector3(0.06, 2.6, 0.12), false)
		_box.box(section, _paint(SNOW), Vector3(-8, GROUND + 3.78, z), Vector3(2.7, 0.16, 11.3), false)
		_text("KH %d" % (4100 + i * 37), Vector3(-6.5, GROUND + 1.5, z + 4.0), 0.02, Color(0.75, 0.74, 0.68), PI * 0.5)


func _feature_water_tower() -> void:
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
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(code) + 1
	for i in 16:
		var at := Vector3(rng.randf_range(19, 34), GROUND, -46 + i * 6.0)
		_box.box("birch", _paint(Color(0.58, 0.57, 0.54)), at + Vector3(0, 3.0, 0), Vector3(0.2, 6.0, 0.2), false, Vector3(0, 0, rng.randf_range(-0.05, 0.05)))
		for j in 5:
			_box.box("birch2", _paint(Color(0.2, 0.17, 0.17)), at + Vector3(0, 3.2 + j * 0.6, 0), Vector3(0.06, 1.7 - j * 0.2, 0.06), false, Vector3(rng.randf_range(-0.9, 0.9), 0, rng.randf_range(-0.9, 0.9)))


## Dikenli telli çit, kollu bariyer ve nöbetçi kulübesi. Vardiya kuyruğu buradan geçer.
func _feature_checkpoint() -> void:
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
	var beam := SpotLight3D.new()
	beam.name = "Searchlight"
	beam.position = at + Vector3(-1.6, 8.7, 0.5)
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
	var dark := _paint(Color(0.2, 0.19, 0.2))
	for i in 3:
		var at := Vector3(46.0 + i * 9.0, GROUND, -44.0 + i * 24.0)
		_box.box("plant%d" % i, dark, at + Vector3(4, 5.5, 0), Vector3(14, 11, 19), false)
		_box.box("plant%d" % i, _paint(Color(0.3, 0.22, 0.19)), at + Vector3(0, 13, 3), Vector3(2.6, 26, 2.6), false)
		_box.box("plantfire", DKDaylight.lamp(Color(1.0, 0.42, 0.12), Color(0.5, 0.28, 0.18)), at + Vector3(-3.1, 5, -3), Vector3(0.2, 1.6, 9), false)
		_smoke(at + Vector3(0, 27, 3), 2.6, 14, 0.3)


func _feature_logs() -> void:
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
