class_name CharacterVisual
extends Node3D
## SWAP-IN POINT for character art.
##
## Every Actor owns one CharacterVisual child. It is configured from res://data/characters.json:
##   "model":      "" -> greybox placeholder (capsule humanoid / wyrm / sentinel)
##                 "res://assets/characters/gabriel/gabriel.glb" -> instance that scene instead
##   "scale", "yaw_offset" (degrees, glTF characters usually face +Z so 180 is the default)
##   "anims":      logical state -> clip name, e.g. {"idle": "Idle", "run": "Run", "attack": "Attack"}
## Gameplay code only ever calls play("idle"|"run"|"attack"|"cast"|"dodge"|"death").
## With a .glb the first AnimationPlayer found inside the model is driven (exact name match,
## then a case-insensitive suffix match so "Armature|Run" also works). On placeholders
## the AnimationPlayer hook is a no-op and a tiny procedural swing/bob is used instead.

var model_scene: String = ""
var placeholder_color: Color = Color(0.6, 0.6, 0.6)
var placeholder_shape: String = "humanoid"
var accent: String = ""
var height: float = 1.8
var radius: float = 0.35
var model_scale: float = 1.0
var model_yaw_offset_deg: float = 180.0
var anim_map: Dictionary = {"idle": "Idle", "run": "Run", "attack": "Attack", "cast": "Attack", "dodge": "Run", "death": ""}

var anim_player: AnimationPlayer = null
var model_root: Node3D = null
var model_y_offset: float = 0.0
## Optional "fx" config (creatures): recolour + energy rim via shaders/creature_fx.gdshader.
var fx_cfg: Dictionary = {}
var _fx_mats: Array[ShaderMaterial] = []
const CREATURE_FX := preload("res://shaders/creature_fx.gdshader")
const ENERGY_FX := preload("res://shaders/energy_serpent.gdshader")
var is_placeholder: bool = true
var _body: Node3D = null
var _weapon_pivot: Node3D = null
var _materials: Array[StandardMaterial3D] = []
var _base_colors: Array[Color] = []
var _core_mats: Array[StandardMaterial3D] = []
var _core_base: Array[float] = []
var _state: String = ""
var _flash_t: float = 0.0
var _flash_col: Color = Color.WHITE
var _alpha: float = 1.0
var _bob_t: float = 0.0
var _swing: Tween = null


static func color_from(v: Variant, fallback: Color) -> Color:
	if v is Array and (v as Array).size() >= 3:
		var a: Array = v
		return Color(float(a[0]), float(a[1]), float(a[2]), float(a[3]) if a.size() > 3 else 1.0)
	return fallback


func configure(cfg: Dictionary) -> void:
	model_scene = str(cfg.get("model", ""))
	placeholder_color = color_from(cfg.get("color", null), placeholder_color)
	placeholder_shape = str(cfg.get("shape", "humanoid"))
	accent = str(cfg.get("accent", ""))
	height = float(cfg.get("height", height))
	radius = float(cfg.get("radius", radius))
	model_scale = float(cfg.get("scale", 1.0))
	model_y_offset = float(cfg.get("y_offset", 0.0))
	fx_cfg = cfg.get("fx", {}) if cfg.get("fx", null) is Dictionary else {}
	model_yaw_offset_deg = float(cfg.get("yaw_offset", 180.0))
	var am: Variant = cfg.get("anims", null)
	if am is Dictionary:
		for k in (am as Dictionary).keys():
			anim_map[str(k)] = str(am[k])
	build()


func build() -> void:
	for c in get_children():
		c.queue_free()
	_materials.clear()
	_base_colors.clear()
	_core_mats.clear()
	_core_base.clear()
	anim_player = null
	_weapon_pivot = null
	_body = null
	model_root = null
	if model_scene != "":
		if ResourceLoader.exists(model_scene):
			var res: Resource = load(model_scene)
			if res is PackedScene:
				model_root = (res as PackedScene).instantiate() as Node3D
			if model_root != null:
				model_root.scale = Vector3.ONE * model_scale
				model_root.rotation.y = deg_to_rad(model_yaw_offset_deg)
				model_root.position.y = model_y_offset
				add_child(model_root)
				AdrenoSanitizer.sanitize_tree(model_root)
				anim_player = _find_anim_player(model_root)
				if anim_player != null:
					for st in ["idle", "run"]:
						var cn := _resolve_anim(st)
						if cn != "":
							anim_player.get_animation(cn).loop_mode = Animation.LOOP_LINEAR
				if not fx_cfg.is_empty():
					_apply_fx(model_root)
				is_placeholder = false
				play("idle")
				return
		push_warning("CharacterVisual: could not load '%s', using placeholder" % model_scene)
	is_placeholder = true
	_body = Node3D.new()
	_body.name = "Placeholder"
	add_child(_body)
	match placeholder_shape:
		"wyrm":
			_build_wyrm()
		"sentinel":
			_build_sentinel()
		_:
			_build_humanoid()


func _find_anim_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _find_anim_player(c)
		if r != null:
			return r
	return null


func _resolve_anim(state: String) -> String:
	if anim_player == null:
		return ""
	var wanted := str(anim_map.get(state, ""))
	if wanted == "":
		return ""
	if anim_player.has_animation(wanted):
		return wanted
	for n in anim_player.get_animation_list():
		if str(n).to_lower().ends_with(wanted.to_lower()):
			return str(n)
	return ""


## The one animation entry point used by gameplay code.
func play(state: String, speed: float = 1.0) -> void:
	if anim_player != null:
		var clip := _resolve_anim(state)
		if clip != "":
			if anim_player.current_animation != clip:
				anim_player.play(clip, 0.15, speed)
			elif state == "attack" or state == "cast":
				anim_player.seek(0.0, true)
		_state = state
		return
	# Placeholder fallback (no AnimationPlayer): procedural swing.
	if (state == "attack" or state == "cast") and _weapon_pivot != null:
		if _swing:
			_swing.kill()
		_weapon_pivot.rotation.x = 1.3
		_swing = create_tween()
		_swing.tween_property(_weapon_pivot, "rotation:x", -1.0, 0.16)
		_swing.tween_property(_weapon_pivot, "rotation:x", -0.5, 0.2)
	_state = state


func flash(col: Color = Color.WHITE) -> void:
	_flash_t = 0.12
	_flash_col = col
	for m in _fx_mats:
		m.set_shader_parameter("flash_color", col)


func _fx_color(key: String, def: Color) -> Color:
	var v: Variant = fx_cfg.get(key, null)
	if v is Array and (v as Array).size() >= 3:
		return Color(float(v[0]), float(v[1]), float(v[2]))
	return def


## Swap every surface of the model for a creature_fx ShaderMaterial that keeps the original albedo/texture.
## fx keys: tint, energy (rgb), recolor, rim, bands, metal, rough, eyes (list of material names that glow).
func _apply_fx(root: Node) -> void:
	_fx_mats.clear()
	var eyes: Array = fx_cfg.get("eyes", [])
	var cache := {}
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var src: Material = mi.get_active_material(si)
			if cache.has(src):
				mi.set_surface_override_material(si, cache[src])
				continue
			var sm := ShaderMaterial.new()
			if str(fx_cfg.get("shader", "")) == "energy":
				sm.shader = ENERGY_FX
				sm.set_shader_parameter("energy", _fx_color("energy", Color(0.25, 0.7, 1.0)))
				cache[src] = sm
				_fx_mats.append(sm)
				mi.set_surface_override_material(si, sm)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				continue
			sm.shader = CREATURE_FX
			if src is BaseMaterial3D:
				var b := src as BaseMaterial3D
				sm.set_shader_parameter("albedo_color", b.albedo_color)
				if b.albedo_texture != null:
					sm.set_shader_parameter("albedo_tex", b.albedo_texture)
				if bool(fx_cfg.get("pbr", false)):
					# keep the model's own PBR look (metal plates, normal maps, glowing parts)
					if b.normal_enabled and b.normal_texture != null:
						sm.set_shader_parameter("normal_tex", b.normal_texture)
						sm.set_shader_parameter("use_normal", 1.0)
					if b.roughness_texture != null:
						sm.set_shader_parameter("rough_tex", b.roughness_texture)
					if b.emission_enabled:
						var ec := b.emission * b.emission_energy_multiplier
						sm.set_shader_parameter("emis_color", Vector3(ec.r, ec.g, ec.b))
			sm.set_shader_parameter("tint", _fx_color("tint", Color(1, 1, 1)))
			sm.set_shader_parameter("energy", _fx_color("energy", Color(0.3, 0.8, 1.0)))
			sm.set_shader_parameter("recolor", float(fx_cfg.get("recolor", 0.0)))
			sm.set_shader_parameter("rim", float(fx_cfg.get("rim", 1.2)))
			sm.set_shader_parameter("bands", float(fx_cfg.get("bands", 0.0)))
			sm.set_shader_parameter("metal", float(fx_cfg.get("metal", 0.0)))
			sm.set_shader_parameter("rough", float(fx_cfg.get("rough", 0.7)))
			if bool(fx_cfg.get("pbr", false)) and src is BaseMaterial3D:
				sm.set_shader_parameter("metal", (src as BaseMaterial3D).metallic)
				sm.set_shader_parameter("rough", (src as BaseMaterial3D).roughness)
			var nm := src.resource_name if src != null else ""
			sm.set_shader_parameter("eye", 1.0 if eyes.has(nm) else 0.0)
			cache[src] = sm
			_fx_mats.append(sm)
			mi.set_surface_override_material(si, sm)


## Death dissolve for fx creatures (energy bodies break into motes; constructs flicker out). Returns true if supported.
func dissolve_out(t: float = 0.9) -> bool:
	if _fx_mats.is_empty():
		return false
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void:
		for m in _fx_mats:
			m.set_shader_parameter("dissolve", v), 0.0, 1.0, t)
	return true


func has_clip(state: String) -> bool:
	return _resolve_anim(state) != ""


func set_alpha(a: float) -> void:
	_alpha = a
	for fm in _fx_mats:
		fm.set_shader_parameter("alpha", a)
	for i in _materials.size():
		var m := _materials[i]
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if a < 0.99 else BaseMaterial3D.TRANSPARENCY_DISABLED
		var c := _base_colors[i]
		m.albedo_color = Color(c.r, c.g, c.b, c.a * a)


func set_core_glow(k: float) -> void:
	for fm in _fx_mats:
		fm.set_shader_parameter("glow", k)
	for i in _core_mats.size():
		_core_mats[i].emission_energy_multiplier = minf(_core_base[i] * (1.0 + k * 3.0), 1.0)


func set_downed(on: bool) -> void:
	rotation.x = -PI * 0.5 if on else 0.0
	position.y = radius if on else 0.0


## Procedural jump feel (no jump clip in the glbs yet): squash > 0 squashes (landing), < 0 stretches (take-off).
var squash: float = 0.0
var air_pose: bool = false
var _squash_applied: bool = false


func pulse_squash(amount: float) -> void:
	squash = amount


func set_air(on: bool) -> void:
	if on == air_pose:
		return
	air_pose = on
	if anim_player != null:
		anim_player.speed_scale = 0.3 if on else 1.0  # slowed run clip reads as a mid-air pose


func _apply_squash(delta: float) -> void:
	if absf(squash) < 0.001 and not _squash_applied:
		return
	squash = move_toward(squash, 0.0, delta * 1.6)
	var k := Vector3(1.0 + squash * 0.5, 1.0 - squash, 1.0 + squash * 0.5)
	if model_root != null:
		model_root.scale = Vector3.ONE * model_scale * k
	elif _body != null:
		_body.scale = k
	_squash_applied = absf(squash) >= 0.001


func _process(delta: float) -> void:
	_apply_squash(delta)
	if _flash_t > 0.0:
		_flash_t -= delta
		var k := clampf(_flash_t / 0.12, 0.0, 1.0) * 0.8
		for fm in _fx_mats:
			fm.set_shader_parameter("flash", k if _flash_t > 0.0 else 0.0)
		for i in _materials.size():
			var c := _base_colors[i].lerp(_flash_col, k)
			c.a = _base_colors[i].a * _alpha
			_materials[i].albedo_color = c
	if _body != null:
		if _state == "run":
			_bob_t += delta * 11.0
			_body.position.y = absf(sin(_bob_t)) * 0.06
		else:
			_body.position.y = lerpf(_body.position.y, 0.0, 0.2)


# ---------- placeholder builders ----------
func _mat(col: Color, emis: Color = Color.BLACK, emis_e: float = 0.0, metal: float = 0.0, rough: float = 0.75, core: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metal
	m.roughness = rough
	if emis_e > 0.0:
		m.emission_enabled = true
		m.emission = emis
		m.emission_energy_multiplier = emis_e
	_materials.append(m)
	_base_colors.append(col)
	if core:
		_core_mats.append(m)
		_core_base.append(emis_e)
	return m


func _mesh(mesh: Mesh, m: Material, pos: Vector3, parent: Node3D = null, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	(parent if parent != null else _body).add_child(mi)
	return mi


func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b


func _cyl(r_top: float, r_bot: float, h: float, sides: int = 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = sides
	c.rings = 1
	return c


func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 12
	s.rings = 6
	return s


func _build_humanoid() -> void:
	var body_m := _mat(placeholder_color, Color.BLACK, 0.0, 0.0, 0.8)
	var cap := CapsuleMesh.new()
	cap.radius = radius
	cap.height = height * 0.84
	cap.radial_segments = 16
	cap.rings = 4
	_mesh(cap, body_m, Vector3(0, height * 0.42, 0))
	_mesh(_sphere(radius * 0.62), _mat(Color(0.74, 0.58, 0.47)), Vector3(0, height * 0.9, 0))
	# eye band shows facing (-Z is forward)
	_mesh(_box(Vector3(radius * 0.9, 0.07, 0.06)), _mat(Color(0.08, 0.08, 0.1)), Vector3(0, height * 0.91, -radius * 0.55))
	_weapon_pivot = Node3D.new()
	_weapon_pivot.position = Vector3(radius + 0.1, height * 0.68, 0)
	_weapon_pivot.rotation.x = -0.5
	_body.add_child(_weapon_pivot)
	match accent:
		"ember":
			# Gabriel: improvised prybar / branch held in the right hand
			_mesh(_box(Vector3(0.07, 0.07, 0.8)), _mat(Color(0.36, 0.34, 0.3), Color.BLACK, 0.0, 0.6, 0.45), Vector3(0, -0.3, -0.4), _weapon_pivot)
		"hammer":
			# Will: rune hammer, shield, Aether Gauntlet (left forearm)
			_mesh(_box(Vector3(0.06, 0.06, 0.9)), _mat(Color(0.3, 0.22, 0.15)), Vector3(0, -0.3, -0.45), _weapon_pivot)
			_mesh(_box(Vector3(0.26, 0.2, 0.34)), _mat(Color(0.45, 0.46, 0.48), Color(0.3, 0.7, 1.0), 0.4, 0.7, 0.4), Vector3(0, -0.3, -0.92), _weapon_pivot)
			_mesh(_box(Vector3(0.08, 0.75, 0.55)), _mat(Color(0.38, 0.38, 0.4), Color.BLACK, 0.0, 0.6, 0.5), Vector3(-radius - 0.1, height * 0.55, -0.1))
			_mesh(_box(Vector3(0.16, 0.16, 0.3)), _mat(Color(0.5, 0.42, 0.25), Color(0.4, 0.8, 1.0), 1.2, 0.8, 0.4), Vector3(-radius - 0.02, height * 0.45, -0.25))
		"staff":
			# Elira: Spindleflare staff (glass and brass), Arcglass shimmer
			body_m.emission_enabled = true
			body_m.emission = Color(0.3, 0.55, 1.0)
			body_m.emission_energy_multiplier = 0.18
			_mesh(_cyl(0.025, 0.035, 1.9, 6), _mat(Color(0.7, 0.55, 0.3), Color.BLACK, 0.0, 0.8, 0.3), Vector3(0.05, -0.2, -0.25), _weapon_pivot, Vector3(1.2, 0, 0))
			_mesh(_sphere(0.09), _mat(Color(0.6, 0.85, 1.0), Color(0.4, 0.7, 1.0), 3.0), Vector3(0.05, 0.55, -0.6), _weapon_pivot)
		"satchel":
			# Aeryn: medical satchel, scanner, silver rune ring glow
			_mesh(_box(Vector3(0.12, 0.28, 0.34)), _mat(Color(0.35, 0.25, 0.16)), Vector3(-radius - 0.05, height * 0.42, 0.05))
			_mesh(_box(Vector3(0.1, 0.05, 0.16)), _mat(Color(0.3, 0.3, 0.32), Color(0.3, 1.0, 0.8), 1.5), Vector3(0, -0.3, -0.12), _weapon_pivot)
			_mesh(_sphere(0.035), _mat(Color(0.85, 0.9, 1.0), Color(0.75, 0.9, 1.0), 2.0), Vector3(0, -0.42, 0.0), _weapon_pivot)


func _build_wyrm() -> void:
	var m := _mat(placeholder_color, Color(0.25, 0.9, 1.0), 1.1, 0.0, 0.4, true)
	_mesh(_cyl(0.2, 0.2, 0.9, 10), m, Vector3(0, 0.38, 0.05), null, Vector3(PI * 0.5, 0, 0))
	_mesh(_sphere(0.21), m, Vector3(0, 0.45, -0.48))
	_mesh(_box(Vector3(0.14, 0.1, 0.22)), m, Vector3(0, 0.42, -0.7))
	_mesh(_cyl(0.0, 0.16, 0.7, 8), m, Vector3(0, 0.36, 0.82), null, Vector3(PI * 0.5, 0, 0))
	var eye := _mat(Color(1, 1, 1), Color(0.9, 1.0, 1.0), 4.0)
	_mesh(_sphere(0.04), eye, Vector3(0.1, 0.52, -0.62))
	_mesh(_sphere(0.04), eye, Vector3(-0.1, 0.52, -0.62))
	var leg := _mat(placeholder_color.darkened(0.3))
	for i in 3:
		var z := -0.25 + i * 0.3
		_mesh(_box(Vector3(0.36, 0.04, 0.04)), leg, Vector3(0.24, 0.2, z), null, Vector3(0, 0, -0.6))
		_mesh(_box(Vector3(0.36, 0.04, 0.04)), leg, Vector3(-0.24, 0.2, z), null, Vector3(0, 0, 0.6))


func _build_sentinel() -> void:
	var hull := _mat(placeholder_color, Color.BLACK, 0.0, 0.7, 0.45)
	var dark := _mat(placeholder_color.darkened(0.45), Color.BLACK, 0.0, 0.6, 0.5)
	var core := _mat(Color(0.7, 0.9, 1.0), Color(0.45, 0.8, 1.0), 2.0, 0.0, 0.3, true)
	_mesh(_box(Vector3(0.3, 1.1, 0.34)), dark, Vector3(0.3, 0.55, 0))
	_mesh(_box(Vector3(0.3, 1.1, 0.34)), dark, Vector3(-0.3, 0.55, 0))
	_mesh(_box(Vector3(1.05, 1.0, 0.62)), hull, Vector3(0, 1.6, 0))
	_mesh(_box(Vector3(1.25, 0.25, 0.7)), dark, Vector3(0, 2.15, 0))
	_mesh(_box(Vector3(0.5, 0.4, 0.46)), hull, Vector3(0, 2.45, -0.02))
	_mesh(_box(Vector3(0.38, 0.06, 0.05)), core, Vector3(0, 2.48, -0.26))
	_mesh(_sphere(0.22), core, Vector3(0, 1.65, -0.33))
	_mesh(_box(Vector3(0.24, 1.05, 0.26)), dark, Vector3(0.72, 1.55, 0))
	_mesh(_box(Vector3(0.24, 1.05, 0.26)), dark, Vector3(-0.72, 1.55, 0))
	_mesh(_cyl(0.02, 0.06, 0.7, 6), core, Vector3(0.45, 2.75, 0.1))
	_mesh(_cyl(0.02, 0.06, 0.7, 6), core, Vector3(-0.45, 2.75, 0.1))
	_weapon_pivot = Node3D.new()
	_weapon_pivot.position = Vector3(0.72, 2.0, 0)
	_body.add_child(_weapon_pivot)
