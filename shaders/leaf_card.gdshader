shader_type spatial;
// Baked leaf cards / impostors for the realistic trees (assets_lib/trees, tools/blender/tree_cards.py).
// Alpha-scissor, volumetric "canopy" normals around canopy_center, layered wind, back-lit translucency, twilight tint.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform vec3 tint : source_color = vec3(0.78, 0.9, 0.86);
uniform vec3 canopy_center = vec3(0.0, 4.0, 0.0);
uniform float canopy_normals = 0.75;
uniform float wind = 0.05;
uniform float tree_height = 6.0;
uniform float alpha_cut = 0.42;
uniform float translucency = 0.55;
uniform vec3 rim_color : source_color = vec3(0.35, 0.6, 0.85);
uniform bool impostor = false;

varying float sway_h;
varying vec3 world_n;

void vertex() {
	vec3 inst = MODEL_MATRIX[3].xyz;
	float ph = inst.x * 0.31 + inst.z * 0.17;
	sway_h = clamp(VERTEX.y / max(tree_height, 0.1), 0.0, 1.0);
	if (!impostor) {
		vec3 n = normalize(VERTEX - canopy_center + vec3(0.0, 0.25 * tree_height, 0.0));
		NORMAL = normalize(mix(NORMAL, n, canopy_normals));
		float t = TIME;
		float big = sin(t * 0.7 + ph) * 0.6 + sin(t * 1.3 + ph * 1.7) * 0.4;
		float small = sin(t * 3.1 + VERTEX.x * 2.0 + VERTEX.z * 2.3 + ph) * 0.35;
		float k = sway_h * sway_h * wind * tree_height;
		VERTEX.x += (big + small) * k;
		VERTEX.z += (big * 0.6 - small * 0.5) * k * 0.7;
		VERTEX.y += small * k * 0.2;
	} else {
		NORMAL = normalize(mix(NORMAL, vec3(0.0, 0.6, 0.0) + NORMAL, 0.5));
		float k = sway_h * sway_h * wind * tree_height * 0.6;
		VERTEX.x += sin(TIME * 0.7 + ph) * k;
	}
	world_n = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec4 t = texture(albedo_tex, UV);
	if (t.a < alpha_cut) {
		discard;
	}
	vec3 c = t.rgb * tint;
	// slightly darker deep inside the canopy, lighter at the top
	c *= mix(0.65, 1.1, sway_h);
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = c;
	ROUGHNESS = 0.7;
	SPECULAR = 0.3;
	BACKLIGHT = c * translucency;
	EMISSION = rim_color * fres * 0.04;
	AO = mix(0.55, 1.0, sway_h);
	AO_LIGHT_AFFECT = 0.4;
}
