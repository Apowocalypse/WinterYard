extends CanvasLayer
## Debug menu for a first person game. Autoload it as DebugMenu.
## F1 menu, F2 fly, F12 screenshot, Shift+F12 screenshot with a note.
## Player: CharacterBody3D in group "player" with walk_speed, run_speed (m/s) and a Camera3D below it.

const CFG := "user://debug_menu.cfg"
const FLY_SPEED := 12.0
const FLY_BOOST := 3.0
const HELP := "F1 menu · F2 fly · F12 screenshot · Shift+F12 with a note\nFlying: WASD, E/Space up, Q/Ctrl down, Shift faster\nE use a gate, door, switch, book or cup you look at"

var flying := false
var _cfg := ConfigFile.new()
var _player: CharacterBody3D
var _camera: Camera3D
var _ids := [0, 0]            # player and camera in use; 0 = none
var _restore := []            # the player's state from before flying
var _shooting := false
var _panel := PanelContainer.new()
var _help: Label
var _info := Label.new()
var _note := Label.new()
var _note_timer := Timer.new()
var _fly_box := CheckButton.new()
var _sliders := {}            # key -> [HSlider, value Label, unit format]
var _box := Window.new()      # the note box: a window of its own, so that its keys never reach the game
var _box_name := Label.new()
var _box_view := TextureRect.new()
var _text := TextEdit.new()
var _text_path := ""
var _framing_box := CheckBox.new()
var _framing := ""            # the line for the picture the note belongs to
var _before := []             # pause and mouse mode from before the box
var _ctrl_left_over := false  # Ctrl of Ctrl+Enter still held: not a "fly down"


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cfg.load(CFG)             # missing on the first run: every value falls back to the game's own
	_build()
	_build_box()


func _build() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.07, 0.09, 0.88)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(14)
	_panel.add_theme_stylebox_override("panel", style)
	_panel.position = Vector2(16, 16)
	_panel.visible = false
	add_child(_panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 400
	box.add_theme_constant_override("separation", 8)
	_panel.add_child(box)
	_help = _label(box, HELP)
	_slider(box, "walk", "Walking speed", 0.5, 10.0, 0.1, "%.1f m/s")
	_fly_box.text = "Fly / noclip (F2)"
	_fly_box.focus_mode = Control.FOCUS_NONE    # no control takes keys: they all stay with the game
	_fly_box.toggled.connect(set_fly)
	box.add_child(_fly_box)
	_slider(box, "fly", "Flying speed", 4.0, 60.0, 1.0, "%.0f m/s")
	_slider(box, "fov", "Field of view", 40.0, 110.0, 1.0, "%.0f°")
	var reset := Button.new()
	reset.text = "Reset to defaults"
	reset.focus_mode = Control.FOCUS_NONE
	reset.pressed.connect(reset_defaults)
	box.add_child(reset)
	box.add_child(_info)
	_note.position = Vector2(16, 858)
	_note.visible = false
	_note.add_theme_constant_override("outline_size", 6)
	_note.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(_note)
	_note_timer.one_shot = true
	_note_timer.wait_time = 3.0
	_note_timer.timeout.connect(_note.hide)
	add_child(_note_timer)


func _build_box() -> void:
	_box.visible = false
	_box.borderless = true
	_box.transient = true
	_box.exclusive = true
	_box.window_input.connect(_on_box_input)
	_box.close_requested.connect(close_note.bind(false))
	add_child(_box)
	var style := _panel.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	style.bg_color.a = 1.0
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", style)
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_box.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	box.add_child(_box_name)
	_box_view.custom_minimum_size.y = 220
	_box_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_box_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(_box_view)
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_text.placeholder_text = "Your note about this picture"
	_text.tab_input_mode = false    # Tab leaves the text for the check box and the buttons
	box.add_child(_text)
	var row := HBoxContainer.new()
	box.add_child(row)
	_framing_box.text = "Position data"
	_framing_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_framing_box.toggled.connect(func(on: bool) -> void:
		_cfg.set_value("menu", "position_data", on)
		_cfg.save(CFG))
	row.add_child(_framing_box)
	for entry: Array in [["Cancel (Esc)", false], ["Save (Ctrl+Enter)", true]]:
		var b := Button.new()
		b.text = entry[0]
		b.pressed.connect(close_note.bind(entry[1]))
		row.add_child(b)


func _open_note(png: String, image: Image) -> void:
	_before = [get_tree().paused, Input.mouse_mode]
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_text_path = png.get_basename() + ".txt"
	_box_name.text = "Note for " + png.get_file()
	_box_view.texture = ImageTexture.create_from_image(image)
	_text.text = ""
	_framing_box.set_pressed_no_signal(_cfg.get_value("menu", "position_data", true))
	_box.content_scale_factor = scale.y
	_box.popup_centered(Vector2i(Vector2(640, 520) * scale.y))
	_box.grab_focus()
	_text.grab_focus()


func close_note(save: bool) -> void:
	if not _box.visible:
		return
	_box.hide()
	get_tree().paused = _before[0]
	Input.mouse_mode = _before[1]
	_box_view.texture = null
	var text := _text.text
	if _framing_box.button_pressed and _framing:
		text = text.strip_edges(false)
		text += ("\n" if text else "") + _framing
	if not save or text.strip_edges().is_empty():
		return
	var file := FileAccess.open(_text_path, FileAccess.WRITE)
	if file:
		file.store_string(text)    # UTF-8
		_show_note("Saved screenshots/%s" % _text_path.get_file())
	else:
		_show_note("Note not saved: %s" % error_string(FileAccess.get_open_error()))


## "@map x y z yaw pitch fov [roll]", see README.md. As drawn: with the camera's offsets, and always the vertical fov.
func _framing_line(c: Camera3D) -> String:
	if c == null:
		return ""
	var scene := get_tree().current_scene
	var map: String = scene.get_meta("map", scene.scene_file_path.get_file().get_basename()) if scene else ""
	var t := c.get_camera_transform()
	var turn := t.basis.get_euler() * (180.0 / PI)
	var v := [t.origin.x, t.origin.y, t.origin.z, turn.y, turn.x, rad_to_deg(2.0 * atan(1.0 / c.get_camera_projection().y.y))]
	if absf(turn.z) >= 0.005:
		v.append(turn.z)
	return "@%s " % map + " ".join(v.map(func(x: float) -> String: return String.num(snappedf(x, 0.01) + 0.0, 2).trim_suffix(".0")))


func _on_box_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.keycode == KEY_ESCAPE:
		close_note(false)
	elif k.keycode in [KEY_ENTER, KEY_KP_ENTER] and k.is_command_or_control_pressed():
		_ctrl_left_over = true
		close_note(true)
	else:
		return
	_box.set_input_as_handled()


func _show_note(text: String) -> void:
	_note.text = text
	_note.visible = true
	_note_timer.start()


func _label(parent: Node, text: String) -> Label:
	var l := Label.new()
	l.text = text
	parent.add_child(l)
	return l


func _slider(parent: Node, key: String, title: String, low: float, high: float, step: float, unit: String) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	_label(row, title).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var value := _label(row, "")
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = step
	s.focus_mode = Control.FOCUS_NONE
	s.value_changed.connect(set_value.bind(key))
	parent.add_child(s)
	_sliders[key] = [s, value, unit]


## The saved value, or the game's own if the user never changed it.
func get_value(key: String) -> float:
	var own := FLY_SPEED
	if key == "walk":
		own = _player.get_meta("debug_defaults")[0]
	elif key == "fov":
		own = _camera.get_meta("debug_fov")
	var s: HSlider = _sliders[key][0]
	return clampf(float(_cfg.get_value("menu", key, own)), s.min_value, s.max_value)


func set_value(value: float, key: String) -> void:
	if not _find():
		return
	_cfg.set_value("menu", key, value)
	_cfg.save(CFG)
	_apply()


func reset_defaults() -> void:
	if not _find():
		return
	_cfg.clear()
	_cfg.save(CFG)
	_apply()


func _apply() -> void:
	var own: Array = _player.get_meta("debug_defaults")
	var walk := get_value("walk")
	_player.walk_speed = walk
	_player.run_speed = walk * own[1] / maxf(own[0], 0.01)
	_camera.fov = get_value("fov")
	for key: String in _sliders:
		var v := get_value(key)
		_sliders[key][0].set_value_no_signal(v)
		_sliders[key][1].text = _sliders[key][2] % v


## Picks up the player and its camera, also after a scene change or respawn. False if there is none.
func _find() -> bool:
	var p := get_tree().get_first_node_in_group("player") as CharacterBody3D
	var c: Camera3D = null
	if p and "walk_speed" in p and "run_speed" in p:
		for x: Camera3D in p.find_children("*", "Camera3D", true, false):
			if c == null or x.current:
				c = x
	if c == null:
		p = null
	var ids := [p.get_instance_id() if p else 0, c.get_instance_id() if c else 0]
	if ids != _ids:
		set_fly(false)         # gives the old player its physics back, if it still exists
		_ids = ids
		_player = p
		_camera = c
		if p:
			if not p.has_meta("debug_defaults"):
				p.set_meta("debug_defaults", [p.walk_speed, p.run_speed])
			if not c.has_meta("debug_fov"):
				c.set_meta("debug_fov", c.fov)
			_apply()
		else:
			_panel.visible = false
	return p != null


func set_fly(on: bool) -> void:
	if on == flying:
		return
	if on and not _find():
		_fly_box.set_pressed_no_signal(false)
		return
	flying = on
	_fly_box.set_pressed_no_signal(on)
	if not is_instance_valid(_player):
		return
	if on:
		_restore = [_player.is_physics_processing(), _player.collision_layer, _player.collision_mask]
		_player.set_physics_process(false)
		_player.collision_layer = 0
		_player.collision_mask = 0
	else:
		_player.set_physics_process(_restore[0])
		_player.collision_layer = _restore[1]
		_player.collision_mask = _restore[2]
	_player.velocity = Vector3.ZERO


func set_open(open: bool) -> void:
	_panel.visible = open
	_help.text = HELP
	for key: Array in [["lights_key", "L all lights on and off"], ["snow_key", "K snowfall on and off"], ["fog_key", "F fog on and off"]]:
		if get_tree().has_group(key[0]):
			_help.text += "\n" + key[1]
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED


func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	match k.physical_keycode if k.physical_keycode else k.keycode:
		KEY_F1:
			if _find():
				set_open(not _panel.visible)
		KEY_F2:
			if _find():
				set_fly(not flying)
		KEY_F12:
			if _find():
				screenshot(k.shift_pressed)
		_:
			return
	get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	var s := get_viewport().get_visible_rect().size.y / 900.0    # laid out for 900 lines
	scale = Vector2(s, s)
	if not _find() or not _panel.visible:
		return
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:    # the game took the mouse back
		_panel.visible = false
	var at := _player.global_position
	_info.text = "Position  x %.1f  y %.1f  z %.1f\n%d fps" % [at.x, at.y, at.z, Engine.get_frames_per_second()]


func _physics_process(delta: float) -> void:
	if _ctrl_left_over and not Input.is_physical_key_pressed(KEY_CTRL):
		_ctrl_left_over = false
	if not flying or _box.visible or not is_instance_valid(_player) or not is_instance_valid(_camera):
		return
	var b := _camera.global_basis
	var move := b.x * (_key(KEY_D) - _key(KEY_A)) + b.z * (_key(KEY_S) - _key(KEY_W))
	move.y += maxf(_key(KEY_E), _key(KEY_SPACE)) - maxf(_key(KEY_Q), 0.0 if _ctrl_left_over else _key(KEY_CTRL))
	var speed := get_value("fly") * (FLY_BOOST if _key(KEY_SHIFT) else 1.0)
	_player.global_position += move.normalized() * speed * delta


func _key(physical: Key) -> float:
	return float(Input.is_physical_key_pressed(physical))


## Saves the view without any 2D (this menu, the game's HUD) into <game folder>/screenshots/.
func screenshot(with_note := false) -> void:
	if _shooting:
		return
	_shooting = true
	var view := get_viewport()
	var mask := view.canvas_cull_mask
	view.canvas_cull_mask = 0
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_framing = _framing_line(view.get_camera_3d())    # before anything moves again
	var image := view.get_texture().get_image()
	view.canvas_cull_mask = mask
	var game := ProjectSettings.globalize_path("res://") if OS.has_feature("editor") else OS.get_executable_path().get_base_dir()
	var dir := game.path_join("screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	if not FileAccess.file_exists(dir.path_join(".gdignore")):
		FileAccess.open(dir.path_join(".gdignore"), FileAccess.WRITE)
	var stamp := Time.get_datetime_string_from_system().replace("T", "_").replace(":", "-")
	var file := "screenshot_%s.png" % stamp
	var n := 2
	while FileAccess.file_exists(dir.path_join(file)):
		file = "screenshot_%s_%d.png" % [stamp, n]
		n += 1
	var error := image.save_png(dir.path_join(file))
	_show_note("Saved screenshots/%s" % file if error == OK else "Screenshot failed: %s" % error_string(error))
	_shooting = false
	if with_note and error == OK:
		_open_note(dir.path_join(file), image)
