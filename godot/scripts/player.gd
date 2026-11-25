extends CharacterBody3D
## Erste-Person-Steuerung: WASD, Maus, Shift rennen, Leertaste springen
var yaw := 0.0
var pitch := 0.0
@onready var cam: Camera3D = get_child(1)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= e.relative.x * 0.0025; pitch = clamp(pitch - e.relative.y * 0.0025, -1.45, 1.45)

func _physics_process(dt: float) -> void:
	rotation.y = yaw; cam.rotation.x = pitch
	var inp := Input.get_vector("move_l", "move_r", "move_f", "move_b")
	var dir := (transform.basis * Vector3(inp.x, 0, inp.y)).normalized()
	var spd := 7.5 if Input.is_key_pressed(KEY_SHIFT) else 4.2
	velocity.x = move_toward(velocity.x, dir.x * spd, 40.0 * dt); velocity.z = move_toward(velocity.z, dir.z * spd, 40.0 * dt)
	if is_on_floor():
		if Input.is_key_pressed(KEY_SPACE): velocity.y = 5.2
	else: velocity.y -= 14.0 * dt
	move_and_slide()
