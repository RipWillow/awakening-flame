shader_type sky;
// Twilight sky for Aetherreach: violet-blue zenith, a warm afterglow band toward the set sun,
// drifting clouds lit from below, stars and the twin moons. clouds=false on Low graphics.

uniform vec3 top_color : source_color = vec3(0.04, 0.06, 0.16);
uniform vec3 mid_color : source_color = vec3(0.2, 0.22, 0.42);
uniform vec3 horizon_color : source_color = vec3(0.42, 0.36, 0.52);
uniform vec3 glow_color : source_color = vec3(1.0, 0.56, 0.3);
uniform vec3 ground_color : source_color = vec3(0.05, 0.05, 0.08);
uniform vec3 sun_dir = vec3(-0.15, -0.05, -1.0);
uniform vec3 moon1_dir = vec3(0.62, 0.55, -0.56);
uniform vec3 moon2_dir = vec3(-0.35, 0.3, -0.89);
uniform vec3 moon1_color : source_color = vec3(0.9, 0.93, 1.0);
uniform vec3 moon2_color : source_color = vec3(0.62, 0.95, 0.88);
uniform vec3 cloud_dark : source_color = vec3(0.12, 0.11, 0.22);
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.55, 0.38);
uniform bool clouds = true;
uniform float glow_strength = 1.0;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

void sky() {
	vec3 d = normalize(EYEDIR + vec3(1e-5));
	float h = d.y;
	vec3 sd = normalize(sun_dir + vec3(1e-5));
	float sa = max(dot(normalize(vec3(d.x, 0.0, d.z) + vec3(1e-5, 0.0, 0.0)), normalize(vec3(sd.x, 0.0, sd.z) + vec3(1e-5, 0.0, 0.0))), 0.0);
	vec3 col = mix(horizon_color, mid_color, smoothstep(0.0, 0.22, h));
	col = mix(col, top_color, smoothstep(0.18, 0.85, h));
	// afterglow: warm band hugging the horizon, strongest toward the sun
	float band = exp(-max(h, 0.0) * 7.0) * (0.25 + 0.75 * pow(max(sa, 0.0001), 3.0));
	col += glow_color * band * 0.9 * glow_strength;
	col += glow_color * pow(max(dot(d, sd), 0.0001), 18.0) * 0.6 * glow_strength;
	// stars fade out near the horizon and the glow
	float s = hash3(floor(d * 260.0));
	float star_vis = smoothstep(0.12, 0.5, h) * (1.0 - band);
	vec3 star = vec3(step(0.9966, s)) * star_vis * 0.9;
	if (clouds && h > 0.0) {
		vec2 uv = d.xz / (h + 0.12) * 1.6 + vec2(TIME * 0.004, TIME * 0.0015);
		float n = vnoise(uv) * 0.55 + vnoise(uv * 2.3 + 3.1) * 0.3 + vnoise(uv * 5.1 + 7.7) * 0.15;
		float cm = smoothstep(0.5, 0.78, n) * smoothstep(0.0, 0.12, h) * (1.0 - smoothstep(0.55, 0.95, h) * 0.6);
		float lit = clamp(pow(max(sa, 0.0001), 2.0) * exp(-h * 3.0) + (n - 0.6) * 0.8, 0.0, 1.0);
		vec3 cc = mix(cloud_dark, cloud_lit * glow_strength, lit);
		col = mix(col, cc, cm * 0.85);
		star *= 1.0 - cm;
	}
	col += star;
	float m1 = dot(d, normalize(moon1_dir + vec3(1e-5)));
	float m2 = dot(d, normalize(moon2_dir + vec3(1e-5)));
	float disc1 = smoothstep(0.99880, 0.99915, m1);
	col = mix(col, moon1_color * (1.9 + 0.3 * hash3(floor(d * 900.0))), disc1);
	col += moon1_color * pow(max(m1, 0.0001), 160.0) * 0.35;
	col = mix(col, moon2_color * 1.6, smoothstep(0.99950, 0.99968, m2));
	col += moon2_color * pow(max(m2, 0.0001), 280.0) * 0.25;
	col = mix(ground_color, col, smoothstep(-0.12, 0.01, h));
	COLOR = clamp(col, vec3(0.0), vec3(1.0));
}
