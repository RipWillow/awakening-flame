shader_type spatial;
// Trees with glowing bark: dark bark with slowly pulsing teal veins.

uniform vec3 bark_color : source_color = vec3(0.12, 0.1, 0.09);
uniform vec3 vein_color : source_color = vec3(0.2, 0.9, 0.85);
uniform float vein_strength = 1.4;

void fragment() {
	float v = abs(fract(UV.x * 5.0 + sin(UV.y * 9.0) * 0.15) - 0.5);
	float vein = (1.0 - smoothstep(0.0, 0.045, v));
	ALBEDO = clamp(bark_color, vec3(0.0), vec3(1.0));
	ROUGHNESS = 0.9;
	EMISSION = clamp(vein_color * vein * vein_strength * (0.6 + 0.4 * sin(TIME * 1.3 + UV.y * 6.0)), vec3(0.0), vec3(1.0));
}
