class_name Projectile
extends Area3D
## Bolt projectile (Gabriel's fire-cast, Elira's Bluefire, Aeryn's light, Sentinel arcs).

var direction: Vector3 = Vector3.FORWARD
var speed: float = 18.0
var damage: float = 10.0
var team: int = 0
var life: float = 2.2
var color: Color = Color(1, 0.5, 0.1)
var knock: float = 3.0
var _done: bool = false


static func fire(parent: Node, from: Vector3, dir: Vector3, p_team: int, p_damage: float, p_color: Color, p_speed: float = 18.0, size: float = 0.18) -> Projectile:
	var p := Projectile.new()
	p.direction = dir.normalized() if dir.length() > 0.001 else Vector3.FORWARD
	p.team = p_team
	p.damage = p_damage
	p.color = p_color
	p.speed = p_speed
	p._build(size)
	p.position = from
	parent.add_child(p)
	return p


func _build(size: float) -> void:
	monitoring = true
	monitorable = false
	collision_layer = 0
	collision_mask = Actor.LAYER_WORLD | (Actor.LAYER_ENEMY if team == 0 else Actor.LAYER_PARTY)
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = size
	cs.shape = sp
	add_child(cs)
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = size
	sm.height = size * 2.0
	sm.radial_segments = 10
	sm.rings = 5
	core.mesh = sm
	core.material_override = Combat.unshaded(color.lightened(0.5))
	add_child(core)
	var halo := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = size * 2.0
	hm.height = size * 4.0
	hm.radial_segments = 10
	hm.rings = 5
	halo.mesh = hm
	halo.material_override = Combat.unshaded(Color(color.r, color.g, color.b, 0.35), true)
	add_child(halo)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 1.6
	light.omni_range = 4.0
	add_child(light)
	var trail := CPUParticles3D.new()
	trail.amount = 14
	trail.lifetime = 0.35
	trail.local_coords = false
	trail.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	trail.emission_sphere_radius = size * 0.6
	trail.direction = Vector3.UP
	trail.spread = 60.0
	trail.initial_velocity_min = 0.2
	trail.initial_velocity_max = 0.8
	trail.gravity = Vector3(0, 1.5, 0)
	var tm := SphereMesh.new()
	tm.radius = size * 0.35
	tm.height = size * 0.7
	tm.radial_segments = 6
	tm.rings = 3
	tm.material = Combat.unshaded(color)
	trail.mesh = tm
	add_child(trail)
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	life -= delta
	if life <= 0.0:
		queue_free()


func _on_body_entered(b: Node3D) -> void:
	if _done:
		return
	if b is Actor:
		var a := b as Actor
		if a.team == team:
			return
		if a.dead:
			return
		a.take_damage(damage, self, knock)
	_done = true
	Combat.spawn_burst(get_parent(), global_position, color, 14, 3.5)
	queue_free()
