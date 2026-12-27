extends Node3D
## The whole place: yard, main house, stable and the street before the shop. Plan coordinates (x east, y north, z up; origin = south-west corner of the house) are Godot's (x, z, -y).
## 1-8 places in the yard (7 the stable, again: its next place), 9 the street before the shop (again: across the street, bus stop, rooms of the house), N day or dusk, L all lights, K snowfall, F fog,
## E uses what you look at, Esc menu, F1 settings, F2 fly, F12 picture (with Shift: and a note), F11 full screen.

## the place: stand here (plan x, y), look at (x, y, height). The game begins before the shop: HOUSE_SPOTS["street door"]
const PLACES := {
	"yard door": [Vector2(12.4, 21.4), Vector3(9.0, 48.0, 1.5)],
	"pen": [Vector2(1.6, 45.2), Vector3(0.6, 57.0, 1.3)],
	"crossroads": [Vector2(12.6, 133.0), Vector3(11.0, 146.0, 1.6)],
	"court": [Vector2(-54.0, 166.0), Vector3(-90.0, 154.0, -1.0)],
	"gazebo": [Vector2(-18.6, 129.6), Vector3(-27.2, 136.6, 2.2)],
	"spring": [Vector2(34.2, 153.4), Vector3(43.0, 159.8, 1.6)],
	"start line": [Vector2(96.4, 148.5), Vector3(98.0, 132.0, 0.6)],
	"stable": [Vector2(26.6, 186.6), Vector3(29.0, 199.6, 2.2)],
	"aerial": [Vector2(12.0, -34.0), Vector3(12.0, 96.0, 0.0)],
}
const AERIAL_HEIGHT := 62.0
## 9, one after the other: stand (plan x, y, floor), look at
const HOUSE_SPOTS := {
	"street door": [Vector3(13.4, -3.9, 0.0), Vector3(11.0, 0.0, 2.2)],
	"across the street": [Vector3(9.6, -17.4, 0.0), Vector3(13.0, 0.0, 3.6)],
	"bus stop": [Vector3(32.4, -17.4, 0.0), Vector3(39.0, -13.6, 1.5)],
	"shop": [Vector3(12.0, 2.4, 0.0), Vector3(10.2, 7.6, 1.2)],
	"back foyer": [Vector3(12.7, 14.6, 0.0), Vector3(12.3, 20.0, 1.4)],
	"workshop": [Vector3(5.6, 14.4, 3.6), Vector3(4.4, 19.0, 4.7)],
	"Cyn's living room": [Vector3(8.9, 6.3, 3.6), Vector3(2.2, 10.6, 4.65)],
	"Cinni's living room": [Vector3(16.6, 7.6, 3.6), Vector3(22.0, 10.4, 4.6)],
	"training floor": [Vector3(11.8, 4.6, 6.9), Vector3(15.6, 10.2, 7.85)],
	"window over the yard": [Vector3(8.0, 18.2, 6.9), Vector3(6.0, 60.0, 0.0)],
}
## 7, after the place before the doors; measured from the stable's own corner
const STABLE_SPOTS := {
	"carriage": [Vector3(8.9, 5.6, 0.0), Vector3(6.2, 9.0, 1.0)],
	"aisle": [Vector3(5.7, 14.0, 0.0), Vector3(5.5, 24.0, 1.6)],
	"third cell": [Vector3(1.6, 20.9, 0.0), Vector3(3.7, 20.3, 1.4)],
	"vet room": [Vector3(8.8, 26.0, 0.0), Vector3(12.0, 31.0, 1.2)],
	"just inside the doors": [Vector3(6.3, 3.0, 0.0), Vector3(6.3, 0.0, 1.5)],
}
const YARD_DOOR := Vector3(12.4, 1.6, -20.0)
const HOUSE_ROOF := [Vector2(12.4, 20.5), Vector2(0.8, 0.5), 2.7]     # the canopy over the yard door keeps the flakes off, too
const STABLE_RIDGE := 6.2
## no flakes: canopy over the yard door, shops north and south with their canopies, bus shelter, the houses across both ends (centre, half sizes, height)
const ROOFS := [HOUSE_ROOF, [Vector2(12, 9.4), Vector2(160, 10.6), 4.3], [Vector2(12, -25.45), Vector2(160, 7.55), 11.5], [Vector2(36, -15.5), Vector2(2.1, 0.8), 2.6],
	[Vector2(-155, -6.5), Vector2(7, 26.5), 14.0], [Vector2(179, -6.5), Vector2(7, 26.5), 14.0]]
## the yard's two lamp posts before the stable (their numbers in the yard) stand symmetrical to its doors (x = 29), clear of the open leaves
const DOOR_POSTS := {3: Vector2(24.7, 197.2), 4: Vector2(33.3, 197.2)}
## the yard's lamp posts on the walls of the two buildings: paler and weaker than on the snow, or bricks turn orange and graphite brown
const SHELL := 1 << 18                   # the layer of both buildings' outer walls
const PANES := 1 << 17                   # and of their windows
const WALL_LAMP := [Color(1.0, 0.90, 0.78), 0.4]

@onready var player: CharacterBody3D = $player
@onready var yard: Node3D = $yard
@onready var house: Node3D = $house
@onready var stable: Node3D = $stable
@onready var street: Node3D = $street
var tour := {KEY_7: 0, KEY_9: 0}         # the next place of the house and the stable
var _asked: Array[Array] = []            # [stand-in that the building switches, the real node, is it needed?]
var _wall_lamps := {}                    # a lamp's second light, for the walls only -> the yard's own one
var _yard_door: Node3D
var _stable_doors: Array[Node]
var _ways: Array[Node]                    # out of the back foyer towards the shop
var _mirror_drawn := false
var _probes: Array[Node]                  # whose turn to be captured has not come yet
var _hot_water: Array[MeshInstance3D]
var _water_eye := Vector3.INF             # from where the hot water was last looked for


func _ready() -> void:
	DebugMenu.map = self
	_share_textures()
	_find_hot_water()
	_yard_door = house.find_child("sh_door_yard", true, false)
	_ways = [house.find_child("f1_fitting_passage_curtain", true, false), house.find_child("sh_door_lobby_foyer", true, false)]
	_stable_doors = stable.find_children("sh_slide_main_*", "Node3D", true, false)
	_roofs()
	_door_posts()
	_pale_walls()
	_shade(house, AABB(Vector3(0.35, 0.05, -19.65), Vector3(23.3, 10.2, 19.3)))
	_shade(stable, AABB(Vector3(0.35, 0.05, -31.65), Vector3(11.9, 3.7, 31.3)))
	_take_over(house.floors, [Callable(), _shop_seen, Callable(), Callable()])
	_take_over(stable.parts, [Callable(), _stable_seen, _stable_seen, _stable_seen])
	process_priority = 10                                    # after the buildings
	set_dusk(false)
	go_in(HOUSE_SPOTS["street door"], house)
	_queue_probes()


## no flakes in the stable's roof, under the canopy and in the street's houses (the yard knows only the plan's boxes)
func _roofs() -> void:
	for m: ShaderMaterial in yard._snow_mats:
		var at: PackedVector4Array = m.get_shader_parameter("roof_at")
		var size: PackedVector4Array = m.get_shader_parameter("roof_size")
		var i := size.find(Vector4(0, 0, 0, 0))
		for r: Array in ROOFS:
			at[i] = Vector4(r[0].x, -r[0].y, 1, 0)
			size[i] = Vector4(r[1].x, r[1].y, r[2], 1)
			i += 1
		for k in size.size():
			if absf(at[k].x - 29.0) < 0.1 and absf(at[k].y + 215.6) < 0.1:
				size[k].z = STABLE_RIDGE
		m.set_shader_parameter("roof_at", at)
		m.set_shader_parameter("roof_size", size)


func _door_posts() -> void:
	for i: int in DOOR_POSTS:
		var post := yard.get_node("lamp_%02d" % i) as Node3D
		var at: Vector2 = DOOR_POSTS[i]
		if Vector2(post.position.x - at.x, -post.position.z - at.y).length() > 4.0:
			push_warning("lamp_%02d no longer stands before the stable: left where it is" % i)
			continue
		var sunk := post.position.y - ground(post.position.x + 0.6, -post.position.z)       # beside the post, not on it
		post.position = Vector3(at.x, ground(at.x, at.y) + clampf(sunk, -0.06, 0.0), -at.y)
		post.rotation.y = 0.0


func _pale_walls() -> void:
	for d: Dictionary in yard._lights:
		var l: Light3D = d.node
		var reach: float = d.values[4]
		if AABB(Vector3(0, 0, -20), Vector3(24, 10, 20)).grow(reach).has_point(l.global_position) or AABB(Vector3(22.7, 0, -231.6), Vector3(12.6, STABLE_RIDGE, 32)).grow(reach).has_point(l.global_position):
			var wall: Light3D = l.duplicate()
			wall.transform = Transform3D()
			wall.light_color = WALL_LAMP[0]
			l.add_child(wall)                           # goes out with it
			wall.light_cull_mask = SHELL
			l.light_cull_mask &= ~(SHELL | PANES)          # on glass a lamp is only a glaring spot
			_wall_lamps[wall] = l


## a box that only throws a shadow: no sunbeams through the windows of a building onto the snow behind it (indoors the sun is baked)
func _shade(building: Node3D, box: AABB) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "shade"
	mi.mesh = BoxMesh.new()
	(mi.mesh as BoxMesh).size = box.size
	mi.position = box.get_center()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	building.add_child(mi)


# ---------------------------------------------------------------- what is drawn

## The buildings show and hide their floors themselves, by distance. They now do it to stand-ins; the real floor also asks whether anybody can look in.
func _take_over(parts: Array[Node3D], needed: Array) -> void:
	for i in parts.size():
		if (needed[i] as Callable).is_valid():
			var real := parts[i]
			parts[i] = Node3D.new()
			parts[i].name = "asks_for_" + real.name
			real.get_parent().add_child(parts[i])
			_asked.append([parts[i], real, needed[i]])


func _in_house(p: Vector3) -> bool:
	return p.x > 0.0 and p.x < 24.0 and p.z < 0.0 and p.z > -20.0 and p.y < 10.4


func _in_stable(p: Vector3) -> bool:
	return p.x > 22.7 and p.x < 35.3 and p.z < -199.6 and p.z > -231.6 and p.y < STABLE_RIDGE


## the ground floor, from the yard: its windows there are frosted, but the yard door has a clear pane; from PANE_REACH on it is a few dots wide
const PANE_REACH := 40.0
func _shop_seen(eye: Vector3) -> bool:
	return _in_house(eye) or eye.z > -20.0 or eye.y > 6.0 or eye.distance_to(YARD_DOOR) < PANE_REACH or _open(_yard_door) or house.warm > 0


## and out through the same pane: from the back foyer, and from the rooms beside it when their doors stand open
func _pane_near(eye: Vector3) -> bool:
	return eye.z < -10.4


## does one see from the back foyer into the shop, and so through its windows onto the street?
func _through() -> bool:
	return _ways.any(_open)


## the street: all of it from itself, from every room of the house and from high up; from the yard only what looks over the shops; from the shut stable nothing
func _street_seen(eye: Vector3) -> int:
	if house.warm > 0 or eye.z > -20.0 or eye.y > 14.0 or (eye.y > 4.0 and eye.z > -60.0):
		return street.ALL
	if _in_stable(eye) and not _stable_doors.any(_open):
		return street.NOTHING
	return street.ALL if eye.distance_to(YARD_DOOR) < 90.0 and _through() else street.OVER_THE_ROOFS


## the stable's windows lie above eye level and show the roof from outside
func _stable_seen(eye: Vector3) -> bool:
	return _in_stable(eye) or eye.y > 3.0 or _stable_doors.any(_open) or stable.warm > 0


func _open(door: Node3D) -> bool:
	return float(door.get_meta("use_at", 0.0)) > 0.0


## A mirror's picture has a format of its own, and the first one ever drawn held the game up for 50 ms. So one is drawn at the start, while the
## buildings make their probes; the house switches it off again in the next frame.
func _draw_a_mirror() -> void:
	var view: Dictionary = house._views[0]
	var spot: Array = HOUSE_SPOTS["Cyn's living room"]
	view.port.size = Vector2i(832, 1120)
	view.cam.environment = house._plain_environment()
	view.cam.look_at_from_position(house.plan(spot[0].x, spot[0].y, spot[0].z + 1.7), house.plan(spot[1].x, spot[1].y, spot[1].z))
	view.port.render_target_update_mode = SubViewport.UPDATE_ONCE


func _process(_delta: float) -> void:
	Engine.max_fps = DebugMenu.graphics.top if house.warm <= 0 and stable.warm <= 0 else 0     # new light takes a number of frames: as fast as they come
	if _probes:
		_probes.pop_front().layers = house.PROBES
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	if not _mirror_drawn and house.warm > 0:
		_mirror_drawn = true
		_draw_a_mirror()
	var eye := cam.global_position
	for a in _asked:
		var on: bool = a[0].visible and a[2].call(eye)
		if a[1].visible != on:
			a[1].visible = on
	street.show_for(_street_seen(eye), eye)
	# nobody sees the yard's things from the street, from the ground floor and from the shut stable; at the start all is drawn once, or the yard door opens with a jerk
	var blind: bool = house.warm <= 0 and ((eye.z > -20.0 and eye.y < 3.4 and not _open(_yard_door) and not _pane_near(eye)) or (_in_stable(eye) and not _stable_doors.any(_open)))
	for part in ["pen", "court", "gazebo", "spring"]:
		var n := yard.get_node(part) as Node3D
		if n.visible == blind:
			n.visible = not blind
	house.get_node("back").visible = not blind             # bench, ivy and trellis at the yard door
	if not blind and eye.distance_to(_water_eye) > 0.3:
		_water_eye = eye
		var seen := _water_seen(eye)
		for mi in _hot_water:
			mi.visible = seen


## The engine captures one room after the other, in the order in which they first came into any camera's view. So they come one per frame, the nearest first.
func _queue_probes() -> void:
	var at := player.global_position
	_probes = get_tree().get_nodes_in_group("room_probes")
	_probes.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	for p: ReflectionProbe in _probes:
		p.layers = 0


const HILLS := 1 << 19                    # a second collision layer for the yard's snow, for this question alone

## The hot water asks for a copy of the whole picture, even behind a hill. It is left out where the snow hides it; walls do not count, for their windows.
func _find_hot_water() -> void:
	var pool := yard.get_node("spring")
	for body: StaticBody3D in yard.get_node("terrain").find_children("*", "StaticBody3D", true, false) + [pool.get_node("model/ground")]:
		body.collision_layer |= HILLS
	for mi: MeshInstance3D in pool.find_children("*", "MeshInstance3D", true, false):
		if range(mi.mesh.get_surface_count()).any(func(i: int) -> bool: return mi.get_active_material(i) == pool._materials.get("water_hot_spring")):
			_hot_water.append(mi)


## Rays to a net of points half a metre above it: they see the eye before the water itself does.
func _water_seen(eye: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	for mi in _hot_water:
		var box := mi.global_transform * mi.get_aabb()
		for x in 7:
			for z in 9:
				var to := box.position + box.size * Vector3(x / 6.0, 1.0, z / 8.0) + Vector3(0, 0.5, 0)
				if space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, to, HILLS)).is_empty():
					return true
	return false


## Pictures that are the same byte for byte (the import notes a checksum) come from many files: the first one serves all, 70 MB less.
func _share_textures() -> void:
	var first := {}
	var one := func(t: Variant) -> Variant:
		if not t is CompressedTexture2D or t.load_path == "":
			return t
		var file: String = t.load_path
		var sum := FileAccess.get_file_as_string(file.left(file.rfind("-") + 33) + ".md5").get_slice("dest_md5=", 1)
		return first.get_or_add(sum if sum else file, t)
	var mats := {}
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if mi.mesh:
			for i in mi.mesh.get_surface_count():
				mats[mi.mesh.surface_get_material(i)] = true
				mats[mi.get_active_material(i)] = true
	for m: Material in house._mats.values() + stable._mats.values():
		mats[m] = true
	for m: Material in mats:
		if m is BaseMaterial3D:
			for i in BaseMaterial3D.TEXTURE_MAX:
				m.set_texture(i, one.call(m.get_texture(i)))
		elif m is ShaderMaterial and m.shader:
			for u: Dictionary in m.shader.get_shader_uniform_list():
				if u.type == TYPE_OBJECT:
					m.set_shader_parameter(u.name, one.call(m.get_shader_parameter(u.name)))
	for same: Dictionary in [house._same, stable._same]:
		for k: String in same:
			same[k] = one.call(same[k])


# ---------------------------------------------------------------- places

func go(place: String) -> void:
	var p: Array = PLACES[place]
	var high := place == "aerial"
	var y := AERIAL_HEIGHT if high else ground(p[0].x, p[0].y) + 0.05
	player.put(Vector3(p[0].x, y, -p[0].y), Vector3(p[1].x, p[1].z, -p[1].y), high)


## The n-th place of a key; pressed again, the key goes on from there.
func visit(k: Key, n := 0) -> void:
	for other: Key in tour:
		tour[other] = 0                              # from anywhere else it begins at the door again
	if k == KEY_9:
		go_in(HOUSE_SPOTS.values()[n], house)
		tour[k] = (n + 1) % HOUSE_SPOTS.size()
	elif k == KEY_7 and n > 0:
		go_in(STABLE_SPOTS.values()[n - 1], stable)
		tour[k] = (n + 1) % (STABLE_SPOTS.size() + 1)
	else:
		go(PLACES.keys()[k - KEY_0])
		tour[KEY_7] = int(k == KEY_7)


## a place in a building, whose corner is `at`
func go_in(spot: Array, at: Node3D) -> void:
	var where := func(v: Vector3) -> Vector3: return at.to_global(Vector3(v.x, v.z, -v.y))
	player.put(where.call(spot[0]) + Vector3(0, 0.03, 0), where.call(spot[1]))


## height of the snow, from the terrain itself
func ground(x: float, y: float) -> float:
	var from := Vector3(x, 3.0 if x > -140 else 30.0, -y)
	var ray := PhysicsRayQueryParameters3D.create(from + Vector3(0, 27, 0), from - Vector3(0, 40, 0))
	ray.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.position.y if hit else 0.0


func set_dusk(on: bool) -> void:
	yard.dusk = on
	house.dusk = on
	stable.dusk = on
	street.dusk = on
	for wall: OmniLight3D in _wall_lamps:
		var l: OmniLight3D = _wall_lamps[wall]
		wall.light_energy = l.light_energy * WALL_LAMP[1]
		wall.omni_range = l.omni_range


## the yard's lamps, and every building in the group "switch_lights"
func set_lights(on: bool) -> void:
	yard.set_lights(on)
	for building in get_tree().get_nodes_in_group("switch_lights"):
		building.set_lights(on)


func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo:
		return
	var k: Key = (e as InputEventKey).physical_keycode
	if k >= KEY_1 and k <= KEY_9:
		visit(k, tour.get(k, 0))
	elif k == KEY_N:
		set_dusk(not yard.dusk)
	elif k == KEY_L:
		set_lights(not yard.lights)
	elif k == KEY_K:
		yard.set_snowfall(not yard.snowfall)
	elif k == KEY_F:
		yard.set_fog(not yard.fog)
	elif k == KEY_F11:
		DebugMenu.graphics.switch_full()
