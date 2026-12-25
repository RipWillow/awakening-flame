extends SceneTree
## Headless Adreno 640 Model, Material, Texture & Environment Audit Script.
## Run:
##   godot --headless --path . --script res://tools/audit_adreno.gd
## Scans every GLB in res://assets/ (including assets/lib and Showcase manifest),
## checks imported meshes, normals, tangents, degenerate triangles, skinning,
## blend shapes, materials, textures, and .import settings.

const ASSETS_ROOT := "res://assets"
const MANIFEST_PATH := "res://data/model_showcase_manifest.json"
const MIN_SAFE_ROUGHNESS := 0.30
const MAX_SAFE_EMISSION := 1.0

var counts: Dictionary = {}
var file_issues: Dictionary = {} # path -> Array[String]
var total_glbs: int = 0
var total_meshes: int = 0
var total_surfaces: int = 0
var total_materials: int = 0
var seen_mats: Dictionary = {}
var seen_texs: Dictionary = {}
var tex_issues: Dictionary = {}


func _inc(key: String, n: int = 1) -> void:
	counts[key] = int(counts.get(key, 0)) + n


func _flag(path: String, issue: String) -> void:
	if not file_issues.has(path):
		file_issues[path] = []
	var arr: Array = file_issues[path]
	if not arr.has(issue):
		arr.append(issue)


func _is_pot(n: int) -> bool:
	return n > 0 and (n & (n - 1)) == 0


func _collect_glbs(dir_path: String, out: Array[String]) -> void:
	var d := DirAccess.open(dir_path)
	if d == null:
		return
	d.list_dir_begin()
	var name := d.get_next()
	while name != "":
		if not name.begins_with("."):
			var full := dir_path + "/" + name
			if d.current_is_dir():
				_collect_glbs(full, out)
			elif name.ends_with(".glb") or name.ends_with(".gltf"):
				out.append(full)
		name = d.get_next()
	d.list_dir_end()


func _audit_texture(tex: Texture2D, slot: String, owner_path: String) -> void:
	if tex == null:
		return
	var id := tex.get_instance_id()
	var w := tex.get_width()
	var h := tex.get_height()
	if not _is_pot(w) or not _is_pot(h):
		_flag(owner_path, "npot_tex(%s:%dx%d)" % [slot, w, h])
		if not seen_texs.has(id):
			_inc("tex_npot")
	if not seen_texs.has(id):
		seen_texs[id] = true
		_inc("unique_textures")
		if tex is CompressedTexture2D:
			_inc("tex_compressed")
		elif tex is ImageTexture:
			_inc("tex_imagetexture")
		var rpath := tex.resource_path
		if not rpath.is_empty() and FileAccess.file_exists(rpath + ".import"):
			var txt := FileAccess.get_file_as_string(rpath + ".import")
			if "compress/mode=4" in txt:
				_inc("tex_basis_universal")
				if slot == "normal":
					_inc("tex_normal_basis_universal")
					_flag(owner_path, "normal_basis_universal")
			if "mipmaps/generate=false" in txt:
				_inc("tex_no_mipmaps")
				_flag(owner_path, "tex_no_mipmaps(%s)" % slot)


func _audit_material(mat: Material, owner_path: String, has_vcolor: bool) -> Dictionary:
	var info := { "normal_enabled": false, "uses_tex": false }
	if mat == null:
		return info
	var id := mat.get_instance_id()
	var first_time := not seen_mats.has(id)
	if first_time:
		seen_mats[id] = true
		total_materials += 1

	if mat is BaseMaterial3D:
		var bm := mat as BaseMaterial3D
		info["normal_enabled"] = bm.normal_enabled
		info["uses_tex"] = (bm.albedo_texture != null or bm.normal_texture != null or bm.roughness_texture != null or bm.metallic_texture != null or bm.emission_texture != null)

		if bm.emission_enabled:
			var max_c := maxf(bm.emission.r, maxf(bm.emission.g, bm.emission.b))
			if bm.emission_energy_multiplier > MAX_SAFE_EMISSION + 0.001 or max_c > 1.001 or is_nan(bm.emission_energy_multiplier) or is_inf(bm.emission_energy_multiplier):
				_flag(owner_path, "high_emission(e=%.2f,c=%.2f)" % [bm.emission_energy_multiplier, max_c])
				if first_time: _inc("mat_high_emission")
		if bm.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED and bm.roughness < MIN_SAFE_ROUGHNESS - 0.001:
			_flag(owner_path, "low_roughness(%.2f)" % bm.roughness)
			if first_time: _inc("mat_low_roughness")
		if bm.metallic > 0.01:
			if first_time: _inc("mat_metallic")
		if bm.metallic_specular > 0.55:
			_flag(owner_path, "high_specular(%.2f)" % bm.metallic_specular)
			if first_time: _inc("mat_high_specular")
		if bm.clearcoat_enabled:
			_flag(owner_path, "clearcoat_enabled")
			if first_time: _inc("mat_clearcoat")
		if bm.anisotropy_enabled:
			_flag(owner_path, "anisotropy_enabled")
			if first_time: _inc("mat_anisotropy")
		if bm.subsurf_scatter_enabled:
			_flag(owner_path, "subsurf_scatter")
			if first_time: _inc("mat_subsurf")
		if bm.refraction_enabled:
			_flag(owner_path, "refraction_enabled")
			if first_time: _inc("mat_refraction")
		if bm.rim_enabled:
			_flag(owner_path, "rim_enabled")
			if first_time: _inc("mat_rim")
		if bm.backlight_enabled:
			_flag(owner_path, "backlight_enabled")
			if first_time: _inc("mat_backlight")
		if bm.blend_mode == BaseMaterial3D.BLEND_MODE_ADD:
			_flag(owner_path, "blend_mode_add")
			if first_time: _inc("mat_blend_add")
		if bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
			_flag(owner_path, "transparency_alpha")
			if first_time: _inc("mat_transparency_alpha")
		elif bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
			if first_time: _inc("mat_transparency_scissor")
		elif bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_HASH:
			_flag(owner_path, "transparency_alpha_hash")
			if first_time: _inc("mat_transparency_hash")
		elif bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
			_flag(owner_path, "transparency_depth_prepass")
			if first_time: _inc("mat_transparency_prepass")
		if bm.cull_mode == BaseMaterial3D.CULL_DISABLED:
			if first_time: _inc("mat_cull_disabled")
		if bm.vertex_color_use_as_albedo:
			if first_time: _inc("mat_vcolor_albedo")
			if not bm.vertex_color_is_srgb:
				_flag(owner_path, "vcolor_not_srgb")
				if first_time: _inc("mat_vcolor_not_srgb")
			if not has_vcolor:
				_flag(owner_path, "vcolor_enabled_but_no_array")
				if first_time: _inc("mat_vcolor_missing_array")
		if bm.albedo_color.r > 1.001 or bm.albedo_color.g > 1.001 or bm.albedo_color.b > 1.001:
			_flag(owner_path, "hdr_albedo_color")
			if first_time: _inc("mat_hdr_albedo")
		if bm.normal_enabled:
			if first_time: _inc("mat_normal_enabled")
			if bm.normal_texture == null:
				_flag(owner_path, "normal_enabled_null_tex")
				if first_time: _inc("mat_normal_null_tex")
			elif absf(bm.normal_scale) > 2.5 or is_nan(bm.normal_scale):
				_flag(owner_path, "extreme_normal_scale(%.2f)" % bm.normal_scale)
				if first_time: _inc("mat_extreme_normal_scale")

		_audit_texture(bm.albedo_texture, "albedo", owner_path)
		_audit_texture(bm.normal_texture, "normal", owner_path)
		_audit_texture(bm.roughness_texture, "roughness", owner_path)
		_audit_texture(bm.metallic_texture, "metallic", owner_path)
		_audit_texture(bm.emission_texture, "emission", owner_path)
		_audit_texture(bm.ao_texture, "ao", owner_path)
	return info


func _audit_mesh(mesh: Mesh, owner_path: String) -> void:
	if mesh == null:
		return
	total_meshes += 1
	var bs_count: int = (mesh as ArrayMesh).get_blend_shape_count() if mesh is ArrayMesh else 0
	if bs_count > 0:
		_flag(owner_path, "blend_shapes(%d)" % bs_count)
		_inc("mesh_with_blend_shapes")

	for s in mesh.get_surface_count():
		total_surfaces += 1
		var fmt: int = (mesh as ArrayMesh).surface_get_format(s) if mesh is ArrayMesh else 0
		if (fmt & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES) != 0:
			_inc("surf_compressed_attributes")
		var arrays := mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] if arrays[Mesh.ARRAY_VERTEX] != null else PackedVector3Array()
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var tans: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT] if arrays[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS] if arrays[Mesh.ARRAY_WEIGHTS] != null else PackedFloat32Array()
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES] if arrays[Mesh.ARRAY_BONES] != null else PackedInt32Array()

		var mat := mesh.surface_get_material(s)
		var minfo := _audit_material(mat, owner_path, cols.size() > 0)

		if verts.size() > 65535:
			_flag(owner_path, "verts_gt_65535(%d)" % verts.size())
			_inc("surf_verts_gt_65535")

		# Check positions for NaN/Inf
		var nan_v := 0
		for v in verts:
			if not is_finite(v.x) or not is_finite(v.y) or not is_finite(v.z):
				nan_v += 1
		if nan_v > 0:
			_flag(owner_path, "nan_pos(%d)" % nan_v)
			_inc("surf_nan_pos")

		# Check normals
		if norms.size() == 0:
			_flag(owner_path, "missing_normals")
			_inc("surf_missing_normals")
		else:
			var nan_n := 0
			var zero_n := 0
			for n in norms:
				if not is_finite(n.x) or not is_finite(n.y) or not is_finite(n.z):
					nan_n += 1
				elif n.length_squared() < 1e-6:
					zero_n += 1
			if nan_n > 0:
				_flag(owner_path, "nan_normals(%d)" % nan_n)
				_inc("surf_nan_normals")
			if zero_n > 0:
				_flag(owner_path, "zero_normals(%d)" % zero_n)
				_inc("surf_zero_normals")

		# Check tangents
		if tans.size() == 0:
			if minfo["normal_enabled"]:
				_flag(owner_path, "missing_tangents_with_normal_map")
				_inc("surf_missing_tangents_with_nrm")
		else:
			var nan_t := 0
			var zero_t := 0
			var bad_w := 0
			var collin := 0
			var n_tans := tans.size() / 4
			for i in n_tans:
				var tx := tans[i * 4]
				var ty := tans[i * 4 + 1]
				var tz := tans[i * 4 + 2]
				var tw := tans[i * 4 + 3]
				if not is_finite(tx) or not is_finite(ty) or not is_finite(tz) or not is_finite(tw):
					nan_t += 1
				else:
					var l2 := tx * tx + ty * ty + tz * tz
					if l2 < 1e-6:
						zero_t += 1
					if absf(absf(tw) - 1.0) > 0.1:
						bad_w += 1
					if i < norms.size() and l2 >= 1e-6:
						var n := norms[i]
						var nl2 := n.length_squared()
						if nl2 >= 1e-6:
							var dot := (tx * n.x + ty * n.y + tz * n.z) / sqrt(l2 * nl2)
							if absf(dot) > 0.995:
								collin += 1
			if nan_t > 0:
				_flag(owner_path, "nan_tangents(%d)" % nan_t)
				_inc("surf_nan_tangents")
			if zero_t > 0:
				_flag(owner_path, "zero_tangents(%d)" % zero_t)
				_inc("surf_zero_tangents")
			if bad_w > 0:
				_flag(owner_path, "bad_tangent_w(%d)" % bad_w)
				_inc("surf_bad_tangent_w")
			if collin > 0 and minfo["normal_enabled"]:
				_flag(owner_path, "collinear_tangent_normal(%d/%d)" % [collin, n_tans])
				_inc("surf_collinear_tangent_normal")

		# Check UVs
		if uvs.size() == 0 and minfo["uses_tex"]:
			_flag(owner_path, "missing_uv_with_tex")
			_inc("surf_missing_uv_with_tex")
		elif uvs.size() > 0:
			var nan_uv := 0
			for uv in uvs:
				if not is_finite(uv.x) or not is_finite(uv.y):
					nan_uv += 1
			if nan_uv > 0:
				_flag(owner_path, "nan_uv(%d)" % nan_uv)
				_inc("surf_nan_uv")

		# Check skinning weights
		if weights.size() > 0 and verts.size() > 0:
			var per_v := weights.size() / verts.size()
			var zero_w := 0
			for i in verts.size():
				var s_w := 0.0
				for j in per_v:
					s_w += weights[i * per_v + j]
				if s_w < 1e-4 or not is_finite(s_w):
					zero_w += 1
			if zero_w > 0:
				_flag(owner_path, "zero_bone_weights(%d)" % zero_w)
				_inc("surf_zero_bone_weights")

		# Check degenerate triangles
		var n_tris := (indices.size() / 3) if indices.size() > 0 else (verts.size() / 3)
		if n_tris > 0 and n_tris <= 120000:
			var deg := 0
			var vc := verts.size()
			for t in n_tris:
				var i0 := indices[t * 3] if indices.size() > 0 else t * 3
				var i1 := indices[t * 3 + 1] if indices.size() > 0 else t * 3 + 1
				var i2 := indices[t * 3 + 2] if indices.size() > 0 else t * 3 + 2
				if i0 == i1 or i1 == i2 or i0 == i2 or i0 < 0 or i1 < 0 or i2 < 0 or i0 >= vc or i1 >= vc or i2 >= vc:
					deg += 1
					continue
				var e1 := verts[i1] - verts[i0]
				var e2 := verts[i2] - verts[i0]
				if e1.cross(e2).length_squared() < 1e-14:
					deg += 1
			if deg > 0:
				_flag(owner_path, "degen_tris(%d/%d)" % [deg, n_tris])
				_inc("surf_degen_tris")


func _walk_node(node: Node, owner_path: String) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			_audit_mesh(mi.mesh, owner_path)
			for s in mi.mesh.get_surface_count():
				var ov := mi.get_surface_override_material(s)
				if ov != null:
					_audit_material(ov, owner_path, false)
		if mi.material_override != null:
			_audit_material(mi.material_override, owner_path, false)
	if node is Skeleton3D:
		var sk := node as Skeleton3D
		var bc := sk.get_bone_count()
		_inc("skeletons")
		if bc > 64:
			_flag(owner_path, "high_bone_count(%d)" % bc)
			_inc("skel_high_bones")
	for c in node.get_children():
		_walk_node(c, owner_path)


func _init() -> void:
	var run_san := OS.get_cmdline_user_args().has("--after-sanitize")
	var t0 := Time.get_ticks_msec()
	var glbs: Array[String] = []
	_collect_glbs(ASSETS_ROOT, glbs)
	glbs.sort()
	total_glbs = glbs.size()
	print("=== ADRENO 640 GODOT HEADLESS AUDIT ===")
	print("GLBs discovered under %s: %d" % [ASSETS_ROOT, total_glbs])

	for p in glbs:
		var packed := ResourceLoader.load(p) as PackedScene
		if packed == null:
			_flag(p, "failed_to_load")
			_inc("glb_load_failed")
			continue
		var inst := packed.instantiate()
		if inst == null:
			_flag(p, "failed_to_instantiate")
			_inc("glb_inst_failed")
			continue
		if run_san:
			AdrenoSanitizer.sanitize_tree(inst)
		_walk_node(inst, p)
		inst.free()

	print("Totals: glbs=%d, meshes=%d, surfaces=%d, unique_materials=%d, unique_textures=%d" % [
		total_glbs, total_meshes, total_surfaces, total_materials, seen_texs.size()
	])
	print("--- ISSUE COUNTS ---")
	var keys := counts.keys()
	keys.sort()
	for k in keys:
		print("  %s: %d" % [k, counts[k]])

	print("--- AFFECTED GLBs: %d / %d ---" % [file_issues.size(), total_glbs])
	var fkeys := file_issues.keys()
	fkeys.sort()
	var shown := 0
	for fk in fkeys:
		if shown < 50:
			print("  %s: %s" % [fk, ", ".join(file_issues[fk])])
			shown += 1
	if fkeys.size() > 50:
		print("  ... and %d more files" % (fkeys.size() - 50))
	var dt := Time.get_ticks_msec() - t0
	if run_san:
		print("AdrenoSanitizer: fixed_materials=%d, fixed_mesh_surfaces=%d, total_elapsed_ms=%d" % [AdrenoSanitizer.fixed_count, AdrenoSanitizer.fixed_mesh_surfaces, dt])
	else:
		print("Audit elapsed_ms=%d" % dt)
	quit(0)
