extends ChapterBase
## Chapter 1: "Echoes in the Ash" (greybox).
## Beats (manuscript Ch 1, sections 1-3):
##   wake in the Ashen Wilds -> stream (relic memory) -> dragon stone circle: four statues, the
##   empty scorched 5th pedestal, "The flame remembers." -> ley lines in the earth (Ley Wyrmling
##   pack, added encounter) -> Class Three ley surge: Aeryn caged; fetch the waterlogged branch and
##   ram it into the main crystal during a lull -> conduit path with Aeryn (Voltstalker Sentinel,
##   added encounter) -> meet Will and Elira -> head for Kappa-9 (loads Chapter 2).
## Layout runs north along -Z, about 46 m wide and 185 m long.

const KENNEY := "res://assets/kenney/nature/"
## Free-roam testbed mode: disables opening quest banner/dialogue/gate on normal launch so gameplay testing starts immediately.
## Automatically bypassed during --smoke so automated quest tests stay 18/18.
const TESTBED_SKIP_QUEST: bool = true
const CIRCLE_CENTER := Vector3(-2, 0, -42)
const AERYN_POS := Vector3(-4, 0, -92)
const CRYSTAL_POS := Vector3(-0.9, 0, -91.2)
const BRANCH_POS := Vector3(7.4, 0, -83.0)
const STREAM := [Vector3(9, 0, 14), Vector3(9, 0, 4), Vector3(10, 0, -20), Vector3(7, 0, -45), Vector3(12, 0, -70), Vector3(9.5, 0, -84), Vector3(14, 0, -100), Vector3(16, 0, -130), Vector3(18, 0, -175)]
const PATH := [Vector3(0, 0, 8), Vector3(-1, 0, -30), Vector3(-2, 0, -42), Vector3(2, 0, -58), Vector3(3, 0, -75), Vector3(0, 0, -96), Vector3(0, 0, -150), Vector3(0, 0, -172)]

var surge_spiking: bool = true
var _surge_t: float = 0.0
var _cage: MeshInstance3D = null
var _cage_body: StaticBody3D = null
var _cage_mat: StandardMaterial3D = null
var _surge_light: OmniLight3D = null
var _arcs: Array[MeshInstance3D] = []
var _crystal_mat: StandardMaterial3D = null
var _branch_prop: Node3D = null
var _branch_interact: Interactable = null
var _crystal_interact: Interactable = null
var _stuck_branch: Node3D = null
var _gate: StaticBody3D = null
var _ember_light: OmniLight3D = null
var _vein_mat: StandardMaterial3D = null
var _cable_mat: StandardMaterial3D = null
var _time: float = 0.0
var _wyrm_active: bool = false
var _sentinel_active: bool = false
var _meeting: bool = false
var _rescuing: bool = false
var _zap_count: int = 0
## Optional jump spots (off the critical path): a stepped ledge with a hidden Ember Shard, logs and boulders to hop.
const LEDGE_ZONE := Vector3(-17, 0, -26)
const JUMP_ZONES := [[Vector3(-17, 0, -26), 7.0], [Vector3(-6.5, 0, -12), 3.5], [Vector3(-6.5, 0, -112), 3.5], [Vector3(6.5, 0, -138), 3.0]]
const SHARD_POS := Vector3(-18, 2.4, -28)
## Standing height of the Ember Shard platform (step3 outcrop top); set by _build_jump_spots.
var shard_top: float = 2.97
var ledge_tops: Array = []


func shard_pos() -> Vector3:
	return Vector3(SHARD_POS.x, shard_top, SHARD_POS.z)
var _shard: Node3D = null
var _shard_light: OmniLight3D = null
var world_streamer: WorldStreamer = null
var model_showcase: ModelShowcase = null


func _init() -> void:
	chapter_id = "ch1"


# =====================================================================
# Level construction
# =====================================================================
const PAINTED_SKY := preload("res://shaders/painted_twilight_sky.gdshader")


func _grounded(p: Vector3, y_off: float = 0.0) -> Vector3:
	return Vector3(p.x, ground_height(p.x, p.z) + y_off, p.z)


func build_level() -> void:
	setup_environment({
		"sky_shader": PAINTED_SKY,
		"top_color": Color(0.05, 0.06, 0.19),
		"mid_color": Color(0.24, 0.21, 0.44),
		"horizon_color": Color(0.50, 0.36, 0.50),
		"glow_color": Color(1.0, 0.56, 0.32),
		"rose_glow": Color(0.95, 0.44, 0.46),
		"cloud_dark": Color(0.14, 0.13, 0.27),
		"cloud_mid": Color(0.30, 0.24, 0.42),
		"cloud_lit": Color(1.0, 0.58, 0.38),
		"cloud_speed": 1.0,
		"sun_dir": Vector3(-0.15, -0.05, -1.0),
		"moon1_dir": Vector3(0.62, 0.55, -0.56),
		"moon2_dir": Vector3(-0.35, 0.3, -0.89),
		"ambient": Color(0.36, 0.42, 0.6),
		"ambient_energy": 1.45,
		"exposure": 1.22,
		"contrast": 1.1,
		"saturation": 1.16,
		"fog_color": Color(0.22, 0.21, 0.34),
		"fog_sun_scatter": 0.15,
		"fog_density": 0.0014,
		"moon_color": Color(0.72, 0.8, 1.0),
		"moon_energy": 1.3,
		"dusk_color": Color(1.0, 0.58, 0.36),
		"dusk_energy": 0.78,
	})
	_build_terrain()
	register_checkpoint("start", _grounded(Vector3(0, 0, 6)), 0.0)
	register_checkpoint("stone_circle", _grounded(CIRCLE_CENTER + Vector3(0, 0, 11)), 0.0)
	register_checkpoint("ley_lines", _grounded(Vector3(3, 0, -62)), 0.0)
	register_checkpoint("surge_site", _grounded(Vector3(1.5, 0, -97)), 0.0)
	register_checkpoint("conduit_path", _grounded(Vector3(0, 0, -133)), 0.0)
	register_checkpoint("meeting", _grounded(Vector3(0, 0, -148)), 0.0)
	_build_jump_spots()
	_build_stream()
	_build_forest_and_props()
	_build_giant_trees()
	_build_central_lookout()
	_build_open_world_landmarks()
	_flush_rock_parts()
	_build_ground_cover()
	_build_ruins()
	_build_wildlife()
	_build_stone_circle()
	_build_wave3_wave4_props()
	_build_ley_veins()
	_build_surge_site()
	_build_conduits()
	_build_critters()
	_build_triggers()
	spawn_companion("aeryn", _grounded(AERYN_POS), -PI * 0.5, false)
	spawn_companion("will", _grounded(Vector3(-1.2, 0, -153)), PI, false)
	spawn_companion("elira", _grounded(Vector3(1.5, 0, -153.6)), PI, false)
	var aeryn: Companion = companions["aeryn"]
	aeryn.visual.scale = Vector3(1.0, 0.7, 1.0)  # kneeling inside the cage
	if _cage_body != null:
		aeryn.add_collision_exception_with(_cage_body)  # don't get pushed out of the cage


func build_level_async() -> void:
	UI.update_loading("Preparing twilight sky & atmosphere...", 0.14)
	await get_tree().process_frame
	setup_environment({
		"sky_shader": PAINTED_SKY,
		"top_color": Color(0.05, 0.06, 0.19),
		"mid_color": Color(0.24, 0.21, 0.44),
		"horizon_color": Color(0.50, 0.36, 0.50),
		"glow_color": Color(1.0, 0.56, 0.32),
		"rose_glow": Color(0.95, 0.44, 0.46),
		"cloud_dark": Color(0.14, 0.13, 0.27),
		"cloud_mid": Color(0.30, 0.24, 0.42),
		"cloud_lit": Color(1.0, 0.58, 0.38),
		"cloud_speed": 1.0,
		"sun_dir": Vector3(-0.15, -0.05, -1.0),
		"moon1_dir": Vector3(0.62, 0.55, -0.56),
		"moon2_dir": Vector3(-0.35, 0.3, -0.89),
		"ambient": Color(0.36, 0.42, 0.6),
		"ambient_energy": 1.45,
		"exposure": 1.22,
		"contrast": 1.1,
		"saturation": 1.16,
		"fog_color": Color(0.22, 0.21, 0.34),
		"fog_sun_scatter": 0.15,
		"fog_density": 0.0014,
		"moon_color": Color(0.72, 0.8, 1.0),
		"moon_energy": 1.3,
		"dusk_color": Color(1.0, 0.58, 0.36),
		"dusk_energy": 0.78,
	})
	UI.update_loading("Sculpting 1.5 km terrain & mountains...", 0.22)
	await get_tree().process_frame
	await _build_terrain_async()
	register_checkpoint("start", _grounded(Vector3(0, 0, 6)), 0.0)
	register_checkpoint("stone_circle", _grounded(CIRCLE_CENTER + Vector3(0, 0, 11)), 0.0)
	register_checkpoint("ley_lines", _grounded(Vector3(3, 0, -62)), 0.0)
	register_checkpoint("surge_site", _grounded(Vector3(1.5, 0, -97)), 0.0)
	register_checkpoint("conduit_path", _grounded(Vector3(0, 0, -133)), 0.0)
	register_checkpoint("meeting", _grounded(Vector3(0, 0, -148)), 0.0)
	if not _is_clean_gallery_mode():
		_build_jump_spots()
		UI.update_loading("Preparing twilight sky & water...", 0.40)
		await get_tree().process_frame
		_build_stream()
		UI.update_loading("Growing ancient trees & foliage...", 0.56)
		await get_tree().process_frame
		_build_forest_and_props()
		_build_giant_trees()
		UI.update_loading("Raising Central Lookout & distant groves...", 0.66)
		await get_tree().process_frame
		_build_central_lookout()
		_build_open_world_landmarks()
		_flush_rock_parts()
		_build_ground_cover()
		UI.update_loading("Placing world props & collisions...", 0.78)
		await get_tree().process_frame
		_build_ruins()
		_build_wildlife()
		_build_stone_circle()
		_build_wave3_wave4_props()
		_build_ley_veins()
		_build_surge_site()
		_build_conduits()
		_build_critters()
		_build_triggers()
		spawn_companion("aeryn", _grounded(AERYN_POS), -PI * 0.5, false)
		spawn_companion("will", _grounded(Vector3(-1.2, 0, -153)), PI, false)
		spawn_companion("elira", _grounded(Vector3(1.5, 0, -153.6)), PI, false)
		var aeryn: Companion = companions["aeryn"]
		aeryn.visual.scale = Vector3(1.0, 0.7, 1.0)
		if _cage_body != null:
			aeryn.add_collision_exception_with(_cage_body)
	else:
		UI.update_loading("Preparing clean asset gallery...", 0.75)
		await get_tree().process_frame
	UI.update_loading("Warming up twilight shaders...", 0.94)
	# Render 3 full-angle frames behind the loading overlay so Adreno 640 compiles all world shaders up front
	if camera_rig != null:
		var orig_yaw := camera_rig.yaw
		for wi in 3:
			camera_rig.yaw = orig_yaw + float(wi) * (TAU / 3.0)
			camera_rig.rotation = Vector3(0.0, camera_rig.yaw, 0.0)
			await get_tree().process_frame
		camera_rig.yaw = orig_yaw
		camera_rig.rotation = Vector3(0.0, orig_yaw, 0.0)
	else:
		await get_tree().process_frame
	UI.update_loading("Awakening the Ashen Wilds...", 0.99)
	await get_tree().process_frame


const TERRAIN_SHADER := preload("res://shaders/terrain_splat.gdshader")
const SPLAT_RECT := Vector4(-30.0, -180.0, 60.0, 200.0)
var terrain_mat: ShaderMaterial = null
var splat_img: Image = null


func _build_terrain() -> void:
	terrain_mat = ShaderMaterial.new()
	terrain_mat.shader = TERRAIN_SHADER
	# forest floor = leaf litter (ScatteredLeaves008); gravel + moss + detail normals are High-only extras
	var files := {"grass": "grass", "forest": "leaves", "path": "path", "rock": "rock", "gravel": "gravel"}
	for layer in files:
		terrain_mat.set_shader_parameter(layer + "_alb", load("res://assets/terrain/%s_alb.jpg" % files[layer]))
		terrain_mat.set_shader_parameter(layer + "_nrm", load("res://assets/terrain/%s_nrm.jpg" % files[layer]))
	terrain_mat.set_shader_parameter("moss_alb", load("res://assets/terrain/moss_alb.jpg"))
	terrain_mat.set_shader_parameter("detail_nrm", load("res://assets/terrain/detail_nrm.jpg"))
	terrain_mat.set_shader_parameter("splat_rect", SPLAT_RECT)
	var is_city := _is_clean_gallery_mode()
	terrain_mat.set_shader_parameter("splat", _bake_city_splat() if is_city else _bake_splat())
	terrain_mat.set_shader_parameter("water_y", TerrainField.WATER_Y)
	# Sculpted 1,500 m x 1,500 m terrain: 1.0 m inner corridor + 2.0 m Central Lookout Peak + 10x10 outer chunks
	terrain_field = TerrainField.new(STREAM, PATH, is_city)
	add_child(terrain_field.build_node(terrain_mat))
	add_child(terrain_field.build_lookout_node(terrain_mat))
	var outer_root := Node3D.new()
	outer_root.name = "OuterTerrainChunks"
	add_child(outer_root)
	for cz in TerrainField.CHUNK_GRID:
		for cx in TerrainField.CHUNK_GRID:
			var ch_node := terrain_field.build_outer_chunk(cx, cz, terrain_mat)
			if ch_node != null:
				outer_root.add_child(ch_node)
	MountainRing.build(self)
	_build_world_boundaries()


func _build_terrain_async() -> void:
	terrain_mat = ShaderMaterial.new()
	terrain_mat.shader = TERRAIN_SHADER
	var files := {"grass": "grass", "forest": "leaves", "path": "path", "rock": "rock", "gravel": "gravel"}
	for layer in files:
		terrain_mat.set_shader_parameter(layer + "_alb", load("res://assets/terrain/%s_alb.jpg" % files[layer]))
		terrain_mat.set_shader_parameter(layer + "_nrm", load("res://assets/terrain/%s_nrm.jpg" % files[layer]))
	terrain_mat.set_shader_parameter("moss_alb", load("res://assets/terrain/moss_alb.jpg"))
	terrain_mat.set_shader_parameter("detail_nrm", load("res://assets/terrain/detail_nrm.jpg"))
	terrain_mat.set_shader_parameter("splat_rect", SPLAT_RECT)
	var is_city := _is_clean_gallery_mode()
	terrain_mat.set_shader_parameter("splat", _bake_city_splat() if is_city else _bake_splat())
	terrain_mat.set_shader_parameter("water_y", TerrainField.WATER_Y)
	terrain_field = TerrainField.new(STREAM, PATH, is_city)
	add_child(terrain_field.build_node(terrain_mat))
	add_child(terrain_field.build_lookout_node(terrain_mat))
	var outer_root := Node3D.new()
	outer_root.name = "OuterTerrainChunks"
	add_child(outer_root)
	var built := 0
	for cz in TerrainField.CHUNK_GRID:
		for cx in TerrainField.CHUNK_GRID:
			var ch_node := terrain_field.build_outer_chunk(cx, cz, terrain_mat)
			if ch_node != null:
				outer_root.add_child(ch_node)
			built += 1
			if built % 25 == 0:
				UI.update_loading("Building open-world chunks (%d/100)..." % built, 0.24 + 0.14 * (float(built) / 100.0))
				await get_tree().process_frame
	MountainRing.build(self)
	_build_world_boundaries()


func _build_world_boundaries() -> void:
	if not (TESTBED_SKIP_QUEST and not OS.get_cmdline_user_args().has("--smoke")):
		# Keep original Chapter 1 corridor walls during --smoke quest run
		add_wall(Vector3(-23.5, 4, -80), Vector3(1, 10, 200))
		add_wall(Vector3(23.5, 4, -80), Vector3(1, 10, 200))
		add_wall(Vector3(0, 4, 15), Vector3(60, 10, 1))
		add_wall(Vector3(0, 4, -176), Vector3(60, 10, 1))
	else:
		# Open-world 1,500 m x 1,500 m perimeter walls at +-740 m
		add_wall(Vector3(-740.0, 40.0, -75.0), Vector3(4.0, 120.0, 1500.0))
		add_wall(Vector3(740.0, 40.0, -75.0), Vector3(4.0, 120.0, 1500.0))
		add_wall(Vector3(0.0, 40.0, -815.0), Vector3(1500.0, 120.0, 4.0))
		add_wall(Vector3(0.0, 40.0, 665.0), Vector3(1500.0, 120.0, 4.0))


## Ancient Gearhollow city test-district splat mask: worn stone avenues, cobble plazas & mossy outskirts.
func _bake_city_splat() -> ImageTexture:
	var w := int(SPLAT_RECT.z * 2.0)
	var h := int(SPLAT_RECT.w * 2.0)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var nz := FastNoiseLite.new()
	nz.seed = 7711
	nz.frequency = 0.09
	var nz2 := FastNoiseLite.new()
	nz2.seed = 313
	nz2.frequency = 0.28
	for y in h:
		for x in w:
			var wx := SPLAT_RECT.x + (x + 0.5) * 0.5
			var wz := SPLAT_RECT.y + (y + 0.5) * 0.5
			var n := nz.get_noise_2d(wx, wz)
			var n2 := nz2.get_noise_2d(wx, wz)
			var r := 0.0  # worn dirt/cobble earth
			var b := 0.0  # weathered stone/gravel pavement
			var g := 0.0  # dark mossy outskirts / forest floor
			# Central Grand Avenue (x in [-4.5..4.5], z in [-86..12])
			if wz <= 14.0 and wz >= -88.0:
				var ave_d := absf(wx) + n * 0.45
				var ave_w := 1.0 - smoothstep(3.6, 5.4, ave_d)
				b = maxf(b, ave_w * 0.82)
				r = maxf(r, ave_w * 0.18)
			# Lower Working Quarter cross-street (z around -30) & plazas
			var low_d := absf(wz + 30.0) + n * 0.5
			if absf(wx) <= 22.0:
				var low_w := 1.0 - smoothstep(3.2, 5.5, low_d)
				r = maxf(r, low_w * 0.65)
				b = maxf(b, low_w * 0.35)
			# Upper Citadel Terrace stone courtyard (z in [-84..-56], |x| <= 24)
			if wz <= -55.0 and wz >= -86.0 and absf(wx) <= 25.0:
				var cit_x := 1.0 - smoothstep(20.0, 25.0, absf(wx) + n * 1.2)
				var cit_z := smoothstep(-86.0, -82.0, wz) * (1.0 - smoothstep(-59.0, -55.0, wz))
				b = maxf(b, cit_x * cit_z * 0.78)
				r = maxf(r, cit_x * cit_z * 0.16)
			# South Gate Plaza (around (0, -4))
			var gate_d := Vector2(wx, wz + 4.0).length() + n * 0.9
			var gate_w := 1.0 - smoothstep(6.5, 10.5, gate_d)
			b = maxf(b, gate_w * 0.72)
			r = maxf(r, gate_w * 0.25)
			# Building courtyard aprons (dirt/stone wear around footprints)
			var pads := [
				Vector3(-14.5, -30.0, 8.5),
				Vector3( 14.5, -30.0, 8.0),
				Vector3(-16.0, -43.0, 6.5),
				Vector3(-16.5, -66.0, 8.5),
				Vector3(  0.0, -78.0, 9.5),
				Vector3( 17.5, -68.0, 8.0),
			]
			for pd in pads:
				var d := Vector2(wx - pd.x, wz - pd.y).length() + n2 * 0.6
				var pw := 1.0 - smoothstep(pd.z * 0.65, pd.z, d)
				b = maxf(b, pw * 0.60)
				r = maxf(r, pw * 0.35)
			# Northern Wilds & perimeter dark forest floor
			g = maxf(g, smoothstep(-86.0, -98.0, wz) * (0.55 + 0.35 * clampf(n + 0.5, 0.0, 1.0)))
			g = maxf(g, smoothstep(20.0, 28.0, absf(wx) + n * 2.0) * 0.75)
			var tot := r + g + b
			if tot > 1.0:
				r /= tot
				g /= tot
				b /= tot
			# Subtle damp ancient-stone puddles on streets & gutters
			var wet := clampf((n * 0.5 + n2 * 0.5) * 2.6 - 0.95, 0.0, 0.55) * (b + r * 0.6)
			img.set_pixel(x, y, Color(r, g, b, wet))
	splat_img = img
	return ImageTexture.create_from_image(img)


## Splat mask at 0.5 m per pixel: R = dirt path, G = forest floor, B = rock / gravel, remainder = grass.
func _bake_splat() -> ImageTexture:
	var w := int(SPLAT_RECT.z * 2.0)
	var h := int(SPLAT_RECT.w * 2.0)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var nz := FastNoiseLite.new()
	nz.seed = 4242
	nz.frequency = 0.08
	var nz2 := FastNoiseLite.new()
	nz2.seed = 99
	nz2.frequency = 0.3
	for y in h:
		for x in w:
			var wx := SPLAT_RECT.x + (x + 0.5) * 0.5
			var wz := SPLAT_RECT.y + (y + 0.5) * 0.5
			var p := Vector3(wx, 0, wz)
			var n := nz.get_noise_2d(wx, wz)
			var n2 := nz2.get_noise_2d(wx, wz)
			var dp := _dist_to_polyline(p, PATH) + n * 0.7 + n2 * 0.25
			var r := 1.0 - smoothstep(0.9, 2.1, dp)
			# worn verge: patchy dirt either side of the path
			r = maxf(r, (1.0 - smoothstep(2.0, 3.6, dp)) * clampf(n2 * 1.5 + 0.2, 0.0, 0.6))
			var ds := _dist_to_polyline(p, STREAM)
			var b := (1.0 - smoothstep(1.4, 2.8, ds + n2 * 0.5)) * 0.85
			var g := smoothstep(11.0, 16.0, absf(wx) + n * 3.0)
			g = maxf(g, clampf(n * 2.2 - 0.6, 0.0, 0.8))
			# landmarks: surge site gravel, stone circle surround, the ledge
			var da := Vector2(wx - AERYN_POS.x, wz - AERYN_POS.z).length()
			b = maxf(b, (1.0 - smoothstep(4.0, 7.5, da + n * 1.5)) * 0.8)
			var dc := Vector2(wx - CIRCLE_CENTER.x, wz - CIRCLE_CENTER.z).length()
			r = maxf(r, (1.0 - smoothstep(10.0, 13.0, dc + n2)) * 0.5)
			var dl := Vector2(wx - LEDGE_ZONE.x, wz - LEDGE_ZONE.z).length()
			b = maxf(b, (1.0 - smoothstep(3.0, 6.0, dl + n)) * 0.9)
			var tot := r + g + b
			if tot > 1.0:
				r /= tot
				g /= tot
				b /= tot
			# wetness: stream banks, plus a few low puddles on the path and the forest floor
			var wet := 1.0 - smoothstep(1.2, 3.4, ds + n2 * 0.6)
			wet = maxf(wet, r * clampf((n * 0.5 + n2 * 0.5) * 3.0 - 1.1, 0.0, 1.0))
			wet = maxf(wet, g * clampf(n2 * 2.5 - 1.6, 0.0, 0.8))
			img.set_pixel(x, y, Color(r, g, b, wet))
	splat_img = img
	return ImageTexture.create_from_image(img)


func _build_jump_spots() -> void:
	var c := LEDGE_ZONE
	# Organic raised rocky outcrop + stacked boulders. Every rock gets a convex collider baked from its own
	# mesh vertices plus a flat standing pad at its measured top, so collision matches the rendered rock.
	# (The old raised mound buried the boulder bases, so the outcrop now sits straight on the ground.)
	var body := new_world_body("LedgeOutcropCollision")
	# Climb chain: boulder (step 1) -> boulder (step 2) -> outcrop stack (step 3, Ember Shard) -> outcrop stack (step 4).
	# Tops: ~0.93, ~1.64, ~2.97, ~3.85 m; every rise is <= 1.33 m, inside Gabriel's 1.38 m jump apex.
	var steps := [
		# rel, local pos, yaw, scale, pad size (x,z) in local units, step name
		["wave2/boulder_cluster_mossy", Vector3(4.6, 0.0, 0.6), 0.25, Vector3(0.95, 0.82, 0.95), Vector2(1.5, 1.1), "step1"],
		["wave2/boulder_cluster_mossy", Vector3(2.6, 0.0, -0.8), 1.45, Vector3(1.15, 1.45, 1.15), Vector2(1.5, 1.1), "step2"],
		["wave2/rock_outcrop_stack", Vector3(-1.0, 0.0, -2.0), 0.35, Vector3(1.38, 1.02, 1.38), Vector2(2.4, 2.0), "step3"],
		["wave2/rock_outcrop_stack", Vector3(-3.4, 0.0, -3.5), 2.10, Vector3(0.95, 1.27, 0.95), Vector2(2.0, 1.7), "step4"],
	]
	var decor := [
		["wave2/boulder_cluster_mossy", Vector3(1.2, 0.0, 1.6), 3.80, Vector3(1.05, 0.95, 1.05)],
		["wave2/boulder_cluster_mossy", Vector3(-4.2, 0.0, 0.8), 5.10, Vector3(1.25, 1.05, 1.25)],
		["wave2/boulder_cluster_mossy", Vector3(-0.2, 0.0, -5.2), 2.60, Vector3(0.90, 0.85, 0.90)],
	]
	var by_model := {}
	var step3_top := 2.97
	for st in steps:
		var rel: String = st[0]
		var lp: Vector3 = st[1]
		var xf := Transform3D(Basis(Vector3.UP, float(st[2])).scaled(st[3]), c + lp + Vector3(0, -0.04, 0))
		if not by_model.has(rel):
			by_model[rel] = []
		by_model[rel].append(xf)
		var cs := add_convex_part(body, LIB + rel + ".glb", -1, xf)
		var ab := placed_aabb(LIB + rel + ".glb", -1, xf)
		var top := ab.end.y
		var pad_sz: Vector2 = st[4]
		var sc3: Vector3 = st[3]
		# pad centred on the highest part of the rock: use the instance origin (mesh is centred there)
		var pad := add_pad(body, Vector3(xf.origin.x, top - 0.12, xf.origin.z), Vector3(pad_sz.x * sc3.x, 0.24, pad_sz.y * sc3.z), float(st[2]))
		if st[5] == "step3":
			step3_top = top
		record_collision("ledge", body, [placed_tight_aabb(LIB + rel + ".glb", -1, xf)], {"name": st[5], "shapes": [cs, pad], "top": top, "xf": xf, "path": LIB + rel + ".glb"})
	for dc in decor:
		var rel2: String = dc[0]
		var xf2 := Transform3D(Basis(Vector3.UP, float(dc[2])).scaled(dc[3]), c + (dc[1] as Vector3) + Vector3(0, -0.04, 0))
		if not by_model.has(rel2):
			by_model[rel2] = []
		by_model[rel2].append(xf2)
		var cs2 := add_convex_part(body, LIB + rel2 + ".glb", -1, xf2)
		record_collision("ledge", body, [placed_tight_aabb(LIB + rel2 + ".glb", -1, xf2)], {"name": "decor", "shapes": [cs2], "xf": xf2, "path": LIB + rel2 + ".glb"})
	for rel3 in by_model:
		_scatter_lib(rel3, by_model[rel3], 48.0, 110.0, true, false)
	ledge_tops = []
	for rec in collision_records:
		if rec["kind"] == "ledge" and str(rec["name"]).begins_with("step"):
			ledge_tops.append([rec["name"], rec["top"]])
	shard_top = step3_top
	_shard = Node3D.new()
	_shard.position = shard_pos() + Vector3(0, 0.6, 0)
	add_child(_shard)
	var sm := MeshInstance3D.new()
	var prism := CylinderMesh.new()
	prism.top_radius = 0.0
	prism.bottom_radius = 0.22
	prism.height = 0.45
	prism.radial_segments = 4
	sm.mesh = prism
	sm.material_override = mat("ember_shard", Color(1.0, 0.5, 0.15), 0.35, Color(1.0, 0.45, 0.1), 1.0)
	_shard.add_child(sm)
	var sm2 := MeshInstance3D.new()
	sm2.mesh = prism
	sm2.material_override = sm.material_override
	sm2.rotation.x = PI
	sm2.position.y = -0.45
	_shard.add_child(sm2)
	var flame_aura := MeshInstance3D.new()
	var fa_mesh := SphereMesh.new()
	fa_mesh.radius = 0.36
	fa_mesh.height = 0.72
	fa_mesh.radial_segments = 16
	fa_mesh.rings = 10
	flame_aura.mesh = fa_mesh
	var fa_mat := ShaderMaterial.new()
	fa_mat.shader = preload("res://shaders/vfx_fire_plasma.gdshader")
	fa_mat.set_shader_parameter("alpha_boost", 0.85)
	fa_mat.set_shader_parameter("displace", 0.09)
	flame_aura.material_override = fa_mat
	flame_aura.position.y = -0.18
	_shard.add_child(flame_aura)
	add_embers(shard_pos() + Vector3(0, 0.6, 0), Vector3(0.5, 0.6, 0.5), Color(1.0, 0.55, 0.15), 18)
	_shard_light = add_omni(shard_pos() + Vector3(0, 0.9, 0), Color(1.0, 0.52, 0.15), 2.2, 8.0)
	var a := Area3D.new()
	a.collision_layer = 0
	a.collision_mask = Actor.LAYER_PARTY
	a.monitorable = false
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.6, 1.8, 1.6)
	cs.shape = bs
	a.add_child(cs)
	a.position = shard_pos() + Vector3(0, 0.9, 0)
	add_child(a)
	a.body_entered.connect(func(b: Node3D) -> void:
		if b is Player and not GameState.has_flag("ember_shard_1"):
			_collect_shard(b as Player))
	# Real Wave 2 logs and mossy boulder clusters beside the path to hop over / onto.
	# Colliders are convex hulls baked from each mesh at its placed transform (axis, yaw and scale match).
	var jbody := new_world_body("JumpSpotCollision")
	for lp in [[Vector3(-6.5, 0, -12), 0.35, "wave2/log_dry_bark"], [Vector3(-6.2, 0, -10.4), -0.2, "wave2/log_ember_charred"], [Vector3(6.5, 0, -138), -0.4, "wave2/log_hollow_split"]]:
		var lpos: Vector3 = lp[0]
		var lxf := Transform3D(Basis(Vector3.UP, float(lp[1])), Vector3(lpos.x, ground_height(lpos.x, lpos.z) - 0.03, lpos.z))
		_scatter_lib(str(lp[2]), [lxf], 48.0, 100.0, true, false)
		var lcs := add_convex_part(jbody, LIB + str(lp[2]) + ".glb", -1, lxf)
		record_collision("log", jbody, [placed_tight_aabb(LIB + str(lp[2]) + ".glb", -1, lxf)], {"shapes": [lcs], "path": LIB + str(lp[2]) + ".glb"})
	for bp in [[Vector3(-6.5, 0, -112), 0.5, 0.85], [Vector3(-7.9, 0, -113.6), 0.2, 1.15]]:
		var bpos: Vector3 = bp[0]
		var bsc := float(bp[2])
		var bxf := Transform3D(Basis(Vector3.UP, float(bp[1])).scaled(Vector3.ONE * bsc), Vector3(bpos.x, ground_height(bpos.x, bpos.z) - 0.05 * bsc, bpos.z))
		_scatter_lib("wave2/boulder_cluster_mossy", [bxf], 48.0, 100.0, true, false)
		var bcs := add_convex_part(jbody, LIB + "wave2/boulder_cluster_mossy.glb", -1, bxf)
		record_collision("rock", jbody, [placed_tight_aabb(LIB + "wave2/boulder_cluster_mossy.glb", -1, bxf)], {"shapes": [bcs], "path": LIB + "wave2/boulder_cluster_mossy.glb"})
	# Terrain relief is now sculpted directly in TerrainField (no legacy cone mounds).


func _collect_shard(p: Player) -> void:
	GameState.set_flag("ember_shard_1")
	_shard.visible = false
	_shard_light.visible = false
	p.heal(p.max_hp)
	p.heat = 0.0
	Combat.spawn_burst(self, shard_pos() + Vector3(0, 0.8, 0), Color(1.0, 0.55, 0.2), 24, 3.0)
	UI.toast("Found an Ember Shard - fully healed. (1 of ? hidden shards)")


func _process_shard(delta: float) -> void:
	if _shard != null and _shard.visible:
		_shard.rotation.y += delta * 1.6
		_shard.position.y = shard_pos().y + 0.6 + sin(_time * 2.0) * 0.1


func _build_stream() -> void:
	WaterKit.build(self, STREAM, terrain_field)


func _dist_to_polyline(p: Vector3, pts: Array) -> float:
	var best := INF
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var ap := Vector2(p.x - a.x, p.z - a.z)
		var t := clampf(ap.dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		best = minf(best, (ap - ab * t).length())
	return best


func _clear_of_jump_zones(p: Vector3) -> bool:
	for k in JUMP_ZONES:
		var c: Vector3 = k[0]
		if Vector2(p.x - c.x, p.z - c.z).length() < float(k[1]):
			return false
	return true


func _clear_of_landmarks(p: Vector3) -> bool:
	if not _clear_of_jump_zones(p):
		return false
	if _dist_to_polyline(p, PATH) < 5.0 or _dist_to_polyline(p, STREAM) < 3.0:
		return false
	for k in [[CIRCLE_CENTER, 13.0], [AERYN_POS, 9.0], [Vector3(0, 0, -150), 8.0], [Vector3(0, 0, 4), 6.0], [Vector3(3, 0, -68), 8.0], [Vector3(0, 0, -126), 9.0]]:
		var c: Vector3 = k[0]
		if Vector2(p.x - c.x, p.z - c.z).length() < float(k[1]):
			return false
	return true


func _build_forest_and_props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	var pts: Array = []
	var z := 13.0
	while z > -174.0:
		for side in [-1.0, 1.0]:
			var p := Vector3(side * rng.randf_range(15.0, 22.0), 0, z + rng.randf_range(-1.2, 1.2))
			if _dist_to_polyline(p, STREAM) > 3.0 and _clear_of_jump_zones(p):
				pts.append(Vector4(p.x, p.z, rng.randf_range(0.8, 1.35), rng.randf() * TAU))
		z -= 3.6
	var tries := 0
	var interior := 0
	while interior < 46 and tries < 600:
		tries += 1
		var p := Vector3(rng.randf_range(-14.0, 14.0), 0, rng.randf_range(10.0, -170.0))
		if _clear_of_landmarks(p):
			pts.append(Vector4(p.x, p.z, rng.randf_range(0.7, 1.2), rng.randf() * TAU))
			interior += 1
	# outer treeline belt (frames both banks past the stream so the horizon reads as deep twilight woods)
	var oz := 18.0
	while oz > -182.0:
		for side in [-1.0, 1.0]:
			var op := Vector3(side * rng.randf_range(23.5, 37.0), 0, oz + rng.randf_range(-2.0, 2.0))
			if _dist_to_polyline(op, STREAM) > 2.6:
				pts.append(Vector4(op.x, op.z, rng.randf_range(0.95, 1.45), rng.randf() * TAU))
		oz -= 4.8
	# Towering ancient giant trees (1.8x-2.3x scale) along the outer woods & Stone Circle for epic fantasy forest scale
	for gp in [Vector3(-22, 0, -4), Vector3(23, 0, -16), Vector3(-25, 0, -38), Vector3(24, 0, -48), Vector3(-24, 0, -76), Vector3(25, 0, -88), Vector3(-22, 0, -118), Vector3(24, 0, -130), Vector3(-24, 0, -158), Vector3(22, 0, -166), Vector3(-17, 0, -56), Vector3(18, 0, -28)]:
		pts.append(Vector4(gp.x, gp.z, rng.randf_range(1.75, 2.25), rng.randf() * TAU))
	add_forest(pts, Color(0.06, 0.13, 0.13))
	# Kenney CC0 rocks with the triplanar CC0 rock + moss material; phosphorescent fungi stay emissive.
	# Solid rocks: real boulder meshes (boulder_01 + the individual mossy rocks split out of the
	# rock_moss_set preview layouts). Each solid rock gets a convex collider baked from its own mesh.
	var rock_body := new_world_body("RockCollision")
	var solid := [["rocks/boulder_01", -1, 0.8, 1.5]]
	for pi in ENV.parts(LIB + "rocks/rock_moss_set_01.glb").size():
		solid.append(["rocks/rock_moss_set_01", pi, 0.55, 0.95])
	for pi in ENV.parts(LIB + "rocks/rock_moss_set_02.glb").size():
		solid.append(["rocks/rock_moss_set_02", pi, 0.8, 1.3])
	var placed := 0
	tries = 0
	while placed < 30 and tries < 400:
		tries += 1
		var p := Vector3(rng.randf_range(-20.0, 20.0), 0, rng.randf_range(10.0, -170.0))
		if not _clear_of_landmarks(p):
			continue
		var r: Array = solid[rng.randi() % solid.size()]
		var s := rng.randf_range(r[2], r[3])
		_place_rock_part(str(r[0]), int(r[1]), p, s, rng.randf() * TAU, rock_body, true)
		placed += 1
	# Small scan pebbles (rock_07, rock_09, stone_01) are ground clutter: kept near native size, never buried,
	# and with no collider, so they can't leave invisible posts.
	var peb_models := ["rocks/rock_07", "rocks/rock_09", "rocks/stone_01"]
	var peb_x: Dictionary = {}
	for i in 48:
		var p := Vector3(rng.randf_range(-20.0, 20.0), 0, rng.randf_range(10.0, -170.0))
		if not _clear_of_jump_zones(p):
			continue
		var pm: String = peb_models[i % 3]
		var ps := rng.randf_range(1.6, 3.2)
		var pab := placed_aabb(LIB + pm + ".glb", -1, Transform3D.IDENTITY)
		var py := ground_height(p.x, p.z) - 0.15 * pab.size.y * ps
		if not peb_x.has(pm):
			peb_x[pm] = []
		peb_x[pm].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * ps), Vector3(p.x, py, p.z)))
	for pm in peb_x:
		_scatter_lib(pm, peb_x[pm], 40.0, 45.0, false, false)
	var fungus_spots := [Vector3(-4, 0, 1), Vector3(4.5, 0, -6), Vector3(-6, 0, -20), Vector3(5, 0, -33), Vector3(-9, 0, -52), Vector3(7, 0, -62), Vector3(-7, 0, -80), Vector3(5, 0, -108), Vector3(-6, 0, -138), Vector3(6, 0, -158)]
	for p in fungus_spots:
		_crystal_cluster(_grounded(p), rng, rng.randf_range(0.5, 0.9))
	for i in 3:
		add_omni(_grounded(fungus_spots[i * 3], 0.6), Color(0.3, 1.0, 0.85), 0.8, 5.0)
	# Quaternius CC0 bushes, mossy rocks, stumps and logs.
	var bushes := {"Bush_1": [], "Bush_2": []}
	var moss_rocks := {"Rock_Moss_1": [], "Rock_Moss_2": [], "Rock_Moss_4": [], "Rock_Moss_6": []}
	for i in 70:
		var p := Vector3(rng.randf_range(-21.0, 21.0), 0, rng.randf_range(11.0, -173.0))
		if not _clear_of_landmarks(p):
			continue
		var s := rng.randf_range(1.2, 2.3)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.2), s)), p)
		if i % 3 == 2:
			moss_rocks[moss_rocks.keys()[i % 4]].append(xf.scaled_local(Vector3.ONE * 1.4))
		else:
			bushes["Bush_1" if i % 2 == 0 else "Bush_2"].append(xf)
	# Poly Haven shrubs and mossy rock sets in place of the low-poly kit pieces
	var shrub_lib := ["foliage/shrub_02", "foliage/shrub_04"]
	var bi := 0
	for k in bushes:
		var lst: Array = []
		for xf in bushes[k]:
			var sx: Transform3D = (xf as Transform3D).scaled_local(Vector3.ONE * 0.75)
			if ground_height(sx.origin.x, sx.origin.z) >= TerrainField.WATER_Y + 0.08:
				lst.append(sx)
		_ground_list(lst, 0.04)
		_scatter_lib(shrub_lib[bi % 2], lst, 40.0, 80.0, true, false, 1.2)
		bi += 1
	var mri := 0
	var set2_parts: int = ENV.parts(LIB + "rocks/rock_moss_set_02.glb").size()
	for k in moss_rocks:
		for xf in moss_rocks[k]:
			var mt: Transform3D = (xf as Transform3D).scaled_local(Vector3.ONE * 0.6)
			var msc := mt.basis.get_scale().x
			_place_rock_part("rocks/rock_moss_set_02", mri % set2_parts, mt.origin, msc, mt.basis.get_euler().y, rock_body, true)
			mri += 1
	var wood := {"Wood": "bark_dim", "Green": "moss", "DarkGreen": "leaf_low"}
	var stumps: Array = [Transform3D(Basis(Vector3.UP, 0.4).scaled(Vector3.ONE * 1.8), Vector3(-5, 0, 4))]
	var logs: Array = [Transform3D(Basis(Vector3.UP, 1.2).scaled(Vector3.ONE * 1.6), Vector3(5.5, 0, 9))]
	for i in 16:
		var p := Vector3(rng.randf_range(-20.0, 20.0), 0, rng.randf_range(0.0, -170.0))
		if not _clear_of_landmarks(p):
			continue
		var yaw := rng.randf() * TAU
		if i % 2 == 0:
			stumps.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * rng.randf_range(1.4, 2.2)), p))
		else:
			logs.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * rng.randf_range(1.3, 1.8)), p))
	var stump_body := new_world_body("StumpLogCollision")
	var st2: Array = []
	for xf in stumps:
		var stx: Transform3D = (xf as Transform3D).scaled_local(Vector3.ONE * 0.6)
		var so := stx.origin
		stx.origin = Vector3(so.x, ground_height(so.x, so.z) - 0.03, so.z)
		st2.append(stx)
		var scs := add_convex_part(stump_body, LIB + "props/tree_stump_01.glb", -1, stx)
		record_collision("stump", stump_body, [placed_tight_aabb(LIB + "props/tree_stump_01.glb", -1, stx)], {"shapes": [scs], "path": LIB + "props/tree_stump_01.glb"})
	_scatter_lib("props/tree_stump_01", st2, 48.0, 90.0, true, false)
	var log_buckets := [[], [], [], []]
	var log_models := ["wave2/log_dry_bark", "wave2/log_hollow_split", "wave2/log_ember_charred", "wave2/log_light_moss"]
	for li in logs.size():
		var lt: Transform3D = logs[li]
		var lo := lt.origin
		var lxf := Transform3D(lt.basis.scaled(Vector3.ONE * 0.65), Vector3(lo.x, ground_height(lo.x, lo.z) - 0.03, lo.z))
		log_buckets[li % 4].append(lxf)
		var lpath: String = LIB + log_models[li % 4] + ".glb"
		var lcs := add_convex_part(stump_body, lpath, -1, lxf)
		record_collision("log", stump_body, [placed_tight_aabb(lpath, -1, lxf)], {"shapes": [lcs], "path": lpath})
	for bi2 in 4:
		_scatter_lib(log_models[bi2], log_buckets[bi2], 48.0, 100.0, true, false)


## Hero giant ancient trees on the flanking valley ridges with trunk + root-buttress cylinder colliders.
func _build_giant_trees() -> void:
	var path := LIB + "wave2/giant_ancient_tree.glb"
	if not ResourceLoader.exists(path):
		return
	var specs := [
		[Vector2(-21.5, -18.0), 1.05, 0.4],
		[Vector2(21.5, -44.0), 1.00, 1.9],
		[Vector2(-22.0, -78.0), 1.10, 3.5],
		[Vector2(21.5, -124.0), 0.95, 5.1],
		[Vector2(-20.5, -162.0), 1.05, 2.6],
	]
	var xforms: Array = []
	var gbody := new_world_body("GiantTreeCollision")
	for sp in specs:
		var pos2: Vector2 = sp[0]
		var s: float = sp[1]
		var yaw: float = sp[2]
		var gy := ground_height(pos2.x, pos2.y) - 0.45 * s
		xforms.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), Vector3(pos2.x, gy, pos2.y)))
		var shapes: Array = []
		var trunk := CollisionShape3D.new()
		var tcyl := CylinderShape3D.new()
		tcyl.radius = 1.65 * s
		tcyl.height = 5.0
		trunk.shape = tcyl
		trunk.position = Vector3(pos2.x, gy + 2.5, pos2.y)
		gbody.add_child(trunk)
		shapes.append(trunk)
		for ri in 4:
			var a := yaw + float(ri) * (TAU * 0.25) + 0.35
			var root_cs := CollisionShape3D.new()
			var rcyl := CylinderShape3D.new()
			rcyl.radius = 0.85 * s
			rcyl.height = 1.3 * s
			root_cs.shape = rcyl
			root_cs.position = Vector3(pos2.x + cos(a) * 2.75 * s, gy + 0.55 * s, pos2.y + sin(a) * 2.75 * s)
			gbody.add_child(root_cs)
			shapes.append(root_cs)
		record_collision("giant_tree", gbody, [], {"shapes": shapes, "k": s})
	ENV.scatter(self, path, xforms, {}, 96.0, 0.0, true, "")


## Place one rock (a whole model, or part `part` of a multi-rock set) centred on p, grounded on the
## terrain/mound surface, optionally with a convex collider baked from that rock's own vertices.
func _place_rock_part(rel: String, part: int, p: Vector3, s: float, yaw: float, body: StaticBody3D, collide: bool) -> void:
	var path := LIB + rel + ".glb"
	var parts := mesh_parts_pts(path)
	if parts.is_empty():
		return
	var ab: AABB = parts[part]["aabb"] if part >= 0 else placed_aabb(path, -1, Transform3D.IDENTITY)
	var ctr := ab.get_center()
	var basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s)
	# centre the rock's footprint on p and sit its base slightly into the ground
	var gy := ground_height(p.x, p.z)
	var origin := Vector3(p.x, gy - 0.06 * ab.size.y * s, p.z) - basis * Vector3(ctr.x, ab.position.y, ctr.z)
	var xf := Transform3D(basis, origin)
	var bucket: Array = _part_bucket(rel, part)
	bucket.append(xf)
	if collide and body != null:
		var cs := add_convex_part(body, path, part, xf)
		record_collision("rock", body, [placed_tight_aabb(path, part, xf)], {"shapes": [cs], "path": path})


var _part_buckets: Dictionary = {}


func _part_bucket(rel: String, part: int) -> Array:
	var key := rel + "#" + str(part)
	if not _part_buckets.has(key):
		_part_buckets[key] = []
	return _part_buckets[key]


## Flush the per-part rock buckets into MultiMeshes (one per model part).
func _flush_rock_parts() -> void:
	for key in _part_buckets:
		var bits: PackedStringArray = str(key).split("#")
		var rel := bits[0]
		var part := int(bits[1])
		var list: Array = _part_buckets[key]
		if list.is_empty():
			continue
		var path := LIB + rel + ".glb"
		var parts := ENV.parts(path)
		if part < 0 or parts.size() == 1:
			ENV.scatter(self, path, list, {}, 40.0, 90.0, true, "")
			continue
		var pd: Dictionary = parts[part]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = pd["mesh"]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, (list[i] as Transform3D) * (pd["xf"] as Transform3D))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		var wl: Array = []
		for i in list.size():
			wl.append((list[i] as Transform3D) * (pd["xf"] as Transform3D))
		mmi.set_meta("xforms", wl)
		mmi.name = "RockPart_" + rel.get_file() + "_" + str(part)
		add_child(mmi)


## Lift scattered clutter so it sits on the mound surface instead of sinking into it.
func _ground_list(list: Array, sink: float) -> void:
	for i in list.size():
		var t: Transform3D = list[i]
		var g := ground_height(t.origin.x, t.origin.z)
		t.origin.y += g - sink
		list[i] = t


## Solid colliders for a dragon statue above its plinth: body + legs, chest/neck, head, tail.
func _dragon_collision(base: Vector3, yaw: float) -> void:
	var sb := new_world_body("DragonStatueCollision")
	sb.position = base
	sb.rotation.y = yaw
	var shapes := []
	var boxes := [
		[Vector3(1.7, 1.45, 2.7), Vector3(0, 0.72, 0.3)],     # body, front legs, haunches
		[Vector3(1.1, 1.1, 1.0), Vector3(0, 1.3, -0.65)],     # chest
		[Vector3(0.7, 1.9, 0.75), Vector3(0, 2.1, -1.0)],     # neck
		[Vector3(0.66, 0.7, 1.75), Vector3(0, 2.82, -1.75)],  # head + snout
		[Vector3(0.6, 0.7, 2.3), Vector3(0, 0.45, 2.1)],      # tail
	]
	for b in boxes:
		var sh := BoxShape3D.new()
		sh.size = b[0]
		var cs := CollisionShape3D.new()
		cs.shape = sh
		cs.position = b[1]
		sb.add_child(cs)
		shapes.append(cs)
	record_collision("statue", sb, [], {"shapes": shapes})


func _splat_at(p: Vector3) -> Color:
	if splat_img == null:
		return Color(0, 0, 0, 0)
	var x := clampi(int((p.x - SPLAT_RECT.x) * 2.0), 0, splat_img.get_width() - 1)
	var y := clampi(int((p.z - SPLAT_RECT.y) * 2.0), 0, splat_img.get_height() - 1)
	return splat_img.get_pixel(x, y)


const LIB := "res://assets/lib/"


## Ground cover and micro-life (WORLD_LOOK s2, s9): procedural grass blades, Poly Haven ferns, periwinkle flowers
## (the "sweet" scent), nettles, pebbles + twigs, then fireflies, ley motes, spores, beetles, moths and moon shafts.
## Grass, pebbles, twigs and all the micro-life are High-only (group "hq_detail").
func _build_ground_cover() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var grass: Array = []
	var ferns: Array = []
	var flowers: Array = []
	var nettles: Array = []
	var pebbles: Array = []
	var twigs: Array = []
	for i in 30000:
		var p := Vector3(rng.randf_range(-22.0, 22.0), 0, rng.randf_range(12.0, -176.0))
		var c := _splat_at(p)
		if not _clear_of_jump_zones(p):
			continue
		var in_circle := Vector2(p.x - CIRCLE_CENTER.x, p.z - CIRCLE_CENTER.z).length() < 10.8
		var yaw := rng.randf() * TAU
		# pebbles on path verges, banks and the surge-site gravel
		if (c.r > 0.15 and c.r < 0.8) or c.b > 0.3:
			if rng.randf() < 0.22:
				var ps := rng.randf_range(0.04, 0.16)
				pebbles.append(Transform3D(Basis(Vector3(rng.randf(), rng.randf(), rng.randf()).normalized(), rng.randf() * TAU).scaled(Vector3(ps, ps * rng.randf_range(0.5, 0.9), ps)), p + Vector3(0, -ps * 0.25, 0)))
		if c.r > 0.3 or c.b > 0.45 or c.a > 0.75 or in_circle or ground_height(p.x, p.z) < TerrainField.WATER_Y + 0.06:
			continue
		if c.g > 0.5:
			var r := rng.randf()
			if r < 0.05:
				ferns.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * rng.randf_range(0.8, 1.4)), p))
			elif r < 0.09:
				twigs.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * rng.randf_range(0.6, 1.1)), p))
			elif r < 0.3:
				grass.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * rng.randf_range(0.6, 1.0)), p))
			continue
		var r2 := rng.randf()
		if r2 < 0.012:
			flowers.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * rng.randf_range(0.7, 1.2)), p))
		elif r2 < 0.02:
			nettles.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * rng.randf_range(0.7, 1.2)), p))
		elif r2 < 0.85:
			var gs := rng.randf_range(0.75, 1.35)
			grass.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(gs, gs * rng.randf_range(0.8, 1.25), gs)), p))
	_ground_list(grass, 0.0)
	_ground_list(pebbles, 0.0)
	for lst0 in [ferns, flowers, nettles, twigs]:
		_ground_list(lst0, 0.02)
	GrassKit.place(self, grass)
	_scatter_lib("foliage/fern_02", ferns, 30.0, 45.0, false, false, 0.7)
	_scatter_lib("foliage/periwinkle_plant", flowers, 24.0, 35.0, false, true, 0.55)
	_scatter_lib("foliage/nettle_plant", nettles, 24.0, 35.0, false, true, 0.55)
	_scatter_lib("props/dry_branches_medium_01", twigs, 24.0, 30.0, false, true)
	_scatter_pebbles(pebbles)
	# Book 1 & concept-art foliage & ground clutter: stream reeds, dark-thorn brambles, glowing ley mushrooms, twilight wildflowers, ley crystals
	var reeds: Array = []
	var brambles: Array = []
	var wildf: Array = []
	var glow_flora: Array = []
	var crystals: Array = []
	for j in 320:
		var p3 := Vector3(rng.randf_range(-21.0, 21.0), 0, rng.randf_range(12.0, -174.0))
		if not _clear_of_jump_zones(p3):
			continue
		var y3 := rng.randf() * TAU
		var gh3 := ground_height(p3.x, p3.z)
		var ds3 := _dist_to_polyline(p3, STREAM)
		var dp3 := Vector2(p3.x, p3.z).distance_to(TerrainField.POND_CENTER)
		if ((ds3 > 1.6 and ds3 < 4.5) or (dp3 > TerrainField.POND_R - 0.6 and dp3 < TerrainField.POND_R + 2.8)) and gh3 > TerrainField.WATER_Y - 0.14 and gh3 < TerrainField.WATER_Y + 0.65:
			reeds.append(Transform3D(Basis(Vector3.UP, y3).scaled(Vector3.ONE * rng.randf_range(0.8, 1.35)), p3))
			continue
		if gh3 < TerrainField.WATER_Y + 0.10 or _dist_to_polyline(p3, PATH) < 3.6 or Vector2(p3.x - CIRCLE_CENTER.x, p3.z - CIRCLE_CENTER.z).length() < 11.5:
			continue
		var pick := rng.randf()
		if pick < 0.24:
			brambles.append(Transform3D(Basis(Vector3.UP, y3).scaled(Vector3.ONE * rng.randf_range(0.65, 1.15)), p3))
		elif pick < 0.56:
			wildf.append(Transform3D(Basis(Vector3.UP, y3).scaled(Vector3.ONE * rng.randf_range(0.8, 1.3)), p3))
		elif pick < 0.84:
			glow_flora.append(Transform3D(Basis(Vector3.UP, y3).scaled(Vector3.ONE * rng.randf_range(0.65, 1.2)), p3))
		else:
			crystals.append(Transform3D(Basis(Vector3.UP, y3).scaled(Vector3.ONE * rng.randf_range(0.45, 0.85)), p3))
	for lst in [reeds, brambles, wildf, glow_flora]:
		_ground_list(lst, 0.02)
	_scatter_lib("wave2/sylvan_reed_clump", reeds, 32.0, 55.0, false, false, 1.3)
	_scatter_lib("wave2/ashen_bramble_patch", brambles, 36.0, 60.0, false, false, 0.95)
	_scatter_lib("wave2/twilight_wildflower_tuft", wildf, 28.0, 42.0, false, true, 0.5)
	_scatter_lib("wave2/glowing_ley_flora", glow_flora, 32.0, 55.0, false, false)
	for ci in crystals.size():
		var ct: Transform3D = crystals[ci]
		ct.origin.y = ground_height(ct.origin.x, ct.origin.z) - 0.03
		crystals[ci] = ct
	_scatter_lib("wave2/ley_crystal_cluster", crystals, 40.0, 70.0, true, false)
	var cbody := new_world_body("LeyCrystalCollision")
	var cpath := LIB + "wave2/ley_crystal_cluster.glb"
	for cx in crystals:
		var cxf: Transform3D = cx
		var co := cxf.origin
		cxf.origin = Vector3(co.x, ground_height(co.x, co.z) - 0.03, co.z)
		var ccs := add_convex_part(cbody, cpath, -1, cxf)
		record_collision("crystal", cbody, [placed_tight_aabb(cpath, -1, cxf)], {"shapes": [ccs], "path": cpath})
	_build_micro_life(rng)


func _scatter_lib(rel: String, xforms: Array, chunk: float, vis_end: float, shadows: bool, hq: bool, bend_height: float = 0.0) -> void:
	var path := LIB + rel + ".glb"
	if xforms.is_empty() or not ResourceLoader.exists(path):
		return
	ENV.scatter(self, path, xforms, {}, chunk, vis_end, shadows, "hq_detail" if hq else "", bend_height)


## Pebbles: three procedural low-poly stones with the triplanar rock + moss material.
func _scatter_pebbles(xforms: Array) -> void:
	if xforms.is_empty():
		return
	var meshes: Array = []
	for v in 3:
		var sph := SphereMesh.new()
		sph.radius = 0.5
		sph.height = 1.0
		sph.radial_segments = 7
		sph.rings = 4
		var arr := sph.get_mesh_arrays()
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nz := FastNoiseLite.new()
		nz.seed = 70 + v
		nz.frequency = 1.6
		for i in verts.size():
			var q := verts[i]
			verts[i] = q * (1.0 + nz.get_noise_3dv(q * 2.0) * 0.35)
		arr[Mesh.ARRAY_VERTEX] = verts
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var st := SurfaceTool.new()
		st.create_from(am, 0)
		st.generate_normals()
		var m := st.commit()
		m.surface_set_material(0, ENV.m("rock"))
		meshes.append(m)
	var buckets := {}
	for i in xforms.size():
		var t: Transform3D = xforms[i]
		var key := Vector3i(int(floor(t.origin.x / 16.0)), i % 3, int(floor(t.origin.z / 16.0)))
		if not buckets.has(key):
			buckets[key] = []
		buckets[key].append(t)
	for key in buckets:
		var list: Array = buckets[key]
		var center := Vector3((key.x + 0.5) * 16.0, 0, (key.z + 0.5) * 16.0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[key.y]
		mm.instance_count = list.size()
		for j in list.size():
			mm.set_instance_transform(j, (list[j] as Transform3D).translated(-center))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.set_meta("xforms", list.duplicate())
		mmi.position = center
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 28.0
		mmi.add_to_group("hq_detail")
		add_child(mmi)


func _build_micro_life(rng: RandomNumberGenerator) -> void:
	var ff: Array = []
	var spores: Array = []
	var beetles: Array = []
	var moths: Array = []
	for i in 900:
		var p := Vector3(rng.randf_range(-21.0, 21.0), 0, rng.randf_range(12.0, -175.0))
		var c := _splat_at(p)
		if i < 380:
			ff.append(p + Vector3(0, rng.randf_range(0.4, 2.2), 0))
		elif i < 700:
			if c.g > 0.3 or absf(p.x) > 12.0:
				spores.append(p + Vector3(0, rng.randf_range(0.5, 5.0), 0))
		elif i < 840:
			if c.r < 0.5:
				beetles.append(p + Vector3(0, 0.01, 0))
		else:
			moths.append(p + Vector3(0, 0.3, 0))
	# fireflies: green-gold blinkers, a few amber
	AmbientFX.motes(self, ff, {"mode": 0, "color_a": Color(0.6, 1.0, 0.45), "color_b": Color(1.0, 0.7, 0.3), "energy": 4.0, "size": 0.07, "range_y": 1.2, "drift": 1.0, "fade": 38.0}, 11)
	# spores and dust drifting under the canopy
	AmbientFX.motes(self, spores, {"mode": 2, "color_a": Color(0.7, 0.75, 0.85), "color_b": Color(0.5, 0.9, 1.0), "energy": 0.9, "size": 0.025, "range_y": 2.0, "drift": 1.5, "fade": 26.0}, 12)
	# ley motes rising from the glowing ground lines and conduits
	var motes: Array = []
	for i in 160:
		var t := float(i) / 160.0
		var a: Vector3 = PATH[mini(int(t * (PATH.size() - 1)), PATH.size() - 2)]
		var b: Vector3 = PATH[mini(int(t * (PATH.size() - 1)) + 1, PATH.size() - 1)]
		var f := fmod(t * (PATH.size() - 1), 1.0)
		motes.append(a.lerp(b, f) + Vector3(rng.randf_range(-9.0, 9.0), 0.1, rng.randf_range(-2.0, 2.0)))
	AmbientFX.motes(self, motes, {"mode": 1, "color_a": Color(0.3, 0.95, 1.0), "color_b": Color(0.5, 0.7, 1.0), "energy": 2.5, "size": 0.035, "range_y": 3.0, "drift": 1.0, "fade": 34.0}, 13)
	AmbientFX.critters(self, beetles, 0, 21)
	AmbientFX.critters(self, moths, 1, 22)
	# moonlight shafts at the forest edges, along the key light
	var md := Vector3(0.62, 0.55, -0.56)
	for i in 10:
		var side := -1.0 if i % 2 == 0 else 1.0
		var g := Vector3(side * rng.randf_range(9.0, 14.0), 0, 6.0 - i * 17.0 + rng.randf_range(-3.0, 3.0))
		AmbientFX.shaft(self, g, -md, rng.randf_range(12.0, 18.0), rng.randf_range(1.6, 3.0), Color(0.55, 0.66, 1.0), 0.09)


const WILD := preload("res://world/wildlife.gd")
const BIRDS := preload("res://world/birds.gd")
const CREATURES := "res://assets/creatures_q/"


## Glowing elk (stag with capacitor antlers), deer, foxes and bird flocks.
func _build_wildlife() -> void:
	var antler := StandardMaterial3D.new()
	antler.albedo_color = Color(0.55, 0.95, 0.9)
	antler.emission_enabled = true
	antler.emission = Color(0.25, 1.0, 0.9)
	antler.emission_energy_multiplier = 1.0
	var sheen := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode blend_mix, unshaded, cull_back;\nuniform vec3 col : source_color = vec3(0.2, 0.8, 0.75);\nvoid fragment() { float f = pow(max(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 0.0001), 3.0); ALBEDO = clamp(col, vec3(0.0), vec3(1.0)); ALPHA = clamp(f * (0.7 + 0.3 * sin(TIME * 2.0)), 0.0, 1.0); }"
	sheen.shader = sh
	var herds := [Vector3(14, 0, -30), Vector3(-14, 0, -74), Vector3(13, 0, -128), Vector3(-13, 0, -150)]
	var n := 0
	for i in herds.size():
		var c: Vector3 = herds[i]
		var members := [["Stag", 2.6], ["Deer", 1.9], ["Deer", 1.7]] if i % 2 == 0 else [["Deer", 1.9], ["Stag", 2.4]]
		for m in members:
			var off := Vector3(randf_range(-3.0, 3.0), 0, randf_range(-3.0, 3.0))
			var w: Node3D = WILD.make(CREATURES + str(m[0]) + ".glb", _grounded(c + off), float(m[1]), 100 + n)
			n += 1
			w.set("is_clear", _clear_of_landmarks)
			add_child(w)
			for mi in w.find_children("*", "MeshInstance3D", true, false):
				var mesh_i := mi as MeshInstance3D
				if String(mesh_i.name).contains("Horns"):
					mesh_i.material_override = antler
				else:
					mesh_i.material_overlay = sheen
	for c in [Vector3(-10, 0, -46), Vector3(10, 0, -112), Vector3(-9, 0, -8)]:
		var f: Node3D = WILD.make(CREATURES + "Fox.glb", _grounded(c), 0.8, 300 + n)
		n += 1
		f.set("is_clear", _clear_of_landmarks)
		f.set("walk_speed", 1.6)
		f.set("run_speed", 7.5)
		add_child(f)
	for c in [Vector3(0, 0, -20), Vector3(-4, 0, -95), Vector3(6, 0, -150)]:
		var b: MultiMeshInstance3D = BIRDS.new()
		b.set("center", c)
		b.set("height", randf_range(14.0, 20.0))
		add_child(b)
	# v0.9.2: Rift Stalker placed as ambient wildlife off the path (no collision, no combat).
	var rs: Node3D = WILD.make("res://assets/creatures/rift_stalker/rift_stalker.glb", _grounded(Vector3(17.0, 0, -90.0)), 1.8, 777)
	rs.name = "RiftStalker_Ambient"
	rs.set("is_clear", _clear_of_landmarks)
	rs.set("radius", 5.0)
	var rs_anims: Dictionary = rs.get("anims")
	if rs_anims.has("Prowl"):
		rs_anims["Walk"] = rs_anims["Prowl"]
		rs_anims["Gallop"] = rs_anims["Prowl"]
		var rs_ap := rs.get("ap") as AnimationPlayer
		if rs_ap != null:
			rs_ap.get_animation(rs_anims["Prowl"]).loop_mode = Animation.LOOP_LINEAR
			if rs_anims.has("Idle"):
				rs_ap.get_animation(rs_anims["Idle"]).loop_mode = Animation.LOOP_LINEAR
	add_child(rs)


## v0.9.2: Rift Stalker as ambient wildlife in the Northern Wilds of the free-roam test district.
func _spawn_ambient_rift_stalker() -> void:
	if find_child("RiftStalker_Ambient", true, false) != null:
		return
	var spot := Vector3(15.0, 0.0, -99.0)
	spot.y = terrain_field.height_at(spot.x, spot.z) if terrain_field != null else 0.0
	var rs: Node3D = WILD.make("res://assets/creatures/rift_stalker/rift_stalker.glb", spot, 1.8, 777)
	rs.name = "RiftStalker_Ambient"
	rs.set("radius", 4.0)
	var rs_anims: Dictionary = rs.get("anims")
	if rs_anims.has("Prowl"):
		rs_anims["Walk"] = rs_anims["Prowl"]
		rs_anims["Gallop"] = rs_anims["Prowl"]
		var rs_ap := rs.get("ap") as AnimationPlayer
		if rs_ap != null:
			rs_ap.get_animation(rs_anims["Prowl"]).loop_mode = Animation.LOOP_LINEAR
			if rs_anims.has("Idle"):
				rs_ap.get_animation(rs_anims["Idle"]).loop_mode = Animation.LOOP_LINEAR
	add_child(rs)


## Ruins of the old wardens: broken pillars, a standing arch, tumbled blocks.
func _build_ruins() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var rock_m := ENV.m("rock")
	var spots := [Vector3(-12, 0, -14), Vector3(12, 0, -50), Vector3(-13, 0, -104), Vector3(12, 0, -118), Vector3(-12, 0, -160), Vector3(13, 0, -142), Vector3(-12, 0, -64)]
	var arch_done := false
	for c in spots:
		if not _clear_of_landmarks(c):
			continue
		var gc := ground_height(c.x, c.z) - 0.08  # ruins on a mound sit on its surface (RU2)
		if not arch_done:
			arch_done = true
			c.y = gc
			add_cyl(c + Vector3(-1.6, 2.2, 0), 0.42, 4.4, rock_m, true, 10)
			add_cyl(c + Vector3(1.6, 2.2, 0), 0.42, 4.4, rock_m, true, 10)
			add_box(c + Vector3(0, 4.65, 0), Vector3(4.2, 0.55, 0.9), rock_m, true)
			continue
		for i in rng.randi_range(3, 5):
			var a := rng.randf() * TAU
			var p: Vector3 = c + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.5, 3.2)
			var h := rng.randf_range(0.8, 3.6)
			p.y = ground_height(p.x, p.z) - 0.08
			add_cyl(p + Vector3(0, h * 0.5, 0), rng.randf_range(0.32, 0.48), h, rock_m, true, 10)
		for i in 3:
			var a2 := rng.randf() * TAU
			var p2: Vector3 = c + Vector3(cos(a2), 0, sin(a2)) * rng.randf_range(1.0, 3.5)
			p2.y = ground_height(p2.x, p2.z) - 0.06
			var b := add_box(p2 + Vector3(0, 0.3, 0), Vector3(rng.randf_range(0.7, 1.5), rng.randf_range(0.4, 0.7), rng.randf_range(0.6, 1.2)), rock_m, true, rng.randf() * TAU)
			b.rotation.z = rng.randf_range(-0.2, 0.2)


func _build_stone_circle() -> void:
	var stone := ENV.m("rock")
	var floor_m := mat("circle_floor", Color(0.14, 0.14, 0.15), 1.0)
	var scorched := mat("scorched", Color(0.05, 0.04, 0.035), 1.0, Color(1.0, 0.35, 0.08), 0.12)
	add_cyl(CIRCLE_CENTER + Vector3(0, -0.02, 0), 10.5, 0.06, floor_m, false, 32)  # top at y=0.01, flush with the ground
	for i in 5:
		var a := -PI * 0.5 + i * TAU / 5.0
		var p := CIRCLE_CENTER + Vector3(cos(a), 0, sin(a)) * 8.0
		var to_c := CIRCLE_CENTER - p
		var face := atan2(-to_c.x, -to_c.z)
		if i == 0:
			add_cyl(p + Vector3(0, 0.6, 0), 1.5, 1.2, scorched, true, 10)
			add_box(p + Vector3(0, 1.21, 0), Vector3(0.12, 0.03, 2.6), mat("crack", Color(0.9, 0.3, 0.05), 1.0, Color(1.0, 0.4, 0.1), 2.2), false, 0.6)
			add_box(p + Vector3(0.4, 1.21, 0.3), Vector3(0.08, 0.03, 1.2), mat("crack", Color.BLACK), false, -0.4)
			add_embers(p + Vector3(0, 1.4, 0), Vector3(1.0, 0.2, 1.0), Color(1.0, 0.5, 0.15), 22)
			_ember_light = add_omni(p + Vector3(0, 1.8, 0), Color(1.0, 0.45, 0.15), 1.2, 7.0)
			add_interactable(p, "Examine the empty pedestal", 3.2, _on_pedestal)
		else:
			add_cyl(p + Vector3(0, 0.6, 0), 1.5, 1.2, stone, true, 10)
			_build_dragon(p + Vector3(0, 1.2, 0), face, stone)
			_dragon_collision(p + Vector3(0, 1.2, 0), face)
	# half-buried feel: rubble and tilted slabs around the ring
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 10:
		var a := rng.randf() * TAU
		var p := CIRCLE_CENTER + Vector3(cos(a), 0, sin(a)) * rng.randf_range(10.5, 12.5)
		add_box(p + Vector3(0, 0.25, 0), Vector3(rng.randf_range(0.6, 1.6), rng.randf_range(0.4, 0.9), rng.randf_range(0.6, 1.4)), stone, true, rng.randf() * TAU)


func _part(root: Node3D, mesh: Mesh, pos: Vector3, rot: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	root.add_child(mi)


func _bx(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


func _cy(top: float, bot: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bot
	c.height = h
	c.radial_segments = 8
	c.rings = 1
	return c


## Weathered dragon statue built from primitives, facing local -Z.
func _build_dragon(base: Vector3, yaw: float, m: Material) -> void:
	var root := Node3D.new()
	root.position = base
	root.rotation.y = yaw
	add_child(root)
	_part(root, _bx(1.3, 1.0, 2.2), Vector3(0, 0.8, 0.3), Vector3.ZERO, m)
	for sx in [-1.0, 1.0]:
		_part(root, _bx(0.3, 0.9, 0.3), Vector3(0.45 * sx, 0.45, -0.6), Vector3.ZERO, m)
		_part(root, _bx(0.38, 0.8, 0.55), Vector3(0.55 * sx, 0.4, 0.95), Vector3.ZERO, m)
		_part(root, _bx(0.08, 1.9, 1.7), Vector3(0.78 * sx, 2.0, 0.45), Vector3(0.2, 0, -0.45 * sx), m)
		_part(root, _cy(0.0, 0.08, 0.6), Vector3(0.2 * sx, 3.25, -1.15), Vector3(0.7, 0, 0), m)
	_part(root, _bx(1.1, 1.0, 0.9), Vector3(0, 1.25, -0.6), Vector3(0.3, 0, 0), m)
	_part(root, _cy(0.22, 0.32, 1.6), Vector3(0, 2.05, -0.95), Vector3(-0.5, 0, 0), m)
	_part(root, _bx(0.6, 0.55, 1.0), Vector3(0, 2.85, -1.45), Vector3.ZERO, m)
	_part(root, _bx(0.42, 0.34, 0.6), Vector3(0, 2.74, -2.05), Vector3.ZERO, m)
	_part(root, _cy(0.05, 0.3, 2.2), Vector3(0, 0.45, 2.1), Vector3(1.35, 0, 0), m)


## Book 1 Chapter 1 Wave 3 & Wave 4 props (1K HD WebP, grounded on terrain with clean convex collisions).
func _build_wave3_wave4_props() -> void:
	var prop_body := new_world_body("Wave34PropCollision")
	# Helper: place a batch of grounded props with optional convex collision
	var place_batch := func(rel: String, specs: Array, collide: bool, fade_s: float = 55.0, fade_e: float = 110.0) -> void:
		var full := LIB + rel + ".glb"
		if not ResourceLoader.exists(full):
			return
		var xfs: Array = []
		for sp in specs:
			var pos: Vector2 = sp[0]
			var sc: float = sp[1]
			var yaw: float = sp[2]
			var y_off: float = sp[3] if sp.size() > 3 else -0.04
			var gy := ground_height(pos.x, pos.y) + y_off
			var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(pos.x, gy, pos.y))
			xfs.append(xf)
			if collide:
				var cs := add_convex_part(prop_body, full, -1, xf)
				record_collision("prop", prop_body, [placed_tight_aabb(full, -1, xf)], {"shapes": [cs], "path": full})
		if not xfs.is_empty():
			_scatter_lib(rel, xfs, fade_s, fade_e, true, false)

	# 1. Dragon Stone Circle: arched rib stones framing the outer perimeter
	var rib_specs: Array = []
	for i in 5:
		var a := -PI * 0.5 + (float(i) + 0.5) * TAU / 5.0
		var rx := CIRCLE_CENTER.x + cos(a) * 13.0
		var rz := CIRCLE_CENTER.z + sin(a) * 13.0
		# Keep the southern & northern trail entries wide open
		if absf(rx - CIRCLE_CENTER.x) < 3.6 and (rz > CIRCLE_CENTER.z + 8.0 or rz < CIRCLE_CENTER.z - 8.0):
			continue
		var yaw := atan2(CIRCLE_CENTER.x - rx, CIRCLE_CENTER.z - rz)
		rib_specs.append([Vector2(rx, rz), 0.72, yaw, -0.08])
	place_batch.call("wave3/stone_circle_rib_stone", rib_specs, true, 65.0, 125.0)

	# 2. Dragon Stone Circle: fallen dragon statue fragment beside the scorched 5th pedestal
	place_batch.call("wave4/stone_circle_statue_fragment", [
		[Vector2(CIRCLE_CENTER.x + 3.4, CIRCLE_CENTER.z - 9.4), 0.85, 0.55, -0.04],
	], true, 55.0, 110.0)

	# 3. Pre-Vanguard weathered marker stones flanking the Ashen Wilds trail
	place_batch.call("wave3/pre_vanguard_marker_stones", [
		[Vector2(-5.4, -16.0), 0.55, 0.35, -0.05],
		[Vector2(5.6, -56.0), 0.52, -0.85, -0.05],
		[Vector2(-5.8, -74.0), 0.55, 1.20, -0.05],
	], true, 55.0, 110.0)

	# 4. Sylvan thorny vine tangles along the Ashen Wilds flanking ridges (non-blocking foliage)
	place_batch.call("wave3/sylvan_thorny_vine_tangle", [
		[Vector2(-15.5, -10.0), 0.85, 0.4, -0.06],
		[Vector2(16.0, -28.0), 0.90, 2.1, -0.06],
		[Vector2(-16.5, -58.0), 0.95, 1.1, -0.06],
		[Vector2(16.5, -72.0), 0.85, 3.6, -0.06],
		[Vector2(-15.8, -116.0), 0.90, 0.8, -0.06],
		[Vector2(16.8, -128.0), 0.88, 2.7, -0.06],
	], false, 48.0, 95.0)

	# 5. Shadowfen phosphorescent fungi along the damp stream & pond banks (non-blocking flora)
	place_batch.call("wave3/shadowfen_phosphorescent_fungi", [
		[Vector2(7.6, -4.0), 0.65, 0.3, -0.03],
		[Vector2(11.4, -18.0), 0.70, 1.7, -0.03],
		[Vector2(8.6, -34.0), 0.68, 2.9, -0.03],
		[Vector2(5.4, -46.0), 0.62, 0.9, -0.03],
		[Vector2(10.6, -68.0), 0.72, 4.1, -0.03],
		[Vector2(8.2, -80.0), 0.65, 2.2, -0.03],
		[Vector2(12.2, -96.0), 0.70, 5.0, -0.03],
	], false, 40.0, 80.0)

	# 6. Vanguard patrol markers & angular ley pylons near the Kappa-9 conduit approach and meeting clearing
	place_batch.call("wave4/ley_pylon_angular_variant", [
		[Vector2(-6.6, -104.0), 0.75, 0.2, -0.06],
		[Vector2(6.6, -104.0), 0.75, -0.2, -0.06],
	], true, 65.0, 130.0)
	place_batch.call("wave3/vanguard_patrol_marker", [
		[Vector2(-6.2, -147.0), 0.80, 0.45, -0.05],
		[Vector2(6.2, -152.0), 0.80, -0.65, -0.05],
	], true, 60.0, 120.0)

	# 7. Kappa-9 trailhead camp: travel pack pile & forward field tent at Will & Elira's clearing
	place_batch.call("wave4/travel_pack_pile", [
		[Vector2(-4.4, -152.5), 0.85, 0.65, -0.03],
	], true, 55.0, 110.0)
	place_batch.call("wave2/kappa_field_tent", [
		[Vector2(8.2, -155.0), 0.90, -2.25, -0.05],
	], true, 65.0, 130.0)


func _build_ley_veins() -> void:
	_vein_mat = mat("vein", Color(0.15, 0.6, 0.6), 0.5, Color(0.2, 0.95, 0.9), 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var p := Vector3(-14, 0, -50)
	for i in 14:
		var q := p + Vector3(rng.randf_range(1.5, 3.5), 0, rng.randf_range(-1.5, -3.0))
		var ym := maxf(ground_height(p.x, p.z), ground_height(q.x, q.z))
		if ym > TerrainField.WATER_Y + 0.05:
			add_strip(p, q, 0.12, _vein_mat, ym + 0.03)
		p = q
	p = Vector3(16, 0, -52)
	for i in 12:
		var q := p + Vector3(rng.randf_range(-3.5, -1.5), 0, rng.randf_range(-1.5, -3.0))
		var ym := maxf(ground_height(p.x, p.z), ground_height(q.x, q.z))
		if ym > TerrainField.WATER_Y + 0.05:
			add_strip(p, q, 0.12, _vein_mat, ym + 0.03)
		p = q


func _build_surge_site() -> void:
	_crystal_mat = mat("crystal", Color(0.35, 0.6, 0.95), 0.25, Color(0.3, 0.6, 1.0), 1.8)
	var main := add_cyl(CRYSTAL_POS + Vector3(0, 1.3, 0), 0.45, 2.6, _crystal_mat, true, 6, 0.08)
	main.rotation.z = 0.12
	add_cyl(CRYSTAL_POS + Vector3(0.5, 0.8, 0.3), 0.28, 1.6, _crystal_mat, true, 6, 0.05)
	add_cyl(CRYSTAL_POS + Vector3(-0.3, 0.7, 0.45), 0.22, 1.4, _crystal_mat, true, 6, 0.04)
	var tips: Array[Vector3] = []
	for i in 5:
		var a := PI * 0.35 + i * (PI * 1.3 / 4.0)  # ring on the far side from the main crystal
		var p := AERYN_POS + Vector3(cos(a), 0, sin(a)) * 2.4
		var h := 0.9 + 0.1 * i
		add_cyl(p + Vector3(0, h * 0.5, 0), 0.22, h, _crystal_mat, true, 6, 0.04)
		tips.append(p + Vector3(0, h, 0))
	_cage_mat = Combat.unshaded(Color(0.4, 0.7, 1.0, 0.35), true)
	_cage_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cage = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.7
	cm.bottom_radius = 1.7
	cm.height = 2.6
	cm.radial_segments = 24
	cm.rings = 1
	_cage.mesh = cm
	_cage.material_override = _cage_mat
	_cage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cage.position = AERYN_POS + Vector3(0, 1.3, 0)
	add_child(_cage)
	_cage_body = StaticBody3D.new()
	_cage_body.collision_layer = Actor.LAYER_WORLD
	_cage_body.position = AERYN_POS + Vector3(0, 1.3, 0)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 1.7
	sh.height = 2.6
	cs.shape = sh
	_cage_body.add_child(cs)
	add_child(_cage_body)
	var arc_m := Combat.unshaded(Color(0.6, 0.85, 1.0, 0.9), true)
	var top := CRYSTAL_POS + Vector3(0.1, 2.5, 0)
	for t in tips:
		_arcs.append(add_beam(top, t, 0.05, arc_m))
	_arcs.append(add_beam(top, AERYN_POS + Vector3(0, 2.6, 0), 0.06, arc_m))
	_surge_light = add_omni(AERYN_POS + Vector3(0, 1.8, 0), Color(0.4, 0.65, 1.0), 3.0, 11.0)
	# the waterlogged branch on the stream bank
	var wet := mat("wet_wood", Color(0.13, 0.1, 0.08), 0.15, Color.BLACK, 0.0, 0.1)
	var bpos := _grounded(BRANCH_POS, 0.04)
	_branch_prop = add_prop(LIB + "wave3/wet_branch_waterlogged.glb", _grounded(BRANCH_POS, -0.02), 0.95, 0.7, 0.0, 0.0)
	_branch_interact = add_interactable(bpos, "Take the waterlogged branch", 2.6, _on_branch)
	_crystal_interact = add_interactable(CRYSTAL_POS, "Examine the main crystal", 2.9, _on_crystal)
	# gate: can't leave the surge site until Aeryn is free
	_gate = StaticBody3D.new()
	_gate.collision_layer = Actor.LAYER_WORLD
	_gate.position = Vector3(0, 3, -101.5)
	var gcs := CollisionShape3D.new()
	var gsh := BoxShape3D.new()
	gsh.size = Vector3(48, 8, 1)
	gcs.shape = gsh
	_gate.add_child(gcs)
	add_child(_gate)


func _build_conduits() -> void:
	var pylon_m := mat("pylon", Color(0.36, 0.32, 0.26), 0.6, Color.BLACK, 0.0, 0.5)
	_cable_mat = mat("cable", Color(0.2, 0.7, 0.7), 0.4, Color(0.25, 0.95, 0.9), 2.0)
	var prev: Array = [null, null]
	var z := -104.0
	while z >= -160.0:
		for si in 2:
			var x := -4.5 if si == 0 else 4.5
			var base := _grounded(Vector3(x, 0, z), -0.08)
			add_box(base + Vector3(0, 1.6, 0), Vector3(0.5, 3.2, 0.5), pylon_m, true)
			add_box(base + Vector3(0, 3.3, 0), Vector3(0.9, 0.3, 0.9), pylon_m, false)
			add_box(base + Vector3(0, 2.4, 0), Vector3(0.56, 0.1, 0.56), _cable_mat, false)
			var top := base + Vector3(0, 3.1, 0)
			if prev[si] != null:
				var sag := ((prev[si] as Vector3) + top) * 0.5 + Vector3(0, -0.5, 0)
				add_beam(prev[si], sag, 0.07, _cable_mat)
				add_beam(sag, top, 0.07, _cable_mat)
			prev[si] = top
		z -= 10.0


func _build_critters() -> void:
	var script := load("res://world/critter.gd") as Script
	for p in [Vector3(-3, 0, -2), Vector3(3, 0, -4), Vector3(-2, 0, -12), Vector3(5, 0, -24), Vector3(-6, 0, -30), Vector3(4, 0, -35)]:
		var c := Node3D.new()
		c.set_script(script)
		c.position = _grounded(p)
		add_child(c)


func _is_testbed_free_roam() -> bool:
	return TESTBED_SKIP_QUEST and not OS.get_cmdline_user_args().has("--smoke")


func _is_clean_gallery_mode() -> bool:
	var args := OS.get_cmdline_user_args()
	return TESTBED_SKIP_QUEST and not args.has("--smoke") and not args.has("--touchtest") and not args.has("--colcheck")


func _build_triggers() -> void:
	if _is_testbed_free_roam():
		return
	add_trigger(Vector3(7, 1, -13), Vector3(12, 4, 8), _on_stream)
	add_trigger(CIRCLE_CENTER + Vector3(0, 1, 0), Vector3(18, 4, 18), _on_circle)
	add_trigger(Vector3(0, 1, -52), Vector3(48, 4, 3), _on_veins)
	add_trigger(Vector3(0, 1, -59), Vector3(48, 4, 3), _on_wyrm_ambush, false)
	add_trigger(Vector3(0, 1, -78.5), Vector3(48, 4, 3), _on_surge_seen, false)
	add_trigger(Vector3(0, 1, -99.5), Vector3(48, 4, 2), _on_gate_touch, false)
	add_trigger(Vector3(0, 1, -106), Vector3(48, 4, 3), _on_conduits, false)
	add_trigger(Vector3(0, 1, -116), Vector3(48, 4, 3), _on_sentinel, false)
	add_trigger(Vector3(0, 1, -143), Vector3(48, 4, 3), _on_meet, false)
	add_trigger(Vector3(0, 1, -167), Vector3(48, 4, 3), _on_exit, false)


# =====================================================================
# State / flow
# =====================================================================
func restore_state() -> void:
	if GameState.has_flag("ember_shard_1"):
		_shard.visible = false
		_shard_light.visible = false
	if GameState.has_flag("has_branch"):
		_branch_prop.visible = false
		_branch_interact.enabled = false
	if GameState.has_flag("aeryn_rescued"):
		_collapse_surge(true)
		join_party("aeryn")
	if GameState.has_flag("met_will_elira"):
		join_party("will")
		join_party("elira")
	place_party_near_player()


func begin() -> void:
	var stream_enabled: bool = TESTBED_SKIP_QUEST and not _is_clean_gallery_mode()
	if world_streamer == null:
		world_streamer = WorldStreamer.new()
		add_child(world_streamer)
		world_streamer.brazier_spawned.connect(AudioManager.attach_brazier_emitter)
		world_streamer.setup(player, terrain_field, stream_enabled)
		AudioManager.bind_world(player, terrain_field, world_streamer)
	if model_showcase == null:
		model_showcase = ModelShowcase.new()
		add_child(model_showcase)
		model_showcase.setup(player, terrain_field, TESTBED_SKIP_QUEST)
		if _is_clean_gallery_mode():
			model_showcase.ensure_built()
			_spawn_ambient_rift_stalker()  # v0.9.2: free-roam test district skips _build_wildlife()
	if _is_testbed_free_roam():
		GameState.set_flag("ch1_woke")
		set_objective("")
		if _gate != null:
			_gate.collision_layer = 0
		return
	if not GameState.has_flag("ch1_woke"):
		GameState.set_flag("ch1_woke")
		set_objective("")
		var ok: bool = await Dialogue.play("ch1_wake")
		if not ok:
			return
		reach_checkpoint("start", false)
		if GameState.touch_mode:
			UI.show_caption("Left thumb: move.  Drag right side: look.  ATK attack, FIRE cast, DODGE roll, USE interact.", 7.0)
		else:
			UI.show_caption("WASD move - click to grab the mouse, then look - Left click attack (combo) - Q fire-cast - Space dodge - F interact - Esc pause", 7.0)
	refresh_objective()


func refresh_objective() -> void:
	if GameState.has_flag("met_will_elira"):
		set_objective("Head down the path toward Outpost Kappa-9", Vector3(0, 0, -167))
	elif GameState.has_flag("sentinel_cleared"):
		set_objective("Follow the conduit path", Vector3(0, 0, -150))
	elif _sentinel_active:
		set_objective("Defeat the Voltstalker Sentinel - strike when it's solid")
	elif GameState.has_flag("aeryn_rescued"):
		set_objective("Follow the conduit path with Aeryn", Vector3(0, 0, -118))
	elif GameState.has_flag("has_branch"):
		set_objective("Ram the branch into the main crystal - wait for a lull in the surge", CRYSTAL_POS)
	elif GameState.has_flag("surge_seen"):
		set_objective("Find something to break the circuit (the stream bank?)", BRANCH_POS)
	elif _wyrm_active:
		set_objective("Fight off the Ley Wyrmlings")
	elif GameState.has_flag("wyrm_a_cleared"):
		set_objective("Follow the stream downhill", Vector3(3, 0, -78))
	elif GameState.has_flag("statues_seen"):
		set_objective("Follow the stream downhill", Vector3(3, 0, -58))
	elif GameState.has_flag("stream_found"):
		set_objective("Climb the low ridge ahead", CIRCLE_CENTER)
	else:
		set_objective("Get your bearings - find water", Vector3(8, 0, -13))


func _on_stream() -> void:
	if GameState.has_flag("stream_found"):
		return
	GameState.set_flag("stream_found")
	await Dialogue.play("ch1_stream")
	refresh_objective()


func _on_circle() -> void:
	if GameState.has_flag("statues_seen"):
		return
	GameState.set_flag("statues_seen")
	var ok: bool = await Dialogue.play("ch1_statues")
	if not ok:
		return
	if _ember_light:
		_ember_light.light_energy = 2.0
	camera_rig.shake(0.35)
	ok = await Dialogue.play("ch1_whisper")
	if not ok:
		return
	reach_checkpoint("stone_circle")
	refresh_objective()


func _on_pedestal(_by: Node) -> void:
	Dialogue.play("ch1_pedestal")


func _on_veins() -> void:
	if GameState.has_flag("veins_seen"):
		return
	GameState.set_flag("veins_seen")
	Dialogue.play("ch1_leylines")


func _on_wyrm_ambush() -> void:
	if GameState.has_flag("wyrm_a_cleared") or _wyrm_active:
		return
	_wyrm_active = true
	var ok: bool = await Dialogue.play("ch1_wyrm")
	if not ok:
		return
	refresh_objective()
	start_encounter([
		["ley_wyrmling", Vector3(0, 0, -67)],
		["ley_wyrmling", Vector3(6, 0, -69)],
		["ley_wyrmling", Vector3(3, 0, -73)],
	], _on_wyrm_cleared)


func _on_wyrm_cleared() -> void:
	_wyrm_active = false
	GameState.set_flag("wyrm_a_cleared")
	UI.show_caption("Gabriel: Living static. Wonderful. Note to self: this world bites.", 3.0)
	reach_checkpoint("ley_lines")
	refresh_objective()


func _on_surge_seen() -> void:
	if GameState.has_flag("surge_seen") or GameState.has_flag("aeryn_rescued"):
		return
	GameState.set_flag("surge_seen")
	camera_rig.look_toward(AERYN_POS)
	await Dialogue.play("ch1_surge_seen")
	refresh_objective()


func _on_branch(_by: Node) -> void:
	if GameState.has_flag("has_branch"):
		return
	GameState.set_flag("has_branch")
	_branch_prop.visible = false
	_branch_interact.enabled = false
	await Dialogue.play("ch1_branch")
	refresh_objective()


func _on_crystal(_by: Node) -> void:
	if GameState.has_flag("aeryn_rescued") or _rescuing or Dialogue.active:
		return
	if not GameState.has_flag("has_branch"):
		Dialogue.play("ch1_crystal_nobranch")
		return
	if surge_spiking:
		_zap_count += 1
		player.take_damage(12.0, _crystal_interact, 9.0)
		camera_rig.shake(0.6)
		Combat.spawn_burst(self, CRYSTAL_POS + Vector3(0, 1.5, 0), Color(0.6, 0.85, 1.0), 24, 6.0)
		UI.show_caption("Gabriel: Ow - live arc! Wait for the lull in the crackling. Timing, Reyes.", 3.0)
		return
	_rescue()


func _rescue() -> void:
	_rescuing = true
	GameState.set_flag("aeryn_rescued")
	_crystal_interact.enabled = false
	_collapse_surge(false)
	camera_rig.look_toward(AERYN_POS)
	await get_tree().create_timer(0.9).timeout
	var aeryn: Companion = companions["aeryn"]
	aeryn.visual.scale = Vector3.ONE
	aeryn.face_now(player.global_position - aeryn.global_position)
	var ok: bool = await Dialogue.play("ch1_aeryn")
	if not ok:
		return
	player.heal(player.max_hp)
	Combat.spawn_burst(self, player.global_position + Vector3(0, 1, 0), Color(0.9, 1.0, 0.95), 20, 2.0)
	join_party("aeryn")
	reach_checkpoint("surge_site")
	_rescuing = false
	refresh_objective()


func _collapse_surge(instant: bool) -> void:
	if _cage != null:
		_cage.queue_free()
		_cage = null
	if _cage_body != null:
		_cage_body.queue_free()
		_cage_body = null
	if _gate != null:
		_gate.queue_free()
		_gate = null
	for a in _arcs:
		a.visible = false
	_crystal_mat.emission_energy_multiplier = 0.25
	_crystal_interact.enabled = false
	_surge_light.light_energy = 0.4
	# the branch stays jammed against the crystal's base
	_stuck_branch = add_prop(LIB + "wave3/wet_branch_waterlogged.glb", CRYSTAL_POS + Vector3(1.1, 0.25, 0.2), 0.85, 0.3, 0.0, 0.0)
	if _stuck_branch:
		_stuck_branch.rotation.z = 0.35
	if not instant:
		Combat.spawn_burst(self, AERYN_POS + Vector3(0, 1.3, 0), Color(0.7, 0.9, 1.0), 60, 9.0)
		camera_rig.shake(0.9)
		var flash := add_omni(AERYN_POS + Vector3(0, 2, 0), Color(0.8, 0.9, 1.0), 12.0, 18.0)
		var tw := create_tween()
		tw.tween_property(flash, "light_energy", 0.0, 0.6)
		tw.tween_callback(flash.queue_free)
		UI.show_caption("*shriek* ... a sound like shattering glass.", 1.5)


func _on_gate_touch() -> void:
	if not GameState.has_flag("aeryn_rescued"):
		UI.show_caption("Gabriel: That cry... I can't just walk past. Not this time.", 2.5)


func _on_conduits() -> void:
	if not GameState.has_flag("aeryn_rescued") or GameState.has_flag("conduits_seen") or _rescuing:
		return
	GameState.set_flag("conduits_seen")
	Dialogue.play("ch1_conduits")


func _on_sentinel() -> void:
	if not GameState.has_flag("aeryn_rescued") or GameState.has_flag("sentinel_cleared") or _sentinel_active or _rescuing:
		return
	_sentinel_active = true
	var ok: bool = await Dialogue.play("ch1_sentinel")
	if not ok:
		return
	refresh_objective()
	start_encounter([
		["voltstalker_sentinel", Vector3(0, 0, -128)],
		["ley_wyrmling", Vector3(-5, 0, -125)],
		["ley_wyrmling", Vector3(5, 0, -126)],
	], _on_sentinel_cleared)


func _on_sentinel_cleared() -> void:
	_sentinel_active = false
	GameState.set_flag("sentinel_cleared")
	reach_checkpoint("conduit_path")
	Dialogue.play("ch1_after_sentinel")
	refresh_objective()


func _on_meet() -> void:
	if not GameState.has_flag("sentinel_cleared") or GameState.has_flag("met_will_elira") or _meeting:
		return
	_meeting = true
	for id in ["will", "elira"]:
		var c: Companion = companions[id]
		c.face_now(player.global_position - c.global_position)
	camera_rig.look_toward(Vector3(0, 0, -153))
	var ok: bool = await Dialogue.play("ch1_meet")
	if not ok:
		return
	GameState.set_flag("met_will_elira")
	join_party("will")
	join_party("elira")
	ok = await Dialogue.play("ch1_depart")
	if not ok:
		return
	reach_checkpoint("meeting")
	refresh_objective()


func _on_exit() -> void:
	if GameState.has_flag("met_will_elira"):
		complete_chapter("ch2")
	else:
		UI.show_caption("Gabriel: Not yet. Someone's ahead on the path.", 2.0)


func on_player_respawned() -> void:
	refresh_objective()


# =====================================================================
# Per-frame ambience: surge cycle, ember flicker, vein pulse
# =====================================================================
func _process(delta: float) -> void:
	_time += delta
	_process_shard(delta)
	if _cage != null:
		_surge_t += delta
		var cycle := fmod(_surge_t, 4.3)
		surge_spiking = cycle < 2.9
		var flick := 0.75 + 0.25 * sin(_surge_t * 37.0)
		_cage_mat.albedo_color.a = (0.38 * flick) if surge_spiking else 0.07
		_surge_light.light_energy = (2.0 * flick) if surge_spiking else 0.5
		_crystal_mat.emission_energy_multiplier = (1.0 * flick) if surge_spiking else 0.6
		for a in _arcs:
			a.visible = surge_spiking and randf() < 0.8
	else:
		surge_spiking = false
	if _ember_light != null:
		_ember_light.light_energy = lerpf(_ember_light.light_energy, 1.1 + 0.35 * sin(_time * 9.0) * sin(_time * 3.7), 0.08)
	if _vein_mat != null:
		# Small pulsing ground ley veins: peak emission stays <= 1.0 (Adreno 640 rainbow-corruption guard)
		_vein_mat.emission_energy_multiplier = 0.7 + 0.3 * sin(_time * 2.0)


# =====================================================================
# Headless smoke test: drive the chapter start to finish
# =====================================================================
func debug_playthrough() -> void:
	await dbg_wait(1.5)
	for p in [Vector3(7, 0.2, -13), CIRCLE_CENTER + Vector3(0, 0.2, 3), Vector3(3, 0.2, -52), Vector3(3, 0.2, -59)]:
		dbg_teleport(p)
		await dbg_wait(1.6)
	# exercise combat code paths once
	player.call("_request_attack")
	player.call("_try_cast")
	await dbg_wait(0.6)
	player.call("_try_dodge", Vector3.LEFT)
	await dbg_wait(0.6)
	dbg_kill_all()
	await dbg_wait(1.0)
	dbg_teleport(Vector3(2, 0.2, -78.5))
	await dbg_wait(2.0)
	dbg_teleport(BRANCH_POS + Vector3(0, 0.2, 1.0))
	await dbg_wait(0.3)
	_branch_interact.interact(player)
	await dbg_wait(1.2)
	dbg_teleport(CRYSTAL_POS + Vector3(1.8, 0.2, 0.5))
	var tries := 0
	while not GameState.has_flag("aeryn_rescued") and tries < 60:
		if not Dialogue.active and not surge_spiking:
			_crystal_interact.interact(player)
		await dbg_wait(0.2)
		tries += 1
	await dbg_wait_flag("aeryn_rescued", 20.0)
	while _rescuing:
		await dbg_wait(0.2)
	dbg_teleport(Vector3(0, 0.2, -106))
	await dbg_wait(1.5)
	dbg_teleport(Vector3(0, 0.2, -116))
	await dbg_wait(2.0)
	dbg_kill_all()
	await dbg_wait(1.5)
	dbg_teleport(Vector3(0, 0.2, -143))
	await dbg_wait_flag("met_will_elira", 30.0)
	await dbg_wait(1.0)
	dbg_teleport(Vector3(0, 0.2, -167))
	await dbg_wait(0.5)


## A cluster of pale-blue ley crystals (WORLD_LOOK s5): hexagonal prisms, glossy, glowing from within.
func _crystal_cluster(p: Vector3, rng: RandomNumberGenerator, size: float = 0.7) -> void:
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.55, 0.85, 1.0)
	cm.roughness = 0.35
	cm.metallic = 0.1
	cm.rim_enabled = true
	cm.rim = 0.8
	cm.emission_enabled = true
	cm.emission = Color(0.25, 0.8, 1.0)
	cm.emission_energy_multiplier = 1.0
	for i in rng.randi_range(4, 7):
		var cyl := CylinderMesh.new()
		var h := rng.randf_range(0.25, 0.9) * size
		cyl.height = h
		cyl.top_radius = 0.0
		cyl.bottom_radius = rng.randf_range(0.05, 0.11) * size * 1.4
		cyl.radial_segments = 6
		cyl.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = cyl
		mi.material_override = cm
		mi.position = p + Vector3(rng.randf_range(-0.2, 0.2), h * 0.4, rng.randf_range(-0.2, 0.2)) * Vector3(size, 1, size)
		mi.rotation = Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


# =====================================================================
# Milestone G: Central Lookout Peak (52 m) + 1.5 km Open-World Landmarks
# =====================================================================
func _build_central_lookout() -> void:
	var lc := TerrainField.LOOKOUT_CENTER
	var sy := TerrainField.LOOKOUT_PEAK_Y
	var stone := mat("lk_stone", Color(0.36, 0.35, 0.39), 0.88)
	var trim := mat("lk_trim", Color(0.46, 0.43, 0.46), 0.82)
	var dark_stone := mat("lk_dark", Color(0.24, 0.24, 0.28), 0.90)
	var amber_glow := mat("lk_amber", Color(1.0, 0.62, 0.22), 0.28, Color(1.0, 0.55, 0.16), 2.2)
	var beacon_beam := mat("lk_beam", Color(1.0, 0.64, 0.24, 0.22), 0.28, Color(1.0, 0.58, 0.18), 2.0)

	# 1. Broad dressed-stone summit vista terrace (flush with y = 52.0 m peak)
	add_cyl(Vector3(lc.x, sy - 0.38, lc.y), 10.6, 0.84, dark_stone, true, 16)
	add_cyl(Vector3(lc.x, sy + 0.03, lc.y), 10.0, 0.08, stone, true, 16)

	# 2. Low stone parapet segments & 8 vista pillars around the rim (leaving spiral trail arrival open!)
	var entry_ang := fposmod(TerrainField.LOOKOUT_TRAIL_START_ANG + TerrainField.LOOKOUT_TRAIL_TURNS * TAU, TAU)
	for i in 12:
		var a := float(i) / 12.0 * TAU
		var diff := absf(angle_difference(a, entry_ang))
		if diff < 0.46:
			continue  # wide clear entrance for the spiral trail
		var px := lc.x + cos(a) * 9.5
		var pz := lc.y + sin(a) * 9.5
		# Low parapet wall block
		add_box(Vector3(px, sy + 0.48, pz), Vector3(0.75, 0.92, 3.1), stone, true, -a)
		if i % 2 == 0:
			# Tall carved vista pillar with warm lantern cap
			add_cyl(Vector3(px, sy + 1.85, pz), 0.46, 3.7, trim, true, 8, 0.38)
			add_box(Vector3(px, sy + 3.85, pz), Vector3(1.05, 0.28, 1.05), dark_stone, false, -a)

	# 3. Grand Northern Stone Vista Archway framing the distant twilight lake & mountain peaks
	var arch_z := lc.y - 8.6
	add_box(Vector3(lc.x - 3.2, sy + 3.4, arch_z), Vector3(1.15, 6.8, 1.15), trim, true)
	add_box(Vector3(lc.x + 3.2, sy + 3.4, arch_z), Vector3(1.15, 6.8, 1.15), trim, true)
	add_box(Vector3(lc.x, sy + 7.1, arch_z), Vector3(8.4, 1.05, 1.45), dark_stone, true)
	add_box(Vector3(lc.x, sy + 7.85, arch_z), Vector3(6.2, 0.55, 1.05), trim, false)

	# 4. Central Amber Flame Brazier & Tall Valley Beacon (visible from 600+ m across the 1.5 km map!)
	add_cyl(Vector3(lc.x, sy + 0.35, lc.y), 2.5, 0.65, dark_stone, true, 8)
	add_cyl(Vector3(lc.x, sy + 1.05, lc.y), 1.6, 0.85, stone, true, 8)
	add_cyl(Vector3(lc.x, sy + 1.65, lc.y), 1.15, 0.45, trim, true, 8, 1.35)
	# Glowing amber flame core
	var flame := add_cyl(Vector3(lc.x, sy + 2.95, lc.y), 0.72, 2.4, amber_glow, false, 6, 0.08)
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Tall vertical amber beacon shaft for long-distance landmark visibility
	var beam := add_cyl(Vector3(lc.x, sy + 19.0, lc.y), 0.42, 34.0, beacon_beam, false, 8, 0.12)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var beacon_light := OmniLight3D.new()
	beacon_light.light_color = Color(1.0, 0.62, 0.25)
	beacon_light.light_energy = 5.5
	beacon_light.omni_range = 38.0
	beacon_light.position = Vector3(lc.x, sy + 3.8, lc.y)
	add_child(beacon_light)

	# 5. Glowing stone waypoint lanterns along the 1.5-turn spiral climb
	for li in 12:
		var u := float(li) / 11.0 * 0.94
		var tp := terrain_field.lookout_trail_point(u)
		var out_dir := Vector2(tp.x - lc.x, tp.z - lc.y).normalized()
		var lp := Vector3(tp.x + out_dir.x * 2.9, 0.0, tp.z + out_dir.y * 2.9)
		lp.y = ground_height(lp.x, lp.z)
		add_cyl(Vector3(lp.x, lp.y + 0.85, lp.z), 0.24, 1.7, dark_stone, true, 6)
		var cap := add_cyl(Vector3(lp.x, lp.y + 1.92, lp.z), 0.28, 0.48, amber_glow, false, 6, 0.14)
		cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if li == 0 or li == 5 or li == 10:
			var wl := OmniLight3D.new()
			wl.light_color = Color(1.0, 0.65, 0.28)
			wl.light_energy = 2.2
			wl.omni_range = 14.0
			wl.position = Vector3(lp.x, lp.y + 2.2, lp.z)
			add_child(wl)


func _build_open_world_landmarks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 70701

	# 1. Chunked distant-culled tree groves & boulder clusters across the 1,500 m x 1,500 m world
	var pine_models := [
		"res://assets/nature_q/PineTree_1.glb",
		"res://assets/nature_q/PineTree_2.glb",
		"res://assets/nature_q/PineTree_3.glb",
	]
	var tree_models := [
		"res://assets/nature_q/CommonTree_1.glb",
		"res://assets/nature_q/CommonTree_2.glb",
		"res://assets/nature_q/CommonTree_3.glb",
		"res://assets/nature_q/CommonTree_5.glb",
	]
	var pine_buckets: Array = [[], [], []]
	var tree_buckets: Array = [[], [], [], []]
	var rock_xforms: Array = []

	var lc := TerrainField.LOOKOUT_CENTER
	for _i in 620:
		var wx := rng.randf_range(TerrainField.WORLD_X_MIN + 35.0, TerrainField.WORLD_X_MAX - 35.0)
		var wz := rng.randf_range(TerrainField.WORLD_Z_MIN + 35.0, TerrainField.WORLD_Z_MAX - 35.0)
		# Keep Chapter 1 inner corridor and Central Lookout Peak clear
		if wx > -46.0 and wx < 46.0 and wz > -198.0 and wz < 34.0:
			continue
		if Vector2(wx, wz).distance_to(lc) < 68.0:
			continue
		var gy := ground_height(wx, wz)
		if gy < TerrainField.WATER_Y + 0.85:
			continue
		var roll := rng.randf()
		var yaw := rng.randf() * TAU
		if roll < 0.46:
			var sc := rng.randf_range(2.4, 4.2)
			pine_buckets[rng.randi() % 3].append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(wx, gy - 0.35, wz)))
		elif roll < 0.86:
			var sc := rng.randf_range(2.2, 3.8)
			tree_buckets[rng.randi() % 4].append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(wx, gy - 0.35, wz)))
		else:
			var sc := rng.randf_range(1.6, 3.2)
			rock_xforms.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(wx, gy - 0.25, wz)))

	for pi in pine_models.size():
		if ResourceLoader.exists(pine_models[pi]) and not (pine_buckets[pi] as Array).is_empty():
			ENV.scatter(self, pine_models[pi], pine_buckets[pi], {}, 150.0, 520.0, false, "")
	for ti in tree_models.size():
		if ResourceLoader.exists(tree_models[ti]) and not (tree_buckets[ti] as Array).is_empty():
			ENV.scatter(self, tree_models[ti], tree_buckets[ti], {}, 150.0, 480.0, false, "")
	var rock_glb := LIB + "wave2/boulder_cluster_mossy.glb"
	if ResourceLoader.exists(rock_glb) and not rock_xforms.is_empty():
		ENV.scatter(self, rock_glb, rock_xforms, {}, 150.0, 420.0, false, "")

	# 2. 16 Giant Ancient Trees crowning distant valley ridges (dramatic silhouettes from the 52 m Lookout!)
	var giant_glb := LIB + "wave2/giant_ancient_tree.glb"
	if ResourceLoader.exists(giant_glb):
		var gspecs := [
			Vector2(180.0, -185.0), Vector2(360.0, -210.0), Vector2(210.0, -420.0), Vector2(-145.0, -260.0),
			Vector2(-290.0, -175.0), Vector2(-380.0, -390.0), Vector2(-460.0, -40.0), Vector2(-190.0, 210.0),
			Vector2(-410.0, 290.0), Vector2(140.0, 220.0), Vector2(340.0, 150.0), Vector2(490.0, -40.0),
			Vector2(40.0, 390.0), Vector2(-520.0, -260.0),
		]
		var gxforms: Array = []
		for gp in gspecs:
			var gy := ground_height(gp.x, gp.y)
			if gy < TerrainField.WATER_Y + 0.5:
				continue
			var gs := rng.randf_range(1.4, 2.2)
			gxforms.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * gs), Vector3(gp.x, gy - 0.6 * gs, gp.y)))
		ENV.scatter(self, giant_glb, gxforms, {}, 250.0, 780.0, false, "")

	# 3. Six Distant Book 1 Landmarks across the outer quadrants (ruined archways, ley spires & beacons)
	var ruin_stone := mat("ow_ruin", Color(0.32, 0.31, 0.36), 0.9)
	var ley_glow := mat("ow_ley", Color(0.32, 0.85, 1.0), 0.28, Color(0.25, 0.78, 1.0), 2.1)
	var fire_glow := mat("ow_fire", Color(1.0, 0.56, 0.22), 0.28, Color(1.0, 0.48, 0.15), 2.1)
	var landmarks := [
		[Vector2(175.0, -235.0), "arch", ley_glow],     # North-East Lakeshore Ruined Arch
		[Vector2(-265.0, -330.0), "spire", ley_glow],   # North-West Ridge Ley Spire
		[Vector2(-220.0, 255.0), "beacon", fire_glow],  # South-West Ancient Watch Beacon
		[Vector2(305.0, 230.0), "beacon", fire_glow],   # South-East Frontier Outpost
		[Vector2(455.0, -85.0), "spire", ley_glow],     # Far East Ridge Monolith
	]
	for lm in landmarks:
		var p2: Vector2 = lm[0]
		var kind: String = lm[1]
		var gm: Material = lm[2]
		var gy := ground_height(p2.x, p2.y)
		if kind == "arch":
			add_box(Vector3(p2.x - 4.5, gy + 5.5, p2.y), Vector3(1.8, 11.5, 1.8), ruin_stone, true)
			add_box(Vector3(p2.x + 4.5, gy + 5.5, p2.y), Vector3(1.8, 11.5, 1.8), ruin_stone, true)
			add_box(Vector3(p2.x, gy + 11.6, p2.y), Vector3(11.8, 1.8, 2.2), ruin_stone, true)
			var orb := add_cyl(Vector3(p2.x, gy + 13.8, p2.y), 0.85, 2.6, gm, false, 6, 0.15)
			orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif kind == "spire":
			add_cyl(Vector3(p2.x, gy + 1.2, p2.y), 4.2, 2.6, ruin_stone, true, 8)
			var sp := add_cyl(Vector3(p2.x, gy + 11.0, p2.y), 1.6, 18.0, gm, false, 6, 0.15)
			sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			add_cyl(Vector3(p2.x, gy + 4.5, p2.y), 2.4, 9.5, ruin_stone, true, 8, 1.8)
			var bf := add_cyl(Vector3(p2.x, gy + 11.5, p2.y), 1.1, 4.5, gm, false, 6, 0.15)
			bf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Quick-jump helper for the free-roam Scale & Traversal HUD (alternates Summit <-> Trailhead).
func jump_to_lookout(to_summit: bool) -> void:
	if player == null or terrain_field == null:
		return
	var lc := TerrainField.LOOKOUT_CENTER
	if to_summit:
		var pos := Vector3(lc.x - 4.5, TerrainField.LOOKOUT_PEAK_Y + 0.75, lc.y + 3.5)
		dbg_teleport(pos)
		player.rotation.y = 0.65
		if camera_rig != null:
			camera_rig.yaw = 0.65
			camera_rig.pitch = -0.18
			camera_rig.snap()
			camera_rig.yaw = 0.65
	else:
		var tp := terrain_field.lookout_trail_point(0.0)
		var pos := Vector3(tp.x - 4.0, ground_height(tp.x - 4.0, tp.z + 2.0) + 0.75, tp.z + 2.0)
		dbg_teleport(pos)
		var yaw_to_peak := atan2(-(lc.x - pos.x), -(lc.y - pos.z))
		player.rotation.y = yaw_to_peak
		if camera_rig != null:
			camera_rig.yaw = yaw_to_peak
			camera_rig.pitch = 0.12
			camera_rig.snap()
			camera_rig.yaw = yaw_to_peak


## Quick-jump helper for the free-roam Model Showcase Gallery (NW meadow).
func jump_to_gallery() -> int:
	if player == null or terrain_field == null:
		return 0
	if model_showcase != null:
		model_showcase.ensure_built()
		var pos := model_showcase.get_entrance_position()
		dbg_teleport(pos)
		# Face West (-X) down the main showcase aisles
		var yaw_west := PI * 0.5
		player.rotation.y = yaw_west
		if camera_rig != null:
			camera_rig.yaw = yaw_west
			camera_rig.pitch = -0.10
			camera_rig.snap()
			camera_rig.yaw = yaw_west
		return model_showcase.get_model_count()
	return 0
