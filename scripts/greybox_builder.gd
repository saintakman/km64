class_name DKGreybox
extends RefCounted
## Geçici kutu geometrisi: aynı bölümdeki kutuları tek mesh'te toplar, istenirse çarpışma ekler.
## Faz 1'de gerçek modeller gelince bu sınıfa gerek kalmaz.
##
## Başarım: paint() renkleri köşe rengine çevrilir, bir bölüm tek malzeme ve tek çizim olur. Her parçanın büyüklüğüne göre
## görünme uzaklığı vardır (REACH). Işık geçirmeyen büyük kutular kendiliğinden örtücü (occluder) olur: arkalarında kalan çizilmez.

const REACH: Array[Vector2] = [      ## [en büyük yüzünün kenarı (m), göründüğü uzaklık (m)]
	Vector2(0.3, 35), Vector2(1.6, 90), Vector2(INF, 260)]
const FAR_FROM := 120.0              ## bundan ötede bölümler yerine tek parça uzak model (HLOD) çizilir
const FADE := 0.86                   ## parça görünme uzaklığının bu kadarından sonra eriyerek kaybolur (world.gdshader)
const OCCLUDER_AREA := 1.5           ## m²; bundan küçük yüzler örtücü sayılmaz
const INDOOR_REACH := 0.4            ## vagonun içi yalnızca pencerelerden görünür, ayrıntısı daha erken bırakılır
const CELL := {1: 14.0, 2: 2.7, 4: 9.0}   ## katmana göre, bu kadar yakındaki bölümler tek ağda birleşir (ışık sınırı aşılmaz)
const STRONGEST_GRAIN := 0.12
const SHADOW_SIZE := 0.5             ## bundan küçük ağlar ve vagonun, salonun içi gölge düşürmez

static var _materials := {}

var layers := 1        ## görünürlük katmanı; iç ve dış ışıkları ayırmak için

var important := false  ## oynanış için gerekli: hangi uzaklıkta olursa olsun çizilir
var occludes := false   ## büyük kutuları örtücü yap; yerinden oynamayan yapılar için
var far_model := false  ## uzaktan tek parça çizilsin (gar gibi çok bölümlü yerler)

var _root: Node3D
var _tools := {}
var _bounds := {}                    ## bölüm -> kapladığı kutu
var _occluders: Array = []           ## [merkez, boyut, dönüş]
var _body: StaticBody3D


func _init(root: Node3D, visual_layers := 1) -> void:
	_root = root
	layers = visual_layers


## center ve size metre. section aynı mesh'te toplanacak kutuların adı (ışık sınırı için küçük tutulur).
func box(section: String, material: Material, center: Vector3, size: Vector3, solid := true, rotation := Vector3.ZERO) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	add_mesh(section, material, mesh, Transform3D(Basis.from_euler(rotation), center))
	if solid:
		if _body == null:
			_body = StaticBody3D.new()
			_root.add_child(_body)
		var shape := BoxShape3D.new()
		shape.size = size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.position = center
		collision.rotation = rotation
		_body.add_child(collision)


## Kenarları hafif yuvarlatılmış kutu: basamak, eşik, bordür. soft: yuvarlağın yarıçapı (m).
func round_box(section: String, material: Material, center: Vector3, size: Vector3, soft := 0.03, solid := false, rotation := Vector3.ZERO) -> void:
	if solid:
		box(section, material, center, size - Vector3.ONE * soft, true, rotation)      # çarpışma ve köşe araları
	add_mesh(section, material, _soft_box(size, minf(soft, size[size.min_axis_index()] * 0.45)), Transform3D(Basis.from_euler(rotation), center))


## Her yüz 3 x 3 kareye bölünür; kenar karelerinin noktaları köşe küresine çekilir, normaller oradan alınır.
static func _soft_box(size: Vector3, soft: float) -> ArrayMesh:
	var key := "soft/%s/%s" % [size.snappedf(0.001), soft]
	if _materials.has(key):
		return _materials[key]
	var half := size * 0.5
	var core := half - Vector3.ONE * soft
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for axis in 3:
		for way in [-1.0, 1.0]:
			var u := (axis + 1) % 3
			var v := (axis + 2) % 3
			var cuts_u := [-half[u], -core[u], core[u], half[u]]
			var cuts_v := [-half[v], -core[v], core[v], half[v]]
			for i in 3:
				for j in 3:
					var quad: Array = []
					for corner in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
						var p := Vector3.ZERO
						p[axis] = way * half[axis]
						p[u] = cuts_u[corner[0]]
						p[v] = cuts_v[corner[1]]
						var middle := p.clamp(-core, core)
						var normal := (p - middle).normalized()
						quad.append([middle + normal * soft, normal])
					for k in ([0, 2, 1, 0, 3, 2] if way > 0.0 else [0, 1, 2, 0, 2, 3]):
						tool.set_normal(quad[k][1])
						tool.set_uv(Vector2.ZERO)
						tool.add_vertex(quad[k][0])
	tool.index()
	_materials[key] = tool.commit()
	return _materials[key]


func add_mesh(section: String, material: Material, mesh: Mesh, at: Transform3D) -> void:
	var size := mesh.get_aabb().size
	var order := [size.x, size.y, size.z]
	order.sort()
	var face := sqrt(order[1] * order[2])
	var reach := REACH.size() - 1
	while reach > 0 and face < REACH[reach - 1].x:
		reach -= 1
	if occludes and mesh is BoxMesh and order[1] * order[2] > OCCLUDER_AREA and _is_solid(material):
		_occluders.append([at, size])
	var bounds := at * mesh.get_aabb()
	_bounds[section] = bounds if not _bounds.has(section) else (_bounds[section] as AABB).merge(bounds)
	var key := [section, material, reach]
	if not _tools.has(key):
		_tools[key] = SurfaceTool.new()
	(_tools[key] as SurfaceTool).append_from(mesh, 0, at)


## Z ekseni boyunca duran duvar. openings: [z0, z1, y0, y1] listesi, z sırasıyla.
func wall_along_z(section: String, material: Material, x: float, thickness: float, z_range: Vector2, y_range: Vector2, openings: Array = []) -> void:
	for part in _wall_parts(z_range, y_range, openings):
		var rect: Rect2 = part
		box(section, material, Vector3(x, rect.get_center().y, rect.get_center().x), Vector3(thickness, rect.size.y, rect.size.x))


## X ekseni boyunca duran duvar. openings: [x0, x1, y0, y1].
func wall_along_x(section: String, material: Material, z: float, thickness: float, x_range: Vector2, y_range: Vector2, openings: Array = []) -> void:
	for part in _wall_parts(x_range, y_range, openings):
		var rect: Rect2 = part
		box(section, material, Vector3(rect.get_center().x, rect.get_center().y, z), Vector3(rect.size.x, rect.size.y, thickness))


func finish() -> void:
	# Yakın bölümleri ve ortak malzemeyi birlikte topla; paint dışındaki malzemeler kendi başına kalır
	var groups := {}
	var cells := _cells()
	for key in _tools:
		var material: Material = key[1]
		var shared := _shared(material)
		var group := [cells[key[0]], shared if shared != null else material]
		if not groups.has(group):
			groups[group] = {"parts": [], "reach": 0.0}
		var reach: float = 0.0 if important or shared == null else REACH[key[2]].y * (INDOOR_REACH if layers == DKTrainCar.INSIDE and key[2] < 2 else 1.0)
		var part := (_tools[key] as SurfaceTool)
		part.deindex()
		groups[group]["parts"].append(tinted(part.commit_to_arrays(), material, Vector2(0, reach)))
		groups[group]["reach"] = maxf(groups[group]["reach"], reach)
	var far: Array = []
	for group in groups:
		var parts: Array = groups[group]["parts"]
		var reach: float = groups[group]["reach"]
		if far_model and reach > FAR_FROM:
			for part in parts:
				if part[Mesh.ARRAY_TEX_UV2][0].y > FAR_FROM:
					var copy: Array = part.duplicate()
					copy[Mesh.ARRAY_TEX_UV2] = _spans(copy, Vector2(FAR_FROM, part[Mesh.ARRAY_TEX_UV2][0].y))
					far.append([group[1], copy])
					part[Mesh.ARRAY_TEX_UV2] = _spans(part, Vector2(0, FAR_FROM))
			reach = FAR_FROM
		_add_instance(join(parts), group[1], reach)
	var far_parts := {}
	for part in far:
		if not far_parts.has(part[0]):
			far_parts[part[0]] = []
		far_parts[part[0]].append(part[1])
	for material in far_parts:
		var instance := _add_instance(join(far_parts[material]), material, REACH.back().y)
		instance.visibility_range_begin = maxf(FAR_FROM * FADE - instance.get_aabb().size.length() * 0.5 - 2.0, 0.0)
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tools.clear()
	_add_occluder()


## Bölüm -> birleşeceği ağ. Bir hücreden büyük bölümler kendi başına kalır.
func _cells() -> Dictionary:
	var out := {}
	var cell: float = CELL.get(layers, 9.0)
	for section in _bounds:
		var bounds: AABB = _bounds[section]
		out[section] = section if bounds.get_longest_axis_size() > cell else str(((bounds.get_center()) / cell).round())
	return out


func _add_instance(mesh: ArrayMesh, material: Material, reach: float) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.layers = layers
	var length := mesh.get_aabb().size.length()
	if reach > 0.0:
		# Uzaklık kutunun ortasından ölçülür; en yakın köşesi görünürken bütün ağ silinmesin
		instance.visibility_range_end = reach + length * 0.5 + 2.0
	if length < SHADOW_SIZE or layers != 1:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(instance)
	return instance


## Büyük kutulardan tek örtücü. Kutular biraz küçültülür ki kendi yüzeyini örtmesin.
func _add_occluder() -> void:
	if _occluders.is_empty():
		return
	var points := PackedVector3Array()
	var indices := PackedInt32Array()
	for entry in _occluders:
		var at: Transform3D = entry[0]
		var half: Vector3 = (entry[1] as Vector3 - Vector3.ONE * 0.03).max(Vector3.ONE * 0.004) * 0.5
		var first := points.size()
		for i in 8:
			points.append(at * (half * Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)))
		for i in [0, 1, 3, 0, 3, 2, 4, 6, 7, 4, 7, 5, 0, 4, 5, 0, 5, 1, 2, 3, 7, 2, 7, 6, 0, 2, 6, 0, 6, 4, 1, 5, 7, 1, 7, 3]:
			indices.append(first + i)
	_occluders.clear()
	var shape := ArrayOccluder3D.new()
	shape.set_arrays(points, indices)
	var instance := OccluderInstance3D.new()
	instance.occluder = shape
	_root.add_child(instance)


static func _is_solid(material: Material) -> bool:
	return not material is StandardMaterial3D or (material as StandardMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED


## Dizilere boyanın rengini, lekesini (UV: miktar, sıklık) ve görünme aralığını (UV2) ekler.
static func tinted(arrays: Array, material: Material, span: Vector2) -> Array:
	var count: int = arrays[Mesh.ARRAY_VERTEX].size()
	var painted_with := material.has_meta("paint")
	var grain: Array = material.get_meta("grain") if painted_with else [0.0, 1.0]
	var colors := PackedColorArray()
	colors.resize(count)
	var paint_color: Color = material.get_meta("paint") if painted_with else Color.WHITE
	colors.fill(paint_color)
	if painted_with:
		_bake_shade(arrays, colors, paint_color)
	var stains := PackedVector2Array()
	stains.resize(count)
	stains.fill(Vector2(grain[0] / STRONGEST_GRAIN, 1.0 / (grain[1] * 32.0)))
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = stains
	arrays[Mesh.ARRAY_TEX_UV2] = _spans(arrays, span)
	return arrays


## Ortam gölgesi köşe rengine işlenir: alta bakan yüz ve yere değen kenar koyudur, ekranda bedeli yoktur.
static func _bake_shade(arrays: Array, colors: PackedColorArray, color: Color) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in points.size():
		if normals[i].y < -0.7:
			colors[i] = color * 0.68
		elif absf(normals[i].y) < 0.3 and (absf(points[i].y - DKWorldScroller.GROUND_Y) < 0.06 or absf(points[i].y - DKStationBuilder.PLATFORM) < 0.04):
			colors[i] = color * 0.72
		colors[i].a = color.a


static func _spans(arrays: Array, span: Vector2) -> PackedVector2Array:
	var spans := PackedVector2Array()
	spans.resize(arrays[Mesh.ARRAY_VERTEX].size())
	spans.fill(span)
	return spans


## İndekssiz yüzey dizilerini tek ağda birleştirir.
static func join(parts: Array) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var spans := PackedVector2Array()
	var colors := PackedColorArray()
	for part in parts:
		points.append_array(part[Mesh.ARRAY_VERTEX])
		normals.append_array(part[Mesh.ARRAY_NORMAL])
		uvs.append_array(part[Mesh.ARRAY_TEX_UV])
		spans.append_array(part[Mesh.ARRAY_TEX_UV2])
		colors.append_array(part[Mesh.ARRAY_COLOR])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = spans
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _wall_parts(along: Vector2, y_range: Vector2, openings: Array) -> Array:
	var parts: Array = []
	var cursor := along.x
	for o in openings:
		var opening: Array = o
		_add_part(parts, cursor, opening[0], y_range.x, y_range.y)
		_add_part(parts, opening[0], opening[1], y_range.x, opening[2])
		_add_part(parts, opening[0], opening[1], opening[3], y_range.y)
		cursor = opening[1]
	_add_part(parts, cursor, along.y, y_range.x, y_range.y)
	return parts


func _add_part(parts: Array, a0: float, a1: float, y0: float, y1: float) -> void:
	if a1 - a0 > 0.001 and y1 - y0 > 0.001:
		parts.append(Rect2(a0, y0, a1 - a0, y1 - y0))


## Hafif lekeli, piksel dokulu düz renk. Aynı renk için aynı malzeme döner.
static func paint(color: Color, grain := 0.035, texel := 0.03) -> StandardMaterial3D:
	var key := "%s/%s/%s" % [color.to_html(), grain, texel]
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.albedo_texture = _grain_texture(grain)
		material.uv1_triplanar = true
		material.uv1_world_triplanar = false
		material.uv1_scale = Vector3.ONE / (texel * 32.0)
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		material.roughness = 1.0
		material.set_meta("paint", color)
		material.set_meta("grain", [grain, texel])
		_materials[key] = material
	return _materials[key]


## Bütün boyaların ortak malzemesi: renk ve leke köşeden gelir. whole: ağaç gibi uzaklığı bütün ölçülenler için.
static func painted(whole := false) -> ShaderMaterial:
	var key := "painted/%s" % whole
	if not _materials.has(key):
		var material := ShaderMaterial.new()
		material.shader = preload("res://shaders/world.gdshader")
		material.set_shader_parameter("grain", _grain_texture(STRONGEST_GRAIN))
		material.set_shader_parameter("whole", whole)
		_materials[key] = material
	return _materials[key]


## Boyanın ortak malzemesi; paint() ile yapılmamışsa null.
static func _shared(material: Material) -> ShaderMaterial:
	return painted() if material != null and material.has_meta("paint") else null


static func glow(color: Color) -> StandardMaterial3D:
	var key := "glow/" + color.to_html()
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = color
		if color.a < 1.0:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_materials[key] = material
	return _materials[key]


static func _grain_texture(amount: float) -> ImageTexture:
	var key := "grain/%s" % amount
	if not _materials.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = 64
		var image := Image.create(32, 32, false, Image.FORMAT_RGB8)
		for y in 32:
			for x in 32:
				var v := 1.0 - rng.randf() * amount * 2.0
				image.set_pixel(x, y, Color(v, v, v))
		image.generate_mipmaps()
		_materials[key] = ImageTexture.create_from_image(image)
	return _materials[key]
