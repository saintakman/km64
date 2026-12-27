class_name DKStationHall
extends RefCounted
## Gar binasının içi. Kabuğu, gişeyi, sıraları ve insanların yerlerini kurar; her garın kendine özgü parçaları DKHallPieces içindedir.
## Ne nerede duracak, hangi duvar ve zemin: data/station_life.json, "hall". Kendi görünürlük katmanı vardır,
## salon lambaları dışarıyı aydınlatmaz.
##
## Yerler: x ön duvarın iç yüzünden metre, z garın z'si. Duvara asılan her şey claim() ile yerini ayırır;
## tablolar yalnızca boş kalan yere asılır, böylece hiçbiri dolabın ya da gişenin içine girmez.

const LAYER := 4
const WALL := 0.12
const TILE := 1.0
const DOOR := Vector2(1.7, 2.5)            ## kapı boşluğunun eni ve boyu
const GAP := 0.14                          ## duvardaki iki şeyin arasında kalan en az boşluk
const SKIN := 0.012                        ## doku yüzeyi duvar kutusunun bu kadar önündedir
const GOLD := Color(0.92, 0.8, 0.46)

var space: AABB                            ## yürünebilen iç hacim
var door_z := 0.0
var seats: Array[Transform3D] = []         ## sıradaki kalça noktaları
var queue: Array[Vector3] = []             ## gişe kuyruğu, ilki en önde
var clerk := Vector3.INF
var buffet := Vector3.INF
var buffet_front := Vector3.INF
var paths: Array = []                      ## gezinenlerin yolları
var stands: Array[Transform3D] = []        ## ayakta duranların yerleri
var guards: Array[Transform3D] = []
var views: Array[Transform3D] = []         ## duvardaki resimlerin önü: yüzü resme dönük durulur
var exit: DKDoorway                        ## şehre açılan kapı; kasabaya açılan garda nöbetçi odası
var exhibits: Array = []                   ## bakılınca okunan şeyler: {"id", "at", "size"}
var claims := {"back": [], "front": [], "left": [], "right": []}      ## duvar -> dolu yerler (Rect2: duvar boyu, yükseklik)
var box: DKGreybox
var kit: DKStationKit
var root: Node3D
var config: Dictionary

var _moving: Array[Callable] = []          ## her karede saniye ile çağrılanlar (balık, alev, bozuk lamba)


## front: ön duvarın dış yüzü (x). windows: ön duvardaki pencere boşlukları [z0, z1, y0, y1].
func _init(station_root: Node3D, hall_config: Dictionary, front: float, depth: float, entrance_z: float, windows: Array) -> void:
	root = station_root
	config = hall_config
	door_z = entrance_z
	box = DKGreybox.new(root, LAYER)
	kit = DKStationKit.new(root, LAYER)
	var floor_y := DKStationBuilder.PLATFORM
	var z0 := float(config["z"][0])
	var z1 := float(config["z"][1])
	var x0 := front + WALL * 2.0
	var x1 := front + depth - WALL
	space = AABB(Vector3(x0, floor_y, z0), Vector3(x1 - x0, float(config["height"]), z1 - z0))
	_shell(windows)
	var pieces := DKHallPieces.new(self)
	for part in config["parts"]:
		pieces.build(str(part["part"]), part)
	_lamps()
	_exit()
	_pictures()
	guards.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x0 + 0.5, floor_y, door_z - 1.7)))
	for path in config["paths"]:
		paths.append(path.map(func(p: Array) -> Vector3: return at(p[0], 0.0, p[1])))
	for spot in config.get("stands", []):
		stands.append(Transform3D(Basis(Vector3.UP, float(spot[2])), at(spot[0], 0.0, spot[1])))
	for spot in config.get("guards", []):
		guards.append(Transform3D(Basis(Vector3.UP, float(spot[2])), at(spot[0], 0.0, spot[1])))
	if exit != null:
		var clear := func(spot: Transform3D) -> bool: return spot.origin.distance_to(exit.front()) > 1.3
		stands = stands.filter(clear)
		guards = guards.filter(clear)
	box.finish()
	kit.finish()


## Salonun ikinci kapısı. Kasabası olmayan garda şehre açılır, inenler buradan çıkar; Korvan'da nöbetçi odasınındır,
## askerlerin aldığı yolcu buraya götürülür. Dolapların ve sıraların boş bıraktığı duvara konur.
func _exit() -> void:
	var size := Vector2(DKDoorway.WIDE + 0.3, DKDoorway.TALL + 0.45)
	var best := -INF
	var spot := Transform3D.IDENTITY
	var chosen := ["", 0.0]
	for wall in ["back", "left", "right"]:
		var span := Vector2(space.position.z, space.end.z) if wall == "back" else Vector2(0.9, space.size.x)
		var along := span.x + size.x * 0.5 + 0.1
		while along < span.y - size.x * 0.5 - 0.05:
			var at_wall := on_wall(wall, along, 0.0, 0.0)
			var room := at_wall * AABB(Vector3(-0.8, 0.3, 0.05), Vector3(1.6, 1.8, DKDoorway.DEEP + 0.95))
			if is_free(wall, Rect2(Vector2(along, size.y * 0.5) - size * 0.5, size)) and not _is_filled(room):
				var score := absf(at_wall.origin.z - door_z) + (1.5 if wall == "back" else 0.0)
				if score > best:
					best = score
					spot = at_wall
					chosen = [wall, along]
			along += 0.1
	if best == -INF:
		return      # DKStationBuilder perona geçit koyar
	claim(chosen[0], chosen[1], size.y * 0.5, size)
	if chosen[0] != "back" and float(chosen[1]) > space.size.x - size.x:
		# Kapı köşedeyse yandaki duvarın ucuna da resim asılmaz: kasası önünü keser
		claim("back", space.position.z + 0.6 if chosen[0] == "left" else space.end.z - 0.6, size.y * 0.5, Vector2(1.2, size.y))
	exit = DKDoorway.create(root, spot, Color(str((config["surface"] as Dictionary).get("trim", "#47331f"))).lightened(0.18), "NÖBETÇİ" if config.has("town_door") else "ŞEHİR", LAYER)


## Kutunun içinde salonun katı bir parçası var mı?
func _is_filled(room: AABB) -> bool:
	for body in root.get_children():
		if body is StaticBody3D:
			for shape in body.get_children():
				if shape is CollisionShape3D and shape.shape is BoxShape3D and room.intersects(shape.transform * AABB(-shape.shape.size * 0.5, shape.shape.size)):
					return true
	return false


## Salon ölçüsünden garın koordinatına.
func at(x: float, y: float, z: float) -> Vector3:
	return Vector3(space.position.x + x, space.position.y + y, z)


## Salonun derinliği (x).
func deep() -> float:
	return space.size.x


func contains(point: Vector3) -> bool:
	# Oturanların kök noktası zeminin altında kalabilir
	return space.grow(0.3).has_point(point) or space.has_point(point + Vector3(0, 0.6, 0))


func update(time: float) -> void:
	for move in _moving:
		move.call(time)


func animate(move: Callable) -> void:
	_moving.append(move)


## Duvarda yer ayırır. along: duvar boyunca orta nokta (arka ve ön duvarda z, yanlarda salonun x'i), y zeminden.
func claim(wall: String, along: float, y: float, size: Vector2) -> Rect2:
	var rect := Rect2(Vector2(along, y) - size * 0.5, size)
	claims[wall].append(rect)
	return rect


func is_free(wall: String, rect: Rect2) -> bool:
	return not claims[wall].any(func(taken: Rect2) -> bool: return taken.grow(GAP).intersects(rect))


## Duvarın yüzündeki nokta ve içeri bakan yön.
func on_wall(wall: String, along: float, y: float, away := 0.03) -> Transform3D:
	match wall:
		"back":
			return Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(space.end.x - away, space.position.y + y, along))
		"front":
			return Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(space.position.x + away, space.position.y + y, along))
		"left":
			return Transform3D(Basis.IDENTITY, at(along, y, space.position.z + away))
	return Transform3D(Basis(Vector3.UP, PI), at(along, y, space.end.z - away))


func paint(color: Color) -> StandardMaterial3D:
	return DKGreybox.paint(color)


func light(point: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.position = point
	lamp.light_cull_mask = LAYER
	root.add_child(lamp)
	return lamp


## room: yazının sığacağı genişlik; uzun yazı küçülür, taşmaz.
func text(words: String, point: Vector3, unit: float, color: Color, yaw: float, room := INF) -> Label3D:
	var label := DKType.sign_label(root, words, point, yaw, DKType.fit(words, unit, room), color)
	label.layers = LAYER
	return label


## Döşemeli yüzey, dört metrelik parçalar hâlinde: her parça yakınındaki lambalardan ışık alır.
## "boya" düz boyadır: yüzey döşenmez, alttaki kutunun rengi görünür.
func surface(layer: int, corner: Vector3, right: Vector3, up: Vector3, tint := Color.WHITE) -> void:
	if layer < 0:
		return
	var across := maxi(1, roundi(right.length() / 4.0))
	var over := maxi(1, roundi(up.length() / 4.0))
	for i in across:
		for j in over:
			kit.panel(layer, corner + right * i / across + up * j / over, right / across, up / over, tint)


func _shell(windows: Array) -> void:
	var a := space.position
	var b := space.end
	var wall := Color(str(config["wall"]))
	var length := b.z - a.z
	var center := space.get_center()
	var look: Dictionary = config["surface"]
	var tint := Color(str(look.get("tint", "#ffffff")))
	var dado := float(look.get("dado_height", 1.2))
	box.box("ground", paint(Color(0.4, 0.37, 0.32)), Vector3(center.x, a.y - 0.1, center.z), Vector3(space.size.x, 0.2, length))
	if look["floor"] == "karo":
		_tiles(Color(str(look["floor_tint"])), Color(str(look["floor_dark"])))
	else:
		surface(_layer(look["floor"]), Vector3(a.x, a.y + 0.004, b.z), Vector3(space.size.x, 0, 0), Vector3(0, 0, -length), Color(str(look.get("floor_tint", "#ffffff"))))
	# Eşik: peronla salon arası
	box.box("sill", paint(Color(0.38, 0.36, 0.33)), Vector3((DKStationBuilder.BACK + a.x) * 0.5, a.y - 0.1, door_z), Vector3(a.x - DKStationBuilder.BACK, 0.2, 2.8))
	var front_holes: Array = windows.duplicate()
	front_holes.append([door_z - DOOR.x * 0.5, door_z + DOOR.x * 0.5, a.y, a.y + DOOR.y])
	front_holes.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	var back_holes := town_door()
	box.wall_along_z("front", paint(wall), a.x - WALL * 0.5, WALL, Vector2(a.z, b.z), Vector2(a.y, b.y), front_holes)
	box.wall_along_z("back", paint(wall), b.x + WALL * 0.5, WALL, Vector2(a.z, b.z), Vector2(a.y, b.y), back_holes)
	for z in [a.z - WALL * 0.5, b.z + WALL * 0.5]:
		box.wall_along_x("side%d" % int(z), paint(wall), z, WALL, Vector2(a.x, b.x), Vector2(a.y, b.y))
	for hole in front_holes:
		claim("front", (hole[0] + hole[1]) * 0.5, (hole[2] + hole[3]) * 0.5 - a.y, Vector2(hole[1] - hole[0] + 0.3, hole[3] - hole[2] + 0.3))
	claim("front", door_z, 1.25, Vector2(DOOR.x + 2.0, 2.7))      # açık kanatların arkası
	for hole in back_holes:
		claim("back", (hole[0] + hole[1]) * 0.5, 1.3, Vector2(hole[1] - hole[0] + 2.0, 2.9))
	# Dokulu yüzler: dipte lambri, üstünde duvar
	var trim := paint(Color(str(look.get("trim", "#47331f"))))
	for band in [[look.get("dado", look["wall"]), a.y, a.y + dado, Color(str(look.get("dado_tint", "#ffffff")))], [look["wall"], a.y + dado, b.y, tint]]:
		var up := Vector3(0, float(band[2]) - float(band[1]), 0)
		if up.y < 0.05:
			continue
		var layer := _layer(band[0])
		for side in [[front_holes, a.x + SKIN, -1.0], [back_holes, b.x - SKIN, 1.0]]:
			for part in box._wall_parts(Vector2(a.z, b.z), Vector2(band[1], band[2]), _within(side[0], band[1], band[2])):
				var rect: Rect2 = part
				surface(layer, Vector3(side[1], rect.position.y, rect.position.x if side[2] > 0.0 else rect.end.x), Vector3(0, 0, rect.size.x * side[2]), Vector3(0, rect.size.y, 0), band[3])
		surface(layer, Vector3(a.x, band[1], a.z + SKIN), Vector3(space.size.x, 0, 0), up, band[3])
		surface(layer, Vector3(b.x, band[1], b.z - SKIN), Vector3(-space.size.x, 0, 0), up, band[3])
	for part in box._wall_parts(Vector2(a.z, b.z), Vector2(a.y + dado - 0.03, a.y + dado + 0.03), _within(back_holes, a.y + dado - 0.03, a.y + dado + 0.03)):
		var rect: Rect2 = part
		box.box("trim", trim, Vector3(b.x - 0.02, rect.get_center().y, rect.get_center().x), Vector3(0.05, 0.06, rect.size.x), false)
	for z in [a.z + 0.02, b.z - 0.02]:
		box.box("trim", trim, Vector3(center.x, a.y + dado, z), Vector3(space.size.x, 0.06, 0.05), false)
	_door_frame(a.x, 1.0, door_z, trim)
	for hole in back_holes:
		_door_frame(b.x, -1.0, (hole[0] + hole[1]) * 0.5, trim)
	surface(_layer(look["ceiling"]), Vector3(a.x, b.y - 0.004, a.z), Vector3(space.size.x, 0, 0), Vector3(0, 0, length), Color(str(look.get("ceiling_tint", "#ffffff"))))
	box.box("ceiling", paint(Color(str(look["ceiling_tint"])) if look["ceiling"] == "boya" else wall.lightened(0.2)), Vector3(center.x, b.y + 0.05, center.z), Vector3(space.size.x, 0.1, length), false)
	for i in int(look.get("beams", 3)):
		box.box("beam%d" % i, trim, Vector3(center.x, b.y - 0.1, a.z + length * (i + 1) / (int(look.get("beams", 3)) + 1.0)), Vector3(space.size.x, 0.2, 0.22), false)


## Arka duvardaki, kasabaya açılan kapı. Kasabası olmayan garda boş liste.
func town_door() -> Array:
	if not config.has("town_door"):
		return []
	var z := float(config["town_door"])
	return [[z - DOOR.x * 0.5, z + DOOR.x * 0.5, space.position.y, space.position.y + DOOR.y]]


func _layer(surface_name: String) -> int:
	return -1 if surface_name == "boya" else DKStationKit.WALLS.get(surface_name, DKStationKit.TAHTA)


## Boşlukların bu yükseklik kuşağına düşen parçaları.
func _within(holes: Array, low: float, high: float) -> Array:
	var out: Array = []
	for hole in holes:
		if hole[3] > low and hole[2] < high:
			out.append([hole[0], hole[1], maxf(hole[2], low), minf(hole[3], high)])
	return out


## Karo zemin: iki tonlu döşeme.
func _tiles(pale: Color, dark: Color) -> void:
	var rows := ceili(space.size.z / TILE)
	var columns := ceili(space.size.x / TILE)
	for i in rows:
		for j in columns:
			var size := Vector2(space.size.x / columns, space.size.z / rows)
			box.box("floor%d-%d" % [i / 4, j / 4], paint(pale if (i + j) % 2 == 0 else dark), Vector3(space.position.x + size.x * (j + 0.5), space.position.y + 0.002, space.position.z + size.y * (i + 0.5)), Vector3(size.x, 0.006, size.y), false)


## Pervaz ve içeri açık duran iki kanat. way: salonun içi hangi yönde (x).
## Pervaz boşluğun içine 1,5 cm taşar: duvarın kesitiyle aynı düzlemde kalırsa iki yüzey titreşir.
func _door_frame(x: float, way: float, z: float, trim: Material) -> void:
	var y := space.position.y
	for side in [-1, 1]:
		box.box("doortrim", trim, Vector3(x + 0.02 * way, y + DOOR.y * 0.5, z + side * (DOOR.x * 0.5 + 0.045)), Vector3(0.12, DOOR.y, 0.12), false)
		box.box("leaf", paint(DKStationBuilder.WOOD), Vector3(x + 0.43 * way, y + 1.22, z + side * (DOOR.x * 0.5 + 0.1)), Vector3(0.82, 2.4, 0.06), false)
		box.box("leaf", paint(Color(0.66, 0.5, 0.22)), Vector3(x + 0.74 * way, y + 1.1, z + side * (DOOR.x * 0.5 + 0.05)), Vector3(0.04, 0.2, 0.08), false)
	box.box("doortrim", trim, Vector3(x + 0.02 * way, y + DOOR.y + 0.045, z), Vector3(0.124, 0.12, DOOR.x + 0.21), false)


## Tablolar duvarlara sırayla dağılır; her biri en geniş boşluğun ortasına asılır.
func _pictures() -> void:
	var ids: Array = config.get("pictures", [])
	var walls := ["back", "left", "right", "front"]
	var rail := float((config["surface"] as Dictionary).get("dado_height", 1.2)) + 0.1      # lambri pervazının üstü
	for i in ids.size():
		var id := str(ids[i])
		var width: float = {"baskan": 0.72, "atlas": 1.5, "arma": 1.0}.get(id, 1.0 if DKPoster.PAINTINGS.has(id) else 0.72)
		var size := DKPoster.size_of(id, width)
		var y := maxf(1.75, size.y * 0.5 + rail)
		for step in walls.size():
			var wall: String = walls[(i + step) % walls.size()]
			var along := _free_spot(wall, y, size)
			if not is_nan(along):
				claim(wall, along, y, size)
				var spot := on_wall(wall, along, y)
				DKPoster.hang(root, id, spot.origin, spot.basis.get_euler().y, width, LAYER)
				views.append(Transform3D(spot.basis.rotated(Vector3.UP, PI), Vector3(spot.origin.x, space.position.y, spot.origin.z) + spot.basis.z * 1.15))
				break


## Bu boydaki resmin sığdığı en geniş boşluğun ortası, yoksa NAN.
func _free_spot(wall: String, y: float, size: Vector2) -> float:
	var from := space.position.z if wall in ["back", "front"] else 0.0
	var to := space.end.z if wall in ["back", "front"] else space.size.x
	var best := NAN
	var widest := 0.0
	var start := NAN
	var along := from + 0.2 + size.x * 0.5
	while along <= to - 0.2 - size.x * 0.5 + 0.05:
		if is_free(wall, Rect2(Vector2(along, y) - size * 0.5, size)):
			if is_nan(start):
				start = along
			if along - start >= widest:
				widest = along - start
				best = (along + start) * 0.5
		else:
			start = NAN
		along += 0.05
	return best


func _lamps() -> void:
	var look: Dictionary = config["lamps"]
	var color := Color(str(look["color"]))
	var kind := str(look["kind"])
	var count := int(look["count"])
	var drop := minf(float(look.get("drop", 1.4)), space.size.y - 2.6)
	for i in count:
		var point := Vector3(space.get_center().x, space.end.y - drop, space.position.z + space.size.z * (i + 0.5) / count)
		var bulb := DKGreybox.glow(color.lerp(Color.WHITE, 0.35))
		var iron := paint(DKStationBuilder.DARK)
		match kind:
			"tube":
				for side in [-0.25, 0.25]:
					box.box("cord", iron, point + Vector3(0, drop * 0.5, side * 2.4), Vector3(0.02, drop, 0.02), false)
				box.box("shade", paint(Color(0.6, 0.62, 0.62)), point + Vector3(0, 0.05, 0), Vector3(0.24, 0.07, 1.6), false)
				box.box("bulb", bulb, point, Vector3(0.08, 0.05, 1.5), false)
			"lantern":
				box.box("cord", iron, point + Vector3(0, drop * 0.5 + 0.1, 0), Vector3(0.03, drop - 0.2, 0.03), false)
				for y in [-0.14, 0.17]:
					box.box("shade", iron, point + Vector3(0, y, 0), Vector3(0.26, 0.05, 0.26), false)
				for x in [-0.11, 0.11]:
					for z in [-0.11, 0.11]:
						box.box("shade", iron, point + Vector3(x, 0.01, z), Vector3(0.02, 0.3, 0.02), false)
				box.box("bulb", bulb, point, Vector3(0.11, 0.18, 0.11), false)
			"chandelier":
				box.box("cord", iron, point + Vector3(0, drop * 0.5, 0), Vector3(0.05, drop, 0.05), false)
				var brass := paint(Color(0.66, 0.5, 0.22))
				for k in 8:
					var turn := TAU * k / 8.0
					var arm := Vector3(cos(turn), 0, sin(turn))
					box.box("shade", brass, point + arm * 0.36, Vector3(0.72, 0.035, 0.035), false, Vector3(0, -turn, 0))
					box.box("shade", brass, point + arm * 0.7 + Vector3(0, 0.05, 0), Vector3(0.12, 0.05, 0.12), false, Vector3(0, -turn, 0))
					box.box("bulb", bulb, point + arm * 0.7 + Vector3(0, 0.15, 0), Vector3(0.09, 0.15, 0.09), false, Vector3(0, -turn, 0))
				box.box("shade", brass, point - Vector3(0, 0.06, 0), Vector3(0.2, 0.2, 0.2), false, Vector3(0, PI * 0.25, 0))
			_:
				box.box("cord", iron, point + Vector3(0, drop * 0.5, 0), Vector3(0.04, drop, 0.04), false)
				box.box("shade", paint(Color(0.2, 0.3, 0.26)), point + Vector3(0, 0.03, 0), Vector3(0.5, 0.1, 0.5), false)
				box.box("bulb", bulb, point - Vector3(0, 0.05, 0), Vector3(0.24, 0.08, 0.24), false)
		var lamp := light(point - Vector3(0, 0.25, 0), color, float(look.get("energy", 1.25)), float(look.get("reach", 6.5)))
		if i == int(look.get("faulty", -1)):
			var full := lamp.light_energy
			animate(func(time: float) -> void: lamp.light_energy = full * (0.15 if fmod(time, 5.3) < 0.12 or fmod(time * 1.7, 3.1) < 0.1 else 1.0))
