extends SceneTree
## Km 64 — kapı masası testi: gerçek fare ve klavye olaylarıyla belge akışı ve zımba.
## Çalıştırma (proje kökünden):
##   godot --headless --import
##   godot --headless --script res://tests/door_desk_test.gd

var _failures: int = 0
var _decisions: Array[String] = []
var desk: DKDoorDesk


func _initialize() -> void:
	_run()


func _run() -> void:
	root.size = Vector2i(640, 360)
	var data := DKDataLoader.new()
	data.load_all()
	desk = load("res://scenes/DoorDesk.tscn").instantiate()
	root.add_child(desk)
	desk.decided.connect(func(_p: Dictionary, decision: String) -> void: _decisions.append(decision))
	await _settle()

	var brodek: Dictionary = data.get_story_day(1)["passengers"][0]
	desk.present_passenger(brodek)
	_check(not desk.has_documents(), "istenmeden belge gelmiyor")
	_click(Vector2(320, 20))
	await _settle()
	_check(desk.documents.size() == 2, "yolcuya tıklayınca 2 belge masada")

	# Eline alma: kâğıt ekrana piksel piksel oturuyor mu?
	var slip := _document("travel_slip")
	_click(_screen_of(slip, slip.size_px / 2))
	await _settle()
	_check(desk.held == [slip], "tıklanan fiş ele alındı")
	var step := _screen_of(slip, Vector2i(101, 100)) - _screen_of(slip, Vector2i(1, 100))
	_check(step.is_equal_approx(Vector2(100, 0)), "eldeki belge 1:1 piksel: %s" % step)
	var card := _document("residence_card")
	desk.toggle_held(card)
	await _settle()
	_check(desk.held.size() == 2 and desk.document_at(_screen_of(slip, Vector2i(20, 20))).get("document") == slip
		and desk.document_at(_screen_of(card, Vector2i(20, 20))).get("document") == card, "iki belge yan yana")

	# Zımba
	_key(KEY_Z)
	_click(_screen_of(card, Vector2i(120, 90)))
	await _settle()
	_check(not card.is_punched(), "karne zımbalanmıyor")
	_click(_screen_of(slip, Vector2i(2, 2)))
	await _settle()
	_check(not slip.is_punched(), "kenara taşan zımba delmiyor")
	_click(_screen_of(slip, Vector2i(70, 200)))
	await _settle()
	_check(slip.holes == [Vector2i(70, 200)], "delik tıklanan pikselde: %s" % str(slip.holes))

	# Çevirince delik aynı yerde kalıyor
	var hole_before := slip.pixel_from_ray(desk.camera.global_position, _toward(slip, Vector2i(70, 200)))
	_click(_screen_of(slip, Vector2i(30, 30)), MOUSE_BUTTON_RIGHT)
	_check(not desk.punch_in_hand, "sağ tık zımbayı bırakıyor")
	_click(_screen_of(slip, Vector2i(30, 30)), MOUSE_BUTTON_RIGHT)
	await _settle()
	var hole_after := slip.pixel_from_ray(desk.camera.global_position, _toward(slip, Vector2i(70, 200)))
	_check(slip.flipped and hole_before == Vector2i(70, 200) and hole_after == hole_before, "arka yüzde delik aynalanıyor")

	# Sürükleyerek geri verme: karar son belgeyle
	_drag(_screen_of(slip, Vector2i(30, 30)), Vector2(320, 20))
	await _settle()
	_check(_decisions.is_empty() and desk.documents.size() == 1, "tek belge geri verilince karar bekliyor")
	_drag(_screen_of(card, Vector2i(30, 30)), Vector2(320, 20))
	await _settle()
	_check(_decisions == ["approve"], "delinmiş fiş = onay")

	# Masada taşıma ve delinmeden geri verme
	desk.present_passenger(data.get_story_day(2)["passengers"][0])
	_key(KEY_SPACE)
	await _settle()
	slip = _document("travel_slip")
	var from := _screen_of(slip, slip.size_px / 2)
	_drag(from, from + Vector2(-60, 10))
	await _settle()
	_check(_screen_of(slip, slip.size_px / 2).distance_to(from + Vector2(-60, 10)) < 3.0 and desk.held.is_empty(), "belge fareyle taşınıyor")
	_key(KEY_SPACE)
	await _settle()
	_check(_decisions == ["approve", "reject"], "delinmemiş fiş = red")

	# Kampanyadaki her belge ve form masaya gelebiliyor mu?
	var generator := DKPassengerGenerator.new(data, 1987)
	var forms := {}
	for day in range(1, 36):
		for foreign in [true, false, false]:
			var p := generator.generate_passenger(day, "TEMRA-2", "SEKTOR-9", {"force_foreign": foreign})
			desk.present_passenger(p)
			desk.request_documents()
			for document in desk.documents:
				forms[document.form] = true
	await _settle()
	_check(forms.size() == DKDeskDocument.PAPERS.size(), "8 formun hepsi çiziliyor: %s" % str(forms.keys()))

	desk.queue_free()
	await process_frame
	data.free()
	print("\n%s" % ("TÜM TESTLER GEÇTİ" if _failures == 0 else "%d TEST BAŞARISIZ" % _failures))
	quit(0 if _failures == 0 else 1)


func _settle() -> void:
	await create_timer(0.8).timeout


func _document(key: String) -> DKDeskDocument:
	for document in desk.documents:
		if document.doc_key == key:
			return document
	return null


func _screen_of(document: DKDeskDocument, pixel: Vector2i) -> Vector2:
	return desk.camera.unproject_position(document.global_from_pixel(pixel))


func _toward(document: DKDeskDocument, pixel: Vector2i) -> Vector3:
	return document.global_from_pixel(pixel) - desk.camera.global_position


func _click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	_button(at, button, true)
	_button(at, button, false)


func _drag(from: Vector2, to: Vector2) -> void:
	_button(from, MOUSE_BUTTON_LEFT, true)
	for i in range(1, 6):
		var motion := InputEventMouseMotion.new()
		motion.position = from.lerp(to, i / 5.0)
		root.push_input(motion)
		desk._process(0.016)
	_button(to, MOUSE_BUTTON_LEFT, false)


func _button(at: Vector2, button: MouseButton, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = button
	event.pressed = pressed
	root.push_input(event)


func _key(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	root.push_input(event)


func _check(ok: bool, label: String) -> void:
	print(("  [OK]   " if ok else "  [HATA] ") + label)
	if not ok:
		_failures += 1
