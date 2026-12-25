extends SceneTree
## Tabela ve tabloların komşu yapıların içine girip girmediğini ölçer: her yazı ile resmin önündeki dar boşluk ışınlarla taranır.
## İkinci ölçüm okuyanın gözünden bakar: iki buçuk metre öteden yazının yarısını sabit bir şey örtüyorsa o da hatadır.
## Boşlukta başka bir yüzey varsa resim ya duvarın içindedir ya da önünü bir direk, dolap, levha kesiyordur.
##   godot --headless --script res://tests/clipping_test.gd            hepsi
##   godot --headless --script res://tests/clipping_test.gd -- KORVAN  tek gar

const GAP := 0.1          ## resmin önünde boş kalması gereken metre
const SKIN := 0.003       ## yüzeyin kendi levhası bu kadar yakında sayılmaz
const GRID := 9
const READER := 2.5       ## okuyanın uzaklığı
const HIDDEN := 0.5       ## örtülmesine izin verilen pay

var _failures := 0
var _reading := true
var _solids: Array = []   ## [düğüm, dünya kutusu, dünyadan yerele dönüşüm, mesh]


func _initialize() -> void:
	DKSaveSlots.folder = "user://deneme_clipping"
	_run()


func _run() -> void:
	var only := OS.get_cmdline_user_args()
	var scene: Node3D = load("res://scenes/TrainTest.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	for station in scene.data.route_map["stations"]:
		var code := str(station["code"])
		if not only.is_empty() and not only.has(code):
			continue
		scene.stop_at(code)
		await process_frame
		await process_frame
		_audit(scene, code)
	if only.is_empty():
		for km in [14.5, 131.0, 298.0]:
			scene.stop_at("KORVAN")
			scene.jump_to(km)
			await process_frame
			_reading = km != 298.0      # tünelde vagon numarasını kimse uzaktan okuyamaz
			_audit(scene, "Km %s" % km)
		_reading = true
		for stop in scene.data.route_map["optional_stops"]:
			scene.jump_to(float(stop["km"]))
			await process_frame
			_audit(scene, str(stop["sign"]))
	print("Taşma denetimi: %s" % ("TAMAM" if _failures == 0 else "%d HATA" % _failures))
	quit(0 if _failures == 0 else 1)


func _audit(scene: Node, where: String) -> void:
	_solids.clear()
	var sheets: Array = []
	_collect(scene, sheets)
	var bad := 0
	for sheet in sheets:
		var hits := _blocked(sheet)
		if hits.is_empty():
			continue
		bad += 1
		_failures += 1
		print("  HATA  %s: %s (%s) önünde %s" % [where, sheet["name"], _short(sheet["at"].origin), ", ".join(hits)])
	print("  %s  %s: %d yazı ve resmin önü açık" % ["ok   " if bad == 0 else "HATA ", where, sheets.size() - bad])


func _short(at: Vector3) -> String:
	return "%.2f, %.2f, %.2f" % [at.x, at.y, at.z]


func _collect(node: Node, sheets: Array) -> void:
	if node is DKFigure or str(node.name).begins_with("Needle") or node is Camera3D or node is CanvasLayer:
		return
	if node is Node3D and not node.visible:
		return
	if node is Label3D:
		if node.text.strip_edges() != "":
			var box: AABB = node.get_aabb()
			sheets.append({"name": "\"%s\"" % node.text.replace("\n", " ").left(40), "at": node.global_transform * Transform3D(Basis(), Vector3(box.get_center().x, box.get_center().y, 0)), "size": Vector2(box.size.x, box.size.y), "own": node, "layers": node.layers})
	elif node is MeshInstance3D and node.mesh != null:
		if str(node.get_parent().name).contains("Poster_") and node.mesh is QuadMesh:
			sheets.append({"name": str(node.get_parent().name), "at": node.global_transform, "size": node.mesh.size * (1.13 if DKPoster.PAINTINGS.has(str(node.get_parent().name).trim_prefix("Poster_")) else 1.0), "own": node.get_parent(), "layers": node.layers})
		elif node.material_override is ShaderMaterial and node.material_override.shader.resource_path.contains("halo"):
			return
		else:
			_solids.append([node, node.global_transform * node.get_aabb(), node.global_transform.affine_inverse(), node.mesh])
	for child in node.get_children():
		_collect(child, sheets)


func _blocked(sheet: Dictionary) -> Array:
	var at: Transform3D = sheet["at"]
	var out := at.basis.z.normalized()
	var size: Vector2 = sheet["size"]
	var span := AABB(at.origin, Vector3.ZERO)
	for corner in [Vector3(-1, -1, 0), Vector3(1, 1, 0), Vector3(-1, 1, 0), Vector3(1, -1, 0)]:
		var p: Vector3 = at * (corner * Vector3(size.x, size.y, 0) * 0.5)
		span = span.expand(p).expand(p + out * GAP)
	var names := {}
	for solid in _solids:
		var node: Node3D = solid[0]
		if not solid[1].intersects(span) or sheet["own"].is_ancestor_of(node) or (node.layers & sheet["layers"]) == 0:
			continue
		var shape: TriangleMesh = _shape(solid[3])
		if shape == null:
			continue
		var into: Transform3D = solid[2]
		var hits := 0
		var where := Vector3.ZERO
		for ix in GRID:
			for iy in GRID:
				var spot := at * Vector3(((ix + 0.5) / GRID - 0.5) * size.x, ((iy + 0.5) / GRID - 0.5) * size.y, 0)
				var hit := shape.intersect_segment(into * (spot + out * GAP), into * (spot + out * SKIN))
				if not hit.is_empty():
					hits += 1
					where = node.global_transform * (hit["position"] as Vector3)
		if hits > 0:
			names["%%%d (%s)" % [roundi(hits * 100.0 / (GRID * GRID)), _short(where)]] = true
	if _reading and names.is_empty() and sheet["layers"] in [1, 4] and _hidden(sheet) > HIDDEN:
		return ["okuyanın gözünden %%%d örtülü" % roundi(_hidden(sheet) * 100.0)]
	return names.keys()


## Yazının tam önünde, 1,6 metre göz yüksekliğinde duran birinden gizli kalan pay.
func _hidden(sheet: Dictionary) -> float:
	var at: Transform3D = sheet["at"]
	var out := at.basis.z.normalized()
	var size: Vector2 = sheet["size"]
	var eye := at.origin + out * (READER if sheet["layers"] == 1 else 1.2)      # salonda daha yakından okunur
	eye.y = maxf(minf(eye.y, DKStationBuilder.PLATFORM + 1.6), eye.y - 2.0)      # yüksekteki yazı uzaktan okunur
	var view := AABB(eye, Vector3.ZERO)
	var spots: Array = []
	for ix in 5:
		for iy in 3:
			var spot: Vector3 = at * Vector3(((ix + 0.5) / 5.0 - 0.5) * size.x, ((iy + 0.5) / 3.0 - 0.5) * size.y, 0) + out * SKIN
			spots.append(spot)
			view = view.expand(spot)
	var dark := {}
	for solid in _solids:
		if not solid[1].intersects(view) or sheet["own"].is_ancestor_of(solid[0]) or (solid[0].layers & sheet["layers"]) == 0:
			continue
		var shape := _shape(solid[3])
		if shape == null:
			continue
		for i in spots.size():
			if not dark.has(i) and not shape.intersect_segment(solid[2] * eye, solid[2] * spots[i]).is_empty():
				dark[i] = true
	return float(dark.size()) / spots.size()


var _shapes := {}

func _shape(mesh: Mesh) -> TriangleMesh:
	if not _shapes.has(mesh):
		_shapes[mesh] = mesh.generate_triangle_mesh()
	return _shapes[mesh]
