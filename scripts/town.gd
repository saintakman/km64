class_name DKTown
extends RefCounted
## Garın arkasındaki yerleşke: salonun arka kapısından yürüyerek geçilir, sahne değişmez.
## Ne nerede duracak data/towns.json içindedir; burada binalar, dükkânlar, sokak ve meydan eşyası kurulur.
## Bir gara kasaba eklemek için veri yeter. Yeni eşya: _thing_<ad>(o) yaz.
##
## Koordinatlar garınkidir (x doğu, z güney). Yükseklik sokağın üstünden ölçülür.

const GROUND := DKStationBuilder.GROUND
const DARK := DKStationBuilder.DARK
const SNOW := DKStationBuilder.SNOW
const WOOD := DKStationBuilder.WOOD
const WINDOW := DKStationBuilder.WINDOW
const DIM := Color(0.05, 0.06, 0.08)
const CELL := 14.0                       ## bir ağın kenarı; her ağa en çok sekiz lamba düşsün diye küçük
const FIRST := 3.7                       ## zemin katın yüksekliği
const STOREY := 2.9
const SHOP_TOP := 3.2                     ## dükkânların tavanının üstü
const STEP := 2.6                        ## pencere aralığı
const PIECE := 6.0                       ## duvar yüzeyi bu boyda bölünür
const LAMP := Color(1.0, 0.66, 0.34)

var seats: Array[Transform3D] = []
var exhibits: Array = []                 ## {"id", "at", "size"}
var doors: Array[DKDoorway] = []         ## apartman kapıları: gardan çıkanlar buralara girer
var shops: Array[DKShop] = []            ## içine girilen dükkânlar
var stalls: Array = []                   ## {"id", "at"}: satıcının yeri
var area: Rect2                          ## x, z
var look: Dictionary
var lamp_color := LAMP                   ## sokak lambalarının ışığı; "lamp" ile değişir

var _root: Node3D
var _box: DKGreybox
var _kit: DKStationKit
var _rooms := DKWindowRooms.new()         ## üst katların pencereleri
var _drift := DKSnowDrift.new()           ## duvar diplerindeki kar
var _body := StaticBody3D.new()
var _smoke: Callable


func _init(root: Node3D, config: Dictionary, door_z: float, rear: float, station: Dictionary, front: Dictionary, smoke: Callable) -> void:
	_root = root
	look = config
	_smoke = smoke
	_box = DKGreybox.new(root)
	_box.occludes = true
	_kit = DKStationKit.new(root)
	_kit.solid = true
	_kit.cell = CELL
	root.add_child(_body)
	area = Rect2(config["area"][0], config["area"][1], config["area"][2] - config["area"][0], config["area"][3] - config["area"][1])
	lamp_color = Color(str(config.get("lamp", LAMP.to_html())))
	_ground(door_z, rear)
	_station_rear(door_z, rear, station, front)
	for building in config["buildings"]:
		_building(building)
	for wall in config["walls"]:
		_wall(Vector3(wall[0], 0, wall[1]), Vector3(wall[2], 0, wall[3]), wall[4])
	for wire in config.get("wires", []):
		_wire(Vector3(wire[0], 0, wire[1]), Vector3(wire[2], 0, wire[3]))
	for end in config["ends"]:
		_street_end(end)
	for at in config["lamps"]:
		_lamp(_at(at[0], 0, at[1]))
	for i in config["trees"].size():
		var spot: Array = config["trees"][i]
		_kit.place("hus", _at(spot[0], 0, spot[1]), i * 1.9, Vector3.ONE * (0.75 + 0.1 * (i % 4)))
		_block(_at(spot[0], 1.5, spot[1]), Vector3(0.4, 3.0, 0.4))
	for thing in config["things"]:
		call("_thing_" + str(thing["thing"]), thing)
	for spot in config.get("flags", []):
		DKFlag.pole(_root, _at(spot[0], 0, spot[1]), spot[2], spot[2] * 0.36, PI * 0.5)
	for spot in config.get("arms", []):
		DKFlag.plaque(_root, _at(spot[0], spot[1], spot[2]), spot[3], spot[4])
	_far(config["far"])
	_rooms.finish(root)
	_drift.finish(root)
	_kit.finish()
	_box.finish()


func contains(point: Vector3) -> bool:
	return area.grow(1.5).has_point(Vector2(point.x, point.z)) or shop_at(point) != null


## Bu noktanın içinde olduğu dükkân, yoksa null. Koordinat garındır.
func shop_at(point: Vector3) -> DKShop:
	for shop in shops:
		if shop.contains(shop.transform.affine_inverse() * point):
			return shop
	return null


func shop(id: String) -> DKShop:
	for one in shops:
		if one.id == id:
			return one
	return null


func _at(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, GROUND + y, z)


func _paint(color: Color) -> StandardMaterial3D:
	return DKGreybox.paint(color)


func _block(center: Vector3, size: Vector3, turn := Vector3.ZERO) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position = center
	shape.rotation = turn
	_body.add_child(shape)


func _light(at: Vector3, color: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.position = at
	light.light_cull_mask = 1
	_root.add_child(light)
	DKDaylight.night_only(light)


func _text(words: String, at: Vector3, yaw: float, unit: float, color: Color, room: float) -> Label3D:
	var label := DKType.sign_label(_root, words, at, yaw, DKType.fit(words, unit, room), color)
	label.shaded = true
	label.visibility_range_end = 70.0
	return label


func _exhibit(id: String, at: Vector3, size: Vector3) -> void:
	exhibits.append({"id": id, "at": at, "size": size})


# --- Zemin ve garın arkası ---

func _ground(door_z: float, rear: float) -> void:
	_block(Vector3(area.get_center().x, GROUND - 0.5, area.get_center().y), Vector3(area.size.x + 6.0, 1.0, area.size.y + 4.0))
	_paving(Rect2(look["square"][0], look["square"][1], look["square"][2] - look["square"][0], look["square"][3] - look["square"][1]), 0.02, Color(1.0, 0.98, 0.95))
	for yard in look["yards"]:
		_paving(Rect2(yard[0], yard[1], yard[2] - yard[0], yard[3] - yard[1]), 0.015, Color(str(look.get("snow", "#ccd1db"))), DKStationKit.KAR)
	for street in look["streets"]:
		_paving(Rect2(street[0], street[1], street[2] - street[0], street[3] - street[1]), 0.03, Color(0.82, 0.84, 0.88))
	# Kaldırım taşları meydanla sokağı ayırır; köy yolunda kaldırım yoktur
	for street in look["streets"] if look.get("kerbs", true) else []:
		for z in range(int(street[1]), int(street[3]), 4):
			_box.round_box("kerb%d" % z, _paint(Color(0.42, 0.42, 0.43)), _at(street[0], 0.05, z + 2.0), Vector3(0.22, 0.12, 3.9), 0.03)
	# Kapıdan sokağa inen merdiven; oyuncu görünmeyen eğimden yürür
	var stone := _paint(Color(0.46, 0.45, 0.43))
	var landing := DKStationBuilder.PLATFORM - GROUND
	_box.round_box("landing", stone, _at(rear + 0.75, landing * 0.5, door_z), Vector3(1.5, landing, 4.4), 0.035, true)
	for i in 4:
		var top := landing * (4 - i) / 5.0
		_box.round_box("stairs", _paint(Color(0.46, 0.45, 0.43).lightened(0.05 * (i % 2))), _at(rear + 1.7 + i * 0.4, top * 0.5, door_z), Vector3(0.44, top, 4.4), 0.035)
	var run := 2.1
	var slope := atan2(landing, run)
	_block(_at(rear + 1.5 + run * 0.5, landing * 0.5, door_z) - Vector3(sin(slope), cos(slope), 0) * 0.1, Vector3(Vector2(landing, run).length(), 0.2, 4.4), Vector3(0, 0, -slope))
	for side in [-1, 1]:
		var z: float = door_z + side * 2.25
		_box.box("handrail", _paint(DARK), _at(rear + 0.75, landing + 0.95, z), Vector3(1.5, 0.05, 0.05), false)
		_box.box("handrail", _paint(DARK), _at(rear + 1.5 + run * 0.5, landing * 0.5 + 0.95, z), Vector3(Vector2(landing, run).length(), 0.05, 0.05), false, Vector3(0, 0, -slope))
		for x in [0.15, 1.45, 3.5]:
			_box.box("handrail", _paint(DARK), _at(rear + x, (landing if x < 1.5 else 0.0) + 0.48, z), Vector3(0.05, 0.96, 0.05), false)
		_block(_at(rear + 1.8, 1.0, z), Vector3(3.6, 2.0, 0.1))


func _paving(rect: Rect2, y: float, tint: Color, layer := DKStationKit.PERON) -> void:
	_drift.rim(rect, GROUND + y + 0.012)
	if layer == DKStationKit.KAR:
		_kit.rolling(layer, rect, GROUND + y, tint, 0.16)
		return
	var columns := ceili(rect.size.x / PIECE)
	var rows := ceili(rect.size.y / PIECE)
	var size := rect.size / Vector2(columns, rows)
	for i in columns:
		for j in rows:
			_kit.panel(layer, _at(rect.position.x + size.x * i, y, rect.position.y + size.y * (j + 1)), Vector3(size.x, 0, 0), Vector3(0, 0, -size.y), tint)


## Garın şehre bakan yüzü: önü gibi sıvalı ve pencereli, ortasında kapı ve saçak.
func _station_rear(door_z: float, rear: float, building: Dictionary, front: Dictionary) -> void:
	var size := Vector3(building["size"][0], building["size"][1], building["size"][2])
	var z0 := float(building["z"]) - size.z * 0.5
	var top := 0.5 + size.y
	var half := DKStationHall.DOOR.x * 0.5
	var floor_y := DKStationBuilder.PLATFORM - GROUND
	_box.box("plinth", _paint(Color(0.36, 0.35, 0.34)), _at(rear - size.x * 0.5, 0.25, float(building["z"])), Vector3(size.x + 0.08, 0.5, size.z + 0.08), false)
	for span in [Vector2(z0, door_z - half), Vector2(door_z + half, z0 + size.z)]:
		_block(_at(rear - 0.3, 3.0, (span.x + span.y) * 0.5), Vector3(0.8, 6.0, span.y - span.x))
	var side := Transform3D(Basis(Vector3.UP, PI * 0.5), _at(rear + 0.016, 0, z0 + size.z))
	var along := size.z - (door_z - z0)      # kapının bu yüzdeki yeri
	var holes := [[along - half, along + half, floor_y, floor_y + DKStationHall.DOOR.y]]
	_skin(side, size.z, 0.0, 1.7, DKStationKit.WALLS[front["low"]], Color(0.9, 0.9, 0.92), holes)
	_skin(side, size.z, 1.7, top, DKStationKit.WALLS[front["wall"]], Color(str(front["tint"])), holes)
	_drift.along(side * Transform3D(Basis.IDENTITY, Vector3(0, 0.025, 0.03)), 0.0, size.z, [[along - 2.5, along + 2.5]])
	var columns := floori(size.z / STEP)
	for row in 2:
		for i in columns:
			var x := size.z * (i + 0.5) / columns
			if absf(x - along) < 1.6 and row == 0:
				continue
			_window(side, x, 2.55 + row * 3.1, str(front["window"]), hash([row, i, 7]) % 10 < 5)
	var arch := _paint(Color(0.5, 0.46, 0.38))
	for dx in [-1.9, 1.9]:
		_box.box("porch", arch, side * Vector3(along + dx, floor_y + 1.5, 1.2), Vector3(0.36, 3.0, 0.36))
	_box.box("porch", arch, side * Vector3(along, floor_y + 3.2, 0.75), Vector3(1.5, 0.4, 4.5), false)
	_box.box("porch", _paint(SNOW), side * Vector3(along, floor_y + 3.46, 0.75), Vector3(1.6, 0.14, 4.6), false)
	_box.box("porch", _paint(Color(0.17, 0.22, 0.28)), side * Vector3(along, floor_y + 3.2, 1.52), Vector3(0.05, 0.36, 3.2), false)
	_text(str(look.get("gate", "KORVAN GARI")), side * Vector3(along, floor_y + 3.2, 1.56), PI * 0.5, 0.019, Color(0.92, 0.9, 0.8), 3.0)
	_glow_lamp(side * Vector3(along, floor_y + 2.86, 0.8), Color(1.0, 0.8, 0.5), 1.8, 6.5)


# --- Binalar ---

## Dört yüzden yalnızca görünenler süslenir. Yüzün düzleminde x soldan, y sokaktan, z dışarı doğrudur.
func _building(b: Dictionary) -> void:
	var a := Vector2(b["at"][0], b["at"][1])
	var c := Vector2(b["at"][2], b["at"][3])
	var tall := float(b["height"])
	var middle := (a + c) * 0.5
	var size := c - a
	var wall := Color(0.4, 0.38, 0.35)
	var steep: bool = b.get("roof", "") == "gable"
	if steep:
		_gable(b, middle, size, tall)
	else:
		_box.box(str(b["id"]) + "roof", _paint(SNOW), _at(middle.x, tall + 0.15, middle.y), Vector3(size.x + 0.5, 0.3, size.y + 0.5), false)
	_box.box(str(b["id"]) + "roof", _paint(wall.lightened(0.15)), _at(middle.x, tall - 0.06, middle.y), Vector3(size.x + 0.44, 0.24, size.y + 0.44), false)
	for i in 3:
		var pipe := _at(lerpf(a.x, c.x, 0.3 + 0.2 * i), tall + (0.9 if not steep else 0.6 + minf(size.x, size.y) * 0.3), lerpf(a.y, c.y, 0.25 + 0.25 * i))
		_box.box(str(b["id"]) + "roof", _paint(wall.darkened(0.3)), pipe, Vector3(0.7, 1.4, 0.7), false)
		if i == 1:
			_smoke.call(pipe + Vector3(0, 1.1, 0), 0.5, 9)
	var sides := {
		"w": [Transform3D(Basis(Vector3.UP, -PI * 0.5), _at(a.x - 0.012, 0, a.y)), size.y],
		"e": [Transform3D(Basis(Vector3.UP, PI * 0.5), _at(c.x + 0.012, 0, c.y)), size.y],
		"s": [Transform3D(Basis.IDENTITY, _at(a.x, 0, c.y + 0.012)), size.x],
		"n": [Transform3D(Basis(Vector3.UP, PI), _at(c.x, 0, a.y - 0.012)), size.x],
	}
	var hollow := ""
	for side in b["faces"]:
		if b["faces"][side].get("shops", []).any(func(s: Dictionary) -> bool: return s.has("inside")):
			hollow = side
	if hollow == "":
		_box.box(str(b["id"]), _paint(wall), _at(middle.x, tall * 0.5, middle.y), Vector3(size.x - 0.02, tall, size.y - 0.02))
	else:
		_hollow_body(str(b["id"]), wall, sides[hollow][0], sides[hollow][1], size.x + size.y - float(sides[hollow][1]), tall, b["faces"][hollow]["shops"])
	for side in sides:
		var spot: Transform3D = sides[side][0]
		var wide: float = sides[side][1]
		var tint := Color(str(b["tint"]))
		var holes: Array = []
		if side == hollow:
			for shop_here in b["faces"][side]["shops"]:
				var half := float(shop_here.get("width", 3.4)) * 0.5
				holes.append([float(shop_here["at"]) - half, float(shop_here["at"]) + half, 0.0, DKShop.FACE])
			holes.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
		_skin(spot, wide, 0.0, 1.3, DKStationKit.WALLS[b["low"]], tint.darkened(0.12), holes)
		_skin(spot, wide, 1.3, tall, DKStationKit.WALLS[b["wall"]], tint, holes)
		_bank(spot, wide, b["faces"].get(side, {}))
		if b["faces"].has(side):
			_face(spot, wide, b, b["faces"][side], hash([b["id"], side]))


## Binanın dibine savrulmuş kar; kapıların önü açıktır.
func _bank(spot: Transform3D, wide: float, face: Dictionary) -> void:
	var gaps: Array = []
	for shop in face.get("shops", []):
		var door := float(shop["at"]) + float(shop.get("width", 3.4)) * 0.5 - 0.68      # DKShop._door_x
		gaps.append([door - 0.75, door + 0.75])
	for x in face.get("door", []):
		gaps.append([float(x) - 0.95, float(x) + 0.95])
	for wide_door in ["portico", "marquee"]:
		if face.has(wide_door):
			var half := float(face[wide_door]["width"]) * 0.5 + 0.6 if wide_door == "portico" else 2.4
			gaps.append([float(face[wide_door]["at"]) - half, float(face[wide_door]["at"]) + half])
	var reach := 0.13 if face.has("shops") else 0.0      # dükkânın panosu duvardan öndedir
	_drift.along(spot * Transform3D(Basis.IDENTITY, Vector3(0, 0.03, reach)), 0.0, wide, gaps)


## Beşik çatı: karlı iki yüz, uçlarda duvarın rengi. Mahya uzun kenar boyuncadır.
func _gable(b: Dictionary, middle: Vector2, size: Vector2, tall: float) -> void:
	var along := size.y >= size.x      # mahya z boyunca mı
	var span := minf(size.x, size.y)
	var long := maxf(size.x, size.y)
	var rise := span * 0.36
	var turn := Basis(Vector3.UP, 0.0 if along else PI * 0.5)
	var core := PrismMesh.new()
	core.size = Vector3(span, rise, long - 0.04)
	_box.add_mesh(str(b["id"]) + "roof", _paint(Color(str(b["tint"])).darkened(0.35)), core, Transform3D(turn, _at(middle.x, tall + rise * 0.5, middle.y)))
	var slope := atan2(rise, span * 0.5)
	var run := Vector2(span * 0.5, rise).length() + 0.5
	for side in [-1, 1]:
		var lean := turn * Basis(Vector3.BACK, -side * slope)
		var center: Vector3 = _at(middle.x, tall + rise * 0.5, middle.y) + turn * Vector3(side * (span * 0.25 + 0.16 * cos(slope)), -0.16 * sin(slope), 0) + lean * Vector3(0, 0.1, 0)
		for layer in [[0.12, WOOD.darkened(0.3), 0.0, 0.0], [0.16, SNOW, 0.13, -0.12]]:
			var plank := BoxMesh.new()
			plank.size = Vector3(run + layer[3], layer[0], long + 0.7 + layer[3])
			_box.add_mesh(str(b["id"]) + "roof", _paint(layer[1]), plank, Transform3D(lean, center + lean * Vector3(0, layer[2], 0)))


## Zemin katında dükkân olan binanın gövdesi: üst katlar tek kutu, altta dükkânların yeri boştur. Yüzün düzleminde ölçülür.
func _hollow_body(id: String, wall: Color, spot: Transform3D, wide: float, thick: float, tall: float, shops_here: Array) -> void:
	var rooms := shops_here.filter(func(s: Dictionary) -> bool: return s.has("inside"))
	rooms.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return float(p["at"]) < float(q["at"]))
	var fill := func(x0: float, x1: float, z0: float, z1: float, y0: float, y1: float) -> void:
		if x1 - x0 > 0.02 and z1 - z0 > 0.02:
			_box.box(id, _paint(wall), spot * Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, -(z0 + z1) * 0.5 - 0.022), _turned(spot, Vector3(x1 - x0, y1 - y0, z1 - z0)))
	var back := 0.0
	for room in rooms:
		back = maxf(back, float(room.get("depth", 5.5)) + 0.12)
	fill.call(0.01, wide - 0.01, 0.0, thick - 0.02, SHOP_TOP, tall)
	fill.call(0.01, wide - 0.01, back, thick - 0.02, 0.0, SHOP_TOP)
	var cursor := 0.01
	for room in rooms:
		var half := float(room.get("width", 3.4)) * 0.5 + 0.11
		fill.call(cursor, float(room["at"]) - half, 0.0, back, 0.0, SHOP_TOP)
		fill.call(float(room["at"]) - half, float(room["at"]) + half, float(room.get("depth", 5.5)) + 0.12, back, 0.0, SHOP_TOP)
		cursor = float(room["at"]) + half
	fill.call(cursor, wide - 0.01, 0.0, back, 0.0, SHOP_TOP)


## Duvar yüzeyi, küçük parçalar hâlinde. holes: [x0, x1, y0, y1].
func _skin(spot: Transform3D, wide: float, low: float, high: float, layer: int, tint: Color, holes: Array = []) -> void:
	var cuts: Array = []
	for hole in holes:
		if hole[3] > low and hole[2] < high:
			cuts.append([hole[0], hole[1], maxf(hole[2], low), minf(hole[3], high)])
	for part in _box._wall_parts(Vector2(0, wide), Vector2(low, high), cuts):
		var rect: Rect2 = part
		var across := ceili(rect.size.x / PIECE)
		var over := ceili(rect.size.y / PIECE)
		for i in across:
			for j in over:
				_kit.panel(layer, spot * Vector3(rect.position.x + rect.size.x * i / across, rect.position.y + rect.size.y * j / over, 0),
					spot.basis.x * rect.size.x / across, Vector3(0, rect.size.y / over, 0), tint, 0.55 if low == 0.0 else 1.0)


func _face(spot: Transform3D, wide: float, b: Dictionary, face: Dictionary, luck: int) -> void:
	var taken: Array = []      # zemin katta dükkânın, kapının tuttuğu aralıklar
	for shop in face.get("shops", []):
		var room := float(shop.get("width", 3.4))
		taken.append(Vector2(float(shop["at"]) - room * 0.5 - 0.5, float(shop["at"]) + room * 0.5 + 0.5))
		_shop(spot, shop, room)
	for x in face.get("door", []):
		taken.append(Vector2(float(x) - 1.7, float(x) + 1.7))
		_entrance(spot, float(x))
	for x in face.get("posters", []):
		taken.append(Vector2(float(x) - 1.0, float(x) + 1.0))
		var id: String = DKPoster.POSTERS[(luck + int(x)) % DKPoster.POSTERS.size()]
		DKPoster.hang(_root, id, spot * Vector3(float(x), 1.9, 0.02), spot.basis.get_euler().y, 1.1, 1)
	if face.has("portico"):
		_portico(spot, face["portico"], float(b["height"]))
		taken.append(Vector2(float(face["portico"]["at"]) - 2.0, float(face["portico"]["at"]) + 2.0))
	if face.has("marquee"):
		_marquee(spot, face["marquee"])
	for banner in face.get("banner", []):
		taken.append(Vector2(float(banner[0]) - 1.0, float(banner[0]) + 1.0))
		_box.box("banner", _paint(Color(0.5, 0.12, 0.1)), spot * Vector3(float(banner[0]), 6.6, 0.14), _turned(spot, Vector3(1.5, 9.0, 0.05)), false)
		_box.box("banner", _paint(DARK), spot * Vector3(float(banner[0]), 11.15, 0.16), _turned(spot, Vector3(1.8, 0.08, 0.08)), false)
		_text("\n".join(str(banner[1]).split("")), spot * Vector3(float(banner[0]), 6.6, 0.18), spot.basis.get_euler().y, 0.044, Color(0.9, 0.84, 0.66), 1.2)
	if b.get("blank", false):
		return
	var columns := floori(wide / STEP)
	for row in int(b["floors"]):
		var y := 1.95 if row == 0 else FIRST + STOREY * (row - 0.5)
		for i in columns:
			var x := wide * (i + 0.5) / columns
			if row == 0 and taken.any(func(span: Vector2) -> bool: return x + 0.95 > span.x and x - 0.95 < span.y):
				continue
			if row > 0 and face.has("banner") and face["banner"].any(func(banner: Array) -> bool: return absf(float(banner[0]) - x) < 1.7):
				continue
			if row > 0 and face.has("clock") and row >= int(b["floors"]) - 1 and absf(float(face["clock"]) - x) < 2.7:
				continue
			if row < 3 and row > 0 and face.has("portico") and absf(float(face["portico"]["at"]) - x) < float(face["portico"]["width"]) * 0.5 + 0.9:
				continue
			_window(spot, x, y, str(b["window"]), hash([luck, row, i]) % 10 < 5, row < 2)
			if b.get("balcony", false) and row > 0 and i % 3 == 1:
				_balcony(spot, x, y - 1.15, hash([i, row, luck]) % 3)
	if face.has("clock"):
		_clock_face(spot * Transform3D(Basis.IDENTITY, Vector3(float(face["clock"]), float(b["height"]) - 2.1, 0.1)), 1.15)


## Kutunun boyunu yüzün yönüne çevirir (yüzler hep eksenlere paraleldir).
func _turned(spot: Transform3D, size: Vector3) -> Vector3:
	return (spot.basis * size).abs()


func _window(spot: Transform3D, x: float, y: float, part: String, lit: bool, detailed := true) -> void:
	if detailed:
		_kit.place_at(part, spot * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x, y, 0)))
	var trim := _paint(Color(0.55, 0.53, 0.48))
	_box.box("frame", trim, spot * Vector3(x, y, 0.03), _turned(spot, Vector3(1.2, 1.66, 0.1)), false)
	_box.box("frame", _paint(DARK), spot * Vector3(x, y, 0.07), _turned(spot, Vector3(1.0, 1.46, 0.076)), false)
	_rooms.add(spot * Transform3D(Basis.IDENTITY, Vector3(x, y, 0.111)), 1.0, 1.46, lit, hash([snappedf(spot.origin.x, 0.1), snappedf(spot.origin.z, 0.1), snappedf(x, 0.1), snappedf(y, 0.1)]))
	_box.box("frame", trim, spot * Vector3(x, y + 0.2, 0.1), _turned(spot, Vector3(0.99, 0.07, 0.06)), false)
	_box.box("frame", trim, spot * Vector3(x, y, 0.1), _turned(spot, Vector3(0.07, 1.45, 0.06)), false)


func _balcony(spot: Transform3D, x: float, y: float, kind: int) -> void:
	var concrete := _paint(Color(0.42, 0.42, 0.42))
	_box.box("balcony", concrete, spot * Vector3(x, y, 0.5), _turned(spot, Vector3(1.9, 0.12, 1.0)), false)
	_box.box("balcony", _paint([Color(0.36, 0.44, 0.42), Color(0.5, 0.42, 0.3), Color(0.44, 0.46, 0.5)][kind]), spot * Vector3(x, y + 0.5, 0.97), _turned(spot, Vector3(1.9, 0.9, 0.05)), false)
	for side in [-1, 1]:
		_box.box("balcony", _paint(DARK), spot * Vector3(x + side * 0.93, y + 0.5, 0.5), _turned(spot, Vector3(0.04, 0.9, 0.95)), false)
	_box.box("balcony", _paint(SNOW), spot * Vector3(x, y + 0.98, 0.97), _turned(spot, Vector3(1.9, 0.07, 0.1)), false)
	if kind == 1:      # donmuş çamaşır
		for i in 3:
			_box.box("balcony", _paint([Color(0.7, 0.68, 0.62), Color(0.5, 0.24, 0.22), Color(0.34, 0.42, 0.52)][i]), spot * Vector3(x - 0.55 + i * 0.52, y + 1.25, 0.72), _turned(spot, Vector3(0.4, 0.55, 0.03)), false)


func _entrance(spot: Transform3D, x: float) -> void:
	var door := DKDoorway.create(_root, spot * Transform3D(Basis.IDENTITY, Vector3(x, 0.03, 0)), Color(0.36, 0.27, 0.2))
	door.name = "Entrance_%d" % doors.size()
	doors.append(door)
	_box.box("canopy", _paint(Color(0.4, 0.4, 0.4)), spot * Vector3(x, 2.95, 0.85), _turned(spot, Vector3(2.6, 0.14, 1.7)), false)
	_box.box("canopy", _paint(SNOW), spot * Vector3(x, 3.07, 0.85), _turned(spot, Vector3(2.5, 0.12, 1.65)), false)
	_box.box("bulb", DKDaylight.lamp(LAMP), spot * Vector3(x, 2.82, 1.35), Vector3(0.16, 0.1, 0.16), false)
	_kit.halo(spot * Vector3(x, 2.78, 1.35), LAMP, 1.5, 0.5)


## Dükkân: cephesi ve içi DKShop'tadır; sokağa düşen ışığı ve lambaları burada.
func _shop(spot: Transform3D, config: Dictionary, wide: float) -> void:
	var x := float(config["at"])
	shops.append(DKShop.create(_root, spot * Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)), config))
	for side in [-0.8, 0.8]:
		_box.box("shoplamp", _paint(DARK), spot * Vector3(x + side, 3.05, 0.3), _turned(spot, Vector3(0.04, 0.04, 0.5)), false)
		_box.box("bulb", DKDaylight.lamp(Color(1.0, 0.3, 0.2) if config["inside"] == "rest" else LAMP), spot * Vector3(x + side, 3.0, 0.55), Vector3(0.12, 0.08, 0.12), false)
	var glow := Color(1.0, 0.28, 0.2) if config["inside"] == "rest" else Color(1.0, 0.72, 0.4)
	_kit.halo(spot * Vector3(x, 1.5, 0.5), glow, 4.2, 0.24)
	_light(spot * Vector3(x, 2.2, 1.4), glow, 1.8, minf(6.0, wide + 2.6))


## Dairenin sütunlu girişi.
func _portico(spot: Transform3D, o: Dictionary, _tall: float) -> void:
	var x := float(o["at"])
	var wide := float(o["width"])
	var stone := _paint(Color(0.56, 0.53, 0.46))
	for i in 3:
		_box.round_box("portico", _paint(Color(0.48, 0.46, 0.42)), spot * Vector3(x, 0.06 + i * 0.12, 0.85 - i * 0.2), _turned(spot, Vector3(wide + 1.0 - i * 0.4, 0.12, 1.7 - i * 0.4)), 0.03)
	_block(spot * Vector3(x, 1.0, 0.1), _turned(spot, Vector3(wide, 2.0, 0.6)))
	var column := CylinderMesh.new()
	column.top_radius = 0.3
	column.bottom_radius = 0.36
	column.height = 6.4
	column.radial_segments = 14
	column.rings = 1
	for i in 6:
		var foot := spot * Vector3(x - wide * 0.5 + 0.6 + i * (wide - 1.2) / 5.0, 0, 0.72)
		_box.add_mesh("portico%d" % (i / 2), stone, column, Transform3D(Basis.IDENTITY, foot + Vector3(0, 3.6, 0)))
		for y in [0.46, 6.9]:
			_box.box("portico%d" % (i / 2), stone, foot + Vector3(0, y, 0), Vector3(0.9, 0.24, 0.9), false)
		_block(foot + Vector3(0, 2.0, 0), Vector3(0.7, 4.0, 0.7))
	_box.box("portico", stone, spot * Vector3(x, 7.45, 0.65), _turned(spot, Vector3(wide + 0.6, 0.9, 1.4)), false)
	_box.box("portico", _paint(SNOW), spot * Vector3(x, 7.96, 0.7), _turned(spot, Vector3(wide + 0.8, 0.14, 1.6)), false)
	_text(str(o["sign"]), spot * Vector3(x, 7.45, 1.37), spot.basis.get_euler().y, 0.042, Color(0.95, 0.82, 0.5), wide - 0.8).shaded = false
	for dx in [-0.75, 0.75]:
		_box.box("portico", _paint(WOOD.darkened(0.15)), spot * Vector3(x + dx, 1.9, 0.06), _turned(spot, Vector3(1.4, 3.1, 0.1)), false)
		_box.box("portico", _paint(Color(0.66, 0.5, 0.22)), spot * Vector3(x + dx * 0.16, 1.6, 0.13), _turned(spot, Vector3(0.06, 0.4, 0.06)), false)
	for dx in [-3.2, 3.2]:
		_glow_lamp(spot * Vector3(x + dx, 3.3, 0.5), Color(1.0, 0.8, 0.52), 2.6, 8.0)
	_exhibit("portico", spot * Vector3(x, 1.8, 0.1), _turned(spot, Vector3(3.0, 3.0, 0.4)))


## Sinemanın ışıklı saçağı.
func _marquee(spot: Transform3D, o: Dictionary) -> void:
	var x := float(o["at"])
	var wide := float(o["width"])
	_box.box("marquee", _paint(Color(0.3, 0.1, 0.1)), spot * Vector3(x, 3.7, 0.8), _turned(spot, Vector3(wide, 0.9, 1.6)), false)
	_box.box("marquee", _paint(SNOW), spot * Vector3(x, 4.22, 0.8), _turned(spot, Vector3(wide, 0.14, 1.6)), false)
	_box.box("marqueeface", DKDaylight.lamp(Color(0.95, 0.86, 0.62), Color(0.62, 0.6, 0.54)), spot * Vector3(x, 3.7, 1.62), _turned(spot, Vector3(wide - 0.3, 0.66, 0.04)), false)
	var film := _text(str(o["film"]), spot * Vector3(x, 3.7, 1.65), spot.basis.get_euler().y, 0.026, Color(0.12, 0.08, 0.07), wide - 0.8)
	film.shaded = false
	var sign_text := _text(str(o["sign"]), spot * Vector3(x, 6.6, 0.2), spot.basis.get_euler().y, 0.07, Color(1.0, 0.42, 0.3), wide)
	sign_text.shaded = false
	_box.box("marquee", _paint(Color(0.14, 0.12, 0.13)), spot * Vector3(x, 6.6, 0.08), _turned(spot, Vector3(wide + 0.6, 1.5, 0.12)), false)
	for i in int(wide / 0.4):
		_box.box("bulb", DKDaylight.lamp(Color(1.0, 0.84, 0.5)), spot * Vector3(x - wide * 0.5 + 0.25 + i * 0.4, 3.22, 1.45), Vector3(0.1, 0.08, 0.1), false)
	for dx in [-1.2, 1.2]:
		_box.box("marquee", _paint(WOOD), spot * Vector3(x + dx, 1.3, 0.06), _turned(spot, Vector3(2.0, 2.6, 0.1)), false)
		_box.box("marqueeface", DKDaylight.lamp(Color(0.95, 0.74, 0.42), Color(0.3, 0.32, 0.33)), spot * Vector3(x + dx, 1.6, 0.12), _turned(spot, Vector3(1.5, 1.4, 0.04)), false)
	for dx in [-3.5, 3.5]:
		DKPoster.hang(_root, ["yildiz", "viyaduk"][0 if dx < 0.0 else 1], spot * Vector3(x + dx, 1.75, 0.02), spot.basis.get_euler().y, 1.15, 1)
	_kit.halo(spot * Vector3(x, 3.6, 1.9), Color(1.0, 0.75, 0.42), 8.0, 0.35)
	_light(spot * Vector3(x - 2.0, 2.9, 2.2), Color(1.0, 0.76, 0.45), 2.2, 8.0)
	_light(spot * Vector3(x + 2.0, 5.2, 2.2), Color(1.0, 0.45, 0.32), 1.6, 8.0)
	_exhibit("marquee", spot * Vector3(x, 1.5, 0.1), _turned(spot, Vector3(4.4, 2.8, 0.3)))


func _clock_face(spot: Transform3D, radius: float) -> void:
	var face := CylinderMesh.new()
	face.top_radius = radius
	face.bottom_radius = radius
	face.height = 0.1
	face.radial_segments = 20
	face.rings = 1
	var out := spot.basis * Basis(Vector3.RIGHT, PI * 0.5)
	_box.add_mesh("townclock", _paint(DARK), face, Transform3D(out.scaled_local(Vector3(1.12, 1, 1.12)), spot.origin))
	_box.add_mesh("towndial", DKDaylight.lamp(Color(0.95, 0.88, 0.66), Color(0.66, 0.66, 0.62)), face, Transform3D(out, spot * Vector3(0, 0, 0.03)))
	for i in 12:
		var a := TAU * i / 12.0
		_box.box("townclock", _paint(DARK), spot * Vector3(sin(a) * radius * 0.84, cos(a) * radius * 0.84, 0.09), Vector3.ONE * radius * 0.09, false)
	hands.append([spot, radius])


var hands: Array = []      ## [yer, yarıçap]: akrep ve yelkovanı gar takar


# --- Sokak ---

func _wall(from: Vector3, to: Vector3, tall: float) -> void:
	var middle := (from + to) * 0.5
	var size := (to - from).abs() + Vector3(0.3 if from.x == to.x else 0.0, 0, 0.3 if from.z == to.z else 0.0)
	size.y = tall
	_block(_at(middle.x, tall * 0.5 + 0.4, middle.z), size + Vector3(0, 0.8, 0))
	var long := maxf(size.x, size.z)
	var pieces := ceili(long / PIECE)
	var along := (to - from).normalized()
	for i in pieces:
		var center := from + (to - from) * (i + 0.5) / pieces
		var half := size * 0.5
		if from.x == to.x:
			half.z = long / pieces * 0.5
		else:
			half.x = long / pieces * 0.5
		var at := _at(center.x, tall * 0.5, center.z)
		for way in [-1, 1]:
			if from.x == to.x:
				_kit.panel(DKStationKit.TUGLA, at + Vector3(way * half.x, -half.y, way * half.z), Vector3(0, 0, -way * half.z * 2.0), Vector3(0, tall, 0), Color(0.86, 0.84, 0.82), 0.6)
			else:
				_kit.panel(DKStationKit.TUGLA, at + Vector3(-way * half.x, -half.y, way * half.z), Vector3(way * half.x * 2.0, 0, 0), Vector3(0, tall, 0), Color(0.86, 0.84, 0.82), 0.6)
		_box.box("walltop%d" % int(center.x + center.z), _paint(SNOW), at + Vector3(0, half.y + 0.06, 0), Vector3(half.x * 2.0 + 0.1, 0.14, half.z * 2.0 + 0.1), false)
		_box.box("walltop%d" % int(center.x + center.z), _paint(Color(0.3, 0.2, 0.17)), at, Vector3(maxf(half.x * 2.0 - 0.02, 0.1), tall, maxf(half.z * 2.0 - 0.02, 0.1)), false)
	for way in [-1, 1]:
		var out := Vector3(way, 0, 0) if from.x == to.x else Vector3(0, 0, way)
		var foot := _at(middle.x, 0.025, middle.z) + out * 0.155
		_drift.along(Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), foot), -long * 0.5, long * 0.5, [], 1.15)
	assert(along.is_normalized())


## Sokağın kapalı ucu: bariyer, levha, arkasında karanlık.
func _street_end(end: Array) -> void:
	var z := float(end[2])
	var way := -signf(z)
	var middle := (float(end[0]) + float(end[1])) * 0.5
	var wide := float(end[1]) - float(end[0])
	_block(_at(middle, 1.5, z), Vector3(wide, 3.0, 0.3))
	for i in int(wide / 1.0):
		_box.box("roadblock", _paint(Color(0.72, 0.7, 0.64) if i % 2 == 0 else Color(0.55, 0.13, 0.11)), _at(float(end[0]) + 0.5 + i, 1.0, z), Vector3(1.0, 0.24, 0.08), false)
	for i in 5:
		_box.box("roadblock", _paint(DARK), _at(float(end[0]) + 0.3 + i * (wide - 0.6) / 4.0, 0.55, z), Vector3(0.1, 1.1, 0.12), false)
	_box.box("roadblock", _paint(Color(0.8, 0.66, 0.24)), _at(middle, 1.72, z), Vector3(3.4, 0.6, 0.06), false)
	for dx in [-1.4, 1.4]:
		_box.box("roadblock", _paint(DARK), _at(middle + dx, 1.3, z - way * 0.06), Vector3(0.08, 1.2, 0.05), false)
	_text(str(end[3]), _at(middle, 1.72, z + way * 0.045), 0.0 if way > 0.0 else PI, 0.022, Color(0.1, 0.08, 0.06), 3.1)
	_box.box("redlamp", DKDaylight.lamp(Color(1.0, 0.25, 0.16)), _at(middle, 2.14, z), Vector3(0.16, 0.18, 0.12), false)
	_kit.halo(_at(middle, 2.14, z + way * 0.2), Color(1.0, 0.25, 0.16), 2.4, 0.6)
	for i in 4:
		_kit.place("kar_yigini", _at(float(end[0]) + 1.5 + i * 3.0, 0, z - way * 1.6), i * 1.3)


func _lamp(at: Vector3) -> void:
	_box.box("lamp%d" % int(at.z), _paint(DARK), at + Vector3(0, 2.0, 0), Vector3(0.12, 4.0, 0.12), false)
	_box.box("lamp%d" % int(at.z), _paint(DARK), at + Vector3(0, 0.25, 0), Vector3(0.3, 0.5, 0.3), false)
	_box.box("lamp%d" % int(at.z), _paint(DARK), at + Vector3(0, 4.42, 0), Vector3(0.42, 0.08, 0.42), false)
	_box.box("lamp%d" % int(at.z), _paint(DARK), at + Vector3(0, 4.02, 0), Vector3(0.36, 0.06, 0.36), false)
	_block(at + Vector3(0, 1.5, 0), Vector3(0.25, 3.0, 0.25))
	_glow_lamp(at + Vector3(0, 4.2, 0), lamp_color, 3.2, 12.0)
	_kit.cone(at + Vector3(0, 4.1, 0), lamp_color, 4.0, 2.6, 0.16)


func _glow_lamp(at: Vector3, color: Color, energy: float, reach: float) -> void:
	_box.box("bulb", DKDaylight.lamp(color.lerp(Color.WHITE, 0.45)), at, Vector3(0.24, 0.3, 0.24), false)
	_kit.halo(at, color, 2.4, 0.7)
	_light(at - Vector3(0, 0.3, 0), color, energy, reach)


## Kasabanın ötesindeki bloklar: yalnızca siluet ve ışık.
func _far(blocks: Array) -> void:
	for i in blocks.size():
		var b: Array = blocks[i]
		var size := Vector3(b[2] - b[0], b[4], b[3] - b[1])
		var at := _at((b[0] + b[2]) * 0.5, size.y * 0.5, (b[1] + b[3]) * 0.5)
		_box.box("far%d" % i, _paint(Color(0.33, 0.34, 0.35).darkened(0.05 * (i % 3))), at, size, false)
		for storey in int(size.y / 3.0) - 1:
			for column in int(size.z / 2.6):
				if hash([i, storey, column]) % 10 < 4:
					_box.box("farwindow", DKDaylight.lamp(WINDOW.darkened(0.25), Color(0.24, 0.26, 0.28)), at + Vector3(-size.x * 0.5 - 0.05, -size.y * 0.5 + 2.4 + storey * 3.0, -size.z * 0.5 + 1.6 + column * 2.6), Vector3(0.1, 1.3, 1.2), false)
			for column in int(size.x / 2.6):
				if hash([storey, i, column]) % 10 < 4:
					_box.box("farwindow", DKDaylight.lamp(WINDOW.darkened(0.25), Color(0.24, 0.26, 0.28)), at + Vector3(-size.x * 0.5 + 1.6 + column * 2.6, -size.y * 0.5 + 2.4 + storey * 3.0, -signf(at.z) * (size.z * 0.5 + 0.05)), Vector3(1.2, 1.3, 0.1), false)


# --- Meydandaki eşya ---

## Fenerli tunç işçi. Basamaklarına ve doğudaki merdivenden kaidesine çıkılır. Heykelin ağı oyundaki insanların ağıdır,
## malzemesi tunçtur; feneri elindedir.
func _thing_monument(o: Dictionary) -> void:
	var foot := _at(o["at"][0], 0, o["at"][1])
	var stone := Color(0.42, 0.39, 0.37)
	for i in 3:
		var side := 4.8 - i * 0.8
		_box.box("monument", _paint(stone.lightened(0.05 * i)), foot + Vector3(0, 0.1 + i * 0.2, 0), Vector3(side, 0.2, side), false)
	_slope(foot, 2.75, 1.6, 0.6)
	var top := 1.6
	_box.box("monument", _paint(Color(0.35, 0.2, 0.17)), foot + Vector3(0, 1.1, 0), Vector3(2.5, 1.0, 2.5))
	_box.box("monument", _paint(Color(0.42, 0.26, 0.22)), foot + Vector3(0, top - 0.05, 0), Vector3(2.64, 0.1, 2.64), false)
	for i in 5:      # merdiven
		_box.box("monument", _paint(stone.lightened(0.04 * (i % 2))), foot + Vector3(1.42 + i * 0.24, (top - 0.2 * i) * 0.5 - 0.1, 0), Vector3(0.24, top - 0.2 * i - 0.2, 1.3), false)
	var ramp := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for z in [-0.65, 0.65]:
		points.append_array([Vector3(1.2, 0, z), Vector3(1.2, top, z), Vector3(1.34, top, z), Vector3(2.9, 0, z)])
	ramp.points = points
	_hull(ramp, foot)
	_box.box("monument", _paint(Color(0.4, 0.24, 0.2)), foot + Vector3(0, top + 0.14, 0), Vector3(1.1, 0.28, 1.1))
	_block(foot + Vector3(0, top + 1.8, 0), Vector3(0.9, 3.4, 0.9))
	_box.box("monument", _paint(Color(0.62, 0.48, 0.24)), foot + Vector3(-1.265, 1.08, 0), Vector3(0.04, 0.6, 1.5), false)
	_text(str(o.get("text", "HAT İŞÇİSİNE")), foot + Vector3(-1.292, 1.08, 0), -PI * 0.5, 0.013, Color(0.16, 0.1, 0.06), 1.3)
	var bronze := StandardMaterial3D.new()
	bronze.albedo_color = Color(0.24, 0.29, 0.23)
	bronze.metallic = 0.55
	bronze.roughness = 0.5
	var worker := DKFigure.create({"model": str(o.get("model", "makasci")), "head": 0, "coat": Color.WHITE, "style": "padded", "hat": "cap", "hat_color": Color.WHITE, "scale": 1.0, "size": 1.0, "metal": bronze, "tool": str(o.get("tool", "lamp"))}, "statue")
	worker.name = "Monument"
	worker.position = foot + Vector3(0, top + 0.28, 0)
	worker.rotation.y = -PI * 0.5
	worker.scale = Vector3.ONE * 2.1
	_root.add_child(worker)
	_kit.halo(foot + Vector3(-0.5, top + 1.5, -0.55), Color(1.0, 0.76, 0.36), 2.2, 0.6)
	_light(foot + Vector3(-1.1, top + 1.4, -0.7), Color(1.0, 0.76, 0.36), 2.4, 8.0)
	# Kaideye dayalı çelenkler
	for z in [-0.85, 0.85]:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.17
		ring.outer_radius = 0.29
		ring.rings = 14
		ring.ring_segments = 6
		var spot := foot + Vector3(-1.36, 0.6 + 0.27, z)
		_box.add_mesh("wreath", _paint(Color(0.16, 0.26, 0.18)), ring, Transform3D(Basis(Vector3.BACK, PI * 0.5 - 0.22), spot))
		for k in 5:
			var turn := TAU * k / 5.0
			_box.box("wreath", _paint(Color(0.6, 0.14, 0.12)), spot + Vector3(-0.07 + 0.05 * sin(turn), sin(turn) * 0.22, cos(turn) * 0.23), Vector3(0.05, 0.06, 0.06), false)
	_exhibit("monument", foot + Vector3(-1.25, 1.1, 0), Vector3(0.2, 1.0, 2.2))


## Çevresinden yürüyerek çıkılan alçak kesik piramit.
func _slope(foot: Vector3, low: float, high: float, tall: float) -> void:
	var points := PackedVector3Array()
	for x in [-1, 1]:
		for z in [-1, 1]:
			points.append(Vector3(x * low, 0, z * low))
			points.append(Vector3(x * high, tall, z * high))
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	_hull(hull, foot)


func _hull(hull: ConvexPolygonShape3D, at: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = hull
	shape.position = at
	_body.add_child(shape)


func _thing_tram(o: Dictionary) -> void:
	var foot := _at(o["at"][0], 0, o["at"][1])
	var red := _paint(Color(0.52, 0.15, 0.12))
	var cream := _paint(Color(0.76, 0.7, 0.55))
	var long := 9.4
	_block(foot + Vector3(0, 1.6, 0), Vector3(2.4, 3.2, long))
	_box.box("tram", _paint(DARK), foot + Vector3(0, 0.42, 0), Vector3(1.9, 0.4, long - 1.6), false)
	_box.box("tram", red, foot + Vector3(0, 1.05, 0), Vector3(2.36, 0.9, long), false)
	_box.box("tram", cream, foot + Vector3(0, 1.53, 0), Vector3(2.4, 0.07, long + 0.04), false)
	_box.box("tram", cream, foot + Vector3(0, 2.72, 0), Vector3(2.36, 0.34, long), false)
	_box.box("tram", _paint(Color(0.4, 0.4, 0.4)), foot + Vector3(0, 2.96, 0), Vector3(2.1, 0.16, long - 0.4), false)
	_box.box("tram", _paint(SNOW), foot + Vector3(0, 3.07, 0), Vector3(2.0, 0.1, long - 0.6), false)
	_box.box("tramglow", DKDaylight.lamp(Color(0.92, 0.7, 0.38), Color(0.24, 0.27, 0.3)), foot + Vector3(0, 2.05, 0), Vector3(2.26, 1.0, long - 0.1), false)
	for side in [-1, 1]:
		for i in 9:
			_box.box("tram", cream, foot + Vector3(side * 1.15, 2.05, -long * 0.5 + 0.08 + i * (long - 0.16) / 8.0), Vector3(0.09, 1.02, 0.16), false)
		for z in [-3.35, 3.35]:
			_box.box("tram", _paint(Color(0.36, 0.1, 0.09)), foot + Vector3(side * 1.19, 1.5, z), Vector3(0.05, 2.1, 0.9), false)
			_box.box("tramglow", DKDaylight.lamp(Color(0.92, 0.7, 0.38), Color(0.24, 0.27, 0.3)), foot + Vector3(side * 1.22, 1.95, z), Vector3(0.03, 0.9, 0.6), false)
		for x in [-0.8, 0.8]:
			_box.box("tram", cream, foot + Vector3(x * 1.4, 2.05, side * (long * 0.5 - 0.02)), Vector3(0.14, 1.02, 0.08), false)
		_box.box("bulb", DKDaylight.lamp(Color(1.0, 0.92, 0.7)), foot + Vector3(0, 1.0, side * (long * 0.5 + 0.03)), Vector3(0.3, 0.3, 0.08), false)
		_box.box("tram", _paint(DARK), foot + Vector3(0, 2.72, side * (long * 0.5 + 0.02)), Vector3(1.7, 0.28, 0.04), false)
		var number := _text("4  SON SEFER", foot + Vector3(0, 2.72, side * (long * 0.5 + 0.05)), 0.0 if side > 0 else PI, 0.0125, Color(1.0, 0.8, 0.4), 1.6)
		number.shaded = false
		_text("4", foot + Vector3(side * 1.2, 1.05, 0), side * PI * 0.5, 0.03, Color(0.9, 0.84, 0.66), 0.8)
	for z in [-2.6, 2.6]:
		for side in [-1, 1]:
			var wheel := CylinderMesh.new()
			wheel.top_radius = 0.36
			wheel.bottom_radius = 0.36
			wheel.height = 0.14
			wheel.radial_segments = 14
			_box.add_mesh("tram", _paint(Color(0.2, 0.2, 0.21)), wheel, Transform3D(Basis(Vector3.BACK, PI * 0.5), foot + Vector3(side * 0.72, 0.4, z)))
	for side in [-1, 1]:      # akım kolu
		_box.box("tram", _paint(DARK), foot + Vector3(0, 3.6, side * 0.62), Vector3(0.05, 0.05, 1.7), false, Vector3(side * 0.68, 0, 0))
	_box.box("tram", _paint(DARK), foot + Vector3(0, 4.16, 0), Vector3(1.3, 0.05, 0.08), false)
	_kit.halo(foot + Vector3(-1.6, 2.0, 0), Color(1.0, 0.76, 0.42), 6.0, 0.28)
	_light(foot + Vector3(-1.9, 2.0, -2.2), Color(1.0, 0.78, 0.46), 1.7, 6.0)
	_light(foot + Vector3(-1.9, 2.0, 2.2), Color(1.0, 0.78, 0.46), 1.7, 6.0)
	_exhibit("tram", foot + Vector3(0, 1.6, 0), Vector3(2.5, 2.8, long))


func _thing_tram_rails(o: Dictionary) -> void:
	var x := float(o["at"][0])
	for z in range(-42, 43, 6):
		for side in [-0.72, 0.72]:
			_box.box("tramrail%d" % z, _paint(Color(0.2, 0.2, 0.22)), _at(x + side, 0.045, z), Vector3(0.09, 0.03, 6.0), false)
	_box.box("tramwire", DKGreybox.glow(Color(0.05, 0.06, 0.08)), _at(x, 4.2, 0), Vector3(0.03, 0.03, 86.0), false)
	for z in [-36.0, -18.0, 16.6, 34.0]:
		_box.box("trampole%d" % int(z), _paint(DARK), _at(x + 5.0, 2.6, z), Vector3(0.14, 5.2, 0.14), false)
		_box.box("trampole%d" % int(z), _paint(DARK), _at(x + 2.5, 4.9, z), Vector3(5.1, 0.06, 0.06), false)
		_box.box("trampole%d" % int(z), _paint(DARK), _at(x, 4.55, z), Vector3(0.04, 0.7, 0.04), false)


func _thing_tram_stop(o: Dictionary) -> void:
	var foot := _at(o["at"][0], 0, o["at"][1])
	_box.box("tramstop", _paint(DARK), foot + Vector3(0, 1.1, 0), Vector3(0.08, 2.2, 0.08), false)
	_box.box("tramstop", _paint(Color(0.8, 0.66, 0.24)), foot + Vector3(0, 2.5, 0), Vector3(0.05, 0.6, 1.1), false)
	for side in [-1, 1]:
		_text("DURAK\n4", foot + Vector3(side * 0.03, 2.5, 0), side * PI * 0.5, 0.0125, Color(0.1, 0.08, 0.06), 0.9)


func _thing_stall(o: Dictionary) -> void:
	var id := str(o["id"])
	var foot := _at(o["at"][0], 0, o["at"][1])
	_kit.place("tezgah", foot)
	_block(foot + Vector3(0, 0.45, 0), Vector3(0.95, 0.9, 2.5))
	stalls.append({"id": id, "at": foot})


func _thing_notice_board(o: Dictionary) -> void:
	var foot := _at(o["at"][0], 0, o["at"][1])
	for z in [-1.35, 1.35]:
		_box.box("notice", _paint(WOOD), foot + Vector3(0, 1.2, z), Vector3(0.12, 2.4, 0.12), false)
	_box.box("notice", _paint(WOOD.lightened(0.1)), foot + Vector3(0, 1.55, 0), Vector3(0.08, 1.4, 2.6))
	_box.box("notice", _paint(WOOD), foot + Vector3(0, 2.42, 0), Vector3(0.6, 0.08, 3.0), false)
	_box.box("notice", _paint(SNOW), foot + Vector3(0, 2.5, 0), Vector3(0.62, 0.1, 3.0), false)
	DKPoster.hang(_root, "kagit", foot + Vector3(-0.05, 1.6, -0.8), -PI * 0.5, 0.7, 1)
	for i in 9:
		var paper := Color(0.76, 0.73, 0.62) if not i in [2, 4, 7] else Color(0.06, 0.06, 0.07)
		_box.box("notice", _paint(paper), foot + Vector3(-0.047, 1.98 - 0.36 * (i / 3), 0.05 + 0.42 * (i % 3)), Vector3(0.012, 0.28, 0.34), false, Vector3(0.05 * sin(i * 2.0), 0, 0))
	_exhibit("notice_board", foot + Vector3(0, 1.55, 0), Vector3(0.24, 1.6, 2.8))


func _thing_phone_booth(o: Dictionary) -> void:
	var foot := _at(o["at"][0], 0, o["at"][1])
	var red := _paint(Color(0.5, 0.14, 0.12))
	_block(foot + Vector3(0, 1.2, 0), Vector3(1.0, 2.4, 1.0))
	for x in [-0.46, 0.46]:
		for z in [-0.46, 0.46]:
			_box.box("booth", red, foot + Vector3(x, 1.15, z), Vector3(0.08, 2.3, 0.08), false)
	_box.box("booth", red, foot + Vector3(0, 0.3, 0), Vector3(0.98, 0.6, 0.98), false)
	_box.box("booth", red, foot + Vector3(0, 2.34, 0), Vector3(1.04, 0.3, 1.04), false)
	_box.box("booth", _paint(SNOW), foot + Vector3(0, 2.54, 0), Vector3(1.0, 0.1, 1.0), false)
	_box.box("boothlight", DKDaylight.lamp(Color(0.82, 0.74, 0.5), Color(0.3, 0.32, 0.33)), foot + Vector3(0, 1.4, 0), Vector3(0.86, 1.6, 0.86), false)
	_box.box("booth", _paint(DARK), foot + Vector3(-0.44, 1.5, 0), Vector3(0.03, 0.4, 0.26), false)
	_text("TELEFON", foot + Vector3(-0.53, 2.34, 0), -PI * 0.5, 0.0115, Color(0.94, 0.9, 0.8), 0.9)
	_light(foot + Vector3(-1.0, 1.7, -0.6), Color(1.0, 0.86, 0.58), 1.2, 4.0)
	_exhibit("phone_booth", foot + Vector3(0, 1.3, 0), Vector3(1.06, 2.2, 1.06))


func _thing_swings(o: Dictionary) -> void:
	var foot := _at(o["at"][0], 0, o["at"][1])
	var iron := _paint(Color(0.3, 0.42, 0.5))
	for x in [-1.7, 1.7]:
		for lean in [-1, 1]:
			_box.box("swings", iron, foot + Vector3(x, 1.15, lean * 0.42), Vector3(0.07, 2.4, 0.07), false, Vector3(-lean * 0.34, 0, 0))
			_block(foot + Vector3(x, 1.0, lean * 0.5), Vector3(0.15, 2.0, 0.5))
	_box.box("swings", iron, foot + Vector3(0, 2.3, 0), Vector3(3.5, 0.07, 0.07), false)
	for x in [-0.8, 0.8]:
		for side in [-0.22, 0.22]:
			_box.box("swings", _paint(DARK), foot + Vector3(x + side, 1.4, 0), Vector3(0.02, 1.8, 0.02), false)
		_box.box("swings", _paint(WOOD.lightened(0.2)), foot + Vector3(x, 0.5, 0), Vector3(0.56, 0.05, 0.24), false)
		_box.box("swings", _paint(SNOW), foot + Vector3(x, 0.545, 0), Vector3(0.54, 0.04, 0.22), false)


func _thing_snowman(o: Dictionary) -> void:
	var foot := _at(o["at"][0], 0, o["at"][1])
	for part in [[0.38, 0.95], [1.0, 0.68], [1.46, 0.46]]:
		var ball := SphereMesh.new()
		ball.radius = part[1] * 0.5
		ball.height = part[1]
		ball.radial_segments = 14
		ball.rings = 8
		_box.add_mesh("snowman", _paint(Color(0.78, 0.81, 0.86)), ball, Transform3D(Basis.IDENTITY, foot + Vector3(0, part[0], 0)))
	for z in [-0.08, 0.08]:
		_box.box("snowman", _paint(DARK), foot + Vector3(0.21, 1.53, z), Vector3(0.05, 0.05, 0.05), false)
	_box.box("snowman", _paint(Color(0.8, 0.42, 0.14)), foot + Vector3(0.31, 1.45, 0), Vector3(0.22, 0.05, 0.05), false)
	_box.box("snowman", _paint(Color(0.68, 0.62, 0.45)), foot + Vector3(0.33, 1.12, 0), Vector3(0.02, 0.12, 0.2), false)
	for side in [-1, 1]:
		_box.box("snowman", _paint(WOOD), foot + Vector3(0, 1.15, side * 0.52), Vector3(0.03, 0.03, 0.6), false, Vector3(-side * 0.5, 0, 0))
	_block(foot + Vector3(0, 0.8, 0), Vector3(0.8, 1.6, 0.8))
	_exhibit("snowman", foot + Vector3(0, 0.95, 0), Vector3(0.8, 1.6, 0.8))


func _thing_laundry(o: Dictionary) -> void:
	var foot := _at(o["at"][0], 0, o["at"][1])
	for x in [-2.2, 2.2]:
		_box.box("laundry", _paint(WOOD), foot + Vector3(x, 1.1, 0), Vector3(0.1, 2.2, 0.1), false)
	_box.box("laundry", _paint(DARK), foot + Vector3(0, 2.1, 0), Vector3(4.4, 0.02, 0.02), false)
	_block(foot + Vector3(0, 1.1, 0), Vector3(4.5, 2.2, 0.14))
	for i in 7:
		var cloth: Color = [Color(0.76, 0.74, 0.68), Color(0.5, 0.24, 0.22), Color(0.34, 0.42, 0.54), Color(0.66, 0.6, 0.42)][i % 4]
		var tall := 0.6 + 0.25 * (i % 3)
		_box.box("laundry", _paint(cloth), foot + Vector3(-1.8 + i * 0.6, 2.08 - tall * 0.5, 0), Vector3(0.48, tall, 0.03), false)


func _thing_truck(o: Dictionary) -> void:
	var foot := _at(o["at"][0], 0, o["at"][1])
	_kit.place("kamyon", foot, 0.03)
	_block(foot + Vector3(0, 1.4, -0.3), Vector3(2.4, 2.8, 7.4))


func _thing_speaker(o: Dictionary) -> void:
	var foot := _at(o["at"][0], 0, o["at"][1])
	_box.box("townspeaker", _paint(DARK), foot + Vector3(0, 2.6, 0), Vector3(0.12, 5.2, 0.12), false)
	_block(foot + Vector3(0, 1.2, 0), Vector3(0.2, 2.4, 0.2))
	for i in 3:
		var turn := TAU * i / 3.0
		_box.box("townspeaker", _paint(Color(0.42, 0.43, 0.42)), foot + Vector3(sin(turn) * 0.26, 4.9, cos(turn) * 0.26), Vector3(0.4, 0.4, 0.42), false, Vector3(0, turn, 0))


func _thing_bench(o: Dictionary) -> void:
	var foot := _at(o["at"][0], 0, o["at"][1])
	var yaw := float(o["yaw"])
	_kit.place("bank", foot, yaw)
	_block(foot + Vector3(0, 0.3, 0), (Basis(Vector3.UP, yaw) * Vector3(0.5, 0.6, 2.0)).abs())
	seats.append(Transform3D(Basis(Vector3.UP, yaw - PI * 0.5), foot + Vector3(0, 0.47, 0) + Basis(Vector3.UP, yaw) * Vector3(0.02, 0, 0.45)))


func _thing_snow(o: Dictionary) -> void:
	_kit.place("kar_yigini", _at(o["at"][0], 0, o["at"][1]), float(o["at"][2]), Vector3.ONE * 1.2)


# --- Kuzeydeki kasabaların eşyası ---

## Dikenli tel: direkler ve yedi sıra tel. Geçilmez.
func _wire(from: Vector3, to: Vector3) -> void:
	var long := from.distance_to(to)
	var way := (to - from).normalized()
	var turn := atan2(-way.z, way.x)
	var count := maxi(ceili(long / 3.0), 1)
	for way_out in [1.0, -1.0]:
		var out: Vector3 = way.cross(Vector3.UP) * way_out
		_drift.along(Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), _at((from.x + to.x) * 0.5, 0.02, (from.z + to.z) * 0.5)), -long * 0.5, long * 0.5, [], 0.8)
	for i in count + 1:
		_kit.place("tel_diregi", _at(from.x, 0, from.z) + way * long * i / count, turn + PI * 0.5)
	for i in 7:
		var middle := (from + to) * 0.5
		_box.box("townwire%d" % int(middle.x + middle.z), _paint(Color(0.3, 0.3, 0.32)), _at(middle.x, 0.45 + i * 0.38, middle.z), Vector3(long, 0.022, 0.022), false, Vector3(0, turn, 0))
	_block(_at((from.x + to.x) * 0.5, 1.5, (from.z + to.z) * 0.5), Vector3(long, 3.0, 0.75), Vector3(0, turn, 0))


## Kitin parçası: "part", yeri, yönü, boyu. "solid" [x, y, z] verilirse içinden geçilmez.
func _thing_kit(o: Dictionary) -> void:
	var foot := _at(o["at"][0], float(o.get("y", 0.0)), o["at"][1])
	var yaw := float(o.get("yaw", 0.0))
	_kit.place(str(o["part"]), foot, yaw, Vector3.ONE * float(o.get("scale", 1.0)))
	if o.has("solid"):
		var size := Vector3(o["solid"][0], o["solid"][1], o["solid"][2])
		var shift: Array = o.get("shift", [0, 0])
		_block(foot + Basis(Vector3.UP, yaw) * Vector3(shift[0], size.y * 0.5, shift[1]), size, Vector3(0, yaw, 0))
	if o.has("exhibit"):
		_exhibit(str(o["exhibit"]), foot + Vector3(0, 1.0, 0), Vector3(o["look"][0], o["look"][1], o["look"][2]))


## Kütük ev: pencereleri yanan, bacası tüten.
func _thing_house(o: Dictionary) -> void:
	var yaw := float(o.get("yaw", 0.0))
	var at := Transform3D(Basis(Vector3.UP, yaw), _at(o["at"][0], 0, o["at"][1]))
	var luck := hash(o["at"])
	_kit.place_at("ev", at)
	for z in [-1.9, 0.0, 1.9]:
		var lit := hash([luck, z]) % 10 < 7
		for part in [[Vector3(0.06, 1.24, 0.94), Vector3(0.09, 1.65, z), 0], [Vector3(0.05, 1.24, 0.05), Vector3(0.05, 1.65, z), 1], [Vector3(0.05, 0.05, 0.94), Vector3(0.05, 1.85, z), 1]]:
			var pane := BoxMesh.new()
			pane.size = part[0]
			_box.add_mesh("townpane%s" % lit if part[2] == 0 else "townbar", DKDaylight.lamp(WINDOW if lit else DIM, Color(0.24, 0.26, 0.28)) if part[2] == 0 else _paint(Color(0.6, 0.62, 0.6)), pane, at * Transform3D(Basis.IDENTITY, part[1]))
	_kit.halo(at * Vector3(-0.4, 1.6, 0), Color(1.0, 0.66, 0.3), 5.0, 0.28)
	if luck % 2 == 0:
		_smoke.call(at * Vector3(3.4, 6.6, 0.9), 0.5, 9)
	_block(at * Vector3(2.6, 1.6, 0), Vector3(5.4, 3.2, 7.0), Vector3(0, yaw, 0))


## Donmuş göl: koyu buz, kar bulutları, balıkçı delikleri, kıyıda uyarı levhası.
func _thing_ice(o: Dictionary) -> void:
	var a := Vector2(o["at"][0], o["at"][1])
	var c := Vector2(o["at"][2], o["at"][3])
	var middle := (a + c) * 0.5
	_box.box("ice", _paint(Color(0.36, 0.45, 0.52)), _at(middle.x, 0.035, middle.y), Vector3(c.x - a.x, 0.03, c.y - a.y), false)
	var pick := RandomNumberGenerator.new()
	pick.seed = 7
	for i in 14:
		_box.box("icesnow", _paint(Color(0.66, 0.72, 0.78)), _at(pick.randf_range(a.x + 1.6, c.x - 1.6), 0.052, pick.randf_range(a.y + 1.6, c.y - 1.6)), Vector3(pick.randf_range(1.0, 3.0), 0.012, pick.randf_range(0.4, 1.4)), false, Vector3(0, pick.randf() * 0.5 - 0.25, 0))
	for i in 9:
		_box.box("icecrack", _paint(Color(0.2, 0.28, 0.35)), _at(pick.randf_range(a.x + 2.2, c.x - 2.2), 0.054, pick.randf_range(a.y + 2.2, c.y - 2.2)), Vector3(pick.randf_range(1.4, 3.6), 0.008, 0.035), false, Vector3(0, pick.randf() * TAU, 0))
	for hole in o.get("holes", []):
		var ring := CylinderMesh.new()
		ring.top_radius = 0.3
		ring.bottom_radius = 0.3
		ring.height = 0.02
		ring.radial_segments = 12
		_box.add_mesh("icehole", _paint(Color(0.03, 0.05, 0.07)), ring, Transform3D(Basis.IDENTITY, _at(hole[0], 0.066, hole[1])))
		for k in 6:
			_box.box("icesnow", _paint(Color(0.74, 0.8, 0.86)), _at(hole[0] + cos(k * 1.05) * 0.4, 0.1, hole[1] + sin(k * 1.05) * 0.4), Vector3(0.2, 0.12, 0.2), false, Vector3(0.4 * k, k, 0.2))
	var post := _at(o["sign"][0], 0, o["sign"][1])
	_box.box("icesign", _paint(WOOD), post + Vector3(0, 0.8, 0), Vector3(0.09, 1.6, 0.09), false)
	_box.box("icesign", _paint(Color(0.8, 0.66, 0.24)), post + Vector3(-0.06, 1.5, 0), Vector3(0.04, 0.6, 1.5), false)
	_text(str(o["text"]), post + Vector3(-0.086, 1.5, 0), -PI * 0.5, 0.014, Color(0.1, 0.08, 0.06), 1.35)


## Anıtlaştırılmış türbin çarkı.
func _thing_turbine(o: Dictionary) -> void:
	var foot := _at(o["at"][0], 0, o["at"][1])
	_box.box("turbine", _paint(Color(0.44, 0.43, 0.41)), foot + Vector3(0, 0.45, 0), Vector3(1.6, 0.9, 3.0))
	var steel := _paint(Color(0.32, 0.44, 0.5))
	var hub := CylinderMesh.new()
	hub.top_radius = 0.34
	hub.bottom_radius = 0.34
	hub.height = 0.8
	_box.add_mesh("turbine", _paint(Color(0.62, 0.48, 0.24)), hub, Transform3D(Basis(Vector3.BACK, PI * 0.5), foot + Vector3(0, 2.3, 0)))
	var ring := TorusMesh.new()
	ring.inner_radius = 1.22
	ring.outer_radius = 1.44
	ring.rings = 22
	ring.ring_segments = 6
	_box.add_mesh("turbine", steel, ring, Transform3D(Basis(Vector3.BACK, PI * 0.5), foot + Vector3(0, 2.3, 0)))
	for i in 10:
		var a := TAU * i / 10.0
		_box.box("turbine", steel, foot + Vector3(0, 2.3 + sin(a) * 0.78, cos(a) * 0.78), Vector3(0.5, 0.08, 1.0), false, Vector3(-a, 0, 0))
	_block(foot + Vector3(0, 2.2, 0), Vector3(0.9, 3.0, 2.8))
	_box.box("turbine", _paint(Color(0.62, 0.48, 0.24)), foot + Vector3(-0.81, 0.5, 0), Vector3(0.03, 0.5, 2.2), false)
	_text(str(o["text"]), foot + Vector3(-0.83, 0.5, 0), -PI * 0.5, 0.013, Color(0.16, 0.1, 0.06), 2.0)
	_exhibit("turbine", foot + Vector3(0, 1.6, 0), Vector3(1.7, 3.0, 3.1))


## Yerden yüksek ısıtma boruları: ayaklar, sargı bezi, sızan buhar.
func _thing_pipes(o: Dictionary) -> void:
	var a := Vector3(o["at"][0], 0, o["at"][1])
	var c := Vector3(o["at"][2], 0, o["at"][3])
	var way := (c - a).normalized()
	var long := a.distance_to(c)
	var high := float(o.get("high", 3.4))
	var turn := atan2(-way.z, way.x)
	var middle := (a + c) * 0.5
	for k in 2:
		var pipe := CylinderMesh.new()
		pipe.top_radius = 0.3 - 0.08 * k
		pipe.bottom_radius = pipe.top_radius
		pipe.height = long
		pipe.radial_segments = 10
		_box.add_mesh("pipes", _paint([Color(0.52, 0.5, 0.45), Color(0.44, 0.3, 0.24)][k]), pipe, Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.BACK, PI * 0.5), _at(middle.x, high, middle.z) + Basis(Vector3.UP, turn) * Vector3(0, 0, 0.36 - 0.72 * k)))
	_box.box("pipes", _paint(SNOW), _at(middle.x, high + 0.31, middle.z) + Basis(Vector3.UP, turn) * Vector3(0, 0, 0.36), Vector3(long, 0.06, 0.32), false, Vector3(0, turn, 0))
	var legs := maxi(int(long / 5.0), 1)
	for i in legs + 1:
		var foot := _at(a.x, 0, a.z) + way * (0.3 + (long - 0.6) * i / legs)
		_box.box("pipes", _paint(Color(0.3, 0.3, 0.31)), foot + Vector3(0, high * 0.5 - 0.15, 0), Vector3(0.18, high - 0.3, 0.18), false)
		_box.box("pipes", _paint(Color(0.3, 0.3, 0.31)), foot + Vector3(0, high - 0.32, 0), Vector3(0.16, 0.12, 1.4), false, Vector3(0, turn, 0))
		_block(foot + Vector3(0, 1.2, 0), Vector3(0.3, 2.4, 0.3))
	_smoke.call(_at(middle.x, high + 0.3, middle.z), 0.35, 7)


## Gece vardiyasının otobüsü: farları kapalı, içi aydınlık.
func _thing_bus(o: Dictionary) -> void:
	var foot := _at(o["at"][0], 0, o["at"][1])
	var body := _paint(Color(str(o.get("color", "#5f6f74"))))
	_block(foot + Vector3(0, 1.4, 0), Vector3(2.3, 2.8, 7.6))
	_box.box("bus", body, foot + Vector3(0, 0.95, 0), Vector3(2.26, 1.0, 7.6), false)
	_box.box("bus", _paint(Color(0.72, 0.69, 0.6)), foot + Vector3(0, 2.5, 0), Vector3(2.26, 0.4, 7.6), false)
	_box.box("bus", _paint(SNOW), foot + Vector3(0, 2.76, 0), Vector3(2.1, 0.14, 7.3), false)
	_box.box("busglow", DKDaylight.lamp(Color(0.86, 0.66, 0.36), Color(0.24, 0.27, 0.3)), foot + Vector3(0, 1.87, 0), Vector3(2.16, 0.88, 7.48), false)
	for side in [-1, 1]:
		for i in 7:
			_box.box("bus", body, foot + Vector3(side * 1.1, 1.87, -3.72 + i * 1.24), Vector3(0.07, 0.9, 0.14), false)
		for z in [-2.4, 2.3]:
			var wheel := CylinderMesh.new()
			wheel.top_radius = 0.46
			wheel.bottom_radius = 0.46
			wheel.height = 0.26
			wheel.radial_segments = 14
			_box.add_mesh("bus", _paint(DARK), wheel, Transform3D(Basis(Vector3.BACK, PI * 0.5), foot + Vector3(side * 1.05, 0.46, z)))
		_text(str(o["text"]), foot + Vector3(0, 2.52, side * 3.83), 0.0 if side > 0 else PI, 0.0125, Color(0.12, 0.08, 0.06), 1.9)
	_kit.halo(foot + Vector3(-1.5, 1.9, 0), Color(1.0, 0.76, 0.42), 5.0, 0.22)
	_light(foot + Vector3(-1.8, 1.9, 0), Color(1.0, 0.78, 0.46), 1.5, 6.0)
	_exhibit("bus", foot + Vector3(0, 1.4, 0), Vector3(2.4, 2.7, 7.7))


## Ateş: varilde ya da taş halkanın içinde; çevresine ışık verir.
func _thing_fire(o: Dictionary) -> void:
	var foot := _at(o["at"][0], 0, o["at"][1])
	if o.get("barrel", false):
		_kit.place("ates_varili", foot)
	else:
		for i in 9:
			var a := TAU * i / 9.0
			_box.box("campfire", _paint(Color(0.34, 0.33, 0.32).lightened(0.06 * (i % 3))), foot + Vector3(cos(a) * 0.62, 0.12, sin(a) * 0.62), Vector3(0.32, 0.26, 0.28), false, Vector3(0.2, a, 0.1))
		for i in 4:
			_box.box("campfire", _paint(Color(0.16, 0.11, 0.08)), foot + Vector3(0, 0.22, 0), Vector3(0.95, 0.13, 0.13), false, Vector3(0, i * 0.8, 0.24))
	var top := 1.0 if o.get("barrel", false) else 0.42
	for i in 3:
		var flame := CylinderMesh.new()
		flame.top_radius = 0.0
		flame.bottom_radius = 0.17 - 0.03 * i
		flame.height = 0.55 - 0.1 * i
		flame.radial_segments = 6
		_box.add_mesh("flame", DKGreybox.glow([Color(1.0, 0.5, 0.14), Color(1.0, 0.68, 0.22), Color(1.0, 0.84, 0.4)][i]), flame, Transform3D(Basis(Vector3.RIGHT, 0.12 * (i - 1)), foot + Vector3(0.1 * (i - 1), top + 0.2, 0.09 * (i % 2))))
	_block(foot + Vector3(0, 0.5, 0), Vector3(0.8, 1.0, 0.8))
	_kit.halo(foot + Vector3(0, top + 0.4, 0), Color(1.0, 0.56, 0.2), 4.6, 0.5)
	_light(foot + Vector3(0, top + 0.9, 0), Color(1.0, 0.58, 0.24), 3.0, 9.0)
	_smoke.call(foot + Vector3(0, top + 0.8, 0), 0.3, 8)


## Madenci duvarı: isimler ve sönmeyen lambalar.
func _thing_memorial(o: Dictionary) -> void:
	var foot := _at(o["at"][0], 0, o["at"][1])
	var long := float(o.get("long", 7.0))
	_box.box("memorial", _paint(Color(0.24, 0.23, 0.23)), foot + Vector3(0, 1.2, 0), Vector3(0.4, 2.4, long))
	_box.box("memorial", _paint(SNOW), foot + Vector3(0, 2.46, 0), Vector3(0.5, 0.12, long + 0.1), false)
	_text(str(o["text"]), foot + Vector3(-0.212, 2.05, 0), -PI * 0.5, 0.02, Color(0.85, 0.74, 0.48), long - 0.8)
	for i in 12:
		for row in 3:
			_box.box("memorialname", _paint(Color(0.42, 0.4, 0.37)), foot + Vector3(-0.206, 1.62 - row * 0.3, -long * 0.5 + 0.55 + i * (long - 1.1) / 11.0), Vector3(0.012, 0.08, 0.36 + 0.06 * (hash([i, row]) % 3)), false)
	for i in 5:
		var at := foot + Vector3(-0.42, 0.14, -long * 0.5 + 0.8 + i * (long - 1.6) / 4.0)
		_box.box("memoriallamp", _paint(Color(0.55, 0.42, 0.2)), at, Vector3(0.16, 0.26, 0.16), false)
		_box.box("bulb", DKDaylight.lamp(Color(1.0, 0.72, 0.36)), at + Vector3(0, 0.2, 0), Vector3(0.1, 0.12, 0.1), false)
		_kit.halo(at + Vector3(-0.1, 0.2, 0), Color(1.0, 0.7, 0.34), 1.0, 0.5)
	_light(foot + Vector3(-1.4, 1.0, 0), Color(1.0, 0.7, 0.36), 1.6, 6.0)
	_exhibit("memorial", foot + Vector3(-0.1, 1.3, 0), Vector3(0.5, 2.2, long))


## Bitmemiş dev baş: iskele, takoz ve kırık taş.
func _thing_stone_giant(o: Dictionary) -> void:
	var foot := _at(o["at"][0], 0, o["at"][1])
	var stone := _paint(Color(0.55, 0.53, 0.5))
	var rough := _paint(Color(0.47, 0.46, 0.44))
	_box.box("giant", rough, foot + Vector3(0, 0.5, 0), Vector3(4.2, 1.0, 4.6))
	_box.box("giant", stone, foot + Vector3(0, 1.7, 0), Vector3(1.9, 1.5, 2.0), false)
	_box.box("giant", stone, foot + Vector3(0, 3.9, 0), Vector3(2.9, 3.2, 2.7), false)
	_box.box("giant", stone, foot + Vector3(-0.1, 5.7, 0), Vector3(2.6, 0.7, 2.5), false)
	_box.box("giant", rough, foot + Vector3(0.3, 4.6, 1.42), Vector3(1.8, 2.3, 0.4), false, Vector3(0, 0, 0.1))
	_box.box("giant", stone, foot + Vector3(-1.6, 3.7, 0), Vector3(0.6, 1.1, 0.6), false, Vector3(0, 0, -0.16))
	_box.box("giant", stone, foot + Vector3(-1.52, 4.65, 0), Vector3(0.36, 0.3, 2.2), false)
	_box.box("giant", _paint(Color(0.3, 0.29, 0.28)), foot + Vector3(-1.47, 4.25, -0.68), Vector3(0.06, 0.3, 0.6), false)
	_box.box("giant", _paint(SNOW), foot + Vector3(-0.1, 6.1, 0), Vector3(2.5, 0.14, 2.4), false)
	_block(foot + Vector3(0, 3.0, 0), Vector3(3.2, 6.0, 3.0))
	for x in [-2.5, 2.3]:
		for z in [-2.6, 0.0, 2.6]:
			_box.box("scaffold", _paint(WOOD), foot + Vector3(x, 3.2, z), Vector3(0.12, 6.4, 0.12), false)
		for y in [2.2, 4.4]:
			_box.box("scaffold", _paint(WOOD.lightened(0.1)), foot + Vector3(x, y, 0), Vector3(0.8, 0.07, 5.6), false)
	for z in [-2.6, 2.6]:
		_box.box("scaffold", _paint(WOOD), foot + Vector3(-0.1, 4.4, z), Vector3(4.9, 0.1, 0.1), false)
	_text(str(o["text"]), foot + Vector3(-2.12, 0.6, 0), -PI * 0.5, 0.02, Color(0.16, 0.13, 0.1), 3.6)
	_light(foot + Vector3(-3.4, 2.4, 1.0), Color(1.0, 0.82, 0.56), 2.0, 9.0)
	_exhibit("giant", foot + Vector3(-1.0, 2.0, 0), Vector3(3.0, 3.6, 4.0))


## Yontulmuş taş blokları: üst üste, üstlerinde numara.
func _thing_blocks(o: Dictionary) -> void:
	var foot := _at(o["at"][0], 0, o["at"][1])
	for i in int(o.get("count", 5)):
		var level := 1 if i >= 3 else 0
		var at := foot + Vector3(0.12 * (i % 2), 0.45 + level * 0.9, (i - level * 3) * 1.5 - 1.5 + level * 0.7)
		_box.box("stoneblock", _paint(Color(0.52, 0.5, 0.47).lightened(0.05 * (i % 3))), at, Vector3(1.3, 0.88, 1.4), true, Vector3(0, 0.05 * (i % 2), 0))
		_box.box("stoneblock", _paint(SNOW), at + Vector3(0, 0.47, 0), Vector3(1.2, 0.06, 1.3), false, Vector3(0, 0.05 * (i % 2), 0))
		_text("G3 · %d" % (640 + i * 7 + int(foot.z)), at + Vector3(-0.66, 0.1, 0), -PI * 0.5, 0.01, Color(0.5, 0.14, 0.1), 1.0)


## Kaya yamacı: taş ocağının basamakları.
func _thing_cliff(o: Dictionary) -> void:
	var a := Vector2(o["at"][0], o["at"][1])
	var c := Vector2(o["at"][2], o["at"][3])
	var pick := RandomNumberGenerator.new()
	pick.seed = hash(o["at"])
	var steps := int(o.get("steps", 4))
	for step in steps:
		var x := lerpf(a.x, c.x, float(step) / steps)
		var z := a.y
		while z < c.y:
			var long := pick.randf_range(4.0, 8.0)
			var tall := (step + 1) * float(o.get("rise", 3.2)) + pick.randf_range(-0.5, 0.5)
			var deep := (c.x - a.x) / steps + 1.2
			_box.box("cliff%d" % int(z / 20.0), _paint(Color(0.45, 0.44, 0.42).lightened(pick.randf_range(-0.06, 0.08))), _at(x + deep * 0.5, tall * 0.5, z + long * 0.5), Vector3(deep, tall, long + 0.4), false, Vector3(0, pick.randf_range(-0.05, 0.05), pick.randf_range(-0.03, 0.03)))
			_box.box("cliff%d" % int(z / 20.0), _paint(SNOW), _at(x + deep * 0.5 - 0.1, tall + 0.05, z + long * 0.5), Vector3(deep * 0.9, 0.2, long * 0.92), false)
			z += long


## Projektör direği: soğuk beyaz ışık, yere vuran koni.
func _thing_floodlight(o: Dictionary) -> void:
	var foot := _at(o["at"][0], 0, o["at"][1])
	var way := float(o.get("yaw", 0.0))
	_box.box("flood", _paint(Color(0.3, 0.31, 0.32)), foot + Vector3(0, 3.6, 0), Vector3(0.2, 7.2, 0.2), false)
	_block(foot + Vector3(0, 1.5, 0), Vector3(0.4, 3.0, 0.4))
	var head := Transform3D(Basis(Vector3.UP, way), foot + Vector3(0, 7.2, 0))
	for side in [-0.45, 0.45]:
		_box.box("flood", _paint(DARK), head * Vector3(side, 0, 0.1), Vector3(0.7, 0.5, 0.3), false, Vector3(0.7, way, 0))
		_box.box("floodglow", DKDaylight.lamp(Color(0.85, 0.94, 1.0)), head * Vector3(side, -0.1, 0.27), Vector3(0.6, 0.4, 0.05), false, Vector3(0.7, way, 0))
	_kit.halo(head * Vector3(0, -0.1, 0.4), Color(0.8, 0.92, 1.0), 5.0, 0.8)
	_kit.cone(head * Vector3(0, -0.2, 0.6), Color(0.8, 0.92, 1.0), 7.0, 5.0, 0.1)
	_light(head * Vector3(0, -2.4, 3.0), Color(0.84, 0.93, 1.0), 4.5, 15.0)


## Nöbetçi kulübesi ve kollu bariyer.
func _thing_post(o: Dictionary) -> void:
	var foot := _at(o["at"][0], 0, o["at"][1])
	_kit.place("kulube", foot)
	_block(foot + Vector3(0, 1.2, 0), Vector3(1.6, 2.4, 1.6))
	_box.box("townbooth", DKDaylight.lamp(WINDOW), foot + Vector3(-0.68, 1.5, 0), Vector3(0.05, 0.66, 0.78), false)
	_kit.halo(foot + Vector3(-0.9, 1.5, 0), Color(1.0, 0.7, 0.36), 1.8, 0.45)
	if o.has("bar"):
		_kit.place("bariyer", _at(o["bar"][0], 0, o["bar"][1]), float(o["bar"][2]))
	if o.has("text"):
		_box.box("townbooth", _paint(Color(0.48, 0.12, 0.1)), foot + Vector3(-0.86, 2.62, 0), Vector3(0.05, 0.34, 1.7), false)
		_text(str(o["text"]), foot + Vector3(-0.895, 2.62, 0), -PI * 0.5, 0.016, Color(0.92, 0.88, 0.76), 1.5)


## Yazılı büyük pano: iki ayak üstünde, sokağa bakar.
func _thing_billboard(o: Dictionary) -> void:
	var yaw := float(o.get("yaw", -PI * 0.5))
	var at := Transform3D(Basis(Vector3.UP, yaw), _at(o["at"][0], 0, o["at"][1]))
	var wide := float(o.get("wide", 5.0))
	for side in [-1, 1]:
		_box.box("billboard", _paint(DARK), at * Vector3(side * (wide * 0.5 - 0.3), 1.6, -0.1), Vector3(0.14, 3.2, 0.14), false)
		_block(at * Vector3(side * (wide * 0.5 - 0.3), 1.2, -0.1), Vector3(0.3, 2.4, 0.3))
	_box.box("billboard", _paint(Color(0.24, 0.2, 0.17)), at * Vector3(0, 3.0, -0.02), Vector3(wide + 0.16, 1.76, 0.08), false, Vector3(0, yaw, 0))
	_box.box("billboard", _paint(Color(str(o.get("color", "#7a211c")))), at * Vector3(0, 3.0, 0.03), Vector3(wide, 1.6, 0.06), false, Vector3(0, yaw, 0))
	_box.box("billboard", _paint(SNOW), at * Vector3(0, 3.92, 0), Vector3(wide + 0.1, 0.12, 0.24), false, Vector3(0, yaw, 0))
	_text(str(o["text"]), at * Vector3(0, 3.0, 0.07), yaw, 0.04, Color(0.93, 0.87, 0.7), wide - 0.5)


## Vagonet yolu: dar ray, üstünde dolu vagonetler.
func _thing_cart_track(o: Dictionary) -> void:
	var x := float(o["at"][0])
	var z0 := float(o["at"][1])
	var z1 := float(o["at"][2])
	for side in [-0.3, 0.3]:
		_box.box("carttrack", _paint(Color(0.24, 0.22, 0.21)), _at(x + side, 0.06, (z0 + z1) * 0.5), Vector3(0.05, 0.05, z1 - z0), false)
	for i in int((z1 - z0) / 0.9):
		_box.box("carttrack", _paint(WOOD.darkened(0.3)), _at(x, 0.035, z0 + 0.45 + i * 0.9), Vector3(1.0, 0.04, 0.16), false)
	for z in o.get("carts", []):
		var foot := _at(x, 0, z)
		_block(foot + Vector3(0, 0.55, 0), Vector3(1.0, 1.1, 1.6))
		_box.box("cart", _paint(Color(0.36, 0.25, 0.19)), foot + Vector3(0, 0.62, 0), Vector3(0.9, 0.62, 1.5), false)
		_box.box("cart", _paint(Color(0.07, 0.07, 0.08)), foot + Vector3(0, 0.98, 0), Vector3(0.78, 0.16, 1.36), false)
		for dz in [-0.45, 0.45]:
			_box.box("cart", _paint(DARK), foot + Vector3(0, 0.2, dz), Vector3(0.74, 0.26, 0.26), false)


## Tören alanının boyalı çizgileri ve sıra numaraları.
func _thing_parade(o: Dictionary) -> void:
	var a := Vector2(o["at"][0], o["at"][1])
	var c := Vector2(o["at"][2], o["at"][3])
	var rows := int((c.x - a.x) / 2.2)
	for i in rows:
		_box.box("parade", _paint(Color(0.66, 0.65, 0.6)), _at(a.x + 1.1 + i * 2.2, 0.036, (a.y + c.y) * 0.5), Vector3(0.12, 0.012, c.y - a.y), false)
	for i in int((c.y - a.y) / 3.0):
		var number := _text(str(i + 1), _at(a.x + 0.5, 0.05, a.y + 1.5 + i * 3.0), -PI * 0.5, 0.03, Color(0.66, 0.65, 0.6), 1.0)
		number.rotation.x = -PI * 0.5
