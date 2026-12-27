class_name DKTrainHome
extends Node3D
## Kabinin arkasındaki oda: memurun evi. Kabinden perdeyle ayrılır. Yatak, komodin ve aile fotoğrafı, sürgülü gardırop, raf, soba, küçük yazı masası.

signal bed_used
signal notice(text: String)
signal letter_used
signal order_used
signal notebook_used

const LAYER := DKTrainCar.INSIDE
const BED := DKTrainCar.BED
const EAST := DKTrainCar.PARTITION_X - 0.03     ## bölmenin kabine bakan yüzü
const BACK := DKTrainCar.HOME.y - 0.025        ## tuvaletin duvarı
## Yoldan kalanlar: x, duvarda mı, yükseklik
const KEEPSAKES := {"thermos": [-1.33, false, 1.911], "tape": [-1.2, false, 1.911], "toy": [-1.04, false, 1.911], "stamp": [-0.9, false, 1.911], "lamp": [-0.78, false, 1.911], "whistle": [-0.66, false, 1.911],
	"oldcard": [-0.8, true, 1.28], "photo": [-0.6, true, 1.28], "page": [-0.62, true, 1.72]}
const STAND := Vector3(-0.8, 0, -3.78)          ## komodin
const BOARD_Z := -4.98                         ## görev kâğıdı ve posta gözü: biniş kapısının karşısı
const WARDROBE := Vector3(-0.1, 0, -4.95)
const TABLE := Vector3(-1.46, 0, -5.85)         ## yazı masası, ikinci pencerenin altında
const CURTAIN_Z := -6.43
const FAMILY := preload("res://assets/items/aile.png")

var lamp_on := true
var bed_prompt := func() -> String: return "Yatak: oyunu kaydet"
var order_prompt := func() -> String: return "Görev kâğıdı: bak"

var _lamp: OmniLight3D
var _shade: MeshInstance3D
var curtain: DKCurtain                 ## kabinle oda arasındaki perde
var window_curtains: Array[DKCurtain] = []
var _wardrobe_open := -1               ## açık kanat, -1 kapalı
var _letter: Node3D


func _ready() -> void:
	_build_bed()
	_build_nightstand()
	_build_wardrobe()
	_build_stove()
	_build_walls()
	_build_board()
	_build_nook()
	_build_curtains()


func _build_bed() -> void:
	var box := DKGreybox.new(self, LAYER)
	var wood := DKGreybox.paint(Color(0.3, 0.2, 0.13))
	var sheet := DKGreybox.paint(Color(0.66, 0.65, 0.6))
	box.box("rest", wood, Vector3(BED.x, 0.36, BED.z), Vector3(0.68, 0.1, 1.72))
	for z in [-5.29, -3.61]:
		box.box("rest", wood, Vector3(BED.x, 0.34, z), Vector3(0.68, 0.68, 0.05), false)
	box.box("rest", sheet, Vector3(BED.x, 0.45, BED.z), Vector3(0.62, 0.1, 1.62), false)
	# Yamalı yorgan: elde kalan kumaşlardan dikilmiş
	var patches := [Color(0.42, 0.17, 0.15), Color(0.24, 0.29, 0.38), Color(0.55, 0.45, 0.27), Color(0.27, 0.35, 0.27)]
	for row in 5:
		for column in 3:
			box.box("quilt", DKGreybox.paint(patches[(row * 2 + column) % 4]), Vector3(BED.x - 0.22 + column * 0.22, 0.515, -5.15 + row * 0.215), Vector3(0.216, 0.05, 0.211), false)
	for row in 5:
		box.box("quilt", DKGreybox.paint(patches[row % 4].darkened(0.12)), Vector3(BED.x + 0.335, 0.44, -5.15 + row * 0.215), Vector3(0.02, 0.17, 0.211), false)
	box.box("quilt", sheet, Vector3(BED.x, 0.52, -4.15), Vector3(0.665, 0.055, 0.12), false)
	box.box("rest", sheet, Vector3(BED.x, 0.55, -3.82), Vector3(0.48, 0.1, 0.3), false, Vector3(-0.14, 0, 0))
	# Yatağın önünde kilim ve terlikler
	for i in 7:
		box.box("rug", DKGreybox.paint([Color(0.44, 0.18, 0.15), Color(0.6, 0.52, 0.36), Color(0.2, 0.25, 0.32)][[0, 1, 0, 2, 0, 1, 0][i]]), Vector3(-0.68, 0.008, -4.81 + i * 0.115), Vector3(0.58, 0.012, 0.115), false)
	for x in [-0.92, -0.8]:
		box.box("slipper", DKGreybox.paint(Color(0.3, 0.2, 0.16)), Vector3(x, 0.03, -3.95 - (x + 0.92) * 0.4), Vector3(0.09, 0.03, 0.24), false, Vector3(0, x + 0.8, 0))
		box.box("slipper", DKGreybox.paint(Color(0.46, 0.34, 0.22)), Vector3(x, 0.055, -4.0 - (x + 0.92) * 0.4), Vector3(0.1, 0.04, 0.12), false, Vector3(0, x + 0.8, 0))
	box.finish()
	var bed := DKInteractable.create(self, BED + Vector3(0, 0.05, -0.12), Vector3(0.68, 0.4, 1.46), func() -> String: return bed_prompt.call())
	bed.used.connect(func(_steps: int) -> void: bed_used.emit())


## Komodin: çekmeceli küçük dolap, üstünde gece lambası, çalar saat, kitap ve aile fotoğrafı.
func _build_nightstand() -> void:
	var box := DKGreybox.new(self, LAYER)
	var wood := DKGreybox.paint(Color(0.36, 0.23, 0.14))
	var light_wood := DKGreybox.paint(Color(0.45, 0.3, 0.18))
	var brass := DKGreybox.paint(DKTrainCar.BRASS, 0.03, 0.01)
	box.box("stand", wood, STAND + Vector3(0, 0.29, 0), Vector3(0.42, 0.58, 0.34))
	box.box("stand", light_wood, STAND + Vector3(0, 0.595, -0.005), Vector3(0.46, 0.03, 0.37), false)
	for y in [0.16, 0.42]:
		box.box("stand", light_wood, STAND + Vector3(0, y, -0.175), Vector3(0.36, 0.22, 0.015), false)
		box.box("stand", brass, STAND + Vector3(0, y + 0.02, -0.19), Vector3(0.08, 0.018, 0.02), false)
	# Kitap ve gözlük
	box.box("book", DKGreybox.paint(Color(0.22, 0.34, 0.31)), STAND + Vector3(0.13, 0.627, -0.08), Vector3(0.12, 0.03, 0.17), false, Vector3(0, 0.3, 0))
	box.box("book", DKGreybox.paint(DKTrainCar.CREAM), STAND + Vector3(0.13, 0.645, -0.08), Vector3(0.115, 0.004, 0.165), false, Vector3(0, 0.3, 0))
	# Çalar saat
	box.box("clock", brass, STAND + Vector3(0.14, 0.715, 0.05), Vector3(0.1, 0.1, 0.05), false)
	box.box("clock", DKGreybox.glow(Color(0.72, 0.68, 0.55)), STAND + Vector3(0.14, 0.715, 0.023), Vector3(0.08, 0.08, 0.006), false)
	box.box("clock", DKGreybox.paint(DKTrainCar.DARK), STAND + Vector3(0.14, 0.728, 0.019), Vector3(0.006, 0.03, 0.003), false)
	box.box("clock", DKGreybox.paint(DKTrainCar.DARK), STAND + Vector3(0.13, 0.715, 0.019), Vector3(0.022, 0.006, 0.003), false)
	for x in [0.115, 0.165]:
		box.box("clock", brass, STAND + Vector3(x, 0.776, 0.05), Vector3(0.03, 0.02, 0.03), false)
	# Gece lambası
	var base := STAND + Vector3(-0.15, 0.61, 0.08)
	box.box("lamp", brass, base + Vector3(0, 0.01, 0), Vector3(0.09, 0.02, 0.09), false)
	box.box("lamp", brass, base + Vector3(0, 0.1, 0), Vector3(0.015, 0.18, 0.015), false)
	box.finish()
	_shade = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.045
	cone.bottom_radius = 0.085
	cone.height = 0.11
	cone.radial_segments = 14
	_shade.mesh = cone
	_shade.layers = LAYER
	_shade.position = base + Vector3(0, 0.22, 0)
	add_child(_shade)
	_lamp = OmniLight3D.new()
	_lamp.position = base + Vector3(0.02, 0.24, -0.12)
	_lamp.light_color = Color(1.0, 0.72, 0.42)
	_lamp.omni_range = 1.7
	_lamp.light_cull_mask = LAYER
	add_child(_lamp)
	_show_lamp()
	var switch := DKInteractable.create(self, base + Vector3(0, 0.16, 0), Vector3(0.17, 0.32, 0.17), func() -> String:
		return "Gece lambası: söndür" if lamp_on else "Gece lambası: yak")
	switch.collision_layer = DKInteractable.TALK_LAYER
	switch.used.connect(func(_steps: int) -> void:
		lamp_on = not lamp_on
		_show_lamp())
	DKInspectView.offer_look(self, "home", "clock", STAND + Vector3(0.14, 0.72, 0.05), Vector3(0.12, 0.15, 0.09))
	_build_photo(STAND + Vector3(0.0, 0.61, -0.09))


func _show_lamp() -> void:
	_lamp.light_energy = 0.75 if lamp_on else 0.0
	_shade.material_override = DKGreybox.glow(Color(0.95, 0.7, 0.4)) if lamp_on else DKGreybox.paint(Color(0.5, 0.4, 0.28))


## Üç kişilik aile: memurun kendisi, eşi ve çocukları. Kimin memur olduğu söylenmez.
func _build_photo(at: Vector3) -> void:
	var stand := Node3D.new()
	stand.position = at + Vector3(-0.02, 0.075, 0)
	stand.rotation = Vector3(0.16, PI + 0.12, 0)
	add_child(stand)
	var size := Vector2(0.176, 0.132)
	var picture := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	picture.mesh = quad
	var print_paper := StandardMaterial3D.new()
	print_paper.albedo_texture = FAMILY
	print_paper.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	print_paper.emission_enabled = true
	print_paper.emission_texture = FAMILY
	print_paper.emission_energy_multiplier = 0.22
	picture.material_override = print_paper
	picture.layers = LAYER
	picture.position.z = 0.006
	stand.add_child(picture)
	var box := DKGreybox.new(stand, LAYER)
	var wood := DKGreybox.paint(Color(0.4, 0.22, 0.1), 0.03, 0.01)
	box.box("frame", wood, Vector3(0, 0, -0.002), Vector3(size.x + 0.02, size.y + 0.02, 0.01), false)
	for side in [-1, 1]:
		box.box("frame", wood, Vector3(0, side * (size.y + 0.014) * 0.5, 0.005), Vector3(size.x + 0.03, 0.015, 0.016), false)
		box.box("frame", wood, Vector3(side * (size.x + 0.014) * 0.5, 0, 0.005), Vector3(0.015, size.y, 0.016), false)
	box.box("frame", wood, Vector3(0, -0.02, -0.035), Vector3(0.03, 0.1, 0.008), false, Vector3(0.5, 0, 0))
	box.finish()
	DKInspectView.offer_look(self, "home", "family_photo", stand.position, Vector3(0.22, 0.17, 0.08))


## Sürgülü gardırop: iki kanat iki ayrı rayda birbirinin önünden geçer, giysilere değmez. İçinde yedek üniforma ve çamaşır var. Üstünde bavul.
func _build_wardrobe() -> void:
	var box := DKGreybox.new(self, LAYER)
	var wood := DKGreybox.paint(Color(0.36, 0.23, 0.14))
	var light_wood := DKGreybox.paint(Color(0.45, 0.3, 0.18))
	var inside := DKGreybox.paint(Color(0.2, 0.13, 0.09))
	var brass := DKGreybox.paint(DKTrainCar.BRASS, 0.03, 0.01)
	var depth := 0.4
	var wide := 0.68
	var tall := 1.78
	var front := EAST - depth
	var middle := EAST - depth * 0.5
	for z in [-wide * 0.5, wide * 0.5]:
		box.box("wardrobe", wood, Vector3(middle, tall * 0.5, WARDROBE.z + z), Vector3(depth, tall, 0.03))
	for y in [0.06, 0.5, tall]:
		box.box("wardrobe", wood, Vector3(middle, y, WARDROBE.z), Vector3(depth, 0.03, wide), false)
	box.box("wardrobe", light_wood, Vector3(middle - 0.01, tall + 0.03, WARDROBE.z), Vector3(depth + 0.04, 0.04, wide + 0.05), false)
	box.box("wardrobe", wood, Vector3(front + 0.02, 0.03, WARDROBE.z), Vector3(0.03, 0.06, wide), false)
	box.box("wardrobe", inside, Vector3(EAST - 0.01, tall * 0.5, WARDROBE.z), Vector3(0.012, tall, wide), false)
	# İçi: askı borusu, üniforma, gömlek, palto; altta katlanmış çamaşır ve postal
	box.box("clothes", brass, Vector3(middle, 1.66, WARDROBE.z), Vector3(0.02, 0.02, wide), false)
	for coat in [[-0.2, Color(0.13, 0.16, 0.24), 0.9], [-0.06, Color(0.62, 0.6, 0.54), 0.66], [0.06, Color(0.17, 0.2, 0.28), 0.86], [0.2, Color(0.32, 0.25, 0.18), 0.98]]:
		box.box("clothes", DKGreybox.paint(coat[1]), Vector3(middle, 1.6 - coat[2] * 0.5, WARDROBE.z + coat[0]), Vector3(0.3, coat[2], 0.08), false)
		box.box("clothes", DKGreybox.paint((coat[1] as Color).darkened(0.15)), Vector3(middle, 1.62, WARDROBE.z + coat[0]), Vector3(0.2, 0.05, 0.05), false)
	for i in 3:
		box.box("clothes", DKGreybox.paint([Color(0.6, 0.58, 0.52), Color(0.34, 0.2, 0.18), Color(0.3, 0.36, 0.42)][i]), Vector3(middle, 0.115 + i * 0.07, WARDROBE.z - 0.16), Vector3(0.28, 0.06, 0.26), false)
	for z in [0.09, 0.21]:
		box.box("clothes", DKGreybox.paint(DKTrainCar.DARK), Vector3(middle - 0.04, 0.12, WARDROBE.z + z), Vector3(0.26, 0.09, 0.09), false)
		box.box("clothes", DKGreybox.paint(DKTrainCar.DARK), Vector3(middle + 0.04, 0.24, WARDROBE.z + z), Vector3(0.1, 0.26, 0.09), false)
	# Üstte aileden kalma bavul
	box.box("case", DKGreybox.paint(Color(0.42, 0.25, 0.14)), Vector3(middle + 0.01, tall + 0.14, WARDROBE.z), Vector3(0.32, 0.18, 0.52), false)
	for z in [-0.15, 0.15]:
		box.box("case", DKGreybox.paint(Color(0.24, 0.15, 0.1)), Vector3(middle + 0.01, tall + 0.141, WARDROBE.z + z), Vector3(0.33, 0.186, 0.035), false)
	box.finish()
	# Üstte ve altta ikişer oluklu ray
	var rails := DKGreybox.new(self, LAYER)
	for y in [0.078, 1.752]:
		rails.box("rail", brass, Vector3(front - 0.018, y, WARDROBE.z), Vector3(0.056, 0.012, wide + 0.03), false)
	rails.finish()
	var half := wide * 0.5
	var leaves: Array[Node3D] = []
	for i in 2:
		var way := 1.0 if i == 0 else -1.0        # kanadın açılırken gittiği yön
		var root := Node3D.new()
		root.position = Vector3(front - 0.006 - i * 0.025, 0, WARDROBE.z - way * half * 0.5)
		add_child(root)
		leaves.append(root)
		var leaf := DKGreybox.new(root, LAYER)
		leaf.box("leaf", wood, Vector3(0, 0.915, 0), Vector3(0.018, 1.656, half + 0.02), false)
		for y in [0.52, 1.34]:
			leaf.box("leaf", light_wood, Vector3(-0.0095, y, 0), Vector3(0.004, 0.66, half - 0.1), false)
		# Parmak yuvası: gömme pirinç, öteki kanada takılmaz
		leaf.box("leaf", brass, Vector3(-0.0115, 0.95, -way * (half * 0.5 - 0.03)), Vector3(0.005, 0.13, 0.026), false)
		leaf.box("leaf", inside, Vector3(-0.0145, 0.95, -way * (half * 0.5 - 0.03)), Vector3(0.003, 0.1, 0.014), false)
		leaf.finish()
		var spot := DKInteractable.create(root, Vector3(0, 0.915, 0), Vector3(0.022, 1.656, half + 0.02), func() -> String:
			return "Gardırop: kapat" if _wardrobe_open == i else "Gardırop: aç")
		spot.used.connect(func(_steps: int) -> void: _slide_wardrobe(leaves, -1 if _wardrobe_open == i else i, half))


func _slide_wardrobe(leaves: Array[Node3D], opened: int, half: float) -> void:
	_wardrobe_open = opened
	var tween := create_tween().set_parallel().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	for i in 2:
		var way := 1.0 if i == 0 else -1.0
		tween.tween_property(leaves[i], "position:z", WARDROBE.z + way * half * (0.5 if opened == i else -0.5), 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


## Küçük yazı masası, tabure ve karşısında yol sandığı.
func _build_nook() -> void:
	var box := DKGreybox.new(self, LAYER)
	var wood := DKGreybox.paint(Color(0.36, 0.23, 0.14))
	var light_wood := DKGreybox.paint(Color(0.45, 0.3, 0.18))
	var brass := DKGreybox.paint(DKTrainCar.BRASS, 0.03, 0.01)
	box.box("table", light_wood, TABLE + Vector3(0, 0.735, 0), Vector3(0.5, 0.03, 0.8))
	box.box("table", wood, TABLE + Vector3(0, 0.67, 0), Vector3(0.44, 0.1, 0.72), false)
	for x in [-0.2, 0.2]:
		for z in [-0.34, 0.34]:
			box.box("table", wood, TABLE + Vector3(x, 0.36, z), Vector3(0.045, 0.72, 0.045))
	box.box("table", brass, TABLE + Vector3(0.226, 0.67, 0), Vector3(0.012, 0.02, 0.07), false)
	# Üstünde: mürekkep, kalemlik, mektup kâğıtları
	box.box("ink", DKGreybox.paint(Color(0.12, 0.16, 0.26)), TABLE + Vector3(-0.17, 0.775, -0.3), Vector3(0.05, 0.05, 0.05), false)
	box.box("ink", brass, TABLE + Vector3(-0.17, 0.806, -0.3), Vector3(0.03, 0.012, 0.03), false)
	box.box("ink", DKGreybox.paint(Color(0.5, 0.36, 0.2)), TABLE + Vector3(-0.17, 0.79, -0.2), Vector3(0.06, 0.08, 0.06), false)
	for i in 3:
		box.box("ink", DKGreybox.paint([Color(0.62, 0.16, 0.13), Color(0.2, 0.3, 0.42), Color(0.72, 0.6, 0.3)][i]), TABLE + Vector3(-0.185 + i * 0.015, 0.86, -0.2), Vector3(0.008, 0.13, 0.008), false, Vector3(0.1 * (i - 1), 0, 0.08 * (1 - i)))
	for i in 3:
		box.box("ink", DKGreybox.paint(Color(0.86, 0.82, 0.72).darkened(i * 0.05)), TABLE + Vector3(0.03, 0.7525 + i * 0.004, 0.24), Vector3(0.2, 0.003, 0.15), false, Vector3(0, 0.12 - i * 0.1, 0))
	var stool := TABLE + Vector3(0.5, 0, 0)
	box.box("stool", light_wood, stool + Vector3(0, 0.44, 0), Vector3(0.32, 0.035, 0.32))
	for x in [-0.12, 0.12]:
		for z in [-0.12, 0.12]:
			box.box("stool", wood, stool + Vector3(x, 0.21, z), Vector3(0.035, 0.42, 0.035), false)
	# Yol sandığı
	var trunk := Vector3(EAST - 0.19, 0, -5.8)
	box.box("trunk", DKGreybox.paint(Color(0.24, 0.31, 0.27)), trunk + Vector3(0, 0.17, 0), Vector3(0.36, 0.34, 0.72))
	box.box("trunk", DKGreybox.paint(Color(0.2, 0.26, 0.23)), trunk + Vector3(0, 0.365, 0), Vector3(0.38, 0.05, 0.74), false)
	for z in [-0.24, 0.24]:
		box.box("trunk", brass, trunk + Vector3(-0.005, 0.19, z), Vector3(0.366, 0.39, 0.03), false)
	box.box("trunk", brass, trunk + Vector3(-0.192, 0.3, 0), Vector3(0.012, 0.07, 0.06), false)
	box.finish()


func _build_curtains() -> void:
	var box := DKGreybox.new(self, LAYER)
	var wood := DKGreybox.paint(Color(0.36, 0.23, 0.14))
	var west := -DKTrainCar.HALF + 0.03
	# Perdenin asıldığı kiriş, iki yanında ince pervaz
	box.box("lintel", wood, Vector3((west + EAST) * 0.5, 2.41, CURTAIN_Z), Vector3(EAST - west - 0.005, 0.27, 0.07), false)
	box.box("lintel", DKGreybox.paint(DKTrainCar.BRASS, 0.03, 0.01), Vector3((west + EAST) * 0.5, 2.29, CURTAIN_Z), Vector3(EAST - west - 0.02, 0.016, 0.078), false)
	box.finish()
	curtain = DKCurtain.create(self, Vector3(west, 2.235, CURTAIN_Z), EAST - west, 2.2, "Perde", {"open": true, "train_axis": 1.0, "pleats": 8, "color": Color(0.34, 0.13, 0.12)})
	# Pencere perdeleri: kısa ve ince, duvara değmesin diye kıvrımı sığ
	for span in [[-4.95, -3.95], [-6.15, -5.55]]:
		var wide: float = span[1] - span[0] + 0.2
		window_curtains.append(DKCurtain.create(self, Vector3(west + 0.092, 1.93, span[1] + 0.1), wide, 0.82, "Pencere perdesi",
			{"open": true, "yaw": PI * 0.5, "parts": false, "pleats": 7, "depth": 0.018, "gathered": 0.16, "color": Color(0.5, 0.24, 0.17)}))


func _build_stove() -> void:
	var box := DKGreybox.new(self, LAYER)
	var iron := DKGreybox.paint(DKTrainCar.DARK)
	var brass := DKGreybox.paint(DKTrainCar.BRASS, 0.03)
	box.box("stove", iron, Vector3(-0.18, 0.42, -3.85), Vector3(0.4, 0.84, 0.4))
	box.box("stove", iron, Vector3(-0.18, 1.5, -3.81), Vector3(0.11, 1.4, 0.11), false)
	box.box("stove", DKGreybox.glow(Color(0.95, 0.42, 0.12)), Vector3(-0.18, 0.3, -4.053), Vector3(0.18, 0.05, 0.008), false)
	box.box("stove", brass, Vector3(-0.18, 0.44, -4.06), Vector3(0.24, 0.02, 0.02), false)
	# Çaydanlık
	var enamel := DKGreybox.paint(Color(0.24, 0.36, 0.42), 0.04, 0.01)
	box.box("kettle", enamel, Vector3(-0.28, 0.91, -3.95), Vector3(0.15, 0.13, 0.15), false)
	box.box("kettle", enamel, Vector3(-0.28, 0.985, -3.95), Vector3(0.09, 0.03, 0.09), false)
	box.box("kettle", enamel, Vector3(-0.38, 0.93, -3.95), Vector3(0.08, 0.025, 0.025), false, Vector3(0, 0, -0.5))
	box.box("kettle", iron, Vector3(-0.28, 1.04, -3.95), Vector3(0.14, 0.014, 0.02), false)
	box.finish()


## Raf, kitaplar, saksı, perdeler, kasket askısı ve çocuğun resmi.
func _build_walls() -> void:
	var box := DKGreybox.new(self, LAYER)
	var wood := DKGreybox.paint(Color(0.36, 0.23, 0.14))
	box.box("shelf", wood, Vector3(-0.96, 1.5, BACK - 0.09), Vector3(0.96, 0.025, 0.18), false)
	for x in [-1.35, -0.58]:
		box.box("shelf", wood, Vector3(x, 1.44, BACK - 0.05), Vector3(0.025, 0.1, 0.1), false)
	var x := -1.4
	var spines := [Color(0.42, 0.14, 0.12), Color(0.2, 0.3, 0.28), Color(0.5, 0.4, 0.22), Color(0.2, 0.24, 0.34), Color(0.36, 0.2, 0.13), Color(0.5, 0.48, 0.42), Color(0.42, 0.14, 0.12)]
	for i in spines.size():
		var wide: float = [0.03, 0.04, 0.026, 0.036, 0.045, 0.03, 0.034][i]
		var tall: float = [0.2, 0.18, 0.21, 0.17, 0.2, 0.19, 0.16][i]
		box.box("books", DKGreybox.paint(spines[i]), Vector3(x + wide * 0.5, 1.5125 + tall * 0.5, BACK - 0.08), Vector3(wide, tall, 0.13), false)
		x += wide + 0.003
	# Saksıda sardunya ve küçük oyuncak tren
	box.box("pot", DKGreybox.paint(Color(0.52, 0.27, 0.17)), Vector3(-0.98, 1.565, BACK - 0.09), Vector3(0.1, 0.1, 0.1), false)
	var leaf := DKGreybox.paint(Color(0.22, 0.36, 0.2), 0.08)
	for i in 6:
		var angle := TAU * i / 6.0
		box.box("pot", leaf, Vector3(-0.98 + cos(angle) * 0.045, 1.66 + (i % 2) * 0.03, BACK - 0.09 + sin(angle) * 0.04), Vector3(0.05, 0.03, 0.05), false, Vector3(0.4 * sin(angle), angle, -0.4 * cos(angle)))
	for i in 3:
		box.box("pot", DKGreybox.paint(Color(0.62, 0.16, 0.14)), Vector3(-1.0 + i * 0.025, 1.73 + (i % 2) * 0.02, BACK - 0.09), Vector3(0.03, 0.025, 0.03), false)
	var red := DKGreybox.paint(Color(0.58, 0.13, 0.11))
	box.box("toy", red, Vector3(-0.72, 1.548, BACK - 0.1), Vector3(0.14, 0.04, 0.055), false)
	box.box("toy", red, Vector3(-0.675, 1.588, BACK - 0.1), Vector3(0.05, 0.05, 0.05), false)
	box.box("toy", DKGreybox.paint(DKTrainCar.DARK), Vector3(-0.76, 1.585, BACK - 0.1), Vector3(0.02, 0.035, 0.02), false)
	for i in 3:
		box.box("toy", DKGreybox.paint(DKTrainCar.BRASS, 0.03, 0.01), Vector3(-0.77 + i * 0.05, 1.526, BACK - 0.131), Vector3(0.028, 0.028, 0.008), false)
	# Askı: palto gardıropta, kasket ve atkı elin altında
	box.box("coat", wood, Vector3(EAST - 0.012, 1.66, -4.33), Vector3(0.024, 0.06, 0.44), false)
	box.box("coat", DKGreybox.paint(Color(0.13, 0.16, 0.22)), Vector3(EAST - 0.09, 1.68, -4.45), Vector3(0.15, 0.07, 0.2), false)
	box.box("coat", DKGreybox.paint(DKTrainCar.DARK), Vector3(EAST - 0.17, 1.655, -4.45), Vector3(0.07, 0.015, 0.18), false)
	box.box("coat", DKGreybox.paint(Color(0.5, 0.36, 0.2)), Vector3(EAST - 0.035, 1.3, -4.2), Vector3(0.05, 0.7, 0.11), false)
	box.finish()
	# Çocuğun çizdiği resim, yatağın başucunda
	DKPoster.hang(self, "cocuk_cizimi", Vector3(-1.28, 1.24, BACK), PI, 0.24, LAYER)
	DKInspectView.offer_look(self, "pictures", "cocuk_cizimi", Vector3(-1.28, 1.24, BACK), Vector3(0.24, 0.19, 0.05))
	DKInspectView.offer_look(self, "home", "home_train", Vector3(-0.72, 1.565, BACK - 0.1), Vector3(0.17, 0.12, 0.1))
	DKInspectView.offer_look(self, "home", "old_books", Vector3(-1.27, 1.61, BACK - 0.08), Vector3(0.27, 0.2, 0.15))


# --- Duvardaki kâğıtlar ve satın alınan eşya ---

## Biniş kapısının karşısı: tahtaya iliştirilmiş görev kâğıdı ve altında posta gözü.
func _build_board() -> void:
	var x := DKTrainCar.PARTITION_X + 0.03
	var box := DKGreybox.new(self, LAYER)
	var wood := DKGreybox.paint(Color(0.36, 0.23, 0.14))
	box.box("board", wood, Vector3(x + 0.008, 1.52, BOARD_Z), Vector3(0.016, 0.42, 0.3), false)
	box.box("board", DKGreybox.paint(Color(0.86, 0.82, 0.7)), Vector3(x + 0.019, 1.5, BOARD_Z), Vector3(0.004, 0.33, 0.23), false)
	box.box("board", DKGreybox.paint(DKTrainCar.BRASS, 0.03, 0.01), Vector3(x + 0.024, 1.67, BOARD_Z), Vector3(0.02, 0.035, 0.1), false)
	for i in 6:
		box.box("board", DKGreybox.paint(Color(0.3, 0.28, 0.26)), Vector3(x + 0.0225, 1.6 - i * 0.035, BOARD_Z - 0.01 * (i % 2)), Vector3(0.002, 0.007, 0.17 - 0.02 * (i % 2)), false)
	box.box("post", wood, Vector3(x + 0.045, 1.08, BOARD_Z), Vector3(0.09, 0.18, 0.28), false)
	box.box("post", DKGreybox.paint(Color(0.24, 0.15, 0.1)), Vector3(x + 0.045, 1.172, BOARD_Z), Vector3(0.06, 0.006, 0.25), false)
	box.finish()
	_letter = Node3D.new()
	add_child(_letter)
	var paper := DKGreybox.new(_letter, LAYER)
	paper.box("letter", DKGreybox.paint(Color(0.9, 0.87, 0.78)), Vector3(x + 0.05, 1.2, BOARD_Z), Vector3(0.008, 0.15, 0.21), false, Vector3(0.06, 0, -0.1))
	paper.box("letter", DKGreybox.paint(Color(0.66, 0.18, 0.15)), Vector3(x + 0.051, 1.245, BOARD_Z - 0.075), Vector3(0.012, 0.035, 0.03), false, Vector3(0.06, 0, -0.1))
	paper.finish()
	_letter.visible = false
	var order := DKInteractable.create(self, Vector3(x + 0.02, 1.52, BOARD_Z), Vector3(0.06, 0.42, 0.32), func() -> String: return order_prompt.call())
	order.used.connect(func(_steps: int) -> void: order_used.emit())
	var post := DKInteractable.create(self, Vector3(x + 0.05, 1.14, BOARD_Z), Vector3(0.12, 0.3, 0.32), func() -> String:
		return "Köyden mektup: oku" if _letter.visible else "Posta gözü: boş")
	post.used.connect(func(_steps: int) -> void:
		if _letter.visible:
			letter_used.emit())
	for item in [order, post]:
		item.collision_layer = DKInteractable.TALK_LAYER


func show_letter(value: bool) -> void:
	_letter.visible = value


## Şehirden alınan eşya kabinde yerini alır.
func place(id: String) -> void:
	if has_node("Item_" + id):
		return
	if KEEPSAKES.has(id):
		_keep(id)
		return
	var root := Node3D.new()
	root.name = "Item_" + id
	add_child(root)
	var box := DKGreybox.new(root, LAYER)
	match id:
		"blanket":
			for i in 8:
				var wool := DKGreybox.paint([Color(0.72, 0.3, 0.2), Color(0.85, 0.74, 0.5), Color(0.3, 0.42, 0.46), Color(0.85, 0.74, 0.5)][i % 4], 0.1)
				box.box("wool", wool, Vector3(BED.x, 0.556, -5.18 + i * 0.085), Vector3(0.69, 0.035, 0.083), false)
				box.box("wool", wool, Vector3(BED.x + 0.352, 0.44, -5.18 + i * 0.085), Vector3(0.018, 0.24, 0.083), false)
		"novel":
			box.box("novel", DKGreybox.paint(Color(0.16, 0.36, 0.5)), Vector3(-1.12, 1.61, BACK - 0.08), Vector3(0.036, 0.195, 0.13), false, Vector3(0, 0, 0.13))
			box.box("novel", DKGreybox.paint(Color(0.86, 0.76, 0.42)), Vector3(-1.12, 1.65, BACK - 0.147), Vector3(0.028, 0.03, 0.004), false, Vector3(0, 0, 0.13))
			DKInspectView.offer_look(root, "home", "novel", Vector3(-1.12, 1.61, BACK - 0.09), Vector3(0.05, 0.2, 0.17))
		"notebook":
			# Yazı masasında: siyah kapaklı, lastikli, kenarı yağlı
			var at := TABLE + Vector3(0.1, 0.0, -0.1)
			var turn := Vector3(0, 0.25, 0)
			box.box("book", DKGreybox.paint(Color(0.1, 0.1, 0.11)), at + Vector3(0, 0.756, 0), Vector3(0.15, 0.008, 0.21), false, turn)
			box.box("book", DKGreybox.paint(Color(0.78, 0.73, 0.6)), at + Vector3(0, 0.768, 0), Vector3(0.142, 0.016, 0.202), false, turn)
			box.box("book", DKGreybox.paint(Color(0.1, 0.1, 0.11)), at + Vector3(0, 0.78, 0), Vector3(0.15, 0.008, 0.21), false, turn)
			box.box("book", DKGreybox.paint(Color(0.46, 0.13, 0.12)), at + Vector3(0.05, 0.786, 0).rotated(Vector3.UP, 0.25), Vector3(0.008, 0.004, 0.212), false, turn)
			var read := DKInteractable.create(root, at + Vector3(0, 0.79, 0), Vector3(0.2, 0.09, 0.25), func() -> String: return "Önceki makinistin defteri: oku")
			read.collision_layer = DKInteractable.TALK_LAYER
			read.used.connect(func(_steps: int) -> void: notebook_used.emit())
		"postcard":
			var at := Vector3(-1.0, 1.28, BACK - 0.004)
			box.box("card", DKGreybox.paint(Color(0.93, 0.9, 0.82)), at, Vector3(0.17, 0.12, 0.004), false)
			box.box("card", DKGreybox.paint(Color(0.45, 0.72, 0.9)), at + Vector3(0, 0.018, -0.003), Vector3(0.15, 0.064, 0.003), false)
			box.box("card", DKGreybox.paint(Color(0.14, 0.42, 0.62)), at + Vector3(0, -0.02, -0.003), Vector3(0.15, 0.02, 0.003), false)
			box.box("card", DKGreybox.paint(Color(0.92, 0.78, 0.48)), at + Vector3(0, -0.04, -0.003), Vector3(0.15, 0.02, 0.003), false)
			box.box("card", DKGreybox.paint(Color(1.0, 0.86, 0.3)), at + Vector3(-0.04, 0.03, -0.005), Vector3(0.022, 0.022, 0.003), false)
			DKInspectView.offer_look(root, "home", "postcard", at, Vector3(0.18, 0.13, 0.04))
	box.finish()


## Yoldan kalan eşya: üst rafta durur ya da duvara iğnelenir. Raf ilk eşyayla birlikte gelir.
func _keep(id: String) -> void:
	var root := Node3D.new()
	root.name = "Item_" + id
	add_child(root)
	var on_wall: bool = KEEPSAKES[id][1]
	if not on_wall and not has_node("Item_shelf"):
		var plank := Node3D.new()
		plank.name = "Item_shelf"
		add_child(plank)
		var box := DKGreybox.new(plank, LAYER)
		var wood := DKGreybox.paint(Color(0.42, 0.26, 0.15))
		box.box("shelf", wood, Vector3(-1.0, 1.9, BACK - 0.08), Vector3(0.86, 0.022, 0.16), false)
		for x in [-1.34, -0.66]:
			box.box("shelf", wood, Vector3(x, 1.85, BACK - 0.05), Vector3(0.022, 0.08, 0.1), false)
		box.finish()
	var at := Vector3(KEEPSAKES[id][0], KEEPSAKES[id][2], BACK - (0.004 if on_wall else 0.09))
	var model := DKItemModels.build(id, root)
	model.position = at
	model.rotation = Vector3(-PI * 0.5, 0, 0) if on_wall else Vector3(0, PI, 0)
	if on_wall:
		model.basis = Basis(Vector3.LEFT, Vector3.FORWARD, Vector3.DOWN)
	for mesh in model.find_children("*", "VisualInstance3D", true, false):
		mesh.layers = LAYER
	var size := DKItemModels.bounds(model).size
	DKInspectView.offer_look(root, "home", id, at + (Vector3.ZERO if on_wall else Vector3(0, size.y * 0.5, 0)), Vector3(size.x, size.z, 0.05) if on_wall else size + Vector3.ONE * 0.02)


func clear_items() -> void:
	for child in get_children():
		if child.name.begins_with("Item_"):
			remove_child(child)
			child.queue_free()
