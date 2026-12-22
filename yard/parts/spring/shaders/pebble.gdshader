// The hot spring's pebbles: grained, wet at the water's edge, more and more under the snow away from it.
shader_type spatial;
uniform mat4 pool_inv;
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 colour : source_color = vec3(0.5);
uniform vec2 pool = vec2(-0.4, 0.6);                      // middle of the water, pool space
varying vec3 wp;
varying vec3 wn;
void vertex() { mat4 m = pool_inv * MODEL_MATRIX; wp = (m * vec4(VERTEX, 1.0)).xyz; wn = mat3(m) * NORMAL; }
void fragment() {
	vec3 n = normalize(wn);
	vec3 f = texture(noise_t, wp.xz * 2.3 + wp.y).rgb, fine = texture(noise_t, wp.xz * 9.0 + wp.yy * 5.0).rgb, big = texture(noise_t, wp.xz * 0.35).rgb;
	vec3 grey = vec3(dot(colour, vec3(0.3, 0.6, 0.1)));
	vec3 c = mix(grey, colour, 0.45) * 0.62 * (0.55 + 0.9 * fine.g) * mix(vec3(0.8), vec3(1.25, 1.2, 1.1), f.r);
	c = mix(c, texture(stone, wp.xz * 1.7 + wp.y).rgb * 1.3, 0.4);
	float d = length((wp.xz - pool) / vec2(4.9, 3.7));
	float dry = smoothstep(0.10, 0.22, wp.y);
	float s = smoothstep(0.42, 0.56, n.y * 0.35 + (d - 1.0) * 1.35 + (f.b - 0.5) * 0.5 + (big.g - 0.5) * 0.7 + (fine.r - 0.5) * 0.2) * dry;
	ALBEDO = mix(c * mix(0.55, 1.0, smoothstep(0.2, 0.34, wp.y)), vec3(0.80, 0.83, 0.885), s);
	ROUGHNESS = mix(mix(0.25, 0.7, smoothstep(0.2, 0.34, wp.y)), 0.62, s);
	SPECULAR = 0.35;
	NORMAL = normalize(mat3(VIEW_MATRIX) * (transpose(mat3(pool_inv)) * normalize(mix(n, vec3(0.0, 1.0, 0.0), s * 0.45) + (fine - 0.5) * 0.35 * (1.0 - s))));
	BACKLIGHT = vec3(0.11, 0.13, 0.17) * s;
}
