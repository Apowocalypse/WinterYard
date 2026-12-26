extends "res://debug_menu/debug_menu.gd"
## The game's menu, a sheet over the left side of the picture: Esc opens it, F1 opens its settings.
## While it is open the world goes on (snow falls, new light is drawn), only the player stands still.

const LAID_OUT := Vector2(1330, 900)      # the smallest window that shows a whole page at full size
const SMALLEST := 0.62          # letters shrink no further with the window's height; the pages then scroll
const INK := Color("0c1a16")
const GREEN := Color("1b352d")
const BRASS := Color("d2ae68")
const TEXT := Color("ece7da")
const PALE := Color("9db3a8")
const KEYS := [["W A S D", "Walk"], ["Shift", "Run"], ["Caps Lock", "Slow walk, on and off"], ["C", "Crouch and stand up"], ["Space", "Jump"], ["E", "Use what you look at"],
	["Right mouse button", "Zoom while held"], ["F2", "Fly, on and off"], ["Space  E", "Higher, while flying"], ["Ctrl  Q", "Lower, while flying"], ["1 to 9", "Go to a place"], ["N", "Day and dusk"], ["L", "All lights"], ["K", "Snowfall"], ["F", "Fog"],
	["F12", "Take a picture"], ["Shift  F12", "Picture with a note"], ["F11", "Full screen or window"], ["F1", "Settings"], ["Esc", "Menu, and one page back"]]
const NAMES := {"spring": "Hot spring", "aerial": "From above", "stable": "Before the doors"}

var map: Node3D: set = use_map
var graphics: Node = preload("res://graphics.gd").new()
var _presets := {}              # name -> its button
var _choices := {}              # button of a choice -> [label of its value, what it shows]
var _custom := Label.new()
var _scale: Button              # says the same as the resolution, unless in a window
var _rate: Array                # slider and label of the frames per second
var _rates := []                # what its places stand for
var _root := ColorRect.new()    # darkens the picture; a click on it closes
var _pages := {}                # name -> page
var _switches := {}             # switch -> what it shows
var _where := Label.new()
var _places := VBoxContainer.new()
var _title_font := SystemFont.new()


func _enter_tree() -> void:
	super()
	add_child(graphics)
	graphics.begin(self, _cfg)


func _build() -> void:
	super()
	_title_font.font_names = PackedStringArray(["Georgia", "DejaVu Serif", "serif"])
	_root.theme = _look()
	_root.color = Color(INK, 0.35)
	_root.visible = false
	_root.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			set_open(false))
	add_child(_root)
	move_child(_note, -1)
	var sheet := PanelContainer.new()
	sheet.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_root.add_child(sheet)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	sheet.add_child(scroll)
	var pages := HBoxContainer.new()
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(pages)
	for title: String in ["Winter Yard", "Info", "Settings", "Graphics"]:
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 10)
		pages.add_child(page)
		_pages[title] = page
		if title != "Winter Yard":
			_button(page, "Back", show_page.bind("Winter Yard")).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var l := _label(page, title)
		l.add_theme_font_override("font", _title_font)
		l.add_theme_font_size_override("font_size", 46)
		l.add_theme_color_override("font_color", BRASS)
		page.add_child(HSeparator.new())
	_build_first(_pages["Winter Yard"])
	_build_info(_pages["Info"])
	_build_settings(_pages["Settings"])
	_build_graphics(_pages["Graphics"])


func _build_first(page: VBoxContainer) -> void:
	page.custom_minimum_size.x = 330
	_gap(page, 26)
	for b: Array in [["Resume", set_open.bind(false)], ["Info", show_page.bind("Info")], ["Settings", show_page.bind("Settings")], ["Graphics", show_page.bind("Graphics")], ["Quit", func() -> void: get_tree().quit()]]:
		_button(page, b[0], b[1], 28).custom_minimum_size.y = 62


func _build_info(page: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 56)
	page.add_child(row)
	var left := VBoxContainer.new()
	row.add_child(left)
	_heading(left, "Keys")
	var keys := GridContainer.new()
	keys.columns = 2
	keys.add_theme_constant_override("h_separation", 22)
	keys.add_theme_constant_override("v_separation", 4)
	left.add_child(keys)
	for k: Array in KEYS:
		_label(keys, k[0]).add_theme_color_override("font_color", BRASS)
		_label(keys, k[1])
	row.add_child(_places)


## The map's places become buttons.
func use_map(it: Node3D) -> void:
	map = it
	graphics.use(map)
	var yard := []
	for i: int in [1, 2, 3, 4, 5, 6, 8, 0]:          # the yard door has no key
		yard.append([KEY_0 + i, 0, ("%d   " % i if i else "") + _name(map.PLACES.keys()[i])])
	var stable := [[KEY_7, 0, _name("stable")]]
	for i in map.STABLE_SPOTS.size():
		stable.append([KEY_7, i + 1, _name(map.STABLE_SPOTS.keys()[i])])
	var house := []
	for i in map.HOUSE_SPOTS.size():
		house.append([KEY_9, i, _name(map.HOUSE_SPOTS.keys()[i])])
	for part: Array in [["Go to the yard", yard], ["Go to the stable   (key 7, again for the next)", stable], ["Go to the street and the house   (key 9, again for the next)", house]]:
		_heading(_places, part[0])
		var grid := GridContainer.new()
		grid.columns = 3
		_places.add_child(grid)
		for p: Array in part[1]:
			var b := _button(grid, p[2], func() -> void:
				set_open(false)
				map.visit(p[0], p[1]))
			b.custom_minimum_size = Vector2(234, 42)
		_gap(_places, 6)


func _name(place: String) -> String:
	return NAMES.get(place, place[0].to_upper() + place.substr(1))


func _build_settings(page: VBoxContainer) -> void:
	page.custom_minimum_size.x = 620
	_heading(page, "Moving and seeing")
	_slider(page, "walk", "Walking speed", 0.5, 10.0, 0.1, "%.1f m/s")
	_slider(page, "slow", "Slow walking speed", 0.3, 3.0, 0.1, "%.1f m/s")
	_slider(page, "fly", "Flying speed", 4.0, 60.0, 1.0, "%.0f m/s")
	_slider(page, "fov", "Field of view", 40.0, 110.0, 1.0, "%.0f°")
	_gap(page, 4)
	_heading(page, "World")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	page.add_child(grid)
	_switch(grid, CheckButton.new(), "Dusk", func() -> bool: return map.yard.dusk, func(on: bool) -> void: map.set_dusk(on))
	_switch(grid, CheckButton.new(), "All lights", func() -> bool: return map.yard.lights, func(on: bool) -> void: map.set_lights(on))
	_switch(grid, CheckButton.new(), "Snowfall", func() -> bool: return map.yard.snowfall, func(on: bool) -> void: map.yard.set_snowfall(on))
	_switch(grid, CheckButton.new(), "Fog", func() -> bool: return map.yard.fog, func(on: bool) -> void: map.yard.set_fog(on))
	_switch(grid, _fly_box, "Fly, through walls too", func() -> bool: return flying, set_fly)
	_gap(page, 4)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	page.add_child(row)
	for b: Array in [["Put the dolls back", func() -> void:
			get_tree().call_group("fumo_campfire", "reset")
			_show_note("The dolls are back in their places.")], ["Reset to defaults", reset_defaults]]:
		_button(row, b[0], b[1]).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_where.add_theme_color_override("font_color", PALE)
	page.add_child(_where)


func _build_graphics(page: VBoxContainer) -> void:
	page.add_theme_constant_override("separation", 1)
	page.custom_minimum_size.x = 620
	_heading(page, "Display")
	_choice(page, "Window", graphics.window, graphics.turn_window)
	_choice(page, "Resolution", graphics.resolution, graphics.turn_resolution)
	_rate = _bar(page, "Target fps", 0, 1, 1)
	_rate[0].value_changed.connect(func(i: float) -> void:
		graphics.choose_rate(_rates[int(i)])
		_refresh())
	_gap(page, 4)
	_heading(page, "Quality")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	page.add_child(row)
	for p: String in graphics.PRESETS:
		_presets[p] = _button(row, p, func() -> void:
			graphics.choose_preset(p)
			_refresh())
		_presets[p].custom_minimum_size.x = 130
		_presets[p].alignment = HORIZONTAL_ALIGNMENT_CENTER
	_custom.text = "Custom"
	_custom.add_theme_color_override("font_color", BRASS)
	_custom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_custom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_custom)
	for o: Dictionary in graphics.table:
		var b := _choice(page, o.name, graphics.level.bind(o), func(by: int) -> void: graphics.turn(o, by), o.get("note", ""))
		if o.key == "scale":
			_scale = b
	_gap(page, 4)
	_button(page, "Reset to defaults", func() -> void:
		graphics.reset()
		_refresh())


# ---------------------------------------------------------------- open, turn the pages, close

func set_open(open: bool) -> void:
	is_open = open
	_root.visible = open
	Interact.visible = not open
	_player.still = open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
	if open:
		_fit()
		show_page("Winter Yard")


func show_page(title: String) -> void:
	for t: String in _pages:
		_pages[t].visible = t == title
	_refresh()
	(_pages[title].find_children("*", "Button", true, false)[0] as Button).grab_focus()


func _refresh() -> void:
	for b: CheckButton in _switches:
		b.set_pressed_no_signal(_switches[b].call())
	for b: Button in _choices:
		_choices[b][0].text = _choices[b][1].call()
	var now: String = graphics.preset()
	for p: String in _presets:
		_presets[p].add_theme_color_override("font_color", BRASS if p == now else TEXT)
		_presets[p].add_theme_color_override("font_focus_color", BRASS if p == now else TEXT)
	_custom.visible = now == "Custom"
	_scale.visible = not graphics.is_full()
	_rates = graphics.rates()
	graphics.pace()                                            # another screen may have another rate
	_rate[0].set_block_signals(true)                           # a shorter scale is not a choice of the player
	_rate[0].max_value = _rates.size() - 1
	_rate[0].value = _rates.find(graphics.top)
	_rate[0].set_block_signals(false)
	_rate[1].text = str(graphics.top) if graphics.top else "no limit"


func reset_defaults() -> void:
	super()
	if map.yard.dusk:
		map.set_dusk(false)
	if not map.yard.lights:
		map.set_lights(true)
	map.yard.set_snowfall(true)
	map.yard.set_fog(true)
	_refresh()


func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.physical_keycode in [KEY_ESCAPE, KEY_F1] and not get_tree().paused and _find():      # paused: a note or a display is being written
		var page: String = _pages.keys().filter(func(t: String) -> bool: return _pages[t].visible)[0] if is_open else ""
		if k.physical_keycode == KEY_F1:
			set_open(page != "Settings")
			if is_open:
				show_page("Settings")
		elif page not in ["", "Winter Yard"]:
			show_page("Winter Yard")
		else:
			set_open(not is_open)
		get_viewport().set_input_as_handled()
		return
	super(event)


## What the menu itself does not use stays with it: no key reaches the world behind.
func _shortcut_input(_event: InputEvent) -> void:
	if is_open:
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	super(delta)
	if is_open:
		_fit()
		if _pages["Graphics"].visible and graphics.rates() != _rates:      # moved to another screen
			_refresh()
		var at := _player.global_position
		_where.text = "Position  %.1f  %.1f  %.1f      %d fps" % [at.x, at.y, at.z, Engine.get_frames_per_second()]


func _fit() -> void:
	var view := get_viewport().get_visible_rect().size
	var s := minf(view.x / LAID_OUT.x, maxf(view.y / LAID_OUT.y, SMALLEST))
	scale = Vector2(s, s)
	_root.size = view / s
	_note.position.y = _root.size.y - 42
	_note.position.x = _root.size.x - 420


# ---------------------------------------------------------------- its look

func _look() -> Theme:
	var t := Theme.new()
	var font := FontVariation.new()
	font.base_font = preload("res://stable/display/RobotoCondensed.ttf")
	font.variation_opentype = {"wght": 450}
	font.spacing_glyph = 1
	t.default_font = font
	t.default_font_size = 22
	t.set_color("font_color", "Label", TEXT)
	var sheet := _flat(Color(INK, 0.93), 0)
	sheet.set_content_margin_all(44)
	sheet.border_width_right = 2
	sheet.border_color = Color(BRASS, 0.7)
	t.set_stylebox("panel", "PanelContainer", sheet)
	var line := StyleBoxLine.new()
	line.color = Color(BRASS, 0.4)
	line.thickness = 2          # or it is lost in a small window
	t.set_stylebox("separator", "HSeparator", line)
	t.set_type_variation("Choice", "Button")
	for type: String in ["Button", "CheckButton", "Choice"]:
		var plain := type != "Button"
		t.set_stylebox("normal", type, _flat(Color(GREEN, 0.0 if plain else 1.0)))
		t.set_stylebox("hover", type, _flat(GREEN.lightened(0.07)))
		t.set_stylebox("pressed", type, _flat(Color(GREEN, 0.0) if plain else GREEN.darkened(0.3)))
		t.set_stylebox("hover_pressed", type, _flat(GREEN.lightened(0.07)))
		var edge := _flat(Color.TRANSPARENT)
		edge.set_border_width_all(2)
		edge.border_color = BRASS
		t.set_stylebox("focus", type, edge)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			t.set_color(c, type, TEXT)
	for box in ["normal", "hover", "pressed", "hover_pressed", "focus"]:      # their words stand in line with the sliders'
		for type: String in ["CheckButton", "Choice"]:
			var b: StyleBoxFlat = t.get_stylebox(box, type)
			b.content_margin_left = 0
			b.content_margin_right = 0
			b.expand_margin_left = 12
			b.expand_margin_right = 12
			if type == "Choice":        # a long page of them
				b.content_margin_top = 0
				b.content_margin_bottom = 0
	t.set_color("button_checked_color", "CheckButton", BRASS)
	t.set_color("button_unchecked_color", "CheckButton", Color(1.9, 2.0, 1.95))
	t.set_constant("h_separation", "GridContainer", 8)
	t.set_constant("v_separation", "GridContainer", 8)
	for part: Array in [["slider", GREEN.lightened(0.12)], ["grabber_area", BRASS.darkened(0.15)], ["grabber_area_highlight", BRASS]]:
		var bar := _flat(part[1], 3)
		bar.set_content_margin_all(3)
		t.set_stylebox(part[0], "HSlider", bar)
	return t


func _flat(colour: Color, round_ := 5) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = colour
	s.set_corner_radius_all(round_)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


func _gap(parent: Node, height: float) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = height
	parent.add_child(c)


func _heading(parent: Node, text: String) -> void:
	_label(parent, text).add_theme_color_override("font_color", PALE)


func _button(parent: Node, text: String, does: Callable, size := 22) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(does)
	_follow(b)
	parent.add_child(b)
	return b


func _switch(parent: Node, b: CheckButton, text: String, shows: Callable, does: Callable) -> void:
	b.text = text
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.toggled.connect(does)
	_follow(b)
	parent.add_child(b)
	_switches[b] = shows


## Name and value, "‹" and "›" beside it: a click on the first one or the left arrow goes back, everything else goes on.
func _choice(parent: Node, title: String, shows: Callable, turn: Callable, remark := "") -> Button:
	var b := _button(parent, title, func() -> void: pass)
	b.theme_type_variation = "Choice"
	b.custom_minimum_size.y = 34
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_END
	b.add_child(row)
	var labels := []
	for text: String in [remark, "‹", "", "›"]:
		var l := _label(row, text)
		l.add_theme_color_override("font_color", PALE if text == remark else BRASS)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.size_flags_vertical = Control.SIZE_FILL
		l.custom_minimum_size.x = 34
		labels.append(l)
	labels[2].custom_minimum_size.x = 190
	labels[2].add_theme_color_override("font_color", TEXT)
	b.gui_input.connect(func(e: InputEvent) -> void:
		var by := 0
		if e.is_action_pressed("ui_left", true):
			by = -1
		elif e.is_action_pressed("ui_right", true) or e.is_action_pressed("ui_accept"):
			by = 1
		elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			by = -1 if (labels[1] as Label).get_rect().has_point(e.position) else 1
		if by:
			b.accept_event()
			turn.call(by)
			_refresh())
	_choices[b] = [labels[2], shows]
	return b


func _slider(parent: Node, key: String, title: String, low: float, high: float, step: float, unit: String) -> void:
	var bar := _bar(parent, title, low, high, step)
	bar[0].value_changed.connect(set_value.bind(key))
	_sliders[key] = bar + [unit]


func _bar(parent: Node, title: String, low: float, high: float, step: float) -> Array:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 38
	parent.add_child(row)
	var name_ := _label(row, title)
	name_.custom_minimum_size.x = 220
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = step
	s.scrollable = false          # the wheel turns the page
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_FILL
	s.focus_entered.connect(name_.add_theme_color_override.bind("font_color", BRASS))
	s.focus_exited.connect(name_.remove_theme_color_override.bind("font_color"))
	_follow(s)
	row.add_child(s)
	var value := _label(row, "")
	value.custom_minimum_size.x = 100
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return [s, value]


## One thing is marked, whether the mouse or the arrows went there.
func _follow(c: Control) -> void:
	c.mouse_entered.connect(c.grab_focus)
