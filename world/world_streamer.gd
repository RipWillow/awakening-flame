class_name WorldStreamer
extends Node3D
## Milestone H Open-World Biome & Prop Chunk Streamer (Godot 4.8, GL Compatibility).
##
## Streams hero landmarks, medium props, and MultiMesh scatter pools across the
## 1,500 m x 1,500 m open world (10 x 10 chunks of 150 m aligned 1:1 with
## TerrainField outer chunks). Strictly gated on free-roam (TESTBED_SKIP_QUEST
## and no --smoke / --touchtest / --colcheck flags) so all automated tests stay
## untouched. Gracefully skips any slug whose GLB has not yet been copied into
## res://assets/lib/.

signal region_changed(new_region_id: String, old_region_id: String)
signal chunk_loaded(chunk_coord: Vector2i)
signal chunk_unloaded(chunk_coord: Vector2i)
signal brazier_spawned(node: Node3D)

const DEFAULT_LAYOUT_PATH := "res://data/world_layout_1500m.json"
const FALLBACK_LAYOUT_PATH := "res://docs/world_layout_1500m.json"
const ASSET_LIB_ROOT := "res://assets/lib/"
const TREES_R_ROOT := "res://assets/trees_r/"
const BASE_SEED := 0x4D48_3135

@export var layout_path: String = DEFAULT_LAYOUT_PATH
@export var allow_free_roam: bool = true
@export var debug_log_missing_slugs: bool = true

var _player: Node3D = null
var _terrain: TerrainField = null
var _enabled: bool = false
var _layout: Dictionary = {}

# Grid & streaming parameters loaded from streaming_budget
var _chunk_size: float = 150.0
var _grid_w: int = 10
var _grid_d: int = 10
var _origin_x: float = -750.0
var _origin_z: float = -825.0
var _active_radius: int = 2
var _unload_hysteresis: int = 1
var _collision_radius: int = 1
var _max_chunk_builds_per_frame: int = 1
var _max_instances_per_frame: int = 400
var _max_static_bodies: int = 220

# Visibility tiers (metres)
var _vis_hero_end: float = 650.0
var _vis_hero_fade: float = 60.0
var _vis_med_end: float = 220.0
var _vis_med_fade: float = 25.0
var _vis_trees_end: float = 160.0
var _vis_trees_fade: float = 18.0
var _vis_detail_end: float = 70.0
var _vis_detail_fade: float = 10.0

# Summit visibility override
var _lookout_center: Vector2 = TerrainField.LOOKOUT_CENTER
var _lookout_keep_clear_r: float = 68.0
var _summit_hero_end: float = 900.0
var _summit_trees_end: float = 260.0
var _summit_override_active: bool = false

# World protection & water bounds
var _water_y: float = TerrainField.WATER_Y
var _excl_x_min: float = -48.0
var _excl_x_max: float = 48.0
var _excl_z_min: float = -200.0
var _excl_z_max: float = 36.0
var _lakes: Array[Dictionary] = []

# Parsed regions and per-chunk hero lookup
var _regions: Array[Dictionary] = []
var _regions_by_id: Dictionary = {}
var _slug_library: Dictionary = {}
var _chunk_heroes: Dictionary = {} # Vector2i -> Array[Dictionary]

# Live chunk state
# Vector2i -> { "root": Node3D, "collision_root": Node3D, "collision_active": bool,
#               "body_count": int, "hero_nodes": Array[GeometryInstance3D],
#               "tree_mmis": Array[MultiMeshInstance3D], "instance_count": int }
var _loaded_chunks: Dictionary = {}
var _build_queue: Array[Vector2i] = []
var _queued_set: Dictionary = {}
var _last_player_chunk: Vector2i = Vector2i(-999, -999)
var _current_region_id: String = "inner_valley"
var _active_static_bodies: int = 0

# Resource caches (avoids repeated disk lookups & stalls)
var _slug_path_cache: Dictionary = {}      # slug -> String ("" if missing)
var _missing_slugs_logged: Dictionary = {} # slug -> true
var _mesh_parts_cache: Dictionary = {}     # path -> Array[Dictionary] ({mesh, transform})
var _scene_cache: Dictionary = {}          # path -> PackedScene


func _ready() -> void:
	name = "WorldStreamer"
	set_process(false)


## Initialize the streamer with the live Player and TerrainField.
## Safe to call in all modes; automatically no-ops during automated test runs.
func setup(player_node: Node3D, terrain_field: TerrainField, free_roam_flag: bool = true) -> void:
	_player = player_node
	_terrain = terrain_field
	allow_free_roam = free_roam_flag
	if not _is_streaming_allowed():
		_enabled = false
		set_process(false)
		return
	if not _load_layout():
		_enabled = false
		set_process(false)
		return
	_enabled = true
	set_process(true)
	if _player != null:
		_last_player_chunk = Vector2i(-999, -999)
		_update_streaming_window(_player.global_position)


func _is_streaming_allowed() -> bool:
	if not allow_free_roam:
		return false
	var args := OS.get_cmdline_args()
	var user_args := OS.get_cmdline_user_args()
	for flag in ["--smoke", "--touchtest", "--colcheck"]:
		if args.has(flag) or user_args.has(flag):
			return false
	return true


func _load_layout() -> bool:
	var chosen := layout_path
	if not FileAccess.file_exists(chosen):
		if FileAccess.file_exists(FALLBACK_LAYOUT_PATH):
			chosen = FALLBACK_LAYOUT_PATH
		else:
			push_warning("WorldStreamer: layout JSON not found at %s" % layout_path)
			return false
	var txt := FileAccess.get_file_as_string(chosen)
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		push_warning("WorldStreamer: failed to parse JSON at %s" % chosen)
		return false
	_layout = parsed as Dictionary
	_parse_world_config()
	return true


func _parse_world_config() -> void:
	var world_cfg: Dictionary = _layout.get("world", {})
	_water_y = float(world_cfg.get("water_y", TerrainField.WATER_Y))
	_lakes.clear()
	for lk in world_cfg.get("lakes", []):
		if lk is Dictionary:
			_lakes.append(lk)

	var corr: Dictionary = _layout.get("protected_chapter1_corridor", {})
	var excl: Dictionary = corr.get("hard_exclusion_rect", {})
	_excl_x_min = float(excl.get("x_min", -48.0))
	_excl_x_max = float(excl.get("x_max", 48.0))
	_excl_z_min = float(excl.get("z_min", -200.0))
	_excl_z_max = float(excl.get("z_max", 36.0))

	var lookout: Dictionary = _layout.get("lookout_peak", {})
	var lc_arr: Array = lookout.get("center", [110.0, -75.0])
	if lc_arr.size() >= 2:
		_lookout_center = Vector2(float(lc_arr[0]), float(lc_arr[1]))
	_lookout_keep_clear_r = float(lookout.get("keep_clear_radius_m", 68.0))

	var sb: Dictionary = _layout.get("streaming_budget", {})
	_chunk_size = float(sb.get("chunk_size_m", 150.0))
	var dims: Array = sb.get("grid_dims", [10, 10])
	if dims.size() >= 2:
		_grid_w = int(dims[0])
		_grid_d = int(dims[1])
	var orig: Array = sb.get("grid_origin", [-750.0, -825.0])
	if orig.size() >= 2:
		_origin_x = float(orig[0])
		_origin_z = float(orig[1])
	_active_radius = int(sb.get("active_chunk_radius", 2))
	_unload_hysteresis = int(sb.get("unload_hysteresis_chunks", 1))
	_collision_radius = int(sb.get("collision_chunk_radius", 1))

	var per_frame: Dictionary = sb.get("streaming_budget_per_frame", {})
	_max_chunk_builds_per_frame = maxi(1, int(per_frame.get("max_chunk_builds", 1)))
	_max_instances_per_frame = maxi(100, int(per_frame.get("max_instances_added", 400)))

	var fb: Dictionary = sb.get("frame_budgets", {})
	_max_static_bodies = int(fb.get("active_static_physics_bodies_max", 220))

	var vt: Dictionary = sb.get("visibility_tiers_m", {})
	var vh: Dictionary = vt.get("hero", {})
	_vis_hero_end = float(vh.get("range_end", 650.0))
	_vis_hero_fade = float(vh.get("fade_margin", 60.0))
	var vm: Dictionary = vt.get("medium", {})
	_vis_med_end = float(vm.get("range_end", 220.0))
	_vis_med_fade = float(vm.get("fade_margin", 25.0))
	var vtr: Dictionary = vt.get("scatter_trees_rocks", {})
	_vis_trees_end = float(vtr.get("range_end", 160.0))
	_vis_trees_fade = float(vtr.get("fade_margin", 18.0))
	var vfd: Dictionary = vt.get("scatter_foliage_detail", {})
	_vis_detail_end = float(vfd.get("range_end", 70.0))
	_vis_detail_fade = float(vfd.get("fade_margin", 10.0))

	var so: Dictionary = sb.get("summit_override", {})
	_summit_hero_end = float(so.get("hero_range_end", 900.0))
	_summit_trees_end = float(so.get("scatter_trees_rocks_range_end", 260.0))

	_slug_library = _layout.get("slug_library", {})
	_regions.clear()
	_regions_by_id.clear()
	_chunk_heroes.clear()

	for reg_v in _layout.get("regions", []):
		if not (reg_v is Dictionary):
			continue
		var reg: Dictionary = reg_v
		_regions.append(reg)
		var rid: String = str(reg.get("id", ""))
		_regions_by_id[rid] = reg
		for h_v in reg.get("hero_landmarks", []):
			if not (h_v is Dictionary):
				continue
			var h: Dictionary = h_v
			var pos_arr: Array = h.get("position", [])
			if pos_arr.size() < 2:
				continue
			var cc := world_to_chunk(float(pos_arr[0]), float(pos_arr[1]))
			if not _chunk_heroes.has(cc):
				_chunk_heroes[cc] = []
			(_chunk_heroes[cc] as Array).append(h)


func _process(_delta: float) -> void:
	if not _enabled or _player == null or _terrain == null:
		return
	var ppos := _player.global_position
	_update_region(ppos.x, ppos.z)
	_update_summit_override(ppos)

	var cc := world_to_chunk(ppos.x, ppos.z)
	if cc != _last_player_chunk:
		_last_player_chunk = cc
		_update_streaming_window(ppos)

	_drain_build_queue()


## Convert world (x, z) to chunk coordinate in [0..grid_w-1, 0..grid_d-1].
func world_to_chunk(wx: float, wz: float) -> Vector2i:
	var cx := clampi(int(floor((wx - _origin_x) / _chunk_size)), 0, _grid_w - 1)
	var cz := clampi(int(floor((wz - _origin_z) / _chunk_size)), 0, _grid_d - 1)
	return Vector2i(cx, cz)


## Return the region id containing world (wx, wz).
func region_id_at(wx: float, wz: float) -> String:
	for reg in _regions:
		for rect_v in reg.get("bounds_rects", []):
			if rect_v is Dictionary:
				var r: Dictionary = rect_v
				if wx >= float(r.get("x_min", 0.0)) and wx <= float(r.get("x_max", 0.0)) 						and wz >= float(r.get("z_min", 0.0)) and wz <= float(r.get("z_max", 0.0)):
					return str(reg.get("id", "inner_valley"))
	return "inner_valley"


func get_current_region_id() -> String:
	return _current_region_id


func get_stats() -> Dictionary:
	var total_instances := 0
	for st_v in _loaded_chunks.values():
		var st: Dictionary = st_v
		total_instances += int(st.get("instance_count", 0))
	return {
		"enabled": _enabled,
		"current_region": _current_region_id,
		"player_chunk": _last_player_chunk,
		"loaded_chunks": _loaded_chunks.size(),
		"queued_chunks": _build_queue.size(),
		"active_static_bodies": _active_static_bodies,
		"total_scatter_instances": total_instances,
		"missing_slugs": _missing_slugs_logged.size(),
		"summit_override": _summit_override_active,
	}


func _update_region(wx: float, wz: float) -> void:
	var rid := region_id_at(wx, wz)
	if rid != _current_region_id:
		var old := _current_region_id
		_current_region_id = rid
		region_changed.emit(rid, old)


func _update_summit_override(ppos: Vector3) -> void:
	var dist := Vector2(ppos.x, ppos.z).distance_to(_lookout_center)
	var want := (dist <= 40.0 and ppos.y >= 40.0)
	if want == _summit_override_active:
		return
	_summit_override_active = want
	var hero_end := _summit_hero_end if want else _vis_hero_end
	var tree_end := _summit_trees_end if want else _vis_trees_end
	for st_v in _loaded_chunks.values():
		var st: Dictionary = st_v
		for gi in st.get("hero_nodes", []):
			if is_instance_valid(gi):
				var base_end := float(gi.get_meta("base_vis_end", _vis_hero_end))
				(gi as GeometryInstance3D).visibility_range_end = maxf(base_end, hero_end) if want else base_end
		for mmi in st.get("tree_mmis", []):
			if is_instance_valid(mmi):
				var base_t := float(mmi.get_meta("base_vis_end", _vis_trees_end))
				(mmi as MultiMeshInstance3D).visibility_range_end = maxf(base_t, tree_end) if want else base_t


func _update_streaming_window(ppos: Vector3) -> void:
	var center := world_to_chunk(ppos.x, ppos.z)
	var unload_dist := _active_radius + _unload_hysteresis

	# 1. Unload chunks beyond Chebyshev distance > active_radius + hysteresis
	var to_unload: Array[Vector2i] = []
	for cc_v in _loaded_chunks.keys():
		var cc: Vector2i = cc_v
		var cheb := maxi(absi(cc.x - center.x), absi(cc.y - center.y))
		if cheb > unload_dist:
			to_unload.append(cc)
	for cc in to_unload:
		_unload_chunk(cc)

	# 2. Update collision active state (only within collision_chunk_radius <= 1)
	for cc_v in _loaded_chunks.keys():
		var cc: Vector2i = cc_v
		var cheb := maxi(absi(cc.x - center.x), absi(cc.y - center.y))
		_set_chunk_collision_active(cc, cheb <= _collision_radius)

	# 3. Queue missing chunks inside active_radius, nearest first
	var candidates: Array[Vector2i] = []
	for dz in range(-_active_radius, _active_radius + 1):
		for dx in range(-_active_radius, _active_radius + 1):
			var cc := Vector2i(center.x + dx, center.y + dz)
			if cc.x < 0 or cc.x >= _grid_w or cc.y < 0 or cc.y >= _grid_d:
				continue
			if _loaded_chunks.has(cc) or _queued_set.has(cc):
				continue
			candidates.append(cc)
	candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.distance_squared_to(center) < b.distance_squared_to(center)
	)
	for cc in candidates:
		_build_queue.append(cc)
		_queued_set[cc] = true


func _drain_build_queue() -> void:
	var built := 0
	var instances_budget := _max_instances_per_frame
	while built < _max_chunk_builds_per_frame and not _build_queue.is_empty():
		var cc: Vector2i = _build_queue.pop_front()
		_queued_set.erase(cc)
		if _loaded_chunks.has(cc):
			continue
		var cheb := maxi(absi(cc.x - _last_player_chunk.x), absi(cc.y - _last_player_chunk.y))
		if cheb > _active_radius + _unload_hysteresis:
			continue
		var added := _build_chunk(cc, cheb <= _collision_radius)
		built += 1
		instances_budget -= added
		if instances_budget <= 0:
			break


func _build_chunk(cc: Vector2i, enable_collision: bool) -> int:
	var x0 := _origin_x + float(cc.x) * _chunk_size
	var z0 := _origin_z + float(cc.y) * _chunk_size
	var x1 := x0 + _chunk_size
	var z1 := z0 + _chunk_size
	var mid_x := (x0 + x1) * 0.5
	var mid_z := (z0 + z1) * 0.5

	var root := Node3D.new()
	root.name = "Chunk_%d_%d" % [cc.x, cc.y]
	add_child(root)

	var col_root := Node3D.new()
	col_root.name = "Collision"
	root.add_child(col_root)

	var hero_nodes: Array[GeometryInstance3D] = []
	var tree_mmis: Array[MultiMeshInstance3D] = []
	var body_count := 0
	var total_instances := 0

	var rng := RandomNumberGenerator.new()
	rng.seed = int(BASE_SEED ^ (cc.x * 73856093) ^ (cc.y * 19349663))

	# Per-chunk Poisson / minimum-separation registry: each item is {x, z, r, tier}
	# tier in {"hero", "tree", "med", "rock", "foliage"}
	var placed_circles: Array[Dictionary] = []

	# 1. Hero landmarks assigned to this chunk
	var hero_list: Array = _chunk_heroes.get(cc, [])
	for h_v in hero_list:
		var h: Dictionary = h_v
		var res := _spawn_hero_landmark(h, root, col_root, hero_nodes, placed_circles)
		body_count += res

	# 2. Region medium props & scatter pools for the chunk's dominant region
	var rid := region_id_at(mid_x, mid_z)
	var reg: Dictionary = _regions_by_id.get(rid, {})
	if not reg.is_empty():
		var reg_chunks := _estimate_region_chunk_count(reg)
		# Medium props
		for m_v in reg.get("medium_props", []):
			if not (m_v is Dictionary):
				continue
			var m: Dictionary = m_v
			var placed := _spawn_medium_prop_for_chunk(m, x0, z0, x1, z1, reg_chunks, rng, root, col_root, placed_circles)
			body_count += placed[1]
			total_instances += placed[0]
		# Scatter pools: sort trees & rocks before foliage/fungi/debris so trunks claim space first
		var scatter_sorted: Array[Dictionary] = []
		for s_v in reg.get("scatter_pools", []):
			if s_v is Dictionary:
				scatter_sorted.append(s_v)
		scatter_sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return _scatter_priority(a) < _scatter_priority(b)
		)
		for s in scatter_sorted:
			var res_s := _spawn_scatter_pool_for_chunk(s, x0, z0, x1, z1, rng, root, col_root, tree_mmis, placed_circles)
			total_instances += res_s[0]
			body_count += res_s[1]

	var state := {
		"root": root,
		"collision_root": col_root,
		"collision_active": false,
		"body_count": body_count,
		"hero_nodes": hero_nodes,
		"tree_mmis": tree_mmis,
		"instance_count": total_instances,
	}
	AdrenoSanitizer.sanitize_tree(root)  # Adreno 640: clamp emissive GLB materials (heroes, props, scatter MultiMeshes)
	_loaded_chunks[cc] = state
	_set_chunk_collision_active(cc, enable_collision)
	chunk_loaded.emit(cc)
	return total_instances


func _unload_chunk(cc: Vector2i) -> void:
	if not _loaded_chunks.has(cc):
		return
	_set_chunk_collision_active(cc, false)
	var st: Dictionary = _loaded_chunks[cc]
	var root: Node3D = st.get("root", null)
	if is_instance_valid(root):
		root.queue_free()
	_loaded_chunks.erase(cc)
	chunk_unloaded.emit(cc)


func _set_chunk_collision_active(cc: Vector2i, want_active: bool) -> void:
	if not _loaded_chunks.has(cc):
		return
	var st: Dictionary = _loaded_chunks[cc]
	var cur: bool = bool(st.get("collision_active", false))
	var bcount: int = int(st.get("body_count", 0))
	if want_active and (_active_static_bodies + bcount > _max_static_bodies):
		want_active = false
	if cur == want_active:
		return
	var col_root: Node3D = st.get("collision_root", null)
	if is_instance_valid(col_root):
		for child in col_root.get_children():
			if child is StaticBody3D:
				var sb := child as StaticBody3D
				sb.collision_layer = 1 if want_active else 0
				sb.collision_mask = 1 if want_active else 0
	st["collision_active"] = want_active
	_active_static_bodies = maxi(0, _active_static_bodies + (bcount if want_active else -bcount))


# ---------- Spawners ----------
func _spawn_hero_landmark(h: Dictionary, root: Node3D, col_root: Node3D, hero_nodes: Array[GeometryInstance3D], placed_circles: Array[Dictionary]) -> int:
	var slug := str(h.get("slug", ""))
	var wave := str(h.get("wave", ""))
	var path := _resolve_slug_path(slug, wave)
	if path.is_empty():
		return 0
	var pos_arr: Array = h.get("position", [0.0, 0.0])
	var wx := float(pos_arr[0])
	var wz := float(pos_arr[1])
	var allow_water := bool(h.get("allow_water", false))
	if _is_excluded(wx, wz, float(h.get("footprint_radius_m", 4.0)), allow_water):
		return 0
	var wy := _terrain.height_at(wx, wz) if bool(h.get("snap_to_terrain", true)) else 0.0
	wy += float(h.get("y_offset", 0.0))
	var yaw := deg_to_rad(float(h.get("yaw_deg", 0.0)))
	var sc := float(h.get("scale", 1.0))

	var scene := _load_packed_scene(path)
	if scene == null:
		return 0
	var inst := scene.instantiate()
	if not (inst is Node3D):
		inst.queue_free()
		return 0
	var node := inst as Node3D
	node.name = "Hero_%s" % slug
	node.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(wx, wy, wz))
	root.add_child(node)
	var hero_r := maxf(float(h.get("footprint_radius_m", 4.5)) * maxf(sc, 1.0), 6.0)
	placed_circles.append({"x": wx, "z": wz, "r": hero_r, "tier": "hero"})

	var vis_end := float(h.get("visibility_range_end_m", _vis_hero_end))
	_apply_visibility_recursive(node, vis_end, _vis_hero_fade, true, hero_nodes)

	if slug == "monastery_stone_brazier":
		brazier_spawned.emit(node)

	var col_kind := str(h.get("collision", ""))
	if not col_kind.is_empty():
		var body := _make_proxy_body(col_kind, node.transform, float(h.get("footprint_radius_m", 3.0)), 4.0)
		col_root.add_child(body)
		return 1
	return 0


func _spawn_medium_prop_for_chunk(
	m: Dictionary, x0: float, z0: float, x1: float, z1: float,
	reg_chunks: float, rng: RandomNumberGenerator, root: Node3D, col_root: Node3D,
	placed_circles: Array[Dictionary]
) -> Array:
	var slug := str(m.get("slug", ""))
	var wave := str(m.get("wave", ""))
	var path := _resolve_slug_path(slug, wave)
	if path.is_empty():
		return [0, 0]
	var parts := _get_mesh_parts(path)
	if parts.is_empty():
		return [0, 0]

	var target_total := float(m.get("count_target", 6))
	var per_chunk := maxi(1, int(round(target_total / maxf(1.0, reg_chunks))))
	var min_el := float(m.get("min_elevation_m", -1.0))
	var max_el := float(m.get("max_elevation_m", 60.0))
	var max_slope := float(m.get("max_slope_deg", 25.0))
	var min_space := float(m.get("min_spacing_m", 12.0))
	var sc_arr: Array = m.get("scale_range", [1.0, 1.0])
	var sc_lo := float(sc_arr[0]) if sc_arr.size() >= 1 else 1.0
	var sc_hi := float(sc_arr[1]) if sc_arr.size() >= 2 else sc_lo
	var vis_end := float(m.get("visibility_range_end_m", _vis_med_end))
	var col_cfg: Dictionary = m.get("collision", {}) if (m.get("collision") is Dictionary) else {}
	var col_on := bool(col_cfg.get("enabled", false))
	var col_shape := str(col_cfg.get("shape", "static_box"))

	var is_tree_med := _is_large_tree_slug(slug)
	var xforms: Array[Transform3D] = []
	var placed_pts: Array[Vector2] = []
	var attempts := per_chunk * 10
	for _i in attempts:
		if xforms.size() >= per_chunk:
			break
		var wx := rng.randf_range(x0 + 4.0, x1 - 4.0)
		var wz := rng.randf_range(z0 + 4.0, z1 - 4.0)
		if _is_excluded(wx, wz, 3.0, false):
			continue
		var wy := _terrain.height_at(wx, wz)
		if wy < min_el or wy > max_el or wy < _water_y + 0.35:
			continue
		if _slope_deg_at(wx, wz) > max_slope:
			continue
		var sc := rng.randf_range(sc_lo, sc_hi)
		var p2 := Vector2(wx, wz)
		var too_close := false
		for prev in placed_pts:
			if prev.distance_to(p2) < min_space:
				too_close = true
				break
		if too_close:
			continue
		var self_r := clampf(4.5 * sc, 4.5, 10.0) if is_tree_med else clampf(2.8 * sc, 2.5, 5.5)
		var tier := "tree" if is_tree_med else "med"
		if _overlaps_placed(wx, wz, self_r, tier, placed_circles):
			continue
		placed_pts.append(p2)
		placed_circles.append({"x": wx, "z": wz, "r": self_r, "tier": tier})
		var yaw := rng.randf() * TAU
		xforms.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(wx, wy, wz)))

	if xforms.is_empty():
		return [0, 0]

	_build_multimesh_parts(root, "Med_%s" % slug, parts, xforms, vis_end, _vis_med_fade, true, null)

	var bodies := 0
	if col_on:
		for xf in xforms:
			var body := _make_proxy_body(col_shape, xf, 1.1, 2.4)
			col_root.add_child(body)
			bodies += 1
	if slug == "monastery_stone_brazier":
		for xf in xforms:
			var anchor := Node3D.new()
			anchor.transform = xf
			root.add_child(anchor)
			brazier_spawned.emit(anchor)
	return [xforms.size(), bodies]


func _spawn_scatter_pool_for_chunk(
	s: Dictionary, x0: float, z0: float, x1: float, z1: float,
	rng: RandomNumberGenerator, root: Node3D, col_root: Node3D,
	tree_mmis: Array[MultiMeshInstance3D], placed_circles: Array[Dictionary]
) -> Array:
	var slug := str(s.get("slug", ""))
	var wave := str(s.get("wave", ""))
	var path := _resolve_slug_path(slug, wave)
	if path.is_empty():
		return [0, 0]
	var parts := _get_mesh_parts(path)
	if parts.is_empty():
		return [0, 0]

	var kind := str(s.get("kind", "foliage"))
	var is_tree_or_rock := (kind == "trees" or kind == "rocks")
	var density := float(s.get("density_per_100m2", 0.2))
	var max_inst := int(s.get("max_instances_per_chunk", 60))
	var chunk_area_100m2 := (_chunk_size * _chunk_size) / 100.0
	var target := mini(max_inst, int(round(density * chunk_area_100m2)))
	if target <= 0:
		return [0, 0]

	var slope_r: Array = s.get("slope_range_deg", [0.0, 28.0])
	var s_lo := float(slope_r[0]) if slope_r.size() >= 1 else 0.0
	var s_hi := float(slope_r[1]) if slope_r.size() >= 2 else 28.0
	var elev_r: Array = s.get("elevation_range_m", [-0.5, 50.0])
	var e_lo := float(elev_r[0]) if elev_r.size() >= 1 else -0.5
	var e_hi := float(elev_r[1]) if elev_r.size() >= 2 else 50.0
	var sc_r: Array = s.get("scale_range", [0.8, 1.2])
	var sc_lo := float(sc_r[0]) if sc_r.size() >= 1 else 0.8
	var sc_hi := float(sc_r[1]) if sc_r.size() >= 2 else 1.2

	var default_end := _vis_trees_end if is_tree_or_rock else _vis_detail_end
	var default_fade := _vis_trees_fade if is_tree_or_rock else _vis_detail_fade
	var vis_end := float(s.get("visibility_range_end_m", default_end))
	var vis_fade := float(s.get("visibility_range_fade_m", default_fade))
	var cast_shadow := bool(s.get("cast_shadow", is_tree_or_rock))

	var is_tree := (kind == "trees") or _is_large_tree_slug(slug)
	var is_rock := (kind == "rocks")
	var tier := "tree" if is_tree else ("rock" if is_rock else "foliage")
	var xforms: Array[Transform3D] = []
	var attempts := target * (8 if (is_tree or is_rock) else 4)
	for _i in attempts:
		if xforms.size() >= target:
			break
		var wx := rng.randf_range(x0 + 2.0, x1 - 2.0)
		var wz := rng.randf_range(z0 + 2.0, z1 - 2.0)
		var excl_r := 4.0 if is_tree else (2.5 if is_rock else 1.0)
		if _is_excluded(wx, wz, excl_r, e_lo < _water_y):
			continue
		var wy := _terrain.height_at(wx, wz)
		if wy < e_lo or wy > e_hi:
			continue
		var sl := _slope_deg_at(wx, wz)
		if sl < s_lo or sl > s_hi:
			continue
		var sc := rng.randf_range(sc_lo, sc_hi)
		var self_r := 0.8
		if is_tree:
			# Large trees get 8.0-12.0 m clearance (scaled by instance scale) so buttress roots never clip
			self_r = clampf(4.6 * sc, 4.5, 9.5)
		elif is_rock:
			# Boulders get 4.5-6.0 m clearance from trees/landmarks/each other
			self_r = clampf(2.6 * sc, 2.5, 5.2)
		if _overlaps_placed(wx, wz, self_r, tier, placed_circles):
			continue
		if is_tree or is_rock:
			placed_circles.append({"x": wx, "z": wz, "r": self_r, "tier": tier})
		var yaw := rng.randf() * TAU
		xforms.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(wx, wy, wz)))

	if xforms.is_empty():
		return [0, 0]

	_build_multimesh_parts(root, "Scat_%s" % slug, parts, xforms, vis_end, vis_fade, cast_shadow, tree_mmis if is_tree_or_rock else null)

	var bodies := 0
	var col_cfg: Dictionary = s.get("collision", {}) if (s.get("collision") is Dictionary) else {}
	if bool(col_cfg.get("enabled", false)):
		var col_shape := str(col_cfg.get("shape", "static_cylinder"))
		var radius := float(col_cfg.get("radius_m", 0.5))
		for xf in xforms:
			var body := _make_proxy_body(col_shape, xf, radius, 3.0)
			col_root.add_child(body)
			bodies += 1
	return [xforms.size(), bodies]


# ---------- Helpers ----------
func _is_excluded(wx: float, wz: float, radius: float, allow_water: bool) -> bool:
	# Hard exclusion: protected Chapter 1 corridor
	if wx + radius > _excl_x_min and wx - radius < _excl_x_max 			and wz + radius > _excl_z_min and wz - radius < _excl_z_max:
		return true
	# Hard exclusion: Model Showcase Gallery NW meadow (kept clear of wild scatter)
	if wx + radius > -465.0 and wx - radius < -180.0 			and wz + radius > -335.0 and wz - radius < -65.0:
		return true
	# Keep Central Lookout Peak & spiral trail clear
	if Vector2(wx, wz).distance_to(_lookout_center) < (_lookout_keep_clear_r + radius):
		return true
	# Avoid lakes unless water placement is allowed
	if not allow_water:
		for lk in _lakes:
			var c: Array = lk.get("center", [0.0, 0.0])
			var r := float(lk.get("radius_m", 0.0))
			if c.size() >= 2 and Vector2(wx, wz).distance_to(Vector2(float(c[0]), float(c[1]))) < (r + radius):
				return true
	return false


func _slope_deg_at(wx: float, wz: float) -> float:
	if _terrain == null:
		return 0.0
	var n := _terrain.normal_at(wx, wz)
	return rad_to_deg(acos(clampf(n.y, -1.0, 1.0)))


func _estimate_region_chunk_count(reg: Dictionary) -> float:
	var area := 0.0
	for rect_v in reg.get("bounds_rects", []):
		if rect_v is Dictionary:
			var r: Dictionary = rect_v
			area += maxf(0.0, float(r.get("x_max", 0.0)) - float(r.get("x_min", 0.0))) 					* maxf(0.0, float(r.get("z_max", 0.0)) - float(r.get("z_min", 0.0)))
	return maxf(1.0, area / (_chunk_size * _chunk_size))


func _resolve_slug_path(slug: String, wave: String) -> String:
	if _slug_path_cache.has(slug):
		return str(_slug_path_cache[slug])
	var w := wave
	if w.is_empty() and _slug_library.has(slug):
		var info: Dictionary = _slug_library[slug]
		w = str(info.get("wave", ""))
	var candidates: Array[String] = []
	if not w.is_empty():
		candidates.append("%s%s/%s.glb" % [ASSET_LIB_ROOT, w, slug])
		candidates.append("%s%s/%s/%s.glb" % [ASSET_LIB_ROOT, w, slug, slug])
	candidates.append("%s%s.glb" % [ASSET_LIB_ROOT, slug])
	candidates.append("%s%s/%s.glb" % [TREES_R_ROOT, slug, slug])
	for c in candidates:
		if ResourceLoader.exists(c):
			_slug_path_cache[slug] = c
			return c
	_slug_path_cache[slug] = ""
	if debug_log_missing_slugs and not _missing_slugs_logged.has(slug):
		_missing_slugs_logged[slug] = true
		print_verbose("WorldStreamer: skipping unbaked/uncopied slug '%s' (wave=%s)" % [slug, w])
	return ""


func _load_packed_scene(path: String) -> PackedScene:
	if _scene_cache.has(path):
		return _scene_cache[path] as PackedScene
	var res := ResourceLoader.load(path)
	if res is PackedScene:
		_scene_cache[path] = res
		return res as PackedScene
	return null


func _get_mesh_parts(path: String) -> Array:
	if _mesh_parts_cache.has(path):
		return _mesh_parts_cache[path] as Array
	var out: Array = []
	var scene := _load_packed_scene(path)
	if scene != null:
		var root := scene.instantiate()
		_collect_mesh_parts(root, Transform3D.IDENTITY, out)
		root.free()
	_mesh_parts_cache[path] = out
	return out


func _collect_mesh_parts(node: Node, parent_xf: Transform3D, out: Array) -> void:
	var xf := parent_xf
	if node is Node3D:
		xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			out.append({"mesh": mi.mesh, "transform": xf})
	for ch in node.get_children():
		_collect_mesh_parts(ch, xf, out)


func _build_multimesh_parts(
	parent: Node3D, label: String, parts: Array, xforms: Array[Transform3D],
	vis_end: float, vis_fade: float, cast_shadow: bool,
	track_list: Variant
) -> void:
	var idx := 0
	for p_v in parts:
		var p: Dictionary = p_v
		var mesh: Mesh = p["mesh"]
		var local_xf: Transform3D = p["transform"]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = xforms.size()
		for i in xforms.size():
			mm.set_instance_transform(i, xforms[i] * local_xf)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "%s_%d" % [label, idx]
		mmi.multimesh = mm
		mmi.visibility_range_end = _summit_trees_end if (_summit_override_active and track_list != null) else vis_end
		mmi.visibility_range_end_margin = vis_fade
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.set_meta("base_vis_end", vis_end)
		parent.add_child(mmi)
		if track_list is Array:
			(track_list as Array).append(mmi)
		idx += 1


func _apply_visibility_recursive(
	node: Node, vis_end: float, vis_fade: float, cast_shadow: bool,
	collect: Array[GeometryInstance3D]
) -> void:
	if node is GeometryInstance3D:
		var gi := node as GeometryInstance3D
		gi.set_meta("base_vis_end", vis_end)
		gi.visibility_range_end = maxf(vis_end, _summit_hero_end) if _summit_override_active else vis_end
		gi.visibility_range_end_margin = vis_fade
		gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		collect.append(gi)
	for ch in node.get_children():
		_apply_visibility_recursive(ch, vis_end, vis_fade, cast_shadow, collect)


func _make_proxy_body(shape_kind: String, xf: Transform3D, radius: float, height: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.transform = Transform3D(Basis.IDENTITY, xf.origin)
	body.collision_layer = 0
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sc := xf.basis.get_scale().x
	if shape_kind == "static_box":
		var box := BoxShape3D.new()
		var side := maxf(0.8, radius * 1.4 * sc)
		box.size = Vector3(side, maxf(1.5, height * sc), side)
		cs.shape = box
		cs.position = Vector3(0.0, box.size.y * 0.5, 0.0)
	else:
		# Cylinder proxy covers static_cylinder, static_convex, and distant static_trimesh fallback
		var cyl := CylinderShape3D.new()
		cyl.radius = maxf(0.25, radius * sc)
		cyl.height = maxf(1.5, height * sc)
		cs.shape = cyl
		cs.position = Vector3(0.0, cyl.height * 0.5, 0.0)
	body.add_child(cs)
	return body


func _scatter_priority(s: Dictionary) -> int:
	var kind := str(s.get("kind", "foliage"))
	if kind == "trees":
		return 0
	if kind == "rocks":
		return 1
	return 2


func _is_large_tree_slug(slug: String) -> bool:
	var sl := slug.to_lower()
	return sl.contains("tree") or sl.contains("pine") or sl.contains("oak") 		or sl.contains("bark") or sl.contains("weirwood") or sl.contains("jacaranda") 		or sl.contains("sapling") or sl.contains("willow") or sl.contains("yew")


func _overlaps_placed(wx: float, wz: float, self_r: float, tier: String, placed_circles: Array[Dictionary]) -> bool:
	for c in placed_circles:
		var dx := wx - float(c["x"])
		var dz := wz - float(c["z"])
		var other_r := float(c["r"])
		var other_tier := str(c["tier"])
		var min_d := self_r + other_r
		if tier == "tree" and other_tier == "tree":
			min_d = maxf(min_d, 9.5)
		elif (tier == "tree" and (other_tier == "hero" or other_tier == "rock" or other_tier == "med")) 				or (other_tier == "tree" and (tier == "rock" or tier == "med")):
			min_d = maxf(min_d, 8.0)
		elif (tier == "rock" or tier == "med") and (other_tier == "rock" or other_tier == "med" or other_tier == "hero"):
			min_d = maxf(min_d, 4.8)
		elif tier == "foliage":
			if other_tier == "tree" or other_tier == "hero":
				min_d = maxf(other_r, 5.0)
			else:
				min_d = maxf(other_r, 2.2)
		if dx * dx + dz * dz < min_d * min_d:
			return true
	return false
