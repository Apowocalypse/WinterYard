// Settled snow on roofs, rocks and rails.
shader_type spatial;
render_mode cull_disabled;

uniform mat4 pool_inv;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

varying vec3 lp;

void vertex() {
	lp = (pool_inv * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n = texture(noise_tex, lp.xz * 0.12 + lp.y * 0.1).r;
	ALBEDO = mix(vec3(0.74, 0.79, 0.87), vec3(0.85, 0.87, 0.89), smoothstep(0.35, 0.7, n));
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
	// lumps, seen from above
	vec2 a = texture(normal_tex, lp.xz * 0.45 + lp.y * 0.2).xy * 2.0 - 1.0;
	vec2 b = texture(normal_tex, lp.xz * 2.1).xy * 2.0 - 1.0;
	vec2 s = a * 0.22 + b * 0.12;
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * vec3(s.x, 0.0, -s.y));
	BACKLIGHT = vec3(0.14, 0.17, 0.22);
}
