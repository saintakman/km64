class_name DKCurtain
extends Node3D
## Raya asılı kumaş perde. Kanatlar tıkla açılıp kapanır; kumaş kendi ağırlığıyla sallanır, trenin ivmesine uyar,
## içinden geçen oyuncunun önünden iki yana açılıp arkasından kapanır.
## Benzetim kumaşın düğümlerini değil raydan sarkan şeritlerin sapmasını çözer: şeritler birbirine dolanamaz, uzayamaz, patlayamaz.
##   DKCurtain.create(parent, Vector3(sol uç, ray yüksekliği, z), en, boy, "Perde")
## Yerel x ray boyunca, y aşağı yukarı, z kumaşın iki yanıdır.

signal toggled(open: bool)

const LAYER := DKTrainCar.INSIDE
const COLUMNS := 12
const ROWS := 8
const STEP := 1.0 / 60.0
const SLIDE_PULL := 26.0           ## kanat ucunun hedefe çekilmesi
const SLIDE_DRAG := 8.5
const FULLNESS := 1.55             ## kumaş, kapattığı açıklıktan bu kadar enlidir
const BODY := 0.36                 ## oyuncunun geçerken açtığı boşluğun yarısı
const NEAR := 0.75                 ## perdeyi aralamaya başladığı uzaklık
const CALM := 0.0004

static var walker: Node3D          ## perdeyi aralayan oyuncu
static var pull := 0.0             ## trenin ivmesi (m/s²), ileri +

var width := 1.0
var drop := 1.0
var open := false
var title := "Perde"
var train_axis := 0.0              ## trenin ivmesinin perdenin z'sine yansıyan payı (-1..1)
var parts := true                  ## oyuncu içinden geçebilir

var _leaves: Array[Dictionary] = []
var _left_over := 0.0
var _was_at := Vector3.ZERO
var _busy := 1.0                   ## sıfıra inince hesap durur


static func create(parent: Node3D, at: Vector3, wide: float, tall: float, prompt_title: String, options := {}) -> DKCurtain:
	var curtain := DKCurtain.new()
	curtain.position = at
	curtain.rotation.y = options.get("yaw", 0.0)
	curtain.width = wide
	curtain.drop = tall
	curtain.title = prompt_title
	curtain.open = options.get("open", false)
	curtain.train_axis = options.get("train_axis", 0.0)
	curtain.parts = options.get("parts", true)
	parent.add_child(curtain)
	curtain._build(options.get("color", Color(0.4, 0.16, 0.13)), options.get("band", Color(0.72, 0.58, 0.32)), int(options.get("pleats", 7)), float(options.get("gathered", 0.17)), float(options.get("depth", 0.055)))
	return curtain


func toggle() -> void:
	set_open(not open)


func set_open(value: bool) -> void:
	open = value
	_busy = 1.0
	_fit_spots()
	toggled.emit(open)


## Kapalılık: 0 iki yana toplu, 1 tam kapalı.
func closed_share() -> float:
	var covered := 0.0
	for leaf in _leaves:
		covered += absf(leaf["edge"] - leaf["hook"])
	return covered / width


## Bir kanadın en büyük sapması, metre.
func deviation() -> float:
	var most := 0.0
	for leaf in _leaves:
		for value in leaf["at"]:
			most = maxf(most, absf(value))
	return most


func _build(color: Color, band: Color, pleats: int, gathered: float, depth: float) -> void:
	var box := DKGreybox.new(self, LAYER)
	var brass := DKGreybox.paint(DKTrainCar.BRASS, 0.03, 0.01)
	box.box("rail", brass, Vector3(width * 0.5, 0.022, 0), Vector3(width, 0.014, 0.014), false)
	for x in [0.012, width - 0.012]:
		box.box("rail", brass, Vector3(x, 0.022, 0), Vector3(0.024, 0.034, 0.034), false)
	box.finish()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(1, 1)
	sheet.subdivide_width = pleats * 10
	sheet.subdivide_depth = 11
	var rest := PackedFloat32Array()
	rest.resize(COLUMNS * ROWS)
	for side in 2:
		var hook := 0.0 if side == 0 else width
		var way := 1.0 if side == 0 else -1.0
		var leaf := {"hook": hook, "way": way, "open_edge": hook + way * width * gathered, "shut_edge": width * 0.5 + way * 0.035, "speed": 0.0,
			"at": rest.duplicate(), "going": rest.duplicate(), "image": Image.create(COLUMNS, ROWS, false, Image.FORMAT_RGF)}
		leaf["edge"] = leaf["open_edge"] if open else leaf["shut_edge"]
		leaf["texture"] = ImageTexture.create_from_image(leaf["image"])
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://shaders/perde.gdshader")
		paint.set_shader_parameter("sway", leaf["texture"])
		paint.set_shader_parameter("cloth", width * 0.5 * FULLNESS)
		paint.set_shader_parameter("drop", drop)
		paint.set_shader_parameter("pleats", float(pleats))
		paint.set_shader_parameter("deepest", depth)
		paint.set_shader_parameter("color", color)
		paint.set_shader_parameter("band", band)
		paint.set_shader_parameter("band_at", 0.86)
		leaf["paint"] = paint
		var cloth := MeshInstance3D.new()
		cloth.mesh = sheet
		cloth.material_override = paint
		cloth.position.z = 0.012 * way        # ortada bindirme payı
		cloth.layers = LAYER
		cloth.custom_aabb = AABB(Vector3(-0.1, -drop - 0.05, -0.4), Vector3(width + 0.2, drop + 0.1, 0.8))
		add_child(cloth)
		var spot := DKInteractable.create(self, Vector3.ZERO, Vector3.ONE, func() -> String:
			return "%s: %s" % [tr(title), tr("kapat") if open else tr("aç")])
		spot.collision_layer = DKInteractable.TALK_LAYER
		spot.used.connect(func(_steps: int) -> void: toggle())
		leaf["spot"] = spot
		_leaves.append(leaf)
		_show(leaf)
	_fit_spots()


## Tıklanan kutular kanatların o an durduğu yerdedir: açık perdenin ortasından geçen bakış engellenmez.
func _fit_spots() -> void:
	for leaf in _leaves:
		var edge: float = leaf["open_edge"] if open else leaf["shut_edge"]
		var spot: DKInteractable = leaf["spot"]
		spot.position = Vector3((leaf["hook"] + edge) * 0.5, -drop * 0.5, 0)
		(spot.get_child(0) as CollisionShape3D).shape.size = Vector3(absf(edge - leaf["hook"]), drop, 0.09)


func _process(delta: float) -> void:
	var at := to_local(walker.global_position) if is_instance_valid(walker) else Vector3(0, 0, 99)
	var moved := (at - _was_at) / maxf(delta, 0.001)
	if moved.length() > 8.0:
		moved = Vector3.ZERO        # ışınlandı
	_was_at = at
	var close := parts and absf(at.z) < NEAR + 0.4 and at.x > -0.4 and at.x < width + 0.4
	if close and moved.length() > 0.1 or absf(pull * train_axis) > 0.15:
		_busy = 1.0
	if _busy <= 0.0:
		return
	_left_over = minf(_left_over + delta, STEP * 4.0)
	while _left_over >= STEP:
		_left_over -= STEP
		var most := 0.0
		for leaf in _leaves:
			most = maxf(most, _advance(leaf, at, moved, close))
		_busy = _busy - STEP if most < CALM else 1.0
	for leaf in _leaves:
		_show(leaf)


## Bir adım: önce kanadın ucu rayda kayar, sonra şeritler sallanır. En büyük hızı döndürür.
func _advance(leaf: Dictionary, at: Vector3, moved: Vector3, close: bool) -> float:
	var way: float = leaf["way"]
	var goal: float = leaf["open_edge"] if open else leaf["shut_edge"]
	if close:
		# Oyuncunun önünde iki kanat da kenara çekilir; hiçbiri ötekinin tarafına geçmez
		var share := smoothstep(NEAR, 0.2, absf(at.z))
		var clear := clampf(at.x, BODY * 0.6, width - BODY * 0.6) - way * BODY
		if (goal - clear) * way > 0.0:
			goal = lerpf(goal, clear, share)
	var least := minf(leaf["hook"] + way * width * 0.1, leaf["hook"] + way * 0.05) if way > 0.0 else maxf(leaf["hook"] + way * width * 0.1, leaf["hook"] + way * 0.05)
	if (goal - least) * way < 0.0:
		goal = least
	var speed: float = leaf["speed"] + ((goal - leaf["edge"]) * SLIDE_PULL - leaf["speed"] * SLIDE_DRAG) * STEP
	leaf["speed"] = speed
	leaf["edge"] = clampf(leaf["edge"] + speed * STEP, minf(least, leaf["shut_edge"]) - 0.0, maxf(least, leaf["shut_edge"]))
	var values: PackedFloat32Array = leaf["at"]
	var going: PackedFloat32Array = leaf["going"]
	var push := -pull * train_axis * 0.55
	var fastest := absf(speed)
	var link := 62.0 / maxf(drop, 0.5)     # kısa perde sık, uzun perde ağır sallanır
	for c in COLUMNS:
		var x := lerpf(leaf["hook"], leaf["edge"], float(c) / (COLUMNS - 1))
		var brush := 0.0
		if close:
			brush = exp(-pow((x - at.x) / 0.32, 2.0)) * smoothstep(0.5, 0.1, absf(at.z)) * moved.z
		for r in range(1, ROWS):
			var i := r * COLUMNS + c
			var here := values[i]
			var above := values[i - COLUMNS]
			var below := values[i + COLUMNS] if r < ROWS - 1 else here
			var left := values[i - 1] if c > 0 else here
			var right := values[i + 1] if c < COLUMNS - 1 else here
			var low := float(r) / (ROWS - 1)
			# Üstteki kumaş alttakinin ağırlığını taşır: gerginlik aşağıya doğru azalır
			var force := ((above - here) * (1.15 - low) + (below - here) * (1.0 - low)) * link * 6.0
			force += (left + right - 2.0 * here) * 95.0 - here * 5.0 + push * low
			force += (brush - going[i]) * 9.0 * low if brush != 0.0 else 0.0
			going[i] = clampf((going[i] + force * STEP) * (1.0 - 1.9 * STEP), -1.6, 1.6)
			fastest = maxf(fastest, absf(going[i]))
	for i in range(COLUMNS, values.size()):
		values[i] = clampf(values[i] + going[i] * STEP, -0.2, 0.2)
	leaf["at"] = values
	leaf["going"] = going
	return fastest


func _show(leaf: Dictionary) -> void:
	var image: Image = leaf["image"]
	var trail: float = clampf(-leaf["speed"] * 0.05, -0.09, 0.09)     # etek raydaki kaymanın gerisinde kalır
	for r in ROWS:
		var low := float(r) / (ROWS - 1)
		for c in COLUMNS:
			var column := c if leaf["way"] > 0.0 else COLUMNS - 1 - c
			image.set_pixel(column, r, Color(leaf["at"][r * COLUMNS + c], trail * low * low * float(c) / (COLUMNS - 1), 0))
	leaf["texture"].update(image)
	leaf["paint"].set_shader_parameter("span", Vector2(minf(leaf["hook"], leaf["edge"]), maxf(leaf["hook"], leaf["edge"])))
