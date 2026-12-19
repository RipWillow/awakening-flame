class_name Combat
extends RefCounted
const VANGUARD_SHIELD_VFX := preload("res://shaders/vfx_vanguard_shield.gdshader")
## Shared combat helpers: melee sweeps, target selection, hit effects, floating numbers.


static func hostiles_of(actor: Actor) -> Array[Node]:
	return actor.get_tree().get_nodes_in_group("enemies" if actor.team == 0 else "party")


static func melee_sweep(attacker: Actor, reach: float, arc_deg: float, damage: float, kb: float) -> int:
	var hits := 0
	var fwd := attacker.forward()
	fwd.y = 0.0
	fwd = fwd.normalized()
	for n in hostiles_of(attacker):
		var t := n as Actor
		if t == null or t.dead:
			continue
		var to := t.global_position - attacker.global_position
		to.y = 0.0
		var d := to.length()
		if d > reach + t.body_radius:
			continue
		if d > 0.3 and rad_to_deg(fwd.angle_to(to / d)) > arc_deg * 0.5:
			continue
		if t.take_damage(damage, attacker, kb):
			hits += 1
	if hits > 0:
		spawn_burst(attacker.get_parent(), attacker.global_position + fwd * 1.2 + Vector3(0, 1.1, 0), Color(1.0, 0.8, 0.5), 8, 3.0)
	return hits


static func find_target(from_actor: Actor, origin: Vector3, dir: Vector3, max_dist: float, cone_deg: float) -> Actor:
	var best: Actor = null
	var best_score := INF
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length() < 0.001:
		return null
	flat = flat.normalized()
	for n in hostiles_of(from_actor):
		var t := n as Actor
		if t == null or t.dead:
			continue
		var to := t.global_position - origin
		to.y = 0.0
		var d := to.length()
		if d > max_dist or d < 0.01:
			continue
		var ang := rad_to_deg(flat.angle_to(to / d))
		if ang > cone_deg:
			continue
		var score := d + ang * 0.15
		if score < best_score:
			best_score = score
			best = t
	return best


static func unshaded(col: Color, additive: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	if col.a < 0.99 or additive:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m


static func spawn_burst(parent: Node, pos: Vector3, col: Color, amount: int = 16, speed: float = 4.0) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = amount
	p.lifetime = 0.55
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -5.0, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var m := SphereMesh.new()
	m.radius = 0.05
	m.height = 0.1
	m.radial_segments = 6
	m.rings = 3
	m.material = unshaded(col)
	p.mesh = m
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	# Brief physical light flash so magic impacts illuminate nearby armor and terrain
	var fl := OmniLight3D.new()
	fl.light_color = col
	fl.light_energy = 2.2
	fl.omni_range = 5.0
	parent.add_child(fl)
	fl.global_position = pos
	var ltw := fl.create_tween()
	ltw.tween_property(fl, "light_energy", 0.0, 0.28)
	ltw.tween_callback(fl.queue_free)
	parent.get_tree().create_timer(1.2).timeout.connect(p.queue_free)


static func spawn_vanguard_shield(parent: Node, pos: Vector3, radius: float = 1.6, duration: float = 0.0) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 24
	sm.rings = 12
	mi.mesh = sm
	var mat := ShaderMaterial.new()
	mat.shader = VANGUARD_SHIELD_VFX
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	var lt := OmniLight3D.new()
	lt.light_color = Color(0.25, 0.72, 1.0)
	lt.light_energy = 1.8
	lt.omni_range = radius * 4.5
	root.add_child(lt)
	parent.add_child(root)
	if duration > 0.0:
		var tw := root.create_tween()
		tw.tween_interval(maxf(0.1, duration - 0.3))
		tw.tween_property(lt, "light_energy", 0.0, 0.3)
		tw.tween_callback(root.queue_free)
	return root


static func float_text(parent: Node, pos: Vector3, text: String, col: Color) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = col
	l.font_size = 44
	l.outline_size = 10
	l.pixel_size = 0.006
	l.no_depth_test = true
	parent.add_child(l)
	l.global_position = pos
	var tw := l.create_tween()
	tw.tween_property(l, "global_position", pos + Vector3(0, 0.9, 0), 0.7)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.7)
	tw.tween_callback(l.queue_free)
