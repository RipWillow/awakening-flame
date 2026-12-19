shader_type spatial;
// Creature look for Chapter 1 foes: original albedo recoloured toward an energy palette, fresnel rim,
// scrolling ley bands, emissive "eye" parts, hit flash, and dithered phasing (no transparent pass, phone friendly).
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform vec3 tint : source_color = vec3(1.0);
uniform float recolor = 0.0;
uniform vec3 energy : source_color = vec3(0.3, 0.8, 1.0);
uniform float rim = 1.2;
uniform float rim_power = 2.5;
uniform float bands = 0.0;
uniform float band_speed = 1.2;
uniform float eye = 0.0;
uniform float glow = 0.0;
uniform vec3 flash_color : source_color = vec3(1.0);
uniform float flash = 0.0;
uniform float alpha = 1.0;
uniform float metal = 0.0;
uniform float rough = 0.7;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform float use_normal = 0.0;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap;
uniform vec3 emis_color : source_color = vec3(0.0);
uniform float dissolve = 0.0;

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

float bayer4(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	int i = q.x + q.y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[i] + 0.5) / 16.0;
}

void fragment() {
	vec4 t = texture(albedo_tex, UV) * albedo_color;
	float lum = dot(t.rgb, vec3(0.3, 0.55, 0.15));
	vec3 c = mix(t.rgb, tint * (0.35 + lum * 1.3), recolor);
	float fres = pow(max(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 0.0001), max(rim_power, 0.01));
	float band = 0.0;
	if (bands > 0.0) {
		band = smoothstep(0.75, 1.0, sin((lp.z * 7.0 + lp.y * 3.0) - TIME * band_speed * 6.0) * 0.5 + 0.5) * bands;
	}
	float pulse = 0.85 + 0.15 * sin(TIME * 3.0);
	vec3 e = energy * (fres * rim * pulse + band + glow * 0.8);
	e += energy * eye * 3.0 + vec3(eye * 0.6);
	c = mix(c, flash_color, flash);
	e += flash_color * flash * 1.5;
	if (alpha < 0.99) {
		// phased: mostly rim light, dithered body
		e += energy * fres * 2.0 * (1.0 - alpha);
		if (bayer4(FRAGCOORD.xy) > alpha + fres * 0.6) {
			discard;
		}
	}
	if (dissolve > 0.0) {
		// construct failing: flickering scan-out, sparks along the edge
		float h = fract(sin(dot(floor(lp * 40.0), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
		if (h < dissolve * 1.05) {
			discard;
		}
		e += energy * 3.0 * step(h, dissolve * 1.05 + 0.06);
	}
	ALBEDO = clamp(c, vec3(0.0), vec3(1.0));
	METALLIC = metal;
	ROUGHNESS = clamp(rough * texture(rough_tex, UV).g, 0.30, 1.0);
	EMISSION = clamp(e + emis_color, vec3(0.0), vec3(1.0));
	if (use_normal > 0.5) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
	}
}
