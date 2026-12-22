// The cold brook: dark and reflective with foam running downstream (+Z), one texture period per 4 s.
shader_type spatial;
render_mode blend_mix;

uniform mat4 pool_inv;
uniform sampler2D normal_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

varying vec3 lp;

void vertex() {
	lp = (pool_inv * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = fract(TIME / 4.0);
	vec2 p = lp.xz;
	float run = (p.y - 2.4 * t) / 2.4; // moves exactly one unit per loop
	vec2 slope = (texture(normal_tex, vec2(p.x / 1.3, run)).xy * 2.0 - 1.0) * 0.16
		+ (texture(normal_tex, vec2(p.x / 0.7 + 0.3, run * 3.0)).xy * 2.0 - 1.0) * 0.09;
	vec3 wn = transpose(mat3(pool_inv)) * normalize(vec3(-slope.x, 1.0, -slope.y));
	NORMAL = normalize(mat3(VIEW_MATRIX) * wn);
	float n = texture(noise_tex, vec2(p.x * 0.55, run)).r * 0.65 + texture(noise_tex, vec2(p.x * 1.7, run * 2.0)).g * 0.35;
	float foam = smoothstep(0.56, 0.7, n);
	ALBEDO = mix(vec3(0.025, 0.055, 0.07), vec3(0.6, 0.68, 0.74), foam);
	ROUGHNESS = mix(0.05, 0.6, foam);
	SPECULAR = 0.25;
	ALPHA = mix(0.86, 1.0, foam);
}
