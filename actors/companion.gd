class_name Companion
extends Actor
## AI ally (Aeryn / Will / Elira). Follows Gabriel in formation, picks the nearest threat and
## fights by role: "tank" (melee + Aether Gauntlet stun every 3rd hit), "caster" (keeps range,
## bolts), "healer" (heals Gabriel below 60% HP, light bolts). At 0 HP they are downed, not
## killed: Gabriel can revive them with USE, or they get back up after 12 s.
## Movement is direct steering with a stuck-nudge and teleport catch-up (no navmesh yet).

var role: String = "tank"
var active: bool = false
var follow_offset: Vector3 = Vector3(-1.6, 0, 1.8)
var attack_damage: float = 10.0
var attack_cooldown: float = 1.2
var attack_range: float = 2.2
var keep_distance: float = 7.0
var bolt_color: Color = Color(0.4, 0.7, 1.0)
var heal_amount: float = 20.0
var heal_cooldown: float = 8.0
var barks: Dictionary = {}
var target: Actor = null
var _cd: float = 0.0
var _heal_cd: float = 0.0
var _retarget_t: float = 0.0
var _swing_t: float = -1.0
var _hits: int = 0
var _stuck_t: float = 0.0
var _side: float = 1.0
var _downed_t: float = 0.0
var _revive: Interactable = null
var _bark_cd: float = 0.0


func configure_ai(ai: Dictionary) -> void:
	role = str(ai.get("role", role))
	var fo: Variant = ai.get("follow_offset", null)
	if fo is Array and (fo as Array).size() >= 3:
		follow_offset = Vector3(float(fo[0]), float(fo[1]), float(fo[2]))
	attack_damage = float(ai.get("damage", attack_damage))
	attack_cooldown = float(ai.get("cooldown", attack_cooldown))
	attack_range = float(ai.get("range", attack_range))
	keep_distance = float(ai.get("keep_distance", keep_distance))
	heal_amount = float(ai.get("heal_amount", heal_amount))
	heal_cooldown = float(ai.get("heal_cooldown", heal_cooldown))
	bolt_color = CharacterVisual.color_from(ai.get("bolt_color", null), bolt_color)
	var b: Variant = ai.get("barks", {})
	if b is Dictionary:
		barks = b
	_side = 1.0 if randf() < 0.5 else -1.0


func _ready() -> void:
	team = 0
	super._ready()
	collision_layer = LAYER_PARTY
	collision_mask = LAYER_WORLD | LAYER_ENEMY


func set_active(on: bool) -> void:
	active = on


func _physics_process(delta: float) -> void:
	_cd = maxf(0.0, _cd - delta)
	_heal_cd = maxf(0.0, _heal_cd - delta)
	_bark_cd = maxf(0.0, _bark_cd - delta)
	if dead:
		apply_move(Vector3.ZERO, delta)
		_downed_t -= delta
		if _downed_t <= 0.0:
			revive()
		return
	var player := GameState.player as Actor
	if player == null or not active or GameState.is_input_locked():
		apply_move(Vector3.ZERO, delta)
		if player != null and active:
			face_dir(player.global_position - global_position, delta, 4.0)
		visual.play("idle")
		return
	_retarget_t -= delta
	if _retarget_t <= 0.0:
		_retarget_t = 0.4
		var nt := _pick_target(player)
		if nt != null and target == null:
			_bark("combat")
		target = nt
	if role == "healer":
		_try_heal(player)
	if target != null and is_instance_valid(target) and not target.dead:
		_combat(delta)
	else:
		target = null
		_swing_t = -1.0
		_follow(delta, player)


func _pick_target(player: Actor) -> Actor:
	var best: Actor = null
	var bd := INF
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as Actor
		if e == null or e.dead:
			continue
		var dp := e.global_position.distance_to(player.global_position)
		var ds := e.global_position.distance_to(global_position)
		if dp > 16.0 or ds > 24.0:
			continue
		if ds < bd:
			bd = ds
			best = e
	return best


func _try_heal(player: Actor) -> void:
	if _heal_cd > 0.0 or player.dead:
		return
	if player.hp < player.max_hp * 0.6 and global_position.distance_to(player.global_position) < 15.0:
		_heal_cd = heal_cooldown
		player.heal(heal_amount)
		visual.play("cast")
		Combat.spawn_burst(get_parent(), player.global_position + Vector3(0, 1.0, 0), Color(0.6, 1.0, 0.75), 18, 2.5)
		_bark("heal", true)


var _height_t: float = 0.0
var _hop_cd: float = 0.0


func _follow(delta: float, player: Actor) -> void:
	var goal := player.global_position + player.global_basis * follow_offset
	var to := goal - global_position
	to.y = 0.0
	var dist := to.length()
	# Gabriel climbed somewhere we can't steer to (ledge, rocks): after a moment, catch up beside him.
	if absf(player.global_position.y - global_position.y) > 1.0 and player.is_on_floor() and dist < 28.0:
		_height_t += delta
	else:
		_height_t = 0.0
	if _height_t > 2.5:
		_height_t = 0.0
		var back := player.global_position - player.forward() * 1.3 + player.global_basis.x * follow_offset.x * 0.4
		global_position = back + Vector3(0, 0.4, 0)
		velocity = Vector3.ZERO
		return
	if dist > 28.0:
		global_position = goal + Vector3(0, 0.2, 0)
		velocity = Vector3.ZERO
		return
	if dist > 1.2:
		var spd := move_speed * clampf((dist - 1.0) / 2.0, 0.4, 1.4)
		_steer(to / dist, spd, delta, true)
	else:
		_stuck_t = 0.0
		apply_move(Vector3.ZERO, delta)
		face_dir(player.forward(), delta, 3.0)
		visual.play("idle")


func _steer(dir: Vector3, spd: float, delta: float, face: bool) -> void:
	var d := dir
	if spd > 0.5 and get_real_velocity().length() < 0.4:
		_stuck_t += delta
	else:
		_stuck_t = maxf(0.0, _stuck_t - delta)
	_hop_cd = maxf(0.0, _hop_cd - delta)
	if _stuck_t > 0.3 and _hop_cd <= 0.0 and is_on_floor():
		jump_impulse = 7.0  # hop over a log or low rock before trying to walk around it
		_hop_cd = 1.2
	if _stuck_t > 0.5:
		d = d.rotated(Vector3.UP, 1.3 * _side)
		if _stuck_t > 2.0:
			_side = -_side
			_stuck_t = 0.0
	apply_move(d * spd, delta)
	if face:
		face_dir(d, delta, 10.0)
	visual.play("run" if spd > 0.5 and d.length() > 0.3 else "idle")


func _combat(delta: float) -> void:
	var to := target.global_position - global_position
	to.y = 0.0
	var d := to.length()
	var dir := to / maxf(d, 0.001)
	if role == "tank":
		if _swing_t >= 0.0:
			_swing_t += delta
			apply_move(Vector3.ZERO, delta)
			face_dir(dir, delta, 14.0)
			if _swing_t >= 0.22:
				_swing_t = -1.0
				if d <= attack_range + target.body_radius + 0.6:
					if target.take_damage(attack_damage, self, 4.0):
						_hits += 1
						if _hits % 3 == 0 and target is EnemyBase:
							(target as EnemyBase).stun(1.4)
							Combat.spawn_burst(get_parent(), target.global_position + Vector3(0, 1.0, 0), Color(0.5, 0.8, 1.0), 16, 4.0)
			return
		if d > attack_range:
			_steer(dir, move_speed, delta, true)
		else:
			apply_move(Vector3.ZERO, delta)
			face_dir(dir, delta, 12.0)
			visual.play("idle")
			if _cd <= 0.0:
				_cd = attack_cooldown
				_swing_t = 0.0
				visual.play("attack")
	else:
		var mv := Vector3.ZERO
		if d > keep_distance + 2.0:
			mv = dir
		elif d < keep_distance - 2.5:
			mv = -dir
		else:
			mv = dir.cross(Vector3.UP) * _side * 0.35
		_steer(mv, move_speed, delta, false)
		face_dir(dir, delta, 10.0)
		if _cd <= 0.0 and d < 22.0:
			_cd = attack_cooldown
			visual.play("attack")
			var from := global_position + Vector3(0, 1.4, 0) + dir * 0.5
			var aim := (target.global_position + Vector3(0, target.body_height * 0.5, 0)) - from
			Projectile.fire(get_parent(), from, aim, 0, attack_damage, bolt_color, 16.0, 0.15)


func _bark(kind: String, force: bool = false) -> void:
	if _bark_cd > 0.0 and not force:
		return
	var lines: Variant = barks.get(kind, [])
	if lines is Array and not (lines as Array).is_empty():
		UI.show_caption(display_name + ": " + str((lines as Array).pick_random()), 2.4)
		_bark_cd = 9.0


func _on_died() -> void:
	invulnerable = true
	visual.set_downed(true)
	_downed_t = 12.0
	target = null
	UI.show_caption("%s is down! Get close and USE to revive." % display_name, 3.0)
	_revive = Interactable.new()
	_revive.prompt = "Revive " + display_name
	_revive.radius = 2.4
	add_child(_revive)
	_revive.interacted.connect(_on_revive_interact)


func _on_revive_interact(_by: Node) -> void:
	revive()


func revive() -> void:
	if not dead:
		return
	dead = false
	invulnerable = false
	hp = max_hp * 0.5
	visual.set_downed(false)
	hp_changed.emit(hp, max_hp)
	if _revive != null:
		_revive.queue_free()
		_revive = null
