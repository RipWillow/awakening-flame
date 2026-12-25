extends SceneTree
# Dev helper: render a GLB from a 3/4 view. Usage: godot --path . -s tools/gallery_shot.gd -- <res_path> <out.png> [yaw_deg]
var frames := 0
var out := "/tmp/gshot.png"
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var path := a[0]
	out = a[1]
	var yaw := float(a[2]) if a.size() > 2 else 35.0
	var world := Node3D.new()
	get_root().add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.35, 0.37, 0.4)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.75, 0.78)
	e.ambient_light_energy = 0.8
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -35, 0)
	sun.light_energy = 1.3
	world.add_child(sun)
	var ps: PackedScene = load(path)
	var m: Node3D = ps.instantiate()
	world.add_child(m)
	var ab := _aabb(m, Transform3D.IDENTITY)
	var c := ab.get_center()
	var r := ab.size.length() * 0.5
	var cam := Camera3D.new()
	world.add_child(cam)
	var dir := Vector3(sin(deg_to_rad(yaw)), 0.35, cos(deg_to_rad(yaw))).normalized()
	cam.position = c + dir * r * 1.9
	cam.look_at_from_position(cam.position, c)
	cam.far = r * 10.0 + 100.0
	print("AABB ", ab)
func _aabb(n: Node, xf: Transform3D) -> AABB:
	var t := xf
	if n is Node3D:
		t = xf * (n as Node3D).transform
	var res := AABB()
	var has := false
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		res = t * (n as MeshInstance3D).get_aabb()
		has = true
	for ch in n.get_children():
		var b := _aabb(ch, t)
		if b.size != Vector3.ZERO:
			res = res.merge(b) if has else b
			has = true
	return res
func _process(_d: float) -> bool:
	frames += 1
	if frames == 8:
		get_root().get_texture().get_image().save_png(out)
		return true
	return false
