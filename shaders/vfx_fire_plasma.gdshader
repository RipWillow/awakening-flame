shader_type spatial;
// Volumetric-looking swirling Fire Plasma (Gabriel / Flame) per refs/magic_vfx_guide.md:
// White-hot incandescent core, turbulent fiery orange-gold filaments, dark smoky fresnel edges.
render_mode unshaded, cull_disabled, blend_mix, depth_draw_opaque;

uniform vec3 core_color : source_color = vec3(1.0, 0.96, 0.85);
uniform vec3 flame_color : source_color = vec3(1.0, 0.42, 0.06);
uniform vec3 smoke_color : source_color = vec3(0.18, 0.05, 0.02);
uniform float speed = 3.2;
uniform float intensity = 2.8;
uniform float displace = 0.08;
uniform float alpha_boost = 1.0;

varying vec3 lp;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash3(i + vec3(0,0,0)), hash3(i + vec3(1,0,0)), f.x),
			mix(hash3(i + vec3(0,1,0)), hash3(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0,0,1)), hash3(i + vec3(1,0,1)), f.x),
			mix(hash3(i + vec3(0,1,1)), hash3(i + vec3(1,1,1)), f.x), f.y),
		f.z);
}

float fbm(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * noise3(p);
		p = p * 2.1 + vec3(1.7, 9.2, 4.3);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	lp = VERTEX;
	float t = TIME * speed;
	float n = noise3(VERTEX * 4.5 + vec3(0.0, -t, t * 0.6));
	VERTEX += NORMAL * (n - 0.5) * displace;
}

void fragment() {
	float t = TIME * speed;
	// Swirling domain-warped turbulence
	vec3 q = lp * 4.2 + vec3(sin(t * 0.7) * 0.8, -t * 1.1, cos(t * 0.6) * 0.8);
	float w = fbm(q);
	float turb = fbm(q + vec3(w * 1.8, -t * 0.5, w * 1.4));
	float ndv = clamp(abs(dot(normalize(NORMAL + vec3(1e-4)), normalize(VIEW + vec3(1e-4)))), 0.0, 1.0);
	float fres = pow(max(1.0 - ndv, 0.0001), 1.8);
	// Hot center + swirling orange filaments + dark smoky rim
	float heat = clamp(ndv * 0.75 + turb * 0.75 - fres * 0.55, 0.0, 1.0);
	vec3 col = mix(smoke_color, flame_color * intensity, smoothstep(0.18, 0.62, heat));
	col = mix(col, core_color * (intensity * 1.35), smoothstep(0.68, 0.96, heat));
	// Bright incandescent filaments licking across the surface
	float fil = smoothstep(0.62, 0.85, turb) * (0.4 + 0.6 * ndv);
	col += flame_color * fil * intensity * 0.7;
	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	ALPHA = clamp((smoothstep(0.08, 0.45, heat) + fres * 0.35) * alpha_boost, 0.0, 1.0);
}
