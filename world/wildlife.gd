extends Node3D
## Ambient wildlife (Quaternius CC0 animals): idle / graze / wander around a home point,
## bolt away from the player, sleep when far from the camera. No collision, no combat.

const FLEE_DIST := 7.0
const SLEEP_DIST := 70.0

var home: Vector3
var radius := 7.0
var walk_speed := 1.1
var run_speed := 6.0
var is_clear: Callable = Callable()   # optional (Vector3) -> bool, rejects wander targets
var model: Node3D = null
var ap: AnimationPlayer = null
var anims: Dictionary = {}
var _state := "idle"
var _t := 0.0
var _target := Vector3.ZERO
var _rng := RandomNumberGenerator.new()
var _check_t := 0.0
var _awake := true


static func make(path: String, pos: Vector3, height: float, seed_v: int) -> Node3D:
	var w: Node3D = load("res://world/wildlife.gd").new()
	w.home = pos
	w.position = pos
	w._rng.seed = seed_v
	var ps := load(path) as PackedScene
	w.model = ps.instantiate() as Node3D
	w.add_child(w.model)
	var box := AABB()
	var first := true
	for mi in w.model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var t := Transform3D()
		var c: Node = m
		while c != w.model and c != null:
			if c is Node3D:
				t = (c as Node3D).transform * t
			c = c.get_parent()
		var b: AABB = t * m.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var k := height / maxf(box.size.y, 0.01)
	w.model.scale = Vector3.ONE * k
	w.ap = w.model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if w.ap != null:
		for a in w.ap.get_animation_list():
			var short := String(a).get_slice("|", 1) if String(a).contains("|") else String(a)
			w.anims[short] = a
			if short in ["Walk", "Idle", "Idle_2", "Eating", "Gallop", "Idle_Headlow", "Idle_2_HeadLow"]:
				w.ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	return w


func _ready() -> void:
	rotation.y = _rng.randf() * TAU
	_enter("idle")


func _play(n: String, speed: float = 1.0) -> void:
	if ap == null or not anims.has(n):
		return
	var a: StringName = anims[n]
	if ap.current_animation != a:
		ap.play(a, 0.3, speed)
	else:
		ap.speed_scale = speed


func _enter(s: String) -> void:
	_state = s
	match s:
		"idle":
			_t = _rng.randf_range(2.0, 6.0)
			var pick := ["Idle", "Eating", "Idle_Headlow", "Idle_2"]
			var n: String = pick[_rng.randi() % pick.size()]
			_play(n if anims.has(n) else "Idle")
		"wander":
			for i in 8:
				var a := _rng.randf() * TAU
				var p := home + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(1.5, radius)
				if not is_clear.is_valid() or is_clear.call(p):
					_target = p
					break
			_t = 12.0
			_play("Walk")
		"flee":
			_t = _rng.randf_range(2.5, 3.5)
			_play("Gallop" if anims.has("Gallop") else "Walk", 1.0)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var pl: Node3D = null
	var ch: Variant = GameState.chapter
	if ch != null and is_instance_valid(ch):
		pl = ch.get("player")
	_check_t -= delta
	if _check_t <= 0.0:
		_check_t = 0.5
		var near := cam == null or cam.global_position.distance_to(global_position) < SLEEP_DIST
		if near != _awake:
			_awake = near
			visible = near
			if ap != null:
				if near:
					ap.play()
				else:
					ap.pause()
	if not _awake:
		return
	if pl != null and is_instance_valid(pl) and _state != "flee":
		var dp := global_position - pl.global_position
		dp.y = 0.0
		if dp.length() < FLEE_DIST:
			_target = global_position + dp.normalized() * 12.0
			_target.x = clampf(_target.x, -21.0, 21.0)
			_enter("flee")
	_t -= delta
	match _state:
		"idle":
			if _t <= 0.0:
				_enter("wander")
		"wander":
			if _move_to(_target, walk_speed, delta) or _t <= 0.0:
				_enter("idle")
		"flee":
			_move_to(_target, run_speed, delta)
			if _t <= 0.0:
				home = global_position
				_enter("idle")


func _move_to(p: Vector3, speed: float, delta: float) -> bool:
	var d := p - global_position
	d.y = 0.0
	var dist := d.length()
	if dist < 0.3:
		return true
	var dir := d / dist
	var want := atan2(dir.x, dir.z)
	rotation.y = lerp_angle(rotation.y, want, minf(1.0, delta * 4.0))
	var fwd := Vector3(sin(rotation.y), 0, cos(rotation.y))
	global_position += fwd * minf(speed * delta, dist)
	global_position.x = clampf(global_position.x, -21.5, 21.5)
	return false
