class_name DKVillage
extends RefCounted
## Hat boyundaki yerleşke: kıvrılan yollar, yollara dönük düzensiz evler, avlular, ahırlar ve dışarıda işini gören birkaç kişi.
## Plan data/villages.json içindedir. Aynı köy hep aynı yerdedir; yalnızca dışarıdakilerin kimi gün gün değişir.
## Ev parçası Blender'dan (kit "ev"), ötekiler kutudur. Yön 0 iken yapının yüzü batıya, hatta bakar.

const DATA := "res://data/villages.json"
const WOOD := DKLineScenery.WOOD
const DARK := DKLineScenery.DARK
const SNOW := DKLineScenery.SNOW
const WARM := DKLineScenery.WARM
const ROOM := 8.2                        ## iki ev ortası arasında kalan en az uzaklık
const PAINTS := [Color(0.36, 0.42, 0.4), Color(0.44, 0.37, 0.27), Color(0.33, 0.38, 0.47), Color(0.46, 0.32, 0.28), Color(0.4, 0.4, 0.36)]

static var plans := {}

var chimneys: Array = []                 ## tüten bacaların yeri
var _line: DKLineScenery
var _rng := RandomNumberGenerator.new()
var _today := RandomNumberGenerator.new()
var _taken: Array = []                   ## [Vector2 yer, yarıçap]
var _lanes: Array = []
var _lit := true
var _biome := ""
var _part := 0


static func plan_of(title: String) -> Dictionary:
	if plans.is_empty():
		plans = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	return plans.get(title, {})


func _init(line: DKLineScenery, title: String, biome: String, lit: bool, day := 1) -> void:
	_line = line
	_biome = biome
	_lit = lit
	_rng.seed = hash(title)
	_today.seed = hash([title, day])
	var plan := plan_of(title)
	for lane in plan["lanes"]:
		_lanes.append(_smooth(lane))
	for thing in plan["things"]:
		_taken.append([Vector2(thing[1], thing[2]), {"halt": 3.0, "well": 2.4, "fence": 0.1, "boats": 4.5, "stones": 5.0, "chimney": 6.0, "water_tower": 4.0}.get(thing[0], 9.5)])
	for thing in plan["things"]:
		call("_thing_" + str(thing[0]), Transform3D(Basis(Vector3.UP, thing[3]), _at(thing[1], thing[2])))
	for lane in _lanes:
		_path(lane)
	_homes(int(plan["homes"]))
	_west(int(plan["west"]))
	_poles(_lanes[0])
	_trees()
	_name(title)
	if lit:
		for one in plan["folk"]:
			if _today.randf() < 0.8:
				_person(one)


func _at(x: float, z: float, y := 0.0) -> Vector3:
	return Vector3(x, DKLineScenery.GROUND + y, z)


func _paint(color: Color) -> StandardMaterial3D:
	return DKGreybox.paint(color)


## Yapının kendi düzenindeki kutu.
func _put(section: String, material: Material, spot: Transform3D, center: Vector3, size: Vector3, turn := Vector3.ZERO) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_line.box.add_mesh(section, material, mesh, spot * Transform3D(Basis.from_euler(turn), center))


# --- Yollar ---

## Köşeli yolu yumuşatır.
func _smooth(points: Array) -> PackedVector2Array:
	var curve := Curve2D.new()
	for i in points.size():
		var here := Vector2(points[i][0], points[i][1])
		var before := Vector2(points[maxi(i - 1, 0)][0], points[maxi(i - 1, 0)][1])
		var after := Vector2(points[mini(i + 1, points.size() - 1)][0], points[mini(i + 1, points.size() - 1)][1])
		var lean := (after - before) * 0.2
		curve.add_point(here, -lean, lean)
	curve.bake_interval = 2.4
	return curve.get_baked_points()


## Ezilmiş kar: araba izinin iki koyu şeridi, ortası daha açık.
func _path(lane: PackedVector2Array) -> void:
	for i in lane.size() - 1:
		var along := lane[i + 1] - lane[i]
		var middle := (lane[i] + lane[i + 1]) * 0.5
		var spot := Transform3D(Basis(Vector3.UP, atan2(along.x, along.y)), _at(middle.x, middle.y))
		var long := along.length() + 0.5
		_put("lane%d" % (i / 8), _paint(Color(0.47, 0.51, 0.58)), spot, Vector3(0, 0.012, 0), Vector3(2.7 + 0.35 * sin(i * 1.3), 0.024, long))
		for side in [-0.72, 0.72]:
			_put("lane%d" % (i / 8), _paint(Color(0.36, 0.38, 0.43)), spot, Vector3(side + 0.06 * sin(i * 0.8), 0.03, 0), Vector3(0.34, 0.012, long))


func _lane_near(at: Vector2) -> float:
	var best := INF
	for lane in _lanes:
		for point in lane:
			best = minf(best, at.distance_to(point))
	return best


func _is_clear(at: Vector2, radius: float) -> bool:
	if at.x > -9.0 - radius and at.x < 5.5 + radius:
		return false
	for one in _taken:
		if at.distance_to(one[0]) < radius + float(one[1]):
			return false
	return true


# --- Evler ---

## Evler yolun iki yanına, rastgele aralıklarla dizilir; kimi yola yan durur, kimi içeri çekilmiştir.
func _homes(count: int) -> void:
	var left := count
	for tries in 240:
		if left == 0:
			return
		var lane: PackedVector2Array = _lanes[_rng.randi() % _lanes.size()]
		var i := _rng.randi_range(1, lane.size() - 2)
		var along := (lane[i + 1] - lane[i - 1]).normalized()
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		var out := Vector2(-along.y, along.x) * side
		var back := 3.4 + pow(_rng.randf(), 1.7) * 9.0
		var middle := lane[i] + out * (back + 2.7)
		if not _is_clear(middle, ROOM * 0.5) or _lane_near(middle) < 5.2:
			continue
		var toward := -out
		var yaw := atan2(toward.y, -toward.x) + _rng.randf_range(-0.28, 0.28) + (PI * 0.5 * (1.0 if _rng.randf() < 0.5 else -1.0) if _rng.randf() < 0.22 else 0.0)
		_taken.append([middle, ROOM * 0.5])
		_home(middle, yaw)
		left -= 1


## Hattın batısında, birbirinden ayrı birkaç ev.
func _west(count: int) -> void:
	var left := count
	for tries in 60:
		if left == 0:
			return
		var middle := Vector2(_rng.randf_range(-40, -17), _rng.randf_range(-52, 52))
		if _is_clear(middle, 8.0):
			_taken.append([middle, 7.0])
			_home(middle, PI + _rng.randf_range(-0.6, 0.6))
			left -= 1


func _home(middle: Vector2, yaw: float) -> void:
	_part += 1
	var basis := Basis(Vector3.UP, yaw)
	var home := _lit and _rng.randf() < 0.82
	var size := Vector3(_rng.randf_range(0.82, 1.12), _rng.randf_range(0.84, 1.06), _rng.randf_range(0.72, 1.12))
	var front := _at(middle.x, middle.y) - basis * Vector3(2.6 * size.x, 0, 0)
	var spot := Transform3D(basis * Basis.from_scale(size), front)
	var plain := Transform3D(basis, front)
	if _biome == "industrial":
		_barrack(plain, home)
	elif _rng.randf() < 0.24:
		_plank_house(plain, home)
	else:
		_line.kit.place_at("ev", spot)
		_line._house_windows(spot, home)
		if home:
			chimneys.append(spot * Vector3(3.4, 6.6, 0.9))
	_yard(plain, size)


## Alçak, sıvalı ya da boyalı tahta ev: kütük evlerin arasına karışır.
func _plank_house(spot: Transform3D, home: bool) -> void:
	var name := "plank%d" % _part
	var wall: Color = PAINTS[_rng.randi() % PAINTS.size()]
	var long := _rng.randf_range(5.6, 8.2)
	_put(name, _paint(wall), spot, Vector3(2.4, 1.35, 0), Vector3(4.6, 2.7, long))
	_put(name, _paint(wall.darkened(0.35)), spot, Vector3(2.4, 0.25, 0), Vector3(4.7, 0.5, long + 0.1))
	for side in [-1, 1]:
		_put(name, _paint(SNOW), spot, Vector3(2.4 + side * 1.25, 3.35, 0), Vector3(2.9, 0.2, long + 0.9), Vector3(0, 0, -side * 0.5))
	for end in [-1, 1]:      # kalkan
		for i in 4:
			_put(name, _paint(wall.lightened(0.05)), spot, Vector3(2.4, 2.85 + i * 0.3, end * (long * 0.5 - 0.06)), Vector3(4.2 - i * 1.05, 0.3, 0.12))
	for z in [-long * 0.3, long * 0.3]:
		_put("pane%s" % home, DKDaylight.lamp(WARM if home else Color(0.03, 0.035, 0.05), Color(0.24, 0.26, 0.28)), spot, Vector3(0.07, 1.55, z), Vector3(0.06, 0.95, 0.85))
		_put(name, _paint(Color(0.66, 0.68, 0.66)), spot, Vector3(0.05, 1.55, z), Vector3(0.06, 1.15, 1.05))
		_put(name, _paint(Color(0.66, 0.68, 0.66)), spot, Vector3(0.03, 1.55, z), Vector3(0.07, 0.95, 0.06))
	_put(name, _paint(WOOD), spot, Vector3(0.06, 1.15, 0), Vector3(0.1, 2.0, 0.9))
	_put(name, _paint(WOOD), spot, Vector3(-0.5, 0.15, 0), Vector3(1.0, 0.3, 1.4))
	_put(name, _paint(Color(0.34, 0.24, 0.2)), spot, Vector3(3.3, 4.0, long * 0.22), Vector3(0.5, 1.6, 0.5))
	if home:
		_line.kit.halo(spot * Vector3(-0.3, 1.5, 0), Color(1.0, 0.66, 0.3), 5.0, 0.28)
		chimneys.append(spot * Vector3(3.3, 5.0, long * 0.22))


## Uzun işçi barakası. Yanına sonradan odunluk eklenmiştir.
func _barrack(spot: Transform3D, home: bool) -> void:
	var name := "barrack%d" % _part
	var wall := Color(0.3, 0.29, 0.28).lightened(0.05 * _rng.randf())
	var long := _rng.randf_range(6.4, 7.6)
	_put(name, _paint(wall), spot, Vector3(2.0, 1.4, 0), Vector3(4.0, 2.8, long))
	for side in [-1, 1]:
		_put(name, _paint(SNOW), spot, Vector3(2.0 + side * 1.08, 3.2, 0), Vector3(2.4, 0.16, long + 0.4), Vector3(0, 0, -side * 0.38))
	_put(name, _paint(wall.darkened(0.3)), spot, Vector3(2.0, 3.8, 1.6), Vector3(0.4, 1.4, 0.4))
	_put(name, _paint(WOOD), spot, Vector3(1.0, 0.9, long * 0.5 + 0.9), Vector3(1.9, 1.8, 1.7))
	for z in [-2.2, -0.7, 0.8, 2.3]:
		_put("pane%s" % home, DKDaylight.lamp(WARM if home else Color(0.03, 0.035, 0.05), Color(0.24, 0.26, 0.28)), spot, Vector3(-0.02, 1.5, z), Vector3(0.06, 0.8, 0.7))
	if home:
		_line.kit.halo(spot * Vector3(-0.3, 1.5, 0), Color(1.0, 0.66, 0.3), 5.0, 0.26)
		chimneys.append(spot * Vector3(2.0, 4.6, 1.6))


## Avlu: eksik tahtalı çit, kümes, odun, helâ, çamaşır ipi. Her evde başkası vardır.
func _yard(spot: Transform3D, size: Vector3) -> void:
	var half := 3.6 * size.z
	if _rng.randf() < 0.62:
		_fence(spot, half + _rng.randf_range(0.6, 2.4), _rng.randf_range(1.8, 2.7), 6.2 + _rng.randf_range(0.0, 2.6))
	var extras := ["wood", "shed", "privy", "laundry", "garden", "sledge", "barrel", "hay", "drift"]
	for i in _rng.randi_range(2, 4):
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		var at := Vector3(_rng.randf_range(0.6, 6.6), 0, side * (half + _rng.randf_range(0.2, 0.9)))
		var kind: String = extras.pop_at(_rng.randi() % extras.size())
		var here := spot * Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.5, 0.5)), at)
		var name := "yard%d" % (_part / 3)
		match kind:
			"wood":
				_line.kit.place_at("odun", here)
			"shed":
				_put(name, _paint(WOOD.lightened(0.06)), here, Vector3(0, 0.85, side * 0.7), Vector3(2.2, 1.7, 1.5))
				_put(name, _paint(SNOW), here, Vector3(0, 1.82, side * 0.7), Vector3(2.5, 0.16, 1.9), Vector3(0.12, 0, 0))
			"privy":
				_put(name, _paint(WOOD.lightened(0.1)), here, Vector3(2.6, 1.0, side * 1.4), Vector3(1.0, 2.0, 1.0))
				_put(name, _paint(SNOW), here, Vector3(2.6, 2.06, side * 1.4), Vector3(1.2, 0.12, 1.2), Vector3(0, 0, 0.14))
			"laundry":
				for x in [-1.8, 1.8]:
					_put(name, _paint(WOOD), here, Vector3(x, 0.95, side * 1.3), Vector3(0.08, 1.9, 0.08))
				_put(name, _paint(DARK), here, Vector3(0, 1.8, side * 1.3), Vector3(3.6, 0.02, 0.02))
				for j in _rng.randi_range(2, 5):
					_put(name, _paint([Color(0.66, 0.66, 0.62), Color(0.36, 0.42, 0.52), Color(0.5, 0.26, 0.24)][_rng.randi() % 3]), here, Vector3(-1.4 + j * 0.64, 1.45, side * 1.3), Vector3(0.46, _rng.randf_range(0.5, 0.8), 0.03))
			"garden":
				for j in 8:
					_put(name, _paint(WOOD.lightened(0.12)), here, Vector3(-1.5 + (j % 4) * 1.0, 0.5, side * (1.0 + (j / 4) * 1.1)), Vector3(0.05, 1.0, 0.05), Vector3(_rng.randf_range(-0.2, 0.2), 0, _rng.randf_range(-0.2, 0.2)))
			"sledge":
				_line.kit.place_at("kizak", here * Transform3D(Basis.IDENTITY, Vector3(0, 0, side * 1.2)))
			"barrel":
				_line.kit.place_at("fici", here)
				_line.kit.place_at("fici", here * Transform3D(Basis(Vector3.UP, 1.0), Vector3(0.7, 0, 0.25)))
			"hay":
				_hay(here * Vector3(0, 0, side * 1.8), _rng.randf_range(0.7, 1.0))
			"drift":
				_line.kit.place_at("kar_yigini", here * Transform3D(Basis.from_scale(Vector3(1.5, 0.9, 2.2)), Vector3(0, -0.1, side * 0.6)))


## Evi önden ve bir yandan çevreler; kimi tahtası eksik, kapısı açıktır.
func _fence(spot: Transform3D, half: float, front: float, deep: float) -> void:
	var name := "fence%d" % (_part / 3)
	var color := WOOD.lightened(_rng.randf() * 0.14)
	var gate := _rng.randf_range(-half * 0.5, half * 0.5)
	var runs := [[Vector3(-front, 0, -half), Vector3(-front, 0, half)], [Vector3(-front, 0, half), Vector3(deep, 0, half)], [Vector3(-front, 0, -half), Vector3(deep * 0.6, 0, -half)]]
	runs.resize(_rng.randi_range(1, 3))
	for run in runs:
		var way: Vector3 = run[1] - run[0]
		var count := maxi(2, roundi(way.length() / 2.1))
		var yaw := atan2(way.x, way.z)
		for i in count + 1:
			var at: Vector3 = run[0] + way * i / count
			_put(name, _paint(color.darkened(0.15)), spot, at + Vector3(0, 0.5, 0), Vector3(0.1, _rng.randf_range(0.9, 1.12), 0.1), Vector3(0, yaw, 0))
			var middle := at + way / count * 0.5
			if i == count or _rng.randf() < 0.1 or (run == runs[0] and absf(middle.z - gate) < 1.2):
				continue
			for y in [0.38, 0.76]:
				_put(name, _paint(color), spot, middle + Vector3(0, y, 0), Vector3(0.04, 0.13, way.length() / count), Vector3(_rng.randf_range(-0.05, 0.05), yaw, 0))


func _hay(at: Vector3, size: float) -> void:
	var stack := CylinderMesh.new()
	stack.top_radius = 0.3 * size
	stack.bottom_radius = 1.6 * size
	stack.height = 2.4 * size
	stack.radial_segments = 9
	stack.rings = 1
	_line.box.add_mesh("hay", _paint(Color(0.46, 0.39, 0.24)), stack, Transform3D(Basis.IDENTITY, at + Vector3(0, 1.2 * size, 0)))
	var cap := CylinderMesh.new()
	cap.top_radius = 0.05
	cap.bottom_radius = 0.95 * size
	cap.height = 1.2 * size
	cap.radial_segments = 9
	cap.rings = 1
	_line.box.add_mesh("hay", _paint(SNOW), cap, Transform3D(Basis.IDENTITY, at + Vector3(0, 2.1 * size, 0)))


# --- Ortak yapılar ---

func _thing_barn(spot: Transform3D) -> void:
	_part += 1
	var name := "barn%d" % _part
	var wall := WOOD.lightened(0.05)
	_put(name, _paint(wall), spot, Vector3(3.5, 1.9, 0), Vector3(7.0, 3.8, 11.0))
	for i in 9:
		_put(name, _paint(wall.darkened(0.2)), spot, Vector3(-0.02, 1.9, -5.0 + i * 1.25), Vector3(0.05, 3.8, 0.07))
	for side in [-1, 1]:
		_put(name, _paint(SNOW), spot, Vector3(3.5 + side * 1.95, 5.0, 0), Vector3(4.7, 0.24, 11.9), Vector3(0, 0, -side * 0.58))
	for end in [-1, 1]:
		for i in 5:
			_put(name, _paint(wall), spot, Vector3(3.5, 4.05 + i * 0.44, end * 5.4), Vector3(6.4 - i * 1.3, 0.46, 0.16))
	_put(name, _paint(DARK), spot, Vector3(-0.05, 1.4, 0.6), Vector3(0.06, 2.8, 2.6))
	_put(name, _paint(wall.lightened(0.08)), spot, Vector3(-0.12, 1.4, 2.6), Vector3(0.1, 2.8, 1.5))
	_hay(spot * Vector3(-2.6, 0, -3.8), 0.9)


func _thing_mill(spot: Transform3D) -> void:
	_part += 1
	var name := "mill%d" % _part
	for z in [-4.2, 0.0, 4.2]:
		for x in [0.0, 6.0]:
			_put(name, _paint(WOOD.darkened(0.1)), spot, Vector3(x, 1.8, z), Vector3(0.3, 3.6, 0.3))
	for side in [-1, 1]:
		_put(name, _paint(SNOW), spot, Vector3(3.0 + side * 1.75, 4.3, 0), Vector3(4.0, 0.2, 10.4), Vector3(0, 0, -side * 0.42))
	_put(name, _paint(WOOD), spot, Vector3(6.1, 1.6, 0), Vector3(0.14, 3.2, 9.0))
	_put(name, _paint(Color(0.3, 0.3, 0.32)), spot, Vector3(3.0, 0.8, 0), Vector3(1.2, 0.2, 6.6))
	var blade := CylinderMesh.new()
	blade.top_radius = 0.6
	blade.bottom_radius = 0.6
	blade.height = 0.04
	blade.radial_segments = 20
	_line.box.add_mesh(name, _paint(Color(0.55, 0.55, 0.56)), blade, spot * Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.BACK, PI * 0.5), Vector3(3.0, 1.1, 0.6)))
	_line.kit.place_at("tomruk_yigini", spot * Transform3D(Basis(Vector3.UP, 0.2), Vector3(-3.2, 0, -2.5)))
	for i in 5:
		_put(name, _paint(Color(0.52, 0.4, 0.26)), spot, Vector3(-2.2, 0.1 + i * 0.16, 4.2), Vector3(1.4, 0.12, 3.6), Vector3(0, 0.05 * (i % 2), 0))


## Bakım atölyesi ya da hangar: uzun, sıvası dökülmüş, büyük kapılı.
func _thing_workshop(spot: Transform3D) -> void:
	_part += 1
	_block(spot, Vector3(8.0, 4.6, 13.0), DKStationKit.TUGLA, Color(0.86, 0.8, 0.78), 1, 0.4)
	_put("workshop%d" % _part, _paint(DARK), spot, Vector3(-0.06, 1.7, -3.4), Vector3(0.1, 3.4, 3.4))
	_put("workshop%d" % _part, _paint(Color(0.25, 0.32, 0.36)), spot, Vector3(-0.14, 1.7, -0.6), Vector3(0.12, 3.4, 1.8))
	_line.kit.place_at("varil", spot * Transform3D(Basis.IDENTITY, Vector3(-1.4, 0, 3.0)))
	_line.kit.place_at("varil", spot * Transform3D(Basis.IDENTITY, Vector3(-1.5, 0, 3.8)))


func _thing_school(spot: Transform3D) -> void:
	_part += 1
	_block(spot, Vector3(7.0, 4.0, 14.0), DKStationKit.SIVA, Color(0.96, 0.9, 0.72), 1, 0.3)
	_put("school%d" % _part, _paint(WOOD), spot, Vector3(-0.06, 1.3, 0), Vector3(0.12, 2.4, 1.5))
	_words("OKUL", spot, Vector3(-0.1, 3.2, 0), 0.03, 2.4)
	DKFlag.pole(_line.root, spot * Vector3(-3.0, 0, 3.4), 5.4, 1.5, spot.basis.get_euler().y + PI * 0.5)


func _thing_club(spot: Transform3D) -> void:
	_part += 1
	_block(spot, Vector3(9.0, 5.4, 12.0), DKStationKit.SIVA, Color(0.94, 0.82, 0.72), 1, 0.5)
	for z in [-2.4, -0.8, 0.8, 2.4]:
		_put("club%d" % _part, _paint(Color(0.62, 0.6, 0.54)), spot, Vector3(-1.3, 2.0, z), Vector3(0.36, 4.0, 0.36))
	_put("club%d" % _part, _paint(Color(0.6, 0.58, 0.52)), spot, Vector3(-0.8, 4.2, 0), Vector3(1.8, 0.5, 6.2))
	_words("KÜLTÜR EVİ", spot, Vector3(-1.72, 4.2, 0), 0.03, 5.4)
	DKFlag.plaque(_line.root, spot * Vector3(-0.08, 5.0, 0), spot.basis.get_euler().y - PI * 0.5, 1.1)


func _words(text: String, spot: Transform3D, at: Vector3, unit: float, room: float) -> void:
	DKType.sign_label(_line.root, text, spot * at, spot.basis.get_euler().y - PI * 0.5, DKType.fit(text, unit, room), Color(0.24, 0.12, 0.1)).visibility_range_end = 90.0


## Dört yanı döşemeli bina. dark: karanlık pencerelerin payı.
func _block(spot: Transform3D, size: Vector3, layer: int, tint: Color, floors: int, dark: float) -> void:
	var name := "block%d" % _part
	_put(name, _paint(Color(0.4, 0.38, 0.35)), spot, Vector3(size.x * 0.5, size.y * 0.5, 0), size - Vector3(0.04, 0, 0.04))
	var h := size.z * 0.5
	for side in [[Vector3(0, 0, -h), Vector3(0, 0, size.z)], [Vector3(size.x, 0, h), Vector3(0, 0, -size.z)], [Vector3(0, 0, h), Vector3(size.x, 0, 0)], [Vector3(size.x, 0, -h), Vector3(-size.x, 0, 0)]]:
		_line.kit.panel(layer, spot * (side[0] as Vector3), spot.basis * (side[1] as Vector3), Vector3(0, size.y, 0), tint, 0.7)
	_put(name, _paint(SNOW), spot, Vector3(size.x * 0.5, size.y + 0.12, 0), Vector3(size.x + 0.5, 0.26, size.z + 0.5))
	var count := floori(size.z / 2.6)
	for row in floors:
		for i in count:
			var z := -h + size.z * (i + 0.5) / count
			var home := _lit and _rng.randf() > dark
			_put(name, _paint(Color(0.62, 0.62, 0.58)), spot, Vector3(-0.03, 1.9 + row * 3.0, z), Vector3(0.08, 1.5, 1.24))
			_put("pane%s" % home, DKDaylight.lamp(WARM if home else Color(0.03, 0.035, 0.05), Color(0.24, 0.26, 0.28)), spot, Vector3(-0.07, 1.9 + row * 3.0, z), Vector3(0.06, 1.3, 1.04))


func _thing_halt(spot: Transform3D) -> void:
	_put("halt", _paint(WOOD), spot, Vector3(0.6, 0.45, 0), Vector3(1.9, 0.16, 7.0))
	for z in [-3.2, 0.0, 3.2]:
		for x in [-0.2, 1.4]:
			_put("halt", _paint(WOOD.darkened(0.2)), spot, Vector3(x, 0.2, z), Vector3(0.14, 0.42, 0.14))
	_line.kit.place_at("bank", spot * Transform3D(Basis.IDENTITY, Vector3(1.1, 0.53, -1.6)))


func _thing_well(spot: Transform3D) -> void:
	_line._well(spot.origin)


func _thing_water_tower(spot: Transform3D) -> void:
	_line.kit.place_at("su_kulesi", spot * Transform3D(Basis.from_scale(Vector3.ONE * 0.85), Vector3.ZERO))


func _thing_stones(spot: Transform3D) -> void:
	_line.kit.place_at("tas_yigini", spot * Transform3D(Basis.from_scale(Vector3.ONE * 0.6), Vector3.ZERO))


func _thing_chimney(spot: Transform3D) -> void:
	_line.kit.place_at("baca", spot)


## Karaya çekilip ters çevrilmiş kayıklar.
func _thing_boats(spot: Transform3D) -> void:
	for i in 2:
		var hull := PrismMesh.new()
		hull.size = Vector3(1.5, 0.8, 4.4)
		_line.box.add_mesh("boats", _paint([Color(0.24, 0.33, 0.4), Color(0.4, 0.27, 0.2)][i]), hull, spot * Transform3D(Basis(Vector3.UP, 0.4 * i), Vector3(i * 2.6, 0.5, i * 0.8)))
		_put("boats", _paint(SNOW), spot, Vector3(i * 2.6, 0.88, i * 0.8), Vector3(0.34, 0.12, 3.6), Vector3(0, 0.4 * i, 0))
		for z in [-1.3, 1.3]:
			_put("boats", _paint(WOOD), spot, Vector3(i * 2.6, 0.08, i * 0.8 + z), Vector3(1.8, 0.16, 0.16), Vector3(0, 0.4 * i, 0))


func _thing_fence(spot: Transform3D) -> void:
	for i in 17:
		_put("wire", _paint(DARK), spot, Vector3(0, 1.1, -40.0 + i * 5.0), Vector3(0.1, 2.2, 0.1))
	for y in [0.5, 1.0, 1.5, 2.0]:
		_put("wire", _paint(Color(0.3, 0.28, 0.28)), spot, Vector3(0, y, -22.0), Vector3(0.02, 0.02, 36.0))
		_put("wire", _paint(Color(0.3, 0.28, 0.28)), spot, Vector3(0, y, 20.0), Vector3(0.02, 0.02, 40.0))


# --- Sokak ---

## Elektrik direkleri ana yolu izler, araları eşit değildir. Köyün lambası ilk direktedir.
func _poles(lane: PackedVector2Array) -> void:
	var last := Vector3.INF
	var i := 3
	while i < lane.size() - 1:
		var along := (lane[i + 1] - lane[i]).normalized()
		var at := lane[i] + Vector2(-along.y, along.x) * 2.3
		var top := _at(at.x, at.y, 5.2)
		_line.box.box("poles", _paint(WOOD.darkened(0.2)), _at(at.x, at.y, 2.7), Vector3(0.16, 5.4, 0.16), false, Vector3(_rng.randf_range(-0.03, 0.03), 0, _rng.randf_range(-0.03, 0.03)))
		_line.box.box("poles", _paint(WOOD.darkened(0.2)), top, Vector3(0.9, 0.09, 0.09), false, Vector3(0, atan2(-along.y, along.x) + PI * 0.5, 0))
		if last != Vector3.INF:
			var way := top - last
			_line.box.box("poles", DKGreybox.glow(Color(0.05, 0.06, 0.08)), (top + last) * 0.5 - Vector3(0, 0.12, 0), Vector3(0.025, 0.025, way.length()), false, Vector3(0, atan2(way.x, way.z), 0))
		elif _lit:
			var lamp := _at(at.x - 0.6, at.y, 4.3)
			_line.box.box("lamp", DKDaylight.lamp(WARM), lamp, Vector3(0.4, 0.18, 0.3), false)
			_line.kit.halo(lamp, WARM, 2.6, 0.7)
			_line._light(lamp - Vector3(0, 0.3, 0), WARM, 2.2, 13.0)
		last = top
		i += _rng.randi_range(6, 11)


func _trees() -> void:
	var kinds: Array = {"steppe": ["hus"], "taiga": ["cam", "cam", "hus"], "mountain": ["cam", "hus"], "industrial": ["hus"]}[_biome]
	for tries in {"steppe": 26, "taiga": 60, "mountain": 30, "industrial": 9}[_biome]:
		var at := Vector2(_rng.randf_range(-44, 72), _rng.randf_range(-58, 58))
		if _is_clear(at, 1.4) and _lane_near(at) > 3.0:
			_line.kit.place(kinds[_rng.randi() % kinds.size()], _at(at.x, at.y), _rng.randf() * TAU, Vector3.ONE * _rng.randf_range(0.65, 1.25))


func _name(title: String) -> void:
	_line.box.box("nameboard", _paint(Color(0.2, 0.19, 0.18)), _at(6.0, 32, 0.92), Vector3(0.12, 1.85, 0.12), false)
	_line.box.box("nameboard", _paint(Color(0.7, 0.7, 0.68)), _at(6.0, 32, 2.1), Vector3(1.9, 0.5, 0.08), false)
	_line._sign(title.to_upper(), _at(6.0, 32.05, 2.1), 0.0, 0.022, Color(0.06, 0.06, 0.07), 1.7)


# --- İnsanlar ---

func _person(one: Array) -> void:
	var look := DKFigure.role_look(one[0], _today)
	var work: String = one[4]
	if work == "chop":
		look["tool"] = "axe"
		_line.kit.place("odun", _at(one[1] + 0.9, one[2] + 0.9), 0.4)
	elif work == "well":
		look["tool"] = "basket"
	var figure := DKFigure.create(look, {"wave": "wave", "sit": "idle"}.get(work, "idle"))
	figure.position = _at(one[1], one[2])
	figure.rotation.y = one[3]
	figure.add_to_group("roadside")
	_line.root.add_child(figure)
	if work == "walk":
		var lane: PackedVector2Array = _lanes[0]
		var from := 0
		for i in lane.size():
			if lane[i].distance_to(Vector2(one[1], one[2])) < lane[from].distance_to(Vector2(one[1], one[2])):
				from = i
		var way: Array = []
		for i in [from, mini(from + 5, lane.size() - 1), mini(from + 11, lane.size() - 1)]:
			way.append(_at(lane[i].x, lane[i].y))
		figure.speed = _today.randf_range(0.7, 1.2)
		figure.patrol(way + [way[1]])
	_line.talk_with(figure, one[0], one[5])
