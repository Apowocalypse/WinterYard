class_name PenRing
extends Node3D
## Turns the marching pen's ring, swings its leads and turns the knob on the mast.
## Attach to the pen's root node, or to any node above `pen_ring_pivot`.
## The game calls next_speed_step() for `pen_ring_switch`, toggle_lead_straps() for `pen_table_book` and
## next_lead_count() for `pen_table_cup`.

signal speed_step_changed(step: int)
signal lead_straps_changed(count: int)
signal lead_count_changed(count: int)

## Knob marks, clockwise from 12 o'clock (OFF 1 2 3); the same numbers as in ring.py.
const DIAL_DEG: Array[float] = [-75.0, -25.0, 25.0, 75.0]
## Where lead 1 stands on the ring; 1 to 4 leads are spaced equally from here (the same as in ring.py).
const LEAD_START := 7.5
## Seconds the runners take to roll to their new places.
const ROLL_SECONDS := 1.5

## Turns per minute for OFF, walk 1.2 m/s, trot 2.2 m/s, canter 3.5 m/s at the leads (6.5 m from the mast).
@export var step_turns_per_minute := PackedFloat32Array([0.0, 1.76, 3.23, 5.14])
## Seconds to start, change speed and stop.
@export var ramp_seconds := 2.0
@export var running := true
## The speed aimed at; positive is anticlockwise seen from above. A speed step writes it.
@export_range(-10.0, 10.0, 0.01) var turns_per_minute := 1.76
@export_range(0, 3) var speed_step := 1:
	set(v):
		v = clampi(v, 0, 3)
		turns_per_minute = step_turns_per_minute[v]
		if v != speed_step:
			speed_step = v
			speed_step_changed.emit(v)
## Straps per lead: 1 or 6.
@export_enum("One:1", "Six:6") var lead_straps: int = 1:
	set(v):
		v = 6 if v == 6 else 1
		if v != lead_straps:
			lead_straps = v
			_show_straps()
			lead_straps_changed.emit(v)

## Leads on the ring, 0 to 4, always equally spaced.
@export_range(0, 4) var lead_count := 4:
	set(v):
		v = clampi(v, 0, 4)
		if v != lead_count:
			lead_count = v
			_arrange()
			lead_count_changed.emit(v)

var pivot: Node3D
var _mounts: Array[Node] = []
var _deg: Array[float] = []       # where each mount stands now, from, to
var _deg_from: Array[float] = []
var _deg_to: Array[float] = []
var _roll := 1.0                  # 0..1
var _dial: Node3D
var _leads: Array[Node] = []
var _rest: Array[Basis] = []
var _rpm := 0.0          # what the ring does now
var _from := 0.0
var _goal := 0.0
var _ramp := 1.0         # 0..1
var _clock := 0.0


func _ready() -> void:
	pivot = find_child("pen_ring_pivot", true, false) as Node3D
	if pivot == null:
		push_error("pen_ring.gd: no node 'pen_ring_pivot' below %s" % name)
		set_process(false)
		return
	_dial = find_child("pen_ring_dial", true, false) as Node3D
	_mounts = pivot.find_children("pen_lead_mount_0?", "Node3D", false, false)
	for m: Node3D in _mounts:
		_deg.append(rad_to_deg(fposmod(m.rotation.y, TAU)))
	_deg_from = _deg.duplicate()
	_deg_to = _deg.duplicate()
	_arrange()
	_roll_on(ROLL_SECONDS)        # at the start they already stand in their places
	_leads = pivot.find_children("pen_lead_0?", "Node3D", true, false)
	for lead: Node3D in _leads:
		_rest.append(lead.basis)
	_show_straps()
	if _dial:
		_dial.rotation.z = -deg_to_rad(DIAL_DEG[speed_step])


func set_speed_step(step: int) -> void:
	running = true
	speed_step = step


func next_speed_step() -> void:
	set_speed_step((speed_step + 1) % 4)


func toggle_lead_straps() -> void:
	lead_straps = 7 - lead_straps


func set_lead_count(n: int) -> void:
	lead_count = n


## 4, 3, 2, 1, 0 and round again.
func next_lead_count() -> void:
	lead_count = (lead_count + 4) % 5


func _arrange() -> void:
	var moving := false
	for i in _mounts.size():
		var m := _mounts[i] as Node3D
		_deg_from[i] = _deg[i]
		if i >= lead_count:
			m.visible = false
			continue
		_deg_to[i] = LEAD_START + 360.0 * i / lead_count
		if not m.visible:          # one that comes back appears in its place
			_deg_from[i] = _deg_to[i]
		elif absf(_deg_to[i] - _deg[i]) > 0.01:
			moving = true
	# newcomers wait until the others have rolled out of the way
	_roll = 0.0 if moving else 1.0
	_roll_on(0.0)


func _roll_on(delta: float) -> void:
	_roll = minf(_roll + delta / ROLL_SECONDS, 1.0)
	for i in mini(lead_count, _mounts.size()):
		var m := _mounts[i] as Node3D
		_deg[i] = lerpf(_deg_from[i], _deg_to[i], smoothstep(0.0, 1.0, _roll))
		m.rotation.y = deg_to_rad(_deg[i])
		m.position.y = _sag(_deg[i]) - _sag(LEAD_START)      # the wire dips between its hangers
		if _roll >= 1.0:
			m.visible = true


func _sag(deg: float) -> float:
	return -0.030 * sin(PI * fposmod(deg - 15.0, 30.0) / 30.0)


func _show_straps() -> void:
	for lead in _leads:
		for c in lead.get_children():
			if c.name.ends_with("_single"):
				c.visible = lead_straps == 1
			elif c.name.ends_with("_straps"):
				c.visible = lead_straps == 6


func _process(delta: float) -> void:
	var goal := turns_per_minute if running else 0.0
	if goal != _goal:
		_from = _rpm
		_goal = goal
		_ramp = 0.0
	_ramp = minf(_ramp + delta / maxf(ramp_seconds, 0.001), 1.0)
	_rpm = lerpf(_from, _goal, smoothstep(0.0, 1.0, _ramp))
	var w := _rpm / 60.0 * TAU
	if _roll < 1.0:
		_roll_on(delta)
	pivot.rotate_y(w * delta)
	if _dial:
		_dial.rotation.z = move_toward(_dial.rotation.z, -deg_to_rad(DIAL_DEG[speed_step]), delta * 6.0)
	_clock += delta
	var pace := clampf(absf(_rpm) / step_turns_per_minute[3], 0.0, 1.0)
	for i in _leads.size():
		var lead := _leads[i] as Node3D
		var out := Vector3(lead.position.x, 0.0, lead.position.z)
		# outward as a weight on a string hangs (11 degrees at canter, never more), with a little sway both ways
		var swing := minf(atan(w * w * out.length() / 9.81), 0.20) + (0.004 + 0.022 * pace) * sin(_clock * 2.1 + i * 1.7)
		var along := (0.006 + 0.030 * pace) * sin(_clock * 1.6 + i * 2.3)
		out = out.normalized()
		lead.basis = Basis(Vector3.DOWN.cross(out), swing) * Basis(out, along) * _rest[i]
