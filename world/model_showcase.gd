class_name ModelShowcase
extends Node3D
## Gearhollow Ancient City Test District (Clean Reworked Asset Gallery).
## Fits all 26 reworked models onto a graded three-tier ancient city test map:
##   1. South Gate Plaza & Kappa Main Gate (y = 0.0)
##   2. Lower Working & Residential Quarter (y = 0.0, grimdark lived-in wear)
##   3. Upper Citadel & Ancient Monument Terrace (y = +1.40 m, maintained centuries-old stone)
##   4. Northern Wilds Rim (Earth Prologue grove + Aetherreach fantasy flora)
## Every building sits on a custom-fitted dark ashlar stone foundation pad extending
## below grade so sloped or terraced edges never leave floating corners, with walkable
## trimesh collision and mobile-friendly Interior_* visibility culling.

const MANIFEST_PATH := "res://data/model_showcase_manifest.json"
const ENTRANCE_POS := Vector2(0.0, 5.0)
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
var _teal_orb_mat: StandardMaterial3D = null
var _stone_mat: StandardMaterial3D = null
var _trim_mat: StandardMaterial3D = null
var _post_mesh: CylinderMesh = null
var _orb_mesh: SphereMesh = null

# Curated district layout: slug -> { pos: Vector2, yaw: float, plinth: bool, district: String }
const DISTRICT_LAYOUT := {
	# --- South Gate Plaza (y = 0.0) ---
	"kappa_main_gate": {"pos": Vector2(0.0, -10.0), "yaw": 0.0, "plinth": true},
	"vanguard_signpost": {"pos": Vector2(-5.2, -3.5), "yaw": 0.35, "plinth": false},
	"vanguard_mage_lamp": {"pos": Vector2(5.2, -3.5), "yaw": -0.35, "plinth": false},

	# --- Lower Working & Residential Quarter (y = 0.0, grimdark common wear) ---
	"border_village_timber_house": {"pos": Vector2(-14.5, -29.0), "yaw": 1.32, "plinth": true},
	"gearhollow_facade_module": {"pos": Vector2(14.5, -29.0), "yaw": -1.32, "plinth": true},
	"kappa_field_tent": {"pos": Vector2(-16.0, -42.5), "yaw": 0.85, "plinth": false},
	"gearhollow_steam_cog_regulator": {"pos": Vector2(-8.2, -23.0), "yaw": 0.9, "plinth": false},
	"clockmaw_cog_console": {"pos": Vector2(8.2, -23.0), "yaw": -0.9, "plinth": false},
	"vanguard_supply_crate": {"pos": Vector2(-9.5, -36.5), "yaw": 0.4, "plinth": false},
	"frontier_campfire_ring": {"pos": Vector2(-9.8, -42.0), "yaw": 0.0, "plinth": false},

	# --- Upper Citadel & Ancient Monuments (y = +1.40 m, ancient maintained) ---
	"vanguard_watchtower": {"pos": Vector2(-16.5, -66.5), "yaw": 0.65, "plinth": true},
	"echo_engine_dome": {"pos": Vector2(0.0, -77.5), "yaw": 0.0, "plinth": true},
	"monastery_leaning_tower": {"pos": Vector2(17.5, -68.0), "yaw": -0.65, "plinth": true},
	"monastery_collapsed_gate": {"pos": Vector2(16.0, -56.5), "yaw": -0.25, "plinth": true},
	"ley_pylon_conduit": {"pos": Vector2(-8.5, -72.0), "yaw": 0.2, "plinth": false},
	"monastery_stone_brazier": {"pos": Vector2(8.5, -72.0), "yaw": -0.2, "plinth": false},

	# --- Northern Wilds Arches & Flora (y = +1.4 -> +2.5 m) ---
	"sylvanthorn_weirwood_arch": {"pos": Vector2(-10.0, -93.0), "yaw": 0.12, "plinth": false},
	"shadowfen_ruin_arch": {"pos": Vector2(10.0, -93.0), "yaw": -0.12, "plinth": false},
	# Earth Prologue Grove (west)
	"giant_ancient_tree": {"pos": Vector2(-15.5, -108.0), "yaw": 0.4, "plinth": false},
	"CommonTree_1": {"pos": Vector2(-7.5, -104.0), "yaw": 1.1, "plinth": false},
	"PineTree_1": {"pos": Vector2(-21.0, -102.0), "yaw": 0.8, "plinth": false},
	# Aetherreach Fantasy Flora & Wilds (east/center)
	"sylvan_silver_bark_tree": {"pos": Vector2(13.5, -107.0), "yaw": -0.5, "plinth": false},
	"ley_crystal_cluster": {"pos": Vector2(7.0, -101.5), "yaw": 0.3, "plinth": false},
	"boulder_cluster_mossy": {"pos": Vector2(18.5, -102.0), "yaw": 0.9, "plinth": false},
	"rock_outcrop_stack": {"pos": Vector2(0.0, -110.0), "yaw": 0.2, "plinth": false},
	"log_ember_charred": {"pos": Vector2(-1.8, -101.0), "yaw": 0.65, "plinth": false},
}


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
	_post_mat.albedo_color = Color(0.18, 0.16, 0.15)
	_post_mat.metallic = 0.35
	_post_mat.roughness = 0.78

	_orb_mat = StandardMaterial3D.new()
	_orb_mat.albedo_color = Color(1.0, 0.84, 0.54)
	_orb_mat.roughness = 0.45
	_orb_mat.emission_enabled = true
	_orb_mat.emission = Color(1.0, 0.72, 0.32)
	_orb_mat.emission_energy_multiplier = 0.90

	_teal_orb_mat = StandardMaterial3D.new()
	_teal_orb_mat.albedo_color = Color(0.35, 0.92, 0.88)
	_teal_orb_mat.roughness = 0.40
	_teal_orb_mat.emission_enabled = true
	_teal_orb_mat.emission = Color(0.22, 0.86, 0.80)
	_teal_orb_mat.emission_energy_multiplier = 0.95

	_stone_mat = StandardMaterial3D.new()
	_stone_mat.albedo_color = Color(0.22, 0.21, 0.22)
	_stone_mat.roughness = 0.92
	_stone_mat.metallic = 0.0

	_trim_mat = StandardMaterial3D.new()
	_trim_mat.albedo_color = Color(0.30, 0.28, 0.26)
	_trim_mat.roughness = 0.86
	_trim_mat.metallic = 0.04

	_post_mesh = CylinderMesh.new()
	_post_mesh.top_radius = 0.065
	_post_mesh.bottom_radius = 0.105
	_post_mesh.height = 3.2
	_post_mesh.radial_segments = 8

	_orb_mesh = SphereMesh.new()
	_orb_mesh.radius = 0.19
	_orb_mesh.height = 0.38
	_orb_mesh.radial_segments = 10
	_orb_mesh.rings = 6


func _build_all() -> void:
	if _build_root != null:
		_build_root.queue_free()
	_build_root = Node3D.new()
	_build_root.name = "ReworkedAssetGallery"
	add_child(_build_root)
	_placed_count = 0

	# 1. Ancient city stonework: retaining walls, avenue curbs & ramp cheek walls
	_build_city_stonework()

	# 2. District signs & twilight street lanterns
	_spawn_category_sign(Vector2(0.0, -1.5), "GEARHOLLOW TEST DISTRICT (%d Models)" % _total_count, "Walk north through Kappa Gate · Enter buildings through open doors")
	_spawn_category_sign(Vector2(0.0, -21.0), "LOWER WORKING QUARTER", "Common & residential buildings · Full grimdark lived-in wear")
	_spawn_category_sign(Vector2(0.0, -58.5), "UPPER CITADEL TERRACE", "Military & ancient monuments · Maintained dark stone & polished brass")
	_spawn_category_sign(Vector2(0.0, -90.5), "NORTHERN WILDS", "West: Earth Prologue Trees · East: Aetherreach Fantasy Flora")

	# Avenue lanterns (warm amber in working quarter, teal magitech on citadel terrace)
	for lz in [-5.0, -18.0, -34.0, -45.5]:
		_spawn_lantern(Vector2(-5.4, lz), lz == -5.0 or lz == -34.0, false)
		_spawn_lantern(Vector2( 5.4, lz), lz == -5.0 or lz == -34.0, false)
	for lz in [-57.0, -68.0, -83.0]:
		_spawn_lantern(Vector2(-5.8, lz), lz == -68.0, true)
		_spawn_lantern(Vector2( 5.8, lz), lz == -68.0, true)

	# 3. Place every manifest model in its curated district slot (fallback row if any extra model is added)
	var fallback_x := -18.0
	for entry in _models:
		var slug: String = str(entry.get("slug", ""))
		if DISTRICT_LAYOUT.has(slug):
			var cfg: Dictionary = DISTRICT_LAYOUT[slug]
			var p: Vector2 = cfg["pos"]
			_place_model(entry, p.x, p.y, float(cfg.get("yaw", 0.0)), bool(cfg.get("plinth", false)))
		else:
			_place_model(entry, fallback_x, -118.0, 0.0, false)
			fallback_x += 7.0

	AdrenoSanitizer.sanitize_tree(_build_root)
	_built = true


func _build_city_stonework() -> void:
	var stone_body := StaticBody3D.new()
	stone_body.name = "CityStoneworkCollision"
	_build_root.add_child(stone_body)

	# Retaining wall left & right of the central avenue ramp at z = -51.0 (bridges y=0.0 to y=+1.40)
	for side in [-1.0, 1.0]:
		var wx: float = side * 19.0
		var wall_len: float = 19.5
		_add_stone_box(stone_body, Vector3(wx, 0.65, -51.2), Vector3(wall_len, 1.75, 1.35), _stone_mat, true)
		# Weathered coping cap along top of retaining wall
		_add_stone_box(stone_body, Vector3(wx, 1.56, -51.2), Vector3(wall_len + 0.3, 0.16, 1.55), _trim_mat, false)
		# Ramp cheek parapet walls flanking the central avenue rise (x = +-5.6, z = -51.0)
		_add_stone_box(stone_body, Vector3(side * 5.6, 0.85, -51.0), Vector3(0.75, 1.9, 10.4), _stone_mat, true)
		_add_stone_box(stone_body, Vector3(side * 5.6, 1.84, -51.0), Vector3(0.92, 0.16, 10.6), _trim_mat, false)

	# Low weathered stone avenue curb edging along Lower Working Quarter & Citadel Terrace
	for side in [-1.0, 1.0]:
		_add_stone_box(stone_body, Vector3(side * 4.85, 0.04, -29.0), Vector3(0.38, 0.22, 32.0), _trim_mat, false)
		_add_stone_box(stone_body, Vector3(side * 5.15, 1.44, -67.5), Vector3(0.42, 0.22, 21.0), _trim_mat, false)


func _add_stone_box(body: StaticBody3D, pos: Vector3, sz: Vector3, mat: Material, with_col: bool) -> void:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.visibility_range_end = 150.0
	mi.visibility_range_end_margin = 12.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_build_root.add_child(mi)
	if with_col:
		var cs := CollisionShape3D.new()
		var shp := BoxShape3D.new()
		shp.size = sz
		cs.shape = shp
		cs.position = pos
		body.add_child(cs)


func _add_foundation_plinth(pos: Vector3, yaw: float, bounds: AABB) -> void:
	# Dark weathered ashlar foundation pad sized to the building footprint, embedded 0.85 m below grade
	# with a clean 0.04 m flush stone apron so doorways remain smoothly walkable and no corners float.
	var pw: float = bounds.size.x + 1.15
	var pd: float = bounds.size.z + 1.15
	var ph: float = 0.88
	var cx: float = bounds.position.x + bounds.size.x * 0.5
	var cz: float = bounds.position.z + bounds.size.z * 0.5
	var pad := Node3D.new()
	pad.position = pos
	pad.rotation.y = yaw
	_build_root.add_child(pad)

	var bm := BoxMesh.new()
	bm.size = Vector3(pw, ph, pd)
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = _stone_mat
	mi.position = Vector3(cx, -ph * 0.5 + 0.03, cz)
	mi.visibility_range_end = 150.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	pad.add_child(mi)


func _place_model(entry: Dictionary, wx: float, wz: float, yaw: float = 0.0, add_plinth: bool = false) -> void:
	var res_path: String = str(entry.get("res_path", ""))
	var slug: String = str(entry.get("slug", "model"))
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

	var ground_y := _terrain.height_at(wx, wz) if _terrain != null else 0.0
	var sink: float = 0.02 if enterable else 0.03
	node.position = Vector3(wx, ground_y - min_y - sink, wz)
	node.rotation.y = yaw
	_build_root.add_child(node)
	AdrenoSanitizer.sanitize_tree(node)

	if add_plinth:
		_add_foundation_plinth(Vector3(wx, ground_y, wz), yaw, bounds)

	var ext_vis: float = 150.0 if footprint >= 4.0 else 95.0
	_configure_gallery_node(node, ext_vis, enterable)

	# Clean Label3D placard placed in front of the model along its facing direction
	var lbl := Label3D.new()
	lbl.name = "Lbl_%03d" % idx
	var tag := " · WALK IN" if enterable else ""
	lbl.text = "#%02d · %s%s" % [idx, slug.replace("_", " ").capitalize(), tag]
	lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	lbl.font_size = 38
	lbl.outline_size = 10
	lbl.pixel_size = 0.0072
	lbl.modulate = Color(1.0, 0.96, 0.86)
	lbl.outline_modulate = Color(0.05, 0.04, 0.08, 0.95)
	lbl.visibility_range_end = 34.0
	lbl.visibility_range_end_margin = 6.0
	lbl.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	var dist := minf(footprint * 0.45 + 0.9, 5.4)
	var lbl_y := ground_y + clampf(height + 0.70, 2.2, 8.8)
	lbl.position = Vector3(wx, lbl_y, wz) + fwd * dist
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
	lbl.font_size = 50
	lbl.outline_size = 12
	lbl.pixel_size = 0.0105
	lbl.modulate = Color(1.0, 0.88, 0.56)
	lbl.outline_modulate = Color(0.05, 0.04, 0.08, 0.96)
	lbl.visibility_range_end = 70.0
	lbl.visibility_range_end_margin = 10.0
	lbl.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lbl.position = Vector3(pos2.x, wy + 4.1, pos2.y)
	_build_root.add_child(lbl)


func _spawn_lantern(pos2: Vector2, with_light: bool, teal: bool = false) -> void:
	var wy := _terrain.height_at(pos2.x, pos2.y) if _terrain != null else 0.0
	var post := MeshInstance3D.new()
	post.mesh = _post_mesh
	post.material_override = _post_mat
	post.position = Vector3(pos2.x, wy + 1.60, pos2.y)
	post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_root.add_child(post)

	var orb := MeshInstance3D.new()
	orb.mesh = _orb_mesh
	orb.material_override = _teal_orb_mat if teal else _orb_mat
	orb.position = Vector3(pos2.x, wy + 3.32, pos2.y)
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_root.add_child(orb)

	if with_light:
		var l := OmniLight3D.new()
		l.light_color = Color(0.32, 0.92, 0.88) if teal else Color(1.0, 0.78, 0.46)
		l.light_energy = 1.65
		l.omni_range = 19.0
		l.shadow_enabled = false
		l.position = Vector3(pos2.x, wy + 3.45, pos2.y)
		_build_root.add_child(l)
