shader_type spatial;
// Photo bark from the Poly Haven trees (UV-mapped) + the lore's "glowing bark": teal light leaks from the darkest fissures
// and pulses slowly upward (WORLD_LOOK s3). Normal map only on High.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform bool use_normal = true;
uniform vec3 tint : source_color = vec3(0.85, 0.84, 0.88);
uniform vec3 vein_color : source_color = vec3(0.2, 0.95, 0.85);
uniform float vein_strength = 1.2;
uniform float crack_hi = 0.13;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb;
	float lum = dot(a, vec3(0.3, 0.55, 0.15));
	ALBEDO = a * tint;
	ROUGHNESS = 0.88;
	SPECULAR = 0.3;
	if (use_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = 1.4;
	}
	float crack = 1.0 - smoothstep(crack_hi * 0.45, crack_hi, lum);
	float pulse = 0.55 + 0.45 * sin(wp.y * 1.3 - TIME * 1.1 + wp.x * 0.7);
	float lowfade = 1.0 - smoothstep(0.5, 7.0, wp.y);
	EMISSION = vein_color * crack * vein_strength * pulse * (0.35 + 0.65 * lowfade);
}
