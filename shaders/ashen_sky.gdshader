shader_type sky;
// Night sky for Aetherreach: gradient, hashed stars, and the twin moons.

uniform vec3 top_color : source_color = vec3(0.015, 0.035, 0.06);
uniform vec3 horizon_color : source_color = vec3(0.1, 0.2, 0.22);
uniform vec3 ground_color : source_color = vec3(0.03, 0.04, 0.045);
uniform vec3 moon1_dir = vec3(-0.45, 0.42, -0.79);
uniform vec3 moon2_dir = vec3(0.38, 0.28, -0.88);
uniform vec3 moon1_color : source_color = vec3(0.86, 0.9, 1.0);
uniform vec3 moon2_color : source_color = vec3(0.62, 0.95, 0.88);

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	vec3 col = mix(horizon_color, top_color, smoothstep(0.0, 0.6, h));
	col = mix(ground_color, col, smoothstep(-0.15, 0.02, h));
	float s = hash3(floor(d * 260.0));
	col += vec3(step(0.9968, s)) * smoothstep(0.05, 0.45, h) * 0.8;
	float m1 = dot(d, normalize(moon1_dir));
	float m2 = dot(d, normalize(moon2_dir));
	col += moon1_color * smoothstep(0.99880, 0.99915, m1) * 2.2;
	col += moon1_color * pow(max(m1, 0.0), 160.0) * 0.35;
	col += moon2_color * smoothstep(0.99950, 0.99968, m2) * 1.7;
	col += moon2_color * pow(max(m2, 0.0), 280.0) * 0.25;
	COLOR = col;
}
