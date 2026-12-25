extends CanvasLayer
## UI (autoload): HUD, party bars, objective, interact prompt, captions, dialogue box,
## touch controls, title cards, death overlay, pause menu and screen fades.

const TouchControlsScript := preload("res://ui/touch_controls.gd")
const DialogueBoxScript := preload("res://ui/dialogue_box.gd")

var hud: Control
var touch: TouchControlsScript
var dialogue_box: DialogueBoxScript
var hp_bar: ProgressBar
var stamina_bar: ProgressBar
var heat_bar: ProgressBar
var heat_fill: StyleBoxFlat
var party_box: VBoxContainer
var objective_label: Label
var prompt_label: Label
var caption_label: Label
var toast_label: Label
var title_root: Control
var title_label: Label
var subtitle_label: Label
var death_label: Label
var pause_panel: Control
var fade_rect: ColorRect
var _caption_t: float = 0.0
var _toast_t: float = 0.0
var _was_captured: bool = false
var _load_layer: CanvasLayer = null
var _load_root: Control = null
var _load_emblem: TextureRect = null
var _load_title: Label = null
var _load_status: Label = null
var _load_bar: ProgressBar = null
var _load_dots: Array[ColorRect] = []
var _load_t: float = 0.0
var _load_tween: Tween = null
var _hud_on: bool = false
var _scale_hud: HBoxContainer = null
var _scale_readout: Label = null
var _cam_btn: Button = null
var _speed_btn: Button = null
var _lookout_btn: Button = null
var _gallery_btn: Button = null
var _lookout_next_summit: bool = true
var _last_dist_i: int = -999999
var _last_elev_i: int = -999999
var _title_tween: Tween = null


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_build_loading_overlay()
	set_hud_visible(false)
	GameState.touch_mode_changed.connect(_on_touch_mode)


# ---------- building ----------	_build_loading_overlay()

func _place(c: Control, a: Vector4, o: Vector4) -> void:
	c.anchor_left = a.x
	c.anchor_top = a.y
	c.anchor_right = a.z
	c.anchor_bottom = a.w
	c.offset_left = o.x
	c.offset_top = o.y
	c.offset_right = o.z
	c.offset_bottom = o.w


func _label(text: String, font_size: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func make_bar(col: Color, bar_size: Vector2) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = bar_size
	b.show_percentage = false
	b.max_value = 100.0
	b.value = 100.0
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	bg.set_corner_radius_all(3)
	bg.border_color = Color(0.9, 0.75, 0.55, 0.35)
	bg.set_border_width_all(1)
	var fg := StyleBoxFlat.new()
	fg.bg_color = col
	fg.set_corner_radius_all(3)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	return b


func _build() -> void:
	hud = Control.new()
	hud.name = "HUD"
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud)
	_place(hud, Vector4(0, 0, 1, 1), Vector4.ZERO)

	var bars := VBoxContainer.new()
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars.add_theme_constant_override("separation", 4)
	hud.add_child(bars)
	_place(bars, Vector4(0, 0, 0, 0), Vector4(24, 16, 344, 120))
	bars.add_child(_label("GABRIEL", 17, Color(1.0, 0.86, 0.7)))
	hp_bar = make_bar(Color(0.78, 0.17, 0.12), Vector2(300, 18))
	bars.add_child(hp_bar)
	stamina_bar = make_bar(Color(0.86, 0.78, 0.36), Vector2(220, 7))
	bars.add_child(stamina_bar)
	heat_bar = make_bar(Color(1.0, 0.45, 0.1), Vector2(220, 7))
	heat_fill = heat_bar.get_theme_stylebox("fill") as StyleBoxFlat
	heat_bar.value = 0.0
	bars.add_child(heat_bar)

	party_box = VBoxContainer.new()
	party_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(party_box)
	_place(party_box, Vector4(0, 0, 0, 0), Vector4(24, 112, 284, 240))

	objective_label = _label("", 19, Color(1.0, 0.9, 0.72), HORIZONTAL_ALIGNMENT_RIGHT)
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.add_child(objective_label)
	_place(objective_label, Vector4(1, 0, 1, 0), Vector4(-480, 16, -24, 110))

	prompt_label = _label("", 22, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER)
	hud.add_child(prompt_label)
	_place(prompt_label, Vector4(0.5, 1, 0.5, 1), Vector4(-320, -255, 320, -215))

	caption_label = _label("", 21, Color(0.82, 0.9, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	caption_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.add_child(caption_label)
	_place(caption_label, Vector4(0.5, 1, 0.5, 1), Vector4(-460, -340, 460, -262))

	toast_label = _label("", 20, Color(1.0, 0.82, 0.5), HORIZONTAL_ALIGNMENT_CENTER)
	hud.add_child(toast_label)
	_place(toast_label, Vector4(0.5, 0, 0.5, 0), Vector4(-320, 74, 320, 110))

	# Compact Open-World Scale & Traversal HUD (top-right, free-roam testbed only)
	_scale_hud = HBoxContainer.new()
	_scale_hud.name = "ScaleTestHUD"
	_scale_hud.alignment = BoxContainer.ALIGNMENT_END
	_scale_hud.add_theme_constant_override("separation", 6)
	_scale_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_scale_hud)
	_place(_scale_hud, Vector4(1, 0, 1, 0), Vector4(-760, 14, -14, 56))

	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pbg := StyleBoxFlat.new()
	pbg.bg_color = Color(0.06, 0.06, 0.12, 0.72)
	pbg.border_color = Color(0.85, 0.65, 0.42, 0.55)
	pbg.set_border_width_all(1)
	pbg.set_corner_radius_all(14)
	pbg.content_margin_left = 12
	pbg.content_margin_right = 12
	pbg.content_margin_top = 4
	pbg.content_margin_bottom = 4
	pill.add_theme_stylebox_override("panel", pbg)
	_scale_readout = _label("Dist: 0 m  ·  Elev: 0 m", 15, Color(0.96, 0.90, 0.78))
	pill.add_child(_scale_readout)
	_scale_hud.add_child(pill)

	_cam_btn = _pill_button("1P", Color(0.14, 0.18, 0.28, 0.84))
	_cam_btn.custom_minimum_size = Vector2(64, 36)
	_cam_btn.pressed.connect(_on_toggle_camera_mode)
	_scale_hud.add_child(_cam_btn)

	_speed_btn = _pill_button("3× Speed", Color(0.14, 0.14, 0.24, 0.82))
	_speed_btn.pressed.connect(_on_toggle_scout_speed)
	_scale_hud.add_child(_speed_btn)

	_lookout_btn = _pill_button("Lookout", Color(0.26, 0.16, 0.10, 0.86))
	_lookout_btn.pressed.connect(_on_jump_lookout)
	_scale_hud.add_child(_lookout_btn)

	_gallery_btn = _pill_button("Gallery", Color(0.16, 0.24, 0.18, 0.88))
	_gallery_btn.pressed.connect(_on_jump_gallery)
	_scale_hud.add_child(_gallery_btn)
	_scale_hud.visible = _is_open_world_hud_allowed()

	dialogue_box = DialogueBoxScript.new()
	add_child(dialogue_box)

	touch = TouchControlsScript.new()
	touch.visible = false
	add_child(touch)

	title_root = Control.new()
	title_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title_root)
	_place(title_root, Vector4(0, 0, 1, 1), Vector4.ZERO)
	title_label = _label("", 46, Color(1.0, 0.85, 0.62), HORIZONTAL_ALIGNMENT_CENTER)
	title_root.add_child(title_label)
	_place(title_label, Vector4(0, 0.36, 1, 0.36), Vector4(0, -40, 0, 30))
	subtitle_label = _label("", 22, Color(0.8, 0.88, 0.92), HORIZONTAL_ALIGNMENT_CENTER)
	title_root.add_child(subtitle_label)
	_place(subtitle_label, Vector4(0, 0.36, 1, 0.36), Vector4(0, 36, 0, 70))
	title_root.modulate.a = 0.0

	death_label = _label("You fell.\nReturning to the last checkpoint...", 30, Color(1.0, 0.55, 0.45), HORIZONTAL_ALIGNMENT_CENTER)
	add_child(death_label)
	_place(death_label, Vector4(0, 0.4, 1, 0.4), Vector4(0, -40, 0, 60))
	death_label.visible = false

	pause_panel = _build_pause()
	add_child(pause_panel)
	pause_panel.visible = false

	fade_rect = ColorRect.new()
	fade_rect.color = Color(0, 0, 0, 0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade_rect)
	_place(fade_rect, Vector4(0, 0, 1, 1), Vector4.ZERO)


func _build_pause() -> Control:
	var root := ColorRect.new()
	root.color = Color(0, 0, 0, 0.55)
	_place(root, Vector4(0, 0, 1, 1), Vector4.ZERO)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.08, 0.95)
	sb.border_color = Color(0.8, 0.58, 0.32, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", sb)
	root.add_child(panel)
	_place(panel, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-330, -300, 330, 300))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	v.add_child(_label("PAUSED", 34, Color(1.0, 0.85, 0.62), HORIZONTAL_ALIGNMENT_CENTER))
	var resume := _button("Resume")
	resume.pressed.connect(func() -> void: set_paused(false))
	v.add_child(resume)
	var save := _button("Save game")
	save.pressed.connect(_on_save_pressed)
	v.add_child(save)
	var menu := _button("Quit to title")
	menu.pressed.connect(func() -> void: SceneRouter.go_to_menu())
	v.add_child(menu)
	var settings_btn := _button("Settings")
	settings_btn.pressed.connect(func() -> void: settings_panel.visible = true)
	v.add_child(settings_btn)
	var help := _label(CONTROLS_HELP, 13, Color(0.8, 0.82, 0.85), HORIZONTAL_ALIGNMENT_CENTER)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(help)
	settings_panel = _build_settings()
	root.add_child(settings_panel)
	settings_panel.visible = false
	return root


const CONTROLS_HELP := "Desktop: WASD move - mouse look - Left click attack - Q fire - Space jump - Shift/C dodge - F/E use - Tab or middle mouse lock-on - mouse wheel or R switch target - Esc pause\nPhone: left thumb MOVE stick - drag right side to look - ATK / JUMP / FIRE / DODGE / USE - LOCK and SWITCH (or flick sideways on the right while locked)\nGamepad: left stick move - right stick look - A jump - X attack - Y fire - B dodge - RB use - R3 lock-on, flick right stick to switch - Start pause"

var settings_panel: Control
var _sens_label: Label
var _music_label: Label


func _build_settings() -> Control:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	_place(root, Vector4(0, 0, 1, 1), Vector4.ZERO)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	root.add_child(dim)
	_place(dim, Vector4(0, 0, 1, 1), Vector4.ZERO)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.08, 0.97)
	sb.border_color = Color(0.8, 0.58, 0.32, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", sb)
	root.add_child(panel)
	_place(panel, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-300, -300, 300, 300))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	v.add_child(_label("SETTINGS", 30, Color(1.0, 0.85, 0.62), HORIZONTAL_ALIGNMENT_CENTER))
	_sens_label = _label("", 20, Color(0.9, 0.92, 0.95), HORIZONTAL_ALIGNMENT_LEFT)
	v.add_child(_sens_label)
	var sl := HSlider.new()
	sl.min_value = 0.3
	sl.max_value = 2.5
	sl.step = 0.05
	sl.custom_minimum_size = Vector2(0, 40)
	sl.value = float(GameState.settings.get("mouse_sensitivity", 1.0))
	sl.value_changed.connect(_on_sens_changed)
	v.add_child(sl)
	_on_sens_label(sl.value)
	var inv := CheckButton.new()
	inv.text = "Invert look up/down"
	inv.add_theme_font_size_override("font_size", 20)
	inv.button_pressed = bool(GameState.settings.get("invert_y", false))
	inv.toggled.connect(func(on: bool) -> void:
		GameState.settings["invert_y"] = on
		GameState.save_settings())
	v.add_child(inv)
	var gq := OptionButton.new()
	gq.add_theme_font_size_override("font_size", 20)
	gq.add_item("Graphics: High (shadows, glow)")
	gq.add_item("Graphics: Low (faster on phones)")
	gq.custom_minimum_size = Vector2(0, 48)
	gq.selected = 1 if str(GameState.settings.get("graphics", "high")) == "low" else 0
	gq.item_selected.connect(func(i: int) -> void:
		GameState.settings["graphics"] = "low" if i == 1 else "high"
		GameState.save_settings())
	v.add_child(gq)
	_music_label = _label("", 20, Color(0.9, 0.92, 0.95), HORIZONTAL_ALIGNMENT_LEFT)
	v.add_child(_music_label)
	var msl := HSlider.new()
	msl.min_value = 0.0
	msl.max_value = 1.0
	msl.step = 0.05
	msl.custom_minimum_size = Vector2(0, 40)
	msl.value = float(GameState.settings.get("music_volume", 1.0))
	msl.value_changed.connect(_on_music_changed)
	v.add_child(msl)
	_on_music_label(msl.value)
	var back := _button("Back")
	back.pressed.connect(func() -> void: settings_panel.visible = false)
	v.add_child(back)
	root.visibility_changed.connect(func() -> void:
		if root.visible:
			sl.set_value_no_signal(float(GameState.settings.get("mouse_sensitivity", 1.0)))
			_on_sens_label(sl.value)
			msl.set_value_no_signal(float(GameState.settings.get("music_volume", 1.0)))
			_on_music_label(msl.value)
			inv.set_pressed_no_signal(bool(GameState.settings.get("invert_y", false)))
			gq.selected = 1 if str(GameState.settings.get("graphics", "high")) == "low" else 0)
	return root


func _on_music_changed(v: float) -> void:
	GameState.settings["music_volume"] = v
	_on_music_label(v)
	var mp := get_node_or_null("/root/MusicPlayer")
	if mp != null and mp.has_method("set_music_volume"):
		mp.call("set_music_volume", v)
	GameState.save_settings()


func _on_music_label(v: float) -> void:
	if _music_label != null:
		_music_label.text = "Music volume: %d%%" % int(round(v * 100.0))


func _on_sens_label(v: float) -> void:
	_sens_label.text = "Look sensitivity: %.2f" % v


func _on_sens_changed(v: float) -> void:
	GameState.settings["mouse_sensitivity"] = v
	GameState.settings["touch_look_sensitivity"] = v
	_on_sens_label(v)
	GameState.save_settings()


func _is_open_world_hud_allowed() -> bool:
	var args := OS.get_cmdline_user_args()
	return not ("--smoke" in args or "--touchtest" in args or "--colcheck" in args)


func _pill_button(text: String, bg_col: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(96, 36)
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", Color(1.0, 0.93, 0.82))
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = Color(0.95, 0.68, 0.38, 0.7)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	b.add_theme_stylebox_override("normal", sb)
	var hb := sb.duplicate() as StyleBoxFlat
	hb.bg_color = bg_col.lightened(0.15)
	b.add_theme_stylebox_override("hover", hb)
	b.add_theme_stylebox_override("pressed", hb)
	b.pressed.connect(func() -> void: AudioManager.play_ui("click"))
	return b


func _on_toggle_camera_mode() -> void:
	var ch := GameState.chapter as ChapterBase
	if ch == null or ch.camera_rig == null:
		return
	var is_1p: bool = ch.camera_rig.toggle_first_person()
	toast("First-Person View (1P)" if is_1p else "Third-Person View (3P)", 1.6)


func sync_camera_mode(is_1p: bool) -> void:
	if _cam_btn == null:
		return
	_cam_btn.text = "3P" if is_1p else "1P"
	var sb := _cam_btn.get_theme_stylebox("normal") as StyleBoxFlat
	if sb != null:
		sb.bg_color = Color(0.24, 0.48, 0.62, 0.92) if is_1p else Color(0.14, 0.18, 0.28, 0.84)


func _on_toggle_scout_speed() -> void:
	var p := GameState.player as Player
	if p == null:
		return
	var fast := p.speed_mult < 2.0
	p.speed_mult = 3.0 if fast else 1.0
	if _speed_btn != null:
		_speed_btn.text = "3× ON" if fast else "3× Speed"
		var sb := _speed_btn.get_theme_stylebox("normal") as StyleBoxFlat
		if sb != null:
			sb.bg_color = Color(0.75, 0.38, 0.12, 0.92) if fast else Color(0.14, 0.14, 0.24, 0.82)
	toast("Scout Speed: 3×" if fast else "Normal Speed: 1×", 1.8)


func _on_jump_lookout() -> void:
	var ch := GameState.chapter
	if ch != null and ch.has_method("jump_to_lookout"):
		ch.call("jump_to_lookout", _lookout_next_summit)
		toast("Central Lookout Summit (52 m)" if _lookout_next_summit else "Lookout Trailhead Base", 2.2)
		_lookout_next_summit = not _lookout_next_summit
		if _lookout_btn != null:
			_lookout_btn.text = "Lookout" if _lookout_next_summit else "Trailhead"


func _on_jump_gallery() -> void:
	var ch := GameState.chapter
	if ch != null and ch.has_method("jump_to_gallery"):
		var n: int = int(ch.call("jump_to_gallery"))
		toast("Model Gallery (%d models) — walk or zoom in 1P" % n, 2.8)


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(300, 52)
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(func() -> void: AudioManager.play_ui("click"))
	return b


# ---------- public API ----------
func set_hud_visible(on: bool) -> void:
	_hud_on = on
	hud.visible = on
	touch.visible = on and GameState.touch_mode
	if not on:
		touch.release_all()
		hide_prompt()
		dialogue_box.hide_box()
		caption_label.text = ""


func _on_touch_mode(_on: bool) -> void:
	touch.visible = _hud_on and GameState.touch_mode
	if not touch.visible:
		touch.release_all()


func update_player(p: Actor) -> void:
	hp_bar.max_value = p.max_hp
	hp_bar.value = p.hp
	var stamina: float = p.get("stamina")
	var heat: float = p.get("heat")
	var over: bool = p.get("overheated")
	stamina_bar.value = stamina
	heat_bar.value = heat
	heat_fill.bg_color = Color(1.0, 0.15, 0.05) if over else Color(1.0, 0.45, 0.1)
	if _scale_hud != null and _scale_hud.visible and _scale_readout != null:
		var di := int(round(Vector2(p.global_position.x, p.global_position.z - 6.0).length()))
		var ei := int(round(p.global_position.y))
		if di != _last_dist_i or ei != _last_elev_i:
			_last_dist_i = di
			_last_elev_i = ei
			_scale_readout.text = "Dist: %d m  ·  Elev: %d m" % [di, ei]


func clear_party() -> void:
	for c in party_box.get_children():
		c.queue_free()


func register_party_member(a: Actor) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := _label(a.display_name, 15, Color(0.85, 0.92, 0.95))
	l.custom_minimum_size = Vector2(64, 0)
	row.add_child(l)
	var bar := make_bar(Color(0.35, 0.75, 0.45), Vector2(150, 10))
	bar.max_value = a.max_hp
	bar.value = a.hp
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	party_box.add_child(row)
	a.hp_changed.connect(_on_party_hp.bind(bar))
	a.tree_exiting.connect(row.queue_free)


func _on_party_hp(h: float, m: float, bar: ProgressBar) -> void:
	if is_instance_valid(bar):
		bar.max_value = m
		bar.value = h


func set_objective(text: String) -> void:
	objective_label.text = ("Objective: " + text) if text != "" else ""


func show_prompt(text: String) -> void:
	var key := "[USE]" if GameState.touch_mode else "[F]"
	prompt_label.text = key + "  " + text


func hide_prompt() -> void:
	if prompt_label:
		prompt_label.text = ""


func show_caption(text: String, secs: float = 3.0) -> void:
	caption_label.text = text
	_caption_t = secs


func toast(text: String, secs: float = 2.5) -> void:
	toast_label.text = text
	_toast_t = secs
	AudioManager.play_ui("toast_chime")


func show_title_card(title: String, subtitle: String) -> void:
	title_label.text = title
	subtitle_label.text = subtitle
	if _title_tween:
		_title_tween.kill()
	_title_tween = create_tween()
	_title_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_title_tween.tween_property(title_root, "modulate:a", 1.0, 0.6)
	_title_tween.tween_interval(2.4)
	_title_tween.tween_property(title_root, "modulate:a", 0.0, 0.9)


func show_death(on: bool) -> void:
	death_label.visible = on


func fade_to(alpha: float, dur: float) -> void:
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(fade_rect, "color:a", alpha, dur)
	await tw.finished


func set_paused(p: bool) -> void:
	get_tree().paused = p
	pause_panel.visible = p
	if not p and settings_panel != null:
		settings_panel.visible = false
	if p:
		touch.release_all()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_was_captured = false
	elif _hud_on and not GameState.touch_mode and not OS.has_feature("headless"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_save_pressed() -> void:
	var ok := SaveManager.save_slot(1, GameState.to_save_dict())
	toast("Game saved" if ok else "Save failed")


func _process(delta: float) -> void:
	if _load_layer != null and _load_layer.visible:
		_load_t += delta
		if _load_emblem != null:
			var s := 1.0 + 0.04 * sin(_load_t * 3.2)
			_load_emblem.scale = Vector2(s, s)
		for i in _load_dots.size():
			var d := _load_dots[i]
			var phase := fmod(_load_t * 3.8 - float(i) * 0.45, TAU)
			var pulse := 0.35 + 0.65 * maxf(0.0, sin(phase))
			d.color = Color(1.0, 0.72, 0.30, pulse)
	if _caption_t > 0.0:
		_caption_t -= delta
		if _caption_t <= 0.0:
			caption_label.text = ""
	if _toast_t > 0.0:
		_toast_t -= delta
		if _toast_t <= 0.0:
			toast_label.text = ""
	if not _hud_on or SceneRouter.busy:
		_was_captured = false
		return
	if Input.is_action_just_pressed("pause"):
		set_paused(not get_tree().paused)
		return
	# On the web the browser eats Esc and just drops pointer lock: treat that as pause.
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if _was_captured and not captured and not get_tree().paused and not GameState.touch_mode:
		set_paused(true)
	_was_captured = captured


func _build_loading_overlay() -> void:
	_load_layer = CanvasLayer.new()
	_load_layer.layer = 110
	_load_layer.visible = false
	add_child(_load_layer)
	_load_root = Control.new()
	_load_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_load_layer.add_child(_load_root)
	_load_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var grad := Gradient.new()
	grad.set_color(0, Color(0.045, 0.038, 0.095, 1.0))
	grad.set_color(1, Color(0.145, 0.088, 0.215, 1.0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0.5, 0.0)
	gt.fill_to = Vector2(0.5, 1.0)
	gt.width = 16
	gt.height = 64
	var bg := TextureRect.new()
	bg.texture = gt
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_load_root.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_load_root.add_child(center)
	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	center.add_child(vbox)
	var emb_wrap := CenterContainer.new()
	emb_wrap.custom_minimum_size = Vector2(180, 180)
	vbox.add_child(emb_wrap)
	_load_emblem = TextureRect.new()
	if ResourceLoader.exists("res://assets/ui/app_icon_fg.png"):
		_load_emblem.texture = load("res://assets/ui/app_icon_fg.png")
	_load_emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_load_emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_load_emblem.custom_minimum_size = Vector2(168, 168)
	_load_emblem.pivot_offset = Vector2(84, 84)
	emb_wrap.add_child(_load_emblem)
	_load_title = Label.new()
	_load_title.text = "AWAKENING OF THE FLAME"
	_load_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_load_title.add_theme_font_size_override("font_size", 36)
	_load_title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.54))
	vbox.add_child(_load_title)
	var sub := Label.new()
	sub.text = "BOOK I  •  ASHES OF THE OUTLANDER"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 15)
	sub.add_theme_color_override("font_color", Color(0.76, 0.72, 0.88, 0.9))
	vbox.add_child(sub)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 10)
	vbox.add_child(sp)
	_load_bar = ProgressBar.new()
	_load_bar.custom_minimum_size = Vector2(460, 14)
	_load_bar.min_value = 0.0
	_load_bar.max_value = 100.0
	_load_bar.value = 10.0
	_load_bar.show_percentage = false
	var sb_bg := StyleBoxFlat.new()
	sb_bg.bg_color = Color(0.11, 0.09, 0.19, 0.95)
	sb_bg.border_color = Color(0.55, 0.38, 0.22, 0.7)
	sb_bg.set_border_width_all(1)
	sb_bg.set_corner_radius_all(7)
	var sb_fill := StyleBoxFlat.new()
	sb_fill.bg_color = Color(0.98, 0.58, 0.20, 1.0)
	sb_fill.set_corner_radius_all(6)
	_load_bar.add_theme_stylebox_override("background", sb_bg)
	_load_bar.add_theme_stylebox_override("fill", sb_fill)
	vbox.add_child(_load_bar)
	var dot_row := HBoxContainer.new()
	dot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	dot_row.add_theme_constant_override("separation", 10)
	vbox.add_child(dot_row)
	_load_dots.clear()
	for i in 5:
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(8, 8)
		dot.color = Color(1.0, 0.72, 0.30, 0.5)
		dot_row.add_child(dot)
		_load_dots.append(dot)
	_load_status = Label.new()
	_load_status.text = "Loading..."
	_load_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_load_status.add_theme_font_size_override("font_size", 18)
	_load_status.add_theme_color_override("font_color", Color(0.93, 0.88, 0.80))
	vbox.add_child(_load_status)


func show_loading(title: String = "AWAKENING OF THE FLAME", status: String = "Loading...", progress: float = 0.08) -> void:
	if _load_layer == null:
		return
	if _load_tween:
		_load_tween.kill()
		_load_tween = null
	_load_title.text = title
	_load_status.text = status
	_load_bar.value = clampf(progress * 100.0, 0.0, 100.0)
	_load_root.modulate.a = 1.0
	_load_layer.visible = true


func update_loading(status: String, progress: float) -> void:
	if _load_layer == null:
		return
	_load_status.text = status
	_load_bar.value = clampf(progress * 100.0, 0.0, 100.0)


func hide_loading(fade_dur: float = 0.35) -> void:
	if _load_layer == null or not _load_layer.visible:
		return
	if _load_tween:
		_load_tween.kill()
	if fade_dur <= 0.01:
		_load_layer.visible = false
		_load_root.modulate.a = 1.0
		return
	_load_tween = create_tween()
	_load_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_load_tween.tween_property(_load_root, "modulate:a", 0.0, fade_dur)
	await _load_tween.finished
	_load_layer.visible = false
	_load_root.modulate.a = 1.0
