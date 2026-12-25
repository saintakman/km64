class_name DKHallPieces
extends RefCounted
## Gar salonlarının parçaları. data/station_life.json içinde "hall.parts" listesinden adıyla çağrılır:
##   {"part": "ticket", "z": -4.6, "sign": "GİŞE"}   ->   _part_ticket()
## Yeni parça eklemek: _part_<ad>(o) yaz. Duvara dayanan parça hall.claim() ile yerini ayırmalıdır.

const WOOD := Color(0.36, 0.25, 0.15)
const PALE := Color(0.5, 0.37, 0.23)
const IRON := Color(0.16, 0.15, 0.16)
const BRASS := Color(0.66, 0.5, 0.22)
const STEEL := Color(0.42, 0.45, 0.47)
const CREAM := Color(0.82, 0.8, 0.72)
const RED := Color(0.48, 0.13, 0.11)

var hall: DKStationHall
var box: DKGreybox

var _body: StaticBody3D


func _init(owner: DKStationHall) -> void:
	hall = owner
	box = owner.box


func build(part: String, options: Dictionary) -> void:
	call("_part_" + part, options)


func _paint(color: Color) -> StandardMaterial3D:
	return DKGreybox.paint(color)


## Görünmeyen çarpışma kutusu.
func _block(center: Vector3, size: Vector3) -> void:
	if _body == null:
		_body = StaticBody3D.new()
		hall.root.add_child(_body)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position = center
	_body.add_child(shape)


func _round(section: String, color: Color, center: Vector3, top: float, bottom: float, height: float, sides := 12, turn := Basis.IDENTITY) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	box.add_mesh(section, _paint(color), mesh, Transform3D(turn, center))


func _ball(section: String, color: Color, center: Vector3, size: Vector3, turn := Vector3.ZERO) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 14
	mesh.rings = 8
	box.add_mesh(section, _paint(color), mesh, Transform3D(Basis.from_euler(turn) * Basis.from_scale(size), center))


## Bakınca okunan şey. Başlığı ve sözü veridedir: hall.exhibits.
func _exhibit(id: String, center: Vector3, size: Vector3) -> void:
	hall.exhibits.append({"id": id, "at": center, "size": size})


## Duvar levhası: çerçeve, zemin ve sığdırılmış yazı.
func _board(wall: String, along: float, y: float, size: Vector2, words: String, back: Color, ink: Color, unit := 0.02) -> Transform3D:
	hall.claim(wall, along, y, size + Vector2(0.08, 0.08))
	var spot := hall.on_wall(wall, along, y, 0.0)
	var turn := spot.basis.get_euler()
	box.box("board" + wall, _paint(back.darkened(0.45)), spot * Vector3(0, 0, 0.02), Vector3(size.x + 0.08, size.y + 0.08, 0.04), false, turn)
	box.box("board" + wall, _paint(back), spot * Vector3(0, 0, 0.035), Vector3(size.x, size.y, 0.04), false, turn)
	if words != "":
		hall.text(words, spot * Vector3(0, 0, 0.062), unit, ink, turn.y, size.x * 0.9)
	return spot


# --- Ortak parçalar ---

## Camlı gişe: arkasında memur oturur, önünde kuyruk vardır. bars: camın yerine demir parmaklık.
func _part_ticket(o: Dictionary) -> void:
	var z := float(o["z"])
	var wide := float(o.get("width", 3.4))
	var wood := _paint(Color(str(o.get("color", "#573b24"))))
	var x := hall.deep() - 1.5
	var half := wide * 0.5
	box.box("office", wood, hall.at(x, 0.55, z), Vector3(0.5, 1.1, wide))
	box.box("office", _paint(PALE), hall.at(x - 0.05, 1.12, z), Vector3(0.66, 0.05, wide + 0.1), false)
	for side in [-1, 1]:
		box.box("office", wood, hall.at(x + 0.75, 1.2, z + side * half), Vector3(1.5, 2.4, 0.08))
	for dz in [-half, -0.62, 0.62, half]:
		box.box("office", wood, hall.at(x, 1.75, z + dz), Vector3(0.08, 1.3, 0.08), false)
	box.box("office", wood, hall.at(x, 2.42, z), Vector3(0.14, 0.4, wide + 0.1), false)
	if o.get("bars", false):
		for i in int(wide / 0.13):
			box.box("officebars", _paint(IRON), hall.at(x, 1.7, z - half + 0.1 + i * 0.13), Vector3(0.025, 1.1, 0.025), false)
	else:
		box.box("officeglass", DKGreybox.glow(Color(0.62, 0.72, 0.74, 0.14)), hall.at(x, 1.85, z), Vector3(0.02, 0.75, wide - 0.1), false)
	box.box("office", _paint(CREAM), hall.at(x + 0.1, 1.16, z - 0.3), Vector3(0.22, 0.05, 0.3), false)
	hall.text(str(o["sign"]), hall.at(x - 0.08, 2.42, z), 0.018, DKStationHall.GOLD, -PI * 0.5, wide - 0.2)
	hall.claim("back", z, 1.35, Vector2(wide + 0.3, 2.7))
	for corner in [["left", z - half - hall.space.position.z], ["right", hall.space.end.z - z - half]]:
		if corner[1] < 1.3:      # gişenin yan kanadı köşedeki duvarı örter
			hall.claim(corner[0], hall.deep() - 1.0, 1.35, Vector2(2.4, 2.7))
	hall.clerk = hall.at(x + 0.7, 0, z)
	for i in int((x - 1.6) / 0.75):
		hall.queue.append(hall.at(x - 0.75 - i * 0.75, 0, z + 0.1 * (i % 2)))


func _part_buffet(o: Dictionary) -> void:
	var z := float(o["z"])
	var x := hall.deep() - 1.35
	box.box("buffet", _paint(Color(str(o.get("color", "#614229")))), hall.at(x, 0.5, z), Vector3(0.6, 1.0, 2.8))
	box.box("buffet", _paint(Color(0.72, 0.7, 0.64)), hall.at(x, 1.02, z), Vector3(0.7, 0.05, 2.9), false)
	_samovar("buffet", hall.at(x, 1.045, z - 0.9))
	for i in 7:
		box.box("glasses", _paint(Color(0.62, 0.38, 0.18)), hall.at(x - 0.18, 1.1, z - 0.45 + i * 0.13), Vector3(0.06, 0.1, 0.06), false)
	for i in 6:
		box.box("buns", _paint(Color(0.7, 0.47, 0.22)), hall.at(x + 0.05 + 0.13 * (i % 2), 1.08, z + 0.65 + (i / 2) * 0.19), Vector3(0.13, 0.08, 0.13), false)
	for level in [1.35, 1.8]:
		box.box("shelf", _paint(WOOD), hall.at(hall.deep() - 0.17, level, z), Vector3(0.3, 0.05, 2.6), false)
		for i in 9:
			var tin: Color = [Color(0.55, 0.2, 0.17), Color(0.24, 0.36, 0.42), Color(0.72, 0.66, 0.5), Color(0.33, 0.4, 0.26)][(i + int(level * 2)) % 4]
			box.box("tins", _paint(tin), hall.at(hall.deep() - 0.17, level + 0.12, z - 1.1 + i * 0.27), Vector3(0.13, 0.19, 0.13), false)
	hall.claim("back", z, 1.05, Vector2(3.0, 2.1))
	_board("back", z, 2.34, Vector2(1.3, 0.3), str(o.get("sign", "BÜFE")), Color(0.2, 0.26, 0.24), DKStationHall.GOLD)
	hall.buffet = hall.at(hall.deep() - 0.68, 0, z + 0.1)
	hall.buffet_front = hall.at(x - 0.75, 0, z - 0.3)


func _samovar(section: String, foot: Vector3) -> void:
	_round(section, BRASS, foot + Vector3(0, 0.03, 0), 0.1, 0.12, 0.06)
	_round(section, BRASS, foot + Vector3(0, 0.2, 0), 0.16, 0.1, 0.28)
	_round(section, BRASS, foot + Vector3(0, 0.39, 0), 0.07, 0.16, 0.1)
	_round(section, CREAM, foot + Vector3(0, 0.49, 0), 0.075, 0.05, 0.1)
	box.box(section, _paint(BRASS.darkened(0.2)), foot + Vector3(-0.18, 0.12, 0), Vector3(0.1, 0.03, 0.03), false)


## Kalkış panosu. Bizim sefer hep zamanındadır, ötekilerin durumu veriden gelir.
func _part_timetable(o: Dictionary) -> void:
	var lines: Array = hall.config["timetable"]
	var size := Vector2(float(o.get("width", 3.2)), 0.3 + lines.size() * 0.27)
	var wall := str(o.get("wall", "back"))
	var spot := _board(wall, float(o["at"]), float(o["y"]), size, "", Color(0.08, 0.09, 0.09), Color.WHITE)
	var unit := INF
	for line in lines:
		unit = minf(unit, DKType.fit(str(line), 0.0125, size.x * 0.9, DKType.TYPED))
	for i in lines.size():
		var label := hall.text(str(lines[i]), spot * Vector3(-size.x * 0.44, size.y * 0.5 - 0.28 - i * 0.27, 0.062), unit,
			Color(0.95, 0.78, 0.36) if i == 0 else Color(0.86, 0.85, 0.78), spot.basis.get_euler().y)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.font = DKType.TYPED


## Sırt sırta iki bank.
func _part_benches(o: Dictionary) -> void:
	var wood := _paint(Color(str(o.get("color", "#735030"))))
	var x := float(o["x"])
	for z in o["z"]:
		box.box("bench", wood, hall.at(x, 0.8, z), Vector3(0.06, 0.6, 2.5))
		for side in [-1, 1]:
			var sx: float = x + side * 0.28
			box.box("bench", wood, hall.at(sx, 0.44, z), Vector3(0.46, 0.06, 2.5))
			for dz in [-1.1, 1.1]:
				box.box("bench", _paint(IRON), hall.at(sx, 0.21, z + dz), Vector3(0.4, 0.42, 0.07), false)
			for dz in [-0.75, 0.05, 0.8]:
				hall.seats.append(Transform3D(Basis(Vector3.UP, side * PI * 0.5), hall.at(sx + side * 0.02, 0.47, z + dz)))


## Duvara dayalı tek sıra. wall: left ya da right.
func _part_wall_bench(o: Dictionary) -> void:
	var wall := str(o["wall"])
	var x := float(o["x"])
	var wide := float(o.get("width", 2.4))
	var spot := hall.on_wall(wall, x, 0, 0.0)
	var turn := spot.basis.get_euler()
	var wood := _paint(Color(str(o.get("color", "#735030"))))
	box.box("wbench" + wall, wood, spot * Vector3(0, 0.44, 0.3), Vector3(wide, 0.06, 0.46), true, turn)
	box.box("wbench" + wall, wood, spot * Vector3(0, 0.78, 0.06), Vector3(wide, 0.4, 0.05), false, turn)
	for side in [-1, 1]:
		box.box("wbench" + wall, _paint(IRON), spot * Vector3(side * (wide * 0.5 - 0.15), 0.21, 0.3), Vector3(0.07, 0.42, 0.4), false, turn)
	for i in int(wide / 0.8):
		hall.seats.append(Transform3D(spot.basis, spot * Vector3(-wide * 0.5 + 0.4 + i * 0.8, 0.47, 0.32)))
	hall.claim(wall, x, 0.5, Vector2(wide, 1.0))


func _part_stove(o: Dictionary) -> void:
	var foot := hall.at(float(o["x"]), 0, float(o["z"]))
	var iron := _paint(IRON)
	var tall := hall.space.size.y
	box.box("stove", iron, foot + Vector3(0, 0.62, 0), Vector3(0.56, 1.0, 0.5))
	box.box("stove", iron, foot + Vector3(0, 0.08, 0), Vector3(0.64, 0.14, 0.58), false)
	box.box("stove", iron, foot + Vector3(0, 1.15, 0), Vector3(0.64, 0.07, 0.58), false)
	_round("stovepipe", IRON, foot + Vector3(0, (tall + 1.15) * 0.5, 0), 0.075, 0.075, tall - 1.15, 8)
	box.box("ember", DKGreybox.glow(Color(1.0, 0.45, 0.14)), foot + Vector3(0.29, 0.55, 0), Vector3(0.02, 0.2, 0.26), false)
	_fire_light(foot + Vector3(0.6, 0.8, 0), 0.8, 3.0)
	_wall_claims(foot, 0.4, tall)


## Köşedeki eşyanın arkasında kalan duvarlara resim asılmasın.
func _wall_claims(foot: Vector3, half: float, tall: float) -> void:
	var a := hall.space.position
	var b := hall.space.end
	if foot.z - a.z < 1.2:
		hall.claim("left", foot.x - a.x, tall * 0.5, Vector2(half * 2.0, tall))
	if b.z - foot.z < 1.2:
		hall.claim("right", foot.x - a.x, tall * 0.5, Vector2(half * 2.0, tall))
	if b.x - foot.x < 1.2:
		hall.claim("back", foot.z, tall * 0.5, Vector2(half * 2.0, tall))
	if foot.x - a.x < 1.2:
		hall.claim("front", foot.z, tall * 0.5, Vector2(half * 2.0, tall))


func _fire_light(at: Vector3, energy: float, reach: float) -> void:
	var lamp := hall.light(at, Color(1.0, 0.5, 0.2), energy, reach)
	hall.animate(func(time: float) -> void: lamp.light_energy = energy * (0.86 + 0.1 * sin(time * 8.0 + at.z) + 0.07 * sin(time * 21.0)))


func _part_carpet(o: Dictionary) -> void:
	var color := Color(str(o["color"]))
	var from := float(o["from"][0])
	var to := float(o["to"][0])
	var z := (float(o["from"][1]) + float(o["to"][1])) * 0.5
	var wide := absf(float(o["to"][1]) - float(o["from"][1]))
	box.box("carpet", _paint(color), hall.at((from + to) * 0.5, 0.012, z), Vector3(to - from, 0.012, wide), false)
	for side in [-1, 1]:
		box.box("carpet", _paint(Color(0.7, 0.55, 0.26)), hall.at((from + to) * 0.5, 0.014, z + side * (wide * 0.5 - 0.09)), Vector3(to - from, 0.012, 0.05), false)


func _part_columns(o: Dictionary) -> void:
	var stone := Color(str(o["color"]))
	var tall := hall.space.size.y
	var thick := float(o.get("radius", 0.24))
	for x in o["x"]:
		for z in o["z"]:
			var foot := hall.at(x, 0, z)
			if o.get("square", false):
				_stone_block(foot + Vector3(0, tall * 0.5, 0), Vector3(thick * 2.0, tall, thick * 2.0), stone)
			else:
				_round("column", stone, foot + Vector3(0, tall * 0.5, 0), thick * 0.88, thick, tall - 0.5, 16)
				for y in [0.13, tall - 0.13]:
					box.box("column", _paint(stone.lightened(0.12)), foot + Vector3(0, y, 0), Vector3(thick * 2.6, 0.26, thick * 2.6), false)
			_block(foot + Vector3(0, tall * 0.5, 0), Vector3(thick * 2.2, tall, thick * 2.2))


## Taş dokulu blok.
func _stone_block(center: Vector3, size: Vector3, tint := Color.WHITE, layer := DKStationKit.TAS) -> void:
	var h := size * 0.5
	hall.kit.panel(layer, center + Vector3(-h.x, -h.y, -h.z), Vector3(0, 0, size.z), Vector3(0, size.y, 0), tint)
	hall.kit.panel(layer, center + Vector3(h.x, -h.y, h.z), Vector3(0, 0, -size.z), Vector3(0, size.y, 0), tint)
	hall.kit.panel(layer, center + Vector3(-h.x, -h.y, h.z), Vector3(size.x, 0, 0), Vector3(0, size.y, 0), tint)
	hall.kit.panel(layer, center + Vector3(h.x, -h.y, -h.z), Vector3(-size.x, 0, 0), Vector3(0, size.y, 0), tint)
	hall.kit.panel(layer, center + Vector3(-h.x, h.y, h.z), Vector3(size.x, 0, 0), Vector3(0, 0, -size.z), tint)


func _part_sign(o: Dictionary) -> void:
	_board(str(o["wall"]), float(o["at"]), float(o["y"]), Vector2(o["size"][0], o["size"][1]), str(o["text"]), Color(str(o.get("back", "#7a211c"))), Color(str(o.get("ink", "#e6dcbe"))), float(o.get("unit", 0.022)))


## Peronun Blender parçaları içeride de kullanılır. solid: çarpışma kutusunun boyu.
func _part_kit(o: Dictionary) -> void:
	for spot in o["at"]:
		var foot := hall.at(spot[0], spot[1], spot[2])
		hall.kit.place(str(o["id"]), foot, float(spot[3]))
		if o.has("solid"):
			_block(foot + Vector3(0, float(o["solid"][1]) * 0.5, 0), Vector3(o["solid"][0], o["solid"][1], o["solid"][2]))
		_wall_claims(foot, 0.6, 1.2)


# --- Korvan: başkent bağlantısı ---

## Başkanın büstü: mermer kaide, kırmızı kumaş.
func _part_bust(o: Dictionary) -> void:
	var foot := hall.at(float(o["x"]), 0, float(o["z"]))
	var stone := Color(0.7, 0.68, 0.63)
	var bronze := Color(0.42, 0.32, 0.19)
	box.box("bust", _paint(stone.darkened(0.25)), foot + Vector3(0, 0.1, 0), Vector3(1.3, 0.2, 1.3))
	box.box("bust", _paint(stone), foot + Vector3(0, 0.75, 0), Vector3(0.62, 1.1, 0.62))
	box.box("bust", _paint(stone.lightened(0.1)), foot + Vector3(0, 1.33, 0), Vector3(0.76, 0.08, 0.76), false)
	box.box("bust", _paint(RED), foot + Vector3(0, 0.9, 0.32), Vector3(0.4, 0.86, 0.03), false)
	_ball("bust2", bronze, foot + Vector3(0, 1.52, 0), Vector3(0.66, 0.4, 0.36))
	_round("bust2", bronze, foot + Vector3(0, 1.74, 0), 0.085, 0.1, 0.2)
	_ball("bust2", bronze, foot + Vector3(0, 1.98, 0.01), Vector3(0.25, 0.34, 0.29))
	_ball("bust2", bronze.darkened(0.15), foot + Vector3(0, 2.06, -0.03), Vector3(0.27, 0.24, 0.29))
	box.box("bust2", _paint(bronze), foot + Vector3(0, 1.96, 0.16), Vector3(0.045, 0.1, 0.05), false)
	box.box("bust2", _paint(bronze.darkened(0.25)), foot + Vector3(0, 1.89, 0.145), Vector3(0.13, 0.035, 0.03), false)
	for side in [-1, 1]:
		box.box("bust2", _paint(bronze.darkened(0.25)), foot + Vector3(side * 0.055, 2.03, 0.135), Vector3(0.07, 0.022, 0.03), false)
	_wall_claims(foot, 0.7, 2.4)
	_exhibit("bust", foot + Vector3(0, 1.3, 0), Vector3(0.8, 1.9, 0.8))


## Hattın panosu: yedi garın lambası, hangisindeysek o yanıp söner.
func _part_line_board(o: Dictionary) -> void:
	var stops: Array = o["stops"]
	var size := Vector2(float(o["width"]), 1.5)
	var spot := _board(str(o["wall"]), float(o["at"]), float(o["y"]), size, "", Color(0.13, 0.2, 0.22), Color.WHITE)
	var turn := spot.basis.get_euler()
	hall.text(str(o["title"]), spot * Vector3(0, size.y * 0.5 - 0.2, 0.062), 0.014, DKStationHall.GOLD, turn.y, size.x * 0.9)
	var last := Vector3.ZERO
	for i in stops.size():
		var share := float(stops[i][1]) / float(stops.back()[1])
		var point := Vector3(-size.x * 0.42 + size.x * 0.84 * share, -0.12 + 0.16 * sin(share * 7.0), 0.06)
		if i > 0:
			var middle := (point + last) * 0.5
			var way := point - last
			box.box("lineboard", _paint(RED.lightened(0.1)), spot * middle, Vector3(way.length(), 0.035, 0.012), false, (spot.basis * Basis(Vector3.BACK, atan2(way.y, way.x))).get_euler())
		last = point
	for i in stops.size():
		var share := float(stops[i][1]) / float(stops.back()[1])
		var point := Vector3(-size.x * 0.42 + size.x * 0.84 * share, -0.12 + 0.16 * sin(share * 7.0), 0.07)
		box.box("linelamp", DKGreybox.glow(Color(0.5, 1.0, 0.55) if i == int(o.get("here", 0)) else Color(1.0, 0.72, 0.3)), spot * point, Vector3(0.08, 0.08, 0.03), false, turn)
		hall.text(str(stops[i][0]), spot * (point + Vector3(0, -0.17 if i % 2 == 0 else 0.17, 0)), 0.0078, CREAM, turn.y)
	_exhibit("line_board", spot * Vector3(0, 0, 0.05), (spot.basis * Vector3(size.x, size.y, 0.12)).abs())


# --- Temra-2: baraj kasabası ---

## Sökülüp boyanmış ilk türbin çarkı.
func _part_turbine(o: Dictionary) -> void:
	var foot := hall.at(float(o["x"]), 0, float(o["z"]))
	_stone_block(foot + Vector3(0, 0.22, 0), Vector3(1.5, 0.44, 1.1))
	_block(foot + Vector3(0, 0.9, 0), Vector3(1.5, 1.8, 1.1))
	var center := foot + Vector3(0, 1.22, 0)
	var blue := Color(0.27, 0.4, 0.46)
	var lying := Basis(Vector3.RIGHT, PI * 0.5)
	_round("turbine", blue.darkened(0.25), center, 0.2, 0.2, 0.5, 12, lying)
	_round("turbine", BRASS, center + Vector3(0, 0, 0.27), 0.1, 0.16, 0.08, 12, lying)
	for i in 10:
		var turn := TAU * i / 10.0
		var arm := Vector3(cos(turn), sin(turn), 0)
		box.box("turbine", _paint(blue), center + arm * 0.44, Vector3(0.52, 0.2, 0.05), false, (Basis(Vector3.BACK, turn) * Basis(Vector3.RIGHT, 0.65)).get_euler())
		box.box("turbine", _paint(blue.lightened(0.12)), center + arm.rotated(Vector3.BACK, PI / 10.0) * 0.7, Vector3(0.1, 0.47, 0.34), false, Vector3(0, 0, turn + PI / 10.0))
	_wall_claims(foot, 0.85, 2.0)
	_exhibit("turbine", center, Vector3(1.5, 1.5, 0.9))


## BARAJ IŞIKTIR: ampullerden bir baraj ve akan su.
func _part_bulb_wall(o: Dictionary) -> void:
	var size := Vector2(3.4, 1.5)
	var spot := _board(str(o["wall"]), float(o["at"]), float(o["y"]), size, "", Color(0.1, 0.16, 0.2), Color.WHITE)
	var turn := spot.basis.get_euler()
	hall.text(str(o["text"]), spot * Vector3(0, 0.56, 0.062), 0.017, Color(1.0, 0.86, 0.55), turn.y, size.x * 0.9)
	var warm: Array[StandardMaterial3D] = []
	for i in 3:
		var glass := StandardMaterial3D.new()
		glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		warm.append(glass)
	for column in 21:
		for row in 5:
			var x := -1.5 + column * 0.15
			var wall_side := column < 11
			if wall_side and row > 4 - absi(column - 10) / 6:
				continue
			if not wall_side and row > 3 - (column - 11) / 3:
				continue
			box.box("bulbs%d" % (0 if wall_side else 1 + (column + row) % 2), warm[0 if wall_side else 1 + (column + row) % 2], spot * Vector3(x, -0.6 + row * 0.2, 0.075), Vector3(0.06, 0.06, 0.05), false, turn)
	hall.animate(func(time: float) -> void:
		warm[0].albedo_color = Color(1.0, 0.82, 0.48)
		for i in 2:
			warm[1 + i].albedo_color = Color(0.45, 0.75, 1.0) * (0.45 + 0.55 * (0.5 + 0.5 * sin(time * 3.0 + i * PI))))
	hall.light(spot * Vector3(0, -0.1, 0.9), Color(1.0, 0.85, 0.6), 0.7, 3.4)
	_exhibit("bulb_wall", spot * Vector3(0, 0, 0.05), (spot.basis * Vector3(size.x, size.y, 0.12)).abs())


## Baraj gölünün balıkları: camın arkasında yavaş yavaş dolaşırlar.
func _part_fish_tank(o: Dictionary) -> void:
	var wall := str(o["wall"])
	var x := float(o["at"])
	var spot := hall.on_wall(wall, x, 0, 0.0)
	var turn := spot.basis.get_euler()
	box.box("tank", _paint(WOOD), spot * Vector3(0, 0.4, 0.36), Vector3(1.9, 0.8, 0.6), true, turn)
	box.box("tank", _paint(IRON), spot * Vector3(0, 0.83, 0.36), Vector3(1.94, 0.06, 0.64), false, turn)
	box.box("tank", _paint(IRON), spot * Vector3(0, 1.62, 0.36), Vector3(1.94, 0.05, 0.64), false, turn)
	for side in [-1, 1]:
		for z in [0.07, 0.65]:
			box.box("tank", _paint(IRON), spot * Vector3(side * 0.95, 1.22, z), Vector3(0.04, 0.78, 0.04), false, turn)
	box.box("tankback", DKGreybox.glow(Color(0.05, 0.2, 0.23)), spot * Vector3(0, 1.22, 0.08), Vector3(1.86, 0.74, 0.02), false, turn)
	box.box("tank", _paint(Color(0.45, 0.42, 0.34)), spot * Vector3(0, 0.88, 0.36), Vector3(1.86, 0.06, 0.56), false, turn)
	box.box("tankwater", DKGreybox.glow(Color(0.25, 0.62, 0.66, 0.24)), spot * Vector3(0, 1.21, 0.64), Vector3(1.86, 0.72, 0.01), false, turn)
	for i in 5:
		var fish := Node3D.new()
		hall.root.add_child(fish)
		var body := DKGreybox.new(fish, DKStationHall.LAYER)
		var scales := DKGreybox.glow([Color(0.5, 0.56, 0.58), Color(0.62, 0.52, 0.36), Color(0.42, 0.5, 0.46)][i % 3])
		body.box("fish", scales, Vector3.ZERO, Vector3(0.2, 0.07, 0.035), false)
		body.box("fish", scales, Vector3(-0.12, 0, 0), Vector3(0.06, 0.09, 0.015), false)
		body.finish()
		var pace := 0.22 + 0.05 * i
		hall.animate(func(time: float) -> void:
			var phase := time * pace + i * 1.7
			fish.position = spot * Vector3(sin(phase) * 0.72, 1.06 + 0.1 * i + 0.03 * sin(time * 0.9 + i), 0.24 + 0.07 * i)
			fish.rotation.y = turn.y + (0.0 if cos(phase) > 0.0 else PI))
	hall.light(spot * Vector3(0, 1.4, 0.95), Color(0.45, 0.85, 0.9), 0.6, 2.2)
	hall.claim(wall, x, 0.85, Vector2(2.0, 1.7))
	_exhibit("fish_tank", spot * Vector3(0, 1.2, 0.36), (spot.basis * Vector3(1.9, 0.8, 0.64)).abs())


# --- Sevrak-6: kapalı şehir ---

## Turnikeler: salonu z boyunca ikiye böler, gişenin önünden yürünür.
func _part_turnstiles(o: Dictionary) -> void:
	var z := float(o["z"])
	for i in o["x"].size():
		var foot := hall.at(float(o["x"][i]), 0, z)
		box.box("turnstile", _paint(STEEL), foot + Vector3(0, 0.5, 0), Vector3(0.24, 1.0, 0.9))
		box.box("turnstile", _paint(STEEL.darkened(0.3)), foot + Vector3(0, 1.02, 0), Vector3(0.28, 0.05, 0.94), false)
		box.box("turnstile", DKGreybox.glow(Color(0.9, 0.2, 0.14) if i % 2 == 0 else Color(0.35, 0.9, 0.45)), foot + Vector3(0, 1.06, 0.36), Vector3(0.09, 0.04, 0.09), false)
		for k in 3:
			var turn := TAU * k / 3.0 + 0.5
			var arm := Vector3(0, sin(turn), cos(turn)) * 0.2
			box.box("turnstile", _paint(Color(0.7, 0.72, 0.72)), foot + Vector3(0.3, 0.85, 0) + arm, Vector3(0.42, 0.04, 0.04), false)
	if o.has("rail"):
		for span in o["rail"]:
			var long := float(span[1]) - float(span[0])
			for y in [0.45, 0.95]:
				box.box("rail", _paint(STEEL), hall.at((float(span[0]) + float(span[1])) * 0.5, y, z), Vector3(long, 0.05, 0.05), false)
			_block(hall.at((float(span[0]) + float(span[1])) * 0.5, 0.55, z), Vector3(long, 1.1, 0.08))


## Kart basma saati ve numaralı vardiya kartları.
func _part_punch_clock(o: Dictionary) -> void:
	var wall := str(o["wall"])
	var x := float(o["at"])
	var spot := _board(wall, x, 1.45, Vector2(2.6, 1.3), "", Color(0.3, 0.31, 0.3), Color.WHITE)
	var turn := spot.basis.get_euler()
	box.box("punch", _paint(Color(0.24, 0.3, 0.27)), spot * Vector3(-0.98, 0, 0.13), Vector3(0.42, 0.6, 0.22), false, turn)
	_dial(spot * Transform3D(Basis.IDENTITY, Vector3(-0.98, 0.1, 0.25)), 0.15)
	box.box("punch", _paint(IRON), spot * Vector3(-0.98, -0.2, 0.25), Vector3(0.2, 0.03, 0.03), false, turn)
	for row in 5:
		for column in 11:
			if (row * 7 + column * 3) % 13 == 0:
				continue
			box.box("cards", _paint(CREAM.darkened(0.1 * ((row + column) % 3))), spot * Vector3(-0.58 + column * 0.165, 0.42 - row * 0.21, 0.065), Vector3(0.11, 0.15, 0.02), false, turn)
			box.box("cards", _paint(IRON), spot * Vector3(-0.58 + column * 0.165, 0.375 - row * 0.21, 0.08), Vector3(0.13, 0.07, 0.015), false, turn)
	_board(wall, x, 2.4, Vector2(2.2, 0.28), str(o["text"]), Color(0.5, 0.12, 0.1), CREAM)
	_exhibit("punch_clock", spot * Vector3(0, 0, 0.1), (spot.basis * Vector3(2.6, 1.3, 0.24)).abs())


## Kadran. at'in +Z'si dışarı bakar.
func _dial(at: Transform3D, radius: float, needle := 0.9, hands := true) -> void:
	var out := at.basis * Basis(Vector3.RIGHT, PI * 0.5)
	_round("dial", IRON, at.origin, radius * 1.12, radius * 1.12, 0.03, 18, out)
	_round("dial", CREAM, at * Vector3(0, 0, 0.012), radius, radius, 0.02, 18, out)
	for i in 12:
		var turn := TAU * i / 12.0
		box.box("dial", _paint(IRON), at * Vector3(sin(turn) * radius * 0.84, cos(turn) * radius * 0.84, 0.024), Vector3(radius * 0.05, radius * 0.14, 0.004), false, (at.basis * Basis(Vector3.BACK, -turn)).get_euler())
	if hands:
		box.box("dial", _paint(RED), at * Vector3(sin(needle) * radius * 0.32, cos(needle) * radius * 0.32, 0.028), Vector3(radius * 0.06, radius * 0.8, 0.006), false, (at.basis * Basis(Vector3.BACK, -needle)).get_euler())


## Gaz maskesi dolapları.
func _part_mask_lockers(o: Dictionary) -> void:
	var from := float(o["z"])
	var count := int(o["count"])
	var x := hall.deep()
	for i in count:
		var z := from + 0.6 * (i + 0.5)
		box.box("lockers", _paint(Color(0.34, 0.4, 0.36)), hall.at(x - 0.24, 0.98, z), Vector3(0.44, 1.92, 0.58), false)
		box.box("lockers", _paint(Color(0.24, 0.28, 0.26)), hall.at(x - 0.465, 0.98, z + 0.285), Vector3(0.02, 1.9, 0.014), false)
		box.box("lockers", _paint(Color(0.24, 0.28, 0.26)), hall.at(x - 0.468, 0.6, z), Vector3(0.012, 0.4, 0.3), false)
		# Vitrindeki maske: iki göz, süzgeç
		box.box("lockers", _paint(Color(0.12, 0.13, 0.13)), hall.at(x - 0.466, 1.45, z), Vector3(0.012, 0.52, 0.42), false)
		_ball("masks", Color(0.3, 0.32, 0.27), hall.at(x - 0.48, 1.5, z), Vector3(0.14, 0.28, 0.23))
		for side in [-1, 1]:
			_round("masks", Color(0.62, 0.68, 0.68), hall.at(x - 0.545, 1.54, z + side * 0.055), 0.036, 0.04, 0.03, 10, Basis(Vector3.BACK, PI * 0.5))
		_round("masks", Color(0.2, 0.2, 0.19), hall.at(x - 0.56, 1.42, z), 0.045, 0.05, 0.08, 10, Basis(Vector3.BACK, PI * 0.5))
		hall.text(str(i + 1), hall.at(x - 0.475, 1.8, z), 0.007, CREAM, -PI * 0.5)
	_block(hall.at(x - 0.25, 1.0, from + 0.3 * count), Vector3(0.5, 2.0, 0.6 * count))
	hall.claim("back", from + 0.3 * count, 1.0, Vector2(0.6 * count, 2.0))
	_exhibit("mask_lockers", hall.at(x - 0.4, 1.3, from + 0.3 * count), Vector3(0.44, 1.3, 0.6 * count))


## İzabe havasının ölçüm saatleri. İbre kırmızıdadır.
func _part_air_gauge(o: Dictionary) -> void:
	var spot := _board(str(o["wall"]), float(o["at"]), float(o["y"]), Vector2(2.3, 1.05), "", Color(0.2, 0.22, 0.22), Color.WHITE)
	var turn := spot.basis.get_euler()
	hall.text(str(o["text"]), spot * Vector3(0, 0.38, 0.062), 0.0115, CREAM, turn.y, 2.0)
	for i in 3:
		_dial(spot * Transform3D(Basis.IDENTITY, Vector3(-0.72 + i * 0.72, -0.1, 0.07)), 0.27, [1.9, 2.3, 2.1][i])
	_exhibit("air_gauge", spot * Vector3(0, 0, 0.05), (spot.basis * Vector3(2.3, 1.05, 0.14)).abs())


# --- Tayga-9: tomruk istasyonu ---

## Taş ocak: yanan kütükler, bacası tavana çıkar.
func _part_fireplace(o: Dictionary) -> void:
	var wall := str(o["wall"])
	var x := float(o["at"])
	var tall := hall.space.size.y
	var spot := hall.on_wall(wall, x, 0, 0.0)
	var side := spot.basis.x
	var out := spot.basis.z
	var wide := (side * 0.42 + out * 0.7).abs() + Vector3(0, 1.25, 0)
	for way in [-1, 1]:
		_stone_block(spot * Vector3(way * 0.82, 0.625, 0.35), wide)
	_stone_block(spot * Vector3(0, 1.5, 0.35), (side * 2.1 + out * 0.74).abs() + Vector3(0, 0.5, 0))
	_stone_block(spot * Vector3(0, 1.75 + (tall - 1.75) * 0.5, 0.26), (side * 1.3 + out * 0.52).abs() + Vector3(0, tall - 1.75, 0), Color(0.9, 0.9, 0.9))
	_block(spot * Vector3(0, 0.9, 0.4), (side * 2.1 + out * 0.8).abs() + Vector3(0, 1.8, 0))
	var turn := spot.basis.get_euler()
	box.box("hearth", _paint(Color(0.07, 0.06, 0.06)), spot * Vector3(0, 0.62, 0.02), Vector3(1.24, 1.26, 0.03), false, turn)
	box.box("hearth", _paint(PALE), spot * Vector3(0, 1.79, 0.4), Vector3(2.3, 0.08, 0.86), false, turn)
	for i in 4:
		_round("hearth", Color(0.22, 0.15, 0.1), spot * Vector3(-0.3 + 0.2 * i, 0.12 + 0.1 * (i % 2), 0.32), 0.07, 0.08, 0.7, 8, spot.basis * Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.RIGHT, 0.4 - 0.25 * i))
	for i in 6:
		var flame := Node3D.new()
		hall.root.add_child(flame)
		var tongue := DKGreybox.new(flame, DKStationHall.LAYER)
		tongue.box("flame", DKGreybox.glow([Color(1.0, 0.42, 0.1), Color(1.0, 0.66, 0.2)][i % 2]), Vector3(0, 0.17, 0), Vector3(0.09, 0.34, 0.05), false)
		tongue.finish()
		flame.transform = spot * Transform3D(Basis(Vector3.BACK, PI * 0.04 * (i - 2.5)), Vector3(-0.35 + i * 0.14, 0.22, 0.3 + 0.06 * (i % 2)))
		var still := flame.scale
		hall.animate(func(time: float) -> void: flame.scale = still * Vector3(1, 0.75 + 0.4 * sin(time * (7.0 + i) + i * 2.0), 1))
	_fire_light(spot * Vector3(0, 0.8, 1.1), 2.4, 6.0)
	hall.claim(wall, x, tall * 0.5, Vector2(2.3, tall))
	_exhibit("fireplace", spot * Vector3(0, 0.9, 0.5), (side * 2.1 + out * 0.8).abs() + Vector3(0, 1.7, 0))


func _part_woodpile(o: Dictionary) -> void:
	var foot := hall.at(float(o["x"]), 0, float(o["z"]))
	for row in 6:
		for i in 7 - row % 2:
			var split := PALE.darkened(0.12 * ((row * 3 + i) % 3))
			_round("woodpile", split, foot + Vector3(0, 0.09 + row * 0.155, -0.54 + (i + 0.5 * (row % 2)) * 0.18), 0.085, 0.085, 0.46, 7, Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.UP, i * 1.3))
	_block(foot + Vector3(0, 0.5, 0), Vector3(0.5, 1.0, 1.3))
	_wall_claims(foot, 0.7, 1.2)


func _part_antlers(o: Dictionary) -> void:
	var wall := str(o["wall"])
	hall.claim(wall, float(o["at"]), float(o["y"]), Vector2(1.5, 1.1))
	var spot := hall.on_wall(wall, float(o["at"]), float(o["y"]), 0.0)
	var turn := spot.basis.get_euler()
	var bone := _paint(Color(0.72, 0.66, 0.54))
	box.box("antlers", _paint(WOOD), spot * Vector3(0, -0.18, 0.03), Vector3(0.36, 0.5, 0.05), false, turn)
	_ball("antlers", Color(0.7, 0.65, 0.54), spot * Vector3(0, -0.16, 0.12), Vector3(0.17, 0.36, 0.2))
	for side in [-1, 1]:
		var from := Vector3(side * 0.05, 0.0, 0.12)
		for step in [Vector3(0.24, 0.14, 0.06), Vector3(0.18, 0.22, 0.06), Vector3(0.06, 0.24, -0.02)]:
			var to := from + Vector3(step.x * side, step.y, step.z) * 0.92
			_bar("antlers", bone, spot, from, to, 0.036)
			_bar("antlers", bone, spot, to, to + Vector3(side * -0.05, 0.17, 0.09), 0.026)
			from = to


## İki nokta arasında ince çubuk (duvar koordinatında).
func _bar(section: String, material: Material, spot: Transform3D, from: Vector3, to: Vector3, thick: float) -> void:
	var way := (to - from).normalized()
	var across := way.cross(Vector3(0.1, 0.3, 0.95)).normalized()
	box.box(section, material, spot * ((from + to) * 0.5), Vector3(thick, from.distance_to(to) + thick * 0.5, thick), false, (spot.basis * Basis(across, way, across.cross(way))).get_euler())


## Çapraz asılmış iki hızar.
func _part_saws(o: Dictionary) -> void:
	var wall := str(o["wall"])
	hall.claim(wall, float(o["at"]), float(o["y"]), Vector2(1.9, 1.0))
	var spot := hall.on_wall(wall, float(o["at"]), float(o["y"]), 0.0)
	for side in [-1, 1]:
		var lean := spot.basis * Basis(Vector3.BACK, side * 0.4)
		var middle := spot * Vector3(0, 0, 0.035 + 0.015 * side)
		box.box("saws", _paint(Color(0.55, 0.56, 0.55)), middle, Vector3(1.55, 0.13, 0.012), false, lean.get_euler())
		for i in 19:
			box.box("saws", _paint(Color(0.55, 0.56, 0.55)), middle + lean * Vector3(-0.72 + i * 0.08, -0.08, 0), Vector3(0.035, 0.05, 0.01), false, (lean * Basis(Vector3.BACK, 0.78)).get_euler())
		for end in [-1, 1]:
			box.box("saws", _paint(PALE), middle + lean * Vector3(end * 0.8, 0.08, 0), Vector3(0.05, 0.26, 0.045), false, lean.get_euler())


## Uzun ortak masa: iki yanında sıra, üstünde semaver ve bardaklar.
func _part_long_table(o: Dictionary) -> void:
	var x := float(o["x"])
	var z := float(o["z"])
	var long := float(o["length"])
	box.box("table", _paint(PALE), hall.at(x, 0.76, z), Vector3(0.8, 0.07, long))
	for dz in [-1, 1]:
		box.box("table", _paint(WOOD), hall.at(x, 0.36, z + dz * (long * 0.5 - 0.3)), Vector3(0.6, 0.72, 0.1), false)
	_block(hall.at(x, 0.4, z), Vector3(0.7, 0.8, long - 0.2))
	for side in [-1, 1]:
		box.box("table", _paint(PALE.darkened(0.1)), hall.at(x + side * 0.72, 0.44, z), Vector3(0.34, 0.06, long - 0.1))
		for dz in [-1, 1]:
			box.box("table", _paint(WOOD), hall.at(x + side * 0.72, 0.21, z + dz * (long * 0.5 - 0.35)), Vector3(0.28, 0.42, 0.08), false)
		for i in int((long - 0.4) / 0.8):
			hall.seats.append(Transform3D(Basis(Vector3.UP, -side * PI * 0.5), hall.at(x + side * 0.72, 0.47, z - long * 0.5 + 0.6 + i * 0.8)))
	_samovar("tabletop", hall.at(x, 0.795, z))
	for i in 6:
		_round("tabletop", Color(0.62, 0.38, 0.18), hall.at(x + 0.22 * (1 if i % 2 == 0 else -1), 0.85, z - long * 0.5 + 0.5 + i * (long - 1.0) / 5.0), 0.035, 0.03, 0.1, 8)


## Kesilmiş gövde dilimi: halkaları sayılır.
func _part_log_slice(o: Dictionary) -> void:
	var wall := str(o["wall"])
	hall.claim(wall, float(o["at"]), float(o["y"]), Vector2(1.3, 1.3))
	var spot := hall.on_wall(wall, float(o["at"]), float(o["y"]), 0.0)
	var out := spot.basis * Basis(Vector3.RIGHT, PI * 0.5)
	_round("slice", Color(0.24, 0.17, 0.11), spot * Vector3(0, 0, 0.05), 0.6, 0.6, 0.1, 22, out)
	for i in 7:
		var radius := 0.55 - i * 0.075
		_round("slice", Color(0.62, 0.46, 0.28) if i % 2 == 0 else Color(0.5, 0.35, 0.2), spot * Vector3(0.01 * i, 0.006 * i, 0.1 + 0.002 * i), radius, radius, 0.008, 22, out)
	_exhibit("log_slice", spot * Vector3(0, 0, 0.06), (spot.basis * Vector3(1.2, 1.2, 0.16)).abs())


# --- Krasna-7: kömür ocağı ---

## Lambahane: numaralı madenci lambaları. Boş kanca, lambası aşağıda olan demektir.
func _part_lamp_rack(o: Dictionary) -> void:
	var z := float(o["z"])
	var columns := int(o["columns"])
	var wide := columns * 0.3 + 0.2
	var x := hall.deep()
	box.box("rack", _paint(Color(0.2, 0.17, 0.15)), hall.at(x - 0.05, 1.45, z), Vector3(0.08, 1.9, wide), false)
	for row in 4:
		var y := 0.72 + row * 0.46
		box.box("rack", _paint(WOOD), hall.at(x - 0.17, y - 0.03, z), Vector3(0.26, 0.04, wide), false)
		for i in columns:
			var spot := hall.at(x - 0.19, y, z - wide * 0.5 + 0.25 + i * 0.3)
			hall.text(str(row * columns + i + 1), spot + Vector3(-0.115, -0.03, 0), 0.0028, CREAM, -PI * 0.5)
			if (row * 5 + i * 3) % 7 == 0:
				continue
			_round("lamps", BRASS.darkened(0.15), spot + Vector3(0, 0.05, 0), 0.05, 0.055, 0.1, 8)
			_round("lamps", BRASS, spot + Vector3(0, 0.25, 0), 0.02, 0.05, 0.06, 8)
			var burning := (row + i) % 3 != 1
			box.box("lampglass%s" % burning, DKGreybox.glow(Color(1.0, 0.72, 0.34) if burning else Color(0.22, 0.24, 0.24)), spot + Vector3(0, 0.16, 0), Vector3(0.06, 0.12, 0.06), false)
	_block(hall.at(x - 0.2, 1.2, z), Vector3(0.36, 2.4, wide))
	hall.claim("back", z, 1.4, Vector2(wide, 2.2))
	hall.light(hall.at(x - 0.9, 1.5, z), Color(1.0, 0.68, 0.34), 1.1, 4.0)
	_exhibit("lamp_rack", hall.at(x - 0.25, 1.45, z), Vector3(0.36, 1.9, wide))


## Tavana çekilmiş iş kıyafetleri: ocaktan çıkan giysisini zincirle yukarı asar.
func _part_hoisted_clothes(o: Dictionary) -> void:
	var tall := hall.space.size.y
	for i in o["at"].size():
		var x := float(o["at"][i][0])
		var z := float(o["at"][i][1])
		var hang: float = tall - 0.25 - 0.18 * (i % 3)
		box.box("chains", _paint(IRON), hall.at(x, (tall + hang) * 0.5, z), Vector3(0.02, tall - hang, 0.02), false)
		box.box("chains", _paint(IRON), hall.at(x, hang, z), Vector3(0.03, 0.03, 0.4), false)
		var cloth: Color = [Color(0.2, 0.2, 0.22), Color(0.27, 0.23, 0.18), Color(0.17, 0.19, 0.2)][i % 3]
		var lean := Vector3(0, 0.5 * sin(i * 2.0), 0.03)
		box.box("clothes", _paint(cloth), hall.at(x, hang - 0.32, z), Vector3(0.16, 0.6, 0.36), false, lean)
		for side in [-1, 1]:
			box.box("clothes", _paint(cloth.darkened(0.15)), hall.at(x, hang - 0.3, z + side * 0.22), Vector3(0.1, 0.5, 0.1), false, lean + Vector3(side * 0.12, 0, 0))
		_ball("helmets", Color(0.72, 0.5, 0.2) if i % 2 == 0 else Color(0.55, 0.2, 0.15), hall.at(x, hang + 0.1, z), Vector3(0.22, 0.16, 0.26))


## Rayı ve kömürüyle bir ocak vagoneti.
func _part_mine_cart(o: Dictionary) -> void:
	var foot := hall.at(float(o["x"]), 0, float(o["z"]))
	var rust := Color(0.4, 0.24, 0.17)
	for side in [-1, 1]:
		box.box("cart", _paint(STEEL.darkened(0.3)), foot + Vector3(side * 0.3, 0.05, 0), Vector3(0.05, 0.07, 2.2), false)
		box.box("cart", _paint(rust), foot + Vector3(side * 0.42, 0.68, 0), Vector3(0.05, 0.62, 1.3), false, Vector3(0, 0, -side * 0.14))
		box.box("cart", _paint(rust.darkened(0.15)), foot + Vector3(0, 0.68, side * 0.64), Vector3(0.84, 0.62, 0.05), false)
		for end in [-1, 1]:
			_round("cart", IRON, foot + Vector3(side * 0.3, 0.22, end * 0.4), 0.15, 0.15, 0.06, 12, Basis(Vector3.BACK, PI * 0.5))
	box.box("cart", _paint(rust.darkened(0.3)), foot + Vector3(0, 0.36, 0), Vector3(0.78, 0.06, 1.24), false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 34:
		var size := rng.randf_range(0.12, 0.24)
		var from_middle := Vector2(rng.randf_range(-0.34, 0.34), rng.randf_range(-0.52, 0.52))
		box.box("coal", _paint(Color(0.075, 0.075, 0.085).lightened(rng.randf() * 0.06)), foot + Vector3(from_middle.x, 0.92 + 0.2 * (1.0 - from_middle.length() * 1.6), from_middle.y), Vector3.ONE * size, false, Vector3(rng.randf() * 3.0, rng.randf() * 3.0, 0))
	_block(foot + Vector3(0, 0.55, 0), Vector3(1.0, 1.1, 1.4))
	_wall_claims(foot, 0.8, 1.3)
	_exhibit("mine_cart", foot + Vector3(0, 0.7, 0), Vector3(1.0, 1.0, 1.4))


## Kafesteki kanarya: hâlâ ötüyorsa hava temizdir.
func _part_canary(o: Dictionary) -> void:
	var foot := hall.at(float(o["x"]), float(o["y"]), float(o["z"]))
	var tall := hall.space.size.y - float(o["y"])
	box.box("cage", _paint(IRON), foot + Vector3(0, tall * 0.5 + 0.2, 0), Vector3(0.015, tall - 0.4, 0.015), false)
	_round("cage", BRASS, foot + Vector3(0, -0.02, 0), 0.17, 0.17, 0.03, 12)
	_round("cage", BRASS, foot + Vector3(0, 0.37, 0), 0.03, 0.16, 0.08, 12)
	for i in 12:
		var turn := TAU * i / 12.0
		box.box("cage", _paint(BRASS), foot + Vector3(cos(turn) * 0.155, 0.16, sin(turn) * 0.155), Vector3(0.008, 0.34, 0.008), false)
	box.box("cage", _paint(PALE), foot + Vector3(0, 0.1, 0), Vector3(0.28, 0.012, 0.012), false)
	var bird := Node3D.new()
	hall.root.add_child(bird)
	var body := DKGreybox.new(bird, DKStationHall.LAYER)
	var yellow := DKGreybox.paint(Color(0.92, 0.76, 0.2))
	body.box("bird", yellow, Vector3(0, 0.035, 0), Vector3(0.045, 0.06, 0.08), false, Vector3(-0.4, 0, 0))
	body.box("bird", yellow, Vector3(0, 0.08, 0.035), Vector3(0.04, 0.04, 0.04), false)
	body.box("bird", DKGreybox.paint(Color(0.8, 0.45, 0.15)), Vector3(0, 0.077, 0.062), Vector3(0.012, 0.012, 0.02), false)
	body.finish()
	hall.animate(func(time: float) -> void:
		var hop := floorf(time / 2.6)
		bird.position = foot + Vector3(0.09 * sin(hop * 2.1), 0.106 + 0.03 * maxf(0.0, 1.0 - fmod(time, 2.6) * 5.0), 0)
		bird.rotation.y = hop * 1.3)
	_exhibit("canary", foot + Vector3(0, 0.16, 0), Vector3(0.36, 0.44, 0.36))


# --- Gorny-3: taşocağı ---

## Yarım bırakılmış taş baş: yüzünün yarısı yontulmuş.
func _part_stone_head(o: Dictionary) -> void:
	var foot := hall.at(float(o["x"]), 0, float(o["z"]))
	_wall_claims(foot, 0.85, 2.1)
	hall.claim("back", foot.z, 1.05, Vector2(1.7, 2.1))      # heykel arka duvarı kapıdan girenden saklar
	_stone_block(foot + Vector3(0, 0.2, 0), Vector3(1.7, 0.4, 1.7), Color(0.8, 0.8, 0.8))
	_stone_block(foot + Vector3(0.24, 1.25, 0), Vector3(1.0, 1.7, 1.3))
	var pale := Color(0.6, 0.58, 0.54)
	# Yüz batıya, kapıdan girene bakar
	_ball("head", pale, foot + Vector3(-0.16, 1.32, 0.02), Vector3(0.95, 1.4, 1.06))
	box.box("head", _paint(pale.lightened(0.05)), foot + Vector3(-0.64, 1.26, 0.02), Vector3(0.24, 0.42, 0.17), false, Vector3(0, 0, -0.18))
	box.box("head", _paint(pale.darkened(0.12)), foot + Vector3(-0.56, 1.54, 0.02), Vector3(0.16, 0.09, 0.72), false)
	box.box("head", _paint(pale.darkened(0.38)), foot + Vector3(-0.59, 1.43, -0.22), Vector3(0.06, 0.08, 0.2), false)
	box.box("head", _paint(pale.darkened(0.3)), foot + Vector3(-0.59, 0.94, -0.05), Vector3(0.08, 0.05, 0.3), false)
	# İskele
	for z in [-0.95, 0.95]:
		for x in [-0.8, 0.7]:
			box.box("scaffold", _paint(PALE), foot + Vector3(x, 1.15, z), Vector3(0.07, 2.3, 0.07), false)
		box.box("scaffold", _paint(PALE), foot + Vector3(-0.05, 1.75, z), Vector3(1.6, 0.06, 0.06), false)
	for i in 3:
		box.box("scaffold", _paint(PALE.darkened(0.12 * (i % 2))), foot + Vector3(0.42 + 0.18 * i, 2.32, 0), Vector3(0.16, 0.04, 2.1), false)
	_block(foot + Vector3(0, 1.1, 0), Vector3(1.75, 2.2, 1.95))
	_wall_claims(foot, 1.0, 2.5)
	_exhibit("stone_head", foot + Vector3(-0.1, 1.2, 0), Vector3(1.7, 1.9, 1.9))


## Taş örnekleri: her ocaktan bir parça, etiketli.
func _part_stone_shelf(o: Dictionary) -> void:
	var z := float(o["z"])
	var wide := float(o["width"])
	var x := hall.deep()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for row in 3:
		var y := 0.75 + row * 0.55
		box.box("samples", _paint(WOOD), hall.at(x - 0.18, y, z), Vector3(0.34, 0.05, wide), false)
		for i in int(wide / 0.36):
			var stone := Color(0.5, 0.48, 0.44).lerp([Color(0.55, 0.36, 0.3), Color(0.32, 0.38, 0.4), Color(0.72, 0.7, 0.66)][rng.randi() % 3], 0.6)
			var spot := hall.at(x - 0.18, y + 0.13, z - wide * 0.5 + 0.22 + i * 0.36)
			box.box("samples", _paint(stone), spot, Vector3(rng.randf_range(0.14, 0.2), 0.2, rng.randf_range(0.16, 0.24)), false, Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * 3.0, 0.1))
			box.box("samples", _paint(CREAM), hall.at(x - 0.355, y, spot.z), Vector3(0.008, 0.045, 0.16), false)
	for side in [-1, 1]:
		box.box("samples", _paint(WOOD), hall.at(x - 0.18, 1.1, z + side * wide * 0.5), Vector3(0.34, 2.2, 0.05), false)
	_block(hall.at(x - 0.18, 1.1, z), Vector3(0.36, 2.2, wide))
	hall.claim("back", z, 1.1, Vector2(wide + 0.1, 2.2))
	_exhibit("stone_shelf", hall.at(x - 0.24, 1.25, z), Vector3(0.34, 1.6, wide))


## Taş kantarı ve büyük kadranı.
func _part_scale(o: Dictionary) -> void:
	var foot := hall.at(float(o["x"]), 0, float(o["z"]))
	box.box("scale", _paint(STEEL.darkened(0.25)), foot + Vector3(0, 0.07, 0), Vector3(1.2, 0.14, 1.1))
	box.box("scale", _paint(Color(0.24, 0.3, 0.28)), foot + Vector3(0.46, 0.8, 0), Vector3(0.18, 1.4, 0.22))
	_dial(Transform3D(Basis(Vector3.UP, -PI * 0.5), foot + Vector3(0.36, 1.66, 0)), 0.34, 4.1)
	_stone_block(foot + Vector3(-0.15, 0.4, 0), Vector3(0.6, 0.52, 0.56))
	_wall_claims(foot, 0.6, 2.1)
	_exhibit("scale", foot + Vector3(0.1, 0.9, 0), Vector3(1.2, 1.8, 1.1))


# --- Sektör-9: hattın sonu ---

## Numaralı görüşme odaları: kapalı kapılar, üstlerinde kırmızı ya da sönük lamba.
func _part_numbered_doors(o: Dictionary) -> void:
	for i in o["z"].size():
		var z := float(o["z"][i])
		var spot := hall.on_wall("back", z, 0, 0.0)
		var turn := spot.basis.get_euler()
		box.box("cell", _paint(Color(0.16, 0.17, 0.18)), spot * Vector3(0, 1.1, 0.03), Vector3(1.14, 2.22, 0.06), false, turn)
		box.box("cell", _paint(Color(0.3, 0.34, 0.35)), spot * Vector3(0, 1.07, 0.06), Vector3(0.96, 2.1, 0.05), false, turn)
		box.box("cell", _paint(Color(0.12, 0.13, 0.14)), spot * Vector3(0, 1.62, 0.09), Vector3(0.34, 0.1, 0.02), false, turn)
		box.box("cell", _paint(STEEL), spot * Vector3(0.38, 1.05, 0.11), Vector3(0.05, 0.2, 0.06), false, turn)
		hall.text(str(i + 1), spot * Vector3(0, 1.88, 0.09), 0.018, CREAM, turn.y)
		var busy: bool = i == int(o.get("busy", 1))
		box.box("celllamp%s" % busy, DKGreybox.glow(Color(1.0, 0.2, 0.14) if busy else Color(0.2, 0.09, 0.08)), spot * Vector3(0, 2.38, 0.07), Vector3(0.2, 0.1, 0.1), false, turn)
		if busy:
			hall.light(spot * Vector3(0, 2.3, 0.4), Color(1.0, 0.25, 0.18), 0.7, 2.4)
			_exhibit("numbered_door", spot * Vector3(0, 1.1, 0.08), (spot.basis * Vector3(1.1, 2.2, 0.14)).abs())
		hall.claim("back", z, 1.25, Vector2(1.2, 2.5))


## Tel kafesin arkasında sahiplerini bekleyen bavullar.
func _part_luggage_cage(o: Dictionary) -> void:
	var z := float(o["z"])
	var long := float(o["length"])
	var x := hall.deep() - 1.7
	var wire := _paint(Color(0.34, 0.36, 0.37))
	for i in int(long / 0.16) + 1:
		box.box("cagewire", wire, hall.at(x, 1.2, z - long * 0.5 + i * 0.16), Vector3(0.014, 2.4, 0.014), false)
	for y in [0.04, 0.8, 1.6, 2.4]:
		box.box("cagewire", wire, hall.at(x, y, z), Vector3(0.05, 0.05, long), false)
	for side in [-1, 1]:
		for i in 11:
			box.box("cagewire", wire, hall.at(x + 0.08 + i * 0.16, 1.2, z + side * long * 0.5), Vector3(0.014, 2.4, 0.014), false)
		box.box("cagewire", wire, hall.at(x + 0.85, 2.4, z + side * long * 0.5), Vector3(1.7, 0.05, 0.05), false)
	_block(hall.at(x + 0.85, 1.2, z), Vector3(1.76, 2.4, long))
	var rng := RandomNumberGenerator.new()
	rng.seed = 19
	var kinds := ["bavul_kahve", "bavul_yesil", "bavul_kucuk", "denk", "bavul_kahve"]
	for row in 3:
		for i in int((long - 0.6) / 0.62):
			var kind: String = kinds[rng.randi() % kinds.size()]
			var deep := hall.deep() - 0.35 - 0.42 * row
			hall.kit.place(kind, hall.at(deep, 0.0, z - long * 0.5 + 0.5 + i * 0.62), PI * 0.5 + rng.randf_range(-0.2, 0.2))
			if row < 2 and rng.randf() < 0.75:
				hall.kit.place("bavul_kucuk", hall.at(deep, 0.5, z - long * 0.5 + 0.5 + i * 0.62), PI * 0.5 + rng.randf_range(-0.3, 0.3))
	hall.claim("back", z, 1.2, Vector2(long + 0.1, 2.5))
	_exhibit("luggage_cage", hall.at(x + 0.85, 1.2, z), Vector3(1.8, 2.4, long))


## Kürsüye dönük sıra sıra demir iskemle. Dolu olanları insanlar doldurur.
func _part_chair_rows(o: Dictionary) -> void:
	var metal := _paint(Color(0.32, 0.36, 0.38))
	for z in o["z"]:
		for x in o["x"]:
			var foot := hall.at(x, 0, z)
			box.box("chairs", metal, foot + Vector3(0, 0.44, 0), Vector3(0.44, 0.04, 0.42), false)
			box.box("chairs", metal, foot + Vector3(0, 0.76, 0.2), Vector3(0.44, 0.36, 0.03), false)
			for side in [-1, 1]:
				box.box("chairs", _paint(IRON), foot + Vector3(side * 0.19, 0.22, -0.17), Vector3(0.03, 0.44, 0.03), false)
				box.box("chairs", _paint(IRON), foot + Vector3(side * 0.19, 0.42, 0.19), Vector3(0.03, 0.84, 0.03), false)
			hall.seats.append(Transform3D(Basis(Vector3.UP, PI), foot + Vector3(0, 0.47, 0.0)))
		var first := float(o["x"][0])
		var last := float(o["x"].back())
		_block(hall.at((first + last) * 0.5, 0.45, z), Vector3(last - first + 0.46, 0.9, 0.46))


## Boş kürsü ve iki hoparlör.
func _part_lectern(o: Dictionary) -> void:
	var foot := hall.at(float(o["x"]), 0, float(o["z"]))
	box.box("lectern", _paint(Color(0.24, 0.25, 0.26)), foot + Vector3(0, 0.08, 0), Vector3(2.4, 0.16, 1.2))
	box.box("lectern", _paint(WOOD.darkened(0.3)), foot + Vector3(0, 0.72, 0.1), Vector3(0.7, 1.14, 0.46))
	box.box("lectern", _paint(WOOD), foot + Vector3(0, 1.32, 0.12), Vector3(0.8, 0.05, 0.56), false, Vector3(-0.25, 0, 0))
	box.box("lectern", _paint(IRON), foot + Vector3(0, 1.5, 0.2), Vector3(0.02, 0.32, 0.02), false)
	_ball("lectern", IRON, foot + Vector3(0, 1.68, 0.2), Vector3(0.07, 0.1, 0.07))
	_exhibit("lectern", foot + Vector3(0, 0.95, 0.1), Vector3(0.9, 1.5, 0.7))


## Akrebi ve yelkovanı olmayan saat.
func _part_dead_clock(o: Dictionary) -> void:
	var wall := str(o["wall"])
	hall.claim(wall, float(o["at"]), float(o["y"]), Vector2(1.3, 1.3))
	var spot := hall.on_wall(wall, float(o["at"]), float(o["y"]), 0.03)
	_dial(spot, 0.55, 0.0, false)
	_exhibit("dead_clock", spot.origin, (spot.basis * Vector3(1.2, 1.2, 0.14)).abs())
