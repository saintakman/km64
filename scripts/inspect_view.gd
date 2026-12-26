class_name DKInspectView
extends CanvasLayer
## Eline alınan eşya: arka plan fluya düşer, eşya ortada durur, adı ve cümlesi sağındadır. Fareyle sürükleyince döner, tekerlek yaklaştırır.
## Seçenek verilirse (kaçak eşya) sağda sıralanır; her seçim chosen ile bildirilir, eşya elde kalır. Boş yere tık, sağ tık ve Esc yerine koyar.
##   view.hold(DKItemModels.build("clock", view.hand), "Çalar saat", "…")

signal chosen(id: String)
signal put_back
signal opened

const ROSE := Color8(255, 179, 170)
const REST := Vector3(-0.012, 0, 0)     ## eşya ortanın biraz solunda durur, yazıya yer kalır
const SIZE := 0.2                       ## eşyanın en uzun kenarı ekranda bu kadar yer kaplar (metre)
const DISTANCE := 0.52
const TURN_SPEED := 0.011
const RISE := 0.38
const TEXT_X := 434.0
const TEXT_WIDE := 178.0
const ROW := 19.0
const PAUSE_BEFORE_CLICK := 0.25        ## eşyayı alan tık, onu hemen yerine koymasın

static var current: DKInspectView       ## oyunun açık sahnesindeki görünüm; kabindeki eşya ve duvardaki resimler bunu kullanır
static var _words := {}                 ## data/inspectables.json
static var _looks := {}                 ## her şeye kaç kez bakıldı

var hand: Node3D                        ## eşyanın asıldığı düğüm
var stage: DKItemStage
var choices: Array = []                 ## {"id", "text", "rose", "done"}

var _blur := ColorRect.new()
var _face := Control.new()
var _name: Label
var _line: Label
var _reply: Label
var _hint: Label
var _shown := 0.0
var _open := false
var _spin := Basis.IDENTITY             ## oyuncunun verdiği dönüş
var _speed := Vector2.ZERO              ## bırakınca sönen dönüş hızı
var _zoom := 1.0
var _zoom_goal := 1.0
var _dragging := false
var _dragged := 0.0
var _hover := -1
var _age := 0.0
var _sure := ""                         ## ikinci tık bekleyen seçenek
var _time := 0.0


func _init() -> void:
	layer = 8
	visible = false


func _ready() -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/blur.gdshader")
	_blur.material = material
	_blur.size = DKItemStage.LAYOUT
	_blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_blur)
	stage = DKItemStage.new(28.0, false)
	add_child(stage)
	stage.camera.position = Vector3(0, 0, DISTANCE)
	stage.lamp(Vector3(-0.35, 0.45, 0.5), Color(1.0, 0.86, 0.68), 1.5, 2.2)
	stage.lamp(Vector3(0.5, 0.1, 0.35), Color(0.62, 0.74, 1.0), 0.5, 1.6)
	stage.lamp(Vector3(0.1, 0.3, -0.5), Color(0.75, 0.85, 1.0), 0.8, 1.6)
	hand = Node3D.new()
	stage.add_child(hand)
	add_child(stage.picture)
	_face.size = DKItemStage.LAYOUT
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.draw.connect(_draw_choices)
	add_child(_face)
	_name = DKItemStage.words(_face, Rect2(TEXT_X, 130, TEXT_WIDE, 18), 13)
	_line = DKItemStage.words(_face, Rect2(TEXT_X, 149, TEXT_WIDE, 60), 9)
	_reply = DKItemStage.words(_face, Rect2(130, 304, 380, 26), 11)
	_reply.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint = DKItemStage.words(_face, Rect2(0, 342, 640, 12), 8, Color(1, 1, 1, 0.8))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


## İncelenebilen şeyin adı ve cümleleri: "pictures" ya da "home".
static func words_of(group: String, id: String) -> Array:
	if _words.is_empty():
		_words = JSON.parse_string(FileAccess.get_file_as_string("res://data/inspectables.json"))
	return _words[group].get(id, [])


## Bakınca "Ad: incele" yazan, tıklanınca ele alınan şey. at, size ve yaw üst düğüme göredir.
static func offer_look(parent: Node3D, group: String, id: String, at: Vector3, box: Vector3, yaw := 0.0) -> DKInteractable:
	var title: String = words_of(group, id)[0]
	var item := DKInteractable.create(parent, at, box, func() -> String: return TranslationServer.translate("%s: incele") % TranslationServer.translate(title))
	item.name = "Look_" + id
	item.rotation.y = yaw
	item.collision_layer = DKInteractable.TALK_LAYER
	item.used.connect(func(_steps: int) -> void: look_at_thing(group, id))
	return item


static func look_at_thing(group: String, id: String) -> void:
	if current == null or current.is_open():
		return
	var said := words_of(group, id)
	var seen: int = _looks.get(id, 0)
	_looks[id] = seen + 1
	var model := DKItemModels.picture_sheet(id, current.hand) if group == "pictures" else DKItemModels.build(id, current.hand)
	current.hold(model, said[0], said[1 + seen % (said.size() - 1)], [], 0.0 if group == "pictures" else 0.2)


func is_open() -> bool:
	return _open


## model, hand düğümünün altında kurulmuş olmalı. tilt: yatan eşya bize doğru kaldırılır.
func hold(model: Node3D, title: String, line: String, options: Array = [], tilt := 0.0) -> void:
	for child in hand.get_children():
		if child != model:
			hand.remove_child(child)
			child.queue_free()
	var box := DKItemModels.bounds(model)
	model.position = -box.get_center()
	var pivot := Node3D.new()
	hand.add_child(pivot)
	model.reparent(pivot, false)
	pivot.rotation.x = tilt
	pivot.scale = Vector3.ONE * SIZE / maxf(box.get_longest_axis_size(), 0.01)
	_name.text = tr(title)
	_line.text = tr(line)
	_reply.text = ""
	_spin = Basis.IDENTITY
	_speed = Vector2(26.0, 0.0)            # eline alırken hafifçe döner
	_zoom = 1.0
	_zoom_goal = 1.0
	_age = 0.0
	_dragging = false
	_hover = -1
	_open = true
	visible = true
	offer(options)
	opened.emit()


func offer(options: Array) -> void:
	choices = options
	_sure = ""
	_hint.text = tr("Sürükle: çevir · Tekerlek: yaklaştır · Esc: yerine koy")
	_layout()


## Yolcunun cevabı; altta, tırnak içinde.
func reply(who: String, text: String) -> void:
	_reply.text = "%s: “%s”" % [who, text]


func release() -> void:
	if _open:
		_open = false
		put_back.emit()


## Seçim, test ve klavye için de. sure isteyen seçenek ikinci basışta geçerli olur.
func choose(id: String) -> void:
	for option in choices:
		if option["id"] != id or option.get("done", false):
			continue
		if option.has("sure") and _sure != id:
			_sure = id
			return
		_sure = ""
		if id == "back":
			release()
		else:
			chosen.emit(id)
		return


func _layout() -> void:
	_name.position.y = 118.0 if choices.is_empty() else 86.0
	_line.position.y = _name.position.y + 27.0


func _choice_rect(index: int) -> Rect2:
	return Rect2(TEXT_X, 186.0 + index * ROW, TEXT_WIDE, ROW)


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	_age += delta
	_shown = move_toward(_shown, 1.0 if _open else 0.0, delta / (RISE if _open else 0.2))
	if _shown <= 0.0 and not _open:
		visible = false
		for child in hand.get_children():
			hand.remove_child(child)
			child.queue_free()
		return
	var eased := 1.0 - pow(1.0 - _shown, 3.0)
	(_blur.material as ShaderMaterial).set_shader_parameter("amount", smoothstep(0.0, 1.0, _shown))
	if not _dragging:
		_speed *= exp(-4.0 * delta)
		_turn(_speed * delta * 6.0)
	_zoom = lerpf(_zoom, _zoom_goal, 1.0 - exp(-10.0 * delta))
	var idle := Basis.from_euler(Vector3(sin(_time * 0.7) * 0.02, sin(_time * 0.5) * 0.035, 0))
	hand.transform = Transform3D((idle * _spin).scaled(Vector3.ONE * lerpf(0.72, 1.0, eased) * _zoom), REST + Vector3(0, -0.11 * (1.0 - eased) + sin(_time * 1.1) * 0.0012, 0))
	stage.picture.modulate.a = clampf(_shown * 2.5, 0.0, 1.0)
	_face.modulate.a = clampf(_shown * 2.0 - 1.0, 0.0, 1.0)
	_face.queue_redraw()


func _turn(by: Vector2) -> void:
	_spin = (Basis(Vector3.UP, by.x * TURN_SPEED) * Basis(Vector3.RIGHT, by.y * TURN_SPEED) * _spin).orthonormalized()


func _input(event: InputEvent) -> void:
	if not _open or not visible:
		return
	if event is InputEventMouseMotion:
		get_viewport().set_input_as_handled()
		_hover = -1
		for i in choices.size():
			if _choice_rect(i).has_point(event.position):
				_hover = i
		if _dragging:
			_dragged += event.relative.length()
			_turn(event.relative)
			_speed = _speed.lerp(event.relative, 0.5)
	elif event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
		_button(event)
	elif event is InputEventKey:
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo:
			match event.physical_keycode:
				KEY_ESCAPE, KEY_E, KEY_SPACE:
					release()
				KEY_1, KEY_2, KEY_3, KEY_4:
					var index: int = event.physical_keycode - KEY_1
					if index < choices.size():
						choose(choices[index]["id"])


func _button(event: InputEventMouseButton) -> void:
	match event.button_index:
		MOUSE_BUTTON_LEFT:
			if event.pressed:
				for i in choices.size():
					if _choice_rect(i).has_point(event.position):
						choose(choices[i]["id"])
						return
				_sure = ""
				_dragging = true
				_dragged = 0.0
				_speed = Vector2.ZERO
			elif _dragging:
				_dragging = false
				if _dragged < 3.0 and _age > PAUSE_BEFORE_CLICK and choices.is_empty():
					release()
		MOUSE_BUTTON_RIGHT:
			if event.pressed and _age > PAUSE_BEFORE_CLICK:
				release()
		MOUSE_BUTTON_WHEEL_UP:
			_zoom_goal = minf(_zoom_goal + 0.12, 1.7)
		MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_goal = maxf(_zoom_goal - 0.12, 0.7)


## Kutusuz seçenekler: solda ince bir çizgi, üstüne gelince yazı sağa kayar.
func _draw_choices() -> void:
	for i in choices.size():
		var option: Dictionary = choices[i]
		var rect := _choice_rect(i)
		var hovered: bool = _hover == i and not option.get("done", false)
		var color := ROSE if option.get("rose", false) else Color.WHITE
		if option.get("done", false):
			color.a = 0.45
		_face.draw_line(rect.position + Vector2(0, 2), rect.position + Vector2(0, ROW - 2), Color(1, 1, 1, 1.0 if hovered else 0.6), 1.25)
		var text := tr(option["sure"] if _sure == option["id"] else option["text"])
		var at := rect.position + Vector2(20.0 if hovered else 13.0, 13.5)
		_face.draw_string_outline(DKType.TEXT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color(0, 0, 0, 0.5 * color.a))
		_face.draw_string(DKType.TEXT, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, color)
