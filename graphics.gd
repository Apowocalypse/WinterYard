extends Node
## What the Graphics page of the menu switches: window, resolution, frames per second, and the quality of the picture.
## Saved in the menu's file, section "graphics": the preset, and beside it only the options that were changed one by one.
## A saved value that this computer or this version does not know counts as not saved.

const PRESETS := ["Low", "Medium", "High"]          # High is the full picture, and what a first start has
const WINDOWS := {"Windowed": DisplayServer.WINDOW_MODE_WINDOWED, "Borderless": DisplayServer.WINDOW_MODE_FULLSCREEN, "Full screen": DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN}
const SHARES := [0.5, 0.625, 0.75, 0.85, 1.0]       # of the screen, for a window: 1280 x 720, 1600 x 900, 1920 x 1080, 2176 x 1224, 2560 x 1440
const EVEN := [30, 60]                              # with these every picture shows the same number of the physics' 60 steps
const FADE := 1.0                                   # seconds for the contact shading at a door

## One line for each option: its key in the file, its name on the page, its levels with what `does` gets for them, and the level in Low, Medium and High.
## start: it only changes at the next start.
var table: Array[Dictionary] = [
	{"key": "scale", "name": "3D resolution", "levels": {"50 %": 0.5, "63 %": 0.625, "75 %": 0.75, "85 %": 0.85, "100 %": 1.0}, "presets": ["75 %", "100 %", "100 %"], "does": _scaling},
	{"key": "smoothing", "name": "Edge smoothing", "levels": {"Off": [0, 0], "FXAA": [0, 1], "SMAA": [0, 2], "MSAA 2x": [1, 0], "MSAA 2x + FXAA": [1, 1], "MSAA 4x": [2, 0], "FSR 2 (softer)": [0, 0, true]}, "presets": ["FXAA", "MSAA 2x + FXAA", "MSAA 2x + FXAA"], "does": _smoothing},
	{"key": "shading", "name": "Contact shading", "levels": {"Off": 0, "Indoors only": 1, "Everywhere": 2}, "presets": ["Off", "Indoors only", "Everywhere"], "does": _shading},
	{"key": "relief", "name": "Depth of tracks", "levels": {"Flat": [], "Close": [6, 4, 9.0, 5.0], "Full": [9, 5, 11.0, 7.0]}, "presets": ["Flat", "Close", "Full"], "does": _relief},
	{"key": "trees", "name": "Trees", "levels": {"Simple": [true, 0.7], "Soft needles": [true, 1.0], "Full": [false, 1.0]}, "presets": ["Simple", "Soft needles", "Full"], "does": _trees},
	{"key": "tree_shadows", "name": "Tree shadows", "levels": {"Off": 0.0, "Near": 25.0, "Full": 58.0}, "presets": ["Near", "Full", "Full"], "does": _tree_shadows},
	{"key": "sun", "name": "Sun shadows", "levels": {"Off": [], "Low": [1024, 24.0, 0], "Middle": [2048, 35.0, 1], "Full": [4096, 55.0, 1]}, "presets": ["Low", "Middle", "Full"], "does": _sun},
	{"key": "lamps", "name": "Lamp shadows", "levels": {"Off": 0.0, "Near": 8.0, "Full": INF}, "presets": ["Near", "Full", "Full"], "does": _lamps},
	{"key": "mirrors", "name": "Mirrors", "levels": {"Off": 0.0, "Half": 0.5, "Full": 1.0}, "presets": ["Off", "Half", "Full"], "does": _mirrors},
	{"key": "highlights", "name": "Shine on the stable's floor", "levels": {"Off": 0, "Fewer lamps": 1, "Full": 2}, "presets": ["Fewer lamps", "Fewer lamps", "Full"], "does": _highlights},
	{"key": "glow", "name": "Glow", "levels": {"Off": false, "On": true}, "presets": ["On", "On", "On"], "does": _glow},
	{"key": "reflections", "name": "Room reflections", "levels": {"Half": 128, "Full": 256}, "presets": ["Half", "Half", "Full"], "does": _reflections, "start": true, "note": "at the next start"},
]

var top := 0                         # frames per second, 0 = no limit; map.gd obeys it
var map: Node3D
var _menu: Node
var _cfg: ConfigFile
var _env: Environment
var _own_shading := 0.0              # its strength in the full picture
var _indoors := false                # contact shading only in the buildings
var _amount := 0.0
var _eye := Vector3.INF
var _leaves := {}                    # material of needles and leaves -> its two shaders [full, soft]
var _snow := {}                      # shader of the ground -> its own code
var _lanterns := {}                  # lamp with a shadow -> its own fading [on, begin, shadow, length]
var _temporal := false


# ---------------------------------------------------------------- start

## Before anything of the map is in the tree.
func begin(menu: Node, cfg: ConfigFile) -> void:
	_menu = menu
	_cfg = cfg
	if carry_over(cfg):
		menu._save()
	show_window()
	for o in table:
		if o.has("start"):
			_do(o)


## The switch "Limit to 60 fps", which this page replaces, once.
func carry_over(cfg: ConfigFile) -> bool:
	if not cfg.has_section_key("menu", "limit_fps"):
		return false
	var old: Variant = cfg.get_value("menu", "limit_fps")
	if old is bool and not cfg.has_section_key("graphics", "fps"):
		cfg.set_value("graphics", "fps", 60 if old else 0)
	cfg.erase_section_key("menu", "limit_fps")
	return true


func use(it: Node3D) -> void:
	map = it
	_env = map.yard.get_node("daylight/environment").environment
	_own_shading = _env.ssao_intensity
	apply()
	pace()


func apply() -> void:
	for o in table:
		if not o.has("start"):
			_do(o)


func _do(o: Dictionary) -> void:
	(o.does as Callable).call(o.levels[level(o)])


# ---------------------------------------------------------------- the table

func level(o: Dictionary) -> String:
	var v: Variant = _cfg.get_value("graphics", o.key, "")
	return v if v is String and o.levels.has(v) else o.presets[_base()]


func _base() -> int:
	var i := PRESETS.find(_cfg.get_value("graphics", "preset", "High"))
	return i if i >= 0 else PRESETS.size() - 1


func choose(o: Dictionary, v: String) -> void:
	_cfg.set_value("graphics", o.key, v)
	_menu._save()
	if not o.has("start"):
		_do(o)


func turn(o: Dictionary, by: int) -> void:
	choose(o, _next(o.levels.keys(), level(o), by))


func _next(all: Array, now: Variant, by: int) -> Variant:
	return all[posmod(all.find(now) + by, all.size())]


func preset() -> String:
	for i in PRESETS.size():
		if table.all(func(o: Dictionary) -> bool: return level(o) == o.presets[i]):
			return PRESETS[i]
	return "Custom"


func choose_preset(v: String) -> void:
	_cfg.set_value("graphics", "preset", v)
	for o in table:
		if _cfg.has_section_key("graphics", o.key):
			_cfg.erase_section_key("graphics", o.key)
	_menu._save()
	apply()


func reset() -> void:
	if _cfg.has_section("graphics"):
		_cfg.erase_section("graphics")
	_menu._save()
	apply()
	show_window()
	pace()


# ---------------------------------------------------------------- window and resolution

func window() -> String:
	var v: Variant = _cfg.get_value("graphics", "window", "")
	return v if v is String and WINDOWS.has(v) else "Borderless"


func is_full() -> bool:
	return window() != "Windowed"


func choose_window(v: String) -> void:
	_cfg.set_value("graphics", "window", v)
	if v != "Windowed":
		_cfg.set_value("graphics", "full", v)
	_menu._save()
	show_window()


func turn_window(by: int) -> void:
	choose_window(_next(WINDOWS.keys(), window(), by))


## F11
func switch_full() -> void:
	var v: Variant = _cfg.get_value("graphics", "full", "")
	choose_window("Windowed" if is_full() else v if v is String and WINDOWS.has(v) and v != "Windowed" else "Borderless")


func show_window() -> void:
	var w := _menu.get_window()
	if DisplayServer.window_get_mode() != WINDOWS[window()]:
		DisplayServer.window_set_mode(WINDOWS[window()])
	if not is_full():
		var room := _room()
		w.size = pixels(share())
		w.position = room.position + Vector2i((room.size.x - w.size.x) / 2, (room.size.y - w.size.y + _frame().y) / 2)


func screen() -> Vector2i:
	var s := DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
	return s if s.x > 0 else _menu.get_window().size


## the screen without the task bar
func _room() -> Rect2i:
	var r := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	return r if r.size.x > 0 else Rect2i(Vector2i.ZERO, screen())


## a window's title bar and edges
func _frame() -> Vector2i:
	var f := DisplayServer.window_get_size_with_decorations() - DisplayServer.window_get_size()
	return f if f.y > 0 else Vector2i(16, 40)


func pixels(of: float) -> Vector2i:
	return Vector2i((Vector2(screen()) * of / 2.0).round()) * 2


func shares() -> Array:
	var room := _room().size - _frame()
	return SHARES.filter(func(s: float) -> bool: return s == SHARES[0] or (pixels(s).x <= room.x and pixels(s).y <= room.y))


func share() -> float:
	var v: Variant = _cfg.get_value("graphics", "window_share", "")
	var want: float = v if v is float else 0.75
	var best: float = shares()[0]
	for s: float in shares():
		if absf(s - want) < absf(best - want):
			best = s
	return best


## In a window the resolution is the window's size. The other two leave the screen as it is, so there it is the size the world is drawn in,
## the same as the first line of the table; menu and texts keep the screen's.
func turn_resolution(by: int) -> void:
	if is_full():
		turn(table[0], by)
	else:
		_cfg.set_value("graphics", "window_share", _next(shares(), share(), by))
		_menu._save()
		show_window()


func resolution() -> String:
	var p: Vector2i = pixels(table[0].levels[level(table[0])]) if is_full() else _menu.get_window().size       # it may have been drawn larger by its edge
	return "%d x %d" % [p.x, p.y]


# ---------------------------------------------------------------- frames per second

func rates() -> Array:
	var most := roundi(DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen()))
	if most <= 1:
		most = 60                      # not known
	return range(30, most, 5) + [most, 0]


func choose_rate(v: int) -> void:
	_cfg.set_value("graphics", "fps", v)
	_menu._save()
	pace()


func pace() -> void:
	var v: Variant = _cfg.get_value("graphics", "fps", "")
	var want: int = v if v is int and v >= 0 else 60
	top = 0
	if want:
		for r: int in rates():
			if r <= maxi(want, 30):
				top = maxi(top, r)
	var sync := DisplayServer.VSYNC_ENABLED if top else DisplayServer.VSYNC_MAILBOX          # no limit, not even the screen's; and no torn pictures
	if DisplayServer.window_get_vsync_mode() != sync:
		DisplayServer.window_set_vsync_mode(sync)
	if map:
		_smooth(top not in EVEN)


## The body and the doors move in 60 steps a second. At a rate that does not fit, the camera is drawn between two steps (player.gd) and the doors move with the pictures (interact.gd); everything else moves with the pictures anyway.
## Never with Godot's own physics_interpolation: whatever is moved or shown while the map loads then stays at the origin.
func _smooth(on: bool) -> void:
	map.player.smooth = on
	get_node("/root/Interact").smooth = on
	Engine.physics_jitter_fix = 0.0 if on else 0.5


# ---------------------------------------------------------------- what the options do

func _shading(v: int) -> void:
	_indoors = v == 1
	_env.ssao_enabled = v == 2
	_env.ssao_intensity = _own_shading
	_eye = Vector3.INF


## Contact shading only in the buildings: at a door it comes and goes softly; put somewhere else it is there at once.
func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if not _indoors or map == null or cam == null:
		return
	var p := cam.global_position
	var want := float(map._in_house(p) or map._in_stable(p))
	_amount = want if p.distance_to(_eye) > 5.0 else move_toward(_amount, want, delta / FADE)
	_eye = p
	_env.ssao_intensity = _own_shading * _amount
	_env.ssao_enabled = _amount > 0.0 or map.house.warm > 0           # once at the start, or the first door has a jerk


## plain, or with FSR 2, which smooths the edges itself
func _scaling(v: float) -> void:
	var w := _menu.get_window()
	w.scaling_3d_scale = v
	w.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if _temporal else Viewport.SCALING_3D_MODE_BILINEAR


func _smoothing(v: Array) -> void:
	var w := _menu.get_window()
	w.msaa_3d = v[0]
	w.screen_space_aa = v[1]
	_temporal = v.size() > 2
	_scaling(w.scaling_3d_scale)


## [steps, halvings of the last one, metres at which the depth ends, up to which it is full]
func _relief(v: Array) -> void:
	if _snow.is_empty():
		for file in ["ground", "ground_spring", "ground_part", "ground_play", "snow_form"]:
			var sh := load("res://yard/shaders/%s.gdshader" % file) as Shader
			_snow[sh] = sh.code
	var head := "#define STEPS 1\n#define HALVINGS 1\n#define FLAT\n"
	if v:
		head = "#define STEPS %d\n#define HALVINGS %d\n#define DEPTH_ENDS %.1f\n#define DEPTH_FULL %.1f\n" % v
	for sh: Shader in _snow:
		var code: String = _snow[sh].replace("#include", head + "#include")
		if sh.code != code:
			sh.code = code


## [plain filter on needles and leaves, how far the finer trees reach]
func _trees(v: Array) -> void:
	var forest: Node3D = map.yard.forest
	if _leaves.is_empty() and v[0]:
		for m: ShaderMaterial in forest._mats.values():
			if m.shader.code.contains("ALPHA_SCISSOR"):
				var sh := Shader.new()
				sh.code = m.shader.code.replace("filter_linear_mipmap_anisotropic", "filter_linear_mipmap")
				_leaves[m] = [m.shader, sh]
	for m: ShaderMaterial in _leaves:
		m.shader = _leaves[m][int(v[0])]
	forest.lod_scale = v[1]
	forest._last_pos = Vector3.INF


func _tree_shadows(reach: float) -> void:
	map.yard.forest.shadow_reach = reach
	map.yard.forest._last_pos = Vector3.INF


## [dots of the map, metres, 1: a finer part close by]
func _sun(v: Array) -> void:
	var sun: DirectionalLight3D = map.yard.get_node("daylight/sun")
	sun.shadow_enabled = not v.is_empty()
	if v:
		sun.directional_shadow_max_distance = v[1]
		sun.directional_shadow_mode = v[2]
		RenderingServer.directional_shadow_atlas_set_size(v[0], true)


## Metres up to which a lamp throws shadows; they fade out over the last three. INF: as the lamp has it.
func _lamps(reach: float) -> void:
	const SOFT := 3.0
	if _lanterns.is_empty():
		var dusk: Array = map.yard._lights.filter(func(d: Dictionary) -> bool: return d.values[6]).map(func(d: Dictionary) -> Light3D: return d.node)
		for l: Light3D in map.find_children("*", "Light3D", true, false):
			if (l.shadow_enabled or l in dusk) and not l is DirectionalLight3D:
				_lanterns[l] = [l.distance_fade_enabled, l.distance_fade_begin, l.distance_fade_shadow, l.distance_fade_length]
	for l: Light3D in _lanterns:
		var own: Array = _lanterns[l]
		var now: Array = own if reach == INF else [true, own[1] + own[3] - SOFT if own[0] else 100000.0, reach - SOFT, SOFT]
		l.distance_fade_enabled = now[0]
		l.distance_fade_begin = now[1]
		l.distance_fade_shadow = now[2]
		l.distance_fade_length = now[3]
	_menu.get_window().positional_shadow_atlas_size = 4096 if reach == INF else 2048


func _highlights(v: int) -> void:
	if map.stable.highlights != v:
		map.stable.set_highlights(v)


func _mirrors(detail: float) -> void:
	map.house.mirror_detail = detail


func _glow(on: bool) -> void:
	_env.glow_enabled = on


## A world takes the size of its reflections from the project when it is made, and the first one is made before any script runs.
func _reflections(size: int) -> void:
	const SETTING := "rendering/reflections/reflection_atlas/reflection_size"
	if ProjectSettings.get_setting(SETTING) != size:
		ProjectSettings.set_setting(SETTING, size)
		var old := _menu.get_window().find_world_3d()       # held until the window has let go of it
		_menu.get_window().world_3d = World3D.new()
		old = null
