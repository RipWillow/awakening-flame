extends Node
## Automated headless playthrough. Run from the project folder:
##   godot --headless --path . -- --smoke
## Exits 0 on success, 1 on any failed check.

var _fails: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Dialogue.auto_advance = true
	_run()


func _wait(t: float) -> void:
	await get_tree().create_timer(t, true).timeout


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("[smoke] ok   ", msg)
	else:
		_fails += 1
		printerr("[smoke] FAIL ", msg)


func _run() -> void:
	print("[smoke] start")
	var probe := {"version": 1, "chapter": "ch1", "checkpoint": "probe", "flags": {"x": true}}
	_check(SaveManager.save_slot(9, probe), "save slot written")
	_check(str(SaveManager.load_slot(9).get("checkpoint", "")) == "probe", "save slot read back")
	SaveManager.delete_slot(9)
	GameState.new_game()
	await SceneRouter.go_to_chapter("ch1")
	await _wait(0.5)
	var ch := GameState.chapter as ChapterBase
	_check(ch != null and ch.chapter_id == "ch1", "chapter 1 loaded")
	if ch == null:
		_finish()
		return
	_check(ch.player != null and ch.camera_rig != null, "player + camera spawned")
	await ch.debug_playthrough()
	_check(GameState.has_flag("statues_seen"), "dragon stone circle beat")
	_check(GameState.has_flag("wyrm_a_cleared"), "Ley Wyrmling encounter cleared")
	_check(GameState.has_flag("has_branch"), "picked up the waterlogged branch")
	_check(GameState.has_flag("aeryn_rescued"), "Aeryn rescued (wet-branch puzzle)")
	_check(GameState.has_flag("sentinel_cleared"), "Voltstalker Sentinel encounter cleared")
	_check(GameState.has_flag("met_will_elira"), "met Will and Elira")
	var t := 0.0
	while t < 20.0 and (GameState.chapter == null or (GameState.chapter as ChapterBase).chapter_id != "ch2" or SceneRouter.busy):
		await _wait(0.25)
		t += 0.25
	await _wait(1.0)
	var ch2 := GameState.chapter as ChapterBase
	_check(ch2 != null and ch2.chapter_id == "ch2", "chapter 2 loaded after chapter 1 exit")
	_check(str(SaveManager.load_slot(1).get("chapter", "")) == "ch2", "autosave points at chapter 2")
	if ch2 != null:
		_check(ch2.companions.size() == 3, "party carried into chapter 2")
		await ch2.debug_playthrough()
		_check(not ch2.player.dead, "player respawned after death")
		await _wait(1.0)
		await _jump_and_lock(ch2)
	_finish()


func _jump_and_lock(ch: ChapterBase) -> void:
	var pl := ch.player
	var y0 := pl.global_position.y
	Input.action_press("jump")
	var apex := y0
	for k in 10:
		await _wait(0.04)
		apex = maxf(apex, pl.global_position.y)
	Input.action_release("jump")
	await _wait(1.2)
	_check(apex - y0 > 0.8 and pl.is_on_floor(), "jump (rose %.2f m) and landed" % (apex - y0))
	var f := pl.forward()
	var e1 := ch.spawn_enemy("ley_wyrmling", pl.global_position + f * 6.0 + pl.global_basis.x * -2.0)
	var e2 := ch.spawn_enemy("ley_wyrmling", pl.global_position + f * 6.0 + pl.global_basis.x * 2.0)
	await _wait(0.2)
	Input.action_press("lock_on")
	await _wait(0.1)
	Input.action_release("lock_on")
	var a: Actor = pl.lock_target
	Input.action_press("lock_next")
	await _wait(0.1)
	Input.action_release("lock_next")
	var b: Actor = pl.lock_target
	_check(a != null and b != null and a != b, "lock-on (Tab) and switch target (R)")
	if b != null:
		b.take_damage(9999.0)
	await _wait(0.3)
	_check(pl.lock_target == a or a.dead, "lock auto-picks the next enemy when the target dies")
	for e in [e1, e2]:
		if is_instance_valid(e) and not e.dead:
			e.take_damage(9999.0)
	await _wait(0.3)
	_check(pl.lock_target == null, "lock drops when no enemies are left")


func _finish() -> void:
	print("[smoke] done, failures: ", _fails)
	SaveManager.delete_slot(1)
	get_tree().quit(1 if _fails > 0 else 0)
