// Boulders made for the yard: stone from three sides, snow where the mesh says (COLOR.r).
shader_type spatial;
uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float cover = 0.42;   // below 0: all snow, a drift on the ground
varying vec3 lp;
varying vec3 ln;
void vertex() { lp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; ln = mat3(MODEL_MATRIX) * NORMAL; }
void fragment() {
	vec3 n = normalize(ln), w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 c = vec3(0.0), f = vec3(0.0), big = vec3(0.0);
	c = texture(stone, lp.zy * 0.45).rgb * w.x + texture(stone, lp.xz * 0.45).rgb * w.y + texture(stone, lp.xy * 0.45).rgb * w.z;
	f = texture(noise_t, lp.zy * 0.9).rgb * w.x + texture(noise_t, lp.xz * 0.9).rgb * w.y + texture(noise_t, lp.xy * 0.9).rgb * w.z;
	big = texture(noise_t, lp.zy * 0.13).rgb * w.x + texture(noise_t, lp.xz * 0.13).rgb * w.y + texture(noise_t, lp.xy * 0.13).rgb * w.z;
	vec3 fine = texture(noise_t, lp.zy * 3.7).rgb * w.x + texture(noise_t, lp.xz * 3.7).rgb * w.y + texture(noise_t, lp.xy * 3.7).rgb * w.z;
	f = mix(f, fine, 0.3);
	vec3 rock = c * mix(vec3(0.75, 0.76, 0.80), vec3(1.35, 1.27, 1.16), smoothstep(0.35, 0.65, big.r)) * (0.6 + 0.8 * f.g);
	rock = mix(rock, vec3(0.62, 0.66, 0.73), smoothstep(0.60, 0.75, f.r * 0.6 + big.g * 0.3 + n.y * 0.28) * 0.75);   // rime and blown snow in the pores
	float s = smoothstep(cover, cover + 0.12, COLOR.r + (f.b - 0.5) * 0.5 + (f.r - 0.5) * 0.25);
	ALBEDO = mix(rock, mix(vec3(0.765, 0.805, 0.87), vec3(0.845, 0.865, 0.90), big.b), s);
	if (cover < 0.0) ALBEDO *= 0.93;
	ROUGHNESS = mix(0.78, 0.6, s);
	SPECULAR = 0.3;
	vec2 bump = (texture(snow_n, lp.xz * 0.5).xy - 0.5) * (cover < 0.0 ? 1.1 : 0.5) * s;
	vec3 grain = (f - 0.5) * 0.55 * (1.0 - s);
	NORMAL = normalize(mat3(VIEW_MATRIX) * normalize(n + vec3(bump.x, 0.0, bump.y) + grain));
	BACKLIGHT = vec3(0.11, 0.13, 0.17) * s;
}
