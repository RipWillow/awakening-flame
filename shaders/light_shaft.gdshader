shader_type spatial;
// Fake volumetric light shaft (moonlight through the canopy): additive, soft edges, drifting dust noise, fades near the camera.
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 color : source_color = vec3(0.55, 0.65, 0.95);
uniform float intensity = 0.12;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }

void fragment() {
	float edge = smoothstep(0.0, 0.35, UV.x) * smoothstep(1.0, 0.65, UV.x);
	float len = smoothstep(0.0, 0.15, UV.y) * smoothstep(1.0, 0.55, UV.y);
	float n = noise(vec2(UV.x * 6.0, UV.y * 2.0 - TIME * 0.05)) * 0.6 + noise(vec2(UV.x * 23.0 + TIME * 0.1, UV.y * 9.0)) * 0.4;
	float fres = abs(dot(NORMAL, VIEW));
	float near = smoothstep(1.5, 6.0, length(VERTEX));
	ALBEDO = clamp(color * intensity * edge * len * (0.5 + n) * fres * near, vec3(0.0), vec3(1.0));
}
