class_name DKLineScenery
extends RefCounted
## Gar aralarındaki yolun parçaları: viyadük, tünel, köyler, isteğe bağlı duraklar, hat boyunda görülen küçük şeyler.
## DKWorldScroller 50 metrelik parçaları (z: 0 ile -50 arası) ve yerleri kurarken çağırır. Ray x = 0, doğu +X.

const GROUND := -1.15                    ## DKWorldScroller.GROUND_Y
const LENGTH := 50.0
const VALLEY := 27.0                     ## viyadüğün altındaki vadinin derinliği
const PIER := 25.0
const PEAK := 46.0                       ## tünelin geçtiği dağ
const FOOT := 72.0
const BORE := Vector2(2.95, 6.3)         ## tünelin yarı eni ve boyu
const DARK := Color(0.12, 0.12, 0.13)
const WOOD := Color(0.3, 0.22, 0.16)
const SNOW := Color(0.6, 0.66, 0.75)
const ROCK := Color(0.27, 0.27, 0.3)
const WARM := Color(1.0, 0.7, 0.35)

var root: Node3D
var box: DKGreybox
var kit: DKStationKit
var said := Callable()                   ## bakılınca: başlık, cümle


func _init(parent: Node3D) -> void:
	root = parent
	box = DKGreybox.new(root)
	kit = DKStationKit.new(root)
	kit.cell = 30.0


func finish() -> void:
	box.finish()
	kit.finish()


func _paint(color: Color) -> StandardMaterial3D:
	return DKGreybox.paint(color)


func _at(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, GROUND + y, z)


func _light(at: Vector3, color: Color, energy: float, reach: float, always := false) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.position = at
	root.add_child(light)
	if not always:
		DKDaylight.night_only(light)


func _sign(words: String, at: Vector3, yaw: float, unit: float, color: Color, room := INF) -> void:
	DKType.sign_label(root, words, at, yaw, DKType.fit(words, unit, room), color).visibility_range_end = 90.0


## Karın üstünde yürüyen oyuncunun bakıp okuyabildiği şey.
func look_at(at: Vector3, size: Vector3, title: String, line: String) -> void:
	var item := DKInteractable.create(root, at, size, func() -> String: return root.tr("%s: bak") % root.tr(title))
	item.name = "Exhibit"
	item.used.connect(func(steps: int) -> void:
		if steps > 0:
			said.call(title, line))


# --- Viyadük ---

## Vadinin çevresindeki kara parçası: düz zemin mesh'i gizliyken onun yerini tutar.
static func land(chunk: Node3D, material: Material) -> void:
	var slab := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(500, VALLEY, LENGTH)
	slab.mesh = mesh
	slab.material_override = material
	slab.position = Vector3(0, GROUND - VALLEY * 0.5, -LENGTH * 0.5)
	chunk.add_child(slab)


## Kemerli taş köprü. first ve last: vadinin iki ucundaki parçalar.
func viaduct(floor_material: Material, first: bool, last: bool, river: bool) -> void:
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(500, LENGTH)
	floor_mesh.mesh = plane
	floor_mesh.material_override = floor_material
	floor_mesh.position = Vector3(0, GROUND - VALLEY, -LENGTH * 0.5)
	root.add_child(floor_mesh)
	if river:
		box.box("river", _paint(Color(0.3, 0.4, 0.48)), _at(0, -VALLEY + 0.06, -LENGTH * 0.5), Vector3(400, 0.1, 30), false)
		for i in 9:
			box.box("river", _paint(Color(0.45, 0.54, 0.62)), _at(-60 + i * 15.0, -VALLEY + 0.13, -18.0 - 7.0 * (i % 3)), Vector3(9, 0.04, 1.2), false, Vector3(0, 0.5 - 0.2 * i, 0))
	var stone := Color(0.86, 0.85, 0.84)
	box.box("deck", _paint(Color(0.3, 0.3, 0.32)), _at(0, -0.45, -LENGTH * 0.5), Vector3(6.4, 0.8, LENGTH), false)
	for side in [-1, 1]:
		var x: float = side * 3.2
		kit.panel(DKStationKit.TAS, _at(x, -1.5, -LENGTH if side < 0 else 0.0), Vector3(0, 0, LENGTH * -side), Vector3(0, 1.6, 0), stone)
		box.box("parapet", _paint(SNOW), _at(x - side * 0.15, 0.14, -LENGTH * 0.5), Vector3(0.5, 0.12, LENGTH), false)
		for y in [0.55, 1.05]:
			box.box("parapet", _paint(DARK), _at(x - side * 0.1, y, -LENGTH * 0.5), Vector3(0.05, 0.05, LENGTH), false)
		for i in 20:
			box.box("parapet", _paint(DARK), _at(x - side * 0.1, 0.6, -i * 2.5 - 1.25), Vector3(0.07, 1.0, 0.07), false)
	for i in 2:
		var z := -PIER * (i + 0.5)
		_pier(z, stone)
		_arch(z + PIER * 0.5, stone)
		if i == 0:
			var lamp := _at(3.1, 2.9, z)
			box.box("parapet", _paint(DARK), _at(3.1, 1.5, z), Vector3(0.09, 2.9, 0.09), false)
			box.box("lamp", DKDaylight.lamp(WARM), lamp, Vector3(0.24, 0.2, 0.24), false)
			kit.halo(lamp, WARM, 2.6, 0.6)
			_light(lamp, WARM, 1.6, 9.0)
	_arch(-LENGTH, stone)
	for edge in [[first, 0.0, 1.0], [last, -LENGTH, -1.0]]:
		if edge[0]:      # uçurumun yamacı: köprünün iki yanında kaya setleri
			for i in 12:
				var side: float = -1.0 if i % 2 == 0 else 1.0
				var step := i / 2
				box.box("cliff", _paint(ROCK.lightened(0.05 * (i % 3))), _at(side * (7.0 + step * 9.0), -VALLEY * (0.5 + 0.06 * (i % 4)), float(edge[1]) - float(edge[2]) * (3.0 + 1.5 * (i % 3))),
					Vector3(11, VALLEY * 1.1, 9), false, Vector3(float(edge[2]) * 0.24, 0.3 * (i % 3) - 0.3, 0.1))


func _pier(z: float, tint: Color) -> void:
	for block in [[Vector3(4.6, VALLEY - 7.0, 3.0), -VALLEY + (VALLEY - 7.0) * 0.5], [Vector3(6.0, 1.0, 4.4), -7.4], [Vector3(6.6, 2.4, 4.6), -VALLEY + 1.2]]:
		_stone(_at(0, block[1], z), block[0], tint)
	_stone(_at(0, -4.0, z), Vector3(6.0, 6.0, 3.2), tint)


## İki ayağın arasındaki kemer, on altı dilimde. z: kemerin ortası.
func _arch(z: float, tint: Color) -> void:
	for i in 16:
		var t := (i + 0.5) / 16.0 * 2.0 - 1.0
		var half := (PIER - 3.2) * 0.5
		var high := sqrt(maxf(1.0 - t * t, 0.0)) * 5.4
		var tall := 6.9 - high
		_stone(_at(0, -1.2 - tall * 0.5 + 0.2, z + t * half), Vector3(6.0, tall, half * 0.125 + 0.02), tint)


func _stone(center: Vector3, size: Vector3, tint: Color) -> void:
	var h := size * 0.5
	kit.panel(DKStationKit.TAS, center + Vector3(-h.x, -h.y, -h.z), Vector3(0, 0, size.z), Vector3(0, size.y, 0), tint)
	kit.panel(DKStationKit.TAS, center + Vector3(h.x, -h.y, h.z), Vector3(0, 0, -size.z), Vector3(0, size.y, 0), tint)
	kit.panel(DKStationKit.TAS, center + Vector3(-h.x, -h.y, h.z), Vector3(size.x, 0, 0), Vector3(0, size.y, 0), tint)
	kit.panel(DKStationKit.TAS, center + Vector3(h.x, -h.y, -h.z), Vector3(-size.x, 0, 0), Vector3(0, size.y, 0), tint)
	kit.panel(DKStationKit.TAS, center + Vector3(-h.x, -h.y, -h.z), Vector3(size.x, 0, 0), Vector3(0, 0, size.z), tint.darkened(0.3))


# --- Tünel ---

func tunnel(first: bool, last: bool) -> void:
	var tint := Color(0.62, 0.62, 0.66)
	var tall := BORE.y - 1.5
	for i in 5:      # duvarlar kısa parçalardır, her biri kendi lambasından ışık alır
		var z := -10.0 * i
		for side in [-1, 1]:
			var x: float = side * BORE.x
			kit.panel(DKStationKit.BETON, _at(x, 0, z if side < 0 else z - 10.0), Vector3(0, 0, -10.0 if side < 0 else 10.0), Vector3(0, tall, 0), tint, 0.5)
			var lean := Vector3(-side * 1.5, 1.5, 0)
			kit.panel(DKStationKit.BETON, _at(x, tall, z if side < 0 else z - 10.0), Vector3(0, 0, -10.0 if side < 0 else 10.0), lean, tint.darkened(0.15))
			box.box("ribs", _paint(Color(0.2, 0.2, 0.22)), _at(x, tall * 0.5, z - 5.0), Vector3(0.16, tall, 0.5), false)
			for y in [1.7, 1.95]:
				box.box("cables", _paint(DARK), _at(x - side * 0.08, y, z - 5.0), Vector3(0.05, 0.05, 10.0), false)
		kit.panel(DKStationKit.BETON, _at(-BORE.x + 1.5, BORE.y, z - 10.0), Vector3(BORE.x * 2.0 - 3.0, 0, 0), Vector3(0, 0, 10.0), tint.darkened(0.3))
	for z in [-12.5, -37.5]:
		var lamp := _at(BORE.x - 0.2, 3.4, z)
		box.box("tunnellamp", DKGreybox.glow(Color(1.0, 0.84, 0.56)), lamp, Vector3(0.14, 0.2, 0.4), false)
		_light(lamp - Vector3(0.4, 0, 0), WARM, 2.0, 10.0, true)
	_mountain(first, last)


## Dağın dilimi: iki yamaç ve uçlarda ağzı açık kaya yüzü.
func _mountain(first: bool, last: bool) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ridge := PEAK
	for side in [-1.0, 1.0]:
		var foot := Vector3(side * FOOT, 0, 0)
		var top := Vector3(0, ridge, 0)
		var far := Vector3(0, 0, -LENGTH)
		_quad(tool, foot, top, top + far, foot + far, Vector3(side * ridge, FOOT, 0).normalized())
	for end in [[first, 0.0, 1.0], [last, -LENGTH, -1.0]]:
		if not end[0]:
			continue
		var z := Vector3(0, 0, float(end[1]))
		var out := Vector3(0, 0, float(end[2]))
		var wide := BORE.x + 0.3
		var high := BORE.y + 0.3
		for side in [-1.0, 1.0]:
			var slope_y := ridge * (1.0 - wide / FOOT)
			_quad(tool, Vector3(side * FOOT, 0, 0) + z, Vector3(side * wide, 0, 0) + z, Vector3(side * wide, slope_y, 0) + z, Vector3(side * FOOT, 0, 0) + z, out)
			_quad(tool, Vector3(0, high, 0) + z, Vector3(side * wide, high, 0) + z, Vector3(side * wide, slope_y, 0) + z, Vector3(0, ridge, 0) + z, out)
		_portal(float(end[1]), float(end[2]))
	var hill := MeshInstance3D.new()
	hill.mesh = tool.commit()
	hill.position.y = GROUND - 0.1
	var rock := StandardMaterial3D.new()
	rock.albedo_color = Color(0.42, 0.46, 0.54)
	rock.roughness = 1.0
	rock.cull_mode = BaseMaterial3D.CULL_DISABLED
	hill.material_override = rock
	root.add_child(hill)


func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
	var facing := (b - a).cross(c - a).dot(normal) < 0.0      # Godot'da ön yüz saat yönündedir
	for p in ([a, b, c, a, c, d] if facing else [a, c, b, a, d, c]):
		tool.set_normal(normal)
		tool.add_vertex(p)


## Kesme taştan tünel ağzı ve üstündeki levha.
func _portal(z: float, out: float) -> void:
	var tint := Color(0.92, 0.9, 0.88)
	var face := z + out * 0.6
	for side in [-1, 1]:
		_stone(_at(side * (BORE.x + 1.6), 4.4, face), Vector3(3.0, 8.8, 1.2), tint)
		_stone(_at(side * (BORE.x + 6.4), 2.2, face + out * 1.2), Vector3(6.6, 4.4, 1.2), tint.darkened(0.1))
		box.box("portal", _paint(SNOW), _at(side * (BORE.x + 6.4), 4.5, face + out * 1.2), Vector3(6.8, 0.24, 1.4), false)
	_stone(_at(0, BORE.y + 1.4, face), Vector3(BORE.x * 2.0 + 0.4, 2.4, 1.2), tint)
	box.box("portal", _paint(SNOW), _at(0, 8.95, face), Vector3(12.6, 0.3, 1.5), false)
	box.box("portal", _paint(Color(0.17, 0.22, 0.28)), _at(0, BORE.y + 1.5, face + out * 0.63), Vector3(4.4, 0.9, 0.06), false)
	_sign("TÜNEL · 300 m", _at(0, BORE.y + 1.5, face + out * 0.68), 0.0 if out > 0.0 else PI, 0.032, Color(0.9, 0.88, 0.78), 4.0)
	for side in [-1, 1]:
		var lamp := _at(side * 3.9, 5.2, face + out * 0.9)
		box.box("tunnellamp", DKGreybox.glow(Color(1.0, 0.84, 0.56)), lamp, Vector3(0.24, 0.3, 0.24), false)
		_light(lamp + Vector3(0, 0, out * 0.6), WARM, 1.8, 10.0, true)


# --- Hat boyu ---

## Parçaların kimisinde görünen küçük şeyler. Aynı kilometrede hep aynısı durur.
func roadside(biome: String, rng: RandomNumberGenerator) -> void:
	var kinds: Array = {"steppe": ["fence", "hay", "crossing", "sleepers", "pond", "birches", "wagon", "scarecrow"], "taiga": ["logs", "sleepers", "stumps", "birches", "wagon", "shrine", "drift"],
		"mountain": ["rocks", "rocks", "drift", "shrine", "sleepers", "avalanche"], "industrial": ["pipes", "wagon", "junk", "crossing", "drift", "chimney"]}[biome]
	call("_side_" + str(kinds[rng.randi() % kinds.size()]), rng, 1.0 if rng.randf() < 0.65 else -1.0)


## Kar siperi: rüzgârı kesen eğik tahta çitler.
func _side_fence(rng: RandomNumberGenerator, side: float) -> void:
	for i in 9:
		var z := -4.0 - i * 4.8
		for y in 4:
			box.box("snowfence", _paint(WOOD.lightened(0.08 * (y % 2))), _at(side * 13.0 + rng.randf() * 0.3, 0.45 + y * 0.42, z), Vector3(0.05, 0.2, 4.3), false, Vector3(0, 0, side * 0.2))
		box.box("snowfence", _paint(WOOD), _at(side * 13.3, 0.9, z), Vector3(0.1, 2.0, 0.1), false, Vector3(0, 0, side * 0.35))
	kit.place("kar_yigini", _at(side * 15.4, 0, -14), 0.4, Vector3(2.4, 0.9, 5.0))


func _side_hay(rng: RandomNumberGenerator, side: float) -> void:
	for i in 5:
		var at := _at(side * rng.randf_range(16, 34), 0, -5.0 - i * 9.0)
		var stack := CylinderMesh.new()
		stack.top_radius = 0.35
		stack.bottom_radius = 1.7
		stack.height = 2.6
		stack.radial_segments = 9
		stack.rings = 1
		box.add_mesh("hay", _paint(Color(0.46, 0.39, 0.24)), stack, Transform3D(Basis(), at + Vector3(0, 1.3, 0)))
		stack = stack.duplicate()
		stack.bottom_radius = 1.1
		stack.top_radius = 0.1
		stack.height = 1.2
		box.add_mesh("hay", _paint(SNOW), stack, Transform3D(Basis(), at + Vector3(0, 2.3, 0)))
		box.box("hay", _paint(WOOD), at + Vector3(0, 1.8, 0), Vector3(0.08, 3.6, 0.08), false)


## Hemzemin geçit: iki kollu bariyer, bekleyen kamyon.
func _side_crossing(rng: RandomNumberGenerator, side: float) -> void:
	var z := -25.0
	box.box("road", _paint(Color(0.4, 0.42, 0.46)), _at(0, 0.015, z), Vector3(90, 0.03, 4.6), false)
	box.box("road", _paint(WOOD), _at(0, 0.1, z), Vector3(1.36, 0.1, 4.4), false)
	for way in [-1.0, 1.0]:
		var x: float = way * 4.6
		box.box("gate", _paint(DARK), _at(x, 0.6, z - way * 2.9), Vector3(0.24, 1.2, 0.24), false)
		for i in 9:
			box.box("gate", _paint(Color(0.72, 0.7, 0.64) if i % 2 == 0 else Color(0.55, 0.13, 0.11)), _at(x, 1.05, z - way * 2.9 + way * (0.4 + i * 0.6)), Vector3(0.09, 0.12, 0.6), false)
		box.box("gate", _paint(DARK), _at(x + way * 0.6, 1.4, z + way * 3.4), Vector3(0.09, 2.8, 0.09), false)
		for turn in [-1, 1]:
			box.box("gate", _paint(Color(0.8, 0.78, 0.72)), _at(x + way * 0.6, 2.6, z + way * 3.4), Vector3(0.06, 0.16, 1.2), false, Vector3(turn * 0.6, 0, 0))
		var lamp := _at(x + way * 0.6, 2.0, z + way * 3.4)
		box.box("redlamp", DKDaylight.lamp(Color(1.0, 0.24, 0.15)), lamp, Vector3(0.2, 0.2, 0.2), false)
		kit.halo(lamp, Color(1.0, 0.24, 0.15), 2.2, 0.6)
	kit.place("kamyon", _at(side * 11.0, 0, z - side * 1.1), side * PI * 0.5)
	for dz in [-0.7, 0.7]:
		var beam := _at(side * 7.4, 1.05, z - side * 1.1 + dz)
		box.box("beam", DKDaylight.lamp(Color(1.0, 0.92, 0.7)), beam, Vector3(0.08, 0.2, 0.2), false)
		kit.halo(beam, Color(1.0, 0.86, 0.6), 2.4, 0.6)
	if rng.randf() < 0.7:
		_watcher(_at(side * 7.0, 0, z + 2.0), -side * PI * 0.5, rng)


## Trenin geçişini seyreden biri.
func _watcher(at: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	var role: String = ["driver", "elder", "child", "hunter", "mother"][rng.randi() % 5]
	var person := DKFigure.create(DKFigure.role_look(role, rng), "guard" if role != "child" else "idle")
	person.position = at
	person.rotation.y = yaw
	root.add_child(person)


func _side_sleepers(_rng: RandomNumberGenerator, side: float) -> void:
	for stack in 3:
		for row in 4:
			for i in 5:
				var across := row % 2 == 0
				box.box("sleepers", _paint(WOOD.darkened(0.1 * ((row + i) % 3))), _at(side * (6.2 + (0.0 if across else i * 0.44 - 0.88)), 0.13 + row * 0.22, -12.0 - stack * 3.6 + (i * 0.44 - 0.88 if across else 0.0)), Vector3(2.3, 0.2, 0.26) if across else Vector3(0.26, 0.2, 2.3), false)
		box.box("sleepers", _paint(SNOW), _at(side * 6.2, 0.96, -12.0 - stack * 3.6), Vector3(2.2, 0.12, 2.2), false)


func _side_pond(rng: RandomNumberGenerator, side: float) -> void:
	var ice := CylinderMesh.new()
	ice.top_radius = 11.0
	ice.bottom_radius = 11.0
	ice.height = 0.06
	ice.radial_segments = 18
	box.add_mesh("pond", _paint(Color(0.4, 0.5, 0.58)), ice, Transform3D(Basis.from_scale(Vector3(1, 1, 1.5)), _at(side * 24.0, 0.03, -25)))
	for i in 26:
		var turn := rng.randf() * TAU
		box.box("reeds", _paint(Color(0.45, 0.38, 0.24)), _at(side * 24.0 + cos(turn) * 11.2, 0.6, -25 + sin(turn) * 16.4), Vector3(0.05, 1.3, 0.05), false, Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2)))
	if rng.randf() < 0.6:
		box.box("hole", _paint(Color(0.06, 0.09, 0.12)), _at(side * 19.0, 0.07, -24), Vector3(0.6, 0.02, 0.6), false)
		kit.place("sandik", _at(side * 20.2, 0.03, -24), 0.3)
		var fisher := DKFigure.create(DKFigure.role_look("fisher", rng), "guard")
		fisher.position = _at(side * 19.9, 0.05, -23.1)
		fisher.rotation.y = -side * PI * 0.5
		root.add_child(fisher)


func _side_birches(rng: RandomNumberGenerator, side: float) -> void:
	for i in 9:
		kit.place("hus", _at(side * rng.randf_range(9, 26), 0, -rng.randf_range(3, 47)), rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.8, 1.35))


## Terk edilmiş yük vagonu, kör hatta.
func _side_wagon(rng: RandomNumberGenerator, side: float) -> void:
	for x in [-DKTrainCar.GAUGE, DKTrainCar.GAUGE]:
		box.box("siding", _paint(Color(0.34, 0.2, 0.15)), _at(side * 9.0 + x, 0.1, -25), Vector3(0.07, 0.14, 44), false)
	kit.place("vagon", _at(side * 9.0, 0.2, -20), 0.0 if side > 0.0 else PI)
	if rng.randf() < 0.5:
		kit.place("vagon", _at(side * 9.0, 0.2, -33.5), 0.0)
	kit.place("kar_yigini", _at(side * 7.4, 0, -12), 1.0, Vector3(1.6, 0.8, 1.6))


func _side_scarecrow(rng: RandomNumberGenerator, side: float) -> void:
	var foot := _at(side * 15.0, 0, -22)
	box.box("scarecrow", _paint(WOOD), foot + Vector3(0, 1.1, 0), Vector3(0.09, 2.2, 0.09), false)
	box.box("scarecrow", _paint(Color(0.3, 0.26, 0.22)), foot + Vector3(0, 1.45, 0), Vector3(0.28, 0.8, 0.5), false)
	box.box("scarecrow", _paint(Color(0.3, 0.26, 0.22)), foot + Vector3(0, 1.72, 0), Vector3(0.14, 0.14, 1.8), false)
	box.box("scarecrow", _paint(Color(0.62, 0.52, 0.34)), foot + Vector3(0, 2.1, 0), Vector3(0.26, 0.32, 0.26), false)
	box.box("scarecrow", _paint(DARK), foot + Vector3(0, 2.3, 0), Vector3(0.44, 0.1, 0.44), false)
	for i in 30:
		box.box("stubble", _paint(Color(0.5, 0.42, 0.26)), _at(side * (11.0 + (i % 6) * 2.4), 0.16, -8.0 - (i / 6) * 7.0 + rng.randf()), Vector3(0.04, 0.4, 0.04), false, Vector3(0.2, 0, 0.1))


func _side_logs(_rng: RandomNumberGenerator, side: float) -> void:
	for i in 3:
		kit.place("tomruk_yigini", _at(side * (9.5 + 0.5 * (i % 2)), 0, -9.0 - i * 8.5), 0.08 * (i - 1))


func _side_stumps(rng: RandomNumberGenerator, side: float) -> void:
	for i in 18:
		var at := _at(side * rng.randf_range(7, 26), 0, -rng.randf_range(2, 48))
		var stump := CylinderMesh.new()
		stump.top_radius = 0.24
		stump.bottom_radius = 0.32
		stump.height = 0.6
		stump.radial_segments = 8
		box.add_mesh("stumps", _paint(Color(0.26, 0.19, 0.13)), stump, Transform3D(Basis(), at + Vector3(0, 0.3, 0)))
		box.box("stumps", _paint(SNOW), at + Vector3(0, 0.62, 0), Vector3(0.36, 0.07, 0.36), false)
	kit.place("odun", _at(side * 8.0, 0, -24), 0.4)


## Yol kenarı ikonluğu: küçük çatılı direk, içinde mum.
func _side_shrine(_rng: RandomNumberGenerator, side: float) -> void:
	var foot := _at(side * 6.6, 0, -26)
	box.box("shrine", _paint(WOOD), foot + Vector3(0, 0.75, 0), Vector3(0.14, 1.5, 0.14), false)
	box.box("shrine", _paint(WOOD.lightened(0.1)), foot + Vector3(0, 1.7, 0), Vector3(0.4, 0.5, 0.5), false)
	for turn in [-1, 1]:
		box.box("shrine", _paint(WOOD), foot + Vector3(0, 2.06, turn * 0.17), Vector3(0.56, 0.05, 0.46), false, Vector3(turn * 0.6, 0, 0))
	box.box("candle", DKDaylight.lamp(Color(1.0, 0.66, 0.3)), foot + Vector3(-side * 0.21, 1.66, 0), Vector3(0.03, 0.24, 0.2), false)
	kit.halo(foot + Vector3(-side * 0.3, 1.66, 0), Color(1.0, 0.62, 0.28), 1.8, 0.6)


func _side_drift(rng: RandomNumberGenerator, side: float) -> void:
	for i in 7:
		kit.place("kar_yigini", _at(side * rng.randf_range(4.6, 13.0), -0.1, -4.0 - i * 6.6), rng.randf() * TAU, Vector3(rng.randf_range(1.6, 3.0), rng.randf_range(0.8, 1.6), rng.randf_range(2.0, 3.6)))


func _side_rocks(rng: RandomNumberGenerator, side: float) -> void:
	for i in 14:
		var size := rng.randf_range(1.2, 5.5)
		box.box("rocks", _paint(ROCK.lightened(rng.randf() * 0.12)), _at(side * (6.0 + size * 0.5 + rng.randf() * 12.0), size * 0.25, -rng.randf_range(2, 48)), Vector3(size, size * 0.9, size * 0.8), false, Vector3(rng.randf() * 2.0, rng.randf() * 3.0, rng.randf()))


## Çığ siperi: hattın üstüne uzanan eğik beton çatı.
func _side_avalanche(_rng: RandomNumberGenerator, _side: float) -> void:
	for i in 7:
		var z := -5.0 - i * 6.5
		box.box("gallery", _paint(Color(0.36, 0.36, 0.38)), _at(3.7, 2.7, z), Vector3(0.6, 5.4, 0.8), false)
		box.box("gallery", _paint(Color(0.36, 0.36, 0.38)), _at(-3.7, 3.2, z), Vector3(0.6, 6.4, 0.8), false)
	box.box("gallery", _paint(Color(0.4, 0.4, 0.42)), _at(0, 6.1, -24.5), Vector3(9.4, 0.5, 41), false, Vector3(0, 0, -0.13))
	box.box("gallery", _paint(SNOW), _at(0, 6.5, -24.5), Vector3(9.2, 0.4, 40.6), false, Vector3(0, 0, -0.13))
	box.box("gallery", _paint(ROCK), _at(-8.6, 3.0, -24.5), Vector3(9.0, 9.0, 44), false, Vector3(0, 0, -0.5))


func _side_pipes(_rng: RandomNumberGenerator, side: float) -> void:
	for y in [1.5, 2.3]:
		var pipe := CylinderMesh.new()
		pipe.top_radius = 0.3
		pipe.bottom_radius = 0.3
		pipe.height = LENGTH
		pipe.radial_segments = 9
		box.add_mesh("pipes", _paint(Color(0.4, 0.38, 0.34)), pipe, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), _at(side * 8.0, y, -25)))
	for i in 8:
		box.box("pipes", _paint(DARK), _at(side * 8.0, 1.3, -3.0 - i * 6.3), Vector3(0.9, 2.7, 0.16), false)
		box.box("pipes", _paint(SNOW), _at(side * 8.0, 2.62, -3.0 - i * 6.3), Vector3(0.4, 0.08, 5.0), false)


func _side_junk(rng: RandomNumberGenerator, side: float) -> void:
	for i in 12:
		kit.place(["varil", "sandik", "varil"][i % 3], _at(side * rng.randf_range(6, 14), 0, -rng.randf_range(4, 46)), rng.randf() * TAU)
	kit.place("kamyon", _at(side * 17.0, -0.3, -24), 0.9)
	kit.place("tas_yigini", _at(side * 26.0, 0, -30), rng.randf())


func _side_chimney(_rng: RandomNumberGenerator, side: float) -> void:
	kit.place("fabrika", _at(side * 44.0, 0, -25), 0.0 if side > 0.0 else PI)
	kit.place("baca", _at(side * 48.0, 0, -8))
	kit.halo(_at(side * 48.0, 26, -8), Color(1.0, 0.36, 0.12), 9.0, 0.3)
	for z in [-6.0, -2.0, 2.0, 6.0]:
		box.box("plantfire", DKDaylight.lamp(Color(1.0, 0.42, 0.12), Color(0.5, 0.28, 0.18)), _at(side * 38.0, 4.9, -25 + z), Vector3(0.16, 1.5, 2.2), false)


## Ufuktaki sırtlar: dağ bölümünde iki yanda, taygada alçak tepeler.
func ridge(biome: String, rng: RandomNumberGenerator) -> void:
	var tall := {"mountain": 58.0, "taiga": 20.0}.get(biome, 0.0) as float
	if tall == 0.0:
		return
	for side in [-1.0, 1.0]:
		for i in 2:
			var hill := PrismMesh.new()
			hill.size = Vector3(rng.randf_range(60, 95), tall * rng.randf_range(0.55, 1.1), rng.randf_range(50, 80))
			hill.left_to_right = rng.randf_range(0.3, 0.7)
			var at := _at(side * (118.0 + i * 26.0), hill.size.y * 0.5 - 1.0, -rng.randf() * LENGTH)
			box.add_mesh("ridge%d%d" % [i, int(side)], _paint(Color(0.34, 0.38, 0.46).darkened(0.08 * i)), hill, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.5, 0.5)), at))


# --- Köyler ---

## Dokuz kütük ev. lit false iken pencereler karanlık, bacalar sönüktür. Döndürdüğü: tüten bacaların yeri.
func settlement(title: String, biome: String, lit: bool) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(title)
	var chimneys: Array = []
	for i in 9:
		var at := _at(rng.randf_range(13, 40), 0, -30.0 + i * 7.6 + rng.randf_range(-1, 1))
		var size := rng.randf_range(0.8, 1.05)
		var home := lit and rng.randf() < 0.85
		if biome == "industrial":
			_barrack(at, home, i)
			if home:
				chimneys.append(at + Vector3(2.0, 4.6, 0))
			continue
		var spot := Transform3D(Basis(Vector3.UP, rng.randf_range(-0.25, 0.25)) * Basis.from_scale(Vector3.ONE * size), at)
		kit.place_at("ev", spot)
		_house_windows(spot, home)
		if home:
			chimneys.append(spot * Vector3(3.4, 6.6, 0.9))
	match biome:
		"steppe":
			_side_birches_at(rng, 5)
			kit.place("at", _at(9.0, 0, 9), -0.4)
			kit.place("kizak", _at(9.9, 0, 12.0), -0.4)
			_well(_at(9.5, 0, -14.0))
			if rng.randf() < 0.5:
				kit.place("su_kulesi", _at(30, 0, 36), 0.6, Vector3.ONE * 0.85)
		"taiga":
			for i in 12:
				kit.place("cam", _at(rng.randf_range(18, 48), 0, rng.randf_range(-40, 44)), rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.7, 1.2))
			kit.place("tomruk_yigini", _at(9.6, 0, 14.0), 0.1)
			_well(_at(9.5, 0, -14.0))
		"mountain":
			for i in 3:
				kit.place("tas_yigini", _at(rng.randf_range(14, 40), 0, -38.0 + i * 38.0), rng.randf() * TAU, Vector3.ONE * 0.6)
			kit.place("odun", _at(9.0, 0, 6.0), 0.2)
		"industrial":
			kit.place("kamyon", _at(9.6, 0, 10.0), 0.2)
			kit.place("baca", _at(46, 0, 20))
	for i in 7:
		var z := -20.0 + i * 5.0
		box.box("villagefence", _paint(WOOD), _at(7.4, 0.5, z), Vector3(0.09, 1.0, 0.09), false)
		if i < 6:
			for y in [0.4, 0.8]:
				box.box("villagefence", _paint(WOOD.lightened(0.05)), _at(7.4, y, z + 2.5), Vector3(0.05, 0.08, 5.0), false, Vector3(0.02 * (i % 3 - 1), 0, 0))
	box.box("nameboard", _paint(Color(0.2, 0.19, 0.18)), _at(6.0, 0.92, 32), Vector3(0.12, 1.85, 0.12), false)
	box.box("nameboard", _paint(Color(0.7, 0.7, 0.68)), _at(6.0, 2.1, 32), Vector3(1.9, 0.5, 0.08), false)
	_sign(title.to_upper(), _at(6.0, 2.1, 32.05), 0.0, 0.022, Color(0.06, 0.06, 0.07), 1.7)
	if lit:
		var lamp := _at(10, 3.2, -4)
		box.box("nameboard", _paint(DARK), _at(10, 1.6, -4), Vector3(0.12, 3.2, 0.12), false)
		box.box("lamp", DKDaylight.lamp(WARM), lamp, Vector3(0.4, 0.18, 0.3), false)
		kit.halo(lamp, WARM, 2.6, 0.7)
		_light(lamp - Vector3(0, 0.3, 0), WARM, 2.2, 12.0)
		_watcher(_at(8.4, 0, -2.2), -PI * 0.5, rng)
		_watcher(_at(8.7, 0, -6.4), -PI * 0.4, rng)
	return chimneys


func _side_birches_at(rng: RandomNumberGenerator, count: int) -> void:
	for i in count:
		kit.place("hus", _at(rng.randf_range(11, 40), 0, rng.randf_range(-38, 40)), rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.8, 1.2))


func _house_windows(spot: Transform3D, lit: bool) -> void:
	for z in [-1.9, 0.0, 1.9]:
		var pane := BoxMesh.new()
		pane.size = Vector3(0.06, 1.24, 0.94)
		box.add_mesh("housepane%s" % lit, DKDaylight.lamp(WARM if lit else Color(0.03, 0.035, 0.05), Color(0.24, 0.26, 0.28)), pane, spot * Transform3D(Basis.IDENTITY, Vector3(0.09, 1.65, z)))
		for bar in [[Vector3(0.05, 1.24, 0.05), 1.65], [Vector3(0.05, 0.05, 0.94), 1.85]]:
			var mesh := BoxMesh.new()
			mesh.size = bar[0]
			box.add_mesh("housebar", _paint(Color(0.6, 0.62, 0.6)), mesh, spot * Transform3D(Basis.IDENTITY, Vector3(0.05, bar[1], z)))
	if lit:
		kit.halo(spot * Vector3(-0.3, 1.6, 0), Color(1.0, 0.66, 0.3), 6.0, 0.3)


## Uzun işçi barakası.
func _barrack(at: Vector3, lit: bool, index: int) -> void:
	var wall := Color(0.3, 0.29, 0.28).lightened(0.04 * (index % 3))
	box.box("barrack%d" % index, _paint(wall), at + Vector3(2.0, 1.4, 0), Vector3(4.0, 2.8, 6.6), false)
	for side in [-1, 1]:
		box.box("barrack%d" % index, _paint(SNOW), at + Vector3(2.0 + side * 1.08, 3.2, 0), Vector3(2.4, 0.16, 7.0), false, Vector3(0, 0, -side * 0.38))
	box.box("barrack%d" % index, _paint(wall.darkened(0.3)), at + Vector3(2.0, 3.8, 1.6), Vector3(0.4, 1.4, 0.4), false)
	for z in [-2.2, -0.7, 0.8, 2.3]:
		box.box("housepane%s" % lit, DKDaylight.lamp(WARM if lit else Color(0.03, 0.035, 0.05), Color(0.24, 0.26, 0.28)), at + Vector3(-0.02, 1.5, z), Vector3(0.06, 0.8, 0.7), false)
	if lit:
		kit.halo(at + Vector3(-0.3, 1.5, 0), Color(1.0, 0.66, 0.3), 5.0, 0.26)


func _well(foot: Vector3) -> void:
	for i in 4:
		for turn in 2:
			for side in [-1, 1]:
				var size := Vector3(1.3, 0.2, 0.16) if turn == 0 else Vector3(0.16, 0.2, 1.3)
				box.box("well", _paint(WOOD.lightened(0.06 * (i % 2))), foot + Vector3(0.0 if turn == 0 else side * 0.56, 0.1 + i * 0.2, side * 0.56 if turn == 0 else 0.0), size, false)
	for side in [-1, 1]:
		box.box("well", _paint(WOOD), foot + Vector3(0, 1.1, side * 0.6), Vector3(0.1, 2.2, 0.1), false)
		box.box("well", _paint(SNOW), foot + Vector3(side * 0.42, 2.26, 0), Vector3(1.0, 0.1, 1.7), false, Vector3(0, 0, -side * 0.5))
	box.box("well", _paint(WOOD.darkened(0.2)), foot + Vector3(0, 1.4, 0), Vector3(0.18, 0.18, 1.2), false)


# --- İsteğe bağlı duraklar ---

func stop(id: String, title: String, line: String) -> void:
	call({"STOP_OLD_POSTBOX": "_stop_postbox", "STOP_STEPPE_SCENIC": "_stop_scenic", "STOP_LOG_CABIN_1977": "_stop_cabin", "STOP_WOODEN_TOY": "_stop_toy", "STOP_PHONE_BOOTH": "_stop_phone", "STOP_VIADUCT_VIEW": "_stop_view",
		"STOP_FROZEN_WAITROOM": "_stop_waitroom", "STOP_SIGNAL_BOOTH": "_stop_signal", "LM_SIGNAL_BOX_1977": "_stop_signal_box"}[id], title, line)


## Durağın mavi levhası, rayın yanında.
func _stop_sign(title: String, z: float) -> void:
	box.box("stopsign", _paint(DARK), _at(4.2, 0.98, z), Vector3(0.09, 1.97, 0.09), false)
	box.box("stopsign", _paint(Color(0.17, 0.22, 0.28)), _at(4.2, 2.2, z), Vector3(2.2, 0.46, 0.06), false)
	for face in [0.0, PI]:
		_sign(title, _at(4.2, 2.2, z + (0.045 if face == 0.0 else -0.045)), face, 0.018, Color(0.9, 0.88, 0.78), 2.0)


func _lantern(at: Vector3, color := WARM, energy := 1.6) -> void:
	box.box("lamp", DKDaylight.lamp(color), at, Vector3(0.2, 0.24, 0.2), false)
	kit.halo(at, color, 2.4, 0.65)
	_light(at, color, energy, 9.0)


func _stop_postbox(title: String, line: String) -> void:
	_stop_sign(title, 3.0)
	var foot := _at(6.4, 0, -1.0)
	box.box("postbox", _paint(DARK), foot + Vector3(0, 0.5, 0), Vector3(0.1, 1.0, 0.1), false)
	box.box("postbox", _paint(Color(0.2, 0.32, 0.5)), foot + Vector3(0, 1.3, 0), Vector3(0.4, 0.7, 0.55), true)
	box.box("postbox", _paint(SNOW), foot + Vector3(0, 1.69, 0), Vector3(0.44, 0.1, 0.6), false)
	box.box("postbox", _paint(DARK), foot + Vector3(-0.205, 1.45, 0), Vector3(0.02, 0.05, 0.36), false)
	_sign("POSTA", foot + Vector3(-0.21, 1.2, 0), -PI * 0.5, 0.0085, Color(0.86, 0.84, 0.74), 0.46)
	kit.place("bank", _at(7.2, 0, 1.8), 0.0)
	_lantern(_at(6.4, 2.7, -2.4))
	box.box("postbox", _paint(DARK), _at(6.4, 1.3, -2.4), Vector3(0.09, 2.6, 0.09), false)
	look_at(foot + Vector3(0, 1.3, 0), Vector3(0.5, 0.9, 0.65), title, line)


func _stop_scenic(title: String, line: String) -> void:
	_stop_sign(title, 4.0)
	for i in 5:
		box.box("scenic", _paint(WOOD), _at(10.0, 0.5, -4.0 + i * 2.0), Vector3(0.1, 1.0, 0.1), false)
	box.box("scenic", _paint(WOOD.lightened(0.1)), _at(10.0, 0.95, 0), Vector3(0.12, 0.08, 8.4), false)
	kit.place("bank", _at(8.4, 0, 0), PI)
	box.box("scenic", _paint(Color(0.5, 0.42, 0.28)), _at(9.4, 1.5, 3.2), Vector3(0.06, 0.7, 1.5), false, Vector3(0, 0.3, 0))
	box.box("scenic", _paint(WOOD), _at(9.4, 0.57, 3.2), Vector3(0.09, 1.15, 0.09), false)
	_sign("GÜZEL MANZARA\n→", _at(9.36, 1.5, 3.19), -PI * 0.5 + 0.3, 0.012, Color(0.12, 0.09, 0.07), 1.3)
	look_at(_at(9.4, 1.4, 3.2), Vector3(0.4, 1.0, 1.6), title, line)


func _cabin(at: Vector3, lit: bool) -> void:
	var spot := Transform3D(Basis.from_scale(Vector3.ONE * 0.8), at)
	kit.place_at("ev", spot)
	_house_windows(spot, lit)


func _stop_cabin(title: String, line: String) -> void:
	_stop_sign(title, 6.0)
	_cabin(_at(9.0, 0, 0), false)
	kit.place("odun", _at(8.0, 0, 4.6), 0.1)
	for step in 6:
		box.box("ladder", _paint(WOOD), _at(12.0, 0.5 + step * 0.6, -4.8), Vector3(0.6, 0.06, 0.08), false)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			box.box("ladder", _paint(WOOD), _at(12.0 + x, 2.2, -6.2 + z), Vector3(0.14, 4.4, 0.14), false)
	box.box("ladder", _paint(WOOD.lightened(0.1)), _at(12.0, 4.4, -6.2), Vector3(2.6, 0.12, 2.6), false)
	box.box("ladder", _paint(SNOW), _at(12.0, 6.4, -6.2), Vector3(2.8, 0.14, 2.8), false)
	look_at(_at(8.8, 1.4, 0), Vector3(1.0, 2.4, 5.4), title, line)


func _stop_toy(title: String, line: String) -> void:
	_stop_sign(title, 5.0)
	_cabin(_at(8.6, 0, 0), true)
	# Pencere önündeki tahta tren
	var sill := _at(8.46, 0.98, 0.0)
	box.box("toy", _paint(WOOD.lightened(0.12)), sill, Vector3(0.26, 0.05, 0.9), false)
	for i in 3:
		var z := -0.28 + i * 0.24
		box.box("toy", _paint([Color(0.6, 0.18, 0.13), Color(0.24, 0.42, 0.3), Color(0.7, 0.56, 0.24)][i]), sill + Vector3(-0.02, 0.1, z), Vector3(0.1, 0.11, 0.2), false)
		for dz in [-0.06, 0.06]:
			box.box("toy", _paint(PALE_WHEEL if i == 1 and dz > 0.0 else DARK), sill + Vector3(-0.08, 0.05, z + dz), Vector3(0.02, 0.06, 0.06), false)
	look_at(sill + Vector3(0, 0.3, 0), Vector3(0.7, 1.2, 1.4), title, line)


const PALE_WHEEL := Color(0.78, 0.66, 0.44)


func _stop_phone(title: String, line: String) -> void:
	_stop_sign(title, 3.4)
	var foot := _at(6.8, 0, 0)
	var red := _paint(Color(0.45, 0.13, 0.11))
	for x in [-0.46, 0.46]:
		for z in [-0.46, 0.46]:
			box.box("booth", red, foot + Vector3(x, 1.15, z), Vector3(0.08, 2.3, 0.08), false)
	box.box("booth", red, foot + Vector3(0, 0.3, 0), Vector3(0.98, 0.6, 0.98), true)
	box.box("booth", red, foot + Vector3(0, 2.34, 0), Vector3(1.04, 0.3, 1.04), false)
	box.box("booth", _paint(SNOW), foot + Vector3(0, 2.56, 0), Vector3(1.0, 0.16, 1.0), false)
	box.box("boothlight", DKDaylight.lamp(Color(0.82, 0.74, 0.5), Color(0.3, 0.32, 0.33)), foot + Vector3(0, 1.4, 0), Vector3(0.86, 1.6, 0.86), false)
	box.box("booth", _paint(DARK), foot + Vector3(-0.44, 1.5, 0), Vector3(0.03, 0.4, 0.26), false)
	_sign("TELEFON", foot + Vector3(-0.53, 2.34, 0), -PI * 0.5, 0.0115, Color(0.94, 0.9, 0.8), 0.9)
	kit.halo(foot + Vector3(-0.7, 1.4, 0), WARM, 4.0, 0.4)
	_light(foot + Vector3(-1.2, 1.7, 0), WARM, 1.6, 7.0)
	look_at(foot + Vector3(0, 1.3, 0), Vector3(1.1, 2.4, 1.1), title, line)


func _stop_view(title: String, line: String) -> void:
	_stop_sign(title, 3.0)
	for i in 8:
		box.box("rail", _paint(DARK), _at(8.6, 0.55, 5.0 - i * 1.6), Vector3(0.07, 1.1, 0.07), false)
	for y in [0.55, 1.08]:
		box.box("rail", _paint(DARK), _at(8.6, y, -0.6), Vector3(0.05, 0.05, 11.4), false)
	kit.place("bank", _at(7.0, 0, -2.0), PI)
	_side_rocks_near()
	_lantern(_at(6.0, 2.7, 1.2))
	box.box("rail", _paint(DARK), _at(6.0, 1.3, 1.2), Vector3(0.09, 2.6, 0.09), false)
	look_at(_at(8.6, 0.8, -0.6), Vector3(0.3, 1.2, 8.0), title, line)


func _side_rocks_near() -> void:
	for i in 7:
		box.box("viewrocks", _paint(ROCK.lightened(0.03 * i)), _at(12.0 + 1.6 * (i % 3), 0.7, -8.0 + i * 2.6), Vector3(2.6, 2.2, 2.4), false, Vector3(0.4 * i, 0.7 * i, 0.3))


func _stop_waitroom(title: String, line: String) -> void:
	_stop_sign(title, 6.4)
	var foot := _at(9.5, 0, 0)
	var wall := _paint(Color(0.34, 0.38, 0.38))
	box.box("waitroom", _paint(Color(0.4, 0.42, 0.45)), foot + Vector3(0, 0.08, 0), Vector3(4.4, 0.16, 7.6), false)
	box.box("waitroom", wall, foot + Vector3(2.1, 1.6, 0), Vector3(0.14, 3.0, 7.4))
	for side in [-1, 1]:
		box.box("waitroom", wall, foot + Vector3(0, 1.6, side * 3.7), Vector3(4.2, 3.0, 0.14))
	box.box("waitroom", _paint(SNOW), foot + Vector3(0, 3.25, 0), Vector3(4.8, 0.3, 8.0), false)
	for z in [-3.6, -1.2, 1.2, 3.6]:
		box.box("waitroom", wall, foot + Vector3(-2.1, 1.6, z), Vector3(0.14, 3.0, 0.14), false)
	for z in [-1.8, 1.0]:
		kit.place("bank", foot + Vector3(1.4, 0.16, z), 0.0)
	box.box("iron", _paint(DARK), foot + Vector3(-0.3, 0.6, 2.9), Vector3(0.5, 0.9, 0.5), false)
	for i in 3:
		box.box("ice", _paint(Color(0.6, 0.7, 0.78)), foot + Vector3(-0.8, 0.22, 2.3 + i * 0.16), Vector3(0.07, 0.11, 0.07), false)
	for i in 12:      # saçaktaki buzlar
		box.box("ice", _paint(Color(0.62, 0.72, 0.8)), foot + Vector3(-2.35, 2.9 - 0.15 * (i % 4), -3.6 + i * 0.65), Vector3(0.06, 0.4 + 0.3 * (i % 4), 0.06), false)
	_light(foot + Vector3(0, 2.4, 0), Color(0.5, 0.7, 1.0), 1.0, 6.0)
	look_at(foot + Vector3(1.2, 0.8, 0), Vector3(1.4, 1.2, 5.0), title, line)


func _semaphore(foot: Vector3, clear: bool) -> void:
	box.box("semaphore", _paint(DARK), foot + Vector3(0, 2.7, 0), Vector3(0.14, 5.4, 0.14), false)
	box.box("semaphore", _paint(Color(0.62, 0.16, 0.12)), foot + Vector3(-0.62, 5.0 if not clear else 5.35, 0), Vector3(1.3, 0.24, 0.05), false, Vector3(0, 0, 0.0 if not clear else -0.7))
	var lamp := Color(0.35, 1.0, 0.5) if clear else Color(1.0, 0.24, 0.15)
	box.box("semlamp%s" % clear, DKDaylight.lamp(lamp), foot + Vector3(0.18, 5.0, 0), Vector3(0.18, 0.2, 0.2), false)
	kit.halo(foot + Vector3(0.18, 5.0, 0.2), lamp, 2.4, 0.7)


func _stop_signal(title: String, line: String) -> void:
	_stop_sign(title, 4.6)
	kit.place("kulube", _at(7.0, 0, 0))
	_semaphore(_at(3.9, 0, -4.0), true)
	for i in 3:
		box.box("levers", _paint(Color(0.5, 0.2, 0.15)), _at(5.4, 0.55, 1.7 + i * 0.3), Vector3(0.05, 1.1, 0.05), false, Vector3(0, 0, 0.3 - 0.3 * i))
	box.box("levers", _paint(DARK), _at(5.4, 0.12, 2.0), Vector3(0.5, 0.24, 1.2), false)
	look_at(_at(5.4, 0.7, 2.0), Vector3(0.9, 1.4, 1.4), title, line)
	look_at(_at(7.0, 1.3, 0), Vector3(1.8, 2.6, 1.8), title, line)


## 1977'de kalmış sinyal kulübesi: iki katlı, üstü camlı.
func _stop_signal_box(title: String, line: String) -> void:
	var foot := _at(8.4, 0, 0)
	_stone(foot + Vector3(0, 1.5, 0), Vector3(3.6, 3.0, 4.6), Color(0.9, 0.86, 0.82))
	box.box("signalbox", _paint(WOOD.lightened(0.08)), foot + Vector3(0, 3.5, 0), Vector3(3.9, 1.0, 4.9))
	box.box("signalbox", _paint(WOOD.darkened(0.2)), foot + Vector3(0, 5.3, 0), Vector3(3.9, 0.3, 4.9), false)
	box.box("signalbox", _paint(SNOW), foot + Vector3(0, 5.56, 0), Vector3(4.4, 0.24, 5.4), false)
	for x in [-1.9, 1.9]:
		for z in [-2.4, -0.8, 0.8, 2.4]:
			box.box("signalbox", _paint(WOOD), foot + Vector3(x, 4.6, z), Vector3(0.12, 1.3, 0.12), false)
	box.box("signalglow", DKDaylight.lamp(Color(0.42, 0.3, 0.15), Color(0.2, 0.22, 0.24)), foot + Vector3(0, 4.6, 0), Vector3(3.6, 1.1, 4.6), false)
	box.box("calendar", _paint(Color(0.82, 0.78, 0.66)), foot + Vector3(-1.82, 4.62, 0.0), Vector3(0.02, 0.62, 0.5), false)
	_sign("ŞUBAT\n1977", foot + Vector3(-1.84, 4.62, 0.0), -PI * 0.5, 0.0085, Color(0.5, 0.12, 0.1), 0.44)
	_semaphore(_at(3.9, 0, -9.0), false)
	look_at(foot + Vector3(0, 2.6, 0), Vector3(3.8, 5.2, 4.8), title, line)
