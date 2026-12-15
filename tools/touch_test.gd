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

	# 3) JUMP button: Gabriel leaves the ground and lands again
	await _wait(0.5)
	var y0 := pl.global_position.y
	var jb: Vector2 = UI.touch.button_center("jump")
	var apex := y0
	_touch(3, jb, true)
	for k in 12:
		await _wait(0.04)
		apex = maxf(apex, pl.global_position.y)
	_touch(3, jb, false)
	await _wait(1.2)
	_check(apex - y0 > 0.9, "JUMP button: rose %.2f m" % (apex - y0))
	_check(pl.is_on_floor() and absf(pl.global_position.y - y0) < 0.2, "landed again")

	# 4) climb the stepped ledge with stick + JUMP and grab the hidden Ember Shard
	var c: Vector3 = ch.get("LEDGE_ZONE")
	ch.dbg_teleport(c + Vector3(8.0, 0, 0.6))
	await _wait(0.4)
	var hops := [c + Vector3(4.6, 0, 0.6), c + Vector3(2.6, 0, -0.8), c + Vector3(-1.0, 0, -2.0), Vector3(-18, 0, -28)]
	for goal in hops:
		await _hop_to(pl, rig, goal)
	await _wait(0.5)
	_check(GameState.has_flag("ember_shard_1"), "climbed the ledge with jumps and collected the Ember Shard (y=%.2f)" % pl.global_position.y)

	# 5) lock-on: LOCK button, SWITCH button, right-side flick, camera framing, auto-drop on death
	ch.dbg_teleport(Vector3(0, 0, -20))
	rig.yaw = 0.0
	await _wait(0.4)
	var e1: Actor = ch.spawn_enemy("ley_wyrmling", Vector3(-2.5, 0, -27))
	var e2: Actor = ch.spawn_enemy("ley_wyrmling", Vector3(3.0, 0, -27))
	await _wait(0.2)
	await _tap(UI.touch.button_center("lock_on"), 4)
	var first: Actor = pl.lock_target
	_check(first != null, "LOCK button locks on to an enemy in view")
	await _wait(0.8)
	if first != null:
		var want := atan2(-(first.global_position.x - pl.global_position.x), -(first.global_position.z - pl.global_position.z))
		_check(absf(angle_difference(rig.yaw, want)) < 0.35, "camera swings to frame the target (off by %.2f rad)" % angle_difference(rig.yaw, want))
	await _tap(UI.touch.button_center("lock_next"), 4)
	var second: Actor = pl.lock_target
	_check(second != null and second != first, "SWITCH button changes target")
	# right-side horizontal flick
	var lk2 := Vector2(scr.x * 0.65, scr.y * 0.35)
	_touch(1, lk2, true)
	for k in 6:
		_drag(1, lk2 + Vector2(-25 * (k + 1), 0), Vector2(-25, 0))
		await _wait(0.03)
	_touch(1, lk2 + Vector2(-150, 0), false)
	await _wait(0.2)
	_check(pl.lock_target != null and pl.lock_target != second, "right-side flick switches target")
	# attacks aim at the locked target
	var tgt: Actor = pl.lock_target
	if tgt != null:
		var hp0: float = tgt.hp
		for k in 6:
			await _tap(UI.touch.button_center("attack"), 4)
			await _wait(0.3)
		var gone := not is_instance_valid(tgt)
		_check(gone or tgt.dead or tgt.hp < hp0, "ATK while locked damages the locked target (hp %.0f -> %.0f)" % [hp0, 0.0 if gone else tgt.hp])
		if not gone and not tgt.dead:
			tgt.take_damage(9999.0)
		await _wait(0.3)
		var other: Actor = e1 if tgt == e2 else e2
		_check(pl.lock_target == other or not is_instance_valid(other) or other.dead, "lock moves to the next enemy when the target dies")
		if is_instance_valid(other) and not other.dead:
			other.take_damage(9999.0)
		await _wait(0.3)
		_check(pl.lock_target == null, "lock drops when no enemies are left")
	print("[touch] done, failures: ", _fails)
	get_tree().quit(1 if _fails > 0 else 0)


func _tap(p: Vector2, idx: int) -> void:
	_touch(idx, p, true)
	await _wait(0.08)
	_touch(idx, p, false)
	await _wait(0.05)


## Steer with the stick toward goal (by turning the camera) and press JUMP once on the way.
func _hop_to(pl: Node3D, rig: Node, goal: Vector3) -> void:
	var d := goal - pl.global_position
	rig.set("yaw", atan2(-d.x, -d.z))
	var scr := get_viewport().get_visible_rect().size
	var home := Vector2(150, scr.y - 150)
	_touch(0, home, true)
	_drag(0, home + Vector2(0, -70), Vector2(0, -70))
	await _wait(0.08)
	var jb: Vector2 = UI.touch.button_center("jump")
	_touch(3, jb, true)
	var t := 0.0
	while t < 1.2:
		await _wait(0.05)
		t += 0.05
		var dd := goal - pl.global_position
		rig.set("yaw", atan2(-dd.x, -dd.z))
		if Vector2(dd.x, dd.z).length() < 0.5:
			break
	_touch(3, jb, false)
	_touch(0, home + Vector2(0, -70), false)
	await _wait(0.5)
