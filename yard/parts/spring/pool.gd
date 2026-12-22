@tool
extends Node3D
## Winter onsen pool. Instance pool.tscn anywhere; it brings no sky, sun or camera.
## Snow, steam, pool, splash, lanterns and lamp flicker repeat every 4 s; the brook never repeats.
## set_lights(false) puts out every lamp, screen and lantern. Collision comes with the model.
## Move, rotate or place it freely (no scaling).

const LOOP := 4.0
const SPLASH := Vector3(-2.52, 0.0, 0.55)  # where the spout lands
## Layer 2 holds water and effects, so a game's own reflection probes can leave them out.
const FX_LAYER := 2

@export var steam := true
@export var lights := true: set = set_lights

var _dir := ""
var _materials := {}
var _glow := {}                 # materials that shine: name -> [material, colour lit, colour unlit]
var _lamp_energy: Array[float] = []
var _time := 0.0


func _ready() -> void:
	_dir = (get_script() as Script).resource_path.get_base_dir()
	_materials.clear()
	_glow.clear()
	_lamp_energy.clear()
	for lamp: OmniLight3D in $lamps.get_children():
		_lamp_energy.append(lamp.light_energy)
	_dress($model)
	if steam:
		_build_steam()
	_build_drops()
	set_lights(lights)
	set_notify_transform(true)
	_place()
	if not Engine.is_editor_hint():
		var player := $model.get_node_or_null("AnimationPlayer") as AnimationPlayer
		if player and player.get_animation_list().size():
			var clip := player.get_animation_list()[0]
			player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			player.play(clip)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_time = fposmod(_time + delta, LOOP)
	var u := _time / LOOP
	for i in _lamp_energy.size():
		($lamps.get_child(i) as OmniLight3D).light_energy = _lamp_energy[i] * (1.0
				+ 0.07 * sin(TAU * 5.0 * u + i * 2.1) + 0.05 * sin(TAU * 11.0 * u + i * 4.3))


## The one switch for all light of the spring: lamps and everything that glows. Unlit paper stays pale, not black.
func set_lights(on: bool) -> void:
	lights = on
	if not is_node_ready() and _dir == "":
		return
	$lamps.visible = on
	for entry: Array in _glow.values():
		var material := entry[0] as StandardMaterial3D
		material.albedo_color = entry[1] if on else entry[2]
		material.emission = entry[3] if on else Color(0.62, 0.60, 0.55)
		material.emission_energy_multiplier = entry[4] if on else 0.10


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_place()


## The shaders work in pool space, so they need to know where the pool is.
func _place() -> void:
	for material: ShaderMaterial in _materials.values():
		if material:
			material.set_shader_parameter("pool_inv", global_transform.affine_inverse())
			material.set_shader_parameter("pool_xf", global_transform)


func _tex(file: String) -> Texture2D:
	return load(_dir.path_join("textures").path_join(file)) as Texture2D


func _shader(file: String, params: Dictionary, priority := 0) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load(_dir.path_join("shaders").path_join(file + ".gdshader")) as Shader
	material.render_priority = priority
	for key: String in params:
		material.set_shader_parameter(key, params[key])
	return material


func _rock(detail: String, params: Dictionary, atlas := false) -> ShaderMaterial:
	var mean: float = {"rock_dark": 0.022, "rock_tan": 0.085, "rock_grey": 0.11, "poolbed": 0.09}[detail]
	params.merge({"detail": _tex(detail + "_col.jpg"), "noise_tex": _tex("noise_rgb.png"), "detail_mean": mean})
	if atlas:
		params.merge({"use_atlas": true, "atlas_col": _tex("rock_atlas_col.jpg"), "atlas_nrm": _tex("rock_atlas_nrm.png")})
	return _shader("rock", params)


## Stone that people have set or dressed: no atlas tile, but relief close up.
func _stone(detail: String, params: Dictionary) -> ShaderMaterial:
	params.merge({"detail_nrm": _tex(detail + "_nrm.png")})
	return _rock(detail, params)


func _wood(wood: String, tint: Vector3, roughness: float, frost: float, weathering := 0.12) -> ShaderMaterial:
	return _shader("wood", {"weathering": weathering, "albedo_tex": _tex(wood + "_col.jpg"), "normal_tex": _tex(wood + "_nrm.png"),
			"noise_tex": _tex("noise_rgb.png"), "tint": tint, "roughness": roughness, "frost": frost})


## Returns null for materials that stay as imported.
func _make(material_name: String) -> Material:
	match material_name:
		"rock_dark": return _rock("rock_dark", {"roughness": 0.55, "wet_z": 0.16}, true)
		"rock_wet": return _rock("rock_dark", {"roughness": 0.3, "wet_z": 0.3}, true)
		"rock_tan": return _rock("rock_tan", {"roughness": 0.55, "wet_z": 0.16}, true)
		"cut_stone": return _stone("rock_grey", {"tint": Vector3(1.02, 0.95, 0.84), "roughness": 0.65, "wet_z": 0.06, "frost": 0.35, "bump": 0.9, "detail_scale": 0.8, "mottle": 0.35})
		"found_stone": return _stone("rock_grey", {"tint": Vector3(0.62, 0.61, 0.60), "roughness": 0.65, "wet_z": 0.09, "frost": 0.35, "bump": 0.9, "detail_scale": 0.7, "mottle": 0.7})
		"rock_dark_s": return _stone("rock_dark", {"tint": Vector3(0.9, 0.9, 0.95), "roughness": 0.55, "bump": 0.7})
		"rock_grey_s": return _stone("rock_grey", {"tint": Vector3(0.6, 0.58, 0.55), "roughness": 0.8, "frost": 0.9, "bump": 0.7})
		"pool_pale_stone_s": return _rock("rock_grey", {"tint": Vector3(0.7, 1.7, 1.65), "frost": 0.0, "wet_z": -9.0, "detail_scale": 1.1})
		"lantern_stone_mossy": return _rock("rock_grey", {"tint": Vector3(1.75, 1.8, 1.85), "roughness": 0.85, "frost": 0.75, "wet_z": -9.0, "detail_scale": 1.4, "mottle": 0.0, "bump": 0.5, "detail_nrm": _tex("rock_grey_nrm.png")})
		"pool_bed": return _rock("poolbed", {"frost": 0.0, "wet_z": -9.0, "detail_scale": 0.45, "roughness": 0.6})
		"wood_dark": return _wood("wood_dark", Vector3.ONE, 0.6, 0.55)
		"wood_warm": return _wood("wood_warm", Vector3(0.6, 0.62, 0.64), 0.55, 0.7)
		"wood_light": return _wood("wood_light", Vector3(0.55, 0.57, 0.57), 0.6, 0.0)
		"wood_planks": return _wood("planks", Vector3.ONE, 0.55, 0.45)
		"wood_floor_indoor": return _wood("planks", Vector3.ONE, 0.45, 0.0)
		"bark": return _wood("bark", Vector3.ONE, 0.85, 0.8, 0.6)
		"bamboo_weathered": return _wood("wood_light", Vector3(0.36, 0.46, 0.2), 0.4, 0.8, 0.3)
		"bamboo_stick": return _wood("wood_light", Vector3(1.0, 0.98, 0.80), 0.45, 0.25, 0.0)
		"end_grain": return _wood("endgrain", Vector3(0.80, 0.78, 0.74), 0.75, 0.15, 0.0)
		"wicker": return _wood("wicker", Vector3.ONE, 0.7, 0.0, 0.0)
		"towel_white": return _wood("terry", Vector3(0.80, 0.79, 0.76), 0.95, 0.0, 0.0)
		"towel_cloth": return _wood("terry", Vector3(0.36, 0.035, 0.045), 0.95, 0.0, 0.0)
		"cushion_indigo": return _wood("terry", Vector3(0.045, 0.075, 0.17), 0.95, 0.0, 0.0)
		"robe_cotton": return _wood("terry", Vector3(0.20, 0.27, 0.42), 0.95, 0.0, 0.0)
		"cord_hemp": return _wood("terry", Vector3(0.42, 0.33, 0.20), 0.9, 0.0, 0.0)
		"snow": return _shader("snow", {"normal_tex": _tex("snow_nrm.png"), "noise_tex": _tex("noise_rgb.png")})
		"twig_card": return _shader("card", {"albedo_tex": _tex("card_twig.png")})
		"water_hot_spring": return _shader("water_pool", {"normal_tex": _tex("water_nrm.png"), "splash": Vector2(SPLASH.x, SPLASH.z)}, -2)
		"water_cold_stream": return _shader("water_stream", {"normal_tex": _tex("water_nrm.png"), "brook_map": _tex("brook_map.png")}, -2)
		"spout_water": return _shader("spout", {"noise_tex": _tex("noise_rgb.png")}, -1)
	return null


func _dress(node: Node) -> void:
	var instance := node as MeshInstance3D
	if instance:
		# too small for their shadows to be seen
		if instance.name.begins_with("pebbles") or instance.name.begins_with("icicle"):
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in instance.mesh.get_surface_count():
			var source := instance.mesh.surface_get_material(i)
			if source == null:
				continue
			var key := source.resource_name
			if key == "ice":
				var ice := (source as StandardMaterial3D).duplicate() as StandardMaterial3D
				ice.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				ice.albedo_color = Color(0.82, 0.9, 0.97, 0.6)
				instance.set_surface_override_material(i, ice)
				continue
			if key in ["shoji_paper", "lantern_glow"]:
				if not _glow.has(key):
					var shine := (source as StandardMaterial3D).duplicate() as StandardMaterial3D
					_glow[key] = [shine, shine.albedo_color, Color(0.80, 0.76, 0.68), shine.emission, shine.emission_energy_multiplier]
				instance.set_surface_override_material(i, _glow[key][0])
				continue
			if not _materials.has(key):
				if key.begins_with("pebble_"):
					_materials[key] = _shader("pebble", {"noise_t": _tex("noise_rgb.png"), "stone": _tex("rock_grey_col.jpg"), "colour": (source as BaseMaterial3D).albedo_color})
				else:
					_materials[key] = _make(key)
			if _materials[key]:
				instance.set_surface_override_material(i, _materials[key])
			if key.begins_with("water_") or key == "spout_water":
				instance.layers = FX_LAYER
				instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_dress(child)


func _multimesh(node_name: String, count: int, material: ShaderMaterial, bounds: AABB, colours := false) -> MultiMesh:
	var old := get_node_or_null(node_name)
	if old:
		old.free()
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.use_colors = colours
	var quad := QuadMesh.new()
	quad.material = material
	multimesh.mesh = quad
	multimesh.instance_count = count
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multimesh
	instance.custom_aabb = bounds  # the shaders move the quads
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.layers = FX_LAYER
	add_child(instance)  # no owner: never saved into the scene
	_materials["fx_" + node_name] = material
	return multimesh


func _build_steam() -> void:
	const PUFFS := 150
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var material := _shader("steam", {"noise_tex": _tex("noise_rgb.png")})
	var multimesh := _multimesh("steam_puffs", PUFFS, material, AABB(Vector3(-5, -1, -7), Vector3(10, 5, 13)))
	for i in PUFFS:
		var radius := sqrt(random.randf()) * 0.9
		var angle := random.randf() * TAU
		var at := Vector3(cos(angle) * radius * 3.35, random.randf_range(0.08, 0.3), sin(angle) * radius * 5.15 - 0.1)
		multimesh.set_instance_transform(i, Transform3D(Basis(), at))
		multimesh.set_instance_custom_data(i, Color(fposmod(i * 0.618034, 1.0), random.randf(), random.randf(), random.randf()))


func _build_drops() -> void:
	const DROPS := 45
	var random := RandomNumberGenerator.new()
	random.seed = 12
	var multimesh := _multimesh("splash_drops", DROPS, _shader("drops", {}, -1),
			AABB(SPLASH - Vector3(0.5, 0.2, 0.5), Vector3(1.0, 0.6, 1.0)), true)
	for i in DROPS:
		multimesh.set_instance_transform(i, Transform3D(Basis(), SPLASH))
		multimesh.set_instance_custom_data(i, Color(random.randf(), random.randi_range(6, 9), random.randf() * TAU, random.randf_range(0.05, 0.24)))
		multimesh.set_instance_color(i, Color(random.randf_range(0.05, 0.17), random.randf_range(0.006, 0.016), 0.0))
