class_name DKStationMap
extends RefCounted
## Garın yürünebilir yerleri: peron, salon, kapılar ve varsa kasaba. Gar kurulduktan sonra çarpışma kutularından çıkarılır;
## insanlar bir yerden ötekine duvarın, sıranın, tezgâhın içinden geçmeden buradan yol bulur.
## Koordinatlar garındır.

const CELL := 0.35
const BODY := 0.27                         ## insanın yarı genişliği: engeller bu kadar şişirilir
const KNEE := 0.3                          ## bundan alçak kutu engel değildir (basamak, kar)
const HEAD := 1.5
const FROM := Vector2(2.55, -44.0)
const QUEUE_PRICE := 3.0                   ## kapı kuyruğunun şeridinden geçmek uzun yoldan pahalıdır

var _grid := AStarGrid2D.new()
var _stairs := INF                         ## kasabaya inen eğimin başladığı x


## places: yürünebilen dikdörtgenler (x, z). stairs: arka sahanlığın bittiği x, kasaba yoksa INF.
func _init(root: Node3D, places: Array[Rect2], stairs := INF) -> void:
	_stairs = stairs
	var all := places[0]
	for place in places:
		all = all.merge(place)
	_grid.region = Rect2i(0, 0, ceili(all.size.x / CELL) + 1, ceili(all.size.y / CELL) + 1)
	_grid.cell_size = Vector2.ONE * CELL
	_grid.offset = all.position
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	_grid.fill_solid_region(_grid.region, true)
	for place in places:
		_grid.fill_solid_region(_cells(place), false)
	for body in root.find_children("*", "StaticBody3D", true, false):
		if body is DKInteractable:
			continue
		var at: Transform3D = body.transform
		var above := body.get_parent() as Node3D
		while above != root:
			at = above.transform * at
			above = above.get_parent() as Node3D
		for shape in body.get_children():
			if shape is CollisionShape3D and is_zero_approx(shape.rotation.z):      # eğim engel değildir
				_block(at * (shape as CollisionShape3D).transform * _bounds(shape.shape))
	_grid.fill_weight_scale_region(_cells(Rect2(FROM.x, DKBoarding.DOOR_Z - 2.0, 2.1, 16.0)), QUEUE_PRICE)


## Çarpışma şeklinin garın eksenlerindeki kutusu; kutu ve dışbükey gövde dışındakiler engel sayılmaz.
static func _bounds(shape: Shape3D) -> AABB:
	if shape is ConvexPolygonShape3D:
		var out := AABB(shape.points[0], Vector3.ZERO)
		for point in shape.points:
			out = out.expand(point)
		return out
	return AABB(-shape.size * 0.5, shape.size) if shape is BoxShape3D else AABB()


func _cells(place: Rect2) -> Rect2i:
	var a := Vector2i(((place.position - _grid.offset) / CELL).ceil())
	var b := Vector2i(((place.end - _grid.offset) / CELL).floor())
	return Rect2i(a, b - a + Vector2i.ONE).intersection(_grid.region)


func _block(box: AABB) -> void:
	var floor_y := floor_at(box.get_center())
	if box.end.y < floor_y + KNEE or box.position.y > floor_y + HEAD:
		return
	_grid.fill_solid_region(_cells(Rect2(box.position.x, box.position.z, box.size.x, box.size.z).grow(BODY)), true)


## Eşya sonradan konduysa yerini kapatır.
func close(at: Vector3, radius := 0.3) -> void:
	_grid.fill_solid_region(_cells(Rect2(at.x - radius, at.z - radius, radius * 2.0, radius * 2.0)), true)


func floor_at(at: Vector3) -> float:
	return lerpf(DKStationBuilder.PLATFORM, DKStationBuilder.GROUND, clampf((at.x - _stairs) / 2.1, 0.0, 1.0)) if at.x > _stairs else DKStationBuilder.PLATFORM


func _cell(at: Vector3) -> Vector2i:
	return Vector2i(((Vector2(at.x, at.z) - _grid.offset) / CELL).round())


func is_open(at: Vector3) -> bool:
	var cell := _cell(at)
	return _grid.is_in_boundsv(cell) and not _grid.is_point_solid(cell)


## En yakın açık yer; iki metre içinde yoksa INF.
func nearest(at: Vector3) -> Vector3:
	if is_open(at):
		return at
	var best := Vector3.INF
	var middle := _cell(at)
	for x in range(-6, 7):
		for z in range(-6, 7):
			var cell := middle + Vector2i(x, z)
			if _grid.is_in_boundsv(cell) and not _grid.is_point_solid(cell):
				var spot := _spot(cell)
				if spot.distance_squared_to(at) < best.distance_squared_to(at) or best == Vector3.INF:
					best = spot
	return best


func _spot(cell: Vector2i) -> Vector3:
	var flat := _grid.get_point_position(cell)
	var out := Vector3(flat.x, 0, flat.y)
	out.y = floor_at(out)
	return out


## İki yer arasındaki yol, köşeleri düzeltilmiş; yol yoksa boş. Son nokta tam istenen yerdir.
func path(from: Vector3, to: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var a := nearest(from)
	var b := nearest(to)
	if a == Vector3.INF or b == Vector3.INF:
		return out
	var cells := _grid.get_id_path(_cell(a), _cell(b))
	if cells.is_empty():
		return out
	var at := 0
	while at < cells.size() - 1:
		var next := at + 1
		while next < cells.size() - 1 and _is_straight(cells[at], cells[next + 1]):
			next += 1
		at = next
		out.append(_spot(cells[at]))
	if not out.is_empty():
		out.pop_back()
	out.append(Vector3(to.x, floor_at(to), to.z))
	return out


func _is_straight(a: Vector2i, b: Vector2i) -> bool:
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 2
	for i in range(1, steps):
		var spot := Vector2(a).lerp(Vector2(b), float(i) / steps)
		var cell := Vector2i(spot.round())
		if _grid.is_point_solid(cell) or _grid.get_point_weight_scale(cell) > 1.0:
			return false
	return true
