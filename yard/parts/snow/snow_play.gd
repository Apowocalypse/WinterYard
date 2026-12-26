class_name SnowPlay
extends Node3D
## The snowman, the two snow forts and the trampled snow round them, beside the Silver path. Added by yard.gd, after the ground has its material:
## the patch of ground wears the yard's own snow with one more layer of prints (ground_play.gdshader), the bodies wear the same snow (snow_form.gdshader).
const REACH := 75.0                              # further away the walls and the snowman are not drawn
const NEAR := {"snow_play_splats": 45.0, "snow_play_bits": 55.0, "snow_play_sticks": 55.0, "snow_play_balls": 55.0}


func _ready() -> void:
	name = "snow_play"
	var dir := (get_script() as Script).resource_path.get_base_dir()
	var yard_dir := dir.get_base_dir().get_base_dir()
	var tex := func(file: String) -> Texture2D: return load(dir.path_join(file))
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("shapes.json")))
	var model: Node3D = (load(dir.path_join("snow_play.glb")) as PackedScene).instantiate()
	add_child(model)

	var terrain := get_parent().get_node("terrain").find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var ground := terrain.material_override.duplicate() as ShaderMaterial      # with all maps of the paths
	ground.shader = load(yard_dir.path_join("shaders/ground_play.gdshader"))
	ground.set_shader_parameter("play_a", tex.call("play_a.png"))
	ground.set_shader_parameter("play_b", tex.call("play_b.png"))
	ground.set_shader_parameter("play_at", Vector4(info.centre[0], info.centre[1], info.along[0], info.along[1]))
	ground.set_shader_parameter("play_size", info.size)
	var snow := ShaderMaterial.new()
	snow.shader = load(yard_dir.path_join("shaders/snow_form.gdshader"))
	for map in ["snow_n", "noise_t"]:
		snow.set_shader_parameter(map, ground.get_shader_parameter(map))
	var tack := StandardMaterial3D.new()
	tack.albedo_texture = tex.call("tack_col.png")
	tack.normal_enabled = true
	tack.normal_texture = tex.call("tack_nrm.png")
	tack.roughness_texture = tex.call("tack_orm.png")
	tack.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	tack.metallic = 1.0
	tack.metallic_texture = tack.roughness_texture
	tack.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	var bits := StandardMaterial3D.new()
	bits.vertex_color_use_as_albedo = true
	bits.roughness = 0.55
	var sticks := bits.duplicate() as StandardMaterial3D
	sticks.roughness = 0.9
	sticks.albedo_texture = load(yard_dir.path_join("parts/spring/textures/bark_col.jpg"))
	sticks.normal_enabled = true
	sticks.normal_texture = load(yard_dir.path_join("parts/spring/textures/bark_nrm.png"))
	var wear := {"snow_play_bridle": tack, "snow_play_bits": bits, "snow_play_sticks": sticks}
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mi.name.begins_with("snow_play_ground"):
			mi.material_override = ground
			mi.layers = terrain.layers
			continue
		mi.material_override = wear.get(String(mi.name), snow)
		mi.visibility_range_end = NEAR.get(String(mi.name), REACH)

	var body := StaticBody3D.new()
	add_child(body)
	for b: Array in info.boxes:                  # middle (plan), size, turn
		var box := BoxShape3D.new()
		box.size = Vector3(b[3], b[5], b[4])
		_shape(body, box, Vector3(b[0], b[2], -b[1]), b[6] + PI / 2)
	for c: Array in info.cylinders:
		var round_ := CylinderShape3D.new()
		round_.radius = c[3]
		round_.height = c[4]
		_shape(body, round_, Vector3(c[0], c[2], -c[1]), 0.0)


func _shape(body: Node3D, shape: Shape3D, at: Vector3, turn: float) -> void:
	var c := CollisionShape3D.new()
	c.shape = shape
	body.add_child(c)
	c.position = at
	c.rotation.y = turn
