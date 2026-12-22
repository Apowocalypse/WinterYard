extends CanvasLayer
## Use things by looking at them and pressing E. Autoload it as Interact.
## Finds by node name, under any parent: gates and the cage door, the ring's speed switch, the notebook, the cup.
## Player: CharacterBody3D in group "player". Off while its _physics_process is off (flying).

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

var target: Node3D                 # the usable thing looked at, or null
var _moving: Array[Node3D] = []
var _hint := Label.new()


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS     # so that the hint also goes away on pause
	_hint.visible = false
	_hint.add_theme_font_size_override("font_size", 22)
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(_hint)


func _physics_process(delta: float) -> void:
	if get_tree().paused:
		target = null
		_hint.visible = false
		return
	_move_doors(delta)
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
	if is_instance_valid(target) and _flying() == false:
		use(target)
		get_viewport().set_input_as_handled()


func use(thing: Node3D) -> void:
	var name_ := String(thing.name)
	if DOORS.has(name_):
		thing.set_meta("use_open", not thing.get_meta("use_open", false))
		if not thing.has_meta("use_at"):
			thing.set_meta("use_at", 0.0)
			thing.set_meta("use_closed", thing.rotation.y)
		if thing not in _moving:
			_moving.append(thing)
	else:
		var ring := _ring(thing, CALLS[name_])
		ring.call(CALLS[name_])


func _text(thing: Node3D) -> String:
	var name_ := String(thing.name)
	if DOORS.has(name_):
		return "%s %s" % ["close" if thing.get_meta("use_open", false) else "open", DOORS[name_][0]]
	var ring := _ring(thing, CALLS[name_])
	if name_ == SWITCH:
		return "ring speed: %s" % ["off", "1", "2", "3"][ring.speed_step]
	if name_ == BOOK:
		return "straps per lead: %d" % ring.lead_straps
	return "leads on the ring: %d" % ring.lead_count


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
	if camera == null or _flying() or not _player().is_ancestor_of(camera):
		return null
	var from := camera.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from - camera.global_basis.z * REACH)
	query.exclude = [_player().get_rid()]
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	var node: Node = hit.get("collider")
	while node:
		var name_ := String(node.name)
		if DOORS.has(name_):
			return node as Node3D
		if CALLS.has(name_) and _ring(node, CALLS[name_]):
			return node as Node3D
		node = node.get_parent()
	return null


func _move_doors(delta: float) -> void:
	for i in range(_moving.size() - 1, -1, -1):
		if not is_instance_valid(_moving[i]):
			_moving.remove_at(i)
			continue
		var door := _moving[i]
		var goal := 1.0 if door.get_meta("use_open") else 0.0
		var at := move_toward(float(door.get_meta("use_at")), goal, delta / TIME)
		var angle: float = door.get_meta("use_closed") + deg_to_rad(DOORS[String(door.name)][1]) * smoothstep(0.0, 1.0, at)
		if _in_the_way(door, angle):
			continue                      # wait until the way is free
		door.rotation.y = angle
		door.set_meta("use_at", at)
		if at == goal:
			_moving.remove_at(i)


## Would the door, turned to `angle`, come closer into the player than it is now?
func _in_the_way(door: Node3D, angle: float) -> bool:
	var player := _player()
	var box := _slab(door)
	if player == null or box.size == Vector3.ZERO or not door.is_inside_tree():
		return false
	var radius := 0.3
	var height := 1.8
	for shape: CollisionShape3D in player.find_children("*", "CollisionShape3D", true, false):
		if shape.shape is CapsuleShape3D:
			radius = shape.shape.radius
			height = shape.shape.height
	var now := _gap(door.global_transform, box, player.global_position, height)
	var turned := Transform3D(Basis.from_euler(Vector3(door.rotation.x, angle, door.rotation.z)).scaled_local(door.scale), door.position)
	var parent := door.get_parent() as Node3D
	var then := _gap((parent.global_transform if parent else Transform3D()) * turned, box, player.global_position, height)
	return then < radius + 0.04 and then < now - 0.0001


## Level distance from the player's axis to the door's collider box; INF if above or below it.
func _gap(door: Transform3D, box: AABB, feet: Vector3, height: float) -> float:
	var p := door.affine_inverse() * feet
	if p.y >= box.end.y or p.y + height <= box.position.y:
		return INF
	return Vector2(p.x - clampf(p.x, box.position.x, box.end.x), p.z - clampf(p.z, box.position.z, box.end.z)).length()


## Box round all collision shapes below the door, in the door's own space.
func _slab(door: Node3D) -> AABB:
	if not door.has_meta("use_slab"):
		var box := AABB()
		for shape: CollisionShape3D in door.find_children("*", "CollisionShape3D", true, false):
			var b: AABB = door.global_transform.affine_inverse() * shape.global_transform * shape.shape.get_debug_mesh().get_aabb()
			box = b if box.size == Vector3.ZERO else box.merge(b)
		door.set_meta("use_slab", box)
	return door.get_meta("use_slab")
