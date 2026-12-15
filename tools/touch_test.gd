extends Node
## Headless touch-controls test: injects real InputEventScreenTouch / ScreenDrag events through Input.parse_input_event
## (the same path the browser's touch events take) and checks that the player moves and the camera turns.
##   godot --headless --path . -- --touchtest      (exit code 0 = pass)

var _fails := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Dialogue.auto_advance = true
	_run()


func _wait(t: float) -> void:
	await get_tree().create_timer(t, true).timeout


func _check(c: bool, m: String) -> void:
	print("[touch] ", "ok   " if c else "FAIL ", m)
	if not c:
		_fails += 1


## Events arrive in window pixels and the viewport maps them through the stretch transform, so convert
## canvas-space test points to window space first (the headless window is tiny).
func _win(p: Vector2) -> Vector2:
	return get_tree().root.get_final_transform() * p


func _touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = _win(p)
	e.pressed = down
	Input.parse_input_event(e)


func _drag(i: int, p: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = _win(p)
	e.relative = get_tree().root.get_final_transform().basis_xform(rel)
	Input.parse_input_event(e)


func _run() -> void:
	GameState.new_game()
	await SceneRouter.go_to_chapter("ch1")
	var t := 0.0
	while t < 60.0 and (Dialogue.active or GameState.is_input_locked() or SceneRouter.busy):
		await _wait(0.25)
		t += 0.25
	Dialogue.auto_advance = false
	var ch := GameState.chapter as ChapterBase
	var pl := ch.player as Node3D
	var rig := ch.camera_rig
	var scr := get_viewport().get_visible_rect().size
	print("[touch] screen ", scr, " touch control size ", UI.touch.size)
	# first touch switches the game into touch mode and shows the controls
	_touch(5, Vector2(scr.x * 0.6, scr.y * 0.3), true)
	_touch(5, Vector2(scr.x * 0.6, scr.y * 0.3), false)
	await _wait(0.3)
	_check(GameState.touch_mode and UI.touch.visible, "touch controls visible after first touch")
	_check(UI.touch.size.x > 100.0, "touch control fills the screen (size %s)" % UI.touch.size)

	# 1) fixed stick: press the MOVE ring bottom-left, drag up
	var home := Vector2(150, scr.y - 150)
	var p0 := pl.global_position
	_touch(0, home, true)
	for k in 6:
		_drag(0, home + Vector2(0, -12 * (k + 1)), Vector2(0, -12))
		await _wait(0.03)
	await _wait(1.5)
	var mv: Vector2 = UI.touch.move_vector
	_touch(0, home + Vector2(0, -72), false)
	await _wait(0.3)
	var d1 := Vector2(pl.global_position.x - p0.x, pl.global_position.z - p0.z).length()
	_check(mv.length() > 0.9, "fixed stick move_vector %s" % mv)
	_check(d1 > 2.0, "player moved %.2f m with the fixed stick" % d1)
	_check(UI.touch.move_vector == Vector2.ZERO, "stick resets on release")

	# 2) floating stick + look finger + ATK button, all at once (multi-touch)
	var fs := Vector2(scr.x * 0.25, scr.y * 0.45)
	var lk := Vector2(scr.x * 0.62, scr.y * 0.4)
	var yaw0: float = rig.yaw
	p0 = pl.global_position
	_touch(0, fs, true)
	_drag(0, fs + Vector2(60, -40), Vector2(60, -40))
	_touch(1, lk, true)
	var atk := false
	for k in 20:
		_drag(0, fs + Vector2(60, -40), Vector2(0, 0))
		_drag(1, lk + Vector2(8 * (k + 1), 0), Vector2(8, 0))
		if k == 10:
			_touch(2, Vector2(scr.x - 120, scr.y - 120), true)
			await _wait(0.05)
			atk = Input.is_action_pressed("attack")
			_touch(2, Vector2(scr.x - 120, scr.y - 120), false)
		await _wait(0.05)
	await _wait(0.5)
	_touch(1, lk, false)
	_touch(0, fs, false)
	await _wait(0.3)
	var d2 := Vector2(pl.global_position.x - p0.x, pl.global_position.z - p0.z).length()
	_check(d2 > 1.0, "player moved %.2f m with the floating stick while looking" % d2)
	_check(absf(angle_difference(yaw0, rig.yaw)) > 0.05, "camera turned with the look finger (%.2f rad)" % angle_difference(yaw0, rig.yaw))
	_check(atk, "ATK pressed by a third finger during move + look")
	print("[touch] done, failures: ", _fails)
	get_tree().quit(1 if _fails > 0 else 0)
