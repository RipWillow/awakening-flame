shader_type spatial;
// Six-legged critters (WORLD_LOOK s2) and moths. mode 0: beetle scuttling in loops on the ground with pauses, legs ticking.
// mode 1: moth fluttering around its anchor. Iridescent shells. All motion in the vertex shader.
render_mode cull_disabled;
uniform int mode = 0;
uniform vec3 shell_a : source_color = vec3(0.08, 0.35, 0.3);
uniform vec3 shell_b : source_color = vec3(0.35, 0.12, 0.45);
uniform vec3 wing : source_color = vec3(0.75, 0.72, 0.62);
uniform float fade_dist = 18.0;

varying float part;
varying float rnd;

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	rnd = c.r;
	part = COLOR.r; // 0 body, 1 leg / wing
	float t = TIME * (0.6 + c.g * 0.8) + c.r * 50.0;
	vec3 v = VERTEX;
	vec3 off;
	float yaw;
	if (mode == 0) {
		float go = smoothstep(0.2, 0.5, sin(t * 0.7)) ; // scuttle, pause
		float a = t * 0.5 * (0.3 + go);
		float r = 0.35 + c.b * 0.5;
		off = vec3(cos(a) * r, 0.0, sin(a) * r);
		yaw = -a;
		if (part > 0.5) { v.y += sin(TIME * 30.0 + v.x * 40.0 + v.z * 30.0) * 0.004 * go; }
	} else {
		off = vec3(sin(t * 1.3) * 0.6 + sin(t * 3.7) * 0.15, 0.6 + sin(t * 0.9) * 0.35, cos(t * 1.1) * 0.6);
		yaw = t * 1.3;
		if (part > 0.5) { float f = sin(TIME * 38.0 + c.r * 9.0); v.y += abs(v.x) * f * 1.6; }
	}
	float cs = cos(yaw), sn = sin(yaw);
	v = vec3(v.x * cs - v.z * sn, v.y, v.x * sn + v.z * cs);
	vec3 w = (MODEL_MATRIX * vec4(v + off, 1.0)).xyz;
	float d = length(w - CAMERA_POSITION_WORLD);
	if (d > fade_dist) { w = vec3(0.0, -100.0, 0.0); }
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}

void fragment() {
	float fres = pow(max(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 0.0001), 2.0);
	if (mode == 0) {
		vec3 s = mix(shell_a, shell_b, fres + 0.3 * sin(rnd * 20.0));
		ALBEDO = clamp(part > 0.5 ? vec3(0.03) : s, vec3(0.0), vec3(1.0));
		ROUGHNESS = 0.35;
		METALLIC = 0.4;
	} else {
		ALBEDO = clamp(wing * (0.8 + 0.4 * rnd), vec3(0.0), vec3(1.0));
		ROUGHNESS = 0.9;
		BACKLIGHT = wing * 0.5;
	}
}
