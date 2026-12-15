extends Node
## Cheap offscreen game-view screenshot. Run (not headless, needs xvfb):
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 1280x720 --path . --script ... (as node in scene)
var frames := 0
var started := false
var out := "/workspace/awakening-game/screenshots/game_view.png"

func _process(_d: float) -> void:
	frames += 1
	if frames == 5 and not started:
		started = true
		GameState.new_game()
		SceneRouter.go_to_chapter("ch1")
	if frames == 240:
		Dialogue.auto_advance = false
		get_viewport().get_texture().get_image().save_png(out)
		print("saved ", out)
		get_tree().quit()
