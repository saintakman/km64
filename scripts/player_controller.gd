class_name DKPlayerController
extends CharacterBody3D
## Birinci şahıs yürüme ve bakma. Tren dünyada sabit durduğu için hareket eden trende yürümek düz zeminde yürümek gibidir,
## trenin hareketi oyuncuya yalnızca sway ile hissettirilir.

const WALK_SPEED := 1.9
const LOOK_SPEED := 0.0032
const EYE_HEIGHT := 1.6

var sway := 0.0        ## 0 duruyor, 1 tam hız
var target: DKInteractable

var _time := 0.0
var _step := 0.0

@onready var camera: Camera3D = $Camera
@onready var _ray: RayCast3D = $Camera/Ray


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look(event.relative)
	elif event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		match event.button_index:
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_WHEEL_UP:
				use(1)
			MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_WHEEL_DOWN:
				use(-1)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_E:
				use(1)
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func look(relative: Vector2) -> void:
	rotation.y -= relative.x * LOOK_SPEED
	camera.rotation.x = clampf(camera.rotation.x - relative.y * LOOK_SPEED, -1.35, 1.35)


func use(steps: int) -> void:
	if target != null:
		target.used.emit(steps)


func _physics_process(delta: float) -> void:
	var wish := Vector3(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), 0.0,
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	var goal := basis * wish.normalized() * WALK_SPEED
	velocity.x = move_toward(velocity.x, goal.x, 14.0 * delta)
	velocity.z = move_toward(velocity.z, goal.z, 14.0 * delta)
	velocity.y = 0.0 if is_on_floor() else velocity.y - 9.8 * delta
	move_and_slide()
	target = _ray.get_collider() as DKInteractable
	_move_camera(delta)


func _move_camera(delta: float) -> void:
	_time += delta
	_step += Vector2(velocity.x, velocity.z).length() * delta * 4.2
	var roll := (sin(_time * 1.7) + sin(_time * 2.9) * 0.5) * 0.006 * sway
	var bounce := (sin(_time * 7.3) * 0.6 + sin(_time * 11.0) * 0.4) * 0.004 * sway
	camera.position = Vector3(sin(_time * 1.7) * 0.012 * sway, EYE_HEIGHT + bounce + absf(sin(_step)) * 0.018, 0.0)
	camera.rotation.z = roll
