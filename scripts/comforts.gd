class_name DKComforts
extends Node3D
## Makinistin eşyaları: kabin sandalyesi, bardaklık ve kupa, sigara köşesi, çay kahve demlikleri,
## tuvalet ve duvardaki harita. Ayarlar data/days_config.json train.comforts içindedir.

signal notice(text: String)
signal map_requested

const CONSOLE_Y := 0.9
const HOLDER := Vector3(-1.42, CONSOLE_Y, -8.0)
## Aşağıdaki üçünün ilk yeri; oyuncu sağ tıkla alıp konsolun üstünde başka yere koyabilir.
const ASHTRAY := Vector3(0.44, CONSOLE_Y, -7.98)
const PACK := Vector3(0.6, CONSOLE_Y, -8.04)
const LIGHTER := Vector3(0.72, CONSOLE_Y, -7.95)
const LAYOUT := "user://kabin.cfg"
const DESKTOP := Rect2(-1.6, -8.28, 3.2, 0.36)     ## konsolun eşya konabilen üstü (x, z)
const TAKEN: Array[Rect2] = [                        ## defter, bardaklık, kol, eğimli konsol, radyo
	Rect2(0.89, -8.19, 0.46, 0.32), Rect2(-1.5, -8.08, 0.16, 0.16), Rect2(0.13, -8.15, 0.22, 0.3), Rect2(-1.26, -8.6, 1.36, 0.74), Rect2(0.26, -8.6, 0.54, 0.42)]
const ITEM_SIZE := {"ashtray": 0.08, "pack": 0.045, "lighter": 0.035}   ## yarıçap
const CHAIR := Vector3(-0.58, 0, -7.32)
const SEATED_EYE := 1.4              ## sandalye yüksekçedir: göstergelerin üstünden ray görünür
const TOILET := Vector3(-1.15, 0, -3.15)
const SINK := Vector3(-1.25, 0, -2.34)
const POTS := {"kahve": Vector3(-1.42, 0.945, -1.96), "çay": Vector3(-1.42, 0.945, -1.64)}
const WALL_MAP := Vector3(-0.8, 1.45, 2.765)
const WALL_MAP_SIZE := Vector2(1.6, 0.9)
const RELIEF_PER_SECOND := 0.16
const LAYER := DKTrainCar.INSIDE
const MAX_THROWN := 40

var need := 0.25               ## tuvalet ihtiyacı, 0..1
var cigarettes := 20
var butts := 0
var on_toilet := false
var mug_home := true           ## kupa bardaklıkta
var hands: DKHandItems
var chart: DKRouteChart        ## duvardaki harita

var _config: Dictionary = {}
var _player: DKPlayerController
var _mug: Node3D               ## bardaklıktaki kopya
var _pack_sticks: Array[Node3D] = []
var _butt_nodes: Array[Node3D] = []
var _table_lighter: Node3D
var _thrown: Array[Dictionary] = []   ## yere atılan sigaralar: {"node", "outside"}
var _items := {}               ## yeri değişebilen eşyalar: ad -> Node3D
var _moving := ""              ## elle taşınan eşya
var _moved_from := Vector3.ZERO
var _wall_viewport: SubViewport
var _drawn_km := -1.0
var _warned := false
var _relieved := false
var _water := AudioStreamPlayer3D.new()
var _pour_sound := DKPlaceholderSounds.pour()
var _flush_sound := DKPlaceholderSounds.flush()
var _tap_sound := DKPlaceholderSounds.tap()
var _stream_sound := DKPlaceholderSounds.toilet()


func setup(data: DKDataLoader, player: DKPlayerController, marks: DKRouteMarks) -> void:
	_config = data.days_config["train"]["comforts"]
	_player = player
	cigarettes = int(_config["cigarettes_per_pack"])
	_water.volume_db = -8.0
	add_child(_water)
	var mug_print := DKPrintFace.texture(self, "mug", _config["mug_slogan"])
	hands = DKHandItems.new()
	player.camera.add_child(hands)
	hands.setup(DKHandItems.make_mug(mug_print, DKHandItems.LAYERS))
	hands.sips_per_mug = int(_config["sips_per_mug"])
	hands.sipped.connect(func(_drink: String) -> void: need = minf(need + float(_config["need_per_sip"]), 1.0))
	hands.notice.connect(notice.emit)
	player.clicked_nothing.connect(hands.click)
	player.stood_up.connect(func() -> void:
		on_toilet = false
		_water.stop())
	_build_chair()
	_build_mug(mug_print)
	_build_smoking()
	_build_pots()
	_build_toilet()
	_build_wall_map(data, marks)


func _process(delta: float) -> void:
	if _moving != "":
		_drag_item()
	if _player == null:
		return
	if on_toilet:
		if need > 0.0:
			need = maxf(need - RELIEF_PER_SECOND * delta, 0.0)
		elif not _relieved:
			_relieved = true
			notice.emit("Rahatladın. Yürüyerek kalk, sifonu çekmeyi unutma.")
		return
	need = minf(need + float(_config["need_per_minute"]) / 60.0 * delta, 1.0)
	if need >= float(_config["need_warning"]) and not _warned:
		_warned = true
		notice.emit("Tuvalete gitsen iyi olur.")
	elif need < 0.4:
		_warned = false


## Duvardaki haritayı trenin yeriyle günceller; yalnızca bir şey değişince yeniden çizer.
func show_position(km: float, calls: Array) -> void:
	if absf(km - _drawn_km) < 0.25 and chart.calls == calls:
		return
	_drawn_km = km
	chart.km = km
	chart.calls = calls
	_redraw_wall_map()


func _redraw_wall_map() -> void:
	chart.queue_redraw()
	_wall_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _use_water(sound: AudioStream, at: Vector3) -> void:
	_water.stream = sound
	_water.position = at
	_water.play()


# --- Kabin ---

func _build_chair() -> void:
	var box := DKGreybox.new(self, LAYER)
	var leather := DKGreybox.paint(Color(0.3, 0.13, 0.1), 0.08)
	var metal := DKGreybox.paint(DKTrainCar.DARK)
	box.box("chair", leather, CHAIR + Vector3(0, 0.5, 0), Vector3(0.44, 0.09, 0.42))
	box.box("chair", leather, CHAIR + Vector3(0, 0.84, 0.21), Vector3(0.42, 0.5, 0.06), true, Vector3(-0.12, 0, 0))
	box.box("chair", metal, CHAIR + Vector3(0, 0.24, 0), Vector3(0.08, 0.46, 0.08), false)
	box.box("chair", metal, CHAIR + Vector3(0, 0.02, 0), Vector3(0.4, 0.04, 0.4), false)
	for x in [-0.25, 0.25]:
		box.box("chair", metal, CHAIR + Vector3(x, 0.68, 0.02), Vector3(0.05, 0.04, 0.3), false)
	box.finish()
	var seat := DKInteractable.create(self, CHAIR + Vector3(0, 0.75, 0.08), Vector3(0.46, 0.66, 0.44), func() -> String:
		return "" if _player.seated else "Makinist sandalyesi: otur")
	seat.used.connect(func(_steps: int) -> void:
		if not _player.seated:
			sit_down()
			notice.emit(tr("Yürüyerek kalkarsın.")))


func sit_down() -> void:
	_player.sit(Vector3(CHAIR.x, 0.02, CHAIR.z + 0.02), 0.0, SEATED_EYE, Vector3(0.6, 0.02, CHAIR.z))


func _build_mug(mug_print: Texture2D) -> void:
	var brass := DKGreybox.paint(DKTrainCar.BRASS, 0.03, 0.01)
	var base := DKHandItems.cylinder(0.052, 0.056, 0.012, brass, LAYER, 14)
	base.position = HOLDER + Vector3(0, 0.006, 0)
	add_child(base)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.043
	torus.outer_radius = 0.05
	torus.rings = 16
	torus.ring_segments = 4
	ring.mesh = torus
	ring.material_override = brass
	ring.layers = LAYER
	ring.position = HOLDER + Vector3(0, 0.032, 0)
	add_child(ring)
	var posts := DKGreybox.new(self, LAYER)
	for i in 3:
		var angle := TAU * i / 3.0 + 0.5
		posts.box("holder", brass, HOLDER + Vector3(cos(angle) * 0.05, 0.018, sin(angle) * 0.05), Vector3(0.007, 0.036, 0.007), false)
	posts.finish()
	_mug = DKHandItems.make_mug(mug_print, LAYER)
	_mug.position = HOLDER + Vector3(0, 0.013 + DKHandItems.MUG_HEIGHT * 0.5, 0)
	_mug.rotation.y = PI * 1.25 - 0.18        # yazı makinist koltuğuna bakar
	add_child(_mug)
	var spot := DKInteractable.create(self, HOLDER + Vector3(0, 0.07, 0), Vector3(0.14, 0.14, 0.14), func() -> String:
		return "Kupa: al" if mug_home else "Bardaklık: kupayı bırak")
	spot.used.connect(_use_holder)


func _use_holder(_steps: int) -> void:
	if hands.busy:
		return
	if hands.right_taken:
		notice.emit("Sağ elin dolu. Önce tabancayı çekmeceye bırak.")
		return
	mug_home = not mug_home
	hands.take_mug(not mug_home)
	_mug.visible = mug_home
	DKHandItems.set_liquid(_mug, hands.drink, hands.fill)
	if not mug_home and hands.fill > 0.02:
		notice.emit("Boşluğa bakıp sol tık: yudum al.")
	elif not mug_home:
		notice.emit("Kupa boş. Çay kahve köşesi tuvaletin arkasında.")


func _build_smoking() -> void:
	# Küllük: dökme cam, içinde izmaritler
	var tray := _movable("ashtray", ASHTRAY)
	var glass := DKGreybox.paint(Color(0.24, 0.3, 0.27), 0.05, 0.01)
	var box := DKGreybox.new(tray, LAYER)
	box.box("ashtray", glass, Vector3(0, 0.005, 0), Vector3(0.12, 0.01, 0.12), false)
	for side in [-1, 1]:
		box.box("ashtray", glass, Vector3(side * 0.054, 0.016, 0), Vector3(0.012, 0.032, 0.12), false)
		box.box("ashtray", glass, Vector3(0, 0.016, side * 0.054), Vector3(0.12, 0.032, 0.012), false)
	box.box("ashtray", DKGreybox.paint(Color(0.4, 0.39, 0.38), 0.2, 0.004), Vector3(0, 0.011, 0), Vector3(0.09, 0.004, 0.09), false)
	box.finish()
	for i in 6:
		var butt := Node3D.new()
		butt.position = Vector3(0.024 * cos(i * 2.1), 0.02 + i * 0.002, 0.024 * sin(i * 2.1))
		butt.rotation = Vector3(0, i * 1.3, 0.25)
		butt.visible = false
		tray.add_child(butt)
		_stick(butt, 0.012)
		_butt_nodes.append(butt)
	_item_spot("ashtray", Vector3(0, 0.05, 0), Vector3(0.14, 0.1, 0.14), func() -> String:
		return "Küllük: sigarayı söndür" if hands.has_cigarette else "Küllük", _use_ashtray)

	# Kırmızı paket: açık ağzından sarı filtreler görünür
	var label := StandardMaterial3D.new()
	label.albedo_texture = DKPrintFace.texture(self, "pack", _config["cigarette_brand"])
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var pack := _movable("pack", PACK)
	pack.rotation = Vector3(0, 0.25, 0)
	var body := DKGreybox.new(pack, LAYER)
	body.box("pack", DKGreybox.paint(Color(0.62, 0.1, 0.09), 0.04, 0.01), Vector3(0, 0.041, 0), Vector3(0.056, 0.082, 0.023), false)
	body.finish()
	var front := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.055, 0.0815)
	front.mesh = quad
	front.material_override = label
	front.layers = LAYER
	front.position = Vector3(0, 0.041, 0.0119)
	pack.add_child(front)
	for i in 3:
		var stick := Node3D.new()
		stick.position = Vector3(-0.014 + i * 0.012, 0.086 + i * 0.003, 0)
		stick.rotation.z = PI * 0.5
		pack.add_child(stick)
		_stick(stick, 0.0)
		_pack_sticks.append(stick)
	_item_spot("pack", Vector3(0, 0.055, 0), Vector3(0.09, 0.12, 0.07), func() -> String:
		if hands.has_cigarette:
			return "Kırmızı sigara paketi"
		return tr("Kırmızı sigara paketi: bir tane al (%d)") % cigarettes if cigarettes > 0 else "Kırmızı sigara paketi: boş", _use_pack)

	var lighter := _movable("lighter", LIGHTER)
	lighter.rotation.y = -0.3
	_table_lighter = DKHandItems.make_lighter(LAYER)
	lighter.add_child(_table_lighter)
	_item_spot("lighter", Vector3(0, 0.035, 0), Vector3(0.08, 0.09, 0.07), func() -> String:
		return "Çakmak: sigarayı yak" if hands.has_cigarette and not hands.lit and hands.paper > 0.0 else "Çakmak: çak", _use_lighter)
	_load_layout()


func _use_ashtray() -> void:
	if not hands.has_cigarette or hands.busy:
		return
	hands.drop_cigarette()
	butts += 1
	_show_butts()


func _show_butts() -> void:
	for i in _butt_nodes.size():
		_butt_nodes[i].visible = i < butts


## Kayda giren hâl. Eldeki kupa bardaklığa bırakılmış, yanan sigara bitmiş sayılır.
func state() -> Dictionary:
	return {"need": need, "cigarettes": cigarettes, "butts": butts, "drink": hands.drink, "fill": hands.fill}


func restore(saved: Dictionary) -> void:
	need = saved["need"]
	cigarettes = saved["cigarettes"]
	butts = saved["butts"]
	_show_butts()
	_show_pack()
	hands.drink = saved["drink"]
	hands.set_fill(saved["fill"])
	DKHandItems.set_liquid(_mug, hands.drink, hands.fill)


## Sigarayı ya da izmariti yere atar. İçerideki izmaritler durur, peronda ve karda kalanlar tren kalkınca geride kalır.
func throw_cigarette() -> void:
	if not hands.has_cigarette or hands.busy:
		return
	var was_lit := hands.lit
	var from := hands.cigarette_position()
	hands.drop_cigarette()
	var eye := _player.camera.global_position
	var ahead := -_player.global_basis.z
	var space := get_world_3d().direct_space_state
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + ahead * 0.9, 1, [_player.get_rid()]))
	var over: Vector3 = wall["position"] - ahead * 0.12 if not wall.is_empty() else eye + ahead * 0.8
	var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(over, over + Vector3.DOWN * 4.0, 1, [_player.get_rid()]))
	var goal: Vector3 = ground["position"] + Vector3(0, 0.006, 0) if not ground.is_empty() else over + Vector3.DOWN * 1.6
	var outside := absf(goal.x) > DKTrainCar.HALF or goal.y < -0.1
	var butt := Node3D.new()
	add_child(butt)
	butt.global_position = from
	butt.scale = Vector3.ONE * 1.7      # yerde de seçilsin
	_stick(butt, 0.006 + 0.05 * hands.paper, 1 if outside else LAYER)
	if was_lit:
		var ember := DKHandItems.cylinder(0.005, 0.005, 0.005, DKGreybox.glow(Color(1.0, 0.36, 0.08)), 1 if outside else LAYER, 6)
		ember.rotation.z = PI * 0.5
		ember.position.x = 0.02 + 0.05 * hands.paper
		butt.add_child(ember)
		get_tree().create_timer(9.0, false).timeout.connect(func() -> void:
			if is_instance_valid(ember):
				ember.queue_free())
	var tween := butt.create_tween()
	tween.tween_method(func(x: float) -> void:
		butt.global_position = from.lerp(goal, x) + Vector3(0, 0.25 * sin(PI * x) * (1.0 - x), 0)
		butt.rotation = Vector3(0, x * 7.0, x * TAU * 2.0), 0.0, 1.0, 0.5)
	_thrown.append({"node": butt, "outside": outside})
	if _thrown.size() > MAX_THROWN:
		_thrown.pop_front()["node"].queue_free()


func thrown_count() -> int:
	return _thrown.size()


## Tren yola çıktı: dışarıya atılanlar geride kalır.
func leave_outside() -> void:
	for item in _thrown:
		if item["outside"]:
			item["node"].queue_free()
	_thrown = _thrown.filter(func(item: Dictionary) -> bool: return not item["outside"])


func _use_pack() -> void:
	if hands.has_cigarette or cigarettes <= 0 or hands.busy:
		return
	cigarettes -= 1
	hands.take_cigarette()
	_show_pack()
	notice.emit("Çakmakla yak.")


func _show_pack() -> void:
	for i in _pack_sticks.size():
		_pack_sticks[i].visible = i < cigarettes


func _use_lighter() -> void:
	if hands.busy:
		return
	hands.strike()
	_table_lighter.visible = false
	get_tree().create_timer(1.75, false).timeout.connect(func() -> void: _table_lighter.visible = true)


# --- Eşyaların yerini değiştirme ---

func _movable(id: String, at: Vector3) -> Node3D:
	var item := Node3D.new()
	item.position = at
	add_child(item)
	_items[id] = item
	return item


## Sol tık eşyayı kullanır, sağ tık yerinden kaldırır.
func _item_spot(id: String, at: Vector3, size: Vector3, prompt: Callable, action: Callable) -> void:
	var spot := DKInteractable.create(_items[id], at, size, func() -> String: return tr("%s · Sağ tık: yerini değiştir") % tr(prompt.call()))
	spot.used.connect(func(steps: int) -> void:
		if steps > 0:
			action.call()
		else:
			lift(id))


func item_position(id: String) -> Vector3:
	return _items[id].position


func is_moving() -> bool:
	return _moving != ""


func lift(id: String) -> void:
	if _moving != "" or hands.busy:
		return
	_moving = id
	_moved_from = _items[id].position
	_player.carrying = _drop_item
	notice.emit("Konsolda yer seç. Sol tık: koy · Sağ tık: vazgeç")


## Oyuncu tıkladı: sol tık (+1) koyar, sağ tık (-1) eski yerine bırakır.
func _drop_item(steps: int) -> void:
	var item: Node3D = _items[_moving]
	if steps < 0:
		item.position = _moved_from
	item.position.y = CONSOLE_Y
	_moving = ""
	_player.carrying = Callable()
	notice.emit("")
	_save_layout()


## Eşya, bakılan noktayı konsolun üstünde izler. Dolu yerlerin üstünden geçerken son boş yerde bekler.
func _drag_item() -> void:
	var item: Node3D = _items[_moving]
	var eye := _player.camera.global_position
	var gaze := -_player.camera.global_basis.z
	if eye.distance_to(item.global_position) > 2.6:
		_drop_item(-1)
		return
	item.position.y = CONSOLE_Y + 0.025
	if gaze.y > -0.05:
		return
	var at := eye + gaze * ((CONSOLE_Y - eye.y) / gaze.y)
	var spot := Vector2(at.x, at.z).clamp(DESKTOP.position, DESKTOP.end)
	if spot.distance_to(Vector2(at.x, at.z)) < 0.35 and is_free(_moving, spot):
		item.position.x = spot.x
		item.position.z = spot.y


func is_free(id: String, spot: Vector2) -> bool:
	var size: float = ITEM_SIZE[id]
	if not DESKTOP.grow(0.001).has_point(spot):
		return false
	if TAKEN.any(func(area: Rect2) -> bool: return area.grow(size).has_point(spot)):
		return false
	for other in _items:
		var place: Vector3 = _items[other].position
		if other != id and Vector2(place.x, place.z).distance_to(spot) < size + float(ITEM_SIZE[other]):
			return false
	return true


func _save_layout() -> void:
	var file := ConfigFile.new()
	for id in _items:
		file.set_value("items", id, Vector2(_items[id].position.x, _items[id].position.z))
	file.save(LAYOUT)


func _load_layout() -> void:
	var file := ConfigFile.new()
	if file.load(LAYOUT) != OK:
		return
	for id in _items:
		var spot: Variant = file.get_value("items", id, null)
		if spot is Vector2 and is_free(id, spot):
			_items[id].position = Vector3(spot.x, CONSOLE_Y, spot.y)


## Sarı filtreli sigara, X boyunca. paper_length 0 ise yalnızca filtre görünür.
func _stick(root: Node3D, paper_length: float, layers := LAYER) -> void:
	var filter := DKHandItems.cylinder(0.0046, 0.0046, 0.022, DKGreybox.paint(Color(0.82, 0.58, 0.15), 0.05, 0.003), layers, 6)
	filter.rotation.z = PI * 0.5
	root.add_child(filter)
	if paper_length > 0.0:
		var ash := DKHandItems.cylinder(0.0044, 0.0044, paper_length, DKGreybox.paint(Color(0.62, 0.6, 0.57), 0.2, 0.003), layers, 6)
		ash.rotation.z = PI * 0.5
		ash.position.x = 0.011 + paper_length * 0.5
		root.add_child(ash)


# --- Çay kahve ---

func _build_pots() -> void:
	for drink in POTS:
		var at: Vector3 = POTS[drink]
		var is_tea: bool = drink == "çay"
		var enamel := DKGreybox.paint(Color(0.16, 0.24, 0.36) if is_tea else Color(0.42, 0.13, 0.1), 0.05, 0.015)
		var metal := DKGreybox.paint(Color(0.5, 0.5, 0.48) if is_tea else DKTrainCar.BRASS, 0.05, 0.015)
		var pot := Node3D.new()
		pot.position = at
		add_child(pot)
		var parts := [[0.085, 0.095, 0.13, 0.065, metal], [0.055, 0.07, 0.11, 0.185, enamel]] if is_tea else [[0.055, 0.085, 0.22, 0.11, enamel]]
		for part in parts:
			var piece := DKHandItems.cylinder(part[0], part[1], part[2], part[4], LAYER, 10)
			piece.position.y = part[3]
			pot.add_child(piece)
		var top := 0.24 if is_tea else 0.22
		var detail := DKGreybox.new(pot, LAYER)
		detail.box("lid", metal, Vector3(0, top + 0.004, 0), Vector3(0.09, 0.012, 0.09), false)
		detail.box("lid", DKGreybox.paint(DKTrainCar.DARK), Vector3(0, top + 0.02, 0), Vector3(0.022, 0.022, 0.022), false)
		detail.box("spout", enamel, Vector3(0.09, top - 0.05, 0), Vector3(0.09, 0.022, 0.024), false, Vector3(0, 0, 0.6))
		detail.box("grip", DKGreybox.paint(DKTrainCar.DARK), Vector3(0, top - 0.06, -0.105), Vector3(0.022, 0.11, 0.022), false)
		detail.box("grip", DKGreybox.paint(DKTrainCar.DARK), Vector3(0, top - 0.015, -0.085), Vector3(0.022, 0.02, 0.05), false)
		detail.finish()
		var steam := DKHandItems.make_smoke(10, 0.014, 2.6)
		steam.layers = LAYER
		steam.position = Vector3(0.12, top, 0)
		pot.add_child(steam)
		var name_text: String = "Çay demliği" if is_tea else "Kahve demliği"
		var spot := DKInteractable.create(self, at + Vector3(0, 0.13, 0), Vector3(0.24, 0.28, 0.28), func() -> String:
			return tr("%s: kupayı doldur") % tr(name_text) if hands.has_mug else tr("%s · Kupan kabindeki bardaklıkta") % tr(name_text))
		spot.used.connect(_pour.bind(drink, pot))


func _pour(_steps: int, drink: String, pot: Node3D) -> void:
	if not hands.has_mug or hands.busy:
		return
	if hands.fill > 0.9 and hands.drink == drink:
		notice.emit("Kupa dolu.")
		return
	hands.busy = true
	hands.pour(drink)
	_use_water(_pour_sound, pot.position)
	var tween := create_tween()
	tween.tween_property(pot, "rotation:z", -0.45, 0.25)
	tween.tween_interval(1.05)
	tween.tween_property(pot, "rotation:z", 0.0, 0.25)
	tween.tween_callback(func() -> void:
		hands.busy = false
		notice.emit(tr("Kupa %s dolu. Boşluğa bakıp sol tık: yudum al.") % tr(drink)))


# --- Tuvalet ---

func _build_toilet() -> void:
	var china := DKGreybox.paint(Color(0.74, 0.74, 0.7), 0.04)
	var metal := DKGreybox.paint(Color(0.45, 0.46, 0.46), 0.05)
	var wood := DKGreybox.paint(Color(0.3, 0.2, 0.13))
	var bowl := DKHandItems.cylinder(0.2, 0.13, 0.4, china, LAYER, 10)
	bowl.position = TOILET + Vector3(0, 0.2, 0.02)
	add_child(bowl)
	var seat := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.12
	ring.outer_radius = 0.21
	ring.rings = 12
	ring.ring_segments = 4
	seat.mesh = ring
	seat.scale.y = 0.4
	seat.material_override = wood
	seat.layers = LAYER
	seat.position = TOILET + Vector3(0, 0.42, 0.02)
	add_child(seat)
	var hole := DKHandItems.cylinder(0.125, 0.125, 0.004, DKGreybox.paint(Color(0.1, 0.13, 0.15)), LAYER, 10)
	hole.position = TOILET + Vector3(0, 0.402, 0.02)
	add_child(hole)
	var box := DKGreybox.new(self, LAYER)
	box.box("tank", china, TOILET + Vector3(0, 1.65, -0.27), Vector3(0.4, 0.28, 0.18), false)
	box.box("tank", metal, TOILET + Vector3(0, 0.95, -0.33), Vector3(0.035, 1.12, 0.035), false)
	box.box("chain", metal, TOILET + Vector3(0.24, 1.42, -0.24), Vector3(0.01, 0.42, 0.01), false)
	box.box("chain", wood, TOILET + Vector3(0.24, 1.18, -0.24), Vector3(0.03, 0.08, 0.03), false)
	box.box("roll", DKGreybox.paint(Color(0.8, 0.77, 0.7)), Vector3(-1.68, 0.8, -2.8), Vector3(0.1, 0.11, 0.12), false)
	# Lavabo, musluk, ayna
	box.box("sink", china, SINK + Vector3(0, 0.82, 0), Vector3(0.46, 0.05, 0.22), false)
	for x in [-0.21, 0.21]:
		box.box("sink", china, SINK + Vector3(x, 0.87, -0.05), Vector3(0.04, 0.06, 0.3), false)
	box.box("sink", china, SINK + Vector3(0, 0.87, -0.19), Vector3(0.46, 0.06, 0.03), false)
	box.box("sink", china, SINK + Vector3(0, 0.82, -0.1), Vector3(0.42, 0.03, 0.18), false)
	box.box("sink", china, SINK + Vector3(0, 0.4, 0.02), Vector3(0.12, 0.8, 0.12), false)
	box.box("tap", metal, SINK + Vector3(0, 0.95, 0.06), Vector3(0.03, 0.14, 0.03), false)
	box.box("tap", metal, SINK + Vector3(0, 1.01, 0.0), Vector3(0.025, 0.025, 0.13), false)
	box.box("mirror", metal, SINK + Vector3(0, 1.45, 0.1), Vector3(0.44, 0.52, 0.015), false)
	box.box("mirror", DKGreybox.glow(Color(0.42, 0.47, 0.47)), SINK + Vector3(0, 1.45, 0.09), Vector3(0.38, 0.46, 0.006), false)
	box.finish()
	var bowl_spot := DKInteractable.create(self, TOILET + Vector3(0, 0.25, 0), Vector3(0.42, 0.5, 0.5), func() -> String:
		return "" if _player.seated else "Tuvalet: otur")
	bowl_spot.used.connect(func(_steps: int) -> void: use_toilet())
	var chain := DKInteractable.create(self, TOILET + Vector3(0.14, 1.4, -0.24), Vector3(0.6, 0.62, 0.2), func() -> String: return "Sifon: çek")
	chain.used.connect(func(_steps: int) -> void: _use_water(_flush_sound, TOILET))
	var sink := DKInteractable.create(self, SINK + Vector3(0, 0.9, 0), Vector3(0.46, 0.3, 0.32), func() -> String: return "Lavabo: elini yıka")
	sink.used.connect(func(_steps: int) -> void: _use_water(_tap_sound, SINK + Vector3(0, 0.9, 0)))


func use_toilet() -> void:
	if _player.seated:
		return
	if need < 0.1:
		notice.emit("Şimdilik gerek yok.")
		return
	on_toilet = true
	_relieved = false
	_player.sit(Vector3(TOILET.x, 0.02, TOILET.z + 0.02), PI, 1.15, Vector3(-0.4, 0.02, -2.75))
	_use_water(_stream_sound, TOILET)


# --- Duvardaki harita ---

func _build_wall_map(data: DKDataLoader, marks: DKRouteMarks) -> void:
	_wall_viewport = DKType.print_viewport(DKRouteChart.CHART_SIZE, 2)
	_wall_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	chart = DKRouteChart.new()
	chart.data = data
	chart.marks = marks
	chart.corner_text = "MV-761 İDARESİ"
	chart.footer = "Onaylı nüsha. Haritada olmayan yer yoktur."
	_wall_viewport.add_child(chart)
	add_child(_wall_viewport)
	marks.changed.connect(_redraw_wall_map)
	var material := StandardMaterial3D.new()
	material.albedo_texture = _wall_viewport.get_texture()
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	material.emission_enabled = true
	material.emission_texture = material.albedo_texture
	material.emission_energy_multiplier = 0.3
	var sheet := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = WALL_MAP_SIZE
	sheet.mesh = quad
	sheet.material_override = material
	sheet.layers = LAYER
	sheet.position = WALL_MAP + Vector3(0, 0, -0.012)
	sheet.rotation.y = PI
	add_child(sheet)
	var frame := DKGreybox.new(self, LAYER)
	var wood := DKGreybox.paint(Color(0.27, 0.19, 0.13))
	for y in [-1, 1]:
		frame.box("frame", wood, WALL_MAP + Vector3(0, y * (WALL_MAP_SIZE.y * 0.5 + 0.02), -0.005), Vector3(WALL_MAP_SIZE.x + 0.08, 0.04, 0.03), false)
	for x in [-1, 1]:
		frame.box("frame", wood, WALL_MAP + Vector3(x * (WALL_MAP_SIZE.x * 0.5 + 0.02), 0, -0.005), Vector3(0.04, WALL_MAP_SIZE.y, 0.03), false)
	frame.finish()
	var spot := DKInteractable.create(self, WALL_MAP, Vector3(WALL_MAP_SIZE.x, WALL_MAP_SIZE.y, 0.05), func() -> String: return "Hat haritası: aç, işaretle")
	spot.used.connect(func(_steps: int) -> void: map_requested.emit())
