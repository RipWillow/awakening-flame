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
const FIRE_VFX := preload("res://shaders/vfx_fire_plasma.gdshader")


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
	var is_fire := color.r > 0.7 and color.b < 0.35
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = size * (1.25 if is_fire else 1.0)
	sm.height = sm.radius * 2.0
	sm.radial_segments = 14
	sm.rings = 8
	core.mesh = sm
	var pm := ShaderMaterial.new()
	pm.shader = FIRE_VFX
	if is_fire:
		pm.set_shader_parameter("core_color", Color(1.0, 0.96, 0.84))
		pm.set_shader_parameter("flame_color", Color(1.0, 0.42, 0.06))
		pm.set_shader_parameter("smoke_color", Color(0.16, 0.04, 0.02))
		pm.set_shader_parameter("intensity", 3.0)
		pm.set_shader_parameter("displace", size * 0.45)
	else:
		pm.set_shader_parameter("core_color", Color(0.92, 0.98, 1.0))
		pm.set_shader_parameter("flame_color", color)
		pm.set_shader_parameter("smoke_color", color.darkened(0.75))
		pm.set_shader_parameter("intensity", 2.4)
		pm.set_shader_parameter("displace", size * 0.25)
	core.material_override = pm
	add_child(core)
	var halo := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = size * (2.3 if is_fire else 1.9)
	hm.height = hm.radius * 2.0
	hm.radial_segments = 12
	hm.rings = 6
	halo.mesh = hm
	halo.material_override = Combat.unshaded(Color(color.r, color.g, color.b, 0.28), true)
	add_child(halo)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.16) if is_fire else color
	light.light_energy = 2.8 if is_fire else 2.1
	light.omni_range = 6.5 if is_fire else 5.0
	add_child(light)
	var trail := CPUParticles3D.new()
	trail.amount = 24
	trail.lifetime = 0.45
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
