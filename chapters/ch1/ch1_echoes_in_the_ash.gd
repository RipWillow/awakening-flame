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
var _shard: Node3D = null
var _shard_light: OmniLight3D = null


func _init() -> void:
	chapter_id = "ch1"


# =====================================================================
# Level construction
# =====================================================================
func build_level() -> void:
	setup_environment({
		"top_color": Color(0.035, 0.055, 0.15),
		"mid_color": Color(0.18, 0.21, 0.4),
		"horizon_color": Color(0.45, 0.38, 0.52),
		"glow_color": Color(1.0, 0.55, 0.3),
		"sun_dir": Vector3(-0.15, -0.05, -1.0),
		"moon1_dir": Vector3(0.62, 0.55, -0.56),
		"moon2_dir": Vector3(-0.35, 0.3, -0.89),
		"ambient": Color(0.36, 0.42, 0.6),
		"ambient_energy": 1.5,
		"exposure": 1.25,
		"contrast": 1.1,
		"saturation": 1.15,
		"fog_color": Color(0.2, 0.2, 0.32),
		"fog_sun_scatter": 0.12,
		"fog_density": 0.011,
		"moon_color": Color(0.72, 0.8, 1.0),
		"moon_energy": 1.3,
		"dusk_color": Color(1.0, 0.58, 0.36),
		"dusk_energy": 0.72,
	})
	register_checkpoint("start", Vector3(0, 0, 6), 0.0)
	register_checkpoint("stone_circle", CIRCLE_CENTER + Vector3(0, 0, 11), 0.0)
	register_checkpoint("ley_lines", Vector3(3, 0, -62), 0.0)
	register_checkpoint("surge_site", Vector3(1.5, 0, -97), 0.0)
	register_checkpoint("conduit_path", Vector3(0, 0, -133), 0.0)
	register_checkpoint("meeting", Vector3(0, 0, -148), 0.0)
	_build_terrain()
	_build_jump_spots()
	_build_stream()
	_build_forest_and_props()
	_build_ground_cover()
	_build_ruins()
	_build_wildlife()
	_build_stone_circle()
	_build_ley_veins()
	_build_surge_site()
	_build_conduits()
	_build_critters()
	_build_triggers()
	spawn_companion("aeryn", AERYN_POS, -PI * 0.5, false)
	spawn_companion("will", Vector3(-1.2, 0, -153), PI, false)
	spawn_companion("elira", Vector3(1.5, 0, -153.6), PI, false)
	var aeryn: Companion = companions["aeryn"]
	aeryn.visual.scale = Vector3(1.0, 0.7, 1.0)  # kneeling inside the cage
	if _cage_body != null:
		aeryn.add_collision_exception_with(_cage_body)  # don't get pushed out of the cage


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
	terrain_mat.set_shader_parameter("splat", _bake_splat())
	# visual ground: a flat plane with tangents; collision stays the simple box
	var plane := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(SPLAT_RECT.z, SPLAT_RECT.w)
	plane.mesh = pm
	plane.material_override = terrain_mat
	plane.position = Vector3(SPLAT_RECT.x + SPLAT_RECT.z * 0.5, 0.0, SPLAT_RECT.y + SPLAT_RECT.w * 0.5)
	add_child(plane)
	var body := add_box(Vector3(0, -0.5, -80), Vector3(60, 1.0, 200), terrain_mat, true)
	body.visible = false
	add_wall(Vector3(-23.5, 4, -80), Vector3(1, 10, 200))
	add_wall(Vector3(23.5, 4, -80), Vector3(1, 10, 200))
	add_wall(Vector3(0, 4, 15), Vector3(60, 10, 1))
	add_wall(Vector3(0, 4, -176), Vector3(60, 10, 1))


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
	var rock := ENV.m("rock")
	var c := LEDGE_ZONE
	# Organic raised rocky outcrop + stacked boulders (replaces the old square platform; invisible step colliders keep climbable heights)
	add_mound(c + Vector3(-0.6, 0.0, -1.5), 7.6, 0.95, terrain_mat)
	var step1 := add_box(c + Vector3(4.6, 0.4, 0.6), Vector3(2.1, 0.8, 2.1), rock, true, 0.15)
	step1.visible = false
	var step2 := add_box(c + Vector3(2.6, 0.8, -0.8), Vector3(2.1, 1.6, 2.1), rock, true, -0.1)
	step2.visible = false
	var step3 := add_box(c + Vector3(-1.0, 1.2, -2.0), Vector3(4.3, 2.4, 4.3), rock, true, 0.05)
	step3.visible = false
	var step4 := add_box(c + Vector3(-3.4, 2.0, -3.6), Vector3(2.2, 4.0, 2.4), rock, true, 0.3)
	step4.visible = false
	var outcrop_xforms: Array = [
		Transform3D(Basis(Vector3.UP, 0.35).scaled(Vector3(1.38, 1.02, 1.38)), c + Vector3(-1.0, 0.0, -2.0)),
		Transform3D(Basis(Vector3.UP, 2.10).scaled(Vector3(0.95, 1.38, 0.95)), c + Vector3(-3.4, 0.0, -3.5)),
	]
	var boulder_xforms: Array = [
		Transform3D(Basis(Vector3.UP, 0.25).scaled(Vector3(0.95, 0.82, 0.95)), c + Vector3(4.6, 0.0, 0.6)),
		Transform3D(Basis(Vector3.UP, 1.45).scaled(Vector3(1.15, 1.45, 1.15)), c + Vector3(2.6, 0.0, -0.8)),
		Transform3D(Basis(Vector3.UP, 3.80).scaled(Vector3(1.05, 0.95, 1.05)), c + Vector3(1.2, 0.0, 1.6)),
		Transform3D(Basis(Vector3.UP, 5.10).scaled(Vector3(1.25, 1.05, 1.25)), c + Vector3(-4.2, 0.0, 0.8)),
		Transform3D(Basis(Vector3.UP, 2.60).scaled(Vector3(0.90, 0.85, 0.90)), c + Vector3(-0.2, 0.0, -5.2)),
	]
	_scatter_lib("wave2/rock_outcrop_stack", outcrop_xforms, 48.0, 110.0, true, false)
	_scatter_lib("wave2/boulder_cluster_mossy", boulder_xforms, 48.0, 110.0, true, false)
	_shard = Node3D.new()
	_shard.position = SHARD_POS + Vector3(0, 0.6, 0)
	add_child(_shard)
	var sm := MeshInstance3D.new()
	var prism := CylinderMesh.new()
	prism.top_radius = 0.0
	prism.bottom_radius = 0.22
	prism.height = 0.45
	prism.radial_segments = 4
	sm.mesh = prism
	sm.material_override = mat("ember_shard", Color(1.0, 0.5, 0.15), 0.3, Color(1.0, 0.45, 0.1), 3.0)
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
	add_embers(SHARD_POS + Vector3(0, 0.6, 0), Vector3(0.5, 0.6, 0.5), Color(1.0, 0.55, 0.15), 18)
	_shard_light = add_omni(SHARD_POS + Vector3(0, 0.9, 0), Color(1.0, 0.52, 0.15), 2.2, 8.0)
	var a := Area3D.new()
	a.collision_layer = 0
	a.collision_mask = Actor.LAYER_PARTY
	a.monitorable = false
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.6, 1.8, 1.6)
	cs.shape = bs
	a.add_child(cs)
	a.position = SHARD_POS + Vector3(0, 0.9, 0)
	add_child(a)
	a.body_entered.connect(func(b: Node3D) -> void:
		if b is Player and not GameState.has_flag("ember_shard_1"):
			_collect_shard(b as Player))
	# Real Wave 2 logs and mossy boulder clusters beside the path to hop over / onto
	for lp in [[Vector3(-6.5, 0, -12), 0.35, "wave2/log_dry_bark"], [Vector3(-6.2, 0, -10.4), -0.2, "wave2/log_ember_charred"], [Vector3(6.5, 0, -138), -0.4, "wave2/log_hollow_split"]]:
		_scatter_lib(str(lp[2]), [Transform3D(Basis(Vector3.UP, float(lp[1])), lp[0])], 48.0, 100.0, true, false)
		var lc := add_box(lp[0] + Vector3(0, 0.28, 0), Vector3(3.1, 0.56, 0.62), rock, true, float(lp[1]))
		lc.visible = false
	for bp in [[Vector3(-6.5, 0, -112), 0.5, 0.85], [Vector3(-7.9, 0, -113.6), 0.2, 1.25]]:
		_scatter_lib("wave2/boulder_cluster_mossy", [Transform3D(Basis(Vector3.UP, float(bp[1])).scaled(Vector3.ONE * float(bp[2])), bp[0])], 48.0, 100.0, true, false)
		var bc := add_box(bp[0] + Vector3(0, 0.55 * float(bp[2]), 0), Vector3(1.5, 1.1 * float(bp[2]), 1.4), rock, true, float(bp[1]))
		bc.visible = false
	# gentle terrain variation: low walkable rises away from the path and landmarks
	var ground: Material = terrain_mat
	for m in [[Vector3(-13, 0, 4), 5.5, 0.7], [Vector3(4.8, 0, -22), 2.6, 0.4], [Vector3(-12, 0, -60), 6.0, 0.9], [Vector3(-16, 0, -80), 4.5, 0.6], [Vector3(-12, 0, -104), 4.5, 0.7], [Vector3(-12, 0, -128), 5.0, 0.7], [Vector3(-11, 0, -164), 5.0, 0.6], [Vector3(11, 0, -160), 4.5, 0.5]]:
		add_mound(m[0], m[1], m[2], ground)


func _collect_shard(p: Player) -> void:
	GameState.set_flag("ember_shard_1")
	_shard.visible = false
	_shard_light.visible = false
	p.heal(p.max_hp)
	p.heat = 0.0
	Combat.spawn_burst(self, SHARD_POS + Vector3(0, 0.8, 0), Color(1.0, 0.55, 0.2), 24, 3.0)
	UI.toast("Found an Ember Shard - fully healed. (1 of ? hidden shards)")


func _process_shard(delta: float) -> void:
	if _shard != null and _shard.visible:
		_shard.rotation.y += delta * 1.6
		_shard.position.y = SHARD_POS.y + 0.6 + sin(_time * 2.0) * 0.1


func _build_stream() -> void:
	var water := mat("water", Color(0.1, 0.24, 0.3, 0.82), 0.08, Color(0.15, 0.5, 0.55), 0.25, 0.2)
	for i in STREAM.size() - 1:
		add_strip(STREAM[i], STREAM[i + 1], 2.4, water, 0.005)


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
	# Poly Haven CC0 photo-scanned rocks (mossy sets, a boulder, field stones); some half-sunk into the ground.
	var rocks := [["rocks/rock_moss_set_01", 1.0, 1.6], ["rocks/rock_moss_set_02", 1.0, 1.6], ["rocks/boulder_01", 0.8, 1.5], ["rocks/rock_07", 1.2, 2.4], ["rocks/rock_09", 1.2, 2.4], ["rocks/stone_01", 1.5, 3.0]]
	var placed := 0
	tries = 0
	while placed < 30 and tries < 400:
		tries += 1
		var p := Vector3(rng.randf_range(-20.0, 20.0), 0, rng.randf_range(10.0, -170.0))
		if not _clear_of_landmarks(p):
			continue
		var r: Array = rocks[rng.randi() % rocks.size()]
		var s := rng.randf_range(r[1], r[2])
		var node := add_prop(LIB + str(r[0]) + ".glb", p + Vector3(0, -0.12 * s, 0), s, rng.randf() * TAU, 0.45 * s, 1.2 * s, null)
		if node == null:
			add_prop(KENNEY + "rock_largeA.glb", p, 2.5, rng.randf() * TAU, 1.1, 5.0, ENV.m("rock"))
		placed += 1
	var fungus_spots := [Vector3(-4, 0, 1), Vector3(4.5, 0, -6), Vector3(-6, 0, -20), Vector3(5, 0, -33), Vector3(-9, 0, -52), Vector3(7, 0, -62), Vector3(-7, 0, -80), Vector3(5, 0, -108), Vector3(-6, 0, -138), Vector3(6, 0, -158)]
	for p in fungus_spots:
		_crystal_cluster(p, rng, rng.randf_range(0.5, 0.9))
	for i in 3:
		add_omni(fungus_spots[i * 3] + Vector3(0, 0.6, 0), Color(0.3, 1.0, 0.85), 0.8, 5.0)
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
			lst.append((xf as Transform3D).scaled_local(Vector3.ONE * 0.75))
		_scatter_lib(shrub_lib[bi % 2], lst, 40.0, 80.0, true, false)
		bi += 1
	var mr: Array = []
	for k in moss_rocks:
		for xf in moss_rocks[k]:
			mr.append((xf as Transform3D).scaled_local(Vector3.ONE * 0.6))
	_scatter_lib("rocks/rock_moss_set_02", mr, 40.0, 90.0, true, false)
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
	var rock_m := ENV.m("rock")
	var st2: Array = []
	for xf in stumps:
		st2.append((xf as Transform3D).scaled_local(Vector3.ONE * 0.6))
	_scatter_lib("props/tree_stump_01", st2, 48.0, 90.0, true, false)
	var log_buckets := [[], [], [], []]
	var log_models := ["wave2/log_dry_bark", "wave2/log_hollow_split", "wave2/log_ember_charred", "wave2/log_light_moss"]
	for li in logs.size():
		var lt: Transform3D = logs[li]
		log_buckets[li % 4].append(Transform3D(lt.basis.scaled(Vector3.ONE * 0.65), lt.origin))
	for bi2 in 4:
		_scatter_lib(log_models[bi2], log_buckets[bi2], 48.0, 100.0, true, false)
	for xf in logs:
		var t: Transform3D = xf
		var sc := t.basis.get_scale().x
		var col := add_box(t.origin + Vector3(0, 0.3 * sc, 0), Vector3(0.75 * sc, 0.6 * sc, 2.5 * sc), rock_m, true, t.basis.get_euler().y)
		col.visible = false
	for xf in stumps:
		var t2: Transform3D = xf
		var sc2 := t2.basis.get_scale().x
		var col2 := add_cyl(t2.origin + Vector3(0, 0.3 * sc2, 0), 0.45 * sc2, 0.6 * sc2, rock_m, true, 8)
		col2.visible = false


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
		if c.r > 0.3 or c.b > 0.45 or c.a > 0.75 or in_circle:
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
	GrassKit.place(self, grass)
	_scatter_lib("foliage/fern_02", ferns, 30.0, 45.0, false, false)
	_scatter_lib("foliage/periwinkle_plant", flowers, 24.0, 35.0, false, true)
	_scatter_lib("foliage/nettle_plant", nettles, 24.0, 35.0, false, true)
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
		var ds3 := _dist_to_polyline(p3, STREAM)
		if ds3 > 1.2 and ds3 < 3.4:
			reeds.append(Transform3D(Basis(Vector3.UP, y3).scaled(Vector3.ONE * rng.randf_range(0.8, 1.35)), p3))
			continue
		if _dist_to_polyline(p3, PATH) < 3.6 or Vector2(p3.x - CIRCLE_CENTER.x, p3.z - CIRCLE_CENTER.z).length() < 11.5:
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
	_scatter_lib("wave2/sylvan_reed_clump", reeds, 32.0, 55.0, false, false)
	_scatter_lib("wave2/ashen_bramble_patch", brambles, 36.0, 60.0, false, false)
	_scatter_lib("wave2/twilight_wildflower_tuft", wildf, 28.0, 42.0, false, true)
	_scatter_lib("wave2/glowing_ley_flora", glow_flora, 32.0, 55.0, false, false)
	_scatter_lib("wave2/ley_crystal_cluster", crystals, 40.0, 70.0, true, false)
	_build_micro_life(rng)


func _scatter_lib(rel: String, xforms: Array, chunk: float, vis_end: float, shadows: bool, hq: bool) -> void:
	var path := LIB + rel + ".glb"
	if xforms.is_empty() or not ResourceLoader.exists(path):
		return
	ENV.scatter(self, path, xforms, {}, chunk, vis_end, shadows, "hq_detail" if hq else "")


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
	antler.emission_energy_multiplier = 2.4
	var sheen := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode blend_add, unshaded, cull_back;\nuniform vec3 col : source_color = vec3(0.2, 0.8, 0.75);\nvoid fragment() { float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0); ALBEDO = col * f * (0.7 + 0.3 * sin(TIME * 2.0)); }"
	sheen.shader = sh
	var herds := [Vector3(14, 0, -30), Vector3(-14, 0, -74), Vector3(13, 0, -128), Vector3(-13, 0, -150)]
	var n := 0
	for i in herds.size():
		var c: Vector3 = herds[i]
		var members := [["Stag", 2.6], ["Deer", 1.9], ["Deer", 1.7]] if i % 2 == 0 else [["Deer", 1.9], ["Stag", 2.4]]
		for m in members:
			var off := Vector3(randf_range(-3.0, 3.0), 0, randf_range(-3.0, 3.0))
			var w: Node3D = WILD.make(CREATURES + str(m[0]) + ".glb", c + off, float(m[1]), 100 + n)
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
		var f: Node3D = WILD.make(CREATURES + "Fox.glb", c, 0.8, 300 + n)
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
		if not arch_done:
			arch_done = true
			add_cyl(c + Vector3(-1.6, 2.2, 0), 0.42, 4.4, rock_m, true, 10)
			add_cyl(c + Vector3(1.6, 2.2, 0), 0.42, 4.4, rock_m, true, 10)
			add_box(c + Vector3(0, 4.65, 0), Vector3(4.2, 0.55, 0.9), rock_m, true)
			continue
		for i in rng.randi_range(3, 5):
			var a := rng.randf() * TAU
			var p: Vector3 = c + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.5, 3.2)
			var h := rng.randf_range(0.8, 3.6)
			add_cyl(p + Vector3(0, h * 0.5, 0), rng.randf_range(0.32, 0.48), h, rock_m, true, 10)
		for i in 3:
			var a2 := rng.randf() * TAU
			var p2: Vector3 = c + Vector3(cos(a2), 0, sin(a2)) * rng.randf_range(1.0, 3.5)
			var b := add_box(p2 + Vector3(0, 0.3, 0), Vector3(rng.randf_range(0.7, 1.5), rng.randf_range(0.4, 0.7), rng.randf_range(0.6, 1.2)), rock_m, true, rng.randf() * TAU)
			b.rotation.z = rng.randf_range(-0.2, 0.2)


func _build_stone_circle() -> void:
	var stone := ENV.m("rock")
	var floor_m := mat("circle_floor", Color(0.14, 0.14, 0.15), 1.0)
	var scorched := mat("scorched", Color(0.05, 0.04, 0.035), 1.0, Color(1.0, 0.35, 0.08), 0.12)
	add_cyl(CIRCLE_CENTER + Vector3(0, 0.03, 0), 10.5, 0.06, floor_m, false, 32)
	for i in 5:
		var a := -PI * 0.5 + i * TAU / 5.0
		var p := CIRCLE_CENTER + Vector3(cos(a), 0, sin(a)) * 8.0
		var to_c := CIRCLE_CENTER - p
		var face := atan2(-to_c.x, -to_c.z)
		if i == 0:
			add_cyl(p + Vector3(0, 0.6, 0), 1.5, 1.2, scorched, true, 10)
			add_box(p + Vector3(0, 1.21, 0), Vector3(0.12, 0.03, 2.6), mat("crack", Color(0.9, 0.3, 0.05), 1.0, Color(1.0, 0.4, 0.1), 2.5), false, 0.6)
			add_box(p + Vector3(0.4, 1.21, 0.3), Vector3(0.08, 0.03, 1.2), mat("crack", Color.BLACK), false, -0.4)
			add_embers(p + Vector3(0, 1.4, 0), Vector3(1.0, 0.2, 1.0), Color(1.0, 0.5, 0.15), 22)
			_ember_light = add_omni(p + Vector3(0, 1.8, 0), Color(1.0, 0.45, 0.15), 1.2, 7.0)
			add_interactable(p, "Examine the empty pedestal", 3.2, _on_pedestal)
		else:
			add_cyl(p + Vector3(0, 0.6, 0), 1.5, 1.2, stone, true, 10)
			_build_dragon(p + Vector3(0, 1.2, 0), face, stone)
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


func _build_ley_veins() -> void:
	_vein_mat = mat("vein", Color(0.15, 0.6, 0.6), 0.5, Color(0.2, 0.95, 0.9), 1.4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var p := Vector3(-14, 0, -50)
	for i in 14:
		var q := p + Vector3(rng.randf_range(1.5, 3.5), 0, rng.randf_range(-1.5, -3.0))
		add_strip(p, q, 0.12, _vein_mat, 0.01)
		p = q
	p = Vector3(16, 0, -52)
	for i in 12:
		var q := p + Vector3(rng.randf_range(-3.5, -1.5), 0, rng.randf_range(-1.5, -3.0))
		add_strip(p, q, 0.12, _vein_mat, 0.01)
		p = q


func _build_surge_site() -> void:
	_crystal_mat = mat("crystal", Color(0.35, 0.6, 0.95), 0.15, Color(0.3, 0.6, 1.0), 1.8)
	var main := add_cyl(CRYSTAL_POS + Vector3(0, 1.3, 0), 0.45, 2.6, _crystal_mat, true, 6, 0.08)
	main.rotation.z = 0.12
	add_cyl(CRYSTAL_POS + Vector3(0.5, 0.8, 0.3), 0.28, 1.6, _crystal_mat, false, 6, 0.05)
	add_cyl(CRYSTAL_POS + Vector3(-0.3, 0.7, 0.45), 0.22, 1.4, _crystal_mat, false, 6, 0.04)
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
	_cage_body.position = AERYN_POS + Vector3(0, 1.5, 0)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 1.8
	sh.height = 3.0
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
	_branch_prop = add_prop(KENNEY + "log.glb", BRANCH_POS, 1.5, 0.7, 0.0, 0.0, wet)
	_branch_interact = add_interactable(BRANCH_POS, "Take the waterlogged branch", 2.4, _on_branch)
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
			var base := Vector3(x, 0, z)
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
		c.position = p
		add_child(c)


func _is_testbed_free_roam() -> bool:
	return TESTBED_SKIP_QUEST and not OS.get_cmdline_user_args().has("--smoke")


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
		_ember_light.light_energy = 6.0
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
	_stuck_branch = add_prop(KENNEY + "log.glb", CRYSTAL_POS + Vector3(1.1, 0.25, 0.2), 1.5, 0.3, 0.0, 0.0, mat("wet_wood", Color.BLACK))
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
		_surge_light.light_energy = (3.2 * flick) if surge_spiking else 0.5
		_crystal_mat.emission_energy_multiplier = (2.2 * flick) if surge_spiking else 0.6
		for a in _arcs:
			a.visible = surge_spiking and randf() < 0.8
	else:
		surge_spiking = false
	if _ember_light != null:
		_ember_light.light_energy = lerpf(_ember_light.light_energy, 1.1 + 0.35 * sin(_time * 9.0) * sin(_time * 3.7), 0.08)
	if _vein_mat != null:
		_vein_mat.emission_energy_multiplier = 1.2 + 0.6 * sin(_time * 2.0)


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
	cm.roughness = 0.08
	cm.metallic = 0.1
	cm.rim_enabled = true
	cm.rim = 0.8
	cm.emission_enabled = true
	cm.emission = Color(0.25, 0.8, 1.0)
	cm.emission_energy_multiplier = 1.6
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
