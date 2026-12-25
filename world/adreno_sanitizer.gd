class_name AdrenoSanitizer
extends RefCounted
## Adreno 640 (Galaxy Note 10+, GLES3 / GL Compatibility) material & mesh sanitizer.
## Walks MeshInstance3D / MultiMeshInstance3D materials and ArrayMesh surfaces and fixes
## every known trigger for FP16 overflow, NaN propagation, and TBDR rainbow-pixel corruption:
##   - emission_energy_multiplier <= 1.0 and emission RGB <= 1.0
##   - albedo_color RGB clamped to [0.0, 1.0]
##   - roughness >= 0.30 (prevents GGX a^4 FP16 underflow/overflow -> NaN)
##   - metallic_specular <= 0.50
##   - normal_scale clamped to [-2.0, 2.0]; disable normal_enabled if normal_texture == null
##   - BLEND_MODE_ADD -> BLEND_MODE_MIX (additive overdraw corruption)
##   - On Android: disable clearcoat / anisotropy / refraction; TRANSPARENCY_ALPHA_DEPTH_PRE_PASS -> TRANSPARENCY_ALPHA
##   - On ArrayMesh surfaces with normal_enabled: repair missing, NaN, zero-length, or collinear tangents
##     (where |dot(N, T)| > 0.99 would cause normalize(cross(N, T)) == NaN in the fragment shader).
## Shared meshes and materials are sanitized once (cached by instance id).

const MAX_EMISSION_ENERGY := 1.0
const MIN_ROUGHNESS := 0.30
const MAX_SPECULAR := 0.50
const MAX_NORMAL_SCALE := 2.0

static var _seen_materials: Dictionary = {}
static var _seen_meshes: Dictionary = {}
static var fixed_count: int = 0
static var fixed_mesh_surfaces: int = 0


static func sanitize_material(m: Material) -> void:
	if m == null:
		return
	var id := m.get_instance_id()
	if _seen_materials.has(id):
		return
	_seen_materials[id] = true
	var is_android := OS.has_feature("android")
	if m is BaseMaterial3D:
		var bm := m as BaseMaterial3D
		if bm.emission_enabled:
			if not is_finite(bm.emission_energy_multiplier) or bm.emission_energy_multiplier > MAX_EMISSION_ENERGY:
				bm.emission_energy_multiplier = MAX_EMISSION_ENERGY
				fixed_count += 1
			if bm.emission.r > 1.0 or bm.emission.g > 1.0 or bm.emission.b > 1.0 or bm.emission.r < 0.0 or bm.emission.g < 0.0 or bm.emission.b < 0.0:
				bm.emission = Color(
					clampf(bm.emission.r, 0.0, 1.0),
					clampf(bm.emission.g, 0.0, 1.0),
					clampf(bm.emission.b, 0.0, 1.0),
					clampf(bm.emission.a, 0.0, 1.0)
				)
				fixed_count += 1
		if bm.albedo_color.r > 1.0 or bm.albedo_color.g > 1.0 or bm.albedo_color.b > 1.0:
			bm.albedo_color = Color(
				clampf(bm.albedo_color.r, 0.0, 1.0),
				clampf(bm.albedo_color.g, 0.0, 1.0),
				clampf(bm.albedo_color.b, 0.0, 1.0),
				clampf(bm.albedo_color.a, 0.0, 1.0)
			)
			fixed_count += 1
		if bm.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
			if not is_finite(bm.roughness) or bm.roughness < MIN_ROUGHNESS:
				bm.roughness = MIN_ROUGHNESS
				fixed_count += 1
			if not is_finite(bm.metallic_specular) or bm.metallic_specular > MAX_SPECULAR:
				bm.metallic_specular = MAX_SPECULAR
				fixed_count += 1
		if bm.blend_mode == BaseMaterial3D.BLEND_MODE_ADD:
			bm.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
			fixed_count += 1
		if bm.vertex_color_use_as_albedo and not bm.vertex_color_is_srgb:
			bm.vertex_color_is_srgb = true
			fixed_count += 1
		if bm.normal_enabled:
			if bm.normal_texture == null:
				bm.normal_enabled = false
				fixed_count += 1
			elif not is_finite(bm.normal_scale) or absf(bm.normal_scale) > MAX_NORMAL_SCALE:
				bm.normal_scale = clampf(bm.normal_scale, -MAX_NORMAL_SCALE, MAX_NORMAL_SCALE) if is_finite(bm.normal_scale) else 1.0
				fixed_count += 1
		if is_android:
			if bm.clearcoat_enabled:
				bm.clearcoat_enabled = false
				fixed_count += 1
			if bm.anisotropy_enabled:
				bm.anisotropy_enabled = false
				fixed_count += 1
			if bm.refraction_enabled:
				bm.refraction_enabled = false
				fixed_count += 1
			if bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
				bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				fixed_count += 1
	elif m is ShaderMaterial:
		var sm := m as ShaderMaterial
		var e: Variant = sm.get_shader_parameter("energy")
		if e is float and float(e) > MAX_EMISSION_ENERGY:
			sm.set_shader_parameter("energy", MAX_EMISSION_ENERGY)
			fixed_count += 1
	if m.next_pass != null:
		sanitize_material(m.next_pass)


static func _ortho_tangent(n: Vector3) -> Vector3:
	var up := Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT
	return up.cross(n).normalized()


static func _sanitize_array_mesh_tangents(am: ArrayMesh) -> void:
	# Only rebuild if at least one surface with normal_enabled has missing, NaN, zero, or collinear tangents.
	var sc := am.get_surface_count()
	if sc == 0:
		return
	# Skip meshes with blend shapes to preserve morph targets untouched.
	if am.get_blend_shape_count() > 0:
		return
	var needs_rebuild := false
	var surf_arrays_list: Array = []
	var surf_mats: Array[Material] = []
	var surf_names: Array[String] = []
	var surf_prims: Array[int] = []
	var surf_flags: Array[int] = []

	for s in sc:
		var mat := am.surface_get_material(s)
		var has_nrm_map := (mat is BaseMaterial3D and (mat as BaseMaterial3D).normal_enabled)
		var arrays := am.surface_get_arrays(s)
		var prim := am.surface_get_primitive_type(s)
		var fmt := am.surface_get_format(s)
		# Keep only non-compressed surface flags so rebuilt tangents stay exact.
		var keep_flags := fmt & (Mesh.ARRAY_FLAG_USE_2D_VERTICES | Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		surf_arrays_list.append(arrays)
		surf_mats.append(mat)
		surf_names.append(am.surface_get_name(s))
		surf_prims.append(prim)
		surf_flags.append(keep_flags)

		if not has_nrm_map:
			continue
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] if arrays[Mesh.ARRAY_VERTEX] != null else PackedVector3Array()
		if verts.size() == 0:
			continue
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var tans: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT] if arrays[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
		if norms.size() != verts.size():
			continue

		var bad := (tans.size() != verts.size() * 4)
		if not bad:
			for i in verts.size():
				var tx := tans[i * 4]
				var ty := tans[i * 4 + 1]
				var tz := tans[i * 4 + 2]
				var tw := tans[i * 4 + 3]
				if not is_finite(tx) or not is_finite(ty) or not is_finite(tz) or not is_finite(tw):
					bad = true
					break
				var l2 := tx * tx + ty * ty + tz * tz
				if l2 < 1e-6 or absf(absf(tw) - 1.0) > 0.1:
					bad = true
					break
				var n := norms[i]
				var nl2 := n.length_squared()
				if nl2 < 1e-6:
					bad = true
					break
				var dot := (tx * n.x + ty * n.y + tz * n.z) / sqrt(l2 * nl2)
				if absf(dot) > 0.99:
					bad = true
					break

		if bad:
			needs_rebuild = true
			fixed_mesh_surfaces += 1
			var new_norms := norms.duplicate()
			var new_tans := PackedFloat32Array()
			new_tans.resize(verts.size() * 4)
			var had_tans := (tans.size() == verts.size() * 4)
			for i in verts.size():
				var n := new_norms[i]
				if not is_finite(n.x) or not is_finite(n.y) or not is_finite(n.z) or n.length_squared() < 1e-6:
					n = Vector3.UP
				else:
					n = n.normalized()
				new_norms[i] = n
				var t := Vector3.ZERO
				var w := 1.0
				if had_tans:
					var tx := tans[i * 4]
					var ty := tans[i * 4 + 1]
					var tz := tans[i * 4 + 2]
					var tw := tans[i * 4 + 3]
					if is_finite(tx) and is_finite(ty) and is_finite(tz):
						t = Vector3(tx, ty, tz)
						# Gram-Schmidt orthogonalize against normal
						t = t - n * t.dot(n)
					if is_finite(tw) and tw < 0.0:
						w = -1.0
				if t.length_squared() < 1e-6:
					t = _ortho_tangent(n)
				else:
					t = t.normalized()
				new_tans[i * 4] = t.x
				new_tans[i * 4 + 1] = t.y
				new_tans[i * 4 + 2] = t.z
				new_tans[i * 4 + 3] = w
			arrays[Mesh.ARRAY_NORMAL] = new_norms
			arrays[Mesh.ARRAY_TANGENT] = new_tans
			surf_arrays_list[s] = arrays

	if not needs_rebuild:
		return
	am.clear_surfaces()
	for s in sc:
		am.add_surface_from_arrays(surf_prims[s], surf_arrays_list[s], [], {}, surf_flags[s])
		if not surf_names[s].is_empty():
			am.surface_set_name(s, surf_names[s])
		if surf_mats[s] != null:
			am.surface_set_material(s, surf_mats[s])


static func sanitize_mesh(mesh: Mesh) -> void:
	if mesh == null:
		return
	var id := mesh.get_instance_id()
	if _seen_meshes.has(id):
		return
	_seen_meshes[id] = true
	for i in mesh.get_surface_count():
		sanitize_material(mesh.surface_get_material(i))
	if mesh is ArrayMesh:
		_sanitize_array_mesh_tangents(mesh as ArrayMesh)


static func sanitize_geometry(gi: GeometryInstance3D) -> void:
	sanitize_material(gi.material_override)
	sanitize_material(gi.material_overlay)
	if gi is MeshInstance3D:
		var mi := gi as MeshInstance3D
		if mi.mesh != null:
			for i in mi.mesh.get_surface_count():
				sanitize_material(mi.get_surface_override_material(i))
			sanitize_mesh(mi.mesh)
	elif gi is MultiMeshInstance3D:
		var mmi := gi as MultiMeshInstance3D
		if mmi.multimesh != null:
			sanitize_mesh(mmi.multimesh.mesh)


## Sanitize a node and every descendant (safe to call repeatedly; cached).
static func sanitize_tree(root: Node) -> void:
	if root == null or not is_instance_valid(root):
		return
	if root is GeometryInstance3D:
		sanitize_geometry(root as GeometryInstance3D)
	for c in root.get_children():
		sanitize_tree(c)


## Clamp a pulsing emission value written every frame.
static func clamp_emission(v: float) -> float:
	return clampf(v, 0.0, MAX_EMISSION_ENERGY)
