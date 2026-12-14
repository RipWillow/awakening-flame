extends SceneTree
func _initialize() -> void:
	for n in ["gabriel","will","elira","aeryn"]:
		var root: Node3D = load("res://assets/characters/%s/%s.glb" % [n, n]).instantiate()
		get_root().add_child(root)
		var ap: AnimationPlayer = null
		var stack: Array = [root]
		var lo := 1e9
		var hi := -1e9
		var zmin := 1e9
		var zmax := -1e9
		while stack.size() > 0:
			var x: Node = stack.pop_back()
			if x is AnimationPlayer: ap = x
			if x is MeshInstance3D:
				var mi := x as MeshInstance3D
				var b: AABB = mi.global_transform * mi.get_aabb()
				lo = minf(lo, b.position.y); hi = maxf(hi, b.end.y)
				zmin = minf(zmin, b.position.z); zmax = maxf(zmax, b.end.z)
				print("   mesh ", mi.name, " y ", b.position.y, "..", b.end.y)
			for c in x.get_children(): stack.append(c)
		print(n, " height=", hi - lo, " ymin=", lo, " z=", zmin, "..", zmax)
		print("  anims: ", ap.get_animation_list() if ap else "none", " len run=", ap.get_animation("Run").length if ap else 0)
	quit()
