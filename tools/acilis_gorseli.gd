extends SceneTree
## Açılış resimlerini oyunun içinden çeker: assets/title/tren.png (yazısız) ve acilis.png (motorun açılış resmi, yazılı).
## Çalıştırma: godot --resolution 1280x720 --script res://tools/acilis_gorseli.gd, ardından godot --headless --import

const KM := 213.7              ## Taiga: tren çamların arasından açıkta görünür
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
	scene.set_daylight(true)
	scene.jump_to(KM)
	scene.get_node("Snow").visible = false     # karı açılış ekranı kendisi yağdırır
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(16.6, 3.2, -31.5)
	camera.look_at(Vector3(6, 2.6, -6))
	camera.fov = 40
	camera.make_current()
	await _save("tren.png")
	scene.queue_free()
	camera.queue_free()
	await process_frame
	var title: Control = load("res://scenes/Title.tscn").instantiate()
	title.get_node("Train").texture = ImageTexture.create_from_image(Image.load_from_file(FOLDER + "tren.png"))
	title.set_script(null)         # menü ve müzik olmadan, yalnızca resim ve ad
	root.add_child(title)
	for part in ["Version", "Snow"]:
		title.get_node(part).visible = false
	await _save("acilis.png")
	quit()


func _save(file: String) -> void:
	await create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	image.save_png(FOLDER + file)
