class_name WaterKit
extends RefCounted
## Animated river ribbon + twilight pond surface at WATER_Y (-0.25 m).
## Bakes analytical depth (WATER_Y - terrain_height) into COLOR.r and flow weight into COLOR.g
## so no hint_depth_texture is needed on mobile WebGL 2.

const SHADER := preload("res://shaders/water_stream.gdshader")
const RIPPLE_NRM := preload("res://assets/terrain/water_ripple_nrm.png")

static func build(parent: Node3D, stream_pts: Array, field: TerrainField) -> MeshInstance3D:
	var wy := TerrainField.WATER_Y
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var indices := PackedInt32Array()

	# 1. Subdivided river ribbon along STREAM (half-width 4.4 m so shoreline clips cleanly into sloped banks)
	var samples: Array[Vector2] = []
	for i in stream_pts.size() - 1:
		var a3: Vector3 = stream_pts[i]
		var b3: Vector3 = stream_pts[i + 1]
		var a := Vector2(a3.x, a3.z)
		var b := Vector2(b3.x, b3.z)
		var seg_len := a.distance_to(b)
		var steps := maxi(2, int(ceil(seg_len / 2.5)))
		for s in steps:
			if i > 0 and s == 0:
				continue
			samples.append(a.lerp(b, float(s) / float(steps)))
	var last3: Vector3 = stream_pts[stream_pts.size() - 1]
	samples.append(Vector2(last3.x, last3.z))

	var hw := 4.4
	var across := 5  # 5 verts across the ribbon for smooth shoreline depth gradient
	var dist_v := 0.0
	for si in samples.size():
		var p := samples[si]
		if si > 0:
			dist_v += p.distance_to(samples[si - 1])
		var prev := samples[maxi(si - 1, 0)]
		var next := samples[mini(si + 1, samples.size() - 1)]
		var tang := (next - prev).normalized()
		var right := Vector2(tang.y, -tang.x)  # perpendicular in XZ
		for ai in across:
			var u := float(ai) / float(across - 1)
			var off := (u * 2.0 - 1.0) * hw
			var wp := p + right * off
			var h := field.height_at(wp.x, wp.y)
			var d := clampf((wy - h) / 1.15, 0.0, 1.0)
			verts.append(Vector3(wp.x, wy, wp.y))
			norms.append(Vector3.UP)
			uvs.append(Vector2(u * 2.0, dist_v * 0.22))
			cols.append(Color(d, 1.0, 0.0, 1.0))

	for si in samples.size() - 1:
		var r0 := si * across
		var r1 := (si + 1) * across
		for ai in across - 1:
			var v00 := r0 + ai
			var v10 := r0 + ai + 1
			var v01 := r1 + ai
			var v11 := r1 + ai + 1
			# CCW from +Y
			indices.append(v00); indices.append(v10); indices.append(v11)
			indices.append(v00); indices.append(v11); indices.append(v01)

	# 2. Twilight pond disc at POND_CENTER (slight y+0.004 to prevent z-fight with overlapping river margin)
	var pond_base := verts.size()
	var pc := TerrainField.POND_CENTER
	var pr := TerrainField.POND_R + 2.6
	var p_rings := 4
	var p_segs := 28
	var py := wy + 0.004

	# Center vertex
	var ch := field.height_at(pc.x, pc.y)
	verts.append(Vector3(pc.x, py, pc.y))
	norms.append(Vector3.UP)
	uvs.append(Vector2(0.5, 0.5))
	cols.append(Color(clampf((wy - ch) / 1.15, 0.0, 1.0), 0.25, 0.0, 1.0))

	for ri in range(1, p_rings + 1):
		var rad := pr * float(ri) / float(p_rings)
		for si in p_segs:
			var a := float(si) / float(p_segs) * TAU
			var wx := pc.x + cos(a) * rad
			var wz := pc.y + sin(a) * rad
			var h := field.height_at(wx, wz)
			var d := clampf((wy - h) / 1.15, 0.0, 1.0)
			verts.append(Vector3(wx, py, wz))
			norms.append(Vector3.UP)
			uvs.append(Vector2(0.5 + cos(a) * rad * 0.16, 0.5 + sin(a) * rad * 0.16))
			cols.append(Color(d, 0.25, 0.0, 1.0))

	# Center fan
	for si in p_segs:
		var a := pond_base + 1 + si
		var b := pond_base + 1 + ((si + 1) % p_segs)
		indices.append(pond_base); indices.append(b); indices.append(a)
	# Outer rings
	for ri in range(1, p_rings):
		var r0 := pond_base + 1 + (ri - 1) * p_segs
		var r1 := pond_base + 1 + ri * p_segs
		for si in p_segs:
			var sn := (si + 1) % p_segs
			var v00 := r0 + si
			var v10 := r0 + sn
			var v01 := r1 + si
			var v11 := r1 + sn
			indices.append(v00); indices.append(v10); indices.append(v11)
			indices.append(v00); indices.append(v11); indices.append(v01)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("water_nrm", RIPPLE_NRM)

	var mi := MeshInstance3D.new()
	mi.name = "AnimatedWater"
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
