class_name DKFigure
extends Node3D
## İnsan: yolcu, asker, satıcı, işçi. Yüzü +Z'ye bakar, ayakları y = 0'dadır, boyu 1.75 m.
## Ağı DKFigureMesh örer; bir insan tek ağ, tek malzeme ve 11 kemiktir. Uzaklaştıkça dört ayrıntı düzeyinden geçer,
## görünmeyen ya da uzaktaki insanın iskeleti oynatılmaz.
##   var asker := DKFigure.create(DKFigure.role_look("soldier", rng), "guard")

signal arrived                 ## go_to() yolu bitti

const WALK_SPEED := 1.15
const HIP := DKFigureMesh.HIP
const COATS := {
	"olive": "#6B7050", "navy": "#3C4A63", "ochre": "#8A6E40", "beige": "#A08E70", "brown": "#7A5638",
	"black": "#34353A", "charcoal": "#4A4C52", "burgundy": "#6E343A", "rust": "#8A5236", "leather": "#5C4230", "grey": "#7A7C7E",
}
const STYLES := {
	"padded_olive": "quilt", "work": "padded", "canvas": "padded", "wool": "wool", "overcoat": "overcoat", "tailored": "tailored",
	"long": "overcoat", "heavy": "overcoat", "parka": "quilt", "leather": "leather",
}
const HATS := {"scarf": "shawl", "ushanka": "ushanka", "fedora": "fedora", "beret": "beret", "beanie": "beanie", "bob": "bob", "hair_short": "", "navy": "peaked"}
const WOMENS_HATS := ["hair_bob", "headscarf", "beret", "beanie"]      ## visuals.sex yoksa kadını şapkası söyler
const GLANCES := {"read": 0.12, "lie": 0.5, "window": 0.6}   ## bu duruşlarda baş daha az döner
const DARK := Color(0.2, 0.19, 0.2)
const ARMY := Color(0.5, 0.48, 0.36)
const LUGGAGE := [Color(0.62, 0.38, 0.22), Color(0.45, 0.31, 0.22), Color(0.4, 0.42, 0.36), Color(0.34, 0.33, 0.35)]
## Mesleğin eşyası. Sırtta: kazma, balta, kürek, olta. Sol elde: baston, kitaplar, sepet, madenci lambası.
const TOOLS := {"miner": ["pickaxe", "lamp", "lamp", "shovel"], "logger": ["axe"], "hunter": ["rod", ""], "mason": ["pickaxe", "shovel", ""], "smith": ["", "shovel"], "fisher": ["rod", "basket"],
	"student": ["books"], "teacher": ["books"], "elder": ["cane"], "mother": ["basket", ""], "seamstress": ["basket"]}
const CALM := 22.0             ## bundan uzaktaki insan seyrek oynatılır
const STILL := 60.0            ## bundan uzaktaki yalnızca yürürken oynatılır
const STANCE := 0.6            ## adımın bu kadarında ayak yerdedir
const TOE := 0.15              ## burnun ve topuğun bilekten uzaklığı
const HEEL := 0.06
const FOOT := 11              ## ayak kemikleri yalnızca Blender modelinde vardır; DKFigureMesh kemiklerinden sonra gelir
const PER_FRAME := 6           ## bir karede ağı takılan insan sayısı

static var watched: Node3D     ## muhafızların gözünün takıldığı kişi (oyuncu)
static var _eye_frame := -1
static var _eye_view: Viewport   ## film kendi dünyasında, kendi kamerasıyla oynar
static var _eye := Vector3.ZERO
static var _skin: Skin
static var _quad: PlaneMesh     ## ayağın altındaki yumuşak gölge
static var _dress_frame := -1
static var _dressed := 0

var mode := "idle"             ## idle, guard, sit, read, lie, window, vendor, sweep, plead, taken, nervous; filmde wave, salute, hold
var speed := WALK_SPEED
var look := {}

var _route: Array[Vector3] = []
var _patrol: Array[Vector3] = []
var _pause := 0.0
var _time := randf() * 20.0
var _stride := 0.0             ## yürüyüşün evresi: 1 = iki adım
var _swing := 0.0
var _glance := 0.0
var _next_glance := randf() * 4.0
var _bones := Skeleton3D.new()
var _seen := VisibleOnScreenNotifier3D.new()
var _yaw := 0.0                ## başın yönü
var _saved := 0.0              ## atlanan karelerin süresi
var _layers := 1
var _task := -1                ## ağları ören iş; bitince -1
var _woven: Array = []
var _model: DKFigureModel     ## Blender modeli; yoksa ağı DKFigureMesh örer
var _hip := Vector3(0, HIP, 0)
var _knee := DKFigureMesh.KNEE
var _ankle := Vector3(0, 0.085, 0)
var _hold := Vector2.ZERO      ## eşya taşıyan sağ kolun duruşu: omuz, dirsek


static func create(figure_look: Dictionary, figure_mode := "idle", layers := 1) -> DKFigure:
	var figure := DKFigure.new()
	figure.mode = figure_mode
	figure.look = figure_look
	figure._build(layers)
	return figure


static func is_woman(visuals: Dictionary) -> bool:
	if visuals.has("sex"):
		return visuals["sex"] == "female"
	return WOMENS_HATS.any(func(part: String) -> bool: return str(visuals.get("hat", "")).contains(part))


## Yolcunun yüzü: visuals sözlüğünden hep aynı yüz çıkar, belgedeki fotoğraf da bunu kullanır.
static func face_of(visuals: Dictionary) -> int:
	var type := str(visuals.get("head_type", ""))
	var pick := absi(hash("%s/%s/%s/%s" % [type, visuals.get("hat", ""), visuals.get("coat", ""), visuals.get("accessory", "")]))
	if is_woman(visuals):
		return 7 if type == "head_elder" else [6, 8, 9][pick % 3]
	if type == "head_elder":
		return [1, 5][pick % 2]
	if str(visuals.get("accessory", "")).contains("mustache"):
		return [2, 11][pick % 2]
	return {"head_gaunt": 3, "head_angular": [0, 3][pick % 2]}.get(type, [0, 4][pick % 2])


## Fotoğrafı tutmayan belge için aynı cinsten başka bir yüz.
static func another_face(head: int) -> int:
	var faces: Array = DKFigureMesh.WOMEN if head in DKFigureMesh.WOMEN else DKFigureMesh.MEN
	return faces[(faces.find(head) + 2) % faces.size()]


## passenger_generator'ın visuals sözlüğünden görünüm. Yüz genişliği fotoğraf kontrolü için korunur.
static func passenger_look(visuals: Dictionary) -> Dictionary:
	var woman := is_woman(visuals)
	var coat := str(visuals.get("coat", ""))
	var out := {"woman": woman, "head": face_of(visuals), "coat": Color(COATS["grey"]), "style": "overcoat", "scale": 0.94 if woman else 1.0}
	for key in COATS:
		if coat.contains(key):
			out["coat"] = Color(COATS[key])
	for key in STYLES:
		if coat.contains(key):
			out["style"] = STYLES[key]
			break
	if woman and out["style"] in ["overcoat", "wool", "tailored"]:
		out["style"] = "woman"
	var hat := str(visuals.get("hat", ""))
	out["hat"] = "cap"
	for part in HATS:
		if hat.contains(part):
			out["hat"] = HATS[part]
			break
	out["hat_color"] = {"shawl": Color(0.5, 0.5, 0.48), "beret": Color(0.42, 0.3, 0.26), "beanie": Color(0.52, 0.3, 0.26), "cap": Color(0.42, 0.42, 0.36), "fedora": Color(0.3, 0.28, 0.27)}.get(out["hat"], DARK)
	if hat.contains("grey"):
		out["hat_color"] = Color(0.56, 0.56, 0.56)
	elif hat.contains("blue") or hat.contains("navy"):
		out["hat_color"] = Color(0.34, 0.42, 0.56)
	out["head_half"] = {"head_broad": 0.102, "head_gaunt": 0.082, "head_angular": 0.088}.get(str(visuals.get("head_type", "")), 0.093)
	out["build"] = {"head_broad": 1.08, "head_gaunt": 0.93}.get(str(visuals.get("head_type", "")), 1.0)
	if str(visuals.get("accessory", "")).contains("scarf_"):
		out["scarf"] = Color(0.6, 0.24, 0.2)
	out["glasses"] = str(visuals.get("accessory", "")).contains("glasses")
	out["model"] = model_of(visuals)
	return out


## Yolcunun Blender modeli: aynı visuals hep aynı kişiyi verir, belgedeki fotoğraf da bunu kullanır.
static func model_of(visuals: Dictionary) -> String:
	var pick := absi(hash("%s/%s/%s/%s" % [visuals.get("head_type", ""), visuals.get("hat", ""), visuals.get("coat", ""), visuals.get("accessory", "")]))
	if is_woman(visuals):
		return "nine" if str(visuals.get("head_type", "")) == "head_elder" else ["genc_kadin", "ogretmen", "koylu", "hemsire", "makasci", "terzi", "dokumaci", "ebe"][pick % 8]
	if str(visuals.get("head_type", "")) == "head_elder":
		return ["dede", "coban", "doktor"][pick % 3]
	return ["isci", "madenci", "memur", "balikci", "demirci", "ogrenci", "sofor"][pick % 7]


static func role_look(role: String, rng: RandomNumberGenerator) -> Dictionary:
	var out := {"head": DKFigureMesh.MEN[rng.randi() % DKFigureMesh.MEN.size()], "head_half": rng.randf_range(0.086, 0.099),
		"scale": rng.randf_range(0.96, 1.03), "build": rng.randf_range(0.94, 1.1), "style": "overcoat"}
	match role:
		"soldier":
			out.merge({"head": [0, 2, 3, 4, 11][rng.randi() % 5], "coat": ARMY, "style": "uniform", "trousers": ARMY.darkened(0.2), "boots": true, "shoes": DARK, "gloves": DARK, "hat": "ushanka", "hat_color": Color(0.58, 0.55, 0.48),
				"badge": Color(0.8, 0.62, 0.26), "belt": Color(0.4, 0.26, 0.16), "rifle": true, "scale": rng.randf_range(1.0, 1.05)}, true)
		"officer":
			out.merge({"head": [2, 1, 11][rng.randi() % 3], "coat": ARMY.darkened(0.12), "style": "uniform", "trousers": ARMY.darkened(0.3), "boots": true, "shoes": DARK, "gloves": DARK, "hat": "peaked", "hat_color": ARMY.darkened(0.1),
				"badge": Color(0.85, 0.68, 0.28), "belt": Color(0.4, 0.26, 0.16), "board": true, "scale": 1.04}, true)
		"clerk":
			out.merge({"coat": Color(0.36, 0.43, 0.54), "style": "tailored", "hat": "peaked", "hat_color": Color(0.26, 0.32, 0.42)})
		"railwayman":
			out.merge({"coat": Color(0.27, 0.32, 0.45), "style": "wool", "hat": "peaked", "hat_color": Color(0.56, 0.2, 0.17), "belt": Color(0.72, 0.56, 0.26)}, true)
		"vendor", "buffet":
			out.merge({"woman": true, "head": DKFigureMesh.WOMEN[rng.randi() % 4], "coat": Color(COATS[["brown", "burgundy", "navy"][rng.randi() % 3]]), "style": "woman", "hat": "shawl",
				"hat_color": [Color(0.7, 0.42, 0.33), Color(0.7, 0.67, 0.6), Color(0.45, 0.52, 0.62)][rng.randi() % 3], "apron": Color(0.8, 0.79, 0.74), "scale": rng.randf_range(0.9, 0.95)}, true)
		"worker":
			out.merge({"coat": [Color(0.48, 0.45, 0.36), Color(0.42, 0.43, 0.46), Color(0.55, 0.42, 0.3)][rng.randi() % 3], "style": ["padded", "quilt"][rng.randi() % 2],
				"hat": "helmet" if rng.randf() < 0.5 else "cap", "hat_color": Color(0.8, 0.52, 0.2) if rng.randf() < 0.6 else DARK}, true)
			if rng.randf() < 0.4:
				out["bag"] = LUGGAGE[rng.randi() % 4]
		"sweeper":
			out.merge({"coat": Color(0.76, 0.47, 0.22), "style": "padded", "hat": "ushanka", "hat_color": DARK, "broom": true}, true)
		_:
			var woman := rng.randf() < 0.5
			out["coat"] = Color(COATS.values()[rng.randi() % COATS.size()])
			out["hat_color"] = [Color(0.3, 0.29, 0.3), Color(0.55, 0.55, 0.56), Color(0.56, 0.33, 0.28), Color(0.42, 0.47, 0.54)][rng.randi() % 4]
			if woman:
				out.merge({"woman": true, "head": DKFigureMesh.WOMEN[rng.randi() % 4], "style": "woman" if rng.randf() < 0.8 else "quilt",
					"hat": ["shawl", "shawl", "shawl", "beret", "beanie", "bob"][rng.randi() % 6], "scale": rng.randf_range(0.9, 0.98)}, true)
			else:
				out.merge({"style": ["overcoat", "wool", "quilt", "leather", "padded", "overcoat"][rng.randi() % 6], "hat": ["ushanka", "cap", "cap", "fedora", ""][rng.randi() % 5]}, true)
			if rng.randf() < 0.55:
				out["bag"] = LUGGAGE[rng.randi() % 4]
			if rng.randf() < 0.3:
				out["scarf"] = [Color(0.6, 0.24, 0.2), Color(0.66, 0.6, 0.46)][rng.randi() % 2]
			if role == "child":
				out.merge({"head": DKFigureMesh.CHILD, "head_half": 0.1, "scale": rng.randf_range(0.62, 0.72), "hat": ["beanie", "ushanka"][rng.randi() % 2]}, true)
				out.erase("bag")
	out["model"] = DKFigureModel.for_role(role, out.get("woman", false), rng)
	out["dye"] = DKFigureModel.DYES[rng.randi() % DKFigureModel.DYES.size()]
	out["hat_dye"] = DKFigureModel.HAT_DYES[rng.randi() % DKFigureModel.HAT_DYES.size()]
	if TOOLS.has(role):
		out["tool"] = TOOLS[role][rng.randi() % TOOLS[role].size()]
	if role in ["soldier", "officer", "railwayman", "clerk", "sweeper"]:
		out["hat_dye"] = Color.WHITE
		out["dye"] = {"officer": Color(0.8, 0.82, 0.8), "railwayman": Color(0.6, 0.7, 1.3), "sweeper": Color(1.5, 0.95, 0.5)}.get(role, Color.WHITE)
	elif role == "child":
		out["size"] = rng.randf_range(0.94, 1.06)
	return out


## Verilen noktalardan geçer, sonuncuda durup arrived yayar. Koordinatlar üst düğüme göredir.
func go_to(points: Array) -> void:
	_patrol.clear()
	_route.assign(points)


## Noktalar arasında sürekli gidip gelir.
func patrol(points: Array) -> void:
	_patrol.assign(points)
	_route.assign(points)


func is_walking() -> bool:
	return not _route.is_empty() and _pause <= 0.0


func _process(delta: float) -> void:
	if _task >= 0:
		_dress()
	_time += delta
	var moving := _step(delta)
	_swing = move_toward(_swing, 1.0 if moving else 0.0, delta * 5.0)
	_saved += delta
	if not _seen.is_on_screen() and DisplayServer.get_name() != "headless":
		return
	var away := global_position.distance_to(_camera_at())
	if away > STILL and not moving or away > CALM and _saved < 0.08:
		return
	_animate(_saved)
	_saved = 0.0


## Kameranın yeri karede bir kez sorulur.
func _camera_at() -> Vector3:
	if _eye_frame != Engine.get_process_frames() or _eye_view != get_viewport():
		_eye_frame = Engine.get_process_frames()
		_eye_view = get_viewport()
		var camera := _eye_view.get_camera_3d()
		_eye = camera.global_position if camera != null else global_position
	return _eye


func _step(delta: float) -> bool:
	if _route.is_empty():
		return false
	if _pause > 0.0:
		_pause -= delta
		return false
	var to := _route[0] - position
	var flat := Vector2(to.x, to.z)
	if flat.length() < 0.06:
		_route.pop_front()
		if _route.is_empty():
			if _patrol.is_empty():
				arrived.emit()
			else:
				_patrol.reverse()
				_route.assign(_patrol.slice(1))
				_pause = randf_range(2.0, 7.0)
		return false
	if not _patrol.is_empty() and _is_blocked(to):
		return false
	turn_to(atan2(flat.x, flat.y), delta)
	position += to.limit_length(speed * delta)
	_stride += speed * delta / _pace(speed) * STANCE
	return true


## Elindeki bavulu bırakır; bavul ayağının dibinde, üst düğümde kalır.
func drop_bag() -> Node3D:
	if _hold == Vector2.ZERO:
		return null
	_hold = Vector2.ZERO
	for instance in _bones.get_children():
		if _model != null and instance is MeshInstance3D:
			instance.set_instance_shader_parameter("bag", false)
	var left := DKBagModel.create("small_suitcase")
	left.scale = Vector3.ONE * 0.95
	get_parent().add_child(left)
	left.position = position + basis * Vector3(-0.42, 0.24, 0.12)
	left.rotation = Vector3(PI * 0.5, rotation.y + 0.5, 0)      # sapı yukarıda, ayakta durur
	return left


func turn_to(yaw: float, delta: float) -> void:
	rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-9.0 * delta))


## Gezinen insanlar oyuncunun içinden geçmez, bekler.
func _is_blocked(to: Vector3) -> bool:
	if watched == null or not is_inside_tree():
		return false
	var gap := watched.global_position - global_position
	return gap.length() < 0.95 and gap.dot(to) > 0.0


func _animate(delta: float) -> void:
	var step := _walk_pose()
	var leg: float = step["reach"]
	var sway := sin(_time * 1.3)
	var chest := Vector3(0.035 * _swing, -float(step["twist"]) * 1.7, sway * 0.012 * (1.0 - _swing) - float(step["lean"]) * 0.5)
	var hips: Array = step["hips"]
	var knees: Array = step["knees"]
	# Kol karşı bacakla gider; öne gelirken dirsek biraz bükülür
	var arms := [Vector2(leg * 0.52, -0.14 - maxf(-leg, 0.0) * 0.5), Vector2(-leg * 0.52, -0.14 - maxf(leg, 0.0) * 0.5)]       # omuz, dirsek
	var spread := 0.0 if _model != null else 0.05      # modelin kolları zaten açık durur
	var inward := 0.0
	var nod := 0.0
	match mode:
		"vendor":
			# Ara sıra elini kaldırıp müşteri çağırır
			var call_out := clampf(sin(_time * 0.7) * 4.0 - 2.6, 0.0, 1.0)
			arms = [Vector2(-0.35, -0.9), Vector2(lerpf(-0.35, -2.4 + sin(_time * 9.0) * 0.2, call_out), lerpf(-0.9, -0.4, call_out))]
		"sweep":
			var push := sin(_time * 2.4) * 0.22
			arms = [Vector2(-0.7 + push, -0.5), Vector2(-0.5 + push, -0.35)]
			chest.y = sin(_time * 2.4) * 0.28
		"guard":
			arms = [Vector2(leg * 0.45, -0.12), Vector2(-leg * 0.45, -0.12)]
		"sit", "read":
			hips = [-1.5, -1.5]
			knees = [1.45, 1.45]
			arms = [Vector2(-0.42, -0.75), Vector2(-0.42, -0.75)]
			inward = 0.12
			if mode == "read":
				# Ara sıra sayfa çevirir
				var turn := clampf(sin(_time * 0.45) * 8.0 - 7.0, 0.0, 1.0)
				var fold := -0.9 if _model != null else -1.25
				arms = [Vector2(-0.5, fold), Vector2(-0.5 - turn * 0.2, fold - turn * 0.25)]
				inward = 0.4
				nod = 0.36
		"lie":
			arms = [Vector2.ZERO, Vector2.ZERO]
			inward = 0.2 if _model != null else 0.09
			step["feet"] = [0.8, 0.8]
		"window":
			arms[0] = Vector2(-0.3, -0.5)
		"plead":
			# İki elini öne açar, konuşurken elleri oynar
			var ask := sin(_time * 3.1) * 0.09
			arms = [Vector2(-0.72 + ask, -1.15 - ask), Vector2(-0.72 - ask, -1.15 + ask)]
			inward = 0.1
			nod = 0.06 + sin(_time * 2.2) * 0.05
		"taken":
			# Elleri arkasında, başı önde
			arms = [Vector2(0.42, -0.62), Vector2(0.42, -0.62)]
			inward = 0.3
			nod = 0.42
		"nervous":
			# Ellerini ovuşturur, ağırlığını bir ayağından ötekine verir
			var rub := sin(_time * 6.0) * 0.06
			arms = [Vector2(-0.45 + rub, -1.2), Vector2(-0.45 - rub, -1.25)]
			inward = 0.3
			chest.z += sin(_time * 1.9) * 0.03
			nod = 0.14
		"wave":
			arms = [Vector2(-0.1, -0.2), Vector2(-2.7, -0.35 + sin(_time * 7.0) * 0.3)]
		"salute":
			arms = [Vector2(0.0, -0.05), Vector2(-1.35, -2.1)]
		"hold":
			# İki eliyle göğsünün önünde bir kâğıt tutar
			arms = [Vector2(-0.55, -1.05), Vector2(-0.55, -1.05)]
			inward = 0.34
			nod = 0.4
		"warm":
			# Ellerini ateşe uzatır, ara sıra ovuşturur
			var rub := clampf(sin(_time * 0.6) * 5.0 - 3.0, 0.0, 1.0)
			arms = [Vector2(-0.62 - rub * 0.1 + sin(_time * 11.0) * 0.05 * rub, -0.78 - rub * 0.3), Vector2(-0.58 - rub * 0.1 - sin(_time * 11.0) * 0.05 * rub, -0.82 - rub * 0.3)]
			inward = 0.1 + rub * 0.16
			nod = 0.16
	if _hold != Vector2.ZERO and mode != "taken":
		arms[1] = _hold + Vector2(-leg * 0.12, 0.0)       # yük kolu ağırlaştırır
	_next_glance -= delta
	if _next_glance <= 0.0:
		_next_glance = randf_range(0.7, 2.2) if mode == "nervous" else randf_range(2.0, 6.0)
		_glance = randf_range(-0.7, 0.7)
	var aim := _glance * (1.0 - _swing) * float(GLANCES.get(mode, 1.0))
	if mode == "guard" and watched != null and is_inside_tree():
		var at := to_local(watched.global_position)
		if at.length() < 11.0 and at.z > -0.3:
			aim = clampf(atan2(at.x, at.z), -1.2, 1.2)
	_yaw = lerp_angle(_yaw, aim, 1.0 - exp(-4.0 * delta))
	_bones.set_bone_pose_position(DKFigureMesh.HIPS, _hip + Vector3(float(step["side"]), float(step["rise"]) + sway * 0.002, 0))
	_turn(DKFigureMesh.HIPS, Vector3(0.0, step["twist"], step["lean"]))
	_turn(DKFigureMesh.CHEST, chest)
	_turn(DKFigureMesh.HEAD, Vector3(nod - chest.x, _yaw - chest.y - float(step["twist"]), 0.0))
	for side in 2:
		var out := (spread if side == 1 else -spread) - (inward if side == 1 else -inward)
		_turn(DKFigureMesh.ARM_L + side * 2, Vector3(arms[side].x, 0, out))
		_turn(DKFigureMesh.FORE_L + side * 2, Vector3(arms[side].y, 0, 0))
		_turn(DKFigureMesh.LEG_L + side * 2, Vector3(hips[side], -float(step["twist"]), -float(step["lean"])))
		_turn(DKFigureMesh.SHIN_L + side * 2, Vector3(knees[side], 0, 0))
		if _model != null:
			_turn(FOOT + side, Vector3(step["feet"][side], 0, 0))


## Bir ayağın yerde kaldığı sürede gövdenin aldığı yol (m).
func _pace(at: float) -> float:
	return (0.3 + 0.26 * at) * scale.x


## Yürüyüş: ayak yere bastığı sürece yere göre durur, sonra kalkıp öne gelir. Diz ve kalça açıları ayağın yerinden bulunur,
## bu yüzden adım kaymaz. _swing 0 iken herkes dik durur.
func _walk_pose() -> Dictionary:
	var out := {"hips": [0.0, 0.0], "knees": [0.0, 0.0], "feet": [0.0, 0.0], "rise": 0.0, "side": 0.0, "twist": 0.0, "lean": 0.0, "reach": 0.0}
	if _swing <= 0.0:
		return out
	var turn := TAU * _stride
	var rise := (-0.026 - 0.016 * cos(turn * 2.0)) * _swing
	var ankle := _ankle.y
	var length := _pace(speed) / scale.x
	for side in 2:
		var phase := fposmod(_stride + side * 0.5, 1.0)
		var forward: float
		var pitch: float           # artı: burun aşağı
		var lift := 0.0
		if phase < STANCE:
			var t := phase / STANCE
			forward = length * (0.5 - t)
			pitch = lerpf(-0.24, 0.0, minf(t / 0.16, 1.0)) + 0.62 * smoothstep(0.6, 1.0, t)
		else:
			var t := (phase - STANCE) / (1.0 - STANCE)
			forward = length * (-0.5 + smoothstep(0.0, 1.0, t))
			pitch = lerpf(0.62, -0.24, smoothstep(0.0, 0.8, t))
			lift = 0.05 * sin(PI * t)
		pitch *= _swing
		lift = lift * _swing + maxf(sin(pitch) * TOE, -sin(pitch) * HEEL)
		var angles := _bend(forward * _swing, _hip.y + rise - ankle - lift, _hip.y - _knee, _knee - ankle)
		out["hips"][side] = angles.x
		out["knees"][side] = angles.y
		out["feet"][side] = pitch - angles.x - angles.y
	out["rise"] = rise
	out["side"] = -sin(turn) * 0.014 * _swing
	out["lean"] = sin(turn) * 0.022 * _swing
	var reach := cos(turn + 0.3) * _swing
	out["twist"] = -reach * 0.07
	out["reach"] = reach * clampf(speed * 0.55, 0.3, 0.8)
	return out


## İki kemikli bacak: bileğin yerinden kalça ve diz açısı.
func _bend(forward: float, down: float, thigh: float, shin: float) -> Vector2:
	var far := clampf(Vector2(forward, down).length(), 0.3, (thigh + shin) * 0.9995)
	var knee := PI - acos(clampf((thigh * thigh + shin * shin - far * far) / (2.0 * thigh * shin), -1.0, 1.0))
	var tilt := acos(clampf((thigh * thigh + far * far - shin * shin) / (2.0 * thigh * far), -1.0, 1.0))
	return Vector2(-atan2(forward, down) - tilt, knee)


func _turn(bone: int, angles: Vector3) -> void:
	_bones.set_bone_pose_rotation(bone, Quaternion.from_euler(angles))


func _build(layers: int) -> void:
	scale = Vector3.ONE * float(look.get("scale", 1.0))
	if look.has("model"):
		_model = DKFigureModel.named(look["model"])
		scale = Vector3.ONE * _model.height * float(look.get("size", 1.0))
		_hip = _model.joints[0]
		_knee = _model.joints[DKFigureMesh.SHIN_L].y
		_ankle = _model.joints[FOOT]
	if mode == "lie":
		# Yatan yolcunun şapkası başında olmaz
		look["hat"] = "bob" if look.get("woman", false) else ""
		look["blanket"] = [Color(0.6, 0.34, 0.3), Color(0.42, 0.5, 0.6), Color(0.6, 0.56, 0.42)][randi() % 3]
	elif mode == "read":
		look["book"] = [Color(0.6, 0.24, 0.2), Color(0.3, 0.44, 0.54), Color(0.46, 0.5, 0.32)][randi() % 3]
	if not mode in ["sit", "read", "lie", "warm"]:
		if look.has("bag"):
			_hold = Vector2(-0.02, -0.04)
		elif look.get("board", false) and _model == null:
			_hold = Vector2(-0.25, -1.2)
	_build_bones()
	add_child(_bones)
	_layers = layers
	if _model != null:
		_wear()
	else:
		_task = WorkerThreadPool.add_task(_weave)
	_seen.aabb = AABB(Vector3(-0.6, 0, -0.6), Vector3(1.2, 1.9, 1.3))
	add_child(_seen)
	_animate(0.0)


## İş parçacığında çalışır: gar kurulurken onlarca insan kareyi bekletmesin.
func _weave() -> void:
	for lod in DKFigureMesh.RANGES.size():
		_woven.append(DKFigureMesh.build(look, mode, lod))


## Örülen ağları takar; aynı karede en çok birkaç insan.
func _dress() -> void:
	if not WorkerThreadPool.is_task_completed(_task):
		return
	if _dress_frame != Engine.get_process_frames():
		_dress_frame = Engine.get_process_frames()
		_dressed = 0
	if _dressed >= PER_FRAME:
		return
	_dressed += 1
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	for lod in DKFigureMesh.RANGES.size():
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _woven[lod])
		_add_level(lod, mesh, DKFigureMesh.material(), _skin)
	_woven.clear()


func _add_level(lod: int, mesh: Mesh, material: Material, skin: Skin) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = look.get("metal", material)      # heykel: insan ağı, tunç malzeme
	instance.layers = _layers
	instance.skin = skin
	instance.skeleton = NodePath("..")
	instance.custom_aabb = AABB(Vector3(-0.6, 0, -0.6), Vector3(1.2, 1.9, 1.3))
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if lod == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# İki düzey sınırın iki yanında birlikte çizilir, gölgelendirici aralarında geçiş yapar
	var span := DKFigureMesh.RANGES[lod]
	instance.visibility_range_begin = maxf(span.x - 1.6, 0.0)
	instance.visibility_range_end = span.y + 1.6
	_bones.add_child(instance)
	return instance


## Hazır modeli giydirir: ağlar bütün kopyalarda ortaktır, örülecek bir şey yoktur.
func _wear() -> void:
	var dye: Color = look.get("dye", Color.WHITE)
	var hat_dye: Color = look.get("hat_dye", Color.WHITE)
	for lod in DKFigureMesh.RANGES.size():
		var instance := _add_level(lod, _model.levels[lod], DKFigureModel.material(look["model"]), _model.skin)
		instance.set_instance_shader_parameter("span", DKFigureMesh.RANGES[lod])
		instance.set_instance_shader_parameter("dye", Vector3(dye.r, dye.g, dye.b))
		instance.set_instance_shader_parameter("hat_dye", Vector3(hat_dye.r, hat_dye.g, hat_dye.b))
		instance.set_instance_shader_parameter("bag", _hold != Vector2.ZERO)
	if look.get("rifle", false):
		_sling_rifle()
	if look.get("broom", false):
		_hand_broom()
	if str(look.get("tool", "")) != "" and not mode in ["read", "lie", "sit"]:
		_carry(look["tool"])
	if mode in ["read", "lie"]:
		_add_props()
	if not mode in ["sit", "read", "lie"] and _layers == 1:
		var shade := MeshInstance3D.new()
		shade.mesh = _contact_quad()
		shade.material_override = DKStationKit.contact_material()
		shade.position.y = 0.018
		shade.visibility_range_end = 30.0
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shade)


static func _contact_quad() -> PlaneMesh:
	if _quad == null:
		_quad = PlaneMesh.new()
		_quad.size = Vector2(0.95, 0.85)
	return _quad


## Askerin omzunda asılı tüfek.
func _sling_rifle() -> void:
	var back := BoneAttachment3D.new()
	back.bone_idx = DKFigureMesh.CHEST
	_bones.add_child(back)
	var rifle := Node3D.new()
	rifle.position = Vector3(-0.1, 0.24, -0.2)
	rifle.rotation = Vector3(0, 0, -0.32)
	back.add_child(rifle)
	var box := DKGreybox.new(rifle, _layers)
	box.box("rifle", DKGreybox.paint(Color(0.34, 0.22, 0.13)), Vector3(0, -0.12, 0), Vector3(0.045, 0.62, 0.05), false)
	box.box("rifle", DKGreybox.paint(Color(0.34, 0.22, 0.13)), Vector3(0, -0.5, 0), Vector3(0.05, 0.24, 0.1), false)
	box.box("rifle", DKGreybox.paint(Color(0.13, 0.13, 0.15)), Vector3(0, 0.36, 0.005), Vector3(0.022, 0.5, 0.022), false)
	box.finish()


## Süpürücünün elindeki çalı süpürgesi.
func _hand_broom() -> void:
	var hand := BoneAttachment3D.new()
	hand.bone_idx = DKFigureMesh.FORE_R
	_bones.add_child(hand)
	var broom := Node3D.new()
	broom.position = Vector3(0.02, -0.26, 0.04)
	broom.rotation = Vector3(0.05, 0, 0.1)
	hand.add_child(broom)
	var box := DKGreybox.new(broom, _layers)
	box.box("broom", DKGreybox.paint(Color(0.5, 0.36, 0.22)), Vector3(0, -0.05, 0), Vector3(0.028, 1.2, 0.028), false)
	box.box("broom", DKGreybox.paint(Color(0.56, 0.42, 0.22)), Vector3(0, -0.72, 0), Vector3(0.22, 0.22, 0.08), false)
	box.finish()


func _carry(tool: String) -> void:
	var on_back := tool in ["pickaxe", "axe", "shovel", "rod"]
	var bone := BoneAttachment3D.new()
	bone.bone_idx = DKFigureMesh.CHEST if on_back else DKFigureMesh.FORE_L
	_bones.add_child(bone)
	var held := Node3D.new()
	held.position = Vector3(0.05, 0.16, -0.2) if on_back else Vector3(-0.02, -0.27, 0.03)
	held.rotation.z = 0.42 if on_back else 0.0
	bone.add_child(held)
	var box := DKGreybox.new(held, _layers)
	var wood := DKGreybox.paint(Color(0.45, 0.32, 0.19))
	var iron := DKGreybox.paint(Color(0.27, 0.28, 0.3))
	match tool:
		"pickaxe":
			box.box("tool", wood, Vector3.ZERO, Vector3(0.035, 0.95, 0.035), false)
			for side in [-1, 1]:
				box.box("tool", iron, Vector3(side * 0.14, 0.42, 0), Vector3(0.3, 0.045, 0.04), false, Vector3(0, 0, -side * 0.28))
		"axe":
			box.box("tool", wood, Vector3.ZERO, Vector3(0.035, 0.85, 0.035), false)
			box.box("tool", iron, Vector3(0.08, 0.36, 0), Vector3(0.17, 0.14, 0.03), false)
		"shovel":
			box.box("tool", wood, Vector3(0, -0.08, 0), Vector3(0.032, 1.0, 0.032), false)
			box.box("tool", iron, Vector3(0, 0.52, 0), Vector3(0.22, 0.28, 0.025), false)
		"rod":
			box.box("tool", wood, Vector3(0, 0.25, 0), Vector3(0.022, 1.5, 0.022), false)
			box.box("tool", iron, Vector3(0.04, -0.3, 0), Vector3(0.07, 0.07, 0.04), false)
		"cane":
			box.box("tool", wood, Vector3(0, -0.36, 0.02), Vector3(0.026, 0.76, 0.026), false)
			box.box("tool", wood, Vector3(0, 0.02, 0.05), Vector3(0.03, 0.03, 0.13), false)
		"books":
			for i in 3:
				box.box("tool", DKGreybox.paint([Color(0.5, 0.2, 0.17), Color(0.24, 0.34, 0.42), Color(0.62, 0.52, 0.3)][i]), Vector3(-0.03 + 0.035 * i, -0.06, 0.02), Vector3(0.03, 0.22, 0.16), false)
		"basket":
			box.box("tool", DKGreybox.paint(Color(0.55, 0.42, 0.25)), Vector3(0, -0.28, 0.02), Vector3(0.2, 0.16, 0.32), false)
			for side in [-1, 1]:
				box.box("tool", wood, Vector3(0, -0.1, 0.02 + side * 0.1), Vector3(0.02, 0.24, 0.02), false, Vector3(side * 0.45, 0, 0))
			for i in 3:
				box.box("tool", DKGreybox.paint([Color(0.72, 0.5, 0.26), Color(0.5, 0.56, 0.6), Color(0.6, 0.24, 0.18)][i]), Vector3(0, -0.19, -0.08 + i * 0.1), Vector3(0.14, 0.08, 0.08), false, Vector3(0, 0.3 * i, 0))
		"lamp":
			box.box("tool", iron, Vector3(0, -0.06, 0.02), Vector3(0.015, 0.1, 0.015), false)
			box.box("tool", DKGreybox.paint(Color(0.6, 0.46, 0.2)), Vector3(0, -0.24, 0.02), Vector3(0.09, 0.05, 0.09), false)
			box.box("tool", DKGreybox.paint(Color(0.6, 0.46, 0.2)), Vector3(0, -0.12, 0.02), Vector3(0.08, 0.04, 0.08), false)
			box.box("flame", DKGreybox.glow(Color(1.0, 0.74, 0.36)), Vector3(0, -0.18, 0.02), Vector3(0.055, 0.08, 0.055), false)
	box.finish()


## Kitap ve battaniye: modelin parçası değildir, DKFigureMesh örer.
func _add_props() -> void:
	for lod in DKFigureMesh.RANGES.size() - 1:
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, DKFigureMesh.build_props(look, mode, lod))
		_add_level(lod, mesh, DKFigureMesh.material(), _model.skin)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)


func _build_bones() -> void:
	var rests := {
		"hips": [-1, Vector3(0, HIP, 0)], "chest": [0, Vector3(0, DKFigureMesh.WAIST, 0)], "head": [1, Vector3(0, DKFigureMesh.NECK, 0)],
	}
	for side in [-1, 1]:
		var arm: float = side * DKFigureMesh.ARM_X
		rests["arm%d" % side] = [1, Vector3(arm, DKFigureMesh.SHOULDER, 0)]
		rests["fore%d" % side] = [rests.size() - 1, Vector3(arm, DKFigureMesh.ELBOW, 0)]
	for side in [-1, 1]:
		var leg: float = side * DKFigureMesh.LEG_X
		rests["leg%d" % side] = [0, Vector3(leg, HIP, 0)]
		rests["shin%d" % side] = [rests.size() - 1, Vector3(leg, DKFigureMesh.KNEE, 0)]
	if _model != null:
		for side in 2:
			rests["foot%d" % side] = [DKFigureMesh.SHIN_L + side * 2, Vector3.ZERO]
		var names := rests.keys()
		for i in names.size():
			rests[names[i]][1] = _model.joints[i]
	var places: Array = rests.values()
	for bone in rests:
		var index := _bones.add_bone(bone)
		var parent: int = rests[bone][0]
		_bones.set_bone_parent(index, parent)
		var at: Vector3 = rests[bone][1] - (places[parent][1] if parent >= 0 else Vector3.ZERO)
		_bones.set_bone_rest(index, Transform3D(Basis.IDENTITY, at))
	_bones.reset_bone_poses()
	if _skin == null and _model == null:
		_skin = _bones.create_skin_from_rest_transforms()
