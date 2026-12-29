// Every matt or shiny surface of the house. Light comes from maps baked in Cycles (second UV set): lamps and daylight apart, so that day and dusk can be mixed.
// dir maps say where most of the light comes from, so that grain, brick and leather keep their relief. Reflections come from the room's probe.
shader_type spatial;
//RENDER_MODE

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float normal_scale = 0.0;
uniform float roughness = 1.0;
uniform float metallic = 0.0;
uniform float specular = 0.5;
uniform vec3 emission : source_color = vec3(0.0);
uniform sampler2D emission_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform float glow = 0.0;
uniform vec3 uv_scale = vec3(1.0);
uniform vec3 uv_offset = vec3(0.0);
uniform float clearcoat = 0.0;
uniform float clearcoat_roughness = 0.1;

uniform sampler2D lm_lamp : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D lm_day : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D lm_lamp_dir : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D lm_day_dir : filter_linear, repeat_disable, hint_default_black;
//AJAR_MAPS
uniform float lamp = 1.0;               // strength of the lamps
uniform vec3 day = vec3(1.0);           // colour and strength of the sky outside
uniform vec3 dim = vec3(0.0);           // with the lamps out: the least light there is indoors
uniform vec2 eye = vec2(1.0, 0.0);                // with the lamps out: the eye gets used to the dark, daylight indoors counts for more
uniform int lamps_out = 0;              // 1: this surface is a lamp, and it is out. 2: floor 2's chart, whose top row holds the lamps' colours (but cyan, teal, green and red are status lights) above the screens. 3: chart rt_glow, where only the moon lamp, the opal globes and the warm strip are lamps; screens and candles stay

//SOFT
void fragment() {
	vec2 uv = UV * uv_scale.xy + uv_offset.xy;
	vec4 col = texture(albedo_tex, uv) * albedo;
	//SCISSOR
	vec4 orm = texture(orm_tex, uv);
	vec3 n0 = normalize(NORMAL);
	vec3 n = n0;
	if (normal_scale > 0.0) {
		vec3 t;
		t.xy = (texture(normal_tex, uv).xy * 2.0 - 1.0) * normal_scale;
		t.z = sqrt(max(0.0, 1.0 - dot(t.xy, t.xy)));
		n = normalize(TANGENT * t.x + BINORMAL * t.y + n0 * t.z);
	}
	float outside = step(1.0, UV2.x);
	vec2 at = vec2(UV2.x - outside, UV2.y);
	vec3 turn = (INV_VIEW_MATRIX * vec4(n - n0, 0.0)).xyz;
	turn = vec3(turn.x, -turn.z, turn.y);                  // Blender's axes, as baked
	vec3 a = textureLod(lm_lamp, at, 0.0).rgb * lamp * clamp(1.0 + dot((textureLod(lm_lamp_dir, at, 0.0).rgb - 0.50196) * 4.0, turn), 0.1, 2.5);
	vec3 b = textureLod(lm_day, at, 0.0).rgb * day * clamp(1.0 + dot((textureLod(lm_day_dir, at, 0.0).rgb - 0.50196) * 4.0, turn), 0.1, 2.5);
	//AJAR
	//FABRIC
	b *= mix(1.0 + (eye.x - 1.0) / (1.0 + eye.y * max(b.r, max(b.g, b.b))), 1.0, outside);
	float open_room = 1.0;                                 // how much of the room's probe a face sees: little inside a cupboard
	//INSIDE
	NORMAL = n;
	ALBEDO = col.rgb;
	METALLIC = orm.b * metallic * open_room;
	ROUGHNESS = orm.g * roughness;
	// matt ceilings: what a probe shows at such a flat angle comes from its corners and would draw their outlines
	SPECULAR = specular * mix(1.0, 0.35, step((INV_VIEW_MATRIX * vec4(n0, 0.0)).y, -0.9) * smoothstep(0.35, 0.6, ROUGHNESS)) * open_room;
	//FINISH
	//CLEARCOAT
	float seen = (CAMERA_VISIBLE_LAYERS & (1u << 20u)) != 0u ? glow : min(glow, 1.6 + 0.1 * glow);     // white enough for the eye; the full strength would only drown the lamp's rim in bloom
	if (lamps_out == 1 || (lamps_out == 2 && uv.y < 0.0625 && (uv.x < 0.5 || uv.x > 0.75)) || (lamps_out == 3 && (
			(uv.x > 0.2055 && uv.x < 0.4546 && uv.y > 0.7295 && uv.y < 0.8535) || (uv.x > 0.9575 && uv.x < 0.9878 && uv.y > 0.2115 && uv.y < 0.2730) || (uv.x > 0.9897 && uv.y > 0.0600 && uv.y < 0.0689)))) {
		seen = 0.0;
	}
	EMISSION = emission * texture(emission_tex, uv).rgb * seen + a * col.rgb * (1.0 - METALLIC) * outside;
	IRRADIANCE = vec4(a + b + dim, 1.0 - outside);
	RADIANCE = vec4((a + b) * 0.5, 1.0 - outside);         // where no probe reaches
}
