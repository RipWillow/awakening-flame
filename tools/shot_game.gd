extends Node
## Offscreen game-view screenshots (needs a display, e.g. xvfb):
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 1280x720 --path . -- --shot [--views=x,z,yaw[,pitch[,free_y]];...] [--out=prefix] [--low] [--hud]
var _views: Array = [[0.0, 6.0, 0.0, -999.0, -999.0]]
var _spawns: Array = []
var _prefix := "/workspace/awakening-game/screenshots/game_view"
var _loading_shot := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--views="):
			_views.clear()
			for v in a.substr(8).split(";"):
				var f := v.split(",")
				var pitch := deg_to_rad(float(f[3])) if f.size() >= 4 else -999.0
				var fy := float(f[4]) if f.size() >= 5 else -999.0
				_views.append([float(f[0]), float(f[1]), deg_to_rad(float(f[2])), pitch, fy])
		elif a.begins_with("--out="):
			_prefix = a.substr(6)
		elif a.begins_with("--spawn="):
			for v in a.substr(8).split(";"):
				var f := v.split(",")
				_spawns.append([f[0], float(f[1]), float(f[2])])
		elif a.begins_with("--loading-shot="):
			_loading_shot = a.substr(15)
		elif a == "--low":
			GameState.settings["graphics"] = "low"
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _run() -> void:
	await _frames(5)
	GameState.new_game()
	Dialogue.auto_advance = true
	await SceneRouter.go_to_chapter("ch1")
	var t := 0
	while (Dialogue.active or SceneRouter.busy) and t < 600:
		await _frames(1)
		t += 1
	Dialogue.auto_advance = false
	GameState.apply_graphics()
	if _loading_shot != "":
		UI.set_hud_visible(false)
		UI.show_loading("AWAKENING OF THE FLAME", "Growing ancient trees & foliage...", 0.62)
		await _frames(8)
		get_viewport().get_texture().get_image().save_png(_loading_shot)
		print("saved ", _loading_shot)
		UI.hide_loading(0.0)
		await _frames(3)
	var hud := "--hud" in OS.get_cmdline_user_args()
	var ch := GameState.chapter as ChapterBase
	for sp in _spawns:
		ch.spawn_enemy(sp[0], Vector3(sp[1], 0.0, sp[2]))
	var freecam: Camera3D = null
	for i in _views.size():
		var v: Array = _views[i]
		UI.set_hud_visible(hud)
		if float(v[4]) > -900.0:
			if freecam == null:
				freecam = Camera3D.new()
				freecam.fov = 62.0
				freecam.far = 2400.0
				ch.add_child(freecam)
			freecam.global_position = Vector3(v[0], v[4], v[1])
			freecam.rotation = Vector3(v[3] if float(v[3]) > -900.0 else 0.0, v[2], 0.0)
			freecam.current = true
		else:
			if freecam != null:
				freecam.current = false
			var gy := ch.ground_height(v[0], v[1])
			ch.dbg_teleport(Vector3(v[0], gy + 0.5, v[1]))
			ch.player.rotation.y = v[2]
			ch.camera_rig.yaw = v[2]
			if float(v[3]) > -900.0:
				ch.camera_rig.pitch = v[3]
			ch.camera_rig.snap()
			ch.camera_rig.yaw = v[2]
		if ch.get("model_showcase") != null and Vector2(v[0], v[1]).distance_to(ModelShowcase.GALLERY_CENTER) < 320.0:
			ch.model_showcase.ensure_built()
		await _frames(35)
		var path := "%s_%d.png" % [_prefix, i]
		get_viewport().get_texture().get_image().save_png(path)
		print("saved ", path)
	get_tree().quit()
