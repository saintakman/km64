class_name DKShopRooms
extends RefCounted
## Dükkânların içi. Her oda _room_<ad>() ile kurulur: eşya kutu ve silindirdendir, içindekiler shop.cast'a yazılır,
## kişileri DKStation doğurur. x sağ, y yukarı, -z içeri. Sözler data/towns.json "rooms" içindedir.

const F := DKShop.FLOOR
const WOOD := Color(0.4, 0.27, 0.16)
const DARK := Color(0.22, 0.15, 0.1)
const BRASS := Color(0.7, 0.54, 0.24)
const IRON := Color(0.24, 0.24, 0.26)
const SWITCHMAN := {"model": "sofor", "dye": Color(0.7, 0.72, 0.9)}      ## çay evinde de lojmanda da aynı adam
const WHITE := Color(0.78, 0.76, 0.7)

static var stock_day := 1                 ## günün tarihi: devlet mağazasının rafı siyasete göre dolar

var shop: DKShop
var box: DKGreybox
var root: Node3D
var w := 0.0                               ## yarı en
var d := 0.0                               ## derinlik


func _init(owner: DKShop, inside: Node3D) -> void:
	shop = owner
	root = inside
	box = DKGreybox.new(inside, DKShop.LAYER)
	w = shop.wide * 0.5
	d = shop.deep


func build(kind: String) -> void:
	call("_room_" + kind)
	box.finish()


# --- Parçalar ---

func _p(color: Color) -> StandardMaterial3D:
	return DKGreybox.paint(color)


func _b(color: Color, at: Vector3, size: Vector3, solid := false, turn := Vector3.ZERO, section := "room") -> void:
	box.box(section, _p(color), at + Vector3(0, F, 0), size, solid, turn)


func _tube(color: Color, foot: Vector3, radius: float, tall: float, top := -1.0, turn := Vector3.ZERO, sides := 10) -> void:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius if top < 0.0 else top
	mesh.height = tall
	mesh.radial_segments = sides
	mesh.rings = 1
	box.add_mesh("room", _p(color), mesh, Transform3D(Basis.from_euler(turn), foot + Vector3(0, F, 0) + Basis.from_euler(turn) * Vector3(0, tall * 0.5, 0)))


func _ball(color: Color, at: Vector3, radius: float, squash := Vector3.ONE) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 6
	box.add_mesh("room", _p(color), mesh, Transform3D(Basis.from_scale(squash), at + Vector3(0, F, 0)))


## Görünmeyen engel: eşyanın içinden geçilmez.
func _stop(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position = at + Vector3(0, F, 0)
	body.add_child(shape)
	root.add_child(body)


## Duvarlar, döşeme, tavan, lambri. panel: lambrinin boyu.
func _shell(wall: Color, dado: Color, ground: Color, panel := 1.1, ceiling := Color(0.62, 0.58, 0.5)) -> void:
	var tall := DKShop.TALL
	if not shop.paint.is_empty():      # aynı oda başka kasabada başka boyadadır
		wall = Color(str(shop.paint[0]))
		dado = Color(str(shop.paint[1]))
		ground = Color(str(shop.paint[2]))
	for side in [-1, 1]:
		_b(wall, Vector3(side * (w + 0.05), tall * 0.5, -d * 0.5), Vector3(0.1, tall, d), true, Vector3.ZERO, "wall%d" % side)
		_b(dado, Vector3(side * (w - 0.012), panel * 0.5, -d * 0.5), Vector3(0.024, panel, d), false, Vector3.ZERO, "wall%d" % side)
		_b(dado.darkened(0.25), Vector3(side * (w - 0.02), panel, -d * 0.5), Vector3(0.04, 0.05, d), false, Vector3.ZERO, "wall%d" % side)
	_b(wall, Vector3(0, tall * 0.5, -d - 0.05), Vector3(w * 2.0 + 0.2, tall, 0.1), true, Vector3.ZERO, "back")
	_b(dado, Vector3(0, panel * 0.5, -d + 0.012), Vector3(w * 2.0, panel, 0.024), false, Vector3.ZERO, "back")
	_b(dado.darkened(0.25), Vector3(0, panel, -d + 0.02), Vector3(w * 2.0, 0.05, 0.04), false, Vector3.ZERO, "back")
	_b(ceiling, Vector3(0, tall + 0.04, -d * 0.5), Vector3(w * 2.0 + 0.1, 0.08, d + 0.1), false, Vector3.ZERO, "ceiling")
	box.box("floor", _p(ground), Vector3(0, F - 0.03, -d * 0.5 - 0.02), Vector3(w * 2.0 + 0.1, 0.06, d + 0.06), false)
	_stop(Vector3(0, -F - 0.25, -d * 0.5), Vector3(w * 2.0 + 0.2, 0.5, d + 0.2))      # basılan yer sokakla aynı düzeyde: eşikte takılmaz
	var boards := ceili(w * 2.0 / 0.3)
	for i in boards:
		if i % 2 == 0:
			_b(ground.darkened(0.12), Vector3(-w + 0.15 + i * w * 2.0 / boards, 0.002, -d * 0.5), Vector3(w * 2.0 / boards - 0.02, 0.006, d - 0.04), false, Vector3.ZERO, "floor")
	# Cephenin içe bakan yüzü
	var door := w - 0.68
	var glass := Vector2(-w + 0.28, door - DKShop.DOOR.x * 0.5 - 0.22)
	for part in box._wall_parts(Vector2(-w, w), Vector2(0, tall), [[glass.x, glass.y, 0.72, 2.2], [door - DKShop.DOOR.x * 0.5, door + DKShop.DOOR.x * 0.5, 0.0, DKShop.DOOR.y]]):
		var rect: Rect2 = part
		_b(wall, Vector3(rect.get_center().x, rect.get_center().y, -0.05), Vector3(rect.size.x, rect.size.y, 0.03), false, Vector3.ZERO, "front")
	_b(dado.lightened(0.1), Vector3((glass.x + glass.y) * 0.5, 0.7, -0.14), Vector3(glass.y - glass.x, 0.04, 0.2), false, Vector3.ZERO, "front")


func _lamp(at: Vector3, color := Color(1.0, 0.8, 0.52), energy := 1.5, reach := 5.0, shade := Color(0.2, 0.3, 0.26)) -> void:
	var cord := DKShop.TALL - at.y
	_b(IRON, Vector3(at.x, at.y + cord * 0.5, at.z), Vector3(0.015, cord, 0.015))
	_tube(shade, at, 0.2, 0.14, 0.05)
	box.box("lampglow", DKGreybox.glow(color.lerp(Color.WHITE, 0.4)), at + Vector3(0, F - 0.03, 0), Vector3(0.1, 0.08, 0.1), false)
	_light(at - Vector3(0, 0.2, 0), color, energy, reach)


func _light(at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.position = at + Vector3(0, F, 0)
	light.light_cull_mask = DKShop.LAYER
	root.add_child(light)
	return light


## Duvara asılı yazı levhası. yaw: 0 kapıya, PI içeriye, ±PI/2 yan duvardan karşıya bakar.
func _placard(words: String, at: Vector3, size: Vector2, yaw: float, ink := Color(0.92, 0.88, 0.76), paper := Color(0.5, 0.12, 0.1), frame := true) -> void:
	var spot := Transform3D(Basis(Vector3.UP, yaw), at + Vector3(0, F, 0))
	var sheet := (Basis(Vector3.UP, yaw) * Vector3(size.x, size.y, 0.02)).abs()
	if frame:
		box.box("placard", _p(ink.darkened(0.25)), spot * Vector3(0, 0, 0.008), (Basis(Vector3.UP, yaw) * Vector3(size.x + 0.05, size.y + 0.05, 0.016)).abs(), false)
	box.box("placard", _p(paper), spot * Vector3(0, 0, 0.018), sheet, false)
	var lines := words.split("\n")
	var unit := minf(size.y / lines.size() * 0.034, 0.02)
	for line in lines:
		unit = DKType.fit(line, unit, size.x - 0.1)
	DKType.sign_label(root, words, spot * Vector3(0, 0, 0.034), yaw, unit, ink).layers = DKShop.LAYER


func _poster(id: String, at: Vector3, yaw: float, width := 0.62) -> void:
	DKPoster.hang(root, id, at + Vector3(0, F, 0), yaw, width, DKShop.LAYER)


## Tezgâh; önünde durulup konuşulur.
func _counter(at: Vector3, size: Vector3, color: Color, top: Color, panels := 0) -> void:
	_b(color, at + Vector3(0, size.y * 0.5, 0), size, true)
	_b(top, at + Vector3(0, size.y + 0.02, 0.02), Vector3(size.x + 0.04, 0.05, size.z + 0.1))
	_b(color.darkened(0.35), at + Vector3(0, 0.06, size.z * 0.5 + 0.005), Vector3(size.x, 0.12, 0.012))
	for i in panels:
		_b(color.lightened(0.1), at + Vector3(-size.x * 0.5 + size.x * (i + 0.5) / panels, size.y * 0.54, size.z * 0.5 + 0.008), Vector3(size.x / panels - 0.12, size.y * 0.62, 0.016))


## Alışverişin yapıldığı kutu.
func _deal(at: Vector3, size: Vector3) -> void:
	shop.counter = AABB(at + Vector3(0, F, 0) - size * 0.5, size)


## Raf ünitesi; stock(yer, eni, sıra) her gözü doldurur. facing: 0 kapıya, 1 sağa, -1 sola bakar.
func _shelves(at: Vector3, long: float, levels: int, low: float, gap: float, stock: Callable, facing := 0, color := WOOD, deep := 0.3) -> void:
	var turn := Basis(Vector3.UP, facing * PI * 0.5)
	var tall := low + gap * levels
	var put := func(tint: Color, spot: Vector3, size: Vector3) -> void: _b(tint, at + turn * spot, (turn * size).abs(), false, Vector3.ZERO, "shelf%d%d" % [int(at.x * 3.0), int(at.z * 3.0)])
	put.call(color.darkened(0.3), Vector3(0, tall * 0.5, -deep * 0.5 + 0.01), Vector3(long, tall, 0.02))
	for side in [-1, 1]:
		put.call(color, Vector3(side * long * 0.5, tall * 0.5, 0), Vector3(0.04, tall, deep))
	for i in levels + 1:
		put.call(color.lightened(0.05), Vector3(0, low + gap * i, 0), Vector3(long, 0.03, deep))
	for level in levels:
		stock.call(func(x: float, z := 0.0, y := 0.0) -> Vector3: return at + turn * Vector3(x, low + gap * level + 0.015 + y, z), long - 0.12, level)
	_stop(at + Vector3(0, tall * 0.5, 0), (turn * Vector3(long, tall, deep)).abs())


func _bottle(at: Vector3, color: Color, tall := 0.28) -> void:
	_tube(color, at, 0.036, tall * 0.62, -1.0, Vector3.ZERO, 7)
	_tube(color, at + Vector3(0, tall * 0.62, 0), 0.034, tall * 0.16, 0.013, Vector3.ZERO, 7)
	_tube(color.lightened(0.1), at + Vector3(0, tall * 0.76, 0), 0.013, tall * 0.24, -1.0, Vector3.ZERO, 6)


func _jar(at: Vector3, color: Color, tall := 0.17) -> void:
	_tube(color, at, 0.055, tall, -1.0, Vector3.ZERO, 8)
	_tube(BRASS.darkened(0.2), at + Vector3(0, tall, 0), 0.05, 0.02, -1.0, Vector3.ZERO, 8)


func _loaf(at: Vector3, color: Color, long := 0.3, turn := 0.0) -> void:
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.075
	mesh.height = long
	mesh.radial_segments = 8
	mesh.rings = 3
	box.add_mesh("room", _p(color), mesh, Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.FORWARD, PI * 0.5), at + Vector3(0, F + 0.06, 0)))


func _table(at: Vector3, size: Vector3, color := WOOD, round_top := false) -> void:
	if round_top:
		_tube(color, at + Vector3(0, size.y - 0.04, 0), size.x * 0.5, 0.04, -1.0, Vector3.ZERO, 14)
		_tube(IRON, at, 0.03, size.y - 0.04)
		_tube(IRON, at, 0.2, 0.03, 0.16)
	else:
		_b(color, at + Vector3(0, size.y - 0.02, 0), Vector3(size.x, 0.04, size.z))
		for x in [-1, 1]:
			for z in [-1, 1]:
				_b(color.darkened(0.25), at + Vector3(x * (size.x * 0.5 - 0.05), size.y * 0.5 - 0.02, z * (size.z * 0.5 - 0.05)), Vector3(0.05, size.y - 0.04, 0.05))
	_stop(at + Vector3(0, size.y * 0.5, 0), Vector3(size.x, size.y, size.z))


## yaw: oturanın baktığı yön.
func _chair(at: Vector3, yaw: float, color := WOOD) -> void:
	var turn := Basis(Vector3.UP, yaw)
	for part in [[Vector3(0, 0.44, 0), Vector3(0.4, 0.04, 0.4)], [Vector3(0, 0.84, -0.19), Vector3(0.38, 0.14, 0.03)], [Vector3(0, 0.64, -0.19), Vector3(0.38, 0.06, 0.03)],
			[Vector3(-0.17, 0.46, -0.19), Vector3(0.035, 0.92, 0.035)], [Vector3(0.17, 0.46, -0.19), Vector3(0.035, 0.92, 0.035)],
			[Vector3(-0.17, 0.22, 0.17), Vector3(0.035, 0.44, 0.035)], [Vector3(0.17, 0.22, 0.17), Vector3(0.035, 0.44, 0.035)]]:
		_b(color, at + turn * part[0], part[1], false, Vector3(0, yaw, 0))


func _stool(at: Vector3, tall := 0.45) -> void:
	_tube(WOOD, at + Vector3(0, tall - 0.04, 0), 0.17, 0.04)
	for i in 3:
		var turn := TAU * i / 3.0
		_tube(DARK, at + Vector3(sin(turn) * 0.13, 0, cos(turn) * 0.13), 0.016, tall - 0.04, -1.0, Vector3.ZERO, 5)


## Kişi. sits: at oturulan yerin zemindeki noktasıdır.
func _who(role: String, at: Vector3, yaw: float, mode: String, key := "", look := {}) -> void:
	var foot := at + Vector3(0, F, 0)
	if mode in ["sit", "read", "cards", "toast"]:
		foot.y += 0.47 - (DKFigure.HIP - 0.1)
	shop.cast.append({"role": role, "at": foot, "yaw": yaw, "mode": mode, "key": key if key != "" else role, "look": look})


func _look_at(id: String, at: Vector3, size: Vector3) -> void:
	shop.exhibits.append({"id": id, "at": at + Vector3(0, F, 0), "size": size})


func _stove(at: Vector3) -> void:
	_b(IRON, at + Vector3(0, 0.5, 0), Vector3(0.5, 0.8, 0.5), true)
	_b(IRON.darkened(0.3), at + Vector3(0, 0.93, 0), Vector3(0.58, 0.05, 0.58))
	_tube(IRON, at + Vector3(0, 0.95, 0), 0.07, DKShop.TALL - 0.95)
	box.box("lampglow", DKGreybox.glow(Color(1.0, 0.45, 0.14)), at + Vector3(0, F + 0.42, 0.252), Vector3(0.26, 0.16, 0.01), false)
	for x in [-0.2, 0.2]:
		for z in [-0.2, 0.2]:
			_b(IRON, at + Vector3(x, 0.05, z), Vector3(0.05, 0.1, 0.05))
	var fire := _light(at + Vector3(0, 0.5, 0.5), Color(1.0, 0.5, 0.2), 0.8, 2.6)
	shop.stirring.append(func(time: float) -> void: fire.light_energy = 0.75 + 0.15 * sin(time * 7.0) + 0.1 * sin(time * 17.3))


# --- Odalar ---

func _room_bread() -> void:
	_shell(Color(0.74, 0.64, 0.48), Color(0.52, 0.38, 0.24), Color(0.5, 0.42, 0.34))
	var bar := -d + 2.1
	_counter(Vector3(-0.35, 0, bar), Vector3(w * 2.0 - 0.7, 0.95, 0.6), Color(0.46, 0.3, 0.18), Color(0.72, 0.68, 0.6), 4)
	_deal(Vector3(-0.35, 1.05, bar), Vector3(w * 2.0 - 0.8, 0.5, 0.7))
	_shelves(Vector3(-0.1, 0, -d + 0.2), w * 2.0 - 0.5, 4, 0.5, 0.42, func(at: Callable, long: float, level: int) -> void:
		for i in int(long / 0.34):
			if hash([level, i, 5]) % 7 != 0:      # kuyruk rafı seyreltmiş
				var crust: Color = [Color(0.5, 0.3, 0.14), Color(0.42, 0.24, 0.11), Color(0.6, 0.4, 0.2)][level % 3]
				_loaf(at.call(-long * 0.5 + 0.18 + i * 0.34), crust, 0.28, 0.12 * sin(i * 2.7)))
	# Fırın ağzı, un çuvalları, terazi
	_b(Color(0.45, 0.2, 0.15), Vector3(w - 0.3, 1.0, -d + 0.75), Vector3(0.6, 2.0, 1.1), true)
	box.box("lampglow", DKGreybox.glow(Color(1.0, 0.5, 0.16)), Vector3(w - 0.605, F + 1.05, -d + 0.75), Vector3(0.012, 0.3, 0.6), false)
	_b(IRON, Vector3(w - 0.61, 1.26, -d + 0.75), Vector3(0.03, 0.06, 0.72))
	_light(Vector3(w - 1.0, 1.1, -d + 0.8), Color(1.0, 0.55, 0.22), 0.9, 2.8)
	for i in 3:
		_ball(Color(0.7, 0.66, 0.56), Vector3(-w + 0.32 + 0.1 * i, 0.26 + 0.34 * (i / 2), -1.0 - 0.5 * (i % 2)), 0.27, Vector3(1.0, 1.15, 0.9))
	_stop(Vector3(-w + 0.35, 0.4, -1.25), Vector3(0.6, 0.8, 1.0))
	var scale_at := Vector3(-0.95, 1.0, bar)
	_b(Color(0.3, 0.42, 0.4), scale_at + Vector3(0, 0.05, 0), Vector3(0.36, 0.1, 0.24))
	_b(Color(0.3, 0.42, 0.4), scale_at + Vector3(0, 0.22, -0.06), Vector3(0.06, 0.26, 0.06))
	_tube(BRASS, scale_at + Vector3(-0.15, 0.32, 0), 0.03, 0.02, 0.11)
	_tube(BRASS, scale_at + Vector3(0.15, 0.28, 0), 0.03, 0.02, 0.11)
	for i in 3:
		_loaf(Vector3(0.2 + i * 0.26, 0.98, bar + 0.05), Color(0.62, 0.44, 0.24), 0.2, 0.5)
	_placard("GÜNDE BİR SOMUN\nKARNESİZ KOKLANMAZ", Vector3(-0.2, 2.62, -d + 0.02), Vector2(2.1, 0.44), 0.0)
	_poster("ekmek", Vector3(-w + 0.03, 1.85, -1.9), PI * 0.5)
	_lamp(Vector3(-0.9, 2.45, -1.0))
	_lamp(Vector3(-0.2, 2.35, -d + 1.4), Color(1.0, 0.78, 0.5), 1.2)
	_who("vendor", Vector3(-0.1, 0, bar - 0.75), 0.0, "vendor")
	_who("elder", Vector3(-0.75, 0, bar + 0.85), PI, "idle")
	_who("mother", Vector3(-0.8, 0, bar + 1.65), PI, "idle")


func _room_pharmacy() -> void:
	_shell(Color(0.66, 0.72, 0.68), Color(0.28, 0.42, 0.36), Color(0.56, 0.56, 0.52))
	var bar := -d + 1.9
	_counter(Vector3(-0.3, 0, bar), Vector3(w * 2.0 - 0.6, 1.0, 0.55), Color(0.3, 0.44, 0.38), Color(0.76, 0.76, 0.72), 3)
	_shelves(Vector3(0, 0, -d + 0.18), w * 2.0 - 0.3, 5, 0.4, 0.38, func(at: Callable, long: float, level: int) -> void:
		for i in int(long / 0.17):
			if hash([level, i]) % 5 != 0:
				_jar(at.call(-long * 0.5 + 0.1 + i * 0.17), [Color(0.24, 0.34, 0.3), Color(0.42, 0.26, 0.12), Color(0.72, 0.7, 0.62), Color(0.2, 0.28, 0.4)][hash([i, level, 3]) % 4], 0.13 + 0.03 * (hash([i, level]) % 4)), 0, Color(0.36, 0.44, 0.4), 0.26)
	_placard("ACI, KAYITLI İSE DİNER", Vector3(0, 2.66, -d + 0.02), Vector2(2.4, 0.32), 0.0, Color(0.94, 0.92, 0.84), Color(0.2, 0.36, 0.3))
	for piece in [Vector3(0.5, 0.14, 0.02), Vector3(0.14, 0.5, 0.02)]:
		_b(Color(0.64, 0.14, 0.12), Vector3(-w + 0.03, 2.0, -1.2), Vector3(piece.z, piece.y, piece.x))
	for i in 4:
		_jar(Vector3(-0.9 + i * 0.16, 1.05, bar), Color(0.5, 0.3, 0.14), 0.14)
	_b(WHITE, Vector3(0.35, 1.06, bar + 0.05), Vector3(0.24, 0.02, 0.18))
	_poster("sicak", Vector3(w - 0.03, 1.8, -2.1), -PI * 0.5)
	for i in 2:
		_chair(Vector3(-w + 0.3, 0, -0.9 - i * 0.55), PI * 0.5, Color(0.6, 0.6, 0.56))
	_lamp(Vector3(-0.95, 2.45, -1.1), Color(0.95, 0.95, 0.85), 1.5)
	_lamp(Vector3(0, 2.4, -d + 1.3), Color(0.95, 0.95, 0.85), 1.1)
	_who("nurse", Vector3(0.1, 0, bar - 0.7), 0.0, "idle")
	_who("elder", Vector3(-w + 0.3, 0, -0.9), PI * 0.5, "sit")


func _room_post() -> void:
	_shell(Color(0.62, 0.62, 0.56), Color(0.24, 0.32, 0.42), Color(0.46, 0.44, 0.4), 1.2)
	var bar := -d + 2.0
	_counter(Vector3(0, 0, bar), Vector3(w * 2.0, 1.05, 0.5), Color(0.27, 0.35, 0.46), Color(0.46, 0.32, 0.2), 5)
	_deal(Vector3(0.0, 1.35, bar), Vector3(2.4, 0.7, 0.6))
	# Gişe camı: çıtalar ve üç göz
	_b(WOOD, Vector3(0, 2.1, bar), Vector3(w * 2.0, 0.08, 0.08))
	for i in 7:
		_b(WOOD, Vector3(-w + 0.05 + i * (w * 2.0 - 0.1) / 6.0, 1.6, bar), Vector3(0.05, 1.02, 0.06))
	for i in 3:
		_placard(["HAVALE", "TELGRAF", "SANSÜR"][i], Vector3(-1.35 + i * 1.35, 2.3, bar + 0.02), Vector2(0.9, 0.24), 0.0, Color(0.94, 0.9, 0.78), Color(0.2, 0.28, 0.4))
	box.box("glass", DKGreybox.glow(Color(0.8, 0.9, 1.0, 0.07)), Vector3(0, F + 1.75, bar), Vector3(w * 2.0, 0.66, 0.012), false)
	_shelves(Vector3(-0.2, 0, -d + 0.2), w * 2.0 - 0.5, 6, 0.5, 0.3, func(at: Callable, long: float, level: int) -> void:
		for i in int(long / 0.28):
			_b(WOOD.darkened(0.1), at.call(-long * 0.5 + i * 0.28, 0.0, 0.13), Vector3(0.02, 0.27, 0.28))
			for k in hash([level, i]) % 4:
				_b([Color(0.8, 0.76, 0.64), Color(0.7, 0.62, 0.46), Color(0.62, 0.68, 0.7)][k], at.call(-long * 0.5 + 0.14 + i * 0.28, 0.02, 0.02 + k * 0.022), Vector3(0.2, 0.018, 0.16)))
	for i in 5:
		_b([Color(0.6, 0.46, 0.28), Color(0.52, 0.4, 0.26), Color(0.66, 0.54, 0.36)][i % 3], Vector3(w - 0.35 - 0.1 * (i % 2), 0.17 + 0.3 * (i / 2), -0.0 + bar - 0.8 - 0.36 * (i % 2)), Vector3(0.44, 0.28, 0.34), false, Vector3(0, 0.2 * i, 0))
	# Dilekçe masası
	_table(Vector3(-w + 0.4, 0, -1.3), Vector3(0.6, 0.95, 1.2), Color(0.34, 0.24, 0.16))
	_b(WHITE, Vector3(-w + 0.42, 0.97, -1.1), Vector3(0.2, 0.01, 0.28))
	_tube(Color(0.12, 0.12, 0.2), Vector3(-w + 0.3, 0.95, -1.5), 0.04, 0.07)
	_placard("KAPALI ZARF ŞÜPHEDİR", Vector3(-w + 0.02, 2.0, -1.3), Vector2(1.3, 0.34), PI * 0.5)
	_poster("telsiz", Vector3(w - 0.03, 1.85, -1.8), -PI * 0.5)
	_lamp(Vector3(0, 2.45, -1.3), Color(1.0, 0.86, 0.6), 1.6, 5.5)
	_lamp(Vector3(0, 2.45, -d + 1.2), Color(1.0, 0.86, 0.6), 1.2)
	_who("clerk", Vector3(0.0, 0, bar - 0.65), 0.0, "idle")
	_who("office", Vector3(-1.35, 0, bar + 0.75), PI, "idle")
	_who("mother", Vector3(-w + 1.0, 0, -1.3), -PI * 0.5, "idle", "mother_letter")


func _room_books() -> void:
	_shell(Color(0.56, 0.44, 0.4), Color(0.34, 0.2, 0.18), Color(0.38, 0.28, 0.2))
	var fill := func(at: Callable, long: float, level: int) -> void:
		var x := -long * 0.5
		var i := 0
		while x < long * 0.5 - 0.05:
			var thick := 0.03 + 0.012 * (hash([level, i, long]) % 4)
			var tall := 0.2 + 0.02 * (hash([i, level]) % 4)
			if hash([i, level, 9]) % 9 != 0:
				_b([Color(0.48, 0.16, 0.14), Color(0.2, 0.28, 0.36), Color(0.5, 0.42, 0.24), Color(0.24, 0.32, 0.24), Color(0.6, 0.56, 0.46)][hash([i, level, 4]) % 5], at.call(x + thick * 0.5, 0.02, tall * 0.5), Vector3(thick, tall, 0.17))
			x += thick + 0.004
			i += 1
	var bar := -d + 1.6
	for side in [-1, 1]:
		_shelves_side(side, -d * 0.5 - 0.35, d - 2.4, fill)
	_shelves(Vector3(-0.2, 0, -d + 0.16), w * 2.0 - 0.9, 6, 0.3, 0.33, fill, 0, Color(0.3, 0.19, 0.13), 0.24)
	_counter(Vector3(-0.5, 0, bar), Vector3(1.5, 0.92, 0.5), Color(0.34, 0.2, 0.16), Color(0.5, 0.34, 0.2), 2)
	_deal(Vector3(-0.5, 1.05, bar), Vector3(1.5, 0.5, 0.6))
	for i in 4:
		_b([Color(0.5, 0.2, 0.17), Color(0.24, 0.34, 0.42), Color(0.62, 0.52, 0.3), Color(0.3, 0.38, 0.28)][i], Vector3(-0.95, 0.97 + 0.035 * i, bar), Vector3(0.18, 0.032, 0.24), false, Vector3(0, 0.12 * i, 0))
	_b(Color(0.6, 0.16, 0.12), Vector3(-0.1, 1.0, bar + 0.02), Vector3(0.07, 0.09, 0.07))
	_placard("OKU · UNUT · İADE ET", Vector3(0, 2.66, -d + 0.02), Vector2(2.2, 0.3), 0.0, Color(0.9, 0.84, 0.66), Color(0.24, 0.14, 0.13))
	_lamp(Vector3(-0.85, 2.45, -1.2), Color(1.0, 0.76, 0.46), 1.4)
	_lamp(Vector3(-0.4, 2.35, -d + 1.5), Color(1.0, 0.76, 0.46), 1.2)
	_who("elder", Vector3(-0.5, 0, bar - 0.55), 0.0, "idle", "seller")
	_who("teacher", Vector3(-0.55, 0, -1.7), -PI * 0.5, "idle")


func _shelves_side(side: int, z: float, long: float, fill: Callable) -> void:
	_shelves(Vector3(side * (w - 0.14), 0, z), long, 6, 0.3, 0.33, fill, -side, Color(0.3, 0.19, 0.13), 0.24)


func _room_barber() -> void:
	_shell(Color(0.68, 0.72, 0.7), Color(0.3, 0.42, 0.48), Color(0.6, 0.58, 0.54))
	for i in 2:
		var z := -1.7 - i * 1.7
		_b(Color(0.4, 0.28, 0.18), Vector3(-w + 0.2, 0.85, z), Vector3(0.4, 0.05, 1.2))
		_b(BRASS, Vector3(-w + 0.02, 1.6, z), Vector3(0.03, 1.0, 0.9))
		box.box("mirror", _mirror(), Vector3(-w + 0.04, F + 1.6, z), Vector3(0.012, 0.92, 0.82), false)
		for k in 3:
			_bottle(Vector3(-w + 0.18, 0.88, z - 0.4 + k * 0.13), [Color(0.3, 0.5, 0.42), Color(0.56, 0.4, 0.2), Color(0.6, 0.62, 0.66)][k], 0.2)
		_tube(IRON, Vector3(-w + 1.05, 0, z), 0.06, 0.42)
		_tube(IRON, Vector3(-w + 1.05, 0, z), 0.26, 0.04)
		_b(Color(0.42, 0.14, 0.12), Vector3(-w + 1.05, 0.45, z), Vector3(0.5, 0.1, 0.5))
		_b(Color(0.42, 0.14, 0.12), Vector3(-w + 1.3, 0.78, z), Vector3(0.09, 0.56, 0.46))
		_stop(Vector3(-w + 1.1, 0.5, z), Vector3(0.55, 1.0, 0.55))
	_placard("SAÇ KISA · SÖZ DAHA KISA", Vector3(0, 2.5, -d + 0.02), Vector2(2.6, 0.34), 0.0, Color(0.94, 0.92, 0.84), Color(0.24, 0.36, 0.42))
	for i in 3:
		_chair(Vector3(-0.7 + i * 0.6, 0, -d + 0.35), 0.0)
	_poster("memur", Vector3(w - 0.03, 1.8, -2.6), -PI * 0.5)
	_lamp(Vector3(-0.3, 2.4, -1.8), Color(1.0, 0.92, 0.76), 1.6)
	_lamp(Vector3(-0.3, 2.4, -3.8), Color(1.0, 0.92, 0.76), 1.3)
	_who("citizen", Vector3(-w + 1.02, 0, -1.7), -PI * 0.5, "sit", "shaved")
	_who("buffet", Vector3(-w + 1.75, 0, -1.55), -PI * 0.5 - 0.2, "vendor", "barber", {"model": "memur", "woman": false})
	_who("worker", Vector3(-0.1, 0, -d + 0.35), 0.0, "read")


static func _mirror() -> StandardMaterial3D:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.5, 0.56, 0.58)
	glass.metallic = 0.9
	glass.roughness = 0.16
	return glass


func _tea_glass(at: Vector3) -> void:
	_tube(Color(0.6, 0.26, 0.1), at, 0.026, 0.075, 0.031, Vector3.ZERO, 8)
	_tube(WHITE, at - Vector3(0, 0.004, 0), 0.055, 0.008, -1.0, Vector3.ZERO, 10)


func _samovar(at: Vector3) -> void:
	_tube(BRASS, at, 0.1, 0.06, 0.07)
	_tube(BRASS.lightened(0.1), at + Vector3(0, 0.06, 0), 0.13, 0.3, 0.17, Vector3.ZERO, 14)
	_tube(BRASS, at + Vector3(0, 0.36, 0), 0.17, 0.05, 0.08, Vector3.ZERO, 14)
	_tube(WHITE, at + Vector3(0, 0.42, 0), 0.07, 0.1, 0.05)
	_b(BRASS.darkened(0.2), at + Vector3(0, 0.13, 0.17), Vector3(0.03, 0.03, 0.12))


func _room_tea() -> void:
	_shell(Color(0.7, 0.52, 0.36), Color(0.44, 0.26, 0.16), Color(0.42, 0.3, 0.22))
	var bar := -d + 1.45
	_counter(Vector3(-0.45, 0, bar), Vector3(w * 2.0 - 0.9, 1.0, 0.5), Color(0.44, 0.26, 0.16), Color(0.6, 0.42, 0.26), 4)
	_deal(Vector3(-0.45, 1.1, bar), Vector3(w * 2.0 - 1.0, 0.55, 0.6))
	_samovar(Vector3(-1.1, 1.05, bar))
	for i in 5:
		_tea_glass(Vector3(-0.6 + i * 0.13, 1.055, bar + 0.06 * (i % 2)))
	_shelves(Vector3(-0.3, 0, -d + 0.16), w * 2.0 - 1.0, 3, 1.1, 0.36, func(at: Callable, long: float, level: int) -> void:
		for i in int(long / 0.2):
			_jar(at.call(-long * 0.5 + 0.1 + i * 0.2), [Color(0.5, 0.16, 0.1), Color(0.6, 0.42, 0.16), Color(0.3, 0.32, 0.2)][(i + level) % 3], 0.18), 0, WOOD, 0.24)
	var spots := [Vector3(-w + 0.75, 0, -1.25), Vector3(-w + 0.8, 0, -3.0), Vector3(w - 0.75, 0, -2.9)]
	for i in spots.size():
		_table(spots[i], Vector3(0.7, 0.74, 0.7), Color(0.5, 0.34, 0.2), true)
		_tea_glass(spots[i] + Vector3(0.16, 0.745, 0.1))
		_tea_glass(spots[i] + Vector3(-0.14, 0.745, -0.12))
		for way in [-1, 1]:
			_chair(spots[i] + Vector3(0, 0, way * 0.62), PI if way > 0 else 0.0)
	_stove(Vector3(w - 0.4, 0, -d + 0.5))
	_placard("ÇAY İÇİN. SORU SORMAYIN.", Vector3(-0.3, 2.62, -d + 0.02), Vector2(2.3, 0.32), 0.0)
	_poster("cay", Vector3(-w + 0.03, 1.85, -2.1), PI * 0.5)
	_poster("semaver", Vector3(w - 0.03, 1.8, -1.9), -PI * 0.5, 0.8)
	_lamp(Vector3(-1.2, 2.4, -1.4), Color(1.0, 0.72, 0.42), 1.6, 5.0, Color(0.5, 0.16, 0.12))
	_lamp(Vector3(0.0, 2.3, -3.6), Color(1.0, 0.72, 0.42), 1.5, 5.0, Color(0.5, 0.16, 0.12))
	_who("buffet", Vector3(-0.4, 0, bar - 0.55), 0.0, "vendor")
	_who("railwayman", spots[1] + Vector3(0, 0, -0.62), 0.0, "sit", "makasci", SWITCHMAN)
	_who("elder", spots[0] + Vector3(0, 0, -0.62), 0.0, "sit")
	_who("driver", spots[0] + Vector3(0, 0, 0.62), PI, "sit")
	_who("student", spots[2] + Vector3(0, 0, -0.62), 0.0, "read")


## Gar lojmanı: makasçının tek odası. Yatak, soba, masa, duvarda fenerler ve kurutulan çizmeler.
func _room_lodge() -> void:
	_shell(Color(0.5, 0.47, 0.38), Color(0.3, 0.34, 0.3), Color(0.38, 0.28, 0.2), 1.0)
	# Demir karyola ve asker battaniyesi
	var bed := Vector3(-w + 0.5, 0, -d + 1.1)
	_b(IRON, bed + Vector3(0, 0.34, 0), Vector3(0.84, 0.05, 1.94))
	for z in [-0.98, 0.98]:
		for x in [-0.4, 0.4]:
			_tube(IRON, bed + Vector3(x, 0, z), 0.02, 0.86)
		_b(IRON, bed + Vector3(0, 0.84, z), Vector3(0.8, 0.03, 0.03))
		_b(IRON, bed + Vector3(0, 0.62, z), Vector3(0.8, 0.02, 0.02))
	_b(Color(0.6, 0.57, 0.5), bed + Vector3(0, 0.42, 0), Vector3(0.8, 0.12, 1.88))
	_b(Color(0.3, 0.33, 0.27), bed + Vector3(0, 0.49, 0.3), Vector3(0.83, 0.05, 1.3))
	_b(Color(0.44, 0.16, 0.14), bed + Vector3(0, 0.518, 0.78), Vector3(0.83, 0.012, 0.09))
	_b(Color(0.66, 0.64, 0.58), bed + Vector3(0, 0.52, -0.68), Vector3(0.6, 0.11, 0.36), false, Vector3(0.1, 0, 0))
	_stop(bed + Vector3(0, 0.3, 0), Vector3(0.86, 0.6, 2.0))
	_stove(Vector3(w - 0.45, 0, -d + 0.5))
	# Sobanın yanında ıslak çizmeler ve altındaki su
	_b(Color(0.24, 0.2, 0.17), Vector3(w - 1.15, 0.008, -d + 0.62), Vector3(0.5, 0.004, 0.4))
	for i in 2:
		_b(DARK, Vector3(w - 1.25 + i * 0.18, 0.06, -d + 0.62), Vector3(0.11, 0.1, 0.28), false, Vector3(0, 0.2 * i, 0))
		_b(DARK, Vector3(w - 1.25 + i * 0.18, 0.22, -d + 0.54), Vector3(0.11, 0.3, 0.12), false, Vector3(0, 0.2 * i, 0))
	# Masa: lamba, çay, ekmek, yarım mektup
	var table := Vector3(0.35, 0, -d + 1.75)
	_table(table, Vector3(1.0, 0.74, 0.66))
	_chair(table + Vector3(-0.1, 0, -0.62), 0.0)
	_stool(table + Vector3(0.15, 0, 0.6))
	_tea_glass(table + Vector3(-0.28, 0.745, 0.06))
	_loaf(table + Vector3(0.3, 0.74, -0.1), Color(0.5, 0.3, 0.14), 0.26, 0.4)
	_b(Color(0.84, 0.8, 0.68), table + Vector3(0.05, 0.745, 0.12), Vector3(0.18, 0.004, 0.24), false, Vector3(0, 0.3, 0))
	# Duvarda makasçının fenerleri: kırmızı, yeşil, beyaz
	_b(WOOD, Vector3(w - 0.04, 1.82, -2.0), Vector3(0.05, 0.07, 1.3))
	var glass := [Color(0.7, 0.12, 0.1), Color(0.14, 0.42, 0.2), Color(0.8, 0.74, 0.6)]
	for i in 3:
		var at := Vector3(w - 0.13, 1.5, -2.42 + i * 0.42)
		_b(IRON, at + Vector3(0, 0.28, 0), Vector3(0.015, 0.16, 0.015))
		_tube(IRON, at + Vector3(0, 0.16, 0), 0.08, 0.05, 0.03)
		_tube(glass[i], at, 0.06, 0.16)
		_tube(IRON, at + Vector3(0, -0.04, 0), 0.08, 0.04)
	# Kapının yanında makas anahtarı ve levye
	_tube(IRON, Vector3(-w + 0.12, 0, -0.5), 0.02, 1.35, -1.0, Vector3(0.06, 0, -0.06), 6)
	_b(IRON, Vector3(-w + 0.16, 0.6, -0.72), Vector3(0.05, 1.2, 0.03), false, Vector3(0.05, 0, -0.08))
	_poster("makas", Vector3(-w + 0.03, 1.75, -1.6), PI * 0.5)
	_placard("LOJMANDA MİSAFİR\nDEFTERE YAZILIR", Vector3(0.1, 2.3, -d + 0.02), Vector2(1.3, 0.42), 0.0)
	_lamp(table + Vector3(0, 1.95, 0), Color(1.0, 0.72, 0.42), 1.6, 4.6)
	_look_at("lodge_boots", Vector3(w - 1.16, 0.2, -d + 0.58), Vector3(0.4, 0.42, 0.42))
	_who("railwayman", table + Vector3(-0.1, 0, -0.62), 0.0, "sit", "switchman", SWITCHMAN)


## Birahane: uzun bar, fıçılar, boş şişeler ve küfreden bir vardiya.
func _room_pub() -> void:
	_shell(Color(0.46, 0.36, 0.26), Color(0.3, 0.19, 0.12), Color(0.34, 0.25, 0.18), 1.3, Color(0.36, 0.3, 0.24))
	var bar := -d + 1.75
	var long := w * 2.0 - 2.6
	var bx := -0.9
	_counter(Vector3(bx, 0, bar), Vector3(long, 1.08, 0.6), Color(0.33, 0.2, 0.12), Color(0.5, 0.33, 0.18), 6)
	_deal(Vector3(bx + 0.9, 1.15, bar), Vector3(long * 0.55, 0.6, 0.7))
	_b(BRASS, Vector3(bx, 0.2, bar + 0.4), Vector3(long, 0.04, 0.04))
	# Bira muslukları ve bardaklar
	for i in 3:
		_tube(BRASS, Vector3(bx - 0.9 + i * 0.24, 1.13, bar - 0.1), 0.03, 0.34)
		_b(BRASS, Vector3(bx - 0.9 + i * 0.24, 1.44, bar), Vector3(0.03, 0.03, 0.2))
		_b([Color(0.6, 0.14, 0.1), Color(0.12, 0.12, 0.12), Color(0.24, 0.36, 0.26)][i], Vector3(bx - 0.9 + i * 0.24, 1.56, bar - 0.1), Vector3(0.035, 0.2, 0.035), false, Vector3(-0.3, 0, 0))
	for i in 7:
		_mug(Vector3(bx + 0.1 + 0.17 * i, 1.13, bar - 0.06 + 0.1 * (i % 2)), i % 3 != 0)
	_shelves(Vector3(bx, 0, -d + 0.17), long - 0.3, 4, 0.9, 0.42, func(at: Callable, span: float, level: int) -> void:
		for i in int(span / 0.13):
			if hash([level, i, 2]) % 6 != 0:
				_bottle(at.call(-span * 0.5 + 0.08 + i * 0.13), [Color(0.62, 0.66, 0.64), Color(0.22, 0.34, 0.2), Color(0.4, 0.2, 0.08), Color(0.62, 0.66, 0.64), Color(0.5, 0.16, 0.12)][hash([i, level]) % 5], 0.26 + 0.03 * (level % 2)), 0, Color(0.28, 0.17, 0.1), 0.26)
	for i in 3:
		_tube(Color(0.42, 0.27, 0.15), Vector3(-w + 0.45, 0.02, -d + 0.55 + i * 0.0) + Vector3(0.0, 0.7 * (i / 2), 0.78 * (i % 2)), 0.34, 0.68, -1.0, Vector3.ZERO, 14)
		for y in [0.14, 0.5]:
			_tube(IRON, Vector3(-w + 0.45, 0.02 + y + 0.7 * (i / 2), -d + 0.55 + 0.78 * (i % 2)), 0.35, 0.05, -1.0, Vector3.ZERO, 14)
	_stop(Vector3(-w + 0.45, 0.7, -d + 0.95), Vector3(0.75, 1.4, 1.5))
	# Masalar
	var tables := [Vector3(-w + 1.35, 0, -1.7), Vector3(-w + 1.35, 0, -3.9), Vector3(0.7, 0, -3.1), Vector3(w - 1.2, 0, -5.0)]
	for i in tables.size():
		_table(tables[i], Vector3(1.3, 0.76, 0.75), Color(0.36, 0.23, 0.13))
		for way in [-1, 1]:
			_b(Color(0.32, 0.2, 0.12), tables[i] + Vector3(0, 0.43, way * 0.66), Vector3(1.3, 0.05, 0.28))
			for x in [-0.55, 0.55]:
				_b(DARK, tables[i] + Vector3(x, 0.21, way * 0.66), Vector3(0.06, 0.42, 0.24))
		for k in 3 + i % 2:
			_mug(tables[i] + Vector3(-0.45 + k * 0.3, 0.76, 0.16 * (1 if k % 2 == 0 else -1)), (k + i) % 3 != 0)
		if i % 2 == 0:
			_bottle(tables[i] + Vector3(0.5, 0.76, 0.05), Color(0.62, 0.66, 0.64), 0.28)
	_tube(Color(0.6, 0.5, 0.34), tables[2] + Vector3(0.0, 0.76, 0.0), 0.12, 0.02)
	_loaf(tables[2] + Vector3(0.0, 0.77, 0.0), Color(0.36, 0.38, 0.38), 0.2, 0.3)      # tütsülenmiş balık
	_stove(Vector3(w - 0.5, 0, -2.2))
	# Kırık ayna, dökülen sıva, helaya giden kapı
	_b(DARK, Vector3(w - 0.9, 1.05, -d + 0.03), Vector3(0.9, 2.1, 0.06))
	_placard("HELA\nNİŞAN ALIN", Vector3(w - 0.9, 1.7, -d + 0.07), Vector2(0.5, 0.26), 0.0, Color(0.1, 0.08, 0.07), Color(0.76, 0.7, 0.56))
	_placard("SARHOŞ YURTTAŞ KONUŞUR\nKONUŞANI DİNLE, YAZ", Vector3(-w + 0.02, 2.2, -2.8), Vector2(2.2, 0.56), PI * 0.5)
	_placard("BİRA: 1 KUPA, 1 İMZA", Vector3(bx, 2.76, -d + 0.03), Vector2(2.2, 0.24), 0.0, Color(0.92, 0.84, 0.6), Color(0.2, 0.13, 0.09))
	_poster("fisilti", Vector3(w - 0.03, 1.9, -3.8), -PI * 0.5, 0.8)
	_poster("omuz", Vector3(-w + 0.03, 1.95, -5.2), PI * 0.5, 0.7)
	_poster("viyaduk", Vector3(w - 0.03, 1.9, -0.95), -PI * 0.5, 0.9)
	for spot in [Vector3(-w + 1.4, 2.25, -1.8), Vector3(0.7, 2.25, -3.1), Vector3(-w + 1.5, 2.25, -4.6), Vector3(w - 1.3, 2.25, -5.0)]:
		_lamp(spot, Color(1.0, 0.66, 0.34), 1.25, 4.4, Color(0.3, 0.24, 0.16))
	_light(Vector3(bx, 2.4, -d + 0.8), Color(1.0, 0.72, 0.42), 1.0, 3.6)
	_smoke_veil(Vector3(0, 2.25, -d * 0.5), Vector2(w * 1.8, d * 0.85))
	_look_at("pub_sign", Vector3(-w + 0.06, 2.2, -2.8), Vector3(0.12, 0.6, 2.2))
	_who("buffet", Vector3(bx + 0.7, 0, bar - 0.6), 0.0, "vendor", "barman", {"model": "demirci", "woman": false})
	_who("worker", Vector3(bx + 1.55, 0, bar + 0.62), PI - 0.25, "drink", "drunk", {"mug": "beer"})
	_who("smith", Vector3(bx - 1.1, 0, bar + 0.62), PI + 0.3, "drink", "smith", {"mug": "beer"})
	_who("worker", tables[0] + Vector3(-0.35, 0, -0.66), 0.0, "toast", "worker", {"mug": "beer"})
	_who("miner", tables[0] + Vector3(0.3, 0, 0.66), PI, "toast", "miner", {"mug": "beer"})
	_who("driver", tables[1] + Vector3(0.2, 0, 0.66), PI, "sit", "driver")
	_who("elder", tables[1] + Vector3(-0.2, 0, -0.66), 0.0, "toast", "elder", {"mug": "vodka"})
	_who("railwayman", tables[2] + Vector3(0.1, 0, -0.66), 0.0, "toast", "makasci", {"mug": "vodka"})
	_who("fisher", tables[2] + Vector3(-0.3, 0, 0.66), PI, "sit", "fisher")
	_who("citizen", tables[3] + Vector3(-0.1, 0, -0.66), 0.3, "sit", "listener", {"model": "memur"})


func _mug(at: Vector3, full: bool) -> void:
	_tube(Color(0.74, 0.52, 0.18) if full else Color(0.55, 0.58, 0.58), at, 0.045, 0.11, 0.048, Vector3.ZERO, 9)
	if full:
		_tube(Color(0.9, 0.88, 0.8), at + Vector3(0, 0.11, 0), 0.049, 0.022, 0.044, Vector3.ZERO, 9)
	_b(Color(0.6, 0.62, 0.62), at + Vector3(0.065, 0.055, 0), Vector3(0.014, 0.07, 0.014))
	for y in [0.025, 0.085]:
		_b(Color(0.6, 0.62, 0.62), at + Vector3(0.055, y, 0), Vector3(0.03, 0.012, 0.014))


## Tavanın altında asılı ince duman.
func _smoke_veil(at: Vector3, size: Vector2) -> void:
	var fade := Gradient.new()
	fade.colors = [Color(0.8, 0.74, 0.62, 0.1), Color(0.8, 0.74, 0.62, 0.0)]
	var spread := GradientTexture2D.new()
	spread.gradient = fade
	spread.fill = GradientTexture2D.FILL_RADIAL
	spread.fill_from = Vector2(0.5, 0.5)
	spread.fill_to = Vector2(1.0, 0.5)
	var haze := StandardMaterial3D.new()
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.albedo_texture = spread
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in 2:
		var sheet := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = size * (1.0 - i * 0.2)
		sheet.mesh = plane
		sheet.material_override = haze
		sheet.position = at + Vector3(0, -0.22 * i, 0)
		sheet.layers = DKShop.LAYER
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(sheet)
		var phase := i * 2.0
		shop.stirring.append(func(time: float) -> void:
			sheet.position.x = at.x + sin(time * 0.13 + phase) * 0.4
			sheet.rotation.y = sin(time * 0.07 + phase) * 0.3)


## Kıraathane: önde çay ve gazete, boncuk perdenin ardında para dönen masa.
func _room_cards() -> void:
	_shell(Color(0.42, 0.46, 0.38), Color(0.26, 0.3, 0.22), Color(0.36, 0.28, 0.2), 1.2, Color(0.4, 0.38, 0.32))
	var screen := -d + 2.75
	# Ocak
	_counter(Vector3(-w + 0.75, 0, screen + 0.35), Vector3(1.4, 1.0, 0.5), Color(0.28, 0.32, 0.24), Color(0.6, 0.58, 0.5), 2)
	_samovar(Vector3(-w + 0.45, 1.05, screen + 0.35))
	for i in 4:
		_tea_glass(Vector3(-w + 0.8 + i * 0.13, 1.055, screen + 0.35))
	# Bölme ve boncuk perde
	_b(Color(0.42, 0.46, 0.38), Vector3(-w + 1.45, 1.5, screen), Vector3(2.9, 3.0, 0.08), true)
	_b(Color(0.42, 0.46, 0.38), Vector3(-w + 1.45 + 1.45 + 0.5, 2.6, screen), Vector3(1.0, 0.8, 0.08))
	_b(Color(0.42, 0.46, 0.38), Vector3((-w + 3.9 + w) * 0.5, 1.5, screen), Vector3(w * 2.0 - 3.9, 3.0, 0.08), true)
	var beads: Array[Node3D] = []
	for i in 11:
		var string := Node3D.new()
		string.position = Vector3(-w + 2.96 + i * 0.09, 2.2 + F, screen)
		root.add_child(string)
		var strand := DKGreybox.new(string, DKShop.LAYER)
		for k in 14:
			strand.box("beads", _p([Color(0.6, 0.18, 0.14), Color(0.66, 0.52, 0.24), Color(0.2, 0.36, 0.3)][(i + k) % 3]), Vector3(0, -0.07 - k * 0.145, 0), Vector3(0.022, 0.11, 0.022), false)
		strand.finish()
		beads.append(string)
	shop.stirring.append(func(time: float) -> void:
		var near := DKFigure.watched
		for i in beads.size():
			var push := 0.0
			if is_instance_valid(near):
				var gap := near.global_position - beads[i].global_position
				gap.y = 0.0
				push = clampf(1.0 - gap.length() / 0.75, 0.0, 1.0) * 0.9
			var side := -1.0 if i < 6 else 1.0
			beads[i].rotation.z = lerpf(beads[i].rotation.z, side * push + sin(time * 1.4 + i) * 0.012, 0.18))
	var fronts := [Vector3(-w + 0.95, 0, -1.4), Vector3(w - 1.0, 0, -2.6)]
	for i in 2:
		_table(fronts[i], Vector3(0.8, 0.74, 0.8), Color(0.38, 0.26, 0.16))
		_felt(fronts[i], 0.74, i)
		for k in 4:
			var turn := PI * 0.5 * k
			_chair(fronts[i] + Vector3(sin(turn), 0, cos(turn)) * 0.66, turn + PI)
	_who("elder", fronts[0] + Vector3(0, 0, 0.66), PI, "cards")
	_who("elder", fronts[0] + Vector3(0, 0, -0.66), 0.0, "cards", "elder", {"model": "coban"})
	_who("office", fronts[0] + Vector3(-0.66, 0, 0), PI * 0.5, "cards")
	_who("teacher", fronts[1] + Vector3(0.66, 0, 0), -PI * 0.5, "read", "reader", {"model": "doktor"})
	_who("buffet", Vector3(-w + 0.7, 0, screen + 0.95), 0.1, "vendor", "keeper", {"model": "dede", "woman": false})
	# Arka oda: yeşil çuha, tek lamba
	var back := Vector3(-0.1, 0, -d + 1.3)
	_table(back, Vector3(1.25, 0.76, 1.25), Color(0.3, 0.19, 0.12), true)
	_tube(Color(0.14, 0.32, 0.2), back + Vector3(0, 0.76, 0), 0.56, 0.012, -1.0, Vector3.ZERO, 18)
	for i in 9:
		_b(Color(0.86, 0.82, 0.7), back + Vector3(-0.25 + 0.075 * i, 0.776, 0.1 * sin(i * 1.9)), Vector3(0.06, 0.004, 0.09), false, Vector3(0, i * 0.5, 0))
	for i in 3:
		for k in 3 + i:
			_tube([BRASS, Color(0.6, 0.6, 0.6), Color(0.5, 0.3, 0.16)][i], back + Vector3(0.28 - i * 0.1, 0.772 + k * 0.008, -0.2 + i * 0.12), 0.022, 0.007)
	_bottle(back + Vector3(-0.36, 0.77, -0.2), Color(0.62, 0.66, 0.64))
	for k in 5:
		var turn := TAU * k / 5.0 + 0.6
		_chair(back + Vector3(sin(turn), 0, cos(turn)) * 0.9, turn + PI)
		if k > 0 and k < 4:
			_who(["miner", "driver", "smith"][k - 1], back + Vector3(sin(turn), 0, cos(turn)) * 0.9, turn + PI, "cards", "gambler")
	_who("office", back + Vector3(sin(0.6 + TAU * 0.8), 0, cos(0.6 + TAU * 0.8)) * 0.9, 0.6 + TAU * 0.8 + PI, "cards", "dealer", {"model": "sofor"})
	_deal(back + Vector3(0, 0.95, 0), Vector3(1.3, 0.5, 1.3))
	_placard("BURADA KUMAR OYNANMAZ\nOYNAYANLAR DA OYNAMAZ", Vector3(-w + 0.02, 2.05, -1.7), Vector2(1.9, 0.5), PI * 0.5)
	_placard("DEVLET HEP KAZANIR", Vector3(0, 2.5, -d + 0.02), Vector2(2.0, 0.3), 0.0, Color(0.92, 0.84, 0.6), Color(0.16, 0.24, 0.17))
	_poster("rapor", Vector3(w - 0.03, 1.8, -1.2), -PI * 0.5, 0.6)
	_lamp(Vector3(-w + 1.0, 2.2, -1.5), Color(1.0, 0.8, 0.5), 1.4, 4.4)
	_lamp(Vector3(w - 1.0, 2.2, -2.6), Color(1.0, 0.8, 0.5), 1.3, 4.0)
	_lamp(back + Vector3(0, 1.75, 0), Color(1.0, 0.86, 0.56), 1.7, 3.6, Color(0.12, 0.3, 0.2))
	_smoke_veil(Vector3(0, 2.3, -d * 0.5), Vector2(w * 1.7, d * 0.9))
	_look_at("cards_sign", Vector3(-w + 0.06, 2.05, -1.7), Vector3(0.12, 0.56, 1.9))


func _felt(at: Vector3, y: float, seed_at: int) -> void:
	_b(Color(0.18, 0.34, 0.24), at + Vector3(0, y + 0.004, 0), Vector3(0.7, 0.008, 0.7))
	for i in 6:
		_b(Color(0.86, 0.82, 0.7), at + Vector3(-0.15 + 0.06 * i, y + 0.012, 0.08 * sin(i * 2.3 + seed_at)), Vector3(0.05, 0.004, 0.08), false, Vector3(0, i * 0.7, 0))


## Dinlenme Evi No. 4: devletin işlettiği genelev. Yorgun koltuklar, damlayan tavan, numaralı kapılar, sıra fişi.
## Burada yalnızca oturulur, içilir, konuşulur; kapıların ardı gösterilmez.
func _room_rest() -> void:
	var red := Color(0.46, 0.13, 0.13)
	_shell(Color(0.42, 0.2, 0.18), Color(0.25, 0.11, 0.1), Color(0.3, 0.2, 0.16), 1.2, Color(0.3, 0.2, 0.18))
	# Dökülmüş kâğıt ve rutubet
	for i in 7:
		_b(Color(0.5, 0.42, 0.34), Vector3(-w + 0.02 if i % 2 == 0 else w - 0.02, 1.5 + 0.2 * (i % 4), -0.9 - i * 0.8), Vector3(0.012, 0.3 + 0.12 * (i % 3), 0.24 + 0.1 * (i % 2)))
	# Kayıt masası: defter, fiş makinesi, anahtarlar
	var desk := Vector3(-w + 1.35, 0, -1.55)
	_counter(desk, Vector3(1.9, 1.05, 0.55), Color(0.3, 0.13, 0.11), Color(0.42, 0.26, 0.16), 3)
	_deal(desk + Vector3(0, 1.15, 0), Vector3(1.9, 0.6, 0.66))
	_b(Color(0.76, 0.7, 0.56), desk + Vector3(-0.3, 1.09, 0.03), Vector3(0.42, 0.03, 0.3), false, Vector3(0, 0.1, 0))
	_b(Color(0.24, 0.3, 0.26), desk + Vector3(0.45, 1.16, 0), Vector3(0.2, 0.2, 0.18))
	_b(Color(0.86, 0.82, 0.7), desk + Vector3(0.45, 1.1, 0.12), Vector3(0.08, 0.004, 0.12))
	_bottle(desk + Vector3(0.78, 1.07, -0.08), Color(0.62, 0.66, 0.64))
	# Koridordaki numaralı kapılar; perdeleri inik
	var rooms := 4
	for i in rooms:
		var x := -w + (i + 0.5) * w * 2.0 / rooms
		_b(Color(0.2, 0.09, 0.08), Vector3(x, 1.08, -d + 0.03), Vector3(1.06, 2.16, 0.05))
		if i == 2:      # açık olan: yalnızca karanlık ve bir çıplak ampul
			box.box("dark", DKGreybox.glow(Color(0.05, 0.02, 0.02)), Vector3(x, F + 1.03, -d + 0.062), Vector3(0.86, 2.04, 0.012), false)
		for fold in 9:
			var slack := 0.0 if i != 2 else 0.06
			_tube(red.lightened(0.05 * (fold % 2)), Vector3(x - 0.4 + fold * (0.1 - slack), 0.05, -d + 0.1 + 0.015 * (fold % 2)), 0.055, 2.02, 0.05, Vector3.ZERO, 6)
		_b(BRASS, Vector3(x, 2.1, -d + 0.12), Vector3(1.0, 0.025, 0.025))
		_placard(str(i + 1), Vector3(x, 2.36, -d + 0.02), Vector2(0.24, 0.24), 0.0, Color(0.92, 0.84, 0.6), Color(0.2, 0.09, 0.08))
		box.box("lampglow", DKGreybox.glow(Color(1.0, 0.2, 0.12) if i in [0, 3] else Color(0.2, 0.06, 0.05)), Vector3(x + 0.3, F + 2.36, -d + 0.05), Vector3(0.07, 0.07, 0.06), false)
	# Koltuklar
	var sofas := [[Vector3(-w + 0.55, 0, -3.9), 1], [Vector3(w - 0.55, 0, -3.3), -1]]
	for sofa in sofas:
		var at: Vector3 = sofa[0]
		var way: int = sofa[1]
		_b(red, at + Vector3(0, 0.24, 0), Vector3(0.78, 0.36, 2.0), true)
		_b(red.lightened(0.06), at + Vector3(way * 0.05, 0.44, -0.48), Vector3(0.66, 0.1, 0.92))
		_b(red.lightened(0.03), at + Vector3(way * 0.05, 0.44, 0.48), Vector3(0.66, 0.1, 0.92))
		_b(red.darkened(0.1), at + Vector3(-way * 0.34, 0.66, 0), Vector3(0.16, 0.62, 2.0))
		for z in [-1.02, 1.02]:
			_b(red.darkened(0.15), at + Vector3(0, 0.42, z), Vector3(0.78, 0.5, 0.14))
		_b(Color(0.66, 0.6, 0.5), at + Vector3(way * 0.2, 0.495, 0.5), Vector3(0.18, 0.012, 0.22), false, Vector3(0, 0.4, 0))      # yama
	_table(Vector3(0.1, 0, -3.6), Vector3(0.8, 0.5, 0.8), Color(0.28, 0.16, 0.1), true)
	_bottle(Vector3(0.0, 0.5, -3.7), Color(0.62, 0.66, 0.64))
	_bottle(Vector3(0.25, 0.5, -3.5), Color(0.4, 0.14, 0.1))
	for i in 3:
		_tube(Color(0.6, 0.62, 0.62), Vector3(-0.1 + i * 0.13, 0.5, -3.4 - 0.05 * i), 0.02, 0.05, 0.024)
	_tube(Color(0.3, 0.3, 0.32), Vector3(0.3, 0.5, -3.75), 0.07, 0.02)
	# Damlayan tavanın altındaki kova
	_tube(Color(0.5, 0.52, 0.54), Vector3(1.5, 0, -4.9), 0.13, 0.26, 0.17)
	_b(Color(0.2, 0.13, 0.11), Vector3(1.5, DKShop.TALL - 0.005, -4.9), Vector3(0.7, 0.012, 0.5))
	var drop := MeshInstance3D.new()
	var bead := SphereMesh.new()
	bead.radius = 0.016
	bead.height = 0.05
	bead.radial_segments = 6
	bead.rings = 3
	drop.mesh = bead
	drop.material_override = DKGreybox.glow(Color(0.75, 0.7, 0.68, 0.7))
	drop.layers = DKShop.LAYER
	root.add_child(drop)
	shop.stirring.append(func(time: float) -> void:
		var fall := fmod(time, 1.7)
		drop.position = Vector3(1.5, F + maxf(DKShop.TALL - 4.9 * fall * fall, 0.2), -4.9))
	# Gramofon
	_table(Vector3(w - 0.45, 0, -1.6), Vector3(0.6, 0.72, 0.6), Color(0.28, 0.16, 0.1))
	_b(Color(0.36, 0.2, 0.12), Vector3(w - 0.45, 0.8, -1.6), Vector3(0.38, 0.16, 0.38))
	_tube(Color(0.08, 0.08, 0.09), Vector3(w - 0.45, 0.885, -1.6), 0.15, 0.01, -1.0, Vector3.ZERO, 14)
	_tube(BRASS, Vector3(w - 0.36, 0.95, -1.74), 0.02, 0.42, 0.2, Vector3(0.0, 0.0, 0.75), 12)
	# Devletin sözü
	_placard("YORGUN İŞÇİ EKSİK ÜRETİR\n30 DAKİKA DİNLEN, VARDİYANA DÖN", Vector3(-w + 0.02, 2.3, -3.9), Vector2(2.3, 0.52), PI * 0.5)
	_placard("HAZ DA TARİFEYE BAĞLIDIR\nRÖTAR YAPAN ÖDER", Vector3(w - 0.02, 2.3, -3.3), Vector2(2.1, 0.52), -PI * 0.5)
	_placard("DİNLENME KARNESİ GÖSTERİLİR · GERÇEK AD YAZILIR · ÂŞIK OLMAK YASAKTIR", Vector3(0, 2.74, -d + 0.02), Vector2(w * 2.0 - 0.6, 0.24), 0.0, Color(0.92, 0.84, 0.6), Color(0.2, 0.09, 0.08))
	_placard("YASTIKTA SÖYLENEN\nRAPORA YAZILIR", Vector3(w - 0.02, 1.7, -5.2), Vector2(0.9, 0.42), -PI * 0.5, Color(0.12, 0.09, 0.08), Color(0.76, 0.68, 0.54))
	for spot in [[Vector3(-w + 1.3, 2.2, -1.6), 1.2], [Vector3(0.1, 2.1, -3.6), 1.7], [Vector3(-w + 1.4, 2.2, -5.0), 1.1], [Vector3(w - 1.3, 2.2, -5.0), 1.0]]:
		_lamp(spot[0], Color(1.0, 0.36, 0.24), spot[1], 4.6, Color(0.42, 0.1, 0.1))
	_light(Vector3(0.6, 1.9, -1.4), Color(1.0, 0.62, 0.42), 0.8, 3.6)
	_smoke_veil(Vector3(0, 2.2, -d * 0.55), Vector2(w * 1.7, d * 0.8))
	_look_at("rest_rules", Vector3(-w + 0.06, 2.3, -3.9), Vector3(0.12, 0.56, 2.3))
	_look_at("rest_report", Vector3(w - 0.06, 1.7, -5.2), Vector3(0.12, 0.46, 0.94))
	_who("madam", desk + Vector3(-0.1, 0, -0.62), 0.0, "idle")
	_who("hostess", Vector3(-w + 0.72, 0, -4.35), PI * 0.5, "toast", "nadya", {"model": "genc_kadin", "dye": Color(1.7, 0.6, 0.55), "mug": "vodka"})
	_who("hostess", Vector3(-w + 0.72, 0, -3.45), PI * 0.5 + 0.2, "sit", "irina", {"model": "terzi", "dye": Color(0.9, 0.6, 1.2)})
	_who("hostess", Vector3(1.05, 0, -d + 1.35), -0.5, "drink", "katya", {"model": "dokumaci", "dye": Color(1.5, 0.75, 0.45), "mug": "vodka"})
	_who("officer", Vector3(w - 0.72, 0, -2.85), -PI * 0.5, "toast", "officer", {"mug": "vodka"})
	_who("miner", Vector3(w - 0.72, 0, -3.8), -PI * 0.5, "sit", "sleeper")


## İşçi yemekhanesi: uzun masalar, tepsi tezgâhı, kazanlar, kart gözü.
func _room_canteen() -> void:
	_shell(Color(0.6, 0.63, 0.58), Color(0.3, 0.42, 0.38), Color(0.46, 0.46, 0.44), 1.4)
	var bar := -d + 1.7
	_counter(Vector3(-0.5, 0, bar), Vector3(w * 2.0 - 1.6, 0.95, 0.7), Color(0.52, 0.55, 0.54), Color(0.66, 0.68, 0.68), 5)
	_deal(Vector3(-0.5, 1.0, bar), Vector3(w * 2.0 - 1.8, 0.6, 0.8))
	for i in 3:
		_tube(Color(0.6, 0.62, 0.63), Vector3(-w + 1.3 + i * 1.0, 0.95, bar - 0.05), 0.28, 0.34, 0.26)
		_tube([Color(0.6, 0.3, 0.14), Color(0.66, 0.58, 0.36), Color(0.42, 0.46, 0.26)][i], Vector3(-w + 1.3 + i * 1.0, 1.24, bar - 0.05), 0.25, 0.03)
	for i in 6:
		_b(Color(0.62, 0.64, 0.64), Vector3(w - 1.6, 0.97 + i * 0.022, bar), Vector3(0.44, 0.012, 0.32))
	var rows := maxi(int((d - 3.4) / 1.75), 1)
	for i in rows:
		var z := -1.35 - i * 1.75
		_table(Vector3(-0.55, 0, z), Vector3(w * 2.0 - 2.1, 0.75, 0.72), Color(0.5, 0.52, 0.5))
		for way in [-1, 1]:
			_b(Color(0.34, 0.28, 0.2), Vector3(-0.55, 0.43, z + way * 0.62), Vector3(w * 2.0 - 2.2, 0.05, 0.28))
			for x in [-w + 0.9, w - 1.95]:
				_b(IRON, Vector3(x, 0.21, z + way * 0.62), Vector3(0.06, 0.42, 0.22))
		for k in 4:
			var at := Vector3(-w + 1.1 + k * (w * 2.0 - 2.9) / 3.0, 0.755, z + 0.14 * (1 if k % 2 == 0 else -1))
			_tube(Color(0.7, 0.71, 0.7), at, 0.1, 0.05, 0.12)
			if k % 3 == 0:
				_loaf(at + Vector3(0.2, 0, 0.05), Color(0.36, 0.24, 0.14), 0.16, 0.4)
	_placard("YEMEK HAKTIR\nTABAĞINI SIYIR", Vector3(-0.5, 2.45, -d + 0.03), Vector2(2.4, 0.6), 0.0)
	_placard("KART BASMAYAN ÇORBA ALAMAZ", Vector3(-w + 0.02, 2.1, -2.2), Vector2(2.0, 0.3), PI * 0.5, Color(0.94, 0.9, 0.78), Color(0.2, 0.3, 0.28))
	_poster("ekmek", Vector3(w - 0.03, 1.95, -1.7), -PI * 0.5, 0.8)
	_poster("birlik", Vector3(w - 0.03, 1.95, -3.2), -PI * 0.5, 0.8)
	for i in 3:
		_lamp(Vector3(-0.6 + 0.4 * (i % 2), 2.45, -1.3 - i * (d - 2.2) / 2.4), Color(0.94, 0.93, 0.78), 1.4, 5.0, Color(0.4, 0.44, 0.42))
	_who("buffet", Vector3(-0.8, 0, bar - 0.65), 0.0, "vendor", "cook")
	_who("worker", Vector3(-w + 1.35, 0, bar + 0.8), PI, "idle", "worker")
	_who("smith", Vector3(-w + 1.3, 0, -1.35 - 0.62), 0.0, "sit", "smith")
	_who("worker", Vector3(0.1, 0, -1.35 - 0.62), 0.0, "sit", "eater")
	if rows > 1:
		_who("miner", Vector3(-0.6, 0, -3.1 + 0.62), PI, "sit", "miner")
		_who("elder", Vector3(-w + 1.4, 0, -3.1 - 0.62), 0.0, "sit", "elder")


## Devlet mağazası: vitrin dolu, raf günün siyasetine göre dolar ve boşalır.
func _room_store() -> void:
	_shell(Color(0.68, 0.64, 0.54), Color(0.4, 0.3, 0.24), Color(0.44, 0.4, 0.34))
	var bar := -d + 1.6
	_counter(Vector3(-0.35, 0, bar), Vector3(w * 2.0 - 0.8, 1.0, 0.5), Color(0.4, 0.3, 0.22), Color(0.56, 0.46, 0.32), 4)
	_deal(Vector3(-0.35, 1.1, bar), Vector3(w * 2.0 - 0.9, 0.55, 0.6))
	_b(IRON, Vector3(-1.0, 1.12, bar), Vector3(0.3, 0.22, 0.26))      # terazi
	_tube(Color(0.66, 0.66, 0.64), Vector3(-1.0, 1.24, bar), 0.18, 0.03)
	var full := 9 if stock_day in range(8, 27) else 5 if stock_day < 8 else 2
	_shelves(Vector3(-0.2, 0, -d + 0.18), w * 2.0 - 0.7, 5, 0.6, 0.42, func(at: Callable, long: float, level: int) -> void:
		for i in int(long / 0.17):
			if hash([level, i, 5]) % 10 >= full:
				continue
			var foreign := stock_day in range(8, 27) and level == 2
			_b([Color(0.86, 0.52, 0.12), Color(0.8, 0.76, 0.3), Color(0.24, 0.46, 0.6)][i % 3] if foreign else [Color(0.5, 0.42, 0.3), Color(0.56, 0.54, 0.48), Color(0.42, 0.3, 0.24)][(i / 3 + level) % 3],
				at.call(-long * 0.5 + 0.09 + i * 0.17, 0.0, 0.1), Vector3(0.12, 0.17 + 0.04 * (level % 2), 0.14)))
	for i in 3:
		_table(Vector3(-w + 0.45, 0, -0.95 - i * 0.95), Vector3(0.6, 0.8, 0.8), Color(0.42, 0.32, 0.22))
		_b([Color(0.44, 0.3, 0.2), Color(0.3, 0.34, 0.4), Color(0.6, 0.56, 0.46)][i], Vector3(-w + 0.45, 0.89, -0.95 - i * 0.95), Vector3(0.36, 0.18, 0.5))
	_placard("VİTRİNDEKİ MAL SATILIK DEĞİLDİR", Vector3(-0.2, 2.74, -d + 0.03), Vector2(2.6, 0.26), 0.0)
	_placard("BUGÜN: YOK\nYARIN: SOR" if stock_day >= 27 else "DOST ÜLKE MALI\nKİŞİ BAŞI BİR" if stock_day >= 8 else "KARNENİ GÖSTER\nSIRANI BİL", Vector3(w - 0.02, 1.95, -1.7), Vector2(1.2, 0.56), -PI * 0.5, Color(0.9, 0.86, 0.7), Color(0.24, 0.26, 0.24))
	_lamp(Vector3(-0.2, 2.4, -1.5), Color(1.0, 0.86, 0.62), 1.5, 5.0)
	_lamp(Vector3(-0.2, 2.4, -d + 1.0), Color(1.0, 0.86, 0.62), 1.2, 4.4)
	_who("clerk", Vector3(-0.2, 0, bar - 0.6), 0.0, "idle", "clerk")
	_who("mother", Vector3(0.1, 0, bar + 0.85), PI, "idle", "mother")
	_who("elder", Vector3(0.5, 0, bar + 1.6), PI - 0.2, "idle", "elder")
