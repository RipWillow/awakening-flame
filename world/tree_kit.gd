class_name TreeKit
extends RefCounted
## Realistic trees from assets_lib (tools/blender/tree_cards.py): decimated photo-bark wood + baked leaf cards (LOD0),
## and a two-quad impostor for distance. Placed as chunked MultiMeshes with visibility ranges.

const LEAF := preload("res://shaders/leaf_card.gdshader")
const BARK := preload("res://shaders/bark_photo.gdshader")
const ROOT := "res://assets/trees_r/"
static var _cache: Dictionary = {}


## Returns {"parts": [[Mesh, Material], ...], "imp": [Mesh, Material] or [], "h": native height, "w": width}
static func load_tree(tname: String) -> Dictionary:
	if _cache.has(tname):
		return _cache[tname]
	var ps: PackedScene = load(ROOT + tname + "/" + tname + ".glb")
	var inst := ps.instantiate()
	var parts: Array = []
	var h := 1.0
	var aabb := AABB()
	var first := true
	for n in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var b := mi.transform * mi.get_aabb()
		aabb = b if first else aabb.merge(b)
		first = false
	h = aabb.end.y
	for n in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var src: Material = mi.get_active_material(0)
		var sm := ShaderMaterial.new()
		var tex: Texture2D = null
		var ntex: Texture2D = null
		if src is BaseMaterial3D:
			tex = (src as BaseMaterial3D).albedo_texture
			ntex = (src as BaseMaterial3D).normal_texture
		var is_leaf := src != null and (src.resource_name.contains("leaf") or src.resource_name.contains("card"))
		if is_leaf:
			sm.shader = LEAF
			sm.set_shader_parameter("tree_height", h)
			sm.set_shader_parameter("canopy_center", Vector3(0, h * 0.62, 0))
		else:
			sm.shader = BARK
			if ntex != null:
				sm.set_shader_parameter("normal_tex", ntex)
			else:
				sm.set_shader_parameter("use_normal", false)
		if tex != null:
			sm.set_shader_parameter("albedo_tex", tex)
		var mesh: Mesh = mi.mesh  # tree_cards.py exports every part with an identity transform
		parts.append([mesh, sm, is_leaf])
	inst.free()
	var imp: Array = []
	var ip := ROOT + tname + "/" + tname + "_imp.png"
	if ResourceLoader.exists(ip):
		var w := aabb.size.x
		var info := ROOT + tname + "/" + tname + "_imp.txt"
		if FileAccess.file_exists(info):
			var f := FileAccess.get_file_as_string(info).split(" ")
			w = float(f[0])
			h = float(f[1])
		imp = [_impostor_mesh(w, h), _impostor_mat(load(ip), h)]
	var d := {"parts": parts, "imp": imp, "h": h, "w": aabb.size.x}
	_cache[tname] = d
	return d


static func _impostor_mat(tex: Texture2D, h: float) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = LEAF
	sm.set_shader_parameter("albedo_tex", tex)
	sm.set_shader_parameter("impostor", true)
	sm.set_shader_parameter("tree_height", h)
	sm.set_shader_parameter("translucency", 0.3)
	return sm


## Two crossed quads; the texture is an atlas with the front view on the left half and the side view on the right.
static func _impostor_mesh(w: float, h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in 2:
		var ax := Vector3(1, 0, 0) if q == 0 else Vector3(0, 0, 1)
		var nrm := Vector3(0, 0, 1) if q == 0 else Vector3(-1, 0, 0)
		var u0 := 0.5 * q
		var hw := w * 0.5
		var v := [[-ax * hw, Vector2(u0, 1)], [ax * hw, Vector2(u0 + 0.5, 1)], [ax * hw + Vector3(0, h, 0), Vector2(u0 + 0.5, 0)], [-ax * hw + Vector3(0, h, 0), Vector2(u0, 0)]]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_normal(nrm)
			st.set_uv(v[i][1])
			st.add_vertex(v[i][0])
	return st.commit()


## xforms (world) for one tree type. LOD0 up to lod_end, impostor from lod_end - margin to imp_end.
static func scatter(parent: Node3D, tname: String, xforms: Array, chunk: float = 36.0, lod_end: float = 70.0, imp_end: float = 240.0) -> void:
	var d := load_tree(tname)
	var buckets := {}
	for t in xforms:
		var key := Vector2i(int(floor((t as Transform3D).origin.x / chunk)), int(floor((t as Transform3D).origin.z / chunk)))
		if not buckets.has(key):
			buckets[key] = []
		buckets[key].append(t)
	for key in buckets:
		var list: Array = buckets[key]
		var center := Vector3((key.x + 0.5) * chunk, 0, (key.y + 0.5) * chunk)
		var layers: Array = []
		for p in d["parts"]:
			layers.append([p[0], p[1], 0.0, lod_end, true, p[2]])
		if not (d["imp"] as Array).is_empty():
			layers.append([d["imp"][0], d["imp"][1], lod_end - 6.0, imp_end, false, true])
		for L in layers:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = L[0]
			mm.instance_count = list.size()
			for j in list.size():
				var t: Transform3D = list[j]
				t.origin -= center
				mm.set_instance_transform(j, t)
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.set_meta("xforms", list.duplicate())  # world-space instance transforms
			mmi.material_override = L[1]
			mmi.position = center
			mmi.visibility_range_begin = L[2]
			mmi.visibility_range_end = L[3]
			mmi.visibility_range_begin_margin = 6.0 if L[2] > 0.0 else 0.0
			mmi.visibility_range_end_margin = 6.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if L[4] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(mmi)
