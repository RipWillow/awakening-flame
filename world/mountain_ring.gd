class_name MountainRing
extends RefCounted
## Distant jagged mountain ridge ring wrapping the Ashen Wilds valley.
## Single ArrayMesh (1 draw call, 0 collision, no shadows) with 120 angular segments x 4 concentric rings.

const SHADER := preload("res://shaders/mountain_ridge.gdshader")
const ROCK_ALB := preload("res://assets/terrain/rock_alb.jpg")

static func build(parent: Node3D) -> MeshInstance3D:
	var segs := 120
	# Concentric elliptical rings around (0, 0, -80): [rx, rz, height_scale, base_y]
	var rings := [
		[62.0, 134.0, 0.0, -4.0],    # inner skirt tucked below terrain edges
		[96.0, 168.0, 0.55, 5.0],    # mid foothills
		[144.0, 218.0, 1.0, 10.0],   # distant jagged peak crest
		[196.0, 270.0, 0.25, -10.0], # outer back-slope
	]
	var ring_n := rings.size()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	var cols := segs + 1
	verts.resize(ring_n * cols)
	norms.resize(ring_n * cols)
	uvs.resize(ring_n * cols)

	for ri in ring_n:
		var rx: float = rings[ri][0]
		var rz: float = rings[ri][1]
		var hs: float = rings[ri][2]
		var by: float = rings[ri][3]
		for si in cols:
			var a := float(si % segs) / float(segs) * TAU
			var ca := cos(a)
			var sa := sin(a)
			# Natural layered alpine silhouette — taller grand peaks to the north (-Z, sa < 0)
			var north_boost := 1.0 + 0.35 * maxf(-sa, 0.0)
			var ridge := absf(sin(a * 4.0 + 0.5)) * 16.0
			ridge += absf(sin(a * 9.0 - 1.2)) * 9.0
			ridge += absf(cos(a * 17.0 + 2.3)) * 4.5
			ridge += sin(a * 2.0 - 0.6) * 5.0 + 9.0
			var y := by + ridge * hs * north_boost
			var idx := ri * cols + si
			verts[idx] = Vector3(ca * rx, y, sa * rz)
			uvs[idx] = Vector2(float(si) / float(segs) * 6.0, float(ri) / float(ring_n - 1))
			norms[idx] = Vector3.UP

	for ri in ring_n - 1:
		for si in segs:
			var v00 := ri * cols + si
			var v10 := ri * cols + si + 1
			var v01 := (ri + 1) * cols + si
			var v11 := (ri + 1) * cols + si + 1
			indices.append(v00); indices.append(v01); indices.append(v11)
			indices.append(v00); indices.append(v11); indices.append(v10)

	# Smooth vertex normals oriented inward/upward toward the valley
	var acc := PackedVector3Array()
	acc.resize(verts.size())
	for i in acc.size():
		acc[i] = Vector3.ZERO
	for ti in range(0, indices.size(), 3):
		var i0 := indices[ti]
		var i1 := indices[ti + 1]
		var i2 := indices[ti + 2]
		var fn := (verts[i1] - verts[i0]).cross(verts[i2] - verts[i0])
		if fn.y < 0.0:
			fn = -fn
		acc[i0] += fn
		acc[i1] += fn
		acc[i2] += fn
	for i in norms.size():
		norms[i] = acc[i].normalized() if acc[i].length_squared() > 1e-6 else Vector3.UP

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("rock_alb", ROCK_ALB)

	var mi := MeshInstance3D.new()
	mi.name = "DistantMountainRing"
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = Vector3(0.0, 0.0, -80.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
