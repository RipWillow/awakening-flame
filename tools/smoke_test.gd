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
	_finish()


func _finish() -> void:
	print("[smoke] done, failures: ", _fails)
	SaveManager.delete_slot(1)
	get_tree().quit(1 if _fails > 0 else 0)
