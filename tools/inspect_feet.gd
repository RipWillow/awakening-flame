extends SceneTree
func _initialize() -> void:
	for n in ["gabriel","will","elira","aeryn"]:
		var root: Node3D = load("res://assets/characters/%s/%s.glb" % [n, n]).instantiate()
		get_root().add_child(root)
		var skels: Array = root.find_children("*", "Skeleton3D", true, false)
		var out := ""
		for s in skels:
			var sk := s as Skeleton3D
			for i in sk.get_bone_count():
				var bn := sk.get_bone_name(i)
				var l := bn.to_lower()
				if l.contains("foot") or l.contains("toe") or l.contains("hand"):
					var p: Vector3 = sk.global_transform * sk.get_bone_global_pose(i).origin
					out += "%s y=%.3f  " % [bn, p.y]
		var aabb := AABB(); var first := true
		for m in root.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			var b: AABB = mi.global_transform * mi.get_aabb()
			aabb = b if first else aabb.merge(b); first = false
		print(n, " mesh y ", snappedf(aabb.position.y,0.001), "..", snappedf(aabb.end.y,0.001), " | ", out)
		root.queue_free()
	quit()
