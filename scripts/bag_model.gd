class_name DKBagModel
extends Node3D
## Masada açılan bavulun modeli: kapağı menteşesinden dönen bavul, kapağı arkaya devrilen çanta ya da dört köşesi açılan çıkın.
## Ölçüler metre, taban y = 0, önü +Z. open_amount 0 kapalı, 1 açık.

const INSIDE := Vector2(0.45, 0.31)     ## içinin eni ve boyu: 3 x 2 göz
const WALL := 0.012
const DEPTH := 0.125
const LID := 0.045
const LEANING := 1.92                   ## açık kapağın dönüşü, radyan
## biçim, dış renk, astar rengi, maden rengi
const KINDS := {
	"small_suitcase": ["case", Color(0.42, 0.24, 0.14), Color(0.62, 0.54, 0.4), Color(0.7, 0.54, 0.24)],
	"heavy_suitcase_strapped": ["case", Color(0.3, 0.2, 0.15), Color(0.36, 0.42, 0.4), Color(0.56, 0.57, 0.58)],
	"locked_briefcase_green": ["case", Color(0.2, 0.28, 0.2), Color(0.5, 0.44, 0.34), Color(0.7, 0.54, 0.24)],
	"leather_folio": ["case", Color(0.26, 0.15, 0.1), Color(0.48, 0.2, 0.17), Color(0.7, 0.54, 0.24)],
	"metal_lunchbox": ["case", Color(0.4, 0.44, 0.45), Color(0.52, 0.55, 0.56), Color(0.62, 0.63, 0.64)],
	"canvas_toolbag": ["flap", Color(0.4, 0.38, 0.26), Color(0.33, 0.31, 0.23), Color(0.26, 0.27, 0.29)],
	"cloth_satchel": ["flap", Color(0.5, 0.36, 0.26), Color(0.56, 0.49, 0.37), Color(0.42, 0.26, 0.16)],
	"thin_satchel": ["flap", Color(0.3, 0.33, 0.38), Color(0.46, 0.44, 0.39), Color(0.7, 0.54, 0.24)],
	"plaid_suitcase": ["case", Color(0.5, 0.17, 0.15), Color(0.5, 0.46, 0.36), Color(0.62, 0.63, 0.64)],
	"cardboard_case": ["case", Color(0.56, 0.42, 0.27), Color(0.7, 0.62, 0.48), Color(0.45, 0.4, 0.34)],
	"soldier_box": ["case", Color(0.27, 0.32, 0.24), Color(0.5, 0.37, 0.23), Color(0.3, 0.31, 0.32)],
	"wicker_basket": ["case", Color(0.6, 0.45, 0.27), Color(0.72, 0.66, 0.54), Color(0.42, 0.28, 0.16)],
	"doctor_bag": ["flap", Color(0.13, 0.11, 0.11), Color(0.42, 0.14, 0.15), Color(0.7, 0.54, 0.24)],
	"market_bag": ["flap", Color(0.24, 0.4, 0.42), Color(0.62, 0.58, 0.48), Color(0.62, 0.63, 0.64)],
	"wrapped_bundle": ["bundle", Color(0.4, 0.15, 0.14), Color(0.4, 0.15, 0.14), Color(0.84, 0.78, 0.64)],
}

var kind := "small_suitcase"
var shape := "case"
var colors: Array = []                  ## bu bavulun renkleri: KINDS'taki renklerin sahibine göre oynatılmışı
var owner_seed := 0
var floor_y := 0.012
var lining: Node3D                      ## kapağın astarındaki cep; yalnızca bavulda vardır
var open_amount := 0.0:
	set(value):
		open_amount = value
		_pose()

var _lid: Node3D
var _corners: Array[Node3D] = []


## owner_key: bavulun sahibi. Aynı türden iki bavul aynı görünmez: rengi, yıpranması ve üstündeki etiketler sahibine göre değişir.
static func create(bag_kind: String, owner_key := "") -> DKBagModel:
	var bag := DKBagModel.new()
	bag.kind = bag_kind if KINDS.has(bag_kind) else "small_suitcase"
	bag.shape = KINDS[bag.kind][0]
	bag.colors = KINDS[bag.kind].duplicate()
	if owner_key != "":
		bag.owner_seed = absi(hash([owner_key, "bavul"])) + 1
		var own := RandomNumberGenerator.new()
		own.seed = bag.owner_seed
		var shell: Color = bag.colors[1]
		bag.colors[1] = Color.from_hsv(fposmod(shell.h + own.randf_range(-0.035, 0.035), 1.0), clampf(shell.s * own.randf_range(0.7, 1.1), 0.0, 0.62), clampf(shell.v * own.randf_range(0.78, 1.3), 0.08, 0.8))
		var cloth: Color = bag.colors[2]
		bag.colors[2] = Color.from_hsv(fposmod(cloth.h + own.randf_range(-0.12, 0.12), 1.0), clampf(cloth.s * own.randf_range(0.7, 1.3), 0.0, 0.5), cloth.v * own.randf_range(0.85, 1.12))
	bag._build()
	return bag


static func has_lining(bag_kind: String) -> bool:
	return KINDS.has(bag_kind) and KINDS[bag_kind][0] == "case"


## Gözün ortası, bavulun tabanında. İki sıra, üç göz.
func slot(index: int) -> Vector3:
	return Vector3((index % 3 - 1) * INSIDE.x / 3.0, floor_y, (0.5 if index >= 3 else -0.5) * INSIDE.y / 2.0)


func _build() -> void:
	match shape:
		"case":
			_build_case()
		"flap":
			_build_flap()
		"bundle":
			_build_bundle()
	_pose()


func _pose() -> void:
	if _lid != null:
		_lid.rotation.x = -(LEANING if shape == "case" else 2.75) * open_amount
	for i in _corners.size():
		# Köşeler sırayla açılır
		var own := clampf(open_amount * 1.9 - i * 0.3, 0.0, 1.0)
		_corners[i].rotation.x = lerpf(-2.25, -0.015, smoothstep(0.0, 1.0, own))


func _tools(at: Node3D) -> DKItemModels:
	var tools := DKItemModels.new()
	tools.root = at
	tools._box = DKGreybox.new(at, 1)
	return tools


## Dört duvar ve taban; içi astar, dışı deri ya da bez.
func _tray(tools: DKItemModels, center: Vector3, tall: float, up: float, soft_walls: float) -> void:
	var shell: Color = colors[1]
	var inside: Color = colors[2]
	var wide := INSIDE.x + WALL * 2.0
	var deep := INSIDE.y + WALL * 2.0
	var bottom := center + Vector3(0, up * 0.005, 0)
	tools.block(shell, bottom, Vector3(wide, 0.01, deep), 0.004)
	tools.block(inside, bottom + Vector3(0, up * 0.006, 0), Vector3(INSIDE.x, 0.004, INSIDE.y), 0.001, Vector3.ZERO, 0.0, 0.09)
	var middle := center + Vector3(0, up * tall * 0.5, 0)
	for side in [-1.0, 1.0]:
		tools.block(shell, middle + Vector3(side * (INSIDE.x + WALL) * 0.5, 0, 0), Vector3(WALL, tall, deep), 0.004, Vector3.ZERO, soft_walls)
		tools.block(inside, middle + Vector3(side * (INSIDE.x * 0.5 - 0.0015), -up * 0.004, 0), Vector3(0.003, tall - 0.008, INSIDE.y), 0.001, Vector3.ZERO, 0.0, 0.09)
		tools.block(shell, middle + Vector3(0, 0, side * (INSIDE.y + WALL) * 0.5), Vector3(wide, tall, WALL), 0.004, Vector3.ZERO, soft_walls)
		tools.block(inside, middle + Vector3(0, -up * 0.004, side * (INSIDE.y * 0.5 - 0.0015)), Vector3(INSIDE.x, tall - 0.008, 0.003), 0.001, Vector3.ZERO, 0.0, 0.09)


func _build_case() -> void:
	var shell: Color = colors[1]
	var metal: Color = colors[3]
	var wide := INSIDE.x + WALL * 2.0
	var deep := INSIDE.y + WALL * 2.0
	var body := _tools(self)
	_tray(body, Vector3.ZERO, DEPTH, 1.0, 0.0)
	floor_y = 0.014
	# Köşe pabuçları, kilitler, sap
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			body.block(shell.darkened(0.35), Vector3(x * (wide * 0.5 - 0.014), 0.02, z * (deep * 0.5 - 0.014)), Vector3(0.034, 0.042, 0.034), 0.006)
		body.block(metal, Vector3(x * 0.13, DEPTH - 0.016, deep * 0.5 + 0.003), Vector3(0.038, 0.03, 0.006), 0.002)
		body.block(metal.darkened(0.3), Vector3(x * 0.13, DEPTH - 0.02, deep * 0.5 + 0.007), Vector3(0.012, 0.012, 0.004), 0.002)
		body.block(metal, Vector3(x * 0.055, DEPTH * 0.55, deep * 0.5 + 0.006), Vector3(0.014, 0.018, 0.014), 0.003)
	body.block(shell.darkened(0.25), Vector3(0, DEPTH * 0.55, deep * 0.5 + 0.018), Vector3(0.12, 0.016, 0.014), 0.007)
	if kind == "metal_lunchbox":
		for x in [-0.12, 0.0, 0.12]:
			body.block(shell.lightened(0.15), Vector3(x, DEPTH * 0.5, deep * 0.5 + 0.001), Vector3(0.006, DEPTH * 0.7, 0.003), 0.001)
	elif kind == "heavy_suitcase_strapped":
		for x in [-0.17, 0.17]:
			body.block(Color(0.48, 0.32, 0.18), Vector3(x, DEPTH * 0.45, deep * 0.5 + 0.004), Vector3(0.026, DEPTH * 0.85, 0.006), 0.002)
			body.block(metal, Vector3(x, DEPTH * 0.42, deep * 0.5 + 0.008), Vector3(0.036, 0.026, 0.005), 0.002)
			body.block(Color(0.48, 0.32, 0.18), Vector3(x, 0.002, deep * 0.5 + 0.11), Vector3(0.026, 0.004, 0.2), 0.002, Vector3(0, 0.12 * signf(x), 0))
	elif kind in ["cardboard_case", "soldier_box", "wicker_basket", "plaid_suitcase"]:
		_dress(body, 0.0, DEPTH, shell, wide, deep)
	else:
		_stitches(body, shell, wide, deep)
	_labels(body, deep)
	body._box.finish()
	_lid = Node3D.new()
	_lid.position = Vector3(0, DEPTH, -deep * 0.5)
	add_child(_lid)
	var top := _tools(_lid)
	_tray(top, Vector3(0, LID, deep * 0.5), LID, -1.0, 0.0)
	for x in [-1.0, 1.0]:
		for z in [0.0, 1.0]:
			top.block(shell.darkened(0.35), Vector3(x * (wide * 0.5 - 0.014), LID - 0.012, lerpf(0.014, deep - 0.014, z)), Vector3(0.034, 0.03, 0.034), 0.006)
		top.block(metal, Vector3(x * 0.13, 0.012, deep + 0.003), Vector3(0.032, 0.026, 0.005), 0.002)
		top.block(metal.darkened(0.2), Vector3(x * 0.15, 0.004, 0.0), Vector3(0.05, 0.01, 0.01), 0.004)
	if kind in ["wicker_basket", "plaid_suitcase"]:
		_dress(top, 0.0, LID, shell, wide, deep + deep)
	_print_lining(top, deep)
	top._box.finish()
	# Astardaki cep: kapağın iç yüzünde, kenarı dikişli kumaş
	lining = Node3D.new()
	lining.position = Vector3(0, LID - 0.014, deep * 0.5 + 0.02)
	_lid.add_child(lining)
	var pocket := _tools(lining)
	var cloth: Color = colors[2]
	pocket.block(cloth.darkened(0.12), Vector3(0, -0.002, 0), Vector3(0.3, 0.008, 0.18), 0.003, Vector3.ZERO, 0.004, 0.09)
	pocket.block(cloth.darkened(0.3), Vector3(0, -0.006, -0.088), Vector3(0.3, 0.007, 0.008), 0.003)
	for i in 14:
		pocket.block(cloth.lightened(0.3), Vector3(-0.139 + i * 0.0214, -0.0075, 0.082), Vector3(0.011, 0.002, 0.002), 0.0008)
	pocket._box.finish()


## Türün kendi yüzü: sicimle bağlı mukavva, çakma tahta sandık, hasır örgü, ekose bez. Yüz, ön kenardadır.
func _dress(tools: DKItemModels, low: float, high: float, shell: Color, wide: float, deep: float) -> void:
	var front := deep * 0.5
	var tall := high - low
	match kind:
		"cardboard_case":
			for x in [-0.09, 0.09]:
				tools.block(Color(0.76, 0.68, 0.5), Vector3(x, low + tall * 0.5, front + 0.002), Vector3(0.0045, tall, 0.004), 0.002)
				tools.block(Color(0.76, 0.68, 0.5), Vector3(x + 0.03, 0.003, front + 0.07), Vector3(0.0045, 0.0045, 0.14), 0.002, Vector3(0, 0.5 * signf(x), 0))
			for i in 9:
				tools.block(shell.darkened(0.14), Vector3((i - 4) * 0.048 + 0.006, low + tall * (0.2 + 0.11 * (i * 5 % 6)), front + 0.0004), Vector3(0.03, 0.0014, 0.002), 0.0006, Vector3(0, 0, 0.3 * (i % 3 - 1)))
		"soldier_box":
			for y in [0.33, 0.66]:
				tools.block(shell.darkened(0.45), Vector3(0, low + tall * y, front + 0.0004), Vector3(wide - 0.01, 0.0022, 0.002), 0.0006)
			for x in [-0.205, 0.205]:
				tools.block(colors[3], Vector3(x, low + tall * 0.5, front + 0.002), Vector3(0.02, tall * 0.96, 0.004), 0.0012)
				for y in [0.15, 0.5, 0.85]:
					tools.tube(colors[3].lightened(0.25), Vector3(x, low + tall * y, front + 0.0045), 0.0034, 0.002, Vector3(PI * 0.5, 0, 0), -1.0, 10)
			tools.words("761 · 3. BÖLÜK", Vector3(-0.0, low + tall * 0.83, front + 0.0022), 0.014, Color(0.8, 0.77, 0.66), Vector3.ZERO)
		"wicker_basket":
			var rows := int(tall / 0.0115)
			for row in rows:
				for i in 16:
					var bright := (row + i) % 2 == 0
					tools.block(shell.lightened(0.14) if bright else shell.darkened(0.16), Vector3((i - 7.5) * wide / 16.4, low + (row + 0.5) * tall / rows, front + (0.0022 if bright else 0.0008)), Vector3(wide / 16.0, 0.0095, 0.004), 0.0018)
		"plaid_suitcase":
			for i in 8:
				tools.block(Color(0.16, 0.2, 0.3) if i % 2 == 0 else Color(0.86, 0.78, 0.56), Vector3((i - 3.5) * 0.06, low + tall * 0.5, front + 0.0008), Vector3(0.013 if i % 2 == 0 else 0.004, tall - 0.006, 0.0014), 0.0005)
			for i in 3:
				tools.block(Color(0.16, 0.2, 0.3) if i != 1 else Color(0.86, 0.78, 0.56), Vector3(0, low + tall * (0.24 + 0.26 * i), front + 0.0012), Vector3(wide - 0.006, 0.01 if i != 1 else 0.0035, 0.0014), 0.0005)


## Sahibinin yolculuğu: ön yüzde emanet etiketi, kapıda sürtünmüş köşe.
func _labels(tools: DKItemModels, deep: float) -> void:
	if owner_seed == 0:
		return
	var papers := [["TEMRA-2", Color(0.86, 0.8, 0.66), Color(0.6, 0.16, 0.14)], ["KIRILIR", Color(0.7, 0.2, 0.16), Color(0.94, 0.9, 0.78)], ["EMANET 41", Color(0.8, 0.74, 0.5), Color(0.16, 0.15, 0.15)],
		["GÜNEY", Color(0.42, 0.62, 0.68), Color(0.95, 0.92, 0.82)], ["BAKILDI", Color(0.84, 0.82, 0.76), Color(0.2, 0.3, 0.48)]]
	for i in owner_seed % 3:
		var paper: Array = papers[(owner_seed / 7 + i * 2) % papers.size()]
		var turn := Vector3(0, 0, 0.13 * ((owner_seed / 11 + i) % 3 - 1))
		var at := Vector3(-0.185 if i == 0 else 0.19, DEPTH * 0.42, deep * 0.5 + 0.0062)
		tools.block(paper[1], at, Vector3(0.062, 0.03, 0.0012), 0.0005, turn)
		tools.words(paper[0], at + Vector3(0, 0, 0.0012), 0.0125, paper[2], turn)


## Kapak içi: çizgili, benekli ya da düz astar.
func _print_lining(tools: DKItemModels, deep: float) -> void:
	var cloth: Color = colors[2]
	var y := LID - 0.0125
	match owner_seed % 3:
		1:
			for i in 14:
				tools.block(cloth.darkened(0.22), Vector3((i - 6.5) * 0.032, y, deep * 0.5), Vector3(0.006, 0.0014, INSIDE.y - 0.006), 0.0005)
		2:
			for i in 60:
				tools.block(cloth.lightened(0.28), Vector3((i % 12 - 5.5 + 0.5 * (i / 12 % 2)) * 0.036, y, deep * 0.5 + (i / 12 - 2) * 0.062), Vector3(0.007, 0.0014, 0.007), 0.0006, Vector3(0, PI * 0.25, 0))


func _stitches(tools: DKItemModels, shell: Color, wide: float, deep: float) -> void:
	for i in 22:
		var x := (i - 10.5) * wide / 23.0
		if absf(absf(x) - 0.13) > 0.025:
			tools.block(shell.lightened(0.3), Vector3(x, DEPTH - 0.007, deep * 0.5 + 0.001), Vector3(0.01, 0.0018, 0.002), 0.0008)


func _build_flap() -> void:
	var shell: Color = colors[1]
	var metal: Color = colors[3]
	var wide := INSIDE.x + WALL * 2.0
	var deep := INSIDE.y + WALL * 2.0
	var tall := 0.115
	var body := _tools(self)
	_tray(body, Vector3.ZERO, tall, 1.0, 0.004)
	floor_y = 0.014
	# Ağız kenarı, askı ve toka karşılıkları
	for side in [-1.0, 1.0]:
		body.block(shell.darkened(0.25), Vector3(0, tall, side * (INSIDE.y + WALL) * 0.5), Vector3(wide + 0.004, 0.012, WALL + 0.006), 0.005)
		body.block(shell.darkened(0.25), Vector3(side * (INSIDE.x + WALL) * 0.5, tall, 0), Vector3(WALL + 0.006, 0.012, deep), 0.005)
		body.block(shell.darkened(0.4), Vector3(side * 0.12, tall * 0.5, deep * 0.5 + 0.003), Vector3(0.026, 0.07, 0.006), 0.002)
		body.block(metal, Vector3(side * 0.12, tall * 0.58, deep * 0.5 + 0.007), Vector3(0.036, 0.03, 0.005), 0.002)
		body.block(shell.darkened(0.3), Vector3(side * (wide * 0.5 + 0.05), 0.004, 0.06), Vector3(0.1, 0.006, 0.03), 0.003, Vector3(0, side * 0.5, 0))
	body.block(shell.darkened(0.3), Vector3(0, 0.004, deep * 0.5 + 0.09), Vector3(0.42, 0.006, 0.03), 0.003, Vector3(0, 0.14, 0))
	body._box.finish()
	_lid = Node3D.new()
	_lid.position = Vector3(0, tall + 0.006, -deep * 0.5)
	add_child(_lid)
	var top := _tools(_lid)
	top.block(shell, Vector3(0, 0.003, deep * 0.5), Vector3(wide, 0.007, deep + 0.02), 0.003, Vector3.ZERO, 0.006)
	top.block(colors[2], Vector3(0, -0.003, deep * 0.5), Vector3(wide - 0.02, 0.004, deep), 0.001, Vector3.ZERO, 0.004, 0.09)
	for side in [-1.0, 1.0]:
		top.block(shell.darkened(0.4), Vector3(side * 0.12, 0.007, deep * 0.72), Vector3(0.024, 0.005, 0.24), 0.002)
	top._box.finish()


## Çıkın: ortada kumaş, dört yanında açılan üçgen köşe.
func _build_bundle() -> void:
	var cloth: Color = colors[1]
	var trim: Color = colors[3]
	var wide := INSIDE.x + 0.03
	var deep := INSIDE.y + 0.03
	floor_y = 0.008
	var base := _tools(self)
	base.block(cloth, Vector3(0, 0.003, 0), Vector3(wide, 0.008, deep), 0.003, Vector3.ZERO, 0.004, 0.08)
	base._box.finish()
	for i in 4:
		var along := wide if i % 2 == 0 else deep
		var out := deep if i % 2 == 0 else wide
		var corner := Node3D.new()
		corner.rotation_order = EULER_ORDER_YXZ
		corner.rotation.y = PI * 0.5 * i
		corner.position = Basis(Vector3.UP, corner.rotation.y) * Vector3(0, 0.004, out * 0.5 - 0.004)
		add_child(corner)
		_corners.append(corner)
		var tools := _tools(corner)
		var reach := 0.25
		for layer in 2:
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			var steps := 10
			for row in steps:
				var from := float(row) / steps
				var to := float(row + 1) / steps
				if layer == 1:
					# Kenar şeritleri
					if row not in [0, 3, 6, 8]:
						continue
					to = from + 0.022
				var y0 := sin(from * 9.0) * 0.004
				var y1 := sin(to * 9.0) * 0.004
				var a := Vector3(-along * 0.5 * (1.0 - from), y0, reach * from)
				var b := Vector3(along * 0.5 * (1.0 - from), y0, reach * from)
				var c := Vector3(along * 0.5 * (1.0 - to), y1, reach * to)
				var d := Vector3(-along * 0.5 * (1.0 - to), y1, reach * to)
				var off := Vector3(0, 0.0012 * layer, 0)
				for point in [a, b, c, a, c, d]:
					tool.add_vertex(point + off)
				for point in [a, c, b, a, d, c]:
					tool.add_vertex(point - off - Vector3(0, 0.001, 0))
			tool.generate_normals()
			tools._box.add_mesh("corner", DKGreybox.paint(cloth if layer == 0 else trim, 0.08, 0.004), tool.commit(), Transform3D.IDENTITY)
		tools._box.finish()
