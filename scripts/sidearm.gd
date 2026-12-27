class_name DKSidearm
extends Node3D
## Kabin konsolunun çekmecesi ve içindeki dolu tabanca. Tabanca sağ elde tutulur, sol tık ateş eder.
## Kurşun yalnızca iz bırakır: insanlara etkisi ve hikâyedeki yeri henüz kararlaştırılmadı.

signal notice(text: String)
signal fired

const LAYER := DKTrainCar.INSIDE
const PLACE := Vector3(0.87, 0.72, -7.85)      ## çekmecenin ön yüzü
const SIZE := Vector3(0.46, 0.17, 0.4)
const SLIDE := 0.3
const ROUNDS := 6
const BOXED := ROUNDS * 2        ## çekmecedeki kutuda iki doldurmalık mermi vardır
const RELOAD_SECONDS := 1.1
const REST := Vector3(0.17, -0.15, -0.36)
const REACH := 80.0
const MARK_SECONDS := 25.0      ## kurşun izinin kaldığı süre
const MAX_MARKS := 40
const HOLD_META := "keeps_gun"                 ## bu nesneye bakarken tık ateş etmez, nesneyi kullanır

var is_open := false
var in_hand := false
var rounds := ROUNDS
var boxed := BOXED               ## kutuda kalan
var spare := 0                   ## oyuncunun cebindeki

var _player: DKPlayerController
var _hands: DKHandItems
var _tray := Node3D.new()
var _stored: Node3D
var _box_of_shells: Node3D
var _held := Node3D.new()
var _gun: Node3D
var _flash: Node3D
var _light := OmniLight3D.new()
var _voice := AudioStreamPlayer.new()
var _shot := DKPlaceholderSounds.gunshot()
var _empty := DKPlaceholderSounds.button()
var _wood := DKPlaceholderSounds.drawer()
var _marks: Array[Node3D] = []
var _cooling := false


func setup(player: DKPlayerController, hands: DKHandItems) -> void:
	_player = player
	_hands = hands
	position = PLACE
	add_child(_voice)
	_build_drawer()
	_build_held()
	hands.add_child(_held)


## Yeni gün: tabanca dolu ve çekmecede.
func reset() -> void:
	rounds = ROUNDS
	restock(BOXED, 0)
	_hold(false)
	_slide(false, false)


## Kutudaki ve cepteki mermi (yeni gün, kayıt).
func restock(in_box: int, in_pocket: int) -> void:
	boxed = in_box
	spare = in_pocket
	_box_of_shells.visible = boxed > 0


## Cepteki mermiyle tamburu doldurur.
func reload() -> void:
	if not in_hand or _cooling or rounds == ROUNDS:
		return
	if spare <= 0:
		notice.emit(tr("Yedek mermi yok. Çekmecedeki kutuya bak.") if boxed > 0 else tr("Yedek mermi kalmadı."))
		return
	_cooling = true
	var taken := mini(ROUNDS - rounds, spare)
	_play(_empty, -10.0)
	var tilt := create_tween()
	tilt.tween_property(_held, "rotation", Vector3(-0.5, 0.0, 0.7), RELOAD_SECONDS * 0.3).set_trans(Tween.TRANS_SINE)
	tilt.tween_interval(RELOAD_SECONDS * 0.4)
	tilt.tween_callback(func() -> void:
		rounds += taken
		spare -= taken
		_play(_empty, -6.0))
	tilt.tween_property(_held, "rotation", Vector3.ZERO, RELOAD_SECONDS * 0.3).set_trans(Tween.TRANS_SINE)
	tilt.tween_callback(func() -> void:
		_cooling = false
		notice.emit(tr("Tabanca doldu: %d kurşun. Cebinde %d kurşun var.") % [rounds, spare]))


func _take_shells(_steps: int) -> void:
	if not is_open:
		_slide(true, true)
		return
	if boxed <= 0:
		return
	var count := boxed
	restock(0, spare + boxed)
	_play(_empty, -12.0)
	notice.emit(tr("%d mermi aldın. Tabanca elindeyken R: doldur.") % count)


func fire() -> void:
	if not in_hand or _cooling:
		return
	_cooling = true
	if rounds <= 0:
		_play(_empty, -8.0)
		notice.emit(tr("Tabanca boş.") if spare <= 0 else tr("Tabanca boş. R: doldur."))
		get_tree().create_timer(0.3, false).timeout.connect(func() -> void: _cooling = false)
		return
	rounds -= 1
	_play(_shot, -4.0)
	_mark_hit()
	_flash.rotation.z = randf() * TAU
	_flash.show()
	_light.visible = true
	var tween := create_tween()
	tween.tween_interval(0.05)
	tween.tween_callback(func() -> void:
		_flash.hide()
		_light.visible = false)
	tween.tween_interval(0.4)
	tween.tween_callback(func() -> void: _cooling = false)
	var kick := create_tween()
	kick.tween_property(_held, "rotation:x", 0.38, 0.05)
	kick.parallel().tween_property(_held, "position:z", REST.z + 0.06, 0.05)
	kick.tween_property(_held, "rotation:x", 0.0, 0.3).set_trans(Tween.TRANS_SINE)
	kick.parallel().tween_property(_held, "position:z", REST.z, 0.3)
	_player.look(Vector2(randf_range(-6.0, 6.0), -14.0))
	fired.emit()


func _use(steps: int) -> void:
	if _hands.busy:
		return
	if not is_open:
		_slide(true, true)
	elif steps < 0:
		_slide(false, true)
	elif in_hand:
		_hold(false)
		_play(_empty, -14.0)
	elif _hands.has_mug:
		notice.emit(tr("Sağ elin dolu. Önce kupayı bardaklığa bırak."))
	else:
		_hold(true)
		_play(_empty, -14.0)
		notice.emit(tr("Sol tık: ateş et · E: kullan. Tabancada %d kurşun var.") % rounds)


func _hold(value: bool) -> void:
	in_hand = value
	_hands.right_taken = value
	_player.trigger = fire if value else Callable()
	_held.visible = value
	_stored.visible = not value


func _slide(value: bool, animate: bool) -> void:
	is_open = value
	var goal := SLIDE if value else 0.0
	if not animate:
		_tray.position.z = goal
		return
	_play(_wood, -10.0)
	create_tween().tween_property(_tray, "position:z", goal, 0.3).set_trans(Tween.TRANS_SINE)


func _prompt() -> String:
	if not is_open:
		return tr("Çekmece: aç")
	return tr("Tabancayı çekmeceye bırak · Sağ tık: kapat") if in_hand else tr("Tabanca: al · Sağ tık: çekmeceyi kapat")


## Kurşunun değdiği yere iz koyar. Camda beyaz çatlak, ötekilerde koyu delik.
func _mark_hit() -> void:
	var eye := _player.camera.global_position
	var forward := -_player.camera.global_basis.z
	var query := PhysicsRayQueryParameters3D.create(eye, eye + forward * REACH, 1 | DKFigure.BODY_LAYER, [_player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit["collider"].name in ["Talk", "Body"] and hit["collider"].get_parent() is DKFigure:
		return
	var glass: bool = hit["collider"].is_in_group(DKTrainCar.GLASS)
	var mark := Node3D.new()
	hit["collider"].add_child(mark)
	var normal: Vector3 = hit["normal"]
	mark.global_position = hit["position"] + normal * 0.004
	mark.global_basis = Basis.looking_at(normal, Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT)
	var box := DKGreybox.new(mark, 3)
	if glass:
		for i in 7:
			var angle := TAU * i / 7.0 + randf() * 0.4
			var length := randf_range(0.03, 0.09)
			box.box("crack", DKGreybox.glow(Color(0.8, 0.85, 0.9)), Vector3(cos(angle), sin(angle), 0) * length * 0.5, Vector3(length, 0.003, 0.002), false, Vector3(0, 0, angle))
	else:
		box.box("rim", DKGreybox.paint(Color(0.34, 0.31, 0.27)), Vector3.ZERO, Vector3(0.034, 0.034, 0.003), false, Vector3(0, 0, randf() * PI))
	box.box("hole", DKGreybox.glow(Color(0.03, 0.03, 0.03)), Vector3(0, 0, -0.002), Vector3(0.017, 0.017, 0.004), false, Vector3(0, 0, randf() * PI))
	box.finish()
	_marks.append(mark)
	_marks.assign(_marks.filter(func(m: Variant) -> bool: return is_instance_valid(m)))
	# İz bir süre durur, sonra küçülüp silinir
	var fade := mark.create_tween()
	fade.tween_interval(MARK_SECONDS)
	fade.tween_property(mark, "scale", Vector3.ONE * 0.01, 1.6).set_trans(Tween.TRANS_SINE)
	fade.tween_callback(mark.queue_free)
	if _marks.size() > MAX_MARKS:
		_marks.pop_front().queue_free()


func _play(sound: AudioStream, volume: float) -> void:
	_voice.stream = sound
	_voice.volume_db = volume
	_voice.play()


# --- Modeller ---

func _build_drawer() -> void:
	add_child(_tray)
	var face := DKGreybox.paint(DKTrainCar.CREAM.lerp(DKTrainCar.OCHRE, 0.65))
	var wood := DKGreybox.paint(Color(0.3, 0.2, 0.13))
	var brass := DKGreybox.paint(DKTrainCar.BRASS, 0.03, 0.01)
	var frame := DKGreybox.new(self, LAYER)
	frame.box("frame", DKGreybox.paint(DKTrainCar.DARK), Vector3(0, 0, 0.002), Vector3(SIZE.x + 0.03, SIZE.y + 0.03, 0.004), false)
	frame.finish()
	var box := DKGreybox.new(_tray, LAYER)
	box.box("face", face, Vector3(0, 0, 0.014), Vector3(SIZE.x, SIZE.y, 0.022), false)
	box.box("grip", brass, Vector3(0, 0.01, 0.036), Vector3(0.12, 0.014, 0.014), false)
	box.box("grip", brass, Vector3(0, -0.035, 0.027), Vector3(0.022, 0.026, 0.004), false)
	# İçi: ancak çekilince görünür
	box.box("tray", wood, Vector3(0, -SIZE.y * 0.5 + 0.012, -SIZE.z * 0.5), Vector3(SIZE.x - 0.03, 0.012, SIZE.z), false)
	for x in [-1, 1]:
		box.box("tray", wood, Vector3(x * (SIZE.x * 0.5 - 0.02), -0.02, -SIZE.z * 0.5), Vector3(0.012, SIZE.y - 0.05, SIZE.z), false)
	box.box("cloth", DKGreybox.paint(Color(0.38, 0.13, 0.11), 0.08), Vector3(0, -SIZE.y * 0.5 + 0.021, -SIZE.z * 0.5 + 0.02), Vector3(SIZE.x - 0.06, 0.006, SIZE.z - 0.08), false)
	box.finish()
	_build_shells()
	_stored = make_gun(LAYER)
	_stored.position = Vector3(0.06, -0.04, -0.21)
	_stored.rotation = Vector3(0, PI * 0.5, PI * 0.5)
	_stored.scale = Vector3.ONE * 1.1      # namlu çekmecenin iki yanından da taşmaz
	_tray.add_child(_stored)
	var spot := DKInteractable.create(_tray, Vector3(0, 0, -0.04), Vector3(SIZE.x, SIZE.y + 0.04, 0.24), _prompt)
	spot.collision_layer = DKInteractable.TALK_LAYER
	spot.set_meta(HOLD_META, true)
	spot.used.connect(_use)


## Çekmecenin sağındaki mermi kutusu: kapağı açık karton, içinde pirinç kovanlar.
func _build_shells() -> void:
	_box_of_shells = Node3D.new()
	_box_of_shells.position = Vector3(0.155, -0.052, -0.075)
	_tray.add_child(_box_of_shells)
	var card := DKGreybox.paint(Color(0.5, 0.42, 0.28))
	var brass := DKGreybox.paint(DKTrainCar.BRASS.lightened(0.1), 0.03, 0.01)
	var box := DKGreybox.new(_box_of_shells, LAYER)
	box.box("shells", card, Vector3.ZERO, Vector3(0.09, 0.034, 0.07), false)
	for i in BOXED:
		box.box("shells", brass, Vector3(-0.033 + 0.0132 * (i % 6), 0.02, -0.014 + 0.028 * (i / 6)), Vector3(0.009, 0.012, 0.009), false)
	box.finish()
	var spot := DKInteractable.create(_box_of_shells, Vector3(0, 0.03, 0.03), Vector3(0.12, 0.12, 0.2), func() -> String:
		return tr("Mermi kutusu: %d mermi al") % boxed if is_open else _prompt())
	spot.collision_layer = DKInteractable.TALK_LAYER
	spot.set_meta(HOLD_META, true)
	spot.used.connect(func(steps: int) -> void:
		if boxed > 0 and is_open and steps > 0:
			_take_shells(steps)
		else:
			_use(steps))


func _build_held() -> void:
	_held.position = REST
	_held.visible = false
	_gun = make_gun(DKHandItems.LAYERS)
	_gun.rotation.y = 0.06
	_held.add_child(_gun)
	var hand := DKGreybox.new(_held, DKHandItems.LAYERS)
	var skin := DKGreybox.paint(Color(0.66, 0.48, 0.38), 0.03, 0.01)
	hand.box("hand", skin, Vector3(0.004, -0.05, 0.05), Vector3(0.05, 0.07, 0.05), false, Vector3(-0.25, 0, 0))
	for i in 3:
		hand.box("hand", skin, Vector3(-0.02, -0.035 - i * 0.02, 0.022 + i * 0.004), Vector3(0.02, 0.017, 0.04), false)
	hand.box("hand", skin, Vector3(-0.02, -0.005, 0.04), Vector3(0.016, 0.018, 0.05), false)
	hand.box("sleeve", DKGreybox.paint(Color(0.13, 0.16, 0.22), 0.06, 0.01), Vector3(0.03, -0.11, 0.15), Vector3(0.08, 0.08, 0.2), false, Vector3(0.5, 0.15, 0))
	hand.finish()
	_flash = Node3D.new()
	_flash.position = Vector3(0, 0.03, -0.2)
	_flash.visible = false
	_held.add_child(_flash)
	var burst := DKGreybox.new(_flash, DKHandItems.LAYERS)
	for i in 4:
		burst.box("burst", DKGreybox.glow(Color(1.0, 0.78, 0.36)), Vector3.ZERO, Vector3(0.11, 0.012, 0.012), false, Vector3(0, 0, PI * i / 4.0))
	burst.box("core", DKGreybox.glow(Color(1.0, 0.95, 0.8)), Vector3(0, 0, -0.02), Vector3(0.035, 0.035, 0.07), false)
	burst.finish()
	_light.light_color = Color(1.0, 0.8, 0.5)
	_light.light_energy = 2.5
	_light.omni_range = 6.0
	_light.position = _flash.position
	_light.visible = false
	_held.add_child(_light)


## Toplu tabanca. Namlu -Z yönündedir, kabza köşesi köktedir.
static func make_gun(layers: int) -> Node3D:
	var gun := Node3D.new()
	var box := DKGreybox.new(gun, layers)
	var steel := DKGreybox.paint(Color(0.2, 0.21, 0.23), 0.04, 0.005)
	var light_steel := DKGreybox.paint(Color(0.34, 0.35, 0.37), 0.04, 0.005)
	var grip := DKGreybox.paint(Color(0.34, 0.19, 0.1), 0.06, 0.006)
	box.box("barrel", steel, Vector3(0, 0.03, -0.12), Vector3(0.016, 0.018, 0.13), false)
	box.box("barrel", steel, Vector3(0, 0.014, -0.1), Vector3(0.01, 0.01, 0.08), false)
	box.box("barrel", steel, Vector3(0, 0.042, -0.178), Vector3(0.004, 0.01, 0.008), false)
	box.box("frame", steel, Vector3(0, 0.018, -0.02), Vector3(0.018, 0.05, 0.085), false)
	box.box("frame", steel, Vector3(0, 0.038, 0.028), Vector3(0.01, 0.026, 0.014), false, Vector3(0.5, 0, 0))
	box.box("guard", steel, Vector3(0, -0.02, -0.02), Vector3(0.006, 0.005, 0.045), false)
	box.box("guard", steel, Vector3(0, -0.008, -0.042), Vector3(0.006, 0.025, 0.005), false)
	box.box("guard", light_steel, Vector3(0, -0.006, -0.018), Vector3(0.005, 0.02, 0.005), false, Vector3(0.3, 0, 0))
	for x in [-0.007, 0.007]:
		box.box("grip", grip, Vector3(x, -0.036, 0.034), Vector3(0.013, 0.085, 0.036), false, Vector3(-0.3, 0, 0))
	box.finish()
	var drum := DKHandItems.cylinder(0.019, 0.019, 0.036, light_steel, layers, 6)
	drum.rotation.x = PI * 0.5
	drum.position = Vector3(0, 0.022, -0.02)
	gun.add_child(drum)
	return gun
