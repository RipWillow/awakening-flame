shader_type sky;
// Hand-painted twilight sky with drifting multi-layer painterly clouds for Aetherreach (WebGL2 / mobile / Adreno 640 FP16 safe).
// 0 texture samplers: uses domain-warped value noise for soft brushstroke breakup and 3 parallax cloud layers.

uniform vec3 top_color : source_color = vec3(0.05, 0.06, 0.19);
uniform vec3 mid_color : source_color = vec3(0.24, 0.21, 0.44);
uniform vec3 horizon_color : source_color = vec3(0.50, 0.36, 0.50);
uniform vec3 glow_color : source_color = vec3(1.0, 0.56, 0.32);
uniform vec3 rose_glow : source_color = vec3(0.95, 0.44, 0.46);
uniform vec3 ground_color : source_color = vec3(0.05, 0.05, 0.09);
uniform vec3 sun_dir = vec3(-0.15, -0.05, -1.0);
uniform vec3 moon1_dir = vec3(0.62, 0.55, -0.56);
uniform vec3 moon2_dir = vec3(-0.35, 0.3, -0.89);
uniform vec3 moon1_color : source_color = vec3(0.92, 0.94, 1.0);
uniform vec3 moon2_color : source_color = vec3(0.62, 0.95, 0.88);
uniform vec3 cloud_dark : source_color = vec3(0.14, 0.13, 0.27);
uniform vec3 cloud_mid : source_color = vec3(0.30, 0.24, 0.42);
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.58, 0.38);
uniform bool clouds = true;
uniform float glow_strength = 1.0;
uniform float cloud_speed = 1.0;

// FP16-safe hashes (max intermediate ~105, well below FP16 max 65504; no sin() overflow).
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
	return mix(
		mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x),
		mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float fbm3(vec2 p) {
	float v = 0.0;
	float a = 0.54;
	mat2 r = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p = r * p * 2.06 + vec2(13.7, 7.3);
		a *= 0.48;
	}
	return v;
}

float fbm4(vec2 p) {
	float v = 0.0;
	float a = 0.52;
	mat2 r = mat2(vec2(0.82, -0.57), vec2(0.57, 0.82));
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = r * p * 2.04 + vec2(5.1, 9.4);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = safe_norm3(EYEDIR, vec3(0.0, 1.0, 0.0));
	float h = clamp(d.y, -1.0, 1.0);
	vec3 sd = safe_norm3(sun_dir, vec3(0.0, 0.0, -1.0));
	vec2 d_xz = safe_norm2(vec2(d.x, d.z), vec2(0.0, -1.0));
	vec2 s_xz = safe_norm2(vec2(sd.x, sd.z), vec2(0.0, -1.0));
	float sa = clamp(dot(d_xz, s_xz), 0.001, 1.0);
	float gs = clamp(glow_strength, 0.0, 1.5);

	// Painterly sky wash: subtle horizontal brush-stroke modulation across the twilight gradient
	vec2 sky_uv = d.xz / (abs(h) + 0.35);
	float brush = fbm3(sky_uv * vec2(0.9, 2.4) + vec2(0.0, h * 3.0));
	float brush_mod = (brush - 0.5) * 0.14;

	float t_mid = smoothstep(0.0, 0.24, h + brush_mod * 0.4);
	float t_top = smoothstep(0.16, 0.82, h + brush_mod * 0.35);
	vec3 col = mix(horizon_color, mid_color, t_mid);
	col = mix(col, top_color, t_top);
	// Soft dusty rose-violet wash across the mid-lower sky
	float mauve_d = (h - 0.14) * 5.2;
	float mauve_band = exp(-min(mauve_d * mauve_d, 20.0)) * (0.35 + 0.65 * brush);
	col = mix(col, rose_glow * 0.55 + mid_color * 0.45, mauve_band * 0.35);

	// Warm burnt-amber / rose-gold horizon afterglow around the set sun
	float band = exp(-min(max(h, 0.0) * 6.5, 20.0)) * (0.28 + 0.72 * pow(sa, 2.5));
	vec3 sunset_hue = mix(rose_glow, glow_color, smoothstep(0.2, 0.9, sa));
	col += sunset_hue * band * 0.95 * gs;
	// Sun halo via chord distance + bounded Gaussian (FP16-safe, no pow near 1.0)
	float sun_dist = length(d - sd);
	float sun_halo = exp(-min(sun_dist * sun_dist * 7.0, 20.0));
	col += glow_color * sun_halo * 0.55 * gs;

	// Subtle twilight stars near the zenith
	float s = hash3(floor(d * 270.0));
	float star_vis = smoothstep(0.14, 0.52, h) * (1.0 - clamp(band * 1.1, 0.0, 1.0));
	float twinkle = 0.75 + 0.25 * sin(mod(TIME * 2.2 + s * 40.0, 6.2831853));
	vec3 star = vec3(step(0.9964, s)) * star_vis * twinkle * 0.95;

	float cloud_occ = 0.0;
	if (clouds && h > -0.01) {
		float h_cl = max(h, 0.0);
		vec2 dome = d.xz / (h_cl + 0.14);
		float hor_fade = smoothstep(0.0, 0.11, h_cl);
		float zen_fade = 1.0 - smoothstep(0.65, 0.98, h_cl) * 0.38;
		float t = mod(TIME * cloud_speed, 1000.0);

		// Layer 1: High wispy painterly cirrus streaks (slow drift)
		vec2 uv_cir = dome * vec2(1.15, 0.65) + vec2(t * 0.0045, t * 0.0018);
		float w_cir = vnoise(uv_cir * 1.8 + vec2(2.1, 4.7));
		float n_cir = fbm3(uv_cir + vec2(w_cir * 0.65, -w_cir * 0.35));
		float m_cir = smoothstep(0.52, 0.80, n_cir) * hor_fade * (1.0 - smoothstep(0.75, 0.98, h_cl) * 0.25) * 0.45;
		vec3 c_cir = mix(cloud_mid * 1.15, mix(rose_glow, cloud_lit, 0.6) * gs, clamp(pow(sa, 1.6) * 0.7 + 0.2, 0.0, 1.0));
		col = mix(col, c_cir, m_cir);
		cloud_occ = max(cloud_occ, m_cir * 0.7);

		// Layer 2: Sculpted painterly mid-altitude cloud banks (medium drift, domain-warped brush edges)
		vec2 uv_mid = dome * 1.05 + vec2(t * 0.011, t * 0.0045);
		vec2 warp = vec2(fbm3(uv_mid * 0.9 + vec2(1.7, 9.2)), fbm3(uv_mid * 0.9 + vec2(8.3, 2.8)));
		float n_mid = fbm4(uv_mid + (warp - 0.5) * 0.75);
		// Sample slightly toward sun for painterly rim/underside lighting
		float n_sun = fbm3(uv_mid - s_xz * 0.14 + (warp - 0.5) * 0.75);
		float m_mid = smoothstep(0.46, 0.74, n_mid) * hor_fade * zen_fade;
		float edge_lit = clamp((n_mid - n_sun) * 2.6 + 0.45, 0.0, 1.0);
		float sun_wash = clamp(pow(sa, 1.8) * exp(-min(h_cl * 2.2, 20.0)) * 1.15 + edge_lit * 0.45, 0.0, 1.0);
		vec3 c_mid = mix(cloud_dark, cloud_mid, smoothstep(0.46, 0.68, n_mid));
		c_mid = mix(c_mid, mix(rose_glow, cloud_lit, 0.72) * gs, sun_wash * 0.85);
		// Soft painterly horizon haze blend on distant clouds
		c_mid = mix(horizon_color * 0.85 + sunset_hue * band * 0.5, c_mid, smoothstep(0.02, 0.22, h_cl));
		col = mix(col, c_mid, m_mid * 0.88);
		cloud_occ = max(cloud_occ, m_mid * 0.95);

		// Layer 3: Lower faster warm-lit wisps hugging the twilight horizon
		vec2 uv_low = dome * 1.75 + vec2(t * 0.018, t * 0.007);
		float n_low = fbm3(uv_low + vec2(warp.y * 0.4, -warp.x * 0.4));
		float m_low = smoothstep(0.56, 0.82, n_low) * smoothstep(0.01, 0.10, h_cl) * (1.0 - smoothstep(0.18, 0.48, h_cl));
		vec3 c_low = mix(cloud_dark * 1.05, cloud_lit * 1.08 * gs, clamp(pow(sa, 1.5) * 0.85 + 0.25, 0.0, 1.0));
		col = mix(col, c_low, m_low * 0.62);
		cloud_occ = max(cloud_occ, m_low * 0.65);
	}

	col += star * (1.0 - clamp(cloud_occ, 0.0, 1.0));

	// Twin moons of Aetherreach — chord distance avoids FP16 smoothstep edge collapse near dot==1.0
	vec3 m1_dir = safe_norm3(moon1_dir, vec3(0.62, 0.55, -0.56));
	vec3 m2_dir = safe_norm3(moon2_dir, vec3(-0.35, 0.30, -0.89));
	float dist1 = length(d - m1_dir);
	float dist2 = length(d - m2_dir);
	float disc1 = 1.0 - smoothstep(0.0412, 0.0490, dist1);
	float disc2 = 1.0 - smoothstep(0.0253, 0.0316, dist2);
	float crater1 = hash3(floor(d * 240.0));
	vec3 m1_surf = clamp(moon1_color * (0.90 + 0.10 * crater1), vec3(0.0), vec3(1.0));
	vec3 m2_surf = clamp(moon2_color * 0.96, vec3(0.0), vec3(1.0));
	col = mix(col, m1_surf, disc1 * (1.0 - cloud_occ * 0.65));
	col += moon1_color * exp(-min(dist1 * dist1 * 70.0, 20.0)) * 0.38;
	col = mix(col, m2_surf, disc2 * (1.0 - cloud_occ * 0.65));
	col += moon2_color * exp(-min(dist2 * dist2 * 130.0, 20.0)) * 0.26;

	col = mix(ground_color, col, smoothstep(-0.12, 0.01, h));
	col = clamp(col, vec3(0.0), vec3(1.0));
	bvec3 bad = bvec3(isnan(col.r) || isinf(col.r), isnan(col.g) || isinf(col.g), isnan(col.b) || isinf(col.b));
	COLOR = mix(col, clamp(horizon_color, vec3(0.0), vec3(1.0)), bad);
}
