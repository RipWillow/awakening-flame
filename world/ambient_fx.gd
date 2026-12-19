class_name AmbientFX
extends RefCounted
## Micro-life and air for the wilds (WORLD_LOOK s2, s9): fireflies, ley motes, spores/dust, embers, light shafts,
## beetles (six-legged critters) and moths. Everything is shader-animated MultiMeshes; all of it is High-only ("hq_detail").

const MOTE := preload("res://shaders/ambient_mote.gdshader")
const SHAFT := preload("res://shaders/light_shaft.gdshader")
const CRITTER := preload("res://shaders/critter.gdshader")


static func _quad() -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	return q


## points: Array[Vector3] (anchors). cfg: mode, color_a, color_b, energy, size, range_y, drift, fade
static func motes(parent: Node3D, points: Array, cfg: Dictionary, seed_v: int = 1, chunk: float = 30.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var mat := ShaderMaterial.new()
	mat.shader = MOTE
	for k in cfg:
		if k != "fade":
			mat.set_shader_parameter(k, cfg[k])
	mat.set_shader_parameter("fade_dist", float(cfg.get("fade", 40.0)))
	var buckets := {}
	for p in points:
		var key := Vector2i(int(floor(p.x / chunk)), int(floor(p.z / chunk)))
		if not buckets.has(key):
			buckets[key] = []
		buckets[key].append(p)
	for key in buckets:
		var list: Array = buckets[key]
		var center := Vector3((key.x + 0.5) * chunk, 0, (key.y + 0.5) * chunk)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _quad()
		mm.instance_count = list.size()
		for j in list.size():
			mm.set_instance_transform(j, Transform3D(Basis(), list[j] - center))
			mm.set_instance_custom_data(j, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
		mm.custom_aabb = AABB(Vector3(-chunk, -2, -chunk), Vector3(chunk * 2, 12, chunk * 2))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mat
		mmi.position = center
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = float(cfg.get("fade", 40.0)) + chunk * 0.7
		mmi.add_to_group("hq_detail")
		parent.add_child(mmi)


## A moonlight shaft: a crossed pair of long quads from high in the canopy down to the ground along light_dir.
static func shaft(parent: Node3D, ground: Vector3, light_dir: Vector3, length: float = 14.0, width: float = 2.2, col: Color = Color(0.55, 0.65, 0.95), inten: float = 0.1) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = SHAFT
	mat.set_shader_parameter("color", col)
	mat.set_shader_parameter("intensity", inten)
	var root := Node3D.new()
	var dir := -light_dir.normalized()  # from ground toward the light
	root.position = ground + dir * length * 0.5
	parent.add_child(root)
	root.look_at(root.global_position + dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.FORWARD)
	for i in 2:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(width, length)
		mi.mesh = q
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.rotation = Vector3(PI * 0.5, i * PI * 0.5, 0)  # quad Y axis along the shaft (-Z of root)
		root.add_child(mi)
	root.add_to_group("hq_detail")


## Beetle: oval shell + 6 thin legs (COLOR.r = 1 on legs). ~1.5 cm.
static func beetle_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sph := SphereMesh.new()
	sph.radius = 0.008
	sph.height = 0.01
	sph.radial_segments = 8
	sph.rings = 4
	var arr := sph.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for i in idx:
		st.set_color(Color(0, 0, 0))
		st.set_normal(norms[i])
		st.add_vertex(verts[i] * Vector3(1.0, 1.0, 1.6) + Vector3(0, 0.006, 0))
	for s in [-1.0, 1.0]:
		for k in 3:
			var z := (k - 1) * 0.007
			var a := Vector3(s * 0.006, 0.005, z)
			var b := Vector3(s * 0.016, 0.0, z * 1.6)
			var up := Vector3(0, 0.0012, 0)
			for v in [a, b, a + up, a + up, b, b + up]:
				st.set_color(Color(1, 0, 0))
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
	return st.commit()


## Moth: two wing quads (COLOR.r = 1 flaps) ~4 cm span.
static func moth_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in [-1.0, 1.0]:
		var p := [Vector3(0, 0, -0.008), Vector3(s * 0.022, 0, -0.012), Vector3(s * 0.018, 0, 0.012), Vector3(0, 0, 0.01)]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_color(Color(1.0 if i in [1, 2] else 0.0, 0, 0))
			st.set_normal(Vector3.UP)
			st.add_vertex(p[i])
	return st.commit()


static func critters(parent: Node3D, points: Array, mode: int, seed_v: int = 3) -> void:
	if points.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var mat := ShaderMaterial.new()
	mat.shader = CRITTER
	mat.set_shader_parameter("mode", mode)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = beetle_mesh() if mode == 0 else moth_mesh()
	mm.instance_count = points.size()
	for j in points.size():
		var s := rng.randf_range(0.8, 1.5) * (1.0 if mode == 0 else 1.3)
		mm.set_instance_transform(j, Transform3D(Basis().scaled(Vector3(s, s, s)), points[j]))
		mm.set_instance_custom_data(j, Color(rng.randf(), rng.randf(), rng.randf(), 0))
	mm.custom_aabb = AABB(Vector3(-200, -2, -300), Vector3(400, 10, 600))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.add_to_group("hq_detail")
	parent.add_child(mmi)
