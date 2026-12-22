extends Node3D
## Sky, fog and sun of the whole yard, by day and at dusk. Delete this node if your game brings its own.

## seen from high up the haze would swallow the yard: it thins out with the camera's height
func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		var up := clampf((cam.global_position.y - 8.0) / 50.0, 0.0, 1.0)
		var env: Environment = $environment.environment
		env.fog_density = lerpf(0.88, 1.0, up)
		env.fog_depth_begin = lerpf(18.0, 70.0, up)
		env.fog_depth_end = lerpf(210.0, 620.0, up)


## clear air: no fog, and the horizon takes the sky's own colour
func set_fog(on: bool) -> void:
	var env: Environment = $environment.environment
	env.fog_enabled = on
	(env.sky.sky_material as ShaderMaterial).set_shader_parameter("haze_share", 1.0 if on else 0.0)


func set_dusk(on: bool) -> void:
	var env: Environment = $environment.environment
	var sky := env.sky.sky_material as ShaderMaterial
	sky.set_shader_parameter("tint", Vector3(0.085, 0.120, 0.225) if on else Vector3.ONE)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if on else Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.34, 0.46, 0.80)
	env.ambient_light_energy = 0.30 if on else 1.0
	env.fog_light_color = Color(0.050, 0.070, 0.125) if on else Color(0.67, 0.69, 0.74)
	sky.set_shader_parameter("haze", env.fog_light_color)
	env.glow_intensity = 0.5 if on else 0.2
	env.glow_hdr_threshold = 1.0 if on else 1.4
	$sun.light_energy = 0.06 if on else 0.45
	$sun.light_color = Color(0.55, 0.68, 1.0) if on else Color(1.0, 0.95, 0.92)
