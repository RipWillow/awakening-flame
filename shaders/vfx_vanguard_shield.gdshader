shader_type spatial;
// Arcane Vanguard Hexagonal Runic Barrier per refs/magic_vfx_guide.md:
// Electric-blue geometric hexagonal grid, glowing faceted borders, central diamond/spear sigil,
// and crackling cobalt-white lightning arcs racing along the outer rim.
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

uniform vec3 primary_color : source_color = vec3(0.18, 0.68, 1.0);
uniform vec3 rim_color : source_color = vec3(0.75, 0.93, 1.0);
uniform float hex_scale = 7.0;
uniform float opacity = 0.85;
uniform float pulse_speed = 2.6;

varying vec3 lp;

// Distance to nearest hexagon edge in 2D
float hex_dist(vec2 p) {
	p = abs(p);
	return max(dot(p, normalize(vec2(1.0, 1.73205))), p.x);
}

float hex_grid(vec2 uv) {
	vec2 r = vec2(1.0, 1.73205);
	vec2 h = r * 0.5;
	vec2 a = mod(uv, r) - h;
	vec2 b = mod(uv - h, r) - h;
	vec2 gv = dot(a, a) < dot(b, b) ? a : b;
	float d = 0.5 - hex_dist(gv);
	return smoothstep(0.0, 0.055, d);
}

float hash1(float n) {
	return fract(sin(n) * 43758.5453);
}

void vertex() {
	lp = VERTEX;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float rad = length(p);
	// Softly clip outside circle/shield disc when used on quad, full on sphere/dome
	float ndv = clamp(abs(dot(normalize(NORMAL + vec3(1e-4)), normalize(VIEW + vec3(1e-4)))), 0.0, 1.0);
	float fres = pow(max(1.0 - ndv, 0.0001), 2.0);
	// Hexagonal grid across surface
	float hg = 1.0 - hex_grid(UV * hex_scale + vec2(0.0, TIME * 0.08));
	// Etched central Vanguard diamond / spear sigil
	float diam = abs(abs(p.x) * 1.45 + abs(p.y) - 0.52);
	float spear = abs(p.x) + smoothstep(0.55, 0.7, abs(p.y));
	float sigil = (1.0 - smoothstep(0.015, 0.04, diam)) + (1.0 - smoothstep(0.015, 0.035, spear)) * 0.7;
	// Crackling cobalt-white lightning racing around the rim
	float ang = atan(p.y, p.x + 1e-5);
	float bolt = sin(ang * 12.0 + TIME * 14.0) * sin(ang * 7.0 - TIME * 9.0);
	float crackle = smoothstep(0.55, 0.92, bolt + hash1(floor(TIME * 18.0 + ang * 4.0)) * 0.35);
	float rim_mask = clamp(fres * 1.2 + smoothstep(0.76, 0.96, rad), 0.0, 1.0);
	float pulse = 0.85 + 0.15 * sin(TIME * pulse_speed - rad * 4.0);
	vec3 col = primary_color * (0.28 + hg * 1.35 + sigil * 1.6) * pulse;
	col += rim_color * (rim_mask * 1.6 + crackle * rim_mask * 2.4);
	float a = clamp((0.18 + hg * 0.55 + sigil * 0.65 + rim_mask * 0.85) * opacity, 0.0, 1.0);
	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	ALPHA = clamp(a, 0.0, 1.0);
}
