// Fir boughs, twigs and shrubs: alpha-tested cards, lit mostly from above on both sides.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	ALBEDO = c.rgb;
	ALPHA = clamp(c.a * (1.0 + textureQueryLod(albedo_tex, UV).x * 0.25), 0.0, 1.0); // keep distant needles from thinning away
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(albedo_tex, 0));
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0) + NORMAL * 0.45);
	BACKLIGHT = vec3(0.1);
}
