class_name DKDoorDesk
extends Node3D
## Kapı masası: belgeler masaya düşer, oyuncu onları eline alıp okur, fişi damgalar ve geri uzatır.
## Karar menüyle değil aletle verilir: Yol Fişine basılan ONAY ya da RED damgası, belgeler geri verilince geçerli olur.
## Yolcuyu ve peronu bilmez, yalnızca belgeleri yönetir. Kullanım:
##   desk.present_passenger(yolcu)          # DKPassengerGenerator sözlüğü
##   desk.drop_documents()                  # yolcu kapıya varınca
##   desk.decided.connect(func(p, karar): ...)

signal documents_dropped(passenger: Dictionary)
signal stamped(document: DKDeskDocument, decision: String)
signal action_refused(reason: String)  ## "only_slip", "front_only", "already_stamped", "not_stamped"
signal rule_book_requested             ## masadaki kitapçığa tıklandı
signal decided(passenger: Dictionary, decision: String)  ## "approve" ya da "reject"

const DOCUMENT_KEYS := ["residence_card", "foreign_permit", "ministry_pass", "duty_permit", "zone_permit", "travel_slip"]
const DESK_SIZE := Vector2(0.62, 0.36)
const LAYER_GAP := 0.0008       ## üst üste kâğıtlar arası
const DRAG_LIFT := 0.03
const DRAG_THRESHOLD := 4.0     ## piksel; altı tıklama sayılır
const MAX_HELD := 2             ## iki belge yan yana karşılaştırılır
const HELD_GAP := 12            ## belge pikseli
const HELD_MARGIN := 24         ## belge pikseli; altta durur ki yolcunun yüzü görünsün
const STAMP_DISTANCE := 0.14     ## belge eldeyken kaşenin kameraya uzaklığı
const DESK_BRIGHTNESS := 0.82
const LAMP_ENERGY := 0.45
const OPEN_SPOT := Vector3(-0.31, 0, 0)
const WALL_SPOT := Vector3(0.72, 0.1, 0.085)   ## kapının arkasındaki duvar, vagonun içi
const RULE_BOOK := Rect2(0.215, -0.155, 0.08, 0.11)   ## kitapçığın masadaki yeri (x, z)
const WALL_BASIS := Basis(Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0))

@export var camera: Camera3D

## Masa kapıda katlı durur. Kapalıyken fare ve klavyeyi dinlemez.
var active := true:
	set(value):
		active = value
		set_process_unhandled_input(value)
		_pressed = null
		_dragged = null
## 0 vagonun içinde, kapının yanındaki duvarda asılı; 1 kapı ağzında kurulu
var unfolded := 1.0:
	set(value):
		unfolded = value
		_pose_leaf(value)
		$Lamp.light_energy = LAMP_ENERGY * value
		# Oyunun tek gölgeli ışığı: masa kapalıyken hem ışık hem gölge haritası hesaplanmaz
		$Lamp.visible = value > 0.0

var passenger: Dictionary = {}
var documents: Array[DKDeskDocument] = []  ## alttan üste sıralı
var held: Array[DKDeskDocument] = []       ## göz hizasında tutulanlar, soldan sağa
var stamp_in_hand := ""  ## "", "approve" ya da "reject"

var _handed_over: Array[DKDeskDocument] = []
var _dragged: DKDeskDocument
var _drag_offset := Vector2.ZERO
var _pressed: DKDeskDocument
var _press_position := Vector2.ZERO
var _mouse := Vector2.ZERO
var _stamp_busy := false
var _press := 0.0               ## 0 havada, 1 kâğıda değiyor
var _press_target := {}         ## basılırken sabitlenen {"document", "pixel"}

@onready var _documents_root: Node3D = $Documents
@onready var _stamps := {"approve": $ApproveStamp, "reject": $RejectStamp}
@onready var _stamp_menu: DKStampMenu = $Interface/StampMenu
@onready var _stamp_sound: AudioStreamPlayer = $StampSound


func _ready() -> void:
	_stamp_sound.stream = _make_thump()
	_stamp_menu.stamp_chosen.connect(take_stamp)
	for decision in _stamps:
		_stamps[decision].hide()
	_build_rule_book()


## Kırmızı kapaklı kural kitapçığı: tablanın sağ arka köşesinde durur, tablayla birlikte katlanır.
func _build_rule_book() -> void:
	var middle := RULE_BOOK.get_center()
	var root := Node3D.new()
	root.name = "RuleBook"
	root.position = Vector3(middle.x - OPEN_SPOT.x, 0.0, middle.y)
	root.rotation.y = -0.12
	$Leaf.add_child(root)
	var box := DKGreybox.new(root, 3)
	var size := Vector3(RULE_BOOK.size.x, 0.012, RULE_BOOK.size.y)
	box.box("pages", DKGreybox.paint(Color(0.86, 0.82, 0.72), 0.03), Vector3(0, 0.006, 0), size - Vector3(0.004, 0.003, 0.004), false)
	box.box("cover", DKGreybox.paint(Color(0.5, 0.12, 0.1), 0.05), Vector3(0, 0.0125, 0), Vector3(size.x, 0.002, size.z), false)
	box.box("title", DKGreybox.paint(Color(0.82, 0.68, 0.36), 0.03), Vector3(0, 0.0138, -0.028), Vector3(0.056, 0.001, 0.007), false)
	box.box("title", DKGreybox.paint(Color(0.82, 0.68, 0.36), 0.03), Vector3(0, 0.0138, -0.015), Vector3(0.04, 0.001, 0.005), false)
	box.box("title", DKGreybox.paint(Color(0.82, 0.68, 0.36), 0.03), Vector3(0, 0.0138, 0.025), Vector3(0.018, 0.001, 0.018), false, Vector3(0, PI * 0.25, 0))
	box.finish()


## Tabla duvardan kalkar, içeriden dolanıp kapı ağzına oturur. Kapı kapanırken yoluna çıkmaz.
func _pose_leaf(value: float) -> void:
	var turn := Quaternion(WALL_BASIS).slerp(Quaternion.IDENTITY, value)
	var at := WALL_SPOT.lerp(OPEN_SPOT, value) + Vector3(0, 0, 0.3 * sin(PI * value))
	$Leaf.transform = Transform3D(Basis(turn), at)


## Yeni yolcu yaklaşıyor. Kapıya varınca drop_documents() çağrılır.
func present_passenger(new_passenger: Dictionary) -> void:
	for child in _documents_root.get_children():
		_documents_root.remove_child(child)
		child.queue_free()
	documents.clear()
	held.clear()
	_handed_over.clear()
	_dragged = null
	_pressed = null
	passenger = new_passenger


func has_documents() -> bool:
	return not documents.is_empty()


## Kapıya varan yolcu belgelerini masaya bırakır.
func drop_documents() -> void:
	if passenger.is_empty() or has_documents() or not _handed_over.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(passenger.get("id", "")))
	var keys := DOCUMENT_KEYS.filter(func(key: String) -> bool: return passenger.has(key))
	for i in keys.size():
		var document := DKDeskDocument.new()
		document.setup(keys[i], passenger)
		_documents_root.add_child(document)
		documents.append(document)
		var spread := (i + 0.5) / keys.size() - 0.5
		var spot := Vector2(-0.05 + spread * 0.32 + rng.randf_range(-0.01, 0.01), rng.randf_range(-0.03, 0.03))
		document.yaw = rng.randf_range(-0.22, 0.22)
		document.set_meta("spot", spot)
		document.global_transform = Transform3D(Basis.from_euler(Vector3(-0.6, rng.randf_range(-0.8, 0.8), 0.0)),
			to_global(Vector3(spot.x * 0.5, 0.25 + i * 0.05, -DESK_SIZE.y * 0.9)))
	documents_dropped.emit(passenger)


## Bir belgeyi yolcuya geri verir. Son belge de verilince karar kesinleşir.
## Damgasız Yol Fişi geri verilemez.
func hand_back(document: DKDeskDocument) -> void:
	if not documents.has(document):
		return
	if document.doc_key == "travel_slip" and not document.is_stamped():
		action_refused.emit("not_stamped")
		return
	documents.erase(document)
	held.erase(document)
	_handed_over.append(document)
	document.set_stamp_preview(Vector2i(-1, -1))
	if documents.is_empty():
		for d in _handed_over:
			if d.is_stamped():
				decided.emit(passenger, d.decision)


## Fiş damgasızsa hiçbir belge verilmez.
func hand_back_all() -> void:
	for document in documents:
		if document.doc_key == "travel_slip" and not document.is_stamped():
			action_refused.emit("not_stamped")
			return
	for document in documents.duplicate():
		hand_back(document)


## Belgeyi göz hizasına kaldırır ya da masaya bırakır.
func toggle_held(document: DKDeskDocument) -> void:
	if held.has(document):
		held.erase(document)
	else:
		if held.size() >= MAX_HELD:
			held.pop_front()
		held.append(document)
	_bring_to_top(document)


## Damgayı eline alır. Boş metin elindekini yerine bırakır.
func take_stamp(decision: String) -> void:
	if _stamp_busy or stamp_in_hand == decision:
		return
	stamp_in_hand = decision
	if decision != "":
		_stamps[decision].global_transform = _stamp_home(decision)
		_stamps[decision].show()


## Damgayı belgeye basar. Yalnızca Yol Fişinin ön yüzüne, bir kez.
func stamp_document(document: DKDeskDocument, pixel: Vector2i, decision: String) -> bool:
	var reason := _stamp_problem(document)
	if reason != "":
		action_refused.emit(reason)
		return false
	document.stamp(decision, pixel, randf_range(-0.07, 0.07))
	stamped.emit(document, decision)
	return true


func _stamp_problem(document: DKDeskDocument) -> String:
	if document.doc_key != "travel_slip":
		return "only_slip"
	if document.flipped:
		return "front_only"
	return "already_stamped" if document.is_stamped() else ""


## Fare altındaki en üst belge ve pikseli: {"document", "pixel"}. Yoksa boş sözlük.
func document_at(screen_position: Vector2) -> Dictionary:
	var origin := camera.project_ray_origin(screen_position)
	var direction := camera.project_ray_normal(screen_position)
	var order: Array[DKDeskDocument] = held.duplicate()
	for i in range(documents.size() - 1, -1, -1):
		if not held.has(documents[i]):
			order.append(documents[i])
	for document in order:
		var pixel := document.pixel_from_ray(origin, direction)
		if pixel.x >= 0:
			return {"document": document, "pixel": pixel}
	return {}


## Fare menünün üstündeyken de izlenir, sürükleme orada da bırakılabilir.
func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_mouse = event.position
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_release_left()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if _pressed != null and _mouse.distance_to(_press_position) > DRAG_THRESHOLD:
			_begin_drag(_pressed)
	elif event is InputEventMouseButton:
		_handle_button(event)
	elif event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event.keycode)


func _handle_button(event: InputEventMouseButton) -> void:
	var hit := document_at(_mouse)
	match event.button_index:
		MOUSE_BUTTON_LEFT:
			if event.pressed:
				_press_left(hit)
		MOUSE_BUTTON_RIGHT:
			if event.pressed:
				if stamp_in_hand != "":
					take_stamp("")
				elif not hit.is_empty():
					_flip(hit["document"])
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed and not hit.is_empty() and not held.has(hit["document"]):
				hit["document"].yaw += deg_to_rad(10.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -10.0)


func _handle_key(keycode: Key) -> void:
	match keycode:
		KEY_SPACE:
			hand_back_all()
		KEY_1, KEY_KP_1:
			take_stamp("" if stamp_in_hand == "approve" else "approve")
		KEY_2, KEY_KP_2:
			take_stamp("" if stamp_in_hand == "reject" else "reject")
		KEY_F:
			var hit := document_at(_mouse)
			if not hit.is_empty():
				_flip(hit["document"])


func _press_left(hit: Dictionary) -> void:
	if stamp_in_hand != "":
		if not hit.is_empty():
			_press_stamp(hit)
		return
	if not hit.is_empty():
		_pressed = hit["document"]
		_press_position = _mouse
	elif RULE_BOOK.has_point(_desk_position(_mouse)):
		rule_book_requested.emit()
	elif not held.is_empty():
		held.clear()


func _release_left() -> void:
	if _dragged != null:
		var document := _dragged
		_dragged = null
		if _is_beyond_desk(_mouse):
			hand_back(document)
	elif _pressed != null:
		toggle_held(_pressed)
	_pressed = null


func _begin_drag(document: DKDeskDocument) -> void:
	_pressed = null
	_dragged = document
	_drag_offset = Vector2.ZERO
	if not held.has(document):
		_drag_offset = document.get_meta("spot") - _desk_position(_press_position)
	held.erase(document)
	_bring_to_top(document)


func _flip(document: DKDeskDocument) -> void:
	document.flipped = not document.flipped


func _bring_to_top(document: DKDeskDocument) -> void:
	documents.erase(document)
	documents.append(document)


func _press_stamp(hit: Dictionary) -> void:
	if _stamp_busy:
		return
	var reason := _stamp_problem(hit["document"])
	if reason != "":
		action_refused.emit(reason)
		return
	_stamp_busy = true
	_press_target = hit
	var tween := create_tween()
	tween.tween_property(self, "_press", 1.0, 0.09).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(func() -> void:
		if is_instance_valid(hit["document"]) and documents.has(hit["document"]):
			stamp_document(hit["document"], hit["pixel"], stamp_in_hand)
			_stamp_sound.play())
	tween.tween_interval(0.12)
	tween.tween_property(self, "_press", 0.0, 0.14)
	tween.tween_callback(func() -> void:
		_stamp_busy = false
		_press_target = {}
		take_stamp("")
		_stamp_menu.close())


func _process(delta: float) -> void:
	if _dragged != null:
		var spot := _desk_position(_mouse) + _drag_offset
		var half := DESK_SIZE * 0.5
		_dragged.set_meta("spot", Vector2(clampf(spot.x, -half.x, half.x), clampf(spot.y, -half.y - 0.12, half.y)))
	for i in documents.size():
		var document := documents[i]
		var is_held := held.has(document)
		document.target = _held_transform(document) if is_held else _resting_transform(document, i)
		document.set_brightness(1.0 if is_held else DESK_BRIGHTNESS)
	for document in _handed_over:
		document.target = global_transform * Transform3D(Basis.from_euler(Vector3(-0.4, 0, 0)), Vector3(0, -0.15, -0.75))
	_update_stamps(delta)


func _resting_transform(document: DKDeskDocument, order: int) -> Transform3D:
	var height := LAYER_GAP * (order + 1) + (DRAG_LIFT if document == _dragged else 0.0)
	var spot: Vector2 = document.get_meta("spot")
	var facing := Basis(Vector3.UP, document.yaw) * Basis(Vector3.RIGHT, -PI * 0.5)
	return global_transform * Transform3D(facing * _flip_basis(document), Vector3(spot.x, height, spot.y))


## Belge pikseli ekran pikseline tam oturur: yazı ancak böyle net okunur.
func _held_transform(document: DKDeskDocument) -> Transform3D:
	var screen_height := get_viewport().get_visible_rect().size.y
	var zoom := maxf(1.0, floorf(screen_height / 360.0))
	var distance := DKDeskDocument.PIXEL_SIZE * screen_height / (2.0 * zoom * tan(deg_to_rad(camera.fov) * 0.5))
	var total := HELD_GAP * (held.size() - 1)
	for d in held:
		total += d.size_px.x
	var x := -total * 0.5
	for d in held:
		if d == document:
			break
		x += d.size_px.x + HELD_GAP
	x += document.size_px.x * 0.5
	var y := HELD_MARGIN + document.size_px.y * 0.5 - floorf(screen_height / zoom * 0.5)
	return camera.global_transform * Transform3D(_flip_basis(document),
		Vector3(x, y, -distance / DKDeskDocument.PIXEL_SIZE) * DKDeskDocument.PIXEL_SIZE)


func _flip_basis(document: DKDeskDocument) -> Basis:
	return Basis(Vector3.UP, PI) if document.flipped else Basis.IDENTITY


func _update_stamps(delta: float) -> void:
	_stamp_menu.shown = not held.is_empty() or stamp_in_hand != ""
	_stamp_menu.empty_slot = stamp_in_hand
	var hit := {}
	if stamp_in_hand != "":
		hit = _press_target if not _press_target.is_empty() else document_at(_mouse)
	if not hit.is_empty() and not is_instance_valid(hit["document"]):
		hit = {}
	for document in documents:
		var over: bool = not _stamp_busy and hit.get("document") == document and _stamp_problem(document) == ""
		document.set_stamp_preview(hit["pixel"] if over else Vector2i(-1, -1))
	for decision in _stamps:
		var stamp: Node3D = _stamps[decision]
		var goal := _stamp_hover(hit) if decision == stamp_in_hand else _stamp_home(decision)
		# Basarken gecikme olmasın: kâğıda değdiği an mürekkep de çıkar
		var weight := 1.0 if _stamp_busy and decision == stamp_in_hand else 1.0 - exp(-22.0 * delta)
		stamp.global_transform = stamp.global_transform.interpolate_with(goal, weight)
		if decision != stamp_in_hand and stamp.global_position.distance_to(goal.origin) < 0.004:
			stamp.hide()


## Menüdeki yeri. Kaşe seçilince buradan ele gelir, basılınca buraya döner.
func _stamp_home(decision: String) -> Transform3D:
	return _stamp_near_camera(_stamp_menu.slot_center(decision))


func _stamp_near_camera(screen_position: Vector2) -> Transform3D:
	return Transform3D(camera.global_basis * Basis(Vector3.RIGHT, 0.45), camera.project_position(screen_position, STAMP_DISTANCE))


## Havadayken basılacak yerin üstünde durur, çerçeve altta görünür. Basılınca kâğıda oturur.
func _stamp_hover(hit: Dictionary) -> Transform3D:
	if hit.is_empty():
		if not held.is_empty():
			return _stamp_near_camera(_mouse)
		var spot := _desk_position(_mouse)
		spot = spot.clamp(-DESK_SIZE * 0.5, DESK_SIZE * 0.5)
		return global_transform * Transform3D(Basis.IDENTITY, Vector3(spot.x, 0.03, spot.y))
	var document: DKDeskDocument = hit["document"]
	var contact := document.global_from_pixel(hit["pixel"])
	var flat := Transform3D(document.global_basis.orthonormalized() * Basis(Vector3.RIGHT, PI * 0.5), contact)
	var hover := flat.translated_local(Vector3(0.0, 0.035, -0.02))
	if held.has(document):
		hover = Transform3D(camera.global_basis * Basis(Vector3.RIGHT, 0.35), contact + camera.global_basis * Vector3(0.0, 0.016, 0.014))
	return hover.interpolate_with(flat, _press)


func _is_beyond_desk(screen_position: Vector2) -> bool:
	return _desk_position(screen_position).y < -DESK_SIZE.y * 0.5


## Ekran noktasının masa düzlemindeki yeri (x sağa, y oyuncuya doğru). Ufkun üstü "çok uzak" sayılır.
func _desk_position(screen_position: Vector2) -> Vector2:
	var inverse := global_transform.affine_inverse()
	var origin := inverse * camera.project_ray_origin(screen_position)
	var direction := inverse.basis * camera.project_ray_normal(screen_position)
	if direction.y > -0.01:
		return Vector2(0.0, -10.0)
	var hit := origin + direction * (-origin.y / direction.y)
	return Vector2(hit.x, hit.z)


## Geçici damga sesi: tahta masaya tok bir vuruş. Faz 1'de gerçek kayıtla değişir.
func play_stamp() -> void:
	_stamp_sound.play()


func _make_thump() -> AudioStreamWAV:
	var rate := 22050
	var noise := RandomNumberGenerator.new()
	noise.seed = 761
	var bytes := PackedByteArray()
	bytes.resize(int(rate * 0.18) * 2)
	for i in bytes.size() / 2:
		var t := float(i) / rate
		var body := sin(TAU * (70.0 * t + 1.2 * (1.0 - exp(-t * 40.0)))) * exp(-t * 26.0)
		var knock := noise.randf_range(-1.0, 1.0) * exp(-t * 150.0) * 0.5
		bytes.encode_s16(i * 2, int(clampf((body + knock) * 0.8, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = bytes
	return stream
