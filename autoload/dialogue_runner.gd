extends Node
## Dialogue (autoload): data-driven conversations.
## Data: res://data/dialogue/<chapter>.json -> {"conversations": {"id": [line, ...]}}
## Line: {"speaker": "Aeryn", "kind": "say|thought|whisper|narration", "text": "...",
##        optional "set_flag": "flag_name", "source": "manuscript|bridge"}
## Usage from a chapter:  var ok: bool = await Dialogue.play("ch1_aeryn")
## (ok is false if the conversation was aborted, e.g. by a scene change).

signal started(id: String)
signal line_shown(line: Dictionary)
signal finished(id: String)

var active: bool = false
var auto_advance: bool = false  # used by the headless smoke test
var _db: Dictionary = {}
var _loaded_files: Dictionary = {}
var _lines: Array = []
var _idx: int = 0
var _id: String = ""
var _aborted: bool = false
var _last_advance_ms: int = 0
var _auto_t: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func load_file(path: String) -> void:
	if _loaded_files.has(path):
		return
	if not FileAccess.file_exists(path):
		push_error("Dialogue: file missing " + path)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		push_error("Dialogue: bad JSON in " + path)
		return
	var convs: Variant = (parsed as Dictionary).get("conversations", {})
	if convs is Dictionary:
		for k in (convs as Dictionary).keys():
			_db[str(k)] = convs[k]
	_loaded_files[path] = true


func has_conversation(id: String) -> bool:
	return _db.has(id)


func play(id: String) -> bool:
	if active:
		abort()
	var lines: Variant = _db.get(id, [])
	if not (lines is Array) or (lines as Array).is_empty():
		push_warning("Dialogue: missing conversation " + id)
		return true
	_lines = lines
	_idx = 0
	_id = id
	_aborted = false
	active = true
	GameState.lock_input()
	UI.hide_prompt()
	started.emit(id)
	_show()
	await finished
	return not _aborted


func advance() -> void:
	if not active:
		return
	if UI.dialogue_box.is_typing():
		UI.dialogue_box.skip_typing()
		return
	_idx += 1
	if _idx >= _lines.size():
		_end()
	else:
		_show()


func abort() -> void:
	if not active:
		return
	_aborted = true
	_end()


func _show() -> void:
	var raw: Variant = _lines[_idx]
	var line: Dictionary = raw if raw is Dictionary else {"text": str(raw)}
	UI.dialogue_box.show_line(line)
	if line.has("set_flag"):
		GameState.set_flag(str(line["set_flag"]))
	line_shown.emit(line)


func _end() -> void:
	active = false
	GameState.unlock_input()
	UI.dialogue_box.hide_box()
	finished.emit(_id)


func _process(delta: float) -> void:
	if active and auto_advance:
		_auto_t += delta
		if _auto_t > 0.05:
			_auto_t = 0.0
			if UI.dialogue_box.is_typing():
				UI.dialogue_box.skip_typing()
			advance()


func _unhandled_input(event: InputEvent) -> void:
	if not active or get_tree().paused:
		return
	var go := false
	if event.is_action_pressed("interact") or event.is_action_pressed("attack") or event.is_action_pressed("advance") or event.is_action_pressed("ui_accept"):
		go = true
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		go = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventScreenTouch:
		go = (event as InputEventScreenTouch).pressed
	if not go:
		return
	get_viewport().set_input_as_handled()
	var now := Time.get_ticks_msec()
	if now - _last_advance_ms < 180:
		return  # one tap emits touch + emulated mouse; count it once
	_last_advance_ms = now
	advance()
