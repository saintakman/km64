class_name DKItemModels
extends RefCounted
## Bavuldan çıkan ve kabinde incelenen eşyaların üç boyutlu modelleri. Hepsi gerçek ölçüsünde (metre), tabanı y = 0'da, önü +Z'dedir.
##   var item := DKItemModels.build("konserve", root)
## Yolcunun kendisini gösteren eşya (aile fotoğrafı) owner içindeki visuals sözlüğünden yüzünü alır.

const COVERS := ["kazak", "gomlek"]          ## bavulda en üstte serilir, altındakileri örter
const PORTRAITS := preload("res://assets/yolcular/vesika.png")
const FAMILY := preload("res://assets/items/aile.png")
const CREAM := Color(0.86, 0.81, 0.68)
const INK := Color(0.16, 0.15, 0.15)
const STEEL := Color(0.56, 0.57, 0.58)
const IRON := Color(0.26, 0.27, 0.29)
const BRASS := Color(0.7, 0.54, 0.24)
const RED := Color(0.62, 0.16, 0.13)
const NAVY := Color(0.16, 0.22, 0.34)
const WOOD := Color(0.5, 0.34, 0.2)

static var _shapes := {}          ## bir kez örülen ağlar

var root: Node3D
var _box: DKGreybox
var _owner: Dictionary


static func build(id: String, parent: Node3D, owner := {}) -> Node3D:
	var item := DKItemModels.new()
	item.root = Node3D.new()
	item.root.name = "Item_" + id
	item._owner = owner
	parent.add_child(item.root)
	item._box = DKGreybox.new(item.root, 1)
	item.call("_" + id)
	item._box.finish()
	return item.root


static func has_model(id: String) -> bool:
	return DKItemModels.new().has_method("_" + id)


## Modelin kapladığı kutu, kendi kökünde. Etiketler de sayılır.
static func bounds(item: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for node in item.find_children("*", "MeshInstance3D", true, false):
		var at := Transform3D.IDENTITY
		var walk: Node = node
		while walk != item:
			at = (walk as Node3D).transform * at
			walk = walk.get_parent()
		var box := at * (node as MeshInstance3D).get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out


# --- Parçalar ---

## Köşeleri yuvarlatılmış kutu. wrinkle: kumaş kırışığının derinliği, metre.
static func soft(size: Vector3, radius: float, wrinkle := 0.0, steps := 7) -> ArrayMesh:
	var key := "soft/%s/%s/%s/%s" % [size, radius, wrinkle, steps]
	if _shapes.has(key):
		return _shapes[key]
	radius = minf(radius, minf(size.x, minf(size.y, size.z)) * 0.499)
	var inner := size * 0.5 - Vector3.ONE * radius
	var noise := FastNoiseLite.new()
	noise.seed = 64
	noise.frequency = 14.0
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	for face in [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD], [Vector3.UP, Vector3.BACK, Vector3.RIGHT],
			[Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT], [Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT]]:
		for j in steps + 1:
			for i in steps + 1:
				var u := _spread(float(i) / steps)
				var v := _spread(float(j) / steps)
				var cube: Vector3 = (face[0] + face[2] * u + face[1] * v) * size * 0.5
				var core := cube.clamp(-inner, inner)
				var normal := (cube - core).normalized() if cube.distance_to(core) > 0.00001 else (face[0] as Vector3)
				var at := core + normal * radius
				if wrinkle > 0.0:
					at += normal * noise.get_noise_3dv(at * Vector3(1.0, 2.2, 0.55)) * wrinkle * 2.0
				tool.set_normal(normal)
				tool.add_vertex(at)
		for j in steps:
			for i in steps:
				var a := count + j * (steps + 1) + i
				for k in [a, a + 1, a + steps + 1, a + 1, a + steps + 2, a + steps + 1]:
					tool.add_index(k)
		count += (steps + 1) * (steps + 1)
	if wrinkle > 0.0:
		tool.generate_normals()
	_shapes[key] = tool.commit()
	return _shapes[key]


## Izgara noktaları köşelere toplanır ki yuvarlaklık pürüzsüz olsun.
static func _spread(t: float) -> float:
	var x := t * 2.0 - 1.0
	return signf(x) * (1.0 - pow(1.0 - absf(x), 1.7))


func paint(color: Color, grain := 0.05, texel := 0.004) -> Material:
	return DKGreybox.paint(color, grain, texel)


func block(color: Color, at: Vector3, size: Vector3, radius := 0.002, turn := Vector3.ZERO, wrinkle := 0.0, grain := 0.05) -> void:
	_box.add_mesh("item", paint(color, grain), soft(size, radius, wrinkle, 14 if wrinkle > 0.0 else 5), Transform3D(Basis.from_euler(turn), at))


func tube(color: Color, at: Vector3, radius: float, height: float, turn := Vector3.ZERO, top := -1.0, sides := 24) -> void:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius if top < 0.0 else top
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	_box.add_mesh("item", paint(color), mesh, Transform3D(Basis.from_euler(turn), at))


func ball(color: Color, at: Vector3, size: Vector3, turn := Vector3.ZERO) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 20
	mesh.rings = 10
	# Işık doğru düşsün diye küre ölçeklenmez, yuvarlak kutu kullanılır; tam küre için ölçek birdir
	if is_equal_approx(size.x, size.y) and is_equal_approx(size.y, size.z):
		mesh.radius = size.x * 0.5
		mesh.height = size.x
		_box.add_mesh("item", paint(color), mesh, Transform3D(Basis.from_euler(turn), at))
	else:
		_box.add_mesh("item", paint(color), soft(size, 1.0, 0.0, 9), Transform3D(Basis.from_euler(turn), at))


func ring(color: Color, at: Vector3, radius: float, thick: float, turn := Vector3.ZERO) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - thick
	mesh.outer_radius = radius + thick
	mesh.rings = 28
	mesh.ring_segments = 8
	_box.add_mesh("item", paint(color), mesh, Transform3D(Basis.from_euler(turn), at))


## Yatay yüzeyde düz yazı; turn ile dik yüzeye döner.
func words(text: String, at: Vector3, height: float, color: Color, turn := Vector3(-PI * 0.5, 0, 0), font: Font = DKType.SIGN) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = font
	label.font_size = 64
	label.outline_size = 0
	label.pixel_size = height / 64.0
	label.modulate = color
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.position = at
	label.rotation = turn
	label.shaded = true
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	root.add_child(label)
	return label


func picture(texture: Texture2D, region: Rect2, at: Vector3, size: Vector2, turn := Vector3(-PI * 0.5, 0, 0), tint := Color.WHITE) -> void:
	var sheet := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	sheet.mesh = quad
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.albedo_color = tint
	material.roughness = 1.0
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var full := texture.get_size()
	if region.has_area():
		material.uv1_scale = Vector3(region.size.x / full.x, region.size.y / full.y, 1)
		material.uv1_offset = Vector3(region.position.x / full.x, region.position.y / full.y, 0)
	sheet.material_override = material
	sheet.position = at
	sheet.rotation = turn
	root.add_child(sheet)


func _pick(count: int, salt: String) -> int:
	return absi(hash([_owner.get("id", ""), salt])) % count


# --- Giysi ---

func _kazak() -> void:
	var wool: Color = [Color(0.42, 0.18, 0.16), Color(0.22, 0.31, 0.4), Color(0.44, 0.4, 0.26), Color(0.36, 0.34, 0.33)][_pick(4, "kazak")]
	block(wool, Vector3(0, 0.022, 0), Vector3(0.25, 0.042, 0.25), 0.02, Vector3.ZERO, 0.0035, 0.11)
	# Katlanmış kollar üstten çapraz gelir, lastikleri yanda
	for side in [-1, 1]:
		block(wool.lightened(0.05), Vector3(side * 0.062, 0.05, 0.012), Vector3(0.088, 0.022, 0.21), 0.011, Vector3(0, side * 0.09, 0), 0.0025, 0.11)
		block(wool.darkened(0.2), Vector3(side * 0.053, 0.051, 0.112), Vector3(0.076, 0.021, 0.03), 0.01, Vector3(0, side * 0.09, 0), 0.0, 0.11)
	ring(wool.darkened(0.22), Vector3(0, 0.05, -0.09), 0.042, 0.009)
	# Göğüste örgü desen ve dirsekteki yama
	for i in 7:
		block(CREAM, Vector3(-0.09 + i * 0.03, 0.0445, 0.075 + 0.012 * (i % 2)), Vector3(0.013, 0.004, 0.013), 0.0018, Vector3(0, PI * 0.25, 0))
	block(Color(0.46, 0.36, 0.22), Vector3(-0.068, 0.0615, -0.01), Vector3(0.05, 0.003, 0.055), 0.0014, Vector3(0, 0.1, 0))
	for i in 4:
		block(CREAM.darkened(0.2), Vector3(-0.088 + i * 0.013, 0.063, 0.0185), Vector3(0.002, 0.002, 0.007), 0.0009)


func _gomlek() -> void:
	var cloth: Color = [Color(0.76, 0.75, 0.7), Color(0.5, 0.58, 0.64), Color(0.62, 0.56, 0.44)][_pick(3, "gomlek")]
	block(cloth, Vector3(0, 0.014, 0), Vector3(0.24, 0.027, 0.26), 0.012, Vector3.ZERO, 0.002, 0.03)
	# İnce çizgiler, ön pat, düğmeler, yaka
	for i in 9:
		if i != 4:
			block(cloth.darkened(0.16), Vector3(-0.1 + i * 0.025, 0.0282, 0.01), Vector3(0.0022, 0.0012, 0.225), 0.0005)
	block(cloth.lightened(0.08), Vector3(0, 0.029, 0.02), Vector3(0.026, 0.004, 0.215), 0.0018)
	for i in 4:
		tube(CREAM.lightened(0.1), Vector3(0, 0.0318, -0.05 + i * 0.05), 0.0046, 0.0022)
	for side in [-1, 1]:
		block(cloth.lightened(0.05), Vector3(side * 0.03, 0.035, -0.103), Vector3(0.066, 0.01, 0.034), 0.0045, Vector3(0, side * 0.42, 0), 0.0, 0.03)
	block(cloth.darkened(0.06), Vector3(0.06, 0.0295, -0.03), Vector3(0.062, 0.003, 0.066), 0.0014)


func _corap() -> void:
	for side in [-1, 1]:
		var wool := Color(0.42, 0.42, 0.44) if side < 0 else Color(0.4, 0.4, 0.43)
		var x: float = side * 0.03
		block(wool, Vector3(x, 0.018, 0.012), Vector3(0.05, 0.034, 0.105), 0.016, Vector3(0, side * 0.08, 0), 0.0018, 0.12)
		block(wool.lightened(0.04), Vector3(x, 0.03, -0.036), Vector3(0.048, 0.03, 0.05), 0.014, Vector3(0.3, side * 0.08, 0), 0.0018, 0.12)
		block(CREAM.darkened(0.12), Vector3(x, 0.02, 0.055), Vector3(0.0505, 0.032, 0.022), 0.014, Vector3(0, side * 0.08, 0))
		for i in 2:
			block(RED, Vector3(x, 0.0455 - i * 0.003, -0.042 + i * 0.016), Vector3(0.047, 0.003, 0.006), 0.0014, Vector3(0.3, side * 0.08, 0))


func _iplik() -> void:
	var yarn: Color = [Color(0.66, 0.3, 0.24), Color(0.36, 0.46, 0.56), Color(0.72, 0.6, 0.36)][_pick(3, "iplik")]
	ball(yarn.darkened(0.15), Vector3(0, 0.04, 0), Vector3.ONE * 0.074)
	for i in 14:
		var turn := Vector3(i * 0.83, i * 1.37, i * 0.51)
		ring(yarn.lightened(0.05 * (i % 3)), Vector3(0, 0.04, 0), 0.0365, 0.0018, turn)
	for side in [-1, 1]:
		var lean := Vector3(0.0, 0.5 * side, PI * 0.5 + 0.22 * side)
		tube(BRASS.darkened(0.1), Vector3(0, 0.046, 0.0), 0.0018, 0.15, lean, 0.0018, 8)
		ball(NAVY, Vector3(0, 0.046, 0) + Basis.from_euler(lean) * Vector3(0, 0.076, 0), Vector3.ONE * 0.009)


func _ayakkabi() -> void:
	var leather: Color = [Color(0.45, 0.24, 0.16), Color(0.5, 0.14, 0.12)][_pick(2, "ayakkabi")]
	for side in [-1, 1]:
		var x: float = side * 0.032
		var turn := Vector3(0, side * -0.12, 0)
		block(INK, Vector3(x, 0.005, 0), Vector3(0.046, 0.009, 0.118), 0.0044, turn)
		block(leather, Vector3(x, 0.02, 0.028), Vector3(0.044, 0.026, 0.06), 0.0128, turn)
		block(leather, Vector3(x, 0.027, -0.028), Vector3(0.041, 0.04, 0.056), 0.012, turn)
		block(leather.darkened(0.55), Vector3(x, 0.0465, -0.03), Vector3(0.027, 0.004, 0.04), 0.0018, turn)
		block(leather.darkened(0.2), Vector3(x, 0.036, 0.004), Vector3(0.043, 0.006, 0.012), 0.0028, turn)
		tube(BRASS, Vector3(x + side * 0.019, 0.037, 0.004), 0.004, 0.0045, Vector3(0, 0, PI * 0.5))
	# Burnu aşınmış
	block(leather.lightened(0.3), Vector3(0.0345, 0.0285, 0.05), Vector3(0.018, 0.009, 0.012), 0.004)


# --- Yiyecek ve gündelik eşya ---

func _ekmek() -> void:
	var crust := Color(0.5, 0.31, 0.16)
	block(crust, Vector3(-0.008, 0.032, 0), Vector3(0.115, 0.062, 0.075), 0.03, Vector3.ZERO, 0.0016, 0.1)
	block(Color(0.72, 0.58, 0.4), Vector3(0.0505, 0.03, 0), Vector3(0.006, 0.05, 0.062), 0.0028, Vector3.ZERO, 0.0, 0.12)
	for i in 3:
		block(Color(0.7, 0.53, 0.34), Vector3(-0.04 + i * 0.028, 0.0625, 0), Vector3(0.006, 0.004, 0.046), 0.0018, Vector3(0, 0.45, 0))
	# Altında bez
	block(Color(0.74, 0.72, 0.66), Vector3(0, 0.002, 0), Vector3(0.14, 0.004, 0.115), 0.0018, Vector3(0, 0.12, 0))
	for i in 3:
		block(RED, Vector3(-0.05 + i * 0.05, 0.0043, 0), Vector3(0.004, 0.0008, 0.112), 0.0003, Vector3(0, 0.12, 0))
	for i in 5:
		ball(Color(0.68, 0.5, 0.32), Vector3(0.058 + 0.006 * (i % 2), 0.0055, -0.03 + i * 0.013), Vector3.ONE * 0.0035)


func _konserve() -> void:
	tube(STEEL, Vector3(0, 0.043, 0), 0.0365, 0.084)
	tube(Color(0.2, 0.36, 0.42), Vector3(0, 0.043, 0), 0.0371, 0.066)
	tube(CREAM, Vector3(0, 0.043, 0), 0.0374, 0.03)
	for y in [0.0015, 0.085]:
		ring(STEEL.lightened(0.15), Vector3(0, y, 0), 0.0365, 0.0016)
	ring(STEEL.darkened(0.15), Vector3(0, 0.0852, 0), 0.025, 0.0008)
	words("BALIK", Vector3(0, 0.0475, 0.0378), 0.0125, RED, Vector3.ZERO)
	words("SEVRAK · 240 g", Vector3(0, 0.036, 0.0378), 0.0055, INK, Vector3.ZERO)


func _termos() -> void:
	var turn := Vector3(0, 0, PI * 0.5)
	tube(Color(0.2, 0.33, 0.27), Vector3(0.012, 0.033, 0), 0.0325, 0.12, turn)
	for x in [-0.046, 0.07]:
		tube(STEEL, Vector3(x, 0.033, 0), 0.0332, 0.007, turn)
	tube(STEEL.darkened(0.1), Vector3(-0.056, 0.033, 0), 0.026, 0.016, turn)
	tube(Color(0.75, 0.72, 0.62), Vector3(-0.076, 0.033, 0), 0.0275, 0.028, turn, 0.023)
	block(INK, Vector3(0.012, 0.068, 0), Vector3(0.062, 0.006, 0.014), 0.0028)
	block(CREAM, Vector3(0.012, 0.034, 0.0318), Vector3(0.04, 0.016, 0.002), 0.0009)
	words("K.D.İ.", Vector3(0.012, 0.034, 0.0333), 0.011, INK, Vector3.ZERO)


func _sabun() -> void:
	block(CREAM.darkened(0.08), Vector3(0, 0.0015, 0), Vector3(0.105, 0.003, 0.075), 0.0013, Vector3(0, 0.1, 0))
	block(Color(0.66, 0.62, 0.42), Vector3(0, 0.018, 0), Vector3(0.082, 0.03, 0.052), 0.008)
	block(Color(0.6, 0.56, 0.37), Vector3(0, 0.0335, 0), Vector3(0.056, 0.002, 0.03), 0.0009)
	words("%72", Vector3(0, 0.0352, 0), 0.017, Color(0.42, 0.38, 0.22))


func _cay() -> void:
	block(Color(0.56, 0.2, 0.13), Vector3(0, 0.045, 0), Vector3(0.068, 0.088, 0.044), 0.003)
	block(CREAM, Vector3(0, 0.048, 0.0218), Vector3(0.052, 0.046, 0.002), 0.0009)
	block(BRASS, Vector3(0, 0.083, 0), Vector3(0.0692, 0.006, 0.0452), 0.0025)
	block(Color(0.5, 0.17, 0.11), Vector3(0, 0.0905, 0), Vector3(0.066, 0.004, 0.012), 0.0018)
	words("ÇAY", Vector3(0, 0.056, 0.0232), 0.0185, RED, Vector3.ZERO)
	words("Güney yaprağı\n50 g", Vector3(0, 0.037, 0.0232), 0.0062, INK, Vector3.ZERO)


func _alet() -> void:
	block(Color(0.36, 0.3, 0.2), Vector3(0, 0.003, 0), Vector3(0.15, 0.006, 0.11), 0.0028, Vector3.ZERO, 0.0008, 0.1)
	for i in 4:
		var long := 0.088 - i * 0.012
		var x := -0.05 + i * 0.033
		block(STEEL, Vector3(x, 0.0095, 0), Vector3(0.009, 0.006, long), 0.0024)
		for side in [-1, 1]:
			ring(STEEL.lightened(0.08), Vector3(x, 0.0095, side * long * 0.53), 0.0085 - i * 0.0008, 0.0028)
	block(Color(0.24, 0.2, 0.14), Vector3(0, 0.012, 0.0), Vector3(0.144, 0.003, 0.014), 0.0014)


func _vida() -> void:
	block(Color(0.34, 0.4, 0.42), Vector3(0, 0.011, 0), Vector3(0.1, 0.021, 0.07), 0.002)
	block(INK, Vector3(0, 0.0205, 0), Vector3(0.092, 0.003, 0.062), 0.001)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in 22:
		var at := Vector3(rng.randf_range(-0.038, 0.038), 0.0235 + 0.0025 * (i % 3), rng.randf_range(-0.024, 0.024))
		var turn := Vector3(PI * 0.5, rng.randf() * TAU, 0)
		var metal := STEEL if i % 3 else BRASS
		tube(metal, at, 0.0016, 0.017, turn, 0.001, 8)
		tube(metal.lightened(0.1), at + Basis.from_euler(turn) * Vector3(0, -0.0088, 0), 0.0036, 0.002, turn, -1.0, 6)
	# Yana kaymış kapak
	block(Color(0.4, 0.47, 0.49), Vector3(0.012, 0.008, 0.052), Vector3(0.102, 0.006, 0.07), 0.0025, Vector3(-0.32, 0.1, 0))


func _oyuncak() -> void:
	_toy_train(RED, Color(0.24, 0.4, 0.34))


func _toy_train(body: Color, cab: Color) -> void:
	block(WOOD, Vector3(0, 0.017, 0), Vector3(0.13, 0.01, 0.042), 0.003)
	tube(body, Vector3(-0.02, 0.037, 0), 0.0175, 0.075, Vector3(0, 0, PI * 0.5))
	tube(BRASS, Vector3(-0.0585, 0.037, 0), 0.0182, 0.004, Vector3(0, 0, PI * 0.5))
	tube(INK, Vector3(-0.042, 0.06, 0), 0.0062, 0.022, Vector3.ZERO, 0.0085)
	ball(BRASS, Vector3(-0.012, 0.0555, 0), Vector3.ONE * 0.013)
	block(cab, Vector3(0.036, 0.046, 0), Vector3(0.038, 0.05, 0.044), 0.003)
	block(body.darkened(0.2), Vector3(0.036, 0.073, 0), Vector3(0.05, 0.006, 0.054), 0.0028)
	for side in [-1, 1]:
		block(Color(0.86, 0.76, 0.5), Vector3(0.036, 0.055, side * 0.0221), Vector3(0.019, 0.016, 0.001), 0.0004)
		for i in 3:
			var x := -0.042 + i * 0.039
			tube(WOOD.darkened(0.25), Vector3(x, 0.0125, side * 0.0245), 0.0125, 0.007, Vector3(PI * 0.5, 0, 0))
			tube(BRASS, Vector3(x, 0.0125, side * 0.0285), 0.0032, 0.002, Vector3(PI * 0.5, 0, 0), -1.0, 12)


# --- Kâğıt ---

func _book_shape(cover: Color, size: Vector3, title: String, mark: Color) -> void:
	block(CREAM.lightened(0.05), Vector3(0.002, size.y * 0.5, 0), size - Vector3(0.006, 0.006, 0.006), 0.0008, Vector3.ZERO, 0.0, 0.09)
	for y in [0.0015, size.y - 0.0015]:
		block(cover, Vector3(0, y, 0), Vector3(size.x, 0.003, size.z), 0.0012)
	block(cover.darkened(0.12), Vector3(-size.x * 0.5 + 0.0015, size.y * 0.5, 0), Vector3(0.004, size.y, size.z), 0.0018)
	for z in [-0.38, 0.38]:
		block(mark, Vector3(0, size.y + 0.0002, size.z * z), Vector3(size.x * 0.8, 0.0008, 0.0014), 0.0003)
	words(title, Vector3(0.002, size.y + 0.0012, -size.z * 0.12), 0.0125, mark)


func _kitap() -> void:
	_book_shape(Color(0.24, 0.36, 0.34), Vector3(0.098, 0.022, 0.138), "HAT\nVE\nİNSAN", BRASS.lightened(0.15))
	words("İZİNLİ BASKI", Vector3(0, 0.0232, 0.04), 0.006, BRASS)
	block(RED, Vector3(0.02, 0.012, 0.075), Vector3(0.006, 0.0012, 0.02), 0.0005)


## Yasak roman: başka bir kitabın kapağına sarılmış.
func _yasak_kitap() -> void:
	_book_shape(Color(0.36, 0.35, 0.33), Vector3(0.098, 0.024, 0.138), "ARICILIK", CREAM)
	words("El Kitabı", Vector3(0, 0.0252, 0.012), 0.008, CREAM)
	# Kapağın yırtığından asıl kitap görünür
	block(Color(0.5, 0.1, 0.1), Vector3(0.029, 0.0246, 0.05), Vector3(0.042, 0.0014, 0.036), 0.0006, Vector3(0, 0.12, 0))
	words("KÖYÜN ADI", Vector3(0.029, 0.0258, 0.05), 0.0068, CREAM, Vector3(-PI * 0.5, 0.12, 0))
	block(Color(0.46, 0.45, 0.42), Vector3(0.008, 0.0262, 0.056), Vector3(0.008, 0.001, 0.034), 0.0004, Vector3(0, 0.1, 0.5))


func _mektup() -> void:
	for i in 5:
		block(CREAM.darkened(0.05 * (i % 3)), Vector3(0.002 * (i % 2), 0.0022 + i * 0.0042, 0), Vector3(0.12, 0.0036, 0.08), 0.0012, Vector3(0, 0.03 * (i - 2), 0))
	var top := 0.0212
	for i in 3:
		block(NAVY, Vector3(0.012, top, -0.002 + i * 0.011), Vector3(0.056 - i * 0.012, 0.0006, 0.0012), 0.0002, Vector3(0, 0.06, 0))
	block(Color(0.44, 0.5, 0.42), Vector3(0.044, top, -0.024), Vector3(0.016, 0.001, 0.02), 0.0004, Vector3(0, 0.06, 0))
	ring(INK, Vector3(0.03, top + 0.0004, -0.022), 0.0095, 0.0005)
	# İplikle bağlı
	block(RED, Vector3(0, 0.0112, 0), Vector3(0.1215, 0.0232, 0.0024), 0.0011)
	block(RED, Vector3(-0.012, 0.0112, 0), Vector3(0.0024, 0.0232, 0.0835), 0.0011)
	for side in [-1, 1]:
		ring(RED, Vector3(-0.012 + side * 0.008, 0.0245, 0.0), 0.0075, 0.0011, Vector3(0, 0, side * 0.35))


func _dosya() -> void:
	block(Color(0.68, 0.56, 0.36), Vector3(0, 0.002, 0), Vector3(0.135, 0.003, 0.175), 0.0012)
	for i in 3:
		block(Color(0.88, 0.86, 0.8), Vector3(0.002 * i, 0.0045 + i * 0.002, 0.003 * i), Vector3(0.124, 0.0016, 0.164), 0.0006, Vector3(0, 0.02 * (i - 1), 0))
	block(Color(0.7, 0.58, 0.38), Vector3(-0.004, 0.011, -0.002), Vector3(0.135, 0.003, 0.17), 0.0012, Vector3(0, 0, 0.018))
	words("EVRAK\nNo. 761/12", Vector3(-0.004, 0.0136, -0.03), 0.013, INK, Vector3(-PI * 0.5, 0, 0), DKType.TYPED)
	block(RED, Vector3(-0.004, 0.0132, 0.044), Vector3(0.064, 0.0008, 0.019), 0.0003, Vector3(0, 0.12, 0))
	words("GİZLİ DEĞİL", Vector3(-0.004, 0.0143, 0.044), 0.0095, CREAM, Vector3(-PI * 0.5, 0.12, 0))
	for side in [-1, 1]:
		block(Color(0.5, 0.2, 0.17), Vector3(side * 0.01, 0.0135, 0.092), Vector3(0.003, 0.001, 0.028), 0.0004, Vector3(0, side * 0.4, 0))


func _gazete() -> void:
	block(Color(0.76, 0.73, 0.65), Vector3(0, 0.006, 0), Vector3(0.14, 0.011, 0.175), 0.0045, Vector3.ZERO, 0.0008)
	words("KUZEYİN SESİ", Vector3(0, 0.0125, -0.066), 0.0165, INK, Vector3(-PI * 0.5, 0, 0), DKType.NEWS_BOLD)
	block(INK, Vector3(0, 0.0118, -0.054), Vector3(0.122, 0.0008, 0.001), 0.0002)
	picture(preload("res://assets/newspaper/korvan.png"), Rect2(), Vector3(-0.024, 0.0128, -0.018), Vector2(0.072, 0.05))
	words("KOTA\nAŞILDI", Vector3(0.042, 0.0125, -0.028), 0.0125, INK, Vector3(-PI * 0.5, 0, 0), DKType.NEWS_BOLD)
	for column in 3:
		for i in 9:
			block(Color(0.42, 0.41, 0.38), Vector3(-0.042 + column * 0.042, 0.0119, 0.018 + i * 0.0065), Vector3(0.036 - 0.006 * ((i * 3 + column) % 4), 0.0006, 0.0016), 0.0002)


## Yolcunun kendi yüzü ve yakını: iki vesikalık aynı kartona yapıştırılmış.
func _fotograf() -> void:
	block(Color(0.88, 0.85, 0.77), Vector3(0, 0.0015, 0), Vector3(0.132, 0.003, 0.1), 0.0012)
	var visuals: Dictionary = _owner.get("visuals", {})
	var mine := DKFigure.model_of(visuals)
	var women: Array = DKFigureModel.WOMEN
	var men: Array = DKFigureModel.MEN
	var other: Array = men if mine in women else women
	var sepia := Color(0.92, 0.78, 0.6)
	picture(PORTRAITS, DKFigureModel.portrait_of(mine), Vector3(-0.03, 0.0036, -0.005), Vector2(0.056, 0.07), Vector3(-PI * 0.5, 0, 0), sepia)
	picture(PORTRAITS, DKFigureModel.portrait_of(other[_pick(other.size(), "es")]), Vector3(0.03, 0.0036, -0.005), Vector2(0.056, 0.07), Vector3(-PI * 0.5, 0, 0), sepia)
	words("Unutma. 1981", Vector3(0.018, 0.0036, 0.041), 0.011, NAVY, Vector3(-PI * 0.5, 0, 0), DKType.HAND)
	for x in [-1, 1]:
		for z in [-1, 1]:
			block(INK, Vector3(x * 0.063, 0.0034, z * 0.047), Vector3(0.009, 0.0012, 0.009), 0.0004, Vector3(0, PI * 0.25, 0))


# --- Yasak eşya ---

func _telsiz() -> void:
	block(Color(0.24, 0.27, 0.22), Vector3(0, 0.018, 0.012), Vector3(0.066, 0.034, 0.13), 0.005)
	tube(INK, Vector3(-0.02, 0.02, -0.098), 0.0034, 0.1, Vector3(PI * 0.5, 0, 0), 0.0018, 12)
	tube(STEEL, Vector3(0.016, 0.02, -0.058), 0.007, 0.012, Vector3(PI * 0.5, 0, 0))
	for i in 6:
		block(INK, Vector3(0, 0.0355, 0.03 + i * 0.0068), Vector3(0.046, 0.0014, 0.0032), 0.0006)
	block(Color(0.72, 0.62, 0.32), Vector3(0, 0.0353, -0.024), Vector3(0.046, 0.0014, 0.02), 0.0006)
	words("4.625", Vector3(0, 0.0364, -0.024), 0.0085, INK, Vector3(-PI * 0.5, 0, 0), DKType.TYPED)
	tube(RED, Vector3(-0.022, 0.036, 0.004), 0.0052, 0.004)
	block(INK, Vector3(0.035, 0.018, 0.0), Vector3(0.004, 0.014, 0.03), 0.0018)


func _doviz() -> void:
	for i in 9:
		block(Color(0.58, 0.68, 0.56).lightened(0.03 * (i % 3)), Vector3(0.0014 * (i % 3), 0.0012 + i * 0.0022, 0.001 * (i % 2)), Vector3(0.138, 0.0019, 0.062), 0.0006, Vector3(0, 0.02 * ((i * 5) % 4 - 1.5), 0))
	var top := 0.0202
	block(Color(0.3, 0.42, 0.32), Vector3(0, top, 0), Vector3(0.122, 0.0006, 0.048), 0.0002)
	block(Color(0.68, 0.76, 0.63), Vector3(0, top + 0.0003, 0), Vector3(0.118, 0.0006, 0.044), 0.0002)
	tube(Color(0.44, 0.56, 0.44), Vector3(-0.034, top + 0.0005, 0), 0.0165, 0.0007)
	words("50", Vector3(0.03, top + 0.0012, 0), 0.027, Color(0.2, 0.32, 0.24))
	block(CREAM, Vector3(0.002, 0.0112, 0), Vector3(0.02, 0.0225, 0.066), 0.0012)


func _muhur() -> void:
	block(Color(0.2, 0.18, 0.2), Vector3(0, 0.006, 0.0), Vector3(0.07, 0.012, 0.05), 0.003)
	block(Color(0.34, 0.12, 0.36), Vector3(0, 0.0125, 0.0), Vector3(0.058, 0.002, 0.038), 0.0008, Vector3.ZERO, 0.0, 0.12)
	# Kaşe yan yatmış, yüzü bize dönük: yazı yeri boş
	tube(WOOD, Vector3(0, 0.03, -0.042), 0.009, 0.044, Vector3(PI * 0.5, 0, 0), 0.0125)
	ball(WOOD.lightened(0.06), Vector3(0, 0.03, -0.068), Vector3.ONE * 0.029)
	tube(BRASS, Vector3(0, 0.03, -0.016), 0.021, 0.01, Vector3(PI * 0.5, 0, 0))
	tube(Color(0.42, 0.13, 0.13), Vector3(0, 0.03, -0.0095), 0.0195, 0.004, Vector3(PI * 0.5, 0, 0))
	ring(CREAM, Vector3(0, 0.03, -0.0074), 0.0165, 0.0007, Vector3(PI * 0.5, 0, 0))


func _harita() -> void:
	# Dört kat yerleri kabarık, açılmış kâğıt
	for i in 4:
		block(Color(0.8, 0.78, 0.66), Vector3(-0.0525 + i * 0.035, 0.005, 0), Vector3(0.0355, 0.0014, 0.12), 0.0006, Vector3(0, 0, 0.17 if i % 2 == 0 else -0.17))
	var stops := [Vector2(-0.058, 0.044), Vector2(-0.034, 0.018), Vector2(-0.006, 0.026), Vector2(0.018, -0.006), Vector2(0.04, -0.012), Vector2(0.058, -0.044)]
	for i in stops.size() - 1:
		var a: Vector2 = stops[i]
		var b: Vector2 = stops[i + 1]
		block(INK, Vector3((a.x + b.x) * 0.5, 0.0092, (a.y + b.y) * 0.5), Vector3(a.distance_to(b), 0.0012, 0.0014), 0.0004, Vector3(0, -(b - a).angle(), 0))
	for i in stops.size():
		tube(INK, Vector3(stops[i].x, 0.0095, stops[i].y), 0.003, 0.0016, Vector3.ZERO, -1.0, 12)
	# Kırmızı kalemle çarpı: haritada olmayan yer
	for side in [-1, 1]:
		block(RED, Vector3(-0.02, 0.0105, -0.014), Vector3(0.024, 0.0012, 0.0026), 0.0004, Vector3(0, side * 0.8, 0))
	ring(RED, Vector3(-0.02, 0.0105, -0.014), 0.0165, 0.0009)
	words("burası", Vector3(-0.026, 0.0112, -0.038), 0.0125, RED, Vector3(-PI * 0.5, 0.1, 0), DKType.HAND)


func _bildiri() -> void:
	for i in 6:
		block(Color(0.84, 0.81, 0.72).darkened(0.02 * (i % 3)), Vector3(0.0015 * (i % 3), 0.0012 + i * 0.0016, 0), Vector3(0.105, 0.0014, 0.142), 0.0005, Vector3(0, 0.035 * ((i * 7) % 5 - 2), 0))
	var top := 0.0104
	block(Color(0.86, 0.83, 0.74), Vector3(0, top, 0), Vector3(0.105, 0.0014, 0.142), 0.0005)
	words("ADIMIZI\nGERİ VERİN", Vector3(0, top + 0.0012, -0.04), 0.0155, RED)
	for i in 7:
		block(INK, Vector3(-0.004 * (i % 2), top + 0.0009, 0.0 + i * 0.0075), Vector3(0.082 - 0.008 * (i % 3), 0.0004, 0.0018), 0.0001)
	words("OKU, SAKLAMA, VER", Vector3(0, top + 0.0012, 0.061), 0.0066, INK, Vector3(-PI * 0.5, 0, 0), DKType.TYPED)


func _fisek() -> void:
	block(Color(0.58, 0.46, 0.28), Vector3(0, 0.02, 0), Vector3(0.092, 0.04, 0.056), 0.0015)
	block(INK, Vector3(0, 0.0395, 0), Vector3(0.084, 0.003, 0.048), 0.0008)
	for row in 3:
		for i in 6:
			if row == 2 and i > 3:
				continue        # ikisi eksik
			var at := Vector3(-0.034 + i * 0.0136, 0.041, -0.0148 + row * 0.0148)
			tube(BRASS, at, 0.0056, 0.012, Vector3.ZERO, -1.0, 14)
			tube(Color(0.6, 0.34, 0.2), at + Vector3(0, 0.0115, 0), 0.0046, 0.012, Vector3.ZERO, 0.0012, 14)
	block(CREAM, Vector3(0, 0.02, 0.0283), Vector3(0.066, 0.022, 0.001), 0.0004)
	words("7,62 · 20 AD.", Vector3(0, 0.02, 0.0294), 0.009, INK, Vector3.ZERO, DKType.TYPED)
	# Dışarı düşmüş bir tane
	tube(BRASS, Vector3(0.012, 0.006, 0.05), 0.0056, 0.028, Vector3(0, 0.5, PI * 0.5), -1.0, 14)


func _ilac() -> void:
	tube(Color(0.42, 0.23, 0.1), Vector3(0, 0.033, 0), 0.0225, 0.066)
	tube(Color(0.42, 0.23, 0.1), Vector3(0, 0.069, 0), 0.0225, 0.007, Vector3.ZERO, 0.014)
	tube(CREAM, Vector3(0, 0.079, 0), 0.0155, 0.014)
	# Etiketi kazınmış: yalnızca yapışkan izi
	block(Color(0.68, 0.6, 0.45), Vector3(0, 0.035, 0.0213), Vector3(0.026, 0.03, 0.0035), 0.0014, Vector3.ZERO, 0.0014, 0.12)
	for i in 5:
		tube(Color(0.88, 0.87, 0.82), Vector3(0.036 + 0.008 * (i % 2), 0.0025, -0.018 + i * 0.0095), 0.0048, 0.004, Vector3(0.15 * (i % 3), 0, 0.1), -1.0, 14)


# --- Kabin ---

func _clock() -> void:
	tube(BRASS, Vector3(0, 0.055, 0), 0.046, 0.034, Vector3(PI * 0.5, 0, 0), -1.0, 36)
	tube(Color(0.88, 0.84, 0.72), Vector3(0, 0.055, 0.0166), 0.041, 0.003, Vector3(PI * 0.5, 0, 0), -1.0, 36)
	for i in 12:
		var angle := TAU * i / 12.0
		block(INK, Vector3(sin(angle) * 0.035, 0.055 + cos(angle) * 0.035, 0.0185), Vector3(0.0022, 0.008 if i % 3 == 0 else 0.004, 0.001), 0.0003, Vector3(0, 0, -angle))
	block(INK, Vector3(-0.0075, 0.0605, 0.0195), Vector3(0.0032, 0.022, 0.0012), 0.0005, Vector3(0, 0, 0.94))
	block(INK, Vector3(0.0115, 0.061, 0.0198), Vector3(0.0022, 0.03, 0.0012), 0.0005, Vector3(0, 0, -1.05))
	tube(RED, Vector3(0, 0.055, 0.0202), 0.0028, 0.002, Vector3(PI * 0.5, 0, 0), -1.0, 12)
	for side in [-1, 1]:
		ball(BRASS.lightened(0.08), Vector3(side * 0.026, 0.107, 0), Vector3(0.036, 0.024, 0.03), Vector3(0, 0, -side * 0.5))
		tube(IRON, Vector3(side * 0.03, 0.008, 0), 0.0032, 0.022, Vector3(0, 0, side * 0.45), -1.0, 10)
	ring(BRASS, Vector3(0, 0.123, 0), 0.0135, 0.0018, Vector3(PI * 0.5, 0, 0))


func _family_photo() -> void:
	var wood := Color(0.4, 0.22, 0.1)
	block(wood.darkened(0.3), Vector3(0, 0.085, -0.003), Vector3(0.206, 0.162, 0.01), 0.002)
	picture(FAMILY, Rect2(), Vector3(0, 0.085, 0.0035), Vector2(0.176, 0.132), Vector3.ZERO)
	for side in [-1, 1]:
		block(wood, Vector3(0, 0.085 + side * 0.074, 0.004), Vector3(0.212, 0.018, 0.016), 0.004)
		block(wood, Vector3(side * 0.097, 0.085, 0.004), Vector3(0.018, 0.158, 0.016), 0.004)
	# Arkası: ayak ve tarih
	block(wood.darkened(0.15), Vector3(0, 0.06, -0.026), Vector3(0.03, 0.11, 0.006), 0.002, Vector3(0.35, 0, 0))
	words("Korvan, Mayıs 1984", Vector3(0, 0.132, -0.0085), 0.017, CREAM, Vector3(0, PI, 0), DKType.HAND)


func _home_train() -> void:
	_toy_train(Color(0.58, 0.13, 0.11), Color(0.58, 0.13, 0.11))
	words("Misha", Vector3(-0.012, 0.0125, 0.0293), 0.011, CREAM, Vector3.ZERO, DKType.HAND)


func _old_books() -> void:
	var spines := [Color(0.42, 0.14, 0.12), Color(0.2, 0.3, 0.28), Color(0.5, 0.4, 0.22)]
	for i in 3:
		var y := i * 0.026
		var turn := Vector3(0, [0.0, 0.18, -0.12][i], 0)
		block(CREAM, Vector3(0, y + 0.013, 0), Vector3(0.112, 0.02, 0.148), 0.001, turn, 0.0, 0.09)
		for edge in [0.0015, 0.0245]:
			block(spines[i], Vector3(0, y + edge, 0), Vector3(0.12, 0.003, 0.154), 0.0012, turn)
		block(spines[i].darkened(0.1), Vector3(0, y + 0.013, 0) + Basis.from_euler(turn) * Vector3(0, 0, 0.076), Vector3(0.12, 0.026, 0.004), 0.0016, turn)
		words(["YÖNETMELİK 1979", "SİNYALLER", "KIŞ MASALLARI"][i], Vector3(0, y + 0.013, 0) + Basis.from_euler(turn) * Vector3(0, 0, 0.0788), 0.0105, BRASS.lightened(0.2), turn)


func _novel() -> void:
	_book_shape(Color(0.16, 0.36, 0.5), Vector3(0.13, 0.034, 0.195), "BUZUN ALTINDAKİ\nIRMAK", Color(0.86, 0.76, 0.42))


func _postcard() -> void:
	block(Color(0.93, 0.9, 0.82), Vector3(0, 0.001, 0), Vector3(0.17, 0.002, 0.12), 0.001)
	block(Color(0.45, 0.72, 0.9), Vector3(0, 0.002, -0.018), Vector3(0.15, 0.002, 0.064), 0.0005)
	block(Color(0.14, 0.42, 0.62), Vector3(0, 0.002, 0.02), Vector3(0.15, 0.002, 0.02), 0.0005)
	block(Color(0.92, 0.78, 0.48), Vector3(0, 0.002, 0.04), Vector3(0.15, 0.002, 0.02), 0.0005)
	tube(Color(1.0, 0.86, 0.3), Vector3(-0.04, 0.0032, -0.03), 0.011, 0.001)
	words("GÜNEŞLİ SAHİL", Vector3(0.02, 0.0036, 0.041), 0.011, INK)


## Duvardan alınmış afiş ya da resim: dik durur.
static func picture_sheet(id: String, parent: Node3D) -> Node3D:
	return DKPoster.hang(parent, id, Vector3.ZERO, 0.0, 0.26 if id in DKPoster.PAINTINGS or id == "cocuk_cizimi" else 0.19, 1)
