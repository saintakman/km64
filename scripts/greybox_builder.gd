class_name DKGreybox
extends RefCounted
## Geçici kutu geometrisi: aynı bölüm ve malzemedeki kutuları tek mesh'te toplar, istenirse çarpışma ekler.
## Faz 1'de gerçek modeller gelince bu sınıfa gerek kalmaz.

static var _materials := {}

var layers := 1        ## görünürlük katmanı; iç ve dış ışıkları ayırmak için

var _root: Node3D
var _tools := {}
var _body: StaticBody3D


func _init(root: Node3D, visual_layers := 1) -> void:
	_root = root
	layers = visual_layers


## center ve size metre. section aynı mesh'te toplanacak kutuların adı (ışık sınırı için küçük tutulur).
func box(section: String, material: Material, center: Vector3, size: Vector3, solid := true, rotation := Vector3.ZERO) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	add_mesh(section, material, mesh, Transform3D(Basis.from_euler(rotation), center))
	if solid:
		if _body == null:
			_body = StaticBody3D.new()
			_root.add_child(_body)
		var shape := BoxShape3D.new()
		shape.size = size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.position = center
		collision.rotation = rotation
		_body.add_child(collision)


func add_mesh(section: String, material: Material, mesh: Mesh, at: Transform3D) -> void:
	var key := [section, material]
	if not _tools.has(key):
		_tools[key] = SurfaceTool.new()
	(_tools[key] as SurfaceTool).append_from(mesh, 0, at)


## Z ekseni boyunca duran duvar. openings: [z0, z1, y0, y1] listesi, z sırasıyla.
func wall_along_z(section: String, material: Material, x: float, thickness: float, z_range: Vector2, y_range: Vector2, openings: Array = []) -> void:
	for part in _wall_parts(z_range, y_range, openings):
		var rect: Rect2 = part
		box(section, material, Vector3(x, rect.get_center().y, rect.get_center().x), Vector3(thickness, rect.size.y, rect.size.x))


## X ekseni boyunca duran duvar. openings: [x0, x1, y0, y1].
func wall_along_x(section: String, material: Material, z: float, thickness: float, x_range: Vector2, y_range: Vector2, openings: Array = []) -> void:
	for part in _wall_parts(x_range, y_range, openings):
		var rect: Rect2 = part
		box(section, material, Vector3(rect.get_center().x, rect.get_center().y, z), Vector3(rect.size.x, rect.size.y, thickness))


func finish() -> void:
	for key in _tools:
		var instance := MeshInstance3D.new()
		instance.mesh = (_tools[key] as SurfaceTool).commit()
		instance.material_override = key[1]
		instance.layers = layers
		_root.add_child(instance)
	_tools.clear()


func _wall_parts(along: Vector2, y_range: Vector2, openings: Array) -> Array:
	var parts: Array = []
	var cursor := along.x
	for o in openings:
		var opening: Array = o
		_add_part(parts, cursor, opening[0], y_range.x, y_range.y)
		_add_part(parts, opening[0], opening[1], y_range.x, opening[2])
		_add_part(parts, opening[0], opening[1], opening[3], y_range.y)
		cursor = opening[1]
	_add_part(parts, cursor, along.y, y_range.x, y_range.y)
	return parts


func _add_part(parts: Array, a0: float, a1: float, y0: float, y1: float) -> void:
	if a1 - a0 > 0.001 and y1 - y0 > 0.001:
		parts.append(Rect2(a0, y0, a1 - a0, y1 - y0))


## Hafif lekeli, piksel dokulu düz renk. Aynı renk için aynı malzeme döner.
static func paint(color: Color, grain := 0.035, texel := 0.03) -> StandardMaterial3D:
	var key := "%s/%s/%s" % [color.to_html(), grain, texel]
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.albedo_texture = _grain_texture(grain)
		material.uv1_triplanar = true
		material.uv1_world_triplanar = false
		material.uv1_scale = Vector3.ONE / (texel * 32.0)
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		material.roughness = 1.0
		_materials[key] = material
	return _materials[key]


static func glow(color: Color) -> StandardMaterial3D:
	var key := "glow/" + color.to_html()
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = color
		if color.a < 1.0:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_materials[key] = material
	return _materials[key]


static func _grain_texture(amount: float) -> ImageTexture:
	var key := "grain/%s" % amount
	if not _materials.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = 64
		var image := Image.create(32, 32, false, Image.FORMAT_RGB8)
		for y in 32:
			for x in 32:
				var v := 1.0 - rng.randf() * amount * 2.0
				image.set_pixel(x, y, Color(v, v, v))
		_materials[key] = ImageTexture.create_from_image(image)
	return _materials[key]
