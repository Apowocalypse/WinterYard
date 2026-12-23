extends Window

var hud
var field := TextEdit.new()
var colour := ColorPickerButton.new()
var enabled := CheckButton.new()
var preview := TextureRect.new()
var mouse_mode: int

func start(display) -> void:
	hud = display
	process_mode = Node.PROCESS_MODE_ALWAYS
	borderless = true
	transient = true
	exclusive = true
	mouse_mode = Input.mouse_mode
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bg := ColorRect.new()
	bg.color = Color("101c25")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var body := VBoxContainer.new()
	bg.add_child(body)
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 22)
	body.add_theme_constant_override("separation", 14)
	var bar := HBoxContainer.new()
	body.add_child(bar)
	var title_label := Label.new()
	title_label.text = "Edit display"
	title_label.add_theme_font_size_override("font_size", 22)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(title_label)
	enabled.text = "Display"
	bar.add_child(enabled)
	colour.custom_minimum_size.x = 86
	colour.edit_alpha = false
	bar.add_child(colour)
	var middle := HBoxContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation", 16)
	body.add_child(middle)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	middle.add_child(field)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.custom_minimum_size.x = 240
	preview.texture = hud.material.get_shader_parameter("picture")
	middle.add_child(preview)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	body.add_child(buttons)
	for action in ["Default", "Cancel", "Save"]:
		var button := Button.new()
		button.text = action
		button.custom_minimum_size = Vector2(100, 36)
		buttons.add_child(button)
		if action == "Default":
			button.pressed.connect(fill.bind(hud.defaults))
			buttons.add_spacer(false)
		else:
			button.pressed.connect(finish.bind(action == "Save"))
	fill(hud.state)
	field.text_changed.connect(update_preview)
	colour.color_changed.connect(func(_c): update_preview())
	enabled.toggled.connect(func(_on): update_preview())
	close_requested.connect(finish.bind(false))
	window_input.connect(func(event):
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			set_input_as_handled()
			finish(false))
	content_scale_factor = minf(1, minf(get_parent().get_viewport().get_visible_rect().size.x / 820, get_parent().get_viewport().get_visible_rect().size.y / 520))
	popup_centered(Vector2i(Vector2(780, 470) * content_scale_factor))
	grab_focus()
	field.grab_focus()

func fill(value: Dictionary) -> void:
	field.text = value.text
	colour.color = Color(value.colour)
	enabled.set_pressed_no_signal(value.on)
	update_preview()

func draft() -> Dictionary:
	return {"text": field.text, "colour": "#" + colour.color.to_html(false), "on": enabled.button_pressed}

func update_preview() -> void:
	preview.visible = enabled.button_pressed
	hud.refresh(draft())

func finish(commit: bool) -> void:
	hide()
	hud.editor = null
	if commit:
		hud.save(draft())
	else:
		hud.refresh(hud.state)
	get_tree().paused = false
	Input.mouse_mode = mouse_mode
	queue_free()
