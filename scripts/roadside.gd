class_name DKRoadside
extends RefCounted
## Hat boyunda gelip geçen küçük sahneler: geçit, gölet, ray onaranlar, kamp ateşi, terk edilmiş ev, geyikler...
## Hattın tamamı baştan planlanır (plan): araları eşit değildir, aynı tür data/roadside.json'daki "every" kilometreden
## önce yine gelmez, gelince de değişik hâliyle gelir. İnsanlar ve sözleri gün gün değişir.
## Yeni sahne: roadside.json "kinds" ve "biomes" içine ad, buraya _side_<ad>(side, variant).

const DATA := "res://data/roadside.json"
const LENGTH := DKLineScenery.LENGTH
const DARK := DKLineScenery.DARK
const WOOD := DKLineScenery.WOOD
const SNOW := DKLineScenery.SNOW
const ROCK := DKLineScenery.ROCK
const WARM := DKLineScenery.WARM
const RUST := Color(0.34, 0.2, 0.15)

static var _words := {}

var box: DKGreybox
var kit: DKStationKit
var _line: DKLineScenery
var _rng := RandomNumberGenerator.new()        ## yerin kendisi: hep aynı
var _today := RandomNumberGenerator.new()      ## insanlar: gün gün değişir


static func words() -> Dictionary:
	if _words.is_empty():
		_words = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	return _words


## Bütün hattın planı: parça numarası -> {"kind", "variant", "side"}. biome_at(parça) bölgeyi, free_at(parça) yerin boş olduğunu söyler.
static func plan(count: int, km_per_chunk: float, biome_at: Callable, free_at: Callable) -> Dictionary:
	var config := words()
	var kinds: Dictionary = config["kinds"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7611964
	var out := {}
	var last := {}
	var turn := {}
	var before := ""
	var index := 2
	while index < count:
		if not free_at.call(index):
			index += 1
			continue
		var bag: Array = []
		for kind in config["biomes"][biome_at.call(index)]:
			if kind != before and (index - int(last.get(kind, -9999))) * km_per_chunk >= float(kinds[kind]["every"]):
				for i in int(kinds[kind]["weight"]):
					bag.append(kind)
		if bag.is_empty():
			index += 1
			continue
		var kind: String = bag[rng.randi() % bag.size()]
		var variants := int(kinds[kind]["variants"])
		if not turn.has(kind):
			turn[kind] = rng.randi() % variants
		out[index] = {"kind": kind, "variant": turn[kind], "side": 1.0 if rng.randf() < 0.62 else -1.0}
		turn[kind] = (int(turn[kind]) + 1) % variants
		last[kind] = index
		before = kind
		index += int(config["gaps"][rng.randi() % config["gaps"].size()])
	return out


## Sahnenin durduğu yerde ağaç bitmez.
static func covers(spot: Dictionary, x: float, z: float) -> bool:
	match spot["kind"]:
		"drift", "birches", "rocks", "shrine", "deer", "stumps", "crows", "chimney":
			return false
		"crossing", "culvert":
			return absf(z - 25.0) < 8.0 and absf(x) < 50.0
	return x * float(spot["side"]) > 0.0 and absf(x) < 34.0


func _init(line: DKLineScenery, spot: Dictionary, index: int, day: int) -> void:
	_line = line
	box = line.box
	kit = line.kit
	_rng.seed = hash([1977, index])
	_today.seed = hash([index, day])
	call("_side_" + str(spot["kind"]), float(spot["side"]), int(spot["variant"]))


func _paint(color: Color) -> StandardMaterial3D:
	return DKGreybox.paint(color)


func _at(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, DKLineScenery.GROUND + y, z)


func _person(role: String, at: Vector3, yaw: float, mode := "idle", changes := {}) -> DKFigure:
	var look := DKFigure.role_look(role, _today)
	look.merge(changes, true)
	var figure := DKFigure.create(look, mode)
	figure.position = at
	figure.rotation.y = yaw
	figure.add_to_group("roadside")
	_line.root.add_child(figure)
	var lines: Array = words()["lines"].get(role, words()["lines"]["citizen"]).duplicate()
	for i in _today.randi() % lines.size():
		lines.append(lines.pop_front())
	_line.talk_with(figure, role, lines)
	return figure


func _someone() -> String:
	return ["elder", "mother", "hunter", "citizen", "student"][_today.randi() % 5]


## Yanan ateş: odunlar, köz ve ışık.
func _fire(at: Vector3) -> void:
	for i in 4:
		box.box("fire", _paint(WOOD.darkened(0.3)), at + Vector3(0, 0.14, 0), Vector3(0.12, 0.12, 0.9), false, Vector3(0.25, i * 0.8, 0))
	box.box("flame", DKGreybox.glow(Color(1.0, 0.52, 0.16)), at + Vector3(0, 0.36, 0), Vector3(0.22, 0.5, 0.22), false, Vector3(0.1, 0.7, 0.1))
	box.box("flame", DKGreybox.glow(Color(1.0, 0.78, 0.36)), at + Vector3(0.05, 0.28, 0.06), Vector3(0.14, 0.34, 0.14), false, Vector3(0, 0.2, 0.2))
	kit.halo(at + Vector3(0, 0.5, 0), Color(1.0, 0.55, 0.2), 4.2, 0.7)
	_line._light(at + Vector3(0, 0.9, 0), Color(1.0, 0.6, 0.28), 2.4, 10.0)


## Karda ezilmiş yol, hatta dik ya da eğik.
func _track(from: Vector2, to: Vector2, width := 2.4) -> void:
	var way := to - from
	var yaw := atan2(way.x, way.y)
	var middle := (from + to) * 0.5
	box.box("track", _paint(Color(0.46, 0.5, 0.57)), _at(middle.x, 0.012, middle.y), Vector3(width, 0.024, way.length()), false, Vector3(0, yaw, 0))
	for side in [-0.3, 0.3]:
		var off: Vector2 = Vector2(way.y, -way.x).normalized() * width * side
		box.box("track", _paint(Color(0.37, 0.39, 0.44)), _at(middle.x + off.x, 0.028, middle.y + off.y), Vector3(0.3, 0.012, way.length()), false, Vector3(0, yaw, 0))


# --- Bozkır ve ortak ---

## Kar siperi. 0: düz sıra, 1: yarısı devrilmiş, 2: iki sıra.
func _side_fence(side: float, variant: int) -> void:
	for row in 2 if variant == 2 else 1:
		for i in 9:
			if variant == 1 and i in [3, 4, 7]:
				box.box("snowfence", _paint(WOOD), _at(side * (13.6 + _rng.randf()), 0.12, -4.0 - i * 4.8), Vector3(1.6, 0.08, 4.0), false, Vector3(0.05, _rng.randf_range(-0.4, 0.4), 0.08))
				continue
			var x := side * (13.0 + row * 7.0 + sin(i * 0.7) * 0.8)
			var z := -4.0 - i * 4.8
			for y in 4:
				box.box("snowfence", _paint(WOOD.lightened(0.08 * (y % 2))), _at(x + _rng.randf() * 0.3, 0.45 + y * 0.42, z), Vector3(0.05, 0.2, 4.3), false, Vector3(0, 0, side * 0.2))
			box.box("snowfence", _paint(WOOD), _at(x + side * 0.3, 0.9, z), Vector3(0.1, 2.0, 0.1), false, Vector3(0, 0, side * 0.35))
	kit.place("kar_yigini", _at(side * 15.4, 0, -14 - variant * 9.0), 0.4, Vector3(2.4, 0.9, 5.0))


func _haystack(at: Vector3, size: float) -> void:
	for cone in [[0.35, 1.7, 2.6, 1.3, Color(0.46, 0.39, 0.24)], [0.1, 1.1, 1.2, 2.3, SNOW]]:
		var stack := CylinderMesh.new()
		stack.top_radius = float(cone[0]) * size
		stack.bottom_radius = float(cone[1]) * size
		stack.height = float(cone[2]) * size
		stack.radial_segments = 9
		stack.rings = 1
		box.add_mesh("hay", _paint(cone[4]), stack, Transform3D(Basis(), at + Vector3(0, float(cone[3]) * size, 0)))
	box.box("hay", _paint(WOOD), at + Vector3(0, 1.8 * size, 0), Vector3(0.08, 3.6 * size, 0.08), false)


func _side_hay(side: float, variant: int) -> void:
	for i in _rng.randi_range(3, 7):
		_haystack(_at(side * _rng.randf_range(15, 40), 0, -_rng.randf_range(4, 46)), _rng.randf_range(0.7, 1.2))
	if variant == 1:
		kit.place("at", _at(side * 11.5, 0, -22), _rng.randf() * TAU)
		kit.place("kizak", _at(side * 12.6, 0, -25.5), _rng.randf_range(-0.4, 0.4))
		_person("mother", _at(side * 13.4, 0, -21), -side * 1.2)


## Hemzemin geçit. 0: kamyon ve şoförü, 1: bomboş, 2: at kızağı, 3: iki kamyonluk kuyruk, 4: yaya kalabalığı, 5: traktör, 6: bekçi kulübesi.
func _side_crossing(side: float, variant: int) -> void:
	var z := -25.0
	var lean := [0.0, 0.16, -0.12, 0.05, 0.2, -0.2, 0.0][variant] as float
	box.box("road", _paint(Color(0.4, 0.42, 0.46)), _at(0, 0.015, z), Vector3(90, 0.03, 4.6), false, Vector3(0, lean, 0))
	box.box("road", _paint(WOOD), _at(0, 0.1, z), Vector3(1.36, 0.1, 4.4), false)
	for way in [-1.0, 1.0]:
		var x: float = way * 4.6
		if variant != 1:      # boş yolun bariyeri yoktur, yalnızca levhası
			box.box("gate", _paint(DARK), _at(x, 0.6, z - way * 2.9), Vector3(0.24, 1.2, 0.24), false)
			for i in 9:
				box.box("gate", _paint(Color(0.72, 0.7, 0.64) if i % 2 == 0 else Color(0.55, 0.13, 0.11)), _at(x, 1.05, z - way * 2.9 + way * (0.4 + i * 0.6)), Vector3(0.09, 0.12, 0.6), false)
		box.box("gate", _paint(DARK), _at(x + way * 0.6, 1.4, z + way * 3.4), Vector3(0.09, 2.8, 0.09), false, Vector3(0, 0, 0.12 if variant == 1 else 0.0))
		for turn in [-1, 1]:
			box.box("gate", _paint(Color(0.8, 0.78, 0.72)), _at(x + way * 0.6, 2.6, z + way * 3.4), Vector3(0.06, 0.16, 1.2), false, Vector3(turn * 0.6, 0, 0))
		if variant != 1:
			var lamp := _at(x + way * 0.6, 2.0, z + way * 3.4)
			box.box("redlamp", DKDaylight.lamp(Color(1.0, 0.24, 0.15)), lamp, Vector3(0.2, 0.2, 0.2), false)
			kit.halo(lamp, Color(1.0, 0.24, 0.15), 2.2, 0.6)
	match variant:
		0:
			_truck(side, 11.0, z)
			_person("driver", _at(side * 7.0, 0, z + 2.0), -side * PI * 0.5, "lean")
		2:
			kit.place("at", _at(side * 8.6, 0, z), side * PI * 0.5)
			kit.place("kizak", _at(side * 12.4, 0, z), side * PI * 0.5)
			_person("elder", _at(side * 8.4, 0, z + 1.3), -side * PI * 0.5)
		3:
			_truck(side, 11.0, z)
			_truck(side, 20.5 + _rng.randf() * 2.0, z)
			_person("driver", _at(side * 15.6, 0, z + 2.2), side * 0.4)
			_person("worker", _at(side * 15.9, 0, z + 3.4), side * 2.7)
		4:
			for i in _today.randi_range(3, 6):
				_person(_someone() if i > 0 else "child", _at(side * _today.randf_range(6.6, 10.5), 0, z + _today.randf_range(-2.2, 2.2)), -side * PI * 0.5 + _today.randf_range(-0.5, 0.5))
		5:
			_tractor(_at(side * 9.6, 0, z), side * PI * 0.5)
		6:
			kit.place("kulube", _at(-side * 7.6, 0, z + 5.4), side * PI * 0.5)
			_person("railwayman", _at(-side * 5.6, 0, z + 5.2), side * PI * 0.5, "salute")


func _truck(side: float, x: float, z: float) -> void:
	kit.place("kamyon", _at(side * x, 0, z - side * 1.1), side * PI * 0.5)
	for dz in [-0.7, 0.7]:
		var beam := _at(side * (x - 3.6), 1.05, z - side * 1.1 + dz)
		box.box("beam", DKDaylight.lamp(Color(1.0, 0.92, 0.7)), beam, Vector3(0.08, 0.2, 0.2), false)
		kit.halo(beam, Color(1.0, 0.86, 0.6), 2.4, 0.6)


## Yüzü +Z'ye bakan paletli eski traktör.
func _tractor(at: Vector3, yaw: float) -> void:
	var turn := Basis(Vector3.UP, yaw)
	var red := Color(0.42, 0.2, 0.15)
	for part in [[Vector3(0, 1.05, 0.7), Vector3(0.8, 0.7, 1.7), red], [Vector3(0, 1.6, -0.75), Vector3(1.4, 1.5, 1.2), red.lightened(0.05)], [Vector3(0, 2.4, -0.75), Vector3(1.6, 0.12, 1.4), SNOW],
			[Vector3(0.2, 1.8, 1.1), Vector3(0.12, 0.9, 0.12), DARK], [Vector3(-0.85, 0.5, 0), Vector3(0.4, 0.9, 3.0), DARK], [Vector3(0.85, 0.5, 0), Vector3(0.4, 0.9, 3.0), DARK],
			[Vector3(0, 1.8, -0.12), Vector3(1.1, 0.6, 0.06), Color(0.3, 0.36, 0.4)], [Vector3(0, 1.05, 1.57), Vector3(0.6, 0.5, 0.05), DARK]]:
		box.box("tractor", _paint(part[2]), at + turn * (part[0] as Vector3), part[1], false, Vector3(0, yaw, 0))


func _side_tractor(side: float, variant: int) -> void:
	_tractor(_at(side * (10.0 + variant * 4.0), -0.05, -22), [0.6, 2.4, -1.2][variant])
	match variant:
		0:
			_person("driver", _at(side * 8.6, 0, -19.6), -side * 1.4)
		1:      # karda kalmış, römorku devrilmiş
			kit.place("kar_yigini", _at(side * 13.0, -0.1, -23), 0.4, Vector3(2.0, 0.8, 2.0))
			box.box("tractor", _paint(WOOD), _at(side * 17.0, 0.7, -26), Vector3(2.0, 0.9, 3.6), false, Vector3(0.1, 0.6, 1.1))
		2:
			_haystack(_at(side * 21, 0, -27), 0.9)


func _side_sleepers(side: float, variant: int) -> void:
	for stack in _rng.randi_range(2, 4):
		var z := -10.0 - stack * _rng.randf_range(3.4, 5.4)
		for row in _rng.randi_range(2, 5):
			for i in 5:
				var across := row % 2 == 0
				box.box("sleepers", _paint(WOOD.darkened(0.1 * ((row + i) % 3))), _at(side * (6.2 + (0.0 if across else i * 0.44 - 0.88)), 0.13 + row * 0.22, z + (i * 0.44 - 0.88 if across else 0.0)), Vector3(2.3, 0.2, 0.26) if across else Vector3(0.26, 0.2, 2.3), false)
	if variant == 1:
		for i in 5:
			box.box("sleepers", _paint(RUST), _at(side * (8.6 + i * 0.16), 0.08 + 0.1 * (i % 2), -18), Vector3(0.1, 0.12, 12.0), false, Vector3(0, 0.02 * i, 0))


## Gölet. 0: balıkçı, 1: bomboş, 2: kayan çocuklar, 3: iki balıkçı ve çadır, 4: buz kesenler, 5: buzda kalmış kayık.
func _side_pond(side: float, variant: int) -> void:
	var middle := _at(side * _rng.randf_range(22, 29), 0, _rng.randf_range(-30, -20))
	var wide := _rng.randf_range(8.5, 13.0)
	var long := _rng.randf_range(1.1, 1.6)
	for blob in [[0.0, 0.0, 1.0], [0.55, 0.45, 0.62], [-0.4, -0.7, 0.55]]:
		var ice := CylinderMesh.new()
		ice.top_radius = wide * float(blob[2])
		ice.bottom_radius = ice.top_radius
		ice.height = 0.06
		ice.radial_segments = 18
		box.add_mesh("pond", _paint(Color(0.4, 0.5, 0.58)), ice, Transform3D(Basis.from_scale(Vector3(1, 1, long)), middle + Vector3(float(blob[0]) * wide, 0.03 + 0.004 * float(blob[2]), float(blob[1]) * wide * long)))
	for i in 30:
		var turn := _rng.randf_range(0.6, 3.4)
		box.box("reeds", _paint(Color(0.45, 0.38, 0.24)), middle + Vector3(cos(turn) * wide * 1.02, 0.6, sin(turn) * wide * long * 1.02), Vector3(0.05, _rng.randf_range(0.8, 1.6), 0.05), false, Vector3(_rng.randf_range(-0.25, 0.25), 0, _rng.randf_range(-0.25, 0.25)))
	var near := middle + Vector3(-side * wide * 0.45, 0.06, 1.0)
	match variant:
		0:
			_hole(near, side)
			_person("fisher", near + Vector3(side * 0.9, 0, 0.9), -side * PI * 0.5, "guard")
		2:
			for i in 3:
				var kid := _person("child", near + Vector3(side * i * 1.4, 0, i * 1.6), _today.randf() * TAU)
				kid.speed = 1.7
				kid.patrol([near + Vector3(side * 4, 0, -4 + i), near + Vector3(side * 6, 0, 4 + i), near + Vector3(-side, 0, 5 - i), near + Vector3(0, 0, -5 + i)])
		3:
			_hole(near, side)
			_hole(near + Vector3(side * 3.4, 0, 3.0), side)
			_person("fisher", near + Vector3(side * 0.9, 0, 0.9), -side * 0.9, "guard")
			_person("elder", near + Vector3(side * 2.5, 0, 2.4), side * 1.4, "guard", {"tool": "rod"})
			_tent(near + Vector3(side * 5.0, 0, -3.0), 0.5)
		4:
			box.box("hole", _paint(Color(0.06, 0.09, 0.12)), near + Vector3(0, 0.02, 0), Vector3(2.6, 0.02, 3.4), false)
			for i in 6:
				box.box("iceblock", _paint(Color(0.55, 0.68, 0.76)), near + Vector3(-side * (2.4 + 0.75 * (i % 2)), 0.24 + 0.46 * (i / 4), -1.4 + (i % 4) * 0.8), Vector3(0.66, 0.44, 0.7), false, Vector3(0, 0.1 * (i % 3), 0))
			_person("worker", near + Vector3(side * 2.0, 0, 0.6), -side * 1.4, "sweep", {"tool": "pickaxe"})
			kit.place("kizak", near + Vector3(-side * 4.6, -0.06, 1.0), 0.2)
		5:
			var hull := PrismMesh.new()
			hull.size = Vector3(1.5, 0.8, 4.4)
			box.add_mesh("boat", _paint(Color(0.24, 0.33, 0.4)), hull, Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.BACK, PI + 0.2), near + Vector3(side * 2.0, 0.34, 0)))


func _hole(at: Vector3, side: float) -> void:
	box.box("hole", _paint(Color(0.06, 0.09, 0.12)), at + Vector3(0, 0.02, 0), Vector3(0.6, 0.02, 0.6), false)
	kit.place("sandik", at + Vector3(side * 1.3, 0, 0), 0.3)


func _tent(at: Vector3, yaw: float) -> void:
	var tent := PrismMesh.new()
	tent.size = Vector3(2.6, 1.9, 3.0)
	box.add_mesh("tent", _paint(Color(0.38, 0.38, 0.28)), tent, Transform3D(Basis(Vector3.UP, yaw), at + Vector3(0, 0.95, 0)))
	box.box("tent", _paint(DARK), at + Basis(Vector3.UP, yaw) * Vector3(0, 0.55, 1.5), Vector3(0.7, 1.1, 0.05), false, Vector3(0, yaw, 0))


func _side_birches(side: float, variant: int) -> void:
	var middle := Vector2(side * _rng.randf_range(13, 24), -_rng.randf_range(12, 38))
	for i in _rng.randi_range(5, 13):
		var off := Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(1.0, 9.0)
		var at := middle + off
		if absf(at.x) > 7.5:
			kit.place("hus", _at(at.x, 0, at.y), _rng.randf() * TAU, Vector3.ONE * _rng.randf_range(0.6, 1.4))
	if variant == 1:
		box.box("fallen", _paint(Color(0.62, 0.62, 0.6)), _at(side * 9.0, 0.24, -20), Vector3(0.28, 0.28, 6.4), false, Vector3(0.03, 0.7, 0))
	elif variant == 2:
		for i in 3:
			box.box("fallen", _paint(WOOD), _at(middle.x, 0.6 + i * 0.35, middle.y), Vector3(0.05, 0.1, 5.0), false, Vector3(0.1, 0.8, 0))


## Kör hattaki vagon. 0: tek, 1: iki vagon, 2: içinde oturan evsiz işçiler.
func _side_wagon(side: float, variant: int) -> void:
	for x in [-DKTrainCar.GAUGE, DKTrainCar.GAUGE]:
		box.box("siding", _paint(RUST), _at(side * 9.0 + x, 0.1, -25), Vector3(0.07, 0.14, 44), false)
	kit.place("vagon", _at(side * 9.0, 0.2, -20), 0.0 if side > 0.0 else PI)
	if variant == 1:
		kit.place("vagon", _at(side * 9.0, 0.2, -33.5), 0.0)
	elif variant == 2:
		_fire(_at(side * 6.4, 0, -28.5))
		_person("worker", _at(side * 6.6, 0, -27.2), PI, "warm")
		_person("elder", _at(side * 7.7, 0, -29.0), -side * PI * 0.5, "warm")
	kit.place("kar_yigini", _at(side * 7.4, 0, -12), 1.0, Vector3(1.6, 0.8, 1.6))


func _side_scarecrow(side: float, variant: int) -> void:
	for i in 1 + variant * 2:
		var foot := _at(side * (14.0 + i * 5.0), 0, -18.0 - i * 8.0)
		var tilt := _rng.randf_range(-0.2, 0.2)
		var coat := Color(0.3, 0.26, 0.22).lightened(0.05 * i)
		box.box("scarecrow", _paint(WOOD), foot + Vector3(0, 1.1, 0), Vector3(0.09, 2.2, 0.09), false, Vector3(tilt, 0, 0))
		box.box("scarecrow", _paint(coat), foot + Vector3(0, 1.45, 0), Vector3(0.28, 0.8, 0.5), false)
		box.box("scarecrow", _paint(coat), foot + Vector3(0, 1.72, 0), Vector3(0.14, 0.14, 1.8), false, Vector3(tilt, 0, 0))
		box.box("scarecrow", _paint(Color(0.62, 0.52, 0.34)), foot + Vector3(0, 2.1, 0), Vector3(0.26, 0.32, 0.26), false)
		box.box("scarecrow", _paint(DARK), foot + Vector3(0, 2.3, 0), Vector3(0.44, 0.1, 0.44), false)
	for i in 46:
		box.box("stubble", _paint(Color(0.5, 0.42, 0.26)), _at(side * _rng.randf_range(10, 27), 0.16, -_rng.randf_range(5, 45)), Vector3(0.04, 0.4, 0.04), false, Vector3(0.2, 0, 0.1))


func _side_drift(side: float, _variant: int) -> void:
	for i in _rng.randi_range(3, 7):
		kit.place("kar_yigini", _at(side * _rng.randf_range(4.8, 15.0), -0.1, -_rng.randf_range(3, 47)), _rng.randf() * TAU, Vector3(_rng.randf_range(1.2, 3.4), _rng.randf_range(0.6, 1.6), _rng.randf_range(1.4, 3.8)))


## Hatta koşut giden at kızağı. 0: yolda, 1: durmuş, yükü boşalmış, 2: tek başına bir at.
func _side_sleigh(side: float, variant: int) -> void:
	_track(Vector2(side * 9.5, 0), Vector2(side * 14.0, -LENGTH), 2.0)
	kit.place("at", _at(side * 11.6, 0, -21), 0.1 * side + (PI if variant == 1 else 0.0))
	if variant == 2:
		return
	kit.place("kizak", _at(side * 11.2, 0, -17.2 if variant == 0 else -25.0), 0.1 * side)
	_person(["mother", "logger"][variant], _at(side * 9.9, 0, -20.0), side * (PI - 0.2) if variant == 0 else -side * 1.4)
	if variant == 1:
		for i in 5:
			kit.place("cuval", _at(side * _rng.randf_range(8.0, 10.4), 0, -27.5 - i * 0.8), _rng.randf() * TAU)


## Hat boyunda köy mezarlığı. Mezar taşlarının adı okunmaz.
func _side_cemetery(side: float, variant: int) -> void:
	for i in 26:
		var at := _at(side * _rng.randf_range(11, 27), 0, -_rng.randf_range(10, 40))
		var tall := _rng.randf_range(0.7, 1.4)
		var tilt := Vector3(_rng.randf_range(-0.16, 0.16), _rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.12, 0.12))
		if i % 3 == 0:
			box.box("graves", _paint(ROCK.lightened(0.12)), at + Vector3(0, tall * 0.4, 0), Vector3(0.16, tall * 0.8, 0.6), false, tilt)
		else:
			box.box("graves", _paint(WOOD.lightened(0.08)), at + Vector3(0, tall * 0.5, 0), Vector3(0.09, tall, 0.12), false, tilt)
			box.box("graves", _paint(WOOD.lightened(0.08)), at + Vector3(0, tall * 0.76, 0), Vector3(0.07, 0.1, 0.5), false, tilt)
		box.box("graves", _paint(SNOW), at + Vector3(side * 0.9, 0.08, 0), Vector3(1.6, 0.24, 0.7), false, Vector3(0, tilt.y, 0))
	for i in 9:
		box.box("graves", _paint(DARK), _at(side * 9.6, 0.5, -9.0 - i * 4.0), Vector3(0.06, 1.0, 0.06), false)
		if i < 8 and i != 4:
			box.box("graves", _paint(DARK), _at(side * 9.6, 0.8, -11.0 - i * 4.0), Vector3(0.04, 0.06, 4.0), false)
	if variant == 0:
		_person("mother", _at(side * 15.0, 0, -24), side * PI * 0.5)
	kit.place("hus", _at(side * 20, 0, -23), 0.4, Vector3.ONE * 1.3)


## Kimsenin beklemediği yerde durak. 0: bir öğrenci, 1: boş, 2: kalabalık.
func _side_busstop(side: float, variant: int) -> void:
	_track(Vector2(side * 13.5, 0), Vector2(side * 11.5, -LENGTH), 4.0)
	for part in [[Vector3(9.4, 1.2, 0), Vector3(0.16, 2.4, 4.2)], [Vector3(8.6, 1.2, -2.0), Vector3(1.6, 2.4, 0.14)], [Vector3(8.6, 2.45, 0), Vector3(2.2, 0.14, 4.6)]]:
		box.box("busstop", _paint(Color(0.38, 0.44, 0.42)), _at(side * part[0].x, part[0].y, -25 + part[0].z), part[1], false)
	kit.place("bank", _at(side * 8.9, 0, -25), 0.0 if side > 0.0 else PI)
	box.box("busstop", _paint(DARK), _at(side * 7.4, 1.2, -21.6), Vector3(0.08, 2.4, 0.08), false)
	box.box("busstop", _paint(Color(0.66, 0.62, 0.42)), _at(side * 7.4, 2.3, -21.6), Vector3(0.06, 0.5, 0.7), false)
	if variant == 0:
		_person("student", _at(side * 8.0, 0, -23.4), -side * PI * 0.5)
	elif variant == 2:
		for i in 4:
			_person(_someone(), _at(side * (7.2 + 0.6 * (i % 2)), 0, -27.0 + i * 1.1), -side * PI * 0.5 + _today.randf_range(-0.7, 0.7))


## Çocuklar. 0: kardan adam, 1: kızakla kayanlar, 2: trene el sallayanlar.
func _side_kids(side: float, variant: int) -> void:
	match variant:
		0:
			for ball in [[0.55, 0.45], [0.4, 1.2], [0.27, 1.72]]:
				var snow := SphereMesh.new()
				snow.radius = ball[0]
				snow.height = float(ball[0]) * 2.0
				snow.radial_segments = 10
				snow.rings = 6
				box.add_mesh("snowman", _paint(SNOW.lightened(0.2)), snow, Transform3D(Basis(), _at(side * 8.0, ball[1], -24)))
			box.box("snowman", _paint(Color(0.24, 0.3, 0.42)), _at(side * 8.0, 2.0, -24), Vector3(0.5, 0.12, 0.5), false)
			_person("child", _at(side * 8.9, 0, -23.3), -side * 2.2)
			_person("child", _at(side * 7.4, 0, -25.4), 0.3)
		1:
			kit.place("kar_yigini", _at(side * 15.0, -0.2, -25), 0.0, Vector3(6.0, 2.2, 5.0))
			for i in 2:
				box.box("sled", _paint(WOOD), _at(side * (9.6 + i * 1.6), 0.2, -23.0 - i * 3.0), Vector3(1.0, 0.08, 0.4), false, Vector3(0, 0.3 * i, 0))
				_person("child", _at(side * (9.2 + i * 1.4), 0, -22.2 - i * 3.4), _today.randf() * TAU)
		2:
			for i in _today.randi_range(2, 4):
				_person("child", _at(side * _today.randf_range(5.6, 7.2), 0, -22.0 - i * 1.3), -side * PI * 0.5, "wave")


func _side_pylons(side: float, _variant: int) -> void:
	kit.place("pilon", _at(side * 30.0, 0, -10), 0.0)
	kit.place("pilon", _at(side * 32.0, 0, -48), 0.0)
	for x in [-3.0, 0.0, 3.0]:
		box.box("cable", DKGreybox.glow(Color(0.05, 0.06, 0.08)), _at(side * 31.0 + x, 13.4, -29), Vector3(0.04, 0.04, 38.0), false, Vector3(0, -side * 0.05, 0))


## Ray onaranlar. 0: ateş başında mola, 1: kazma kürek, 2: drezin ve bekleyen ustabaşı.
func _side_gang(side: float, variant: int) -> void:
	for i in 3:
		box.box("gang", _paint(RUST), _at(side * (4.9 + i * 0.2), 0.08, -25), Vector3(0.09, 0.13, 11.0), false)
	box.box("gang", _paint(Color(0.72, 0.6, 0.16)), _at(side * 3.6, 0.9, -8), Vector3(0.05, 0.5, 0.5), false, Vector3(PI * 0.25, 0, 0))
	box.box("gang", _paint(DARK), _at(side * 3.6, 0.45, -8), Vector3(0.05, 0.9, 0.05), false)
	match variant:
		0:
			kit.place("ates_varili", _at(side * 7.4, 0, -24), 0.0)
			kit.halo(_at(side * 7.4, 1.0, -24), Color(1.0, 0.55, 0.2), 3.4, 0.6)
			_line._light(_at(side * 7.4, 1.5, -24), Color(1.0, 0.6, 0.28), 2.0, 9.0)
			for i in 4:
				var turn := i * TAU / 4.0 + 0.4
				_person("worker", _at(side * 7.4 + cos(turn) * 1.1, 0, -24 + sin(turn) * 1.1), atan2(-cos(turn), -sin(turn)), "warm")
		1:
			for i in 3:
				_person("worker", _at(side * (4.4 + 0.5 * (i % 2)), 0, -20.0 - i * 2.6), -side * 1.2 + 0.4 * i, "sweep", {"tool": ["shovel", "pickaxe"][i % 2]})
			_person("railwayman", _at(side * 6.8, 0, -23), -side * PI * 0.5, "guard")
		2:
			for x in [-DKTrainCar.GAUGE, DKTrainCar.GAUGE]:
				box.box("gang", _paint(RUST), _at(side * 8.0 + x, 0.1, -25), Vector3(0.07, 0.14, 20), false)
			box.box("gang", _paint(Color(0.55, 0.42, 0.16)), _at(side * 8.0, 0.7, -25), Vector3(1.7, 0.3, 2.8), false)
			box.box("gang", _paint(DARK), _at(side * 8.0, 1.25, -25), Vector3(0.1, 0.9, 0.1), false)
			box.box("gang", _paint(DARK), _at(side * 8.0, 1.7, -25), Vector3(0.1, 0.1, 1.9), false, Vector3(0.24, 0, 0))
			_person("worker", _at(side * 6.4, 0, -24.4), -side * PI * 0.5, "lean")
			_person("worker", _at(side * 6.5, 0, -26.6), 0.2)


## Kamp ateşi. 0: iki avcı, 1: çadırlı yolcular, 2: sönmüş, kimse yok.
func _side_camp(side: float, variant: int) -> void:
	var at := _at(side * _rng.randf_range(9, 15), 0, -_rng.randf_range(16, 32))
	box.box("camp", _paint(WOOD), at + Vector3(1.5, 0.22, 0.4), Vector3(0.4, 0.4, 2.0), false, Vector3(0, 0.3, 0))
	if variant == 2:
		for i in 4:
			box.box("camp", _paint(Color(0.1, 0.09, 0.09)), at + Vector3(0, 0.08, 0), Vector3(0.12, 0.12, 0.9), false, Vector3(0.1, i * 0.8, 0))
		_tent(at + Vector3(side * 3.0, -0.4, -1.0), 0.9)
		return
	_fire(at)
	if variant == 1:
		_tent(at + Vector3(side * 3.6, 0, -1.2), 0.9)
	_person(["hunter", "citizen"][variant], at + Vector3(0.2, 0, 1.3), PI, "warm")
	_person(["hunter", "mother"][variant], at + Vector3(-side * 1.2, 0, -0.5), side * 1.2, "warm")


## Boş ev. 0: çatısı çökmüş, 1: yalnızca soba ve baca, 2: pencereleri tahtalı.
func _side_ruin(side: float, variant: int) -> void:
	var at := _at(side * _rng.randf_range(15, 24), 0, -_rng.randf_range(16, 34))
	var yaw := _rng.randf_range(-0.6, 0.6)
	var turn := Transform3D(Basis(Vector3.UP, yaw), at)
	if variant == 2:
		kit.place_at("ev", Transform3D(Basis(Vector3.UP, (0.0 if side > 0.0 else PI) + yaw), at))
		_line._house_windows(Transform3D(Basis(Vector3.UP, (0.0 if side > 0.0 else PI) + yaw), at), false)
		return
	var char := Color(0.13, 0.11, 0.1) if variant == 1 else WOOD.darkened(0.15)
	for wall in [[Vector3(0, 0, -3), Vector3(5, 1, 0.24)], [Vector3(0, 0, 3), Vector3(5, 1, 0.24)], [Vector3(-2.5, 0, 0), Vector3(0.24, 1, 6)], [Vector3(2.5, 0, 0), Vector3(0.24, 1, 6)]]:
		var tall := _rng.randf_range(0.5, 1.0) if variant == 1 else _rng.randf_range(1.3, 2.5)
		var size: Vector3 = wall[1]
		size.y = tall
		box.box("ruin", _paint(char), turn * ((wall[0] as Vector3) + Vector3(0, tall * 0.5, 0)), size, false, Vector3(0, yaw, 0))
		box.box("ruin", _paint(SNOW), turn * ((wall[0] as Vector3) + Vector3(0, tall + 0.05, 0)), Vector3(size.x, 0.12, size.z), false, Vector3(0, yaw, 0))
	box.box("ruin", _paint(Color(0.34, 0.25, 0.21)), turn * Vector3(0.6, 2.0, 0.6), Vector3(0.8, 4.0, 0.8), false, Vector3(0, yaw, 0))
	for i in 4:
		box.box("ruin", _paint(char), turn * Vector3(-1.4 + i * 0.9, 1.3, -0.6 + i * 0.4), Vector3(0.18, 0.18, 5.4), false, Vector3(0.36, yaw + 0.2 * i, 0))


## Tarlanın ortasında direkte hoparlör: köyü kalmamış, sesi kalmış.
func _side_speaker(side: float, _variant: int) -> void:
	var foot := _at(side * 7.4, 0, -24)
	box.box("speaker", _paint(WOOD.darkened(0.2)), foot + Vector3(0, 2.8, 0), Vector3(0.18, 5.6, 0.18), false, Vector3(0.03, 0, 0.04))
	for turn in [-1.0, 1.0]:
		var horn := CylinderMesh.new()
		horn.top_radius = 0.1
		horn.bottom_radius = 0.42
		horn.height = 0.7
		horn.radial_segments = 10
		box.add_mesh("speaker", _paint(Color(0.42, 0.44, 0.42)), horn, Transform3D(Basis(Vector3.RIGHT, turn * PI * 0.5), foot + Vector3(0, 5.2, -turn * 0.4)))


## Yol levhası: devletin büyük panosu, karşısında kimse yok.
func _side_billboard(side: float, variant: int) -> void:
	var at := _at(side * 13.0, 3.4, -26)
	var yaw := -side * 1.1
	var turn := Basis(Vector3.UP, yaw)
	for x in [-2.0, 2.0]:
		box.box("billboard", _paint(WOOD.darkened(0.2)), at + turn * Vector3(x, -1.2, -0.12), Vector3(0.2, 4.6, 0.2), false, Vector3(0, yaw, 0))
	var id: String = ["birlik", "kapilar", "baskan"][variant]
	var size := DKPoster.size_of(id, 4.2 if variant < 2 else 3.2)
	box.box("billboard", _paint(WOOD), at + turn * Vector3(0, 0, -0.06), Vector3(size.x + 0.3, size.y + 0.3, 0.1), false, Vector3(0, yaw, 0))
	DKPoster.hang(_line.root, id, at + turn * Vector3(0, 0, 0.02), yaw, size.x, 1)
	box.box("billboard", _paint(SNOW), at + turn * Vector3(0, size.y * 0.5 + 0.2, -0.02), Vector3(size.x + 0.4, 0.14, 0.3), false, Vector3(0, yaw, 0))


## Kargalar: karda siyah noktalar, birkaçı telde.
func _side_crows(side: float, _variant: int) -> void:
	for i in 14:
		var at := _at(side * _rng.randf_range(6, 15), 0.14, -_rng.randf_range(14, 36)) if i < 10 else Vector3(-5.1, DKLineScenery.GROUND + 5.72, -12.0 - i * 1.3)
		var yaw := _rng.randf() * TAU
		var turn := Basis(Vector3.UP, yaw)
		box.box("crows", _paint(Color(0.06, 0.06, 0.07)), at, Vector3(0.13, 0.15, 0.3), false, Vector3(0.2, yaw, 0))
		box.box("crows", _paint(Color(0.06, 0.06, 0.07)), at + turn * Vector3(0, 0.12, 0.15), Vector3(0.09, 0.09, 0.12), false, Vector3(0, yaw, 0))


## Donmuş dere. 0: tahta yaya köprüsü, 1: devrilmiş ağaçtan geçit.
func _side_culvert(_side: float, variant: int) -> void:
	for i in 14:
		var x := -52.0 + i * 8.0
		box.box("brook", _paint(Color(0.36, 0.46, 0.54)), _at(x, 0.02, -26.0 + sin(i * 1.1) * 3.0), Vector3(9.4, 0.04, 3.0), false, Vector3(0, -cos(i * 1.1) * 0.38, 0))
	for edge in [-1.0, 1.0]:
		box.box("brook", _paint(ROCK.lightened(0.15)), _at(edge * 2.2, 0.1, -26), Vector3(0.5, 0.7, 5.4), false)
	var at := _at(13.0, 0, -26.0 + sin(65.0 / 8.0 * 1.1) * 3.0)
	if variant == 0:
		box.box("bridge", _paint(WOOD), at + Vector3(0, 0.5, 0), Vector3(1.2, 0.12, 6.0), false)
		for x in [-0.6, 0.6]:
			box.box("bridge", _paint(WOOD), at + Vector3(x, 1.3, 0), Vector3(0.06, 0.08, 6.0), false)
			for z in [-2.8, 0.0, 2.8]:
				box.box("bridge", _paint(WOOD), at + Vector3(x, 0.7, z), Vector3(0.1, 1.4, 0.1), false)
	else:
		box.box("bridge", _paint(WOOD), at + Vector3(0, 0.4, 0), Vector3(0.5, 0.5, 8.0), false, Vector3(0.03, 0.4, 0))


# --- Tayga ve dağ ---

func _side_logs(side: float, variant: int) -> void:
	for i in _rng.randi_range(1, 3):
		kit.place("tomruk_yigini", _at(side * _rng.randf_range(9.0, 13.0), 0, -9.0 - i * 9.5), _rng.randf_range(-0.2, 0.2) + (PI * 0.5 if variant == 1 and i == 1 else 0.0))


func _side_stumps(side: float, variant: int) -> void:
	for i in _rng.randi_range(10, 24):
		var at := _at(side * _rng.randf_range(7, 28), 0, -_rng.randf_range(2, 48))
		var stump := CylinderMesh.new()
		stump.top_radius = 0.24
		stump.bottom_radius = 0.32
		stump.height = 0.6
		stump.radial_segments = 8
		box.add_mesh("stumps", _paint(Color(0.26, 0.19, 0.13)), stump, Transform3D(Basis(), at + Vector3(0, 0.3, 0)))
		box.box("stumps", _paint(SNOW), at + Vector3(0, 0.62, 0), Vector3(0.36, 0.07, 0.36), false)
	if variant == 1:
		kit.place("cam", _at(side * 17.0, 0, -25), 0.4, Vector3.ONE * 1.5)


## Tomruk çekenler. 0: atla, 1: traktörle.
func _side_loggers(side: float, variant: int) -> void:
	_track(Vector2(side * 6.0, -30), Vector2(side * 46.0, -20), 2.6)
	kit.place("tomruk_yigini", _at(side * 9.0, 0, -20), 0.1)
	if variant == 0:
		kit.place("at", _at(side * 13.0, 0, -28.4), side * PI * 0.5)
	else:
		_tractor(_at(side * 13.0, 0, -28.4), -side * PI * 0.5)
	for i in 2:
		box.box("haul", _paint(WOOD), _at(side * (18.6 + i * 0.4), 0.24, -27.2 + i * 0.5), Vector3(6.0, 0.4, 0.4), false, Vector3(0, side * 0.24, 0))
	_person("logger", _at(side * 11.0, 0, -26.4), -side * 1.2)
	_person("logger", _at(side * 7.0, 0, -23.4), side * 0.4, "sweep", {"tool": "axe"})


## Yol kenarı ikonluğu. 0: mumlu, 1: mumu sönmüş, 2: önünde biri.
func _side_shrine(side: float, variant: int) -> void:
	var foot := _at(side * 6.6, 0, -26)
	box.box("shrine", _paint(WOOD), foot + Vector3(0, 0.75, 0), Vector3(0.14, 1.5, 0.14), false)
	box.box("shrine", _paint(WOOD.lightened(0.1)), foot + Vector3(0, 1.7, 0), Vector3(0.4, 0.5, 0.5), false)
	for turn in [-1, 1]:
		box.box("shrine", _paint(WOOD), foot + Vector3(0, 2.06, turn * 0.17), Vector3(0.56, 0.05, 0.46), false, Vector3(turn * 0.6, 0, 0))
	if variant != 1:
		box.box("candle", DKDaylight.lamp(Color(1.0, 0.66, 0.3)), foot + Vector3(-side * 0.21, 1.66, 0), Vector3(0.03, 0.24, 0.2), false)
		kit.halo(foot + Vector3(-side * 0.3, 1.66, 0), Color(1.0, 0.62, 0.28), 1.8, 0.6)
	if variant == 2:
		_person("mother", foot + Vector3(-side * 1.3, 0, 0.1), side * PI * 0.5)


## Geyikler: 0: üçü durmuş trene bakar, 1: tek başına biri.
func _side_deer(side: float, variant: int) -> void:
	for i in 3 if variant == 0 else 1:
		var at := _at(side * _rng.randf_range(11, 20), 0, -_rng.randf_range(14, 34))
		var yaw := _rng.randf() * TAU
		var turn := Basis(Vector3.UP, yaw)
		var fur := Color(0.36, 0.27, 0.2).lightened(0.04 * i)
		for part in [[Vector3(0, 1.05, 0), Vector3(0.42, 0.52, 1.25), 0.0], [Vector3(0, 1.45, 0.66), Vector3(0.2, 0.75, 0.24), 0.45], [Vector3(0, 1.82, 0.92), Vector3(0.18, 0.2, 0.42), 0.1], [Vector3(0, 1.22, -0.66), Vector3(0.12, 0.2, 0.1), 0.0]]:
			box.box("deer", _paint(fur), at + turn * (part[0] as Vector3), part[1], false, Vector3(part[2], yaw, 0))
		for x in [-0.14, 0.14]:
			for z in [-0.5, 0.48]:
				box.box("deer", _paint(fur.darkened(0.25)), at + turn * Vector3(x, 0.42, z), Vector3(0.09, 0.84, 0.1), false, Vector3(0, yaw, 0))
			if i == 0:
				box.box("deer", _paint(Color(0.5, 0.42, 0.32)), at + turn * Vector3(x * 1.4, 2.12, 0.8), Vector3(0.04, 0.55, 0.05), false, Vector3(-0.3, yaw, x * 2.4))
				box.box("deer", _paint(Color(0.5, 0.42, 0.32)), at + turn * Vector3(x * 2.4, 2.24, 0.86), Vector3(0.04, 0.3, 0.04), false, Vector3(0.7, yaw, x * 4.0))


## Tuzakçının kulübesi: gerili postlar, tüten boru.
func _side_trapper(side: float, _variant: int) -> void:
	kit.place("kulube", _at(side * 12.0, 0, -25), -side * PI * 0.5)
	for i in 3:
		for x in [-0.6, 0.6]:
			box.box("pelts", _paint(WOOD), _at(side * 8.6 + x, 0.9, -20.0 - i * 1.9), Vector3(0.06, 1.8, 0.06), false)
		box.box("pelts", _paint([Color(0.4, 0.28, 0.2), Color(0.5, 0.5, 0.48), Color(0.3, 0.22, 0.17)][i]), _at(side * 8.6, 1.05, -20.0 - i * 1.9), Vector3(0.9, 1.1, 0.04), false)
	box.box("candle", DKDaylight.lamp(WARM), _at(side * 11.0, 1.5, -25), Vector3(0.06, 0.4, 0.4), false)
	kit.halo(_at(side * 10.8, 1.5, -25), WARM, 3.0, 0.5)
	_person("hunter", _at(side * 9.8, 0, -23), -side * 1.2)


## Gözetleme kulesi. 0: yangın kulesi, boş; 1: nöbetçili.
func _side_tower(side: float, variant: int) -> void:
	kit.place("gozetleme", _at(side * 16.0, 0, -25), 0.0 if side > 0.0 else PI)
	if variant == 1:
		_person("soldier", _at(side * 11.0, 0, -22), -side * PI * 0.5, "guard")
		box.box("candle", DKDaylight.lamp(Color(0.9, 0.95, 1.0)), _at(side * 14.4, 9.0, -25), Vector3(0.3, 0.4, 0.5), false)
		kit.halo(_at(side * 14.2, 9.0, -25), Color(0.85, 0.92, 1.0), 6.0, 0.6)


## Yürüyen biri. 0: hatta koşut, 1: kızak çeken, 2: iki kişi, el arabasıyla.
func _side_walker(side: float, variant: int) -> void:
	var from := _at(side * 6.4, 0, -44)
	var to := _at(side * 7.4, 0, -6)
	var one := _person(["citizen", "logger", "elder"][variant], from, 0.0)
	one.speed = _today.randf_range(0.8, 1.2)
	one.patrol([to, from])
	if variant == 1:
		for i in 7:
			box.box("sled", _paint(WOOD), _at(side * 8.6, 0.24, -25.0 - i * 0.05), Vector3(0.7, 0.1, 1.4), false)
		kit.place("odun", _at(side * 8.6, 0.28, -25), 0.0, Vector3.ONE * 0.7)
	elif variant == 2:
		kit.place("el_arabasi", _at(side * 8.0, 0, -22), 0.6)
		_person("worker", _at(side * 8.2, 0, -20.8), PI)


func _side_rocks(side: float, _variant: int) -> void:
	for i in _rng.randi_range(6, 18):
		var size := pow(_rng.randf(), 1.6) * 5.0 + 0.8
		box.box("rocks", _paint(ROCK.lightened(_rng.randf() * 0.12)), _at(side * (6.0 + size * 0.5 + _rng.randf() * 13.0), size * 0.25, -_rng.randf_range(2, 48)), Vector3(size, size * _rng.randf_range(0.6, 1.1), size * 0.8), false, Vector3(_rng.randf() * 2.0, _rng.randf() * 3.0, _rng.randf()))


## Çığ siperi: hattın üstüne uzanan eğik beton çatı.
func _side_avalanche(_side: float, _variant: int) -> void:
	for i in 7:
		var z := -5.0 - i * 6.5
		box.box("gallery", _paint(Color(0.36, 0.36, 0.38)), _at(3.7, 2.7, z), Vector3(0.6, 5.4, 0.8), false)
		box.box("gallery", _paint(Color(0.36, 0.36, 0.38)), _at(-3.7, 3.2, z), Vector3(0.6, 6.4, 0.8), false)
	box.box("gallery", _paint(Color(0.4, 0.4, 0.42)), _at(0, 6.1, -24.5), Vector3(9.4, 0.5, 41), false, Vector3(0, 0, -0.13))
	box.box("gallery", _paint(SNOW), _at(0, 6.5, -24.5), Vector3(9.2, 0.4, 40.6), false, Vector3(0, 0, -0.13))
	box.box("gallery", _paint(ROCK), _at(-8.6, 3.0, -24.5), Vector3(9.0, 9.0, 44), false, Vector3(0, 0, -0.5))


func _side_quarry(side: float, _variant: int) -> void:
	for i in 3:
		kit.place("tas_yigini", _at(side * (15.0 + i * 8.0), 0, -12.0 - i * 13.0), _rng.randf() * TAU, Vector3.ONE * _rng.randf_range(0.5, 0.9))
	for i in 4:
		box.box("rocks", _paint(ROCK.lightened(0.14)), _at(side * (9.0 + i * 1.6), 0.45, -34.0 - (i % 2) * 1.4), Vector3(1.3, 0.9, 1.0), false, Vector3(0, 0.1 * i, 0))
	kit.place("el_arabasi", _at(side * 8.6, 0, -26), _rng.randf() * TAU)


# --- Sanayi ---

func _side_pipes(side: float, variant: int) -> void:
	for y in [1.5, 2.3]:
		var pipe := CylinderMesh.new()
		pipe.top_radius = 0.3
		pipe.bottom_radius = 0.3
		pipe.height = LENGTH
		pipe.radial_segments = 9
		box.add_mesh("pipes", _paint(Color(0.4, 0.38, 0.34) if variant == 0 else RUST), pipe, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), _at(side * 8.0, y, -25)))
	for i in 8:
		box.box("pipes", _paint(DARK), _at(side * 8.0, 1.3, -3.0 - i * 6.3), Vector3(0.9, 2.7, 0.16), false)
	for i in _rng.randi_range(3, 7):
		box.box("pipes", _paint(SNOW), _at(side * 8.0, 2.62, -_rng.randf_range(4, 46)), Vector3(0.4, 0.08, _rng.randf_range(2, 6)), false)
	if variant == 1:
		kit.halo(_at(side * 8.0, 2.6, -24), Color(0.8, 0.84, 0.9), 3.4, 0.35)
		_person("worker", _at(side * 6.4, 0, -23), side * PI * 0.5, "sweep", {"tool": "shovel"})


func _side_junk(side: float, _variant: int) -> void:
	for i in _rng.randi_range(8, 16):
		kit.place(["varil", "sandik", "varil", "fici"][_rng.randi() % 4], _at(side * _rng.randf_range(6, 15), 0, -_rng.randf_range(4, 46)), _rng.randf() * TAU)
	kit.place("kamyon", _at(side * _rng.randf_range(15, 20), -0.3, -_rng.randf_range(16, 32)), _rng.randf() * TAU)
	kit.place("tas_yigini", _at(side * 26.0, 0, -30), _rng.randf())


func _side_chimney(side: float, variant: int) -> void:
	kit.place("fabrika", _at(side * 44.0, 0, -25), 0.0 if side > 0.0 else PI)
	for i in 1 + variant * 2:
		kit.place("baca", _at(side * (48.0 + i * 5.0), 0, -8.0 - i * 14.0), 0.0, Vector3.ONE * (1.0 - 0.1 * i))
		kit.halo(_at(side * (48.0 + i * 5.0), 26.0 - i * 2.4, -8.0 - i * 14.0), Color(1.0, 0.36, 0.12), 9.0, 0.3)
	for z in [-6.0, -2.0, 2.0, 6.0]:
		if _rng.randf() < 0.8:
			box.box("plantfire", DKDaylight.lamp(Color(1.0, 0.42, 0.12), Color(0.5, 0.28, 0.18)), _at(side * 38.0, 4.9, -25 + z), Vector3(0.16, 1.5, 2.2), false)


## Yol denetimi. 0: iki asker ve kamyon, 1: boş kulübe, açık bariyer.
func _side_post(side: float, variant: int) -> void:
	_track(Vector2(side * 7.0, -4), Vector2(side * 14.0, -48), 3.6)
	kit.place("kulube", _at(side * 8.0, 0, -27), 0.0 if side > 0.0 else PI)
	kit.place("bariyer", _at(side * 9.6, 0, -23), PI * 0.5)
	if variant == 0:
		_person("soldier", _at(side * 8.0, 0, -21.6), -side * PI * 0.5, "guard")
		_person("soldier", _at(side * 12.4, 0, -20.6), side * 0.5)
		kit.place("kamyon", _at(side * 11.4, 0, -15), 0.16 * side)


## Yürüyen işçi kolu. 0: vardiyaya giden, 1: başında askerle.
func _side_column(side: float, variant: int) -> void:
	for i in 7:
		var from := _at(side * (8.0 + 0.9 * (i % 2)), 0, -40.0 + i * 1.5)
		var one := _person("worker" if variant == 0 or i < 6 else "soldier", from, 0.0)
		one.speed = 0.9
		one.patrol([from + Vector3(0, 0, 28), from])
