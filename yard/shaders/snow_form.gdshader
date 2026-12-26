shader_type spatial;
// Pressed snow: snowman, walls, balls. Colour, softness and glitter are those of the plain snow in ground.gdshaderinc, laid on from three sides.
// COLOR.r = how much sky a point sees.
uniform sampler2D snow_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_t : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = mat3(MODEL_MATRIX) * NORMAL;
}

vec3 bumps(vec3 q, vec3 w) {
	vec2 a = texture(snow_n, q.zy).xy - 0.5, b = texture(snow_n, q.xz).xy - 0.5, c = texture(snow_n, q.xy).xy - 0.5;
	return vec3(0.0, a.y, a.x) * w.x + vec3(b.x, 0.0, b.y) * w.y + vec3(c.x, c.y, 0.0) * w.z;
}

void fragment() {
	vec3 n = normalize(wn);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	float dist = length(VERTEX);
	vec2 p = vec2(wp.x, -wp.z);
	vec3 n1 = texture(noise_t, p * 0.021).rgb, n2 = texture(noise_t, (p + wp.y * vec2(0.7, 0.4)) * 0.17 + 0.3).rgb;
	vec3 col = mix(vec3(0.765, 0.805, 0.87), vec3(0.845, 0.865, 0.90), clamp(n1.r * 0.7 + n2.g * 0.6 - 0.15, 0.0, 1.0));
	vec3 sl = bumps(wp * 0.9, w) * 0.8 * smoothstep(40.0, 12.0, dist);
	if (dist < 16.0) { sl += bumps(wp * 3.1 + 0.4, w) * 0.9 * smoothstep(16.0, 4.0, dist); }
	float ao = COLOR.r;
	ALBEDO = col * mix(vec3(0.62, 0.66, 0.76), vec3(1.0), ao);
	ROUGHNESS = 0.6;
	SPECULAR = 0.3;
	AO = ao;
	AO_LIGHT_AFFECT = 0.25;
	BACKLIGHT = vec3(0.11, 0.13, 0.17);
	NORMAL = normalize(mat3(VIEW_MATRIX) * normalize(n + sl));
	if (dist < 14.0) {                                       // single crystals glint near by
		float seed = w.y > 0.5 ? texture(snow_n, wp.xz * 1.9).a : w.x > w.z ? texture(snow_n, wp.zy * 1.9).a : texture(snow_n, wp.xy * 1.9).a;
		float glint = step(0.994, fract(seed * 7.0 + dot(VIEW, vec3(3.1, 5.7, 2.3)) * 1.5)) * smoothstep(14.0, 3.0, dist);
		EMISSION = vec3(0.55, 0.6, 0.7) * glint * 0.7 * ao;
	}
}
