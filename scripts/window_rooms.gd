class_name DKWindowRooms
extends RefCounted
## İçine girilmeyen katların pencereleri: camın arkasında resimden odalar (assets/odalar/odalar.jpg, tools/odalar.py üretir).
##   rooms.add(yer, genişlik, boy, ışık açık mı, tohum)   ...   rooms.finish(kök)
## Yakındaki pencereler tek ağdır; hepsi tek malzeme.

const CELL := 14.0
const ROOMS := 16

static var _material: ShaderMaterial

var _tools := {}


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://shaders/pencere.gdshader")
		_material.set_shader_parameter("rooms", preload("res://assets/odalar/odalar.jpg"))
	return _material


static func set_day(day: bool) -> void:
	material().set_shader_parameter("night", 0.0 if day else 1.0)


## spot: camın ortası; x sağ, y yukarı, z dışarı.
func add(spot: Transform3D, wide: float, tall: float, lit: bool, luck: int) -> void:
	var key := (spot.origin / CELL).round() * Vector3(1, 0, 1)
	if not _tools.has(key):
		_tools[key] = SurfaceTool.new()
		_tools[key].begin(Mesh.PRIMITIVE_TRIANGLES)
	var tool: SurfaceTool = _tools[key]
	var kind := posmod(luck, ROOMS)
	var seed_part := posmod(luck / 17, 251) / 251.0
	for corner in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		tool.set_color(Color(kind / 255.0, seed_part, 1.0 if lit else 0.0))
		tool.set_normal(spot.basis.z.normalized())
		tool.set_uv(corner)
		tool.add_vertex(spot * Vector3((corner.x - 0.5) * wide, (0.5 - corner.y) * tall, 0))


func finish(root: Node3D) -> void:
	for key in _tools:
		var panes := MeshInstance3D.new()
		panes.mesh = (_tools[key] as SurfaceTool).commit()
		panes.material_override = material()
		panes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(panes)
	_tools.clear()
