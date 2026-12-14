class_name VoltstalkerSentinel
extends EnemyBase
## Voltstalker Sentinel: tall arcane construct that phases.
## SOLID (4.5 s): vulnerable; walks in, telegraphs an Arc Slam (3.4 m AoE) when close,
##   or charges and fires an arc bolt when far.
## PHASED (2.6 s): translucent and immune ("PHASED"), drifts to flank, passes through the party.
## Lesson (DESIGN.md Ch 3): hit it when it's solid.

const SOLID_TIME := 4.5
const PHASED_TIME := 2.6

var phase: String = "solid"
var phase_t: float = 0.0
var action: String = ""
var action_t: float = 0.0
var _bolt_cd: float = 1.5
var _flank_side: float = 1.0
var _immune_note_t: float = 0.0


func _ready() -> void:
	super._ready()
	aggro_range = 16.0


func can_be_damaged() -> bool:
	return super.can_be_damaged() and phase == "solid"


func take_damage(amount: float, source: Node3D = null, kb: float = 0.0) -> bool:
	if not dead and phase != "solid":
		if _immune_note_t <= 0.0:
			_immune_note_t = 0.4
			Combat.float_text(get_parent(), global_position + Vector3(0, body_height + 0.3, 0), "PHASED", Color(0.7, 0.8, 0.9))
		return false
	return super.take_damage(amount, source, kb * 0.2)


func _ai(delta: float) -> void:
	phase_t += delta
	_bolt_cd = maxf(0.0, _bolt_cd - delta)
	_immune_note_t = maxf(0.0, _immune_note_t - delta)
	if target == null:
		apply_move(Vector3.ZERO, delta)
		visual.play("idle")
		return
	var to := flat_to_target()
	var d := to.length()
	var dir := to / maxf(d, 0.001)
	if phase == "solid":
		match action:
			"":
				if d <= 3.0:
					action = "slam"
					action_t = 0.0
				elif d >= 6.5 and _bolt_cd <= 0.0:
					action = "bolt"
					action_t = 0.0
				else:
					apply_move(dir * move_speed, delta)
					face_dir(dir, delta, 6.0)
					visual.play("run")
				if action == "" and phase_t > SOLID_TIME:
					_set_phase("phased")
				if action == "":
					return
				apply_move(Vector3.ZERO, delta)
			"slam":
				action_t += delta
				apply_move(Vector3.ZERO, delta)
				face_dir(dir, delta, 4.0)
				visual.set_core_glow(action_t / 0.8)
				if action_t >= 0.8:
					visual.set_core_glow(0.0)
					visual.play("attack")
					Combat.spawn_burst(get_parent(), global_position + Vector3(0, 0.3, 0), Color(0.5, 0.85, 1.0), 30, 7.0)
					for n in get_tree().get_nodes_in_group("party"):
						var a := n as Actor
						if a != null and not a.dead and a.global_position.distance_to(global_position) <= 3.4:
							a.take_damage(18.0, self, 8.0)
					var p := GameState.player as Player
					if p != null and p.camera_rig != null and p.global_position.distance_to(global_position) < 10.0:
						p.camera_rig.shake(0.6)
					action = ""
			"bolt":
				action_t += delta
				apply_move(Vector3.ZERO, delta)
				face_dir(dir, delta, 8.0)
				visual.set_core_glow(action_t / 0.6)
				if action_t >= 0.6:
					visual.set_core_glow(0.0)
					visual.play("attack")
					var from := global_position + Vector3(0, 1.7, 0) + dir * 0.6
					var aim := (target.global_position + Vector3(0, target.body_height * 0.5, 0)) - from
					Projectile.fire(get_parent(), from, aim, 1, 12.0, Color(0.5, 0.8, 1.0), 14.0, 0.2)
					_bolt_cd = 2.6
					action = ""
	else:
		var side := dir.cross(Vector3.UP) * _flank_side
		var goal := target.global_position + side * 3.0 - dir * 1.5
		var g := goal - global_position
		g.y = 0.0
		apply_move(g.normalized() * 5.5 if g.length() > 0.5 else Vector3.ZERO, delta)
		face_dir(dir, delta, 8.0)
		if phase_t > PHASED_TIME:
			_set_phase("solid")


func _set_phase(p: String) -> void:
	phase = p
	phase_t = 0.0
	action = ""
	if p == "solid":
		visual.set_alpha(1.0)
		collision_layer = LAYER_ENEMY
		collision_mask = LAYER_WORLD | LAYER_PARTY | LAYER_ENEMY
	else:
		_flank_side = 1.0 if randf() < 0.5 else -1.0
		visual.set_alpha(0.25)
		collision_layer = 0  # party walks through; sweeps still find it (group) and report PHASED
		collision_mask = LAYER_WORLD
