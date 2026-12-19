class_name EnemyBase
extends Actor
## Shared enemy logic: target selection (nearest active party member, Gabriel preferred),
## stun, freeze during dialogue, death effect, defeated signal for encounters.
## Subclasses implement _ai(delta).

signal defeated(enemy: EnemyBase)

var target: Actor = null
var aggro_range: float = 14.0
var leash_home: Vector3 = Vector3.ZERO
var awake: bool = false
var stun_t: float = 0.0
var _retarget_t: float = 0.0
## Seconds the death clip plays before the body is removed; energy creatures dissolve instead of shrinking.
var death_hold: float = 1.1
var dissolve_on_death: bool = false


func _ready() -> void:
	team = 1
	super._ready()
	collision_layer = LAYER_ENEMY
	collision_mask = LAYER_WORLD | LAYER_PARTY | LAYER_ENEMY
	leash_home = global_position
	if visual != null:
		dissolve_on_death = bool(visual.fx_cfg.get("dissolve", false))


func stun(t: float) -> void:
	if dead:
		return
	stun_t = maxf(stun_t, t)
	Combat.float_text(get_parent(), global_position + Vector3(0, body_height + 0.6, 0), "STUNNED", Color(0.6, 0.85, 1.0))


func reset_to_home() -> void:
	if dead:
		return
	hp = max_hp
	target = null
	awake = false
	global_position = leash_home
	velocity = Vector3.ZERO


func _physics_process(delta: float) -> void:
	if dead:
		return
	if GameState.is_input_locked():
		apply_move(Vector3.ZERO, delta)
		return
	if stun_t > 0.0:
		stun_t -= delta
		apply_move(Vector3.ZERO, delta)
		return
	_retarget_t -= delta
	if _retarget_t <= 0.0:
		_retarget_t = 0.5
		target = _pick_target()
	if target != null and (not is_instance_valid(target) or target.dead):
		target = null
	_ai(delta)


func _pick_target() -> Actor:
	var best: Actor = null
	var bd := INF
	var rng := aggro_range * (2.0 if awake else 1.0)
	for n in get_tree().get_nodes_in_group("party"):
		var a := n as Actor
		if a == null or a.dead:
			continue
		if a is Companion and not (a as Companion).active:
			continue
		var d := global_position.distance_to(a.global_position)
		if a is Player:
			d -= 2.0
		if d < rng and d < bd:
			bd = d
			best = a
	if best != null:
		awake = true
	return best


func _ai(delta: float) -> void:
	apply_move(Vector3.ZERO, delta)


func flat_to_target() -> Vector3:
	var to := target.global_position - global_position
	to.y = 0.0
	return to


func _on_died() -> void:
	remove_from_group("enemies")
	collision_layer = 0
	collision_mask = LAYER_WORLD
	Combat.spawn_burst(get_parent(), global_position + Vector3(0, body_height * 0.5, 0), Color(0.5, 0.9, 1.0), 24, 5.0)
	defeated.emit(self)
	var tw := create_tween()
	if visual.has_clip("death"):
		visual.play("death")
		tw.tween_interval(death_hold)
	if dissolve_on_death and visual.dissolve_out(0.8):
		# "dissolved into harmless motes of blue light" (book1 L272)
		Combat.spawn_burst(get_parent(), global_position + Vector3(0, body_height * 0.5, 0), Color(0.4, 0.85, 1.0), 40, 2.5)
		tw.tween_interval(0.85)
	else:
		tw.tween_property(visual, "scale", Vector3.ONE * 0.05, 0.35)
	tw.tween_callback(queue_free)
