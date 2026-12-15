extends SceneTree
# usage: godot --headless --path . -s tools/inspect_aabb.gd -- res://a.glb res://b.glb
func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var ps := load(a) as PackedScene
		if ps == null:
			print(a, " FAIL")
			continue
		var n := ps.instantiate() as Node3D
		var box := AABB()
		var first := true
		var info := ""
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			var t := Transform3D()
			var c: Node = m
			while c != n and c != null:
				if c is Node3D:
					t = (c as Node3D).transform * t
				c = c.get_parent()
			var b := t * m.get_aabb()
			box = b if first else box.merge(b)
			first = false
			info += " %s[%d surf]" % [m.name, m.mesh.get_surface_count()]
		print(a.get_file(), " size=", box.size, " pos=", box.position, info)
		n.free()
	quit()
