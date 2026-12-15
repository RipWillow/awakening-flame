extends SceneTree
# Lowest foot/toe bone height (model space, unscaled) in rest pose vs. each idle/run clip sample.
var roots: Array = []
var frame := 0
func _initialize() -> void:
	for n in ["gabriel", "will", "elira", "aeryn"]:
		var r: Node3D = load("res://assets/characters/%s/%s.glb" % [n, n]).instantiate()
		r.name = n
		get_root().add_child(r)
		roots.append(r)

func _low(sk: Skeleton3D) -> float:
	var lo := 99.0
	for i in sk.get_bone_count():
		var l := sk.get_bone_name(i).to_lower()
		if l.contains("foot") or l.contains("toe"):
			lo = minf(lo, (sk.global_transform * sk.get_bone_global_pose(i).origin).y)
	return lo

func _process(_d: float) -> bool:
	frame += 1
	if frame < 3:
		return false
	for r in roots:
		var sk := r.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var ap := r.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		var line := "%s rest=%.3f" % [r.name, _low(sk)]
		for a in ap.get_animation_list():
			var an := String(a).to_lower()
			if an.contains("idle") or an.contains("run") or an.contains("walk"):
				var lo := 99.0
				var L := ap.get_animation(a).length
				for k in 8:
					ap.play(a)
					ap.seek(L * k / 8.0, true)
					sk.force_update_all_bone_transforms() if sk.has_method("force_update_all_bone_transforms") else null
					lo = minf(lo, _low(sk))
				line += " %s=%.3f" % [a, lo]
		print(line)
	return true
