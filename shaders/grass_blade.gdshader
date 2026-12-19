shader_type spatial;
// Procedural grass blades (WORLD_LOOK s2): per-blade colour variety (green, teal, olive, a few dry straws),
// layered wind with travelling gusts, back-lit translucency, faint iridescent sheen, distance shrink to hide the range cut.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(0.05, 0.075, 0.04);
uniform vec3 tip_green : source_color = vec3(0.36, 0.5, 0.22);
uniform vec3 tip_teal : source_color = vec3(0.26, 0.46, 0.4);
uniform vec3 tip_dry : source_color = vec3(0.62, 0.58, 0.38);
uniform vec3 sheen : source_color = vec3(0.35, 0.7, 1.0);
uniform float wind_strength = 0.12;
uniform vec2 wind_dir = vec2(0.8, 0.6);
uniform float fade_start = 22.0;
uniform float fade_end = 32.0;

varying float hgt;
varying float rnd;

void vertex() {
	hgt = COLOR.r;
	rnd = COLOR.g;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 root = MODEL_MATRIX[3].xyz;
	float d = length(root - CAMERA_POSITION_WORLD);
	float shrink = 1.0 - smoothstep(fade_start, fade_end, d);
	VERTEX.y *= shrink;
	float t = TIME;
	float gust = sin(dot(wp.xz, wind_dir) * 0.15 - t * 1.6) * 0.5 + 0.5;
	float flutter = sin(t * 4.0 + rnd * 30.0 + wp.x * 1.3) * 0.25;
	float bend = hgt * hgt * wind_strength * (0.6 + gust * 1.2 + flutter);
	vec3 wl = (inverse(MODEL_MATRIX) * vec4(wind_dir.x, 0.0, wind_dir.y, 0.0)).xyz;
	VERTEX += wl * bend;
	VERTEX.y -= bend * bend * 0.6;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.6));
}

void fragment() {
	vec3 tip = mix(tip_green, tip_teal, smoothstep(0.6, 0.85, rnd) * 0.8);
	tip = mix(tip, vec3(0.3, 0.42, 0.16), smoothstep(0.2, 0.0, rnd));
	tip = mix(tip, tip_dry, step(0.9, rnd) * 0.85);
	tip *= 0.8 + 0.4 * fract(rnd * 17.3);
	vec3 c = mix(base_color, tip, smoothstep(0.0, 0.9, hgt));
	// midrib line along the blade
	c *= 0.9 + 0.15 * (1.0 - abs(UV.x - 0.5) * 2.0);
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = c;
	ROUGHNESS = 0.55;
	SPECULAR = 0.25;
	BACKLIGHT = c * 0.6 * hgt;
	EMISSION = sheen * fres * hgt * 0.025;
	AO = mix(0.35, 1.0, hgt);
	AO_LIGHT_AFFECT = 0.6;
}
