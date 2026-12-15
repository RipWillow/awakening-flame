extends SceneTree
var frame := 0
var roots := []
func _initialize() -> void:
	for p in OS.get_cmdline_user_args():
		var r: Node3D = load(p).instantiate()
		get_root().add_child(r)
		roots.append([p, r])
func _process(_d: float) -> bool:
	frame += 1
	if frame < 2:
		return false
	for e in roots:
		var aabb := AABB(); var first := true
		for m in (e[1] as Node).find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			var b: AABB = mi.global_transform * mi.get_aabb()
			aabb = b if first else aabb.merge(b); first = false
		print(e[0], " pos=", aabb.position, " size=", aabb.size)
	return true
