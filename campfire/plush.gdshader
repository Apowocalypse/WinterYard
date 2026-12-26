// Dolls and camp. Only the fire lights them for real; the light of the room (baked, so no lamp reaches them) comes in as a soft glow from above and below.
shader_type spatial;
render_mode ambient_light_disabled, fog_disabled, cull_disabled;

uniform vec3 albedo : source_color = vec3(1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float normal_scale = 0.0;
uniform float roughness = 0.95;
uniform float specular = 0.3;
uniform vec3 glow : source_color = vec3(0.0);
uniform sampler2D glow_tex : source_color, filter_linear_mipmap, repeat_disable, hint_default_white;
uniform bool ember = false;             // embers: the vertex colour says how hot
uniform float own_light = 0.0;          // fairy lights and lantern: shine in their own colour
instance uniform vec3 room_up = vec3(0.3);
instance uniform vec3 room_down = vec3(0.1);

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	if (normal_scale > 0.0) {
		vec3 t;
		t.xy = (texture(normal_tex, UV).xy * 2.0 - 1.0) * normal_scale;
		t.z = sqrt(max(0.0, 1.0 - dot(t.xy, t.xy)));
		vec3 bent = TANGENT * t.x + BINORMAL * t.y + n * t.z;
		if (dot(bent, bent) > 0.01) {           // false for a broken tangent, too
			n = normalize(bent);
		}
	}
	vec3 col = albedo * COLOR.rgb * texture(albedo_tex, UV).rgb;
	float up = (INV_VIEW_MATRIX * vec4(n, 0.0)).y * 0.5 + 0.5;
	ROUGHNESS = roughness;
	SPECULAR = specular;
	NORMAL = n;
	if (ember) {
		float breath = 0.75 + 0.25 * sin(TIME * 1.7 + at.x * 90.0 + at.z * 70.0) * sin(TIME * 0.9 + at.z * 110.0);
		float heat = COLOR.r * breath;
		ALBEDO = vec3(0.03);
		EMISSION = vec3(1.0, 0.24 * heat, 0.03 * heat) * heat * heat * 3.0;
	} else {
		ALBEDO = col;
		EMISSION = col * mix(room_down, room_up, up) + glow * texture(glow_tex, UV).rgb + COLOR.rgb * own_light;
	}
}
