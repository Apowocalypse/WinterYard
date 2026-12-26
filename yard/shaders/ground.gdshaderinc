// The yard's snow. Paths are strips of real prints and ruts laid along each line: the maps say, for every point of
// the ground, how far along (s) and across (d) the nearest foot path, cart road and track it lies.
// ground.gdshader: the terrain. ground_part.gdshader (PART): the snow a part brings along, which keeps its own
// texture only where there is something to see: dirt, sand, prints. ground_spring.gdshader (PART, SPRING): the same at
// the hot spring, whose texture says where its gravel lies. ground_play.gdshader (PLAY): the terrain round the snowman and the
// snow forts, with one more layer of prints over everything.

// how finely the depth of prints and ruts is traced, and from where to where it fades out; settings can put coarser ones before the #include
#ifndef STEPS
#define STEPS 9
#define HALVINGS 5
#define DEPTH_ENDS 11.0
#define DEPTH_FULL 7.0
#endif

uniform sampler2D path_a : filter_linear, repeat_disable;   // s, d of foot paths; s, d of cart roads
uniform sampler2D path_b : filter_linear, repeat_disable;   // s, d of the track; its direction
uniform sampler2D path_c : filter_linear, repeat_disable;   // directions of foot paths and cart roads
uniform sampler2D path_d : filter_linear, repeat_disable;   // plain distance to foot path, cart road, track
uniform sampler2D mask : filter_linear, repeat_disable;     // sure foot, sure cart, carts on the track, shade of crowns
uniform vec4 map_rect;                                      // x0, y0, width, height in metres (texel centres)
uniform vec2 map_size;
uniform sampler2D foot_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D foot_b : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cart_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cart_b : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D track_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D track_b : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shared_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shared_b : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tramp_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tramp_b : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_t : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 snow_tint = vec3(1.0);
uniform float print_depth = 1.25;
uniform vec4 start_line = vec4(97.0, 143.0, 0.067, -0.998); // plan position and direction of the track there
uniform vec4 earth = vec4(-19.5, 131.35, 7.0, 1.0);         // the gazebo's bare earth runs out into the path here

#ifdef PLAY
uniform sampler2D play_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D play_b : filter_linear_mipmap_anisotropic, repeat_enable;     // its roughness channel says how much of the layer shows
uniform vec4 play_at;                                       // plan position of its middle, direction of its x
uniform float play_size;
#endif
#ifdef PART
uniform sampler2D own_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D own_nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 own_disc = vec4(0.0);                          // plan position, radius: all of the part's texture inside it
#ifdef SPRING
uniform sampler2D gravel_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D clip_map : filter_linear, repeat_disable; // distance to the edge of its ground
uniform vec2 spring_at;                                     // plan position
#endif
varying vec3 wt;
varying vec3 wb;
#endif
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = mat3(MODEL_MATRIX) * NORMAL;
#ifdef PART
	wt = mat3(MODEL_MATRIX) * TANGENT;
	wb = mat3(MODEL_MATRIX) * BINORMAL;
#endif
}

struct Layer { vec3 col; vec3 slope; float rough; float ao; float h; };

// view: where the eye's ray moves over the ground per metre of depth (plan), near: 1 close by, 0 = flat
Layer pick(sampler2D a, sampler2D b, float s, float d, float len, float w, vec2 t, vec2 dx, vec2 dy, vec2 view, float near) {
	vec2 side = vec2(-t.y, t.x);
	vec2 uv = vec2(s / len, d / w + 0.5);
	vec2 gx = vec2(dot(dx, t) / len, dot(dx, side) / w), gy = vec2(dot(dy, t) / len, dot(dy, side) / w);
	if (near > 0.0) {                                        // prints and ruts have real depth close to the eye
		vec2 go = vec2(dot(view, t) / len, dot(view, side) / w) * 0.085 * near;
		float top = 0.70;              // 0.70 = 2 cm above the path, one unit = 20 cm
		const int N = STEPS;
		float dz = 0.42 / float(N);
		float hit = 0.0;
		for (int i = 0; i <= N; i++) {
			float ray = top - dz * float(i);
			vec2 q = uv + go * (dz * float(i)) / 0.42;
			float h = textureGrad(a, q, gx, gy).a;
			if (h >= ray) {
				if (i == 0) { hit = 0.0; break; }
				float lo = dz * (float(i) - 1.0), hi = dz * float(i);      // halve the last step: steep walls show no rings
				for (int j = 0; j < HALVINGS; j++) {
					float mid = (lo + hi) * 0.5;
					if (textureGrad(a, uv + go * mid / 0.42, gx, gy).a >= top - mid) { hi = mid; } else { lo = mid; }
				}
				hit = hi;
				break;
			}
			hit = dz * float(i);
		}
		uv += go * hit / 0.42;
	}
	vec4 ca = textureGrad(a, uv, gx, gy), cb = textureGrad(b, uv, gx, gy);
	vec2 n = (cb.xy * 2.0 - 1.0) * print_depth;
	vec2 plan = t * n.x + side * n.y;
	return Layer(ca.rgb, vec3(plan.x, 0.0, -plan.y), cb.z, cb.w, ca.a);
}

Layer blend(Layer x, Layer y, float k) {
	return Layer(mix(x.col, y.col, k), mix(x.slope, y.slope, k), mix(x.rough, y.rough, k), mix(x.ao, y.ao, k), mix(x.h, y.h, k));
}

void fragment() {
	vec2 p = vec2(wp.x, -wp.z);
#ifdef SPRING
	vec2 sp = p - spring_at;
	if (texture(clip_map, (sp + 18.0) / 36.0 * (256.0 / 257.0) + 0.5 / 257.0).r > 0.3) { discard; }
#endif
	vec2 dx = dFdx(p), dy = dFdy(p);
	vec2 uv = ((p - map_rect.xy) / map_rect.zw * (map_size - 1.0) + 0.5) / map_size;
	vec4 a = texture(path_a, uv), b = texture(path_b, uv), m = texture(mask, uv);
	vec3 n1 = texture(noise_t, p * 0.021).rgb, n2 = texture(noise_t, p * 0.17 + 0.3).rgb, n3 = texture(noise_t, p * 1.3).rgb;
	float dist = length(VERTEX);
	vec3 ray = normalize(wp - CAMERA_POSITION_WORLD);
	vec2 eye = vec2(ray.x, -ray.z) / max(-ray.y, 0.22);
#ifdef FLAT
	const float near = 0.0;
#else
	float near = smoothstep(DEPTH_ENDS, DEPTH_FULL, dist);
#endif
	vec4 far_ = texture(path_d, uv);

	// plain snow: two scales of soft lumps, fading to calm in the distance
	vec4 s1 = texture(snow_n, p * 0.33), s2 = texture(snow_n, vec2(p.y, -p.x) * 0.083 + 0.4);
	vec2 sl = (s1.xy - 0.5) * 0.55 + (s2.xy - 0.5) * 0.8;
	if (dist < 16.0) { sl += (texture(snow_n, p * 1.9).xy - 0.5) * 0.55 * smoothstep(16.0, 5.0, dist); }
	Layer g;
	g.col = mix(vec3(0.765, 0.805, 0.87), vec3(0.845, 0.865, 0.90), clamp(n1.r * 0.7 + n2.g * 0.6 - 0.15 + (s2.z - 0.5) * 0.5, 0.0, 1.0));
	g.slope = vec3(sl.x, 0.0, -sl.y);
	g.rough = 0.6;
	g.ao = 1.0;
	g.h = 0.5;

	float jag = (n2.b - 0.5) * 0.35 + (n3.r - 0.5) * 0.2;
	float ef = far_.x - 1.1 + jag, ec = far_.y - 1.9 + jag, et = far_.z - 2.0 + jag;
	float cf = smoothstep(0.1, -0.4, ef), cc = smoothstep(0.1, -0.4, ec), ct = smoothstep(0.12, -0.3, et);
	// paths thin out in patches where they come onto a part's ground
	float stay = far_.w > 0.004 ? smoothstep(0.62, 0.42, far_.w + (n2.r - 0.5) * 0.7 + (n3.b - 0.5) * 0.35) : 1.0;
	cf *= stay;
	cc *= stay;
	float bf = smoothstep(1.96, 1.7, far_.x), bc = smoothstep(2.76, 2.45, far_.y), bt = smoothstep(3.16, 2.8, far_.z);
	bf *= stay;
	bc *= stay;
	if (bf + bc + bt > 0.0) {
		vec4 c = texture(path_c, uv) * 2.0 - 1.0;
		Layer tr;
		bool mixed = (bf > 0.0 && m.r < 0.99) || (bc > 0.0 && m.g < 0.99);
		if (mixed) {
			tr = pick(tramp_a, tramp_b, p.x, p.y, 9.0, 9.0, vec2(1.0, 0.0), dx, dy, eye, near);
		}
		// a path's soft margin gives way where another path runs; its trodden middle does not
		if (bf > 0.0) {
			Layer l = pick(foot_a, foot_b, a.x, a.y, 32.0, 4.0, normalize(c.xy + 1e-5), dx, dy, eye, near);
			if (mixed) { l = blend(tr, l, m.r); }
			g = blend(g, l, mix(max(bf - cf, 0.0) * (1.0 - max(cc, ct)) * m.r + cf, cf, 0.0));
		}
		if (bc > 0.0) {
			Layer l = pick(cart_a, cart_b, a.z, a.w, 32.0, 5.6, normalize(c.zw + 1e-5), dx, dy, eye, near);
			if (mixed) { l = blend(tr, l, m.g); }
			g = blend(g, l, cc + max(bc - cc, 0.0) * (1.0 - max(cf, ct)) * m.g);
		}
		if (bt > 0.0) {
			vec2 td = normalize(b.zw + 1e-5);
			Layer l;
			if (m.b < 0.99) { l = pick(track_a, track_b, b.x, b.y, 32.0, 6.4, td, dx, dy, eye, near); }
			if (m.b > 0.01) {
				Layer sh = pick(shared_a, shared_b, b.x, b.y, 32.0, 6.4, td, dx, dy, eye, near);
				if (m.b < 0.99) { l = blend(l, sh, m.b); } else { l = sh; }
			}
			g = blend(g, l, ct + max(bt - ct, 0.0) * (1.0 - max(cf, cc)));
			// the painted start line, splashed, half under new snow
			vec2 q = p - start_line.xy;
			float along = dot(q, start_line.zw), across = dot(q, vec2(-start_line.w, start_line.z));
			if (abs(along) < 2.2) {
				Layer fresh = pick(tramp_a, tramp_b, p.x, p.y, 9.0, 9.0, vec2(1.0, 0.0), dx, dy, eye, near);
				g = blend(fresh, g, max(smoothstep(0.25, 0.5, abs(along)), 1.0 - ct));
				vec3 f1 = texture(noise_t, q * 0.9).rgb, f2 = texture(noise_t, q * 2.7 + 0.2).rgb;
				float line = 0.30 - abs(along) + (f1.r - 0.5) * 0.28 + (f2.g - 0.5) * 0.10;
				float drops = smoothstep(0.64, 0.68, f2.b * 0.9 + f1.g * 0.35 - abs(along) * 0.12 - 0.05);
				float paint = max(smoothstep(-0.015, 0.015, line), drops) * smoothstep(2.32, 2.2, abs(across) + (f1.b - 0.5) * 0.12);
				float cover = smoothstep(0.44, 0.56, n2.r * 0.45 + f1.b * 0.5 + f2.g * 0.12 + (g.h - 0.6) * 0.8 - 0.10);
				paint *= 1.0 - cover * 0.92;
				g.col = mix(g.col, vec3(0.012, 0.36, 0.055) * (0.7 + 0.6 * f2.r), paint);
				g.rough = mix(g.rough, 0.38, paint);
			}
		}
		float e = length((p - earth.xy) * vec2(1.0, 1.6)) / earth.z;
		if (e < 1.0) {                                       // toward the gazebo the path wears down to its dark earth
			float k = smoothstep(1.0, 0.15, e + (n2.g - 0.5) * 0.7 + (n3.g - 0.5) * 0.4 + (g.h - 0.6) * 1.2) * cf * earth.w * mix(0.30, 1.0, smoothstep(0.40, 0.58, n3.r * 0.45 + n2.b * 0.45 + (0.62 - g.h) * 1.5));
			g.col = mix(g.col, vec3(0.085, 0.062, 0.047) * (0.6 + 0.8 * n3.b), k);
			g.rough = mix(g.rough, 0.85, k);
		}
	}
#ifdef PLAY
	vec2 pd = p - play_at.xy;
	float ps = dot(pd, play_at.zw), pt = dot(pd, vec2(-play_at.w, play_at.z));
	if (max(abs(ps), abs(pt)) < play_size * 0.495) {
		Layer l = pick(play_a, play_b, ps + play_size * 0.5, pt, play_size, play_size, play_at.zw, dx, dy, eye, near);
		float k = l.rough;
		l.rough = 0.6;
		l.slope += g.slope * 0.5;                            // the soft lumps of the snow go on under the prints
		g = blend(g, l, k);
	}
	g.ao *= COLOR.r;
	g.col *= mix(vec3(0.62, 0.66, 0.76), vec3(1.0), COLOR.r);
#endif
	// under dense crowns less snow and light arrive, and needles and twigs litter it
	float litter = smoothstep(0.60, 0.74, n3.g * 0.75 + n2.r * 0.4 + m.a * 0.10 - 0.06) * smoothstep(0.25, 0.6, m.a) * smoothstep(60.0, 20.0, dist);
	g.col = mix(g.col, vec3(0.10, 0.085, 0.06), litter * 0.45);
	g.ao *= 1.0 - 0.50 * m.a;

#ifdef SPRING
	vec3 gravel = texture(gravel_tex, sp * 0.5).rgb;         // sharp close up; the snow ends between its stones
	float own = 1.0 - smoothstep(0.42, 0.54, texture(own_col, UV).r + (0.25 - gravel.g) * 0.35);
	float wet = 1.0 - smoothstep(0.05, 0.19, wp.y);
	g.col = mix(g.col, gravel * 0.8 * mix(1.0, 0.65, wet), own);
	g.slope *= 1.0 - own;
	g.rough = mix(g.rough, mix(0.75, 0.12, wet), own);
#elif defined(PART)
	vec3 oc = texture(own_col, UV).rgb;
	vec2 on = texture(own_nrm, UV).xy * 2.0 - 1.0;
	float own = smoothstep(0.10, 0.42, 0.74 - dot(oc, vec3(0.3, 0.6, 0.1)));      // darker than snow: something lies there
	if (own_disc.z > 0.0) {
		float rim = length(p - own_disc.xy) - own_disc.z + (n2.g - 0.5) * 0.9 + (n3.r - 0.5) * 0.3;
		own = max(own * smoothstep(1.6, 0.6, rim), smoothstep(0.25, -0.25, rim)) * (1.0 - 0.75 * max(cc, cf) * smoothstep(0.75, 0.55, g.h));
	}
	// the gazebo's bare earth breaks up into the trodden path
	own *= mix(1.0, smoothstep(0.74, 0.54, g.h + (n3.g - 0.5) * 0.3), smoothstep(7.0, 1.5, length(p - earth.xy)) * cf);
	float prints = smoothstep(0.12, 0.40, length(on));
	g.col = mix(g.col, oc, own) * COLOR.rgb;
	g.slope = mix(g.slope, vec3(0.0), max(own, prints * 0.6)) + (wt * on.x + wb * on.y) * max(own, prints);
	g.rough = mix(g.rough, 0.8, own);
#endif
	float white = smoothstep(0.25, 0.6, g.col.r);
	ALBEDO = g.col * snow_tint * (1.0 - 0.10 * m.a);
	ROUGHNESS = g.rough;
	SPECULAR = 0.3;
	AO = g.ao;
	AO_LIGHT_AFFECT = 0.25;
	BACKLIGHT = vec3(0.11, 0.13, 0.17) * white;
	NORMAL = normalize(mat3(VIEW_MATRIX) * normalize(normalize(wn) + g.slope * mix(1.0, 0.55, smoothstep(15.0, 70.0, dist))));
	// single crystals glint near by
	if (dist < 14.0) {
		float seed = texture(snow_n, p * 1.9).a;
		float glint = step(0.994, fract(seed * 7.0 + dot(VIEW, vec3(3.1, 5.7, 2.3)) * 1.5)) * white * smoothstep(14.0, 3.0, dist);
		EMISSION = vec3(0.55, 0.6, 0.7) * glint * 0.7 * g.ao;
	}
}
