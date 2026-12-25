extends SceneTree
## Modellerin vesikalık fotoğraflarını tek şeritte çeker (ekran kartı ister, --headless olmaz):
##   godot --script tools/yolcular/vesika.gd
## Sıra: DKFigureModel.MEN + DKFigureModel.WOMEN


func _initialize() -> void:
	_run()


func _run() -> void:
	var people := ["isci", "dede", "madenci", "memur", "balikci", "genc_kadin", "nine", "ogretmen", "koylu"]
	var strip := Image.create(64 * people.size(), 80, false, Image.FORMAT_RGB8)
	var view := SubViewport.new()
	view.size = Vector2i(256, 320)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color8(168, 166, 156)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.9, 0.9, 0.95)
	world.environment.ambient_light_energy = 0.55
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.5, 0.5, 0)
	sun.light_energy = 0.75
	view.add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 14.0
	view.add_child(camera)
	for i in people.size():
		var figure := DKFigure.create({"model": people[i]}, "sit")
		view.add_child(figure)
		figure.set_process(false)
		var model := DKFigureModel.named(people[i])
		camera.position = Vector3(0, (model.joints[2].y + 0.09) * model.height, 2.15)
		for frame in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var shot := view.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		shot.resize(64, 80, Image.INTERPOLATE_LANCZOS)
		strip.blit_rect(shot, Rect2i(0, 0, 64, 80), Vector2i(i * 64, 0))
		figure.queue_free()
	strip.save_png("res://assets/yolcular/vesika.png")
	quit()
