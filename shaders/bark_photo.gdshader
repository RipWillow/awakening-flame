shader_type spatial;
// Photo bark from the Poly Haven trees (UV-mapped) + fantasy bioluminescent ley-sap veins pulsing upward in fissures
// (Book 1 / Plate 006: cyan-teal & subtle amber-gold magic coursing through ancient twilight trunks).
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform bool use_normal = true;
uniform vec3 tint : source_color = vec3(0.84, 0.85, 0.90);
uniform vec3 vein_color : source_color = vec3(0.20, 0.95, 0.88);
uniform vec3 vein_alt : source_color = vec3(1.0, 0.68, 0.24);
uniform float vein_strength = 2.4;
uniform float crack_hi = 0.20;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb;
	float lum = dot(a, vec3(0.3, 0.55, 0.15));
	ALBEDO = clamp(a * tint, vec3(0.0), vec3(1.0));
	ROUGHNESS = 0.86;
	SPECULAR = 0.32;
	if (use_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = 1.4;
	}
	float crack = 1.0 - smoothstep(crack_hi * 0.40, crack_hi, lum);
	// Swirling vertical ley-sap veins + per-tree cyan/amber variation
	float spiral = 0.5 + 0.5 * sin(wp.y * 1.45 - TIME * 1.15 + wp.x * 0.85 + wp.z * 0.65);
	float fine_band = smoothstep(0.35, 0.95, spiral);
	float lowfade = 1.0 - smoothstep(0.4, 9.5, wp.y);
	float alt_mix = smoothstep(0.65, 0.95, sin(wp.x * 0.19 + wp.z * 0.23) * 0.5 + 0.5);
	vec3 vc = mix(vein_color, vein_alt, alt_mix * 0.45);
	EMISSION = clamp(vc * crack * vein_strength * (0.25 + 0.75 * fine_band) * (0.30 + 0.70 * lowfade), vec3(0.0), vec3(1.0));
}
