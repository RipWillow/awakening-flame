class_name GrassKit
extends RefCounted
## Procedural grass clumps + chunked MultiMesh placement (High graphics only; nodes join the "hq_detail" group).

const SHADER := preload("res://shaders/grass_blade.gdshader")
static var _mat: ShaderMaterial = null


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
	return _mat


## One clump: blades random in a disc, curved, tapered, 3 segments each. COLOR.r = height 0..1, COLOR.g = per-blade random.
static func clump_mesh(blades: int = 14, radius: float = 0.22, h_min: float = 0.22, h_max: float = 0.62, seed_v: int = 1) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEG := 3
	for b in blades:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * radius
		var base := Vector3(cos(a) * r, 0.0, sin(a) * r)
		var h := rng.randf_range(h_min, h_max)
		var wdt := rng.randf_range(0.005, 0.014)
		var yaw := rng.randf() * TAU
		var side := Vector3(cos(yaw), 0, sin(yaw))
		var lean_dir := Vector3(-side.z, 0, side.x) * (1.0 if rng.randf() < 0.5 else -1.0)
		var lean := rng.randf_range(0.05, 0.35) * h
		var rv := rng.randf()
		var nrm := lean_dir.normalized()
		var prev_l := Vector3.ZERO
		var prev_r := Vector3.ZERO
		for s in SEG + 1:
			var t := float(s) / SEG
			var c := base + Vector3(0, h * t, 0) + lean_dir * lean * t * t
			var hw := wdt * (1.0 - t * 0.92)
			var l := c - side * hw
			var rr := c + side * hw
			if s > 0:
				var t0 := float(s - 1) / SEG
				for v in [[prev_l, t0, 0.0], [prev_r, t0, 1.0], [rr, t, 1.0], [prev_l, t0, 0.0], [rr, t, 1.0], [l, t, 0.0]]:
					st.set_color(Color(v[1], rv, 0, 1))
					st.set_normal(nrm)
					st.set_uv(Vector2(v[2], v[1]))
					st.add_vertex(v[0])
			prev_l = l
			prev_r = rr
	var m := st.commit()
	return m


## xforms: Array[Transform3D] in world space. Builds chunk MultiMeshInstance3D nodes under parent.
static func place(parent: Node3D, xforms: Array, chunk: float = 12.0, vis_end: float = 34.0, variants: int = 3) -> int:
	var meshes: Array = []
	for v in variants:
		meshes.append(clump_mesh(22, 0.3, 0.12 + v * 0.05, 0.42 + v * 0.12, 11 + v))
	var buckets := {}
	for i in xforms.size():
		var t: Transform3D = xforms[i]
		var key := Vector3i(int(floor(t.origin.x / chunk)), i % variants, int(floor(t.origin.z / chunk)))
		if not buckets.has(key):
			buckets[key] = []
		buckets[key].append(t)
	for key in buckets:
		var list: Array = buckets[key]
		var center := Vector3((key.x + 0.5) * chunk, 0, (key.z + 0.5) * chunk)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[key.y]
		mm.instance_count = list.size()
		for j in list.size():
			var t: Transform3D = list[j]
			t.origin -= center
			mm.set_instance_transform(j, t)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = material()
		mmi.position = center
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = vis_end
		mmi.visibility_range_end_margin = 4.0
		mmi.add_to_group("hq_detail")
		parent.add_child(mmi)
	return buckets.size()
