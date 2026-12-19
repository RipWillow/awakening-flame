shader_type spatial;
// Shader-animated ambient particles on a MultiMesh of quads (no CPU cost): fireflies, ley motes, spores/dust, embers.
// Each instance gets a random phase from INSTANCE_CUSTOM (r,g,b,a = phase, speed, size, colour pick).
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform int mode = 0; // 0 firefly, 1 ley mote, 2 spore/dust, 3 ember
uniform vec3 color_a : source_color = vec3(0.65, 1.0, 0.45);
uniform vec3 color_b : source_color = vec3(1.0, 0.75, 0.3);
uniform float energy = 3.0;
uniform float size = 0.06;
uniform float range_y = 2.0;
uniform float drift = 1.2;
uniform float fade_dist = 40.0;

varying float glow;
varying vec3 col;

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float ph = c.r * 100.0;
	float sp = 0.5 + c.g;
	float t = TIME * sp + ph;
	vec3 off = vec3(0.0);
	if (mode == 0) {
		off = vec3(sin(t * 0.7) + sin(t * 1.9) * 0.3, sin(t * 0.5) * 0.5 * range_y, cos(t * 0.6) + cos(t * 1.7) * 0.3) * drift;
		glow = pow(max(0.0001, sin(TIME * (0.8 + c.g) + ph * 3.0)), 6.0) * 0.9 + 0.1;
	} else if (mode == 1) {
		float r = fract(TIME * 0.05 * sp + c.r);
		off = vec3(sin(t) * 0.4, r * range_y, cos(t * 0.8) * 0.4) * drift;
		glow = sin(r * 3.14159) * (0.6 + 0.4 * sin(t * 4.0));
	} else if (mode == 2) {
		off = vec3(sin(t * 0.2) * 2.0, sin(t * 0.13) * range_y * 0.5, cos(t * 0.17) * 2.0) * drift;
		glow = 0.5 + 0.5 * sin(t * 0.9);
	} else {
		float r = fract(TIME * 0.12 * sp + c.r);
		off = vec3(sin(t * 1.3) * 0.5 * r, r * range_y, cos(t * 1.1) * 0.5 * r) * drift;
		glow = (1.0 - r) * (0.6 + 0.4 * sin(t * 9.0));
	}
	col = mix(color_a, color_b, step(0.75, c.a));
	vec3 center = (MODEL_MATRIX * vec4(off, 1.0)).xyz;
	float d = length(center - CAMERA_POSITION_WORLD);
	glow *= 1.0 - smoothstep(fade_dist * 0.7, fade_dist, d);
	float s = size * (0.6 + c.b * 0.8);
	// camera-facing billboard
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 wpos = center + (right * VERTEX.x + up * VERTEX.y) * s;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wpos, 1.0);
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float a = pow(max(0.0, 1.0 - r), 2.2);
	float g = clamp(glow, 0.0, 1.0);
	ALBEDO = clamp(col * min(energy, 1.0), vec3(0.0), vec3(1.0));
	ALPHA = clamp(a * g, 0.0, 1.0);
}
