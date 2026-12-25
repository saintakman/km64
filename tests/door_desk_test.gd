extends SceneTree
## Km 64 — kapı masası testi: gerçek fare ve klavye olaylarıyla belge akışı ve karar damgaları.
## Çalıştırma (proje kökünden):
##   godot --headless --import
##   godot --headless --script res://tests/door_desk_test.gd

var _failures: int = 0
var _decisions: Array[String] = []
var _refusals: Array[String] = []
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
	desk.action_refused.connect(func(reason: String) -> void: _refusals.append(reason))
	await _settle()

	var menu: DKStampMenu = desk.get_node("Interface/StampMenu")
	var brodek: Dictionary = data.get_story_day(1)["passengers"][0]
	desk.present_passenger(brodek)
	_check(not desk.has_documents() and not menu.visible, "yolcu varmadan belge ve menü yok")
	desk.drop_documents()
	await _settle()
	_check(desk.documents.size() == 2, "2 belge masada")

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

	# Damga: yalnızca fişin ön yüzüne, bir kez
	_key(KEY_SPACE)
	_check(desk.documents.size() == 2 and _refusals == ["not_stamped"], "damgasız fiş geri verilemiyor")
	_check(menu.visible and not menu.open, "belge ele alınınca menü başlığı beliriyor")
	_click(menu.header_center())
	await _settle()
	_check(menu.open and desk.stamp_in_hand == "", "başlığa tıklayınca menü açılıyor")
	_click(menu.slot_center("approve"))
	_check(desk.stamp_in_hand == "approve" and menu.open, "ONAY kaşesi ele geliyor")
	_click(_screen_of(card, Vector2i(120, 90)))
	_click(_screen_of(slip, Vector2i(30, 30)), MOUSE_BUTTON_RIGHT)
	_check(desk.stamp_in_hand == "", "sağ tık damgayı bırakıyor")
	_click(_screen_of(slip, Vector2i(30, 30)), MOUSE_BUTTON_RIGHT)
	await _settle()
	_check(slip.flipped, "sağ tık belgeyi çeviriyor")
	_key(KEY_1)
	_click(_screen_of(slip, Vector2i(70, 200)))
	_check(_refusals == ["not_stamped", "only_slip", "front_only"] and not slip.is_stamped(), "karneye ve arka yüze basılmıyor")
	_key(KEY_F)
	await _settle()
	_click(_screen_of(slip, Vector2i(70, 200)))
	await _settle()
	_check(slip.decision == "approve" and slip.stamp_pixel == Vector2i(70, 200), "ONAY tıklanan pikselde: %s" % slip.stamp_pixel)
	_check(desk.stamp_in_hand == "" and not menu.open and not desk.get_node("ApproveStamp").visible, "basınca kaşe yerine dönüyor, menü kapanıyor")
	_key(KEY_2)
	_click(_screen_of(slip, Vector2i(70, 100)))
	await _settle()
	_check(slip.decision == "approve" and _refusals.back() == "already_stamped", "damga değiştirilemiyor")
	_key(KEY_2)

	# Sürükleyerek geri verme: karar son belgeyle
	_drag(_screen_of(slip, Vector2i(30, 30)), Vector2(320, 20))
	await _settle()
	_check(_decisions.is_empty() and desk.documents.size() == 1, "tek belge geri verilince karar bekliyor")
	_drag(_screen_of(card, Vector2i(30, 30)), Vector2(320, 20))
	await _settle()
	_check(_decisions == ["approve"], "ONAY damgası = onay")

	# Masada taşıma ve masada duran fişe RED basma
	desk.present_passenger(data.get_story_day(2)["passengers"][0])
	desk.drop_documents()
	await _settle()
	slip = _document("travel_slip")
	var from := _screen_of(slip, slip.size_px / 2)
	_drag(from, from + Vector2(-60, 10))
	await _settle()
	_check(_screen_of(slip, slip.size_px / 2).distance_to(from + Vector2(-60, 10)) < 3.0 and desk.held.is_empty(), "belge fareyle taşınıyor")
	_check(not menu.visible, "elde belge yokken menü gizli")
	_key(KEY_2)
	_click(_screen_of(slip, Vector2i(78, 200)))
	await _settle()
	_key(KEY_SPACE)
	await _settle()
	_check(_decisions == ["approve", "reject"], "RED damgası = red")

	# Kampanyadaki her belge ve form masaya gelebiliyor mu?
	var generator := DKPassengerGenerator.new(data, 1987)
	var forms := {}
	for day in range(1, 36):
		for foreign in [true, false, false]:
			var p := generator.generate_passenger(day, "TEMRA-2", "SEKTOR-9", {"force_foreign": foreign})
			desk.present_passenger(p)
			desk.drop_documents()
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


func _click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	_button(at, button, true)
	_button(at, button, false)


func _drag(from: Vector2, to: Vector2) -> void:
	_button(from, MOUSE_BUTTON_LEFT, true)
	for i in range(1, 6):
		var motion := InputEventMouseMotion.new()
		motion.position = from.lerp(to, i / 5.0)
		root.push_input(motion, true)
		desk._process(0.016)
	_button(to, MOUSE_BUTTON_LEFT, false)


func _button(at: Vector2, button: MouseButton, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = button
	event.pressed = pressed
	root.push_input(event, true)


func _key(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	root.push_input(event, true)


func _check(ok: bool, label: String) -> void:
	print(("  [OK]   " if ok else "  [HATA] ") + label)
	if not ok:
		_failures += 1
