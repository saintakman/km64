class_name DKDeskDocument
extends Node3D
## Kapı masasındaki tek bir kâğıt. İki yüzü pikselle çizilir, zımba deliği kâğıdı gerçekten deler.
## Yerel düzlem XY'dir, ön yüz +Z'ye bakar. Piksel koordinatları her zaman ön yüzün sol üstünden sayılır.

const PIXEL_SIZE := 0.0005  ## metre / piksel
const MAX_HOLES := 8
const FACE_SHADER := preload("res://scripts/desk_document.gdshader")

## 761'in zımba izi: '#' delik, '+' ezilmiş kenar.
const PUNCH_SHAPE := [
	"..+++++++..",
	".+#######+.",
	"+#########+",
	"+###+++###+",
	"+###+.+###+",
	"+###+.+###+",
	"+###+.+###+",
	"+###+.+###+",
	".+##+.+##+.",
	"..++...++..",
]

## Belge başına boy ve kâğıt rengi. Boylar çift sayı olmalı: elde tutulurken piksele oturur.
const PAPERS := {
	"Y-7": {"size": Vector2i(156, 270), "paper": Color8(190, 203, 170), "title": "YOL FİŞİ"},
	"Y-9": {"size": Vector2i(156, 270), "paper": Color8(186, 187, 184), "title": "YOL FİŞİ"},
	"KARNE": {"size": Vector2i(256, 176), "paper": Color8(214, 196, 158), "title": "İKAMET KARNESİ"},
	"KART": {"size": Vector2i(232, 148), "paper": Color8(222, 214, 196), "title": "MUAFİYET KARTI"},
	"MAVI": {"size": Vector2i(200, 220), "paper": Color8(160, 186, 208), "title": "YABANCI GEÇİŞ İZNİ"},
	"KIRMIZI": {"size": Vector2i(256, 176), "paper": Color8(222, 206, 190), "title": "KAYIT CÜZDANI"},
	"SEVK": {"size": Vector2i(236, 220), "paper": Color8(218, 212, 192), "title": "GÖREV SEVK KÂĞIDI"},
	"BOLGE": {"size": Vector2i(200, 160), "paper": Color8(224, 192, 92), "title": "BÖLGE GİRİŞ İZNİ"},
}
## documents.json anahtarı -> yolcu sözlüğünde "form" yoksa kullanılacak form
const DEFAULT_FORMS := {
	"travel_slip": "Y-7", "residence_card": "KARNE", "ministry_pass": "KART",
	"foreign_permit": "MAVI", "duty_permit": "SEVK", "zone_permit": "BOLGE",
}

var doc_key: String = ""
var form: String = ""
var size_px := Vector2i(156, 270)
var holes: Array[Vector2i] = []

## Masadaki duruşu. Hedefi DKDoorDesk belirler, kâğıt oraya yumuşakça gider.
var flipped := false
var yaw := 0.0
var target := Transform3D.IDENTITY

var _materials: Array[ShaderMaterial] = []

static var _punch_texture: ImageTexture


func setup(key: String, passenger: Dictionary) -> void:
	doc_key = key
	var fields: Dictionary = passenger[key]
	form = str(fields.get("form", DEFAULT_FORMS.get(key, "")))
	var paper: Dictionary = PAPERS[form]
	size_px = paper["size"]
	name = key
	for back in [false, true]:
		_add_face(back, paper, fields, passenger.get("visuals", {}))


func _process(delta: float) -> void:
	var weight := 1.0 - exp(-16.0 * delta)
	var next := global_transform.interpolate_with(target, weight)
	# Sona gelince tam otur, yoksa yazılar piksel arasında kalır
	if next.origin.distance_to(target.origin) < 0.0002 and next.basis.get_rotation_quaternion().angle_to(target.basis.get_rotation_quaternion()) < 0.004:
		next = target
	global_transform = next


func snap_to_target() -> void:
	global_transform = target


## Işının kâğıda değdiği piksel. Değmiyorsa Vector2i(-1, -1).
func pixel_from_ray(origin: Vector3, direction: Vector3) -> Vector2i:
	var inverse := global_transform.affine_inverse()
	var from := inverse * origin
	var dir := inverse.basis * direction
	if is_zero_approx(dir.z) or -from.z / dir.z < 0.0:
		return Vector2i(-1, -1)
	var hit := from + dir * (-from.z / dir.z)
	var pixel := Vector2i(
		floori(hit.x / PIXEL_SIZE + size_px.x * 0.5),
		floori(size_px.y * 0.5 - hit.y / PIXEL_SIZE))
	return pixel if Rect2i(Vector2i.ZERO, size_px).has_point(pixel) else Vector2i(-1, -1)


func global_from_pixel(pixel: Vector2i) -> Vector3:
	return global_transform * Vector3(
		(pixel.x + 0.5 - size_px.x * 0.5) * PIXEL_SIZE,
		(size_px.y * 0.5 - pixel.y - 0.5) * PIXEL_SIZE, 0.0)


## Delik kâğıdın içine tam sığıyor mu?
func can_punch(pixel: Vector2i) -> bool:
	var shape := punch_shape_size()
	return holes.size() < MAX_HOLES \
		and Rect2i(Vector2i.ZERO, size_px).encloses(Rect2i(pixel - shape / 2, shape))


func punch(pixel: Vector2i) -> bool:
	if not can_punch(pixel):
		return false
	holes.append(pixel)
	var points := PackedVector2Array()
	for hole in holes:
		points.append(Vector2(hole))
	points.resize(MAX_HOLES)
	for material in _materials:
		material.set_shader_parameter("holes", points)
		material.set_shader_parameter("hole_count", holes.size())
	return true


func is_punched() -> bool:
	return not holes.is_empty()


## Zımbanın nereye basacağını gösteren hafif iz. Vector2i(-1, -1) gizler.
func set_punch_preview(pixel: Vector2i) -> void:
	for material in _materials:
		material.set_shader_parameter("preview", Vector2(pixel))


func set_brightness(value: float) -> void:
	for material in _materials:
		material.set_shader_parameter("brightness", value)


static func punch_shape_size() -> Vector2i:
	return Vector2i(PUNCH_SHAPE[0].length(), PUNCH_SHAPE.size())


static func _get_punch_texture() -> ImageTexture:
	if _punch_texture == null:
		var shape := punch_shape_size()
		var image := Image.create(shape.x, shape.y, false, Image.FORMAT_L8)
		for y in shape.y:
			for x in shape.x:
				image.set_pixel(x, y, {"#": Color.WHITE, "+": Color(0.5, 0.5, 0.5)}.get(PUNCH_SHAPE[y][x], Color.BLACK))
		_punch_texture = ImageTexture.create_from_image(image)
	return _punch_texture


func _add_face(back: bool, paper: Dictionary, fields: Dictionary, visuals: Dictionary) -> void:
	var viewport := SubViewport.new()
	viewport.size = size_px
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	var face := DKDocumentFace.new()
	face.size = size_px
	face.doc_key = doc_key
	face.form = form
	face.title = paper["title"]
	face.paper = paper["paper"]
	face.fields = fields
	face.visuals = visuals
	face.is_back = back
	viewport.add_child(face)
	add_child(viewport)

	var material := ShaderMaterial.new()
	material.shader = FACE_SHADER
	material.set_shader_parameter("face", viewport.get_texture())
	material.set_shader_parameter("punch_shape", _get_punch_texture())
	material.set_shader_parameter("size_px", Vector2(size_px))
	material.set_shader_parameter("is_back", back)
	_materials.append(material)

	var quad := QuadMesh.new()
	quad.size = Vector2(size_px) * PIXEL_SIZE
	var mesh := MeshInstance3D.new()
	mesh.mesh = quad
	mesh.material_override = material
	mesh.rotation.y = PI if back else 0.0
	add_child(mesh)
