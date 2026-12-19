class_name ChapterBase
extends Node3D
## Shared chapter scaffolding. A chapter script extends this and overrides:
##   build_level()   - environment, geometry, props, triggers, story actors
##   restore_state() - re-apply story flags after Continue / respawn-at-load
##   begin()         - opening beat (dialogue, objective)
## Helpers: environment, primitives with collision, Kenney props, triggers, interactables,
## checkpoints + autosave, companions, enemies, encounters, objective beacon.

const SKY_SHADER := preload("res://shaders/ashen_sky.gdshader")
const GROUND_SHADER := preload("res://shaders/ash_ground.gdshader")
const BARK_SHADER := preload("res://shaders/glow_bark.gdshader")
const ENV := preload("res://world/env_kit.gd")
const NATURE := "res://assets/nature_q/"
## Quaternius CC0 nature-pack trees with a pick weight.
const TREE_VARIANTS := [["CommonTree_1", 3], ["CommonTree_2", 3], ["CommonTree_3", 2], ["CommonTree_4", 2], ["CommonTree_5", 2], ["PineTree_1", 2], ["PineTree_2", 2], ["PineTree_3", 2], ["CommonTree_Dead_1", 1], ["CommonTree_Dead_3", 1], ["Willow_Dead_1", 1]]

var chapter_id: String = ""
var player: Player = null
var camera_rig: CameraRig = null
var companions: Dictionary = {}
var checkpoints: Dictionary = {}
var char_db: Dictionary = {}
var world_env: WorldEnvironment = null
var moon_light: DirectionalLight3D = null
var dusk_light: DirectionalLight3D = null
var sky_mat: ShaderMaterial = null
var beacon: Node3D = null
var _mat_cache: Dictionary = {}
var _leaving: bool = false


func _ready() -> void:
	GameState.chapter = self
	char_db = load_json("res://data/characters.json")
	var info: Dictionary = SceneRouter.chapter_info(chapter_id)
	var dlg := str(info.get("dialogue", ""))
	if dlg != "":
		Dialogue.load_file(dlg)
	UI.clear_party()
	UI.set_objective("")
	register_checkpoint("start", Vector3.ZERO, 0.0)
	build_level()
	GameState.apply_graphics()
	_spawn_player()
	_build_beacon()
	restore_state()
	Dialogue.line_shown.connect(_on_dialogue_line)
	UI.set_hud_visible(true)
	call_deferred("begin")


func _exit_tree() -> void:
	if GameState.chapter == self:
		GameState.chapter = null


# ---------- virtuals ----------
func build_level() -> void:
	pass


func restore_state() -> void:
	pass


func begin() -> void:
	pass


func on_player_respawned() -> void:
	pass


## Headless smoke test hook: drive the chapter start to finish.
func debug_playthrough() -> void:
	await get_tree().process_frame


# ---------- data ----------
static func load_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed
	push_error("ChapterBase: bad JSON " + path)
	return {}


func char_cfg(id: String) -> Dictionary:
	var v: Variant = char_db.get(id, {})
	return v if v is Dictionary else {}


# ---------- environment ----------
func setup_environment(p: Dictionary) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = SKY_SHADER
	for k in ["top_color", "mid_color", "horizon_color", "glow_color", "ground_color", "sun_dir", "moon1_dir", "moon2_dir", "cloud_dark", "cloud_lit", "glow_strength"]:
		if p.has(k):
			sky_mat.set_shader_parameter(k, p[k])
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = p.get("ambient", Color(0.34, 0.38, 0.55))
	env.ambient_light_energy = float(p.get("ambient_energy", 0.85))
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY  # wet ground and puddles mirror the twilight sky
	# cinematic grade: filmic ACES curve, gentle contrast and saturation lift
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = float(p.get("exposure", 1.05))
	env.tonemap_white = float(p.get("white", 4.5))
	env.adjustment_enabled = true
	env.adjustment_contrast = float(p.get("contrast", 1.06))
	env.adjustment_saturation = float(p.get("saturation", 1.12))
	env.fog_enabled = true
	env.fog_light_color = p.get("fog_color", Color(0.26, 0.27, 0.4))
	env.fog_density = float(p.get("fog_density", 0.018))
	env.fog_sky_affect = 0.15
	env.fog_sun_scatter = float(p.get("fog_sun_scatter", 0.25))
	env.fog_height = float(p.get("fog_height", 0.8))
	env.fog_height_density = float(p.get("fog_height_density", 0.1))
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 0.9
	world_env = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	# key light: the larger moon, cool, with shadows (off on Low)
	moon_light = DirectionalLight3D.new()
	moon_light.light_color = p.get("moon_color", Color(0.72, 0.8, 1.0))
	moon_light.light_energy = float(p.get("moon_energy", 0.9))
	moon_light.shadow_enabled = true
	moon_light.shadow_blur = 1.5
	moon_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	moon_light.directional_shadow_max_distance = 45.0
	add_child(moon_light)
	var md: Vector3 = p.get("moon1_dir", Vector3(0.62, 0.55, -0.56))
	moon_light.look_at_from_position(Vector3.ZERO, -md.normalized(), Vector3.UP)
	# warm rim: afterglow from the set sun, low on the horizon, no shadows
	dusk_light = DirectionalLight3D.new()
	dusk_light.light_color = p.get("dusk_color", Color(1.0, 0.6, 0.38))
	dusk_light.light_energy = float(p.get("dusk_energy", 0.45))
	dusk_light.shadow_enabled = false
	dusk_light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(dusk_light)
	var sd: Vector3 = p.get("sun_dir", Vector3(-0.15, -0.05, -1.0))
	var ld := Vector3(sd.x, 0.18, sd.z).normalized()
	dusk_light.look_at_from_position(Vector3.ZERO, -ld, Vector3.UP)
	moon_light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY


# ---------- materials / primitives ----------
func mat(key: String, col: Color, rough: float = 0.9, emis: Color = Color.BLACK, emis_e: float = 0.0, metal: float = 0.0) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emis_e > 0.0:
		m.emission_enabled = true
		m.emission = emis
		m.emission_energy_multiplier = emis_e
	if col.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_cache[key] = m
	return m


func _static_for(node: Node3D, shape: Shape3D, offset: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = Actor.LAYER_WORLD
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = offset
	sb.add_child(cs)
	node.add_child(sb)
	return sb


func add_box(pos: Vector3, box_size: Vector3, m: Material, collide: bool = true, rot_y: float = 0.0, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box_size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.rotation.y = rot_y
	(parent if parent != null else self).add_child(mi)
	if collide:
		var sh := BoxShape3D.new()
		sh.size = box_size
		_static_for(mi, sh)
	return mi


func add_cyl(pos: Vector3, r: float, h: float, m: Material, collide: bool = true, sides: int = 12, top_r: float = -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r if top_r < 0.0 else top_r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = sides
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	add_child(mi)
	if collide:
		var sh := CylinderShape3D.new()
		sh.radius = r
		sh.height = h
		_static_for(mi, sh)
	return mi


## A gentle, walkable rise in the ground (truncated cone with convex collision; side slope stays well under 45 deg).
func add_mound(pos: Vector3, r: float, h: float, m: Material, top_r: float = -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.bottom_radius = r
	cm.top_radius = r * 0.55 if top_r < 0.0 else top_r
	cm.height = h
	cm.radial_segments = 18
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos + Vector3(0, h * 0.5 - 0.02, 0)
	add_child(mi)
	_static_for(mi, cm.create_convex_shape())
	return mi


func add_wall(pos: Vector3, box_size: Vector3) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = Actor.LAYER_WORLD
	sb.collision_mask = 0
	sb.position = pos
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = box_size
	cs.shape = sh
	sb.add_child(cs)
	add_child(sb)


func add_strip(a: Vector3, b: Vector3, width: float, m: Material, y: float = 0.0) -> MeshInstance3D:
	var d := b - a
	d.y = 0.0
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width, 0.04, d.length() + width * 0.5)
	mi.mesh = bm
	mi.material_override = m
	mi.position = (a + b) * 0.5 + Vector3(0, y, 0)
	mi.rotation.y = atan2(d.x, d.z)
	add_child(mi)
	return mi


func add_beam(a: Vector3, b: Vector3, thickness: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(thickness, thickness, a.distance_to(b))
	mi.mesh = bm
	mi.material_override = m
	add_child(mi)
	mi.global_position = (a + b) * 0.5
	if absf((b - a).normalized().dot(Vector3.UP)) < 0.99:
		mi.look_at(b, Vector3.UP)
	return mi


func add_prop(path: String, pos: Vector3, scl: float = 1.0, rot_y: float = 0.0, collide_r: float = 0.0, collide_h: float = 2.0, override: Material = null) -> Node3D:
	if not ResourceLoader.exists(path):
		push_warning("missing prop " + path)
		return null
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var n := ps.instantiate() as Node3D
	n.position = pos
	n.scale = Vector3.ONE * scl
	n.rotation.y = rot_y
	add_child(n)
	if override != null:
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = override
	if collide_r > 0.0:
		var sb := StaticBody3D.new()
		sb.collision_layer = Actor.LAYER_WORLD
		sb.collision_mask = 0
		sb.position = pos + Vector3(0, collide_h * 0.5, 0)
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = collide_r
		sh.height = collide_h
		cs.shape = sh
		sb.add_child(cs)
		add_child(sb)
	return n


func add_omni(pos: Vector3, col: Color, energy: float, rng: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.position = pos
	add_child(l)
	return l


func add_embers(pos: Vector3, extents: Vector3, col: Color, amount: int = 24) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 2.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.direction = Vector3.UP
	p.spread = 25.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.9
	p.gravity = Vector3(0, 0.25, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var sm := SphereMesh.new()
	sm.radius = 0.03
	sm.height = 0.06
	sm.radial_segments = 4
	sm.rings = 2
	sm.material = Combat.unshaded(col)
	p.mesh = sm
	p.position = pos
	add_child(p)
	return p


## Trees (Quaternius CC0 models, glowing triplanar bark) drawn as chunked MultiMeshes + one collision body.
## points: Array of Vector4(x, z, scale, yaw). canopy_col is kept for API compatibility.
## Realistic CC0 trees (Poly Haven via assets_lib + tools/blender/tree_cards.py): [name, weight, min height, max height].
const R_TREES := [["tree_small_02", 5, 8.0, 11.5], ["jacaranda_tree", 3, 11.0, 14.5], ["fir_sapling", 2, 4.2, 6.2], ["island_tree_02", 1, 5.5, 7.0]]


func add_forest(points: Array, _canopy_col: Color = Color.BLACK) -> void:
	if points.is_empty():
		return
	var variants: Array = []
	var total := 0
	for v in R_TREES:
		if ResourceLoader.exists(TreeKit.ROOT + v[0] + "/" + v[0] + ".glb"):
			variants.append(v)
			total += int(v[1])
	var body := StaticBody3D.new()
	body.collision_layer = Actor.LAYER_WORLD
	body.collision_mask = 0
	add_child(body)
	var groups: Dictionary = {}
	for i in points.size():
		var pt: Vector4 = points[i]  # x, z, scale, yaw
		var hv := absi(hash(Vector2i(int(pt.x * 10.0), int(pt.y * 10.0))))
		var pick := hv % maxi(total, 1)
		var v: Array = variants[0]
		for vv in variants:
			pick -= int(vv[1])
			if pick < 0:
				v = vv
				break
		var info := TreeKit.load_tree(v[0])
		var target := lerpf(v[2], v[3], clampf((pt.z - 0.7) / 0.65, 0.0, 1.0)) * (0.92 + float(hv % 9) * 0.02)
		var k := target / maxf(float(info["h"]), 0.1)
		if not groups.has(v[0]):
			groups[v[0]] = []
		groups[v[0]].append(Transform3D(Basis(Vector3.UP, pt.w).scaled(Vector3(k, k, k)), Vector3(pt.x, -0.05, pt.y)))
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.35 * pt.z
		sh.height = 6.0 * pt.z
		cs.shape = sh
		cs.position = Vector3(pt.x, 3.0 * pt.z, pt.y)
		body.add_child(cs)
	for tname in groups:
		TreeKit.scatter(self, tname, groups[tname])


## Scatter a nature-pack prop as chunked MultiMeshes. hq=true hides it on the Low graphics setting.
func scatter_props(prop: String, xforms: Array, remap: Dictionary = {}, chunk: float = 32.0, vis_end: float = 0.0, shadows: bool = true, hq: bool = false) -> void:
	ENV.scatter(self, NATURE + prop + ".glb", xforms, remap, chunk, vis_end, shadows, "hq_detail" if hq else "")


# ---------- triggers / interactables ----------
func add_trigger(pos: Vector3, box_size: Vector3, cb: Callable, once: bool = true) -> Area3D:
	var a := Area3D.new()
	a.collision_layer = 0
	a.collision_mask = Actor.LAYER_PARTY
	a.monitorable = false
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = box_size
	cs.shape = bs
	a.add_child(cs)
	a.position = pos
	add_child(a)
	a.body_entered.connect(_on_trigger_body.bind(a, cb, once))
	return a


func _on_trigger_body(body: Node3D, area: Area3D, cb: Callable, once: bool) -> void:
	if body != player or player.dead or _leaving:
		return
	if once:
		area.set_deferred("monitoring", false)
	cb.call()


func add_interactable(pos: Vector3, prompt: String, radius: float, cb: Callable) -> Interactable:
	var it := Interactable.new()
	it.prompt = prompt
	it.radius = radius
	it.position = pos
	add_child(it)
	it.interacted.connect(cb)
	return it


# ---------- objectives ----------
func _build_beacon() -> void:
	beacon = Node3D.new()
	add_child(beacon)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 0.35
	cm.height = 24.0
	cm.radial_segments = 8
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = Combat.unshaded(Color(1.0, 0.6, 0.25, 0.22), true)
	mi.position.y = 12.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beacon.add_child(mi)
	beacon.visible = false


func set_objective(text: String, pos: Variant = null) -> void:
	UI.set_objective(text)
	if pos is Vector3:
		beacon.position = pos
		beacon.visible = true
	else:
		beacon.visible = false


# ---------- player / checkpoints / saving ----------
func register_checkpoint(id: String, pos: Vector3, yaw: float) -> void:
	checkpoints[id] = Transform3D(Basis(Vector3.UP, yaw), pos)


func _spawn_player() -> void:
	player = Player.new()
	player.name = "Gabriel"
	player.setup_actor("gabriel", char_cfg("gabriel"))
	var cp := GameState.checkpoint_id
	if not checkpoints.has(cp):
		cp = "start"
	player.transform = checkpoints[cp]
	add_child(player)
	camera_rig = CameraRig.new()
	camera_rig.name = "CameraRig"
	add_child(camera_rig)
	player.camera_rig = camera_rig
	camera_rig.set_target(player)


func reach_checkpoint(id: String, announce: bool = true) -> void:
	GameState.checkpoint_id = id
	autosave()
	if announce:
		UI.toast("Checkpoint - game saved")


func autosave() -> void:
	GameState.chapter_id = chapter_id
	SaveManager.save_slot(1, GameState.to_save_dict())


func place_party_near_player() -> void:
	var i := 0
	for id in companions.keys():
		var c: Companion = companions[id]
		if c.active:
			c.global_position = player.global_position + player.global_basis * Vector3(-1.5 + i * 1.5, 0.1, 2.2)
			c.rotation.y = player.rotation.y
			i += 1


func respawn_player() -> void:
	var cp := GameState.checkpoint_id
	if not checkpoints.has(cp):
		cp = "start"
	player.revive_at(checkpoints[cp])
	for id in companions.keys():
		var c: Companion = companions[id]
		if c.active:
			if c.dead:
				c.revive()
			c.hp = c.max_hp
			c.hp_changed.emit(c.hp, c.max_hp)
	place_party_near_player()
	for n in get_tree().get_nodes_in_group("enemies"):
		if n is EnemyBase:
			(n as EnemyBase).reset_to_home()
	on_player_respawned()


func complete_chapter(next_id: String) -> void:
	if _leaving:
		return
	_leaving = true
	GameState.set_flag(chapter_id + "_complete")
	GameState.chapter_id = next_id
	GameState.checkpoint_id = ""
	SaveManager.save_slot(1, GameState.to_save_dict())
	UI.show_title_card("Chapter complete", str(SceneRouter.chapter_info(chapter_id).get("title", "")))
	get_tree().create_timer(2.6).timeout.connect(_go_next.bind(next_id))


func _go_next(next_id: String) -> void:
	if next_id == "":
		SceneRouter.go_to_menu()
	else:
		SceneRouter.go_to_chapter(next_id)


# ---------- actors ----------
func spawn_companion(id: String, pos: Vector3, yaw: float, join: bool) -> Companion:
	if companions.has(id):
		return companions[id]
	var cfg := char_cfg(id)
	var c := Companion.new()
	c.name = id.capitalize()
	c.setup_actor(id, cfg)
	var ai: Variant = cfg.get("ai", {})
	if ai is Dictionary:
		c.configure_ai(ai)
	c.position = pos
	c.rotation.y = yaw
	add_child(c)
	companions[id] = c
	if join:
		join_party(id)
	return c


func join_party(id: String) -> void:
	if not companions.has(id):
		return
	var c: Companion = companions[id]
	if c.active:
		return
	c.set_active(true)
	UI.register_party_member(c)


func spawn_enemy(kind: String, pos: Vector3) -> EnemyBase:
	var e: EnemyBase = null
	match kind:
		"ley_wyrmling":
			e = LeyWyrmling.new()
		"voltstalker_sentinel":
			e = VoltstalkerSentinel.new()
		_:
			push_error("unknown enemy " + kind)
			return null
	e.name = kind.capitalize().replace(" ", "")
	e.setup_actor(kind, char_cfg(kind))
	e.position = pos
	add_child(e)
	return e


## spawns: [[kind, Vector3], ...]. on_clear is called once every spawned enemy is defeated.
func start_encounter(spawns: Array, on_clear: Callable) -> Array:
	var enc := {"left": 0, "cb": on_clear}
	var out: Array = []
	for s in spawns:
		var e := spawn_enemy(str(s[0]), s[1])
		if e == null:
			continue
		e.awake = true
		enc["left"] = int(enc["left"]) + 1
		e.defeated.connect(_on_encounter_enemy_defeated.bind(enc))
		out.append(e)
	return out


func _on_encounter_enemy_defeated(_e: EnemyBase, enc: Dictionary) -> void:
	enc["left"] = int(enc["left"]) - 1
	if int(enc["left"]) <= 0:
		var cb: Callable = enc["cb"]
		if cb.is_valid():
			cb.call()


# ---------- dialogue camera ----------
func _on_dialogue_line(line: Dictionary) -> void:
	var key := str(line.get("speaker", "")).to_lower()
	if companions.has(key) and camera_rig != null:
		var c: Companion = companions[key]
		camera_rig.look_toward(c.global_position)


# ---------- debug helpers ----------
func dbg_teleport(p: Vector3) -> void:
	player.global_position = p
	player.velocity = Vector3.ZERO
	camera_rig.snap()


func dbg_wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func dbg_wait_flag(flag: String, timeout: float) -> void:
	var t := 0.0
	while not GameState.has_flag(flag) and t < timeout:
		await get_tree().create_timer(0.2).timeout
		t += 0.2
	while Dialogue.active and t < timeout:
		await get_tree().create_timer(0.2).timeout
		t += 0.2


func dbg_kill_all() -> void:
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as Actor
		if e != null and not e.dead:
			e.die()
