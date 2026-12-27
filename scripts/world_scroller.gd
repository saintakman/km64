class_name DKWorldScroller
extends Node3D
## Trenin dışındaki dünya. Tren hep orijindedir (ileri = -Z, doğu = +X), manzara altından kayar.
## Böylece 362 km'lik hatta sayı hassasiyeti bozulmaz ve trende yürümek fizik sorunu çıkarmaz.
## Köy, istasyon ve duraklar route_map.json'daki kilometrelerine göre yerleşir.

const GROUND_Y := -1.15        ## vagon zemini 0, ray üstü -0.97
const CHUNK := 50.0            ## metre
const AHEAD := 330.0
const BEHIND := 170.0
const SLEEPER_GAP := 0.7
const TREES_PER_CHUNK := {"steppe": 7, "taiga": 46, "mountain": 26, "industrial": 5}
const SIGHT_CLEAR := 62.0      ## köy ve istasyonların önünde ağaç bırakılmayan yarıçap

const TREE_LEVELS := [[0.0, 35.0, 8, 4], [35.0, 70.0, 6, 3], [70.0, 120.0, 4, 2], [120.0, 0.0, 0, 0]]

signal someone_spoke(who: String, line: String)

var dark_settlements: Array = []   ## ışığı yanmayan köyler
var hut_lit := false               ## bu gece Km 64 makas kulübesinde ışık var mı
var travelled := 0.0
var day := 1                       ## yol kenarındaki insanlar gün gün değişir

var _data: DKDataLoader
var _meters_per_km := 100.0
var _chunks := {}
var _turned_at := -1.0
var _stale := false                ## yerler silindi, yeniden kurulmalı
var _places: Array = []            ## {"m", "build", "node"}
var _trees: Array[ArrayMesh] = []
var _sleepers: MultiMeshInstance3D
var _ground_material: ShaderMaterial
var _ground: MeshInstance3D
var _valley_material: ShaderMaterial
var _viaduct := Vector2.ZERO       ## [başladığı, bittiği metre]
var _tunnel := Vector2.ZERO
var _roadside := {}                ## DKRoadside.plan: parça numarası -> sahne
var _field := DKSnowField.new()    ## tümsekli kar
var _walkable: StaticBody3D         ## yalnızca gar dışında inilince kurulan zemin ve ağaç gövdeleri


func setup(data: DKDataLoader, meters_per_km: float) -> void:
	_data = data
	_meters_per_km = meters_per_km
	_trees = _make_trees()
	_build_track()
	for s in data.route_map["stations"]:
		_add_place(float(s["km"]), _build_station.bind(str(s["code"])))
	for s in data.route_map["trackside_settlements"]:
		_add_place(float(s["km"]), _build_settlement.bind(str(s["name"])),
			{"id": "OBS_DARK_SETTLEMENT", "place": str(s["name"]), "box": AABB(Vector3(11, -1.5, -36), Vector3(36, 6, 72))})
	_add_place(38.0, _build_blue_lamp, {"id": "OBS_KM38_LAMP", "place": "", "box": AABB(Vector3(8, -1.5, -4), Vector3(7, 4.5, 8))})
	_add_place(float(data.route_map["km64"]["km"]), _build_km64,
		{"id": "OBS_KM64_HUT_LIGHT", "place": "", "box": AABB(Vector3(6, -1.5, 4), Vector3(6, 4.5, 8))})
	_add_place(104.0, _build_smelter)
	for stop in data.route_map["optional_stops"]:
		if stop["id"] != "STOP_KM38_BLUE_LAMP":
			_add_place(float(stop["km"]), _build_stop.bind(stop))
	for mark in data.route_map["landmarks"]:
		match mark["id"]:
			"LM_SIGNAL_BOX_1977":
				_add_place(float(mark["km"]), _build_stop.bind(mark))
			"LM_VIADUCT":
				_viaduct = Vector2(mark["km_range"][0], mark["km_range"][1]) * meters_per_km
			"LM_TUNNEL":
				_tunnel = Vector2(mark["km_range"][0], mark["km_range"][1]) * meters_per_km
	_roadside = DKRoadside.plan(ceili(float(data.route_map["stations"].back()["km"]) * meters_per_km / CHUNK), CHUNK / meters_per_km,
		func(index: int) -> String: return _biome_at(index * CHUNK), _is_open)


## Yol kenarı sahnesi kurulabilecek parça: köy, gar, köprü ve tünelden uzak.
func _is_open(index: int) -> bool:
	var start := index * CHUNK
	if start + CHUNK > _viaduct.x and start < _viaduct.y or start + CHUNK > _tunnel.x and start < _tunnel.y:
		return false
	return not _near_place(start) and not _near_place(start + CHUNK * 0.5) and not _near_place(start + CHUNK)


## metre cinsinden trenin yolu. Sıçramalar da güvenlidir.
func set_travelled(meters: float) -> void:
	if meters == travelled and not _chunks.is_empty() and not _stale:
		return             # duran trende manzara yerindedir
	if _stale:
		_survey()
	_stale = false
	travelled = meters
	_ground_material.set_shader_parameter("travel", fposmod(meters, 4000.0))
	_level(meters)
	_sleepers.position.z = fposmod(meters, SLEEPER_GAP)
	var first := floori((meters - BEHIND) / CHUNK)
	var last := floori((meters + AHEAD) / CHUNK)
	for index in _chunks.keys():
		if index < first or index > last:
			_chunks[index].queue_free()
			_chunks.erase(index)
	for index in range(first, last + 1):
		if not _chunks.has(index):
			_chunks[index] = _build_chunk(index)
		_chunks[index].position.z = meters - index * CHUNK
	# Vadi görünürken düz zemin kalkar, kara parçalarını DKLineScenery.land kurar
	_ground.visible = meters + AHEAD + CHUNK < _viaduct.x or meters - BEHIND - CHUNK > _viaduct.y
	_valley_material.set_shader_parameter("travel", fposmod(meters, 4000.0))
	for place in _places:
		var ahead: float = place["m"] - meters
		var near := ahead < AHEAD and ahead > -BEHIND
		if near and place["node"] == null:
			place["node"] = Node3D.new()
			add_child(place["node"])
			place["build"].call(place["node"])
		elif not near and place["node"] != null:
			place["node"].queue_free()
			place["node"] = null
		if place["node"] != null:
			place["node"].position.z = -ahead


## Köyün, garın, köprünün ve yol kenarı sahnelerinin altı düz kalır.
func _survey() -> void:
	_field.flats.clear()
	for place in _places:
		_field.flats.append(Vector2(place["m"], SIGHT_CLEAR))
	for span in [_viaduct, _tunnel]:
		_field.flats.append(Vector2((span.x + span.y) * 0.5, (span.y - span.x) * 0.5 + AHEAD + BEHIND + CHUNK * 5.0))
	for index in _roadside:
		_field.flats.append(Vector2((index + 0.5) * CHUNK, CHUNK * 0.5))


func _level(meters: float) -> void:
	if _field.flats.is_empty():
		_survey()
	var near := PackedVector4Array()
	for spot in _field.flats:
		var z := meters - spot.x
		if z + spot.y + DKSnowField.SOFT > -AHEAD - 100.0 and z - spot.y - DKSnowField.SOFT < BEHIND + 60.0 and near.size() < 12:
			near.append(Vector4(z, spot.y, 0, 0))
	_ground_material.set_shader_parameter("flat_count", near.size())
	near.resize(12)
	_ground_material.set_shader_parameter("flats", near)


## Trenin tam boyu tünelde mi?
func in_tunnel() -> bool:
	return travelled > _tunnel.x + 8.0 and travelled < _tunnel.y - 8.0


## Burada trenden inilemez: "viaduct", "tunnel" ya da "".
func no_footing() -> String:
	if travelled > _viaduct.x - 70.0 and travelled < _viaduct.y + 80.0:
		return "viaduct"
	if travelled > _tunnel.x - 60.0 and travelled < _tunnel.y + 45.0:
		return "tunnel"
	return ""


## Tren gar dışında dururken çevresinde yürünecek zemini kurar ya da kaldırır.
func set_walkable(value: bool) -> void:
	if _walkable != null:
		_walkable.queue_free()
		_walkable = null
	if not value:
		return
	_walkable = StaticBody3D.new()
	add_child(_walkable)
	_add_shape(_field.walkable(travelled, 80.0, 120.0), Vector3(0, GROUND_Y, 0))
	var trunk := CylinderShape3D.new()
	trunk.radius = 0.45
	trunk.height = 4.0
	for index in _chunks:
		var chunk: Node3D = _chunks[index]
		for spot in chunk.get_meta("trees"):
			var at: Vector3 = chunk.position + spot.origin
			if absf(at.x) < 55.0 and absf(at.z) < 90.0:
				_add_shape(trunk, Vector3(at.x, GROUND_Y + 2.0, at.z))


func _add_shape(shape: Shape3D, at: Vector3) -> void:
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = at
	_walkable.add_child(collision)


## Seyir defterine geçebilecek, şu an kurulu yerler: {"id", "place", "km", "box"}
func sights() -> Array:
	var out: Array = []
	for place in _places:
		if place["node"] == null or place["sight"].is_empty():
			continue
		var sight: Dictionary = place["sight"]
		if sight["id"] == "OBS_DARK_SETTLEMENT" and not dark_settlements.has(sight["place"]):
			continue
		if sight["id"] == "OBS_KM64_HUT_LIGHT" and not hut_lit:
			continue
		var box: AABB = sight["box"]
		out.append({"id": sight["id"], "place": sight["place"], "km": roundi(place["km"]),
			"box": AABB(box.position + Vector3(0, 0, place["node"].position.z), box.size)})
	return out


## Yeni gün: yol kenarındaki insanlar değişir.
func set_day(new_day: int) -> void:
	day = new_day
	for index in _chunks.keys():
		_chunks[index].free()
	_chunks.clear()
	_stale = true


func visible_places() -> int:
	return _places.filter(func(p: Dictionary) -> bool: return p["node"] != null).size()


func _add_place(km: float, build: Callable, sight := {}) -> void:
	_places.append({"km": km, "m": km * _meters_per_km, "build": build, "node": null, "sight": sight})


## Dönüş yolunda hattı at_km'den geriye çevirir; -1 eski hâline getirir. Yola eklenen misafirler silinir.
func turn(at_km: float) -> void:
	for place in _places:
		if place["node"] != null:
			place["node"].free()
			place["node"] = null
		place["m"] = (at_km - place["km"] if at_km >= 0.0 else place["km"]) * _meters_per_km
	_places = _places.filter(func(p: Dictionary) -> bool: return not p.get("guest", false))
	_turned_at = at_km
	_stale = true


## Yol kenarı sahnesi kurulabilecek açık arazi mi?
func is_open_km(km: float) -> bool:
	return _is_open(floori(km * _meters_per_km / CHUNK))


func biome_at(km: float) -> String:
	return _biome_at(km * _meters_per_km)


## Bugünün misafirlerini hattan siler.
func drop_guests() -> void:
	for place in _places:
		if place.get("guest", false) and place["node"] != null:
			place["node"].free()
			place["node"] = null
	_places = _places.filter(func(p: Dictionary) -> bool: return not p.get("guest", false))


## Hat boyunda bekleyen biri: yalnızca bu seferde kurulur. build(kök) çağrılır.
func add_guest(km: float, build: Callable) -> void:
	_add_place(km, build)
	_places.back()["guest"] = true
	_places.back()["m"] = (_turned_at - km if _turned_at >= 0.0 else km) * _meters_per_km
	_stale = true


func _biome_at(meters: float) -> String:
	var biome := "steppe"
	for s in _data.route_map["stations"]:
		if meters >= float(s["km"]) * _meters_per_km:
			biome = str(s["biome"])
	return biome


func _build_track() -> void:
	var ground := MeshInstance3D.new()
	_ground = ground
	ground.mesh = DKSnowField.mesh(640.0)
	ground.custom_aabb = AABB(Vector3(-250, -1, -320), Vector3(500, 6, 640))
	ground.position = Vector3(0, GROUND_Y, -100)
	_ground_material = ShaderMaterial.new()
	_ground_material.shader = preload("res://scripts/snow_ground.gdshader")
	ground.material_override = _ground_material
	_valley_material = _ground_material.duplicate()
	_valley_material.set_shader_parameter("ballast", Color(0.5, 0.56, 0.66))      # vadide ray yatağı yok
	_ground_material.set_shader_parameter("swell", 1.0)
	add_child(ground)
	var box := DKGreybox.new(self)
	for x in [-DKTrainCar.GAUGE, DKTrainCar.GAUGE]:
		box.box("rail", DKGreybox.paint(Color(0.34, 0.33, 0.36), 0.02), Vector3(x, GROUND_Y + 0.12, -90), Vector3(0.07, 0.14, 420), false)
	box.finish()
	var sleeper := BoxMesh.new()
	sleeper.size = Vector3(2.8, 0.1, 0.24)
	sleeper.material = DKGreybox.paint(Color(0.22, 0.17, 0.14))
	var count := 460
	_sleepers = MultiMeshInstance3D.new()
	_sleepers.multimesh = MultiMesh.new()
	_sleepers.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_sleepers.multimesh.mesh = sleeper
	_sleepers.multimesh.instance_count = count
	for i in count:
		_sleepers.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0, GROUND_Y + 0.02, 90 - i * SLEEPER_GAP)))
	add_child(_sleepers)


## 50 metrelik manzara. Aynı indeks her zaman aynı manzarayı verir.
func _build_chunk(index: int) -> Node3D:
	var chunk := Node3D.new()
	add_child(chunk)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([761, index])
	var start := index * CHUNK
	var spots: Array[Transform3D] = []
	var biome := _biome_at(start)
	for _i in int(TREES_PER_CHUNK[biome]):
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var x := side * (7.0 + pow(rng.randf(), 1.6) * 70.0)
		var z := rng.randf() * CHUNK
		var height := rng.randf_range(0.75, 1.5)
		var turn := rng.randf() * TAU
		if (side > 0.0 or x > -14.0) and _near_place(start + z):
			continue
		if _roadside.has(index) and DKRoadside.covers(_roadside[index], x, z):
			continue
		if start >= _tunnel.x and start < _tunnel.y:
			continue
		if start >= _viaduct.x and start < _viaduct.y:
			if absf(x) < 9.0:
				continue
			height *= 1.3
			spots.append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(1, height, 1)), Vector3(x, GROUND_Y - DKLineScenery.VALLEY - 0.1, -z)))
			continue
		spots.append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(1, height, 1) * rng.randf_range(0.85, 1.2)), Vector3(x, GROUND_Y - 0.1 + _field.height(x, start + z), -z)))
	chunk.set_meta("trees", spots)
	if not spots.is_empty():
		for level in _trees.size():
			var trees := MultiMeshInstance3D.new()
			trees.multimesh = MultiMesh.new()
			trees.multimesh.transform_format = MultiMesh.TRANSFORM_3D
			trees.multimesh.mesh = _trees[level]
			trees.multimesh.instance_count = spots.size()
			for i in spots.size():
				trees.multimesh.set_instance_transform(i, spots[i])
			trees.material_override = DKGreybox.painted(true)
			trees.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# Parçanın içindeki her ağaç düzeyini kendi uzaklığından seçer; hiçbiri bu düzeyde değilse ağ hiç çizilmez
			var reach := trees.multimesh.get_aabb().size.length() * 0.5 + 2.0
			trees.visibility_range_begin = maxf(float(TREE_LEVELS[level][0]) * DKGreybox.FADE - reach, 0.0)
			if TREE_LEVELS[level][1] > 0.0:
				trees.visibility_range_end = float(TREE_LEVELS[level][1]) + reach
			chunk.add_child(trees)
	var bridge := start >= _viaduct.x and start < _viaduct.y
	var bored := start >= _tunnel.x and start < _tunnel.y
	var scenery := DKLineScenery.new(chunk)
	if bridge:
		scenery.viaduct(_valley_material, is_equal_approx(start, _viaduct.x), is_equal_approx(start + CHUNK, _viaduct.y), absf(start + CHUNK * 0.5 - (_viaduct.x + _viaduct.y) * 0.5) < CHUNK * 0.75)
	elif bored:
		scenery.tunnel(is_equal_approx(start, _tunnel.x), is_equal_approx(start + CHUNK, _tunnel.y))
	else:
		if start + CHUNK > _viaduct.x - AHEAD - BEHIND - CHUNK * 4.0 and start < _viaduct.y + AHEAD + BEHIND + CHUNK * 4.0:
			DKLineScenery.land(chunk, _ground_material)
		scenery.ridge(biome, rng)
		scenery.said = _spoken
		if _roadside.has(index) and _is_open(index):
			DKRoadside.new(scenery, _roadside[index], index, day)
	scenery.finish()
	if bridge or bored:
		return chunk
	var box := DKGreybox.new(chunk)
	var wood := DKGreybox.paint(Color(0.17, 0.14, 0.12))
	# Telgraf direği ve teli
	box.box("pole", wood, Vector3(-4.6, GROUND_Y + 3.0, 0), Vector3(0.16, 6.0, 0.16), false)
	box.box("pole", wood, Vector3(-4.6, GROUND_Y + 5.6, 0), Vector3(1.3, 0.1, 0.1), false)
	for x in [-5.1, -4.1]:
		box.box("wire", DKGreybox.glow(Color(0.05, 0.06, 0.08)), Vector3(x, GROUND_Y + 5.6, -CHUNK * 0.5), Vector3(0.025, 0.025, CHUNK), false)
	var km := start / _meters_per_km
	if start >= 0.0 and is_equal_approx(km, roundf(km)) and not _at_station(km):
		_build_km_post(chunk, box, int(roundf(km)))
	box.finish()
	return chunk


func _at_station(km: float) -> bool:
	return _data.route_map["stations"].any(func(s: Dictionary) -> bool: return is_equal_approx(float(s["km"]), km))


func _near_place(meters: float) -> bool:
	return _places.any(func(p: Dictionary) -> bool: return absf(p["m"] - meters) < SIGHT_CLEAR)


## Siyah-beyaz kilometre direği, sayısı iki yönden okunur.
func _build_km_post(chunk: Node3D, box: DKGreybox, km: int) -> void:
	for i in 5:
		var color := Color(0.78, 0.8, 0.82) if i % 2 == 0 else Color(0.07, 0.07, 0.08)
		box.box("post", DKGreybox.paint(color), Vector3(2.7, GROUND_Y + 0.17 + i * 0.34, 0), Vector3(0.2, 0.34, 0.2), false)
	box.box("post", DKGreybox.paint(Color(0.78, 0.8, 0.82)), Vector3(2.7, GROUND_Y + 1.95, 0), Vector3(0.62, 0.42, 0.1), false)
	for back in [false, true]:
		_label(chunk, str(km), Vector3(2.7, GROUND_Y + 1.95, -0.06 if back else 0.06), PI if back else 0.0, 0.021, Color(0.05, 0.05, 0.06))


func _label(parent: Node3D, text: String, at: Vector3, yaw: float, pixel: float, color: Color) -> void:
	DKType.sign_label(parent, text, at, yaw, pixel, color).visibility_range_end = 90.0


func _house(box: DKGreybox, at: Vector2, size: Vector3, lit: bool, wall: Color) -> void:
	var base := Vector3(at.x, GROUND_Y + size.y * 0.5, at.y)
	box.box("village", DKGreybox.paint(wall), base, size)
	var roof := PrismMesh.new()
	roof.size = Vector3(size.z + 0.8, size.y * 0.55, size.x + 0.6)
	box.add_mesh("village", DKGreybox.paint(Color(0.52, 0.57, 0.66)), roof,
		Transform3D(Basis(Vector3.UP, PI * 0.5), base + Vector3(0, size.y * 0.775, 0)))
	box.box("village", DKGreybox.paint(Color(0.2, 0.17, 0.16)), base + Vector3(size.x * 0.2, size.y * 0.95, size.z * 0.2), Vector3(0.5, size.y * 0.7, 0.5), false)
	# Pencereler raya (batıya) bakar
	var glass := DKDaylight.lamp(Color(1.0, 0.68, 0.28) if lit else Color(0.03, 0.035, 0.05))
	for z in [-size.z * 0.25, size.z * 0.25]:
		box.box("window", glass, base + Vector3(-size.x * 0.5, 0.1, z), Vector3(0.08, 0.9, 0.8), false)


## Köyün evleri bölgeye göre değişir; ışığı yanmayan köyün bacası da tütmez.
func _build_settlement(root: Node3D, settlement: String) -> void:
	var lit := not dark_settlements.has(settlement)
	var biome := "steppe"
	for s in _data.route_map["trackside_settlements"]:
		if str(s["name"]) == settlement:
			biome = str(s["biome"])
	var scenery := DKLineScenery.new(root)
	scenery.said = _spoken
	for chimney in scenery.settlement(settlement, biome, lit, day):
		_chimney_smoke(root, chimney)
	scenery.finish()


func _spoken(who: String, line: String) -> void:
	someone_spoke.emit(who, line)


func _build_stop(root: Node3D, stop: Dictionary) -> void:
	var scenery := DKLineScenery.new(root)
	scenery.said = _spoken
	scenery.stop(str(stop["id"]), str(stop["sign"]), str(stop["line"]))
	scenery.finish()


## Gündüz köyün boş mu dolu mu olduğu bacalardan anlaşılır: oturulan evin bacası tüter.
func _chimney_smoke(root: Node3D, at: Vector3) -> void:
	var smoke := CPUParticles3D.new()
	var puff := BoxMesh.new()
	puff.size = Vector3.ONE * 0.75
	smoke.mesh = puff
	smoke.material_override = DKGreybox.glow(Color(0.3, 0.3, 0.32, 0.42))
	smoke.amount = 9
	smoke.lifetime = 5.0
	smoke.preprocess = 5.0
	smoke.local_coords = true
	smoke.direction = Vector3(0.3, 1, 0.2)
	smoke.spread = 6.0
	smoke.gravity = Vector3(0.12, 0, 0.05)
	smoke.initial_velocity_min = 0.7
	smoke.initial_velocity_max = 1.1
	smoke.position = at
	root.add_child(smoke)


func _lamp(root: Node3D, box: DKGreybox, at: Vector3, color: Color, height: float, energy: float) -> void:
	box.box("village", DKGreybox.paint(Color(0.12, 0.12, 0.13)), Vector3(at.x, GROUND_Y + height * 0.5, at.z), Vector3(0.12, height, 0.12), false)
	box.box("bulb%s" % color.to_html(), DKDaylight.lamp(color), Vector3(at.x, GROUND_Y + height, at.z), Vector3(0.5, 0.16, 0.3), false)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = 11.0
	light.position = Vector3(at.x, GROUND_Y + height - 0.3, at.z)
	root.add_child(light)
	DKDaylight.night_only(light)


## Peron doğu yanında. Trenin ortası istasyon kilometresinde durur.
func _build_station(root: Node3D, code: String) -> void:
	var station := DKStation.new()
	station.name = "Station"
	station.position.x = DKStationBuilder.OFFSET
	root.add_child(station)
	station.setup(_data, code)
	station.spoke.connect(func(who: String, line: String) -> void: someone_spoke.emit(who, line))


## Yakında kurulu olan gar. Yoksa null.
func station(code: String) -> DKStation:
	for place in _places:
		if place["node"] != null and place["node"].has_node("Station") and place["node"].get_node("Station").code == code:
			return place["node"].get_node("Station")
	return null


func set_snow_color(color: Color) -> void:
	_ground_material.set_shader_parameter("snow", color)


## Işık değişince ya da yeni gün başlayınca yakındaki yerler yeniden kurulur.
func rebuild_places() -> void:
	for place in _places:
		if place["node"] != null:
			place["node"].free()
			place["node"] = null
	_stale = true
	set_travelled(travelled)


func _build_blue_lamp(root: Node3D) -> void:
	var box := DKGreybox.new(root)
	_house(box, Vector2(12, 0), Vector3(3.4, 2.4, 3.6), false, Color(0.24, 0.21, 0.19))
	box.box("blue", DKDaylight.lamp(Color(0.35, 0.6, 1.0), Color(0.2, 0.3, 0.45)), Vector3(10.2, GROUND_Y + 1.35, 0.9), Vector3(0.12, 0.7, 0.6), false)
	_lamp(root, box, Vector3(9.6, 0, 0.9), Color(0.35, 0.6, 1.0), 1.5, 1.6)
	box.finish()
	for stop in _data.route_map["optional_stops"]:
		if stop["id"] == "STOP_KM38_BLUE_LAMP":
			var scenery := DKLineScenery.new(root)
			scenery.said = _spoken
			scenery.look_at(Vector3(10.0, GROUND_Y + 1.3, 0.9), Vector3(1.0, 1.4, 1.0), str(stop["sign"]), str(stop["line"]))
			scenery.finish()


## Donmuş Makas #12: kulübe ve doğuya ayrılan paslı hat.
func _build_km64(root: Node3D) -> void:
	var box := DKGreybox.new(root)
	_house(box, Vector2(9, 8), Vector3(3, 2.4, 3.4), hut_lit, Color(0.22, 0.2, 0.19))
	var rust := DKGreybox.paint(Color(0.36, 0.2, 0.13))
	for x in [-DKTrainCar.GAUGE, DKTrainCar.GAUGE]:
		box.box("spur", rust, Vector3(14.2 + x, GROUND_Y + 0.09, -32), Vector3(0.07, 0.12, 74), false, Vector3(0, -0.4, 0))
	box.box("switch", DKGreybox.paint(Color(0.12, 0.12, 0.13)), Vector3(2.7, GROUND_Y + 0.6, 4), Vector3(0.14, 1.2, 0.14), false)
	box.box("switch2", DKGreybox.paint(Color(0.8, 0.78, 0.7)), Vector3(2.7, GROUND_Y + 1.35, 4), Vector3(0.5, 0.5, 0.08), false, Vector3(0, 0, PI * 0.25))
	box.finish()


func _build_smelter(root: Node3D) -> void:
	var box := DKGreybox.new(root)
	var dark := DKGreybox.paint(Color(0.12, 0.11, 0.12))
	box.box("smelter", dark, Vector3(75, GROUND_Y + 8, 0), Vector3(30, 16, 44), false)
	box.box("smelter", dark, Vector3(68, GROUND_Y + 22, -10), Vector3(5, 44, 5), false)
	box.box("fire", DKDaylight.lamp(Color(1.0, 0.42, 0.12), Color(0.5, 0.28, 0.18)), Vector3(68, GROUND_Y + 45, -10), Vector3(5.4, 2.5, 5.4), false)
	for z in range(-18, 20, 6):
		box.box("fire", DKDaylight.lamp(Color(1.0, 0.42, 0.12), Color(0.5, 0.28, 0.18)), Vector3(59.9, GROUND_Y + 9, z), Vector3(0.3, 1.4, 2.6), false)
	box.finish()


## Ağacın ayrıntı düzeyleri: [başladığı, bittiği uzaklık, çevre bölünmesi, dal katı]. Son düzey iki düz yüzeyli uzak görüntüdür.
func _make_trees() -> Array[ArrayMesh]:
	var out: Array[ArrayMesh] = []
	for level in TREE_LEVELS:
		var span := Vector2(level[0], level[1])
		var sides: int = level[2]
		var tiers: int = level[3]
		var parts: Array = []
		if tiers == 0:
			for turn in 2:
				var turned := Basis(Vector3.UP, turn * PI * 0.5)
				parts.append(_triangle(turned, 1.55, 1.1, 6.9, Color(0.1, 0.15, 0.14), span))
				parts.append(_triangle(turned, 0.95, 2.9, 7.0, Color(0.42, 0.48, 0.56), span))
			out.append(DKGreybox.join(parts))
			continue
		parts.append(_cone(0.17, 0.1, 1.8, sides, Transform3D(Basis.IDENTITY, Vector3(0, 0.9, 0)), Color(0.16, 0.12, 0.1), span))
		for i in tiers:
			var t := float(i) / tiers
			var width := lerpf(1.8, 0.55, t)
			var height := 5.9 / tiers * 1.55
			var at := Transform3D(Basis(Vector3.UP, i * 0.5), Vector3(0, 1.1 + 5.0 * t + height * 0.5, 0))
			parts.append(_cone(width, 0.0, height, sides, at, Color(0.1, 0.15, 0.14).lightened(t * 0.04), span))
			parts.append(_cone(width * 0.6, 0.0, height * 0.52, sides, at.translated(Vector3(0, height * 0.27, 0)), Color(0.55, 0.61, 0.7), span))
		out.append(DKGreybox.join(parts))
	return out


func _cone(bottom: float, top: float, height: float, sides: int, at: Transform3D, color: Color, span: Vector2) -> Array:
	var cone := CylinderMesh.new()
	cone.bottom_radius = bottom
	cone.top_radius = top
	cone.height = height
	cone.radial_segments = sides
	cone.rings = 0
	cone.cap_top = false
	var tool := SurfaceTool.new()
	tool.append_from(cone, 0, at)
	tool.deindex()
	return DKGreybox.tinted(tool.commit_to_arrays(), DKGreybox.paint(color), span)


## İki yüzlü düz üçgen: 120 metreden ötede ağacın silueti.
func _triangle(turned: Basis, half: float, bottom: float, top: float, color: Color, span: Vector2) -> Array:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for flip in [1.0, -1.0]:
		for corner in [Vector3(0, top, 0), Vector3(half * flip, bottom, 0), Vector3(-half * flip, bottom, 0)]:
			tool.set_normal(turned * Vector3(0, 0.3, flip).normalized())
			tool.set_uv(Vector2.ZERO)
			tool.add_vertex(turned * (corner + Vector3(0, 0, 0.02 * flip if color.r > 0.3 else 0.0)))
	return DKGreybox.tinted(tool.commit_to_arrays(), DKGreybox.paint(color), span)
