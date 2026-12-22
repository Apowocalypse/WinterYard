// Droplets kicked up where the spout lands; each makes a whole number of hops per loop.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled;

void vertex() {
	float s = fract(fract(TIME / 4.0) * INSTANCE_CUSTOM.y + INSTANCE_CUSTOM.x);
	vec3 c = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec2 dir = vec2(cos(INSTANCE_CUSTOM.z), sin(INSTANCE_CUSTOM.z)) * INSTANCE_CUSTOM.w * s;
	c.x += dir.x;
	c.z += dir.y;
	c.y += COLOR.r * 4.0 * s * (1.0 - s);
	vec4 v = VIEW_MATRIX * vec4(c, 1.0);
	v.xy += VERTEX.xy * COLOR.g * 2.0 * sin(PI * s);
	VERTEX = v.xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	ALBEDO = vec3(0.75, 0.85, 0.92);
	ALPHA = (1.0 - smoothstep(0.5, 1.0, length(UV - 0.5) * 2.0)) * 0.7;
}
