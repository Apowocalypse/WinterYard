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

varying vec3 lp;
varying vec3 ln;

void vertex() {
	mat4 m = pool_inv * MODEL_MATRIX;
	lp = (m * vec4(VERTEX, 1.0)).xyz;
	ln = normalize(mat3(m) * NORMAL);
}

void fragment() {
	vec3 col = texture(albedo_tex, UV).rgb * tint;
	float weather = smoothstep(0.42, 0.7, texture(noise_tex, vec2(lp.x + lp.z, lp.y * 0.25) * 0.55).r);
	col = mix(col, mix(col * vec3(0.5, 0.5, 0.52), vec3(0.09, 0.085, 0.08), 0.5), weather * 0.6);
	float up = (FRONT_FACING ? ln.y : -ln.y) + (texture(noise_tex, lp.xz * 1.7).g - 0.5) * 1.5;
	float snowy = smoothstep(0.82, 1.08, up) * frost;
	ALBEDO = mix(col, vec3(0.6, 0.65, 0.75), snowy);
	ROUGHNESS = mix(min(1.0, roughness + weather * 0.25), 0.55, snowy);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 0.9 * (1.0 - snowy);
	SPECULAR = 0.35;
}
