class_name DKFlag
extends RefCounted
## KBİC'in bayrağı ve arması. Resimler assets/state içindedir, tools/devlet/devlet.py çizer.
##   DKFlag.pole(root, Vector3(...), 6.0, 2.1)          # yerdeki direk, dalgalanan bayrak
##   DKFlag.fly(root, yer, genişlik, yön)                 # direksiz kumaş; yer, direğe bağlı üst köşe
##   DKFlag.plaque(root, yer, yön, genişlik, katman)      # duvardaki arma

const CLOTH := preload("res://assets/state/bayrak.png")
const ARMS := preload("res://assets/state/arma.png")
const RATIO := 0.633                   ## bayrağın boyu / eni
const FAR := 140.0

static var _cloth: ShaderMaterial
static var _arms: StandardMaterial3D


static func fly(root: Node3D, at: Vector3, width: float, yaw := 0.0, still := false) -> MeshInstance3D:
	if _cloth == null:
		_cloth = ShaderMaterial.new()
		_cloth.shader = preload("res://scripts/flag.gdshader")
		_cloth.set_shader_parameter("cloth", CLOTH)
	var sheet := PlaneMesh.new()
	sheet.orientation = PlaneMesh.FACE_Z
	sheet.size = Vector2(width, width * RATIO)
	sheet.subdivide_width = 14
	sheet.subdivide_depth = 1
	sheet.center_offset = Vector3(width * 0.5, -width * RATIO * 0.5, 0)
	var out := MeshInstance3D.new()
	out.name = "Flag"
	out.mesh = sheet
	out.material_override = _cloth if not still else _calm()
	out.position = at
	out.rotation.y = yaw
	out.visibility_range_end = FAR
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(out)
	return out


## İçeride asılı bayrak kıpırdamaz.
static func _calm() -> ShaderMaterial:
	var out := _cloth.duplicate() as ShaderMaterial
	out.set_shader_parameter("wind", 0.0)
	out.set_shader_parameter("swing", 0.05)
	return out


static func pole(root: Node3D, foot: Vector3, tall: float, width: float, yaw := 0.0) -> void:
	var box := DKGreybox.new(root)
	var metal := DKGreybox.paint(Color(0.42, 0.43, 0.44))
	box.box("flagpole", DKGreybox.paint(Color(0.4, 0.4, 0.4)), foot + Vector3(0, 0.14, 0), Vector3(0.5, 0.28, 0.5), false)
	box.box("flagpole", metal, foot + Vector3(0, tall * 0.5, 0), Vector3(0.08, tall, 0.08), false)
	box.box("flagpole", DKGreybox.paint(Color(0.72, 0.58, 0.26)), foot + Vector3(0, tall + 0.06, 0), Vector3(0.16, 0.16, 0.16), false, Vector3(PI * 0.25, 0, PI * 0.25))
	box.finish()
	fly(root, foot + Vector3(0, tall - 0.12, 0), width, yaw)


static func plaque(root: Node3D, at: Vector3, yaw: float, width: float, layers := 1) -> MeshInstance3D:
	if _arms == null:
		_arms = StandardMaterial3D.new()
		_arms.albedo_texture = ARMS
		_arms.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_arms.alpha_scissor_threshold = 0.45
		_arms.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_arms.roughness = 0.7
		_arms.emission_enabled = true
		_arms.emission_texture = ARMS
		_arms.emission_energy_multiplier = 0.08
	var out := MeshInstance3D.new()
	out.name = "Arms"
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * width
	out.mesh = quad
	out.material_override = _arms
	out.position = at
	out.rotation.y = yaw
	out.layers = layers
	out.visibility_range_end = 90.0
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(out)
	return out
