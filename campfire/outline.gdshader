// Its soft outline: a skin a little larger than the figure, seen from inside, and never over a dark figure (stencil).
shader_type spatial;
render_mode unshaded, fog_disabled, cull_front, depth_draw_never, blend_add, shadows_disabled;
stencil_mode read, compare_not_equal, 7;

uniform vec3 colour : source_color = vec3(1.0);
uniform float width = 0.011;            // metres

void vertex() {
	VERTEX += NORMAL * width;
}

void fragment() {
	float soft = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	ALBEDO = colour * smoothstep(0.0, 0.85, soft) * 0.8;
}
