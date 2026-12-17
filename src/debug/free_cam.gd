class_name FreeCam
extends Camera3D
## Debug free-fly camera. WASD move, Q/E down/up, Shift = fast, RMB drag = look.

@export var speed: float = 15.0
@export var fast_multiplier: float = 4.0
@export var mouse_sensitivity: float = 0.003

var _looking := false


func _input(event: InputEvent) -> void:
	if not current:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_looking = event.pressed
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if _looking else Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseMotion and _looking:
		rotate_y(-event.relative.x * mouse_sensitivity)
		rotation.x = clampf(rotation.x - event.relative.y * mouse_sensitivity, -1.5, 1.5)


func _process(delta: float) -> void:
	if not current:
		return
	var dir := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W): dir -= global_transform.basis.z
	if Input.is_physical_key_pressed(KEY_S): dir += global_transform.basis.z
	if Input.is_physical_key_pressed(KEY_A): dir -= global_transform.basis.x
	if Input.is_physical_key_pressed(KEY_D): dir += global_transform.basis.x
	if Input.is_physical_key_pressed(KEY_E): dir += Vector3.UP
	if Input.is_physical_key_pressed(KEY_Q): dir += Vector3.DOWN
	var mult := fast_multiplier if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0
	global_position += dir.normalized() * speed * mult * delta
