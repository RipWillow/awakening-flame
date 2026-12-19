shader_type spatial;
// Distant twilight mountain ring scaled for the 1,500 m x 1,500 m open world:
// analytical twilight shading + height-banded ridges + warm horizon rim + aerial haze.
render_mode unshaded, fog_disabled, cull_back;

uniform sampler2D rock_alb : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 base_color : source_color = vec3(0.09, 0.10, 0.18);
uniform vec3 mid_tint : source_color = vec3(0.22, 0.21, 0.36);
uniform vec3 peak_color : source_color = vec3(0.48, 0.44, 0.58);
uniform vec3 haze_color : source_color = vec3(0.28, 0.23, 0.40);
uniform vec3 glow_color : source_color = vec3(0.95, 0.52, 0.36);
uniform vec3 sun_dir = vec3(-0.15, 0.18, -1.0);
uniform float tex_scale = 0.0065;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz + vec3(0.0, 1e-4, 0.0));
}

void fragment() {
	vec3 rock = texture(rock_alb, vec2(wpos.x + wpos.z, wpos.y * 1.1) * tex_scale).rgb;
	float rock_luma = dot(rock, vec3(0.333));
	// Height-banded twilight slate -> mauve-violet ridges -> pale misty crests (160-280 m peaks)
	vec3 col = mix(base_color, mid_tint * (0.78 + 0.44 * rock_luma), smoothstep(20.0, 125.0, wpos.y));
	float peak_mask = smoothstep(135.0, 235.0, wpos.y);
	col = mix(col, peak_color * (0.85 + 0.28 * rock_luma), peak_mask * 0.68);

	// Analytical directional twilight lighting
	vec3 n = normalize(wnorm + vec3(0.0, 1e-4, 0.0));
	float moon_lit = clamp(dot(n, normalize(vec3(0.55, 0.65, -0.52))) * 0.5 + 0.5, 0.0, 1.0);
	float sun_lit = clamp(dot(n, normalize(vec3(-0.25, 0.25, -0.94))) * 0.5 + 0.5, 0.0, 1.0);
	col *= 0.68 + 0.42 * moon_lit;
	col += glow_color * pow(max(sun_lit, 0.0001), 2.2) * smoothstep(65.0, 220.0, wpos.y) * 0.24;

	// Atmospheric aerial perspective calibrated for 800-1,600 m sightlines
	vec3 view_dir = normalize(wpos - CAMERA_POSITION_WORLD + vec3(1e-4));
	float rim = pow(max(dot(view_dir, normalize(sun_dir)), 0.0001), 2.5);
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float base_mist = 1.0 - smoothstep(15.0, 95.0, wpos.y);
	float haze = clamp((dist - 480.0) / 1450.0, 0.12, 0.62);
	haze = clamp(haze + base_mist * 0.22, 0.0, 0.78);
	vec3 atm = mix(haze_color, glow_color * 0.58 + haze_color * 0.42, rim * 0.68);
	col = mix(col, atm, haze);

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
}
