extends SceneTree
## Km 64 — 3B bavul, ele alınan eşya, soru ve ihbar, nişan halkası, incelenen eşya, yumuşak yürüyüş, izleyen adam, vurulan kapı.
## Çalıştırma: godot --headless --script res://tests/atmosphere_test.gd

var _failures := 0
var scene: Node3D


func _initialize() -> void:
	DKSaveSlots.folder = "user://deneme_atmosfer"
	_run()


func _run() -> void:
	root.size = Vector2i(640, 360)
	change_scene_to_file(DKTitleScreen.GAME)
	await scene_changed
	await process_frame
	scene = current_scene
	scene.begin_new_game()
	scene.tutorial.stop()
	await _frames(5)
	await _check_ring()
	await _check_inspect()
	await _check_walk()
	await _check_watcher()
	_check_closed_bags()
	await _check_bag()
	await _check_report()
	await _check_riders()
	await _check_knock()
	print("\n%s" % ("TÜM TESTLER GEÇTİ" if _failures == 0 else "%d TEST BAŞARISIZ" % _failures))
	quit(_failures)


## Oyuncuyu bir noktaya bakar hâlde koyar.
func _look_from(at: Vector3, to: Vector3, off := Vector2.ZERO) -> void:
	var player: DKPlayerController = scene.player
	player.position = at
	player.settle()
	player.velocity = Vector3.ZERO
	var way := to - (at + Vector3(0, DKPlayerController.EYE_HEIGHT, 0))
	player.rotation.y = atan2(-way.x, -way.z) + off.x
	player.camera.rotation.x = atan2(way.y, Vector2(way.x, way.z).length()) + off.y
	await _frames(6)


func _check_ring() -> void:
	var photo: Node3D = scene.car.home.get_node("Look_family_photo")
	var spot := Vector3(-0.72, 0.02, -4.55)
	await _look_from(spot, photo.global_position)
	_check(scene.player.target == photo, "aile fotoğrafına bakılıyor")
	await create_timer(0.6).timeout
	_check(scene.ring.is_open() and scene.ring.title == "Aile fotoğrafı" and scene.ring.action == "incele", "nişanın çevresinde halka ve yanında ad: %s / %s" % [scene.ring.title, scene.ring.action])
	await _look_from(spot, photo.global_position, Vector2(1.4, 0.9))
	await create_timer(0.5).timeout
	_check(scene.player.target == null and scene.ring._grown == 0.0, "eşyadan uzaklaşınca halka siliniyor")
	# Nişan kutunun biraz dışındayken de bulunur
	var picture: Node3D = scene.car.home.get_node("Look_cocuk_cizimi")
	var from := Vector3(-0.85, 0.02, -4.6)
	var near := 0
	for degrees in range(0, 24):
		await _look_from(from, picture.global_position, Vector2(deg_to_rad(degrees), 0))
		if scene.player.target == picture:
			near = degrees
	var direct := rad_to_deg(atan2(0.12, 0.72))
	_check(near > direct * 0.7 and near < direct + 9.0, "nişan resmin çok yakınındayken de buluyor (%d derece)" % near)


func _check_inspect() -> void:
	var view: DKInspectView = scene.hand
	var photo: Node3D = scene.car.home.get_node("Look_family_photo")
	await _look_from(Vector3(-0.72, 0.02, -4.55), photo.global_position)
	scene.player.use(1)
	await _frames(3)
	_check(scene.view == scene.View.INSPECT and view.is_open() and view.visible, "fotoğraf ele alındı")
	_check(view._name.text == "Aile fotoğrafı" and view._name.position.x > 400.0 and view._line.text != "", "adı ve cümlesi sağda: %s" % view._line.text)
	await create_timer(0.6).timeout
	_check((view._blur.material as ShaderMaterial).get_shader_parameter("amount") == 1.0, "arka plan flu")
	var before := view.hand.basis
	_drag(Vector2(280, 180), Vector2(80, 20))
	await _frames(3)
	_check(not view.hand.basis.is_equal_approx(before) and view.is_open(), "sürükleyince dönüyor, bırakınca elde kalıyor")
	await _key(KEY_ESCAPE)
	_check(scene.view == scene.View.WALK and not scene.menu.visible, "Esc yerine koyuyor, menüyü açmıyor")
	await create_timer(0.5).timeout
	_check(not view.visible and view.hand.get_child_count() == 0, "görünüm kapandı")
	# Duvardaki ve raftaki her şeyin adı ve cümlesi var
	var looks: Array = scene.car.find_children("Look_*", "", true, false)
	_check(looks.size() > 20, "incelenebilen %d şey" % looks.size())
	var words: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/inspectables.json"))
	for group in ["home", "pictures"]:
		for id in words[group]:
			var model := DKItemModels.picture_sheet(id, scene) if group == "pictures" else DKItemModels.build(id, scene)
			if words[group][id].size() < 2 or not DKItemModels.bounds(model).has_volume():
				_check(false, "eksik: %s" % id)
			model.free()


func _check_walk() -> void:
	var player: DKPlayerController = scene.player
	player.position = Vector3(0.95, 0.02, -3.0)
	player.settle()
	player.rotation.y = 0.0
	player.camera.rotation.x = 0.0
	await _frames(20)
	_hold_key(KEY_S, true)
	var speeds: Array[float] = []
	for i in 40:
		await physics_frame
		speeds.append(Vector2(player.velocity.x, player.velocity.z).length())
	_hold_key(KEY_S, false)
	var stop: Array[float] = []
	for i in 45:
		await physics_frame
		stop.append(Vector2(player.velocity.x, player.velocity.z).length())
	var climb := 0.0
	for i in range(1, speeds.size()):
		climb = maxf(climb, speeds[i] - speeds[i - 1])
	_check(speeds[2] < 0.5 and speeds[20] > 1.4 and speeds[39] > 1.8 and climb < 0.25, "yürüyüş yavaş başlayıp hızlanıyor (%.2f, %.2f, %.2f m/s)" % [speeds[2], speeds[20], speeds[39]])
	_check(stop[3] > 0.6 and stop[44] == 0.0, "dururken kayarak yavaşlıyor, sonunda tam duruyor")
	player.look(Vector2(200, 0))
	var yaw := player.rotation.y
	await process_frame
	_check(absf(angle_difference(yaw, player.rotation.y)) < 200 * DKPlayerController.LOOK_SPEED, "bakış fareye akarak yetişiyor")
	player.motion = 0.0
	await _frames(30)
	_check(absf(player.camera.position.x) < 0.001 and absf(player.camera.rotation.z) < 0.001, "kamera sallanması ayardan kapanıyor")
	player.motion = 1.0


func _check_watcher() -> void:
	scene.car._use_door(1)
	await create_timer(0.6).timeout
	var watcher: DKFigure = scene.atmosphere.watcher
	_check(watcher != null, "peronda biri bekliyor")
	scene.player.position = Vector3(5.2, DKStationBuilder.PLATFORM + 0.02, watcher.position.z - 9.0)
	scene.player.settle()
	await create_timer(0.8).timeout
	var way: Vector3 = scene.player.global_position - watcher.global_position
	_check(absf(angle_difference(watcher.rotation.y, atan2(way.x, way.z))) < 0.3, "sana bakıyor")
	scene.player.position.z = watcher.position.z - 5.0
	scene.player.settle()
	await create_timer(1.5).timeout
	_check(scene.atmosphere.watcher == null and watcher.is_walking(), "yaklaşınca gidiyor")
	scene.player.position = scene.INSIDE_SPOT
	scene.player.settle()
	await _frames(3)


## Yasak eşya taşıyan yolcuyu kapıya getirir.
func _call_carrier() -> Dictionary:
	var boarding: DKBoarding = scene.boarding
	var carriers := boarding.waiting.filter(func(e: Dictionary) -> bool: return boarding.inspection.contraband_of(e["passenger"]) != "")
	_check(boarding.waiting.size() == 5 and carriers.size() == 1 and boarding.waiting.find(carriers[0]) >= 1, "ilk gün sırada tam bir kişi yasak eşya taşıyor")
	boarding.waiting.erase(carriers[0])
	boarding.waiting.push_front(carriers[0])
	scene.open_desk()
	await _until(func() -> bool: return scene.desk.has_documents())
	return carriers[0]["passenger"]


## Kapak kapalıyken ve aralanırken hiçbir eşyanın hiçbir noktası bavuldan dışarı çıkmaz.
func _check_closed_bags() -> void:
	var bag: DKBagView = scene.bag
	var config: Dictionary = bag._config
	var goods: Array = config["items"].keys().filter(func(id: String) -> bool: return not DKItemModels.COVERS.has(id))
	var worst := -1.0
	var where := ""
	var turn := 0
	for kind in DKBagModel.KINDS:
		for round in 4:
			var items: Array = DKItemModels.COVERS.slice(turn % 3, turn % 3 + 2)
			for i in 5:
				items.append(goods[(turn * 5 + i) % goods.size()])
			turn += 1
			bag.passenger = {"id": "deneme%d" % turn, "bag": {"kind": kind, "items": items, "aside": [items[0]]}}
			bag.things.clear()
			bag.bag = DKBagModel.create(kind, "deneme")
			scene.add_child(bag.bag)
			bag._pack(bag.passenger["bag"])
			for amount in [0.0, 0.08, 0.2, 0.35]:
				bag.bag.open_amount = amount
				for thing in bag.things:
					var out := _sticks_out(bag.bag, thing["node"])
					if out > worst:
						worst = out
						where = "%s, %s, açıklık %.2f" % [kind, thing["id"], amount]
			bag.bag.free()
	bag.bag = null
	bag.things.clear()
	_check(worst < 0.001, "kapalı ve aralık bavuldan eşya taşmıyor (%.1f mm: %s)" % [worst * 1000.0, where])


## Eşyanın bavulun dış yüzünden en çok ne kadar çıktığı, metre; içerideyse eksi.
func _sticks_out(model: DKBagModel, item: Node3D) -> float:
	var half := DKBagModel.INSIDE * 0.5 + Vector2.ONE * DKBagModel.WALL
	var out := -1.0
	for mesh in item.find_children("*", "MeshInstance3D", true, false):
		var at: Transform3D = model.global_transform.affine_inverse() * mesh.global_transform
		for point in mesh.mesh.get_faces():
			var inside: Vector3 = at * point
			out = maxf(out, maxf(absf(inside.x) - half.x, absf(inside.z) - half.y))
			if model.shape == "bundle":
				out = maxf(out, inside.y - DKBagModel.BUNDLE_ROOM - 0.004)
			else:
				var roof := DKBagModel.LID if model.shape == "case" else 0.0
				out = maxf(out, (model._lid.transform.affine_inverse() * inside).y - roof)
	return out


func _check_bag() -> void:
	var passenger: Dictionary = await _call_carrier()
	var bag: DKBagView = scene.bag
	var item: String = scene.boarding.inspection.contraband_of(passenger)
	_check(scene.questions.questions.size() == 6, "yasak eşya bulunmadan ihbar seçeneği yok")
	scene.ask("open_bag")
	_check(bag.is_open() and not scene.desk.active, "bavul açılıyor, masa bekliyor")
	await create_timer(1.8).timeout
	_check(bag.is_searchable() and bag.things.size() == passenger["bag"]["items"].size(), "bavulda %d parça gerçek eşya" % bag.things.size())
	var cover := -1
	var banned := -1
	for i in bag.things.size():
		if bag.things[i]["cover"] and cover < 0:
			cover = i
		if bag.things[i]["id"] == item:
			banned = i
	_check(cover >= 0, "üstte giysi var")
	var aside_from: Vector3 = bag.things[cover]["node"].position
	bag.pick(cover)
	_check(scene.hand.is_open() and scene.hand.choices.is_empty(), "giyside soru ve ihbar yok")
	await create_timer(0.3).timeout
	scene.hand.release()
	await create_timer(0.5).timeout
	_check(bag.things[cover]["node"].position.distance_to(aside_from) > 0.15, "giysi kenara konuyor")
	# Bütün eşya, giysiler kalkınca fareyle bulunabiliyor
	for i in bag.things.size():
		if bag.things[i]["cover"] and not bag.things[i]["aside"]:
			bag.pick(i)
			await create_timer(0.3).timeout
			scene.hand.release()
			await create_timer(0.4).timeout
	var seen := {}
	for x in range(40, 600, 6):
		for y in range(60, 340, 6):
			seen[bag.thing_at(Vector2(x, y))] = true
	var hidden: Array = range(bag.things.size()).filter(func(i: int) -> bool: return not seen.has(i))
	_check(hidden.is_empty(), "her eşyaya fareyle erişiliyor %s" % str(hidden.map(func(i: int) -> String: return "%s %s %s" % [bag.things[i]["id"], bag.things[i]["aside"], scene.bag.stage.camera.unproject_position(bag.things[i]["node"].global_position)])))
	bag.pick(banned)
	_check(scene.hand.choices.map(func(c: Dictionary) -> String: return c["id"]) == ["ask", "report", "back"], "yasak eşya ele alınınca hemen soru ve ihbar çıkıyor")
	scene.hand.choose("ask")
	var first: String = scene.hand._reply.text
	scene.hand.choose("ask")
	_check(first != "" and scene.hand._reply.text != first and scene.hand.choices[0]["done"], "iki ayrı cevap: %s / %s" % [first, scene.hand._reply.text])
	scene.hand.choose("back")
	await create_timer(0.4).timeout
	bag.close()
	_check(scene.desk.active and scene.questions.questions.size() == 8, "bavul kapanınca iki yeni soru listede duruyor")
	await create_timer(0.75).timeout
	_check(not bag.visible and bag.things.all(func(thing: Dictionary) -> bool: return thing["node"].transform.is_equal_approx(thing["packed"])), "kapanan bavulda kenardaki giysiler de içeride")


func _check_report() -> void:
	var boarding: DKBoarding = scene.boarding
	var entry: Dictionary = boarding.current
	var figure: DKFigure = entry["figure"]
	scene.ask("open_bag")
	await create_timer(1.8).timeout
	var index := -1
	for i in scene.bag.things.size():
		if scene.bag.is_banned(scene.bag.things[i]["id"]):
			index = i
	scene.bag.pick(index)
	await create_timer(0.4).timeout
	scene.hand.choose("report")
	_check(boarding.arrest.is_empty(), "ihbar ikinci basışta geçerli")
	scene.hand.choose("report")
	_check(not boarding.arrest.is_empty() and boarding.current.is_empty() and not scene.desk.has_documents(), "ihbar edildi, belgeler masadan kalktı")
	_check(figure.mode == "plead" and scene._speech.text != "", "yolcu yalvarıyor: %s" % scene._speech.text)
	_check(scene.life.reports == 1 and scene.life.right == 1 and scene.life.taken["item"] != "", "doğru karar sayıldı")
	await _until(func() -> bool: return figure.mode == "taken")
	_check(figure.mode == "taken", "askerler geldi")
	var from := figure.position
	await create_timer(6.5).timeout
	_check(is_instance_valid(figure) and figure.position.distance_to(from) > 2.0, "yolcuyu götürüyorlar (%.1f m)" % (figure.position.distance_to(from) if is_instance_valid(figure) else -1.0))
	await _until(func() -> bool: return scene.desk.has_documents())
	_check(boarding.arrest.is_empty() and boarding.current != entry and scene.questions.questions.size() == 6, "sıradaki yolcu geldi, sorular başa döndü")
	scene._finish_desk()
	await _frames(3)


func _check_riders() -> void:
	var boarding: DKBoarding = scene.boarding
	var entry: Dictionary = boarding.waiting.pop_front()
	entry["figure"].queue_free()
	boarding._take_seat(entry["passenger"], 0, "sit")
	await _frames(2)
	var talk: DKInteractable = boarding.aboard[0]["figure"].get_children().filter(func(n: Node) -> bool: return n is DKInteractable)[0]
	talk.used.emit(1)
	var riders: Dictionary = scene.atmosphere._config["riders"]
	_check(scene._speech.text in riders["afraid"] or entry["passenger"].get("is_story", false), "kompartımandaki yolcu olanı görmüş: %s" % scene._speech.text)
	var door := Vector3(0.75, 0.02, scene.car.compartment_z(0) + 1.2)
	scene.player.position = door + Vector3(0, 0, -5.5)
	scene.player.settle()
	await create_timer(1.0).timeout
	_check(scene.atmosphere._murmur.volume_db > -56.0, "kapının ardından mırıltı geliyor")
	scene.player.position = door
	scene.player.settle()
	await create_timer(0.8).timeout
	_check(scene.atmosphere._murmur.volume_db <= -59.0, "yaklaşınca susuyorlar")


func _check_knock() -> void:
	var saved: Dictionary = scene.state()
	_check(saved["atmosphere"]["arrests"] == 1, "götürülen yolcu kayda geçiyor")
	scene.life.finish_shift()
	scene.life.card.press("close")
	await _frames(3)
	scene.car._use_door(1)
	scene.player.position = Vector3(5.0, DKStationBuilder.PLATFORM + 0.02, -5.0)
	scene.player.settle()
	await _frames(5)
	scene.player.position = scene.INSIDE_SPOT
	scene.player.settle()
	scene.atmosphere._inside = 8.5
	await create_timer(0.8).timeout
	_check(scene.atmosphere.knock_step == 1 and not scene.car.is_door_open(), "rüzgâr kapıyı kapatıyor")
	scene.atmosphere._wait = 0.3
	await create_timer(0.5).timeout
	_check(scene.atmosphere.knock_step == 2 and scene.atmosphere._knock.playing, "kapı vuruluyor")
	scene.car._use_door(1)
	await create_timer(0.2).timeout
	_check(scene.atmosphere.knock_step == 3 and scene.atmosphere._prints != null, "kapıda kimse yok, yalnızca ayak izi")


func _drag(from: Vector2, by: Vector2) -> void:
	for step in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = step
		click.position = from if step else from + by
		root.push_input(click, true)
		if step:
			var move := InputEventMouseMotion.new()
			move.position = from + by
			move.relative = by
			root.push_input(move, true)


func _hold_key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)
	await process_frame


func _until(done: Callable) -> void:
	for i in 1500:
		if done.call():
			return
		await physics_frame


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
	await process_frame


func _check(ok: bool, label: String) -> void:
	print(("  [OK]   " if ok else "  [HATA] ") + label)
	if not ok:
		_failures += 1
