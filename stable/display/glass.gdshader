shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float brightness;

void fragment() {
	vec4 pixel = texture(picture, UV, -0.55);
	ALBEDO = pixel.rgb * brightness;
	// Approximate the reference's sRGB compositing on a linear HDR background.
	ALPHA = 1.0 - pow(1.0 - pixel.a, 1.65);
}
