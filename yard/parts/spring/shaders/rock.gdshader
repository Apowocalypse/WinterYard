// Rocks. Big ones: baked colour + normal atlas, plus tiled grain for close-ups.
// Small ones (no atlas tile): tiled stone texture and frost. Both get the wet waterline.
shader_type spatial;

uniform mat4 pool_inv;
uniform sampler2D detail : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D atlas_col : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D atlas_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool use_atlas = false;
uniform vec3 tint = vec3(1.0);
uniform float detail_scale = 0.9;
uniform float detail_mean = 0.028;
uniform float roughness = 0.6;
uniform float wet_z = 0.16;
uniform float always_wet = 0.0;
uniform float frost = 0.85;
uniform sampler2D detail_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float bump = 0.0;      // relief of the stones without an atlas tile
uniform float mottle = 1.0;    // light and dark patches; 0 for clean dressed stone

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

vec3 tri(vec3 p, vec3 w) {
	return texture(detail, p.zy).rgb * w.x + texture(detail, p.xz).rgb * w.y + texture(detail, p.xy).rgb * w.z;
}

// relief from three sides, in pool space
vec3 relief(vec3 p, vec3 w) {
	vec2 a = texture(detail_nrm, p.zy).xy - 0.5, b = texture(detail_nrm, p.xz).xy - 0.5, c = texture(detail_nrm, p.xy).xy - 0.5;
	return vec3(0.0, a.y, a.x) * w.x + vec3(b.x, 0.0, b.y) * w.y + vec3(c.x, c.y, 0.0) * w.z;
}

void fragment() {
	vec3 w = pow(abs(normalize(ln)), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 grain = tri(lp * detail_scale, w);
	vec3 fine = tri(lp * detail_scale * 3.3, w);
	float n = texture(noise_tex, lp.xz * 0.23 + lp.y * 0.17).r;
	vec3 col;
	float snowy = 0.0;
	if (use_atlas) {
		col = texture(atlas_col, UV).rgb;
		snowy = smoothstep(0.18, 0.5, dot(col, vec3(0.333)));
		float under = 1.0 - smoothstep(0.0, 0.07, lp.y + (lp.x > 4.3 ? 0.17 : 0.0));      // no snow lies under water
		col = mix(col, vec3(detail_mean) * tint, snowy * under);
		snowy *= 1.0 - under;
		col *= mix(clamp(dot(grain + fine, vec3(0.1667)) / detail_mean, 0.45, 1.9), 1.0, max(snowy, 0.35));
		NORMAL_MAP = texture(atlas_nrm, UV).rgb;
		NORMAL_MAP_DEPTH = 1.0;
	} else {
		col = grain * tint * mix(0.6, 1.5, clamp(fine.r / detail_mean * 0.5, 0.0, 1.0));
		col *= mix(vec3(1.0), mix(vec3(0.7, 0.7, 0.76), vec3(1.3, 1.17, 1.0), smoothstep(0.35, 0.68, n)), mottle);
		float up = normalize(ln).y + (patches(lp.xz) - 0.5) * 2.2;
		snowy = smoothstep(0.90, 1.12, up) * frost * smoothstep(0.08, 0.2, lp.y);
		if (snowy > 0.0) {
			snowy *= 1.0 - sheltered(lp);
		}
		col = mix(col, vec3(0.70, 0.74, 0.81), snowy);
		if (bump > 0.0) {
			vec3 d = relief(lp * detail_scale, w) + 0.6 * relief(lp * detail_scale * 3.3, w);
			NORMAL = normalize(mat3(VIEW_MATRIX) * (transpose(mat3(pool_inv)) * normalize(normalize(ln) + d * bump * (1.0 - 0.7 * snowy))));
		}
	}
	float z = lp.y + (texture(noise_tex, lp.xz * 1.9 + lp.y).b - 0.5) * 0.12;
	float wet = max(1.0 - smoothstep(wet_z - 0.04, wet_z + 0.05, z), always_wet) * (1.0 - snowy * 0.8);
	ALBEDO = col * mix(1.0, 0.45, wet);
	ROUGHNESS = mix(mix(roughness, 0.55, snowy), 0.12, wet);
	SPECULAR = 0.4;
}
