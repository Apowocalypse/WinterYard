// The cold brook, running towards +Z. Nothing here repeats: foam and ripples come from noise that is worked out for the place itself,
// carried along in two overlapping phases. brook_map knows the stones: R foam they make, G speed, B sideways push.
shader_type spatial;
render_mode blend_mix;

uniform mat4 pool_inv;
uniform sampler2D normal_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brook_map : filter_linear_mipmap, repeat_disable;
uniform float speed = 0.62;       // metres a second in the middle

varying vec3 lp;

void vertex() {
	lp = (pool_inv * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	const mat2 R = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	return vnoise(p) * 0.5 + vnoise(R * p * 2.07 + 13.1) * 0.27 + vnoise(R * R * p * 4.31 + 5.7) * 0.15 + vnoise(p * 9.13 + 1.9) * 0.08;
}

// foam: torn threads and bubbles, long along the current. a is how much of it the place makes.
float foam_at(vec2 p, float a, float far) {
	vec2 q = p + (vec2(vnoise(p * 1.7), vnoise(p * 1.9 + 41.0)) - 0.5) * 0.5;
	float body = fbm(vec2(q.x * 3.3, q.y * 1.35));
	float thread = 1.0 - abs(fbm(vec2(q.x * 8.0, q.y * 3.1) + 7.0) * 2.0 - 1.0);
	float bubble = vnoise(q * vec2(41.0, 31.0)) * 0.6 + vnoise(q * vec2(83.0, 67.0)) * 0.4;
	float v = body * 0.62 + thread * 0.30 + mix(bubble, 0.5, far) * 0.17;
	return smoothstep(0.90 - a * 0.50, 1.10 - a * 0.36, v);
}

vec2 slope_at(vec2 p) {
	vec2 s = texture(normal_tex, p / 1.31).xy * 1.1;
	s += texture(normal_tex, mat2(vec2(0.87, 0.50), vec2(-0.50, 0.87)) * p / 0.47 + 0.31).xy * 0.7;
	s += texture(normal_tex, mat2(vec2(0.60, -0.80), vec2(0.80, 0.60)) * p / 3.17 + 0.77).xy * 1.0;
	return s - 1.4;
}

void fragment() {
	vec2 p = lp.xz;
	vec3 m = texture(brook_map, vec2((p.x - 4.0) / 4.4, (p.y + 9.6) / 24.0)).rgb;
	float far = smoothstep(4.0, 16.0, length(VERTEX));
	vec2 flow = vec2((m.b - 0.5) * 0.9, m.g) * speed;
	// each place starts its phase at another time, so no pulse runs through the brook
	const float T = 2.6;
	float shift = vnoise(p * 0.55) * 1.7 + vnoise(p * 1.7) * 0.5;
	float ph = TIME / T + shift;
	float a0 = fract(ph), a1 = fract(ph + 0.5);
	vec2 c0 = p - flow * T * (a0 - 0.5) + floor(ph) * vec2(3.17, 7.43);
	vec2 c1 = p - flow * T * (a1 - 0.5) + floor(ph + 0.5) * vec2(5.41, 2.89) + 17.0;
	float w = abs(a0 * 2.0 - 1.0);

	float open_water = 0.16 + 0.30 * smoothstep(0.50, 0.78, vnoise(p * vec2(0.9, 0.34) + 3.0)) * m.g;
	float amount = clamp(max(m.r, open_water), 0.0, 1.0);
	float foam = mix(foam_at(c0, amount, far), foam_at(c1, amount, far), w);
	vec2 slope = mix(slope_at(c0), slope_at(c1), w) * (0.10 + 0.13 * m.g * vnoise(p * 1.3 + 9.0) + 0.10 * m.r);
	vec3 wn = transpose(mat3(pool_inv)) * normalize(vec3(-slope.x, 1.0, -slope.y * 0.8));
	NORMAL = normalize(mat3(VIEW_MATRIX) * wn);

	vec3 deep = mix(vec3(0.020, 0.046, 0.058), vec3(0.036, 0.074, 0.088), vnoise(p * vec2(0.8, 0.45) + 21.0));
	ALBEDO = mix(deep, vec3(0.60, 0.67, 0.73), foam * 0.85);
	ROUGHNESS = mix(0.06, 0.65, foam);
	SPECULAR = mix(0.35, 0.2, foam);
	ALPHA = mix(0.84, 0.97, foam);
}
