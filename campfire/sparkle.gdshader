// A small four-pointed star, turned to the camera. Not added to what lies behind it, or it would vanish before snow and white walls.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, shadows_disabled;

uniform float strength = 1.0;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float star = max(0.0, 1.0 - sqrt(p.x) - sqrt(p.y)) * 2.2 + max(0.0, 0.35 - length(p)) * 2.5;
	ALBEDO = COLOR.rgb * strength;
	ALPHA = clamp(star, 0.0, 1.0) * COLOR.a;
}
