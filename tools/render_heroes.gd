extends SceneTree
# Offscreen check: all four heroes via CharacterVisual config, plus a 1.8 m pole. Usage: -- front|back|side|top out.png
var frames := 0
var out_path := "/tmp/heroes.png"
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var view := args[0] if args.size() > 0 else "front"
	if args.size() > 1: out_path = args[1]
	var names: Array = ["gabriel","will","elira","aeryn"]
	if args.size() > 2: names = Array(args[2].split(","))
	var spacing := 2.0 if args.size() < 4 else float(args[3])
	var cfgs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/characters.json"))
	var world := Node3D.new()
	get_root().add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.6, 0.65)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.8, 0.8)
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -30, 0)
	world.add_child(sun)
	var floor_m := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(20, 20)
	floor_m.mesh = pm
	world.add_child(floor_m)
	var x := -3.0
	for n in names:
		var v := CharacterVisual.new()
		world.add_child(v)
		v.configure(cfgs[n])
		v.play("idle")
		v.position = Vector3(x, 0, 0)
		x += spacing
		# marker pole at 1.8 m
		var pole := MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.height = 1.8; cm.top_radius = 0.02; cm.bottom_radius = 0.02
		pole.mesh = cm; pole.position = Vector3(x - 1.0, 0.9, 0.0)
		world.add_child(pole)
		# forward arrow (-Z = game forward): small cube 1.2 m in front of feet
		var cube := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(0.15, 0.15, 0.15)
		cube.mesh = cube_mesh_fix(bm); cube.position = Vector3(x - 2.0, 0.08, -1.0)
		world.add_child(cube)
	var cam := Camera3D.new()
	world.add_child(cam)
	match view:
		"front": # in-game the model faces -Z (yaw_offset 180 turns the +Z glTF front around), so the camera sits on -Z
			cam.look_at_from_position(Vector3(0, 1.2, -8.5), Vector3(0, 0.9, 0))
		"back":
			cam.look_at_from_position(Vector3(0, 1.2, 8.5), Vector3(0, 0.9, 0))
		"side":
			cam.look_at_from_position(Vector3(-9, 1.2, 0), Vector3(0, 0.9, 0))
	cam.fov = 35
	cam.current = true
func cube_mesh_fix(m: Mesh) -> Mesh:
	return m
func _process(_d: float) -> bool:
	frames += 1
	if frames == 20:
		get_root().get_viewport().get_texture().get_image().save_png(out_path)
		print("saved ", out_path)
		quit()
	return false
