class_name DKPlayerController
extends CharacterBody3D
## Birinci şahıs yürüme ve bakma. Tren dünyada sabit durduğu için hareket eden trende yürümek düz zeminde yürümek gibidir,
## trenin hareketi oyuncuya yalnızca sway ile hissettirilir.

signal clicked_nothing(steps: int)   ## bakılan bir şey yokken sol (+1) ya da sağ (-1) tık
signal stood_up
signal stepped(running: bool)        ## ayak yere bastı

const WALK_SPEED := 1.9
const RUN_SPEED := 4.2       ## Shift basılıyken
const LOOK_SPEED := 0.0032
const CROUCH_SPEED := 1.0     ## Ctrl basılıyken
const EYE_HEIGHT := 1.6
const CROUCH_EYE := 0.92
const TALL := 1.7             ## gövdenin boyu, ayakta ve eğilince
const LOW := 1.0
const PICK_UP := 7.0         ## harekete geçerken hıza yaklaşma (1/sn): önce yavaş, sonra dolgun
const SLOW_DOWN := 9.0       ## dururken
const LOOK_EASE := 26.0      ## fare hareketinin kameraya akma hızı (1/sn)
const RUN_WIDEN := 4.0       ## koşarken genişleyen bakış açısı, derece
const REACH := 1.7
const NEAR_MISS := [2.2, 4.2]    ## nişan eşyanın bu kadar derece yakınına gelince de eşya bulunur

var sway := 0.0        ## 0 duruyor, 1 tam hız
var target: DKInteractable
var seated := false
var look_scale := 1.0    ## menüdeki fare hızı
var motion := 1.0        ## menüdeki kamera sallanması: 0 kapalı, 1 tam
var crouching := false
var tipsy := 0.0         ## içki: 0 ayık, 1 sarhoş; baş yavaşça yalpalar
var push := 0.0          ## trenin ivmesi, m/s²; fren yapınca öne, kalkarken geriye yaslanılır

var trigger := Callable()    ## elde silah varken sol tık bunu çağırır; E ile eşya yine kullanılır
var carrying := Callable()   ## elde yer aranan bir eşya varsa tıkları o alır: steps

var _time := 0.0
var _step := 0.0
var _eye := EYE_HEIGHT
var _seat_eye := EYE_HEIGHT
var _seat_at := Vector3.ZERO
var _stand_at := Vector3.ZERO
var _pace := Vector2.ZERO        ## yumuşatılmış yürüyüş hızı (x, z)
var _drift := Vector2.ZERO       ## henüz kameraya akmamış fare hareketi
var _walking := 0.0              ## 0 duruyor, 1 yürüyor; baş salınımının gücü
var _lean := Vector2.ZERO        ## yana (roll) ve öne (pitch) yaslanma
var _jolt := 0.0
var _jolt_speed := 0.0
var _pitch_added := 0.0          ## kameraya eklenmiş yaslanma; bakış açısından ayrı tutulur
var _was_at := Vector3.ZERO      ## bir önceki fizik adımının yeri: aradaki kareler buradan akar
var _glide := Vector3.ZERO       ## sandalyeden kalkınca kameranın eski yerinden süzülmesi
var _wide := 0.0

@onready var camera: Camera3D = $Camera
@onready var _ray: RayCast3D = $Camera/Ray
@onready var _body: CollisionShape3D = $Body


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look(event.relative)
	elif event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if event.button_index == MOUSE_BUTTON_LEFT and trigger.is_valid() and not carrying.is_valid() \
				and (target == null or not target.has_meta(DKSidearm.HOLD_META)):
			trigger.call()
			return
		if target == null and not carrying.is_valid() and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			clicked_nothing.emit(1 if event.button_index == MOUSE_BUTTON_LEFT else -1)
		match event.button_index:
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_WHEEL_UP:
				use(1)
			MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_WHEEL_DOWN:
				use(-1)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_E:
				use(1)


func look(relative: Vector2) -> void:
	_drift += relative * LOOK_SPEED * look_scale


func use(steps: int) -> void:
	if carrying.is_valid():
		carrying.call(steps)
	elif target != null:
		target.use(steps)


## Oturur. Yürüme tuşuna basınca stand_at noktasına kalkar.
func sit(at: Vector3, yaw: float, eye_height: float, stand_at: Vector3) -> void:
	seated = true
	velocity = Vector3.ZERO
	_seat_at = at
	_seat_eye = eye_height
	_stand_at = stand_at
	create_tween().tween_property(self, "rotation:y", rotation.y + angle_difference(rotation.y, yaw), 0.4).set_trans(Tween.TRANS_SINE)


func stand_up() -> void:
	_crouch(false)
	if seated:
		seated = false
		_glide = position - _stand_at
		position = _stand_at
		_was_at = position
		stood_up.emit()


## Eğilir ya da doğrulur. Başının üstü kapalıysa eğik kalır.
func _crouch(value: bool) -> void:
	if value == crouching:
		return
	if not value and is_inside_tree():
		var above := PhysicsShapeQueryParameters3D.new()
		var head := CapsuleShape3D.new()
		head.radius = 0.18
		head.height = TALL - 0.1
		above.shape = head
		above.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0, TALL * 0.5 + 0.06, 0))
		above.collision_mask = collision_mask
		above.exclude = [get_rid()]
		if not get_world_3d().direct_space_state.intersect_shape(above, 1).is_empty():
			return
	crouching = value
	var tall := LOW if value else TALL
	(_body.shape as CapsuleShape3D).height = tall
	_body.position.y = tall * 0.5 + 0.01


## Ray ek yeri ya da makas: gövde kısa bir an çöker ve yayla geri gelir.
func jolt(strength: float) -> void:
	_jolt_speed -= strength


## Yeri birden değişen oyuncu (ışınlanma, kayıt) süzülmez, kamerası da orada olur.
func settle() -> void:
	_was_at = position
	_glide = Vector3.ZERO
	_drift = Vector2.ZERO
	_pace = Vector2.ZERO


func _physics_process(delta: float) -> void:
	var wish := Vector3(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), 0.0,
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	_was_at = position
	target = _find_target()
	_eye = lerpf(_eye, _seat_eye if seated else CROUCH_EYE if crouching else EYE_HEIGHT, 1.0 - exp(-(9.0 if crouching else 6.0) * delta))
	if seated:
		position = position.lerp(_seat_at, 1.0 - exp(-7.0 * delta))
		if wish != Vector3.ZERO:
			stand_up()
		return
	_crouch(Input.is_physical_key_pressed(KEY_CTRL))
	var speed := CROUCH_SPEED if crouching else RUN_SPEED if Input.is_physical_key_pressed(KEY_SHIFT) else WALK_SPEED
	var goal := basis * wish.normalized() * speed
	# İki kademeli yumuşatma: hız birden sıçramaz, S biçiminde artar ve azalır
	var rate := PICK_UP if wish != Vector3.ZERO else SLOW_DOWN
	var weight := 1.0 - exp(-rate * 2.0 * delta)
	_pace = _pace.lerp(Vector2(goal.x, goal.z), weight)
	velocity.x = lerpf(velocity.x, _pace.x, weight)
	velocity.z = lerpf(velocity.z, _pace.y, weight)
	if wish == Vector3.ZERO and Vector2(velocity.x, velocity.z).length() < 0.02:
		velocity.x = 0.0
		velocity.z = 0.0
	velocity.y = 0.0 if is_on_floor() else velocity.y - 9.8 * delta
	move_and_slide()


## Bakılan eşya. Nişan eşyanın tam üstünde değilse çok yakınındakine de bakılmış sayılır; elde silah varken yalnızca tam nişan geçerlidir.
func _find_target() -> DKInteractable:
	_ray.force_raycast_update()
	var direct := _ray.get_collider() as DKInteractable
	if direct != null or trigger.is_valid():
		return direct
	var space := get_world_3d().direct_space_state
	var from := camera.global_position
	for degrees in NEAR_MISS:
		for i in 6:
			var around := Basis(Vector3.BACK, TAU * i / 6.0) * Vector3(tan(deg_to_rad(degrees)), 0, -1)
			var query := PhysicsRayQueryParameters3D.create(from, from + camera.global_basis * around.normalized() * REACH, _ray.collision_mask, [get_rid()])
			var found := space.intersect_ray(query).get("collider") as DKInteractable
			if found != null:
				return found
	return null


## Kamera her karede akar; gövde saniyede 60 adım atsa da görüntü takılmaz.
func _process(delta: float) -> void:
	if not is_physics_processing():
		_drift = Vector2.ZERO
		return
	var turn := _drift * (1.0 - exp(-LOOK_EASE * delta))
	_drift -= turn
	rotation.y -= turn.x
	camera.rotation.x = clampf(camera.rotation.x - _pitch_added - turn.y, -1.35, 1.35)
	_move_camera(delta, turn.x / maxf(delta, 0.001))


func _move_camera(delta: float, turning: float) -> void:
	_time += delta
	var flat := Vector2(velocity.x, velocity.z).length() if not seated else 0.0
	var before := _step
	_step += flat * delta * (3.3 if flat < 2.6 else 2.5)
	if floori(before / PI) != floori(_step / PI):
		stepped.emit(flat > 2.6)
	_walking = lerpf(_walking, clampf(flat / WALK_SPEED, 0.0, 1.35), 1.0 - exp(-7.0 * delta))
	# Yay: sarsıntı bir iki salınımda söner
	_jolt_speed += (-_jolt * 420.0 - _jolt_speed * 17.0) * delta
	_jolt = clampf(_jolt + _jolt_speed * delta, -0.03, 0.03)
	var side := 0.0 if seated else (global_basis.inverse() * velocity).x
	_lean = _lean.lerp(Vector2(-side * 0.006 - clampf(turning, -6.0, 6.0) * 0.0016, clampf(push, -2.0, 2.0) * 0.012), 1.0 - exp(-4.5 * delta))
	_glide = _glide * exp(-6.5 * delta)
	var ride := sway * motion
	var roll := (sin(_time * 1.7) + sin(_time * 2.9) * 0.5) * 0.007 * ride + _lean.x * motion + sin(_step) * 0.0035 * _walking * motion \
		+ (sin(_time * 0.9) + sin(_time * 0.53) * 0.6) * 0.045 * tipsy * motion
	var bounce := (sin(_time * 7.3) * 0.6 + sin(_time * 11.0) * 0.4) * 0.004 * ride + _jolt * motion
	# Adım: her basışta hafif çöker, ağırlık bir ayaktan ötekine geçer
	var dip := -(1.0 - absf(sin(_step))) * (1.0 - absf(sin(_step))) * 0.03 * _walking * motion
	var shift := cos(_step) * 0.014 * _walking * motion
	var between := position.lerp(_was_at, 1.0 - clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)) - position
	if between.length() > 0.5:
		between = Vector3.ZERO
	camera.position = basis.inverse() * (between + _glide) + Vector3(sin(_time * 1.7) * 0.014 * ride + shift, _eye + bounce + dip, 0.0)
	camera.rotation.z = roll
	_pitch_added = (-_lean.y + _jolt * 0.35 + sin(_time * 0.71) * 0.02 * tipsy) * motion
	camera.rotation.x += _pitch_added
	_wide = lerpf(_wide, RUN_WIDEN * motion if flat > 2.6 else 0.0, 1.0 - exp(-4.0 * delta))
	camera.fov = DKSettings.values["fov"] + _wide
