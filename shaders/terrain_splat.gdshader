shader_type spatial;
// Ashen Wilds terrain (WORLD_LOOK.md s2, s4, s5): CC0 ambientCG layers blended by a baked splat mask
// inside the Chapter 1 corridor, transitioning smoothly to procedural open-world grass/forest/rock
// across the full 1,500 m x 1,500 m valley (stays at 13 sampler2D uniforms).

uniform sampler2D splat : filter_linear, repeat_disable;
uniform vec4 splat_rect = vec4(-30.0, -180.0, 60.0, 200.0);
uniform sampler2D grass_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D path_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D forest_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D path_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D gravel_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D moss_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec4 tiles = vec4(0.33, 0.3, 0.4, 0.22); // per metre: grass, forest, path, rock
uniform vec2 tiles2 = vec2(0.6, 0.35); // gravel, moss
uniform vec3 grass_tint : source_color = vec3(0.7, 0.84, 0.74);
uniform float macro_strength = 0.35;
uniform vec3 layer_gain = vec3(0.78, 0.66, 0.85); // forest, path, rock
uniform float moss_amount = 0.25;
uniform float detail_strength = 0.6;
uniform bool hq = true;
uniform vec3 vein_color : source_color = vec3(0.2, 0.85, 0.8);
uniform float vein_strength = 0.35;
uniform vec3 iridescence : source_color = vec3(0.25, 0.6, 0.85);
uniform float water_y = -0.25;
uniform float cliff_start = 0.86;
uniform float cliff_full = 0.68;

varying vec3 wpos;
varying vec3 wnorm;

float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), u.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz + vec3(0.0, 1e-4, 0.0));
	TANGENT = normalize(cross(NORMAL, vec3(0.0, 0.0, 1.0)) + vec3(1e-4, 0.0, 0.0));
	BINORMAL = normalize(cross(TANGENT, NORMAL) + vec3(0.0, 0.0, 1e-4));
}

void fragment() {
	vec2 p = wpos.xz;
	vec2 suv = (p - splat_rect.xy) / vec2(abs(splat_rect.z) < 1e-4 ? 1.0 : splat_rect.z, abs(splat_rect.w) < 1e-4 ? 1.0 : splat_rect.w);
	vec4 m_splat = texture(splat, clamp(suv, vec2(0.002), vec2(0.998)));
	// Smoothly transition from baked corridor splat to procedural open-world biome weights outside splat_rect
	float in_x = smoothstep(-0.08, 0.04, suv.x) * (1.0 - smoothstep(0.96, 1.08, suv.x));
	float in_y = smoothstep(-0.06, 0.03, suv.y) * (1.0 - smoothstep(0.97, 1.06, suv.y));
	float splat_w = in_x * in_y;

	float n0 = vnoise(p * 0.012 + 4.3);
	float n1 = vnoise(p * 0.08);
	float n2 = vnoise(p * 0.5 + 11.0);
	float n3 = vnoise(p * 1.7 + 5.0);

	// Procedural open-world weights: rolling meadows, forest patches, high rocky ridges, and sandy lookout spiral trail
	float ow_forest = smoothstep(0.42, 0.72, n0 * 0.75 + n1 * 0.25);
	float ow_rock = smoothstep(22.0, 44.0, wpos.y) * 0.65;
	// Subtle packed dirt highlight on the Central Lookout spiral climb
	vec2 lk_rel = p - vec2(110.0, -75.0);
	float lk_d = length(lk_rel);
	float ow_path = 0.0;
	if (lk_d > 10.0 && lk_d < 60.0) {
		float ang = atan(lk_rel.y, lk_rel.x);
		float da = mod(ang - 2.65, 6.2831853);
		float best_dr = 99.0;
		for (int tk = 0; tk < 2; tk++) {
			float th = da + float(tk) * 6.2831853;
			if (th >= -0.15 && th <= 9.58) {
				float u = clamp(th / 9.424778, 0.0, 1.0);
				float rc = mix(56.0, 12.0, u);
				best_dr = min(best_dr, abs(lk_d - rc));
			}
		}
		ow_path = 1.0 - smoothstep(2.2, 4.4, best_dr);
	}
	vec4 m_outer = vec4(ow_path * 0.85, ow_forest * (1.0 - ow_path) * 0.78, ow_rock * (1.0 - ow_path), 0.0);
	vec4 m = mix(m_outer, m_splat, splat_w);

	vec3 cg = texture(grass_alb, p * tiles.x).rgb * grass_tint;
	vec3 cf = texture(forest_alb, p * tiles.y).rgb;
	vec3 cp = texture(path_alb, p * tiles.z).rgb;
	vec3 cr = texture(rock_alb, p * tiles.w).rgb;
	float gravel = 0.0;
	float moss = 0.0;
	if (hq) {
		mat2 rot = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8));
		vec2 q = rot * p;
		cg = mix(cg, texture(grass_alb, q * tiles.x * 0.37).rgb * grass_tint, n1 * 0.5);
		cf = mix(cf, texture(forest_alb, q * tiles.y * 0.41).rgb, n1 * 0.5);
		float verge = m.r * (1.0 - m.r) * 4.0;
		gravel = clamp(max(verge * 0.9, m.b * 0.7) * smoothstep(0.35, 0.65, n2 + n3 * 0.3), 0.0, 1.0);
		vec3 cgv = texture(gravel_alb, p * tiles2.x).rgb * 0.85;
		cr = mix(cr, cgv, 0.45);
		cp = mix(cp, cgv, gravel);
		moss = smoothstep(0.55, 0.8, n1 * 0.6 + n2 * 0.4) * moss_amount * (1.0 - m.r);
		vec3 cm = texture(moss_alb, p * tiles2.y).rgb * vec3(0.5, 0.7, 0.5);
		cg = mix(cg, cm, moss);
		cf = mix(cf, cm, moss * 0.7);
	}
	float hg = dot(cg, vec3(0.33)) * 0.6 + 0.2;
	float hf = dot(cf, vec3(0.33)) * 0.6 + 0.2;
	float hp = dot(cp, vec3(0.33)) * 0.6 + 0.25;
	float hr = dot(cr, vec3(0.33)) * 0.6 + 0.3;
	float wgr = clamp(1.0 - m.r - m.g - m.b, 0.0, 1.0);
	vec4 w = vec4(wgr + 0.001, m.g, m.r, m.b) * vec4(hg, hf, hp, hr);
	w = max(w - max(max(w.x, w.y), max(w.z, w.w)) * 0.55, vec4(0.0));
	w /= (w.x + w.y + w.z + w.w + 1e-5);
	vec3 c = cg * w.x + cf * w.y * layer_gain.x + cp * w.z * layer_gain.y + cr * w.w * layer_gain.z;
	c *= mix(1.0 - macro_strength * 0.5, 1.0 + macro_strength * 0.3, n1 * 0.7 + n2 * 0.3);
	float rough = dot(w, vec4(0.92, 0.9, 0.88, 0.8));
	vec3 nn = vec3(0.5, 0.5, 1.0);
	float wet = 0.0;
	float puddle = 0.0;
	if (hq) {
		nn = texture(grass_nrm, p * tiles.x).rgb * w.x + texture(forest_nrm, p * tiles.y).rgb * w.y
			+ mix(texture(path_nrm, p * tiles.z).rgb, texture(gravel_nrm, p * tiles2.x).rgb, gravel) * w.z + texture(rock_nrm, p * tiles.w).rgb * w.w;
		float fade = 1.0 - smoothstep(6.0, 22.0, length(VERTEX));
		vec3 dn = texture(detail_nrm, p * 2.1).rgb;
		nn = normalize(mix(nn, vec3(nn.xy + (dn.xy - 0.5) * detail_strength, nn.z), fade) + vec3(0.0, 0.0, 1e-4));
		wet = m.a;
		puddle = smoothstep(0.62, 0.72, wet * (0.55 + 0.6 * n2));
		c *= mix(1.0, 0.55, wet);
		c = mix(c, c * 0.35, puddle);
		rough = mix(rough, 0.35, wet);
		rough = mix(rough, 0.04, puddle);
		nn = mix(nn, vec3(0.5 + 0.01 * sin(TIME + p.x * 6.0), 0.5, 1.0), puddle);
		float fres = pow(max(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 0.0001), 4.0);
		c += iridescence * fres * (w.x + moss) * 0.12 * (0.6 + 0.4 * sin(p.x * 0.9 + p.y * 0.7));
	}
	// Steep-slope triplanar cliff rock (reuses rock_alb & rock_nrm)
	float slope_mask = 1.0 - smoothstep(cliff_full, cliff_start, wnorm.y);
	if (slope_mask > 0.01) {
		vec3 tb = pow(max(abs(wnorm), vec3(0.0001)), vec3(4.0));
		tb /= (tb.x + tb.y + tb.z + 1e-4);
		vec3 cliff_c = texture(rock_alb, wpos.zy * tiles.w).rgb * tb.x
			+ texture(rock_alb, wpos.xz * tiles.w).rgb * tb.y
			+ texture(rock_alb, wpos.xy * tiles.w).rgb * tb.z;
		c = mix(c, cliff_c * layer_gain.z * 0.88, slope_mask);
		rough = mix(rough, 0.82, slope_mask);
	}
	// Wet riverbed pebbles & bank darkening below waterline (reuses gravel_alb & gravel_nrm)
	float bank_wet = 1.0 - smoothstep(water_y - 0.10, water_y + 0.35, wpos.y);
	float submerge = 1.0 - smoothstep(water_y - 0.25, water_y + 0.05, wpos.y);
	if (bank_wet > 0.01) {
		vec3 peb_c = texture(gravel_alb, p * tiles2.x).rgb * 0.72;
		c = mix(c, peb_c, submerge * 0.85);
		c *= mix(1.0, 0.52, bank_wet);
		rough = mix(rough, 0.22, bank_wet);
		if (hq) {
			vec3 peb_n = texture(gravel_nrm, p * tiles2.x).rgb;
			nn = normalize(mix(nn, peb_n, submerge * 0.8) + vec3(0.0, 0.0, 1e-4));
		}
	}
	ALBEDO = clamp(c, vec3(0.0), vec3(1.0));
	ROUGHNESS = clamp(rough, 0.30, 1.0);
	SPECULAR = mix(0.4, 0.5, max(puddle, bank_wet * 0.7));
	NORMAL_MAP = nn;
	NORMAL_MAP_DEPTH = 1.2;
	float v = abs(vnoise(p * 0.07 + 3.0) - 0.5);
	float v2 = abs(vnoise(p * 0.23 + 17.0) - 0.5);
	float vein = (1.0 - smoothstep(0.0, 0.016, v)) + (1.0 - smoothstep(0.0, 0.01, v2)) * 0.5 * (w.y + moss);
	EMISSION = clamp(vein_color * vein * vein_strength * (w.x + w.y) * (1.0 - puddle) * (1.0 - submerge) * (0.7 + 0.3 * sin(TIME * 1.5 + p.y * 0.2)), vec3(0.0), vec3(1.0));
}
