shader_type spatial;
render_mode cull_disabled;
// Foliage / grass for MultiMesh: dark teal leaves with per-instance hue variation,
// a CC0 grass texture for breakup, wind sway by object height and an iridescent rim.
uniform vec3 base_color : source_color = vec3(0.16, 0.3, 0.28);
uniform vec3 tip_color : source_color = vec3(0.35, 0.55, 0.48);
uniform vec3 shimmer_color : source_color = vec3(0.3, 0.65, 0.95);
uniform float shimmer = 0.12;
uniform sampler2D detail : source_color, filter_linear_mipmap, repeat_enable;
uniform float detail_tile = 0.7;
uniform float sway = 0.06;
uniform float height_ref = 3.0;
uniform float variation = 0.35;
uniform float normal_up = 0.35;
varying vec3 wp;
varying float h;
varying float rnd;

void vertex() {
	vec3 inst = MODEL_MATRIX[3].xyz;
	rnd = fract(sin(dot(inst.xz, vec2(12.9898, 78.233))) * 43758.5453);
	h = clamp(VERTEX.y / height_ref, 0.0, 1.0);
	float ph = inst.x * 0.37 + inst.z * 0.29;
	float w = h * h * sway;
	VERTEX.x += sin(TIME * 1.3 + ph) * w;
	VERTEX.z += cos(TIME * 1.07 + ph * 1.3) * w * 0.7;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	// bias toward world up (view space) so thin cards light like the ground they stand on
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, normal_up));
	vec3 d = texture(detail, wp.xz * detail_tile + wp.y * 0.3).rgb;
	vec3 c = mix(base_color, tip_color, h);
	c *= 1.0 + (rnd - 0.5) * variation * 2.0;
	c *= 0.55 + 0.9 * dot(d, vec3(0.333));
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = c;
	ROUGHNESS = 0.85;
	SPECULAR = 0.12;
	EMISSION = mix(shimmer_color, shimmer_color.bgr, rnd) * fres * shimmer * (0.4 + h);
}
