class_name DKFigure
extends Node3D
## Kutulardan insan: yolcu, asker, satıcı, işçi. Yüzü +Z'ye bakar, ayakları y = 0'dadır, boyu 1.75 m.
## Rengi köşe renginden gelir, böylece bir insan en çok 6 çizim çağrısıdır. Faz 1'de gerçek modellerle değişir.
##   var asker := DKFigure.create(DKFigure.role_look("soldier", rng), "guard")

signal arrived                 ## go_to() yolu bitti

const WALK_SPEED := 1.15
const HIP := 0.78
const SHOULDER := 1.36
const SKINS := [Color(0.72, 0.58, 0.47), Color(0.66, 0.52, 0.42), Color(0.76, 0.63, 0.54)]
const COATS := {
	"olive": "#4A5240", "navy": "#334155", "ochre": "#7A6034", "beige": "#8C7B60", "brown": "#5E4637",
	"black": "#232528", "charcoal": "#3A3C40", "burgundy": "#5A2A2E", "rust": "#7A432A", "leather": "#4A3424",
}
const GLANCES := {"read": 0.12, "lie": 0.5, "window": 0.6}   ## bu duruşlarda baş daha az döner
const DARK := Color(0.14, 0.13, 0.14)
const ARMY := Color(0.36, 0.35, 0.27)

static var watched: Node3D     ## muhafızların gözünün takıldığı kişi (oyuncu)
static var _material: StandardMaterial3D

var mode := "idle"             ## idle, guard, sit, read, lie, window, vendor, sweep
var speed := WALK_SPEED

var _route: Array[Vector3] = []
var _patrol: Array[Vector3] = []
var _pause := 0.0
var _time := randf() * 20.0
var _stride := 0.0
var _swing := 0.0
var _glance := 0.0
var _next_glance := randf() * 4.0
var _body: Node3D
var _head: Node3D
var _arms: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _hold := 0.0               ## eşya taşıyan sağ kolun duruşu


static func create(look: Dictionary, figure_mode := "idle", layers := 1) -> DKFigure:
	var figure := DKFigure.new()
	figure.mode = figure_mode
	figure._build(look, layers)
	return figure


## passenger_generator'ın visuals sözlüğünden görünüm. Yüz genişliği fotoğraf kontrolü için korunur.
static func passenger_look(visuals: Dictionary) -> Dictionary:
	var coat := Color("#64696C")
	for key in COATS:
		if str(visuals.get("coat", "")).contains(key):
			coat = Color(COATS[key])
	var hat := str(visuals.get("hat", ""))
	var hat_color := DARK
	if hat.contains("grey"):
		hat_color = Color(0.42, 0.42, 0.44)
	elif hat.contains("blue") or hat.contains("navy"):
		hat_color = Color(0.2, 0.28, 0.42)
	var kind := "cap"
	if hat.contains("scarf") or hat.contains("ushanka"):
		kind = "ushanka"
	elif hat.contains("fedora"):
		kind = "fedora"
	var half: float = {"head_broad": 0.105, "head_gaunt": 0.075, "head_angular": 0.085}.get(str(visuals.get("head_type", "")), 0.092)
	var look := {"coat": coat, "head_half": half, "hat": kind, "hat_color": hat_color}
	if str(visuals.get("accessory", "")).contains("scarf"):
		look["scarf"] = Color(0.42, 0.16, 0.14)
	return look


static func role_look(role: String, rng: RandomNumberGenerator) -> Dictionary:
	var look := {"skin": SKINS[rng.randi() % SKINS.size()], "head_half": rng.randf_range(0.08, 0.1), "scale": rng.randf_range(0.94, 1.03)}
	match role:
		"soldier":
			look.merge({"coat": ARMY, "long": true, "hat": "ushanka", "hat_color": Color(0.42, 0.4, 0.36), "badge": Color(0.7, 0.55, 0.22), "belt": Color(0.24, 0.15, 0.09), "rifle": true, "scale": rng.randf_range(1.0, 1.05)})
		"officer":
			look.merge({"coat": ARMY.darkened(0.12), "long": true, "hat": "peaked", "hat_color": ARMY.darkened(0.2), "badge": Color(0.75, 0.6, 0.25), "belt": Color(0.24, 0.15, 0.09), "board": true, "scale": 1.04})
		"clerk":
			look.merge({"coat": Color(0.24, 0.3, 0.38), "hat": "peaked", "hat_color": Color(0.16, 0.2, 0.27)})
		"railwayman":
			look.merge({"coat": Color(0.15, 0.19, 0.28), "long": true, "hat": "peaked", "hat_color": Color(0.42, 0.13, 0.11), "belt": Color(0.62, 0.48, 0.2)})
		"vendor", "buffet":
			look.merge({"coat": Color(COATS[["brown", "burgundy", "navy"][rng.randi() % 3]]), "long": true, "hat": "shawl", "hat_color": [Color(0.58, 0.32, 0.24), Color(0.6, 0.57, 0.5), Color(0.34, 0.4, 0.5)][rng.randi() % 3], "apron": Color(0.68, 0.67, 0.62), "scale": rng.randf_range(0.88, 0.95)})
		"worker":
			look.merge({"coat": [Color(0.33, 0.3, 0.24), Color(0.27, 0.28, 0.3), Color(0.38, 0.28, 0.2)][rng.randi() % 3], "hat": "helmet" if rng.randf() < 0.5 else "cap", "hat_color": Color(0.68, 0.42, 0.14) if rng.randf() < 0.6 else DARK, "bag": rng.randf() < 0.4})
		"sweeper":
			look.merge({"coat": Color(0.62, 0.36, 0.16), "hat": "ushanka", "hat_color": DARK, "broom": true})
		_:
			var woman := rng.randf() < 0.5
			look.merge({"coat": Color(COATS.values()[rng.randi() % COATS.size()]), "long": woman or rng.randf() < 0.3,
				"hat": "shawl" if woman and rng.randf() < 0.7 else ["ushanka", "cap", "fedora"][rng.randi() % 3],
				"hat_color": [DARK, Color(0.42, 0.42, 0.44), Color(0.45, 0.24, 0.2), Color(0.32, 0.36, 0.42)][rng.randi() % 4],
				"bag": rng.randf() < 0.55})
			if rng.randf() < 0.4:
				look["scarf"] = [Color(0.42, 0.16, 0.14), Color(0.5, 0.46, 0.36)][rng.randi() % 2]
			if role == "child":
				look["scale"] = rng.randf_range(0.62, 0.72)
	return look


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
	_time += delta
	var moving := _step(delta)
	_swing = move_toward(_swing, 1.0 if moving else 0.0, delta * 5.0)
	_animate(delta)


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
	var leg := sin(_stride) * 0.55 * _swing
	if _legs.size() == 2:
		_legs[0].rotation.x = leg
		_legs[1].rotation.x = -leg
	var sway := sin(_time * 1.3)
	_body.position.y = absf(cos(_stride)) * 0.025 * _swing + sway * 0.004
	_body.rotation.z = sway * 0.012 * (1.0 - _swing)
	var left := -leg * 0.9
	var right := leg * 0.9
	match mode:
		"vendor":
			# Ara sıra elini kaldırıp müşteri çağırır
			var call_out := clampf(sin(_time * 0.7) * 4.0 - 2.6, 0.0, 1.0)
			right = lerpf(-0.75, -2.3 + sin(_time * 9.0) * 0.25, call_out)
			left = -0.75
		"sweep":
			right = -0.7 + sin(_time * 2.4) * 0.25
			left = -0.9 + sin(_time * 2.4) * 0.25
			_body.rotation.y = sin(_time * 2.4) * 0.3
		"sit":
			left = -0.6
			right = -0.6
		"read":
			# Ara sıra sayfa çevirir
			left = -1.0
			right = -1.0 - clampf(sin(_time * 0.45) * 8.0 - 7.0, 0.0, 1.0) * 0.35
			_arms[0].rotation.z = 0.3
			_arms[1].rotation.z = -0.3
			_head.rotation.x = 0.38
		"lie":
			_body.position.y = 0.0
			_body.rotation.z = 0.0
		"window":
			left = -0.25
	if _hold != 0.0:
		right = _hold
	_arms[0].rotation.x = left
	_arms[1].rotation.x = right
	_next_glance -= delta
	if _next_glance <= 0.0:
		_next_glance = randf_range(2.0, 6.0)
		_glance = randf_range(-0.7, 0.7)
	var look := _glance * (1.0 - _swing) * float(GLANCES.get(mode, 1.0))
	if mode == "guard" and watched != null and is_inside_tree():
		var at := to_local(watched.global_position)
		if at.length() < 11.0 and at.z > -0.3:
			look = clampf(atan2(at.x, at.z), -1.2, 1.2)
	_head.rotation.y = lerp_angle(_head.rotation.y, look, 1.0 - exp(-4.0 * delta))


func _build(look: Dictionary, layers: int) -> void:
	var coat: Color = look.get("coat", Color("#64696C"))
	var skin: Color = look.get("skin", SKINS[0])
	var trousers: Color = coat.darkened(0.25) if look.get("coat") == ARMY else Color(0.17, 0.16, 0.18)
	var sleeve := coat.darkened(0.13)
	var long: bool = look.get("long", false)
	scale = Vector3.ONE * float(look.get("scale", 1.0))
	_body = Node3D.new()
	add_child(_body)

	var torso := _tool()
	_block(torso, Vector3(0, HIP - 0.06, 0), Vector2(0.4, 0.27), Vector2(0.45, 0.25), 0.68, coat)
	var seated := mode in ["sit", "read"]
	if long and not seated and mode != "lie":
		_block(torso, Vector3(0, 0.34, 0), Vector2(0.48, 0.34), Vector2(0.4, 0.27), HIP - 0.38, coat.darkened(0.06))
	_block(torso, Vector3(0, 1.38, 0.005), Vector2(0.24, 0.23), Vector2(0.17, 0.17), 0.06, look.get("scarf", coat.darkened(0.2)))
	# İlik çizgisi ve düğmeler kabanı düz kutu olmaktan çıkarır
	_block(torso, Vector3(0, HIP, 0.125), Vector2(0.018, 0.02), Vector2(0.018, 0.02), 0.56, coat.darkened(0.35))
	if look.has("belt"):
		_block(torso, Vector3(0, HIP + 0.1, 0), Vector2(0.43, 0.285), Vector2(0.43, 0.285), 0.055, look["belt"])
	if look.has("apron"):
		_block(torso, Vector3(0, 0.45, 0.145), Vector2(0.36, 0.05), Vector2(0.3, 0.02), 0.78, look["apron"])
	if look.get("rifle", false):
		_block(torso, Vector3(0.12, 0.62, -0.17), Vector2(0.05, 0.05), Vector2(0.035, 0.04), 0.5, Color(0.32, 0.2, 0.11))
		_block(torso, Vector3(0.12, 1.12, -0.17), Vector2(0.025, 0.025), Vector2(0.02, 0.02), 0.6, DARK)
	_commit(torso, _body, layers)

	_head = _part(_body, Vector3(0, 1.42, 0))
	var half: float = look.get("head_half", 0.092)
	var head := _tool()
	_block(head, Vector3(0, 0, 0.005), Vector2(half * 1.6, 0.16), Vector2(half * 2, 0.19), 0.09, skin)
	_block(head, Vector3(0, 0.09, 0.0), Vector2(half * 2, 0.19), Vector2(half * 1.85, 0.18), 0.14, skin)
	_block(head, Vector3(0, 0.085, 0.105), Vector2(0.032, 0.03), Vector2(0.02, 0.012), 0.05, skin.darkened(0.12))
	_block(head, Vector3(0, 0.05, 0.088), Vector2(0.05, 0.02), Vector2(0.05, 0.02), 0.012, skin.darkened(0.4))
	for x in [-0.04, 0.04]:
		_block(head, Vector3(x, 0.135, 0.092), Vector2(0.022, 0.01), Vector2(0.022, 0.01), 0.018, DARK)
	_hat(head, "hair" if mode == "lie" else str(look.get("hat", "")), look.get("hat_color", DARK), half, look)
	_commit(head, _head, layers)

	for side in [-1, 1]:
		var arm := _part(_body, Vector3(side * 0.275, SHOULDER, 0))
		var tool := _tool()
		_block(tool, Vector3(0, -0.52, 0.0), Vector2(0.1, 0.12), Vector2(0.12, 0.15), 0.56, sleeve)
		_block(tool, Vector3(0, -0.61, 0.0), Vector2(0.07, 0.08), Vector2(0.085, 0.1), 0.09, DARK if look.get("coat") == ARMY else skin.darkened(0.08))
		if side == 1:
			if look.get("bag", false) and not seated:
				_block(tool, Vector3(0.02, -0.92, 0.02), Vector2(0.14, 0.42), Vector2(0.13, 0.4), 0.29, Color(0.33, 0.21, 0.13))
				_hold = -0.02
			elif look.get("board", false):
				_block(tool, Vector3(-0.05, -0.62, 0.12), Vector2(0.24, 0.02), Vector2(0.24, 0.02), 0.32, Color(0.7, 0.66, 0.54))
				_hold = -0.8
			elif look.get("broom", false):
				_block(tool, Vector3(-0.12, -1.5, 0.1), Vector2(0.03, 0.03), Vector2(0.03, 0.03), 1.4, Color(0.42, 0.3, 0.18))
				_block(tool, Vector3(-0.12, -1.72, 0.1), Vector2(0.3, 0.16), Vector2(0.08, 0.06), 0.3, Color(0.4, 0.29, 0.15))
		_commit(tool, arm, layers)
		_arms.append(arm)

	if mode == "read":
		var book := _tool()
		_block(book, Vector3(0, 1.0, 0.5), Vector2(0.3, 0.03), Vector2(0.3, 0.03), 0.2, Color(0.8, 0.76, 0.66))
		_block(book, Vector3(0, 0.99, 0.525), Vector2(0.33, 0.02), Vector2(0.33, 0.02), 0.22, [Color(0.45, 0.16, 0.14), Color(0.18, 0.28, 0.36), Color(0.3, 0.34, 0.2)][randi() % 3])
		_commit(book, _body, layers)
	if mode == "lie":
		var cover := _tool()
		_block(cover, Vector3(0, 0.0, 0.02), Vector2(0.5, 0.34), Vector2(0.62, 0.36), 1.16, [Color(0.35, 0.18, 0.16), Color(0.24, 0.3, 0.36), Color(0.36, 0.34, 0.24)][randi() % 3])
		_commit(cover, _body, layers)
	if seated:
		var seat := _tool()
		for x in [-0.1, 0.1]:
			_block(seat, Vector3(x, HIP - 0.1, 0.2), Vector2(0.16, 0.5), Vector2(0.16, 0.5), 0.16, trousers)
			_block(seat, Vector3(x, HIP - 0.5, 0.4), Vector2(0.12, 0.14), Vector2(0.14, 0.15), 0.42, trousers)
			_block(seat, Vector3(x, HIP - 0.52, 0.44), Vector2(0.13, 0.27), Vector2(0.12, 0.2), 0.09, DARK)
		_commit(seat, _body, layers)
		return
	for side in [-1, 1]:
		var leg := _part(self, Vector3(side * 0.1, HIP, 0))
		var tool := _tool()
		_block(tool, Vector3(0, -HIP + 0.08, 0), Vector2(0.13, 0.15), Vector2(0.17, 0.2), HIP - 0.08, trousers)
		_block(tool, Vector3(0, -HIP, 0.04), Vector2(0.14, 0.28), Vector2(0.13, 0.2), 0.1, DARK)
		_commit(tool, leg, layers)
		_legs.append(leg)


func _hat(tool: SurfaceTool, kind: String, color: Color, half: float, look: Dictionary) -> void:
	var width := half * 2
	match kind:
		"ushanka":
			_block(tool, Vector3(0, 0.185, 0), Vector2(width + 0.06, 0.25), Vector2(width + 0.03, 0.22), 0.11, color)
			for x in [-half - 0.014, half + 0.014]:
				_block(tool, Vector3(x, 0.05, -0.015), Vector2(0.03, 0.12), Vector2(0.036, 0.18), 0.15, color.darkened(0.12))
		"fedora":
			_block(tool, Vector3(0, 0.205, 0), Vector2(width + 0.12, 0.33), Vector2(width + 0.12, 0.33), 0.018, color)
			_block(tool, Vector3(0, 0.22, 0), Vector2(width + 0.01, 0.2), Vector2(width - 0.03, 0.15), 0.1, color)
		"peaked":
			_block(tool, Vector3(0, 0.19, 0), Vector2(width + 0.01, 0.2), Vector2(width + 0.01, 0.2), 0.04, DARK)
			_block(tool, Vector3(0, 0.23, 0), Vector2(width + 0.02, 0.21), Vector2(width + 0.1, 0.3), 0.06, color)
			_block(tool, Vector3(0, 0.185, 0.12), Vector2(width, 0.08), Vector2(width, 0.07), 0.015, DARK)
		"helmet":
			_block(tool, Vector3(0, 0.185, 0), Vector2(width + 0.05, 0.27), Vector2(width - 0.03, 0.17), 0.12, color)
			_block(tool, Vector3(0, 0.205, 0.125), Vector2(0.05, 0.03), Vector2(0.05, 0.03), 0.05, Color(0.85, 0.82, 0.7))
		"shawl":
			_block(tool, Vector3(0, 0.17, -0.01), Vector2(width + 0.05, 0.23), Vector2(width - 0.02, 0.17), 0.1, color)
			_block(tool, Vector3(0, -0.04, -0.05), Vector2(width + 0.12, 0.2), Vector2(width + 0.05, 0.15), 0.22, color)
			_block(tool, Vector3(0, -0.04, 0.05), Vector2(width + 0.06, 0.13), Vector2(width * 0.9, 0.08), 0.05, color.darkened(0.12))
		"hair":
			_block(tool, Vector3(0, 0.17, -0.01), Vector2(width + 0.03, 0.2), Vector2(width - 0.02, 0.16), 0.08, DARK.lightened(0.12))
			_block(tool, Vector3(0, 0.02, -0.085), Vector2(width + 0.02, 0.05), Vector2(width + 0.03, 0.06), 0.17, DARK.lightened(0.12))
		"cap":
			_block(tool, Vector3(0, 0.2, 0), Vector2(width + 0.02, 0.21), Vector2(width + 0.03, 0.2), 0.065, color)
			_block(tool, Vector3(0, 0.2, 0.12), Vector2(width, 0.07), Vector2(width, 0.06), 0.015, color.darkened(0.2))
	if look.has("badge"):
		_block(tool, Vector3(0, 0.225, 0.124 if kind == "ushanka" else 0.118), Vector2(0.03, 0.02), Vector2(0.03, 0.02), 0.03, look["badge"])


func _part(parent: Node3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = at
	parent.add_child(node)
	return node


static func _tool() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool


## Alttan üste daralabilen kutu. at: alt yüzün ortası.
static func _block(tool: SurfaceTool, at: Vector3, bottom: Vector2, top: Vector2, height: float, color: Color) -> void:
	var c: Array[Vector3] = []
	for level in [[bottom, 0.0], [top, height]]:
		var size: Vector2 = level[0] * 0.5
		for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			c.append(at + Vector3(corner.x * size.x, level[1], corner.y * size.y))
	var middle := at + Vector3(0, height * 0.5, 0)
	tool.set_color(color)
	for face in [[0, 1, 2, 3], [4, 5, 6, 7], [3, 2, 6, 7], [1, 0, 4, 5], [2, 1, 5, 6], [0, 3, 7, 4]]:
		var a := c[face[0]]
		var normal := (c[face[1]] - a).cross(c[face[3]] - a).normalized()
		var outward := normal.dot((a + c[face[2]]) * 0.5 - middle) > 0.0
		tool.set_normal(normal if outward else -normal)
		# Godot'da ön yüz saat yönündedir
		for i in ([0, 2, 1, 0, 3, 2] if outward else [0, 1, 2, 0, 2, 3]):
			tool.add_vertex(c[face[i]])


static func _commit(tool: SurfaceTool, parent: Node3D, layers: int) -> void:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 1.0
		_material.albedo_texture = DKGreybox._grain_texture(0.07)
		_material.uv1_triplanar = true
		_material.uv1_scale = Vector3.ONE * 1.6
		_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var instance := MeshInstance3D.new()
	instance.mesh = tool.commit()
	instance.material_override = _material
	instance.layers = layers
	parent.add_child(instance)
