extends Node
## SceneRouter (autoload): loads chapter scenes listed in res://data/chapters.json
## with a fade and a title card, and returns to the title screen.

const MENU_SCENE := "res://scenes/main.tscn"
const CHAPTERS_PATH := "res://data/chapters.json"

var chapters: Dictionary = {}
var busy: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CHAPTERS_PATH))
	if parsed is Dictionary and (parsed as Dictionary).get("chapters") is Dictionary:
		chapters = parsed["chapters"]
	else:
		push_error("SceneRouter: could not read " + CHAPTERS_PATH)


func chapter_info(id: String) -> Dictionary:
	var v: Variant = chapters.get(id, {})
	return v if v is Dictionary else {}


static func _is_automated_test() -> bool:
	var args := OS.get_cmdline_user_args()
	return ("--smoke" in args) or ("--touchtest" in args) or ("--colcheck" in args) or ("--shot" in args)


func go_to_chapter(id: String, checkpoint: String = "") -> void:
	if busy:
		return
	var info := chapter_info(id)
	if info.is_empty():
		push_error("SceneRouter: unknown chapter " + id)
		return
	busy = true
	var auto_test := _is_automated_test()
	if auto_test:
		await UI.fade_to(1.0, 0.45)
	else:
		UI.show_loading("AWAKENING OF THE FLAME", "Preparing " + str(info.get("title", "chapter")) + "...", 0.08)
		await get_tree().process_frame
		await get_tree().process_frame
	Dialogue.abort()
	get_tree().paused = false
	UI.set_paused(false)
	UI.show_death(false)
	GameState.reset_input_lock()
	GameState.chapter_id = id
	GameState.checkpoint_id = checkpoint
	var err := get_tree().change_scene_to_file(str(info.get("scene", "")))
	if err != OK:
		push_error("SceneRouter: failed to load scene for " + id)
		UI.hide_loading(0.0)
		busy = false
		await UI.fade_to(0.0, 0.3)
		return
	await get_tree().process_frame
	await get_tree().process_frame
	var ch := GameState.chapter as ChapterBase
	if ch != null and not ch.level_ready:
		await ch.level_built
	UI.show_title_card(str(info.get("title", "")), str(info.get("subtitle", "")))
	if auto_test:
		await UI.fade_to(0.0, 0.8)
	else:
		await UI.fade_to(0.0, 0.05)
	busy = false


func go_to_menu() -> void:
	if busy:
		return
	busy = true
	await UI.fade_to(1.0, 0.4)
	Dialogue.abort()
	get_tree().paused = false
	UI.set_paused(false)
	UI.show_death(false)
	UI.set_hud_visible(false)
	GameState.reset_input_lock()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(MENU_SCENE)
	await get_tree().process_frame
	await UI.fade_to(0.0, 0.5)
	busy = false
