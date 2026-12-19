shader_type spatial;
// Distant twilight mountain ring: analytical twilight shading + height-banded ridges + warm horizon rim + aerial haze.
// Unshaded + fog_disabled so peaks never collapse to pitch black and always harmonize with the painted twilight sky.
render_mode unshaded, fog_disabled, cull_back;

uniform sampler2D rock_alb : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 base_color : source_color = vec3(0.09, 0.10, 0.18);
uniform vec3 mid_tint : source_color = vec3(0.22, 0.21, 0.36);
uniform vec3 peak_color : source_color = vec3(0.46, 0.42, 0.56);
uniform vec3 haze_color : source_color = vec3(0.30, 0.24, 0.42);
uniform vec3 glow_color : source_color = vec3(0.95, 0.52, 0.36);
uniform vec3 sun_dir = vec3(-0.15, 0.18, -1.0);
uniform float tex_scale = 0.028;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 rock = texture(rock_alb, vec2(wpos.x + wpos.z, wpos.y * 1.1) * tex_scale).rgb;
	float rock_luma = dot(rock, vec3(0.333));
	// Height-banded twilight slate -> mauve-violet ridges -> pale misty crests
	vec3 col = mix(base_color, mid_tint * (0.78 + 0.44 * rock_luma), smoothstep(4.0, 26.0, wpos.y));
	float peak_mask = smoothstep(28.0, 48.0, wpos.y);
	col = mix(col, peak_color * (0.85 + 0.28 * rock_luma), peak_mask * 0.65);

	// Analytical directional twilight lighting (cool moonlight from top-right, warm sunset bounce from horizon)
	vec3 n = normalize(wnorm);
	float moon_lit = clamp(dot(n, normalize(vec3(0.55, 0.65, -0.52))) * 0.5 + 0.5, 0.0, 1.0);
	float sun_lit = clamp(dot(n, normalize(vec3(-0.25, 0.25, -0.94))) * 0.5 + 0.5, 0.0, 1.0);
	col *= 0.68 + 0.42 * moon_lit;
	col += glow_color * pow(sun_lit, 2.2) * smoothstep(14.0, 46.0, wpos.y) * 0.22;

	// Atmospheric aerial perspective blending mountain bases smoothly into the twilight horizon mist
	vec3 view_dir = normalize(wpos - CAMERA_POSITION_WORLD);
	float rim = pow(max(dot(view_dir, normalize(sun_dir)), 0.0), 2.5);
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float base_mist = 1.0 - smoothstep(4.0, 32.0, wpos.y);
	float haze = clamp((dist - 55.0) / 210.0, 0.15, 0.72);
	haze = clamp(haze + base_mist * 0.25, 0.0, 0.85);
	vec3 atm = mix(haze_color, glow_color * 0.58 + haze_color * 0.42, rim * 0.68);
	col = mix(col, atm, haze);

	ALBEDO = col;
}
