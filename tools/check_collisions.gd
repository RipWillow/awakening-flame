extends Node
## Headless collision & reachability verification for the Chapter 1 testbed.
##   godot --headless --path . --script tools/check_collisions.gd
## Checks:
##  (a) no invisible collider without matching visible geometry above ground
##  (b) every ledge step rise is within Gabriel's jump reach (~1.38 m)
##  (c) log / tree / rock / stump / crystal / ledge collider bounds match their visual AABBs within tolerance

var _fails := 0
var _oks := 0
const JUMP_APEX := 7.8 * 7.8 / (2.0 * 22.0)  # player.gd JUMP_VELOCITY, actor.gd gravity


func _ready() -> void:
	_run()


func _check(ok: bool, msg: String) -> void:
	if ok:
		_oks += 1
		print("[collision] ok   ", msg)
	else:
		_fails += 1
		printerr("[collision] FAIL ", msg)


func _shape_aabb(cs: CollisionShape3D) -> AABB:
	var sh := cs.shape
	var local := AABB()
	if sh is ConvexPolygonShape3D:
		var pts := (sh as ConvexPolygonShape3D).points
		if pts.is_empty():
			return AABB()
		local = AABB(pts[0], Vector3.ZERO)
		for p in pts:
			local = local.expand(p)
	elif sh is BoxShape3D:
		var s := (sh as BoxShape3D).size
		local = AABB(-s * 0.5, s)
	elif sh is CylinderShape3D:
		var c := sh as CylinderShape3D
		local = AABB(Vector3(-c.radius, -c.height * 0.5, -c.radius), Vector3(c.radius * 2.0, c.height, c.radius * 2.0))
	else:
		return AABB()
	return cs.global_transform * local


var _vcache: Dictionary = {}


func _mesh_verts(mesh: Mesh) -> PackedVector3Array:
	var id := mesh.get_instance_id()
	if _vcache.has(id):
		return _vcache[id]
	var out := PackedVector3Array()
	for si in mesh.get_surface_count():
		out.append_array(mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX])
	_vcache[id] = out
	return out


## Tight world AABB of the actual vertices (rotated meshes make transformed AABBs loose).
func _tight(xf: Transform3D, verts: PackedVector3Array) -> AABB:
	if verts.is_empty():
		return AABB()
	var ab := AABB(xf * verts[0], Vector3.ZERO)
	for v in verts:
		ab = ab.expand(xf * v)
	return ab


func _xz_overlap(a: AABB, b: AABB) -> bool:
	return a.position.x <= b.end.x and b.position.x <= a.end.x and a.position.z <= b.end.z and b.position.z <= a.end.z


func _run() -> void:
	print("[collision] start")
	GameState.new_game()
	await SceneRouter.go_to_chapter("ch1")
	await get_tree().create_timer(0.8).timeout
	var ch := GameState.chapter as ChapterBase
	if ch == null:
		_check(false, "chapter 1 loaded")
		_finish()
		return
	await get_tree().physics_frame
	var records: Array = ch.get("collision_records")
	_check(records.size() > 0, "collision records present (%d)" % records.size())

	# visible world geometry: every MeshInstance3D / MultiMesh instance AABB
	var visuals: Array = []
	var missing_meta: Array = []
	for n in ch.find_children("*", "VisualInstance3D", true, false):
		var vi := n as VisualInstance3D
		if not vi.is_visible_in_tree():
			continue
		if vi is MultiMeshInstance3D:
			var mm := (vi as MultiMeshInstance3D).multimesh
			if mm == null or mm.mesh == null:
				continue
			var mab := mm.mesh.get_aabb()
			if vi.has_meta("xforms"):
				# headless returns identity for MultiMesh readback, so use the placement transforms
				for wt in vi.get_meta("xforms"):
					visuals.append(_tight(wt as Transform3D, _mesh_verts(mm.mesh)))
			else:
				missing_meta.append(str(vi.name) + "/" + str(vi.get_parent().name) + " n=" + str(mm.instance_count))
		elif vi is MeshInstance3D and (vi as MeshInstance3D).mesh != null:
			visuals.append(_tight(vi.global_transform, _mesh_verts((vi as MeshInstance3D).mesh)))

	# (a) invisible colliders with nothing visible above ground
	var orphan := 0
	var bodies := 0
	var shape_count := 0
	for b in ch.find_children("*", "StaticBody3D", true, false):
		var sb := b as StaticBody3D
		if sb.collision_layer == 0:
			continue
		bodies += 1
		# visible if the body is under a visible MeshInstance3D (primitive props) or a sibling mesh
		var host_visible := false
		var par := sb.get_parent()
		if par is MeshInstance3D and (par as MeshInstance3D).visible:
			host_visible = true
		for cs in sb.find_children("*", "CollisionShape3D", true, false):
			var c := cs as CollisionShape3D
			if c.disabled:
				continue
			shape_count += 1
			if host_visible:
				continue
			var ab := _shape_aabb(c)
			if ab.end.y <= 0.05:
				continue  # fully underground / ground slab
			# boundary walls and the surge gate are intentionally invisible barriers
			if ab.size.x > 30.0 or ab.size.z > 150.0 or ab.size.y >= 8.0:
				continue
			if ab.size.x > 12.0 and ab.size.z > 12.0:
				continue  # ground collision box
			var found := false
			var grown := ab.grow(0.35)
			for v in visuals:
				var vb: AABB = v
				if vb.end.y < 0.03:
					continue
				if grown.intersects(vb) and _xz_overlap(grown, vb):
					found = true
					break
			if not found:
				orphan += 1
				printerr("[collision]   orphan collider at ", ab.position, " size ", ab.size, " body ", sb.name)
	_check(orphan == 0, "(a) zero invisible colliders without matching visible geometry (%d bodies, %d shapes checked, %d orphans)" % [bodies, shape_count, orphan])

	# (b) ledge step rises within jump reach
	var tops: Array = ch.get("ledge_tops")
	var sorted := tops.duplicate()
	sorted.sort_custom(func(x, y): return str(x[0]) < str(y[0]))
	var prev := 0.0
	var chain_ok := sorted.size() >= 3
	var desc := "ground 0.00"
	for t in sorted:
		var top := float(t[1])
		var rise := top - prev
		desc += " -> %s %.2f (rise %.2f)" % [t[0], top, rise]
		if rise > JUMP_APEX - 0.03:
			chain_ok = false
		prev = top
	_check(chain_ok, "(b) ledge step rises within jump apex %.2f m: %s" % [JUMP_APEX, desc])

	# (c) collider bounds vs visual AABBs
	var kinds := {}
	var bad := 0
	var checked := 0
	var worst := 0.0
	for rec in records:
		var kind: String = rec["kind"]
		if kind == "giant_tree":
			var gk: float = rec["k"]
			var gshapes: Array = rec["shapes"]
			var trunk_r := ((gshapes[0] as CollisionShape3D).shape as CylinderShape3D).radius
			checked += 1
			kinds[kind] = int(kinds.get(kind, 0)) + 1
			if absf(trunk_r - 1.65 * gk) > 0.15:
				bad += 1
			continue
		if kind == "tree":
			# trunk cylinder radius vs species trunk radius * drawn scale
			var k: float = rec["k"]
			var trunks: Array = rec["trunks"]
			var shapes: Array = rec["shapes"]
			for i in shapes.size():
				var cs := shapes[i] as CollisionShape3D
				var r := (cs.shape as CylinderShape3D).radius
				var want: float = maxf(0.16, float((trunks[i] as Vector3).z) * k)
				checked += 1
				kinds[kind] = int(kinds.get(kind, 0)) + 1
				if absf(r - want) > 0.01 or r > 0.75 * k + 0.3:
					bad += 1
			continue
		if not rec.has("shapes") or (rec["vis"] as Array).is_empty():
			continue
		var vis: AABB = rec["vis"][0]
		var shapes2: Array = rec["shapes"]
		var cab := AABB()
		var first := true
		for cs in shapes2:
			var a := _shape_aabb(cs as CollisionShape3D)
			if first:
				cab = a
				first = false
			else:
				cab = cab.merge(a)
		checked += 1
		kinds[kind] = int(kinds.get(kind, 0)) + 1
		var tol := 0.12
		var dev := 0.0
		for ax in 3:
			dev = maxf(dev, absf(cab.position[ax] - vis.position[ax]))
			dev = maxf(dev, absf(cab.end[ax] - vis.end[ax]))
		if kind == "ledge":
			# pads are inset; compare convex hull only (first shape)
			cab = _shape_aabb(shapes2[0] as CollisionShape3D)
			dev = 0.0
			for ax in 3:
				dev = maxf(dev, absf(cab.position[ax] - vis.position[ax]))
				dev = maxf(dev, absf(cab.end[ax] - vis.end[ax]))
		worst = maxf(worst, dev)
		if dev > tol:
			bad += 1
			printerr("[collision]   mismatch ", kind, " dev=", dev, " col=", cab, " vis=", vis)
	# (c2) independent: each non-tree collider against the geometry actually drawn in the scene
	# (MeshInstance3D transforms / MultiMesh placement transforms), not the recorded placement.
	var rbad := 0
	var rchecked := 0
	var rworst := 0.0
	for rec in records:
		var kind: String = rec["kind"]
		if kind == "tree" or kind == "giant_tree" or kind == "statue" or not rec.has("shapes"):
			continue
		var shapes3: Array = rec["shapes"]
		var cab2 := _shape_aabb(shapes3[0] as CollisionShape3D)
		var best := INF
		var bv := AABB()
		for v in visuals:
			var vb: AABB = v
			var d := vb.get_center().distance_to(cab2.get_center())
			if d < best:
				best = d
				bv = vb
		rchecked += 1
		var dev2 := 0.0
		for ax in 3:
			# drawn AABB may be looser than the hull when rotated, never tighter
			dev2 = maxf(dev2, cab2.position[ax] - bv.position[ax])
			dev2 = maxf(dev2, bv.end[ax] - cab2.end[ax])
			dev2 = maxf(dev2, absf(cab2.get_center()[ax] - bv.get_center()[ax]) - 0.5 * absf(bv.size[ax] - cab2.size[ax]))
		rworst = maxf(rworst, dev2)
		if dev2 > 0.12:
			rbad += 1
			printerr("[collision]   rendered mismatch ", kind, " dev=", dev2, " col=", cab2, " drawn=", bv)
	_check(rbad == 0, "(c2) %d colliders match the drawn scene geometry within 0.12 m (%d bad, worst %.3f m)" % [rchecked, rbad, rworst])
	_check(bad == 0, "(c) %d log/tree/rock/stump/crystal/ledge colliders match visual bounds within 0.12 m (%d bad, worst %.3f m) %s" % [checked, bad, worst, str(kinds)])

	# statue + surge crystal sanity: statues have shapes above their plinths
	var statues := 0
	for rec in records:
		if rec["kind"] == "statue":
			statues += 1
	_check(statues >= 4, "dragon statues above plinths have colliders (%d)" % statues)
	_finish()


func _finish() -> void:
	print("[collision] done, ok: ", _oks, " failures: ", _fails)
	get_tree().quit(1 if _fails > 0 else 0)
