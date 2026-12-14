extends Node3D
## Ambient six-legged critter: wanders near home and skitters away from Gabriel.

var home: Vector3 = Vector3.ZERO
var _goal: Vector3 = Vector3.ZERO
var _t: float = 0.0


func _ready() -> void:
	home = position
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.25, 0.18, 0.35)
	m.metallic = 0.6
	m.roughness = 0.3
	m.emission_enabled = true
	m.emission = Color(0.4, 0.3, 0.9)
	m.emission_energy_multiplier = 0.4
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.16, 0.07, 0.26)
	body.mesh = bm
	body.material_override = m
	body.position.y = 0.08
	add_child(body)
	for i in 3:
		for sgn in [-1.0, 1.0]:
			var leg := MeshInstance3D.new()
			var lm := BoxMesh.new()
			lm.size = Vector3(0.14, 0.02, 0.02)
			leg.mesh = lm
			leg.material_override = m
			leg.position = Vector3(0.1 * sgn, 0.05, -0.08 + i * 0.08)
			leg.rotation.z = -0.5 * sgn
			add_child(leg)
	_pick()


func _pick() -> void:
	_goal = home + Vector3(randf_range(-4.0, 4.0), 0.0, randf_range(-4.0, 4.0))
	_t = randf_range(1.5, 3.5)


func _process(delta: float) -> void:
	_t -= delta
	var p := GameState.player as Node3D
	if p != null and p.global_position.distance_to(global_position) < 3.0:
		var away := global_position - p.global_position
		away.y = 0.0
		_goal = global_position + away.normalized() * 3.0
		_t = 1.0
	if _t <= 0.0:
		_pick()
	var to := _goal - global_position
	to.y = 0.0
	if to.length() > 0.1:
		global_position += to.normalized() * 2.4 * delta
		rotation.y = atan2(-to.x, -to.z)
