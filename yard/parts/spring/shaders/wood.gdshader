// Timber, bark, bamboo: mesh UVs, weathering in pool space, snow dusting on top faces.
shader_type spatial;
render_mode cull_disabled;

uniform mat4 pool_inv;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 tint = vec3(1.0);
uniform float roughness = 0.6;
uniform float frost = 0.0;
uniform float weathering = 0.12;   // well kept timber: next to nothing; bark and bamboo more

varying vec3 lp;
varying vec3 ln;

// 1 where a floor or roof keeps the snow off: main house and gate house, pool space
float sheltered(vec3 p) {
	const vec2 along = vec2(0.891, -0.454);
	vec2 h = p.xz - vec2(1.15, -5.25), a = p.xz - vec2(-4.35, -7.7);
	h = abs(vec2(dot(h, along), dot(h, vec2(-along.y, along.x)) - (p.y > 2.15 ? -0.1 : 0.15)));
	a = abs(vec2(dot(a, along), dot(a, vec2(-along.y, along.x))));
	float d = max(h.x - (p.y > 2.15 ? 2.95 : 3.2), h.y - (p.y > 2.15 ? 1.85 : 2.3));
	d = min(d, max(a.x - 1.5, a.y - 1.1));
	return (1.0 - smoothstep(-0.12, 0.12, d)) * step(p.y, 4.75);
}

// uneven, without a pattern that comes back every board
float patches(vec2 p) {
	return texture(noise_tex, p * 0.31).g * 0.45 + texture(noise_tex, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 0.83 + 0.4).b * 0.35 + texture(noise_tex, p.yx * 2.9).r * 0.20;
}

void vertex() {
	mat4 m = pool_inv * MODEL_MATRIX;
	lp = (m * vec4(VERTEX, 1.0)).xyz;
	ln = normalize(mat3(m) * NORMAL);
}

void fragment() {
	vec3 col = texture(albedo_tex, UV).rgb * tint;
	float weather = smoothstep(0.42, 0.7, texture(noise_tex, vec2(lp.x + lp.z, lp.y * 0.25) * 0.55).r);
	col = mix(col, mix(col * vec3(0.5, 0.5, 0.52), vec3(0.09, 0.085, 0.08), 0.5), weather * weathering);
	float up = (FRONT_FACING ? ln.y : -ln.y) + (patches(lp.xz) - 0.5) * 2.2;
	float snowy = smoothstep(0.90, 1.12, up) * frost;
	if (snowy > 0.0) {
		snowy *= 1.0 - sheltered(lp);
	}
	ALBEDO = mix(col, vec3(0.70, 0.74, 0.81), snowy);
	ROUGHNESS = mix(min(1.0, roughness + weather * weathering * 0.4), 0.55, snowy);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 0.9 * (1.0 - snowy);
	SPECULAR = 0.35;
}
