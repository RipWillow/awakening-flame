class_name AdrenoSanitizer
extends RefCounted
## Adreno 640 (Galaxy Note 10+) material sanitizer.
## Walks MeshInstance3D / MultiMeshInstance3D materials (overrides, surface overrides and mesh
## surface materials) and clamps them so small emissive / pulsing props can never push the
## mobile GL framebuffer past safe values:
##   - emission_energy_multiplier <= 1.0
##   - roughness >= 0.30
##   - BLEND_MODE_ADD -> BLEND_MODE_MIX (additive overdraw is a known corruption trigger)
## Shared mesh materials are sanitized once (cached by instance id).

const MAX_EMISSION_ENERGY := 1.0
const MIN_ROUGHNESS := 0.30

static var _seen_materials: Dictionary = {}
static var _seen_meshes: Dictionary = {}
static var fixed_count: int = 0


static func sanitize_material(m: Material) -> void:
	if m == null:
		return
	var id := m.get_instance_id()
	if _seen_materials.has(id):
		return
	_seen_materials[id] = true
	if m is BaseMaterial3D:
		var bm := m as BaseMaterial3D
		if bm.emission_enabled and bm.emission_energy_multiplier > MAX_EMISSION_ENERGY:
			bm.emission_energy_multiplier = MAX_EMISSION_ENERGY
			fixed_count += 1
		if bm.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED and bm.roughness < MIN_ROUGHNESS:
			bm.roughness = MIN_ROUGHNESS
			fixed_count += 1
		if bm.blend_mode == BaseMaterial3D.BLEND_MODE_ADD:
			bm.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
			fixed_count += 1
	elif m is ShaderMaterial:
		var sm := m as ShaderMaterial
		var e: Variant = sm.get_shader_parameter("energy")
		if e is float and float(e) > MAX_EMISSION_ENERGY:
			sm.set_shader_parameter("energy", MAX_EMISSION_ENERGY)
			fixed_count += 1
	if m.next_pass != null:
		sanitize_material(m.next_pass)


static func sanitize_mesh(mesh: Mesh) -> void:
	if mesh == null:
		return
	var id := mesh.get_instance_id()
	if _seen_meshes.has(id):
		return
	_seen_meshes[id] = true
	for i in mesh.get_surface_count():
		sanitize_material(mesh.surface_get_material(i))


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
