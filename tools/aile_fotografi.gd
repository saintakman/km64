extends SceneTree
## Komodindeki aile fotoğrafını oyunun kendi insanlarıyla çeker (ekran kartı ister, --headless olmaz):
##   godot --script tools/aile_fotografi.gd
## Çıktı: assets/items/aile.png

const PEOPLE := [["ogrenci", Vector3(-0.21, 0, 0), 0.14], ["hemsire", Vector3(0.22, 0, 0.02), -0.2], ["cocuk", Vector3(0.02, 0, 0.3), 0.0]]


func _initialize() -> void:
	_run()


func _run() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(1024, 768)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.5, 0.5, 0.5)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.WHITE
	world.environment.ambient_light_energy = 0.6
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.6, 0.6, 0)
	sun.light_energy = 0.9
	view.add_child(sun)
	for person in PEOPLE:
		var figure := DKFigure.create({"model": person[0]}, "idle")
		view.add_child(figure)
		figure.position = person[1]
		figure.rotation.y = person[2]
		figure.set_process(false)
	var camera := Camera3D.new()
	camera.fov = 16.5
	camera.position = Vector3(0, 1.36, 3.4)
	view.add_child(camera)
	for frame in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	var shot := view.get_texture().get_image()
	shot.resize(512, 384, Image.INTERPOLATE_LANCZOS)
	shot.convert(Image.FORMAT_RGB8)
	# Solmuş baskı: kahverengi ton, kararmış köşeler, beyaz kenar
	for y in 384:
		for x in 512:
			var away := Vector2(x / 512.0 - 0.5, y / 384.0 - 0.5).length()
			var light := clampf(shot.get_pixel(x, y).get_luminance() * 1.25 + 0.06, 0.0, 1.0) * (1.1 - away * 0.75)
			var tone := Color(0.17, 0.11, 0.07).lerp(Color(0.95, 0.87, 0.72), light)
			var edge := mini(mini(x, y), mini(511 - x, 383 - y))
			shot.set_pixel(x, y, Color(0.91, 0.87, 0.77) if edge < 16 else tone)
	shot.save_png("res://assets/items/aile.png")
	quit()
