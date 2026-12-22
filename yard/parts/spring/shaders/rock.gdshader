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

varying vec3 lp;
varying vec3 ln;

void vertex() {
	mat4 m = pool_inv * MODEL_MATRIX;
	lp = (m * vec4(VERTEX, 1.0)).xyz;
	ln = normalize(mat3(m) * NORMAL);
}

vec3 tri(vec3 p, vec3 w) {
	return texture(detail, p.zy).rgb * w.x + texture(detail, p.xz).rgb * w.y + texture(detail, p.xy).rgb * w.z;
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
		col *= mix(clamp(dot(grain + fine, vec3(0.1667)) / detail_mean, 0.45, 1.9), 1.0, max(snowy, 0.35));
		NORMAL_MAP = texture(atlas_nrm, UV).rgb;
		NORMAL_MAP_DEPTH = 1.0;
	} else {
		col = grain * tint * mix(0.6, 1.5, clamp(fine.r / detail_mean * 0.5, 0.0, 1.0));
		col *= mix(vec3(0.7, 0.7, 0.76), vec3(1.3, 1.17, 1.0), smoothstep(0.35, 0.68, n));
		float up = normalize(ln).y + (texture(noise_tex, lp.xz * 1.3).g - 0.5) * 1.5;
		snowy = smoothstep(0.82, 1.08, up) * frost * smoothstep(0.08, 0.2, lp.y);
		col = mix(col, vec3(0.6, 0.65, 0.75), snowy);
	}
	float z = lp.y + (texture(noise_tex, lp.xz * 1.9 + lp.y).b - 0.5) * 0.12;
	float wet = max(1.0 - smoothstep(wet_z - 0.04, wet_z + 0.05, z), always_wet) * (1.0 - snowy * 0.8);
	ALBEDO = col * mix(1.0, 0.45, wet);
	ROUGHNESS = mix(mix(roughness, 0.55, snowy), 0.12, wet);
	SPECULAR = 0.4;
}
