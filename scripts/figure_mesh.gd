class_name DKFigureMesh
extends RefCounted
## İnsanın ağı: beden halka halka örülür, dokusu assets/people/insanlar.png atlasından (tools/insanlar.py) gelir.
## Bir insan tek ağ ve tek malzemedir, iskeletle oynar. Dört ayrıntı düzeyi aynı halkalardan seyreltilir.

const PAINT := preload("res://assets/people/insanlar.png")
const ATLAS := Vector2(512, 672)
const HIP := 0.9
const WAIST := 1.0
const SHOULDER := 1.38
const ELBOW := 1.11
const KNEE := 0.49
const NECK := 1.5
const ARM_X := 0.226
const LEG_X := 0.095
enum { HIPS, CHEST, HEAD, ARM_L, FORE_L, ARM_R, FORE_R, LEG_L, SHIN_L, LEG_R, SHIN_R }

## Uzaklık sınırları (metre) ve o düzeydeki çevre bölünmesi
const RANGES: Array[Vector2] = [Vector2(0, 15), Vector2(15, 35), Vector2(35, 70), Vector2(70, 120)]
const SIDES: Array[int] = [12, 8, 6, 4]

## Atlastaki yüzler: ten, saç rengi
const HEADS := [
	[Color8(196, 152, 122), Color8(74, 50, 36)], [Color8(200, 148, 124), Color8(150, 146, 142)], [Color8(182, 138, 108), Color8(38, 32, 32)],
	[Color8(188, 148, 122), Color8(38, 32, 32)], [Color8(208, 164, 136), Color8(150, 116, 74)], [Color8(190, 142, 116), Color8(150, 146, 142)],
	[Color8(206, 162, 134), Color8(74, 50, 36)], [Color8(198, 152, 126), Color8(150, 146, 142)], [Color8(200, 154, 128), Color8(38, 32, 32)],
	[Color8(212, 170, 144), Color8(120, 66, 38)], [Color8(214, 172, 146), Color8(150, 116, 74)], [Color8(186, 140, 112), Color8(120, 66, 38)],
]
const MEN := [0, 1, 2, 3, 4, 5, 11]
const WOMEN := [6, 7, 8, 9]
const CHILD := 10
const COATS := ["quilt", "overcoat", "woman", "wool", "uniform", "leather", "padded", "tailored"]
const LONG_COATS := ["overcoat", "woman", "wool", "uniform", "tailored"]
const TILES := ["sleeve_wool", "sleeve_quilt", "sleeve_padded", "trousers", "fur", "knit", "hair", "scarf",
	"suitcase", "shoe", "hand", "plain", "book", "blanket"]
const DARK := Color(0.16, 0.15, 0.16)
const LEATHER := Color(0.4, 0.25, 0.16)

static var _material: ShaderMaterial

var _lod := 0
var _sides := 12
var _range := Vector2.ZERO
var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _uvs := PackedVector2Array()
var _ranges := PackedVector2Array()
var _colors := PackedColorArray()
var _bones := PackedInt32Array()
var _weights := PackedFloat32Array()
var _indices := PackedInt32Array()


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://shaders/figure.gdshader")
		_material.set_shader_parameter("atlas", PAINT)
	return _material


## Atlasta bir başın yeri (piksel); belge fotoğrafı da bunu kullanır.
static func head_region(head: int) -> Rect2:
	return Rect2(head % 4 * 128, head / 4 * 96, 128, 96)


## Bir ayrıntı düzeyinin yüzey dizileri. Hiçbir düğüme dokunmaz, iş parçacığında çağrılabilir.
static func build(look: Dictionary, mode: String, lod: int) -> Array:
	var maker := DKFigureMesh.new()
	maker._lod = lod
	maker._sides = SIDES[lod]
	maker._range = RANGES[lod]
	maker._person(look, mode)
	return maker._arrays()


## Yalnızca eldekiler ve örtü (kitap, battaniye); gövdesi hazır model olan insan için.
static func build_props(look: Dictionary, mode: String, lod: int) -> Array:
	var maker := DKFigureMesh.new()
	maker._lod = lod
	maker._sides = SIDES[lod]
	maker._range = RANGES[lod]
	maker._belongings(look, mode)
	return maker._arrays()


func _arrays() -> Array:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_TEX_UV2] = _ranges
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_BONES] = _bones
	arrays[Mesh.ARRAY_WEIGHTS] = _weights
	arrays[Mesh.ARRAY_INDEX] = _indices
	return arrays


# --- Beden ---

func _person(look: Dictionary, mode: String) -> void:
	var woman: bool = look.get("woman", false)
	var head: int = look.get("head", 0)
	var skin: Color = HEADS[head][0]
	var coat: Color = look.get("coat", Color("#64696C"))
	var style: String = look.get("style", "overcoat")
	var long := style in LONG_COATS
	var coat_map := _coat_rect(COATS.find(style))
	var wide := 0.86 if woman else float(look.get("build", 1.0))

	# Kaban. Halka: y, yarıçap x, yarıçap z, z kayması, en seyrek düzey
	var rings := [
		[1.5, 0.05, 0.052, 0.0, 1], [1.47, 0.095, 0.078, 0.0, 3], [1.45, 0.145, 0.09, 0.0, 1], [1.425, 0.205, 0.1, 0.0, 3], [1.385, 0.226, 0.112, 0.0, 1], [1.32, 0.218, 0.128, 0.004, 1],
		[1.25, 0.205, 0.135, 0.008, 2], [1.08, 0.186, 0.125, 0.004, 3], [0.95, 0.192, 0.13, 0.0, 1]]
	if woman:
		rings = [
			[1.5, 0.05, 0.052, 0.0, 1], [1.47, 0.09, 0.076, 0.0, 3], [1.45, 0.14, 0.09, 0.0, 1], [1.42, 0.2, 0.1, 0.0, 3], [1.38, 0.222, 0.114, 0.002, 1], [1.32, 0.212, 0.134, 0.012, 1],
			[1.25, 0.2, 0.15, 0.024, 2], [1.08, 0.172, 0.12, 0.0, 3], [0.95, 0.205, 0.142, 0.0, 1]]
	if long:
		rings.append_array([[0.85, 0.212, 0.15, 0.0, 2], [0.65, 0.226, 0.166, 0.0, 1], [0.42, 0.248, 0.185, 0.0, 3], [0.421, 0.02, 0.02, 0.0, 3]])
	else:
		rings.append_array([[0.8, 0.205, 0.145, 0.0, 3], [0.801, 0.02, 0.02, 0.0, 3]])
	_loft(rings, Vector3.ZERO, coat_map, coat, CHEST, {"scale_x": wide, "square": 0.82, "bottom": 0.42 if long else 0.8, "skirt": true})
	_loft([[1.6, 0.046, 0.05, 0.0, 2], [1.44, 0.056, 0.058, 0.0, 2]], Vector3.ZERO, _tile("hand"), skin.darkened(0.12), HEAD)

	if look.has("scarf"):
		_loft([[1.525, 0.06, 0.064, 0.004, 2], [1.505, 0.084, 0.088, 0.006, 2], [1.46, 0.102, 0.1, 0.006, 2], [1.43, 0.08, 0.08, 0.004, 1]],
			Vector3.ZERO, _tile("knit"), look["scarf"], CHEST)
		if _lod < 2:
			_box(Vector3(0.045, 1.33, 0.135), Vector3(0.07, 0.24, 0.02), "knit", look["scarf"], CHEST, Vector3(-0.06, 0, 0.08))
	elif _lod < 2:
		# Dik yaka
		_loft([[1.525, 0.074, 0.076, -0.004, 1], [1.48, 0.09, 0.086, 0.0, 1]], Vector3.ZERO, _tile("sleeve_wool"), coat.darkened(0.18), CHEST, {"open": 0.45})
	if look.has("belt") and _lod < 3:
		_loft([[1.04, 0.19, 0.13, 0.002, 2], [1.035, 0.198, 0.137, 0.002, 2], [0.985, 0.198, 0.137, 0.002, 2], [0.98, 0.18, 0.12, 0.002, 2]],
			Vector3.ZERO, _tile("plain"), look["belt"], HIPS, {"scale_x": wide, "square": 0.82})
		if _lod < 2:
			_box(Vector3(0, 1.01, 0.142), Vector3(0.05, 0.045, 0.012), "plain", Color(0.72, 0.58, 0.28), HIPS)
	if look.has("apron") and _lod < 3:
		_loft([[1.27, 0.12, 0.166, 0.018, 2], [1.0, 0.19, 0.155, 0.004, 2], [0.5, 0.24, 0.19, 0.004, 2]],
			Vector3.ZERO, _tile("plain"), look["apron"], CHEST, {"front": 0.95, "skirt": true, "bottom": 0.5})
	if look.get("rifle", false) and _lod < 3:
		_box(Vector3(0.1, 0.98, -0.18), Vector3(0.045, 0.5, 0.06), "plain", Color(0.38, 0.23, 0.12), CHEST, Vector3(0, 0, 0.1))
		_box(Vector3(0.05, 1.48, -0.18), Vector3(0.025, 0.56, 0.025), "plain", DARK, CHEST, Vector3(0, 0, 0.1))

	_head(look, head, woman)
	_limbs(look, mode, woman, skin, coat, style, wide)
	_belongings(look, mode)


func _limbs(look: Dictionary, mode: String, woman: bool, skin: Color, coat: Color, style: String, wide: float) -> void:
	var sleeve := _tile({"quilt": "sleeve_quilt", "padded": "sleeve_padded"}.get(style, "sleeve_wool"))
	var glove: Color = look.get("gloves", skin)
	var trousers: Color = look.get("trousers", Color(0.24, 0.23, 0.25))
	var shoes: Color = look.get("shoes", Color(0.3, 0.19, 0.13))
	var slim := 0.9 if woman else 1.0
	for side in [-1, 1]:
		var arm := ARM_L if side < 0 else ARM_R
		var x: float = side * ARM_X * lerpf(1.0, wide, 0.8)
		_loft([[1.41, 0.012, 0.02, 0.0, 1], [1.395, 0.04, 0.05, 0.0, 3], [1.33, 0.064, 0.074, 0.0, 1], [1.24, 0.062, 0.07, 0.0, 2],
			[1.11, 0.056, 0.063, 0.0, 3], [1.0, 0.052, 0.058, 0.0, 1], [0.875, 0.05, 0.056, 0.0, 3], [0.874, 0.02, 0.02, 0.0, 3]],
			Vector3(x, 0, 0), sleeve, coat.darkened(0.06), arm, {"scale_x": slim, "joint": ELBOW, "far": arm + 1})
		if mode != "lie":
			_loft([[0.885, 0.026, 0.032, 0.0, 2], [0.845, 0.026, 0.046, 0.004, 3], [0.79, 0.022, 0.046, 0.006, 1], [0.745, 0.016, 0.034, 0.008, 3], [0.735, 0.004, 0.01, 0.008, 1]],
				Vector3(x, 0, 0), _tile("hand"), glove, arm + 1, {"scale_x": slim})
		if _lod == 0 and mode != "lie":
			_loft([[0.85, 0.008, 0.01, 0.0, 0], [0.83, 0.014, 0.014, 0.006, 0], [0.79, 0.012, 0.012, 0.014, 0], [0.775, 0.003, 0.003, 0.014, 0]],
				Vector3(x, 0, 0.044), _tile("hand"), glove, arm + 1, {"sides": 6})
		if mode == "lie":
			continue
		var leg := LEG_L if side < 0 else LEG_R
		var at := Vector3(side * LEG_X, 0, 0)
		_loft([[0.93, 0.05, 0.06, 0.0, 1], [0.86, 0.088, 0.1, 0.0, 3], [0.68, 0.078, 0.088, 0.0, 1], [0.49, 0.062, 0.07, 0.0, 2], [0.3, 0.058, 0.066, -0.004, 1], [0.08, 0.056, 0.064, 0.0, 3]],
			at, _tile("trousers"), trousers, leg, {"scale_x": 0.82 if woman else 1.0, "joint": KNEE, "far": leg + 1})
		# Ayakkabı; kadınlarda ve askerde çizme koncu
		if (woman or look.get("boots", false)) and _lod < 3:
			_loft([[0.38, 0.062, 0.068, 0.0, 2], [0.2, 0.062, 0.07, -0.004, 1], [0.08, 0.05, 0.06, 0.0, 2]], at, _tile("shoe"), shoes, leg + 1, {"scale_x": 0.88 if woman else 1.0})
		_loft([[0.12, 0.046, 0.055, 0.0, 1], [0.075, 0.05, 0.1, 0.04, 3], [0.035, 0.055, 0.135, 0.055, 1], [0.0, 0.055, 0.138, 0.055, 3], [0.0, 0.01, 0.02, 0.05, 1]],
			at, _tile("shoe"), shoes, leg + 1, {"scale_x": slim, "square": 0.8})


# --- Baş ---

func _head(look: Dictionary, index: int, woman: bool) -> void:
	var k: float = float(look.get("head_half", 0.092)) / 0.092 * (1.0 if woman else 1.05)
	var map := head_region(index)
	var tint := Color(0.97, 0.96, 0.95)
	_loft([[0.262, 0.012, 0.014, 0.0, 3], [0.25, 0.046, 0.056, 0.0, 1], [0.222, 0.069, 0.083, 0.0, 2], [0.185, 0.079, 0.097, 0.002, 3], [0.152, 0.081, 0.099, 0.005, 1],
		[0.13, 0.079, 0.095, 0.006, 2], [0.1, 0.077, 0.094, 0.006, 1], [0.062, 0.069, 0.09, 0.008, 2], [0.034, 0.058, 0.082, 0.012, 1], [0.008, 0.042, 0.062, 0.022, 3], [-0.008, 0.02, 0.03, 0.02, 1]],
		Vector3(0, NECK, 0), map, tint, HEAD, {"scale_x": k, "top": 0.26, "bottom": -0.02})
	if _lod < 2:
		_nose(map, k, tint)
	if _lod == 0:
		var ear: Color = (HEADS[index][0] as Color).darkened(0.06)
		for side in [-1, 1]:
			_loft([[0.155, 0.004, 0.01, 0.0, 0], [0.14, 0.012, 0.02, -0.004, 0], [0.105, 0.009, 0.014, 0.0, 0], [0.09, 0.003, 0.005, 0.0, 0]],
				Vector3(side * 0.08 * k, NECK, 0.0), _tile("hand"), ear, HEAD, {"sides": 6})
		if look.get("glasses", false):
			for side in [-1, 1]:
				var x: float = side * 0.033 * k
				for part in [[Vector3(x, 0.153, 0.108), Vector3(0.046, 0.006, 0.006)], [Vector3(x, 0.115, 0.108), Vector3(0.042, 0.005, 0.006)],
						[Vector3(x - 0.023, 0.134, 0.108), Vector3(0.005, 0.038, 0.006)], [Vector3(x + 0.023, 0.134, 0.108), Vector3(0.005, 0.038, 0.006)],
						[Vector3(side * 0.079 * k, 0.142, 0.05), Vector3(0.004, 0.006, 0.12)]]:
					_box(part[0] + Vector3(0, NECK, 0), part[1], "plain", DARK, HEAD)
	_hat(str(look.get("hat", "")), look.get("hat_color", DARK), HEADS[index][1], k, look)


## Burun: yüz dokusuna oturan küçük piramit.
func _nose(map: Rect2, k: float, tint: Color) -> void:
	var front := 0.1
	var points := [Vector3(0, 0.138, front), Vector3(0.0, 0.092, front + 0.024), Vector3(-0.019 * k, 0.087, front - 0.006), Vector3(0.019 * k, 0.087, front - 0.006), Vector3(0, 0.078, front)]
	for face in [[0, 1, 2], [0, 3, 1], [2, 1, 4], [1, 3, 4]]:
		var a: Vector3 = points[face[0]]
		var normal := ((points[face[2]] as Vector3) - a).cross((points[face[1]] as Vector3) - a).normalized()
		for i in face:
			var p: Vector3 = points[i]
			_indices.append(_points.size())
			var angle := asin(clampf(p.x / 0.079 / k, -1, 1))
			_vertex(p + Vector3(0, NECK, 0), (normal + Vector3(0, 0, 1)).normalized(), _uv(map, 0.5 + angle / PI * 0.7, (0.26 - p.y) / 0.28), tint, HEAD, HEAD, 0.0)


func _hat(kind: String, color: Color, hair: Color, k: float, look: Dictionary) -> void:
	var at := Vector3(0, NECK, 0)
	var size := {"scale_x": k}
	match kind:
		"cap":
			_loft([[0.286, 0.01, 0.01, 0.0, 3], [0.28, 0.066, 0.075, 0.0, 1], [0.255, 0.1, 0.116, 0.012, 3], [0.228, 0.102, 0.122, 0.014, 1], [0.205, 0.086, 0.104, 0.004, 3]], at, _tile("sleeve_wool"), color, HEAD, size)
			_loft([[0.224, 0.05, 0.03, 0.0, 2], [0.216, 0.072, 0.05, 0.004, 2], [0.208, 0.07, 0.048, 0.006, 1]], at + Vector3(0, 0, 0.098), _tile("sleeve_wool"), color.darkened(0.2), HEAD, size)
		"ushanka":
			_loft([[0.3, 0.01, 0.01, 0.0, 3], [0.293, 0.07, 0.08, 0.0, 1], [0.262, 0.094, 0.108, 0.0, 3], [0.215, 0.096, 0.112, 0.0, 3]], at, _tile("sleeve_wool"), color.darkened(0.15), HEAD, size)
			_loft([[0.262, 0.09, 0.108, 0.002, 2], [0.252, 0.106, 0.124, 0.002, 2], [0.196, 0.106, 0.124, 0.002, 2], [0.186, 0.086, 0.102, 0.002, 1]], at, _tile("fur"), color, HEAD, size)
			if _lod < 3:
				_loft([[0.2, 0.09, 0.1, 0.0, 2], [0.13, 0.102, 0.11, 0.0, 1], [0.05, 0.096, 0.1, 0.002, 2], [0.035, 0.08, 0.085, 0.002, 1]], at, _tile("fur"), color, HEAD, {"scale_x": k, "open": 1.02})
		"fedora":
			_loft([[0.318, 0.01, 0.02, 0.0, 3], [0.316, 0.05, 0.066, 0.0, 1], [0.29, 0.08, 0.098, 0.0, 2], [0.215, 0.088, 0.106, 0.0, 3]], at, _tile("sleeve_wool"), color, HEAD, size)
			_loft([[0.24, 0.089, 0.107, 0.0, 1], [0.215, 0.091, 0.109, 0.0, 1]], at, _tile("plain"), color.darkened(0.5), HEAD, size)
			_loft([[0.218, 0.085, 0.1, 0.0, 2], [0.21, 0.135, 0.158, 0.0, 3], [0.204, 0.135, 0.158, 0.0, 1], [0.206, 0.085, 0.1, 0.0, 3]], at, _tile("sleeve_wool"), color, HEAD, size)
		"peaked":
			_loft([[0.285, 0.01, 0.01, 0.0, 3], [0.282, 0.1, 0.112, 0.0, 1], [0.27, 0.12, 0.136, 0.006, 3], [0.236, 0.092, 0.108, 0.0, 3]], at, _tile("sleeve_wool"), color, HEAD, size)
			_loft([[0.242, 0.09, 0.107, 0.0, 2], [0.236, 0.092, 0.11, 0.0, 2], [0.2, 0.09, 0.107, 0.0, 3]], at, _tile("plain"), DARK, HEAD, size)
			_loft([[0.214, 0.06, 0.02, 0.0, 2], [0.2, 0.076, 0.048, 0.008, 2], [0.194, 0.074, 0.046, 0.008, 1]], at + Vector3(0, 0, 0.1), _tile("shoe"), DARK, HEAD, size)
		"helmet":
			_loft([[0.326, 0.01, 0.01, 0.0, 3], [0.315, 0.056, 0.066, 0.0, 1], [0.282, 0.09, 0.106, 0.0, 2], [0.222, 0.104, 0.122, 0.0, 3], [0.21, 0.122, 0.148, 0.004, 1], [0.204, 0.09, 0.106, 0.0, 3]], at, _tile("plain"), color, HEAD, size)
			if _lod < 2:
				_box(at + Vector3(0, 0.255, 0.126), Vector3(0.05, 0.045, 0.03), "plain", Color(0.95, 0.9, 0.74), HEAD)
		"shawl":
			_loft([[0.284, 0.01, 0.01, -0.004, 3], [0.274, 0.058, 0.066, -0.004, 1], [0.25, 0.088, 0.1, -0.004, 2, 0.0], [0.218, 0.095, 0.112, -0.002, 3, 0.5], [0.15, 0.098, 0.114, -0.002, 2, 0.84], [0.07, 0.093, 0.108, 0.0, 1, 0.84],
				[0.015, 0.078, 0.094, 0.006, 2, 0.6], [-0.02, 0.066, 0.08, 0.012, 3, 0.0], [-0.075, 0.1, 0.1, 0.004, 3, 0.0], [-0.1, 0.12, 0.1, 0.0, 1, 0.0]], at, _tile("scarf"), color, HEAD, {"scale_x": k, "open": 0.0})
			if _lod < 2:
				_box(Vector3(0, 1.462, 0.098), Vector3(0.036, 0.034, 0.03), "scarf", color, HEAD)
				for side in [-1, 1]:
					_box(Vector3(side * 0.034, 1.4, 0.122), Vector3(0.04, 0.12, 0.016), "scarf", color, CHEST, Vector3(-0.2, 0, side * 0.42))
		"bob", "beret", "beanie":
			_loft([[0.272, 0.01, 0.01, -0.002, 3], [0.262, 0.054, 0.062, -0.004, 1], [0.236, 0.08, 0.094, -0.004, 2, 0.0], [0.205, 0.089, 0.106, -0.006, 3, 0.7], [0.13, 0.093, 0.11, -0.01, 2, 1.06], [0.05, 0.096, 0.108, -0.014, 3, 1.16], [0.03, 0.08, 0.09, -0.012, 1, 1.2]],
				at, _tile("hair"), hair.lightened(0.12), HEAD, {"scale_x": k, "open": 0.0})
			if kind == "beret":
				_loft([[0.294, 0.01, 0.01, -0.01, 3], [0.29, 0.07, 0.075, -0.012, 1], [0.268, 0.114, 0.122, -0.01, 3], [0.24, 0.11, 0.12, -0.004, 1], [0.21, 0.094, 0.11, 0.0, 3]], at + Vector3(0.012, 0, 0), _tile("fur"), color, HEAD, size)
			elif kind == "beanie":
				_loft([[0.306, 0.01, 0.01, 0.0, 3], [0.297, 0.048, 0.054, 0.0, 1], [0.268, 0.084, 0.098, 0.0, 2], [0.2, 0.098, 0.116, 0.0, 3], [0.18, 0.098, 0.116, 0.0, 1], [0.176, 0.082, 0.098, 0.0, 1]], at, _tile("knit"), color, HEAD, size)
	if look.has("badge") and _lod < 2:
		_box(at + Vector3(0, 0.226, 0.128 if kind == "ushanka" else 0.114), Vector3(0.026, 0.028, 0.012), "plain", look["badge"], HEAD, Vector3(0, 0, PI * 0.25))


# --- Taşınanlar ---

func _belongings(look: Dictionary, mode: String) -> void:
	var hand := Vector3(ARM_X * lerpf(1.0, float(look.get("build", 1.0)), 0.8), 0.78, 0.0)
	var seated := mode in ["sit", "read", "lie"]
	if look.has("bag") and not seated:
		var color: Color = look["bag"]
		_box(hand + Vector3(0.02, -0.21, 0.0), Vector3(0.13, 0.3, 0.44), "suitcase", color, FORE_R)
		if _lod < 2:
			_box(hand + Vector3(0.02, -0.03, 0.0), Vector3(0.024, 0.02, 0.13), "plain", color.darkened(0.45), FORE_R)
			for z in [-0.06, 0.06]:
				_box(hand + Vector3(0.02, -0.05, z), Vector3(0.024, 0.05, 0.016), "plain", color.darkened(0.45), FORE_R)
	elif look.get("board", false) and _lod < 3:
		_box(hand + Vector3(-0.03, 0.0, 0.1), Vector3(0.22, 0.32, 0.015), "book", Color(0.86, 0.82, 0.72), FORE_R, Vector3(0, 0.3, 0))
	elif look.get("broom", false) and _lod < 3:
		_box(hand + Vector3(-0.1, -0.1, 0.06), Vector3(0.03, 1.3, 0.03), "plain", Color(0.5, 0.36, 0.22), FORE_R, Vector3(-0.5, 0, 0))
		_box(hand + Vector3(-0.1, -0.72, 0.4), Vector3(0.24, 0.26, 0.09), "hair", Color(0.56, 0.42, 0.22), FORE_R, Vector3(-0.5, 0, 0))
	if mode == "read" and _lod < 3:
		_box(Vector3(0, 1.1, 0.42), Vector3(0.31, 0.21, 0.02), "book", Color.WHITE, CHEST, Vector3(-0.5, PI, 0))
		_box(Vector3(0, 1.093, 0.434), Vector3(0.33, 0.225, 0.014), "plain", look.get("book", Color(0.45, 0.16, 0.14)), CHEST, Vector3(-0.5, PI, 0))
	if mode == "lie":
		_loft([[1.2, 0.02, 0.02, 0.0, 3], [1.19, 0.3, 0.19, 0.0, 3], [0.9, 0.32, 0.22, 0.0, 1], [0.5, 0.33, 0.235, 0.0, 2], [0.1, 0.27, 0.185, 0.0, 1], [-0.08, 0.24, 0.16, 0.0, 3], [-0.08, 0.02, 0.02, 0.0, 3]],
			Vector3.ZERO, _tile("blanket"), look.get("blanket", Color(0.45, 0.25, 0.22)), HIPS, {"square": 0.7})


# --- Örgü ---

## Yukarıdan aşağı halkaları birleştirir. Halka: [y, rx, rz, z kayması, en seyrek düzey, (açıklık)].
## how: scale_x, square (1 elips, küçüldükçe köşeli), top/bottom (doku yüksekliği), joint + far (eklem ve altındaki kemik),
## skirt (bel altı bacaklarla oynar), open (önde bırakılan yarım açı), front (yalnızca önde kalan yarım açı), sides.
func _loft(rings: Array, at: Vector3, map: Rect2, color: Color, bone: int, how: Dictionary = {}) -> void:
	var kept: Array = []
	for ring in rings:
		if ring[4] >= _lod:
			kept.append(ring)
	if kept.size() < 2:
		return
	var sides: int = mini(int(how.get("sides", _sides)), _sides)
	var top: float = how.get("top", kept[0][0])
	var bottom: float = how.get("bottom", kept[-1][0])
	var scale_x: float = how.get("scale_x", 1.0)
	var square: float = how.get("square", 1.0)
	var joint: float = how.get("joint", -1.0)
	var far: int = how.get("far", bone)
	var skirt: bool = how.get("skirt", false)
	var opening := how.has("open")
	var columns := sides + 1 + (2 if opening else 0)
	var first := _points.size()
	for i in kept.size():
		var ring: Array = kept[i]
		var above: Array = kept[maxi(i - 1, 0)]
		var below: Array = kept[mini(i + 1, kept.size() - 1)]
		var fall: float = maxf(above[0] - below[0], 0.002)
		var slope := clampf((below[1] + below[2] - above[1] - above[2]) * 0.5 / fall, -6.0, 6.0)
		var open: float = ring[5] if ring.size() > 5 else float(how.get("open", 0.0))
		var y: float = ring[0]
		var v := clampf((top - y) / maxf(top - bottom, 0.001), 0.0, 1.0)
		for c in columns:
			var part := clampf((c - 1.0) / sides, 0.0, 1.0) if opening else float(c) / sides
			var a := lerpf(-PI, PI, part)
			var u := 0.5 + (a / PI * 0.7 if absf(a) <= PI * 0.5 else signf(a) * (0.35 + (absf(a) - PI * 0.5) / PI * 0.3))
			var pinch := 1.0
			if opening:
				a = lerpf(open, TAU - open, part)
				u = part
				pinch = 0.86 if (c == 0 or c == columns - 1) and open > 0.0 else 1.0
			elif how.has("front"):
				a = lerpf(-how["front"], how["front"], part)
				u = part
			var s := sin(a)
			var k := cos(a)
			if square != 1.0:
				s = signf(s) * pow(absf(s), square)
				k = signf(k) * pow(absf(k), square)
			var rx: float = ring[1] * scale_x * pinch
			var rz: float = ring[2] * pinch
			var p := at + Vector3(s * rx, y, k * rz + ring[3])
			var normal := Vector3(sin(a) * rz, 0, cos(a) * rx).normalized()
			normal = (normal + Vector3(0, slope, 0)).normalized()
			var other := far
			var weight := 0.0
			if joint > 0.0:
				weight = clampf((joint - y) / 0.09 + 0.5, 0.0, 1.0)
			elif skirt and y < WAIST + 0.1:
				# Bel altı kalçaya, etek yürürken bacaklara uyar
				var share := clampf((HIP + 0.02 - y) / 0.3, 0.0, 0.92)
				var lean := clampf(p.x / 0.12, -1.0, 1.0)
				_skirt_vertex(p, normal, _uv(map, u, v), color, share, lean)
				continue
			_vertex(p, normal, _uv(map, u, v), color, bone, other, weight)
	for i in kept.size() - 1:
		for c in columns - 1:
			var a := first + i * columns + c
			var b := a + columns
			_indices.append_array([a, a + 1, b + 1, a, b + 1, b])


func _box(center: Vector3, size: Vector3, tile: String, color: Color, bone: int, turn := Vector3.ZERO) -> void:
	var map := _tile(tile)
	var basis := Basis.from_euler(turn)
	for axis in 3:
		for side in [-1.0, 1.0]:
			var normal := Vector3.ZERO
			normal[axis] = side
			var right := Vector3.UP.cross(normal) if axis != 1 else Vector3.RIGHT
			var up := normal.cross(right)
			var first := _points.size()
			for corner in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				var p: Vector3 = (normal + right * corner.x + up * corner.y) * size * 0.5
				_vertex(center + basis * p, basis * normal, _uv(map, corner.x * 0.5 + 0.5, 0.5 - corner.y * 0.5), color, bone, bone, 0.0)
			_indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])


func _vertex(p: Vector3, normal: Vector3, uv: Vector2, color: Color, bone: int, other: int, weight: float) -> void:
	_points.append(p)
	_normals.append(normal)
	_uvs.append(uv)
	_ranges.append(_range)
	_colors.append(color)
	_bones.append_array([bone, other, 0, 0])
	_weights.append_array([1.0 - weight, weight, 0.0, 0.0])


func _skirt_vertex(p: Vector3, normal: Vector3, uv: Vector2, color: Color, share: float, lean: float) -> void:
	_vertex(p, normal, uv, color, HIPS, HIPS, 0.0)
	var at := _bones.size() - 4
	_bones[at + 1] = LEG_L
	_bones[at + 2] = LEG_R
	_weights[at] = 1.0 - share
	_weights[at + 1] = share * (0.5 - lean * 0.5)
	_weights[at + 2] = share * (0.5 + lean * 0.5)


static func _uv(map: Rect2, u: float, v: float) -> Vector2:
	# Yarım piksel içeride kalınca komşu parça sızmaz
	return (map.position + Vector2(0.5, 0.5) + Vector2(u, v) * (map.size - Vector2.ONE)) / ATLAS


static func _coat_rect(index: int) -> Rect2:
	return Rect2(index % 4 * 128, 288 + index / 4 * 128, 128, 128)


static func _tile(tile: String) -> Rect2:
	var index := TILES.find(tile)
	return Rect2(index % 8 * 64, 544 + index / 8 * 64, 64, 64)
