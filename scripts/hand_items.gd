class_name DKHandItems
extends Node3D
## Oyuncunun elindekiler: sağ elde kupa, sol elde sigara, yakarken çakmak. Kameranın altında durur.
## Sol tık yudum, sağ tık nefes. Eşyaların yerini DKComforts yönetir.

signal sipped(drink: String)
signal notice(text: String)

const LAYERS := 3              ## kabinde iç, peronda dış ışık alsın
const RIGHT_REST := Vector3(0.2, -0.17, -0.36)
const RIGHT_MOUTH := Vector3(0.03, -0.1, -0.2)
const LEFT_REST := Vector3(-0.21, -0.15, -0.34)
const LEFT_MOUTH := Vector3(-0.015, -0.085, -0.19)
const LIGHTER_SPOT := Vector3(0.06, -0.12, -0.27)
const MUG_RADIUS := 0.041
const MUG_HEIGHT := 0.095
const HANDLE_OUT := 0.031      ## kulpun gövdeden açıklığı
const PAPER_LENGTH := 0.06
const BURN_SECONDS := 150.0
const DRAG_BURN := 0.07
const LIQUIDS := {"çay": Color(0.42, 0.16, 0.05), "kahve": Color(0.13, 0.07, 0.045)}

var drink := ""                ## "", "çay" ya da "kahve"
var fill := 0.0
var sips_per_mug := 6
var has_mug := false
var right_taken := false       ## sağ elde tabanca var, kupa alınamaz
var has_cigarette := false
var lit := false
var paper := 1.0               ## kalan tütün: 1 yeni, 0 izmarit
var busy := false              ## yudum, nefes ya da yakma sürüyor

var _right := Node3D.new()
var _left := Node3D.new()
var _mug: Node3D
var _paper: MeshInstance3D
var _ember: MeshInstance3D
var _smoke: CPUParticles3D
var _exhale: CPUParticles3D
var _lighter: Node3D
var _voice := AudioStreamPlayer.new()
var _slurp := DKPlaceholderSounds.sip()
var _inhale := DKPlaceholderSounds.ember()
var _strike := DKPlaceholderSounds.lighter()


func setup(mug: Node3D) -> void:
	_voice.volume_db = -12.0
	add_child(_voice)
	_right.position = RIGHT_REST
	_left.position = LEFT_REST
	add_child(_right)
	add_child(_left)
	_build_hand(_right, 1.0)
	_build_hand(_left, -1.0)
	_mug = mug
	_right.add_child(mug)
	mug.position = Vector3(-0.012, -0.02, -0.02)
	mug.rotation.y = PI - 0.14         # yazı oyuncuya bakar
	_build_cigarette()
	_smoke = _build_smoke(14, 0.0045, 2.4)
	_exhale = _build_smoke(26, 0.008, 1.6)
	_exhale.one_shot = true
	_exhale.emitting = false
	_exhale.position = Vector3(0, -0.07, -0.16)
	_exhale.initial_velocity_min = 0.25
	_exhale.initial_velocity_max = 0.45
	_exhale.explosiveness = 0.6
	_exhale.direction = Vector3(0, 0.0, -1)
	add_child(_exhale)
	_lighter = make_lighter(LAYERS)
	_lighter.position = LIGHTER_SPOT
	_lighter.visible = false
	add_child(_lighter)
	_refresh()


func _process(delta: float) -> void:
	if not has_cigarette or not lit:
		return
	_burn(delta / BURN_SECONDS)


func click(steps: int) -> void:
	if steps > 0:
		sip()
	else:
		drag()


# --- Bardak ---

func take_mug(value: bool) -> void:
	has_mug = value
	_refresh()


func pour(new_drink: String) -> void:
	drink = new_drink
	set_fill(0.0)
	create_tween().tween_method(set_fill, 0.0, 1.0, 1.4)


func set_fill(value: float) -> void:
	fill = value
	set_liquid(_mug, drink, value)


func sip() -> void:
	if not has_mug or busy:
		return
	if fill <= 0.02:
		notice.emit("Kupa boş. Çay kahve köşesinden doldur.")
		return
	busy = true
	var tween := create_tween()
	tween.tween_property(_right, "position", RIGHT_MOUTH, 0.35).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(_right, "rotation:x", 0.75, 0.35)
	tween.tween_callback(func() -> void:
		_play(_slurp)
		set_fill(maxf(fill - 1.0 / sips_per_mug, 0.0) if fill > 1.05 / sips_per_mug else 0.0)
		sipped.emit(drink))
	tween.tween_interval(0.4)
	tween.tween_property(_right, "position", RIGHT_REST, 0.4).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(_right, "rotation:x", 0.0, 0.4)
	tween.tween_callback(func() -> void: busy = false)


# --- Sigara ---

func take_cigarette() -> void:
	has_cigarette = true
	lit = false
	paper = 1.0
	_refresh()


func cigarette_position() -> Vector3:
	return _paper.global_position


func drop_cigarette() -> void:
	has_cigarette = false
	lit = false
	_refresh()


## Çakmağı çakar; elde yanmamış sigara varsa yakar.
func strike() -> void:
	if busy:
		return
	busy = true
	var lights := has_cigarette and not lit and paper > 0.0
	_lighter.visible = true
	_play(_strike)
	var lid: Node3D = _lighter.get_node("Lid")
	var flame: Node3D = _lighter.get_node("Flame")
	var tween := create_tween()
	tween.tween_property(lid, "rotation:z", 2.1, 0.1)
	if lights:
		tween.parallel().tween_property(_left, "position", LEFT_MOUTH, 0.4)
	tween.tween_interval(0.3)
	tween.tween_callback(flame.show)
	tween.tween_interval(0.8)
	tween.tween_callback(func() -> void:
		flame.hide()
		if lights and has_cigarette:
			lit = true
			_refresh())
	tween.tween_interval(0.1)
	tween.tween_property(lid, "rotation:z", 0.0, 0.1)
	tween.parallel().tween_property(_left, "position", LEFT_REST, 0.4)
	tween.tween_callback(func() -> void:
		_lighter.hide()
		busy = false
		if lights:
			_exhale.restart()
			notice.emit("Sağ tık: nefes çek · Q: yere at"))


func drag() -> void:
	if not has_cigarette or busy:
		return
	if not lit:
		notice.emit("Sigara yanmıyor." if paper > 0.0 else "Sigara bitti. Küllüğe bırak ya da Q ile yere at.")
		return
	busy = true
	var tween := create_tween()
	tween.tween_property(_left, "position", LEFT_MOUTH, 0.4).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func() -> void:
		_play(_inhale)
		_ember.scale = Vector3.ONE * 1.5)
	tween.tween_interval(0.8)
	tween.tween_callback(func() -> void:
		_ember.scale = Vector3.ONE
		_burn(DRAG_BURN))
	tween.tween_property(_left, "position", LEFT_REST, 0.4).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func() -> void:
		_exhale.restart()
		busy = false)


func _burn(amount: float) -> void:
	paper = maxf(paper - amount, 0.0)
	if paper <= 0.0 and lit:
		lit = false
		notice.emit("Sigara bitti. Küllüğe bırak ya da Q ile yere at.")
	_refresh()


func _refresh() -> void:
	_right.visible = has_mug
	_left.visible = has_cigarette
	var length := maxf(PAPER_LENGTH * paper, 0.004)
	_paper.scale.z = length / PAPER_LENGTH
	_paper.position.z = -length * 0.5
	_ember.position.z = -length
	_ember.visible = lit
	_smoke.position = _ember.position
	_smoke.emitting = lit and has_cigarette


func _play(sound: AudioStream) -> void:
	_voice.stream = sound
	_voice.play()


# --- Modeller ---

func _build_hand(root: Node3D, side: float) -> void:
	var box := DKGreybox.new(root, LAYERS)
	var skin := DKGreybox.paint(Color(0.66, 0.48, 0.38), 0.03, 0.01)
	var sleeve := DKGreybox.paint(Color(0.13, 0.16, 0.22), 0.06, 0.01)
	if side > 0.0:
		# Kulptan tutan sağ el: üç parmak halkadan geçip kulbu avuca sarar, küçük parmak altta, başparmak üstte
		var part := func(at: Vector3, size: Vector3, turn := Vector3.ZERO) -> void:
			box.add_mesh("hand", skin, DKItemModels.soft(size, 0.0085, 0.0, 5), Transform3D(Basis.from_euler(turn), at))
		part.call(Vector3(0.081, -0.021, 0.016), Vector3(0.032, 0.076, 0.066), Vector3(0, 0.12, 0))
		for i in 4:
			var y := -0.001 - i * 0.0185
			var short := 0.007 if i == 3 else 0.0
			part.call(Vector3(0.082, y, -0.022 + short), Vector3(0.021, 0.018, 0.044), Vector3(0, 0.2, 0))
			part.call(Vector3(0.0625, y, -0.0425 + short), Vector3(0.05 - short, 0.017, 0.019), Vector3(0, -0.1, 0))
			part.call(Vector3(0.0425 + short, y, -0.027 + short), Vector3(0.0155, 0.0165, 0.036))
		part.call(Vector3(0.068, 0.0235, 0.004), Vector3(0.022, 0.021, 0.046), Vector3(0.1, 0.5, 0))
		part.call(Vector3(0.0515, 0.022, -0.021), Vector3(0.018, 0.017, 0.034), Vector3(-0.12, 0.25, 0))
		part.call(Vector3(0.09, -0.052, 0.058), Vector3(0.044, 0.05, 0.06), Vector3(0.6, 0.2, 0))
		box.box("sleeve", sleeve, Vector3(0.107, -0.105, 0.125), Vector3(0.07, 0.07, 0.17), false, Vector3(0.65, 0.3, 0))
	else:
		box.box("hand", skin, Vector3(-0.012, -0.045, 0.03), Vector3(0.07, 0.035, 0.06), false)
		for i in 2:
			box.box("hand", skin, Vector3(0.008 - i * 0.022, -0.018, 0.004), Vector3(0.014, 0.05, 0.016), false, Vector3(-0.2, 0, 0))
		box.box("hand", skin, Vector3(0.026, -0.036, 0.01), Vector3(0.014, 0.016, 0.045), false, Vector3(0, -0.3, 0))
		box.box("sleeve", sleeve, Vector3(-0.04, -0.09, 0.13), Vector3(0.07, 0.07, 0.18), false, Vector3(0.5, -0.3, 0))
	box.finish()


func _build_cigarette() -> void:
	var stick := Node3D.new()
	stick.position = Vector3(-0.003, 0.004, 0.0)
	stick.rotation = Vector3(0.35, 0.3, 0)
	_left.add_child(stick)
	_tube(stick, 0.024, 0.0046, Color(0.86, 0.62, 0.16)).position.z = 0.012
	_paper = _tube(stick, PAPER_LENGTH, 0.0044, Color(0.86, 0.85, 0.8))
	_ember = _tube(stick, 0.005, 0.0047, Color(1.0, 0.36, 0.08))
	(_ember.material_override as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func _tube(root: Node3D, length: float, radius: float, color: Color) -> MeshInstance3D:
	var instance := cylinder(radius, radius, length, StandardMaterial3D.new(), LAYERS, 8)
	(instance.material_override as StandardMaterial3D).albedo_color = color
	# Silindirin ekseni Z olsun ki boyu scale.z ile kısalsın
	var holder := MeshInstance3D.new()
	var tool := SurfaceTool.new()
	tool.append_from(instance.mesh, 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
	holder.mesh = tool.commit()
	holder.material_override = instance.material_override
	holder.layers = LAYERS
	instance.free()
	root.add_child(holder)
	return holder


func _build_smoke(amount: int, cube: float, lifetime: float) -> CPUParticles3D:
	var smoke := make_smoke(amount, cube, lifetime)
	if _smoke == null:
		_ember.get_parent().add_child(smoke)
	return smoke


static func make_smoke(amount: int, cube: float, lifetime: float) -> CPUParticles3D:
	var smoke := CPUParticles3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * cube
	smoke.mesh = mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	smoke.material_override = material
	smoke.amount = amount
	smoke.lifetime = lifetime
	smoke.local_coords = false
	smoke.direction = Vector3.UP
	smoke.spread = 14.0
	smoke.gravity = Vector3(0, 0.05, 0)
	smoke.initial_velocity_min = 0.05
	smoke.initial_velocity_max = 0.1
	smoke.scale_amount_min = 0.7
	smoke.scale_amount_max = 1.5
	var fade := Gradient.new()
	fade.set_color(0, Color(0.72, 0.72, 0.74, 0.4))
	fade.set_color(1, Color(0.72, 0.72, 0.74, 0.0))
	smoke.color_ramp = fade
	return smoke


static func cylinder(top: float, bottom: float, height: float, material: Material, layers: int, sides := 12) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.layers = layers
	return instance


## Üstünde propaganda baskısı olan emaye kupa. Tabanı kökün altında MUG_HEIGHT / 2 kadar aşağıdadır.
static func make_mug(print_texture: Texture2D, layers: int) -> Node3D:
	var mug := Node3D.new()
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = print_texture
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	paint.uv1_scale = Vector3(1, 2, 1)     # silindirin yanı dokunun üst yarısını kullanır
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var side := cylinder(MUG_RADIUS, MUG_RADIUS * 0.94, MUG_HEIGHT, paint, layers, 32)
	(side.mesh as CylinderMesh).cap_top = false
	(side.mesh as CylinderMesh).cap_bottom = false
	mug.add_child(side)
	var navy := DKGreybox.paint(Color(0.1, 0.14, 0.24), 0.03, 0.01)
	var rim := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = MUG_RADIUS - 0.002
	ring.outer_radius = MUG_RADIUS + 0.002
	ring.rings = 32
	ring.ring_segments = 4
	rim.mesh = ring
	rim.material_override = navy
	rim.layers = layers
	rim.position.y = MUG_HEIGHT * 0.5
	mug.add_child(rim)
	var inner := cylinder(MUG_RADIUS * 0.93, MUG_RADIUS * 0.9, 0.004, DKGreybox.paint(Color(0.72, 0.7, 0.64), 0.03, 0.01), layers, 32)
	inner.position.y = -MUG_HEIGHT * 0.5 + 0.003
	mug.add_child(inner)
	# Kulp: gövdeye iki ucundan kaynaklı kıvrık çubuk. Yazının solundadır; oyuncuya dönünce sağ ele gelir
	var handle := DKGreybox.new(mug, layers)
	const PARTS := 9
	for i in PARTS:
		var from := _handle_point(float(i) / PARTS)
		var to := _handle_point(float(i + 1) / PARTS)
		var piece := CylinderMesh.new()
		piece.top_radius = 0.0045
		piece.bottom_radius = 0.0045
		piece.height = from.distance_to(to) + 0.004
		piece.radial_segments = 10
		piece.rings = 1
		handle.add_mesh("handle", navy, piece, Transform3D(Basis(Vector3.BACK, (to - from).angle_to(Vector3.UP) * signf(-(to - from).x if (to - from).x != 0.0 else 1.0)), (from + to) * 0.5))
	handle.finish()
	var liquid := cylinder(MUG_RADIUS * 0.95, MUG_RADIUS * 0.95, 0.002, StandardMaterial3D.new(), layers, 32)
	liquid.name = "Liquid"
	liquid.visible = false
	mug.add_child(liquid)
	return mug


## Kulpun üstündeki nokta: t 0 üst kaynak, 1 alt kaynak.
static func _handle_point(t: float) -> Vector3:
	var angle := PI * t
	return Vector3(-MUG_RADIUS + 0.002 - sin(angle) * HANDLE_OUT, cos(angle) * 0.031, 0)


static func set_liquid(mug: Node3D, drink_name: String, amount: float) -> void:
	var liquid: MeshInstance3D = mug.get_node("Liquid")
	liquid.visible = amount > 0.02 and LIQUIDS.has(drink_name)
	liquid.position.y = MUG_HEIGHT * lerpf(-0.42, 0.38, amount)
	if liquid.visible:
		(liquid.material_override as StandardMaterial3D).albedo_color = LIQUIDS[drink_name]


## Kapağı menteşeli benzinli çakmak. Kapak "Lid", alev "Flame" düğümüdür.
static func make_lighter(layers: int) -> Node3D:
	var root := Node3D.new()
	var steel := DKGreybox.paint(Color(0.56, 0.55, 0.52), 0.05, 0.004)
	var brass := DKGreybox.paint(Color(0.62, 0.48, 0.2), 0.03, 0.004)
	var dark := DKGreybox.paint(Color(0.12, 0.11, 0.11), 0.03, 0.004)
	var body := DKGreybox.new(root, layers)
	body.box("case", steel, Vector3(0, 0.018, 0), Vector3(0.036, 0.036, 0.012), false)
	body.box("case", brass, Vector3(0, 0.022, 0.0064), Vector3(0.018, 0.012, 0.001), false)
	body.box("case", dark, Vector3(0, 0.043, 0), Vector3(0.02, 0.014, 0.008), false)
	body.box("case", brass, Vector3(0.012, 0.045, 0), Vector3(0.008, 0.008, 0.006), false)
	body.finish()
	var lid := Node3D.new()
	lid.name = "Lid"
	lid.position = Vector3(-0.018, 0.0365, 0)
	root.add_child(lid)
	var cap := DKGreybox.new(lid, layers)
	cap.box("lid", steel, Vector3(0.018, 0.01, 0), Vector3(0.0364, 0.02, 0.0124), false)
	cap.finish()
	var flame := Node3D.new()
	flame.name = "Flame"
	flame.position = Vector3(0, 0.05, 0)
	flame.visible = false
	root.add_child(flame)
	var outer := cylinder(0.0, 0.006, 0.034, DKGreybox.glow(Color(1.0, 0.62, 0.16)), layers, 6)
	outer.position.y = 0.017
	flame.add_child(outer)
	var core := cylinder(0.0, 0.0066, 0.012, DKGreybox.glow(Color(0.4, 0.55, 1.0)), layers, 6)
	core.position.y = 0.005
	flame.add_child(core)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.66, 0.3)
	glow.light_energy = 0.7
	glow.omni_range = 1.2
	flame.add_child(glow)
	return root
