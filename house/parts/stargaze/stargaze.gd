extends Node3D
## The stargazing spot on the roof. Child of the house (house.tscn), at its origin. Lit by the sky and the yard's lamps like the roof itself, no baked light.
## Follows the house's dusk (N) and the group "switch_lights" (L) by itself. Shares the house's snow and textures.

const AREA := AABB(Vector3(0.0, 10.3, -20.0), Vector3(24.0, 12.0, 20.0))   # on the roof (Godot metres in the house)
const REACH := 75.0                    # beyond it only the string of lights is drawn
const LAMPS := [[Vector3(10.6, 12.42, -15.62), 0.58, 4.6], [Vector3(9.05, 12.45, -16.9), 0.42, 4.2], [Vector3(12.36, 11.7, -15.8), 0.35, 3.0]]     # middle of each string: place, strength, reach
const STARS := 0.70                    # brightness of the stars, seen only from the roof at dusk; 0 = none
const PARTS := ["floor_02", "floor_02_workshop", "floor_02_fronts", "main_house_shell", "floor_03"]

var lights := true: set = set_lights
var _dusk := false
var _glow := {}                        # material -> its strength
var _lamps: Array[OmniLight3D] = []
var _stars := MeshInstance3D.new()
var _sky := ShaderMaterial.new()
var _near: Array[MeshInstance3D] = []
var _seen := 0.0
@onready var house: Node3D = get_parent()


func _ready() -> void:
	add_to_group("switch_lights")
	var done := {}
	for mi: MeshInstance3D in $model.find_children("*", "MeshInstance3D", true, false):
		mi.layers = 1
		if mi.name != "rf_bulbs_01" and mi.name != "rf_lights_01" and mi.name != "rf_snow_patch":
			_near.append(mi)
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if m == null or done.has(m):
				continue
			done[m] = true
			if m.resource_name in ["rf_glow", "rf_red"]:
				_glow[m] = m.emission_energy_multiplier
			elif not m.resource_name.begins_with("rf_"):
				for slot in ["albedo_texture", "normal_texture", "roughness_texture", "metallic_texture"]:
					m.set(slot, _shared(m.get(slot)))
	_snow()
	for l: Array in LAMPS:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.omni_range = l[2]
		o.omni_attenuation = 1.2
		o.light_color = Color(1.0, 0.54, 0.22).linear_to_srgb()
		o.light_size = 0.15
		o.light_specular = 0.3
		o.shadow_enabled = _lamps.is_empty()
		o.distance_fade_enabled = true
		o.distance_fade_begin = 30.0
		o.distance_fade_length = 10.0
		o.set_meta("dusk_energy", l[1])
		add_child(o)                                   # the house takes its rooms (INDOORS) out of every new light by itself
		_lamps.append(o)
	_dome()
	_apply()


## the house's own copy of a picture, if it has one: the model's copy is then not kept in memory
func _shared(t: Texture2D) -> Texture2D:
	if t == null:
		return t
	var file := t.resource_path.get_file().trim_prefix("stargaze_")
	for part: String in PARTS:
		var p: String = "%s/%s_%s" % [(house.get_script() as Script).resource_path.get_base_dir() + "/parts", part, file]
		if ResourceLoader.exists(p):
			return load(p)
	return t


## Swept floor and trodden way take the place of some cells of the roof's snow: those triangles go, and the patch gets the snow's own material.
func _snow() -> void:
	var cut: Array = JSON.parse_string(FileAccess.get_file_as_string((get_script() as Script).resource_path.get_base_dir() + "/ground.json")).cut
	var roof := house.find_child("sh_snow_roof", true, false) as MeshInstance3D
	var patch := $model.find_child("rf_snow_patch", true, false) as MeshInstance3D
	if roof == null or patch == null:
		push_warning("stargaze: no sh_snow_roof to cut")
		return
	var a := roof.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var old: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var keep := PackedInt32Array()
	for i in range(0, old.size(), 3):
		var c := roof.transform * ((v[old[i]] + v[old[i + 1]] + v[old[i + 2]]) / 3.0)
		if not cut.any(func(r: Array) -> bool: return c.x > r[0] and c.x < r[2] and -c.z > r[1] and -c.z < r[3]):
			keep.append_array([old[i], old[i + 1], old[i + 2]])
	a[Mesh.ARRAY_INDEX] = keep
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	mesh.surface_set_material(0, roof.mesh.surface_get_material(0))
	set_meta("cut", (old.size() - keep.size()) / 3)
	roof.mesh = mesh                                # this runs before the house's own _ready: its walkable snow is made from the mesh cut here
	house.ready.connect(_dress_patch.bind(roof, patch))


## once the house has given the roof its material. UV2 beyond 1 = out of doors; there are no baked lamps on the patch
func _dress_patch(roof: MeshInstance3D, patch: MeshInstance3D) -> void:
	var m := roof.get_active_material(0).duplicate()
	if m is ShaderMaterial:
		for k in ["lm_lamp", "lm_day", "lm_lamp_dir", "lm_day_dir"]:
			(m as ShaderMaterial).set_shader_parameter(k, null)
	patch.set_surface_override_material(0, m)
	patch.layers = roof.layers
	patch.cast_shadow = roof.cast_shadow


## the same stars as on the chart on the crate, so that it can really be used
func _dome() -> void:
	var s := SphereMesh.new()
	s.radius = 500.0
	s.height = 1000.0
	s.is_hemisphere = false
	_sky.shader = Shader.new()
	_sky.shader.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
uniform sampler2D stars : filter_linear_mipmap, repeat_disable;
uniform float power = 0.0;
varying vec3 dir;
void vertex() { dir = VERTEX; }
void fragment() {
	vec3 d = normalize(dir);
	float r = acos(clamp(d.y, -1.0, 1.0)) / 1.5707963;
	vec2 p = normalize(d.xz + vec2(1e-6)) * r;             // x east, y south: north is the lower edge of the chart
	float s = texture(stars, vec2(0.5 + 0.5 * p.x, 0.5 - 0.5 * p.y)).r;
	ALBEDO = vec3(0.86, 0.91, 1.0) * s * power * (1.0 - smoothstep(0.80, 0.97, r));
}"""
	_sky.set_shader_parameter("stars", load((get_script() as Script).resource_path.get_base_dir() + "/stars.png"))
	_stars.name = "stars"
	_stars.mesh = s
	_stars.material_override = _sky
	_stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stars.visible = false
	add_child(_stars)


func set_lights(on: bool) -> void:
	lights = on
	if is_node_ready():
		_apply()


func _apply() -> void:
	for l in _lamps:
		l.visible = lights
		l.light_energy = float(l.get_meta("dusk_energy")) * (1.0 if _dusk else 0.05)
	for m: BaseMaterial3D in _glow:
		m.emission_energy_multiplier = float(_glow[m]) * (0.0 if not lights else 1.0 if _dusk else 0.22)


func _process(delta: float) -> void:
	if _dusk != house.dusk:
		_dusk = house.dusk
		_apply()
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := house.to_local(cam.global_position)
	var up := AREA.has_point(eye)
	visible = eye.y > 9.9 or not AABB(Vector3(0, -1, -20), Vector3(24, 11, 20)).has_point(eye)      # not from the rooms below
	var near := eye.y > 9.0 and eye.distance_to(Vector3(10.4, 10.6, -16.8)) < REACH
	if _near[0].visible != near:
		for mi in _near:
			mi.visible = near
	_seen = move_toward(_seen, 1.0 if up and _dusk else 0.0, delta / 2.0)        # the eye takes a moment
	_stars.visible = _seen > 0.0
	if _stars.visible:
		_stars.global_position = cam.global_position
		_sky.set_shader_parameter("power", STARS * _seen * _seen)
