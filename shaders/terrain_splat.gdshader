shader_type spatial;
// Ashen Wilds terrain: 4 CC0 PBR layers (ambientCG) blended by a baked splat mask (R=dirt path, G=forest floor,
// B=rock, rest=grass), height-aware transitions, anti-tiling macro variation, faint teal ley veins.
// hq=false (Low graphics) skips normal maps and the second macro sample.

uniform sampler2D splat : filter_linear, repeat_disable;
uniform vec4 splat_rect = vec4(-30.0, -180.0, 60.0, 200.0); // x0, z0, width, depth (metres)
uniform sampler2D grass_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D path_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D forest_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D path_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec4 tiles = vec4(0.33, 0.25, 0.4, 0.22); // repeats per metre: grass, forest, path, rock
uniform vec3 grass_tint : source_color = vec3(0.62, 0.78, 0.66); // pulls the grass toward the ashen teal of the wilds
uniform float macro_strength = 0.35;
uniform vec3 layer_gain = vec3(0.62, 0.5, 0.75); // forest, path, rock brightness (night-time ashen look)
uniform bool hq = true;
uniform vec3 vein_color : source_color = vec3(0.2, 0.85, 0.8);
uniform float vein_strength = 0.35;

varying vec3 wpos;

float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), u.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// world-XZ texture space for every mesh using this material (ground plane and mounds)
	TANGENT = normalize(cross(NORMAL, vec3(0.0, 0.0, 1.0)) + vec3(1e-4, 0.0, 0.0));
	BINORMAL = normalize(cross(TANGENT, NORMAL));
}

void fragment() {
	vec2 p = wpos.xz;
	vec4 m = texture(splat, (p - splat_rect.xy) / splat_rect.zw);
	float n1 = vnoise(p * 0.08);
	float n2 = vnoise(p * 0.5 + 11.0);
	vec3 cg = texture(grass_alb, p * tiles.x).rgb * grass_tint;
	vec3 cf = texture(forest_alb, p * tiles.y).rgb;
	vec3 cp = texture(path_alb, p * tiles.z).rgb;
	vec3 cr = texture(rock_alb, p * tiles.w).rgb;
	if (hq) {
		// break up repetition with a rotated, larger sample
		mat2 rot = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8));
		vec2 q = rot * p;
		cg = mix(cg, texture(grass_alb, q * tiles.x * 0.37).rgb * grass_tint, n1 * 0.5);
		cf = mix(cf, texture(forest_alb, q * tiles.y * 0.41).rgb, n1 * 0.5);
	}
	// height-aware weights: bright/raised texels of a layer win at the transitions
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
	ALBEDO = c;
	ROUGHNESS = dot(w, vec4(0.92, 0.95, 0.88, 0.8));
	if (hq) {
		vec3 nn = texture(grass_nrm, p * tiles.x).rgb * w.x + texture(forest_nrm, p * tiles.y).rgb * w.y
			+ texture(path_nrm, p * tiles.z).rgb * w.z + texture(rock_nrm, p * tiles.w).rgb * w.w;
		NORMAL_MAP = nn;
		NORMAL_MAP_DEPTH = 1.2;
	}
	float v = abs(vnoise(p * 0.07 + 3.0) - 0.5);
	EMISSION = vein_color * (1.0 - smoothstep(0.0, 0.016, v)) * vein_strength * (w.x + w.y) * (0.7 + 0.3 * sin(TIME * 1.5 + p.y * 0.2));
}
