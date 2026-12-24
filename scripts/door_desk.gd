class_name DKDoorDesk
extends Node3D
## Kapı masası: belgeler masaya düşer, oyuncu onları eline alıp okur, fişi zımbalar ve geri uzatır.
## Karar menüyle değil aletle verilir: delinmiş fişi geri vermek onay, delinmemiş fişi vermek reddir.
## Yolcuyu ve peronu bilmez, yalnızca belgeleri yönetir. Kullanım:
##   desk.present_passenger(yolcu)          # DKPassengerGenerator sözlüğü
##   desk.decided.connect(func(p, karar): ...)

signal documents_requested(passenger: Dictionary)
signal punched(document: DKDeskDocument, pixel: Vector2i)
signal punch_refused(document: DKDeskDocument)
signal decided(passenger: Dictionary, decision: String)  ## "approve" ya da "reject"

const DOCUMENT_KEYS := ["residence_card", "foreign_permit", "ministry_pass", "duty_permit", "zone_permit", "travel_slip"]
const DESK_SIZE := Vector2(0.62, 0.36)
const LAYER_GAP := 0.0008       ## üst üste kâğıtlar arası
const DRAG_LIFT := 0.03
const DRAG_THRESHOLD := 4.0     ## piksel; altı tıklama sayılır
const MAX_HELD := 2             ## iki belge yan yana karşılaştırılır
const HELD_GAP := 12            ## belge pikseli
const HELD_MARGIN := 24         ## belge pikseli; altta durur ki yolcunun yüzü görünsün
const PUNCH_REST := Vector2(0.225, 0.06)
const PUNCH_GRAB_RADIUS := 0.07
const DESK_BRIGHTNESS := 0.82

@export var camera: Camera3D

var passenger: Dictionary = {}
var documents: Array[DKDeskDocument] = []  ## alttan üste sıralı
var held: Array[DKDeskDocument] = []       ## göz hizasında tutulanlar, soldan sağa
var punch_in_hand := false

var _handed_over: Array[DKDeskDocument] = []
var _dragged: DKDeskDocument
var _drag_offset := Vector2.ZERO
var _pressed: DKDeskDocument
var _press_position := Vector2.ZERO
var _mouse := Vector2.ZERO
var _punch_busy := false

@onready var _documents_root: Node3D = $Documents
@onready var _punch: Node3D = $Punch
@onready var _punch_jaw: Node3D = $Punch/Jaw
@onready var _punch_sound: AudioStreamPlayer = $PunchSound


func _ready() -> void:
	_punch_sound.stream = _make_click()
	_punch.position = _desk_point(PUNCH_REST)


## Yeni yolcu kapıda. Belgeler request_documents() çağrılana kadar yolcudadır.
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


## Elini uzat: yolcunun belgeleri masaya düşer.
func request_documents() -> void:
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
	documents_requested.emit(passenger)


## Bir belgeyi yolcuya geri verir. Son belge de verilince karar kesinleşir.
func hand_back(document: DKDeskDocument) -> void:
	if not documents.has(document):
		return
	documents.erase(document)
	held.erase(document)
	_handed_over.append(document)
	document.set_punch_preview(Vector2i(-1, -1))
	if documents.is_empty():
		var approved := _handed_over.any(func(d: DKDeskDocument) -> bool:
			return d.doc_key == "travel_slip" and d.is_punched())
		decided.emit(passenger, "approve" if approved else "reject")


func hand_back_all() -> void:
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


func take_punch(take: bool) -> void:
	if not _punch_busy:
		punch_in_hand = take


## Zımbayı verilen pikselde sıkar. Yalnızca Yol Fişi delinir.
func punch_document(document: DKDeskDocument, pixel: Vector2i) -> bool:
	if document.doc_key != "travel_slip" or not document.punch(pixel):
		punch_refused.emit(document)
		return false
	_drop_chad(document.global_from_pixel(pixel))
	punched.emit(document, pixel)
	return true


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


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_mouse = event.position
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
			else:
				_release_left()
		MOUSE_BUTTON_RIGHT:
			if event.pressed:
				if punch_in_hand:
					take_punch(false)
				elif not hit.is_empty():
					_flip(hit["document"])
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed and not hit.is_empty() and not held.has(hit["document"]):
				hit["document"].yaw += deg_to_rad(10.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -10.0)


func _handle_key(keycode: Key) -> void:
	match keycode:
		KEY_SPACE:
			if has_documents():
				hand_back_all()
			else:
				request_documents()
		KEY_Z:
			take_punch(not punch_in_hand)
		KEY_F:
			var hit := document_at(_mouse)
			if not hit.is_empty():
				_flip(hit["document"])


func _press_left(hit: Dictionary) -> void:
	if punch_in_hand:
		if hit.is_empty():
			if _near_punch_rest(_mouse):
				take_punch(false)
		else:
			_squeeze(hit["document"], hit["pixel"])
		return
	if not hit.is_empty():
		_pressed = hit["document"]
		_press_position = _mouse
		return
	if _near_punch_rest(_mouse):
		take_punch(true)
	elif not held.is_empty():
		held.clear()
	elif not has_documents() and _is_beyond_desk(_mouse):
		request_documents()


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


func _squeeze(document: DKDeskDocument, pixel: Vector2i) -> void:
	if _punch_busy:
		return
	_punch_busy = true
	var tween := create_tween()
	tween.tween_property(_punch_jaw, "rotation:x", 0.0, 0.05)
	tween.tween_callback(func() -> void:
		if is_instance_valid(document) and documents.has(document) and punch_document(document, pixel):
			_punch_sound.play())
	tween.tween_interval(0.06)
	tween.tween_property(_punch_jaw, "rotation:x", 0.22, 0.09)
	tween.tween_callback(func() -> void: _punch_busy = false)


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
	_update_punch(delta)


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


func _update_punch(delta: float) -> void:
	var goal := global_transform * Transform3D(Basis(Vector3.UP, 0.5), Vector3(PUNCH_REST.x, 0.004, PUNCH_REST.y))
	var hit := document_at(_mouse) if punch_in_hand else {}
	for document in documents:
		var over: bool = hit.get("document") == document and document.doc_key == "travel_slip" and document.can_punch(hit["pixel"])
		document.set_punch_preview(hit["pixel"] if over else Vector2i(-1, -1))
	if punch_in_hand:
		if not hit.is_empty() and held.has(hit["document"]):
			var facing := camera.global_basis * Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, 0.6)
			goal = Transform3D(facing.scaled(Vector3.ONE * 0.5), hit["document"].global_from_pixel(hit["pixel"]) + facing.z * 0.007)
		else:
			var spot := _desk_position(_mouse)
			goal = global_transform * Transform3D(Basis(Vector3.UP, 0.6), Vector3(spot.x, 0.006, spot.y))
	_punch.global_transform = _punch.global_transform.interpolate_with(goal, 1.0 - exp(-22.0 * delta))


func _near_punch_rest(screen_position: Vector2) -> bool:
	return _desk_position(screen_position).distance_to(PUNCH_REST + Vector2(0.02, 0.05)) < PUNCH_GRAB_RADIUS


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


func _desk_point(spot: Vector2) -> Vector3:
	return Vector3(spot.x, 0.004, spot.y)


## Delikten çıkan küçük kâğıt parçası masaya düşer, yolcu değişince temizlenir.
func _drop_chad(from: Vector3) -> void:
	var chad := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.004, 0.0004, 0.004)
	chad.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = DKDeskDocument.PAPERS["Y-7"]["paper"]
	chad.material_override = material
	_documents_root.add_child(chad)
	chad.global_position = from
	var landing := to_global(Vector3(randf_range(-0.08, 0.12), 0.001, randf_range(0.08, 0.15)))
	create_tween().tween_property(chad, "global_position", landing, 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


## Geçici zımba sesi: kısa, metalik bir tıkırtı. Faz 1'de gerçek kayıtla değişir.
func _make_click() -> AudioStreamWAV:
	var rate := 22050
	var noise := RandomNumberGenerator.new()
	noise.seed = 761
	var bytes := PackedByteArray()
	bytes.resize(int(rate * 0.12) * 2)
	for i in bytes.size() / 2:
		var t := float(i) / rate
		var snap := noise.randf_range(-1.0, 1.0) * exp(-t * 90.0)
		var second := noise.randf_range(-1.0, 1.0) * exp(-(t - 0.05) * 120.0) * 0.6 if t > 0.05 else 0.0
		var ring := sin(TAU * 2100.0 * t) * exp(-t * 60.0) * 0.3
		bytes.encode_s16(i * 2, int(clampf((snap + second + ring) * 0.5, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = bytes
	return stream
