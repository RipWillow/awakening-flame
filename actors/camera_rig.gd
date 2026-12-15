class_name CameraRig
extends Node3D
## Third-person follow camera: yaw node -> pitch node -> SpringArm3D (collision) -> Camera3D.
## Mouse look while the pointer is captured (desktop), drag-look from the touch controls (phone).

const HEIGHT := 1.55

var target: Node3D = null
var yaw: float = 0.0
var pitch: float = -0.28
var pitch_node: Node3D
var spring: SpringArm3D
var camera: Camera3D
var _shake: float = 0.0
var _auto_yaw: float = 0.0
var _auto_active: bool = false
## Lock-on: while set, the camera swings behind the player to frame player + target; yaw input is ignored.
var lock_target: Node3D = null
var _flick_ready: bool = true
const PAD_DEADZONE := 0.2


func _ready() -> void:
	pitch_node = Node3D.new()
	add_child(pitch_node)
	spring = SpringArm3D.new()
	spring.spring_length = 4.6
	spring.margin = 0.2
	spring.collision_mask = Actor.LAYER_WORLD
	var s := SphereShape3D.new()
	s.radius = 0.25
	spring.shape = s
	spring.position = Vector3(0.45, 0, 0)  # slight over-the-shoulder
	pitch_node.add_child(spring)
	camera = Camera3D.new()
	camera.fov = 70.0
	camera.near = 0.08
	camera.far = 600.0
	spring.add_child(camera)
	camera.current = true


func set_target(t: Node3D) -> void:
	target = t
	if t is CollisionObject3D:
		spring.add_excluded_object((t as CollisionObject3D).get_rid())
	snap()


func snap() -> void:
	if target == null:
		return
	global_position = target.global_position + Vector3(0, HEIGHT, 0)
	yaw = target.rotation.y
	_auto_active = false


func look_toward(point: Vector3) -> void:
	if target == null:
		return
	var d := point - target.global_position
	if Vector2(d.x, d.z).length() < 0.5:
		return
	_auto_yaw = atan2(-d.x, -d.z)
	_auto_active = true


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not get_tree().paused:
		var mm := event as InputEventMouseMotion
		var s := float(GameState.settings.get("mouse_sensitivity", 1.0)) * 0.0025
		var inv := -1.0 if bool(GameState.settings.get("invert_y", false)) else 1.0
		yaw -= mm.relative.x * s
		pitch -= mm.relative.y * s * inv
		_auto_active = false


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var inv := -1.0 if bool(GameState.settings.get("invert_y", false)) else 1.0
	var locked := lock_target != null and is_instance_valid(lock_target)
	var look: Vector2 = UI.touch.consume_look()
	if look.length() > 0.0:
		if not locked:
			yaw -= look.x * 0.006
		pitch -= look.y * 0.005 * inv
		_auto_active = false
	# gamepad right stick: look, or (while locked) flick left/right to switch target
	var rx := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	var ry := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
	var sens := float(GameState.settings.get("mouse_sensitivity", 1.0))
	if absf(ry) > PAD_DEADZONE and not get_tree().paused:
		pitch -= ry * 1.8 * sens * delta * inv
	if locked:
		if _flick_ready and absf(rx) > 0.75 and target != null and target.has_method("switch_lock"):
			target.call("switch_lock", 1 if rx > 0.0 else -1)
			_flick_ready = false
		elif absf(rx) < 0.3:
			_flick_ready = true
	elif absf(rx) > PAD_DEADZONE and not get_tree().paused:
		yaw -= rx * 2.6 * sens * delta
		_auto_active = false
	var focus := target.global_position + Vector3(0, HEIGHT, 0)
	var arm := 4.6
	if locked:
		var d := lock_target.global_position - target.global_position
		var flat := Vector2(d.x, d.z)
		if flat.length() > 0.5:
			yaw = lerp_angle(yaw, atan2(-d.x, -d.z), 1.0 - exp(-6.0 * delta))
			_auto_active = false
		# frame both: look a little toward the target and pull back with distance
		focus += Vector3(d.x, 0, d.z).limit_length(3.0) * 0.3
		arm = 4.6 + clampf(flat.length() * 0.08, 0.0, 1.6)
	spring.spring_length = lerpf(spring.spring_length, arm, 1.0 - exp(-4.0 * delta))
	if _auto_active:
		yaw = lerp_angle(yaw, _auto_yaw, 1.0 - exp(-4.0 * delta))
		if absf(angle_difference(yaw, _auto_yaw)) < 0.02:
			_auto_active = false
	pitch = clampf(pitch, -1.1, 0.5)
	global_position = global_position.lerp(focus, 1.0 - exp(-12.0 * delta))
	rotation = Vector3(0, yaw, 0)
	pitch_node.rotation.x = pitch
	if _shake > 0.0:
		_shake = move_toward(_shake, 0.0, delta * 2.5)
		camera.h_offset = randf_range(-1.0, 1.0) * _shake * 0.15
		camera.v_offset = randf_range(-1.0, 1.0) * _shake * 0.15
	else:
		camera.h_offset = 0.0
		camera.v_offset = 0.0
