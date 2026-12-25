shader_type spatial;
// Ley Wyrmling body (WORLD_LOOK s8): "pure blue energy", crackling. Additive, bright core along the spine, rim glow,
// current pulses running head->tail, flicker. dissolve 0..1 breaks it into motes on death.
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 energy : source_color = vec3(0.25, 0.7, 1.0);
uniform vec3 core : source_color = vec3(0.75, 0.95, 1.0);
uniform float intensity = 1.6;
uniform float glow = 0.0;
uniform vec3 flash_color : source_color = vec3(1.0);
uniform float flash = 0.0;
uniform float alpha = 1.0;
uniform float dissolve = 0.0;

varying vec3 lp;

float hash(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
float noise(vec3 p) { vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z); }

void vertex() {
	lp = VERTEX;
	// crackle jitter
	VERTEX += NORMAL * (noise(VERTEX * 30.0 + TIME * 6.0) - 0.5) * 0.012;
}

void fragment() {
	float facing = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float rim = pow(max(1.0 - facing, 0.0001), 2.0);
	float body = pow(max(facing, 0.0001), 3.0);
	float along = lp.z; // glTF +Z = head
	float pulse = smoothstep(0.7, 1.0, sin(along * 9.0 + TIME * 14.0) * 0.5 + 0.5);
	float n = noise(lp * 14.0 + vec3(0.0, 0.0, TIME * 3.0));
	float flick = 0.8 + 0.2 * sin(TIME * 37.0 + n * 6.0);
	vec3 c = energy * (rim * 1.4 + 0.25) + core * body * (0.6 + pulse * 0.8);
	c *= intensity * flick * (1.0 + glow * 2.0) * (0.75 + n * 0.5);
	c = mix(c, flash_color * 2.0, flash);
	float d = noise(lp * 22.0);
	if (d < dissolve * 1.1) {
		discard;
	}
	c += energy * 4.0 * (1.0 - smoothstep(dissolve * 1.1, dissolve * 1.1 + 0.08, d)) * step(0.001, dissolve);
	ALBEDO = clamp(c, vec3(0.0), vec3(1.0));
	ALPHA = clamp(alpha * clamp(max(c.r, max(c.g, c.b)), 0.0, 1.0), 0.0, 1.0);
}
