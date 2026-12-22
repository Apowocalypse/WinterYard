class_name Yard
extends Node3D
## The yard. The parts are plain instances of their .glb files; everything the yard changes in
## them is done here, by node or material name, so a part can be replaced without redoing anything.
## Plan coordinates (x east, y north, z up) become Godot's (x, z, -y).

## Lights at the parts' light_* empties: colour, energy by day, at dusk, range by day, at dusk, falloff, shadow at dusk
const LAMPS := {
	"pen/light_lamp": [Color(1.0, 0.64, 0.33), 0.7, 3.6, 5.0, 11.0, 1.3, false],
	"pen/light_heater": [Color(1.0, 0.44, 0.13), 0.45, 1.2, 3.5, 4.5, 2.0, false],
	"court/light_lamp": [Color(1.0, 0.62, 0.30), 1.0, 4.2, 6.0, 12.0, 1.3, false],
	"lamp/light_lamp": [Color(1.0, 0.64, 0.33), 0.8, 4.2, 5.5, 13.0, 1.3, false],
	"gazebo/light_heater": [Color(1.0, 0.50, 0.17), 0.35, 0.8, 3.0, 3.5, 2.0, false],
	"gazebo/light_tower": [Color(1.0, 0.50, 0.17), 0.3, 0.8, 2.5, 3.0, 2.0, false],
	"gazebo/light_pendant": [Color(1.0, 0.68, 0.38), 1.3, 3.2, 6.0, 9.0, 1.2, true],
	"gazebo/light_tree": [Color(1.0, 0.72, 0.45), 0.35, 0.8, 2.5, 3.5, 1.5, false],
	"gazebo/light_string": [Color(1.0, 0.68, 0.38), 0.22, 0.9, 2.2, 5.0, 1.5, false],
	"gazebo/light_cage": [Color(1.0, 0.94, 0.84), 2.0, 4.0, 5.0, 5.0, 1.0, false],
}
## Small things that need not be drawn from far away: name pattern, metres
const SMALL := {
	"pen/pen_lead_*": 60.0, "pen/pen_whip*": 35.0, "pen/pen_leash*": 35.0, "pen/pen_fence_screws": 30.0,
	"pen/pen_gate_*_fixings": 30.0, "pen/pen_umbrella_throw": 40.0, "pen/pen_mast_snow": 40.0, "pen/pen_umbrella_*": 110.0, "pen/pen_table_*": 40.0, "pen/pen_ring_switch": 70.0, "pen/pen_ring_dial": 40.0,
	"gazebo/gazebo_bunting": 70.0, "gazebo/gazebo_icicles*": 60.0, "gazebo/gazebo_cage_chains*": 40.0,
	"gazebo/gazebo_cage_hardware*": 40.0, "gazebo/gazebo_cage_padding*": 80.0, "gazebo/gazebo_cage_floor*": 50.0,
	"gazebo/gazebo_table*": 60.0, "gazebo/gazebo_cushions*": 60.0, "gazebo/gazebo_conduit*": 50.0,
	"gazebo/gazebo_hitch_snow*": 70.0, "gazebo/gazebo_tower_heater*": 60.0, "gazebo/gazebo_winter_tree": 80.0,
	"court/court_speaker*": 110.0, "court/court_bench*": 110.0, "court/court_tierail*": 110.0,
}
## Roofs that keep the snow off: centre (plan), half sizes, height, turn in degrees
const ROOFS := [
	[Vector2(-27, 137), Vector2(3.35, 3.35), 5.2, 0.0], [Vector2(11.5, 47), Vector2(1.5, 1.5), 2.5, 0.0],
	[Vector2(43.15, 163.25), Vector2(3.6, 2.45), 5.6, 27.0], [Vector2(37.65, 165.7), Vector2(1.9, 1.5), 4.6, 27.0],
	[Vector2(12, 10), Vector2(12, 10), 10.8, 0.0], [Vector2(29, 215.6), Vector2(6.3, 16), 5.0, 0.0],
]
## Strings of lights between the trees and the gazebo (890): from, to (plan, z above 0); each is a copy of the
## gazebo's own festoon piece, stretched to fit. Ends inside a trunk are found by gen_world.py (places.json).
@export var dusk := false: set = set_dusk
@export var snowfall := true

var forest: Forest
var _lights: Array[Dictionary] = []
var _dir := ""
var _places: Dictionary
var _snow_mats: Array[ShaderMaterial] = []


func _ready() -> void:
	_dir = (get_script() as Script).resource_path.get_base_dir().get_base_dir()
	_places = _json("terrain/places.json")
	_ground()
	_plant()
	_props()
	_lamp_posts()
	_strings()
	_spring()
	_tidy()
	for part in ["pen", "court", "gazebo"]:
		_light(get_node(part), part)
	if snowfall:
		_flakes("snow_near", 5200, Vector3(24, 12, 24), Vector2(0.0040, 0.0085), 1)
		_flakes("snow_far", 7000, Vector3(70, 26, 70), Vector2(0.010, 0.020), 2)
	set_dusk(dusk)


func at(x: float, y: float, z := 0.0) -> Vector3:
	return Vector3(x, z, -y)


func _json(file: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(_dir.path_join(file)))


func _tex(file: String) -> Texture2D:
	return load(_dir.path_join(file)) as Texture2D


func _shader(file: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(_dir.path_join("shaders").path_join(file + ".gdshader"))
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		forest.update(cam)


# ---------------------------------------------------------------- ground

func _ground() -> void:
	var p := {"map_rect": Vector4(-160, 8, 344, 250), "map_size": Vector2(1377, 1001)}
	for n in ["path_a", "path_b", "path_c", "path_d", "mask"]:
		p[n] = _tex("terrain/%s.res" % n)
	for n in ["foot", "cart", "track", "shared", "tramp"]:
		p[n + "_a"] = _tex("textures/%s_a.png" % n)
		p[n + "_b"] = _tex("textures/%s_b.png" % n)
	p["snow_n"] = _tex("textures/snow_n.png")
	p["noise_t"] = _tex("textures/noise.png")
	var m := _shader("ground", p)
	for mi: MeshInstance3D in $terrain.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = m
		mi.layers = 4                            # so that the decals below leave the terrain alone
	# the paths run on a little way over the ground of the gazebo and the court
	for d: Array in [["mouth_mud", Vector2(-20.9, 131.42), 178.0, Vector2(3.4, 3.4)], ["mouth_snow", Vector2(-80.12, 148.95), 212.0, Vector2(2.7, 3.4)], ["mouth_snow", Vector2(35.3, 153.25), 0.0, Vector2(3.6, 3.4)]]:
		var decal := Decal.new()
		decal.name = d[0]
		decal.texture_albedo = _tex("textures/%s_a.png" % d[0])
		decal.texture_normal = _tex("textures/mouth_n.png")
		decal.size = Vector3(d[3].x, 0.8, d[3].y)
		decal.cull_mask = 1
		decal.upper_fade = 0.01
		decal.normal_fade = 0.6                  # not down the legs of the bench beside it
		decal.lower_fade = 0.01
		decal.distance_fade_enabled = true
		decal.distance_fade_begin = 60.0
		add_child(decal)
		decal.position = at(d[1].x, d[1].y, -2.0 if d[1].x < -60.0 else 0.1)
		decal.rotation.y = deg_to_rad(d[2])


# ---------------------------------------------------------------- forest

func _plant() -> void:
	forest = Forest.new()
	forest.name = "forest"
	add_child(forest)
	var glb: Node = (load(_dir.path_join("parts/trees/trees.glb")) as PackedScene).instantiate()
	forest.setup(glb, _json("parts/trees/trees.json"))
	glb.free()
	for q: Array in _json("terrain/plants.json"):   # name, x, y, z, yaw, scale, slope x, slope y
		var up := Vector3.UP
		if q[0].begins_with("under_"):
			up = Vector3(-q[6], 1.0, q[7]).normalized()
		forest.add(q[0], at(q[1], q[2], q[3]), q[4], q[5], up)
	forest.commit()


# ---------------------------------------------------------------- fence, rock in the fork, culvert

func _prop(glb: Node, prop: String) -> Mesh:
	return (glb.find_child(prop, true, false) as MeshInstance3D).mesh


func _solid(shape: Shape3D, xf: Transform3D, parent: Node3D = self) -> void:
	var body := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = shape
	body.add_child(c)
	parent.add_child(body)
	body.transform = xf


func _props() -> void:
	var glb: Node = (load(_dir.path_join("parts/props/props.glb")) as PackedScene).instantiate()
	var bins := {}
	for f: Array in _places.fence:
		var key := "%s %d %d" % [f[0], int(floor((f[1] + 148.0) / 40.0)), int(floor((f[2] - 20.0) / 40.0))]
		var b := Basis(Vector3.UP, deg_to_rad(f[4])) * Basis.from_scale(Vector3(f[5], 1, 1))
		bins.get_or_add(key, []).append(Transform3D(b, at(f[1], f[2], f[3])))
	var holder := Node3D.new()
	holder.name = "fence"
	add_child(holder)
	for key: String in bins:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _prop(glb, "fence_" + key.get_slice(" ", 0))
		mm.instance_count = bins[key].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, bins[key][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		holder.add_child(mi)
	for s: Array in [[Vector2(12, 246), Vector2(320, 0.24)], [Vector2(172, 133), Vector2(0.24, 226)], [Vector2(-148, 133), Vector2(0.24, 226)],
			[Vector2(-74, 20.16), Vector2(148, 0.24)], [Vector2(98, 20.16), Vector2(148, 0.24)]]:
		var box := BoxShape3D.new()
		box.size = Vector3(s[1].x, 4.0, s[1].y)
		_solid(box, Transform3D(Basis(), at(s[0].x, s[0].y, 1.0)), holder)
	var stone := _shader("rock", {"stone": _tex("parts/spring/textures/rock_grey_col.jpg"), "noise_t": _tex("textures/noise.png"), "snow_n": _tex("textures/snow_n.png")})
	var r: Array = _places.rock
	var bare := stone.duplicate() as ShaderMaterial
	bare.set_shader_parameter("cover", 0.72)
	_rock(glb, "fork_rock", at(r[0], r[1], r[2] - 0.35), 0.05, 1.0, bare)
	# the brook comes out from under snowed rocks and goes into a stone culvert
	for b: Array in [["bank_rock_01", 5.4, 9.2, 0.15, 0.4, 1.5], ["bank_rock_02", 6.9, 9.0, 0.10, 2.0, 1.4], ["bank_rock_01", 8.2, 8.3, 0.05, 3.3, 1.2], ["bank_rock_03", 6.2, 8.3, -0.15, 1.0, 1.2],
			["bank_rock_02", 6.1, 10.2, 0.45, 4.0, 1.6], ["bank_rock_03", 7.5, 7.7, -0.2, 5.0, 1.0], ["bank_rock_01", 2.6, -11.6, -0.05, 1.2, 0.9], ["bank_rock_02", 9.3, -11.4, 0.0, 0.3, 0.9]]:
		_rock(glb, b[0], $spring.position + at(b[1], b[2], b[3]), b[4], b[5], stone)
	var culvert := MeshInstance3D.new()
	culvert.name = "brook_culvert"
	culvert.mesh = _prop(glb, "brook_culvert")
	add_child(culvert)
	culvert.position = $spring.position + at(5.9, -11.55, 0.0)
	_solid(culvert.mesh.create_trimesh_shape(), culvert.transform)
	glb.free()


func _rock(glb: Node, prop: String, where: Vector3, yaw: float, size: float, m: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = prop
	mi.mesh = _prop(glb, prop)
	mi.material_override = m
	mi.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), where)
	add_child(mi, true)
	_solid(mi.mesh.create_trimesh_shape(), mi.transform)


func _lamp_posts() -> void:
	var lamp := load(_dir.path_join("parts/lamp/lamp_post.glb")) as PackedScene
	var post := BoxShape3D.new()
	post.size = Vector3(0.30, 2.9, 0.30)
	for i in _places.lamps.size():
		var l: Array = _places.lamps[i]
		var node: Node3D = lamp.instantiate()
		node.name = "lamp_%02d" % (i + 1)
		add_child(node)
		node.position = at(l[0], l[1], l[2] - 0.05)
		node.rotation.y = i * 0.7
		_solid(post, Transform3D(Basis(), Vector3(0, 1.45, 0)), node)
		_light(node, "lamp")
	# a little snow drifted against every lamp's stone foot, the parts' own lamps too
	var glb: Node = (load(_dir.path_join("parts/props/props.glb")) as PackedScene).instantiate()
	var feet: Array[Vector3] = []
	for n: Node3D in find_children("light_lamp*", "Node3D", true, false):
		if not n is Light3D and not $spring.is_ancestor_of(n):
			feet.append(n.global_position - Vector3(0, 2.47, 0))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _prop(glb, "foot_drift")
	mm.instance_count = feet.size()
	for i in feet.size():
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, i * 2.1), feet[i]))
	var drifts := MultiMeshInstance3D.new()
	drifts.name = "foot_drifts"
	drifts.multimesh = mm
	drifts.material_override = _shader("rock", {"noise_t": _tex("textures/noise.png"), "snow_n": _tex("textures/snow_n.png"), "cover": -1.0})
	drifts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drifts)
	glb.free()


## copies of the gazebo's spare festoon between trunks near it; the original stays hidden under the ground
func _strings() -> void:
	var span := $gazebo.find_child("gazebo_string_light_span*", true, false) as MeshInstance3D
	if span == null:
		return
	span.visible = false
	var box := span.mesh.get_aabb()
	for s: Array in _places.get("strings", []):
		var a := at(s[0], s[1], s[2])
		var b := at(s[3], s[4], s[5])
		var mi := MeshInstance3D.new()
		mi.mesh = span.mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 90.0
		add_child(mi)
		var x := (b - a) / box.size.x
		var side := Vector3(b.z - a.z, 0, a.x - b.x).normalized()
		mi.basis = Basis(x, Vector3.UP, side)
		mi.position = a - mi.basis * Vector3(box.position.x, box.end.y, box.get_center().z)
		for k in 2:
			var bulb := Node3D.new()
			bulb.name = "light_string_x"
			add_child(bulb)
			bulb.position = a.lerp(b, 0.28 + 0.44 * k) - Vector3(0, 0.45, 0)
			_bulb(bulb, "gazebo/light_string")


# ---------------------------------------------------------------- lights

func _light(part: Node, title: String) -> void:
	for node: Node3D in part.find_children("light_*", "Node3D", true, false):
		if node is Light3D or node is MeshInstance3D:
			continue
		for key: String in LAMPS:
			if (title + "/" + node.name).begins_with(key):
				_bulb(node, key)


func _bulb(node: Node3D, key: String) -> void:
	var v: Array = LAMPS[key]
	var l: Light3D
	if key.ends_with("cage"):
		var s := SpotLight3D.new()
		s.spot_angle = 48.0
		l = s
		node.add_child(s)
		var middle: Vector3 = $gazebo.to_global(Vector3(-6.3, 0.4, 11.0))
		s.look_at(Vector3(lerpf(node.global_position.x, middle.x, 0.7), middle.y, lerpf(node.global_position.z, middle.z, 0.8)), Vector3.UP)
	else:
		l = OmniLight3D.new()
		node.add_child(l)
	l.light_color = v[0]
	l.light_specular = 0.15
	l.light_size = 0.1
	l.distance_fade_enabled = true
	l.distance_fade_begin = 55.0
	l.distance_fade_length = 20.0
	l.distance_fade_shadow = 25.0
	l.shadow_caster_mask = 1
	_lights.append({"node": l, "values": v})


func set_dusk(on: bool) -> void:
	dusk = on
	if not is_node_ready() and _dir == "":
		return
	for d in _lights:
		var v: Array = d.values
		var l: Light3D = d.node
		l.light_energy = v[2] if on else v[1]
		l.shadow_enabled = on and v[6]
		if l is OmniLight3D:
			l.omni_range = v[4] if on else v[3]
			l.omni_attenuation = v[5]
		else:
			(l as SpotLight3D).spot_range = v[4] if on else v[3]
	for l in $spring/lamps.get_children():
		(l as OmniLight3D).omni_range = 9.0 if on else 6.0
	$daylight.set_dusk(on)
	for key in ["fx_steam_puffs", "fx_splash_drops", "spout_water"]:      # unlit by themselves: dimmed by hand
		var m: ShaderMaterial = $spring._materials.get(key)
		if m and not m.shader.code.contains("uniform float dim"):
			var sh := Shader.new()
			sh.code = m.shader.code.replace("void vertex() {", "uniform float dim = 1.0;\nvoid vertex() {").replace("ALPHA =", "ALBEDO *= dim;\n\tALPHA =")
			m.shader = sh
		if m:
			m.set_shader_parameter("dim", 0.30 if on else 1.0)
	for m in _snow_mats:
		m.set_shader_parameter("tint", Vector3(0.20, 0.24, 0.34) if on else Vector3(0.86, 0.89, 0.94))


# ---------------------------------------------------------------- the hot spring: cut out of its own hill

func _spring() -> void:
	var spring := $spring
	var cut := PackedVector2Array()
	for q: Array in _places.spring_cut:
		cut.append(Vector2(q[0], q[1]))
	var clip := _tex("terrain/pool_clip.res")
	# its shaders get one line more: nothing beyond the cut
	const HEAD := "uniform sampler2D clip_map : filter_linear, repeat_disable;\nuniform float clip_in = 0.0;\n"
	const TEST := "void fragment() {\n\tif (texture(clip_map, (vec2(lp.x, -lp.z) + 18.0) / 36.0 * (256.0 / 257.0) + 0.5 / 257.0).r > -clip_in) { discard; }\n"
	for key: String in ["ground_snow_gravel", "pool_bed", "snow", "water_cold_stream"]:
		var m: ShaderMaterial = spring._materials.get(key)
		if m == null:
			continue
		var code := m.shader.code
		if not code.contains("varying vec3 lp"):
			code = code.replace("void fragment() {", "uniform mat4 pool_inv;\nvarying vec3 lp;\nvoid vertex() { lp = (pool_inv * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }\nvoid fragment() {")
		var sh := Shader.new()
		sh.code = code.replace("void fragment() {", TEST).replace("varying vec3 lp;", HEAD + "varying vec3 lp;")
		m.shader = sh
		m.set_shader_parameter("clip_map", clip)
		m.set_shader_parameter("clip_in", {"snow": 1.05}.get(key, 0.0))
	# well kept: the lantern is clean stone, the timber even
	for key: String in ["wood_dark", "wood_warm", "wood_planks", "wood_floor_indoor", "wood_light"]:
		var m: ShaderMaterial = spring._materials.get(key)
		if m:
			var sh := Shader.new()
			sh.code = m.shader.code.replace("weather * 0.6", "weather * 0.12").replace("weather * 0.25", "weather * 0.05")
			m.shader = sh
	var stone: ShaderMaterial = spring._materials.get("lantern_stone_mossy")
	if stone:
		var sh := Shader.new()
		sh.code = stone.shader.code.replace("mix(vec3(0.7, 0.7, 0.76), vec3(1.3, 1.17, 1.0), smoothstep(0.35, 0.68, n))", "vec3(1.0)")
		stone.shader = sh
		stone.set_shader_parameter("tint", Vector3(1.75, 1.8, 1.85))
	# whole stair strings, round snow on posts and steps, folded towels instead of its plain blocks
	var glb: Node = (load(_dir.path_join("parts/props/props.glb")) as PackedScene).instantiate()
	var none := ShaderMaterial.new()
	none.shader = Shader.new()
	none.shader.code = "shader_type spatial;\nvoid fragment() { discard; }"
	for q: Array in [["walkway", ["snow"]], ["props", ["towel_white", "towel_cloth"]]]:
		var old := spring.get_node("model").find_child(q[0], true, false) as MeshInstance3D
		for i in old.mesh.get_surface_count():
			if old.mesh.surface_get_material(i).resource_name in q[1]:
				old.set_surface_override_material(i, none)
	for n: String in ["spring_snow", "spring_extras"]:
		var mi := MeshInstance3D.new()
		mi.name = n
		mi.mesh = _prop(glb, n)
		if n == "spring_snow":
			mi.material_override = _shader("rock", {"noise_t": _tex("textures/noise.png"), "snow_n": _tex("textures/snow_n.png"), "cover": -1.0})
		mi.visibility_range_end = 120.0
		spring.add_child(mi)
	glb.free()
	spring._place()
	var body := StaticBody3D.new()
	body.name = "solid"
	spring.add_child(body)
	for mi: MeshInstance3D in spring.get_node("model").find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name)
		var to: Transform3D = spring.global_transform.affine_inverse() * mi.global_transform
		var here := Vector2(to.origin.x, -to.origin.z)
		var loose := n.begins_with("tree_") or n.begins_with("fir_") or n.begins_with("rock_boulder") or n.begins_with("rock_flat")
		if n.begins_with("pebbles_"):
			for i in mi.mesh.get_surface_count():
				var plain := mi.mesh.surface_get_material(i) as BaseMaterial3D
				mi.set_surface_override_material(i, _shader("pebble", {"noise_t": _tex("textures/noise.png"), "stone": _tex("parts/spring/textures/rock_grey_col.jpg"),
						"colour": plain.albedo_color, "pool": Vector2(spring.position.x - 0.4, spring.position.z + 0.6)}))
			continue
		if n.begins_with("shrubs_"):             # plain sticks near by: the yard's own shrubs stand there instead
			mi.visible = false
			continue
		if loose and (not Geometry2D.is_point_in_polygon(here, cut) or _to_edge(here, cut) < (1.6 if n[0] != "r" else 1.25)):
			mi.visible = false
			continue
		if n in ["tree_222", "tree_223", "tree_224"]:
			mi.position.y -= 0.22                # their feet stood a little above the snow
			to.origin.y -= 0.22
		if n.begins_with("tree_") or n.begins_with("fir_"):
			var trunk := CylinderShape3D.new()
			trunk.radius = 0.16
			trunk.height = 4.0
			_hang(body, trunk, Transform3D(Basis(), to.origin + Vector3(0, 1.5, 0)))
		elif n == "terrain":
			var faces := mi.mesh.get_faces()
			var keep := PackedVector3Array()
			for i in range(0, faces.size(), 3):
				var c := to * ((faces[i] + faces[i + 1] + faces[i + 2]) / 3.0)
				if Geometry2D.is_point_in_polygon(Vector2(c.x, -c.z), cut):
					keep.append_array([faces[i], faces[i + 1], faces[i + 2]])
			var shape := ConcavePolygonShape3D.new()
			shape.set_faces(keep)
			_hang(body, shape, to)
		elif loose or n in ["house", "walkway", "stone_lantern", "props"] or n.begins_with("stones_") or n.begins_with("rock_"):
			_hang(body, mi.mesh.create_trimesh_shape(), to)
	# not every one of 250 wet pebbles needs a shadow
	for mi: MeshInstance3D in spring.get_node("model").find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name)
		if n.begins_with("rock_") or n.begins_with("shrubs") or n.begins_with("pebbles") or n.begins_with("props") or n.begins_with("icicles"):
			mi.visibility_range_end = 95.0


func _to_edge(p: Vector2, ring: PackedVector2Array) -> float:
	var best := INF
	for q in ring:
		best = minf(best, p.distance_to(q))
	return best


func _hang(body: StaticBody3D, shape: Shape3D, xf: Transform3D) -> void:
	var c := CollisionShape3D.new()
	c.shape = shape
	c.transform = xf
	body.add_child(c)


# ---------------------------------------------------------------- small changes in the parts

func _tidy() -> void:
	for pattern: String in SMALL:
		for n in get_node(pattern.get_slice("/", 0)).find_children(pattern.get_slice("/", 1), "GeometryInstance3D", true, false):
			(n as GeometryInstance3D).visibility_range_end = SMALL[pattern]
	for part: Node in [$pen, $court, $gazebo] + find_children("lamp_*", "Node3D", false, false):
		for mi: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
			var n := String(mi.name).to_lower()
			if "lamp" in n or "heater" in n or "lights" in n or "lantern" in n:
				mi.layers = 2                    # a lamp throws no shadow of its own light


# ---------------------------------------------------------------- falling snow

func _flakes(title: String, count: int, box: Vector3, size: Vector2, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var at_ := PackedVector4Array()
	var half := PackedVector4Array()
	for r: Array in ROOFS:
		var a := deg_to_rad(r[3])
		at_.append(Vector4(r[0].x, -r[0].y, cos(a), sin(a)))
		half.append(Vector4(r[1].x, r[1].y, r[2], 1.0))
	at_.resize(12)
	half.resize(12)
	var m := _shader("snowfall", {"box": box, "roof_at": at_, "roof_size": half})
	m.render_priority = 2
	_snow_mats.append(m)
	var quad := QuadMesh.new()
	quad.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(rng.randf(), rng.randf(), rng.randf())))
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf_range(size.x, size.y), rng.randf(), 0))
	var mi := MultiMeshInstance3D.new()
	mi.name = title
	mi.multimesh = mm
	mi.top_level = true
	mi.custom_aabb = AABB(Vector3(-2000, -500, -2000), Vector3(4000, 1000, 4000))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
