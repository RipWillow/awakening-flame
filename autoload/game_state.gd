extends Node
## GameState (autoload): current chapter, checkpoint, story flags, abilities,
## settings, touch/desktop mode and the global input lock used by dialogue.

signal touch_mode_changed(enabled: bool)
signal flag_changed(key: String, value: Variant)

const SAVE_VERSION := 1
const BOOK := 1

var chapter_id: String = "ch1"
var checkpoint_id: String = ""
var flags: Dictionary = {}
var abilities: Dictionary = {}
var settings: Dictionary = {"mouse_sensitivity": 1.0, "touch_look_sensitivity": 1.0, "invert_y": false}
var touch_mode: bool = false
var player: Node = null
var chapter: Node = null
var _input_lock: int = 0
var _grace_until_ms: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input_map()
	new_game()
	if OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"):
		touch_mode = true


func _input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch or event is InputEventScreenDrag) and not touch_mode:
		set_touch_mode(true)
	elif event is InputEventKey and touch_mode and event.is_pressed() and not OS.has_feature("mobile"):
		# A physical keyboard is in use: switch back to desktop controls.
		set_touch_mode(false)


func set_touch_mode(on: bool) -> void:
	if on == touch_mode:
		return
	touch_mode = on
	if on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	touch_mode_changed.emit(on)


func new_game() -> void:
	chapter_id = "ch1"
	checkpoint_id = ""
	flags = {}
	# M1: fire-cast is enabled from the start for testing. DESIGN.md gates it to Chapter 4;
	# flip "fire" to false here (and set it true in Chapter 4) when the story pass lands.
	abilities = {"melee": true, "dodge": true, "fire": true}
	reset_input_lock()


func set_flag(key: String, value: Variant = true) -> void:
	flags[key] = value
	flag_changed.emit(key, value)


func has_flag(key: String) -> bool:
	return flags.get(key, false) == true


# --- input lock (dialogue / cutscenes) ---
func lock_input() -> void:
	_input_lock += 1


func unlock_input(grace_ms: int = 200) -> void:
	_input_lock = maxi(0, _input_lock - 1)
	_grace_until_ms = Time.get_ticks_msec() + grace_ms


func reset_input_lock() -> void:
	_input_lock = 0
	_grace_until_ms = 0


func is_input_locked() -> bool:
	return _input_lock > 0 or Time.get_ticks_msec() < _grace_until_ms


# --- save data ---
func to_save_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"book": BOOK,
		"chapter": chapter_id,
		"checkpoint": checkpoint_id,
		"flags": flags.duplicate(true),
		"abilities": abilities.duplicate(true),
		"settings": settings.duplicate(true),
		"saved_at": Time.get_datetime_string_from_system(),
	}


func from_save_dict(d: Dictionary) -> void:
	new_game()
	chapter_id = str(d.get("chapter", "ch1"))
	checkpoint_id = str(d.get("checkpoint", ""))
	var f: Variant = d.get("flags", {})
	if f is Dictionary:
		flags = (f as Dictionary).duplicate(true)
	var a: Variant = d.get("abilities", {})
	if a is Dictionary:
		for k in (a as Dictionary).keys():
			abilities[k] = a[k]
	var s: Variant = d.get("settings", {})
	if s is Dictionary:
		for k in (s as Dictionary).keys():
			settings[k] = s[k]


# --- input map (built in code so project.godot stays readable) ---
func _setup_input_map() -> void:
	_add_keys("move_forward", [KEY_W, KEY_UP])
	_add_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_add_keys("move_back", [KEY_S, KEY_DOWN])
	_add_axis("move_back", JOY_AXIS_LEFT_Y, 1.0)
	_add_keys("move_left", [KEY_A, KEY_LEFT])
	_add_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_add_keys("move_right", [KEY_D, KEY_RIGHT])
	_add_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_add_keys("attack", [KEY_J], [JOY_BUTTON_X])
	_add_keys("cast", [KEY_Q], [JOY_BUTTON_Y])
	_add_keys("dodge", [KEY_SPACE, KEY_SHIFT], [JOY_BUTTON_B])
	_add_keys("interact", [KEY_F, KEY_E], [JOY_BUTTON_A])
	_add_keys("pause", [KEY_ESCAPE, KEY_P], [JOY_BUTTON_START])
	_add_keys("advance", [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE])


func _ensure(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.25)


func _add_keys(action: String, keys: Array, joy_buttons: Array = []) -> void:
	_ensure(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
	for j in joy_buttons:
		var jb := InputEventJoypadButton.new()
		jb.button_index = j
		InputMap.action_add_event(action, jb)


func _add_axis(action: String, axis: JoyAxis, value: float) -> void:
	_ensure(action)
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(action, ev)


# --- web debug probe: window.__aof (read by automated browser tests; cheap, 4x per second) ---
var _probe_t: float = 0.0


func _process(delta: float) -> void:
	if not OS.has_feature("web"):
		return
	_probe_t += delta
	if _probe_t < 0.25:
		return
	_probe_t = 0.0
	var d := {"touch_mode": touch_mode, "locked": is_input_locked(), "chapter": chapter_id,
		"dialogue": Dialogue.active, "paused": get_tree().paused, "vp": [get_viewport().get_visible_rect().size.x, get_viewport().get_visible_rect().size.y]}
	if UI.touch != null:
		d["touch_visible"] = UI.touch.visible
		d["move"] = [UI.touch.move_vector.x, UI.touch.move_vector.y]
	if is_instance_valid(player):
		var p: Vector3 = (player as Node3D).global_position
		d["pos"] = [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]
	JavaScriptBridge.eval("window.__aof=" + JSON.stringify(d) + ";", true)
