// The soft shadow under a doll that sits in a room with baked light.
shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, shadows_disabled;

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.55 * smoothstep(1.0, 0.25, length(UV * 2.0 - 1.0));
}
