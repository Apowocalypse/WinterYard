// Overcast sky of the hot spring's demo; tint darkens and blues it at dusk.
shader_type sky;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float strength = 1.05;
uniform vec3 tint = vec3(1.0);
uniform vec3 haze : source_color = vec3(0.67, 0.69, 0.74);   // the fog's colour: sky and far ground meet without a line
uniform float haze_share = 1.0;                              // 0 in clear air
void sky() {
	vec3 d = EYEDIR;
	float n = texture(noise_tex, d.xz / (abs(d.y) + 0.7) * 0.45).r;
	float f = n * 0.5 + d.y;
	vec3 col = mix(vec3(0.52, 0.535, 0.58), vec3(0.80, 0.78, 0.81), clamp((f - 0.05) / 0.25, 0.0, 1.0));
	col = mix(col, vec3(0.58, 0.61, 0.70), clamp((f - 0.30) / 0.32, 0.0, 1.0));
	col = mix(col, vec3(0.34, 0.40, 0.55), clamp((f - 0.62) / 0.38, 0.0, 1.0));
	COLOR = mix(col * strength * tint, haze, haze_share * (1.0 - smoothstep(-0.02, 0.16, d.y)));
}
