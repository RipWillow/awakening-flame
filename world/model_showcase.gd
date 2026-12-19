class_name ModelShowcase
extends Node3D
## Walkable All-Models Showcase Gallery in the NW open meadow (free-roam only).
## Places all 177 unique baked models in extra-generously spaced, category-grouped
## walkable aisles with grounded AABBs, numbered Label3D placards, category signposts,
## and warm twilight guide lanterns. Zero impact on --smoke / --touchtest / --colcheck
## and zero FPS impact elsewhere on the 1,500 m map (distance-gated).

const MANIFEST_PATH := "res://data/model_showcase_manifest.json"
const GALLERY_ORIGIN := Vector2(-216.0, -96.0)
const GALLERY_CENTER := Vector2(-318.0, -205.0)
const ENTRANCE_POS := Vector2(-198.0, -88.0)
const ACTIVE_RADIUS := 280.0
const HIDE_RADIUS := 330.0
const MAX_ROW_SPAN_X := 205.0

var _player: Node3D = null
var _terrain: TerrainField = null
var _enabled: bool = false
var _built: bool = false
var _building: bool = false
var _build_root: Node3D = null
var _models: Array = []
var _total_count: int = 0
var _placed_count: int = 0
var _poll_accum: float = 0.0

# Incremental layout cursor
var _build_idx: int = 0
var _cur_x: float = GALLERY_ORIGIN.x
var _cur_z: float = GALLERY_ORIGIN.y
var _row_max_depth: float = 0.0
var _last_category: String = ""
var _lantern_count: int = 0

var _post_mat: StandardMaterial3D = null
var _orb_mat: StandardMaterial3D = null
var _post_mesh: CylinderMesh = null
var _orb_mesh: SphereMesh = null


func setup(player_node: Node3D, terrain: TerrainField, free_roam: bool) -> void:
	_player = player_node
	_terrain = terrain
	var args := OS.get_cmdline_user_args()
	_enabled = free_roam 		and not args.has("--smoke") 		and not args.has("--touchtest") 		and not args.has("--colcheck")
	if not _enabled:
		set_process(false)
		return
	_load_manifest()
	_init_shared_props()
	set_process(true)


func get_model_count() -> int:
	return _total_count


func get_entrance_position() -> Vector3:
	var wy := _terrain.height_at(ENTRANCE_POS.x, ENTRANCE_POS.y) if _terrain != null else 0.0
	return Vector3(ENTRANCE_POS.x, wy + 0.75, ENTRANCE_POS.y)


func ensure_built() -> void:
	if not _enabled:
		return
	if _build_root == null:
		_start_build()
	while _building and _build_idx < _models.size():
		_place_next_model()
	if _build_root != null:
		_build_root.visible = true


func _process(delta: float) -> void:
	if not _enabled or _player == null:
		return
	if _building:
		var per_frame := 8
		while per_frame > 0 and _build_idx < _models.size():
			_place_next_model()
			per_frame -= 1
		return
	_poll_accum += delta
	if _poll_accum < 0.35:
		return
	_poll_accum = 0.0
	var p2 := Vector2(_player.global_position.x, _player.global_position.z)
	var dist := p2.distance_to(GALLERY_CENTER)
	if not _built and dist <= ACTIVE_RADIUS:
		_start_build()
	elif _built and _build_root != null:
		if _build_root.visible and dist > HIDE_RADIUS:
			_build_root.visible = false
		elif not _build_root.visible and dist <= ACTIVE_RADIUS:
			_build_root.visible = true


func _load_manifest() -> void:
	_models.clear()
	_total_count = 0
	if not FileAccess.file_exists(MANIFEST_PATH):
		return
	var f := FileAccess.open(MANIFEST_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		var arr: Variant = (parsed as Dictionary).get("models", [])
		if arr is Array:
			_models = arr
			_total_count = _models.size()


func _init_shared_props() -> void:
	_post_mat = StandardMaterial3D.new()
	_post_mat.albedo_color = Color(0.24, 0.17, 0.12)
	_post_mat.roughness = 0.88

	_orb_mat = StandardMaterial3D.new()
	_orb_mat.albedo_color = Color(1.0, 0.82, 0.48)
	_orb_mat.emission_enabled = true
	_orb_mat.emission = Color(1.0, 0.72, 0.34)
	_orb_mat.emission_energy_multiplier = 1.0
	_orb_mat.roughness = 0.35

	_post_mesh = CylinderMesh.new()
	_post_mesh.top_radius = 0.07
	_post_mesh.bottom_radius = 0.10
	_post_mesh.height = 2.6
	_post_mesh.radial_segments = 6

	_orb_mesh = SphereMesh.new()
	_orb_mesh.radius = 0.22
	_orb_mesh.height = 0.44
	_orb_mesh.radial_segments = 8
	_orb_mesh.rings = 6


func _start_build() -> void:
	if _build_root != null:
		return
	_build_root = Node3D.new()
	_build_root.name = "ShowcaseRoot"
	add_child(_build_root)
	_build_idx = 0
	_placed_count = 0
	_cur_x = GALLERY_ORIGIN.x
	_cur_z = GALLERY_ORIGIN.y
	_row_max_depth = 0.0
	_last_category = ""
	_lantern_count = 0
	_building = true
	# Entrance banner
	_spawn_banner(
		Vector2(ENTRANCE_POS.x - 6.0, ENTRANCE_POS.y + 4.5),
		"MODEL SHOWCASE GALLERY (%d MODELS)\nWalk West (-X) or North (-Z) · Use 1P & Zoom to Inspect" % _total_count,
		true
	)


func _place_next_model() -> void:
	if _build_idx >= _models.size():
		_building = false
		_built = true
		AdrenoSanitizer.sanitize_tree(_build_root)
		return
	var entry: Dictionary = _models[_build_idx]
	_build_idx += 1

	var idx := int(entry.get("index", _build_idx))
	var slug := str(entry.get("slug", "unknown"))
	var cat := str(entry.get("category", "misc"))
	var cat_label := str(entry.get("category_label", cat))
	var res_path := str(entry.get("res_path", ""))
	if res_path.is_empty() or not ResourceLoader.exists(res_path):
		return

	var packed := ResourceLoader.load(res_path) as PackedScene
	if packed == null:
		return
	var inst := packed.instantiate()
	if not (inst is Node3D):
		inst.queue_free()
		return
	var node := inst as Node3D
	node.name = "M%03d_%s" % [idx, slug]

	# Compute true local visual AABB before placing
	var aabb_info := _compute_visual_aabb(node)
	var has_aabb: bool = aabb_info["valid"]
	var aabb: AABB = aabb_info["aabb"]
	var footprint := clampf(maxf(aabb.size.x, aabb.size.z), 0.5, 28.0) if has_aabb else 2.0
	var height := clampf(aabb.size.y, 0.4, 30.0) if has_aabb else 2.0
	var min_y := aabb.position.y if has_aabb else 0.0

	# Extra-generous spacing: >= max(footprint + 4.5, 7.0) for small/med, footprint + 8.0 for huge
	var is_large := (footprint > 6.0 or height > 6.0)
	var slot_w := (footprint + 8.0) if is_large else maxf(footprint + 4.5, 7.0)

	# Start a new aisle when category changes OR row width exceeds MAX_ROW_SPAN_X
	var new_cat := (cat != _last_category)
	if new_cat and not _last_category.is_empty():
		_advance_row()
	elif (GALLERY_ORIGIN.x - (_cur_x - slot_w)) > MAX_ROW_SPAN_X and _cur_x < GALLERY_ORIGIN.x - 1.0:
		_advance_row()

	if new_cat:
		_last_category = cat
		_spawn_category_sign(Vector2(GALLERY_ORIGIN.x + 5.5, _cur_z), cat_label, cat)

	var wx := _cur_x - slot_w * 0.5
	var wz := _cur_z
	_cur_x -= slot_w
	_row_max_depth = maxf(_row_max_depth, footprint)

	var ground_y := _terrain.height_at(wx, wz) if _terrain != null else 0.0
	node.position = Vector3(wx, ground_y - min_y, wz)
	_build_root.add_child(node)
	AdrenoSanitizer.sanitize_tree(node)  # Adreno 640: clamp emissive GLB materials (glowing ground roots, fungi, ley etches...)

	var vis_end := 140.0 if is_large else 90.0
	_configure_showcase_meshes(node, vis_end)

	# Numbered Label3D placard
	var lbl := Label3D.new()
	lbl.name = "Lbl_%03d" % idx
	lbl.text = "#%03d · %s\n[%s]" % [idx, slug, cat]
	lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	lbl.font_size = 42
	lbl.outline_size = 10
	lbl.pixel_size = 0.008
	lbl.modulate = Color(1.0, 0.96, 0.86)
	lbl.outline_modulate = Color(0.05, 0.04, 0.08, 0.95)
	lbl.visibility_range_end = 32.0
	lbl.visibility_range_end_margin = 6.0
	lbl.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lbl_y := ground_y + clampf(height + 0.85, 2.2, 10.5)
	var lbl_z := wz + minf(footprint * 0.35 + 0.7, 3.6)
	lbl.position = Vector3(wx, lbl_y, lbl_z)
	_build_root.add_child(lbl)

	_placed_count += 1
	if _build_idx >= _models.size():
		_building = false
		_built = true
		AdrenoSanitizer.sanitize_tree(_build_root)


func _advance_row() -> void:
	# Wide walkable aisle (>= 10 m clear between rows)
	var step_z := maxf(_row_max_depth + 10.0, 14.0)
	_cur_z -= step_z
	_cur_x = GALLERY_ORIGIN.x
	_row_max_depth = 0.0
	# Place a mid-aisle warm guide lantern every 2 rows for clear twilight inspection
	if _lantern_count < 10 and int(abs(_cur_z - GALLERY_ORIGIN.y)) % 28 < int(step_z):
		_spawn_lantern(Vector2(GALLERY_ORIGIN.x - 95.0, _cur_z + step_z * 0.5), true)


func _spawn_category_sign(pos2: Vector2, label_text: String, cat_key: String) -> void:
	var gy := _terrain.height_at(pos2.x, pos2.y) if _terrain != null else 0.0
	_spawn_lantern(pos2, _lantern_count < 10)
	var lbl := Label3D.new()
	lbl.name = "CatSign_%s" % cat_key
	lbl.text = "▸ %s\n[%s]" % [label_text.to_upper(), cat_key]
	lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	lbl.font_size = 54
	lbl.outline_size = 12
	lbl.pixel_size = 0.010
	lbl.modulate = Color(1.0, 0.82, 0.44)
	lbl.outline_modulate = Color(0.06, 0.04, 0.08, 0.96)
	lbl.visibility_range_end = 90.0
	lbl.visibility_range_end_margin = 10.0
	lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lbl.position = Vector3(pos2.x, gy + 3.4, pos2.y)
	_build_root.add_child(lbl)


func _spawn_banner(pos2: Vector2, text: String, with_light: bool) -> void:
	var gy := _terrain.height_at(pos2.x, pos2.y) if _terrain != null else 0.0
	_spawn_lantern(pos2, with_light)
	var lbl := Label3D.new()
	lbl.name = "GalleryBanner"
	lbl.text = text
	lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	lbl.font_size = 58
	lbl.outline_size = 14
	lbl.pixel_size = 0.011
	lbl.modulate = Color(1.0, 0.90, 0.62)
	lbl.outline_modulate = Color(0.05, 0.04, 0.08, 0.96)
	lbl.visibility_range_end = 120.0
	lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lbl.position = Vector3(pos2.x, gy + 4.8, pos2.y)
	_build_root.add_child(lbl)


func _spawn_lantern(pos2: Vector2, add_omni: bool) -> void:
	var gy := _terrain.height_at(pos2.x, pos2.y) if _terrain != null else 0.0
	var post := MeshInstance3D.new()
	post.mesh = _post_mesh
	post.material_override = _post_mat
	post.position = Vector3(pos2.x, gy + 1.3, pos2.y)
	post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	post.visibility_range_end = 120.0
	_build_root.add_child(post)

	var orb := MeshInstance3D.new()
	orb.mesh = _orb_mesh
	orb.material_override = _orb_mat
	orb.position = Vector3(pos2.x, gy + 2.7, pos2.y)
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	orb.visibility_range_end = 120.0
	_build_root.add_child(orb)

	if add_omni and _lantern_count < 10:
		_lantern_count += 1
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.86, 0.64)
		light.light_energy = 1.65
		light.omni_range = 32.0
		light.omni_attenuation = 1.15
		light.shadow_enabled = false
		light.distance_fade_enabled = true
		light.distance_fade_begin = 65.0
		light.distance_fade_length = 25.0
		light.position = Vector3(pos2.x, gy + 3.1, pos2.y)
		_build_root.add_child(light)


func _compute_visual_aabb(root: Node3D) -> Dictionary:
	var state := {"valid": false, "aabb": AABB()}
	_accum_aabb_recursive(root, Transform3D.IDENTITY, state)
	return state


func _accum_aabb_recursive(node: Node, parent_xf: Transform3D, state: Dictionary) -> void:
	var cur_xf := parent_xf
	if node is Node3D:
		cur_xf = parent_xf * (node as Node3D).transform
	if node is VisualInstance3D:
		var local_aabb := (node as VisualInstance3D).get_aabb()
		if local_aabb.size.length_squared() > 0.00001:
			var world_aabb := cur_xf * local_aabb
			if not state["valid"]:
				state["aabb"] = world_aabb
				state["valid"] = true
			else:
				state["aabb"] = (state["aabb"] as AABB).merge(world_aabb)
	for child in node.get_children():
		_accum_aabb_recursive(child, cur_xf, state)


func _configure_showcase_meshes(node: Node, vis_end: float) -> void:
	if node is GeometryInstance3D:
		var gi := node as GeometryInstance3D
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gi.visibility_range_end = vis_end
		gi.visibility_range_end_margin = 12.0
		gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	for child in node.get_children():
		_configure_showcase_meshes(child, vis_end)
