extends Node3D
## Seven plush dolls: hidden in the map, picked up with E, then they sit round a tiny campfire on top of the stable's cells.
## Child of the stable; what was found is not remembered: every start of the game begins with all dolls hidden.
## Works through the autoload Interact like the displays of the cells (group "cell_displays": hit, hint, use); in free flight, where Interact is off, by itself.

## Where the dolls are hidden, one entry each; a doll without one stays a silhouette at the fire. places.py works the places out.
## in: node of the map it belongs to: it is hidden and shown with it;  at: place in that building's own plan (x east, y north, z up);  looks: degrees, 0 east, 90 north;  lean: degrees tipped back, as a whole: the doll has one shape everywhere
## floor: height of what she rests on, if not her own;  room: light from above and from below, of the lamps, then of the day; left out: it stands under the sky, in the real light
## solid: the player can't walk into her while she sits there;  behind: the door that has to stand open;  reach: how far the simple collision of its seat (or the open doorway) lies before it, metres
const PLACES := {
	"violet": {"in": "house", "at": Vector3(9.915, 16.609, 10.756), "looks": 90.0, "lean": 39.0, "reach": 0.5},      # her folding chair in the stargazing spot
	"blue": {"in": "yard", "at": Vector3(-47.010, 84.717, 0.303), "looks": 196.0, "lean": 12.0, "reach": 0.45, "solid": true},      # against the snowman's back; places.py -- blue
	"red": {"in": "house/floor_02", "at": Vector3(0.469, 11.385, 5.793), "looks": 0.0, "behind": "f2_cyn_living_cupboard_door_02", "reach": 0.4,      # top shelf over Cyn's sink
		"room": [[Vector3(0.36, 0.31, 0.25), Vector3(0.22, 0.19, 0.15)], [Vector3(0.10, 0.10, 0.105), Vector3(0.07, 0.07, 0.07)]]},
	"yellow": {"in": "house/floor_01", "at": Vector3(10.934, 6.501, 1.091), "looks": 262.0, "lean": -86.0, "floor": 1.025, "reach": 0.15,           # asleep on the sales counter, beside the till: on the tips of her feet and of her hood
		"room": [[Vector3(0.62, 0.55, 0.46), Vector3(0.24, 0.21, 0.18)], [Vector3(0.22, 0.23, 0.25), Vector3(0.10, 0.10, 0.11)]]},
	"onyx": {"in": "yard/gazebo", "at": Vector3(-7.277, -12.097, 0.171), "looks": 45.0, "lean": 6.0, "reach": 0.5},      # in a corner of the padded cage beside the gazebo, between two chains
	"jade": {"in": "stable/carts", "at": Vector3(6.300, 9.659, 1.335), "looks": 270.0, "lean": 4.25, "reach": 0.5,      # on the seat of the carriage in the stable; one can still climb up to her
		"room": [[Vector3(0.75, 0.71, 0.65), Vector3(0.36, 0.34, 0.31)], [Vector3(0.10, 0.105, 0.12), Vector3(0.055, 0.055, 0.06)]]},
	"silver": {"in": "street/street_vehicles/st_vehicles_speeder_box/st_vehicles_speeder_box_tray/st_vehicles_speeder_box_seat", "at": Vector3.ZERO, "looks": 0.0, "behind": "st_vehicles_speeder_box_lid", "reach": 0.35,      # luggage box in the speeder's tail; its seat looks to the pavement
		"room": [[Vector3(0.55, 0.52, 0.48), Vector3(0.35, 0.33, 0.30)], [Vector3(0.45, 0.47, 0.50), Vector3(0.22, 0.22, 0.22)]]},
}
const HERE := Vector3(2.45, 21.0, 3.196)      # the fire, in the stable's plan: on the floor above the third cell, between two trusses
const ROOM := [[Vector3(0.24, 0.22, 0.19), Vector3(0.10, 0.09, 0.08)], [Vector3(0.10, 0.105, 0.115), Vector3(0.05, 0.05, 0.055)]]      # up there: lamps, daylight
const DAY_AT_DUSK := Vector3(0.085, 0.125, 0.235)      # as in stable.gd
const REST := Vector3(0.022, 0.03, 0.04)      # with the lamps out
const SEAT_R := 0.43                          # as in campfire.py
const SEAT_H := 0.0285
const STEP := 42.0
const COLOURS := preload("fumo_colours.gd").WHO
const OUTLINE := {"violet": Color("a24be0"), "blue": Color("2f7be0"), "red": Color("f0282b"), "yellow": Color("f5c81c"), "silver": Color("c4b4d2"), "onyx": Color("6a6cc0"), "jade": Color("22b04c")}
const LAYER := 1 << 12                        # dolls and camp: only the fire's own light shines on them
const REACH := 2.5                            # as in Interact
const HINT := "Pick up %s"
const FROM_BELOW := 2.6                       # below this height the front of the cells hides the whole camp

var cell := ""                                # Interact asks every display for the cell it belongs to
var found := {}                               # name -> true
var hidden := {}                              # name -> the doll in its hiding place
var _doors := {}                              # name -> the door before it, or null
var _seats := {}                              # name -> [silhouette, doll]
var _mats := {}
var _camp := Node3D.new()
var _meshes := {}                             # name in the models -> mesh
var _grey := {}                               # the doll's materials without colour, by name
var _sky_shader: Shader
var _figure: Mesh
var _light := OmniLight3D.new()
var _sparks := CPUParticles3D.new()
var _bulbs: ShaderMaterial
var _screen := CanvasLayer.new()
var _hint: Label
var _line: Label
var _line_left := 0.0
var _target: Node3D                           # looked at in flight
var _hold: Variant                            # where a flying player stays while E is still down: E also means up
var _state := []                              # dusk and lamps of stable and house, as last seen
var _lit: Array[Array] = []                   # [meshes, light of the room, which building]
var _house: Node3D
var _fire := 1.0

@onready var stable := get_parent() as Node3D
@onready var _menu := get_node_or_null("/root/DebugMenu")
@onready var _player := get_tree().get_first_node_in_group("player") as CharacterBody3D


func _ready() -> void:
	add_to_group("cell_displays")
	add_to_group("fumo_campfire")
	process_priority = 20                     # after the menu has moved a flying player
	process_physics_priority = 20
	position = plan(HERE)
	_house = _map().get_node_or_null("house") as Node3D
	for l: Node in get_tree().root.find_children("*", "Light3D", true, false):
		_keep_out(l)
	get_tree().node_added.connect(_keep_out)
	var model := preload("fumo_everyday.glb").instantiate()
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		_meshes[String(part.name)] = part.mesh
		for i in part.mesh.get_surface_count():
			_grey[part.mesh.surface_get_material(i).resource_name] = part.mesh.surface_get_material(i)
	model.free()
	_build()
	_build_screen()
	if not _map().is_node_ready():            # yard, house and street are built after the stable, and would dress the dolls like their own things
		await _map().ready
	reset()


static func plan(v: Vector3) -> Vector3:
	return Vector3(v.x, v.z, -v.y)


func _map() -> Node:
	return stable.get_parent() if stable and stable.get_parent() else self


func _keep_out(n: Node) -> void:
	if n is Light3D and n != _light:
		(n as Light3D).light_cull_mask &= ~LAYER


# ---------------------------------------------------------------- the menu's button, and Interact

## All dolls back into their hiding places.
func reset() -> void:
	found.clear()
	for who: String in hidden:
		if is_instance_valid(hidden[who]):
			hidden[who].queue_free()
	hidden.clear()
	_lit = _lit.filter(func(e: Array) -> bool: return e[3])
	for who: String in PLACES:
		var p: Dictionary = PLACES[who]
		var room := _map().get_node_or_null(p.in) as Node3D
		var door := _map().find_child(p.behind, true, false) as Node3D if p.has("behind") else null
		if room == null or (p.has("behind") and door == null):
			push_warning("campfire: no %s, so %s stays a silhouette" % [p.in if room == null else p.behind, who])
			continue
		var doll := _dressed(who, p.get("room", []), String(p.in).get_slice("/", 0), false)
		_doors[who] = door
		doll.name = "fumo_" + who
		doll.position = plan(p.at)
		doll.basis = Basis(Vector3.UP, deg_to_rad(p.looks + 90.0)) * Basis(Vector3.RIGHT, -deg_to_rad(p.get("lean", 0.0)))
		doll.set_meta("display", self)
		doll.set_meta("who", who)
		var body := doll.find_children("*", "MeshInstance3D", true, false)
		var size := (body[0] as MeshInstance3D).get_aabb()
		doll.set_meta("middle", size.get_center())
		if p.has("room"):                             # under the sky the sun and the lamps throw a shadow themselves
			var shadow := _card("contact", Vector2(size.size.x, size.size.z) * 1.3, 0)
			var level := doll.basis.inverse()      # flat on what she rests on, however she is tipped
			var below := doll.basis * size.get_center()
			shadow.basis = level * Basis(Vector3.RIGHT, -PI / 2.0)
			shadow.position = level * Vector3(below.x, float(p.get("floor", p.at.z)) - p.at.z + 0.005, below.z)
			doll.add_child(shadow)
			body.append(shadow)
		for mi: MeshInstance3D in body:
			mi.visibility_range_end = 30.0
		if p.has("solid"):
			var wall := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			shape.shape = BoxShape3D.new()
			shape.shape.size = Vector3(size.size.x + 0.05, 0.6, size.size.z + 0.10)      # higher than the player can step
			shape.position = Vector3(size.get_center().x, 0.3, size.get_center().z)
			wall.name = "solid"
			wall.add_child(shape)
			doll.add_child(wall)
		room.add_child(doll)
		hidden[who] = doll
	for who: String in _seats:
		_seats[who][0].visible = true
		_seats[who][1].visible = false
	_line_left = 0.0
	_state = []
	_count()


## The first doll on the way from `from` to `to`, or null.
func hit(from: Vector3, to: Vector3) -> Node3D:
	for who: String in hidden:
		var doll := hidden[who] as Node3D
		if not found.has(who) and doll.is_visible_in_tree() and _ajar(who) > 0.8 and Geometry3D.segment_intersects_sphere(from, to + from.direction_to(to) * float(PLACES[who].get("reach", 0.0)), doll.to_global(doll.get_meta("middle")), 0.115).size():
			return doll
	return null


## How far the door before it stands open, 0 to 1.
func _ajar(who: String) -> float:
	return float(_doors[who].get_meta("use_at", 0.0)) if is_instance_valid(_doors[who]) else 1.0


func hint(doll: Node3D) -> String:
	return HINT % String(doll.get_meta("who")).capitalize()


func use(doll: Node3D) -> void:
	bring(doll.get_meta("who"))


func set_door_open(_open: bool) -> void:
	pass


## The doll vanishes in a puff of sparkles and appears in its seat.
func bring(who: String) -> void:
	if found.has(who):
		return
	found[who] = true
	var title := who.capitalize()
	_say("%s is at the campfire now. %s" % [title, "All 7 are home!" if found.size() == 7 else "%d of 7 found." % found.size()])
	var doll := hidden.get(who) as Node3D
	if doll:
		_puff(doll.get_parent(), doll.transform * (doll.get_meta("middle") as Vector3), who)
		if doll.has_node("solid"):
			doll.get_node("solid").queue_free()
		var away := doll.create_tween()
		away.tween_property(doll, "scale", Vector3(1.12, 0.86, 1.12), 0.12).set_trans(Tween.TRANS_SINE)
		away.tween_property(doll, "scale", Vector3(0.02, 0.02, 0.02), 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		away.tween_callback(doll.hide)
	var seat: Array = _seats[who]
	var real := seat[1] as Node3D
	var come := real.create_tween()
	come.tween_interval(0.35)
	come.tween_callback(func() -> void:
		if found.has(who):                    # not hidden again meanwhile
			seat[0].visible = false
			real.visible = true
			_puff(_camp, real.position + Vector3(0, 0.09, 0), who)
			_count())
	come.tween_property(real, "scale", Vector3.ONE, 0.3).from(Vector3(0.5, 0.5, 0.5)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## With all seven at the fire the fairy lights go on and the sparks fly higher.
func _count() -> void:
	var all := found.size() == 7
	_sparks.amount = 30 if all else 9
	_sparks.initial_velocity_max = 0.34 if all else 0.20
	create_tween().tween_method(func(v: float) -> void: _bulbs.set_shader_parameter("own_light", v), 0.0, 2.4 if all else 0.0, 1.2 if all else 0.01)


# ---------------------------------------------------------------- every frame

func _process(delta: float) -> void:
	_line_left = maxf(_line_left - delta, 0.0)
	_line.modulate.a = minf(_line_left * 2.0, 1.0)
	_line.visible = _line_left > 0.0
	_hint.visible = _target != null and not (_menu and _menu.is_open)
	if _hint.visible or _line.visible:
		var view := get_viewport().get_visible_rect().size
		var s := view.y / 900.0
		_screen.scale = Vector2(s, s)
		for l: Array in [[_hint, 800.0], [_line, 752.0]]:
			l[0].reset_size()
			l[0].position = Vector2((view.x / s - l[0].size.x) / 2.0, l[1])
	_room_light()
	for who: String in hidden:                # nothing to draw behind a shut door
		if _doors[who] and not found.has(who):
			hidden[who].visible = _ajar(who) > 0.0
	var cam := get_viewport().get_camera_3d()
	if cam:
		var eye := stable.to_local(cam.global_position) if stable else cam.global_position
		var cells := stable.get_node_or_null("cells") as Node3D if stable else null
		_camp.visible = cells == null or (cells.visible and eye.y > FROM_BELOW)
	if _camp.visible:
		var t := Time.get_ticks_msec() * 0.001
		var want := 1.0 + 0.10 * sin(t * 7.3) * sin(t * 3.1) + 0.07 * sin(t * 13.7 + 1.0)
		_fire = lerpf(_fire, want, 1.0 - exp(-delta * 14.0))
		_light.light_energy = 0.40 * _fire


func _physics_process(_delta: float) -> void:
	_target = null
	if get_tree().paused:
		return
	if _hold != null:
		if _flying() and Input.is_physical_key_pressed(KEY_E):
			_player.global_position = _hold
		else:
			_hold = null
	if not _flying():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null or not _player.is_ancestor_of(cam):
		return
	var from := cam.global_position
	var to := from - cam.global_basis.z * REACH
	if hit(from, to) == null:
		return
	var ray := PhysicsRayQueryParameters3D.create(from, to)
	ray.exclude = [_player.get_rid()]
	var wall := cam.get_world_3d().direct_space_state.intersect_ray(ray)
	_target = hit(from, wall.position if wall else to)
	if _target:
		_hint.text = "E  " + hint(_target)


func _flying() -> bool:
	return _menu != null and _player != null and _menu.flying


func _unhandled_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.physical_keycode == KEY_E and _flying() and is_instance_valid(_target) and not get_tree().paused:
		_hold = _player.global_position
		use(_target)
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- light of the rooms

func _room_light() -> void:
	var now := [stable.get("dusk") == true, stable.get("lights") != false, _house != null and _house.dusk, _house == null or _house.lights] if stable else [false, true, false, true]
	if now == _state:
		return
	_state = now
	for e in _lit:
		var i := 0 if e[2] == "stable" else 2      # the street's lamps follow the house's
		var day := DAY_AT_DUSK if now[i] else Vector3.ONE
		for k in 2:
			var c: Vector3 = e[1][0][k] * (1.0 if now[i + 1] else 0.0) + e[1][1][k] * day + (Vector3.ZERO if now[i + 1] else REST)
			for mi: MeshInstance3D in e[0]:
				mi.set_instance_shader_parameter(["room_up", "room_down"][k], c)


## Meshes to light like their room; stays: not a hidden doll, which reset() makes anew
func _light_like(meshes: Array, room: Array, building: String, stays: bool) -> void:
	for mi: MeshInstance3D in meshes:
		mi.layers = LAYER
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lit.append([meshes, room, building, stays])


# ---------------------------------------------------------------- building

## A doll in its colours. All share the meshes and the grey textures; the materials are made once per colour. Without a room it stands under the sky.
func _dressed(who: String, room: Array, building: String, stays: bool) -> Node3D:
	var doll := Node3D.new()
	var meshes: Array[Mesh] = [_meshes.fumo_everyday]
	if _meshes.has("detail_" + who):
		meshes.append(_meshes["detail_" + who])
	var all := []
	for mesh in meshes:
		var part := MeshInstance3D.new()
		part.mesh = mesh
		for i in mesh.get_surface_count():
			part.set_surface_override_material(i, _material(mesh.surface_get_material(i).resource_name, who, room.is_empty()))
		doll.add_child(part)
		all.append(part)
	if room.size():
		_light_like(all, room, building, stays)
	return doll


func _material(kind: String, who: String, outdoors: bool) -> ShaderMaterial:
	var grey: BaseMaterial3D = _grey[kind]
	var c: Dictionary = COLOURS[who]
	var key := (who + "/" + kind if c.has(kind) else kind) + ("/out" if outdoors else "")
	if not _mats.has(key):
		var m := _shaded("plush", {"albedo": c[kind] if c.has(kind) and kind != "Glow" else grey.albedo_color, "albedo_tex": grey.albedo_texture, "roughness": grey.roughness})
		if outdoors:
			if _sky_shader == null:
				_sky_shader = Shader.new()
				_sky_shader.code = m.shader.code.replace("ambient_light_disabled, fog_disabled, ", "").replace("vec3(0.3)", "vec3(0.0)").replace("vec3(0.1)", "vec3(0.0)")
			m.shader = _sky_shader
		if grey.normal_enabled:
			m.set_shader_parameter("normal_tex", grey.normal_texture)
			m.set_shader_parameter("normal_scale", grey.normal_scale)
		if kind == "Glow":
			m.set_shader_parameter("glow", c.Glow)
			m.set_shader_parameter("glow_tex", grey.emission_texture)
		_mats[key] = m
	return _mats[key]


func _shaded(file: String, values: Dictionary, priority := 0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load((get_script() as Script).resource_path.get_base_dir().path_join(file + ".gdshader"))
	m.render_priority = priority
	for k: String in values:
		if values[k] != null:
			m.set_shader_parameter(k, values[k])
	return m


## The same shader with the doll's own number in the stencil, so that a glow leaves out its own figure and no other.
func _numbered(file: String, number: int) -> ShaderMaterial:
	var m := _shaded(file, {})
	var code := m.shader.code
	m.shader = Shader.new()
	m.shader.code = code.replace("equal, 7;", "equal, %d;" % number)
	return m


func _build() -> void:
	add_child(_camp)
	var set_ := preload("campfire.glb").instantiate() as Node3D
	_camp.add_child(set_)
	var fleece: BaseMaterial3D = _grey.Suit
	var kinds := {
		"Matt": _shaded("plush", {"roughness": 0.8}),
		"Cloth": _shaded("plush", {"albedo_tex": fleece.albedo_texture, "normal_tex": fleece.normal_texture, "normal_scale": 1.0}),
		"Metal": _shaded("plush", {"roughness": 0.32, "specular": 0.9}),
		"Ember": _shaded("plush", {"ember": true}),
		"Bulb": _shaded("plush", {"albedo": Color(0.6, 0.6, 0.6), "roughness": 0.25}),
		"Lamp": _shaded("plush", {"glow": Color(1.0, 0.62, 0.28)}),
	}
	_bulbs = kinds.Bulb
	var parts := []
	for part: MeshInstance3D in set_.find_children("*", "MeshInstance3D", true, false):
		if part.name == "silhouette":
			_figure = part.mesh
			part.free()
			continue
		for i in part.mesh.get_surface_count():
			part.set_surface_override_material(i, kinds[part.mesh.surface_get_material(i).resource_name])
		parts.append(part)
	_light_like(parts, ROOM, "stable", true)
	var i := 0
	for who: String in COLOURS:                   # violet at the south end, jade at the north end, all looking into the fire
		var a := deg_to_rad(180.0 + (3 - i) * STEP)
		var at := plan(Vector3(cos(a) * SEAT_R, sin(a) * SEAT_R, SEAT_H))
		var shape := MeshInstance3D.new()
		shape.mesh = _figure
		shape.material_override = _numbered("silhouette", i + 1)
		shape.material_override.next_pass = _numbered("outline", i + 1)
		shape.material_override.next_pass.render_priority = 1
		shape.material_override.next_pass.set_shader_parameter("colour", OUTLINE[who])
		shape.layers = LAYER
		shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var real := _dressed(who, ROOM, "stable", true)
		for n: Node3D in [shape, real]:
			n.position = at
			n.rotation.y = a - PI / 2.0
			_camp.add_child(n)
		_seats[who] = [shape, real]
		i += 1
	for f: Array in [[Vector3(0, 0.10, 0), Vector2(0.17, 0.20)], [Vector3(0.028, 0.075, 0.020), Vector2(0.12, 0.14)], [Vector3(-0.027, 0.070, -0.024), Vector2(0.11, 0.13)], [Vector3(-0.016, 0.060, 0.036), Vector2(0.09, 0.105)]]:
		var card := _card("flame", f[1], 2)
		card.position = f[0]
		card.set_instance_shader_parameter("seed", float(_camp.get_child_count()))
		_camp.add_child(card)
	_light.position = Vector3(0, 0.13, 0)
	_light.light_color = Color(1.0, 0.60, 0.28)
	_light.omni_range = 1.25
	_light.omni_attenuation = 1.0
	_light.light_cull_mask = LAYER
	_light.shadow_enabled = false
	_camp.add_child(_light)
	_sparks.mesh = _quad("sparkle", Vector2(0.007, 0.007), 2)
	_sparks.position = Vector3(0, 0.07, 0)
	_sparks.lifetime = 1.5
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_sparks.emission_sphere_radius = 0.03
	_sparks.direction = Vector3.UP
	_sparks.spread = 18.0
	_sparks.gravity = Vector3(0, 0.05, 0)
	_sparks.initial_velocity_min = 0.10
	_sparks.color = Color(2.4, 1.1, 0.3)
	_sparks.color_ramp = _fading()
	_sparks.layers = LAYER
	_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_camp.add_child(_sparks)


func _quad(shader: String, size: Vector2, priority: int) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = size
	q.material = _shaded(shader, {}, priority)
	return q


func _card(shader: String, size: Vector2, priority: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _quad(shader, size, priority)
	mi.layers = LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _fading() -> Gradient:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	return g


## Sparkles in the doll's colour, half a second.
func _puff(where: Node3D, at: Vector3, who: String) -> void:
	var p := CPUParticles3D.new()
	p.mesh = _quad("sparkle", Vector2(0.034, 0.034), 2)
	p.amount = 30
	p.one_shot = true
	p.explosiveness = 0.92
	p.lifetime = 0.55
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.07
	p.spread = 180.0
	p.gravity = Vector3(0, 0.25, 0)
	p.initial_velocity_min = 0.10
	p.initial_velocity_max = 0.42
	p.damping_min = 0.5
	p.damping_max = 0.9
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.2
	p.color = OUTLINE[who].lightened(0.25) * 1.8
	p.color_ramp = _fading()
	p.layers = LAYER
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = at
	where.add_child(p)
	p.finished.connect(p.queue_free)
	p.emitting = true


func _build_screen() -> void:
	_screen.layer = 90
	add_child(_screen)
	var labels: Array[Label] = []
	for i in 2:
		var l := Label.new()
		l.visible = false
		l.add_theme_font_size_override("font_size", 22)
		l.add_theme_constant_override("outline_size", 6)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		_screen.add_child(l)
		labels.append(l)
	_hint = labels[0]
	_line = labels[1]


func _say(text: String) -> void:
	_line.text = text
	_line_left = 5.0
