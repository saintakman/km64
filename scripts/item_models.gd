class_name DKItemModels
extends RefCounted
## Bavuldan çıkan ve kabinde incelenen eşyaların üç boyutlu modelleri. Hepsi gerçek ölçüsünde (metre), tabanı y = 0'da, önü +Z'dedir.
##   var item := DKItemModels.build("konserve", root)
## Yolcunun kendisini gösteren eşya (aile fotoğrafı) owner içindeki visuals sözlüğünden yüzünü alır.

const COVERS := ["kazak", "gomlek", "atki", "yelek"]          ## bavulda en üstte serilir, altındakileri örter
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
	if item.has_method("_back_" + id):
		item.call("_back_" + id)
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


## Eşyanın altına yazı: ters çevrilince okunur. y: alt yüz.
func under(text: String, at: Vector3, height: float, color: Color, font: Font = DKType.TYPED) -> void:
	words(text, at - Vector3(0, 0.0009, 0), height, color, Vector3(PI * 0.5, 0, 0), font)


## Eşyanın altındaki yazı satırları: okunmaz, uzaktan yazı gibi durur.
func scribble(from: Vector3, count: int, wide: float, step: float, color: Color) -> void:
	for i in count:
		var long := wide * (1.0 - 0.13 * ((i * 5 + 2) % 4))
		block(color, from + Vector3((long - wide) * 0.5, 0, -i * step), Vector3(long, 0.0006, 0.0014), 0.0002)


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


# --- Eşyaların altı ve arkası ---

func _back_kazak() -> void:
	block(CREAM, Vector3(0, 0.0008, -0.07), Vector3(0.034, 0.002, 0.02), 0.0008)
	under("ev örgüsü", Vector3(0, -0.0003, -0.07), 0.007, INK, DKType.HAND)
	for i in 6:
		block(Color(0.2, 0.17, 0.16), Vector3(-0.09 + i * 0.036, 0.0012, 0.108), Vector3(0.02, 0.002, 0.003), 0.0009)


func _back_gomlek() -> void:
	block(CREAM, Vector3(0, 0.0006, -0.07), Vector3(0.04, 0.0018, 0.016), 0.0007)
	under("NORTEK 41", Vector3(0, -0.0004, -0.07), 0.0072, NAVY)
	block(Color(0.55, 0.5, 0.42), Vector3(0, 0.0006, 0.03), Vector3(0.002, 0.0018, 0.15), 0.0007)


func _back_ayakkabi() -> void:
	for side in [-1, 1]:
		var x: float = side * 0.032
		block(Color(0.4, 0.28, 0.18), Vector3(x, 0.0008, 0.024), Vector3(0.036, 0.0024, 0.058), 0.001, Vector3(0, side * -0.12, 0))
		block(Color(0.12, 0.11, 0.11), Vector3(x, 0.0004, -0.04), Vector3(0.034, 0.004, 0.03), 0.0014, Vector3(0, side * -0.12, 0))
		under("27", Vector3(x, -0.0004, 0.024), 0.012, CREAM.darkened(0.2))


func _back_ekmek() -> void:
	block(Color(0.5, 0.48, 0.42), Vector3(0, 0.0004, 0), Vector3(0.05, 0.0014, 0.05), 0.0005, Vector3(0, PI * 0.25, 0))


func _back_konserve() -> void:
	words("İçindekiler: balık, tuz.\nBalık oranı bildirilmez.", Vector3(0, 0.043, -0.0378), 0.0042, INK, Vector3(0, PI, 0))
	ring(STEEL.darkened(0.2), Vector3(0, 0.0004, 0), 0.026, 0.0008)
	under("SKT 03.85", Vector3(0, 0.0012, 0), 0.0085, INK)


func _back_termos() -> void:
	block(Color(0.24, 0.38, 0.31), Vector3(0.012, 0.033, -0.0322), Vector3(0.07, 0.014, 0.0016), 0.0007)
	words("— — — —", Vector3(0.012, 0.033, -0.0334), 0.009, Color(0.5, 0.6, 0.52), Vector3(0, PI, 0))


func _back_sabun() -> void:
	under("ÇAMAŞIR VE\nVİCDAN İÇİN", Vector3(0, 0, 0), 0.0095, NAVY)


func _back_cay() -> void:
	block(CREAM, Vector3(0, 0.046, -0.0218), Vector3(0.054, 0.056, 0.002), 0.0009)
	words("Demleyiniz.\nİkinci demde\nşikâyet edilmez.", Vector3(0, 0.05, -0.0232), 0.0058, INK, Vector3(0, PI, 0))
	block(INK, Vector3(0, 0.029, -0.0231), Vector3(0.03, 0.006, 0.0006), 0.0002)
	under("GEBZER", Vector3(0, 0.001, 0), 0.0085, CREAM)


func _back_alet() -> void:
	for x in [-0.06, 0.06]:
		block(Color(0.24, 0.2, 0.14), Vector3(x, 0.0002, 0), Vector3(0.008, 0.0024, 0.1), 0.001)
	under("ATÖLYE 2", Vector3(0, 0.0002, 0), 0.014, Color(0.16, 0.13, 0.09))


func _back_vida() -> void:
	block(CREAM.darkened(0.1), Vector3(0, 0.0006, 0), Vector3(0.064, 0.0014, 0.032), 0.0005)
	under("M4 · M5 · M6", Vector3(0, -0.0001, 0), 0.0088, INK)


func _back_oyuncak() -> void:
	under("elle yapılmıştır", Vector3(0, 0.0118, 0), 0.0085, Color(0.24, 0.14, 0.07), DKType.HAND)


func _cover_back(size: Vector3, title: String, spine: String, mark: Color, wide := 0.06) -> void:
	under(title, Vector3(0.002, 0, -0.01), 0.0062, mark)
	block(mark, Vector3(0.002, 0.0, size.z * 0.36), Vector3(wide * 0.5, 0.0008, 0.0012), 0.0003)
	words(spine, Vector3(-size.x * 0.5 - 0.0012, size.y * 0.5, 0), 0.0078, mark, Vector3(0, -PI * 0.5, 0))


func _back_kitap() -> void:
	_cover_back(Vector3(0.098, 0.022, 0.138), "Fiyatı 2 R\nDevlet Basımevi", "HAT VE İNSAN", BRASS.lightened(0.15))


func _back_yasak_kitap() -> void:
	_cover_back(Vector3(0.098, 0.024, 0.138), "Arıcılar Birliği\nyayını, 3. baskı", "ARICILIK", CREAM)
	block(Color(0.5, 0.1, 0.1), Vector3(-0.034, 0.0004, -0.055), Vector3(0.022, 0.0012, 0.018), 0.0004, Vector3(0, 0.4, 0))


func _back_novel() -> void:
	_cover_back(Vector3(0.13, 0.034, 0.195), "“Irmak donar, altı akar.”\n\nFiyatı 6 R", "BUZUN ALTINDAKİ IRMAK", Color(0.86, 0.76, 0.42))


func _back_old_books() -> void:
	under("Kütüphaneden\ndüşülmüştür. 1980", Vector3(0, 0, 0), 0.0105, CREAM)


## Zarfın arkası: üçgen kapak, mum mühür.
func _back_mektup() -> void:
	for side in [-1, 1]:
		block(CREAM.darkened(0.25), Vector3(side * 0.0285, 0.0002, -0.019), Vector3(0.069, 0.0008, 0.0012), 0.0003, Vector3(0, side * 0.6, 0))
	tube(RED.darkened(0.15), Vector3(0, 0.0, 0.0), 0.0085, 0.0024, Vector3.ZERO, 0.0095)
	under("varınca oku", Vector3(0, 0.0002, 0.024), 0.0125, NAVY, DKType.HAND)


func _back_dosya() -> void:
	block(CREAM.darkened(0.06), Vector3(0, 0.0004, -0.045), Vector3(0.09, 0.0014, 0.05), 0.0004)
	under("Alan · Veren · Tarih", Vector3(0, -0.0002, -0.062), 0.0065, INK)
	scribble(Vector3(0, -0.0002, -0.034), 4, 0.07, 0.0085, NAVY)
	under("Bu evrakın aslı yoktur.", Vector3(0, 0.0004, 0.05), 0.0078, INK)


func _back_gazete() -> void:
	under("SPOR · HAVA · BULMACA", Vector3(0, 0.0004, 0.072), 0.0095, INK, DKType.NEWS_BOLD)
	block(INK, Vector3(0, 0.0004, 0.063), Vector3(0.122, 0.0008, 0.001), 0.0002)
	under("Kar: devam eder.", Vector3(-0.03, 0.0004, 0.048), 0.0085, INK, DKType.NEWS_BOLD)
	scribble(Vector3(-0.032, 0.0002, 0.036), 11, 0.056, 0.0078, Color(0.42, 0.41, 0.38))
	# Bulmaca: bir soru boş
	for row in 6:
		for column in 6:
			if (row * 5 + column * 3) % 7 < 2:
				block(INK, Vector3(0.018 + column * 0.0085, 0.0002, -0.01 - row * 0.0085), Vector3(0.0078, 0.0007, 0.0078), 0.0002)
	for i in 7:
		block(INK, Vector3(0.0137 + i * 0.0085, 0.0002, -0.0312), Vector3(0.0006, 0.0007, 0.051), 0.0001)
		block(INK, Vector3(0.0392, 0.0002, -0.0057 - i * 0.0085), Vector3(0.051, 0.0007, 0.0006), 0.0001)


func _back_fotograf() -> void:
	under("Foto Işık · Korvan", Vector3(0, 0, 0.036), 0.0072, Color(0.42, 0.36, 0.28))
	under("Kış geçince döneceğim.\nBeni bekleme.", Vector3(0, 0, -0.006), 0.0118, NAVY, DKType.HAND)


func _back_telsiz() -> void:
	block(Color(0.19, 0.22, 0.18), Vector3(0, 0.0008, 0.034), Vector3(0.05, 0.002, 0.064), 0.0009)
	for side in [-1, 1]:
		tube(STEEL.darkened(0.2), Vector3(side * 0.02, 0.0002, 0.06), 0.003, 0.0014, Vector3.ZERO, -1.0, 10)
	block(STEEL, Vector3(0, -0.003, -0.022), Vector3(0.016, 0.0018, 0.05), 0.0008, Vector3(0.05, 0, 0))
	block(STEEL, Vector3(0, -0.0005, -0.043), Vector3(0.016, 0.006, 0.008), 0.0012)
	under("PİL", Vector3(0, 0, 0.034), 0.0085, CREAM.darkened(0.3))


func _back_doviz() -> void:
	block(Color(0.68, 0.76, 0.63), Vector3(0, 0.0004, 0), Vector3(0.118, 0.0008, 0.044), 0.0002)
	under("50        50", Vector3(0, 0.0002, 0), 0.018, Color(0.2, 0.32, 0.24))
	block(CREAM, Vector3(0.002, 0.0003, 0), Vector3(0.02, 0.0018, 0.066), 0.0006)


func _back_muhur() -> void:
	under("Kırtasiye Dairesi\nmalıdır", Vector3(0, 0, 0), 0.0065, CREAM.darkened(0.2))


func _back_harita() -> void:
	for i in 4:
		block(Color(0.72, 0.7, 0.58), Vector3(-0.0525 + i * 0.035, 0.0042, 0), Vector3(0.034, 0.0008, 0.118), 0.0003, Vector3(0, 0, 0.17 if i % 2 == 0 else -0.17))
	under("K.D.İ. HAT HARİTASI\nHizmete özel", Vector3(0, 0.0014, 0.03), 0.0085, INK)
	under("buraya bakma", Vector3(0.01, 0.0014, -0.034), 0.0115, RED, DKType.HAND)


func _back_bildiri() -> void:
	under("Okuyan bir kişiye verir.\nBeşinci kişi saklar.", Vector3(0, 0.0005, -0.01), 0.0078, INK)
	scribble(Vector3(0, 0.0003, -0.04), 3, 0.07, 0.008, INK)


func _back_fisek() -> void:
	block(CREAM.darkened(0.1), Vector3(0, 0.02, -0.0283), Vector3(0.066, 0.022, 0.001), 0.0004)
	words("DEVLET FİŞEK\nFABRİKASI", Vector3(0, 0.02, -0.0292), 0.006, INK, Vector3(0, PI, 0), DKType.TYPED)
	under("P 64 · 82", Vector3(0, 0, 0), 0.011, INK)


func _back_ilac() -> void:
	ring(Color(0.32, 0.17, 0.07), Vector3(0, 0.0004, 0), 0.018, 0.001)
	under("30", Vector3(0, 0.0004, 0), 0.012, CREAM.darkened(0.2))


## Saatin arkası: iki kurma kolu, havalandırma delikleri.
func _back_clock() -> void:
	tube(BRASS.darkened(0.15), Vector3(0, 0.055, -0.0176), 0.039, 0.002, Vector3(PI * 0.5, 0, 0), -1.0, 30)
	for side in [-1, 1]:
		tube(STEEL, Vector3(side * 0.014, 0.048, -0.023), 0.0024, 0.012, Vector3(PI * 0.5, 0, 0), -1.0, 10)
		block(STEEL.lightened(0.1), Vector3(side * 0.014, 0.048, -0.029), Vector3(0.017, 0.008, 0.0022), 0.001, Vector3(0, 0, side * 0.5))
	for i in 5:
		tube(INK, Vector3((i - 2) * 0.0085, 0.074 - absf(i - 2.0) * 0.0028, -0.0187), 0.0017, 0.0012, Vector3(PI * 0.5, 0, 0), -1.0, 10)
	words("KUR ▸", Vector3(0, 0.033, -0.0192), 0.0062, INK, Vector3(0, PI, 0))


func _back_home_train() -> void:
	under("babasından", Vector3(0, 0.0118, 0), 0.0095, Color(0.24, 0.14, 0.07), DKType.HAND)


func _back_postcard() -> void:
	block(INK.lightened(0.3), Vector3(0.0, 0.0, 0), Vector3(0.0008, 0.0008, 0.1), 0.0002)
	block(Color(0.6, 0.2, 0.18), Vector3(0.066, 0.0, 0.042), Vector3(0.02, 0.001, 0.024), 0.0003)
	under("1 R", Vector3(0.066, 0, 0.042), 0.0085, CREAM)
	under("Burada kar yok.\nDeniz var.\nGelen olmadı daha.", Vector3(-0.042, 0, 0.008), 0.0105, NAVY, DKType.HAND)
	scribble(Vector3(0.044, 0.0, 0.004), 4, 0.06, 0.012, INK.lightened(0.3))


# --- Bavulun yeni eşyaları ---

func _atki() -> void:
	var wool: Color = [Color(0.5, 0.16, 0.15), Color(0.24, 0.34, 0.28), Color(0.3, 0.3, 0.42)][_pick(3, "atki")]
	for i in 3:
		block(wool.lightened(0.04 * i), Vector3(0.006 * (i - 1), 0.012 + i * 0.013, 0.004 * i), Vector3(0.24, 0.02, 0.17), 0.0095, Vector3(0, 0.03 * (i - 1), 0), 0.003, 0.12)
	for i in 4:
		block(CREAM.darkened(0.08), Vector3(-0.09 + i * 0.026, 0.0505, 0.008), Vector3(0.011, 0.0035, 0.166), 0.0016)
	# Püsküller iki ucunda
	for i in 13:
		tube(wool.darkened(0.1), Vector3(-0.1 + i * 0.0168, 0.006, 0.1 + 0.003 * (i % 3)), 0.0022, 0.034, Vector3(PI * 0.5, 0, 0.12 * ((i * 7) % 3 - 1)), 0.0012, 6)


func _yelek() -> void:
	var cloth: Color = [Color(0.27, 0.28, 0.3), Color(0.35, 0.27, 0.2), Color(0.2, 0.27, 0.32)][_pick(3, "yelek")]
	block(cloth, Vector3(0, 0.018, 0), Vector3(0.23, 0.034, 0.25), 0.015, Vector3.ZERO, 0.002, 0.08)
	for side in [-1, 1]:
		block(cloth.lightened(0.07), Vector3(side * 0.045, 0.0365, 0.03), Vector3(0.088, 0.005, 0.185), 0.002, Vector3(0, side * -0.05, 0), 0.0, 0.08)
		block(cloth.darkened(0.25), Vector3(side * 0.06, 0.0395, 0.05), Vector3(0.05, 0.002, 0.005), 0.0009)
		block(cloth.darkened(0.12), Vector3(side * 0.03, 0.0385, -0.085), Vector3(0.022, 0.004, 0.08), 0.0018, Vector3(0, side * 0.36, 0))
	for i in 4:
		tube(INK, Vector3(0.004, 0.0398, -0.03 + i * 0.038), 0.0048, 0.0024, Vector3.ZERO, -1.0, 14)
	tube(BRASS, Vector3(0.036, 0.0405, 0.036), 0.0009, 0.05, Vector3(0, 0, PI * 0.5 - 0.1), -1.0, 6)    # köstek


func _saat() -> void:
	tube(BRASS, Vector3(0, 0.007, 0), 0.0245, 0.011, Vector3.ZERO, 0.0255, 32)
	tube(CREAM.lightened(0.05), Vector3(0, 0.0128, 0), 0.0215, 0.001, Vector3.ZERO, -1.0, 32)
	for i in 12:
		var angle := TAU * i / 12.0
		block(INK, Vector3(sin(angle) * 0.0182, 0.0136, cos(angle) * 0.0182), Vector3(0.0011, 0.0005, 0.004 if i % 3 == 0 else 0.002), 0.0002, Vector3(0, angle, 0))
	for hand in [[0.6, 0.011], [2.4, 0.016]]:
		block(INK, Vector3(sin(hand[0]) * hand[1] * 0.5, 0.0141, cos(hand[0]) * hand[1] * 0.5), Vector3(0.0013, 0.0005, hand[1]), 0.0002, Vector3(0, hand[0], 0))
	tube(BRASS, Vector3(0, 0.007, -0.028), 0.0035, 0.007, Vector3(PI * 0.5, 0, 0), -1.0, 12)
	ring(BRASS, Vector3(0, 0.007, -0.035), 0.0055, 0.001)
	for i in 13:
		ring(BRASS.lightened(0.05), Vector3(0.005 + i * 0.0052, 0.004, -0.039 - sin(i * 0.5) * 0.012), 0.0032, 0.0008, Vector3(PI * 0.5 * (i % 2), 0.3, 0))


func _back_saat() -> void:
	under("Kırk yıl hizmet.\nHatıra.", Vector3(0, 0.0015, 0), 0.0055, INK, DKType.HAND)


func _tarak() -> void:
	block(Color(0.42, 0.22, 0.12), Vector3(0, 0.0035, -0.012), Vector3(0.13, 0.006, 0.012), 0.0026)
	for i in 30:
		block(Color(0.42, 0.22, 0.12), Vector3(-0.06 + i * 0.0041, 0.0035, 0.006), Vector3(0.0019 if i < 15 else 0.0013, 0.0042, 0.028), 0.0006)
	# Yanında yuvarlak cep aynası
	tube(RED.darkened(0.1), Vector3(0.02, 0.004, 0.056), 0.0305, 0.007, Vector3.ZERO, -1.0, 30)
	tube(Color(0.66, 0.74, 0.78), Vector3(0.02, 0.0079, 0.056), 0.027, 0.0008, Vector3.ZERO, -1.0, 30)


func _back_tarak() -> void:
	under("GÜZEL\nGÖRÜN", Vector3(0.02, 0.0004, 0.056), 0.0085, CREAM)


func _recel() -> void:
	tube(Color(0.42, 0.07, 0.09), Vector3(0, 0.034, 0), 0.0305, 0.062, Vector3.ZERO, -1.0, 28)
	tube(Color(0.72, 0.8, 0.8), Vector3(0, 0.0015, 0), 0.0315, 0.003, Vector3.ZERO, -1.0, 28)
	tube(Color(0.72, 0.8, 0.8), Vector3(0, 0.0685, 0), 0.0305, 0.008, Vector3.ZERO, 0.026, 28)
	# Ağzı bezle örtülü, iple bağlı
	tube(CREAM, Vector3(0, 0.0805, 0), 0.0295, 0.014, Vector3.ZERO, 0.0265, 28)
	for i in 6:
		block(Color(0.34, 0.46, 0.62), Vector3((i - 2.5) * 0.0088, 0.0878, 0), Vector3(0.0022, 0.0006, sqrt(maxf(0.0265 * 0.0265 - pow((i - 2.5) * 0.0088, 2.0), 0.0)) * 2.0), 0.0002)
	ring(WOOD, Vector3(0, 0.0765, 0), 0.0288, 0.0012)
	block(CREAM, Vector3(0, 0.035, 0.0302), Vector3(0.034, 0.024, 0.0014), 0.0006)
	words("vişne\n83", Vector3(0, 0.035, 0.0313), 0.0098, NAVY, Vector3.ZERO, DKType.HAND)


func _back_recel() -> void:
	under("Kavanozu geri getir.", Vector3(0, 0, 0), 0.0052, INK, DKType.HAND)


func _sise() -> void:
	var glass := Color(0.22, 0.34, 0.26)
	var lie := Vector3(0, 0, PI * 0.5)
	tube(glass, Vector3(0.022, 0.029, 0), 0.0285, 0.098, lie, -1.0, 28)
	tube(glass, Vector3(-0.038, 0.029, 0), 0.0285, 0.022, lie, 0.0115, 28)
	tube(glass, Vector3(-0.064, 0.029, 0), 0.0112, 0.032, lie, -1.0, 20)
	tube(RED, Vector3(-0.083, 0.029, 0), 0.0124, 0.014, lie, -1.0, 20)
	block(CREAM, Vector3(0.024, 0.0574, 0), Vector3(0.05, 0.0012, 0.026), 0.0004)
	words("KUZEY RUHU", Vector3(0.024, 0.0586, -0.005), 0.0075, RED)
	words("votka · %40 · 0,25 l", Vector3(0.024, 0.0586, 0.006), 0.0044, INK)


func _back_sise() -> void:
	block(CREAM.darkened(0.08), Vector3(0.024, 0.0006, 0), Vector3(0.05, 0.0012, 0.024), 0.0004)
	under("Görevdeyken içilmez.\nGörev bitmez.", Vector3(0.024, 0, 0), 0.0052, INK)


func _tabaka() -> void:
	block(STEEL.lightened(0.05), Vector3(0, 0.0045, 0), Vector3(0.082, 0.008, 0.1), 0.003)
	for i in 7:
		tube(Color(0.88, 0.86, 0.8), Vector3(-0.03 + i * 0.01, 0.0118, 0.006), 0.0042, 0.066, Vector3(PI * 0.5, 0, 0), -1.0, 10)
		tube(Color(0.82, 0.58, 0.2), Vector3(-0.03 + i * 0.01, 0.0118, -0.036), 0.0043, 0.018, Vector3(PI * 0.5, 0, 0), -1.0, 10)
	block(RED, Vector3(0, 0.0162, 0.0), Vector3(0.078, 0.0014, 0.007), 0.0006)
	# Açık kapak arkaya yatık
	block(STEEL, Vector3(0, 0.03, -0.064), Vector3(0.082, 0.006, 0.09), 0.0028, Vector3(1.15, 0, 0))


func _back_tabaka() -> void:
	under("N. için\n1961", Vector3(0, 0.0004, 0), 0.016, INK, DKType.HAND)
	for side in [-1, 1]:
		block(STEEL.darkened(0.2), Vector3(0, 0.0003, side * 0.036), Vector3(0.066, 0.0012, 0.0014), 0.0004)


func _armonika() -> void:
	block(WOOD, Vector3(0, 0.0115, 0), Vector3(0.112, 0.01, 0.028), 0.0016)
	for y in [0.0045, 0.0185]:
		block(STEEL.lightened(0.12), Vector3(0, y, 0), Vector3(0.106, 0.0075, 0.03), 0.0032)
	for i in 10:
		block(INK, Vector3(-0.045 + i * 0.01, 0.0115, 0.0142), Vector3(0.0062, 0.0062, 0.0014), 0.0005)
	words("TAYGA", Vector3(0, 0.0229, 0), 0.0115, INK)


func _back_armonika() -> void:
	under("do majör · 1958", Vector3(0, 0.0007, 0), 0.0085, INK)
	for i in 10:
		block(INK, Vector3(-0.045 + i * 0.01, 0.0115, -0.0142), Vector3(0.0052, 0.004, 0.0012), 0.0004)


func _satranc() -> void:
	block(WOOD.darkened(0.2), Vector3(0, 0.0075, 0), Vector3(0.132, 0.015, 0.132), 0.0025)
	for row in 8:
		for column in 8:
			block(CREAM.darkened(0.1) if (row + column) % 2 == 0 else Color(0.3, 0.18, 0.11), Vector3((column - 3.5) * 0.0148, 0.0154, (row - 3.5) * 0.0148), Vector3(0.0146, 0.0012, 0.0146), 0.0002)
	for spot in [[1, 6, 0, 0.016], [4, 7, 0, 0.026], [3, 5, 0, 0.014], [6, 6, 0, 0.014], [4, 0, 1, 0.026], [5, 2, 1, 0.014], [2, 3, 1, 0.014], [0, 0, 1, 0.018]]:
		var color := CREAM if spot[2] == 0 else INK
		var at := Vector3((spot[0] - 3.5) * 0.0148, 0.016, (spot[1] - 3.5) * 0.0148)
		tube(color, at + Vector3(0, spot[3] * 0.4, 0), 0.0052, spot[3] * 0.8, Vector3.ZERO, 0.0025, 14)
		ball(color, at + Vector3(0, spot[3] * 0.85, 0), Vector3.ONE * 0.0064)


func _back_satranc() -> void:
	under("Siyah oynar,\niki hamlede kaybeder.", Vector3(0, 0, 0), 0.0095, CREAM.darkened(0.2), DKType.HAND)


func _iskambil() -> void:
	for i in 7:
		block(CREAM.lightened(0.05), Vector3(0, 0.0012 + i * 0.0019, 0), Vector3(0.058, 0.0016, 0.086), 0.0006, Vector3(0, 0.03 * ((i * 3) % 5 - 2), 0))
	var top := 0.0136
	words("K\n♠", Vector3(-0.0215, top + 0.0006, -0.029), 0.0115, INK)
	block(INK, Vector3(0.004, top, 0), Vector3(0.028, 0.0008, 0.05), 0.0003)
	words("♠", Vector3(0.004, top + 0.0009, 0), 0.03, CREAM)
	block(CREAM.lightened(0.05), Vector3(0.056, 0.0014, 0.016), Vector3(0.058, 0.0016, 0.086), 0.0006, Vector3(0, -0.5, 0))
	words("7 ♥", Vector3(0.056, 0.0027, 0.016), 0.02, RED, Vector3(-PI * 0.5, -0.5, 0))


func _back_iskambil() -> void:
	for at in [[Vector3(0, 0.0003, 0), -0.06], [Vector3(0.056, 0.0004, 0.016), -0.5]]:
		block(RED.darkened(0.05), at[0], Vector3(0.05, 0.0008, 0.077), 0.0003, Vector3(0, at[1], 0))
		block(CREAM, at[0] - Vector3(0, 0.0002, 0), Vector3(0.026, 0.0008, 0.026), 0.0003, Vector3(0, at[1] + PI * 0.25, 0))


func _fener() -> void:
	var lie := Vector3(PI * 0.5, 0, 0)
	tube(IRON.lightened(0.1), Vector3(0, 0.021, 0.02), 0.0165, 0.1, lie, -1.0, 24)
	tube(IRON.lightened(0.2), Vector3(0, 0.021, -0.04), 0.0165, 0.02, lie, 0.0255, 24)
	tube(IRON.lightened(0.2), Vector3(0, 0.021, -0.058), 0.0258, 0.016, lie, -1.0, 24)
	tube(Color(0.86, 0.88, 0.8), Vector3(0, 0.021, -0.0665), 0.0225, 0.0012, lie, -1.0, 24)
	for i in 7:
		ring(IRON, Vector3(0, 0.021, 0.0 + i * 0.008), 0.0165, 0.001, lie)
	block(RED, Vector3(0, 0.0385, -0.012), Vector3(0.009, 0.005, 0.016), 0.002)
	ring(STEEL, Vector3(0, 0.021, 0.077), 0.007, 0.001, Vector3(0, 0, PI * 0.5))


func _tiras() -> void:
	block(Color(0.24, 0.17, 0.12), Vector3(0, 0.0025, 0), Vector3(0.14, 0.004, 0.096), 0.0018, Vector3.ZERO, 0.0006, 0.08)
	tube(STEEL, Vector3(-0.045, 0.0105, 0.012), 0.0048, 0.068, Vector3(PI * 0.5, 0, 0), -1.0, 16)
	block(STEEL.lightened(0.12), Vector3(-0.045, 0.0115, -0.026), Vector3(0.042, 0.005, 0.018), 0.0018)
	tube(CREAM, Vector3(0.004, 0.014, 0.02), 0.0108, 0.04, Vector3(PI * 0.5, 0, 0), 0.0085, 18)
	tube(Color(0.7, 0.62, 0.48), Vector3(0.004, 0.0145, -0.016), 0.0108, 0.034, Vector3(PI * 0.5, 0, 0), 0.0092, 18)
	tube(Color(0.52, 0.58, 0.58), Vector3(0.046, 0.011, 0.004), 0.0195, 0.016, Vector3.ZERO, -1.0, 24)
	tube(Color(0.86, 0.84, 0.76), Vector3(0.046, 0.0195, 0.004), 0.0175, 0.0014, Vector3.ZERO, -1.0, 24)


func _back_tiras() -> void:
	block(BRASS, Vector3(0, 0.0004, 0.034), Vector3(0.012, 0.0016, 0.012), 0.0006)
	under("sahra tipi", Vector3(0, 0.0004, 0), 0.0105, CREAM.darkened(0.25))


func _sucuk() -> void:
	var meat := Color(0.42, 0.15, 0.11)
	for i in 9:
		var angle := -0.35 + i * 0.48
		ball(meat.lightened(0.03 * (i % 2)), Vector3(cos(angle) * 0.042, 0.0155, sin(angle) * 0.042), Vector3(0.027, 0.027, 0.034), Vector3(0, -angle, 0))
	for angle in [-0.62, 3.76]:
		tube(CREAM, Vector3(cos(angle) * 0.043, 0.0155, sin(angle) * 0.043), 0.002, 0.018, Vector3(PI * 0.5, -angle, 0), -1.0, 8)
	block(Color(0.76, 0.7, 0.56), Vector3(0, 0.0012, 0), Vector3(0.125, 0.0022, 0.125), 0.0009, Vector3(0, 0.2, 0))


func _back_sucuk() -> void:
	under("Kasap Orlik\nat eti değildir", Vector3(0, 0.0002, 0), 0.0105, INK, DKType.HAND)


func _elma() -> void:
	for spot in [[Vector3(-0.036, 0.028, 0.014), Color(0.62, 0.16, 0.13)], [Vector3(0.032, 0.027, 0.02), Color(0.66, 0.5, 0.18)], [Vector3(0.0, 0.028, -0.036), Color(0.58, 0.2, 0.14)]]:
		var at: Vector3 = spot[0]
		ball(spot[1], at, Vector3(0.056, 0.051, 0.056))
		tube(Color(0.3, 0.2, 0.12), at + Vector3(0.001, 0.029, 0), 0.0012, 0.013, Vector3(0, 0, 0.25), -1.0, 6)
		block(Color(0.3, 0.42, 0.2), at + Vector3(0.0095, 0.031, 0), Vector3(0.018, 0.0012, 0.009), 0.0005, Vector3(0.2, 0.3, 0.2))
	block(Color(0.42, 0.26, 0.13), Vector3(0.052, 0.033, 0.035), Vector3(0.012, 0.01, 0.01), 0.0045)      # çürük


func _defter() -> void:
	var cover: Color = [Color(0.2, 0.28, 0.4), Color(0.42, 0.18, 0.16), Color(0.25, 0.35, 0.26)][_pick(3, "defter")]
	block(CREAM.lightened(0.06), Vector3(0.001, 0.0045, 0), Vector3(0.1, 0.006, 0.142), 0.0008, Vector3.ZERO, 0.0, 0.08)
	for y in [0.0008, 0.0084]:
		block(cover, Vector3(0, y, 0), Vector3(0.104, 0.0014, 0.146), 0.0006)
	block(CREAM, Vector3(0.004, 0.0094, -0.034), Vector3(0.062, 0.0008, 0.03), 0.0003)
	words("Yemek tarifleri", Vector3(0.004, 0.0103, -0.034), 0.0098, NAVY, Vector3(-PI * 0.5, 0, 0), DKType.HAND)
	tube(Color(0.76, 0.56, 0.2), Vector3(0.01, 0.0125, 0.03), 0.0034, 0.11, Vector3(PI * 0.5, 0.4, 0), -1.0, 6)


func _back_defter() -> void:
	under("Et yoksa: patates.\nPatates yoksa: su.\nSu yoksa: dilekçe.", Vector3(0, 0, 0), 0.0105, CREAM, DKType.HAND)


func _tohum() -> void:
	var kinds := [["HAVUÇ", Color(0.86, 0.44, 0.14)], ["PANCAR", Color(0.5, 0.12, 0.24)], ["AYÇİÇEĞİ", Color(0.88, 0.68, 0.16)]]
	for i in 3:
		var turn := Vector3(0, 0.34 * (i - 1), 0)
		var at := Vector3((i - 1) * 0.034, 0.0022 + i * 0.0032, absf(i - 1.0) * 0.008)
		block(CREAM, at, Vector3(0.056, 0.003, 0.082), 0.0012, turn)
		var spin := Basis.from_euler(turn)
		block(kinds[i][1], at + spin * Vector3(0, 0.0016, 0.01), Vector3(0.044, 0.0008, 0.044), 0.0003, turn)
		tube(kinds[i][1].lightened(0.25), at + spin * Vector3(0, 0.0022, 0.012), 0.0135, 0.0008, turn, -1.0, 18)
		words(kinds[i][0], at + spin * Vector3(0, 0.0026, -0.026), 0.0088, INK, Vector3(-PI * 0.5, turn.y, 0))


func _back_tohum() -> void:
	under("Don kalkınca ekiniz.", Vector3(-0.034, 0.0006, 0.008), 0.0042, INK)
	under("PANCAR\nkota içi", Vector3(0.002, 0.0036, 0), 0.0062, INK)


func _bebek() -> void:
	# Bez bebek: düğme gözlü, örgülü
	block(Color(0.62, 0.2, 0.2), Vector3(0, 0.015, 0.018), Vector3(0.05, 0.026, 0.062), 0.012, Vector3.ZERO, 0.001, 0.09)
	block(Color(0.72, 0.62, 0.38), Vector3(0, 0.013, 0.05), Vector3(0.066, 0.02, 0.02), 0.009, Vector3.ZERO, 0.001, 0.09)
	ball(Color(0.84, 0.72, 0.58), Vector3(0, 0.02, -0.032), Vector3.ONE * 0.042)
	for side in [-1, 1]:
		tube(INK, Vector3(side * 0.008, 0.0402, -0.034), 0.0028, 0.0014, Vector3(0, 0, -side * 0.35), -1.0, 12)
		block(Color(0.84, 0.72, 0.58), Vector3(side * 0.036, 0.013, 0.006), Vector3(0.04, 0.013, 0.013), 0.006, Vector3(0, side * 0.5, 0))
		block(Color(0.84, 0.72, 0.58), Vector3(side * 0.013, 0.012, 0.074), Vector3(0.014, 0.014, 0.036), 0.0065)
		for i in 3:
			ball(Color(0.48, 0.3, 0.14), Vector3(side * (0.022 + i * 0.002), 0.016, -0.026 + i * 0.011), Vector3.ONE * (0.0125 - i * 0.0014))
	block(Color(0.48, 0.3, 0.14), Vector3(0, 0.026, -0.05), Vector3(0.04, 0.03, 0.014), 0.0065)
	block(RED, Vector3(0, 0.0385, -0.0225), Vector3(0.01, 0.0018, 0.002), 0.0008)


func _back_bebek() -> void:
	block(CREAM, Vector3(0, 0.0025, 0.014), Vector3(0.024, 0.002, 0.018), 0.0008, Vector3(0, 0.2, 0))
	under("Lena'nın", Vector3(0, 0.0014, 0.014), 0.0064, NAVY, DKType.HAND)


func _madalya() -> void:
	block(Color(0.2, 0.13, 0.12), Vector3(0, 0.007, 0), Vector3(0.09, 0.014, 0.11), 0.0025)
	block(Color(0.36, 0.1, 0.13), Vector3(0, 0.0142, 0), Vector3(0.08, 0.0016, 0.1), 0.0007, Vector3.ZERO, 0.0, 0.1)
	for i in 5:
		block([RED, CREAM, RED, CREAM, RED][i], Vector3((i - 2) * 0.0056, 0.0162, -0.022), Vector3(0.0056, 0.0018, 0.032), 0.0004)
	for i in 5:
		block(BRASS, Vector3(0, 0.0172, 0.017), Vector3(0.0095, 0.003, 0.042), 0.0012, Vector3(0, TAU * i / 5.0, 0))
	tube(BRASS.lightened(0.12), Vector3(0, 0.0185, 0.017), 0.0105, 0.003, Vector3.ZERO, -1.0, 20)
	words("EMEK", Vector3(0, 0.0205, 0.017), 0.0055, INK)


func _back_madalya() -> void:
	under("Kuyu 4 kurtarma\nEkipten kalan: 1", Vector3(0, 0, 0), 0.0085, CREAM.darkened(0.15))


func _kemer() -> void:
	# Sarılmış deri kemer, pirinç tokası yıldızsız
	for i in 3:
		ring(Color(0.3, 0.18, 0.1).lightened(0.03 * i), Vector3(0, 0.014, 0), 0.022 + i * 0.0075, 0.0026)
		tube(Color(0.3, 0.18, 0.1), Vector3(0, 0.014, 0), 0.0246 + i * 0.0075, 0.001, Vector3.ZERO, -1.0, 28)
		for y in [0.006, 0.022]:
			ring(Color(0.33, 0.2, 0.11), Vector3(0, y, 0), 0.022 + i * 0.0075, 0.0026)
	block(BRASS, Vector3(0.044, 0.014, 0.0), Vector3(0.006, 0.03, 0.04), 0.002)
	block(BRASS.darkened(0.3), Vector3(0.0475, 0.014, 0.0), Vector3(0.002, 0.018, 0.026), 0.0009)


func _pasaport() -> void:
	# Süresi geçmiş gezi kâğıdı: kapağı arma, içi boş damga
	block(CREAM, Vector3(0.001, 0.0035, 0), Vector3(0.082, 0.0045, 0.114), 0.0008)
	for y in [0.0008, 0.0066]:
		block(Color(0.3, 0.12, 0.14), Vector3(0, y, 0), Vector3(0.086, 0.0014, 0.12), 0.0006)
	words("GEZİ\nKÂĞIDI", Vector3(0, 0.0081, -0.034), 0.0115, BRASS.lightened(0.15))
	ring(BRASS.lightened(0.1), Vector3(0, 0.0075, 0.014), 0.0155, 0.0008)
	block(BRASS.lightened(0.1), Vector3(0, 0.0076, 0.014), Vector3(0.022, 0.0006, 0.002), 0.0002, Vector3(0, 0.8, 0))
	block(BRASS.lightened(0.1), Vector3(0, 0.0076, 0.014), Vector3(0.022, 0.0006, 0.002), 0.0002, Vector3(0, -0.8, 0))


func _back_pasaport() -> void:
	under("SÜRESİ DOLMUŞTUR\n1979", Vector3(0, 0, 0), 0.0092, BRASS.lightened(0.15))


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


# --- Yoldan kalanlar: hatıra rafı ---

func _thermos() -> void:
	_termos()


func _whistle() -> void:
	tube(BRASS.lightened(0.06), Vector3(-0.012, 0.014, 0), 0.0135, 0.02, Vector3(PI * 0.5, 0, 0), -1.0, 24)
	block(BRASS.lightened(0.06), Vector3(0.02, 0.022, 0), Vector3(0.046, 0.011, 0.018), 0.003)
	block(INK, Vector3(0.004, 0.0282, 0), Vector3(0.009, 0.002, 0.013), 0.0004)
	ring(BRASS, Vector3(-0.031, 0.02, 0), 0.0065, 0.0012, Vector3(PI * 0.5, 0, 0))
	words("HAT 38", Vector3(-0.012, 0.014, 0.0104), 0.0052, INK)


## Göl resmi solmuş; arkasında yalnızca "Eve" yazar.
func _oldcard() -> void:
	block(Color(0.82, 0.76, 0.62), Vector3(0, 0.001, 0), Vector3(0.17, 0.002, 0.12), 0.001)
	block(Color(0.66, 0.69, 0.66), Vector3(0, 0.002, -0.026), Vector3(0.15, 0.002, 0.048), 0.0005)
	block(Color(0.5, 0.57, 0.55), Vector3(0, 0.002, 0.012), Vector3(0.15, 0.002, 0.03), 0.0005)
	block(Color(0.55, 0.52, 0.42), Vector3(0, 0.002, 0.037), Vector3(0.15, 0.002, 0.022), 0.0005)
	for i in 5:
		block(Color(0.4, 0.45, 0.38), Vector3(-0.05 + i * 0.024, 0.0032, -0.004), Vector3(0.012, 0.001, 0.014 + 0.004 * (i % 3)), 0.0004)


func _back_oldcard() -> void:
	under("Eve\n\nMart 1977", Vector3(0, 0, 0), 0.013, NAVY, DKType.HAND)


func _tape() -> void:
	block(Color(0.13, 0.13, 0.14), Vector3(0, 0.006, 0), Vector3(0.1, 0.012, 0.064), 0.002)
	block(CREAM.darkened(0.08), Vector3(0, 0.0122, -0.008), Vector3(0.084, 0.001, 0.036), 0.0006)
	for x in [-0.021, 0.021]:
		tube(Color(0.06, 0.06, 0.07), Vector3(x, 0.0131, -0.004), 0.0078, 0.001, Vector3.ZERO, -1.0, 18)
		ring(CREAM, Vector3(x, 0.0137, -0.004), 0.0045, 0.0008)
	words("KM 160 · ŞUBAT 1977", Vector3(0, 0.0131, -0.0195), 0.0066, INK, Vector3(-PI * 0.5, 0, 0), DKType.TYPED)


func _back_tape() -> void:
	under("DUMAN SARI", Vector3(0, 0, 0), 0.009, CREAM, DKType.HAND)


func _toy() -> void:
	_toy_train(Color(0.62, 0.46, 0.29), Color(0.56, 0.4, 0.24))
	words("761", Vector3(-0.012, 0.0125, 0.0293), 0.013, INK, Vector3.ZERO, DKType.HAND)


func _stamp() -> void:
	tube(WOOD, Vector3(0, 0.052, 0), 0.011, 0.056, Vector3.ZERO, 0.008, 20)
	ball(WOOD.lightened(0.08), Vector3(0, 0.086, 0), Vector3(0.032, 0.028, 0.032))
	block(WOOD.darkened(0.2), Vector3(0, 0.017, 0), Vector3(0.072, 0.016, 0.038), 0.003)
	block(Color(0.34, 0.13, 0.13), Vector3(0, 0.005, 0), Vector3(0.068, 0.008, 0.034), 0.0008)


func _back_stamp() -> void:
	under("1977 TAHLİYE\nSEVRAK ESKİ GAR", Vector3(0, 0, 0), 0.0068, Color(0.75, 0.4, 0.38))


## Yeşil damlı okul, önünde on altı çocuk.
func _photo() -> void:
	block(CREAM, Vector3(0, 0.001, 0), Vector3(0.17, 0.002, 0.124), 0.0008)
	block(Color(0.72, 0.68, 0.56), Vector3(0, 0.002, -0.028), Vector3(0.156, 0.001, 0.054), 0.0003)
	block(Color(0.56, 0.5, 0.38), Vector3(0, 0.002, 0.026), Vector3(0.156, 0.001, 0.056), 0.0003)
	block(Color(0.83, 0.78, 0.64), Vector3(0, 0.003, -0.006), Vector3(0.098, 0.001, 0.03), 0.0003)
	block(Color(0.3, 0.46, 0.33), Vector3(0, 0.0034, -0.027), Vector3(0.11, 0.001, 0.016), 0.0003)
	for i in 5:
		block(Color(0.34, 0.31, 0.26), Vector3(-0.036 + i * 0.018, 0.0038, -0.007), Vector3(0.008, 0.001, 0.012), 0.0002)
	for i in 16:
		var at := Vector3(-0.0525 + (i % 8) * 0.015, 0.004, 0.018 + (i / 8) * 0.017)
		block([Color(0.3, 0.28, 0.26), Color(0.42, 0.3, 0.27), Color(0.27, 0.32, 0.35)][i % 3], at + Vector3(0, 0, 0.006), Vector3(0.0085, 0.001, 0.011), 0.0003)
		tube(Color(0.8, 0.68, 0.55), at + Vector3(0, 0, -0.002), 0.0031, 0.001, Vector3.ZERO, -1.0, 10)


func _back_photo() -> void:
	under("Yelnitsa, 1976\nsoldan üçüncü", Vector3(0, 0, 0), 0.012, NAVY, DKType.HAND)


func _page() -> void:
	block(Color(0.83, 0.79, 0.66), Vector3(0, 0.0008, 0), Vector3(0.12, 0.0014, 0.165), 0.0005)
	for i in 8:
		block(Color(0.55, 0.58, 0.62), Vector3(0, 0.0017, -0.05 + i * 0.016), Vector3(0.104, 0.0002, 0.0006), 0.0001)
	words("Km 64\nözel sefer\n41 yolcu, 3 vagon", Vector3(-0.004, 0.002, -0.012), 0.0118, NAVY, Vector3(-PI * 0.5, 0, 0), DKType.HAND)


func _back_page() -> void:
	under("vagon ısıtması:\ntalep edilmedi", Vector3(0, 0, 0), 0.0108, NAVY, DKType.HAND)


func _lamp() -> void:
	tube(BRASS, Vector3(0, 0.022, 0), 0.034, 0.04, Vector3.ZERO, 0.026, 24)
	tube(BRASS.lightened(0.1), Vector3(0, 0.05, 0), 0.015, 0.016, Vector3.ZERO, -1.0, 20)
	tube(Color(0.86, 0.72, 0.5), Vector3(0, 0.094, 0), 0.02, 0.072, Vector3.ZERO, 0.013, 20)
	tube(BRASS, Vector3(0.022, 0.05, 0), 0.0045, 0.012, Vector3(0, 0, PI * 0.5), -1.0, 12)
	ring(BRASS, Vector3(-0.037, 0.03, 0), 0.0135, 0.0018, Vector3(PI * 0.5, 0, 0))


## Duvardan alınmış afiş ya da resim: dik durur.
static func picture_sheet(id: String, parent: Node3D) -> Node3D:
	var wide := 0.26 if id in DKPoster.PAINTINGS or id == "cocuk_cizimi" else 0.19
	var sheet := DKPoster.hang(parent, id, Vector3.ZERO, 0.0, wide, 1)
	var framed := id in DKPoster.PAINTINGS
	var size := DKPoster.size_of(id, wide) - (Vector2.ONE * 0.012 if framed else Vector2.ZERO)
	var tools := DKItemModels.new()
	tools.root = Node3D.new()
	sheet.add_child(tools.root)
	tools._box = DKGreybox.new(tools.root, 1)
	var paper := Color(0.62, 0.5, 0.34) if framed else CREAM.darkened(0.06)
	tools.block(paper, Vector3(0, 0, 0.0085), Vector3(size.x, size.y, 0.006), 0.0008, Vector3.ZERO, 0.0, 0.08)
	var turn := Vector3(0, PI, 0)
	if framed:
		# Tablonun arkası: germe çıtaları, askı ipi, demirbaş etiketi
		for side in [-1, 1]:
			tools.block(WOOD.darkened(0.2), Vector3(side * size.x * 0.44, 0, 0.003), Vector3(size.x * 0.07, size.y * 0.94, 0.008), 0.001)
			tools.block(WOOD.darkened(0.2), Vector3(0, side * size.y * 0.42, 0.003), Vector3(size.x * 0.9, size.x * 0.07, 0.008), 0.001)
			tools.tube(Color(0.75, 0.7, 0.58), Vector3(side * size.x * 0.21, size.y * 0.33, -0.0025), 0.001, size.x * 0.44, Vector3(0, 0, PI * 0.5 + side * 0.13), -1.0, 6)
		tools.block(CREAM, Vector3(0, -size.y * 0.1, 0.005), Vector3(0.07, 0.034, 0.001), 0.0004)
		tools.words("K.D.İ. DEMİRBAŞ\nNo. %d" % (100 + absi(hash(id)) % 900), Vector3(0, -size.y * 0.1, 0.0042), 0.008, INK, turn, DKType.TYPED)
	elif id == "cocuk_cizimi":
		tools.words("Babama. Treni ben çizdim.\nMisha, 6 yaşında", Vector3(0, 0.01, 0.0052), 0.014, NAVY, turn, DKType.HAND)
	else:
		for side in [-1, 1]:
			tools.block(Color(0.8, 0.74, 0.54), Vector3(side * size.x * 0.4, size.y * 0.44, 0.005), Vector3(0.026, 0.014, 0.001), 0.0004, Vector3(0, 0, side * 0.5))
		tools.words("DEVLET BASIMEVİ\n40.000 adet basılmıştır.\nSökmek suçtur.", Vector3(0, -size.y * 0.3, 0.0052), 0.0085, INK.lightened(0.2), turn, DKType.TYPED)
	tools._box.finish()
	return sheet
