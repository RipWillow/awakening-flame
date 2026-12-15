class_name Actor
extends CharacterBody3D
## Base for every character (player, companions, enemies): HP, damage, knockback,
## death, gravity + movement, and a CharacterVisual child (the art swap-in point).

signal died(actor: Actor)
signal damaged(actor: Actor, amount: float)
signal hp_changed(hp: float, max_hp: float)

const LAYER_WORLD := 1
const LAYER_PARTY := 2
const LAYER_ENEMY := 4

var actor_id: String = ""
var display_name: String = ""
var config: Dictionary = {}
var max_hp: float = 100.0
var hp: float = 100.0
var team: int = 0  # 0 = party, 1 = enemies
var move_speed: float = 5.0
var body_radius: float = 0.35
var body_height: float = 1.8
var dead: bool = false
var invulnerable: bool = false
var knockback: Vector3 = Vector3.ZERO
var visual: CharacterVisual = null
var gravity: float = 22.0


## Call before add_child(). Builds the collision capsule and the CharacterVisual.
func setup_actor(id: String, cfg: Dictionary) -> void:
	actor_id = id
	config = cfg
	display_name = str(cfg.get("name", id))
	max_hp = float(cfg.get("max_hp", max_hp))
	hp = max_hp
	move_speed = float(cfg.get("speed", move_speed))
	body_height = float(cfg.get("height", 1.8))
	body_radius = float(cfg.get("radius", 0.35))
	var shape := CapsuleShape3D.new()
	shape.radius = body_radius
	shape.height = maxf(body_height, body_radius * 2.0)
	var col := CollisionShape3D.new()
	col.name = "Collision"
	col.shape = shape
	col.position = Vector3(0, shape.height * 0.5, 0)
	add_child(col)
	visual = CharacterVisual.new()
	visual.name = "CharacterVisual"
	add_child(visual)
	visual.configure(cfg)


func _ready() -> void:
	add_to_group("actors")
	add_to_group("party" if team == 0 else "enemies")
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(50.0)


func can_be_damaged() -> bool:
	return not dead and not invulnerable


func take_damage(amount: float, source: Node3D = null, kb: float = 0.0) -> bool:
	if not can_be_damaged():
		return false
	hp = maxf(hp - amount, 0.0)
	if source != null and is_instance_valid(source) and kb > 0.0:
		var away := global_position - source.global_position
		away.y = 0.0
		if away.length() > 0.01:
			knockback = away.normalized() * kb
	if visual:
		visual.flash(Color(1, 0.3, 0.2) if team == 0 else Color(1, 1, 1))
	Combat.float_text(get_parent(), global_position + Vector3(0, body_height + 0.25, 0), str(roundi(amount)), Color(1, 0.45, 0.35) if team == 0 else Color(1, 0.9, 0.6))
	damaged.emit(self, amount)
	hp_changed.emit(hp, max_hp)
	if hp <= 0.0:
		die()
	return true


func heal(amount: float) -> void:
	if dead:
		return
	hp = minf(hp + amount, max_hp)
	hp_changed.emit(hp, max_hp)
	Combat.float_text(get_parent(), global_position + Vector3(0, body_height + 0.25, 0), "+%d" % roundi(amount), Color(0.5, 1.0, 0.6))


func die() -> void:
	if dead:
		return
	dead = true
	died.emit(self)
	_on_died()


func _on_died() -> void:
	pass


func forward() -> Vector3:
	return -global_transform.basis.z


## Jump support: set jump_impulse (m/s) and the next apply_move launches the actor.
var jump_impulse: float = 0.0
## Fraction of ground acceleration available in the air (1.0 = instant steering, like before jumps existed).
var air_control: float = 1.0
## Extra gravity while falling, and while rising after the jump button is released (short hop).
var fall_gravity_mult: float = 1.0
var low_jump_gravity_mult: float = 1.0
var jump_held: bool = true
var airborne: bool = false
signal landed(fall_speed: float)


func apply_move(desired: Vector3, delta: float) -> void:
	var on_floor := is_on_floor()
	var tx := desired.x + knockback.x
	var tz := desired.z + knockback.z
	if on_floor or air_control >= 1.0:
		velocity.x = tx
		velocity.z = tz
	else:
		var a := 34.0 * air_control * delta
		velocity.x = move_toward(velocity.x, tx, a)
		velocity.z = move_toward(velocity.z, tz, a)
	knockback = knockback.move_toward(Vector3.ZERO, 18.0 * delta)
	if jump_impulse > 0.0:
		velocity.y = jump_impulse
		jump_impulse = 0.0
		airborne = true
	elif on_floor and velocity.y <= 0.0:
		velocity.y = 0.0
	else:
		var g := gravity
		if velocity.y < 0.0:
			g *= fall_gravity_mult
		elif not jump_held:
			g *= low_jump_gravity_mult
		velocity.y = maxf(velocity.y - g * delta, -40.0)
	var vy := velocity.y
	move_and_slide()
	var now_floor := is_on_floor()
	if now_floor and airborne and vy <= 0.0:
		airborne = false
		landed.emit(-vy)
	elif not now_floor and not on_floor:
		airborne = true
	if global_position.y < -25.0:
		_fell_out()


func _fell_out() -> void:
	global_position.y = 1.0
	velocity = Vector3.ZERO


func face_dir(dir: Vector3, delta: float, rate: float = 10.0) -> void:
	if Vector2(dir.x, dir.z).length() < 0.01:
		return
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-rate * delta))


func face_now(dir: Vector3) -> void:
	if Vector2(dir.x, dir.z).length() < 0.01:
		return
	rotation.y = atan2(-dir.x, -dir.z)
