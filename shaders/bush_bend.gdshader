shader_type spatial;
// Interactive bush/fern/reed/bramble shader: preserves packed glTF albedo/alpha, adds wind sway
// and radial push-away from Gabriel anchored at VERTEX.y == 0.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

global uniform vec3 player_pos;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float alpha_cut = 0.4;
uniform float height_ref = 1.1;
uniform float sway = 0.04;
uniform float bend_radius = 1.45;
uniform float bend_strength = 0.32;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = clamp(VERTEX.y / max(height_ref, 0.1), 0.0, 1.0);
	float w = h * h;
	float ph = root.x * 0.37 + root.z * 0.29;
	VERTEX.x += sin(TIME * 1.4 + ph) * sway * w;
	VERTEX.z += cos(TIME * 1.1 + ph * 1.3) * sway * 0.7 * w;
	vec2 d = wp.xz - player_pos.xz;
	float dist = length(d);
	float v_gate = 1.0 - smoothstep(0.8, 2.0, abs(root.y - player_pos.y));
	float push = (1.0 - smoothstep(0.2, bend_radius, dist)) * v_gate * w * bend_strength;
	vec2 dir = d / max(dist, 0.001);
	vec3 pl = (inverse(MODEL_MATRIX) * vec4(dir.x, 0.0, dir.y, 0.0)).xyz;
	VERTEX += pl * push;
	VERTEX.y -= push * 0.28;
}

void fragment() {
	vec4 t = texture(albedo_tex, UV);
	if (t.a < alpha_cut) {
		discard;
	}
	ALBEDO = clamp(t.rgb * tint, vec3(0.0), vec3(1.0));
	ROUGHNESS = 0.82;
	SPECULAR = 0.18;
	BACKLIGHT = ALBEDO * 0.35;
}
