class_name DKPlayerController
extends CharacterBody3D
## Birinci şahıs yürüme ve bakma. Tren dünyada sabit durduğu için hareket eden trende yürümek düz zeminde yürümek gibidir,
## trenin hareketi oyuncuya yalnızca sway ile hissettirilir.

signal clicked_nothing(steps: int)   ## bakılan bir şey yokken sol (+1) ya da sağ (-1) tık
signal stood_up

const WALK_SPEED := 1.9
const RUN_SPEED := 4.2       ## Shift basılıyken
const LOOK_SPEED := 0.0032
const EYE_HEIGHT := 1.6

var sway := 0.0        ## 0 duruyor, 1 tam hız
var target: DKInteractable
var seated := false
var look_scale := 1.0    ## menüdeki fare hızı

var trigger := Callable()    ## elde silah varken sol tık bunu çağırır; E ile eşya yine kullanılır
var carrying := Callable()   ## elde yer aranan bir eşya varsa tıkları o alır: steps

var _time := 0.0
var _step := 0.0
var _eye := EYE_HEIGHT
var _seat_eye := EYE_HEIGHT
var _seat_at := Vector3.ZERO
var _stand_at := Vector3.ZERO

@onready var camera: Camera3D = $Camera
@onready var _ray: RayCast3D = $Camera/Ray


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
	rotation.y -= relative.x * LOOK_SPEED * look_scale
	camera.rotation.x = clampf(camera.rotation.x - relative.y * LOOK_SPEED * look_scale, -1.35, 1.35)


func use(steps: int) -> void:
	if carrying.is_valid():
		carrying.call(steps)
	elif target != null:
		target.used.emit(steps)


## Oturur. Yürüme tuşuna basınca stand_at noktasına kalkar.
func sit(at: Vector3, yaw: float, eye_height: float, stand_at: Vector3) -> void:
	seated = true
	velocity = Vector3.ZERO
	_seat_at = at
	_seat_eye = eye_height
	_stand_at = stand_at
	create_tween().tween_property(self, "rotation:y", rotation.y + angle_difference(rotation.y, yaw), 0.4).set_trans(Tween.TRANS_SINE)


func stand_up() -> void:
	if seated:
		seated = false
		position = _stand_at
		stood_up.emit()


func _physics_process(delta: float) -> void:
	var wish := Vector3(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), 0.0,
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	target = _ray.get_collider() as DKInteractable
	_eye = move_toward(_eye, _seat_eye if seated else EYE_HEIGHT, 1.6 * delta)
	if seated:
		position = position.lerp(_seat_at, 1.0 - exp(-9.0 * delta))
		_move_camera(delta)
		if wish != Vector3.ZERO:
			stand_up()
		return
	var speed := RUN_SPEED if Input.is_physical_key_pressed(KEY_SHIFT) else WALK_SPEED
	var goal := basis * wish.normalized() * speed
	velocity.x = move_toward(velocity.x, goal.x, 14.0 * delta)
	velocity.z = move_toward(velocity.z, goal.z, 14.0 * delta)
	velocity.y = 0.0 if is_on_floor() else velocity.y - 9.8 * delta
	move_and_slide()
	_move_camera(delta)


func _move_camera(delta: float) -> void:
	_time += delta
	_step += Vector2(velocity.x, velocity.z).length() * delta * 4.2
	var roll := (sin(_time * 1.7) + sin(_time * 2.9) * 0.5) * 0.006 * sway
	var bounce := (sin(_time * 7.3) * 0.6 + sin(_time * 11.0) * 0.4) * 0.004 * sway
	camera.position = Vector3(sin(_time * 1.7) * 0.012 * sway, _eye + bounce + absf(sin(_step)) * 0.018, 0.0)
	camera.rotation.z = roll
