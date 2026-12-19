shader_type spatial;
// Animated river & pond water (WebGL2 / mobile safe): broad flowing normal ripples, twilight Fresnel sky reflection,
// analytical depth tint baked in COLOR.r (no hint_depth_texture), soft feathered shoreline, and gentle foam.
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform sampler2D water_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 shallow_color : source_color = vec3(0.05, 0.24, 0.30);
uniform vec3 deep_color : source_color = vec3(0.018, 0.08, 0.14);
uniform vec3 sky_reflect : source_color = vec3(0.32, 0.42, 0.62);
uniform vec3 warm_glint : source_color = vec3(0.88, 0.56, 0.42);
uniform vec3 foam_color : source_color = vec3(0.68, 0.80, 0.86);
uniform float flow_speed = 0.16;
uniform float normal_scale = 0.28;

varying float v_depth;
varying float v_flow;
varying vec3 v_wpos;

void vertex() {
	v_depth = COLOR.r;
	v_flow = COLOR.g;
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = clamp(v_depth, 0.0, 1.0);
	float edge_alpha = smoothstep(0.01, 0.16, d);
	if (edge_alpha < 0.01) {
		discard;
	}

	float t = TIME * flow_speed * mix(0.35, 1.0, v_flow);
	vec2 uv1 = v_wpos.xz * 0.14 + vec2(0.0, -t);
	vec2 uv2 = v_wpos.xz * 0.21 * mat2(vec2(0.86, -0.5), vec2(0.5, 0.86)) + vec2(t * 0.32, -t * 0.65);
	vec3 n1 = texture(water_nrm, uv1).rgb * 2.0 - 1.0;
	vec3 n2 = texture(water_nrm, uv2).rgb * 2.0 - 1.0;
	vec3 nrm = normalize(vec3((n1.xy + n2.xy) * normal_scale, 1.0));

	vec3 base = mix(shallow_color, deep_color, smoothstep(0.06, 0.72, d));
	float fres = pow(max(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 0.0001), 3.6);
	vec3 refl = mix(sky_reflect, warm_glint, smoothstep(0.2, 0.9, nrm.x + 0.5) * 0.28);
	vec3 col = mix(base, refl, fres * 0.58);

	// Gentle animated shoreline foam where water meets the bank
	float wave = sin(v_wpos.x * 2.2 + v_wpos.z * 2.6 - TIME * 2.4) * 0.5 + 0.5;
	float shore = (1.0 - smoothstep(0.04, 0.20 + wave * 0.06, d)) * smoothstep(0.01, 0.06, d);
	col = mix(col, foam_color, shore * 0.52);

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	ROUGHNESS = clamp(mix(0.30, 0.45, shore), 0.30, 1.0);
	SPECULAR = 0.55;
	NORMAL_MAP = nrm * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.35;
	ALPHA = edge_alpha * clamp(mix(0.62, 0.92, smoothstep(0.05, 0.55, d)) + shore * 0.2 + fres * 0.15, 0.0, 0.95);
}
