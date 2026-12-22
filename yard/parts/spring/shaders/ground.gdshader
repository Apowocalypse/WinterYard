// Terrain: one baked map (snow, gravel), darkened and glossy where it is wet by the water.
shader_type spatial;

uniform mat4 pool_inv;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D snow_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 lp;

void vertex() {
	lp = (pool_inv * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 col = texture(albedo_tex, UV).rgb;
	float snowy = smoothstep(0.35, 0.75, col.r);
	float wet = (1.0 - smoothstep(0.05, 0.19, lp.y)) * (1.0 - snowy);
	ALBEDO = col * mix(1.0, 0.65, wet);
	ROUGHNESS = mix(mix(0.75, 0.55, snowy), 0.12, wet);
	vec3 base = texture(normal_tex, UV).rgb;
	vec2 grain = texture(snow_nrm, lp.xz * 0.7).xy - 0.5;
	NORMAL_MAP = vec3(clamp(base.xy + grain * 0.6 * snowy, 0.0, 1.0), base.z);
	BACKLIGHT = vec3(0.12, 0.14, 0.18) * snowy;
	SPECULAR = 0.3;
}
