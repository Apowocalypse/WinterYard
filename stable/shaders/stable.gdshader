// Every matt or shiny surface of the stable. Light comes from maps baked in Cycles (second UV set): lamps and daylight apart, so that day and dusk can be mixed.
// dir maps say where most of the light comes from, so that grain, brick and leather keep their relief. Reflections come from the room's probe.
shader_type spatial;
render_mode diffuse_burley/*MODE*/;

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float normal_scale = 0.0;
uniform float roughness = 1.0;
uniform float glaze = 0.0;              // glazed tiles: their roughness, even. In the packed picture it jumps from block to block, and so did the highlights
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
uniform float lamp = 1.0;               // strength of the lamps
uniform float rest = 0.0;               // with the lamps out: what the eye still makes out of their light
uniform vec3 day = vec3(1.0);           // colour and strength of the sky outside
uniform bool seams = false;             // the cladding: its standing seams need a dark foot (positions as in shell/work/build_shell.py)
uniform float bright = 1.0;             // of everything indoors
instance uniform float ajar = 0.0;       // a door and its frame: how far it stands open. The light was baked with the doors shut, the rebates are black in it. Drawers, glass doors and the bin have a second set of light instead
//OPEN_MAPS
uniform bool within = false;            // the camera is in the building: no haze between it and the far wall
uniform vec3 haze = vec3(0.0);          // the fog of the world, as stable.gd finds it: colour, density, where it begins and ends, curve
uniform float haze_density = 0.0;
uniform vec3 haze_reach = vec3(10.0, 100.0, 1.0);

// Lamps as shine: 5 cm wide and very bright, too fine for the probes' pictures. Every lamp is a strip (a spot is a small ball); stable.gd fills this in from lamps.json: the hall, the vet room, one cell for all six, the uplights that only the roof sees.
const int LAMPS = 60;
uniform mat4 to_stable = mat4(1.0);
uniform ivec4 lamp_count = ivec4(0);    // hall, vet room, cell, uplights for the roof
uniform vec4 lamp_at[LAMPS];            // middle, length
uniform vec4 lamp_along[LAMPS];         // direction of the length, width
uniform vec4 lamp_face[LAMPS];          // where it shines, cosine of a spot's half angle (-1: a strip)
uniform vec4 lamp_colour[LAMPS];        // radiance; 1 = daylight, 2 = a lamp of a cell in its name's colour
uniform vec3 names[6];

// how much of the way from p to p + c is free of a block of rooms (its x and z range)
float past(vec3 p, vec3 c, vec4 block) {
	vec2 dir = vec2(abs(c.x) < 1e-4 ? 1e-4 : c.x, abs(c.z) < 1e-4 ? 1e-4 : c.z);
	vec2 u = (block.xy - p.xz) / dir;
	vec2 w = (block.zw - p.xz) / dir;
	vec2 near = min(u, w);
	vec2 far = max(u, w);
	return 1.0 - smoothstep(0.0, 0.15, (min(min(far.x, far.y), 1.0) - max(max(near.x, near.y), 0.0)) * length(dir));
}

vec3 lamp_shine(vec3 p, vec3 n, vec3 v, float rough, vec3 f0) {
	float room_z = p.z;
	int from = 0;
	int to = lamp_count.x;
	bool hall = p.y < 3.4;
	if (p.y > 3.72) {
		from = to + lamp_count.y + lamp_count.z;
		to = from + lamp_count.w;
	} else if (p.x > 8.0 && p.z < -24.9) {
		hall = false;
		from = to;
		to += lamp_count.y;
	} else if (p.x < 3.73 && p.z < -12.6) {
		from = to + lamp_count.y;
		to = from + lamp_count.z;
		hall = false;
		room_z = p.z - 1.5;
		p.z += 3.2 * floor((-p.z - 12.6) / 3.2);       // as if in the first cell
	}
	float al = max(rough * rough, 0.004);
	float a2 = al * al;
	int cell = clamp(int(floor((-room_z - 11.1) / 3.2)), 0, 5);        // the nearest name sign, or the cell one is in
	vec3 r = reflect(-v, n);
	vec3 sum = vec3(0.0);
	for (int i = from; i < to; i++) {
		vec3 x = lamp_along[i].xyz;
		vec3 c = lamp_at[i].xyz - p;
		bool named = lamp_colour[i].a > 1.5;
		if (named && hall) {
			c.z -= 3.2 * float(cell);
		}
		float len = lamp_at[i].w;
		float wid = lamp_along[i].w;
		// the point of the strip nearest to the mirrored line of sight
		float rx = dot(r, x);
		float t = clamp((dot(r, c) * rx - dot(c, x)) / max(1.0 - rx * rx, 1e-4), -0.5 * len, 0.5 * len);
		vec3 l = c + x * t;
		vec3 off = r * max(dot(l, r), 0.0) - l;
		l += off * min(1.0, 0.5 * wid / max(length(off), 1e-5));
		float d = max(length(l), 0.02);                 // the sills lie in the plane of the window lamps
		l /= d;
		float nl = dot(n, l);
		float shine = -dot(l, lamp_face[i].xyz);
		float cone = lamp_face[i].w;
		if (nl <= 0.0 || shine <= max(cone, 0.0)) {
			continue;
		}
		float free = hall ? past(p, c, vec4(7.95, -32.0, 12.6, -24.85)) * past(p, c, vec4(0.0, -32.0, 3.68, -12.55)) : 1.0;
		float side = sqrt(max(1.0 - dot(l, x) * dot(l, x), 1e-4));
		float face = cone > 0.0 ? 1.0 : min(1.0, shine / side);
		vec3 h = normalize(l + v);
		float nh = clamp(dot(n, h), 0.0, 1.0);
		float vh = clamp(dot(v, h), 0.05, 1.0);
		float k = a2 / (nh * nh * (a2 - 1.0) + 1.0);
		float lobe = 12.57 * vh * a2;                   // solid angle that the blurred mirror image covers
		float tl = len * side / d;
		float tw = wid * face / d;
		float part = k * k * tl * tw / sqrt((tl * tl + lobe) * (tw * tw + lobe));
		float g = 2.0 * nl / (nl + sqrt(a2 + (1.0 - a2) * nl * nl));
		vec3 f = f0 + (1.0 - f0) * pow(1.0 - vh, 5.0);
		sum += f * (free * part * g * (cone > 0.0 ? smoothstep(cone, mix(cone, 1.0, 0.5), shine) : 1.0)) * lamp_colour[i].rgb * (named ? names[cell] * lamp : lamp_colour[i].a > 0.5 ? day : vec3(lamp));
	}
	return min(sum, vec3(60.0));
}

float seam_foot(vec3 p, vec3 n) {
	bool gable = min(-p.z, 32.0 + p.z) < min(p.x, 12.6 - p.x);
	float a = gable ? p.x : -p.z;
	float gap = gable ? 12.44 / 28.0 : 31.84 / 71.0;
	float d = abs(mod(a - 0.08 + 0.5 * gap, gap) - 0.5 * gap);
	if (abs(gable ? n.x : n.z) > 0.7) {
		return 0.55;
	}
	float soft = max(0.03, fwidth(a));
	return d < 0.0065 ? 1.0 : 1.0 - 0.55 * exp(-(d - 0.006) / soft) * 0.03 / soft;
}

//SOFT
void fragment() {
	vec2 uv = UV * uv_scale.xy + uv_offset.xy;
	vec4 col = texture(albedo_tex, uv) * albedo;
	//SCISSOR
	vec4 orm = texture(orm_tex, uv);
	if (glaze > 0.0) {
		orm.g = mix(glaze, 0.8, smoothstep(0.2, 0.7, orm.g));       // the joints stay matt
	}
	vec3 n0 = normalize(NORMAL);
	vec3 n = n0;
	if (normal_scale > 0.0) {
		vec3 t;
		t.xy = (texture(normal_tex, uv).xy * 2.0 - 1.0) * normal_scale;
		t.z = sqrt(max(0.0, 1.0 - dot(t.xy, t.xy)));
		n = normalize(TANGENT * t.x + BINORMAL * t.y + n0 * t.z);
	}
	float outside = step(1.0, UV2.x);
	vec3 p = (to_stable * INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 at = vec2(UV2.x - outside, UV2.y);
	vec3 turn = (INV_VIEW_MATRIX * vec4(n - n0, 0.0)).xyz;
	turn = vec3(turn.x, -turn.z, turn.y);                  // Blender's axes, as baked
	vec3 a = textureLod(lm_lamp, at, 0.0).rgb * (1.0 - outside * smoothstep(3.6, 4.0, p.y));       // no lamp outside reaches the gable; what the map has there leaked through the roof
	vec3 left = dot(a, vec3(0.3, 0.59, 0.11)) * vec3(0.55, 0.75, 1.0) * rest * (1.0 - outside);
	a = (a * lamp + left) * clamp(1.0 + dot((textureLod(lm_lamp_dir, at, 0.0).rgb - 0.50196) * 4.0, turn), 0.1, 2.5);
	vec3 b = textureLod(lm_day, at, 0.0).rgb * day * clamp(1.0 + dot((textureLod(lm_day_dir, at, 0.0).rgb - 0.50196) * 4.0, turn), 0.1, 2.5);
	//OPEN_LIGHT
	//FABRIC
	a = max(a, vec3(0.55, 0.50, 0.44) * ajar * (lamp + rest) * (1.0 - outside) * (0.75 + 0.25 * (INV_VIEW_MATRIX * vec4(n0, 0.0)).y));
	float k = mix(bright, 1.0, outside);
	a *= k;
	b *= k;
	NORMAL = n;
	if (seams) {
		col.rgb *= seam_foot(p, mat3(to_stable) * mat3(INV_VIEW_MATRIX) * n0);
	}
	ALBEDO = col.rgb;
	METALLIC = orm.b * metallic;
	float lit = mix(clamp(8.0 * dot(a + b, vec3(0.3, 0.59, 0.11)), 0.02, 1.0), 1.0, outside);          // dark gaps stay dark, steel too
	ALBEDO *= mix(1.0, lit, METALLIC);
	ROUGHNESS = orm.g * roughness;
	// matt ceilings: what a probe shows at such a flat angle comes from its corners and would draw their outlines
	SPECULAR = specular * mix(1.0, 0.35, step((INV_VIEW_MATRIX * vec4(n0, 0.0)).y, -0.9) * smoothstep(0.35, 0.6, ROUGHNESS));
	//CLEARCOAT
	float seen = (CAMERA_VISIBLE_LAYERS & (1u << 20u)) != 0u ? glow : min(glow, 1.6 + 0.1 * glow);     // white enough for the eye; the full strength would only drown the lamp's rim in bloom
	EMISSION = emission * texture(emission_tex, uv).rgb * seen + a * col.rgb * (1.0 - METALLIC) * outside;
	if (outside < 0.5) {
		mat3 turned = mat3(to_stable) * mat3(INV_VIEW_MATRIX);
		float most = mix(60.0, 0.5, METALLIC * smoothstep(0.12, 0.28, ROUGHNESS));       // brushed steel right under a spot stays steel (Cycles), it would burn out here
		EMISSION += min(lamp_shine(p, turned * n, turned * VIEW, ROUGHNESS, mix(vec3(0.08 * SPECULAR), col.rgb, METALLIC)), vec3(most)) * bright
				* lit;
		EMISSION += left * max(0.0, 0.4 - dot(col.rgb, vec3(0.45)));       // eyes used to the dark: black padding must not vanish
	}
	IRRADIANCE = vec4(a + b, 1.0 - outside);
	RADIANCE = vec4((a + b) * 0.5, 1.0 - outside);         // where no probe reaches
	FOG = vec4(haze, within && outside < 0.5 ? 0.0 : haze_density * pow(smoothstep(haze_reach.x, haze_reach.y, length(VERTEX)), haze_reach.z));
}
