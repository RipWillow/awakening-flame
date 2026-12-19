shader_type spatial;
// Glowing bark (CC0 ambientCG Bark012), world-space triplanar so any mesh works without UVs.
// Teal light leaks through the darkest cracks and pulses slowly upward.
uniform sampler2D bark_alb : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.5, 0.42, 0.38);
uniform vec3 vein_color : source_color = vec3(0.2, 0.95, 0.85);
uniform float vein_strength = 1.5;
uniform float crack_lo = 0.14;
uniform float crack_hi = 0.24;
uniform float tile = 0.8;
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz + vec3(0.0, 1e-4, 0.0));
}

void fragment() {
	vec3 b = pow(max(abs(wn), vec3(0.0001)), vec3(4.0));
	b /= (b.x + b.y + b.z + 1e-4);
	vec3 c = texture(bark_alb, wp.zy * vec2(tile, tile * 0.5)).rgb * b.x
		+ texture(bark_alb, wp.xz * tile).rgb * b.y
		+ texture(bark_alb, wp.xy * vec2(tile, tile * 0.5)).rgb * b.z;
	float lum = dot(c, vec3(0.333));
	ALBEDO = clamp(c * tint, vec3(0.0), vec3(1.0));
	ROUGHNESS = 0.92;
	float crack = 1.0 - smoothstep(crack_lo, crack_hi, lum);
	float band = 0.5 + 0.5 * sin(wp.y * 1.4 - TIME * 0.9 + wp.x * 0.6 + wp.z * 0.4);
	float fade = 1.0 - smoothstep(1.5, 9.0, wp.y) * 0.7;
	EMISSION = clamp(vein_color * crack * vein_strength * (0.3 + 0.7 * band) * fade, vec3(0.0), vec3(1.0));
}
