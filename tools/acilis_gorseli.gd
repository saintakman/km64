extends SceneTree
## Açılış resimlerini oyunun içinden çeker: assets/title/tren.png (yazısız) ve acilis.png (motorun açılış resmi, yazılı).
## Çalıştırma: godot --resolution 640x360 --script res://tools/acilis_gorseli.gd, ardından godot --headless --import

const KM := 210.0              ## Taiga: arkada karlı çamlar
const FOLDER := "res://assets/title/"


func _initialize() -> void:
	_run()


func _run() -> void:
	var scene: Node3D = load("res://scenes/TrainTest.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	for node in scene.find_children("*", "CanvasLayer", true, false):
		if node.name == "Hud":
			node.visible = false
	scene._leave_station()
	scene.set_daylight(false)
	scene.jump_to(KM)
	scene.get_node("Snow").visible = false     # karı açılış ekranı kendisi yağdırır
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(3.1, -0.75, -15.6)
	camera.look_at(Vector3(1.0, 2.0, -8.0))
	camera.fov = 52
	camera.make_current()
	# Burnu gecenin içinden ayıran sıcak dolgu ve soğuk kenar ışığı
	_light(Vector3(1.6, 0.6, -13.5), Color(1.0, 0.8, 0.55), 1.7, 7.0)
	_light(Vector3(5.0, 3.0, -5.0), Color(0.6, 0.72, 1.0), 3.0, 14.0)
	_halo(Vector3(0, 2.46, -9.3), 4.6, Color(1.0, 0.86, 0.55, 0.62))
	for x in [-1.2, 1.2]:
		_halo(Vector3(x, 0.52, -9.3), 0.9, Color(1.0, 0.86, 0.55, 0.5))
	await _save("tren.png", 1)
	scene.queue_free()
	camera.queue_free()
	await process_frame
	var title: Control = load("res://scenes/Title.tscn").instantiate()
	title.get_node("Train").texture = ImageTexture.create_from_image(Image.load_from_file(FOLDER + "tren.png"))
	title.set_script(null)         # menü ve müzik olmadan, yalnızca resim ve ad
	root.add_child(title)
	for part in ["Version", "Snow"]:
		title.get_node(part).visible = false
	await _save("acilis.png", 2)
	quit()


func _light(at: Vector3, color: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.light_cull_mask = 1
	root.add_child(light)


func _halo(at: Vector3, size: float, color: Color) -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.12, 0.4, 1.0])
	gradient.colors = PackedColorArray([color, Color(color, color.a * 0.55), Color(color, color.a * 0.14), Color(color, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	texture.width = 256
	texture.height = 256
	var sprite := Sprite3D.new()
	sprite.texture = texture
	sprite.pixel_size = size / 256.0
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.position = at
	root.add_child(sprite)


func _save(file: String, scale: int) -> void:
	await create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	if scale > 1:
		image.resize(image.get_width() * scale, image.get_height() * scale, Image.INTERPOLATE_NEAREST)
	image.save_png(FOLDER + file)
