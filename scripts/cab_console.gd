class_name DKCabConsole
extends Node3D
## Sürüş konsolu: gövde, göstergelerin eğimli yüzü ve hız kolu tek parça tasarlanmıştır. Tuşların yüzü DKCabPanel, küçük eşyalar DKComforts içindedir.
## Kesit önden arkaya: düz masa, hafif eğimli tuş yüzü, daha dik gösterge yüzü. En yüksek yeri TOP'tur ve oturan makinistin ray görüşünün altında kalır.

const LAYER := DKTrainCar.INSIDE
const DESK := 0.9                        ## masanın üstü
const FRONT := -7.85
const WALL := -8.55
const UNIT := Vector2(-1.24, 0.08)       ## eğimli yüzlerin x aralığı, ortası sandalyenin tam karşısı
const KEYS_FROM := -7.875                ## tuş yüzünün ön kenarı (z)
const KEYS_DEPTH := 0.33
const KEYS_TILT := 0.2
const DIALS_DEPTH := 0.27
const DIALS_TILT := 0.44
const SPEED_SIZE := 0.25
const SMALL_SIZE := 0.2
const LEVER := Vector3(0.24, 0.9, -8.0)  ## kolun döndüğü mil bunun DRUM_UP üstündedir
const DRUM := 0.088                      ## kolun yuvasının yarıçapı
const DRUM_UP := 0.02
const LEAN := 0.62                       ## kolun iki uçtaki yatışı, radyan
const FACES := {
	"speed": preload("res://assets/train/kadran_hiz.png"), "clock": preload("res://assets/train/kadran_saat.png"), "pressure": preload("res://assets/train/kadran_basinc.png")}

var _speed: Node3D
var _hour: Node3D
var _minute: Node3D
var _pressure: Node3D
var _counter: Label3D
var _lever: Node3D
var _drive: DKTrainDrive


## Tuş yüzünün arka kenarının yüksekliği.
static func keys_top() -> float:
	return DESK + 0.008 + sin(KEYS_TILT) * KEYS_DEPTH


## Konsolun en yüksek noktası.
static func top() -> float:
	return keys_top() + sin(DIALS_TILT) * DIALS_DEPTH


## Gösterge yüzünün yerel düzlemi: x sağa, y yukarı (yüz boyunca), z yüzden dışarı. Kökü ön kenarın ortasındadır.
static func dials_face() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, DIALS_TILT - PI * 0.5), Vector3((UNIT.x + UNIT.y) * 0.5, keys_top(), KEYS_FROM - cos(KEYS_TILT) * KEYS_DEPTH))


func setup(drive: DKTrainDrive) -> void:
	_drive = drive
	_build_body()
	_build_dials()
	_build_lever()


func refresh(delta: float) -> void:
	_speed.rotation.z = deg_to_rad(135.0 - clampf(_drive.speed_kmh, 0.0, 100.0) * 2.7)
	var minutes := _drive.clock_seconds / 60.0
	_minute.rotation.z = -TAU * fmod(minutes, 60.0) / 60.0
	_hour.rotation.z = -TAU * fmod(minutes / 60.0, 12.0) / 12.0
	_counter.text = "%05.1f" % maxf(_drive.line_km(), 0.0)
	_lever.rotation.x = lerp_angle(_lever.rotation.x, lean_of(_drive.lever), 1.0 - exp(-14.0 * delta))


func lean_of(notch: int) -> float:
	return lerpf(LEAN, -LEAN, float(notch) / (_drive.notches.size() - 1))


func show_pressure(bar: float) -> void:
	_pressure.rotation.z = deg_to_rad(135.0 - bar * 27.0)


## Yandan kesiti (z, y) verilen, x boyunca uzanan dolu parça. Köşeler saat yönünün tersine, dışbükey.
static func slab(outline: Array[Vector2], x0: float, x1: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var middle := Vector2.ZERO
	for corner in outline:
		middle += corner / outline.size()
	var faces: Array = []
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		faces.append([Vector3(x0, a.y, a.x), Vector3(x1, a.y, a.x), Vector3(x1, b.y, b.x), Vector3(x0, b.y, b.x)])
	for x in [x0, x1]:
		for i in range(1, outline.size() - 1):
			faces.append([Vector3(x, outline[0].y, outline[0].x), Vector3(x, outline[i].y, outline[i].x), Vector3(x, outline[i + 1].y, outline[i + 1].x)])
	var center := Vector3((x0 + x1) * 0.5, middle.y, middle.x)
	for face in faces:
		var normal: Vector3 = (face[1] - face[0]).cross(face[2] - face[0]).normalized()
		var outward := normal.dot(face[0] - center) > 0.0
		tool.set_normal(normal if outward else -normal)
		for i in range(1, face.size() - 1):
			# Godot ön yüzü saat yönünde ister
			for k in ([0, i + 1, i] if outward else [0, i, i + 1]):
				tool.add_vertex(face[k])
	return tool.commit()


func _build_body() -> void:
	var box := DKGreybox.new(self, LAYER)
	var wide := DKTrainCar.HALF * 2 - 0.1
	var panel := DKGreybox.paint(DKTrainCar.CREAM.lerp(DKTrainCar.OCHRE, 0.4))
	var shade := DKGreybox.paint(DKTrainCar.CREAM.lerp(DKTrainCar.OCHRE, 0.4).darkened(0.28))
	var dark := DKGreybox.paint(DKTrainCar.DARK)
	var steel := DKGreybox.paint(Color(0.3, 0.33, 0.32), 0.06, 0.012)
	var brass := DKGreybox.paint(DKTrainCar.BRASS, 0.03, 0.01)
	var deep := FRONT - WALL
	box.box("console", panel, Vector3(0, DESK * 0.5, (FRONT + WALL) * 0.5), Vector3(wide, DESK, deep))
	# Masanın ön kenarı: yuvarlatılmış pervaz; altında ayak boşluğu ve kapaklar
	box.box("trim", brass, Vector3(0, DESK - 0.012, FRONT + 0.006), Vector3(wide, 0.02, 0.014), false)
	box.box("trim", dark, Vector3(-0.58, 0.36, FRONT + 0.003), Vector3(0.62, 0.72, 0.006), false)
	for x in [-1.3, 0.3]:
		box.box("trim", shade, Vector3(x, 0.44, FRONT + 0.004), Vector3(0.56, 0.62, 0.008), false)
		box.box("trim", brass, Vector3(x + 0.2, 0.62, FRONT + 0.012), Vector3(0.07, 0.014, 0.014), false)
	# Eğimli gövde: tuş yüzü ve gösterge yüzü aynı parçanın iki kırığıdır, kesiti düz duvarla biter
	var knee := Vector2(KEYS_FROM - cos(KEYS_TILT) * KEYS_DEPTH, keys_top())
	var peak := knee + Vector2(-cos(DIALS_TILT), sin(DIALS_TILT)) * DIALS_DEPTH
	var profile: Array[Vector2] = [Vector2(KEYS_FROM, DESK - 0.01), Vector2(KEYS_FROM, DESK + 0.008), knee]
	profile.append_array([Vector2(knee.x, DESK - 0.01)])
	var back: Array[Vector2] = [Vector2(knee.x, DESK - 0.01), knee, peak, Vector2(WALL, peak.y - 0.012), Vector2(WALL, DESK - 0.01)]
	for outline in [profile, back]:
		box.add_mesh("unit", panel, slab(outline, UNIT.x, UNIT.y), Transform3D.IDENTITY)
		# Yanaklar biraz taşar, tuşlarla göstergeleri tek çerçevede toplar
		for x in [UNIT.x, UNIT.y]:
			var cheek: Array[Vector2] = []
			for corner in outline:
				cheek.append(corner + Vector2(-0.004 if corner.x == knee.x else 0.004 if is_equal_approx(corner.x, WALL) else 0.0, 0.012 if corner.y > DESK else -0.005))
			box.add_mesh("unit", shade, slab(cheek, x - 0.014, x + 0.014), Transform3D.IDENTITY)
	var face := dials_face()
	var middle := DIALS_DEPTH * 0.5
	var across := UNIT.y - UNIT.x
	box.box("plate", steel, face * Vector3(0, middle, 0.0015), Vector3(across - 0.04, DIALS_DEPTH - 0.012, 0.005), false, face.basis.get_euler())
	for y in [0.004, DIALS_DEPTH - 0.004]:
		box.box("trim", brass, face * Vector3(0, y, 0.004), Vector3(across - 0.028, 0.006, 0.008), false, face.basis.get_euler())
	for x in [-across * 0.5 + 0.035, across * 0.5 - 0.035]:
		for y in [0.022, DIALS_DEPTH - 0.022]:
			box.box("trim", brass, face * Vector3(x, y, 0.005), Vector3(0.012, 0.012, 0.005), false, face.basis.get_euler())
	box.finish()


func _build_dials() -> void:
	var face := Node3D.new()
	face.transform = dials_face()
	add_child(face)
	var middle := DIALS_DEPTH * 0.5
	_speed = _dial(face, "speed", Vector3(0, middle, 0.005), SPEED_SIZE, 0.086)
	_pressure = _dial(face, "pressure", Vector3(-0.25, middle, 0.005), SMALL_SIZE, 0.068)
	_minute = _dial(face, "clock", Vector3(-0.475, middle, 0.005), SMALL_SIZE, 0.076)
	_hour = _needle(_minute.get_parent(), 0.05, 0.009)
	# Km sayacı: yüze gömülü pencere, tamburlar arasında ince çizgiler
	var at := Vector3(0.36, middle + 0.022, 0.0)
	var box := DKGreybox.new(face, LAYER)
	var brass := DKGreybox.paint(DKTrainCar.BRASS, 0.03, 0.01)
	box.box("counter", brass, at + Vector3(0, 0, 0.006), Vector3(0.33, 0.108, 0.008), false)
	box.box("counter", DKGreybox.paint(DKTrainCar.DARK), at + Vector3(0, 0, 0.009), Vector3(0.31, 0.088, 0.006), false)
	box.finish()
	_counter = _words(face, "000.0", at + Vector3(0, 0, 0.0135), 0.00135, Color(0.96, 0.88, 0.66))
	_words(face, "KİLOMETRE", at + Vector3(0, -0.082, 0.0055), 0.00036, Color(0.9, 0.84, 0.68))


## Yuvarlak gösterge: pirinç bilezik, yüz, ibre. İbreyi döndürür.
func _dial(face: Node3D, id: String, at: Vector3, size: float, reach: float) -> Node3D:
	var gauge := Node3D.new()
	gauge.position = at
	face.add_child(gauge)
	var bezel := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = size * 0.5 - 0.006
	ring.outer_radius = size * 0.5 + 0.007
	ring.rings = 40
	ring.ring_segments = 8
	bezel.mesh = ring
	bezel.rotation.x = PI * 0.5
	bezel.material_override = DKGreybox.paint(DKTrainCar.BRASS, 0.03, 0.01)
	bezel.layers = LAYER
	gauge.add_child(bezel)
	var dial := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	dial.mesh = quad
	dial.layers = LAYER
	dial.position.z = 0.002
	var material := StandardMaterial3D.new()
	material.albedo_texture = FACES[id]
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.emission_enabled = true          # kadranlar içeriden hafifçe aydınlanır
	material.emission_texture = FACES[id]
	material.emission_energy_multiplier = 0.32
	dial.material_override = material
	gauge.add_child(dial)
	var hub := DKHandItems.cylinder(size * 0.045, size * 0.05, 0.007, DKGreybox.paint(DKTrainCar.DARK), LAYER, 16)
	hub.rotation.x = PI * 0.5
	hub.position.z = 0.0085
	gauge.add_child(hub)
	return _needle(gauge, reach, 0.0065)


func _needle(gauge: Node3D, length: float, width: float) -> Node3D:
	var needle := Node3D.new()
	needle.position.z = 0.0065
	needle.name = "Needle"
	gauge.add_child(needle)
	var box := DKGreybox.new(needle, LAYER)
	box.box("needle", DKGreybox.glow(Color(0.1, 0.07, 0.07)), Vector3(0, length * 0.4, 0), Vector3(width, length * 1.2, 0.002), false)
	box.finish()
	return needle


func _words(parent: Node3D, text: String, at: Vector3, pixel: float, color: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = DKType.SIGN
	label.font_size = 64
	label.outline_size = 0
	label.pixel_size = pixel
	label.modulate = color
	label.position = at
	label.layers = LAYER
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	parent.add_child(label)
	return label


## Hız kolu: konsola gömülü tamburun yarığından çıkan çelik kol, ucunda avuca oturan yatay tutamak ve mandal. Yarığın iki yanında kademeler yazar.
func _build_lever() -> void:
	var axle := LEVER + Vector3(0, DRUM_UP, 0)
	var box := DKGreybox.new(self, LAYER)
	var steel := DKGreybox.paint(Color(0.3, 0.33, 0.32), 0.06, 0.012)
	var dark := DKGreybox.paint(DKTrainCar.DARK)
	var brass := DKGreybox.paint(DKTrainCar.BRASS, 0.03, 0.01)
	box.box("base", steel, LEVER + Vector3(0, 0.008, 0), Vector3(0.2, 0.016, 0.27), false)
	for x in [-0.09, 0.09]:
		for z in [-0.122, 0.122]:
			box.box("base", brass, LEVER + Vector3(x, 0.018, z), Vector3(0.012, 0.006, 0.012), false)
	var turned := Basis(Vector3.BACK, PI * 0.5)
	for side in [-1, 1]:
		var half := CylinderMesh.new()
		half.top_radius = DRUM
		half.bottom_radius = DRUM
		half.height = 0.058
		half.radial_segments = 40
		half.rings = 1
		box.add_mesh("drum", steel, half, Transform3D(turned, axle + Vector3(side * 0.043, 0, 0)))
		half = half.duplicate()
		half.top_radius = DRUM + 0.004
		half.bottom_radius = DRUM + 0.004
		half.height = 0.006
		for x in [0.012, 0.074]:
			box.add_mesh("drum", brass, half, Transform3D(turned, axle + Vector3(side * x, 0, 0)))
	var slot := CylinderMesh.new()
	slot.top_radius = DRUM - 0.012
	slot.bottom_radius = DRUM - 0.012
	slot.height = 0.024
	slot.radial_segments = 40
	slot.rings = 1
	box.add_mesh("slot", dark, slot, Transform3D(turned, axle))
	# Kademeler: tamburun üstünde kertik ve yazı
	var last := _drive.notches.size() - 1
	for i in last + 1:
		var turn := Basis(Vector3.RIGHT, lean_of(i))
		box.box("notch", brass, axle + turn * Vector3(0.022, DRUM, 0), Vector3(0.012, 0.003, 0.004), false, turn.get_euler())
		var mark := _words(self, "FR" if i == DKTrainDrive.BRAKE else "0" if i == DKTrainDrive.COAST else str(int(_drive.notches[i])),
			axle + turn * Vector3(0.048, DRUM + 0.0012, 0), 0.00021, Color(0.98, 0.45, 0.34) if i == DKTrainDrive.BRAKE else Color(0.93, 0.88, 0.72))
		mark.basis = turn * Basis(Vector3.RIGHT, -PI * 0.5)
	box.finish()
	_lever = Node3D.new()
	_lever.position = axle
	_lever.rotation.x = LEAN
	add_child(_lever)
	var arm := DKGreybox.new(_lever, LAYER)
	var bright := DKGreybox.paint(Color(0.62, 0.64, 0.64), 0.03, 0.008)
	var grip := DKGreybox.paint(Color(0.42, 0.09, 0.07), 0.04, 0.008)
	arm.box("arm", bright, Vector3(0, 0.12, 0), Vector3(0.012, 0.15, 0.024), false)
	arm.box("arm", bright, Vector3(0, 0.2, 0), Vector3(0.017, 0.028, 0.03), false)
	arm.box("arm", brass, Vector3(0, 0.1, 0.017), Vector3(0.006, 0.12, 0.006), false)       # mandal çubuğu
	for part in [[grip, 0.0175, 0.018, 0.088, 0.0], [brass, 0.0195, 0.0195, 0.008, -0.048], [brass, 0.0195, 0.0195, 0.008, 0.048], [grip, 0.0185, 0.015, 0.014, 0.058], [grip, 0.015, 0.0185, 0.014, -0.058]]:
		var piece := CylinderMesh.new()
		piece.top_radius = part[1]
		piece.bottom_radius = part[2]
		piece.height = part[3]
		piece.radial_segments = 20
		piece.rings = 1
		arm.add_mesh("grip", part[0], piece, Transform3D(turned, Vector3(part[4], 0.226, 0)))
	arm.box("grip", brass, Vector3(0, 0.222, 0.026), Vector3(0.05, 0.008, 0.012), false, Vector3(0.3, 0, 0))   # avuç içi mandal
	arm.finish()
	# Kolla birlikte yatar: arkasındaki küllüğe ve pakete de bakılabilsin
	var handle := DKInteractable.create(_lever, Vector3(0, 0.14, 0), Vector3(0.18, 0.26, 0.11), func() -> String:
		return tr("Hız kolu: %s · tekerlek ya da sol / sağ tık") % tr(_drive.lever_label()))
	handle.name = "Lever"
	handle.used.connect(func(steps: int) -> void: _drive.move_lever(steps))
