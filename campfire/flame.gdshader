// One flame on a card that turns to the camera. Its instance number shifts the flicker.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, blend_add, shadows_disabled;

instance uniform float seed = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	vec3 up = normalize(vec3(0.0, 1.0, 0.0) + INV_VIEW_MATRIX[1].xyz * 0.35);
	vec3 side = normalize(cross(up, INV_VIEW_MATRIX[2].xyz));
	mat4 turn = mat4(vec4(side, 0.0), vec4(up, 0.0), vec4(cross(side, up), 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * turn;
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);               // y: 0 at the foot
	float t = TIME * 1.15 + seed * 7.3;
	float sway = (noise(vec2(p.y * 2.2 - t * 1.6, seed * 3.0)) - 0.5) * p.y * 0.95;
	float lick = noise(vec2(p.x * 2.6 + seed, p.y * 2.4 - t * 2.4)) * 0.65 + noise(vec2(p.x * 6.0, p.y * 5.0 - t * 4.0 + seed)) * 0.35;
	float wide = 0.62 * pow(1.0 - p.y, 0.75) * smoothstep(-0.12, 0.16, p.y);
	float body = 1.0 - abs(p.x + sway) / max(wide, 0.001) - p.y * 0.55 * lick - 0.30 * lick;
	float a = smoothstep(0.0, 0.45, body) * smoothstep(1.0, 0.7, p.y);
	vec3 hot = mix(vec3(0.95, 0.16, 0.015), vec3(1.0, 0.62, 0.16), smoothstep(0.12, 0.75, body - p.y * 0.15));
	ALBEDO = hot * a * 1.35;
}
