shader_type spatial;
// Ashen Wilds terrain (WORLD_LOOK.md s2, s4, s5): CC0 ambientCG layers blended by a baked splat mask.
// splat: R = dirt path, G = forest floor (leaf litter), B = rock / gravel banks, A = wetness; the rest is grass.
// High adds: normal maps, fine detail normals, gravel verges, moss blotches, wet banks and puddles that mirror the sky,
// glowing root veins. hq=false (Low graphics) keeps only the 4 albedo layers + veins.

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

varying vec3 wpos;

float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), u.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = normalize(cross(NORMAL, vec3(0.0, 0.0, 1.0)) + vec3(1e-4, 0.0, 0.0));
	BINORMAL = normalize(cross(TANGENT, NORMAL));
}

void fragment() {
	vec2 p = wpos.xz;
	vec4 m = texture(splat, (p - splat_rect.xy) / splat_rect.zw);
	float n1 = vnoise(p * 0.08);
	float n2 = vnoise(p * 0.5 + 11.0);
	float n3 = vnoise(p * 1.7 + 5.0);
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
		// gravel: path verges and stream banks, broken up by noise
		float verge = m.r * (1.0 - m.r) * 4.0;
		gravel = clamp(max(verge * 0.9, m.b * 0.7) * smoothstep(0.35, 0.65, n2 + n3 * 0.3), 0.0, 1.0);
		vec3 cgv = texture(gravel_alb, p * tiles2.x).rgb * 0.85;
		cr = mix(cr, cgv, 0.45);
		cp = mix(cp, cgv, gravel);
		// moss blotches in grass and under the trees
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
		// fine detail normal, fading out with distance
		float fade = 1.0 - smoothstep(6.0, 22.0, length(VERTEX));
		vec3 dn = texture(detail_nrm, p * 2.1).rgb;
		nn = normalize(mix(nn, vec3(nn.xy + (dn.xy - 0.5) * detail_strength, nn.z), fade));
		// wetness from the splat (stream banks, low spots on the path): darker, glossier; puddles mirror the sky
		wet = m.a;
		puddle = smoothstep(0.62, 0.72, wet * (0.55 + 0.6 * n2));
		c *= mix(1.0, 0.55, wet);
		c = mix(c, c * 0.35, puddle);
		rough = mix(rough, 0.35, wet);
		rough = mix(rough, 0.04, puddle);
		nn = mix(nn, vec3(0.5 + 0.01 * sin(TIME + p.x * 6.0), 0.5, 1.0), puddle);
		// iridescent sheen of the moss and grass at grazing angles (WORLD_LOOK s2)
		float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
		c += iridescence * fres * (w.x + moss) * 0.12 * (0.6 + 0.4 * sin(p.x * 0.9 + p.y * 0.7));
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = mix(0.4, 0.5, puddle);
	NORMAL_MAP = nn;
	NORMAL_MAP_DEPTH = 1.2;
	// glowing root veins under the forest floor and grass (soft, warm ground "veined with faintly glowing roots")
	float v = abs(vnoise(p * 0.07 + 3.0) - 0.5);
	float v2 = abs(vnoise(p * 0.23 + 17.0) - 0.5);
	float vein = (1.0 - smoothstep(0.0, 0.016, v)) + (1.0 - smoothstep(0.0, 0.01, v2)) * 0.5 * (w.y + moss);
	EMISSION = vein_color * vein * vein_strength * (w.x + w.y) * (1.0 - puddle) * (0.7 + 0.3 * sin(TIME * 1.5 + p.y * 0.2));
}
