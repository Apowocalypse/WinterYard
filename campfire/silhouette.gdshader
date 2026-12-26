// A doll that has not been found: a dark figure, nearly black, a little transparent.
shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_always, shadows_disabled;
stencil_mode read, write, compare_not_equal, 7;      // every dot once, where arms and legs overlap, too; campfire.gd gives each doll its own number

void fragment() {
	ALBEDO = vec3(0.006, 0.006, 0.009);
	ALPHA = 0.86;
}
