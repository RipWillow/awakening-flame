shader_type sky;
// Twilight sky for Aetherreach: violet-blue zenith, a warm afterglow band toward the set sun,
// drifting clouds lit from below, stars and the twin moons. clouds=false on Low graphics.
// Adreno 640 / FP16 safe: no smoothstep near dot==1.0, no FP16-overflowing hashes, bounded Gaussian halos.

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
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float hash2(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec3 safe_norm3(vec3 v, vec3 fallback) {
	float len = length(v);
	return len > 0.001 ? (v / len) : fallback;
}

vec2 safe_norm2(vec2 v, vec2 fallback) {
	float len = length(v);
	return len > 0.001 ? (v / len) : fallback;
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

void sky() {
	vec3 d = safe_norm3(EYEDIR, vec3(0.0, 1.0, 0.0));
	float h = clamp(d.y, -1.0, 1.0);
	vec3 sd = safe_norm3(sun_dir, vec3(0.0, 0.0, -1.0));
	float sa = clamp(dot(safe_norm2(vec2(d.x, d.z), vec2(0.0, -1.0)), safe_norm2(vec2(sd.x, sd.z), vec2(0.0, -1.0))), 0.001, 1.0);
	float gs = clamp(glow_strength, 0.0, 1.5);
	vec3 col = mix(horizon_color, mid_color, smoothstep(0.0, 0.22, h));
	col = mix(col, top_color, smoothstep(0.18, 0.85, h));
	// afterglow: warm band hugging the horizon, strongest toward the sun
	float band = exp(-min(max(h, 0.0) * 7.0, 20.0)) * (0.25 + 0.75 * pow(sa, 3.0));
	col += glow_color * band * 0.9 * gs;
	float sun_dist = length(d - sd);
	col += glow_color * exp(-min(sun_dist * sun_dist * 9.0, 20.0)) * 0.6 * gs;
	// stars fade out near the horizon and the glow
	float s = hash3(floor(d * 260.0));
	float star_vis = smoothstep(0.12, 0.5, h) * (1.0 - clamp(band, 0.0, 1.0));
	vec3 star = vec3(step(0.9966, s)) * star_vis * 0.9;
	if (clouds && h > 0.0) {
		float t = mod(TIME, 1000.0);
		vec2 uv = d.xz / (h + 0.12) * 1.6 + vec2(t * 0.004, t * 0.0015);
		float n = vnoise(uv) * 0.55 + vnoise(uv * 2.3 + 3.1) * 0.3 + vnoise(uv * 5.1 + 7.7) * 0.15;
		float cm = smoothstep(0.5, 0.78, n) * smoothstep(0.0, 0.12, h) * (1.0 - smoothstep(0.55, 0.95, h) * 0.6);
		float lit = clamp(pow(sa, 2.0) * exp(-min(h * 3.0, 20.0)) + (n - 0.6) * 0.8, 0.0, 1.0);
		vec3 cc = mix(cloud_dark, cloud_lit * gs, lit);
		col = mix(col, cc, cm * 0.85);
		star *= 1.0 - cm;
	}
	col += star;
	vec3 m1_dir = safe_norm3(moon1_dir, vec3(0.62, 0.55, -0.56));
	vec3 m2_dir = safe_norm3(moon2_dir, vec3(-0.35, 0.30, -0.89));
	float dist1 = length(d - m1_dir);
	float dist2 = length(d - m2_dir);
	float disc1 = 1.0 - smoothstep(0.0412, 0.0490, dist1);
	float disc2 = 1.0 - smoothstep(0.0253, 0.0316, dist2);
	float crater1 = hash3(floor(d * 240.0));
	col = mix(col, clamp(moon1_color * (0.90 + 0.10 * crater1), vec3(0.0), vec3(1.0)), disc1);
	col += moon1_color * exp(-min(dist1 * dist1 * 80.0, 20.0)) * 0.35;
	col = mix(col, clamp(moon2_color * 0.96, vec3(0.0), vec3(1.0)), disc2);
	col += moon2_color * exp(-min(dist2 * dist2 * 140.0, 20.0)) * 0.25;
	col = mix(ground_color, col, smoothstep(-0.12, 0.01, h));
	col = clamp(col, vec3(0.0), vec3(1.0));
	bvec3 bad = bvec3(isnan(col.r) || isinf(col.r), isnan(col.g) || isinf(col.g), isnan(col.b) || isinf(col.b));
	COLOR = mix(col, clamp(horizon_color, vec3(0.0), vec3(1.0)), bad);
}
