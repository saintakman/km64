class_name DKSkyDome
extends MeshInstance3D
## Gökyüzü kubbesi (shaders/gok.gdshader). Rengini DKDaylight verir; tek çizimdir, gölge ve ışık almaz.

const TONES := {
	"night": {"zenith": Color(0.034, 0.046, 0.078), "cloud": Color(0.11, 0.12, 0.15), "cover": 0.6},
	"day": {"zenith": Color(0.36, 0.4, 0.46), "cloud": Color(0.63, 0.645, 0.665), "cover": 0.62},
}

static var _paint: ShaderMaterial


func _init() -> void:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 24
	ball.rings = 12
	mesh = ball
	material_override = paint()
	custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ignore_occlusion_culling = true


static func paint() -> ShaderMaterial:
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://shaders/gok.gdshader")
	return _paint


## horizon: sisin rengi. Havanın gerisi gündüze ya da geceye göre seçilir.
static func tone(horizon: Color, day: bool) -> void:
	var look: Dictionary = TONES["day" if day else "night"]
	paint().set_shader_parameter("horizon", horizon)
	for part in look:
		paint().set_shader_parameter(part, look[part])
