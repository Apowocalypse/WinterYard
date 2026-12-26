extends Node3D
## One child of each carrier. Both hit tests are in carrier space, independent of visibility.
const Editor = preload("editor.gd")
const Face = preload("face.gd")
var cell: String
var path: String
var defaults: Dictionary
var state: Dictionary
var opened := false
var keypad := Node3D.new()
var view := SubViewport.new()
var face := Face.new()
var material := ShaderMaterial.new()
var editor: Window
var pending := false
var canvas: Vector2i

static func install(root: Node, prefix := "user://display_") -> Dictionary:
	var spec: Dictionary = preload("hud.json").data
	var result := {}
	for id in spec.cells:
		var pane := root.find_child("ce_hud_" + id, true, false) as MeshInstance3D
		if pane:
			var hud = new()
			pane.add_child(hud)
			hud.setup(id, spec, prefix)
			result[id] = hud
	return result

func setup(id: String, spec: Dictionary, prefix: String) -> void:
	cell = id
	path = prefix + id + ".json"
	add_to_group("cell_displays")
	set_meta("display", self)
	add_child(keypad)
	keypad.position = Vector3(0.025, -0.34, 0.659)
	keypad.set_meta("display", self)
	var data: Dictionary = spec.cells[cell]
	var lines := PackedStringArray([data.title])
	for row in data.rows:
		lines.append("%s: %s" % row)
	if data.has("big"):
		lines.append(data.big)
	defaults = {"text": "\n".join(lines), "colour": spec.colour, "on": true}
	state = defaults.duplicate()
	if FileAccess.file_exists(path):
		var parser := JSON.new()
		var saved: Variant = parser.data if parser.parse(FileAccess.get_file_as_string(path)) == OK else null
		if saved is Dictionary and saved.get("text") is String and saved.get("on") is bool and saved.get("colour") is String and String(saved.colour).is_valid_html_color():
			state = saved
	canvas = Vector2i(spec.canvas_px[0], spec.canvas_px[1])
	view.size = canvas
	view.disable_3d = true
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	face.setup(spec)
	view.add_child(face)
	material.shader = preload("glass.gdshader")
	material.set_shader_parameter("brightness", spec.brightness)
	material.render_priority = 2
	get_parent().material_override = material
	refresh(state)

func hit(from: Vector3, to: Vector3) -> Node3D:
	var a := to_local(from)
	var b := to_local(to)
	if a.x <= 0 or b.x >= a.x:
		return null
	for target in [keypad, self]:
		var d: Vector3 = target.position if target == keypad else Vector3(0.011, 0, 0)
		var t := (a.x - d.x) / (a.x - b.x)
		if t < 0 or t > 1:
			continue
		var p := (a.lerp(b, t) - d).abs()
		if target == keypad and p.y <= 0.085 and p.z <= 0.036:
			return keypad
		if target == self and p.y <= 0.30 and p.z <= 0.225:
			return self
	return null

func hint(target: Node3D) -> String:
	if target == keypad:
		return "display off" if state.on else "display on"
	return "edit display"

func use(target: Node3D) -> void:
	if target == keypad:
		state.on = not state.on
		save(state)
	else:
		editor = Editor.new()
		add_child(editor)
		editor.start(self)

func save(value: Dictionary) -> void:
	state = value.duplicate()
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(state))
	else:
		push_warning("Cannot save " + path)
	refresh(state)

func set_door_open(value: bool) -> void:
	if opened != value:
		opened = value
		if not editor:
			refresh(state)

func refresh(value: Dictionary) -> void:
	get_parent().visible = value.on and (DisplayServer.get_name() == "headless" or material.get_shader_parameter("picture") != null)
	if not value.on:
		return
	var lines := String(value.text).split("\n")
	if opened:
		var index := lines.find("Door: Locked")
		if index > 0:
			lines[index] = "Door: Unlocked"
	if face.lines == lines and face.ink == Color(value.colour):
		_rest()
		return
	face.lines = lines
	face.footer = lines.size() > 1 and not lines[-1].contains(":") and not lines[-1].is_empty()
	face.ink = Color(value.colour)
	face.queue_redraw()
	view.size = canvas
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	if pending or DisplayServer.get_name() == "headless":
		return
	pending = true
	await RenderingServer.frame_post_draw
	pending = false
	var image := view.get_texture().get_image()
	image.generate_mipmaps()
	material.set_shader_parameter("picture", ImageTexture.create_from_image(image))
	get_parent().visible = editor.enabled.button_pressed if editor else state.on
	if editor:
		editor.preview.texture = material.get_shader_parameter("picture")
	_rest()

## The picture is a copy; the canvas it was drawn on is only needed while somebody writes.
func _rest() -> void:
	if not editor and not pending:
		view.size = Vector2i(16, 16)
