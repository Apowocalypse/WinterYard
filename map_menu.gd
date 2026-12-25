extends "res://debug_menu/debug_menu.gd"
## The debug menu, with this map's own keys in its help.

const KEYS := """
Shift run · Caps Lock slow walk on and off · C crouch and stand up · Space jump
1 pen · 2 crossroads · 3 court · 4 gazebo · 5 hot spring · 6 start line · 8 from above
7 stable, again: its next place · 9 street, again: across it, bus stop, house
N day and dusk · F11 full screen or window · Esc frees the mouse"""


func set_open(open: bool) -> void:
	super(open)
	_help.text += KEYS
