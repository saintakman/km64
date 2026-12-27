class_name DKStation
extends Node3D
## Bir gar ve içindeki hayat: nöbet tutan ve devriye gezen askerler, satıcılar, bekleyenler, gezinenler.
## Görünüm ve sayılar data/station_life.json içindedir. DKWorldScroller tren yaklaşınca kurar, uzaklaşınca siler.

signal spoke(who: String, line: String)

const NAMES := {
	"soldier": "Asker", "officer": "Subay", "railwayman": "Hareket memuru", "sweeper": "Süpürücü", "vendor": "Satıcı",
	"citizen": "Yolcu", "walker": "Yolcu", "sitting": "Yolcu", "worker": "İşçi", "child": "Çocuk",
	"clerk": "Gişe memuru", "buffet": "Büfeci", "hall": "Bekleyen",
	"miner": "Madenci", "logger": "Oduncu", "hunter": "Avcı", "mason": "Taşçı", "smith": "Demirci", "fisher": "Balıkçı", "nurse": "Hemşire", "student": "Öğrenci",
	"hostess": "Kadın", "madam": "Müdire", "teacher": "Öğretmen", "office": "Memur", "elder": "İhtiyar", "driver": "Şoför", "seamstress": "Terzi", "doctor": "Doktor", "mother": "Anne",
}
const GROUPS := [3.5, 10.0, 16.5, -28.7, 23.0, -20.5, 29.5, 36.0, -35.0]      ## ayakta bekleyen grupların z'si; ikisi ateşin başıdır
const SHIFT := ["worker", "miner", "mason", "smith"]                          ## kontrol kapısında sıraya girenler
const LANE := Vector2(2.4, 4.6)        ## kapı kuyruğuna ayrılan şerit; duran insanlar ve eşya buraya konmaz

var code := ""
var clock_seconds := 0.0
var people: Array[DKFigure] = []
var errands: DKErrands

var _builder: DKStationBuilder
var _life: Dictionary
var _rng := RandomNumberGenerator.new()
var _time := 0.0
var _standing := 0             ## peronda ayakta duran kaçıncı kişi
var _queued := 0
var _next_shop := 0.0
var _walkers: Array = []       ## kurulurken biriken gezenler: [rol, bölge, hız, sözler]
var _recent: Array = []        ## son kurulan insanların modelleri


func setup(data: DKDataLoader, station_code: String) -> void:
	code = station_code
	_life = data.station_life
	_rng.seed = hash(code)
	var config: Dictionary = _life["stations"][code]
	_builder = DKStationBuilder.new(self, code, config, _life["stalls"], data.towns.get(code, {}))
	errands = DKErrands.new(self, _builder, _rng)
	for spot in _builder.stall_spots:
		var vendor := _person("vendor", spot["at"], -PI * 0.5, "vendor", _life["stalls"][spot["id"]]["lines"])
		vendor.name = "Vendor_" + spot["id"]
	for role in config["people"]:
		var count := int(config["people"][role])
		if not DKDaylight.is_day and not role in ["soldier", "officer", "railwayman"]:
			count = ceili(count * float(_life["night_crowd"]))
		for i in count:
			_place(role, i)
	if _builder.hall != null:
		_fill_hall(_builder.hall, config["hall"]["people"])
	if _builder.town != null:
		_fill_town(_builder.town)
	# Yerinde duranlar yerleşti; gezenler boş kalan yerlere dağılır
	for walker in _walkers:
		_send_round(walker)


## Kasabanın adı; kasabası olmayan garda "".
func town_name() -> String:
	return str(_builder.town.look["name"]) if _builder.town != null else ""


func is_in_town(at: Vector3) -> bool:
	return _builder.town != null and _builder.town.contains(to_local(at))


## Oyuncu bir dükkânın içinde mi?
func is_in_shop(at: Vector3) -> bool:
	return _builder.town != null and _builder.town.shop_at(to_local(at)) != null


## Kasabadaki dükkân; yoksa null.
func shop(id: String) -> DKShop:
	return _builder.town.shop(id) if _builder.town != null else null


## Salon kapısının perona bakan önü, dünya koordinatında; salonu olmayan garda INF.
func gate() -> Vector3:
	return to_global(Vector3(DKStationBuilder.BACK - 0.6, DKStationBuilder.PLATFORM, _builder.hall.door_z)) if _builder.hall != null else Vector3.INF


## İki nokta arasında yürünecek yol, dünya koordinatında.
func route(from: Vector3, to: Vector3) -> Array:
	var points := errands.map.path(to_local(from), to_local(to))
	return points.map(func(p: Vector3) -> Vector3: return to_global(p)) if not points.is_empty() else [to]


## Oyuncu garın salonunda mı? Konum dünya koordinatındadır.
func is_in_hall(at: Vector3) -> bool:
	return _builder.hall != null and _builder.hall.contains(to_local(at))


## Salondakiler: gişe kuyruğu, büfe, sıralarda oturan, okuyan ve uyuyanlar, gezinenler. Kimler olduğu hall.people.crowd içindedir.
func _fill_hall(hall: DKStationHall, counts: Dictionary) -> void:
	var layer := DKStationHall.LAYER
	var crowd: Array = counts["crowd"]
	if hall.clerk != Vector3.INF:
		_person("clerk", hall.clerk, -PI * 0.5, "idle", [], layer)
	if hall.buffet != Vector3.INF:
		_person("buffet", hall.buffet, -PI * 0.5, "vendor", [], layer)
		_person(_pick(crowd), hall.buffet_front, PI * 0.5, "idle", [], layer)
	for i in mini(int(counts["soldier"]), hall.guards.size()):
		_person("soldier", hall.guards[i].origin, hall.guards[i].basis.get_euler().y, "guard", [], layer)
	for i in mini(_crowd(counts["queue"]), hall.queue.size()):
		_person(_pick(crowd), hall.queue[i], PI * 0.5, "idle", [], layer)
	for i in mini(_crowd(counts["stand"]), hall.stands.size()):
		var spot := hall.stands[i]
		_person(_pick(crowd), spot.origin, spot.basis.get_euler().y, "idle", [], layer)
	var order := range(hall.seats.size())
	for i in mini(_crowd(counts["sitting"]), order.size()):
		var index: int = order.pop_at(_rng.randi() % order.size())
		var seat := hall.seats[index]
		_person(_pick(crowd), seat.origin - Vector3(0, DKFigure.HIP - 0.1, 0), seat.basis.get_euler().y, "read" if i % 3 == 1 else "sit", [], layer)
	for i in int(counts["walker"]):
		_walkers.append([_pick(crowd), "hall", _rng.randf_range(0.8, 1.15), []])
	for exhibit in hall.exhibits:
		_exhibit(exhibit, _life["stations"][code]["hall"]["exhibits"])


## Meydan ve sokaktakiler. Gece kuyruklar kısalır.
func _fill_town(town: DKTown) -> void:
	var y := DKStationBuilder.GROUND
	var words: Dictionary = town.look["lines"]
	for entry in town.look["people"]:
		if not DKDaylight.is_day and not entry[0] in ["soldier", "officer", "child", "mother"] and _rng.randf() > float(_life["night_crowd"]) + 0.2:
			continue
		_person(entry[0], Vector3(entry[1], y, entry[2]), float(entry[3]), entry[4], words.get(entry[0], []))
	for entry in town.look["benches_taken"]:
		var seat := town.seats[int(entry[1])]
		_person(entry[0], seat.origin - Vector3(0, DKFigure.HIP - 0.1, 0), seat.basis.get_euler().y, "sit", words.get(entry[0], []))
	for stall in town.stalls:
		_person("vendor", stall["at"] + Vector3(0.72, 0, 0.2), -PI * 0.5, "vendor", _life["stalls"][stall["id"]]["lines"])
	for entry in town.look["walks"]:
		if entry[0] == "soldier":
			var points: Array = entry[2].map(func(p: Array) -> Vector3: return Vector3(p[0], y, p[1]))
			_walk(_person(entry[0], points[0], 0.0, "guard", words.get(entry[0], [])), points, float(entry[1]))
		else:
			_walkers.append([entry[0], "town", float(entry[1]), words.get(entry[0], [])])
	for exhibit in town.exhibits:
		_exhibit(exhibit, town.look["exhibits"])


## Dükkânın içindekiler: esnaf, müşteri, masadakiler. Adları ve sözleri towns.json "rooms" içindedir.
func furnish(shop: DKShop) -> void:
	if shop.furnished:
		return
	shop.furnish()
	var words: Dictionary = _builder.town.look["rooms"].get(shop.kind, {})
	for one in shop.cast:
		var said: Dictionary = words.get("people", {}).get(one["key"], {})
		var turn: float = shop.rotation.y + float(one["yaw"])
		var figure := _person(one["role"], shop.transform * (one["at"] as Vector3), turn, one["mode"], said.get("lines", []), DKShop.LAYER, true, one["look"], str(said.get("name", "")))
		figure.avoids = false
		figure.set_meta("key", one["key"])
		shop.add_person(figure)
	for exhibit in shop.exhibits:
		_exhibit({"id": exhibit["id"], "at": shop.transform * (exhibit["at"] as Vector3), "size": (shop.basis * (exhibit["size"] as Vector3)).abs()}, words.get("exhibits", {}))


## Gezen biri boş bir yerde belirir ve işine koyulur.
func _send_round(walker: Array) -> void:
	var role: String = walker[0]
	var zone: String = walker[1]
	var spot := errands.reserve(zone, Vector3(0, -100, 0), false)
	if spot.is_empty():
		return
	var figure := _person(role, spot["at"], spot["yaw"], "sweep" if role == "sweeper" else "idle", walker[3], DKStationHall.LAYER if zone == "hall" else 1, true)
	figure.speed = walker[2]
	(figure.get_node("Talk") as DKInteractable).collision_layer = DKInteractable.TALK_LAYER
	errands.start(figure, zone, spot)


## Her gece aynı kalabalık olmasın: sayı günden güne bir eksik ya da bir fazla.
func _crowd(count: float) -> int:
	return maxi(int(count) + _rng.randi_range(-1, 1), 0) if count > 0.0 else 0


func _pick(roles: Array) -> String:
	return str(roles[_rng.randi() % roles.size()])


## Bakılınca okunan eşya: başlığı ve tek cümlesi veridedir.
func _exhibit(exhibit: Dictionary, words: Dictionary) -> void:
	if not words.has(exhibit["id"]):
		return
	var title: String = words[exhibit["id"]][0]
	var item := DKInteractable.create(self, exhibit["at"], (exhibit["size"] as Vector3) + Vector3.ONE * 0.04, func() -> String: return tr("%s: bak") % tr(title))
	item.name = "Exhibit_" + str(exhibit["id"])
	item.collision_layer = DKInteractable.TALK_LAYER | 1
	item.wait = DKInteractable.TALK_WAIT
	item.used.connect(func(steps: int) -> void:
		if steps > 0:
			spoke.emit(title, words[exhibit["id"]][1]))


## Perondan geçen biri: garın kalabalığından.
func _passer() -> String:
	return _pick(_life["stations"][code]["hall"]["people"]["crowd"])


func announcements() -> Array:
	return _life["stations"][code].get("announcements", [])


func _process(delta: float) -> void:
	_time += delta
	errands.update(delta)
	_builder.flicker(_time)
	if _builder.hall != null and is_in_hall(_watcher()):
		_builder.hall.update(_time)
	if _builder.town != null:
		var viewer := to_local(_watcher())
		_next_shop -= delta
		if _next_shop <= 0.0 and viewer.x > DKStationBuilder.BACK:
			# Salona girilince dükkânlar birer birer, en yakından başlayarak kurulur
			_next_shop = 0.12
			var bare := _builder.town.shops.filter(func(s: DKShop) -> bool: return not s.furnished)
			if not bare.is_empty():
				bare.sort_custom(func(a: DKShop, b: DKShop) -> bool: return a.position.distance_squared_to(viewer) < b.position.distance_squared_to(viewer))
				furnish(bare[0])
		for shop in _builder.town.shops:
			shop.update(shop.transform.affine_inverse() * viewer, _time, delta)
	if _builder.has_kit():
		_settle_haze()
	var minutes := clock_seconds / 60.0
	for i in _builder.clock_hands.size():
		var turn := fmod(minutes / 60.0, 12.0) / 12.0 if i % 2 == 0 else fmod(minutes, 60.0) / 60.0
		_builder.clock_hands[i].rotation.x = TAU * turn


## Garın kendi karı yağıyor mu?
func has_snowfall() -> bool:
	return _builder.has_kit()


## Oyuncu gara yaklaştıkça sis yoğunlaşır, uzaklaştıkça hattın havasına döner.
func _settle_haze() -> void:
	var camera := get_viewport().get_camera_3d()
	var environment := get_world_3d().environment
	if camera != null and environment != null:
		var away := absf(to_local(camera.global_position).z)
		DKDaylight.haze(environment, 1.0 - smoothstep(60.0, 170.0, away))


func _watcher() -> Vector3:
	var camera := get_viewport().get_camera_3d()
	return camera.global_position if camera != null else Vector3.ZERO


func _place(role: String, index: int) -> void:
	var y := DKStationBuilder.PLATFORM
	match role:
		"soldier":
			if index < _builder.guard_posts.size():
				var post := _builder.guard_posts[index]
				_person(role, post.origin, post.basis.get_euler().y, "guard")
			elif index % 2 == 0:
				# Nöbet: peron boyunca, yüzü trene dönük
				_person(role, Vector3(5.2, y, -17.0 + index * 9.0), -PI * 0.5, "guard")
			else:
				var z := -30.0 + index * 9.0
				_walk(_person(role, Vector3(5.0, y, z), 0.0, "guard"), [Vector3(5.0, y, z), Vector3(5.2, y, z + 19.0)], 0.95)
		"officer":
			_person(role, Vector3(5.0, y, -8.6 + index * 14.0), -PI * 0.5 - 0.3, "guard")
		"railwayman":
			_person(role, Vector3(2.9, y, -13.0), -PI * 0.5 + 0.5, "idle")
		"sweeper":
			_walkers.append([role, "platform", 0.6, []])
		"sitting":
			if index < _builder.seats.size():
				var seat := _builder.seats[(index * 5) % _builder.seats.size()]
				_person(_passer(), seat.origin - Vector3(0, DKFigure.HIP - 0.1, 0), -PI * 0.5, "sit")
		"walker":
			_walkers.append([_passer(), "platform", _rng.randf_range(0.9, 1.3), []])
		_:
			if _queued < _builder.queue_line.size() and role in SHIFT:
				_person(role, _builder.queue_line[_queued], 0.0 if _queued > 2 else PI * 0.5, "idle")
				_queued += 1
			else:
				_stand(role, _standing)
				_standing += 1


## Tezgâh önünde ya da ikişerli üçerli gruplar hâlinde bekleyenler.
func _stand(role: String, index: int) -> void:
	var y := DKStationBuilder.PLATFORM
	if index < _builder.stall_spots.size():
		var stall: Vector3 = _builder.stall_spots[index]["at"]
		_person(role, Vector3(stall.x - 1.75, y, stall.z + _rng.randf_range(-0.7, 0.5)), PI * 0.5, "idle")
		return
	var group := (index - _builder.stall_spots.size()) / 2
	var center := Vector3(5.7 + 0.4 * (group % 2), y, GROUPS[group % GROUPS.size()])
	if group >= GROUPS.size():
		center.z += 2.4
	var angle := index * PI + _rng.randf_range(-0.5, 0.5)
	var warm := _builder.fires.any(func(fire: Vector3) -> bool: return fire.distance_to(center) < 1.5)
	if warm:
		center = Vector3(5.7 if center.z > 0.0 else 6.6, y, 16.5 if center.z > 0.0 else -29.0)
	var offset := Vector3(sin(angle), 0, cos(angle)) * (0.85 if warm else 0.5)
	_person(role, center + offset, angle + PI, "warm" if warm else "chat")


func _walk(figure: DKFigure, points: Array, pace: float) -> void:
	figure.speed = pace
	figure.patrol(points)
	(figure.get_node("Talk") as DKInteractable).collision_layer = DKInteractable.TALK_LAYER


func _person(role: String, at: Vector3, yaw: float, mode: String, lines: Array = [], layers := 1, roams := false, changes := {}, title := "") -> DKFigure:
	var look := DKFigure.role_look(role, _rng)
	for _try in 5:      # yan yana ikiz durmasın
		if not look["model"] in _recent:
			break
		look = DKFigure.role_look(role, _rng)
	_recent.append(look["model"])
	if _recent.size() > 4:
		_recent.pop_front()
	look.merge(changes, true)
	if layers == DKShop.LAYER and roams:
		look.erase("rifle")
	var figure := DKFigure.create(look, mode, layers)
	figure.position = at if roams or mode == "vendor" or role in ["clerk", "buffet"] else errands.claim(at, mode in ["sit", "read", "cards"])
	figure.rotation.y = yaw
	add_child(figure)
	people.append(figure)
	var words: Array = lines if not lines.is_empty() else _life["lines"].get(role, _life["lines"]["hall" if layers == DKStationHall.LAYER else "citizen"])
	var who: String = NAMES[role] if title == "" else title
	var talk := DKInteractable.create(figure, Vector3(0, 0.88, 0), Vector3(0.5, 1.75, 0.42), func() -> String: return tr("%s: konuş") % tr(who))
	talk.name = "Talk"
	talk.collision_layer = DKInteractable.TALK_LAYER | 1
	talk.wait = DKInteractable.TALK_WAIT
	var next := [_rng.randi()]
	talk.used.connect(func(steps: int) -> void:
		if steps > 0 and not words.is_empty():
			next[0] += 1
			spoke.emit(who, words[next[0] % words.size()]))
	return figure
