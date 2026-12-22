// Hot-spring water: refraction with depth colour, short screen-space reflections,
// churning ripples and rings where the spout lands. Everything repeats every 4 s.
shader_type spatial;
render_mode blend_mix, fog_disabled;

uniform mat4 pool_inv;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normal_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 splash = vec2(-2.52, 0.55);
uniform vec3 deep_color : source_color = vec3(0.07, 0.27, 0.29);
uniform float ripple = 1.0;

varying vec3 lp;

void vertex() {
	lp = (pool_inv * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float view_z(vec2 uv, mat4 inv_proj) {
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, textureLod(depth_tex, uv, 0.0).r, 1.0);
	return v.z / v.w;
}

vec2 slope_at(vec2 uv) {
	return texture(normal_tex, uv).xy * 2.0 - 1.0;
}

void fragment() {
	float t = fract(TIME / 4.0);
	vec2 c = vec2(cos(TAU * t), sin(TAU * t));
	vec2 p = lp.xz;
	// two layers circling opposite ways: they interfere, so the surface churns instead of drifting
	vec2 slope = slope_at(p / 2.4 + c * 0.04) * 0.055 + slope_at(p / 0.85 - c.yx * 0.07 + vec2(0.37, 0.11)) * 0.035;
	float d = distance(p, splash);
	slope += (p - splash) / max(d, 0.01) * cos(d * TAU / 0.19 - TAU * 8.0 * t) * 0.12 / (1.0 + 5.0 * d * d);
	slope *= ripple;
	// pool space -> view space (the pool transform is rigid)
	vec3 wn = transpose(mat3(pool_inv)) * normalize(vec3(-slope.x, 1.0, -slope.y));
	NORMAL = normalize(mat3(VIEW_MATRIX) * wn);

	float thick = max(VERTEX.z - view_z(SCREEN_UV, INV_PROJECTION_MATRIX), 0.0);
	vec2 uv = SCREEN_UV + slope * 0.12 * clamp(thick, 0.0, 1.0);
	float z2 = view_z(uv, INV_PROJECTION_MATRIX);
	if (z2 > VERTEX.z) { // that pixel is in front of the water
		uv = SCREEN_UV;
		z2 = view_z(uv, INV_PROJECTION_MATRIX);
	}
	thick = max(VERTEX.z - z2, 0.0) * length(VERTEX) / -VERTEX.z;
	vec3 bed = textureLod(screen_tex, uv, 0.0).rgb;
	vec3 refr = bed * exp(-thick * vec3(0.95, 0.3, 0.27)) + deep_color * (1.0 - exp(-thick * 0.85));

	float fres = 0.02 + 0.98 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	// march the reflected ray against the depth buffer; misses show the sky
	vec3 r = reflect(-VIEW, NORMAL);
	vec3 q = VERTEX;
	float stp = 0.12;
	float hit = 0.0;
	vec3 hit_col = vec3(0.0);
	for (int i = 0; i < 28; i++) {
		q += r * stp;
		vec4 h = PROJECTION_MATRIX * vec4(q, 1.0);
		vec2 s = h.xy / h.w * 0.5 + 0.5;
		if (h.w <= 0.0 || s.x < 0.0 || s.x > 1.0 || s.y < 0.0 || s.y > 1.0) {
			break;
		}
		float behind = view_z(s, INV_PROJECTION_MATRIX) - q.z;
		if (behind > 0.0) {
			bool clean = behind < stp * 1.6 + 0.15;
			// passing behind something (under the deck) is still a better guess than the sky
			hit_col = textureLod(screen_tex, s, 0.0).rgb;
			hit = smoothstep(0.0, 0.08, min(min(s.x, 1.0 - s.x), min(s.y, 1.0 - s.y))) * (clean ? 1.0 : 0.65);
			if (clean) {
				break;
			}
		}
		stp *= 1.11;
	}
	ALBEDO = vec3(0.0);
	ROUGHNESS = 0.04;
	SPECULAR = 0.5 * (1.0 - hit);
	EMISSION = mix(refr * (1.0 - fres), hit_col, hit * clamp(fres * 2.5, 0.0, 1.0));
}
