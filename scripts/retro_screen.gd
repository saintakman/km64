class_name DKRetroScreen
extends ColorRect
## Üç boyutlu görüntüyü iri piksele çizdirir, üstüne 15-bit renk ve Bayer deseni koyar. Yazılar ve menüler pencerenin kendi çözünürlüğünde kalır.

const LINES := 540                ## görüntünün en az satır sayısı

var block := 0


func _ready() -> void:
	get_viewport().size_changed.connect(_fit)
	_fit()


func _exit_tree() -> void:
	get_viewport().scaling_3d_scale = 1.0


func _fit() -> void:
	var height := DisplayServer.window_get_size().y
	block = maxi(1, floori(height / float(LINES)))
	var view := get_viewport()
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST if block > 1 else Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = 1.0 / block
	(material as ShaderMaterial).set_shader_parameter("block", float(block))
