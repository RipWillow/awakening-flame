extends MultiMeshInstance3D
## A small flock of procedural birds (silhouettes) circling high over the wilds.
## Wings flap in the vertex shader; the CPU only moves 6-8 transforms per frame.

var center := Vector3.ZERO
var ring := 18.0
var height := 16.0
var count := 7
var speed := 0.18
var _phase: PackedFloat32Array = PackedFloat32Array()

const SHADER := """
shader_type spatial;
render_mode cull_disabled, unshaded;
uniform vec3 col : source_color = vec3(0.04, 0.035, 0.06);
void vertex() {
	float side = abs(VERTEX.x);
	float ph = MODEL_MATRIX[3].x * 0.7 + MODEL_MATRIX[3].z * 0.3;
	VERTEX.y += side * sin(TIME * 7.0 + ph) * 0.9;
}
void fragment() {
	ALBEDO = col;
}
"""


func _ready() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# body + two swept wings, about 0.9 m span
	var v := [Vector3(0, 0, 0.25), Vector3(0.06, 0, -0.2), Vector3(-0.06, 0, -0.2),
		Vector3(0.05, 0, 0.08), Vector3(0.45, 0, -0.12), Vector3(0.05, 0, -0.1),
		Vector3(-0.05, 0, 0.08), Vector3(-0.05, 0, -0.1), Vector3(-0.45, 0, -0.12)]
	for p in v:
		st.set_normal(Vector3.UP)
		st.add_vertex(p)
	var mesh := st.commit()
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	mat.shader = sh
	mesh.surface_set_material(0, mat)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	multimesh = mm
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in count:
		_phase.append(float(i) / count * TAU + randf() * 0.3)
	custom_aabb = AABB(Vector3(-ring - 4, -4, -ring - 4), Vector3(ring * 2 + 8, 8, ring * 2 + 8))
	position = center + Vector3(0, height, 0)


func _process(delta: float) -> void:
	for i in count:
		_phase[i] += delta * speed * (1.0 + 0.15 * sin(i * 1.7))
		var a := _phase[i]
		var r := ring * (0.8 + 0.2 * sin(i * 2.3))
		var p := Vector3(cos(a) * r, sin(a * 2.0 + i) * 1.5, sin(a) * r)
		var tangent := Vector3(-sin(a), 0, cos(a))
		var b := Basis.looking_at(-tangent, Vector3.UP)
		b = b.scaled(Vector3.ONE * 1.6)
		multimesh.set_instance_transform(i, Transform3D(b, p))
