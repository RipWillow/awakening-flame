class_name LeyWyrmling
extends EnemyBase
## Ley Wyrmling: small, fast creature of live ley current. Skittish pack hunter:
## circles its target, winds up (flash), darts in for a bite, retreats.
## Scatters briefly whenever it is hit (later: spark panels scatter them, per DESIGN.md Ch 3).

var mode: String = "circle"
var mode_t: float = 0.0
var _next_dart: float = 2.0
var _circle_angle: float = 0.0
var _circle_init: bool = false
var _circle_dir: float = 1.0
var _dart_dir: Vector3 = Vector3.ZERO
var _bit: bool = false
var _flee_dir: Vector3 = Vector3.ZERO


func _ready() -> void:
	super._ready()
	aggro_range = 13.0
	_circle_init = false
	_circle_dir = 1.0 if randf() < 0.5 else -1.0
	_next_dart = randf_range(1.4, 2.8)


func _ai(delta: float) -> void:
	mode_t += delta
	if target == null:
		apply_move(Vector3.ZERO, delta)
		visual.play("idle")
		return
	var to := flat_to_target()
	var d := to.length()
	var dir := to / maxf(d, 0.001)
	match mode:
		"circle":
			if not _circle_init:
				var rel := global_position - target.global_position
				_circle_angle = atan2(rel.z, rel.x)
				_circle_init = true
			_circle_angle += _circle_dir * delta * 1.4
			var goal := target.global_position + Vector3(cos(_circle_angle), 0, sin(_circle_angle)) * 4.0
			var g := goal - global_position
			g.y = 0.0
			apply_move(g.normalized() * move_speed if g.length() > 0.3 else Vector3.ZERO, delta)
			face_dir(dir, delta, 10.0)
			visual.play("run")
			if mode_t > _next_dart:
				_set_mode("windup")
				visual.flash(Color(0.7, 1.0, 1.0))
		"windup":
			apply_move(Vector3.ZERO, delta)
			face_dir(dir, delta, 16.0)
			visual.set_core_glow(mode_t / 0.35)
			if mode_t > 0.35:
				visual.set_core_glow(0.0)
				_dart_dir = dir
				_bit = false
				_set_mode("dart")
		"dart":
			apply_move(_dart_dir * 11.0, delta)
			if not _bit and d < 1.3:
				_bit = true
				target.take_damage(7.0, self, 4.0)
			if mode_t > 0.55 or _bit:
				_set_mode("retreat")
		"retreat":
			apply_move(-dir * move_speed, delta)
			if mode_t > 0.7:
				_set_mode("circle")
				_next_dart = randf_range(1.4, 2.8)
		"scatter":
			apply_move(_flee_dir * 7.5, delta)
			face_dir(_flee_dir, delta, 12.0)
			if mode_t > 0.9:
				_set_mode("circle")
				_next_dart = randf_range(1.0, 2.2)


func _set_mode(m: String) -> void:
	mode = m
	mode_t = 0.0


func take_damage(amount: float, source: Node3D = null, kb: float = 0.0) -> bool:
	var ok := super.take_damage(amount, source, kb)
	if ok and not dead and source != null and is_instance_valid(source):
		var away := global_position - source.global_position
		away.y = 0.0
		_flee_dir = away.normalized().rotated(Vector3.UP, randf_range(-0.8, 0.8)) if away.length() > 0.01 else Vector3.FORWARD
		visual.set_core_glow(0.0)
		_set_mode("scatter")
	return ok
