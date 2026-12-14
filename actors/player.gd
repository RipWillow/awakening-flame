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


func _ready() -> void:
	team = 0
	super._ready()
	add_to_group("player")
	collision_layer = LAYER_PARTY
	collision_mask = LAYER_WORLD | LAYER_ENEMY
	GameState.player = self


func _exit_tree() -> void:
	if GameState.player == self:
		GameState.player = null


func _unhandled_input(event: InputEvent) -> void:
	if dead or GameState.touch_mode:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				if not get_tree().paused and not Dialogue.active:
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				return
			if not GameState.is_input_locked():
				_request_attack()


func _physics_process(delta: float) -> void:
	if dead:
		apply_move(Vector3.ZERO, delta)
		return
	state_t += delta
	cast_cd = maxf(0.0, cast_cd - delta)
	_update_resources(delta)
	var locked := GameState.is_input_locked()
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
			apply_move(move_dir * move_speed, delta)
			if move_dir.length() > 0.1:
				face_dir(move_dir, delta, 12.0)
				visual.play("run")
			else:
				visual.play("idle")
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
	var t := Combat.find_target(self, global_position, forward(), 4.5, 75.0)
	if t != null:
		face_now(t.global_position - global_position)
	visual.play("attack")


func _tick_attack(delta: float) -> void:
	var c: Dictionary = COMBO[combo_idx]
	var lunge := 2.6 if state_t < 0.12 else 0.0
	apply_move(forward() * lunge, delta)
	if not hit_done and state_t >= float(c["hit"]):
		hit_done = true
		var n := Combat.melee_sweep(self, float(c["reach"]), float(c["arc"]), float(c["dmg"]), float(c["kb"]))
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
	Projectile.fire(get_parent(), global_position + Vector3(0, 1.3, 0) + Vector3(dir.x, 0, dir.z).normalized() * 0.6, dir, 0, 16.0, Color(1.0, 0.45, 0.1), 20.0, 0.2)
	state = "cast"
	state_t = 0.0
	visual.play("cast")


func _aim_direction() -> Vector3:
	var cam_fwd := forward()
	if camera_rig != null and camera_rig.camera != null:
		cam_fwd = -camera_rig.camera.global_transform.basis.z
	var origin := global_position + Vector3(0, 1.3, 0)
	var t := Combat.find_target(self, global_position, cam_fwd, 30.0, 28.0)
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
	UI.show_death(false)
	hp_changed.emit(hp, max_hp)
	if camera_rig:
		camera_rig.snap()
