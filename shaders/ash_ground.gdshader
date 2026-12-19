shader_type spatial;
// Ashen Wilds ground: world-space value noise for ash/moss variation plus faint teal ley veins.

uniform vec3 ash_a : source_color = vec3(0.13, 0.14, 0.14);
uniform vec3 ash_b : source_color = vec3(0.2, 0.23, 0.21);
uniform vec3 moss : source_color = vec3(0.08, 0.17, 0.16);
uniform vec3 vein_color : source_color = vec3(0.2, 0.85, 0.8);
uniform float vein_strength = 0.5;

varying vec3 wpos;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), u.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float n = vnoise(p * 0.15) * 0.6 + vnoise(p * 0.6) * 0.3 + vnoise(p * 2.7) * 0.1;
	vec3 c = mix(ash_a, ash_b, n);
	c = mix(c, moss, smoothstep(0.55, 0.75, vnoise(p * 0.09 + 7.0)) * 0.8);
	ALBEDO = clamp(c, vec3(0.0), vec3(1.0));
	ROUGHNESS = 0.95;
	float v = abs(vnoise(p * 0.07 + 3.0) - 0.5);
	EMISSION = clamp(vein_color * (1.0 - smoothstep(0.0, 0.018, v)) * vein_strength * (0.7 + 0.3 * sin(TIME * 1.5 + p.y * 0.2)), vec3(0.0), vec3(2.5));
}
