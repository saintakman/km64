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
const CALM := 22.0             ## bundan uzaktaki insan seyrek oynatılır
const STILL := 60.0            ## bundan uzaktaki yalnızca yürürken oynatılır
const PER_FRAME := 6           ## bir karede ağı takılan insan sayısı

static var watched: Node3D     ## muhafızların gözünün takıldığı kişi (oyuncu)
static var _eye_frame := -1
static var _eye := Vector3.ZERO
static var _skin: Skin
static var _quad: PlaneMesh     ## ayağın altındaki yumuşak gölge
static var _dress_frame := -1
static var _dressed := 0

var mode := "idle"             ## idle, guard, sit, read, lie, window, vendor, sweep
var speed := WALK_SPEED
var look := {}

var _route: Array[Vector3] = []
var _patrol: Array[Vector3] = []
var _pause := 0.0
var _time := randf() * 20.0
var _stride := 0.0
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
		return "nine" if str(visuals.get("head_type", "")) == "head_elder" else ["genc_kadin", "ogretmen", "koylu"][pick % 3]
	return "dede" if str(visuals.get("head_type", "")) == "head_elder" else ["isci", "madenci", "memur", "balikci"][pick % 4]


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
	if not role in ["child", "sweeper"]:
		out["model"] = DKFigureModel.for_role(role, out.get("woman", false), rng)
		out["dye"] = DKFigureModel.DYES[rng.randi() % DKFigureModel.DYES.size()]
		if role in ["soldier", "officer", "railwayman", "clerk"]:
			out["dye"] = {"officer": Color(0.8, 0.82, 0.8), "railwayman": Color(0.6, 0.7, 1.3)}.get(role, Color.WHITE)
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
	if _eye_frame != Engine.get_process_frames():
		_eye_frame = Engine.get_process_frames()
		var camera := get_viewport().get_camera_3d()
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
	_stride += speed * delta * 4.6
	return true


func turn_to(yaw: float, delta: float) -> void:
	rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-9.0 * delta))


## Gezinen insanlar oyuncunun içinden geçmez, bekler.
func _is_blocked(to: Vector3) -> bool:
	if watched == null or not is_inside_tree():
		return false
	var gap := watched.global_position - global_position
	return gap.length() < 0.95 and gap.dot(to) > 0.0


func _animate(delta: float) -> void:
	var leg := sin(_stride) * (0.5 if _model == null else 0.42) * _swing
	var sway := sin(_time * 1.3)
	var chest := Vector3(0.0, 0.0, sway * 0.012 * (1.0 - _swing))
	var rise := absf(cos(_stride)) * 0.022 * _swing
	var hips := [leg, -leg]
	var knees := [maxf(0.0, cos(_stride)) * 0.75 * _swing, maxf(0.0, -cos(_stride)) * 0.75 * _swing]
	var arms := [Vector2(-leg * 0.8, -0.18), Vector2(leg * 0.8, -0.18)]       # omuz, dirsek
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
			arms = [Vector2(-leg * 0.5, -0.12), Vector2(leg * 0.5, -0.12)]
		"sit", "read":
			hips = [-1.5, -1.5]
			knees = [1.45, 1.45]
			arms = [Vector2(-0.42, -0.75), Vector2(-0.42, -0.75)]
			inward = 0.12
			if mode == "read":
				# Ara sıra sayfa çevirir
				var turn := clampf(sin(_time * 0.45) * 8.0 - 7.0, 0.0, 1.0)
				arms = [Vector2(-0.5, -1.25), Vector2(-0.5 - turn * 0.2, -1.25 - turn * 0.25)]
				inward = 0.4
				nod = 0.36
		"lie":
			arms = [Vector2.ZERO, Vector2.ZERO]
			inward = 0.09
		"window":
			arms[0] = Vector2(-0.3, -0.5)
	if _hold != Vector2.ZERO:
		arms[1] = _hold
	_next_glance -= delta
	if _next_glance <= 0.0:
		_next_glance = randf_range(2.0, 6.0)
		_glance = randf_range(-0.7, 0.7)
	var aim := _glance * (1.0 - _swing) * float(GLANCES.get(mode, 1.0))
	if mode == "guard" and watched != null and is_inside_tree():
		var at := to_local(watched.global_position)
		if at.length() < 11.0 and at.z > -0.3:
			aim = clampf(atan2(at.x, at.z), -1.2, 1.2)
	_yaw = lerp_angle(_yaw, aim, 1.0 - exp(-4.0 * delta))
	_bones.set_bone_pose_position(DKFigureMesh.HIPS, _hip + Vector3(0, rise + sway * 0.002, 0))
	_turn(DKFigureMesh.CHEST, chest)
	_turn(DKFigureMesh.HEAD, Vector3(nod, _yaw, 0.0))
	for side in 2:
		var out := (spread if side == 1 else -spread) - (inward if side == 1 else -inward)
		_turn(DKFigureMesh.ARM_L + side * 2, Vector3(arms[side].x, 0, out))
		_turn(DKFigureMesh.FORE_L + side * 2, Vector3(arms[side].y, 0, 0))
		_turn(DKFigureMesh.LEG_L + side * 2, Vector3(hips[side], 0, 0))
		_turn(DKFigureMesh.SHIN_L + side * 2, Vector3(knees[side], 0, 0))


func _turn(bone: int, angles: Vector3) -> void:
	_bones.set_bone_pose_rotation(bone, Quaternion.from_euler(angles))


func _build(layers: int) -> void:
	scale = Vector3.ONE * float(look.get("scale", 1.0))
	if look.has("model") and mode != "lie":
		_model = DKFigureModel.named(look["model"])
		scale = Vector3.ONE * _model.height
		_hip = _model.joints[0]
	if mode == "lie":
		# Yatan yolcunun şapkası başında olmaz
		look["hat"] = "bob" if look.get("woman", false) else ""
		look["blanket"] = [Color(0.6, 0.34, 0.3), Color(0.42, 0.5, 0.6), Color(0.6, 0.56, 0.42)][randi() % 3]
	elif mode == "read":
		look["book"] = [Color(0.6, 0.24, 0.2), Color(0.3, 0.44, 0.54), Color(0.46, 0.5, 0.32)][randi() % 3]
	if not mode in ["sit", "read", "lie"]:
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
	instance.material_override = material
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
	for lod in DKFigureMesh.RANGES.size():
		var instance := _add_level(lod, _model.levels[lod], DKFigureModel.material(look["model"]), _model.skin)
		instance.set_instance_shader_parameter("span", DKFigureMesh.RANGES[lod])
		instance.set_instance_shader_parameter("dye", Vector3(dye.r, dye.g, dye.b))
		instance.set_instance_shader_parameter("bag", _hold != Vector2.ZERO)
	if look.get("rifle", false):
		_sling_rifle()
	if not mode in ["sit", "read"] and _layers == 1:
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
