// Mirror glass. Shows its own true picture (a camera behind it, see house.gd) to the player's camera. Seen in another mirror it shows the room's probe,
// as most games do: one true reflection, a plain stand-in behind it. A true second one would need a camera per pair of mirrors.
shader_type spatial;

uniform sampler2D picture : filter_linear, repeat_disable, hint_default_black;
uniform bool live = false;
uniform vec3 eye;                       // the camera the picture was made for
uniform vec3 centre;
uniform vec3 right;
uniform vec3 up;
uniform vec2 size;
uniform float floor_y = 0.0;              // of its room, in the world
uniform float ceiling_y = 3.0;
uniform vec3 light = vec3(1.0);          // how much of the room's light is left

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 tint = vec3(0.84, 0.87, 0.87);
	ROUGHNESS = 0.02;
	if (live && distance(CAMERA_POSITION_WORLD, eye) < 0.02) {
		vec3 d = at - centre;
		EMISSION = textureLod(picture, vec2(0.5 + dot(d, right) / size.x, 0.5 - dot(d, up) / size.y), 0.0).rgb * tint;
		ALBEDO = vec3(0.0);
		SPECULAR = 0.0;
	} else if ((CAMERA_VISIBLE_LAYERS & (1u << 20u)) != 0u) {
		// a probe looks at it: two facing mirrors show an endless corridor, so floor and ceiling run on and fade into the light of the walls
		vec3 r = reflect(normalize(at - CAMERA_POSITION_WORLD), normalize(cross(up, right)));
		float far = (r.y < 0.0 ? at.y - floor_y : ceiling_y - at.y) / max(abs(r.y), 0.001);
		EMISSION = mix(vec3(0.33, 0.235, 0.15), r.y < 0.0 ? vec3(0.30, 0.18, 0.09) : vec3(0.24, 0.165, 0.10), exp(-far / 5.0)) * light;
		ALBEDO = vec3(0.0);
		SPECULAR = 0.0;
	} else {
		ALBEDO = tint;
		METALLIC = 1.0;
	}
}
