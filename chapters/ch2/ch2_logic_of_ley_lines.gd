extends ChapterBase
## Chapter 2: "The Logic of Ley Lines" - M1 STUB.
## Proves chapter loading, party carry-over and save state. Also a combat test range:
## the ley node spawns a test wave (Wyrmlings + a Sentinel). Real content arrives in M2.

func _init() -> void:
	chapter_id = "ch2"


func build_level() -> void:
	setup_environment({
		"top_color": Color(0.02, 0.03, 0.06),
		"horizon_color": Color(0.16, 0.17, 0.2),
		"ambient": Color(0.38, 0.4, 0.45),
		"ambient_energy": 0.8,
		"fog_color": Color(0.15, 0.17, 0.2),
		"fog_density": 0.018,
	})
	register_checkpoint("start", Vector3(0, 0, 10), 0.0)
	var gm := ShaderMaterial.new()
	gm.shader = GROUND_SHADER
	add_box(Vector3(0, -0.5, -10), Vector3(50, 1, 60), gm, true)
	add_wall(Vector3(-24, 4, -10), Vector3(1, 10, 60))
	add_wall(Vector3(24, 4, -10), Vector3(1, 10, 60))
	add_wall(Vector3(0, 4, 19), Vector3(50, 10, 1))
	add_wall(Vector3(0, 4, -39), Vector3(50, 10, 1))
	add_strip(Vector3(0, 0, 16), Vector3(0, 0, -38), 3.2, mat("road", Color(0.33, 0.3, 0.25), 0.9))
	var pylon := mat("pylon", Color(0.5, 0.4, 0.25), 0.5, Color.BLACK, 0.0, 0.7)
	var cable := mat("cable", Color(0.3, 0.6, 0.9), 0.4, Color(0.4, 0.7, 1.0), 2.0)
	for z in [8.0, -4.0, -16.0, -28.0]:
		for x in [-5.0, 5.0]:
			add_box(Vector3(x, 1.7, z), Vector3(0.5, 3.4, 0.5), pylon, true)
			add_box(Vector3(x, 2.6, z), Vector3(0.56, 0.1, 0.56), cable, false)
	for x in [-5.0, 5.0]:
		add_beam(Vector3(x, 3.3, 8), Vector3(x, 3.3, -28), 0.07, cable)
	var pts: Array = []
	for i in 30:
		var side := -1.0 if i % 2 == 0 else 1.0
		pts.append(Vector4(side * randf_range(12.0, 22.0), randf_range(16.0, -36.0), randf_range(0.8, 1.3), randf() * TAU))
	add_forest(pts, Color(0.07, 0.12, 0.12))
	var sign_l := Label3D.new()
	sign_l.text = "Outpost Kappa-9  ->\n(Chapter 2 greybox arrives in M2)"
	sign_l.font_size = 64
	sign_l.pixel_size = 0.01
	sign_l.outline_size = 12
	sign_l.position = Vector3(0, 3.2, -30)
	add_child(sign_l)
	var node_m := mat("node", Color(0.35, 0.6, 0.95), 0.15, Color(0.3, 0.6, 1.0), 2.0)
	add_cyl(Vector3(7, 1.2, -10), 0.4, 2.4, node_m, true, 6, 0.08)
	add_omni(Vector3(7, 2, -10), Color(0.4, 0.65, 1.0), 2.0, 8.0)
	add_interactable(Vector3(7, 0, -10), "Overload the ley node (spawn a test wave)", 2.8, _on_node)
	add_cyl(Vector3(-7, 0.9, -10), 0.6, 1.8, mat("waystone", Color(0.4, 0.4, 0.38), 0.9), true, 8)
	add_interactable(Vector3(-7, 0, -10), "Touch the waystone (return to title)", 2.6, _on_waystone)
	for id in ["aeryn", "will", "elira"]:
		spawn_companion(id, Vector3(0, 0, 12), 0.0, true)


func restore_state() -> void:
	place_party_near_player()


func begin() -> void:
	if not GameState.has_flag("ch2_intro"):
		GameState.set_flag("ch2_intro")
		await Dialogue.play("ch2_stub")
		reach_checkpoint("start", false)
	set_objective("M1 test range: overload the ley node to spawn a wave", Vector3(7, 0, -10))


func _on_node(_by: Node) -> void:
	if get_tree().get_nodes_in_group("enemies").size() > 0:
		UI.show_caption("Aeryn: One surge at a time, please.", 2.0)
		return
	start_encounter([
		["ley_wyrmling", Vector3(4, 0, -22)],
		["ley_wyrmling", Vector3(-4, 0, -22)],
		["ley_wyrmling", Vector3(0, 0, -25)],
		["voltstalker_sentinel", Vector3(0, 0, -30)],
	], _on_wave_cleared)
	set_objective("Clear the test wave")


func _on_wave_cleared() -> void:
	UI.toast("Wave cleared")
	set_objective("M1 test range: overload the ley node to spawn a wave", Vector3(7, 0, -10))


func _on_waystone(_by: Node) -> void:
	autosave()
	SceneRouter.go_to_menu()


func debug_playthrough() -> void:
	await dbg_wait(1.5)
	dbg_teleport(Vector3(7, 0.2, -8))
	await dbg_wait(0.3)
	_on_node(player)
	await dbg_wait(3.0)
	player.take_damage(9999.0)
	await dbg_wait(3.5)
	dbg_kill_all()
	await dbg_wait(1.0)
