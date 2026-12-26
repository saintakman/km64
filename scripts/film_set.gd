class_name DKFilmSet
extends Node3D
## Açılış filminin platosu: memurun derme çatma evi ve devletin filmindeki güneşli ülke.
## DKNewsreel bunu ayrı bir dünyada (SubViewport) kurar; oyunun gökyüzüne, garlarına ve hızına dokunmaz.
## Çekimin hangi platoda geçtiğini ve kimin ne yaptığını data/newsreel.json söyler: "set" ve "act".

const HERO := {"model": "memur", "head": 2}            ## oyuncunun canlandırdığı adam
const FAMILY := preload("res://assets/items/aile.png")
const ROOM := Vector3(4.6, 2.35, 3.8)
const DOOR := Vector2(1.15, 0.95)                      ## kapının ortası (x) ve eni
const TABLE := Vector3(-0.95, 0.74, 0.1)
const LAND := Vector3(0, 0, 400)                       ## güneşli ülkenin yeri: iki plato birbirini görmez
const SKIES := {
	"home": {"sky": Color(0.03, 0.045, 0.08), "ambient": Color(0.42, 0.5, 0.68), "energy": 0.5, "sun": 0.12, "sun_color": Color(0.55, 0.66, 1.0), "angle": Vector3(-0.7, 0.6, 0)},
	"land": {"sky": Color(0.36, 0.66, 0.95), "ambient": Color(0.86, 0.92, 1.0), "energy": 0.72, "sun": 1.15, "sun_color": Color(1.0, 0.93, 0.76), "angle": Vector3(-0.75, 0.75, 0)},
}
const GRASS := Color(0.36, 0.62, 0.24)
const WHITE := Color(0.94, 0.92, 0.86)
const GOLD := Color(0.95, 0.74, 0.28)
const RED := Color(0.82, 0.14, 0.12)
const HOUSES := [Color(0.95, 0.76, 0.36), Color(0.55, 0.77, 0.88), Color(0.93, 0.6, 0.52), Color(0.72, 0.85, 0.6), Color(0.96, 0.92, 0.8)]
const PEOPLE := ["citizen", "mother", "student", "worker", "nurse", "teacher", "office", "elder"]
const PLATFORM := -0.25
const LEVEL := -1.15                                   ## güneşli ülkenin yeri, rayın altı

var _data: DKDataLoader
var _rng := RandomNumberGenerator.new()
var _environment := Environment.new()
var _sun := DirectionalLight3D.new()
var _home := Node3D.new()
var _land := Node3D.new()
var _door: Node3D
var _hero: DKFigure
var _officer: DKFigure
var _paper: Node3D            ## memurun elindeki görev emri
var _order: Node3D            ## subayın elindeki
var _snow: CPUParticles3D
var _train: DKTrainCar
var _drive: DKTrainDrive
var _pace := 0.0
var _flags: Array[Node3D] = []
var _time := 0.0


func _init(data: DKDataLoader) -> void:
	_data = data
	_rng.seed = 1987


## Parça parça kurulur: her adımdan sonra bir kare geçer, perdedeki karlanma takılmaz.
func build() -> void:
	var world := WorldEnvironment.new()
	_environment.background_mode = Environment.BG_COLOR
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment = _environment
	add_child(world)
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 60.0
	add_child(_sun)
	add_child(_home)
	_land.position = LAND
	add_child(_land)
	for step in [_build_room, _build_furniture, _build_street, _build_people, _build_field, _build_train, _build_palace, _build_village, _build_crowd]:
		step.call()
		await get_tree().process_frame
	show_set("home")


func show_set(plateau: String) -> void:
	var look: Dictionary = SKIES[plateau]
	_home.visible = plateau == "home"
	_land.visible = plateau == "land"
	_environment.background_color = look["sky"]
	_environment.ambient_light_color = look["ambient"]
	_environment.ambient_light_energy = look["energy"]
	_sun.light_energy = look["sun"]
	_sun.light_color = look["sun_color"]
	_sun.rotation = look["angle"]


## Çekim başlarken herkes yerini alır.
func pose(shot: Dictionary) -> void:
	show_set(shot["set"])
	_pace = float(shot.get("speed", 0.0))
	_train.position.z = float(shot.get("train", 0.0))
	match str(shot.get("act", "")):
		"street":
			_officer.position = Vector3(2.0, 0, -7.4)
			_officer.go_to([Vector3(DOOR.x, 0, -2.8)])
		"alone":
			_place_hero("sit", TABLE + Vector3(-0.72, -DKFigure.HIP - 0.27, 0.05), PI * 0.5)
		"knock":
			_place_hero("idle", Vector3(-0.55, 0, 0.75), 2.4)
			_officer.go_to([])
			_officer.position = Vector3(DOOR.x, 0, -2.55)
			_officer.rotation.y = 0.0
		"officer":
			_place_hero("idle", Vector3(0.35, 0, 0.35), 2.7)
			_officer.go_to([])
			_officer.position = Vector3(DOOR.x, 0, -2.55)
			_officer.rotation.y = -0.2
			_officer.mode = "hold"
			_order.visible = true
			create_tween().tween_property(_door, "rotation:y", 1.75, 0.9).set_trans(Tween.TRANS_SINE)
		"reads":
			_door.rotation.y = 0.0
			_officer.visible = false
			_place_hero("hold", Vector3(-0.1, 0, 0.35), 2.75)
			_paper.visible = true


func _process(delta: float) -> void:
	_time += delta
	if _train != null:
		_train.position.z -= _pace / 3.6 * delta
	for i in _flags.size():
		_flags[i].rotation.y = sin(_time * 2.1 + i * 0.9) * 0.22


func _paint(color: Color, grain := 0.035) -> StandardMaterial3D:
	return DKGreybox.paint(color, grain)


func _light(root: Node3D, at: Vector3, color: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.position = at
	root.add_child(light)


func _figure(root: Node3D, role: String, at: Vector3, yaw: float, mode := "idle", extra := {}) -> DKFigure:
	var figure := DKFigure.create(DKFigure.role_look(role, _rng).merged(extra, true), mode)
	figure.position = at
	figure.rotation.y = yaw
	root.add_child(figure)
	return figure


# --- Memurun evi ---

## Tek göz oda: çatlak sıva, eğri tahtalar, gazeteyle tıkanmış pencere. Kapı kuzey duvarındadır (-Z).
func _build_room() -> void:
	var box := DKGreybox.new(_home)
	var kit := DKStationKit.new(_home)
	var half := ROOM * 0.5
	var dirty := Color(0.62, 0.6, 0.52)
	for i in 16:
		var x := -half.x + (i + 0.5) * ROOM.x / 16.0
		box.box("floor", _paint(Color(0.27, 0.19, 0.13).lightened(_rng.randf() * 0.09)), Vector3(x, -0.03 + _rng.randf() * 0.012, 0), Vector3(ROOM.x / 16.0 - 0.012, 0.06, ROOM.z), false)
	# Duvarlar dışarıdan tahta, içeriden sıvadır
	var left := DOOR.x - DOOR.y * 0.5
	var right := DOOR.x + DOOR.y * 0.5
	kit.panel(DKStationKit.SIVA, Vector3(-half.x, 0, -half.z), Vector3(left + half.x, 0, 0), Vector3(0, ROOM.y, 0), dirty, 0.5)
	kit.panel(DKStationKit.SIVA, Vector3(right, 0, -half.z), Vector3(half.x - right, 0, 0), Vector3(0, ROOM.y, 0), dirty, 0.5)
	kit.panel(DKStationKit.SIVA, Vector3(left, 2.05, -half.z), Vector3(DOOR.y, 0, 0), Vector3(0, ROOM.y - 2.05, 0), dirty)
	kit.panel(DKStationKit.SIVA, Vector3(half.x, 0, -half.z), Vector3(0, 0, ROOM.z), Vector3(0, ROOM.y, 0), dirty, 0.45)
	kit.panel(DKStationKit.SIVA, Vector3(half.x, 0, half.z), Vector3(-ROOM.x, 0, 0), Vector3(0, ROOM.y, 0), dirty, 0.45)
	for span in [[half.z, 0.6, 0.0, ROOM.y], [-0.4, -half.z, 0.0, ROOM.y], [0.6, -0.4, 0.0, 1.0], [0.6, -0.4, 1.8, ROOM.y]]:
		kit.panel(DKStationKit.SIVA, Vector3(-half.x, span[2], span[0]), Vector3(0, 0, span[1] - span[0]), Vector3(0, span[3] - span[2], 0), dirty, 0.55)
	kit.finish()
	var wall := _paint(Color(0.24, 0.2, 0.17), 0.06)
	box.wall_along_x("shell", wall, -half.z - 0.08, 0.14, Vector2(-half.x - 0.15, half.x + 0.15), Vector2(0, ROOM.y), [[left, right, 0.0, 2.05]])
	box.wall_along_x("shell", wall, half.z + 0.08, 0.14, Vector2(-half.x - 0.15, half.x + 0.15), Vector2(0, ROOM.y))
	box.wall_along_z("shell", wall, -half.x - 0.08, 0.14, Vector2(-half.z, half.z), Vector2(0, ROOM.y), [[-0.4, 0.6, 1.0, 1.8]])
	box.wall_along_z("shell", wall, half.x + 0.08, 0.14, Vector2(-half.z, half.z), Vector2(0, ROOM.y))
	box.box("ceiling", _paint(Color(0.3, 0.26, 0.21), 0.07), Vector3(0, ROOM.y + 0.04, 0), Vector3(ROOM.x + 0.4, 0.08, ROOM.z + 0.4), false)
	for z in [-1.1, 0.1, 1.3]:
		box.box("beam", _paint(Color(0.2, 0.14, 0.1)), Vector3(0, ROOM.y - 0.07, z), Vector3(ROOM.x, 0.13, 0.12), false, Vector3(0, 0.02 * z, 0.012 * z))
	# Tavanı tutan eğri dikme, akan yerin altında kova
	box.box("beam", _paint(Color(0.3, 0.21, 0.14)), Vector3(1.9, 1.15, 0.9), Vector3(0.11, 2.3, 0.11), false, Vector3(0, 0.3, 0.05))
	box.box("leak", _paint(Color(0.34, 0.37, 0.38)), Vector3(1.5, 0.13, 1.35), Vector3(0.28, 0.26, 0.28), false)
	box.box("leak", _paint(Color(0.12, 0.15, 0.18)), Vector3(1.5, 0.265, 1.35), Vector3(0.24, 0.01, 0.24), false)
	# Çatlaklar ve dökülen sıvanın altındaki tuğla
	for crack in [[-1.2, 1.7, 0.4], [-0.9, 1.45, -0.5], [-1.05, 1.95, 0.9], [0.1, 1.9, 0.2]]:
		box.box("crack", _paint(Color(0.2, 0.18, 0.15)), Vector3(crack[0], crack[1], -half.z + 0.004), Vector3(0.36, 0.012, 0.006), false, Vector3(0, 0, crack[2]))
	for i in 9:
		box.box("crack", _paint(Color(0.42, 0.24, 0.17).darkened(0.1 * (i % 3))), Vector3(-1.75 + (i % 3) * 0.2 + 0.1 * (i / 3 % 2), 0.55 + (i / 3) * 0.09, -half.z + 0.006), Vector3(0.185, 0.075, 0.012), false)
	# Pencere: bir camı kırık, yerine gazete
	var pane := DKGreybox.glow(Color(0.13, 0.2, 0.33))
	box.box("window", pane, Vector3(-half.x - 0.05, 1.4, 0.1), Vector3(0.02, 0.8, 1.0), false)
	box.box("window", _paint(Color(0.66, 0.62, 0.5)), Vector3(-half.x - 0.02, 1.6, 0.36), Vector3(0.02, 0.37, 0.46), false)
	for y in [1.0, 1.4, 1.8]:
		box.box("window", _paint(Color(0.36, 0.3, 0.23)), Vector3(-half.x, y, 0.1), Vector3(0.08, 0.05, 1.06), false)
	for z in [-0.4, 0.1, 0.6]:
		box.box("window", _paint(Color(0.36, 0.3, 0.23)), Vector3(-half.x, 1.4, z), Vector3(0.08, 0.84, 0.05), false)
	box.finish()
	_door = Node3D.new()
	_door.position = Vector3(right, 0, -half.z - 0.03)
	_home.add_child(_door)
	var leaf := DKGreybox.new(_door)
	for i in 5:
		leaf.box("leaf", _paint(Color(0.3, 0.22, 0.15).lightened(0.05 * (i % 2))), Vector3(-0.1 - i * 0.187, 1.01, 0), Vector3(0.18, 2.0, 0.045), false)
	for y in [0.35, 1.65]:
		leaf.box("leaf", _paint(Color(0.22, 0.16, 0.11)), Vector3(-0.47, y, 0.03), Vector3(0.9, 0.12, 0.03), false)
	leaf.box("leaf", _paint(Color(0.16, 0.16, 0.17)), Vector3(-0.85, 1.0, 0.05), Vector3(0.04, 0.16, 0.06), false)
	leaf.finish()


func _build_furniture() -> void:
	var box := DKGreybox.new(_home)
	var wood := _paint(Color(0.36, 0.25, 0.16), 0.06)
	var dark := _paint(Color(0.13, 0.13, 0.14))
	# Masa: bir ayağı kısa, altında katlanmış karton
	box.box("table", wood, TABLE, Vector3(1.0, 0.04, 0.72), false, Vector3(0, 0.04, 0.008))
	for x in [-0.42, 0.42]:
		for z in [-0.28, 0.28]:
			box.box("table", wood, TABLE + Vector3(x, -0.38, z), Vector3(0.06, 0.72, 0.06), false)
	box.box("stool", wood, TABLE + Vector3(-0.72, -0.3, 0.05), Vector3(0.36, 0.04, 0.36), false)
	for x in [-0.86, -0.58]:
		for z in [-0.1, 0.2]:
			box.box("stool", wood, TABLE + Vector3(x, -0.53, z), Vector3(0.04, 0.42, 0.04), false)
	# Mum, boş kâse, bir dilim ekmek
	var top := TABLE.y + 0.02
	box.box("candle", _paint(Color(0.45, 0.43, 0.4)), Vector3(-0.72, top + 0.01, -0.12), Vector3(0.12, 0.02, 0.12), false)
	box.box("candle", _paint(Color(0.86, 0.82, 0.7)), Vector3(-0.72, top + 0.06, -0.12), Vector3(0.035, 0.09, 0.035), false)
	box.box("candle", DKGreybox.glow(Color(1.0, 0.78, 0.36)), Vector3(-0.72, top + 0.125, -0.12), Vector3(0.014, 0.036, 0.014), false)
	box.box("bowl", _paint(Color(0.36, 0.46, 0.5)), Vector3(-1.2, top + 0.025, -0.14), Vector3(0.15, 0.05, 0.15), false)
	box.box("bowl", _paint(Color(0.14, 0.15, 0.15)), Vector3(-1.2, top + 0.052, -0.14), Vector3(0.12, 0.004, 0.12), false)
	box.box("bowl", _paint(Color(0.44, 0.29, 0.16)), Vector3(-1.05, top + 0.02, -0.2), Vector3(0.09, 0.035, 0.06), false, Vector3(0, 0.5, 0))
	# Altı ret yazısı, üst üste; hepsi aynı kırmızı damgayla
	for i in 6:
		box.box("letters%d" % i, _paint(Color(0.82, 0.79, 0.69).darkened(0.03 * (i % 3))), Vector3(-0.95 + 0.012 * (i % 3), top + 0.003 + i * 0.004, 0.22), Vector3(0.2, 0.003, 0.28), false, Vector3(0, (i - 2.5) * 0.09, 0))
	box.finish()
	_words("DİLEKÇE", Vector3(-0.95, top + 0.03, 0.14), 0.0008, Color(0.16, 0.15, 0.14))
	_words("KADRO YOKTUR", Vector3(-0.94, top + 0.03, 0.26), 0.0012, Color(0.72, 0.1, 0.08), 0.24)
	var photo := MeshInstance3D.new()
	photo.mesh = QuadMesh.new()
	photo.mesh.size = Vector2(0.176, 0.132)
	var print_paper := StandardMaterial3D.new()
	print_paper.albedo_texture = FAMILY
	photo.material_override = print_paper
	photo.position = Vector3(-0.62, top + 0.075, 0.12)
	photo.rotation = Vector3(-0.24, -0.35, 0)
	_home.add_child(photo)
	var room := DKGreybox.new(_home)
	room.box("photo", wood, photo.position + Vector3(0.004, 0, -0.012), Vector3(0.2, 0.156, 0.012), false, photo.rotation)
	# Yatak: yamalı battaniye, altında bavul
	room.box("bed", _paint(Color(0.24, 0.24, 0.25)), Vector3(0.1, 0.3, 1.45), Vector3(1.9, 0.06, 0.78), false)
	for x in [-0.86, 1.06]:
		room.box("bed", _paint(Color(0.24, 0.24, 0.25)), Vector3(x, 0.42, 1.45), Vector3(0.05, 0.84, 0.78), false)
	room.box("bed", _paint(Color(0.55, 0.53, 0.47)), Vector3(0.1, 0.39, 1.45), Vector3(1.84, 0.13, 0.72), false)
	for i in 5:
		room.box("bed", _paint([Color(0.35, 0.36, 0.33), Color(0.42, 0.34, 0.26), Color(0.3, 0.33, 0.38)][i % 3]), Vector3(-0.1 + i * 0.27, 0.47, 1.43), Vector3(0.265, 0.05, 0.78), false)
	room.box("bed", _paint(Color(0.6, 0.58, 0.5)), Vector3(-0.62, 0.5, 1.47), Vector3(0.34, 0.1, 0.5), false, Vector3(0, 0, 0.1))
	room.box("case", _paint(Color(0.38, 0.23, 0.14)), Vector3(0.5, 0.12, 1.25), Vector3(0.62, 0.22, 0.3), false)
	# Küçük demir soba, sönmek üzere
	room.box("stove", dark, Vector3(-1.85, 0.34, -1.35), Vector3(0.42, 0.68, 0.42), false)
	room.box("stove", dark, Vector3(-1.95, 1.55, -1.45), Vector3(0.1, 1.75, 0.1), false)
	room.box("stove", DKGreybox.glow(Color(0.75, 0.24, 0.07)), Vector3(-1.85, 0.24, -1.137), Vector3(0.2, 0.035, 0.006), false)
	room.box("stove", _paint(Color(0.3, 0.36, 0.38)), Vector3(-1.82, 0.75, -1.33), Vector3(0.16, 0.13, 0.16), false)
	# Kapının yanında askı, üstünde tek palto; eşikte çizme
	room.box("coat", wood, Vector3(0.38, 1.65, -1.86), Vector3(0.4, 0.05, 0.04), false)
	room.box("coat", _paint(Color(0.26, 0.26, 0.24)), Vector3(0.36, 1.2, -1.8), Vector3(0.34, 0.86, 0.1), false)
	for x in [0.3, 0.45]:
		room.box("coat", dark, Vector3(x, 0.13, -1.72), Vector3(0.1, 0.26, 0.22), false)
	# İp üstünde iki çorap
	room.box("rope", _paint(Color(0.5, 0.46, 0.38)), Vector3(-1.2, 1.95, -1.2), Vector3(1.9, 0.008, 0.008), false)
	for x in [-1.5, -1.36, -0.9]:
		room.box("rope", _paint(Color(0.5, 0.48, 0.42)), Vector3(x, 1.83, -1.2), Vector3(0.08, 0.24, 0.03), false)
	room.finish()
	DKPoster.hang(_home, "memur", Vector3(ROOM.x * 0.5 - 0.02, 1.45, -0.3), -PI * 0.5, 0.6, 1)
	DKPoster.hang(_home, "cocuk_cizimi", Vector3(-1.0, 1.5, -ROOM.z * 0.5 + 0.02), 0.0, 0.26, 1)
	_light(_home, Vector3(-0.66, 1.06, -0.06), Color(1.0, 0.68, 0.34), 1.7, 3.6)
	_light(_home, Vector3(-1.75, 0.4, -0.95), Color(1.0, 0.36, 0.12), 0.8, 1.8)
	_light(_home, Vector3(1.3, 1.9, 0.6), Color(0.6, 0.66, 0.85), 0.35, 4.0)


func _words(words: String, at: Vector3, unit: float, color: Color, tilt := 0.0) -> void:
	var label := Label3D.new()
	label.text = words
	label.font = DKType.SIGN
	label.font_size = 48
	label.outline_size = 0
	label.pixel_size = unit * 0.5
	label.modulate = color
	label.position = at
	label.rotation = Vector3(-PI * 0.5, tilt, 0)
	_home.add_child(label)


## Evin önü: karla kaplı dar sokak, başkentin uzak blokları, tek lamba.
func _build_street() -> void:
	var box := DKGreybox.new(_home)
	var snow := _paint(Color(0.6, 0.66, 0.76))
	box.box("ground", snow, Vector3(0, -0.14, -22), Vector3(90, 0.2, 40), false)
	for i in 14:
		var z := -2.2 - i * 0.14
		box.box("path", _paint(Color(0.42, 0.45, 0.5)), Vector3(DOOR.x + sin(i * 1.7) * 0.05, -0.035, z), Vector3(0.9, 0.012, 0.13), false)
	# Dış yüz: yamalı tahtalar, eğik çatı, soba borusu
	for i in 20:
		var x := -2.4 + i * 0.252
		if absf(x - DOOR.x) < 0.58:
			continue
		box.box("planks", _paint(Color(0.33, 0.27, 0.22).lightened(_rng.randf() * 0.12), 0.08), Vector3(x, 1.18, -2.07), Vector3(0.235, 2.36, 0.03), false, Vector3(0, 0, _rng.randf_range(-0.012, 0.012)))
	box.box("planks", _paint(Color(0.46, 0.36, 0.25)), Vector3(-0.7, 0.8, -2.1), Vector3(0.9, 0.2, 0.03), false, Vector3(0, 0, 0.2))
	box.box("planks", _paint(Color(0.36, 0.4, 0.42)), Vector3(-1.75, 1.8, -2.1), Vector3(0.7, 0.55, 0.02), false, Vector3(0, 0, -0.06))
	box.box("planks", DKGreybox.glow(Color(0.95, 0.62, 0.28)), Vector3(-0.35, 1.45, -2.095), Vector3(0.52, 0.5, 0.02), false)
	for bar in [Vector3(0.05, 0.56, 0.04), Vector3(0.58, 0.05, 0.04)]:
		box.box("planks", _paint(Color(0.2, 0.15, 0.11)), Vector3(-0.35, 1.45, -2.115), bar, false)
	box.box("roof", _paint(Color(0.24, 0.2, 0.18)), Vector3(0, 2.62, -0.1), Vector3(5.5, 0.1, 4.9), false, Vector3(-0.09, 0, 0.035))
	box.box("roof", snow, Vector3(0, 2.74, -0.1), Vector3(5.45, 0.16, 4.85), false, Vector3(-0.09, 0, 0.035))
	box.box("roof", _paint(Color(0.15, 0.15, 0.16)), Vector3(-1.95, 3.2, -1.0), Vector3(0.14, 1.1, 0.14), false, Vector3(0, 0, 0.08))
	for i in 11:
		box.box("icicle", _paint(Color(0.68, 0.76, 0.84)), Vector3(-2.3 + i * 0.44, 2.25 - 0.05 * (i % 3), -2.52), Vector3(0.03, 0.2 + 0.1 * (i % 3), 0.03), false)
	# Komşu kulübeler ve arkada devletin beton blokları
	for house in [[-7.0, -1.0, 4.4, 2.3], [7.2, -0.4, 4.6, 2.5], [-9.5, 6.5, 5.0, 2.4]]:
		box.box("hut%d" % int(house[0]), _paint(Color(0.24, 0.22, 0.21), 0.07), Vector3(house[0], house[3] * 0.5, house[1]), Vector3(house[2], house[3], 3.6), false)
		box.box("hut%d" % int(house[0]), snow, Vector3(house[0], house[3] + 0.14, house[1]), Vector3(house[2] + 0.6, 0.24, 4.2), false, Vector3(0, 0, 0.05))
	for i in 7:
		var tall := 17.0 + 5.0 * (i % 3)
		var at := Vector3(-33 + i * 11.0, tall * 0.5 - 0.2, 30 + 5.0 * (i % 2))
		box.box("block%d" % i, _paint(Color(0.1, 0.12, 0.17)), at, Vector3(8.4, tall, 7), false)
		for n in 22:
			if (n * 7 + i * 3) % 5 < 2:
				box.box("block%d" % i, DKGreybox.glow(Color(0.8, 0.62, 0.32)), at + Vector3(-3.2 + (n % 5) * 1.6, tall * 0.5 - 2.0 - (n / 5) * 2.6, -3.55), Vector3(0.7, 0.9, 0.05), false)
	box.box("post", _paint(Color(0.17, 0.17, 0.18)), Vector3(3.6, 1.9, -4.6), Vector3(0.12, 3.9, 0.12), false)
	box.box("post", DKGreybox.glow(Color(1.0, 0.72, 0.36)), Vector3(3.6, 3.75, -4.75), Vector3(0.3, 0.12, 0.3), false)
	box.finish()
	_light(_home, Vector3(3.3, 3.3, -5.0), Color(1.0, 0.64, 0.3), 2.4, 9.0)
	_light(_home, Vector3(-0.35, 1.4, -2.9), Color(1.0, 0.6, 0.28), 0.9, 2.6)
	_snow = CPUParticles3D.new()
	_snow.amount = 260
	_snow.lifetime = 5.0
	_snow.preprocess = 5.0
	_snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_snow.emission_box_extents = Vector3(9, 0.5, 5)
	_snow.position = Vector3(0, 6.0, -7.8)
	_snow.direction = Vector3(0.3, -1, 0)
	_snow.gravity = Vector3.ZERO
	_snow.initial_velocity_min = 0.9
	_snow.initial_velocity_max = 1.5
	var flake := QuadMesh.new()
	flake.size = Vector2.ONE * 0.035
	var flake_paint := StandardMaterial3D.new()
	flake_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flake_paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	flake_paint.albedo_color = Color(0.75, 0.8, 0.9)
	flake.material = flake_paint
	_snow.mesh = flake
	_home.add_child(_snow)


func _build_people() -> void:
	_hero = _figure(_home, "clerk", Vector3.ZERO, 0.0, "sit", HERO.merged({"dye": Color(0.62, 0.58, 0.54), "hat_dye": Color(0.6, 0.56, 0.52)}))
	_officer = _figure(_home, "officer", Vector3(DOOR.x, 0, -2.55), 0.0, "guard")
	_paper = _sheet(_hero)
	_paper.visible = false
	_order = _sheet(_officer)
	_order.visible = false


## İki elin arasındaki kâğıt.
func _sheet(holder: Node3D) -> Node3D:
	var root := Node3D.new()
	holder.add_child(root)
	var box := DKGreybox.new(root)
	box.box("order", _paint(Color(0.86, 0.82, 0.7)), Vector3(0, 1.12, 0.4), Vector3(0.21, 0.28, 0.004), false, Vector3(-0.7, 0, 0))
	box.finish()
	return root


func _place_hero(mode: String, at: Vector3, yaw: float) -> void:
	_hero.mode = mode
	_hero.position = at
	_hero.rotation.y = yaw


# --- Devletin filmindeki ülke ---

## Yeşil vadi, göl, karlı tepeler, bulutlar ve ray. Tren +Z'den -Z'ye gider.
func _build_field() -> void:
	var box := DKGreybox.new(_land)
	box.important = true       # vadi ufka kadar görünür
	box.box("meadow", _paint(GRASS, 0.08), Vector3(0, LEVEL - 0.5, 0), Vector3(520, 1, 520), false)
	box.box("lake", DKGreybox.glow(Color(0.35, 0.68, 0.9)), Vector3(-62, LEVEL + 0.03, -70), Vector3(60, 0.06, 90), false)
	for i in 40:
		box.box("lake", DKGreybox.glow(Color(0.86, 0.96, 1.0)), Vector3(-62 + _rng.randf_range(-27, 27), LEVEL + 0.07, -70 + _rng.randf_range(-42, 42)), Vector3(_rng.randf_range(1, 4), 0.02, 0.25), false)
	box.box("bed", _paint(Color(0.72, 0.68, 0.58)), Vector3(0, LEVEL + 0.04, 0), Vector3(3.6, 0.1, 500), false)
	for side in [-1, 1]:
		box.box("rail", _paint(Color(0.78, 0.8, 0.84)), Vector3(side * DKTrainCar.GAUGE, LEVEL + 0.17, 0), Vector3(0.08, 0.14, 500), false)
	for i in 260:
		box.box("sleepers%d" % (i / 20), _paint(Color(0.5, 0.34, 0.2)), Vector3(0, LEVEL + 0.09, -130 + i), Vector3(2.8, 0.08, 0.26), false)
	# Dağlar: iki sıra, tepeleri beyaz
	for i in 13:
		var a := PI * (0.55 + 0.9 * i / 12.0)
		var tall := 46.0 + 26.0 * ((i * 5) % 4) / 3.0
		var foot := Vector3(sin(a) * -10.0 + cos(a) * 150.0, LEVEL, -sin(a) * 185.0 - 20.0)
		_cone(box, "peaks%d" % i, _paint(Color(0.42, 0.56, 0.66), 0.06), foot + Vector3(0, tall * 0.5, 0), 40.0 + 6 * (i % 3), 0.0, tall, 7)
		_cone(box, "peaks%d" % i, _paint(Color(0.97, 0.98, 1.0)), foot + Vector3(0, tall * 0.84, 0), (40.0 + 6 * (i % 3)) * 0.335, 0.0, tall * 0.335, 7)
	for i in 9:
		_ball(box, "hills%d" % i, _paint(Color(0.42, 0.68, 0.3), 0.06), Vector3(-130 + i * 34, LEVEL - 6, -115 - 12 * (i % 3)), Vector3(38, 20, 26))
	# Pamuk gibi bulutlar
	for i in 12:
		var at := Vector3(-170 + i * 31, 62 + 9 * (i % 3), -165 + 18 * (i % 2))
		for part in 4:
			_ball(box, "cloud%d" % i, DKGreybox.glow(Color(1, 1, 1).darkened(0.03 * part)), at + Vector3(part * 7.0 - 10, (part % 2) * 2.5, 0), Vector3(9, 4.5 + (part % 2) * 2.0, 6))
	# Çiçekler ve top ağaçlar
	for i in 420:
		var x := _rng.randf_range(2.6, 15.0) * (1 if i % 2 == 0 else -1)
		var z := _rng.randf_range(24.0, 74.0)
		box.box("bloom%d" % (int(z) / 10), _paint([RED, Color(1.0, 0.85, 0.24), Color(0.98, 0.98, 1.0), Color(0.9, 0.42, 0.68)][i % 4]), Vector3(x, LEVEL + 0.24, z), Vector3(0.17, 0.12, 0.17), false, Vector3(0, i, 0))
		box.box("bloom%d" % (int(z) / 10), _paint(Color(0.24, 0.5, 0.18)), Vector3(x, LEVEL + 0.1, z), Vector3(0.03, 0.22, 0.03), false)
	for i in 34:
		var side := 1 if i % 2 == 0 else -1
		_tree(box, Vector3(side * _rng.randf_range(17, 38), LEVEL, 18 + i * 1.9), _rng.randf_range(0.8, 1.3))
	box.finish()


func _cone(box: DKGreybox, section: String, material: Material, at: Vector3, low: float, high: float, tall: float, sides := 8) -> void:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = low
	mesh.top_radius = high
	mesh.height = tall
	mesh.radial_segments = sides
	mesh.rings = 1
	box.add_mesh(section, material, mesh, Transform3D(Basis.IDENTITY, at))


func _ball(box: DKGreybox, section: String, material: Material, at: Vector3, size: Vector3) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	box.add_mesh(section, material, mesh, Transform3D(Basis.from_scale(size), at))


func _tree(box: DKGreybox, at: Vector3, size: float) -> void:
	var section := "tree%d%d" % [int(at.x), int(at.z)]
	_cone(box, section, _paint(Color(0.46, 0.3, 0.18)), at + Vector3(0, 0.9 * size, 0), 0.16 * size, 0.12 * size, 1.8 * size, 6)
	_ball(box, section, _paint(Color(0.3, 0.58, 0.2), 0.1), at + Vector3(0, 2.9 * size, 0), Vector3.ONE * 1.35 * size)
	_ball(box, section, _paint(Color(0.38, 0.66, 0.26), 0.1), at + Vector3(0.6 * size, 3.5 * size, 0.2), Vector3.ONE * 0.9 * size)


## Aynı MV-761; ama yıkanmış, yaldızlanmış, bayraklarla süslenmiş.
func _build_train() -> void:
	_drive = DKTrainDrive.new(_data)
	_train = DKTrainCar.new()
	_land.add_child(_train)
	_train.setup(_drive)
	var box := DKGreybox.new(_train)
	var side := DKTrainCar.SIDE + 0.06
	for wagon in DKTrainCar.WAGONS:
		var middle := (wagon.x + wagon.y) * 0.5
		for x in [-side, side]:
			box.box("trim%d" % int(middle), _paint(GOLD, 0.0), Vector3(x, 0.62, middle), Vector3(0.03, 0.07, wagon.y - wagon.x - 0.5), false)
			box.box("trim%d" % int(middle), _paint(RED, 0.0), Vector3(x, 0.42, middle), Vector3(0.03, 0.2, wagon.y - wagon.x - 0.5), false)
	# Burunda yıldız ve çelenk
	for i in 14:
		var a := TAU * i / 14.0
		box.box("wreath", _paint([Color(0.2, 0.5, 0.18), RED, Color(1, 0.86, 0.3)][i % 3]), Vector3(cos(a) * 0.42, 0.42 + sin(a) * 0.34, -9.72), Vector3(0.18, 0.18, 0.1), false, Vector3(0, 0, a))
	box.box("wreath", _paint(GOLD, 0.0), Vector3(0, 0.42, -9.74), Vector3(0.24, 0.24, 0.05), false, Vector3(0, 0, PI * 0.25))
	box.finish()
	for x in [-0.95, 0.95]:
		_flag(_train, Vector3(x, 1.0, -9.6), 1.0, 0.75)


func _flag(root: Node3D, foot: Vector3, tall: float, wide: float) -> void:
	var box := DKGreybox.new(root)
	box.box("pole%s" % foot, _paint(GOLD, 0.0), foot + Vector3(0, tall * 0.5, 0), Vector3(0.05, tall, 0.05), false)
	box.finish()
	var cloth := Node3D.new()
	cloth.position = foot + Vector3(0, tall - wide * 0.34, 0)
	root.add_child(cloth)
	var sheet := DKGreybox.new(cloth)
	sheet.box("cloth", _paint(RED, 0.0), Vector3(0, 0, wide * 0.5), Vector3(0.03, wide * 0.62, wide), false)
	sheet.box("cloth", _paint(GOLD, 0.0), Vector3(0, 0, wide * 0.5), Vector3(0.045, wide * 0.2, wide * 0.2), false, Vector3(PI * 0.25, 0, 0))
	sheet.finish()
	_flags.append(cloth)


## Saray gibi gar: beyaz sütunlar, yaldızlı kubbe, çiçekli peron. Tren kapısının önünde (x 1,9'dan doğuya).
func _build_palace() -> void:
	var box := DKGreybox.new(_land)
	var stone := _paint(WHITE, 0.015)
	var gold := _paint(GOLD, 0.0)
	box.box("platform", _paint(Color(0.9, 0.84, 0.72), 0.02), Vector3(7.6, (LEVEL + PLATFORM) * 0.5, -6), Vector3(11.4, PLATFORM - LEVEL, 60), false)
	box.box("platform", _paint(RED, 0.0), Vector3(4.6, PLATFORM + 0.012, -6), Vector3(1.8, 0.02, 60), false)
	box.box("platform", gold, Vector3(2.05, PLATFORM + 0.01, -6), Vector3(0.14, 0.03, 60), false)
	for i in 30:
		for j in 4:
			if (i + j) % 2 == 0:
				box.box("tiles%d" % (i / 6), _paint(Color(0.76, 0.6, 0.48), 0.02), Vector3(6.6 + j * 2.0, PLATFORM + 0.006, -35 + i * 2.0), Vector3(2, 0.012, 2), false)
	# Cephe
	var face := 13.2
	box.box("palace", stone, Vector3(face + 5, 5.4, -8), Vector3(10, 11.4, 44), false)
	box.box("palace", _paint(Color(0.96, 0.86, 0.62), 0.02), Vector3(face - 0.03, 5.6, -8), Vector3(0.06, 8.6, 43.4), false)
	for y in [PLATFORM + 0.3, 9.9, 11.0]:
		box.box("cornice", stone, Vector3(face - 0.4, y, -8), Vector3(1.0, 0.45, 44.8), false)
	box.box("cornice", gold, Vector3(face - 0.93, 10.45, -8), Vector3(0.08, 0.3, 44.8), false)
	for i in 12:
		var z := -28.9 + i * 3.8
		_cone(box, "column%d" % (i / 2), stone, Vector3(face - 0.75, 4.95, z), 0.42, 0.34, 9.6, 14)
		for y in [0.1, 9.55]:
			box.box("column%d" % (i / 2), gold, Vector3(face - 0.75, y, z), Vector3(1.0, 0.26, 1.0), false)
		if i == 11:
			continue
		var middle := z + 1.9
		box.box("glass%d" % (i / 2), DKGreybox.glow(Color(0.7, 0.9, 1.0)), Vector3(face - 0.08, 4.7, middle), Vector3(0.05, 6.0, 1.9), false)
		_arch(box, "glass%d" % (i / 2), Vector3(face - 0.08, 7.7, middle), 0.95, Color(0.7, 0.9, 1.0))
		for y in [2.6, 4.4, 6.2]:
			box.box("glass%d" % (i / 2), gold, Vector3(face - 0.13, y, middle), Vector3(0.05, 0.08, 1.9), false)
		box.box("glass%d" % (i / 2), gold, Vector3(face - 0.13, 5.0, middle), Vector3(0.05, 6.8, 0.08), false)
	# Kubbe ve saat
	_cone(box, "dome", stone, Vector3(face + 4.6, 13.0, -8), 5.6, 5.6, 3.4, 20)
	_ball(box, "dome", gold, Vector3(face + 4.6, 14.6, -8), Vector3(5.4, 5.2, 5.4))
	_cone(box, "dome", gold, Vector3(face + 4.6, 21.0, -8), 0.3, 0.0, 3.4, 8)
	box.box("dome", stone, Vector3(face - 0.7, 12.6, -8), Vector3(0.7, 3.2, 3.6), false)
	box.box("dome", DKGreybox.glow(Color(1, 0.98, 0.9)), Vector3(face - 1.08, 12.6, -8), Vector3(0.05, 2.2, 2.2), false)
	box.box("dome", _paint(Color(0.2, 0.16, 0.12)), Vector3(face - 1.12, 13.0, -8), Vector3(0.03, 0.9, 0.12), false)
	box.box("dome", _paint(Color(0.2, 0.16, 0.12)), Vector3(face - 1.12, 12.6, -7.7), Vector3(0.03, 0.12, 0.66), false)
	# Çiçek saksıları, banklar, yaldızlı lambalar
	for i in 10:
		var z := -31.5 + i * 5.6
		box.box("bed%d" % i, stone, Vector3(8.8, PLATFORM + 0.3, z), Vector3(1.1, 0.6, 2.4), false)
		for n in 22:
			box.box("bed%d" % i, _paint([RED, Color(1.0, 0.84, 0.25), Color(0.95, 0.5, 0.72)][n % 3]), Vector3(8.8 + _rng.randf_range(-0.45, 0.45), PLATFORM + 0.74, z + _rng.randf_range(-1.08, 1.08)), Vector3(0.17, 0.24, 0.17), false, Vector3(0, n, 0))
		_cone(box, "lamp%d" % i, gold, Vector3(8.8, PLATFORM + 2.0, z + 2.8), 0.09, 0.06, 4.0, 8)
		_ball(box, "lamp%d" % i, DKGreybox.glow(Color(1.0, 0.97, 0.84)), Vector3(8.8, PLATFORM + 4.2, z + 2.8), Vector3.ONE * 0.28)
	box.finish()
	for i in 8:
		_flag(_land, Vector3(face - 1.6, 9.6, -27 + i * 5.4), 4.2, 2.3)


func _arch(box: DKGreybox, section: String, at: Vector3, radius: float, color: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.05
	mesh.radial_segments = 16
	mesh.rings = 1
	box.add_mesh(section, DKGreybox.glow(color), mesh, Transform3D(Basis(Vector3.BACK, PI * 0.5), at))


## Pırıl pırıl kasaba: renkli evler, bahçeler, çeşme, balonlar. Rayın batısındadır (x -20'nin gerisi).
func _build_village() -> void:
	var box := DKGreybox.new(_land)
	box.box("square", _paint(Color(0.93, 0.87, 0.74), 0.03), Vector3(-34, LEVEL + 0.03, 40), Vector3(15, 0.06, 40), false)
	for i in 10:
		var side := -1 if i % 2 == 0 else 1
		var at := Vector3(-34 + side * 11.5, LEVEL, 24 + (i / 2) * 8.0)
		var tall := 4.2 + 0.7 * (i % 3)
		var section := "house%d" % i
		box.box(section, _paint(HOUSES[i % 5], 0.02), at + Vector3(0, tall * 0.5, 0), Vector3(6, tall, 6), false)
		var roof := PrismMesh.new()
		roof.size = Vector3(7.0, 2.6, 6.8)
		box.add_mesh(section, _paint([Color(0.78, 0.3, 0.2), Color(0.3, 0.42, 0.58)][i % 2], 0.05), roof, Transform3D(Basis(Vector3.UP, PI * 0.5), at + Vector3(0, tall + 1.3, 0)))
		var front := at.x - side * 3.02
		for z in [-1.8, 1.8]:
			for y in [1.5, 3.4]:
				box.box(section, _paint(Color(1, 1, 1), 0.0), Vector3(front, LEVEL + y, at.z + z), Vector3(0.08, 1.25, 1.15), false)
				box.box(section, DKGreybox.glow(Color(0.72, 0.9, 1.0)), Vector3(front - side * 0.03, LEVEL + y, at.z + z), Vector3(0.06, 1.05, 0.95), false)
				box.box(section, _paint([RED, Color(1, 0.84, 0.3)][i % 2], 0.0), Vector3(front - side * 0.16, LEVEL + y - 0.7, at.z + z), Vector3(0.28, 0.2, 1.2), false)
		box.box(section, _paint(Color(0.5, 0.28, 0.16)), Vector3(front - side * 0.02, LEVEL + 1.05, at.z), Vector3(0.08, 2.1, 1.0), false)
		if at.z < 45.0:
			_tree(box, Vector3(-34 + side * 6.6, LEVEL, at.z + 4.0), 0.9)
	# Çeşme
	_cone(box, "fountain", _paint(WHITE, 0.02), Vector3(-34, LEVEL + 0.35, 36), 2.2, 2.3, 0.7, 20)
	_cone(box, "fountain", DKGreybox.glow(Color(0.55, 0.84, 0.98)), Vector3(-34, LEVEL + 0.72, 36), 2.0, 2.0, 0.03, 20)
	_cone(box, "fountain", _paint(GOLD, 0.0), Vector3(-34, LEVEL + 1.3, 36), 0.3, 0.2, 1.6, 10)
	for i in 10:
		var a := TAU * i / 10.0
		box.box("fountain", DKGreybox.glow(Color(0.85, 0.96, 1.0)), Vector3(-34 + cos(a) * 0.8, LEVEL + 1.75, 36 + sin(a) * 0.8), Vector3(0.05, 1.3, 0.05), false, Vector3(-sin(a) * 0.7, 0, cos(a) * 0.7).rotated(Vector3.UP, 0.0))
	# Balonlar ve flama ipleri
	for i in 16:
		var at := Vector3(-34 + _rng.randf_range(-6, 6), LEVEL + _rng.randf_range(4.5, 10), 28 + i * 1.7)
		_ball(box, "balloon%d" % (i / 4), _paint([RED, Color(1, 0.84, 0.3), Color(0.35, 0.65, 0.95), WHITE][i % 4], 0.0), at, Vector3(0.36, 0.44, 0.36))
	for z in [30.0, 44.0]:
		for i in 22:
			box.box("bunting%d" % int(z), _paint([RED, GOLD, WHITE][i % 3], 0.0), Vector3(-42 + i * 0.76, LEVEL + 5.2 - sin(PI * i / 21.0) * 0.9, z), Vector3(0.42, 0.42, 0.03), false, Vector3(0, 0, PI * 0.25))
	box.finish()


## Güler yüzlü, el sallayan kalabalık. Herkesin kabanı parlak renktedir.
func _build_crowd() -> void:
	var dyes := [Color(1.9, 0.75, 0.6), Color(0.8, 1.4, 2.0), Color(1.9, 1.6, 0.8), Color(1.0, 1.8, 0.95), Color(1.9, 1.85, 1.7)]
	for i in 26:
		var z := -30.0 + i * 1.85
		_figure(_land, PEOPLE[i % PEOPLE.size()], Vector3(3.3 + 0.75 * (i % 3) + _rng.randf_range(-0.1, 0.1), PLATFORM, z), -PI * 0.5 + _rng.randf_range(-0.3, 0.3), "wave" if i % 3 != 2 else "idle", {"dye": dyes[i % 5]})
	for i in 14:
		var figure := _figure(_land, "child" if i % 4 == 0 else PEOPLE[(i * 3) % PEOPLE.size()], Vector3(-37.4 + (i % 4) * 2.2, LEVEL + 0.06, 42 + i * 1.25), _rng.randf_range(-0.6, 0.6), "wave" if i % 2 == 0 else "idle", {"dye": dyes[(i + 2) % 5]})
		if i % 5 == 1:
			figure.patrol([figure.position, figure.position + Vector3(2.0, 0, -9.0)])
	# Yeni memur, tertemiz üniformasıyla
	_figure(_land, "clerk", Vector3(2.75, PLATFORM, -10.9), 1.9, "salute", HERO.merged({"dye": Color(0.62, 0.85, 1.6), "hat_dye": Color(0.7, 0.9, 1.5)}))
