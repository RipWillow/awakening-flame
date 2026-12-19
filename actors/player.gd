class_name Player
extends Actor
## Gabriel: third-person controller. State machine: move / attack (3-hit combo) / dodge (i-frames)
## / cast (fire bolt, builds Heat) / dead. Reads WASD + mouse, gamepad, or the touch controls.

const DODGE_SPEED := 12.5
const DODGE_TIME := 0.34
const DODGE_COST := 24.0
const STAMINA_REGEN := 30.0
const CAST_COOLDOWN := 0.42
const CAST_HEAT := 21.0
const HEAT_COOL := 16.0
const JUMP_VELOCITY := 7.8      # ~1.4 m apex with the gravity below
const COYOTE_TIME := 0.12       # can still jump this long after running off an edge
const JUMP_BUFFER := 0.14       # a press this early before landing still jumps
const LOCK_RANGE := 22.0        # lock-on acquire distance
const LOCK_KEEP := 30.0         # lock drops beyond this
const LOCK_REPICK := 16.0       # after a lock drops, auto-pick the next enemy within this
const COMBO := [
	{"dmg": 12.0, "time": 0.36, "hit": 0.13, "reach": 2.3, "arc": 110.0, "kb": 3.0},
	{"dmg": 13.0, "time": 0.36, "hit": 0.13, "reach": 2.3, "arc": 110.0, "kb": 3.0},
	{"dmg": 22.0, "time": 0.55, "hit": 0.24, "reach": 2.6, "arc": 150.0, "kb": 7.5},
]

var camera_rig: CameraRig = null
var state: String = "move"
var state_t: float = 0.0
var stamina: float = 100.0
var heat: float = 0.0
var overheated: bool = false
var combo_idx: int = 0
var combo_queued: bool = false
var hit_done: bool = false
var cast_cd: float = 0.0
var dodge_dir: Vector3 = Vector3.ZERO
var _focus: Interactable = null
var _regen_check_t: float = 0.0
var _out_of_combat: bool = true
var _coyote: float = 0.0
var _jump_buf: float = 0.0
var jumps: int = 0
var lock_target: Actor = null
var _lock_marker: Node3D = null
var _marker_t: float = 0.0
var _lunge: float = 2.6
var speed_mult: float = 1.0
var _step_t: float = 0.0
signal lock_changed(target: Actor)


func _ready() -> void:
	team = 0
	super._ready()
	add_to_group("player")
	collision_layer = LAYER_PARTY
	collision_mask = LAYER_WORLD | LAYER_ENEMY
	air_control = 0.8
	fall_gravity_mult = 1.55
	low_jump_gravity_mult = 2.2
	landed.connect(_on_landed)
	GameState.player = self


func _exit_tree() -> void:
	if GameState.player == self:
		GameState.player = null


func _unhandled_input(event: InputEvent) -> void:
	if dead or GameState.touch_mode:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and not GameState.is_input_locked():
			if mb.button_index == MOUSE_BUTTON_MIDDLE:
				toggle_lock()
				return
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				if lock_target != null:
					switch_lock(1 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
				return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				if not get_tree().paused and not Dialogue.active:
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				return
			if not GameState.is_input_locked():
				_request_attack()


func _physics_process(delta: float) -> void:
	RenderingServer.global_shader_parameter_set("player_pos", global_position)
	RenderingServer.global_shader_parameter_set("player_vel", velocity)
	if dead:
		apply_move(Vector3.ZERO, delta)
		return
	state_t += delta
	cast_cd = maxf(0.0, cast_cd - delta)
	_update_resources(delta)
	var locked := GameState.is_input_locked()
	_update_lock()
	if is_on_floor():
		_coyote = COYOTE_TIME
	else:
		_coyote = maxf(0.0, _coyote - delta)
	_jump_buf = maxf(0.0, _jump_buf - delta)
	jump_held = Input.is_action_pressed("jump")
	if not locked:
		if Input.is_action_just_pressed("jump"):
			_jump_buf = JUMP_BUFFER
		if Input.is_action_just_pressed("lock_on"):
			toggle_lock()
		if Input.is_action_just_pressed("lock_next"):
			switch_lock(1)
		if Input.is_action_just_pressed("lock_prev"):
			switch_lock(-1)
		var fl: int = UI.touch.consume_flick()
		if fl != 0 and lock_target != null:
			switch_lock(fl)
	if _jump_buf > 0.0 and _coyote > 0.0 and (state == "move" or state == "cast") and bool(GameState.abilities.get("jump", true)):
		_do_jump()
	var iv := Vector2.ZERO
	if not locked:
		iv = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if UI.touch.visible and UI.touch.move_vector.length() > iv.length():
			iv = UI.touch.move_vector.limit_length(1.0)
	var move_dir := _camera_relative(iv)
	if not locked:
		if Input.is_action_just_pressed("attack"):
			_request_attack()
		if Input.is_action_just_pressed("cast"):
			_try_cast()
		if Input.is_action_just_pressed("dodge"):
			_try_dodge(move_dir)
		if Input.is_action_just_pressed("interact"):
			_try_interact()
	match state:
		"move":
			var wade := 0.85 if (GameState.chapter != null and GameState.chapter.terrain_field != null and global_position.y < TerrainField.WATER_Y + 0.05) else 1.0
			apply_move(move_dir * move_speed * speed_mult * wade, delta)
			if lock_target != null and lock_target.global_position.distance_to(global_position) < 12.0:
				face_dir(lock_target.global_position - global_position, delta, 14.0)  # strafe while locked
				visual.play("run" if move_dir.length() > 0.1 else "idle")
			elif move_dir.length() > 0.1:
				face_dir(move_dir, delta, 12.0)
				visual.play("run")
			else:
				visual.play("idle")
			if is_on_floor() and Vector2(velocity.x, velocity.z).length() > 0.6:
				_step_t -= delta
				if _step_t <= 0.0:
					AudioManager.play_footstep(global_position)
					_step_t = 0.32 if speed_mult > 1.2 else 0.50
			else:
				_step_t = 0.0
		"attack":
			_tick_attack(delta)
		"dodge":
			var k := 1.0 - (state_t / DODGE_TIME) * 0.5
			apply_move(dodge_dir * DODGE_SPEED * k, delta)
			if state_t >= DODGE_TIME:
				invulnerable = false
				state = "move"
		"cast":
			apply_move(move_dir * move_speed * 0.4, delta)
			if state_t >= 0.22:
				state = "move"
		_:
			apply_move(Vector3.ZERO, delta)
	visual.set_air(airborne and state == "move")
	_update_focus()
	UI.update_player(self)


func _camera_relative(v: Vector2) -> Vector3:
	var y := camera_rig.yaw if camera_rig != null else rotation.y
	var d := Basis(Vector3.UP, y) * Vector3(v.x, 0.0, v.y)
	return d.limit_length(1.0)


func _update_resources(delta: float) -> void:
	if state != "dodge":
		stamina = minf(100.0, stamina + STAMINA_REGEN * delta)
	heat = maxf(0.0, heat - HEAT_COOL * delta)
	if overheated and heat < 35.0:
		overheated = false
	_regen_check_t -= delta
	if _regen_check_t <= 0.0:
		_regen_check_t = 0.5
		_out_of_combat = true
		for n in get_tree().get_nodes_in_group("enemies"):
			var e := n as Actor
			if e != null and not e.dead and e.global_position.distance_to(global_position) < 18.0:
				_out_of_combat = false
				break
	if _out_of_combat and hp < max_hp:
		hp = minf(max_hp, hp + 4.0 * delta)
		hp_changed.emit(hp, max_hp)


# ---------- melee ----------
func _request_attack() -> void:
	if dead or not bool(GameState.abilities.get("melee", true)):
		return
	if state == "attack":
		combo_queued = true
		return
	if state != "move":
		return
	combo_idx = 0
	_start_swing()


func _start_swing() -> void:
	state = "attack"
	state_t = 0.0
	hit_done = false
	combo_queued = false
	var t: Actor = null
	if lock_target != null and lock_target.global_position.distance_to(global_position) < 6.0:
		t = lock_target
	else:
		t = Combat.find_target(self, global_position, forward(), 4.5, 75.0)
	_lunge = 2.6
	if t != null:
		face_now(t.global_position - global_position)
		var gap := t.global_position.distance_to(global_position) - t.body_radius - body_radius
		if gap > 1.0:
			_lunge = clampf(gap * 4.0, 2.6, 9.0)  # close the distance to a locked/aimed target
	visual.play("attack")
	AudioManager.play_combat("sword_slash")


func _tick_attack(delta: float) -> void:
	var c: Dictionary = COMBO[combo_idx]
	var lunge := _lunge if state_t < 0.12 else 0.0
	apply_move(forward() * lunge, delta)
	if not hit_done and state_t >= float(c["hit"]):
		hit_done = true
		var n := Combat.melee_sweep(self, float(c["reach"]), float(c["arc"]), float(c["dmg"]), float(c["kb"]))
		if n > 0:
			AudioManager.play_combat("sword_impact")
		if n > 0 and camera_rig:
			camera_rig.shake(0.25 if combo_idx < 2 else 0.5)
	if state_t >= float(c["time"]):
		if combo_queued and combo_idx < COMBO.size() - 1:
			combo_idx += 1
			_start_swing()
		else:
			state = "move"


# ---------- dodge ----------
func _try_dodge(move_dir: Vector3) -> void:
	if state == "dodge" or stamina < DODGE_COST or not bool(GameState.abilities.get("dodge", true)):
		return
	stamina -= DODGE_COST
	dodge_dir = move_dir.normalized() if move_dir.length() > 0.1 else -forward()
	face_now(dodge_dir if move_dir.length() > 0.1 else forward())
	state = "dodge"
	state_t = 0.0
	invulnerable = true
	visual.play("dodge")
	AudioManager.play_combat("dodge")


# ---------- fire-cast ----------
func _try_cast() -> void:
	if not bool(GameState.abilities.get("fire", false)):
		UI.show_caption("Gabriel: Nothing. Whatever's in here hasn't woken up yet.", 2.0)
		return
	if overheated:
		UI.show_caption("Too hot - let the heat bleed off.", 1.5)
		return
	if cast_cd > 0.0 or state == "dodge":
		return
	cast_cd = CAST_COOLDOWN
	heat += CAST_HEAT
	if heat >= 100.0:
		heat = 100.0
		overheated = true
	var dir := _aim_direction()
	face_now(dir)
	var cast_origin := global_position + Vector3(0, 1.3, 0) + Vector3(dir.x, 0, dir.z).normalized() * 0.6
	Combat.spawn_burst(get_parent(), cast_origin, Color(1.0, 0.52, 0.12), 14, 2.8)
	Projectile.fire(get_parent(), cast_origin, dir, 0, 16.0, Color(1.0, 0.45, 0.1), 20.0, 0.22)
	AudioManager.play_magic("flame_cast")
	AudioManager.play_magic("flame_whoosh")
	state = "cast"
	state_t = 0.0
	visual.play("cast")


func _aim_direction() -> Vector3:
	var cam_fwd := forward()
	if camera_rig != null and camera_rig.camera != null:
		cam_fwd = -camera_rig.camera.global_transform.basis.z
	var origin := global_position + Vector3(0, 1.3, 0)
	var t: Actor = lock_target
	if t == null:
		t = Combat.find_target(self, global_position, cam_fwd, 30.0, 28.0)
	if t != null:
		return ((t.global_position + Vector3(0, t.body_height * 0.55, 0)) - origin).normalized()
	var d := cam_fwd
	d.y = clampf(d.y + 0.12, -0.25, 0.35)
	return d.normalized()


# ---------- interact ----------
func _update_focus() -> void:
	var best: Interactable = null
	var bd := INF
	for n in get_tree().get_nodes_in_group("interactable"):
		var it := n as Interactable
		if it == null or not it.enabled or not it.is_visible_in_tree():
			continue
		var d := it.global_position.distance_to(global_position)
		if d <= it.radius and d < bd:
			bd = d
			best = it
	_focus = best
	if _focus != null and not GameState.is_input_locked():
		UI.show_prompt(_focus.prompt)
	else:
		UI.hide_prompt()


func _try_interact() -> void:
	if _focus != null and _focus.enabled:
		_focus.interact(self)


# ---------- death / respawn ----------
func _on_died() -> void:
	state = "dead"
	invulnerable = false
	visual.play("death")
	visual.set_downed(true)
	UI.show_death(true)
	get_tree().create_timer(2.6).timeout.connect(_respawn)


func _respawn() -> void:
	if GameState.chapter != null and GameState.chapter.has_method("respawn_player"):
		GameState.chapter.call("respawn_player")


func _fell_out() -> void:
	_respawn()


func revive_at(xf: Transform3D) -> void:
	global_transform = xf
	velocity = Vector3.ZERO
	knockback = Vector3.ZERO
	hp = max_hp
	dead = false
	invulnerable = false
	state = "move"
	stamina = 100.0
	heat = 0.0
	overheated = false
	visual.set_downed(false)
	set_lock(null)
	UI.show_death(false)
	hp_changed.emit(hp, max_hp)
	if camera_rig:
		camera_rig.snap()


# ---------- jump ----------
func _do_jump() -> void:
	jump_impulse = JUMP_VELOCITY
	_jump_buf = 0.0
	_coyote = 0.0
	jumps += 1
	visual.pulse_squash(-0.12)
	AudioManager.play_combat("jump")


func _on_landed(fall_speed: float) -> void:
	if fall_speed > 2.0:
		AudioManager.play_combat("land")
	if fall_speed > 3.0:
		visual.pulse_squash(clampf(fall_speed * 0.014, 0.05, 0.2))
	if fall_speed > 12.0 and camera_rig:
		camera_rig.shake(0.25)


# ---------- lock-on ----------
func _cam_forward() -> Vector3:
	if camera_rig != null:
		return Basis(Vector3.UP, camera_rig.yaw) * Vector3.FORWARD
	return forward()


func _lock_ok(t: Actor, max_d: float) -> bool:
	return t != null and is_instance_valid(t) and not t.dead and t.is_inside_tree() and t.global_position.distance_to(global_position) <= max_d


func toggle_lock() -> void:
	if lock_target != null:
		set_lock(null)
		return
	var t := Combat.find_target(self, global_position, _cam_forward(), LOCK_RANGE, 75.0)
	if t == null:
		t = Combat.find_target(self, global_position, _cam_forward(), LOCK_RANGE * 0.6, 180.0)
	if t == null:
		UI.show_caption("No enemy in range to lock on to.", 1.2)
	set_lock(t)


func _bearing(t: Actor) -> float:
	var d := t.global_position - global_position
	return atan2(-d.x, -d.z)


## dir +1 = next target to the right on screen, -1 = to the left (wraps around).
func switch_lock(dir: int) -> void:
	if lock_target == null:
		toggle_lock()
		return
	var bc := _bearing(lock_target)
	var best: Actor = null
	var best_d := INF
	for n in Combat.hostiles_of(self):
		var t := n as Actor
		if t == lock_target or not _lock_ok(t, LOCK_RANGE):
			continue
		var d := fposmod(-angle_difference(bc, _bearing(t)) * float(dir), TAU)
		if d < best_d:
			best_d = d
			best = t
	if best != null:
		set_lock(best)


func set_lock(t: Actor) -> void:
	lock_target = t
	if camera_rig != null:
		camera_rig.lock_target = t
	_ensure_marker()
	_lock_marker.visible = t != null
	lock_changed.emit(t)


func _update_lock() -> void:
	if lock_target == null:
		return
	if not _lock_ok(lock_target, LOCK_KEEP):
		var next: Actor = null
		var bd := INF
		for n in Combat.hostiles_of(self):
			var e := n as Actor
			if e != lock_target and _lock_ok(e, LOCK_REPICK):
				var d := e.global_position.distance_to(global_position)
				if d < bd:
					bd = d
					next = e
		set_lock(next)


func _ensure_marker() -> void:
	if _lock_marker != null and is_instance_valid(_lock_marker):
		return
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.45, 0.12)
	m.no_depth_test = true
	m.render_priority = 10
	_lock_marker = Node3D.new()
	_lock_marker.name = "LockMarker"
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.62
	tm.outer_radius = 0.74
	ring.mesh = tm
	ring.material_override = m
	ring.name = "Ring"
	ring.position.y = 0.06
	_lock_marker.add_child(ring)
	var arrow := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.22
	cm.bottom_radius = 0.0
	cm.height = 0.38
	cm.radial_segments = 4
	arrow.mesh = cm
	arrow.material_override = m
	arrow.name = "Arrow"
	_lock_marker.add_child(arrow)
	_lock_marker.visible = false
	get_parent().add_child(_lock_marker)


func _process(delta: float) -> void:
	if _lock_marker == null or not is_instance_valid(_lock_marker) or not _lock_marker.visible:
		return
	if lock_target == null or not is_instance_valid(lock_target):
		_lock_marker.visible = false
		return
	_marker_t += delta
	var r := maxf(lock_target.body_radius * 1.6, 0.6)
	_lock_marker.global_position = lock_target.global_position
	var ring := _lock_marker.get_node("Ring") as Node3D
	ring.scale = Vector3.ONE * (r / 0.68) * (1.0 + sin(_marker_t * 6.0) * 0.05)
	ring.rotation.y = _marker_t * 1.5
	var arrow := _lock_marker.get_node("Arrow") as Node3D
	arrow.position.y = lock_target.body_height + 0.55 + sin(_marker_t * 4.0) * 0.08
	arrow.rotation.y = _marker_t * 2.0
