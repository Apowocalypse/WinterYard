// The thread of water off the bamboo spout.
shader_type spatial;
render_mode blend_mix, cull_back;

uniform mat4 pool_inv;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

varying vec3 lp;

void vertex() {
	lp = (pool_inv * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = fract(TIME / 4.0);
	VERTEX += NORMAL * (textureLod(noise_tex, vec2(lp.x * 2.0 + lp.z * 2.0, lp.y * 1.5 + t * 6.0), 0.0).r - 0.5) * 0.02;
}

void fragment() {
	float t = fract(TIME / 4.0);
	float n = texture(noise_tex, vec2(lp.x * 6.0 + lp.z * 5.0, lp.y * 1.2 + t * 5.0)).g;
	ALBEDO = vec3(0.75, 0.85, 0.92);
	EMISSION = vec3(0.05, 0.07, 0.08) * n;
	ROUGHNESS = 0.05;
	ALPHA = 0.3 + 0.55 * smoothstep(0.35, 0.75, n);
}
