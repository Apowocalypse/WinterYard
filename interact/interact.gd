extends CanvasLayer
## Use things by looking at them and pressing E. Autoload it as Interact.
## Finds by node name, under any parent: gates and the cage door, the ring's speed switch, the notebook, the cup.
## Finds by glTF extras (metadata "extras"), all in Blender's axes:
## - doors: open_deg (degrees about Z, or about the thing's own x or y with open_axis), open_vec or open_path (metres from closed, one or more places),
##   open_scale (a curtain, squeezed towards its origin; stops nobody until it is shut). Leaves with the same `door` and the same parent move together.
##   use_name = the word in the hint; open_time = seconds, if not TIME; use_flying = 1: also in free flight. An open door is also used by looking at its opening: a sliding door may be gone in its wall.
## - toggles: the control has cycle = "rings,frames,empty" and cycle_id; things with cycle_show = "id:rings" are there only while that is chosen.
##   A control can also change materials: cycle_materials = "white>black,roll>roll_black" (one name per choice, all but the first are on the control itself),
##   on the meshes named in cycle_objects = "a,b,c", or on all that use them. Every change is told by the signal `chosen`.
## - ways: go_to = [x, y, z, and the point to look at x, y, z] puts the player there at once, in the axes of the thing's parent; use_hint = the words after "E".
##   With go_jump = 1 only for somebody in mid-air.
## - displays (group "cell_displays", stable/display/): what they answer to a line of sight goes before everything behind them.
## Player: CharacterBody3D in group "player". While its _physics_process is off (flying) only things with use_flying can be used.

signal chosen(id: String, what: String)   # a toggle was used

const REACH := 2.5
const TIME := 1.0                 # seconds for a gate or door
const DOORS := {                  # node name -> [word in the hint, open angle in degrees about Y]
	"pen_gate_north": ["gate", 100.0],
	"pen_gate_south": ["gate", 100.0],
	"gazebo_cage_door_01": ["cage door", 90.0],   # gazebo/notes.md
}
const SWITCH := "pen_ring_switch"  # ring script: speed_step 0..3, next_speed_step()
const BOOK := "pen_table_book"     # ring script: lead_straps 1 or 6, toggle_lead_straps()
const CUP := "pen_table_cup"       # ring script: lead_count 0..4, next_lead_count()
## the ring things: node name -> the function that E calls, found on the node itself or above it
const CALLS := {SWITCH: "next_speed_step", BOOK: "toggle_lead_straps", CUP: "next_lead_count"}

var smooth := false                # the doors move with the pictures, not with the steps of the physics (graphics.gd)
var target: Node3D                 # the usable thing looked at, or null
var _moving: Array[Node3D] = []
var _hint := Label.new()
var _open: Array[Node3D] = []      # doors that are not quite shut
var _stay: Variant                 # where a flying player stays while E is still down: there E also means up
var _choice := {}                  # cycle_id -> number of the choice
var _options := {}                 # cycle_id -> the choices


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS     # so that the hint also goes away on pause
	process_physics_priority = 10               # after the menu has moved a flying player
	_hint.visible = false
	_hint.add_theme_font_size_override("font_size", 22)
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(_hint)
	for node: Node in get_tree().root.find_children("*", "", true, false):      # in a normal start the main scene is in the tree before any _ready runs
		_added(node)
	get_tree().node_added.connect(_added)


func _process(delta: float) -> void:
	if smooth and not get_tree().paused:
		var steps := maxi(1, ceili(delta * 60.0))          # after a long picture no gate jumps past the player
		for i in steps:
			_move_doors(delta / steps)


func _physics_process(delta: float) -> void:
	if get_tree().paused:
		target = null
		_hint.visible = false
		return
	if not smooth:
		_move_doors(delta)
	if _stay != null and _flying() and _player() and Input.is_physical_key_pressed(KEY_E):
		_player().global_position = _stay
	else:
		_stay = null
	target = _look()
	_hint.visible = target != null
	if target:
		var view := get_viewport().get_visible_rect().size
		var s := view.y / 900.0
		scale = Vector2(s, s)
		_hint.text = "E  " + _text(target)
		_hint.reset_size()
		_hint.position = Vector2((view.x / s - _hint.size.x) / 2.0, 800)


func _unhandled_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo or k.physical_keycode != KEY_E or get_tree().paused:
		return
	if is_instance_valid(target):
		if _flying():
			_stay = _player().global_position
		use(target)
		get_viewport().set_input_as_handled()


func use(thing: Node3D) -> void:
	if thing.has_meta("display"):
		thing.get_meta("display").use(thing)
		return
	var name_ := String(thing.name)
	if _extras(thing).has("cycle"):
		_next_choice(String(_extras(thing).cycle_id))
	elif _extras(thing).has("go_to"):
		var v: Array = _extras(thing).go_to
		var from := thing.get_parent() as Node3D
		var way := [from.to_global(Vector3(v[0], v[2], -v[1])), from.to_global(Vector3(v[3], v[5], -v[4]))]
		_player().callv("put" if _player().has_method("put") else "place", way)
	elif _is_door(thing):
		var open: bool = not thing.get_meta("use_open", false)
		for leaf in _leaves(thing):
			_know(leaf)
			leaf.set_meta("use_open", open)
			if leaf not in _moving:
				_moving.append(leaf)
	else:
		var ring := _ring(thing, CALLS[name_])
		ring.call(CALLS[name_])


func _text(thing: Node3D) -> String:
	if thing.has_meta("display"):
		return thing.get_meta("display").hint(thing)
	var name_ := String(thing.name)
	var e := _extras(thing)
	if e.has("cycle"):
		return "%s: %s" % [e.get("use_name", "change"), _options[String(e.cycle_id)][_choice[String(e.cycle_id)]]]
	if e.has("go_to"):
		return e.use_hint
	if _is_door(thing):
		return "%s %s" % ["close" if thing.get_meta("use_open", false) else "open", DOORS[name_][0] if DOORS.has(name_) else e.get("use_name", "door")]
	var ring := _ring(thing, CALLS[name_])
	if name_ == SWITCH:
		return "ring speed: %s" % ["off", "1", "2", "3"][ring.speed_step]
	if name_ == BOOK:
		return "straps per lead: %d" % ring.lead_straps
	return "leads on the ring: %d" % ring.lead_count


func _extras(node: Node) -> Dictionary:
	var e: Variant = node.get_meta("extras", {})
	return e if e is Dictionary else {}


func _is_door(node: Node) -> bool:
	return node is Node3D and (DOORS.has(String(node.name)) or ["open_deg", "open_vec", "open_path", "open_scale"].any(func(k: String) -> bool: return _extras(node).has(k)))


## Remembers the shut place, once.
func _know(door: Node3D) -> void:
	if not door.has_meta("use_at"):
		door.set_meta("use_at", 0.0)
		door.set_meta("use_closed", door.transform)


## All leaves of the same door. Looked for once: a floor has hundreds of objects, and a curtain with ten rings asks ten times in every step.
var _leaves_of := {}
func _leaves(door: Node3D) -> Array[Node3D]:
	if not _leaves_of.has(door):
		var all := _find_leaves(door)
		for leaf in all:
			_leaves_of[leaf] = all
	return _leaves_of[door]


func _find_leaves(door: Node3D) -> Array[Node3D]:
	var all: Array[Node3D] = [door]
	var id: Variant = _extras(door).get("door")
	if id != null:
		for other in door.get_parent().get_children():
			if other != door and _is_door(other) and _extras(other).get("door") == id:
				all.append(other)
	return all


## The places a sliding door passes, measured from closed; empty for a door that turns.
func _path(door: Node3D) -> PackedVector3Array:
	var e := _extras(door)
	var v: Array = e.get("open_path", e.get("open_vec", []))
	var path := PackedVector3Array()
	for i in range(0, v.size() - 2, 3):
		path.append(Vector3(v[i], v[i + 2], -v[i + 1]))
	return path


## Where the door is (in its parent) when it is open by `at`, 0 to 1.
func _pose(door: Node3D, at: float) -> Transform3D:
	var pose: Transform3D = door.get_meta("use_closed")
	var e := _extras(door)
	var t := smoothstep(0.0, 1.0, at)
	var angle := deg_to_rad(DOORS[String(door.name)][1] if DOORS.has(String(door.name)) else float(e.get("open_deg", 0.0))) * t
	match String(e.get("open_axis", "z")).to_lower():
		"x": pose.basis = pose.basis * Basis(Vector3.RIGHT, angle)
		"y": pose.basis = pose.basis * Basis(Vector3.FORWARD, angle)
		_: pose.basis = Basis(Vector3.UP, angle) * pose.basis
	if e.has("open_scale"):
		var v: Array = e.open_scale
		pose.basis = pose.basis.scaled_local(Vector3.ONE.lerp(Vector3(v[0], v[2], v[1]), t))
	var path := _path(door)
	var length := 0.0
	var last := Vector3.ZERO
	for p in path:
		length += last.distance_to(p)
		last = p
	var left := length * t
	last = Vector3.ZERO
	for p in path:
		var part := last.distance_to(p)
		if left <= part or p == path[-1]:
			last = last.lerp(p, clampf(left / maxf(part, 0.001), 0.0, 1.0))
			break
		left -= part
		last = p
	pose.origin += last
	return pose


## The node above `thing` that has the ring's functions; null with an older pen_ring.gd.
func _ring(thing: Node, method: String) -> Node:
	while thing and not thing.has_method(method):
		thing = thing.get_parent()
	return thing


func _player() -> CharacterBody3D:
	return get_tree().get_first_node_in_group("player") as CharacterBody3D


func _flying() -> bool:
	var player := _player()
	return player == null or not player.is_physics_processing()


func _look() -> Node3D:
	var camera := get_viewport().get_camera_3d()
	if camera == null or _player() == null or not _player().is_ancestor_of(camera):
		return null
	var from := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from - camera.global_basis.z * REACH)
	query.exclude = [_player().get_rid()]
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	var thing: Node3D
	var node: Node = hit.get("collider")
	while node and thing == null:
		if _is_door(node) or _extras(node).has("cycle") or (_extras(node).has("go_to") and not (_extras(node).get("go_jump", 0) and _player().is_on_floor())) or (CALLS.has(String(node.name)) and _ring(node, CALLS[String(node.name)])):
			thing = node as Node3D
		node = node.get_parent()
	var near := from.distance_to(hit.position) if hit else REACH
	for door in _open:
		# a leaf that stays in sight can be used itself: whatever is usable behind its doorway goes first
		if not is_instance_valid(door) or not door.is_visible_in_tree() or (thing and not _hides(door)):
			continue
		var far := _opening(door, from, query.to)
		if far < near:
			near = far
			thing = door
	for hud in get_tree().get_nodes_in_group("cell_displays"):
		var display_hit: Node3D = hud.hit(from, from - camera.global_basis.z * near)
		if display_hit:
			return null if _flying() else display_hit
	return null if thing and _flying() and not _extras(thing).get("use_flying", 0) else thing


## Does it leave its doorway for good when it opens? It slides, gathers, or runs round a far axis like the doors of a round cabin.
func _hides(door: Node3D) -> bool:
	var box := _slab(door)
	var near := Vector3.ZERO.clamp(box.position, box.end)
	return not _path(door).is_empty() or _extras(door).has("open_scale") or Vector2(near.x, near.z).length() > 0.3


## How far along the line the doorway is that the door fills when it is shut; INF if the line misses it.
func _opening(door: Node3D, from: Vector3, to: Vector3) -> float:
	var parent := door.get_parent() as Node3D
	var shut: Transform3D = (parent.global_transform if parent else Transform3D()) * (door.get_meta("use_closed") as Transform3D)
	var a := shut.affine_inverse() * from
	var b := shut.affine_inverse() * to
	var box := _slab(door)
	var hit: Variant = box.intersects_segment(b, a) if box.has_point(a) else box.intersects_segment(a, b)      # from inside a cabin: where the line leaves it
	return from.distance_to(shut * (hit as Vector3)) if hit != null else INF


func _move_doors(delta: float) -> void:
	for i in range(_moving.size() - 1, -1, -1):
		if not is_instance_valid(_moving[i]):
			_moving.remove_at(i)
	var next := {}                       # leaf -> how far open after this step
	for door in _moving:
		next[door] = move_toward(float(door.get_meta("use_at")), 1.0 if door.get_meta("use_open") else 0.0, delta / float(_extras(door).get("open_time", TIME)))
	var blocked := {}                    # first leaf of a door -> is the player in its way?
	for door: Node3D in next:
		# wait until the way is free, all leaves together
		var all := _leaves(door)
		if not blocked.has(all[0]):
			blocked[all[0]] = all.any(func(leaf: Node3D) -> bool: return next.has(leaf) and _in_the_way(leaf, _pose(leaf, next[leaf])))
		if blocked[all[0]]:
			continue
		place(door, next[door])
		if next[door] == (1.0 if door.get_meta("use_open") else 0.0):
			_moving.erase(door)


## Puts the door where it is when it is open by `at`, 0 to 1.
func place(door: Node3D, at: float) -> void:
	_know(door)
	if at > 0.0 and door not in _open:
		_slab(door)                          # measured while it is shut
		_open.append(door)
	elif at == 0.0:
		_open.erase(door)
	door.transform = _pose(door, at)
	door.set_meta("use_at", at)
	if door.name.begins_with("sh_door_cell_"):
		for hud in get_tree().get_nodes_in_group("cell_displays"):
			if hud.cell == door.name.trim_prefix("sh_door_"):
				hud.set_door_open(at > 0.0)
	if _extras(door).has("open_scale"):
		_solid(door, at == 0.0)


## Would the door, moved to `pose`, come closer into the player than it is now?
func _in_the_way(door: Node3D, pose: Transform3D) -> bool:
	var player := _player()
	if player == null or _flying() or not door.is_inside_tree():
		return false
	var parent := door.get_parent() as Node3D
	var then := _gap(door, (parent.global_transform if parent else Transform3D()) * pose, player)
	return then < 0.04 and then < _gap(door, door.global_transform, player) - 0.0001


## Distance from the player's capsule to the door's colliders, if the door stood at `at`; below 0 it is inside.
func _gap(door: Node3D, at: Transform3D, player: CharacterBody3D) -> float:
	var radius := 0.3
	var height := 1.8
	for shape: CollisionShape3D in player.find_children("*", "CollisionShape3D", true, false):
		if shape.shape is CapsuleShape3D:
			radius = shape.shape.radius
			height = shape.shape.height
	var size := at.basis.get_scale()
	var back := Transform3D(at.basis.orthonormalized(), at.origin).affine_inverse()
	var best := INF
	for box in _slabs(door):
		var lo := box.position * size
		var hi := box.end * size
		for i in 14:                         # points on the capsule's axis, 10 cm apart or less
			var p := back * (player.global_position + Vector3.UP * lerpf(radius, height - radius, i / 13.0))
			best = minf(best, p.distance_to(p.clamp(lo, hi)))
	return best - radius


## Boxes round the collision shapes below the door, one per face, in the door's own space.
func _slabs(door: Node3D) -> Array[AABB]:
	if not door.has_meta("use_slabs"):
		var all: Array[AABB] = []
		for shape: CollisionShape3D in door.find_children("*", "CollisionShape3D", true, false):
			var into := door.global_transform.affine_inverse() * shape.global_transform
			if shape.shape is ConcavePolygonShape3D:
				var f: PackedVector3Array = into * (shape.shape as ConcavePolygonShape3D).get_faces()
				for i in range(0, f.size(), 3):
					var b := AABB(f[i], Vector3.ZERO).expand(f[i + 1]).expand(f[i + 2])
					if b not in all:
						all.append(b)
			else:
				all.append(into * shape.shape.get_debug_mesh().get_aabb())
		door.set_meta("use_slabs", all)
	return door.get_meta("use_slabs")


## One box round all of them.
func _slab(door: Node3D) -> AABB:
	var all := _slabs(door)
	return all.reduce(func(a: AABB, b: AABB) -> AABB: return a.merge(b)) if all else AABB()


# ---------------------------------------------------------------- toggles

func _added(node: Node) -> void:
	var e := _extras(node)
	if e.has("cycle"):
		var id := String(e.cycle_id)
		_options[id] = String(e.cycle).split(",")
		_choice[id] = _choice.get(id, 0)
		_show_choice.call_deferred(id)
	if e.has("cycle_show"):
		node.add_to_group("cycle_" + String(e.cycle_show).get_slice(":", 0))
		_show_choice.call_deferred(String(e.cycle_show).get_slice(":", 0))


func _shown(thing: Node, id: String) -> bool:
	return String(_extras(thing).cycle_show) == "%s:%s" % [id, _options[id][_choice[id]]]


func _next_choice(id: String) -> void:
	var before: int = _choice[id]
	_choice[id] = (before + 1) % _options[id].size()
	var player := _player()
	for thing: Node3D in get_tree().get_nodes_in_group("cycle_" + id):
		if _shown(thing, id) and player and _gap(thing, thing.global_transform, player) < 0.0:
			_choice[id] = before             # the player stands where it would appear
			return
	_show_choice(id)


func _show_choice(id: String) -> void:
	if not _options.has(id):
		return                               # no control: everything stays
	for thing: Node3D in get_tree().get_nodes_in_group("cycle_" + id):
		thing.visible = _shown(thing, id)
		_solid(thing, thing.visible)
	for s: Array in _swaps(id):
		if is_instance_valid(s[0]):
			(s[0] as MeshInstance3D).set_surface_override_material(s[1], s[2][mini(_choice[id], s[2].size() - 1)])
	chosen.emit(id, _options[id][_choice[id]])


## What the toggle's control changes: [mesh, surface, its material for every choice]. Collected at the first change, when every scene has its final materials.
var _swap := {}
func _swaps(id: String) -> Array:
	if _swap.has(id) or _choice[id] == 0:
		return _swap.get(id, [])
	_swap[id] = []
	for control: MeshInstance3D in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var e := _extras(control)
		if e.get("cycle_id") != id or not e.has("cycle_materials"):
			continue
		var on_it := {}
		for i in control.mesh.get_surface_count():
			on_it[control.get_active_material(i).resource_name] = control.get_active_material(i)
		var only: PackedStringArray = String(e.get("cycle_objects", "")).split(",", false)
		for mi: MeshInstance3D in get_tree().root.find_children("*", "MeshInstance3D", true, false):
			if mi == control or mi.mesh == null or (only.size() and not only.has(String(mi.name))):
				continue
			for i in mi.mesh.get_surface_count():
				var m := mi.get_active_material(i)
				for row: String in String(e.cycle_materials).split(","):
					var names := row.split(">")
					if m and m.resource_name == names[0]:
						_swap[id].append([mi, i, Array(names).map(func(n: String) -> Material: return m if n == names[0] else on_it[n])])
	return _swap[id]


## Switches the thing's collision; one that is off for a reason of its own (a drawn curtain in a hidden choice) stays off.
func _solid(thing: Node3D, on: bool) -> void:
	thing.set_meta("use_off", not on)
	for shape: CollisionShape3D in thing.find_children("*", "CollisionShape3D", true, false):
		var node: Node = shape
		while node and not node.get_meta("use_off", false):
			node = node.get_parent()
		shape.set_deferred("disabled", node != null)
