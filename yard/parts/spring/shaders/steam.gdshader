// Steam puffs rising off the pool. Each lives exactly one 4 s loop, born at its own phase,
// and is invisible at birth and death.
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled, fog_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 color : source_color = vec3(0.77, 0.79, 0.83);
uniform float density = 0.25;

varying flat vec4 data; // life, seed u, seed v, strength

void vertex() {
	float life = fract(TIME / 4.0 + INSTANCE_CUSTOM.x);
	data = vec4(life, INSTANCE_CUSTOM.y, INSTANCE_CUSTOM.z, INSTANCE_CUSTOM.w);
	float size = mix(0.55, 1.5, INSTANCE_CUSTOM.w) * mix(0.55, 1.25, life);
	vec3 c = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	c.y += life * mix(0.7, 1.35, INSTANCE_CUSTOM.y);
	c.x += life * 0.3 + 0.09 * sin(TAU * (life + INSTANCE_CUSTOM.z));
	c.z += 0.08 * sin(TAU * (life + INSTANCE_CUSTOM.y));
	vec4 v = VIEW_MATRIX * vec4(c, 1.0);
	v.xy += VERTEX.xy * size * vec2(1.0, 0.85);
	VERTEX = v.xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 q = UV - 0.5;
	float n1 = texture(noise_tex, UV * 0.55 + data.yz + vec2(0.05, 0.22) * data.x).r;
	float n2 = texture(noise_tex, UV * 1.3 + data.zy + vec2(-0.1, 0.4) * data.x).g;
	float body = 1.0 - smoothstep(0.12, 0.5, length(q) + (n2 - 0.5) * 0.22);
	float wisp = smoothstep(0.36, 0.72, n1 * 0.65 + n2 * 0.35);
	float fade = pow(sin(PI * data.x), 1.5);
	vec4 s = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_tex, SCREEN_UV, 0.0).r, 1.0);
	float soft = smoothstep(0.0, 0.35, VERTEX.z - s.z / s.w);
	ALBEDO = color;
	ALPHA = body * wisp * fade * soft * smoothstep(1.0, 3.0, -VERTEX.z) * density;
}
