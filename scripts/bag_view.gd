class_name DKBagView
extends CanvasLayer
## Masada açılan bavul: içi gerçek eşya dolu. Üstte duran giysiler altındakileri örter; tıklayınca kenara konur.
## Eşyaya tıklayınca ele alınır (DKInspectView). Kaçak eşya ilk ele alındığında sormak ve askerlere haber vermek seçilebilir.
##   bag.open(passenger, {"kazak": "Yün kazak", …})

signal closed
signal found(item: String)              ## kaçak eşya ilk kez ele alındı
signal reported(item: String)
signal asked(item: String)

const LIFT := 0.55                      ## bavulun gelişi
const LID_TIME := 0.85
const PACK_TIME := 0.2                  ## kapanırken kenardaki giysilerin içeri girişi
const FADE := 0.4
const REACH_ASIDE := 0.32               ## kenara konan giysinin uzaklığı
const TABLE := Color(0.33, 0.22, 0.14)

var bag: DKBagModel
var stage: DKItemStage
var hand: DKInspectView
var ring := DKAimRing.new()
var things: Array = []                  ## {"id", "node", "home", "packed", "aside", "cover", "hidden", "box"}; packed: bavul kapalıyken durduğu yer
var held := -1
var passenger := {}

var _config := {}
var _blur := ColorRect.new()
var _hint: Label
var _holder := Node3D.new()
var _moving: Tween                      ## açılış ya da kapanış
var _settling: Tween                    ## yerine konan eşya
var _open := false
var _ready_to_search := false
var _shown := 0.0
var _hover := -2                        ## eşyanın sırası, -1 astar, -2 hiçbiri
var _mouse := Vector2(320, 180)
var _lining_felt := false


func setup(config: Dictionary, inspect: DKInspectView) -> void:
	_config = config
	hand = inspect
	hand.chosen.connect(_on_chosen)
	hand.put_back.connect(_on_put_back)


func _init() -> void:
	layer = 7
	visible = false


func _ready() -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/blur.gdshader")
	_blur.material = material
	_blur.size = DKItemStage.LAYOUT
	_blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_blur)
	stage = DKItemStage.new(38.0, true)
	add_child(stage)
	stage.camera.look_at_from_position(Vector3(0, 0.86, 0.6), Vector3(0, 0.055, 0.0))
	stage.lamp(Vector3(-0.42, 0.85, 0.32), Color(1.0, 0.83, 0.6), 1.25, 2.6, true)
	stage.lamp(Vector3(0.7, 0.5, 0.3), Color(0.6, 0.72, 1.0), 0.45, 1.8)
	var table := Node3D.new()
	stage.add_child(table)
	var tools := DKItemModels.new()
	tools.root = table
	tools._box = DKGreybox.new(table, 1)
	for i in 7:
		tools.block(TABLE.lightened(0.05 * (i % 3)), Vector3(0, -0.012, -0.55 + i * 0.17), Vector3(2.4, 0.024, 0.167), 0.003, Vector3.ZERO, 0.0, 0.1)
	tools._box.finish()
	stage.add_child(_holder)
	add_child(stage.picture)
	add_child(ring)
	_hint = DKItemStage.words(self, Rect2(0, 342, 640, 12), 8, Color(1, 1, 1, 0.8))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func is_open() -> bool:
	return _open


func is_searchable() -> bool:
	return _open and _ready_to_search and held < 0


## contents: passenger["bag"] = {"kind", "items", "hidden", "aside"}
func open(owner_passenger: Dictionary) -> void:
	passenger = owner_passenger
	var contents: Dictionary = passenger["bag"]
	for child in _holder.get_children():
		_holder.remove_child(child)
		child.queue_free()
	things.clear()
	bag = DKBagModel.create(contents["kind"], str(passenger.get("id", "")))
	_holder.add_child(bag)
	_pack(contents)
	held = -1
	_hover = -2
	_lining_felt = false
	_ready_to_search = false
	_open = true
	visible = true
	_hint.text = tr("Tık: eline al · Sağ tık ya da Esc: kapat")
	_holder.position = Vector3(0, 0.0, 0.7)
	bag.open_amount = 0.0
	var tween := _new_move()
	tween.tween_property(_holder, "position", Vector3.ZERO, LIFT).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(bag, "open_amount", 1.0, LID_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	# Daha önce kenara konmuş giysiler kapak açılınca yine kenara çıkar
	var out := things.filter(func(thing: Dictionary) -> bool: return thing["aside"])
	if not out.is_empty():
		tween.tween_method(_glide.bind(_places(out, "home")), 0.0, 1.0, 0.2)
	tween.tween_callback(func() -> void: _ready_to_search = true)


func _pack(contents: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([passenger.get("id", ""), "pack"])
	var slots := range(6)
	var hidden := str(contents.get("hidden", ""))
	var high := bag.floor_y
	var covers: Array = []
	var count: int = contents["items"].filter(func(id: String) -> bool: return DKItemModels.COVERS.has(id)).size()
	var first := -1.0 if rng.randf() < 0.5 else 1.0
	var order: Array = contents["items"].duplicate()
	order.sort_custom(func(a: String, b: String) -> bool: return is_banned(a) and not is_banned(b))
	for id in order:
		var node := DKItemModels.build(id, bag.contents, passenger)
		var box := DKItemModels.bounds(node)
		var cover: bool = DKItemModels.COVERS.has(id)
		var thing := {"id": id, "node": node, "cover": cover, "hidden": id == hidden, "aside": false, "box": box}
		things.append(thing)
		if cover:
			covers.append(thing)
			continue
		if thing["hidden"]:
			node.visible = false
			thing["home"] = Transform3D(Basis.IDENTITY, Vector3.ZERO)
			thing["packed"] = thing["home"]
			continue
		var place := Transform3D(Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)), bag.slot(_take_slot(slots, first if count > 0 and is_banned(id) else 0.0, rng)))
		if box.size.y > 0.115:
			# Uzun eşya yatırılır
			place.basis = place.basis * Basis(Vector3.RIGHT, -PI * 0.5)
		var room := minf(1.0, 0.148 / maxf(box.size.x, box.size.z if box.size.y <= 0.115 else box.size.y))
		place.basis = place.basis.scaled(Vector3.ONE * room)
		var turned := Transform3D(place.basis, Vector3.ZERO) * box
		place.origin -= Vector3(turned.get_center().x, turned.position.y, turned.get_center().z)
		place = _inside(place, box)
		node.transform = place
		thing["home"] = place
		thing["packed"] = place
		high = maxf(high, bag.floor_y + turned.size.y)
	# Giysiler en üste serilir; bir tanesi bavulun yarısını örter
	for i in covers.size():
		var box: AABB = covers[i]["box"]
		var side := first if i % 2 == 0 else -first
		var place := Transform3D(Basis(Vector3.UP, rng.randf_range(-0.08, 0.08)), Vector3(side * (DKBagModel.INSIDE.x * 0.5 - box.size.x * 0.5), high + 0.002 + 0.02 * (i / 2), 0))
		place = _inside(place, box)
		covers[i]["home"] = place
		covers[i]["packed"] = place
		covers[i]["side"] = side
		covers[i]["row"] = i / 2
		covers[i]["node"].transform = place
	for thing in covers:
		if contents.get("aside", []).has(thing["id"]):
			thing["aside"] = true
			thing["home"] = _aside(thing)
	_press_down()


## Dönmüş eşyanın ucu bavulun duvarından çıkmasın diye içeri kaydırılır.
func _inside(place: Transform3D, box: AABB) -> Transform3D:
	var turned := place * box
	var half := DKBagModel.INSIDE * 0.5 - Vector2.ONE * 0.004
	place.origin.x += maxf(-half.x - turned.position.x, 0.0) - maxf(turned.end.x - half.x, 0.0)
	place.origin.z += maxf(-half.y - turned.position.z, 0.0) - maxf(turned.end.z - half.y, 0.0)
	return place


## Bavula içeride ne olduğunu bildirir: kapak kapanırken onları bastırır.
func _press_down() -> void:
	var boxes: Array[AABB] = []
	for thing in things:
		if not thing["hidden"]:
			boxes.append((thing["packed"] as Transform3D) * (thing["box"] as AABB))
	bag.packed = boxes


func _new_move() -> Tween:
	if _moving != null:
		_moving.kill()
	if _settling != null:
		_settling.kill()
	_moving = create_tween()
	return _moving


func _places(moved: Array, where: String) -> Array:
	return moved.map(func(thing: Dictionary) -> Array: return [thing["node"], thing["node"].transform, thing[where]])


## Eşyaları bavulun kenarının üstünden geçirerek taşır. places: [düğüm, nereden, nereye]
func _glide(amount: float, places: Array) -> void:
	for place in places:
		place[0].transform = (place[1] as Transform3D).interpolate_with(place[2], smoothstep(0.0, 1.0, amount)).translated(Vector3(0, 0.14 * sin(PI * amount), 0))


## side verilirse o yandaki boş göz seçilir: yasak eşya giysinin altında kalır.
func _take_slot(slots: Array, side: float, rng: RandomNumberGenerator) -> int:
	var able := slots.filter(func(i: int) -> bool: return side == 0.0 or signf(i % 3 - 1.0) == side)
	if able.is_empty():
		able = slots
	var out: int = able[rng.randi() % able.size()]
	slots.erase(out)
	return out


func _aside(thing: Dictionary) -> Transform3D:
	var side: float = thing.get("side", 1.0)
	var row: int = thing.get("row", 0)      # aynı yana ikinci giysi: alttakinin ucu görünür kalsın
	return Transform3D(Basis(Vector3.UP, side * 0.35).scaled(Vector3.ONE * 0.86), Vector3(side * (DKBagModel.INSIDE.x * 0.5 + REACH_ASIDE * 0.55), 0.002 + 0.03 * row, 0.13 - 0.16 * row))


func close() -> void:
	if not _open:
		return
	if hand.is_open():
		hand.release()
	_open = false
	_ready_to_search = false
	ring.aim("")
	# Kenardaki ve havadaki eşya önce içeri girer, kapak sonra kapanır
	var tween := _new_move()
	var out := things.filter(func(thing: Dictionary) -> bool: return not thing["hidden"] and not thing["node"].transform.is_equal_approx(thing["packed"]))
	if not out.is_empty():
		tween.tween_method(_glide.bind(_places(out, "packed")), 0.0, 1.0, PACK_TIME)
		_shown = 1.0 + PACK_TIME / FADE
	tween.tween_property(bag, "open_amount", 0.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(_holder, "position", Vector3(0, 0, 0.75), 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	closed.emit()


func is_banned(id: String) -> bool:
	return _config["banned"].has(id)


## index: things içindeki sıra; -1 kapağın astarı.
func pick(index: int) -> void:
	if not is_searchable():
		return
	if index == -1:
		_feel_lining()
		return
	var thing: Dictionary = things[index]
	held = index
	ring.aim("")
	ring.visible = false
	thing["node"].visible = false
	var id: String = thing["id"]
	var model := DKItemModels.build(id, hand.hand, passenger)
	var box: AABB = thing["box"]
	var flat := box.size.y < minf(box.size.x, box.size.z) * 0.6
	var options: Array = []
	if is_banned(id):
		passenger["bag"]["found"] = true
		found.emit(id)
		options = _options()
	hand.hold(model, _config["items"][id], _config["notes"].get(id, ""), options, 1.05 if flat else 0.25)


func _options() -> Array:
	return [{"id": "ask", "text": "Bunu sor", "done": passenger["bag"].get("asked", 0) >= 2},
		{"id": "report", "text": "Askerlere haber ver", "sure": "Eminsen bir daha bas", "rose": true},
		{"id": "back", "text": "Yerine koy"}]


func _feel_lining() -> void:
	_lining_felt = true
	for i in things.size():
		if things[i]["hidden"]:
			things[i]["hidden"] = false
			passenger["bag"]["hidden"] = ""
			things[i]["home"] = Transform3D(Basis(Vector3.UP, 0.2), Vector3(0.02, bag.floor_y + 0.1, 0.05))
			things[i]["packed"] = _inside(things[i]["home"], things[i]["box"])
			_press_down()
			pick(i)
			return
	_hint.text = tr("Astarın altı boş.")


func _on_chosen(id: String) -> void:
	if held < 0:
		return
	var item: String = things[held]["id"]
	match id:
		"ask":
			asked.emit(item)
			hand.offer(_options())
		"report":
			hand.release()
			reported.emit(item)
			close()


func _on_put_back() -> void:
	if held < 0:
		return
	var thing: Dictionary = things[held]
	held = -1
	ring.visible = true
	var node: Node3D = thing["node"]
	node.visible = true
	if thing["cover"]:
		if not thing["aside"]:
			thing["aside"] = true
			if not passenger["bag"].has("aside"):
				passenger["bag"]["aside"] = []
			passenger["bag"]["aside"].append(thing["id"])
		thing["home"] = _aside(thing)
	var home: Transform3D = thing["home"]
	node.transform = home.translated(Vector3(0, 0.14, 0.05))
	_settling = create_tween()
	_settling.tween_property(node, "transform", home, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if not visible:
		return
	_shown = move_toward(_shown, 1.0 if _open else 0.0, delta / FADE)
	if _shown <= 0.0 and not _open:
		visible = false
		return
	(_blur.material as ShaderMaterial).set_shader_parameter("amount", smoothstep(0.0, 1.0, _shown))
	stage.picture.modulate.a = smoothstep(0.0, 0.7, _shown)
	_hint.modulate.a = _shown
	_hover = thing_at(_mouse) if is_searchable() else -2
	ring.center = _mouse
	if _hover >= 0:
		ring.aim(tr(_config["items"][things[_hover]["id"]]))
	elif _hover == -1:
		ring.aim(tr("Astar: yokla"))
	else:
		ring.aim("")


## Farenin altındaki eşya; en yakın olan kazanır. Astar -1, boşluk -2.
func thing_at(at: Vector2) -> int:
	var ray := stage.ray(at)
	var best := -2
	var nearest := INF
	for i in things.size():
		var node: Node3D = things[i]["node"]
		if not node.visible:
			continue
		var far := _hit(node, things[i]["box"], ray)
		if far < nearest:
			nearest = far
			best = i
	if bag.lining != null and not _lining_felt:
		var far := _hit(bag.lining, AABB(Vector3(-0.15, -0.01, -0.09), Vector3(0.3, 0.02, 0.18)), ray)
		if far < nearest:
			best = -1
	return best


func _hit(node: Node3D, box: AABB, ray: Array) -> float:
	var inverse := node.global_transform.affine_inverse()
	var from: Vector3 = inverse * (ray[0] as Vector3)
	var hit: Variant = box.grow(0.004).intersects_ray(from, inverse.basis * (ray[1] as Vector3))
	return INF if hit == null else (node.global_transform * (hit as Vector3)).distance_to(ray[0])


func _input(event: InputEvent) -> void:
	if not _open or hand.is_open():
		return
	if event is InputEventMouseMotion:
		_mouse = event.position
	elif event is InputEventMouseButton:
		get_viewport().set_input_as_handled()
		_mouse = event.position
		if not event.pressed:
			return
		if event.button_index == MOUSE_BUTTON_RIGHT:
			close()
		elif event.button_index == MOUSE_BUTTON_LEFT and is_searchable():
			var index := thing_at(_mouse)
			if index > -2:
				ring.press()
				pick(index)
	elif event is InputEventKey:
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo and event.physical_keycode in [KEY_ESCAPE, KEY_E, KEY_SPACE]:
			close()
