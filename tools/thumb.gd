extends SceneTree
# Library thumbnails / previews: godot --rendering-driver opengl3 --path . -s tools/thumb.gd -- in.glb out.png [size] [yaw_deg] [env:studio|dusk]
var frames := 0
var out := ""
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var src := a[0]
	out = a[1]
	var size := int(a[2]) if a.size() > 2 else 384
	var yaw := float(a[3]) if a.size() > 3 else 35.0
	var envk := a[4] if a.size() > 4 else "studio"
	get_root().size = Vector2i(size, size)
	var world := Node3D.new(); get_root().add_child(world)
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.36, 0.42, 0.5) if envk == "studio" else Color(0.12, 0.13, 0.22)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.66, 0.75) if envk == "studio" else Color(0.32, 0.34, 0.5)
	e.ambient_light_energy = 0.8
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.1
	env.environment = e; world.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-38, yaw + 140, 0); sun.light_energy = 1.4
	sun.shadow_enabled = true; world.add_child(sun)
	var res = load(src)
	var inst: Node3D = res.instantiate() if res is PackedScene else null
	if inst == null:
		print("cannot load ", src); quit(); return
	world.add_child(inst)
	var aabb := AABB(); var first := true
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for si in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(si)
			if mat is BaseMaterial3D and ((mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or mat.resource_name.contains("leaf") or mat.resource_name.contains("card")):
				var bm := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
				bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				bm.alpha_scissor_threshold = 0.4
				bm.cull_mode = BaseMaterial3D.CULL_DISABLED
				mi.set_surface_override_material(si, bm)
		var b: AABB = mi.global_transform * mi.get_aabb()
		aabb = b if first else aabb.merge(b); first = false
	var cam := Camera3D.new(); world.add_child(cam)
	cam.fov = 30
	var r := aabb.size.length() * 0.5
	var c := aabb.get_center()
	var d := r / sin(deg_to_rad(cam.fov * 0.5)) * 1.0
	var dir := Vector3(sin(deg_to_rad(yaw)), 0.35, cos(deg_to_rad(yaw))).normalized()
	cam.look_at_from_position(c + dir * d, c)
	cam.current = true
	var tris := 0
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mesh := (m as MeshInstance3D).mesh
		for si in mesh.get_surface_count():
			var arr := mesh.surface_get_arrays(si)
			var idx = arr[Mesh.ARRAY_INDEX]
			tris += (idx.size() / 3) if idx != null else (arr[Mesh.ARRAY_VERTEX].size() / 3)
	print("TRIS ", tris, " SIZE ", aabb.size)
func _process(_d: float) -> bool:
	frames += 1
	if frames == 12:
		get_root().get_texture().get_image().save_png(out)
		print("saved ", out)
		return true
	return false
