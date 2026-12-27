class_name DKSnowField
extends RefCounted
## Hattın iki yanındaki tümsekli kar. Yüksekliği hem çizim (snow_ground.gdshader) hem ağaçlar ve yürünen zemin buradan alır.

const ROUND := TAU / 4000.0
const SOFT := 34.0                 ## düzlükten tümseğe geçiş
const WIDE := 250.0

var flats: Array[Vector2] = []     ## hattaki yeri (metre), yarı boyu


## x: raydan uzaklık, meters: hattaki yer. Köyde, garda, köprü ve tünelde zemin düzdür.
func height(x: float, meters: float) -> float:
	var keep := 1.0
	for spot in flats:
		keep *= smoothstep(spot.y, spot.y + SOFT, absf(meters - spot.x))
		if keep == 0.0:
			return 0.0
	var side := absf(x)
	var track := -meters
	var small := 0.5 + 0.25 * sin(track * ROUND * 290.0 + x * 0.37) + 0.25 * sin(track * ROUND * 170.0 - x * 0.21 + 1.3)
	var large := 0.5 + 0.3 * sin(track * ROUND * 47.0 + x * 0.05) + 0.2 * sin(track * ROUND * 81.0 - x * 0.034 + 2.1)
	return keep * (small * 0.34 * smoothstep(4.8, 13.0, side) + large * 3.2 * smoothstep(16.0, 95.0, side))


## Çizilen zemin: raya yakın sık, uzakta seyrek ağ.
static func mesh(long: float) -> ArrayMesh:
	var xs: Array[float] = []
	var x := -WIDE
	while x < WIDE:
		xs.append(x)
		var side := absf(x)
		x += 1.6 if side < 26.0 else (4.0 if side < 70.0 else 15.0)
	xs.append(WIDE)
	var rows := int(long / 2.5)
	var points := PackedVector3Array()
	var indices := PackedInt32Array()
	for row in rows + 1:
		for column in xs:
			points.append(Vector3(column, 0, -long * 0.5 + long * row / rows))
	var wide := xs.size()
	for row in rows:
		for i in wide - 1:
			var a := row * wide + i
			indices.append_array([a, a + 1, a + wide + 1, a, a + wide + 1, a + wide])
	var normals := PackedVector3Array()
	normals.resize(points.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


## Tren gar dışında dururken üstünde yürünen yüzey; orijin trenin yeridir.
func walkable(meters: float, half_wide: float, half_long: float) -> ConcavePolygonShape3D:
	const PACE := 2.0
	var columns := int(half_wide * 2.0 / PACE)
	var rows := int(half_long * 2.0 / PACE)
	var points: Array[Vector3] = []
	for row in rows + 1:
		for column in columns + 1:
			var at := Vector3(-half_wide + column * PACE, 0, -half_long + row * PACE)
			at.y = height(at.x, meters - at.z)
			points.append(at)
	var faces := PackedVector3Array()
	for row in rows:
		for i in columns:
			var a := row * (columns + 1) + i
			for corner in [a, a + 1, a + columns + 2, a, a + columns + 2, a + columns + 1]:
				faces.append(points[corner])
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	return shape
