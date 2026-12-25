class_name DKStationHall
extends RefCounted
## Gar binasının içi: gişe, büfe, tarife panosu, sıralar, soba, afişler ve içerideki insanların yerleri.
## Yalnızca data/station_life.json içinde "hall" alanı olan garlarda kurulur. Kendi görünürlük katmanı vardır,
## salon lambaları dışarıyı aydınlatmaz.

const LAYER := 4
const WALL := 0.12
const TILE := 1.0
const DOOR := Vector2(1.7, 2.5)            ## kapı boşluğunun eni ve boyu

var space: AABB                            ## yürünebilen iç hacim
var seats: Array[Transform3D] = []         ## sıradaki kalça noktaları
var queue: Array[Vector3] = []             ## gişe kuyruğu, ilki en önde
var clerk: Vector3
var buffet: Vector3
var buffet_front: Vector3
var paths: Array = []                      ## gezinenlerin yolları
var guard: Transform3D

var _root: Node3D
var _box: DKGreybox
var _config: Dictionary


## front: ön duvarın dış yüzü (x). windows: ön duvardaki pencere boşlukları [z0, z1, y0, y1].
func _init(root: Node3D, config: Dictionary, front: float, depth: float, door_z: float, windows: Array) -> void:
	_root = root
	_config = config
	_box = DKGreybox.new(root, LAYER)
	var floor_y := DKStationBuilder.PLATFORM
	var z0 := float(config["z"][0])
	var z1 := float(config["z"][1])
	var height := float(config["height"])
	var x0 := front + WALL * 2.0
	var x1 := front + depth - WALL
	space = AABB(Vector3(x0, floor_y, z0), Vector3(x1 - x0, height, z1 - z0))
	_shell(door_z, windows)
	_ticket_office(z0 + (z1 - z0) * 0.27)
	_buffet_counter(z0 + (z1 - z0) * 0.8)
	_timetable(door_z)
	_benches(door_z)
	_stove(Vector3(x0 + 0.75, floor_y, z1 - 0.8))
	_pictures(door_z)
	_lamps()
	guard = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x0 + 0.5, floor_y, door_z - 1.7))
	var lane := x0 + 1.25
	paths.append([Vector3(lane, floor_y, z0 + 1.2), Vector3(lane + 0.3, floor_y, z1 - 2.2)])
	paths.append([Vector3(x1 - 2.6, floor_y, z1 - 3.0), Vector3(x1 - 2.4, floor_y, z0 + 5.6)])
	paths.append([Vector3(lane + 0.6, floor_y, door_z + 1.0), Vector3(x1 - 2.5, floor_y, door_z + 0.6)])
	_box.finish()


func contains(at: Vector3) -> bool:
	# Oturanların kök noktası zeminin altında kalabilir
	return space.grow(0.3).has_point(at) or space.has_point(at + Vector3(0, 0.6, 0))


func _paint(color: Color) -> StandardMaterial3D:
	return DKGreybox.paint(color)


func _shell(door_z: float, windows: Array) -> void:
	var a := space.position
	var b := space.end
	var wall := Color(str(_config["wall"]))
	var length := b.z - a.z
	var center := space.get_center()
	# Karo zemin: iki tonlu şeritler, her parça yakınındaki lambadan ışık alsın diye bölünür
	var rows := ceili(length / TILE)
	for i in rows:
		var z := a.z + length * (i + 0.5) / rows
		_box.box("floor%d" % (i / 4), _paint(Color(0.5, 0.46, 0.38)), Vector3(center.x, a.y - 0.1, z), Vector3(space.size.x, 0.2, length / rows))
		for j in floori(space.size.x / TILE / 2.0):
			_box.box("floor%d" % (i / 4), _paint(Color(0.3, 0.27, 0.25)), Vector3(a.x + TILE * (j * 2 + 0.5 + i % 2), a.y + 0.002, z), Vector3(TILE, 0.006, length / rows), false)
	# Eşik: peronla salon arası
	_box.box("sill", _paint(Color(0.38, 0.36, 0.33)), Vector3((DKStationBuilder.BACK + a.x) * 0.5, a.y - 0.1, door_z), Vector3(a.x - DKStationBuilder.BACK, 0.2, 2.8))
	var openings: Array = windows.duplicate()
	openings.append([door_z - DOOR.x * 0.5, door_z + DOOR.x * 0.5, a.y, a.y + DOOR.y])
	openings.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	_box.wall_along_z("front", _paint(wall), a.x - WALL * 0.5, WALL, Vector2(a.z, b.z), Vector2(a.y, b.y), openings)
	_box.wall_along_z("back", _paint(wall), b.x + WALL * 0.5, WALL, Vector2(a.z, b.z), Vector2(a.y, b.y))
	for z in [a.z - WALL * 0.5, b.z + WALL * 0.5]:
		_box.wall_along_x("side%d" % int(z), _paint(wall), z, WALL, Vector2(a.x, b.x), Vector2(a.y, b.y))
	var panel := _paint(wall.darkened(0.42))
	_box.box("panel", panel, Vector3(b.x - 0.02, a.y + 0.6, center.z), Vector3(0.05, 1.2, length), false)
	for z in [a.z + 0.02, b.z - 0.02]:
		_box.box("panel", panel, Vector3(center.x, a.y + 0.6, z), Vector3(space.size.x, 1.2, 0.05), false)
	var trim := _paint(Color(0.28, 0.2, 0.13))
	_box.box("trim", trim, Vector3(b.x - 0.04, a.y + 1.22, center.z), Vector3(0.07, 0.06, length), false)
	for side in [-1, 1]:
		_box.box("trim", trim, Vector3(a.x + 0.02, a.y + DOOR.y * 0.5, door_z + side * (DOOR.x * 0.5 + 0.06)), Vector3(0.12, DOOR.y, 0.12), false)
	_box.box("trim", trim, Vector3(a.x + 0.02, a.y + DOOR.y + 0.06, door_z), Vector3(0.12, 0.12, DOOR.x + 0.24), false)
	# İki kanat içeri açık durur
	for side in [-1, 1]:
		_box.box("leaf", _paint(DKStationBuilder.WOOD), Vector3(a.x + 0.43, a.y + 1.22, door_z + side * (DOOR.x * 0.5 + 0.1)), Vector3(0.82, 2.4, 0.06), false)
	_box.box("ceiling", _paint(wall.lightened(0.2)), Vector3(center.x, b.y + 0.05, center.z), Vector3(space.size.x, 0.1, length), false)
	for i in range(1, 4):
		_box.box("beam%d" % i, trim, Vector3(center.x, b.y - 0.09, a.z + length * i / 4.0), Vector3(space.size.x, 0.18, 0.22), false)


## Camlı gişe: arkasında memur oturur, önünde kuyruk vardır.
func _ticket_office(z: float) -> void:
	var back := space.end.x
	var y := space.position.y
	var wood := _paint(Color(0.34, 0.23, 0.14))
	var x := back - 1.5
	_box.box("office", wood, Vector3(x, y + 0.55, z), Vector3(0.5, 1.1, 3.4))
	_box.box("office", _paint(Color(0.46, 0.34, 0.22)), Vector3(x - 0.05, y + 1.12, z), Vector3(0.66, 0.05, 3.5), false)
	for side in [-1, 1]:
		_box.box("office", wood, Vector3(x + 0.75, y + 1.2, z + side * 1.7), Vector3(1.5, 2.4, 0.08))
	for dz in [-1.7, -0.62, 0.62, 1.7]:
		_box.box("office", wood, Vector3(x, y + 1.75, z + dz), Vector3(0.08, 1.3, 0.08), false)
	_box.box("office", wood, Vector3(x, y + 2.42, z), Vector3(0.14, 0.4, 3.5), false)
	_box.box("officeglass", DKGreybox.glow(Color(0.62, 0.72, 0.74, 0.14)), Vector3(x, y + 1.85, z), Vector3(0.02, 0.75, 3.3), false)
	_box.box("office", _paint(Color(0.82, 0.8, 0.72)), Vector3(x + 0.1, y + 1.16, z - 0.3), Vector3(0.22, 0.05, 0.3), false)
	_text(str(_config["ticket_sign"]), Vector3(x - 0.08, y + 2.42, z), 0.018, Color(0.92, 0.8, 0.46), -PI * 0.5)
	clerk = Vector3(x + 0.7, y, z)
	for i in 5:
		queue.append(Vector3(x - 0.75 - i * 0.75, y, z + 0.1 * (i % 2)))


func _buffet_counter(z: float) -> void:
	var y := space.position.y
	var x := space.end.x - 1.35
	var wood := _paint(Color(0.38, 0.26, 0.16))
	var brass := _paint(Color(0.66, 0.5, 0.22))
	_box.box("buffet", wood, Vector3(x, y + 0.5, z), Vector3(0.6, 1.0, 2.8))
	_box.box("buffet", _paint(Color(0.72, 0.7, 0.64)), Vector3(x, y + 1.02, z), Vector3(0.7, 0.05, 2.9), false)
	_box.box("buffet", brass, Vector3(x, y + 1.27, z - 0.9), Vector3(0.3, 0.44, 0.3), false)
	_box.box("buffet", brass, Vector3(x, y + 1.55, z - 0.9), Vector3(0.16, 0.14, 0.16), false)
	for i in 7:
		_box.box("glasses", _paint(Color(0.62, 0.38, 0.18)), Vector3(x - 0.18, y + 1.1, z - 0.45 + i * 0.13), Vector3(0.06, 0.1, 0.06), false)
	for i in 6:
		_box.box("buns", _paint(Color(0.7, 0.47, 0.22)), Vector3(x + 0.05 + 0.13 * (i % 2), y + 1.08, z + 0.65 + (i / 2) * 0.19), Vector3(0.13, 0.08, 0.13), false)
	# Arkadaki raf
	for level in [1.35, 1.85]:
		_box.box("shelf", wood, Vector3(space.end.x - 0.18, y + level, z), Vector3(0.3, 0.05, 2.6), false)
		for i in 9:
			var tin: Color = [Color(0.55, 0.2, 0.17), Color(0.24, 0.36, 0.42), Color(0.72, 0.66, 0.5), Color(0.33, 0.4, 0.26)][(i + int(level * 2)) % 4]
			_box.box("tins", _paint(tin), Vector3(space.end.x - 0.17, y + level + 0.12, z - 1.1 + i * 0.27), Vector3(0.13, 0.19, 0.13), false)
	_text("BÜFE", Vector3(space.end.x - 0.03, y + 2.4, z), 0.024, Color(0.92, 0.8, 0.46), -PI * 0.5)
	buffet = Vector3(space.end.x - 0.68, y, z + 0.1)
	buffet_front = Vector3(x - 0.75, y, z - 0.3)


## Kalkış panosu. Bizim sefer hep zamanındadır, ötekilerin durumu veriden gelir.
func _timetable(door_z: float) -> void:
	var x := space.end.x - 0.05
	var at := Vector3(x, space.position.y + minf(2.35, space.size.y - 0.82), door_z)
	_box.box("board", _paint(Color(0.28, 0.2, 0.13)), at, Vector3(0.08, 1.5, 3.5), false)
	_box.box("board", _paint(Color(0.08, 0.09, 0.09)), at - Vector3(0.03, 0, 0), Vector3(0.06, 1.36, 3.36), false)
	var lines: Array = _config["timetable"]
	for i in lines.size():
		var label := _text(str(lines[i]), at + Vector3(-0.07, 0.5 - i * 0.25, -1.55), 0.0115, Color(0.95, 0.78, 0.36) if i == 0 else Color(0.86, 0.85, 0.78), -PI * 0.5)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT


func _benches(door_z: float) -> void:
	var y := space.position.y
	var wood := _paint(Color(0.45, 0.31, 0.18))
	var iron := _paint(DKStationBuilder.DARK)
	var middle := space.get_center().x - 0.5
	for z in [door_z - 3.6, door_z + 3.4]:
		if z - 1.3 < space.position.z or z + 1.3 > space.end.z:
			continue
		_box.box("bench", wood, Vector3(middle, y + 0.8, z), Vector3(0.06, 0.6, 2.5))
		for side in [-1, 1]:
			var x: float = middle + side * 0.28
			_box.box("bench", wood, Vector3(x, y + 0.44, z), Vector3(0.46, 0.06, 2.5))
			for dz in [-1.1, 1.1]:
				_box.box("bench", iron, Vector3(x, y + 0.21, z + dz), Vector3(0.4, 0.42, 0.07), false)
			for dz in [-0.75, 0.05, 0.8]:
				seats.append(Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3(x + side * 0.02, y + 0.47, z + dz)))


func _stove(at: Vector3) -> void:
	var iron := _paint(Color(0.16, 0.15, 0.16))
	_box.box("stove", iron, at + Vector3(0, 0.62, 0), Vector3(0.56, 1.0, 0.5))
	_box.box("stove", iron, at + Vector3(0, 0.08, 0), Vector3(0.64, 0.14, 0.58), false)
	_box.box("stove", iron, at + Vector3(0, 1.15, 0), Vector3(0.64, 0.07, 0.58), false)
	_box.box("stove", iron, at + Vector3(0, (space.size.y + 1.15) * 0.5, 0), Vector3(0.15, space.size.y - 1.15, 0.15), false)
	_box.box("ember", DKGreybox.glow(Color(1.0, 0.45, 0.14)), at + Vector3(0.29, 0.55, 0), Vector3(0.02, 0.2, 0.26), false)
	for i in 5:
		_box.box("logs", _paint(Color(0.4, 0.28, 0.17)), at + Vector3(0.62 + 0.13 * (i % 3), 0.07 + 0.12 * (i / 3), 0.1), Vector3(0.11, 0.11, 0.44), false)
	_light(at + Vector3(0.6, 0.8, -0.3), Color(1.0, 0.5, 0.2), 0.8, 3.0)


func _pictures(door_z: float) -> void:
	var y := space.position.y + 1.95
	var ids: Array = _config["pictures"]
	var back := space.end.x - 0.03
	var spots: Array = []
	for side in [[space.position.z + 0.03, 0.0], [space.end.z - 0.03, PI]]:
		for share in [0.25, 0.5, 0.75]:
			spots.append([Vector3(space.position.x + space.size.x * share, y, side[0]), side[1]])
	for dz in [-2.7, 2.7]:
		spots.append([Vector3(back, y + 0.15, door_z + dz), -PI * 0.5])
	for i in mini(spots.size(), ids.size()):
		DKPoster.hang(_root, ids[i], spots[i][0], spots[i][1], 1.0 if DKPoster.PAINTINGS.has(ids[i]) and ids[i] != "baskan" else 0.72, LAYER)


func _lamps() -> void:
	var count := maxi(2, roundi(space.size.z / 5.0))
	var drop := minf(1.4, space.size.y - 2.7)
	for i in count:
		var at := Vector3(space.get_center().x, space.end.y - drop, space.position.z + space.size.z * (i + 0.5) / count)
		_box.box("cord", _paint(DKStationBuilder.DARK), at + Vector3(0, drop * 0.5, 0), Vector3(0.04, drop, 0.04), false)
		_box.box("shade", _paint(Color(0.2, 0.3, 0.26)), at + Vector3(0, 0.03, 0), Vector3(0.5, 0.1, 0.5), false)
		_box.box("bulb", DKGreybox.glow(Color(1.0, 0.86, 0.6)), at - Vector3(0, 0.05, 0), Vector3(0.24, 0.08, 0.24), false)
		_light(at - Vector3(0, 0.25, 0), Color(1.0, 0.8, 0.54), 1.25, 6.5)


func _light(at: Vector3, color: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.position = at
	light.light_cull_mask = LAYER
	_root.add_child(light)


func _text(text: String, at: Vector3, pixel: float, color: Color, yaw: float) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = DKStationBuilder.FONT
	label.font_size = 16
	label.outline_size = 0
	label.pixel_size = pixel
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	label.modulate = color
	label.position = at
	label.rotation.y = yaw
	label.layers = LAYER
	_root.add_child(label)
	return label
