extends Node3D
## The street before the shop: parts/<part>/street_<part>.glb with its lights.json, brought in by `update.py street`. Plan coordinates as in map.gd.
## Lamps and glowing materials (st_glow_*) follow N and L; what is drawn depends on where one stands (`show_for`, called by map.gd).
const PARTS := ["ground", "south", "north", "vehicles"]
## by day: this much of a part's glow, and of its lamps
const DAY_GLOW := {"ground": 0.0, "south": 0.35, "north": 0.45, "vehicles": 0.35, "st_glow_panel": 0.8}
const DAY_LAMPS := {"north": 0.5}
## the shop's own light on what is parked before it (the house's lamps end at the kerb): plan, aimed at, range, half angle, strength
const SHOP_LIGHTS := [[Vector3(4.6, -0.9, 3.3), Vector3(4.0, -6.0, 0.6), 10.0, 48.0, 5.0], [Vector3(18.6, -0.9, 3.3), Vector3(18.0, -5.8, 0.7), 10.0, 48.0, 7.0]]
## the lamp posts at both ends (x), whose light the file leaves out; they cost nothing until one comes near
const FAR_LAMPS := {"st_ground_lamp_n_24": [-119.5, -83.5, 96.5, 132.5, 168.5], "st_ground_lamp_s_6": [-137.5, -101.5, -65.5, 114.5, 150.5]}
const SHOP_COLOUR := Color(1.0, 0.82, 0.62)
## the strip over the shop's name glows, but its light is not in the house's maps: two lamps for the walls alone
const SIGN_LIGHTS := [[Vector3(10.65, -1.85, 2.9), Vector3(10.8, 0.0, 3.16), 4.5, 58.0, 3.0], [Vector3(13.35, -1.85, 2.9), Vector3(13.2, 0.0, 3.16), 4.5, 58.0, 3.0]]
const VEHICLES := 1 << 14                         # dusk bounce from snow on the road
const INDOORS := 1 << 19 | 1 << 17 | 1 << 16 | 1 << 15         # house.gd and stable.gd: no real lamp shines on these, nor on panes
const HOUSE := 1 << 18                               # its walls
const FOR_PROBES := 1 << 20                          # what the probes of the house see besides the rooms

enum {NOTHING, OVER_THE_ROOFS, ALL}
var shown := ALL
var dusk := false: set = set_dusk
var lights := true
var _glows := {}                                     # material -> [strength at dusk, share by day]
var _lamps: Array[Array] = []                        # [light, strength at dusk, share by day]
var _low: Array[Node3D] = []                         # hidden behind the shops for whoever stands in the yard
var _city: MeshInstance3D
var _city_mats: Array[BaseMaterial3D] = []           # fades by dots, never half transparent: its towers and roofs would show through each other
var _city_seen := 1.0
var _probe := ReflectionProbe.new()


func _ready() -> void:
	add_to_group("switch_lights")
	for part: String in PARTS:
		var dir := "res://street/parts/%s/" % part
		var scene := (load(dir + "street_%s.glb" % part) as PackedScene).instantiate() as Node3D
		add_child(scene)
		if part in ["ground", "vehicles"]:
			_low.append(scene)
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_mesh(mi, part)
		var holder := Node3D.new()
		holder.name = part + "_lamps"
		add_child(holder)
		_low.append(holder)
		for l: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(dir + "lights.json")):
			var c: Array = l.color
			_lamp(holder, l.name, _plan(l.at), _plan(l.aim), Color(c[0], c[1], c[2]), l.range, l.get("angle", 45.0) if l.type == "spot" else 0.0, l.strength, l.shadow, l.get("specular", 0.5), DAY_LAMPS.get(part, 0.0))
			for x: float in FAR_LAMPS.get(l.name, []):
				_lamp(holder, "%s_far_%d" % [l.name, x], Vector3(x, l.at[2], -l.at[1]), Vector3(x, l.aim[2], -l.aim[1]), Color(c[0], c[1], c[2]), l.range, l.get("angle", 45.0), l.strength, false, l.get("specular", 0.5), 0.0)
	add_child(preload("speeder_box.gd").new(get_child(PARTS.find("vehicles") * 2)))
	_roofs()
	for s: Array in SHOP_LIGHTS + SIGN_LIGHTS:
		var l := _lamp(_low[-1], "shop_light", _plan(s[0]), _plan(s[1]), SHOP_COLOUR, s[2], s[3], s[4], false, 0.2, 0.0)
		l.light_cull_mask = HOUSE if s in SIGN_LIGHTS else l.light_cull_mask & ~HOUSE
	# Soft reflected street light on the road-facing panels. Keep it off the snow and shop.
	for x: float in [4.0, 18.0]:
		var bounce := _lamp(_low[-1], "road_bounce", _plan([x - 1.3, -10.0, 2.85]), _plan([x, -6.0, 0.8]), Color(1.0, 0.88, 0.74), 8.0, 55.0, 3.6, false, 0.12, 0.0)
		bounce.light_cull_mask = VEHICLES
	# the paint of the vehicles mirrors the street before the shop
	_probe.position = _plan([11.5, -8.6, 2.2])
	_probe.size = Vector3(34, 10, 20)
	_probe.intensity = 0.9
	_probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	_probe.reflection_mask = 1
	_probe.layers |= 1 << 10                         # the house's small camera that gets all probes drawn sees it
	_probe.add_to_group("room_probes")
	add_child(_probe)
	set_dusk(dusk)


## Whoever steps off the house's roof lands on the neighbours'. Their blocks end above the roofs that one sees: cut down to UNDER_ROOFS, and the roofs
## themselves with their snow carry him.
const UNDER_ROOFS := 3.35
func _roofs() -> void:
	var north := get_child(PARTS.find("north") * 2)          # each part is followed by its lamps
	for c: CollisionShape3D in north.find_children("*", "CollisionShape3D", true, false):
		var block := c.shape as ConcavePolygonShape3D
		var faces := block.get_faces()
		for i in faces.size():
			faces[i].y = minf(faces[i].y, UNDER_ROOFS)
		block.set_faces(faces)
	var body := StaticBody3D.new()
	body.name = "north_roofs"
	add_child(body)
	for mi: MeshInstance3D in north.find_children("*_roof_*", "MeshInstance3D", true, false) + north.find_children("*_snow_*", "MeshInstance3D", true, false):
		var all := mi.mesh.get_faces()
		var top := PackedVector3Array()
		for i in range(0, all.size(), 3):
			if minf(all[i].y, minf(all[i + 1].y, all[i + 2].y)) > UNDER_ROOFS - 0.05 - mi.position.y:
				top.append_array(all.slice(i, i + 3))
		var c := CollisionShape3D.new()
		c.shape = ConcavePolygonShape3D.new()
		c.shape.set_faces(top)
		c.transform = mi.transform
		body.add_child(c)


func _plan(v: Variant) -> Vector3:
	return Vector3(v[0], v[2], -v[1])


func _mesh(mi: MeshInstance3D, part: String) -> void:
	var n := String(mi.name)
	mi.layers = 1 | FOR_PROBES
	if part == "vehicles":
		mi.layers |= VEHICLES
	if n == "st_south_city_far":
		_city = mi
		for i in mi.mesh.get_surface_count():
			var m: BaseMaterial3D = mi.mesh.surface_get_material(i)
			if not m.resource_name.begins_with("st_glow"):    # the snow also lies on nearer roofs
				m = m.duplicate()
				mi.set_surface_override_material(i, m)
			m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_OBJECT_DITHER
			_city_mats.append(m)
	if part == "north" and ["glass", "goods", "rooms", "downpipes"].any(func(t: String) -> bool: return t in n):
		_low.append(mi)
	if ["city", "beyond", "goods", "glass", "rooms"].any(func(t: String) -> bool: return t in n):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in mi.mesh.get_surface_count():
		var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
		if m == null:
			continue
		if m.resource_name.begins_with("st_paint"):          # the import drops the clear coat
			m.clearcoat_enabled = true
			m.clearcoat = 1.0
			m.clearcoat_roughness = 0.18
		if m.resource_name.begins_with("st_glow") and m not in _glows:
			_glows[m] = [m.emission_energy_multiplier, DAY_GLOW.get(m.resource_name, DAY_GLOW[part])]


## half_angle 0: shines all round
func _lamp(holder: Node3D, title: String, at: Vector3, aim: Vector3, colour: Color, reach: float, half_angle: float, strength: float, shadow: bool, specular: float, by_day: float) -> Light3D:
	var l: Light3D
	if half_angle > 0.0:
		l = SpotLight3D.new()
		l.spot_range = reach
		l.spot_angle = half_angle
	else:
		l = OmniLight3D.new()
		l.omni_range = reach
	l.name = title
	l.light_color = colour
	l.light_specular = specular
	l.shadow_enabled = shadow
	l.light_cull_mask = 0xFFFFF & ~INDOORS
	l.distance_fade_enabled = true
	l.distance_fade_begin = 90.0
	l.distance_fade_shadow = 45.0
	l.distance_fade_length = 15.0
	holder.add_child(l)
	if half_angle > 0.0:
		l.look_at_from_position(at, aim, Vector3.UP if absf((aim - at).normalized().y) < 0.99 else Vector3.BACK)
	else:
		l.position = at
	_lamps.append([l, strength, by_day])
	return l


func set_dusk(on: bool) -> void:
	dusk = on
	_apply()


func set_lights(on: bool) -> void:
	lights = on
	_apply()


func _apply() -> void:
	for m: BaseMaterial3D in _glows:
		m.emission_energy_multiplier = _glows[m][0] * (1.0 if dusk else _glows[m][1]) * float(lights)
	for l in _lamps:
		l[0].light_energy = l[1] * (1.0 if dusk else l[2])
		l[0].visible = lights and l[0].light_energy > 0.0
	_probe.position.y += 0.0005 if dusk else -0.0005         # asks for a new picture, see house.gd


func show_for(what: int, eye: Vector3) -> void:
	# The distant skyline fades behind the trees for whoever walks into the yard. From street, house and roofs, and in flight above them, all of it is there.
	_city_seen = maxf(1.0 - smoothstep(20.0, 38.0, -eye.z), smoothstep(4.0, 10.0, eye.y))
	_city.visible = _city_seen > 0.0
	var far := eye.distance_to(_city.global_position)       # Godot fades by this distance; the ends are laid so that it gives _city_seen
	var share := 0.5 - sin(asin(1.0 - 2.0 * _city_seen) / 3.0)     # smoothstep backwards
	for m in _city_mats:
		m.distance_fade_min_distance = far - 1000.0 * share if _city_seen < 1.0 else -2000.0
		m.distance_fade_max_distance = far + 1000.0 * (1.0 - share) if _city_seen < 1.0 else -1000.0
	if what == shown:
		return
	shown = what
	visible = what != NOTHING
	for n in _low:
		n.visible = what == ALL
