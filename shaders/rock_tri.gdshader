shader_type spatial;
// Rocks and ruins: world-space triplanar CC0 rock (ambientCG Rock030) with moss on top faces.
uniform sampler2D rock_alb : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D moss_alb : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.62, 0.64, 0.66);
uniform vec3 moss_tint : source_color = vec3(0.45, 0.62, 0.55);
uniform float tile = 0.35;
uniform float moss_amount = 0.55;
uniform float moss_bias = 0.0;
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz + vec3(0.0, 1e-4, 0.0));
}

void fragment() {
	vec3 b = pow(max(abs(wn), vec3(0.0001)), vec3(4.0));
	b /= (b.x + b.y + b.z + 1e-4);
	vec3 c = texture(rock_alb, wp.zy * tile).rgb * b.x
		+ texture(rock_alb, wp.xz * tile).rgb * b.y
		+ texture(rock_alb, wp.xy * tile).rgb * b.z;
	vec3 m = texture(moss_alb, wp.xz * 0.6).rgb * moss_tint;
	float n = texture(rock_alb, wp.xz * 0.07).r;
	float mk = smoothstep(1.0 - moss_amount, 1.05 - moss_amount * 0.6, wn.y + (n - 0.5) * 0.5);
	mk = clamp(mk + moss_bias, 0.0, 1.0);
	ALBEDO = clamp(mix(c * tint, m, mk), vec3(0.0), vec3(1.0));
	ROUGHNESS = mix(0.88, 0.95, mk);
}
