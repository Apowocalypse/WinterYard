extends "res://debug_menu/debug_menu.gd"
## The debug menu, with this map's own keys in its help.

const KEYS := """
Shift run · Caps Lock slow walk on and off · C crouch and stand up · Space jump
Right mouse button held: zoom, walking and flying
1 pen · 2 crossroads · 3 court · 4 gazebo · 5 hot spring · 6 start line · 8 from above
7 stable, again: its next place · 9 street, again: across it, bus stop, house
N day and dusk · F11 full screen or window · Esc frees the mouse"""
const TOP := 60                 # as many steps of movement as the physics takes, so every picture shows exactly one

var limit := CheckButton.new()  # map.gd follows it


func _ready() -> void:
	super()
	limit.text = "Limit to %d fps" % TOP
	limit.focus_mode = Control.FOCUS_NONE
	limit.button_pressed = _cfg.get_value("menu", "limit_fps", true)
	limit.toggled.connect(func(on: bool) -> void:
		_cfg.set_value("menu", "limit_fps", on)
		_cfg.save(CFG))
	_info.add_sibling(limit)
	_info.get_parent().move_child(limit, _sliders["fov"][0].get_index() + 1)
	var dolls := Button.new()
	dolls.text = "Hide the plush dolls again"
	dolls.focus_mode = Control.FOCUS_NONE
	dolls.pressed.connect(func() -> void: get_tree().call_group("fumo_campfire", "reset"))
	_info.add_sibling(dolls)
	_info.get_parent().move_child(dolls, _info.get_index())


func reset_defaults() -> void:
	super()
	limit.button_pressed = true


func set_open(open: bool) -> void:
	super(open)
	_help.text += KEYS
