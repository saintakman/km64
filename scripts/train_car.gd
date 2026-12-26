class_name DKTrainCar
extends Node3D
## MV-761: üç vagon. Önde idare vagonu (dinlenme köşeli kabin, giriş, tuvalet, çay kahve, idare), arkada dörder kompartımanlı iki yatak vagonu.
## Bölmeler vagonları uçtan uca doldurur; yalnızca trenin en sonundaki sahanlık boştur.
## Tren dünyada sabittir, ileri yönü -Z, doğu (koridor ve kapı) +X.
## Şimdilik kutulardan kurulur. Göstergeler, kol ve tekerlekler `drive` değerlerini izler.

signal door_opened
signal desk_requested

const GLASS := "window_glass"   ## camların çarpışma gövdeleri: bakış geçer, oyuncu geçmez
const INSIDE := 2              ## görünürlük katmanı: iç ışıklar dışarıyı, dış ışıklar içeriyi aydınlatmaz
const HALF := 1.75               ## koridor 1,6 m, kompartıman 1,9 m derin
const HEIGHT := 2.55
const SIDE := HALF + 0.05        ## dış yan duvarın yeri
const EAVES := HEIGHT - 0.04     ## dış yan duvarın üstü
const GAUGE := 0.9               ## rayın yarı açıklığı: geniş gövde geniş hat ister
const CAB := Vector2(-8.6, -6.4)
const ENTRY := Vector2(-6.4, -4.6)
const WC := Vector2(-4.6, -3.0)
const TEA := Vector2(-3.0, -1.0)
const OFFICE := Vector2(-1.0, 2.8)
const WAGONS: Array[Vector2] = [Vector2(-8.6, 2.8), Vector2(3.6, 13.6), Vector2(14.4, 25.9)]
const ROOMS_START: Array[float] = [3.6, 14.4]   ## yatak vagonlarının ilk kompartımanı
const ROOMS_PER_WAGON := 4
const COMPARTMENTS := 8
const COMPARTMENT_LENGTH := 2.5
const REAR := Vector2(24.4, 25.9)
const PASSAGE := Vector2(0.4, 1.5)     ## vagonlar arası geçidin x aralığı
const PASSAGE_HEIGHT := 2.2
const CAB_DOOR := Vector2(0.45, 1.45)  ## kabinle giriş arasındaki geçit (x)
const WINDSCREEN := [-1.64, 1.64, 0.96, 2.3]   ## ön camın iç boşluğu [x0, x1, y0, y1]
const PARTITION_X := 0.15
const BED := Vector3(-1.38, 0.45, -5.5)      ## makinistin yatağı; oyun burada kaydedilir
const CORRIDOR_POSTERS := ["omuz", "ihbar", "ekmek", "yildiz"]
const ROOM_POSTERS := ["fisilti", "makas", "cocuk", "telsiz"]
const GAUGE_Y := 1.045         ## kadranların orta yüksekliği; panonun içinde kalır
const GAUGE_SIZE := 0.22
const ENTRY_TRAVEL := 0.9       ## biniş kapısı: açıkken kenarı boşluğa 2 cm taşar, duvarın kesitiyle aynı düzlemde titreşmez
const DOOR_TRAVEL := 0.77      ## kompartıman kapısının rayda aldığı yol

const CREAM := Color(0.66, 0.6, 0.47)
const LAMINATE := Color(0.58, 0.55, 0.47)
const CEILING := Color(0.8, 0.78, 0.71)   ## açık tavan: vagon yüksek görünsün
const OCHRE := Color(0.62, 0.48, 0.28)
const LINOLEUM := Color(0.42, 0.52, 0.6)
const BRASS := Color(0.62, 0.48, 0.2)
const DARK := Color(0.12, 0.11, 0.11)
const LAMP := Color(1.0, 0.77, 0.52)

const SIDE_GREEN := Color(0.25, 0.35, 0.26)
const ROOF_GREY := Color(0.46, 0.47, 0.46)
const REAR_WINDOW := [0.2, 1.6, 0.98, 2.15]
## Burun ve çatı kesitleri, aşağıdan yukarı: [y, yarı genişlik, derinlik, bu kesitten sonraki kuşak]
const NOSE := [
	[-0.8, 1.64, 0.5, "skirt"], [-0.3, 1.8, 0.6, "orange"], [-0.02, 1.82, 0.62, "green"], [0.34, 1.84, 0.62, "badge"],
	[0.56, 1.84, 0.62, "green"], [0.64, 1.84, 0.62, "orange"], [0.8, 1.84, 0.62, "green"], [0.92, 1.84, 0.61, "glass"],
	[2.34, 1.84, 0.45, "green"], [2.49, 1.84, 0.42, ""]]
const ROOF := [[2.49, 1.86, 0.42], [2.71, 1.77, 0.36], [2.91, 1.4, 0.26], [3.02, 0.74, 0.14], [3.05, 0.0, 0.0]]
const NOSE_COLORS := {
	"green": Color(0.12, 0.36, 0.2), "orange": Color(0.92, 0.3, 0.13), "badge": Color(0.92, 0.3, 0.13), "skirt": Color(0.46, 0.48, 0.5)}

var drive: DKTrainDrive
var station_here := Callable()   ## tren bir garda duruyorsa garın kodunu, yoksa "" döndürür

var home: DKTrainHome             ## yatak köşesi

var _speed_needle: Node3D
var _hour_hand: Node3D
var _minute_hand: Node3D
var _odometer: Label3D
var _lever: Node3D
var _wheels: Array[Node3D] = []
var _surfaces: Array = [[], [], []]   ## vagon -> gövde yüzeylerinin dizileri
var _door: Node3D
var _door_open := false
var _door_locked := false
var _beam: SpotLight3D
var _lens: Node3D
var _wagon_lights: Array[OmniLight3D] = []
var _lit_bulbs: Node3D
var _dead_bulbs: Node3D
var _pressure_needle: Node3D
var step_down_block := Callable()  ## gar dışında inilemiyorsa nedenini, inilebiliyorsa "" döndürür
var field := false                 ## gar dışında durulmuş, kapıdan kara iniliyor

var _platform_only: Array[CollisionShape3D] = []   ## yalnızca peron varken gereken rampa ve ray sınırları
var _field_ramp: CollisionShape3D
var _field_steps: Node3D


func setup(train_drive: DKTrainDrive) -> void:
	drive = train_drive
	_build_shell()
	_build_outside()
	_join_surfaces()
	_build_cab()
	_build_office_wagon()
	for i in COMPARTMENTS:
		_build_compartment(i)
	_build_entry_door()
	_hang_pictures()
	_build_lights()


func _process(delta: float) -> void:
	if drive == null:
		return
	_speed_needle.rotation.z = deg_to_rad(135.0 - clampf(drive.speed_kmh, 0.0, 100.0) * 2.7)
	var minutes := drive.clock_seconds / 60.0
	_minute_hand.rotation.z = -TAU * fmod(minutes, 60.0) / 60.0
	_hour_hand.rotation.z = -TAU * fmod(minutes / 60.0, 12.0) / 12.0
	_odometer.text = "KM %05.1f" % maxf(drive.km, 0.0)
	var lean := lerpf(0.65, -0.65, float(drive.lever) / (drive.notches.size() - 1))
	_lever.rotation.x = lerp_angle(_lever.rotation.x, lean, 1.0 - exp(-14.0 * delta))
	for wheel in _wheels:
		wheel.rotate_x(-drive.speed_ms() * delta / 0.42)
	if drive.speed_kmh > 0.5:
		_door_open = false
	_door.position.z = move_toward(_door.position.z, ENTRY_TRAVEL if _door_open else 0.0, delta * 1.4)


func set_headlight(on: bool) -> void:
	_beam.light_energy = 9.0 if on else 0.0
	_lens.visible = on


## Kabin ve yatak köşesi kendi lambasıyla aydınlanır, bu şalter geri kalanını söndürür.
func set_wagon_lights(on: bool) -> void:
	for light in _wagon_lights:
		light.visible = on
	_lit_bulbs.visible = on
	_dead_bulbs.visible = not on


func set_door_locked(locked: bool) -> void:
	_door_locked = locked
	if locked:
		_door_open = false


func show_pressure(bar: float) -> void:
	_pressure_needle.rotation.z = deg_to_rad(135.0 - bar * 27.0)


func compartment_z(index: int) -> float:
	return ROOMS_START[index / ROOMS_PER_WAGON] + COMPARTMENT_LENGTH * (index % ROOMS_PER_WAGON)


func is_door_open() -> bool:
	return _door_open


## Kapıyı elle açar. Açılmasına bir engel varsa false.
func open_door() -> bool:
	if not _door_open:
		_use_door(1)
	return _door_open


func close_door() -> void:
	_door_open = false


## Alt ranzaların kenarı: her kompartımanda iki kişi.
func seat_count() -> int:
	return COMPARTMENTS * 2


## Yolcunun kompartımandaki yeri. seat 0-7 alt, 8-15 üst ranzanın yolcusudur; üsttekiler otururken alt ranzanın kenarını paylaşır.
## pose: "sit", "read" kenarda; "lie" kendi ranzasında, başı pencereye; "window" pencerenin önünde ayakta.
func seat_transform(seat: int, pose := "sit") -> Transform3D:
	var z := compartment_z(seat % COMPARTMENTS)
	var upper := seat >= COMPARTMENTS
	match pose:
		"lie":
			return Transform3D(Basis(Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)), Vector3(0.04, (1.36 if upper else 0.42) + 0.215, z + 0.4))
		"window":
			return Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-1.02, 0, z + 1.6))
	return Transform3D(Basis.IDENTITY, Vector3(-0.35 if upper else -1.22, 0.55 - DKFigure.HIP, z + 0.86))


# --- Gövde ---

func _build_shell() -> void:
	var box := DKGreybox.new(self, INSIDE)
	box.occludes = true
	var laminate := DKGreybox.paint(LAMINATE)
	for wagon in WAGONS.size():
		var span := WAGONS[wagon]
		# Zemin ve tavan parçalı: her parça yalnızca yakınındaki lambalardan ışık alır
		for i in 5:
			var length := (span.y - span.x) / 5.0
			var z := span.x + length * (i + 0.5)
			box.box("floor%d-%d" % [wagon, i], DKGreybox.paint(LINOLEUM, 0.09), Vector3(0, -0.05, z), Vector3(HALF * 2, 0.1, length))
			box.box("ceiling%d-%d" % [wagon, i], DKGreybox.paint(CEILING), Vector3(0, HEIGHT + 0.03, z), Vector3(HALF * 2, 0.06, length))
		if wagon > 0:
			box.wall_along_x("end%d" % (wagon * 2), laminate, span.x, 0.05, Vector2(-HALF, HALF), Vector2(0, HEIGHT), [[PASSAGE.x, PASSAGE.y, 0.0, PASSAGE_HEIGHT]])
			_build_gangway(Vector2(WAGONS[wagon - 1].y, span.x))
		if wagon < WAGONS.size() - 1:
			box.wall_along_x("end%d" % (wagon * 2 + 1), laminate, span.y, 0.05, Vector2(-HALF, HALF), Vector2(0, HEIGHT), [[PASSAGE.x, PASSAGE.y, 0.0, PASSAGE_HEIGHT]])
	for section in _sections():
		var z_range: Vector2 = section["z"]
		box.wall_along_z(section["name"], section.get("west", section["paint"]), -HALF, 0.05, z_range, Vector2(0, HEIGHT), _within(_windows(-1), z_range))
		box.wall_along_z(section["name"], section["paint"], HALF, 0.05, z_range, Vector2(0, HEIGHT), _within(_windows(1), z_range))
	box.wall_along_x("cab", DKGreybox.paint(OCHRE), CAB.x, 0.05, Vector2(-HALF, HALF), Vector2(0, HEIGHT), [WINDSCREEN])
	box.wall_along_x("cab", DKGreybox.paint(OCHRE), CAB.y - 0.03, 0.05, Vector2(PARTITION_X, HALF), Vector2(0, HEIGHT), [[CAB_DOOR.x, CAB_DOOR.y, 0.0, PASSAGE_HEIGHT]])
	box.wall_along_x("entry", laminate, CAB.y + 0.03, 0.05, Vector2(PARTITION_X, HALF), Vector2(0, HEIGHT), [[CAB_DOOR.x, CAB_DOOR.y, 0.0, PASSAGE_HEIGHT]])
	# Kabin batıda tuvalete kadar uzanır: girişle arasında ince bir bölme var
	box.wall_along_z("cab", DKGreybox.paint(OCHRE), PARTITION_X - 0.02, 0.03, Vector2(CAB.y - 0.05, ENTRY.y), Vector2(0, HEIGHT))
	box.wall_along_z("entry", laminate, PARTITION_X + 0.015, 0.03, Vector2(CAB.y, ENTRY.y), Vector2(0, HEIGHT))
	box.wall_along_x("rear", laminate, REAR.y, 0.05, Vector2(-HALF, HALF), Vector2(0, HEIGHT), [REAR_WINDOW])
	box.wall_along_x("close", laminate, REAR.x, 0.05, Vector2(-HALF, PARTITION_X), Vector2(0, HEIGHT))
	# Koridorun pirinç kenar şeritleri
	for span in [Vector2(ENTRY.y, WAGONS[0].y), WAGONS[1], Vector2(ROOMS_START[1], REAR.x)]:
		for x in [PARTITION_X + 0.05, HALF - 0.05]:
			box.box("trim%d" % int(span.x), DKGreybox.paint(BRASS, 0.03), Vector3(x, 0.012, (span.x + span.y) * 0.5), Vector3(0.05, 0.024, span.y - span.x), false)
	for side in [-1, 1]:
		for w in _windows(side):
			if w[2] > 0.0:
				_window(box, Vector3(side * HALF, (w[2] + w[3]) * 0.5, (w[0] + w[1]) * 0.5), Vector2(w[1] - w[0], w[3] - w[2]), PI * 0.5)
	_window(box, Vector3(0, (WINDSCREEN[2] + WINDSCREEN[3]) * 0.5, CAB.x), Vector2(WINDSCREEN[1] - WINDSCREEN[0], WINDSCREEN[3] - WINDSCREEN[2]), 0.0)
	_window(box, Vector3((REAR_WINDOW[0] + REAR_WINDOW[1]) * 0.5, (REAR_WINDOW[2] + REAR_WINDOW[3]) * 0.5, REAR.y), Vector2(REAR_WINDOW[1] - REAR_WINDOW[0], REAR_WINDOW[3] - REAR_WINDOW[2]), 0.0)
	box.finish()


## İki vagon arasındaki körüklü geçit.
func _build_gangway(span: Vector2) -> void:
	var middle := (span.x + span.y) * 0.5
	var length := span.y - span.x
	var center := (PASSAGE.x + PASSAGE.y) * 0.5
	var wide := PASSAGE.y - PASSAGE.x + 0.25
	var rubber := DKGreybox.paint(Color(0.16, 0.15, 0.15))
	for layer in [INSIDE, 1]:
		var box := DKGreybox.new(self, layer)
		var section := "gangway%d" % int(middle)
		var solid: bool = layer == INSIDE
		box.box(section, DKGreybox.paint(Color(0.3, 0.3, 0.31), 0.12), Vector3(center, -0.055, middle), Vector3(wide, 0.1, length + 0.06), solid)
		for i in 5:
			var fold := 0.0 if i % 2 == 0 else 0.06
			var z := span.x + length * (i + 0.5) / 5.0
			for x in [PASSAGE.x - 0.05 - fold, PASSAGE.y + 0.05 + fold]:
				box.box(section, rubber, Vector3(x, PASSAGE_HEIGHT * 0.5 + 0.01, z), Vector3(0.08, PASSAGE_HEIGHT + 0.14, length / 5.0 + 0.01), solid)
			box.box(section, rubber, Vector3(center, PASSAGE_HEIGHT + 0.06 + fold, z), Vector3(wide - 0.05, 0.06, length / 5.0 + 0.01), false)
		box.finish()
	_ghost(Vector3(SIDE + 0.05, 0.8, middle), Vector3(0.1, 3.0, length + 0.2))
	var coupler := DKGreybox.new(self)
	coupler.box("coupler", DKGreybox.paint(DARK), Vector3(0, -0.42, middle), Vector3(0.24, 0.2, length + 0.8), false)
	coupler.finish()


func _sections() -> Array:
	var out := [
		{"name": "cab", "z": CAB, "paint": DKGreybox.paint(OCHRE)},
		{"name": "entry", "z": ENTRY, "paint": DKGreybox.paint(LAMINATE), "west": DKGreybox.paint(OCHRE)},
	]
	out.append({"name": "wc", "z": WC, "paint": DKGreybox.paint(LAMINATE)})
	out.append({"name": "tea", "z": TEA, "paint": DKGreybox.paint(LAMINATE)})
	out.append({"name": "office", "z": OFFICE, "paint": DKGreybox.paint(LAMINATE)})
	for i in COMPARTMENTS:
		var z := compartment_z(i)
		out.append({"name": "side%d" % i, "z": Vector2(z, z + COMPARTMENT_LENGTH), "paint": DKGreybox.paint(LAMINATE)})
	out.append({"name": "rear", "z": REAR, "paint": DKGreybox.paint(LAMINATE)})
	return out


## Yan duvar boşlukları [z0, z1, y0, y1]. y0 = 0 olan giriş kapısıdır.
func _windows(side: int) -> Array:
	var out: Array = [[-8.3, -6.95, 1.0, 2.1]]
	if side > 0:
		out.append([-6.0, -5.1, 0.0, 2.0])
		out.append([-4.05, -3.2, 0.9, 2.1])
		out.append([-2.6, -1.3, 0.9, 2.1])
		out.append([-0.35, 1.55, 0.9, 2.1])
	else:
		out.append([-6.0, -5.0, 1.2, 1.85])
		out.append([-4.05, -3.55, 1.45, 1.85])
		out.append([-2.5, -1.5, 1.25, 1.8])
		out.append([-0.4, 1.0, 1.0, 2.0])
	for i in COMPARTMENTS:
		var z := compartment_z(i)
		out.append([z + 1.1, z + 2.15, 0.95, 1.95] if side < 0 else [z + 0.45, z + 2.05, 0.9, 2.1])
	return out


func _within(openings: Array, z_range: Vector2) -> Array:
	return openings.filter(func(o: Array) -> bool: return o[0] >= z_range.x and o[1] <= z_range.y)


func _window(box: DKGreybox, at: Vector3, size: Vector2, yaw: float) -> void:
	var turn := Basis(Vector3.UP, yaw)
	var angles := Vector3(0, yaw, 0)
	var section := "window%d" % roundi(at.z / 2.5)
	var frame := DKGreybox.paint(CREAM.darkened(0.25))
	for y in [-1, 1]:
		box.box(section, frame, at + turn * Vector3(0, y * size.y * 0.5, 0), Vector3(size.x + 0.08, 0.05, 0.16), false, angles)
	for x in [-1, 1]:
		box.box(section, frame, at + turn * Vector3(x * size.x * 0.5, 0, 0), Vector3(0.05, size.y + 0.08, 0.16), false, angles)
	box.box("glass%d" % roundi(at.z / 9.0), DKGreybox.glow(Color(0.45, 0.55, 0.7, 0.07)), at, Vector3(size.x, size.y, 0.01), false, angles)
	# Camın çarpışması ayrı gövdededir: bakış geçer, oyuncu geçmez
	var pane := _ghost(at, Vector3(size.x, size.y, 0.01)).get_parent() as StaticBody3D
	pane.rotation.y = yaw
	pane.add_to_group(GLASS)


## Dış gövde: ER9 banliyö trenine benzer. Yuvarlak burunlu iki uç, yivli yeşil yan duvarlar, turuncu kuşaklar, gri kubbeli çatı.
## Motoru dizeldir: çatıda pantograf yoktur. Rakam ve yazılar bizimdir, gerçek trenin armaları kullanılmaz.
func _build_outside() -> void:
	var box := DKGreybox.new(self)
	box.occludes = true
	var green := DKGreybox.paint(SIDE_GREEN, 0.09)
	var rib := DKGreybox.paint(SIDE_GREEN.lightened(0.09), 0.09)
	var metal := DKGreybox.paint(DARK)
	var steel := DKGreybox.paint(ROOF_GREY.darkened(0.25), 0.1)
	var width := Vector2(-SIDE - 0.02, SIDE + 0.02)
	for wagon in WAGONS.size():
		var ends := WAGONS[wagon] + Vector2(-0.05, 0.05)
		var tag := str(wagon)
		for side in [-1, 1]:
			var openings := _within(_windows(side), ends)
			box.wall_along_z("out%s%d" % [tag, side], green, side * SIDE, 0.05, ends, Vector2(-0.3, EAVES), openings)
			_build_ribs(box, "rib%s%d" % [tag, side], rib, side, ends, openings)
			for w in openings:
				_build_window_bars(box, "bars%s%d" % [tag, side], side, w)
			# Vagon uçlarındaki köşe dikmeleri
			for z in [ends.x + 0.045, ends.y - 0.045]:
				box.box("post" + tag, metal, Vector3(side * (SIDE + 0.015), EAVES * 0.5 - 0.15, z), Vector3(0.05, EAVES + 0.29, 0.05), false)
		var passage := [[PASSAGE.x, PASSAGE.y, 0.0, PASSAGE_HEIGHT]]
		var is_front := wagon == 0
		var is_last := wagon == WAGONS.size() - 1
		box.wall_along_x("front" + tag, green, ends.x, 0.05, width, Vector2(-0.3, EAVES), [WINDSCREEN] if is_front else passage)
		box.wall_along_x("back" + tag, green, ends.y, 0.05, width, Vector2(-0.3, EAVES), [REAR_WINDOW] if is_last else passage)
		_build_roof(ends)
		var middle := (ends.x + ends.y) * 0.5
		var length := ends.y - ends.x
		# Çatıdaki mantar havalandırmalar
		var count := int(length / 2.2)
		for i in count:
			var z := ends.x + length * (i + 0.5) / count
			for x in [-0.75, 0.75]:
				box.add_mesh("vents" + tag, steel, _cylinder(0.15, 0.13, 0.1), Transform3D(Basis.IDENTITY, Vector3(x, 3.13, z)))
				box.add_mesh("vents" + tag, steel, _cylinder(0.08, 0.08, 0.14), Transform3D(Basis.IDENTITY, Vector3(x, 3.03, z)))
		box.box("frame" + tag, metal, Vector3(0, -0.36, middle), Vector3(3.1, 0.14, length - 0.4), false)
		box.box("frame" + tag, metal, Vector3(0, -0.55, middle), Vector3(2.7, 0.34, length * 0.24), false)
		for z in [ends.x + 2.7, ends.y - 2.7]:
			box.box("frame" + tag, metal, Vector3(0, -0.5, z), Vector3(2.2, 0.24, 2.6), false)
			for dz in [-0.85, 0.85]:
				_build_axle(z + dz)
		for side in [-1, 1]:
			_text("761-%d" % (wagon + 1), Vector3(side * (SIDE + 0.045), 0.42, middle), side * PI * 0.5, 0.02, Color(0.82, 0.82, 0.76), 1)
	# Tuvaletin ve çay ocağının bacası, motorun egzozu
	box.box("vent", metal, Vector3(-1.1, 3.15, -2.0), Vector3(0.14, 0.4, 0.14), false)
	box.box("vent", steel, Vector3(0, 3.15, 0.8), Vector3(0.8, 0.24, 1.3), false)
	box.box("vent", metal, Vector3(0, 3.33, 0.8), Vector3(0.18, 0.2, 0.4), false)
	box.finish()
	_build_nose(CAB.x - 0.05, -1.0)
	_build_nose(REAR.y + 0.05, 1.0)
	# Pencerelerden kara düşen ışık
	var spill := DKGreybox.glow(Color(1.0, 0.5, 0.2, 0.15))
	var glow_root := Node3D.new()
	add_child(glow_root)
	var glow := DKGreybox.new(glow_root)
	for side in [-1, 1]:
		for w in _windows(side):
			if w[2] > 0.0:
				glow.box("spill", spill, Vector3(side * 3.6, DKWorldScroller.GROUND_Y + 0.03, (w[0] + w[1]) * 0.5), Vector3(1.7, 0.01, w[1] - w[0]), false)
	glow.finish()
	DKDaylight.night_only(glow_root)


## Yan duvarın yatay yivleri. Pencere ve kapıda kesilir.
func _build_ribs(box: DKGreybox, section: String, paint: Material, side: int, ends: Vector2, openings: Array) -> void:
	for y in [-0.2, -0.06, 0.08, 0.22, 0.36, 0.5, 0.64, 0.78, 2.32, 2.42]:
		var cursor := ends.x
		var cuts := openings.filter(func(o: Array) -> bool: return y > o[2] - 0.04 and y < o[3] + 0.04)
		for cut in cuts + [[ends.y, ends.y]]:
			var length: float = cut[0] - cursor
			if length > 0.05:
				box.box(section, paint, Vector3(side * (SIDE + 0.032), y, cursor + length * 0.5), Vector3(0.022, 0.035, length), false)
			cursor = cut[1]


## Pencere çerçevesi: ortada dikme, üstte açılır kanadın çıtası. Kapıda ve küçük pencerede dikme yoktur.
func _build_window_bars(box: DKGreybox, section: String, side: int, w: Array) -> void:
	if w[2] == 0.0:
		return
	var metal := DKGreybox.paint(Color(0.42, 0.44, 0.42), 0.05)
	var center := Vector3(side * (SIDE + 0.025), (w[2] + w[3]) * 0.5, (w[0] + w[1]) * 0.5)
	var size := Vector2(w[1] - w[0], w[3] - w[2])
	for y in [w[2], w[3]]:
		box.box(section, metal, Vector3(center.x, y, center.z), Vector3(0.05, 0.045, size.x + 0.05), false)
	for z in [w[0], w[1]]:
		box.box(section, metal, Vector3(center.x, center.y, z), Vector3(0.05, size.y, 0.045), false)
	if size.x > 0.8:
		box.box(section, metal, center, Vector3(0.03, size.y, 0.035), false)


func _cylinder(top: float, bottom: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 10
	mesh.rings = 1
	return mesh


## Kubbeli çatı: ROOF kesiti vagon boyunca uzatılır.
func _build_roof(ends: Vector2) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var outline: Array[Vector2] = []
	for row in ROOF:
		outline.append(Vector2(row[1], row[0]))
	for i in range(ROOF.size() - 2, -1, -1):
		outline.append(Vector2(-ROOF[i][1], ROOF[i][0]))
	for i in outline.size() - 1:
		var a := outline[i]
		var b := outline[i + 1]
		_quad(tool, Vector3(a.x, a.y, ends.x), Vector3(a.x, a.y, ends.y), Vector3(b.x, b.y, ends.y), Vector3(b.x, b.y, ends.x))
		for z in [ends.x - 0.004, ends.y + 0.004]:   # yan duvarın ucuyla aynı düzlemde kalmasın
			for p in [a, b, Vector2(0, ROOF[0][0])]:
				tool.add_vertex(Vector3(p.x, p.y, z))
	_add_surface(tool, ROOF_GREY)


## Trenin yuvarlak burnu. forward: -1 ön, +1 arka. Kesitler NOSE içindedir: [y, yarı genişlik, derinlik].
func _build_nose(wall_z: float, forward: float) -> void:
	var is_front := forward < 0.0
	for i in NOSE.size() - 1:
		var low := _nose_ring(NOSE[i], wall_z, forward)
		var high := _nose_ring(NOSE[i + 1], wall_z, forward)
		var kind: String = NOSE[i][3]
		if kind == "glass":
			# Yanda iki dar cam, önde ortası kırık tek geniş cam: ortada dikme yoktur
			_build_windscreen([low[0], low[1], high[1], high[0]])
			_build_windscreen([low[1], low[2], low[3], high[3], high[2], high[1]])
			_build_windscreen([low[3], low[4], high[4], high[3]])
			continue
		for facet in 4:
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			tool.set_smooth_group(-1)
			_quad(tool, low[facet], low[facet + 1], high[facet + 1], high[facet])
			var color: Color = NOSE_COLORS["green" if kind == "badge" and facet in [0, 3] else kind]
			_add_surface(tool, color)
	for i in ROOF.size() - 1:
		var low := _nose_ring(ROOF[i], wall_z, forward)
		var high := _nose_ring(ROOF[i + 1], wall_z, forward)
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_smooth_group(-1)
		for facet in 4:
			_quad(tool, low[facet], low[facet + 1], high[facet + 1], high[facet])
		_add_surface(tool, ROOF_GREY)
	var box := DKGreybox.new(self)
	var dark := DKGreybox.paint(DARK)
	var green := DKGreybox.paint(NOSE_COLORS["green"], 0.06)
	var tip := wall_z + forward * 0.62
	var facing := Basis(Vector3.RIGHT, PI * 0.5)
	# Çatıdaki büyük far ve iki yanındaki küçük lambalar
	box.add_mesh("nose", dark, _cylinder(0.25, 0.25, 0.5), Transform3D(facing, Vector3(0, 2.81, wall_z + forward * 0.2)))
	box.add_mesh("nose", DKGreybox.paint(ROOF_GREY), _cylinder(0.27, 0.27, 0.06), Transform3D(facing, Vector3(0, 2.81, wall_z + forward * 0.43)))
	box.add_mesh("lens", DKGreybox.paint(Color(0.34, 0.36, 0.38)), _cylinder(0.19, 0.19, 0.02), Transform3D(facing, Vector3(0, 2.81, wall_z + forward * 0.465)))
	if is_front:
		_lens = Node3D.new()
		add_child(_lens)
		var lens := DKGreybox.new(_lens)
		lens.add_mesh("lens", DKGreybox.glow(Color(1.0, 0.96, 0.78)), _cylinder(0.19, 0.19, 0.02), Transform3D(facing, Vector3(0, 2.81, wall_z + forward * 0.472)))
		lens.finish()
	var small := DKGreybox.glow(Color(1.0, 0.93, 0.7) if is_front else Color(0.85, 0.08, 0.05))
	for x in [-1.46, 1.46]:
		# Yandaki lambalar çıkık yuvaların içindedir: önde beyaz, arkada kırmızı yanar
		box.add_mesh("nose", green, _cylinder(0.13, 0.15, 0.3), Transform3D(facing, Vector3(x, 0.45, wall_z + forward * 0.33)))
		box.add_mesh("small", small, _cylinder(0.075, 0.075, 0.02), Transform3D(facing, Vector3(x, 0.45, wall_z + forward * 0.485)))
		box.add_mesh("nose", dark, _cylinder(0.06, 0.07, 0.2), Transform3D(facing, Vector3(x, 2.65, wall_z + forward * 0.25)))
		if is_front:
			box.box("nose", dark, Vector3(signf(x) * 1.96, 1.5, wall_z - 0.1), Vector3(0.2, 0.03, 0.03), false)
			box.box("nose", dark, Vector3(signf(x) * 2.02, 1.5, wall_z - 0.12), Vector3(0.04, 0.26, 0.14), false)
	# Koşum takımı, kar kürüyen önlüğün yarıkları, tutamaklar
	box.box("nose", dark, Vector3(0, -0.2, tip), Vector3(0.44, 0.34, 0.12), false)
	box.box("nose", DKGreybox.paint(Color(0.24, 0.23, 0.22)), Vector3(0, -0.22, tip + forward * 0.12), Vector3(0.24, 0.2, 0.28), false)
	for i in 5:
		for side in [-1.0, 1.0]:
			var x: float = side * (0.36 + i * 0.19)
			box.box("nose", dark, Vector3(x, -0.6, wall_z + forward * (0.605 - absf(x) * 0.17)), Vector3(0.05, 0.24, 0.05), false, Vector3(0, forward * side * 0.2, 0))
	box.finish()
	_ghost(Vector3(0, 1.0, wall_z + forward * 0.3), Vector3(3.4, 3.8, 0.6))
	var yaw := PI if is_front else 0.0
	# Sefer numarası peron tarafındaki ön yüzde
	_text("761", Vector3(0.72, 0.16, wall_z + forward * 0.545), yaw + forward * 0.165, 0.022, Color(0.9, 0.9, 0.84), 1)


## Burnun bir yüksekliğindeki beş köşesi, soldan sağa.
func _nose_ring(row: Array, wall_z: float, forward: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for corner in [Vector2(-1, 0), Vector2(-0.77, 0.63), Vector2(0, 1), Vector2(0.77, 0.63), Vector2(1, 0)]:
		out.append(Vector3(corner.x * float(row[1]), row[0], wall_z + forward * corner.y * float(row[2])))
	return out


## Kabin camı: köşeleri verilen açıklığın çevresine ince lastik çerçeve, ortasına cam.
func _build_windscreen(corners: Array) -> void:
	const RIM := 0.04
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var half := corners.size() / 2
	var inner: Array[Vector3] = []
	for i in corners.size():
		var c: Vector3 = corners[i]
		var up := RIM if i < half else -RIM
		var toward := Vector3.ZERO     # yalnızca iki uçtaki köşeler içeri çekilir, ortadaki kırıkta çerçeve yoktur
		if i in [0, half]:
			toward = corners[i + 1] - c
		elif i in [half - 1, corners.size() - 1]:
			toward = corners[i - 1] - c
		inner.append(c + Vector3(toward.x, 0, toward.z).normalized() * RIM + Vector3(0, up, 0))
	for i in corners.size():
		var next := (i + 1) % corners.size()
		_quad(tool, corners[i], corners[next], inner[next], inner[i])
	_add_surface(tool, NOSE_COLORS["green"])
	var pane := SurfaceTool.new()
	pane.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in half - 1:
		_quad(pane, inner[i], inner[i + 1], inner[corners.size() - 2 - i], inner[corners.size() - 1 - i])
	var glass := MeshInstance3D.new()
	glass.mesh = pane.commit()
	glass.material_override = DKGreybox.glow(Color(0.45, 0.55, 0.7, 0.07)).duplicate()
	glass.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	add_child(glass)


func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for p in [a, b, c, a, c, d]:
		tool.add_vertex(p)


## Kutu olmayan gövde yüzeyi. İki yüzü de görünsün diye ters çevrilmiş eşi de eklenir; hepsi _join_surfaces ile tek ağ olur.
func _add_surface(tool: SurfaceTool, color: Color) -> void:
	tool.generate_normals()
	tool.deindex()
	var front := DKGreybox.tinted(tool.commit_to_arrays(), DKGreybox.paint(color, 0.07), Vector2.ZERO)
	var back := front.duplicate(true)
	(back[Mesh.ARRAY_VERTEX] as PackedVector3Array).reverse()
	var normals: PackedVector3Array = back[Mesh.ARRAY_NORMAL]
	normals.reverse()
	for i in normals.size():
		normals[i] = -normals[i]
	back[Mesh.ARRAY_NORMAL] = normals
	var middle: float = front[Mesh.ARRAY_VERTEX][0].z
	var wagon := 0 if middle < WAGONS[1].x - 0.4 else (1 if middle < WAGONS[2].x - 0.4 else 2)
	_surfaces[wagon].append_array([front, back])


func _join_surfaces() -> void:
	for parts in _surfaces:
		var body := MeshInstance3D.new()
		body.mesh = DKGreybox.join(parts)
		body.material_override = DKGreybox.painted()
		add_child(body)
	_surfaces.clear()


func _build_axle(z: float) -> void:
	var axle := Node3D.new()
	axle.position = Vector3(0, -0.54, z)
	add_child(axle)
	_wheels.append(axle)
	var box := DKGreybox.new(axle)
	var wheel := CylinderMesh.new()
	wheel.top_radius = 0.42
	wheel.bottom_radius = 0.42
	wheel.height = 0.1
	wheel.radial_segments = 10
	wheel.rings = 1
	for x in [-GAUGE, GAUGE]:
		box.add_mesh("wheel", DKGreybox.paint(Color(0.2, 0.19, 0.2)), wheel, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x, 0, 0)))
		box.box("spoke", DKGreybox.paint(Color(0.34, 0.33, 0.33)), Vector3(x, 0, 0), Vector3(0.13, 0.66, 0.1), false)
	box.finish()


# --- Kabin ---

func _build_cab() -> void:
	var box := DKGreybox.new(self, INSIDE)
	var panel := DKGreybox.paint(CREAM.lerp(OCHRE, 0.4))
	box.box("console", panel, Vector3(0, 0.45, -8.2), Vector3(HALF * 2 - 0.1, 0.9, 0.7))
	# Gösterge panosu: kadranlardan her yandan taşan bir çerçevesi vardır
	box.box("console", panel, Vector3(-0.58, 1.045, -8.42), Vector3(1.6, 0.29, 0.16), false)
	box.box("console", DKGreybox.paint(BRASS, 0.03), Vector3(-0.58, 1.195, -8.415), Vector3(1.62, 0.014, 0.18), false)
	box.box("console", DKGreybox.paint(DARK), Vector3(0.35, 0.92, -8.02), Vector3(0.16, 0.04, 0.26), false)
	box.box("console", DKGreybox.paint(BRASS, 0.03), Vector3(0.62, 0.97, -8.36), Vector3(0.12, 0.13, 0.12), false)
	box.finish()
	home = DKTrainHome.new()
	add_child(home)

	_speed_needle = _gauge(Vector3(-1.2, GAUGE_Y, -8.335), 11, 270.0, "KM/S")
	var clock := _gauge(Vector3(-0.92, GAUGE_Y, -8.335), 12, 330.0, "")
	_minute_hand = clock
	_hour_hand = _needle(clock.get_parent(), 0.05, 0.012)
	_pressure_needle = _gauge(Vector3(-0.64, GAUGE_Y, -8.335), 9, 270.0, "BAR")
	var counter := DKGreybox.new(self, INSIDE)
	counter.box("counter", DKGreybox.paint(DARK), Vector3(-0.17, GAUGE_Y, -8.335), Vector3(0.46, 0.13, 0.02), false)
	counter.finish()
	_odometer = _text("KM", Vector3(-0.17, GAUGE_Y, -8.32), 0.0, 0.0056, Color(0.95, 0.85, 0.6), INSIDE)

	_lever = Node3D.new()
	_lever.position = Vector3(0.35, 0.93, -8.02)
	add_child(_lever)
	var arm := DKGreybox.new(_lever, INSIDE)
	arm.box("arm", DKGreybox.paint(BRASS, 0.03), Vector3(0, 0.11, 0), Vector3(0.03, 0.22, 0.03), false)
	arm.box("arm", DKGreybox.paint(Color(0.45, 0.1, 0.08), 0.03), Vector3(0, 0.24, 0), Vector3(0.12, 0.05, 0.05), false)
	arm.finish()
	var handle := DKInteractable.create(self, Vector3(0.35, 1.05, -8.02), Vector3(0.3, 0.4, 0.45), func() -> String:
		return tr("Hız kolu: %s · tekerlek ya da sol / sağ tık") % tr(drive.lever_label()))
	handle.used.connect(func(steps: int) -> void: drive.move_lever(steps))


## Yuvarlak gösterge. İbresini döndürür.
func _gauge(at: Vector3, ticks: int, sweep: float, caption: String) -> Node3D:
	var gauge := Node3D.new()
	gauge.position = at
	add_child(gauge)
	var dial := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * GAUGE_SIZE
	dial.mesh = quad
	dial.layers = INSIDE
	var material := StandardMaterial3D.new()
	material.albedo_texture = _dial_texture(ticks, sweep)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	material.emission_enabled = true
	material.emission = Color(0.25, 0.2, 0.12)
	dial.material_override = material
	gauge.add_child(dial)
	if caption != "":
		_text(caption, at + Vector3(0, -0.055, 0.004), 0.0, 0.0022, Color(0.15, 0.13, 0.12), INSIDE)
	return _needle(gauge, 0.078, 0.008)


func _needle(gauge: Node3D, length: float, width: float) -> Node3D:
	var needle := Node3D.new()
	needle.position.z = 0.008
	gauge.add_child(needle)
	needle.name = "Needle"
	var box := DKGreybox.new(needle, INSIDE)
	box.box("needle", DKGreybox.glow(Color(0.1, 0.07, 0.07)), Vector3(0, length * 0.42, 0), Vector3(width, length, 0.004), false)
	box.finish()
	return needle


func _dial_texture(ticks: int, sweep: float) -> ImageTexture:
	var size := 192
	var image := Image.create(size, size, true, Image.FORMAT_RGBA8)
	var center := Vector2.ONE * (size - 1) * 0.5
	var rim := size * 0.49
	for y in size:
		for x in size:
			var r := Vector2(x, y).distance_to(center)
			if r < rim:
				image.set_pixel(x, y, Color(0.86, 0.82, 0.7).lerp(Color(0.1, 0.09, 0.09), clampf(r - rim * 0.88, 0.0, 1.0)))
	for i in ticks:
		var angle := deg_to_rad(-sweep * 0.5 + sweep * i / (ticks - 1)) if sweep < 300.0 else TAU * i / ticks
		var along := Vector2(sin(angle), -cos(angle))
		for r in range(int(rim * 0.68), int(rim * 0.84)):
			for w in range(-2, 3):
				var p := center + along * r + along.orthogonal() * w
				image.set_pixel(roundi(p.x), roundi(p.y), Color(0.12, 0.1, 0.1))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


# --- Koridor ve kompartımanlar ---

func _build_compartment(index: int) -> void:
	var z := compartment_z(index)
	var section := "room%d" % index
	var box := DKGreybox.new(self, INSIDE)
	var wall := DKGreybox.paint(LAMINATE.darkened(0.08))
	if index % ROOMS_PER_WAGON > 0:   # ilkinin duvarı vagonun ön duvarıdır
		box.wall_along_x(section, wall, z, 0.05, Vector2(-HALF, PARTITION_X), Vector2(0, HEIGHT))
	box.wall_along_z(section, wall, PARTITION_X, 0.05, Vector2(z, z + COMPARTMENT_LENGTH), Vector2(0, HEIGHT), [[z + 1.4, z + 2.15, 0.0, 2.0]])
	# İki ranza, arkadaki duvara dayalı
	var frame := DKGreybox.paint(Color(0.3, 0.2, 0.13))
	var sheet := DKGreybox.paint(Color(0.62, 0.62, 0.6))
	var blanket := DKGreybox.paint(Color(0.33, 0.16, 0.14))
	for y in [0.42, 1.36]:
		box.box(section, frame, Vector3(-0.8, y, z + 0.4), Vector3(1.85, 0.08, 0.72))
		box.box(section, sheet, Vector3(-0.8, y + 0.08, z + 0.4), Vector3(1.8, 0.1, 0.66), false)
		box.box(section, blanket, Vector3(-0.495, y + 0.14, z + 0.4), Vector3(1.2, 0.05, 0.68), false)
		box.box(section, sheet, Vector3(-1.5, y + 0.17, z + 0.4), Vector3(0.32, 0.1, 0.5), false)
	box.box(section, frame, Vector3(-1.52, 0.72, z + 1.65), Vector3(0.42, 0.05, 0.6))
	# Bagaj rafı ve palto askısı
	box.box(section, frame, Vector3(-1.05, 1.95, z + 2.33), Vector3(1.3, 0.04, 0.28), false)
	for x in [-1.4, -1.1, -0.8]:
		box.box(section, DKGreybox.paint(BRASS, 0.03), Vector3(x, 1.7, z + 2.44), Vector3(0.03, 0.08, 0.06), false)
	box.finish()
	_sliding_door(z + 1.4, tr("%d. kompartıman") % (index + 1), str(index + 1))


## Koridora açılan sürgülü kapı. from: boşluğun başladığı z, genişliği 0.75. Kapı duvarın önündeki raya asılıdır,
## açılınca duvarın koridor yüzünde durur; yolunda afiş, lamba ya da tabela olmaz.
func _sliding_door(from: float, title: String, sign_text: String) -> void:
	var center := from + 0.375
	var hang := PARTITION_X + 0.07
	var casing := DKGreybox.new(self, INSIDE)
	var trim := DKGreybox.paint(Color(0.27, 0.19, 0.13))
	var brass := DKGreybox.paint(BRASS, 0.03, 0.01)
	# Pervaz boşluğun içine LIP kadar taşar: duvarın kesitiyle aynı düzlemde kalırsa iki yüzey titreşir
	const LIP := 0.012
	for edge in [from - 0.02 + LIP, from + 0.77 - LIP]:
		casing.box("casing", trim, Vector3(PARTITION_X, 1.0 - LIP * 0.5, edge), Vector3(0.066, 2.0 - LIP, 0.04), false)
	casing.box("casing", trim, Vector3(PARTITION_X, 2.02 - LIP, center), Vector3(0.066, 0.04, 0.83 - LIP * 2.0), false)
	# Ray, tutucuları ve iki ucundaki durdurucular
	casing.box("rail", brass, Vector3(hang, 2.09, from - 0.02), Vector3(0.016, 0.034, 1.62), false)
	for z in [from - 0.8, from - 0.02, from + 0.76]:
		casing.box("rail", brass, Vector3(PARTITION_X + 0.045, 2.09, z), Vector3(0.05, 0.05, 0.03), false)
	casing.finish()
	var door := Node3D.new()
	add_child(door)
	var leaf := DKGreybox.new(door, INSIDE)
	var paint := DKGreybox.paint(Color(0.46, 0.37, 0.25))
	var panel := DKGreybox.paint(Color(0.38, 0.29, 0.19))
	leaf.box("leaf", paint, Vector3(hang, 1.0, center), Vector3(0.034, 1.97, 0.8), false)
	for part in [[0.36, 0.5], [0.95, 0.5], [1.46, 0.34]]:
		leaf.box("leaf", panel, Vector3(hang + 0.018, part[0], center), Vector3(0.006, part[1], 0.6), false)
	for z in [-0.26, 0.26]:   # rayda yürüyen makaralar
		leaf.box("leaf", brass, Vector3(hang + 0.012, 2.05, center + z), Vector3(0.012, 0.13, 0.04), false)
		leaf.box("leaf", brass, Vector3(hang + 0.014, 2.115, center + z), Vector3(0.014, 0.05, 0.05), false)
	leaf.box("leaf", brass, Vector3(hang + 0.03, 1.02, from + 0.69), Vector3(0.028, 0.2, 0.022), false)
	leaf.box("leaf", brass, Vector3(hang - 0.018, 1.02, from + 0.66), Vector3(0.004, 0.12, 0.04), false)
	leaf.finish()
	_text(sign_text, Vector3(hang + 0.023, 1.8, center), PI * 0.5, 0.0085, Color(0.95, 0.8, 0.42), INSIDE).reparent(door)
	var state := {"open": false}
	var handle := DKInteractable.create(door, Vector3(hang, 1.0, center), Vector3(0.05, 1.98, 0.8), func() -> String:
		return "%s: %s" % [title, "kapat" if state["open"] else tr("aç")])
	handle.used.connect(func(_steps: int) -> void:
		state["open"] = not state["open"]
		var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		tween.tween_property(door, "position:z", -DOOR_TRAVEL if state["open"] else 0.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT))


# --- İdare vagonu ---

## Tuvalet, çay kahve köşesi ve idare masası. Kullanılan eşyalar DKComforts içindedir.
func _build_office_wagon() -> void:
	var box := DKGreybox.new(self, INSIDE)
	box.occludes = true
	var wall := DKGreybox.paint(LAMINATE.darkened(0.08))
	var wood := DKGreybox.paint(Color(0.34, 0.23, 0.15))
	var steel := DKGreybox.paint(Color(0.45, 0.47, 0.46), 0.08)
	var dark := DKGreybox.paint(DARK)
	var paper := DKGreybox.paint(Color(0.72, 0.68, 0.57))
	# Tuvalet: fayans, dolap kapısı yok, ayna
	box.wall_along_x("wc", wall, WC.x, 0.05, Vector2(-HALF, PARTITION_X), Vector2(0, HEIGHT))
	box.wall_along_x("wc", wall, WC.y, 0.05, Vector2(-HALF, PARTITION_X), Vector2(0, HEIGHT))
	box.wall_along_z("wc", wall, PARTITION_X, 0.05, WC, Vector2(0, HEIGHT), [[-3.82, -3.07, 0.0, 2.0]])
	var tile := DKGreybox.paint(Color(0.6, 0.66, 0.64), 0.1)
	box.box("tile", tile, Vector3(-0.8, 0.006, -3.8), Vector3(1.86, 0.012, 1.54), false)
	box.box("tile", tile, Vector3(-0.8, 0.6, WC.x + 0.03), Vector3(1.86, 1.2, 0.012), false)
	box.box("tile", tile, Vector3(-0.8, 0.6, WC.y - 0.03), Vector3(1.86, 1.2, 0.012), false)
	box.box("tile", tile, Vector3(-HALF + 0.03, 0.6, -3.8), Vector3(0.012, 1.2, 1.54), false)
	_sliding_door(-3.82, "Tuvalet", "WC")
	# Çay kahve köşesi: koridora açık tezgâh, dolap, ocak
	box.box("counter", wood, Vector3(-1.42, 0.43, -2.0), Vector3(0.6, 0.86, 1.9))
	box.box("counter", steel, Vector3(-1.4, 0.88, -2.0), Vector3(0.66, 0.04, 1.94), false)
	for z in [-2.45, -1.55]:
		box.box("counter", dark, Vector3(-1.11, 0.45, z), Vector3(0.012, 0.7, 0.02), false)
	box.box("shelf", wood, Vector3(-1.57, 1.95, -2.0), Vector3(0.3, 0.34, 1.9), false)
	box.box("hob", dark, Vector3(-1.42, 0.92, -2.3), Vector3(0.36, 0.05, 0.74), false)
	for i in 5:
		box.box("cups", paper, Vector3(-1.58, 0.95, -1.62 + i * 0.12), Vector3(0.07, 0.09, 0.07), false)
	box.box("tins", DKGreybox.paint(Color(0.46, 0.16, 0.13)), Vector3(-1.6, 0.98, -1.12), Vector3(0.14, 0.17, 0.14), false)
	box.box("tins", DKGreybox.paint(Color(0.24, 0.34, 0.3)), Vector3(-1.4, 0.97, -1.12), Vector3(0.12, 0.14, 0.12), false)
	_text("ÇAY · KAHVE", Vector3(-1.415, 1.95, -2.0), PI * 0.5, 0.008, Color(0.93, 0.86, 0.66), INSIDE)
	# İdare: masa, sandalye, dosya dolabı, daktilo
	box.wall_along_x("office", wall, OFFICE.x, 0.05, Vector2(-HALF, PARTITION_X), Vector2(0, HEIGHT))
	box.wall_along_z("office", wall, PARTITION_X, 0.05, OFFICE, Vector2(0, HEIGHT), [[-0.5, 1.7, 0.0, 2.0]])
	box.box("desk", wood, Vector3(-1.4, 0.74, 0.3), Vector3(0.62, 0.05, 1.5))
	for z in [-0.35, 0.95]:
		box.box("desk", wood, Vector3(-1.4, 0.36, z), Vector3(0.56, 0.72, 0.3))
	box.box("typewriter", dark, Vector3(-1.38, 0.83, 0.3), Vector3(0.32, 0.12, 0.36), false)
	box.box("typewriter", paper, Vector3(-1.5, 0.98, 0.3), Vector3(0.012, 0.22, 0.24), false, Vector3(0, 0, 0.2))
	for i in 4:
		box.box("files", paper, Vector3(-1.4, 0.78 + i * 0.022, 0.85), Vector3(0.24, 0.016, 0.3), false, Vector3(0, i * 0.13, 0))
	box.box("cabinet", steel, Vector3(-1.45, 0.62, -0.75), Vector3(0.52, 1.24, 0.42))
	for y in [0.25, 0.62, 0.99]:
		box.box("cabinet", dark, Vector3(-1.185, y, -0.75), Vector3(0.015, 0.03, 0.14), false)
	box.box("stool", wood, Vector3(-0.72, 0.45, 0.3), Vector3(0.38, 0.05, 0.38))
	box.box("stool", dark, Vector3(-0.72, 0.22, 0.3), Vector3(0.06, 0.44, 0.06), false)
	# Yangın kovaları: idarede ve arka sahanlıkta. İdarenin dip duvarında harita, altında alçak dolap
	for at in [Vector3(-1.55, 0.17, 1.35), Vector3(-1.55, 0.17, 25.65)]:
		box.box("bucket%d" % int(at.z), DKGreybox.paint(Color(0.5, 0.13, 0.1)), at, Vector3(0.26, 0.34, 0.26), false)
	box.box("cabinet", wood, Vector3(-0.8, 0.35, 2.6), Vector3(1.7, 0.7, 0.32))
	for i in 7:
		box.box("cabinet", DKGreybox.paint(Color(0.46, 0.16, 0.13) if i % 3 == 0 else Color(0.3, 0.34, 0.3)), Vector3(-1.5 + i * 0.07, 0.82, 2.63), Vector3(0.05, 0.24, 0.18), false)
	box.finish()


## Biniş kapısı. Yalnızca tren dururken açılır, hareket edince kendiliğinden kapanır. Masa yalnızca garda kurulur.
func _build_entry_door() -> void:
	_door = Node3D.new()
	add_child(_door)
	for layer in [1, INSIDE]:
		var leaf := DKGreybox.new(_door, layer)
		var x := SIDE if layer == 1 else HALF - 0.02
		var paint := DKGreybox.paint(SIDE_GREEN.darkened(0.12) if layer == 1 else CREAM)
		leaf.wall_along_z("leaf", paint, x, 0.03, Vector2(-6.02, -5.08), Vector2(0, 2.0), [[-5.85, -5.25, 1.05, 1.75]])
		leaf.finish()
	var handle := DKInteractable.create(self, Vector3(HALF, 1.0, -5.55), Vector3(0.2, 2.0, 0.9), _door_prompt)
	handle.collision_layer = DKInteractable.TALK_LAYER   # açık kapıdan perona inilebilsin
	handle.used.connect(_use_door)
	# Peronla vagon arasındaki basamak: görünmez rampa üstünde yürünür
	var low := DKStationBuilder.PLATFORM - 0.005
	_platform_only.append(_ramp([Vector2(1.7, 0), Vector2(1.77, 0), Vector2(2.52, low), Vector2(1.7, -0.12), Vector2(2.52, low - 0.1)]))
	var step := DKGreybox.new(self)
	step.box("step", DKGreybox.paint(DARK), Vector3(1.94, -0.16, -5.55), Vector3(0.3, 0.05, 0.86), false)
	step.finish()
	# Trenin önünde ve arkasında perondan raya düşülmesin
	_platform_only.append(_ghost(Vector3(2.0, 0.8, -8.7 - 30.0), Vector3(0.1, 3.0, 60.0)))
	_platform_only.append(_ghost(Vector3(2.0, 0.8, REAR.y + 30.2), Vector3(0.1, 3.0, 60.0)))
	# Gar dışında kara inen açılır basamak: yine görünmez rampa üstünde yürünür
	_field_ramp = _ramp([Vector2(1.72, 0), Vector2(1.84, 0), Vector2(3.3, -1.16), Vector2(1.72, -0.1), Vector2(3.2, -1.2)])
	_field_steps = Node3D.new()
	add_child(_field_steps)
	var ladder := DKGreybox.new(_field_steps)
	var metal := DKGreybox.paint(Color(0.2, 0.2, 0.21))
	for i in 4:
		ladder.box("tread", metal, Vector3(2.02 + i * 0.3, -0.22 - i * 0.235, -5.55), Vector3(0.24, 0.04, 0.8), false)
	for z in [-5.97, -5.13]:
		ladder.box("tread", metal, Vector3(2.5, -0.62, z), Vector3(1.6, 0.09, 0.03), false, Vector3(0, 0, -0.663))
	ladder.finish()
	set_field(false)


## Kapının önündeki görünmez rampa. outline: yandan kesitin köşeleri (x, y). Eşikle aynı hizada başlar, takılacak kenar kalmaz.
func _ramp(outline: Array) -> CollisionShape3D:
	var ramp := _ghost(Vector3(0, 0, -5.55), Vector3.ONE)
	var wedge := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for corner in outline:
		for z in [-0.45, 0.45]:
			points.append(Vector3(corner.x, corner.y, z))
	wedge.points = points
	ramp.shape = wedge
	return ramp


func _ghost(at: Vector3, size: Vector3, tilt := 0.0) -> CollisionShape3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	body.position = at
	body.rotation.z = tilt
	add_child(body)
	return shape


## Peron rampası ile kara inen basamak arasında geçiş yapar.
func set_field(value: bool) -> void:
	field = value
	for shape in _platform_only:
		shape.set_deferred("disabled", value)
	_field_ramp.set_deferred("disabled", not value)
	_field_steps.visible = value


func _at_station() -> bool:
	return station_here.is_valid() and station_here.call() != ""


## Kapıyı engelleyen neden, yoksa "".
func _door_block() -> String:
	if drive.speed_kmh > 0.5:
		return "Biniş kapısı tren dururken açılır"
	if _door_locked:
		return "Biniş kapısı kilitli: kabindeki konsoldan aç"
	if _at_station():
		return ""
	return step_down_block.call() if step_down_block.is_valid() else "Biniş kapısı yalnızca garda açılır"


func _door_prompt() -> String:
	if _door_open:
		return tr("Kapıyı kapat") if field else tr("Sol tık: masayı aç · Sağ tık: kapıyı kapat")
	var block := _door_block()
	if block != "":
		return block
	return "Biniş kapısı: aç" if _at_station() else "Biniş kapısı: aç, aşağı in"


func _use_door(steps: int) -> void:
	if not _door_open:
		if _door_block() == "":
			_door_open = true
			set_field(not _at_station())
			door_opened.emit()
	elif steps < 0 or field:
		_door_open = false
	else:
		desk_requested.emit()


## Afişler koridorda ve kabinde, tablolar kompartımanlarda ve idarededir. Aynı resim yan yana gelmez.
func _hang_pictures() -> void:
	var east := HALF - 0.025
	_picture("goz", Vector3(-east, 1.5, -6.6), PI * 0.5, 0.4)
	_picture("kagit", Vector3(PARTITION_X + 0.03, 1.5, -5.55), PI * 0.5, 0.42)
	_picture("cay", Vector3(-0.65, 1.5, OFFICE.x - 0.025), PI, 0.38)
	_picture("baskan", Vector3(-east, 1.62, -0.72), PI * 0.5, 0.34)
	_picture("tarife", Vector3(east, 1.45, 2.15), -PI * 0.5, 0.42)
	_picture("viyaduk", Vector3(east, 1.5, -0.85), -PI * 0.5, 0.52)
	for i in COMPARTMENTS:
		var z := compartment_z(i)
		if i % 2 == 0:
			_picture(CORRIDOR_POSTERS[i / 2 % CORRIDOR_POSTERS.size()], Vector3(PARTITION_X + 0.025, 1.36, z + 0.31), PI * 0.5, 0.34)
		if i % ROOMS_PER_WAGON < ROOMS_PER_WAGON - 1:
			var id: String = DKPoster.PAINTINGS[i % 3] if i % 2 == 1 else ROOM_POSTERS[i / 2 % ROOM_POSTERS.size()]
			_picture(id, Vector3(east, 1.42, z + COMPARTMENT_LENGTH), -PI * 0.5, 0.5 if i % 2 == 1 else 0.38)
		_picture(DKPoster.PAINTINGS[(i * 2 + 1) % 4], Vector3(-0.92, 1.36, z + COMPARTMENT_LENGTH - 0.025), PI, 0.44)


func _picture(id: String, at: Vector3, yaw: float, width: float) -> void:
	DKPoster.hang(self, id, at, yaw, width, INSIDE)
	var size := DKPoster.size_of(id, width)
	DKInspectView.offer_look(self, "pictures", id, at, Vector3(size.x, size.y, 0.05), yaw)


func _build_lights() -> void:
	var box := DKGreybox.new(self, INSIDE)
	var bulb := DKGreybox.glow(Color(1.0, 0.74, 0.4))
	box.box("bulb", bulb, Vector3(0, 2.43, -8.5), Vector3(0.36, 0.1, 0.08), false)
	_light(Vector3(0, 2.15, -7.8), 3.3, 0.85)
	box.box("bulb", bulb, Vector3(-0.9, HEIGHT - 0.03, -5.3), Vector3(0.16, 0.05, 0.3), false)
	_light(Vector3(-0.9, 2.1, -5.3), 2.3, 0.48)
	box.finish()
	# Vagon lambaları konsoldaki şalterle birlikte söner: [ampulün yeri, boyu, ışığın yeri, erimi, gücü]
	var lamps := [[Vector3(0.95, HEIGHT - 0.03, -5.55), Vector3(0.3, 0.05, 0.16), Vector3(0.95, 2.15, -5.55), 2.7, 0.7]]
	for light in [[Vector3(-0.8, HEIGHT - 0.03, -3.8), 2.3, 0.55], [Vector3(-0.5, HEIGHT - 0.03, -2.0), 2.9, 0.6], [Vector3(-0.6, HEIGHT - 0.03, 0.5), 3.0, 0.65], [Vector3(0.95, HEIGHT - 0.03, 1.9), 2.6, 0.5]]:
		lamps.append([light[0], Vector3(0.16, 0.05, 0.3), light[0] - Vector3(0, 0.27, 0), light[1], light[2]])
	for i in COMPARTMENTS:
		var z := compartment_z(i)
		lamps.append([Vector3(0.95, HEIGHT - 0.025, z + 1.25), Vector3(0.34, 0.04, 0.34), Vector3(0.95, HEIGHT - 0.45, z + 1.25), 2.7, 0.62])
		lamps.append([Vector3(-HALF + 0.07, 1.9, z + 1.65), Vector3(0.06, 0.1, 0.24), Vector3(-1.2, 1.9, z + 1.65), 2.2, 0.5])
	_lit_bulbs = Node3D.new()
	_dead_bulbs = Node3D.new()
	add_child(_lit_bulbs)
	add_child(_dead_bulbs)
	var lit := DKGreybox.new(_lit_bulbs, INSIDE)
	var dead := DKGreybox.new(_dead_bulbs, INSIDE)
	for lamp in lamps:
		lit.box("bulb", bulb, lamp[0], lamp[1], false)
		dead.box("bulb", DKGreybox.paint(Color(0.4, 0.38, 0.34)), lamp[0], lamp[1], false)
		_wagon_lights.append(_light(lamp[2], lamp[3], lamp[4]))
	lit.finish()
	dead.finish()
	_dead_bulbs.visible = false
	_wagon_lights.append(_light(Vector3(0.2, 1.9, 25.1), 2.2, 0.35))
	_beam = SpotLight3D.new()
	var beam := _beam
	beam.position = Vector3(0, 2.81, -9.2)
	beam.rotation_degrees.x = -6.5
	beam.light_color = Color(1.0, 0.93, 0.74)
	beam.light_energy = 9.0
	beam.spot_attenuation = 0.5
	beam.spot_angle_attenuation = 0.7
	beam.spot_range = 90.0
	beam.spot_angle = 26.0
	beam.light_cull_mask = 1
	add_child(beam)
	DKDaylight.night_only(beam)


func _light(at: Vector3, reach: float, energy: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = LAMP
	light.light_energy = energy
	light.omni_range = reach
	light.light_cull_mask = INSIDE
	add_child(light)
	return light


func _text(text: String, at: Vector3, yaw: float, pixel: float, color: Color, layer: int) -> Label3D:
	var label := DKType.sign_label(self, text, at, yaw, pixel, color)
	label.layers = layer
	label.visibility_range_end = 45.0 if layer == 1 else 18.0
	return label
