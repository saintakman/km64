class_name DKItemStage
extends SubViewport
## Eşyanın durduğu küçük, kendi ışığı olan sahne. Zemini saydamdır, oyunun görüntüsünün üstüne konur.
## Pencerenin gerçek çözünürlüğünde çizilir; yalnızca ekrandayken çalışır.

const LAYOUT := Vector2(640, 360)

var camera := Camera3D.new()
var picture := TextureRect.new()       ## sahnenin ekrandaki yeri


func _init(fov: float, shadows: bool) -> void:
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	size = LAYOUT * 2.0
	positional_shadow_atlas_size = 1024 if shadows else 0
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color(0, 0, 0, 0)
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color(0.5, 0.58, 0.74)
	sky.environment.ambient_light_energy = 0.42
	add_child(sky)
	camera.fov = fov
	camera.near = 0.02
	camera.far = 8.0
	add_child(camera)
	picture.texture = get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	picture.size = LAYOUT
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	camera.make_current()
	get_tree().root.size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var window := Vector2(get_tree().root.size)
	var scale_up := minf(window.x / LAYOUT.x, window.y / LAYOUT.y)
	size = Vector2i((LAYOUT * clampf(scale_up, 1.0, 3.0)).round())


## Ekran noktasından (640x360 düzeni) sahneye ışın: [başlangıç, yön].
func ray(at: Vector2) -> Array:
	var pixel := at * Vector2(size) / LAYOUT
	return [camera.project_ray_origin(pixel), camera.project_ray_normal(pixel)]


func lamp(at: Vector3, color: Color, energy: float, reach: float, shadow := false) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.shadow_enabled = shadow
	light.shadow_bias = 0.01
	light.shadow_blur = 1.6
	add_child(light)
	return light


## Yazı: kutusuz beyaz, koyu gölgeli.
static func words(parent: Node, rect: Rect2, font_size: int, color := Color.WHITE) -> Label:
	var out := Label.new()
	out.position = rect.position
	out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	out.add_theme_font_override("font", DKType.TEXT)
	out.add_theme_font_size_override("font_size", font_size)
	out.add_theme_color_override("font_color", color)
	out.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	out.add_theme_constant_override("shadow_offset_x", 0)
	out.add_theme_constant_override("shadow_offset_y", 1)
	out.add_theme_constant_override("shadow_outline_size", 3)
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(out)
	out.size = rect.size
	return out
