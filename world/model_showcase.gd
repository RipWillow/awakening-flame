class_name ModelShowcase
extends Node3D
## Clean Reworked Asset Gallery placed right in front of the free-roam spawn.
## Displays ONLY upgraded, multi-angle-audited, Adreno-safe models organized in
## spacious, labeled category rows. Enterable buildings get walkable trimesh
## collision (so open doorways can be walked straight through) and mobile-friendly
## visibility-range culling on all Interior_* meshes.

const MANIFEST_PATH := "res://data/model_showcase_manifest.json"
const GALLERY_ORIGIN := Vector2(0.0, -14.0)
const GALLERY_CENTER := Vector2(0.0, -52.0)
const ENTRANCE_POS := Vector2(0.0, 4.0)
const ACTIVE_RADIUS := 280.0
const HIDE_RADIUS := 340.0
const INTERIOR_VIS_END := 38.0

var _player: Node3D = null
var _terrain: TerrainField = null
var _enabled: bool = false
var _built: bool = false
var _build_root: Node3D = null
var _models: Array = []
var _total_count: int = 0
var _placed_count: int = 0

var _post_mat: StandardMaterial3D = null
var _orb_mat: StandardMaterial3D = null
var _post_mesh: CylinderMesh = null
var _orb_mesh: SphereMesh = null


func setup(player_node: Node3D, terrain: TerrainField, free_roam: bool) -> void:
	_player = player_node
	_terrain = terrain
	var args := OS.get_cmdline_user_args()
	_enabled = free_roam \
		and not args.has("--smoke") \
		and not args.has("--touchtest") \
		and not args.has("--colcheck")
	if not _enabled:
		set_process(false)
		return
	_load_manifest()
	_init_shared_props()
	set_process(false)


func get_model_count() -> int:
	return _total_count


func get_entrance_position() -> Vector3:
	var wy := _terrain.height_at(ENTRANCE_POS.x, ENTRANCE_POS.y) if _terrain != null else 0.0
	return Vector3(ENTRANCE_POS.x, wy + 0.75, ENTRANCE_POS.y)


func ensure_built() -> void:
	if not _enabled:
		return
	if _built and _build_root != null:
		_build_root.visible = true
		return
	_build_all()


func _load_manifest() -> void:
	_models.clear()
	_total_count = 0
	if not FileAccess.file_exists(MANIFEST_PATH):
		return
	var txt := FileAccess.get_file_as_string(MANIFEST_PATH)
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) == TYPE_DICTIONARY and parsed.has("models"):
		_models = parsed["models"]
		_total_count = _models.size()


func _init_shared_props() -> void:
	_post_mat = StandardMaterial3D.new()
	_post_mat.albedo_color = Color(0.24, 0.20, 0.17)
	_post_mat.roughness = 0.85

	_orb_mat = StandardMaterial3D.new()
	_orb_mat.albedo_color = Color(1.0, 0.86, 0.58)
	_orb_mat.roughness = 0.45
	_orb_mat.emission_enabled = true
	_orb_mat.emission = Color(1.0, 0.76, 0.36)
	_orb_mat.emission_energy_multiplier = 0.90

	_post_mesh = CylinderMesh.new()
	_post_mesh.top_radius = 0.07
	_post_mesh.bottom_radius = 0.10
	_post_mesh.height = 3.1
	_post_mesh.radial_segments = 8

	_orb_mesh = SphereMesh.new()
	_orb_mesh.radius = 0.20
	_orb_mesh.height = 0.40
	_orb_mesh.radial_segments = 10
	_orb_mesh.rings = 6


func _build_all() -> void:
	if _build_root != null:
		_build_root.queue_free()
	_build_root = Node3D.new()
	_build_root.name = "ReworkedAssetGallery"
	add_child(_build_root)
	_placed_count = 0

	# Group models by category preserving manifest order
	var cat_order: Array[String] = []
	var cat_labels: Dictionary = {}
	var by_cat: Dictionary = {}
	for m in _models:
		var c: String = str(m.get("category", "misc"))
		if not by_cat.has(c):
			cat_order.append(c)
			by_cat[c] = []
			cat_labels[c] = str(m.get("category_label", c.capitalize()))
		(by_cat[c] as Array).append(m)

	# Entrance banner & welcome lanterns
	_spawn_category_sign(Vector2(0.0, GALLERY_ORIGIN.y + 8.5), "REWORKED ASSET GALLERY (%d Models)" % _total_count, "Walk straight ahead · Enter buildings through open doors")
	_spawn_lantern(Vector2(-5.0, GALLERY_ORIGIN.y + 7.5), true)
	_spawn_lantern(Vector2( 5.0, GALLERY_ORIGIN.y + 7.5), true)

	var cur_z: float = GALLERY_ORIGIN.y
	for cat in cat_order:
		var group: Array = by_cat[cat]
		if group.is_empty():
			continue
		var is_building_row: bool = (cat == "buildings" or cat == "structures")
		var slot_spacing: float = 13.5 if is_building_row else 6.8
		var row_depth: float = 18.0 if is_building_row else 12.0

		# Category header centered at start of row
		_spawn_category_sign(Vector2(0.0, cur_z + (6.5 if is_building_row else 3.8)), str(cat_labels[cat]), "%d upgraded models" % group.size())

		var total_w: float = float(group.size() - 1) * slot_spacing
		var start_x: float = -total_w * 0.5
		for i in range(group.size()):
			var entry: Dictionary = group[i]
			var wx: float = start_x + float(i) * slot_spacing
			_place_model(entry, wx, cur_z)

		# Flanking warm lanterns for clean twilight visibility
		_spawn_lantern(Vector2(start_x - 4.5, cur_z + 4.0), false)
		_spawn_lantern(Vector2(-start_x + 4.5, cur_z + 4.0), false)
		cur_z -= row_depth

	AdrenoSanitizer.sanitize_tree(_build_root)
	_built = true


func _place_model(entry: Dictionary, wx: float, wz: float) -> void:
	var res_path: String = str(entry.get("res_path", ""))
	var slug: String = str(entry.get("slug", "model"))
	var cat: String = str(entry.get("category", "misc"))
	var idx: int = int(entry.get("index", _placed_count + 1))
	var enterable: bool = bool(entry.get("enterable", false))

	if res_path.is_empty() or not ResourceLoader.exists(res_path):
		return
	var packed := ResourceLoader.load(res_path) as PackedScene
	if packed == null:
		return
	var node := packed.instantiate() as Node3D
	if node == null:
		return
	node.name = "Gallery_%03d_%s" % [idx, slug]

	var bounds := _compute_local_aabb(node)
	var min_y: float = bounds.position.y
	var height: float = maxf(bounds.size.y, 0.5)
	var footprint: float = maxf(bounds.size.x, bounds.size.z)

	# Ground cleanly (slight -0.06 embed for buildings so sloped terrain never leaves floating corners)
	var ground_y := _terrain.height_at(wx, wz) if _terrain != null else 0.0
	var sink: float = 0.06 if enterable else 0.02
	node.position = Vector3(wx, ground_y - min_y - sink, wz)
	_build_root.add_child(node)
	AdrenoSanitizer.sanitize_tree(node)

	# Configure visibility ranges (including mobile Interior_* culling) and walkable collision
	var ext_vis: float = 140.0 if footprint >= 4.0 else 95.0
	_configure_gallery_node(node, ext_vis, enterable)

	# Clean Label3D placard in front of the model
	var lbl := Label3D.new()
	lbl.name = "Lbl_%03d" % idx
	var tag := " · WALK IN" if enterable else ""
	lbl.text = "#%02d · %s%s" % [idx, slug.replace("_", " ").capitalize(), tag]
	lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	lbl.font_size = 40
	lbl.outline_size = 10
	lbl.pixel_size = 0.0075
	lbl.modulate = Color(1.0, 0.96, 0.86)
	lbl.outline_modulate = Color(0.05, 0.04, 0.08, 0.95)
	lbl.visibility_range_end = 36.0
	lbl.visibility_range_end_margin = 6.0
	lbl.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lbl_y := ground_y + clampf(height + 0.75, 2.2, 8.5)
	var lbl_z := wz + minf(footprint * 0.45 + 0.8, 5.2)
	lbl.position = Vector3(wx, lbl_y, lbl_z)
	_build_root.add_child(lbl)
	_placed_count += 1


func _configure_gallery_node(root: Node3D, ext_vis: float, enterable: bool) -> void:
	var body := StaticBody3D.new()
	body.name = "GalleryCollision"
	root.add_child(body)

	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		for ch in cur.get_children():
			if ch == body:
				continue
			stack.append(ch)
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			var is_interior := mi.name.begins_with("Interior_") or (mi.get_parent() != null and mi.get_parent().name.begins_with("Interior_"))
			mi.visibility_range_end = INTERIOR_VIS_END if is_interior else ext_vis
			mi.visibility_range_end_margin = 5.0 if is_interior else 12.0
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if is_interior else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

			if mi.mesh != null:
				var shp: Shape3D = mi.mesh.create_trimesh_shape() if enterable else mi.mesh.create_convex_shape(true, false)
				if shp != null:
					var cs := CollisionShape3D.new()
					cs.shape = shp
					cs.transform = root.global_transform.affine_inverse() * mi.global_transform
					body.add_child(cs)


func _compute_local_aabb(root: Node3D) -> AABB:
	var has_any := false
	var acc := AABB()
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var n: Node = item[0]
		var xf: Transform3D = item[1]
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh != null:
				var ab := xf * mi.mesh.get_aabb()
				acc = ab if not has_any else acc.merge(ab)
				has_any = true
		for ch in n.get_children():
			if ch is Node3D:
				stack.append([ch, xf * (ch as Node3D).transform])
	if not has_any:
		return AABB(Vector3(-0.5, 0.0, -0.5), Vector3(1.0, 1.0, 1.0))
	return acc


func _spawn_category_sign(pos2: Vector2, title: String, subtitle: String) -> void:
	var wy := _terrain.height_at(pos2.x, pos2.y) if _terrain != null else 0.0
	var lbl := Label3D.new()
	lbl.text = "%s\n%s" % [title, subtitle]
	lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	lbl.font_size = 54
	lbl.outline_size = 12
	lbl.pixel_size = 0.011
	lbl.modulate = Color(1.0, 0.88, 0.56)
	lbl.outline_modulate = Color(0.05, 0.04, 0.08, 0.96)
	lbl.visibility_range_end = 75.0
	lbl.visibility_range_end_margin = 10.0
	lbl.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lbl.position = Vector3(pos2.x, wy + 3.8, pos2.y)
	_build_root.add_child(lbl)


func _spawn_lantern(pos2: Vector2, with_light: bool) -> void:
	var wy := _terrain.height_at(pos2.x, pos2.y) if _terrain != null else 0.0
	var post := MeshInstance3D.new()
	post.mesh = _post_mesh
	post.material_override = _post_mat
	post.position = Vector3(pos2.x, wy + 1.55, pos2.y)
	post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_root.add_child(post)

	var orb := MeshInstance3D.new()
	orb.mesh = _orb_mesh
	orb.material_override = _orb_mat
	orb.position = Vector3(pos2.x, wy + 3.22, pos2.y)
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_root.add_child(orb)

	if with_light:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.82, 0.55)
		l.light_energy = 1.6
		l.omni_range = 18.0
		l.shadow_enabled = false
		l.position = Vector3(pos2.x, wy + 3.35, pos2.y)
		_build_root.add_child(l)
