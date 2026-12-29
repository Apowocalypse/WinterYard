extends Node3D
## The main house, ready to walk through. Copy this folder to res://house/ and place house.tscn; origin = outer south-west corner at street level,
## plan (x east, y north, z up) is Godot's (x, z, -y). Set `dusk` together with your own sky. Doors carry their opening in the glTF extras (addon "interact").
##
## Light: baked in Cycles (light/), lamps and daylight apart; see shaders/house.gdshader. No real lamp shines indoors. The house keeps to the layers
## INDOORS and SHELL, and every light that is not its own is told not to shine on INDOORS (a sun does not stop at a wall that is only painted).

const INDOORS := 1 << 19
const SHELL := 1 << 18
const PANES := 1 << 17
const SHINY := 1 << 15               # latex on the rack: the only things indoors that a live lamp touches, for its highlight
const LIVE_MIRRORS := 3            # pictures drawn at the same time, at most
const MIRROR_REACH := 9.0
## dusk like the debug map's sky: how much of the baked daylight is left
const DAY_AT_DUSK := Vector3(0.085, 0.125, 0.235)
## with the lamps out: what the eye still makes out in a room without windows
const DIM := Vector3(0.026, 0.033, 0.046)
const DIM_BY_DAY := Vector3(0.12, 0.12, 0.124)      # small windows between dark bricks: the baked daylight alone would leave Cyn's rooms as dark as at dusk
## and how much more it makes of the daylight that comes in; y: how soon that eases off where it is bright (sun on the floor)
const EYE_BY_DAY := Vector2(1.0, 0.0)        # no more than there is: any gain makes rooms with big windows brighter than with the lamps on
const EYE_AT_DUSK := Vector2(3.0, 0.0)
## pane of the outer wall -> light of the room behind it, seen from the street
## materials that shine because a lamp is on. f2_glow has lamps and screens on one picture: the shader tells them apart
const LAMPS := ["lib_emit_warm", "lib_emit_cool", "f1_spot", "f1_baked", "f2_mood", "f2_glow", "f2_cy_shade", "f2_rt_glow", "f3_opal", "f3_emit_red", "f3_strip"]
const ROOM_GLOW := {"f1_s": Vector3(0.30, 0.22, 0.15), "f1_n": Vector3(0.42, 0.37, 0.30), "f2_w": Vector3(0.34, 0.20, 0.10), "f2_s": Vector3(0.40, 0.33, 0.25), "door": Vector3(0.3, 0.24, 0.17)}

@export var dusk := false: set = set_dusk
@export var lights := true: set = set_lights      ## all lamps, indoors and out; daylight, screens and status lights stay (group "switch_lights")
@export var auburn := false: set = set_auburn     ## the player's room: violet, or the auburn mood

var data: Dictionary
var _mats := {}                    # "material|page" -> ShaderMaterial
var _pages := {}                   # page -> {lamp, day, lamp_dir, day_dir}
var _panes: Array[ShaderMaterial] = []
var _mirrors: Array[Dictionary] = []
var _views: Array[Dictionary] = []
var _outside: Array[Light3D] = []  # lamps at the front doors and the light the shop throws on the snow
var _dir := ""
var _inside := false
var _mirror_env: Environment
var _mood: Array[ShaderMaterial] = []
var _films: Array[StandardMaterial3D] = []         # the cage's shadows
var _shine := OmniLight3D.new()
var _cards := MultiMeshInstance3D.new()            # the lamps as the probes see them

@onready var floors: Array[Node3D] = [$shell, $floor_01, $floor_02, $floor_03]


func _ready() -> void:
	add_to_group("switch_lights")
	_dir = (get_script() as Script).resource_path.get_base_dir()
	data = JSON.parse_string(FileAccess.get_file_as_string(_dir.path_join("house.json")))
	for part in floors:
		for mi: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
			_dress(mi)
	_cupboards()
	_cage_shadows()
	_find_mirrors()
	_probes()
	_lamps_outside()
	_rack_shine()
	_roof()
	for l: Node in get_tree().root.find_children("*", "Light3D", true, false):
		_keep_out(l)
	get_tree().node_added.connect(_keep_out)
	set_auburn(auburn)
	set_dusk(dusk)


## a light of the yard does not shine into the rooms
func _keep_out(n: Node) -> void:
	if n is Light3D and n not in _outside and n != _shine:
		(n as Light3D).light_cull_mask &= ~(INDOORS | SHINY)


func plan(x: float, y: float, z := 0.0) -> Vector3:
	return Vector3(x, z, -y)


# ---------------------------------------------------------------- materials

func _page(page: String) -> Dictionary:
	if not _pages.has(page):
		var p := {}
		for k in ["lamp", "day", "lamp_dir", "day_dir"]:
			var file := _dir.path_join("light/%s_%s.res" % [page, k])
			if ResourceLoader.exists(file):
				p["lm_" + k] = load(file)
			if page.begins_with("o"):                 # the same front standing open
				p["lm_" + k + "_open"] = load(_dir.path_join("light/w%s_%s.res" % [page.substr(1), k]))
		_pages[page] = p
	return _pages[page]


## curved latex and lasts whose light was worked out for each vertex (SMOOTH in work/soft_light.py): no seams of the light map on them
const SMOOTH := ["f3_training_pony_boots_", "f3_training_silver_boot_", "f3_training_silver_helmet_01", "f2_workshop_boot_stages_01", "f2_workshop_shoeing_jack_01", "f2_workshop_lasts_01",
	"f1_sales_floor_goods_scooter_", "f1_sales_floor_goods_liftbag_", "f1_sales_floor_goods_buoy_", "f1_sales_floor_goods_reel_", "f1_sales_floor_goods_spool_", "f1_sales_floor_goods_lamp_", "f1_sales_floor_goods_computer_", "f1_sales_floor_goods_knife_", "f1_sales_floor_goods_cutter_", "f1_sales_floor_goods_console_", "f1_sales_floor_goods_snaps_", "f1_sales_floor_goods_hooks_", "f1_sales_floor_goods_slate_", "f1_sales_floor_goods_carton_03", "f1_sales_floor_goods_card_15", "f1_sales_floor_goods_card_16", "f1_sales_floor_goods_card_17",
	"f2_cyn_living_sideboard_set_01", "f2_cyn_living_mirror_set_01", "f2_cyn_living_books_set_01", "f2_cyn_living_curios_set_01", "f2_cyn_living_boots_set_01", "f2_cyn_living_coats_set_01", "f2_cyn_living_clock_set_01", "f2_cyn_bedroom_vanity_set_01", "f2_cyn_bedroom_nightstand_set_01", "f2_cyn_bedroom_dresser_set_01", "f2_cyn_bedroom_curtains_set_01", "f2_cyn_bedroom_ceiling_lamp_set_01", "f2_cyn_bedroom_plant_01", "f2_cyn_bedroom_vanity_stool_01",
	"f1_sales_floor_goods_dg_", "f2_your_room_desk_set_01", "f2_your_room_shelf_set_01", "f2_your_room_fridge_set_01", "f2_your_room_alcove_set_01", "f2_cinni_living_coffee_set_01", "f2_cinni_living_media_set_01", "f2_cinni_living_console_set_01", "f2_cinni_living_shelving_set_01", "f2_cinni_living_lamp_set_01", "f2_cinni_living_wire_set_01", "f2_cinni_living_dining_set_01", "f2_cinni_living_counter_set_01", "f2_cyn_nook_table_set_01", "f2_cyn_nook_shelf_set_01", "f2_cyn_nook_pampas_set_01", "f2_cyn_nook_sill_set_01", "f2_cyn_nook_fairy_set_01",
	"f2_your_room_chair_01", "f2_cinni_living_plant_01", "f2_cyn_nook_floor_lamp_01", "f2_cyn_nook_lantern_01", "f2_cyn_nook_lantern_small_01", "f2_cyn_nook_plant_01", "f2_cyn_nook_sheepskin_01",
	"f3_training_console_silver_01", "f3_training_console_red_01", "f3_training_console_blue_01", "f3_training_console_yellow_01", "f3_training_console_violet_01", "f3_training_suiting_machine_panel_01", "f3_training_hoist_control_01", "f3_training_cage_control_01", "f3_training_tablet_01", "f3_training_desk_lamp_01", "f3_training_cup_01", "f3_training_ledger_01", "f3_training_desk_chair_01", "f3_training_trophy_01", "f3_training_books_01", "f3_training_bridle_stand_01",
	"f1_sales_floor_fd_till_01", "f1_sales_floor_fd_card_reader_01", "f1_sales_floor_fd_lamp_01", "f1_sales_floor_fd_writing_set_01", "f1_sales_floor_fd_shine_01", "f1_sales_floor_fd_bell_01", "f1_sales_floor_fd_monitor_01", "f1_sales_floor_fd_keyboard_01", "f1_sales_floor_fd_order_sheet_01", "f1_sales_floor_fd_order_folder_01", "f1_sales_floor_fd_mug_01", "f1_sales_floor_fd_island_display_01", "f1_measuring_room_fd_trolley_set_01", "f1_sealed_booth_br_air_panel_01", "f1_sealed_booth_br_keypad_01", "f1_sealed_booth_br_soap_01", "f1_servers_br_cable_ladder_01", "f1_servers_br_desk_set_01", "f1_servers_br_screen_01", "f1_servers_br_screen_02", "f1_servers_br_stool_01", "f1_stockroom_br_label_printer_01", "f1_stockroom_br_open_carton_01", "f1_stockroom_br_order_screen_01", "f1_stockroom_br_paper_roll_01", "f1_stockroom_br_scale_01", "f1_suit_store_br_filling_hose_01", "f1_suit_store_br_guide_line_01", "f1_suit_store_br_hook_rail_01", "f1_suit_store_br_spare_hoses_01", "f1_suit_store_br_weight_belts_01", "f1_tank_fill_br_hp_line_01", "f1_back_foyer_door_panel_01", "f1_servers_door_panel_01", "f1_suit_store_door_panel_01", "f1_sales_floor_order_stool", "f1_measuring_room_trolley",
	"f2_cinni_airlock_door_panel_01", "f2_cinni_airlock_door_panel_02", "f2_cinni_bath_shower_panel_01", "f2_cinni_living_kitchen_controls_01", "f2_cyn_bath_shower_panel_01", "f2_cyn_living_door_panel_01", "f2_cyn_living_kitchen_controls_01", "f2_hall_clean_changing_machine_panel_01", "f2_hall_clean_door_panel_01", "f2_med_airlock_air_jets_01", "f2_med_airlock_air_jets_02", "f2_med_airlock_door_panel_01", "f2_med_airlock_door_panel_02", "f2_med_airlock_panel_01", "f2_medical_autoclave_panel_01", "f2_medical_chair_control_01", "f2_medical_monitor_screen_01", "f2_stair_2_door_panel_01", "f2_workshop_door_panel_01", "f2_workshop_suiting_machine_panel_01", "f2_your_room_bed_panels_01", "f2_your_room_door_panel_01", "f2_workshop_command_console_01", "f2_workshop_omni_console_01", "f2_cinni_airlock_air_jets_01", "f2_hall_clean_air_jets_03", "f2_hall_clean_panel_02", "f2_your_room_light_control_02"]
## the same, only these materials of an object: the shoes in the closets
const SMOOTH_IN := {
	"f2_your_room_plant_01": ["f2_rt_thing", "f2_rt_glow", "f2_cy_thing", "f2_pal_matte"],
	"f2_your_room_inside_closet_things_01": ["f2_pal_gloss", "f2_lining", "f2_pal_satin", "f2_fab_grey"],
	"f2_cyn_wardrobe_boot_rack_01": ["f2_pal_gloss", "f2_pal_satin", "f2_lining", "f2_fab_cream", "f2_leather"],
	"f2_cyn_wardrobe_open_wardrobe_01": ["f2_pal_gloss", "f2_pal_satin", "f2_lining", "f2_fab_cream", "f2_fab_grey", "f2_leather"],
	"f2_cinni_room_inside_wardrobe_rail_01": ["f2_pal_satin", "f2_fab_grey"],
}

func _dress(mi: MeshInstance3D) -> void:
	var title := String(mi.name)
	var extras: Dictionary = mi.get_meta("extras", {})
	var page: String = data.pages.get(title, "")
	var shell := title.begins_with("sh_")
	if title.begins_with("f1_yard_"):                 # the exhaust on the yard wall: real light, and seen for as long as the wall is
		shell = true
		mi.owner = null
		mi.reparent($shell)
	mi.layers = SHELL if shell and int(extras.get("indoors", 0)) != 1 else INDOORS
	if ["f3_training_pony_boots", "f3_training_armbinder", "f3_training_silver_boot", "f3_training_silver_helmet_01"].any(title.begins_with):
		mi.layers |= SHINY
	# only the shell stands in the sun's way
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if mi.layers == INDOORS or not extras.get("cast_shadow", true) or "snow" in title or "letters" in title else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for i in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
		if m == null:
			continue
		var n := m.resource_name
		if n.begins_with("lib_glass_") and n != "lib_glass_black" and n != "lib_glass_oneway_out":
			mi.set_surface_override_material(i, _pane(n, title))
			if title.begins_with("sh_ext") or title.begins_with("sh_door"):
				mi.layers = PANES
		elif n == "sh_frost":
			_frost(mi)
		elif n == "f2_smoke":
			continue
		elif n != "lib_mirror":
			var finish := "cloth" if SMOOTH.any(title.begins_with) or (title == "f3_training_suiting_machine_inside_01" and n == "f3_latex_silver") or n in SMOOTH_IN.get(title, []) else ""
			if (title == "f2_your_room_plant_01" and n == "f2_tuft") or (title in ["f2_your_room_bed_01", "f2_cyn_wardrobe_things_01"] and n == "f2_fab_white"):
				finish = "cloth"
			elif title.begins_with("f2_cyn_living_"):
				if n == "f2_pal_matte" and (title.ends_with("decor_02") or title.contains("cupboard_door")):
					finish = "paint"
				elif n == "f2_pal_satin" and title.contains("cupboard_door"):
					finish = "swing"
				elif n == "f2_pal_metal" and title.contains("inside_high_cupboard"):
					finish = "wire"
			mi.set_surface_override_material(i, _matt(m, page, finish))


## The frost's two pictures lie one above the other in one texture, dense at the foot and clear at the top: at the very edge, and further off already
## before it, the dense foot of the other one shines through as a white line. So each pane ends a little below, where its picture is still clear.
func _frost(mi: MeshInstance3D) -> void:
	const CUT := 0.06
	var a := mi.mesh.surface_get_arrays(0)
	var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var foot := mi.mesh.get_aabb().position.y
	for i in at.size():
		if at[i].y > foot + 0.1:
			at[i].y = lerpf(at[i].y, foot, CUT)
			uv[i].y += 0.5 * CUT
	a[Mesh.ARRAY_VERTEX] = at
	a[Mesh.ARRAY_TEX_UV] = uv
	var cut := ArrayMesh.new()
	cut.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	cut.surface_set_material(0, mi.mesh.surface_get_material(0))
	mi.mesh = cut


## The files bring the same library textures (floor_01_lib_...) and the same suits (suits_f1_...): the first one serves all.
var _same := {}
func _once(t: Texture2D) -> Texture2D:
	if t == null:
		return t
	var file := t.resource_path.get_file()
	var key := file.substr(8) if file.begins_with("suits_f") else file.get_slice("_lib_", 1) if file.contains("_lib_") else ""
	if key == "":
		return t
	if not _same.has(key):
		_same[key] = t
	return _same[key]


func _matt(m: BaseMaterial3D, page: String, finish: String) -> ShaderMaterial:
	var key := "%s|%s|%d" % [m.resource_name, page, m.get_instance_id()] + finish
	if _mats.has(key):
		return _mats[key]
	m.albedo_texture = _once(m.albedo_texture)
	m.roughness_texture = _once(m.roughness_texture)
	m.metallic_texture = _once(m.metallic_texture)
	m.normal_texture = _once(m.normal_texture)
	var s := ShaderMaterial.new()
	s.resource_name = m.resource_name
	s.shader = _shader(m.cull_mode == BaseMaterial3D.CULL_DISABLED, m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED, m.clearcoat_enabled, m.resource_name in ["su_visor", "f2_visor", "f3_visor", "f2_table_glass", "f2_cy_glass"], page.begins_with("o"), page.begins_with("in"), m.albedo_texture != null and m.albedo_texture.get_format() == Image.FORMAT_L8, finish)
	var p := {"albedo": m.albedo_color, "albedo_tex": m.albedo_texture, "roughness": m.roughness, "metallic": m.metallic, "specular": m.metallic_specular,
			"orm_tex": m.roughness_texture, "uv_scale": m.uv1_scale, "uv_offset": m.uv1_offset}
	if m.resource_name == "f2_cy_glass" and m.resource_path.contains("floor_02_rooms"):      # half a mirror in Cycles; the room's probe would stand on the jars as a pale cone
		p.metallic = 0.0
	if m.normal_enabled:
		p.merge({"normal_tex": m.normal_texture, "normal_scale": m.normal_scale})
	if m.emission_enabled:
		p.merge({"emission": m.emission, "emission_tex": m.emission_texture, "glow": m.emission_energy_multiplier})
	if m.clearcoat_enabled:
		p.merge({"clearcoat": m.clearcoat, "clearcoat_roughness": m.clearcoat_roughness})
	if page != "":
		p.merge(_page(page))
	for k: String in p:
		if p[k] != null:
			s.set_shader_parameter(k, p[k])
	if m.resource_name == "lib_snow":                 # its strips on the sills are too thin for texels of their own; they would show the light of whatever lies beside them in the map
		s.set_meta("no_lamp", true)
	if m.resource_name == "f2_mood":
		_mood.append(s)
	_mats[key] = s
	return s


const SOFT := """varying vec3 cloth_lamp;
varying vec3 cloth_day;
void vertex() {
	cloth_lamp = textureLod(lm_lamp, UV2, 0.0).rgb;
	cloth_day = textureLod(lm_day, UV2, 0.0).rgb;
}"""
const AJAR_MAPS := """instance uniform float ajar = 0.0;
uniform sampler2D lm_lamp_open : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D lm_day_open : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D lm_lamp_dir_open : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D lm_day_dir_open : filter_linear, repeat_disable, hint_default_black;"""
const AJAR := """a = mix(a, textureLod(lm_lamp_open, at, 0.0).rgb * lamp * clamp(1.0 + dot((textureLod(lm_lamp_dir_open, at, 0.0).rgb - 0.50196) * 4.0, turn), 0.1, 2.5), ajar);
	b = mix(b, textureLod(lm_day_open, at, 0.0).rgb * day * clamp(1.0 + dot((textureLod(lm_day_dir_open, at, 0.0).rgb - 0.50196) * 4.0, turn), 0.1, 2.5), ajar);"""
const LUM := "dot(textureLod(lm_lamp, at, 0.0).rgb, vec3(0.3, 0.59, 0.11))"
var _shaders := {}
func _shader(two_sided: bool, cut_out: bool, coat: bool, see_through: bool, front: bool, inside: bool, grey: bool, finish: String) -> Shader:
	var key := [two_sided, cut_out, coat, see_through, front, inside, grey, finish]
	if not _shaders.has(key):
		var sh := Shader.new()
		var code: String = (load(_dir.path_join("shaders/house.gdshader")) as Shader).code
		if two_sided:
			code = code.replace("//RENDER_MODE", "render_mode cull_disabled;")
		if cut_out:
			code = code.replace("//SCISSOR", "ALPHA = col.a;" if see_through else "ALPHA = col.a;\n\tALPHA_SCISSOR_THRESHOLD = 0.5;")
		if front:                           # what opens has two sets of light, shut and open
			code = code.replace("//AJAR_MAPS", AJAR_MAPS).replace("//AJAR", AJAR)
			code = code.replace("//INSIDE", "open_room = mix(0.2, 1.0, smoothstep(0.0, 0.015, %s));" % LUM)         # no light at all while shut: the face towards the cupboard
		if inside:
			code = code.replace("//INSIDE", "open_room = mix(0.15, 1.0, smoothstep(0.03, 0.15, %s));" % ("dot(cloth_lamp, vec3(0.3, 0.59, 0.11))" if finish == "cloth" else LUM))
		if grey:                            # the engine reads a picture with a single channel as it is, without turning sRGB into light
			code = code.replace("texture(albedo_tex, uv) *", "vec4(vec3(from_srgb(texture(albedo_tex, uv).r)), 1.0) *").replace("void fragment", "float from_srgb(float x) { return x * (x * (x * 0.305306 + 0.682171) + 0.012523); }\n\nvoid fragment")
		if coat:
			code = code.replace("//CLEARCOAT", "CLEARCOAT = clearcoat;\n\tCLEARCOAT_ROUGHNESS = clearcoat_roughness;")
		if finish == "cloth":
			# soft_light.py picks one sample per vertex on the thin overlapping surfaces. At a pixel only grazed by a triangle the light is drawn out beyond its corners and may fall below nothing: a black dot.
			code = code.replace("//SOFT", SOFT).replace("//FABRIC", "a = max(cloth_lamp, vec3(0.0)) * lamp; b = max(cloth_day, vec3(0.0)) * day;")
		elif finish == "swing" and front:
			# As the door turns edge-on, the room probe reflects the ceiling across the entire panel.
			code = code.replace("//FINISH", "SPECULAR *= 1.0 - ajar; ROUGHNESS = mix(ROUGHNESS, 1.0, ajar);")
		elif finish == "paint":
			code = code.replace("//FINISH", "SPECULAR = 0.0; ROUGHNESS = 1.0;")
		elif finish == "wire":
			# A dark metal needs a diffuse share where the cupboard excludes the room probe.
			code = code.replace("//FINISH", "ALBEDO *= 4.0; METALLIC = 0.35; SPECULAR = 0.12; ROUGHNESS = 0.8;")
		sh.code = code
		_shaders[key] = sh
	return _shaders[key]


func _pane(kind: String, title: String) -> ShaderMaterial:
	var where := "" 
	if title.begins_with("sh_ext_glass_"):
		where = title.substr(13, 4)
	elif title.begins_with("sh_ext") or title.begins_with("sh_door"):
		where = "door"
	var key := "%s|%s" % [kind, where]
	if _mats.has(key):
		return _mats[key]
	var s := ShaderMaterial.new()
	s.shader = load(_dir.path_join("shaders/glass.gdshader"))
	s.set_shader_parameter("milky", 1.0 if kind == "lib_glass_frosted" else 0.0)
	s.set_shader_parameter("body", 0.24 if kind == "lib_glass_oneway_in" else 0.05)
	s.set_shader_parameter("window", where != "")
	s.set_meta("room", ROOM_GLOW.get(where, Vector3(0.3, 0.27, 0.24)))
	_mats[key] = s
	_panes.append(s)
	return s


## What the rings or the frames in the cage take from the floor's light (work/lm_cage.py): a dark film on the floor that comes and goes with them.
func _cage_shadows() -> void:
	for choice: String in ["rings", "frames"]:
		var q := MeshInstance3D.new()
		q.name = "cage_shadow_" + choice
		q.mesh = PlaneMesh.new()
		(q.mesh as PlaneMesh).size = Vector2(3.8, 4.0)
		q.position = plan(21.0, 10.0, 6.903)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color.BLACK
		m.albedo_texture = load(_dir.path_join("light/shadow_%s.png" % choice))
		m.disable_fog = true
		_films.append(m)
		q.material_override = m
		q.layers = INDOORS
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.set_meta("extras", {"cycle_show": "f3_cage:" + choice})
		$floor_03.add_child(q)


# ---------------------------------------------------------------- cupboards, fridges, drawers

var _fronts: Array[Node3D] = []    # doors and drawers of the kitchens and the closet
var _contents := {}                  # contents -> the fronts before them; drawn only while one of these is not quite shut

func _cupboards() -> void:
	var boxes := {}
	var things: Array[MeshInstance3D] = []
	for mi: MeshInstance3D in $floor_02.find_children("*", "MeshInstance3D", true, false):
		if String(data.pages.get(String(mi.name), "")).begins_with("o"):
			_fronts.append(mi)
			boxes[mi] = (mi.global_transform * mi.get_aabb()).grow(0.12)
		elif String(mi.name).contains("_inside_"):
			things.append(mi)
	for c in things:
		var b := c.global_transform * c.get_aabb()
		_contents[c] = _fronts.filter(func(f: Node3D) -> bool: return (boxes[f] as AABB).intersects(b))
		c.visible = (_contents[c] as Array).is_empty()


func _ajar() -> void:
	for f in _fronts:
		var at: float = f.get_meta("use_at", 0.0)
		if at != f.get_meta("lit_at", 0.0):
			f.set_meta("lit_at", at)
			(f as MeshInstance3D).set_instance_shader_parameter("ajar", smoothstep(0.0, 1.0, at))
			for c: Node3D in _contents:
				if f in _contents[c]:
					c.visible = (_contents[c] as Array).any(func(x: Node3D) -> bool: return x.get_meta("use_at", 0.0) > 0.0)


# ---------------------------------------------------------------- reflections

## One probe per room. The engine draws one side of one probe per frame, and only of probes in view: right after loading and after a change of the
## light a tiny camera above the house, that sees nothing but the probes, gets them all drawn (about 5 s), so that no room has to catch up later.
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
	c.size = 32.0
	c.far = 40.0
	c.cull_mask = PROBES
	_overview.add_child(c)
	add_child(_overview)
	c.global_transform = global_transform * Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), plan(12, 10, 20))
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(300, 300)
	ground.position = plan(12, 10, -0.15)
	ground.layers = FOR_PROBES
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_snow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ground.material_override = _snow
	add_child(ground)
	_lamp_cards()
	for r: Dictionary in data.rooms:
		var b: Array = r.box
		var p := ReflectionProbe.new()
		p.name = "probe_" + r.id
		const WALL := 0.075                    # up to the middle of the partition walls, and past the finish
		var lo := plan(b[0], b[1], b[2]) + Vector3(-WALL, -0.1, WALL)
		var hi := plan(b[3], b[4], b[5]) + Vector3(WALL, 0.1, -WALL)
		p.size = (hi - lo).abs()
		p.position = (hi + lo) / 2.0
		p.origin_offset = plan(r.probe[0], r.probe[1], b[2] + 1.55) - p.position
		p.box_projection = true
		p.interior = false                      # the sky behind the windows is the brightest thing many floors and leathers reflect
		p.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		p.blend_distance = 0.04
		p.max_distance = 26.0
		p.layers = PROBES
		p.cull_mask = INDOORS | SHELL | FOR_PROBES
		p.reflection_mask = INDOORS | SHELL
		p.add_to_group("room_probes")
		add_child(p, true)                      # not below its floor: a hidden probe forgets its picture


## The baked lamps leave no shine of their own on floors and leather; as bright cards that only the probes see they do, and cost nothing while playing.
func _lamp_cards() -> void:
	var quads: Array[Transform3D] = []
	var colours: Array[Color] = []
	for l: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(_dir.path_join("lamps.json"))):
		var z := plan(l.n[0], l.n[1], l.n[2])
		var x := plan(l.x[0], l.x[1], l.x[2])
		var y := z.cross(x)
		var at := plan(l.p[0], l.p[1], l.p[2])
		var c := Color(l.c[0], l.c[1], l.c[2]) * 0.6      # by eye: a probe shows them a little too large and never hidden
		# a lamp right beside the probe would fill half its picture: no larger than from FAR away
		const FAR := 3.0
		for r: Dictionary in data.rooms:
			var b: Array = r.box
			if l.p[0] > b[0] and l.p[0] < b[3] and l.p[1] > b[1] and l.p[1] < b[4] and l.p[2] > b[2] and l.p[2] < b[5] + 0.4:
				var near := minf(1.0, at.distance_to(plan(r.probe[0], r.probe[1], b[2] + 1.55)) / FAR)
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


# ---------------------------------------------------------------- mirrors: up to LIVE_MIRRORS in view get a camera behind the glass

func _find_mirrors() -> void:
	for d: Dictionary in data.mirrors:
		var mi := find_child(d.node, true, false) as MeshInstance3D
		var n := Vector3(d.n[0], d.n[1], d.n[2])
		var x := Vector3.UP.cross(-n).normalized()
		var m := ShaderMaterial.new()
		m.shader = load(_dir.path_join("shaders/mirror.gdshader"))
		m.set_shader_parameter("right", x)
		m.set_shader_parameter("up", (-n).cross(x))
		m.set_shader_parameter("size", Vector2(d.w, d.h))
		for r: Dictionary in data.rooms:
			var b: Array = r.box
			if d.at[0] > b[0] - 0.2 and d.at[0] < b[3] + 0.2 and -d.at[2] > b[1] - 0.2 and -d.at[2] < b[4] + 0.2 and d.at[1] > b[2] and d.at[1] < b[5]:
				m.set_shader_parameter("floor_y", to_global(Vector3(0, b[2], 0)).y)
				m.set_shader_parameter("ceiling_y", to_global(Vector3(0, b[5] - 0.28, 0)).y)     # the box ends in the slab above
		for i in mi.mesh.get_surface_count():
			if mi.mesh.surface_get_material(i).resource_name == "lib_mirror":
				mi.set_surface_override_material(i, m)
		_mirrors.append({"mat": m, "n": n, "x": x, "at": Vector3(d.at[0], d.at[1], d.at[2]), "w": float(d.w), "h": float(d.h), "node": mi, "view": -1})
	for i in LIVE_MIRRORS:
		var v := SubViewport.new()
		v.use_hdr_2d = true
		v.msaa_3d = Viewport.MSAA_4X
		v.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED
		v.positional_shadow_atlas_size = 0
		var c := Camera3D.new()
		v.add_child(c)
		add_child(v)
		_views.append({"port": v, "cam": c})


var mirror_detail := 1.0           ## of the mirrors' pictures; 0: none, they show the room's probe
var _given_back := false

## Far from the house nobody needs the memory of the pictures (100 MB). On the way back it is there again long before the first mirror.
func _hold_pictures(p: Vector3) -> void:
	var far := p.distance_to(p.clamp(Vector3(0, 0, -20), Vector3(24, 10, 0)))
	if warm == 0 and far > 40.0 and not _given_back:
		_given_back = true
		for v in _views:
			v.port.size = Vector2i(16, 16)
	elif far < 30.0 and _given_back:
		_given_back = false
		_views[0].port.size = Vector2i(832, 1120)


func _mirror_views(cam: Camera3D) -> void:
	var eye := to_local(cam.global_position)
	var best := []
	for m in _mirrors:
		var d: Vector3 = eye - m.at
		var deep: float = d.dot(m.n)
		if mirror_detail == 0.0 or deep < 0.02 or d.length() > MIRROR_REACH or not (m.node as Node3D).is_visible_in_tree() or not _in_view(cam, m):
			continue
		best.append([d.length(), m, deep])
	best.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	best.resize(mini(best.size(), LIVE_MIRRORS))
	for m in _mirrors:
		if not best.any(func(b: Array) -> bool: return b[1] == m):
			(m.mat as ShaderMaterial).set_shader_parameter("live", false)
	for i in LIVE_MIRRORS:
		var port: SubViewport = _views[i].port
		if i >= best.size():
			port.render_target_update_mode = SubViewport.UPDATE_DISABLED
			continue
		var m: Dictionary = best[i][1]
		var deep: float = best[i][2]
		var density := clampf(700.0 / maxf(best[i][0], 0.4), 120.0, 900.0) * mirror_detail * get_viewport().get_visible_rect().size.y / 1080.0      # dots per metre that the screen can show
		var dots := Vector2i(Vector2(m.w, m.h) * density / 32.0) * 32 + Vector2i(32, 32)
		if port.size != dots:
			port.size = dots.min(Vector2i(2048, 1440))
		var c: Camera3D = _views[i].cam
		if _mirror_env == null:
			_mirror_env = _plain_environment()
		c.environment = _mirror_env
		var back: Vector3 = eye - m.n * deep * 2.0                                # the eye behind the glass
		var up: Vector3 = (-m.n).cross(m.x)
		c.global_transform = global_transform * Transform3D(Basis(m.x, up, -m.n), back)
		var to: Vector3 = m.at - back
		c.keep_aspect = Camera3D.KEEP_HEIGHT
		c.set_frustum(m.h * 1.0, Vector2(to.dot(m.x), to.dot(up)), maxf(deep, 0.02), 60.0)
		port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var wide: float = m.h * port.size.x / port.size.y                       # what the camera really covers across
		var s: ShaderMaterial = m.mat
		s.set_shader_parameter("size", Vector2(wide, m.h))
		s.set_shader_parameter("centre", to_global(m.at))
		s.set_shader_parameter("eye", cam.global_position)
		s.set_shader_parameter("picture", port.get_texture())
		s.set_shader_parameter("live", true)


## in the picture, and not wholly behind a wall
func _in_view(cam: Camera3D, m: Dictionary) -> bool:
	var corners := [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5)].map(func(q: Vector2) -> Vector3: return to_global(m.at + m.x * q.x * m.w + (-m.n).cross(m.x) * q.y * m.h))
	if cam.get_frustum().any(func(side: Plane) -> bool: return corners.all(func(c: Vector3) -> bool: return side.distance_to(c) > 0.1)):
		return false                                                         # the whole glass lies beside the picture
	var space := get_world_3d().direct_space_state
	var seen := false
	for q: Vector2 in [Vector2.ZERO, Vector2(-0.45, 0.3), Vector2(0.45, 0.3), Vector2(-0.45, -0.3), Vector2(0.45, -0.3), Vector2(-0.2, 0), Vector2(0.2, 0)]:
		var p := to_global(m.at + m.x * q.x * m.w + (-m.n).cross(m.x) * q.y * m.h + m.n * 0.12)
		if cam.is_position_in_frustum(p) or (m.at - to_local(cam.global_position)).length() < 1.5:
			var ray := PhysicsRayQueryParameters3D.create(cam.global_position, p)
			var player := get_tree().get_first_node_in_group("player") as CollisionObject3D
			if player:
				ray.exclude = [player.get_rid()]
			if space.intersect_ray(ray).is_empty():
				seen = true
				break
	return seen


## the world's environment without the parts that belong to the final picture; that is made once, by the main camera
func _plain_environment() -> Environment:
	var world := get_world_3d().environment
	if world == null:
		return null
	var e := world.duplicate() as Environment
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.tonemap_exposure = 1.0
	e.glow_enabled = false
	e.ssao_enabled = false
	e.ssr_enabled = false
	e.ssil_enabled = false
	return e


# ---------------------------------------------------------------- what is drawn

func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var p := to_local(cam.global_position)
	var at := Vector3(p.x, -p.z, p.y)                                               # plan
	var inside := at.x > 0.1 and at.x < 23.9 and at.y > 0.1 and at.y < 19.9 and at.z > -0.5 and at.z < 10.2
	if inside != _inside:
		_inside = inside
		for s in _panes:
			s.set_shader_parameter("indoors", inside)
	var near := AABB(Vector3.ZERO, Vector3(24, 11, 20)).grow(90.0).has_point(Vector3(p.x, p.y, -p.z))
	var stair_1 := at.x > 11.9 and at.x < 15.2 and at.y > 4.4 and at.y < 12.1
	var stair_2 := at.x > 12.1 and at.x < 15.2 and at.y > 12.9
	floors[1].visible = near and (not inside or at.z < 3.5 or (stair_1 and at.z < 6.7))
	floors[2].visible = near and (not inside or (at.z >= 3.4 and at.z < 6.75) or (at.z < 3.5 and at.x > 10.3 and stair_1) or (stair_2 and at.z > 6.7) or _panel_open(at))
	floors[3].visible = inside and (at.z >= 6.6 or (stair_2 and at.z > 3.5))
	if warm > 0:
		warm -= 1
		for f in floors:
			f.visible = true
		if warm == 0:
			_overview.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_ajar()
	_hold_pictures(p)
	_mirror_views(cam)


func _panel_open(at: Vector3) -> bool:
	return at.z < 3.5 and at.y < 10.4 and _panel != null and _panel.get_meta("use_at", 0.0) > 0.0

@onready var _panel: Node3D = find_child("sh_slide_hidden_panel", true, false)


# ---------------------------------------------------------------- the roof

const VENTS := [Vector2(7.9, 15.9), Vector2(10.9, 3.9), Vector2(14.9, 2.6), Vector2(16.3, 14.9)]
const FOOT := 0.03                 # so deep one sinks into the snow

## Up there one walks on the snow as it lies. The way down is the outer hatch; the way up hangs on f3_stair_2_hatch_01 itself (floor_03/work/hatch.py).
func _roof() -> void:
	var snow := $shell.find_child("sh_snow_roof", true, false) as MeshInstance3D
	var ground := CollisionShape3D.new()
	ground.shape = snow.mesh.create_trimesh_shape()
	_solid("roof_snow", [ground], to_local(snow.global_position) - Vector3(0, FOOT, 0))
	_solid("roof_vents", VENTS.map(func(v: Vector2) -> CollisionShape3D: return _box(plan(v.x - 0.1, v.y - 0.1, 10.4), plan(v.x + 0.1, v.y + 0.1, 11.2))))
	# the lid with its snow, and the three sides of the railing: one looks at the lid through it
	_solid("roof_hatch", [_box(plan(13.91, 13.06, 10.4), plan(14.99, 14.14, 10.86)), _box(plan(13.69, 12.99, 10.4), plan(13.75, 14.35, 11.53)),
			_box(plan(15.15, 12.99, 10.4), plan(15.21, 14.35, 11.53)), _box(plan(13.69, 14.29, 10.4), plan(15.21, 14.35, 11.53))]).set_meta("extras",
			{"go_to": [14.45, 13.6, 6.93, 14.45, 17.2, 8.2], "use_hint": "down through the hatch"})


func _box(a: Vector3, b: Vector3) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = (b - a).abs()
	c.position = (a + b) / 2.0
	return c


func _solid(title: String, shapes: Array, at := Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = title
	body.position = at
	for c: CollisionShape3D in shapes:
		body.add_child(c)
	add_child(body)
	return body


# ---------------------------------------------------------------- lamps out of doors

func _lamps_outside() -> void:
	for node: Node3D in $shell.find_children("light_ext_lantern*", "Node3D", true, false):
		var l := OmniLight3D.new()
		l.omni_range = 7.0
		l.omni_attenuation = 1.4
		l.light_color = Color(1.0, 0.66, 0.36).linear_to_srgb()
		l.light_size = 0.08
		l.light_specular = 0.2
		_out(l, 2.2)
		node.add_child(l)
	# the shop's light on the pavement
	for x: Array in [[2.95, 4.6], [7.95, 4.8], [15.95, 4.6], [20.95, 4.8]]:
		var s := SpotLight3D.new()
		s.position = plan(x[0], 0.9, 2.3)
		s.rotation = Vector3(deg_to_rad(-38), 0, 0)
		s.spot_range = 9.0
		s.spot_angle = 62.0
		s.spot_angle_attenuation = 0.8
		s.light_color = Color(1.0, 0.78, 0.55).linear_to_srgb()
		s.light_specular = 0.0
		_out(s, 1.6)
		add_child(s)


## The maps hold the light on the latex, but not the lamp's highlight; this one gives next to nothing else.
func _rack_shine() -> void:
	_shine.position = plan(16.25, 16.3, 9.45)
	_shine.omni_range = 2.6
	_shine.light_size = 0.03
	_shine.light_color = Color(1.0, 0.8, 0.6).linear_to_srgb()
	_shine.light_energy = 0.08
	_shine.light_specular = 12.0
	_shine.light_cull_mask = SHINY
	_shine.distance_fade_enabled = true
	_shine.distance_fade_begin = 12.0
	add_child(_shine)


## shines on everything but the house itself: that has this light in its maps
func _out(l: Light3D, energy: float) -> void:
	l.light_cull_mask = 0xFFFFF & ~(INDOORS | SHELL | PANES | SHINY)
	l.set_meta("dusk_energy", energy)
	l.distance_fade_enabled = true
	l.distance_fade_begin = 60.0
	_outside.append(l)


# ---------------------------------------------------------------- settings

func set_dusk(on: bool) -> void:
	dusk = on
	_apply()


func set_lights(on: bool) -> void:
	lights = on
	_apply()


## everything that hangs on day or dusk and on the lamps, always from both, so that the order of the switches does not matter
func _apply() -> void:
	if data.is_empty():
		return
	var sky := DAY_AT_DUSK if dusk else Vector3.ONE
	for m: ShaderMaterial in _mats.values():
		m.set_shader_parameter("day", sky)
		m.set_shader_parameter("lamp", 1.0 if lights and not m.has_meta("no_lamp") else 0.0)
		m.set_shader_parameter("dim", Vector3.ZERO if lights else DIM if dusk else DIM_BY_DAY)
		m.set_shader_parameter("eye", Vector2(1, 0) if lights else EYE_AT_DUSK if dusk else EYE_BY_DAY)
		if m.resource_name in LAMPS:
			m.set_shader_parameter("lamps_out", 0 if lights else {"f2_glow": 2, "f2_rt_glow": 3}.get(m.resource_name, 1))
	for s in _panes:
		s.set_shader_parameter("beyond", Vector3(0.70, 0.72, 0.78) * sky)
		s.set_shader_parameter("room", s.get_meta("room") if lights else sky * 0.05)
	for m in _mirrors:
		(m.mat as ShaderMaterial).set_shader_parameter("light", Vector3.ONE if lights else sky * (0.15 if dusk else 0.4))
	for m in _films:
		m.albedo_color.a = 1.0 if lights else 0.0
	_cards.visible = lights
	_shine.visible = lights
	for l in _outside:
		l.visible = lights
		l.light_energy = float(l.get_meta("dusk_energy")) * (1.0 if dusk else 0.12)
	_snow.albedo_color = Color(0.50 * sky.x, 0.52 * sky.y, 0.57 * sky.z).linear_to_srgb()
	_mirror_env = null
	_refresh_probes()


func set_auburn(on: bool) -> void:
	auburn = on
	if data.is_empty() or not _pages.has("yr_0"):
		return
	for page: String in _pages:
		if not page.begins_with("yr_"):
			continue
		var file := _dir.path_join("light/%s_mood.res" % page)
		var map: Texture2D = load(file) if on and ResourceLoader.exists(file) else _pages[page].get("lm_lamp")
		for key: String in _mats:
			if key.contains("|%s|" % page):
				(_mats[key] as ShaderMaterial).set_shader_parameter("lm_lamp", map)
	for m in _mood:
		m.set_shader_parameter("emission", (Color(0.60, 0.16, 0.04) if on else Color(0.36, 0.09, 1.0)).linear_to_srgb())
	_refresh_probes()
