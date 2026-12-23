// Panes. Clear: hardly there, with the sky on it from outside and the room from inside. Milky: glows with the light of the other side.
shader_type spatial;
render_mode blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 tint : source_color = vec3(0.93, 0.96, 0.955);
uniform float body = 0.05;              // how much of the view the pane itself hides
uniform float milky = 0.0;
uniform vec3 beyond = vec3(0.0);        // light of the sky, for the milky pane seen from the room
uniform vec3 room = vec3(0.3);          // light of the room behind it, seen from the street
uniform bool indoors = false;           // where the camera is
uniform bool window = false;            // a pane in the outer wall; all others belong to a room

void fragment() {
	float f = 0.04 + 0.96 * pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 5.0);
	ALBEDO = vec3(0.0);
	SPECULAR = 0.5;
	ROUGHNESS = mix(0.03, 0.5, milky);
	METALLIC = 0.0;
	IRRADIANCE = vec4(1.0);              // keeps the engine from taking the glass for a dark corner
	if (window && indoors) {
		RADIANCE = vec4(room * 0.35, 1.0);
	}
	float hide = mix(body, 0.97, milky);
	ALPHA = clamp(hide + f * 0.6, 0.0, 1.0);
	PREMUL_ALPHA_FACTOR = 1.0;
	EMISSION = milky * (window ? (indoors ? beyond * 0.62 + room * 0.10 : room * 0.45 + beyond * 0.35) : room);      // between two rooms: the light of either
}
