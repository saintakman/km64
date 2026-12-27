class_name DKStationKit
extends RefCounted
## Blender'da yapılmış gar parçalarını dizer (tools/gar/ üretir). Yakın parçalar tek ağda toplanır; hepsi tek malzeme, tek doku dizisidir.
##   kit.place("bank", Vector3(7.9, -0.25, 3))   ...   kit.finish()

const PARTS := preload("res://assets/gar/parcalar.res")
const LAYERS := preload("res://assets/gar/dokular.res")
const CELL := 12.0
const NEAR := 75.0                    ## küçük eşyanın göründüğü uzaklık
const FAR_CELL := 40.0                ## peronun dışındaki manzara daha büyük ağlarda toplanır
const BIG := ["sundurma_diregi", "sundurma_cati", "lamba_diregi", "paye", "pencere", "pencere_ahsap", "pencere_beton", "paye_ahsap", "paye_beton", "sacak", "kapi", "kar_sacagi", "cam", "hus",
	"tomruk_yigini", "ev", "su_kulesi", "tel_diregi", "kulube", "gozetleme", "kamyon", "vagon", "at", "kizak", "komur_yigini", "tas_yigini", "baca", "fabrika", "pilon", "baraj", "kuyu_kulesi", "elek"]
enum {TAHTA, BOYALI, DEMIR, SIVA, TUGLA, DERI, YESIL, KARELI, CUVAL, KAR, PAS, EMAYE, PERON, SANDIK, KAGIT, CINKO, KUTUK, BETON, KOMUR, TAS, IGNE, HUSKABUGU}
const SPAN := {SIVA: 3.0, TUGLA: 1.6, PERON: 3.6, KAR: 1.6, KAGIT: 0.5, KUTUK: 2.4, BETON: 3.0, TAS: 2.4, TAHTA: 1.2, BOYALI: 1.1}
const WALLS := {"siva": SIVA, "tugla": TUGLA, "boyali_tahta": BOYALI, "kutuk": KUTUK, "beton": BETON, "tas": TAS}      ## station_life.json, "front"      ## dokunun bir döşemesi kaç metre
const LAMP_SEATS := 8
const FLOATING := ["sundurma_cati", "sarkit_lamba", "paye", "pencere", "kar_yigini", "pencere_ahsap", "pencere_beton", "paye_ahsap", "paye_beton", "sacak", "kapi", "kar_sacagi"]      ## altına gölge konmayanlar
## Oyuncunun ve yürüyenlerin içinden geçemediği eşya. Bakış ışını görmez: gövdesi DKFigure.BODY_LAYER katmanındadır.
const SOLID := ["el_arabasi", "sandik", "cuval", "fici", "varil", "odun", "denk", "bavul_yesil", "bavul_kahve", "bavul_kucuk", "cop_kovasi", "kizak", "komur_yigini", "tas_yigini",
	"tomruk_yigini", "tel_diregi", "lamba_diregi", "sundurma_diregi", "kamyon", "at", "soba", "bank", "tezgah", "kar_yigini", "bariyer", "hus", "cam"]
const POSTS := ["lamba_diregi", "sundurma_diregi", "tel_diregi", "hus", "cam"]      ## yalnızca gövdesinin ayağı engeldir
const FLOOR := -0.25

static var _ids := {}
static var _material: ShaderMaterial
static var _near_material: ShaderMaterial
static var _contact_material: ShaderMaterial

var solid := false                    ## SOLID parçalar çarpışma kutusu alsın mı

var cell := CELL                      ## bu kadar yakındaki parçalar tek ağda toplanır
var _root: Node3D
var _layers := 1                      ## görünürlük katmanı; salonun parçaları salon lambalarıyla aydınlanır
var _tools := {}
var _goods: StaticBody3D
var _glow := SurfaceTool.new()
var _glows := 0
var _contact := SurfaceTool.new()


func _init(root: Node3D, visual_layers := 1) -> void:
	_root = root
	_layers = visual_layers
	_glow.begin(Mesh.PRIMITIVE_TRIANGLES)
	_contact.begin(Mesh.PRIMITIVE_TRIANGLES)


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://shaders/gar.gdshader")
		_material.set_shader_parameter("layers", LAYERS)
	return _material


## NEAR uzaklığında eriyerek kaybolan küçük eşyanın malzemesi.
static func material_near() -> ShaderMaterial:
	if _near_material == null:
		_near_material = material().duplicate()
		_near_material.set_shader_parameter("reach", NEAR)
	return _near_material


static func mesh_of(part: String) -> Mesh:
	if _ids.is_empty():
		for id in PARTS.get_item_list():
			_ids[PARTS.get_item_name(id)] = id
	return PARTS.get_item_mesh(_ids[part])


func place(part: String, at: Vector3, yaw := 0.0, size := Vector3.ONE) -> void:
	place_at(part, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(size), at))


func place_at(part: String, at: Transform3D) -> void:
	_tool(at.origin, part in BIG).append_from(mesh_of(part), 0, at)
	if solid and part in SOLID:
		_wall(part, at)
	if not part in FLOATING and absf(at.origin.y - FLOOR) < 0.05:
		var box := mesh_of(part).get_aabb()
		if part in BIG:
			box = AABB(Vector3(-0.2, 0, -0.2), Vector3(0.4, 1, 0.4))
		_shade(at, box.grow(0.16))


## Parçanın çarpışma kutusu. Direkte tabanın üstündeki dar gövde, ötekilerde bütün parça.
func _wall(part: String, at: Transform3D) -> void:
	var box := mesh_of(part).get_aabb()
	if part in POSTS:
		box = AABB(Vector3(-0.13, 0, -0.13), Vector3(0.26, 2.4, 0.26))
	elif part == "tezgah":
		box = AABB(Vector3(-0.48, 0, -1.27), Vector3(1.7, 1.9, 2.54))      # saçağı değil, tezgâhla arka rafın arası
	elif part == "kar_yigini":
		box = AABB(box.position + Vector3(0.3, 0, 0.3), box.size - Vector3(0.6, 0.5, 0.6))
	if _goods == null:
		_goods = StaticBody3D.new()
		_goods.name = "Goods"
		_goods.collision_layer = DKFigure.BODY_LAYER
		_goods.collision_mask = 0
		_root.add_child(_goods)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = box.size * at.basis.get_scale().abs()
	shape.transform = Transform3D(at.basis.orthonormalized(), at * box.get_center())
	_goods.add_child(shape)


static func contact_material() -> ShaderMaterial:
	if _contact_material == null:
		_contact_material = ShaderMaterial.new()
		_contact_material.shader = preload("res://shaders/temas.gdshader")
	return _contact_material


## Parçanın yere değdiği yerdeki yumuşak gölge.
func _shade(at: Transform3D, box: AABB) -> void:
	for corner in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		_contact.set_normal(Vector3.UP)
		_contact.set_uv(corner)
		var p := at * Vector3(box.position.x + box.size.x * corner.x, 0, box.position.z + box.size.z * corner.y)
		_contact.add_vertex(Vector3(p.x, FLOOR + 0.014, p.z))


func _tool(at: Vector3, big: bool, flat := false) -> SurfaceTool:
	var side := cell if cell != CELL or at.x > -3.0 and at.x < 16.0 else FAR_CELL
	var key := [(at / side).round() * Vector3(1, 0, 1), big, flat, side]
	if not _tools.has(key):
		_tools[key] = SurfaceTool.new()
		_tools[key].begin(Mesh.PRIMITIVE_TRIANGLES)
	return _tools[key]


## Düz yüzey: right ve up kenarları, doku metreyle döşenir. shade_low: alt kenarın koyuluğu.
func panel(layer: int, corner: Vector3, right: Vector3, up: Vector3, tint := Color(1, 1, 1), shade_low := 1.0) -> void:
	var tool := _tool(corner + (right + up) * 0.5, true, true)
	var normal := up.cross(right).normalized() * -1.0
	var span: float = SPAN.get(layer, 1.0)
	var along := right.normalized()
	var over := up.normalized()
	var corners := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for i in [0, 2, 1, 0, 3, 2]:
		var c: Vector2 = corners[i]
		var p := corner + right * c.x + up * c.y
		var shade: float = 0.5 * (shade_low if c.y == 0.0 else 1.0)
		tool.set_color(Color(tint.r * shade, tint.g * shade, tint.b * shade, layer / 255.0))
		tool.set_normal(normal)
		tool.set_uv(Vector2(p.dot(along), -p.dot(over)) / span)
		tool.add_vertex(p)


## Tümsekli zemin: rect (x, z), y tabanı, swell en yüksek tümsek. Kenarları tabana iner; ayak kara biraz gömülür, çarpışması düzdür.
func rolling(layer: int, rect: Rect2, y: float, tint: Color, swell: float) -> void:
	const PACE := 1.5
	var columns := maxi(ceili(rect.size.x / PACE), 1)
	var rows := maxi(ceili(rect.size.y / PACE), 1)
	var span: float = SPAN.get(layer, 1.0)
	var lift := func(p: Vector2) -> float:
		var rim := minf(minf(p.x - rect.position.x, rect.end.x - p.x), minf(p.y - rect.position.y, rect.end.y - p.y))
		var wave := 0.5 + 0.28 * sin(p.x * 0.83 + p.y * 0.37) + 0.22 * sin(p.y * 1.21 - p.x * 0.52 + 1.7)
		return y + swell * wave * smoothstep(0.0, 2.5, rim)
	for i in columns:
		for j in rows:
			var corners: Array[Vector2] = []
			for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				corners.append(rect.position + rect.size * Vector2((i + c.x) / columns, (j + c.y) / rows))
			var tool := _tool(Vector3(corners[0].x + PACE * 0.5, y, corners[0].y + PACE * 0.5), true, true)
			for k in [0, 1, 2, 0, 2, 3]:
				var p := corners[k]
				var here: float = lift.call(p)
				var slope := Vector3(here - lift.call(p + Vector2(0.4, 0)), 0.4, here - lift.call(p + Vector2(0, 0.4)))
				tool.set_color(Color(tint.r * 0.5, tint.g * 0.5, tint.b * 0.5, layer / 255.0))
				tool.set_normal(slope.normalized())
				tool.set_uv(p / span)
				tool.add_vertex(Vector3(p.x, here, p.y))


## Üçgen alınlık; köşeler dışarıdan bakınca saat yönünde.
func gable(layer: int, a: Vector3, b: Vector3, c: Vector3, tint := Color(1, 1, 1)) -> void:
	var tool := _tool((a + b + c) / 3.0, true, true)
	var normal := (c - a).cross(b - a).normalized()
	var along := (normal.cross(Vector3.UP)).normalized()
	for p in [a, b, c]:
		tool.set_color(Color(tint.r * 0.5, tint.g * 0.5, tint.b * 0.5, layer / 255.0))
		tool.set_normal(normal)
		tool.set_uv(Vector2(p.dot(along), -p.y) / float(SPAN.get(layer, 1.0)))
		tool.add_vertex(p)


## Lambanın çevresindeki ışıltı.
func halo(at: Vector3, color: Color, size: float, strength := 0.5) -> void:
	_glows += 1
	var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for i in [0, 1, 2, 0, 2, 3]:
		_glow.set_color(Color(color.r, color.g, color.b, strength))
		_glow.set_normal(Vector3.UP)
		_glow.set_uv(corners[i] * 0.5 + Vector2(0.5, 0.5))
		_glow.set_uv2(corners[i] * size * 0.5)
		_glow.add_vertex(at)


## Lambanın altında sisin içinde görünen ışık konisi.
func cone(at: Vector3, color: Color, height: float, wide: float, strength := 0.12) -> void:
	_glows += 1
	const SIDES := 14
	for i in SIDES:
		var a := TAU * i / SIDES
		var b := TAU * (i + 1) / SIDES
		var u := Vector3(cos(a), 0, sin(a))
		var v := Vector3(cos(b), 0, sin(b))
		for corner in [[u, 0], [v, 0], [v, 1], [u, 0], [v, 1], [u, 1]]:
			var low: int = corner[1]
			_glow.set_color(Color(color.r, color.g, color.b, 0.0 if low == 1 else strength))
			_glow.set_normal(corner[0])
			_glow.set_uv(Vector2(-1, -1))
			_glow.set_uv2(Vector2.ZERO)
			_glow.add_vertex(at + corner[0] * (wide if low == 1 else 0.16) - Vector3(0, height * low, 0))


## Ufukta şehrin ışığı: garın çevresinde yukarı doğru sönen halka.
func horizon(color: Color, radius: float, height: float, strength: float) -> void:
	_glows += 1
	const SIDES := 24
	for i in SIDES:
		var u := Vector3(cos(TAU * i / SIDES), 0, sin(TAU * i / SIDES))
		var v := Vector3(cos(TAU * (i + 1) / SIDES), 0, sin(TAU * (i + 1) / SIDES))
		for corner in [[u, 0], [v, 0], [v, 1], [u, 0], [v, 1], [u, 1]]:
			_glow.set_color(Color(color.r, color.g, color.b, strength if corner[1] == 0 else 0.0))
			_glow.set_normal(-corner[0])
			_glow.set_uv(Vector2(-1, -1))
			_glow.set_uv2(Vector2.ZERO)
			_glow.add_vertex(corner[0] * radius + Vector3(0, height * corner[1] - 1.0, 0))


func finish() -> void:
	for key in _tools:
		var instance := MeshInstance3D.new()
		instance.mesh = (_tools[key] as SurfaceTool).commit()
		instance.material_override = material()
		instance.layers = _layers
		if not key[1] or _layers != 1:
			instance.material_override = material_near()
			instance.visibility_range_end = NEAR + instance.mesh.get_aabb().size.length() * 0.5
		_root.add_child(instance)
	_tools.clear()
	var contact := MeshInstance3D.new()
	contact.mesh = _contact.commit()
	contact.material_override = contact_material()
	contact.layers = _layers
	contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(contact)
	if _glows > 0:
		var glow := MeshInstance3D.new()
		glow.mesh = _glow.commit()
		glow.custom_aabb = glow.mesh.get_aabb().grow(3.0)
		var shine := ShaderMaterial.new()
		shine.shader = preload("res://shaders/hale.gdshader")
		glow.material_override = shine
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(glow)
		DKDaylight.night_only(glow)


## Kar tanelerinin ağı: her tane bir üçgen, yeri ve boyu kar.gdshader'da bulunur.
static func flakes(count: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 64
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count:
		var seed_color := Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())
		for corner in [Vector2(-1.75, -1), Vector2(1.75, -1), Vector2(0, 2.05)]:
			tool.set_color(seed_color)
			tool.set_uv2(corner)
			tool.add_vertex(Vector3.ZERO)
	return tool.commit()


## Kar yağışı: tek ağ, tek çizim, işlemciye yük yok. lamps: ışığın altından geçen tanelerin parladığı z'ler.
## street: binanın arkasındaki kasabanın başladığı x; kasaba yoksa INF.
static func snowfall(root: Node3D, count: int, lamps: Array, roof: Vector4, street := INF) -> void:
	var snow := MeshInstance3D.new()
	snow.mesh = flakes(count)
	snow.custom_aabb = AABB(Vector3(-20, -5, -60), Vector3(40 if street == INF else 90, 20, 120))
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/kar.gdshader")
	var seats: Array = lamps.slice(0, LAMP_SEATS)
	while seats.size() < LAMP_SEATS:
		seats.append(1000.0)
	material.set_shader_parameter("lamps", PackedFloat32Array(seats))
	material.set_shader_parameter("roof", roof)
	material.set_shader_parameter("street", minf(street, 1000.0))
	material.set_shader_parameter("night", not DKDaylight.is_day)
	snow.material_override = material
	snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(snow)
