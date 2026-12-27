class_name DKShop
extends Node3D
## Kasabada içine girilen dükkân: vitrini, çanlı kapısı, tezgâhı, rafları, içindekiler. Kabuğu burada, eşyası DKShopRooms içindedir.
## Düğümün yüzü (+Z) sokağa bakar, içerisi -Z'dir; x = 0 cephenin ortası, y = 0 sokaktır.
## Kendi ışık katmanı salonunkidir (DKStationHall.LAYER). Oyuncu uzaktayken içi çizilmez, vitrin yalnızca parlar.

const LAYER := DKStationHall.LAYER
const TALL := 3.0
const FACE := 2.9                          ## cephe panosunun boyu
const FLOOR := 0.04
const DOOR := Vector2(0.98, 2.16)
const NEAR := 17.0                         ## bundan uzakta içi kurulmuş ama gizlidir
const SWING := 1.5

static var _ring: AudioStreamWAV           ## bütün kapıların ortak çanı

var kind := ""
var id := ""
var wide := 3.4
var deep := 5.5
var counter := AABB()                      ## bakınca alışverişin başladığı yer, dükkânın koordinatında
var cast: Array = []                       ## içeridekiler: {"role", "at", "yaw", "mode", "name", "lines", "look"}
var exhibits: Array = []                   ## {"id", "at", "size"}
var people: Array[DKFigure] = []
var furnished := false
var paint: Array = []                      ## duvar, lambri, döşeme rengi; boşsa odanın kendi rengi
var locked := false:                       ## kilitliyse kapı açılmaz, içerisi karanlıktır
	set = _set_locked
var stirring: Array[Callable] = []         ## her karede saniye ile çağrılanlar

var _inside := Node3D.new()
var _blind: MeshInstance3D                 ## uzaktan görünen parlak cam
var _leaf := Node3D.new()
var _door_x := 0.0
var _open := 0.0
var _bar: DKInteractable                   ## kilitli kapının önündeki engel
var _shown := true
var _bell := AudioStreamPlayer3D.new()


static func create(parent: Node3D, spot: Transform3D, config: Dictionary) -> DKShop:
	var shop := DKShop.new()
	shop.transform = spot
	shop.kind = str(config["inside"])
	shop.id = str(config.get("id", shop.kind))
	shop.name = "Shop_" + shop.id
	shop.wide = float(config.get("width", 3.4))
	shop.deep = float(config.get("depth", 5.5))
	shop.paint = config.get("paint", [])
	parent.add_child(shop)
	shop._front(Color(str(config["color"])), str(config["sign"]))
	shop.add_child(shop._inside)
	shop._show_inside(false)
	return shop


## İçini kurar; oyuncu kasabaya yaklaşınca gar sırayla çağırır, tren gara girerken takılma olmasın.
func furnish() -> void:
	if furnished:
		return
	furnished = true
	DKShopRooms.new(self, _inside).build(kind)


## Cephe: panonun içinde vitrin ve kapı boşluğu. Sokağın ışığını alır, arkası içeriden görünür.
func _front(color: Color, title: String) -> void:
	_door_x = wide * 0.5 - 0.68
	var glass := Vector2(-wide * 0.5 + 0.28, _door_x - DOOR.x * 0.5 - 0.22)
	var holes := [[glass.x, glass.y, 0.72, 2.2], [_door_x - DOOR.x * 0.5, _door_x + DOOR.x * 0.5, 0.0, DOOR.y]]
	var out := DKGreybox.new(self)
	var wood := DKGreybox.paint(color.darkened(0.35))
	for part in out._wall_parts(Vector2(-wide * 0.5, wide * 0.5), Vector2(0, FACE), holes):
		var rect: Rect2 = part
		out.box("front", wood, Vector3(rect.get_center().x, rect.get_center().y, 0.04), Vector3(rect.size.x, rect.size.y, 0.14))
	var trim := DKGreybox.paint(color.lightened(0.12))
	for x in [glass.x, (glass.x + glass.y) * 0.5, glass.y] if glass.y - glass.x > 1.6 else [glass.x, glass.y]:
		out.box("front", trim, Vector3(x, 1.46, 0.1), Vector3(0.06, 1.54, 0.06), false)
	for y in [0.72, 1.9, 2.2]:
		out.box("front", trim, Vector3((glass.x + glass.y) * 0.5, y, 0.1), Vector3(glass.y - glass.x + 0.06, 0.05, 0.07), false)
	out.box("front", DKGreybox.paint(DKStationBuilder.SNOW), Vector3((glass.x + glass.y) * 0.5, 0.755, 0.13), Vector3(glass.y - glass.x, 0.03, 0.08), false)
	out.box("front", DKGreybox.paint(color), Vector3(0, 2.62, 0.16), Vector3(wide, 0.5, 0.12), false)
	out.box("front", DKGreybox.paint(DKStationBuilder.SNOW), Vector3(0, 2.9, 0.17), Vector3(wide + 0.06, 0.06, 0.2), false)
	out.box("front", DKGreybox.paint(Color(0.45, 0.44, 0.42)), Vector3(_door_x, 0.025, 0.42), Vector3(1.2, 0.05, 0.62), false)
	out.box("frontglass", DKGreybox.glow(Color(1.0, 0.84, 0.55, 0.09)), Vector3((glass.x + glass.y) * 0.5, 1.46, 0.05), Vector3(glass.y - glass.x, 1.48, 0.015), false)
	out.finish()
	var solid := StaticBody3D.new()      # vitrin camı
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(glass.y - glass.x, 1.5, 0.08)
	shape.position = Vector3((glass.x + glass.y) * 0.5, 1.46, 0.04)
	solid.add_child(shape)
	add_child(solid)
	_blind = MeshInstance3D.new()
	var pane := QuadMesh.new()
	pane.size = Vector2(glass.y - glass.x, 1.48)
	_blind.mesh = pane
	_blind.position = Vector3((glass.x + glass.y) * 0.5, 1.46, -0.02)
	_blind.material_override = DKDaylight.lamp(Color(0.8, 0.56, 0.28), Color(0.34, 0.33, 0.3))
	_blind.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_blind)
	DKType.sign_label(self, title, Vector3(0, 2.62, 0.235), 0.0, DKType.fit(title, 0.024, wide - 0.3), Color(0.94, 0.9, 0.76))
	# Kapı kanadı içeri açılır, yaklaşınca kendiliğinden
	_leaf.position = Vector3(_door_x + DOOR.x * 0.5, 0, 0.0)
	add_child(_leaf)
	var leaf := DKGreybox.new(_leaf)
	var panel := DKGreybox.paint(color.darkened(0.15))
	leaf.box("leaf", panel, Vector3(-DOOR.x * 0.5, 0.42, 0), Vector3(DOOR.x - 0.03, 0.78, 0.05), false)
	leaf.box("leaf", panel, Vector3(-DOOR.x * 0.5, 2.04, 0), Vector3(DOOR.x - 0.03, 0.2, 0.05), false)
	for x in [-0.07, -DOOR.x + 0.07]:
		leaf.box("leaf", panel, Vector3(x, 1.4, 0), Vector3(0.12, 1.2, 0.05), false)
	leaf.box("leafglass", DKGreybox.glow(Color(1.0, 0.84, 0.55, 0.12)), Vector3(-DOOR.x * 0.5, 1.38, 0), Vector3(DOOR.x - 0.26, 1.14, 0.012), false)
	for way in [-1, 1]:
		leaf.box("leaf", DKGreybox.paint(Color(0.68, 0.54, 0.26)), Vector3(-DOOR.x + 0.1, 1.02, way * 0.05), Vector3(0.05, 0.14, 0.05), false)
	leaf.finish()
	if _ring == null:
		_ring = DKPlaceholderSounds.shop_bell()
	_bell.stream = _ring
	_bell.volume_db = -14.0
	_bell.max_distance = 14.0
	_bell.position = Vector3(_door_x, 2.2, -0.2)
	add_child(_bell)


## Kapının önü, dükkânın koordinatında.
func doorstep() -> Vector3:
	return Vector3(_door_x, 0, 0.95)


func contains(point: Vector3) -> bool:
	var at := point - Vector3(0, FLOOR, 0)
	return absf(at.x) < wide * 0.5 and at.z < 0.02 and at.z > -deep and at.y > -0.5 and at.y < TALL


func _show_inside(on: bool) -> void:
	if _shown == on:
		return
	_shown = on
	_inside.visible = on
	_blind.visible = not on
	for figure in people:
		figure.visible = on
		figure.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


func _set_locked(value: bool) -> void:
	locked = value
	if _bar != null:
		_bar.queue_free()
		_bar = null
	_blind.material_override = DKGreybox.paint(Color(0.07, 0.08, 0.1)) if value else DKDaylight.lamp(Color(0.8, 0.56, 0.28), Color(0.34, 0.33, 0.3))
	if value:
		_bar = DKInteractable.create(self, Vector3(_door_x, DOOR.y * 0.5, 0.0), Vector3(DOOR.x, DOOR.y, 0.12), func() -> String: return "Kapı kilitli, içerisi karanlık")


## cast içindeki key ile anılan kişi; içi kurulmadıysa ya da yoksa null.
func person(key: String) -> DKFigure:
	for figure in people:
		if is_instance_valid(figure) and figure.get_meta("key", "") == key:
			return figure
	return null


func add_person(figure: DKFigure) -> void:
	people.append(figure)
	figure.visible = _shown
	figure.process_mode = Node.PROCESS_MODE_INHERIT if _shown else Node.PROCESS_MODE_DISABLED


## viewer: kamera, dükkânın koordinatında.
func update(viewer: Vector3, time: float, delta: float) -> void:
	_show_inside(furnished and not locked and Vector2(viewer.x, viewer.z).length() < NEAR + maxf(wide, deep) * 0.5)
	if not _shown:
		return
	for act in stirring:
		act.call(time)
	var away := Vector2(viewer.x - _door_x, viewer.z).length()
	var goal := 1.0 if away < 1.45 else 0.0
	if _open == 0.0 and goal > 0.0:
		_bell.play()
	_open = move_toward(_open, goal, delta * 2.4)
	_leaf.rotation.y = SWING * smoothstep(0.0, 1.0, _open)
