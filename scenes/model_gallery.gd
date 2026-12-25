extends Node3D
## Model Gallery (v0.9.1 test build): shows the newest models one at a time on a turntable.
## Touch: Prev / Next buttons, drag to rotate, pinch to zoom. Auto-rotate toggle.

const ENTRIES := [
	{"name": "Gabriel (player, current)", "tag": "", "path": "res://assets/characters/gabriel/gabriel.glb", "anim": "Idle"},
	{"name": "Rift Stalker v4", "tag": "", "path": "res://assets/creatures/rift_stalker/rift_stalker.glb", "anim": "Prowl"},
	{"name": "Mire Leech Stalker", "tag": "", "path": "res://assets/gallery/mire_leech_stalker.glb", "anim": ""},
	{"name": "Shadow Mastiff", "tag": "WIP", "path": "res://assets/gallery/shadow_mastiff_wip.glb", "anim": ""},
	{"name": "Cultist Shadow Acolyte", "tag": "WIP", "path": "res://assets/gallery/cultist_shadow_acolyte_wip.glb", "anim": ""},
	{"name": "Staggering Griffin Tavern v5.5", "tag": "WIP", "path": "res://assets/lib/hero/staggering_griffin/tavern_v5.glb", "anim": ""},
	{"name": "Crystalline Data Slate", "tag": "CH10", "path": "res://assets/gallery/rip/ch10_crystalline_data_slate/ch10_crystalline_data_slate.glb", "anim": ""},
	{"name": "Evaluation Chamber Emitter", "tag": "CH10", "path": "res://assets/gallery/rip/ch10_evaluation_chamber_emitter/ch10_evaluation_chamber_emitter.glb", "anim": ""},
	{"name": "Guest Quarters Room", "tag": "CH10", "path": "res://assets/gallery/rip/ch10_guest_quarters_room/ch10_guest_quarters_room.glb", "anim": ""},
	{"name": "Vanguard Council Dais", "tag": "CH10", "path": "res://assets/gallery/rip/ch10_vanguard_council_dais/ch10_vanguard_council_dais.glb", "anim": ""},
	{"name": "Brass Banshee Construct", "tag": "CH11", "path": "res://assets/gallery/rip/ch11_brass_banshee_construct/ch11_brass_banshee_construct.glb", "anim": ""},
	{"name": "Clockmaw Elevator Cage", "tag": "CH11", "path": "res://assets/gallery/rip/ch11_clockmaw_elevator_cage/ch11_clockmaw_elevator_cage.glb", "anim": ""},
	{"name": "Rift Containment Cylinder", "tag": "CH11", "path": "res://assets/gallery/rip/ch11_rift_containment_cylinder/ch11_rift_containment_cylinder.glb", "anim": ""},
	{"name": "Archive Log Pedestal", "tag": "CH12", "path": "res://assets/gallery/rip/ch12_archive_log_pedestal/ch12_archive_log_pedestal.glb", "anim": ""},
	{"name": "Corroded Conduit Bracket", "tag": "CH12", "path": "res://assets/gallery/rip/ch12_corroded_conduit_bracket/ch12_corroded_conduit_bracket.glb", "anim": ""},
	{"name": "Silvanus Command Bunker", "tag": "CH13", "path": "res://assets/gallery/rip/ch13_silvanus_command_bunker/ch13_silvanus_command_bunker.glb", "anim": ""},
	{"name": "Silvanus Triage Tent", "tag": "CH13", "path": "res://assets/gallery/rip/ch13_silvanus_triage_tent/ch13_silvanus_triage_tent.glb", "anim": ""},
	{"name": "Six Wheeled Vanguard Carrier", "tag": "CH13", "path": "res://assets/gallery/rip/ch13_six_wheeled_vanguard_carrier/ch13_six_wheeled_vanguard_carrier.glb", "anim": ""},
	{"name": "Aeryn Ley Scanner", "tag": "CH1", "path": "res://assets/gallery/rip/ch1_aeryn_ley_scanner/ch1_aeryn_ley_scanner.glb", "anim": ""},
	{"name": "Elira Spun Glass Staff", "tag": "CH1", "path": "res://assets/gallery/rip/ch1_elira_spun_glass_staff/ch1_elira_spun_glass_staff.glb", "anim": ""},
	{"name": "Four Dragon Circle Assembly", "tag": "CH1", "path": "res://assets/gallery/rip/ch1_four_dragon_circle_assembly/ch1_four_dragon_circle_assembly.glb", "anim": ""},
	{"name": "Geometric Ley Outcrop", "tag": "CH1", "path": "res://assets/gallery/rip/ch1_geometric_ley_outcrop/ch1_geometric_ley_outcrop.glb", "anim": ""},
	{"name": "Glowing Bark Tree", "tag": "CH1", "path": "res://assets/gallery/rip/ch1_glowing_bark_tree/ch1_glowing_bark_tree.glb", "anim": ""},
	{"name": "Impossible Blossom Shrub", "tag": "CH1", "path": "res://assets/gallery/rip/ch1_impossible_blossom_shrub/ch1_impossible_blossom_shrub.glb", "anim": ""},
	{"name": "Leaky Ley Pylon Span", "tag": "CH1", "path": "res://assets/gallery/rip/ch1_leaky_ley_pylon_span/ch1_leaky_ley_pylon_span.glb", "anim": ""},
	{"name": "Ley Relay Substation", "tag": "CH1", "path": "res://assets/gallery/rip/ch1_ley_relay_substation/ch1_ley_relay_substation.glb", "anim": ""},
	{"name": "Metallic Stream Crossing", "tag": "CH1", "path": "res://assets/gallery/rip/ch1_metallic_stream_crossing/ch1_metallic_stream_crossing.glb", "anim": ""},
	{"name": "Reyes Fabrication Shop Interior", "tag": "CH1", "path": "res://assets/gallery/rip/ch1_reyes_fabrication_shop_interior/ch1_reyes_fabrication_shop_interior.glb", "anim": ""},
	{"name": "Six Legged Moss Critter", "tag": "CH1", "path": "res://assets/gallery/rip/ch1_six_legged_moss_critter/ch1_six_legged_moss_critter.glb", "anim": ""},
	{"name": "Vanguard Waypoint Shelter", "tag": "CH1", "path": "res://assets/gallery/rip/ch1_vanguard_waypoint_shelter/ch1_vanguard_waypoint_shelter.glb", "anim": ""},
	{"name": "Waypoint Ley Node", "tag": "CH1", "path": "res://assets/gallery/rip/ch1_waypoint_ley_node/ch1_waypoint_ley_node.glb", "anim": ""},
	{"name": "Will Wrist Telemetry Gauge", "tag": "CH1", "path": "res://assets/gallery/rip/ch1_will_wrist_telemetry_gauge/ch1_will_wrist_telemetry_gauge.glb", "anim": ""},
	{"name": "Crystal Mosaic Shrub Cluster", "tag": "CH2", "path": "res://assets/gallery/rip/ch2_crystal_mosaic_shrub_cluster/ch2_crystal_mosaic_shrub_cluster.glb", "anim": ""},
	{"name": "Giant Ley Canopy Tree", "tag": "CH2", "path": "res://assets/gallery/rip/ch2_giant_ley_canopy_tree/ch2_giant_ley_canopy_tree.glb", "anim": ""},
	{"name": "Kappa9 Barracks Bunkhouse", "tag": "CH2", "path": "res://assets/gallery/rip/ch2_kappa9_barracks_bunkhouse/ch2_kappa9_barracks_bunkhouse.glb", "anim": ""},
	{"name": "Kappa9 Guardhouse", "tag": "CH2", "path": "res://assets/gallery/rip/ch2_kappa9_guardhouse/ch2_kappa9_guardhouse.glb", "anim": ""},
	{"name": "Leyhorn Elk", "tag": "CH2", "path": "res://assets/gallery/rip/ch2_leyhorn_elk/ch2_leyhorn_elk.glb", "anim": ""},
	{"name": "Vanguard Id Pedestal", "tag": "CH2", "path": "res://assets/gallery/rip/ch2_vanguard_id_pedestal/ch2_vanguard_id_pedestal.glb", "anim": ""},
	{"name": "Corrupted Echo Construct", "tag": "CH3", "path": "res://assets/gallery/rip/ch3_corrupted_echo_construct/ch3_corrupted_echo_construct.glb", "anim": ""},
	{"name": "Echo Engine Control Booth", "tag": "CH3", "path": "res://assets/gallery/rip/ch3_echo_engine_control_booth/ch3_echo_engine_control_booth.glb", "anim": ""},
	{"name": "Echo Engine Wyrmling", "tag": "CH3", "path": "res://assets/gallery/rip/ch3_echo_engine_wyrmling/ch3_echo_engine_wyrmling.glb", "anim": ""},
	{"name": "Emergency Strobe Beacon", "tag": "CH3", "path": "res://assets/gallery/rip/ch3_emergency_strobe_beacon/ch3_emergency_strobe_beacon.glb", "anim": ""},
	{"name": "Damaged Rampart Turret", "tag": "CH4", "path": "res://assets/gallery/rip/ch4_damaged_rampart_turret/ch4_damaged_rampart_turret.glb", "anim": ""},
	{"name": "Kappa9 Breached Wall Section", "tag": "CH4", "path": "res://assets/gallery/rip/ch4_kappa9_breached_wall_section/ch4_kappa9_breached_wall_section.glb", "anim": ""},
	{"name": "Vanguard Security Drone", "tag": "CH4", "path": "res://assets/gallery/rip/ch4_vanguard_security_drone/ch4_vanguard_security_drone.glb", "anim": ""},
	{"name": "Voltstalker Sentinel", "tag": "CH4", "path": "res://assets/gallery/rip/ch4_voltstalker_sentinel/ch4_voltstalker_sentinel.glb", "anim": ""},
	{"name": "Cultist Parchment Map Table", "tag": "CH5", "path": "res://assets/gallery/rip/ch5_cultist_parchment_map_table/ch5_cultist_parchment_map_table.glb", "anim": ""},
	{"name": "Kappa9 Command Bunker", "tag": "CH5", "path": "res://assets/gallery/rip/ch5_kappa9_command_bunker/ch5_kappa9_command_bunker.glb", "anim": ""},
	{"name": "Kappa9 Infirmary Ward", "tag": "CH5", "path": "res://assets/gallery/rip/ch5_kappa9_infirmary_ward/ch5_kappa9_infirmary_ward.glb", "anim": ""},
	{"name": "Mire Bog Lantern Post", "tag": "CH6", "path": "res://assets/gallery/rip/ch6_mire_bog_lantern_post/ch6_mire_bog_lantern_post.glb", "anim": ""},
	{"name": "Vanguard Grav Pallet", "tag": "CH6", "path": "res://assets/gallery/rip/ch6_vanguard_grav_pallet/ch6_vanguard_grav_pallet.glb", "anim": ""},
	{"name": "Bound Spectral Entity", "tag": "CH7", "path": "res://assets/gallery/rip/ch7_bound_spectral_entity/ch7_bound_spectral_entity.glb", "anim": ""},
	{"name": "Cracked Reliquary Chest", "tag": "CH7", "path": "res://assets/gallery/rip/ch7_cracked_reliquary_chest/ch7_cracked_reliquary_chest.glb", "anim": ""},
	{"name": "Monastery Crypt Stairwell", "tag": "CH7", "path": "res://assets/gallery/rip/ch7_monastery_crypt_stairwell/ch7_monastery_crypt_stairwell.glb", "anim": ""},
	{"name": "Monastery Gatehouse Ruin", "tag": "CH7", "path": "res://assets/gallery/rip/ch7_monastery_gatehouse_ruin/ch7_monastery_gatehouse_ruin.glb", "anim": ""},
	{"name": "Gearhollow Station Pavilion", "tag": "CH9", "path": "res://assets/gallery/rip/ch9_gearhollow_station_pavilion/ch9_gearhollow_station_pavilion.glb", "anim": ""},
	{"name": "Vanguard Arcane Railcar", "tag": "CH9", "path": "res://assets/gallery/rip/ch9_vanguard_arcane_railcar/ch9_vanguard_arcane_railcar.glb", "anim": ""},
]

var idx := 0
var pivot: Node3D
var cam: Camera3D
var current: Node3D = null
var anim_player: AnimationPlayer = null
var anim_list: Array[String] = []
var anim_i := 0
var auto_rotate := true
var yaw := 0.6
var pitch := 0.18
var zoom := 1.0
var radius := 1.0
var center := Vector3.ZERO
var base_dist := 3.0
var dragging := false
var touches: Dictionary = {}
var pinch_start := 0.0
var zoom_start := 1.0

var name_label: Label
var tag_label: Label
var counter_label: Label
var anim_btn: Button
var auto_btn: Button


func _ready() -> void:
	UI.set_hud_visible(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_stage()
	_build_ui()
	var args := OS.get_cmdline_user_args()
	var gi := args.find("--gallery")
	if gi >= 0 and gi + 1 < args.size() and args[gi + 1].is_valid_int():
		idx = clampi(int(args[gi + 1]), 0, ENTRIES.size() - 1)
	_show(idx)
	if "--shotgal" in args:
		_shots()


func _build_stage() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var pm := ProceduralSkyMaterial.new()
	pm.sky_top_color = Color(0.16, 0.18, 0.22)
	pm.sky_horizon_color = Color(0.36, 0.32, 0.30)
	pm.ground_bottom_color = Color(0.08, 0.07, 0.07)
	pm.ground_horizon_color = Color(0.30, 0.27, 0.25)
	sky.sky_material = pm
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, -35, 0)
	key.light_energy = 1.4
	key.light_color = Color(1.0, 0.95, 0.88)
	key.shadow_enabled = true
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 140, 0)
	fill.light_energy = 0.55
	fill.light_color = Color(0.75, 0.82, 0.95)
	add_child(fill)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-30, 200, 0)
	rim.light_energy = 0.6
	add_child(rim)
	pivot = Node3D.new()
	add_child(pivot)
	var ground := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 3.2
	cyl.bottom_radius = 3.2
	cyl.height = 0.06
	cyl.radial_segments = 48
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.16, 0.15, 0.14)
	gm.roughness = 0.9
	cyl.material = gm
	ground.mesh = cyl
	ground.position.y = -0.03
	add_child(ground)
	cam = Camera3D.new()
	cam.fov = 45.0
	add_child(cam)
	cam.current = true


func _btn(text: String, size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.add_theme_font_size_override("font_size", 26)
	b.focus_mode = Control.FOCUS_NONE
	return b


func _lbl(size: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var top := VBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_top = 12
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	name_label = _lbl(36, Color(1.0, 0.82, 0.55))
	top.add_child(name_label)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(row)
	counter_label = _lbl(20, Color(0.8, 0.82, 0.85))
	row.add_child(counter_label)
	tag_label = _lbl(22, Color(1.0, 0.45, 0.3))
	row.add_child(tag_label)

	var back := _btn("< Menu", Vector2(170, 70))
	back.set_anchors_preset(Control.PRESET_TOP_LEFT)
	back.position = Vector2(16, 16)
	back.pressed.connect(_back)
	root.add_child(back)

	var prev := _btn("<  Prev", Vector2(200, 96))
	prev.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	prev.anchor_top = 0.5
	prev.anchor_bottom = 0.5
	prev.position = Vector2(16, -48)
	prev.pressed.connect(func() -> void: _show(idx - 1))
	root.add_child(prev)
	var next := _btn("Next  >", Vector2(200, 96))
	next.anchor_left = 1.0
	next.anchor_right = 1.0
	next.anchor_top = 0.5
	next.anchor_bottom = 0.5
	next.offset_left = -216
	next.offset_right = -16
	next.offset_top = -48
	next.offset_bottom = 48
	next.pressed.connect(func() -> void: _show(idx + 1))
	root.add_child(next)

	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 18)
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -90
	bottom.offset_bottom = -14
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom)
	auto_btn = _btn("Auto-rotate: ON", Vector2(250, 72))
	auto_btn.pressed.connect(func() -> void:
		auto_rotate = not auto_rotate
		auto_btn.text = "Auto-rotate: " + ("ON" if auto_rotate else "OFF"))
	bottom.add_child(auto_btn)
	anim_btn = _btn("Animation", Vector2(250, 72))
	anim_btn.pressed.connect(_next_anim)
	bottom.add_child(anim_btn)
	var reset := _btn("Reset view", Vector2(200, 72))
	reset.pressed.connect(_reset_view)
	bottom.add_child(reset)
	var hint := _lbl(16, Color(0.75, 0.77, 0.8))
	hint.text = "Drag to rotate  -  pinch to zoom"
	hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -116
	hint.offset_bottom = -92
	root.add_child(hint)


func _back() -> void:
	SceneRouter.go_to_menu()


func _reset_view() -> void:
	yaw = 0.6
	pitch = 0.18
	zoom = 1.0


func _show(i: int) -> void:
	idx = posmod(i, ENTRIES.size())
	if current != null:
		current.queue_free()
		current = null
	anim_player = null
	anim_list.clear()
	var e: Dictionary = ENTRIES[idx]
	var ps: PackedScene = load(str(e["path"]))
	if ps == null:
		name_label.text = str(e["name"]) + " (failed to load)"
		return
	current = ps.instantiate()
	pivot.add_child(current)
	var ab := _aabb(current, Transform3D.IDENTITY)
	# Normalise: centre horizontally, put the bottom on the ground, fit to ~2 m for framing.
	var s := 2.0 / maxf(ab.size.length(), 0.001) * 1.6
	current.scale = Vector3.ONE * s
	current.position = Vector3(-ab.get_center().x, -ab.position.y, -ab.get_center().z) * s
	center = Vector3(0, ab.size.y * s * 0.5, 0)
	radius = ab.size.length() * 0.5 * s
	base_dist = radius / tan(deg_to_rad(cam.fov * 0.5)) * 0.92
	_reset_view()
	name_label.text = str(e["name"])
	tag_label.text = ("    [" + str(e["tag"]) + "]") if str(e["tag"]) != "" else ""
	counter_label.text = "%d / %d" % [idx + 1, ENTRIES.size()]
	anim_player = _find_anim(current)
	if anim_player != null:
		for n in anim_player.get_animation_list():
			if n != "RESET":
				anim_list.append(n)
	anim_btn.visible = anim_list.size() > 0
	if anim_list.size() > 0:
		var want := str(e.get("anim", ""))
		anim_i = anim_list.find(want) if anim_list.has(want) else 0
		_play_anim()
	print("[gallery] showing ", e["name"], " anims=", anim_list)


func _play_anim() -> void:
	if anim_player == null or anim_list.is_empty():
		return
	var n := anim_list[anim_i]
	var a := anim_player.get_animation(n)
	a.loop_mode = Animation.LOOP_LINEAR
	anim_player.play(n)
	anim_btn.text = "Anim: " + n


func _next_anim() -> void:
	if anim_list.is_empty():
		return
	anim_i = (anim_i + 1) % anim_list.size()
	_play_anim()


func _find_anim(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _find_anim(c)
		if r != null:
			return r
	return null


func _aabb(n: Node, xf: Transform3D) -> AABB:
	var t := xf
	if n is Node3D:
		t = xf * (n as Node3D).transform
	var res := AABB()
	var has := false
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null and (n as MeshInstance3D).visible:
		res = t * (n as MeshInstance3D).get_aabb()
		has = true
	for ch in n.get_children():
		var b := _aabb(ch, t)
		if b.size != Vector3.ZERO or b.position != Vector3.ZERO:
			res = res.merge(b) if has else b
			has = true
	return res


func _process(delta: float) -> void:
	if auto_rotate and not dragging:
		yaw += delta * 0.35
	pivot.rotation.y = 0.0
	var d := base_dist * zoom
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	cam.position = center + dir * d
	cam.look_at_from_position(cam.position, center, Vector3.UP)
	cam.near = maxf(d * 0.01, 0.01)
	cam.far = d * 20.0 + 50.0


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		var st := ev as InputEventScreenTouch
		if st.pressed:
			touches[st.index] = st.position
		else:
			touches.erase(st.index)
		dragging = touches.size() > 0
		if touches.size() == 2:
			var pts := touches.values()
			pinch_start = (pts[0] as Vector2).distance_to(pts[1])
			zoom_start = zoom
	elif ev is InputEventScreenDrag:
		var sd := ev as InputEventScreenDrag
		touches[sd.index] = sd.position
		if touches.size() >= 2:
			var pts := touches.values()
			var dist: float = (pts[0] as Vector2).distance_to(pts[1])
			if pinch_start > 1.0:
				zoom = clampf(zoom_start * pinch_start / maxf(dist, 1.0), 0.35, 3.0)
		else:
			yaw -= sd.relative.x * 0.008
			pitch = clampf(pitch + sd.relative.y * 0.006, -0.3, 1.2)
	elif ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			dragging = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = clampf(zoom * 0.9, 0.35, 3.0)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = clampf(zoom * 1.1, 0.35, 3.0)
	elif ev is InputEventMouseMotion and dragging:
		var mm := ev as InputEventMouseMotion
		yaw -= mm.relative.x * 0.008
		pitch = clampf(pitch + mm.relative.y * 0.006, -0.3, 1.2)
	elif ev is InputEventKey and (ev as InputEventKey).pressed:
		var k := ev as InputEventKey
		if k.keycode == KEY_RIGHT:
			_show(idx + 1)
		elif k.keycode == KEY_LEFT:
			_show(idx - 1)
		elif k.keycode == KEY_ESCAPE:
			_back()


func _shots() -> void:
	auto_rotate = false
	var dir := "/workspace/awakening-game/builds/v091_checks/"
	for i in ENTRIES.size():
		_show(i)
		for f in 12:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(dir + "gallery_%d.png" % i)
	get_tree().quit()
