extends Control
## Title screen: Continue / New Game / Chapter select.
## Headless smoke test: godot --headless --path . -- --smoke


func _ready() -> void:
	UI.set_hud_visible(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build()
	if "--smoke" in OS.get_cmdline_user_args():
		var s: Node = (load("res://tools/smoke_test.gd") as Script).new()
		get_tree().root.add_child.call_deferred(s)
	elif "--touchtest" in OS.get_cmdline_user_args():
		var tt: Node = (load("res://tools/touch_test.gd") as Script).new()
		get_tree().root.add_child.call_deferred(tt)
	elif "--colcheck" in OS.get_cmdline_user_args():
		var cc: Node = (load("res://tools/check_collisions.gd") as Script).new()
		get_tree().root.add_child.call_deferred(cc)
	elif "--shot" in OS.get_cmdline_user_args():
		var sh: Node = (load("res://tools/shot_game.gd") as Script).new()
		get_tree().root.add_child.call_deferred(sh)


func _build() -> void:
	var g := Gradient.new()
	g.set_color(0, Color(0.02, 0.05, 0.07))
	g.set_color(1, Color(0.17, 0.07, 0.03))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 8
	gt.height = 64
	var bg := TextureRect.new()
	bg.texture = gt
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var embers := CPUParticles2D.new()
	embers.amount = 60
	embers.lifetime = 6.0
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = Vector2(700, 10)
	embers.direction = Vector2(0, -1)
	embers.spread = 20.0
	embers.gravity = Vector2(0, -12)
	embers.initial_velocity_min = 20.0
	embers.initial_velocity_max = 60.0
	embers.scale_amount_min = 1.5
	embers.scale_amount_max = 3.5
	embers.color = Color(1.0, 0.55, 0.2, 0.8)
	embers.position = Vector2(640, 740)
	add_child(embers)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 12)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(v)
	v.add_child(_label("AWAKENING OF THE FLAME", 54, Color(1.0, 0.8, 0.55)))
	v.add_child(_label("Book I - Ashes of the Outlander", 24, Color(0.78, 0.88, 0.9)))
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 24)
	v.add_child(spacer)
	var save := SaveManager.load_slot(1)
	var cont := _button("Continue")
	if save.is_empty():
		cont.disabled = true
	else:
		var info := SceneRouter.chapter_info(str(save.get("chapter", "ch1")))
		cont.text = "Continue - " + str(info.get("title", "saved game"))
		cont.pressed.connect(_on_continue.bind(save))
	v.add_child(cont)
	var ng := _button("New Game")
	ng.pressed.connect(_on_new_game)
	v.add_child(ng)
	for id in ["ch1", "ch2"]:
		var b := _button("Chapter select: " + str(SceneRouter.chapter_info(id).get("title", id)))
		b.add_theme_font_size_override("font_size", 16)
		b.custom_minimum_size = Vector2(420, 38)
		b.pressed.connect(_on_chapter.bind(id))
		v.add_child(b)
	var gal := _button("Model Gallery (new models)")
	gal.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/model_gallery.tscn"))
	v.add_child(gal)
	var hint := _label("M1 playable build. Desktop: WASD + mouse, Space jump, Shift dodge, Q fire, Tab lock-on, F use. Phone: landscape, on-screen controls.", 14, Color(0.7, 0.72, 0.75))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(700, 0)
	v.add_child(hint)


func _label(text: String, font_size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return l


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(420, 54)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 22)
	return b


func _on_continue(save: Dictionary) -> void:
	GameState.from_save_dict(save)
	SceneRouter.go_to_chapter(GameState.chapter_id, GameState.checkpoint_id)


func _on_new_game() -> void:
	GameState.new_game()
	SceneRouter.go_to_chapter("ch1")


func _on_chapter(id: String) -> void:
	GameState.new_game()
	if id == "ch2":
		for f in ["ch1_woke", "aeryn_rescued", "met_will_elira", "ch1_complete"]:
			GameState.set_flag(f)
	SceneRouter.go_to_chapter(id)
