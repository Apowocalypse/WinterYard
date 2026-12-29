extends Node3D
## Cyn's stable, ready to walk through. Copy this folder to res://stable/ and place stable.tscn; origin = outer south-west corner at floor level,
## plan (x east, y north, z up) is Godot's (x, z, -y). The ground needs a hole under the building (0 to 12.6, 0 to 32): the cells lie 7 cm lower.
## Set `dusk` together with your own sky; `set_lights(false)` puts out every lamp in and on the building (group "switch_lights"). Doors, drawers and the cell colour switch work through the autoload "Interact" (../interact).
##
## Light: baked in Cycles (light/), lamps and daylight apart, the cells and the floor also with black cells; see shaders/stable.gdshader.
## No real lamp shines indoors. The stable keeps to the layers INDOORS, SHOWPIECE and SHELL; every light that is not its own is told not to shine on the first two.

const INDOORS := 1 << 19
const SHELL := 1 << 18
const PANES := 1 << 17
const SHOWPIECE := 1 << 16         # the carriage: it has a probe of its own that doesn't see it
## dusk like the debug map's sky: how much of the baked daylight is left
const DAY_AT_DUSK := Vector3(0.085, 0.125, 0.235)
const BRIGHT := 1.25               ## the designers took their indoor pictures at +0.6; the game has one exposure for everything
const BLACK_PAGES := ["ce_0", "ce_1", "fl_0"]        # light maps with a second version for the black cells
## reflections: name -> [box x0, y0, z0, x1, y1, z1, where the picture is taken x, y, z]. Where boxes overlap the smaller one counts.
const ROOMS := {
	"hall": [0.3, 0.3, 0.0, 12.3, 31.7, 4.9, 6.1, 12.6, 1.6],
	"carts": [0.3, 0.3, 0.0, 12.3, 12.5, 4.9, 8.6, 5.6, 1.5],
	"aisle_1": [3.9, 12.5, 0.0, 12.3, 18.9, 4.9, 6.4, 15.7, 1.5],
	"aisle_2": [3.9, 18.9, 0.0, 12.3, 24.9, 4.9, 6.4, 22.1, 1.5],
	"aisle_3": [3.9, 24.9, 0.0, 7.93, 31.7, 4.6, 6.0, 28.5, 1.5],
	"vet": [8.075, 24.975, 0.0, 12.3, 31.7, 3.0, 9.7, 27.6, 1.6],
	"carriage": [0.3, 0.3, 0.0, 12.3, 12.5, 4.9, 6.3, 8.7, 1.25],
	"cell_1_red": [0.38, 12.78, 0.0, 3.7, 15.62, 3.0, 2.0, 14.0, 1.5],
	"cell_2_silver": [0.38, 15.98, 0.0, 3.7, 18.82, 3.0, 2.0, 17.2, 1.5],
	"cell_3_violet": [0.38, 19.18, 0.0, 3.7, 22.02, 3.0, 2.0, 20.4, 1.5],
	"cell_4_blue": [0.38, 22.38, 0.0, 3.7, 25.22, 3.0, 2.0, 23.6, 1.5],
	"cell_5_yellow": [0.38, 25.58, 0.0, 3.7, 28.42, 3.0, 2.0, 26.8, 1.5],
	"cell_6_onyx": [0.38, 28.78, 0.0, 3.7, 31.62, 3.0, 2.0, 30.0, 1.5],
}

@export var dusk := false: set = set_dusk

var lights := true
const GLAZE := {"tr_tile_green": 0.075, "tr_tile_sage": 0.10, "lib_tile_vet_wall": 0.09}      ## glazed tiles and their roughness; normal maps from work/fine_normals.py, 8 bits show as blocks in the highlights
const REST := 0.04                 ## with the lamps out: this much of their baked light stays, bluish, so that one still finds the way in the dark
const LAMP_GLOW := ["lib_emit_", "ce_glow_", "ce_lamp_cover"]      ## materials of lamps, name signs and lit strips; screens, displays and keypads keep shining
var black := false                 # the cells, as the switch has them
var displays := {}                 # cell -> its display on the one-way glass (display/)
var _page_of: Dictionary           # object -> light map page
var _mats := {}                    # "material|page|id" -> ShaderMaterial
var _glow := {}                    # material of a lamp -> how strongly it glows
var _cards: MultiMeshInstance3D    # the lamps for the probes
var _pages := {}                   # page -> {lm_lamp, lm_day, lm_lamp_dir, lm_day_dir, lm_lampb, lm_lampb_dir}
var _panes: Array[ShaderMaterial] = []
var _outside: Array[Light3D] = []  # lamps out of doors, for the snow
var _door_light := SpotLight3D.new()
var _dir := ""
var _inside := false

@onready var parts: Array[Node3D] = [$shell, $training, $cells, $carts]
@onready var _main_door: Node3D = find_child("sh_slide_main_b", true, false)


func _ready() -> void:
	add_to_group("switch_lights")
	_dir = (get_script() as Script).resource_path.get_base_dir()
	_page_of = JSON.parse_string(FileAccess.get_file_as_string(_dir.path_join("pages.json")))
	for part in parts:
		for mi: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
			_dress(mi)
	displays = load(_dir.path_join("display/hud.gd")).install($cells)
	_find_doors()
	_lamp_lists()
	_probes()
	_lamps_outside()
	for l: Node in get_tree().root.find_children("*", "Light3D", true, false):
		_keep_out(l)
	get_tree().node_added.connect(_keep_out)
	var use := get_node_or_null("/root/Interact")
	if use and use.has_signal("chosen"):
		use.chosen.connect(func(id: String, what: String) -> void:
			if id == "st_cells":
				set_black(what == "black"))
		# the cells start in black: Interact knows the switch by now, and shows its choice (materials, ring, light) still before the first picture
		if use._options.has("st_cells"):
			use._choice.st_cells = use._options.st_cells.find("black")
	set_dusk(dusk)


## The doors with what their light falls on when they open. Drawers, glass doors and the bin (pages o*) carry a second set of light, baked standing open.
var _ajar := {}                    # leaf -> [how far open it was, its meshes and those of its frame]
func _find_doors() -> void:
	for leaf: MeshInstance3D in $shell.find_children("sh_door_*", "MeshInstance3D", true, false) + $shell.find_children("sh_slide_main_*", "MeshInstance3D", true, false):
		var on: Array = [leaf] + leaf.find_children("*", "MeshInstance3D", true, false)
		var frame := "sh_vet_room_door_*" if "vet" in leaf.name else String(leaf.name).replace("sh_door_", "sh_front_") + "*"
		if not leaf.name.begins_with("sh_slide"):
			on += $shell.find_children(frame, "MeshInstance3D", true, false)
		_ajar[leaf] = [0.0, on]
	for part in parts:
		for mi: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
			if _opens(_page_of.get(String(mi.name), "")):
				_ajar[mi] = [0.0, [mi]]


func _opens(page: String) -> bool:
	return page.begins_with("o")


## a light of the yard does not shine into the rooms
func _keep_out(n: Node) -> void:
	if n is Light3D and n not in _outside:
		(n as Light3D).light_cull_mask &= ~(INDOORS | SHOWPIECE)


func plan(x: float, y: float, z := 0.0) -> Vector3:
	return Vector3(x, z, -y)


# ---------------------------------------------------------------- materials

func _page(page: String) -> Dictionary:
	if not _pages.has(page):
		var p := {}
		for k in ["lamp", "day", "lamp_dir", "day_dir", "lampb", "lampb_dir"]:
			var file := _dir.path_join("light/%s_%s.res" % [page, k])
			if ResourceLoader.exists(file):
				p["lm_" + k] = load(file)
			if _opens(page):
				file = _dir.path_join("light/w%s_%s.res" % [page.substr(1), k])
				if ResourceLoader.exists(file):
					p["lm_%s_open" % k] = load(file)
		_pages[page] = p
	return _pages[page]


## small curved things whose light was worked out for each vertex (the same names in work/lm_export.py): no seams of the light map on them
const SMOOTH := ["ca_cart_store_bridle_01", "ca_cart_store_whips_01", "ca_cart_store_collar_01", "ca_cart_store_driving_saddle_01", "ca_cart_store_harness_01", "ca_cart_store_reins_01", "ca_cart_store_sleigh_bells_01",
	"tr_vet_room_milk_tray_", "tr_vet_room_milk_dryer_", "tr_vet_room_milk_pail_", "tr_vet_room_milk_vacuum_", "tr_vet_room_milk_rail_", "tr_vet_room_milk_unit_", "tr_vet_room_milk_hoses_", "tr_vet_room_milk_socket_",
	"tr_march_mat_console_0", "tr_march_mat_timer_01", "tr_aisle_schedule_01", "tr_vet_room_monitor_01", "tr_vet_room_monitor_channel_01", "sh_cart_store_switch_cabinet"]
const SEE_THROUGH := ["tr_hose_clear"]

func _dress(mi: MeshInstance3D) -> void:
	var title := String(mi.name)
	if title.begins_with("ce_hud_"):               # the displays bring their own material
		mi.layers = INDOORS
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return
	var extras: Dictionary = mi.get_meta("extras", {})
	var page: String = _page_of.get(title, "")
	mi.layers = SHELL if title.begins_with("sh_") and int(extras.get("indoors", 1)) != 1 else SHOWPIECE if title.begins_with("ca_cart_store_carriage") else INDOORS
	# only the shell stands in the sun's way
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if mi.layers == SHELL and "snow" not in title else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
		if m == null:
			continue
		if m.resource_name in ["lib_glass_clear", "lib_glass_frosted", "lib_glass_oneway_aisle"]:
			mi.set_surface_override_material(i, _pane(m.resource_name, title == "sh_ext_window_glass"))
			if title == "sh_ext_window_glass":
				mi.layers = PANES
		else:
			mi.set_surface_override_material(i, _matt(m, page, "camera" in title or "colour_lit" in title, SMOOTH.any(title.begins_with)))


## The files bring the same library textures (lib_): the first one serves all.
var _same := {}
func _once(t: Texture2D) -> Texture2D:
	if t == null or not t.resource_path.contains("_lib_"):
		return t
	var key := t.resource_path.get_file().get_slice("_lib_", 1)
	if not _same.has(key):
		_same[key] = t
	return _same[key]


## status: a small light that shows something and stays on when the lamps go out
func _matt(m: BaseMaterial3D, page: String, status: bool, soft: bool) -> ShaderMaterial:
	var key := "%s|%s|%d%s" % [m.resource_name, page, m.get_instance_id(), "|status" if status else ""] + ("|soft" if soft else "")
	if _mats.has(key):
		return _mats[key]
	m.albedo_texture = _once(m.albedo_texture)
	m.roughness_texture = _once(m.roughness_texture)
	m.metallic_texture = _once(m.metallic_texture)
	m.normal_texture = _once(m.normal_texture)
	var s := ShaderMaterial.new()
	s.resource_name = m.resource_name
	s.shader = _shader(m.cull_mode == BaseMaterial3D.CULL_DISABLED, m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED, m.clearcoat_enabled, _opens(page), soft, m.resource_name in SEE_THROUGH)
	var p := {"albedo": m.albedo_color, "albedo_tex": m.albedo_texture, "roughness": m.roughness, "metallic": m.metallic, "specular": m.metallic_specular,
			"orm_tex": m.roughness_texture, "uv_scale": m.uv1_scale, "uv_offset": m.uv1_offset}
	if m.normal_enabled:
		p.merge({"normal_tex": m.normal_texture, "normal_scale": m.normal_scale})
		if m.resource_name == "lib_panel_black":      # its relief is finer than the steps of the 8 bit picture: at full strength the steps show as blocks
			p["normal_scale"] *= 0.3
		if m.resource_name == "lib_steel_satin":      # the same on smooth steel: the lamp's shine broke into blocks in the vet room's basin
			p["normal_scale"] = 0.0
		if GLAZE.has(m.resource_name):
			p["normal_tex"] = load(_dir.path_join("light/fine_%s.res" % m.resource_name))
			p["glaze"] = GLAZE[m.resource_name]
	if m.emission_enabled:
		p.merge({"emission": m.emission, "emission_tex": m.emission_texture, "glow": m.emission_energy_multiplier})
		if not status and LAMP_GLOW.any(func(k: String) -> bool: return m.resource_name.begins_with(k)):
			_glow[s] = m.emission_energy_multiplier
	if m.clearcoat_enabled:
		p.merge({"clearcoat": m.clearcoat, "clearcoat_roughness": m.clearcoat_roughness})
	if page != "":
		p.merge(_page(page))
	p["bright"] = BRIGHT
	p["seams"] = m.resource_name == "lib_cladding"
	for k: String in p:
		if p[k] != null:
			s.set_shader_parameter(k, p[k])
	_mats[key] = s
	return s


## what opens has two sets of light, shut and open, on the same places of the map
const OPEN_MAPS := """uniform sampler2D lm_lamp_open : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D lm_day_open : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D lm_lamp_dir_open : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D lm_day_dir_open : filter_linear, repeat_disable, hint_default_black;"""
const OPEN_LIGHT := """vec3 lamp_open = textureLod(lm_lamp_open, at, 0.0).rgb;
	vec3 left_open = dot(lamp_open, vec3(0.3, 0.59, 0.11)) * vec3(0.55, 0.75, 1.0) * rest;
	a = mix(a, (lamp_open * lamp + left_open) * clamp(1.0 + dot((textureLod(lm_lamp_dir_open, at, 0.0).rgb - 0.50196) * 4.0, turn), 0.1, 2.5), ajar);
	b = mix(b, textureLod(lm_day_open, at, 0.0).rgb * day * clamp(1.0 + dot((textureLod(lm_day_dir_open, at, 0.0).rgb - 0.50196) * 4.0, turn), 0.1, 2.5), ajar);
	left = mix(left, left_open, ajar);"""
const SOFT := """varying vec3 cloth_lamp;
varying vec3 cloth_day;
void vertex() {
	cloth_lamp = textureLod(lm_lamp, UV2, 0.0).rgb;
	cloth_day = textureLod(lm_day, UV2, 0.0).rgb;
}"""
const FABRIC := """left = dot(max(cloth_lamp, vec3(0.0)), vec3(0.3, 0.59, 0.11)) * vec3(0.55, 0.75, 1.0) * rest;
	a = max(cloth_lamp, vec3(0.0)) * lamp + left;
	b = max(cloth_day, vec3(0.0)) * day;"""
var _shaders := {}
func _shader(two_sided: bool, cut_out: bool, coat: bool, opens: bool, soft: bool, see_through: bool) -> Shader:
	var key := [two_sided, cut_out, coat, opens, soft, see_through]
	if not _shaders.has(key):
		var sh := Shader.new()
		var code: String = (load(_dir.path_join("shaders/stable.gdshader")) as Shader).code
		if two_sided:
			code = code.replace("/*MODE*/", ", cull_disabled")
		if cut_out:
			code = code.replace("//SCISSOR", "ALPHA = col.a;" if see_through else "ALPHA = col.a;\n\tALPHA_SCISSOR_THRESHOLD = 0.5;")
		if soft:
			code = code.replace("//SOFT", SOFT).replace("//FABRIC", FABRIC)
		if opens:                           # instead of the flat light that doors and frames get
			code = code.replace("//OPEN_MAPS", OPEN_MAPS).replace("//OPEN_LIGHT", OPEN_LIGHT)
			code = code.replace("vec3(0.55, 0.50, 0.44) * ajar", "vec3(0.0)")
		if coat:
			code = code.replace("//CLEARCOAT", "CLEARCOAT = clearcoat;\n\tCLEARCOAT_ROUGHNESS = clearcoat_roughness;")
		sh.code = code
		_shaders[key] = sh
	return _shaders[key]


func _pane(kind: String, window: bool) -> ShaderMaterial:
	var key := "%s|%s" % [kind, window]
	if _mats.has(key):
		return _mats[key]
	var s := ShaderMaterial.new()
	s.shader = load(_dir.path_join("shaders/glass.gdshader"))
	s.set_shader_parameter("milky", 1.0 if kind == "lib_glass_frosted" else 0.0)
	s.set_shader_parameter("body", 0.14 if kind == "lib_glass_oneway_aisle" else 0.05)
	s.set_shader_parameter("window", window)
	_mats[key] = s
	_panes.append(s)
	return s


# ---------------------------------------------------------------- reflections

## One probe per room. The engine draws one side of one probe per frame, and only of probes in view: right after loading and after a change of the
## light a tiny camera above the building, that sees nothing but the probes, gets them all drawn (about 5 s), so that no room has to catch up later.
const PROBES := 1 << 10
const FOR_PROBES := 1 << 20           # no camera of a game sees layer 21 unless told to: here lies the snow that the probes find below the horizon
var warm := 0                      # frames to go
var _overview := SubViewport.new()
var _snow := StandardMaterial3D.new()

func _probes() -> void:
	_overview.size = Vector2i(32, 32)
	_overview.positional_shadow_atlas_size = 0
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.size = 40.0
	c.far = 40.0
	c.cull_mask = PROBES
	_overview.add_child(c)
	add_child(_overview)
	c.global_transform = global_transform * Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), plan(6.3, 16, 20))
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(300, 300)
	ground.position = plan(6.3, 16, -0.15)
	ground.layers = FOR_PROBES
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_snow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ground.material_override = _snow
	add_child(ground)
	_lamp_cards()
	for title: String in ROOMS:
		var b: Array = ROOMS[title]
		var p := ReflectionProbe.new()
		p.name = "probe_" + title
		const EDGE := 0.09                    # past the finish; between the rooms the pictures fade over twice this
		var lo := plan(b[0], b[1], b[2]) + Vector3(-EDGE, -0.1, EDGE)
		var hi := plan(b[3], b[4], b[5]) + Vector3(EDGE, 0.1, -EDGE)
		p.size = (hi - lo).abs()
		p.position = (hi + lo) / 2.0
		p.origin_offset = plan(b[6], b[7], b[8]) - p.position
		p.box_projection = true
		p.interior = false                      # the sky behind the windows is the brightest thing many floors and lacquers reflect
		p.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		p.blend_distance = 0.05
		p.max_distance = 40.0
		p.layers = PROBES
		p.cull_mask = INDOORS | SHELL | FOR_PROBES | (0 if title == "carriage" else SHOWPIECE)
		p.reflection_mask = SHOWPIECE if title == "carriage" else INDOORS | SHELL
		p.add_to_group("room_probes")
		add_child(p, true)


## Which of the shader's lists the lamp is in: 0 hall, 1 vet room, 2 a cell (the first one's, it does for all), 3 the uplights, for the roof, 4 the other cells' (in no list), -1 none: small or far from anything that shines.
var _lamps: Array = JSON.parse_string(FileAccess.get_file_as_string((get_script() as Script).resource_path.get_base_dir().path_join("lamps.json")))
func _shines(l: Dictionary) -> int:
	var n: String = l.name
	if n.begins_with("light_cell_") and ("ceiling" in n or "stripe" in n):
		return 2 if "cell_1_" in n else 4
	if n.begins_with("light_cell_") and "sign" in n:
		return 0 if "cell_1_" in n else 4
	if n.begins_with("light_hall_uplight"):
		return 3
	if n == "light_vet_room_milk_fridge_01":      # inside its cabinet, the shader would let it shine through
		return -1
	if n.begins_with("light_vet_room") or n == "light_sky_n_2":
		return 1
	return 0 if ["light_hall_pendant", "light_front_spot", "light_sky", "light_wash"].any(func(k: String) -> bool: return n.begins_with(k)) else -1


var highlights := 2                ## the lamps' shine on floors: 2 all, 1 without the small spots along the cells' front, 0 none
func set_highlights(v: int) -> void:
	highlights = v
	_lamp_lists()


func _lamp_lists() -> void:
	var at := PackedVector4Array()
	var along := PackedVector4Array()
	var face := PackedVector4Array()
	var colour := PackedVector4Array()
	var count := Vector4i.ZERO
	for list in 4:
		for l: Dictionary in _lamps:
			if _shines(l) != list or highlights == 0 or (highlights == 1 and l.name.begins_with("light_front_spot")):
				continue
			var x := plan(l.x[0], l.x[1], l.x[2])
			var z := plan(l.n[0], l.n[1], l.n[2])
			var p := plan(l.p[0], l.p[1], l.p[2])
			var wide: bool = l.w >= l.h
			if not wide:
				x = z.cross(x)
			at.append(Vector4(p.x, p.y, p.z, maxf(l.w, l.h)))
			along.append(Vector4(x.x, x.y, x.z, minf(l.w, l.h)))
			face.append(Vector4(z.x, z.y, z.z, cos(l.half) if l.type == "SPOT" else -1.0))
			var named: bool = "sign" in l.name or "stripe" in l.name          # white here, the shader takes the colour of the cell
			var top: float = maxf(l.c[0], maxf(l.c[1], l.c[2]))
			colour.append(Vector4(top, top, top, 2.0) if named else Vector4(l.c[0], l.c[1], l.c[2], l.sky))
			count[list] += 1
	var names := PackedVector3Array()
	for l: Dictionary in _lamps:
		if "stripe" in l.name:
			var c := Vector3(l.c[0], l.c[1], l.c[2])
			names.append(c / c[c.max_axis_index()])
	assert(names.size() == 6 and at.size() <= 60)
	for m: ShaderMaterial in _mats.values():
		if m not in _panes:
			for p: Array in [["to_stable", global_transform.affine_inverse()], ["lamp_count", count], ["lamp_at", at], ["lamp_along", along], ["lamp_face", face], ["lamp_colour", colour], ["names", names]]:
				m.set_shader_parameter(p[0], p[1])


## The baked lamps leave no shine of their own on floors and leather; as bright cards that only the probes see they do, and cost nothing while playing.
func _lamp_cards() -> void:
	var quads: Array[Transform3D] = []
	var colours: Array[Color] = []
	for l: Dictionary in _lamps:
		if _shines(l) >= 0:                     # the shader draws its shine
			continue
		var z := plan(l.n[0], l.n[1], l.n[2])
		var x := plan(l.x[0], l.x[1], l.x[2])
		var y := z.cross(x)
		var at := plan(l.p[0], l.p[1], l.p[2])
		var c := Color(l.c[0], l.c[1], l.c[2]) * 0.6      # by eye: a probe shows them a little too large and never hidden
		# a lamp right beside the probe would fill half its picture: no larger than from FAR away
		const FAR := 3.0
		for b: Array in ROOMS.values():
			if l.p[0] > b[0] and l.p[0] < b[3] and l.p[1] > b[1] and l.p[1] < b[4] and l.p[2] < b[5] + 0.4:
				var near := minf(1.0, at.distance_to(plan(b[6], b[7], b[8])) / FAR)
				if near < 1.0:
					c = Color(c.r * near * near, c.g * near * near, c.b * near * near)
					break
		if l.type == "AREA":
			quads.append(Transform3D(Basis(x * l.w, y * l.h, z), at))
			colours.append(c)
		else:                                   # a small cube
			for d: Vector3 in [x, y, z, -x, -y, -z]:
				if l.type == "SPOT" and d.dot(z) < 0.5:
					continue
				var u := Vector3(d.y, d.z, d.x)
				quads.append(Transform3D(Basis(u * l.w, d.cross(u) * l.w, d), at + d * l.w * 0.5))
				colours.append(c)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = quads.size()
	for i in quads.size():
		mm.set_instance_transform(i, quads[i])
		mm.set_instance_color(i, colours[i])
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = "shader_type spatial; render_mode unshaded, shadows_disabled, fog_disabled; void fragment() { ALBEDO = COLOR.rgb; }"
	_cards = MultiMeshInstance3D.new()
	_cards.multimesh = mm
	_cards.material_override = m
	_cards.layers = FOR_PROBES
	_cards.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cards)


func _refresh_probes() -> void:
	for p: Node in find_children("probe_*", "ReflectionProbe", true, false):
		(p as ReflectionProbe).position.y += 0.0005 if dusk else -0.0005     # moving it is the engine's way to ask for a new picture
	warm = 9 * get_tree().get_node_count_in_group("room_probes") + 30       # the engine draws one side of one probe per frame, for all buildings together
	_overview.render_target_update_mode = SubViewport.UPDATE_ALWAYS


# ---------------------------------------------------------------- what is drawn

func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var p := to_local(cam.global_position)
	var inside := AABB(Vector3(0.1, -0.5, -31.9), Vector3(12.4, 6.4, 31.8)).has_point(p)
	if inside != _inside:
		_inside = inside
		for s in _panes:
			s.set_shader_parameter("indoors", inside)
	_haze(cam, inside)
	var near := warm > 0 or AABB(Vector3(0, 0, -32), Vector3(12.6, 6, 32)).grow(70.0).has_point(p)
	for i in [1, 2, 3]:
		parts[i].visible = near
	for leaf: Node3D in _ajar:
		var at := float(leaf.get_meta("use_at", 0.0))
		if at != _ajar[leaf][0]:
			_ajar[leaf][0] = at
			for mi: MeshInstance3D in _ajar[leaf][1]:
				mi.set_instance_shader_parameter("ajar", smoothstep(0.0, 1.0, at) if _opens(_page_of.get(String(mi.name), "")) else minf(1.0, at * 4.0))
	_door_light.light_energy = _door_glow * float(_main_door.get_meta("use_at", 0.0))
	_door_light.visible = _door_light.light_energy > 0.0
	if warm > 0:
		warm -= 1
		if warm == 0:
			_overview.render_target_update_mode = SubViewport.UPDATE_DISABLED


## The world's depth fog would lie between the lamps of a 32 m long room as well: the shader does it itself and leaves it out indoors.
var _haze_now := []
func _haze(cam: Camera3D, inside: bool) -> void:
	var e := cam.environment if cam.environment else get_world_3d().environment
	var on := e != null and e.fog_enabled and e.fog_mode == Environment.FOG_MODE_DEPTH
	var c := e.fog_light_color.srgb_to_linear() * e.fog_light_energy if on else Color.BLACK
	var now := [inside, Vector3(c.r, c.g, c.b), e.fog_density if on else 0.0, Vector3(e.fog_depth_begin, e.fog_depth_end, e.fog_depth_curve) if on else Vector3(10, 100, 1)]
	if now == _haze_now:
		return
	_haze_now = now
	for m: ShaderMaterial in _mats.values():
		if m not in _panes:
			for i in 4:
				m.set_shader_parameter(["within", "haze", "haze_density", "haze_reach"][i], now[i])


# ---------------------------------------------------------------- lamps out of doors

var _door_glow := 0.0

func _lamps_outside() -> void:
	for x: float in [2.0, 10.6]:                    # the two wall lamps throw a cone up and one down; the snow gets the lower one
		var l := SpotLight3D.new()
		l.position = plan(x, -0.16, 2.2)
		l.rotation.x = -PI / 2.0
		l.spot_range = 5.0
		l.spot_angle = 50.0
		_out(l, 2.0)
	for x: float in [5.1, 7.5]:                     # the strip above the doors
		var l := SpotLight3D.new()
		l.position = plan(x, -0.35, 3.0)
		l.rotation.x = -PI / 2.0
		l.spot_range = 6.0
		l.spot_angle = 65.0
		_out(l, 2.2)
	_door_light.position = plan(6.3, 2.2, 2.9)      # what falls out of the open doors
	_door_light.rotation = Vector3(deg_to_rad(-28), 0, 0)
	_door_light.rotate_y(PI)
	_door_light.spot_range = 11.0
	_door_light.spot_angle = 42.0
	_out(_door_light, 1.5)


## shines on everything but the stable itself: that has this light in its maps
func _out(l: SpotLight3D, energy: float) -> void:
	l.light_color = Color(1.0, 0.80, 0.60).linear_to_srgb()
	l.light_specular = 0.0
	l.spot_angle_attenuation = 0.8
	l.light_cull_mask = 0xFFFFF & ~(INDOORS | SHELL | PANES | SHOWPIECE)
	l.set_meta("dusk_energy", energy)
	l.distance_fade_enabled = true
	l.distance_fade_begin = 60.0
	_outside.append(l)
	add_child(l)


# ---------------------------------------------------------------- settings

func set_dusk(on: bool) -> void:
	dusk = on
	if _page_of.is_empty():
		return
	var sky := DAY_AT_DUSK if on else Vector3.ONE
	for m: ShaderMaterial in _mats.values():
		m.set_shader_parameter("day", sky)
		var snow := m.resource_name == "lib_snow"      # its strips on the sills are too thin for texels of their own; they would show the light of whatever lies beside them in the map
		m.set_shader_parameter("lamp", 1.0 if lights and not snow else 0.0)
		m.set_shader_parameter("rest", 0.0 if lights or snow else REST)
	for m: ShaderMaterial in _glow:
		m.set_shader_parameter("glow", _glow[m] if lights else 0.0)
	_cards.visible = lights
	for s in _panes:
		s.set_shader_parameter("beyond", Vector3(0.70, 0.72, 0.78) * sky)
		s.set_shader_parameter("room", Vector3(0.45, 0.42, 0.38) * BRIGHT if lights else Vector3(0.06, 0.07, 0.08) * sky)
	for l in _outside:
		l.light_energy = float(l.get_meta("dusk_energy")) * (1.0 if on else 0.12) * float(lights)
	_door_glow = _door_light.light_energy
	_snow.albedo_color = Color(0.50 * sky.x, 0.52 * sky.y, 0.57 * sky.z).linear_to_srgb()
	_refresh_probes()


## all lamps in and on the building; daylight, displays, screens, keypads and small status lights stay
func set_lights(on: bool) -> void:
	lights = on
	set_dusk(dusk)


## The baked light for black or white cells; the materials themselves are changed by the switch (Interact, cycle_materials).
func set_black(on: bool) -> void:
	if on == black:
		return
	black = on
	for page: String in BLACK_PAGES:
		var maps := _page(page)
		if not maps.has("lm_lampb"):
			continue
		for key: String in _mats:
			if key.contains("|%s|" % page):
				(_mats[key] as ShaderMaterial).set_shader_parameter("lm_lamp", maps.lm_lampb if on else maps.lm_lamp)
				(_mats[key] as ShaderMaterial).set_shader_parameter("lm_lamp_dir", maps.lm_lampb_dir if on else maps.lm_lamp_dir)
	_refresh_probes()
