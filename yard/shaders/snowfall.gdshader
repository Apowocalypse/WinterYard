// Falling snow round the camera. Flakes hang in a lattice fixed to the world that repeats every `box`, so walking
// moves through them; each frame the copy nearest the camera is drawn. None under the listed roofs.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled;
const int ROOFS = 12;
uniform vec3 box = vec3(26.0, 14.0, 26.0);
uniform vec3 wind = vec3(0.42, -1.0, -0.14);
uniform vec4 roof_at[ROOFS];                 // x, z, cos, sin of the turn
uniform vec4 roof_size[ROOFS];               // half sizes, eaves height, 0 = not used
uniform vec3 tint = vec3(0.86, 0.89, 0.94);
varying float alpha;
void vertex() {
	vec3 seed = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec4 c = INSTANCE_CUSTOM;
	vec3 q = seed * box + wind * TIME * (0.8 + 0.4 * c.x);
	float a = TIME * (0.9 + c.z) + c.x * TAU;
	q += vec3(sin(a) * 0.17, 0.0, cos(a * 0.83) * 0.13);
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 p = eye + mod(q - eye + box * 0.5, box) - box * 0.5;
	vec4 v = VIEW_MATRIX * vec4(p, 1.0);
	float dist = length(v.xyz);
	vec3 far = abs(p - eye) / (box * 0.5);
	float rim = 1.0 - smoothstep(0.75, 1.0, max(far.x, max(far.y, far.z)));
	float s = c.y * smoothstep(0.7, 2.5, dist);
	float shown = max(s, dist * 0.00065);
	alpha = clamp(s * s / (shown * shown), 0.0, 1.0) * rim;
	for (int i = 0; i < ROOFS; i++) {
		vec2 r = p.xz - roof_at[i].xy;
		r = vec2(r.x * roof_at[i].z + r.y * roof_at[i].w, r.y * roof_at[i].z - r.x * roof_at[i].w);
		if (roof_size[i].w > 0.0 && abs(r.x) < roof_size[i].x && abs(r.y) < roof_size[i].y && p.y < roof_size[i].z) { shown = 0.0; }
	}
	v.xy += VERTEX.xy * shown * vec2(2.2, 2.7);
	VERTEX = v.xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	ALBEDO = tint;
	ALPHA = (1.0 - smoothstep(0.3, 1.0, length(UV - 0.5) * 2.0)) * alpha;
}
