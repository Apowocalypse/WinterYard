class_name Forest
extends Node3D
## Draws the whole wood with one MultiMesh per (plant, level of detail). Levels are picked per plant
## from its distance to the camera; plants outside the view are left out. Reusable in the game:
##   var f := Forest.new(); add_child(f); f.setup(glb_root, trees_json); f.add(name, position, yaw, scale); f.commit()
##   then call f.update(camera) every frame (it only rebins after the camera moved or turned).
## Yard: the levels are picked on a worker thread, so turning the head costs the main thread nothing;
## the view is widened a little to cover the frame of delay.

const FADE := 0.12               # the last 12 % of a level's range dissolve into the next level
const SLACK := 0.9               # metres the camera may move before the levels are picked again
const STEEP := 0.57              # sine of the angle from above at which the upright impostor cards would show as a cross
const SHADOWS := 58.0            # the sun's shadow range plus a tree's height
const NEAR_KEEP := 28.0          # kept even when behind the camera: they cast shadows into the view
const UNDER_SWITCH := [14.0, 55.0]

## The file's own materials plus three cheap things: a dithered change between levels, light coming through
## needles, and a slight tone per plant. INSTANCE_CUSTOM: distance where this level has faded in, where it is gone
## (0 = never), tone.
const SHADER := """
shader_type spatial;
render_mode %s;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_roughness_g, filter_linear_mipmap, repeat_enable;
uniform float rough = 1.0;
uniform vec3 eye;
varying flat vec2 keep;
varying flat float tone;

void vertex() {
	float d = distance(eye, (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
	vec4 c = INSTANCE_CUSTOM;
	keep = vec2(c.x > 0.0 ? clamp((d / c.x - 1.0) / FADE + 1.0, 0.0, 1.0) : 1.0,
			c.y > 0.0 ? clamp((d / c.y - 1.0) / FADE + 1.0, 0.0, 1.0) : 0.0);
	tone = c.z > 0.0 ? c.z : 1.0;
}

void fragment() {
	if (keep.x < 1.0 || keep.y > 0.0) {
		float n = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
		if (n >= keep.x || n < keep.y) { discard; }
	}
	vec4 t = texture(albedo_tex, UV);
	ALBEDO = t.rgb * COLOR.rgb * tone;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	SPECULAR = 0.25;
	//LEAF
}
"""

class Slot:
	var mm: MultiMesh
	var buf := PackedFloat32Array()
	var n := 0

class Kind:
	var switch: Array
	var height := 1.0
	var radius := 1.0
	var slots: Array[Slot] = []
	var shade: Slot                      # what throws the shadows
	var tree := true
	var pos := PackedVector3Array()
	var scale := PackedFloat32Array()
	var xf := PackedFloat32Array()      # 12 floats per plant, MultiMesh buffer order
	var tone := PackedFloat32Array()

var kinds := {}
var drawn := [0, 0, 0, 0]
var lod_scale := 1.0                     # quality knob: >1 keeps fine levels further out
var force_lod := -1
var _last_pos := Vector3.INF
var _shapes := {}                         # plant -> Shape3D, from the file's -colonly meshes
var _body := StaticBody3D.new()
var _task := -1
var _eye := Vector3.INF
var _last_dir := Vector3.ZERO
var _mats := {}                           # material name -> ShaderMaterial


func setup(glb: Node, info: Dictionary) -> void:
	var meshes := {}
	add_child(_body)
	for node in glb.find_children("*", "CollisionShape3D", true, false):
		_shapes[String(node.get_parent().name)] = (node as CollisionShape3D).shape
	for node in glb.find_children("*", "MeshInstance3D", true, false):
		meshes[String(node.name)] = (node as MeshInstance3D).mesh
	for group in ["trees", "undergrowth"]:
		for p in info[group]:
			var k := Kind.new()
			k.tree = group == "trees"
			k.switch = p.switch
			k.height = p.height
			k.radius = p.get("canopy_radius", p.get("radius", 1.0))
			for lod in (4 if k.tree else 2):
				var mesh: Mesh = meshes["%s_LOD%d" % [p.name, lod]]
				_dress(mesh)
				# all shadows come from the third level: soft light, a twentieth of the triangles
				k.slots.append(_slot("%s_LOD%d" % [p.name, lod], mesh, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))
				if lod == (2 if k.tree else 1):
					k.shade = _slot(p.name + "_shade", mesh, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
			kinds[p.name] = k


func _slot(title: String, mesh: Mesh, casts: GeometryInstance3D.ShadowCastingSetting) -> Slot:
	var s := Slot.new()
	s.mm = MultiMesh.new()
	s.mm.transform_format = MultiMesh.TRANSFORM_3D
	s.mm.use_custom_data = true
	s.mm.mesh = mesh
	var mi := MultiMeshInstance3D.new()
	mi.name = title
	mi.multimesh = s.mm
	mi.cast_shadow = casts
	add_child(mi)
	return s


func _dress(mesh: Mesh) -> void:
	for i in mesh.get_surface_count():
		var m := mesh.surface_get_material(i) as BaseMaterial3D
		if m == null:
			continue
		var key := m.resource_name
		if not _mats.has(key):
			var leaf := m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
			var code := SHADER.replace("FADE", str(FADE)) % "cull_back"
			if leaf:
				code = code.replace("//LEAF", "ROUGHNESS = rough;\n\tBACKLIGHT = t.rgb * COLOR.rgb * 0.6;\n\tALPHA = t.a;\n\tALPHA_SCISSOR_THRESHOLD = 0.5;")
			else:
				code = code.replace("//LEAF", "ROUGHNESS = texture(rough_tex, UV).g;")
			var sh := Shader.new()
			sh.code = code
			var n := ShaderMaterial.new()
			n.shader = sh
			n.resource_name = key
			n.set_shader_parameter("albedo_tex", m.albedo_texture)
			n.set_shader_parameter("normal_tex", m.normal_texture)
			n.set_shader_parameter("rough_tex", m.roughness_texture)
			n.set_shader_parameter("rough", m.roughness)
			_mats[key] = n
		mesh.surface_set_material(i, _mats[key])


func add(plant: String, at: Vector3, yaw: float, s: float, up := Vector3.UP) -> void:
	var k: Kind = kinds[plant]
	if _shapes.has(plant):
		var c := CollisionShape3D.new()
		c.shape = _shapes[plant]
		c.transform = Transform3D(Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, yaw).scaled(Vector3(s, s, s)), at)
		_body.add_child(c)
	var b := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, yaw).scaled(Vector3(s, s, s))
	k.pos.append(at)
	k.scale.append(s)
	k.tone.append(0.90 + 0.20 * fposmod(at.x * 7.31 + at.z * 3.17, 1.0))
	k.xf.append_array([b.x.x, b.y.x, b.z.x, at.x, b.x.y, b.y.y, b.z.y, at.y, b.x.z, b.y.z, b.z.z, at.z])


## Trees nobody ever comes near ([name, x, y, z, yaw, scale], plan): cards that never change, in blocks the engine
## leaves out by itself when they are out of view.
func far(plants: Array, block := 160.0) -> void:
	var sets := {}
	for q: Array in plants:
		sets.get_or_add([q[0], floori(q[1] / block), floori(q[2] / block)], []).append(q)
	for key: Array in sets:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = (kinds[key[0]] as Kind).slots[-1].mm.mesh
		mm.instance_count = sets[key].size()
		for i in mm.instance_count:
			var q: Array = sets[key][i]
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, q[4]).scaled(Vector3.ONE * q[5]), Vector3(q[1], q[3], -q[2])))
			mm.set_instance_custom_data(i, Color(0, 0, 0.90 + 0.20 * fposmod(q[1] * 7.31, 1.0), 0))
		var mi := MultiMeshInstance3D.new()
		mi.name = "far_%s_%d_%d" % key
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func commit() -> void:
	for k in kinds.values():
		for s in k.slots + [k.shade]:
			s.buf.resize(k.pos.size() * 16)
	_last_pos = Vector3.INF


func update(cam: Camera3D) -> void:
	var p := cam.global_position
	if p.distance_to(_eye) > 0.01:
		_eye = p
		for m in _mats.values():
			m.set_shader_parameter("eye", p)
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		_finish()
	var dir := -cam.global_basis.z
	var jump := p.distance_to(_last_pos)
	if jump < SLACK * 0.8 and dir.dot(_last_dir) > 0.9985:
		return
	_last_pos = p
	_last_dir = dir
	_task = WorkerThreadPool.add_task(_pick.bind(p, cam.get_frustum()), true)
	if not jump < 6.0:                       # the camera was put somewhere else: wait for it
		_finish()


func _finish() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	drawn = [0, 0, 0, 0]
	for k: Kind in kinds.values():
		for lod in k.slots.size():
			drawn[lod] += k.slots[lod].n
			_send(k.slots[lod])
		_send(k.shade)


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _pick(p: Vector3, planes: Array[Plane]) -> void:
	for k: Kind in kinds.values():
		for s in k.slots:
			s.n = 0
		k.shade.n = 0
		var levels := k.slots.size()
		var last := levels - 1
		var reach := maxf(k.height * 0.5, k.radius)
		for i in k.pos.size():
			var sc := k.scale[i]
			var at := k.pos[i]
			var dist := p.distance_to(at)
			var unit := sc * lod_scale
			if not k.tree and dist > UNDER_SWITCH[1] * unit:
				continue
			if dist > NEAR_KEEP:
				var c := at + Vector3(0, k.height * sc * 0.5, 0)
				var r := reach * sc + 3.0 + dist * 0.10
				var out := false
				for pl in planes:
					if pl.distance_to(c) > r:
						out = true
						break
				if out:
					continue
			if dist < (SHADOWS if k.tree else UNDER_SWITCH[0]):
				_put(k, i, k.shade, 0.0, 0.0)
			var no_card := k.tree and p.y - at.y > STEEP * dist
			for lod in levels:
				if lod == last and no_card:
					break
				var near: float = 0.0 if lod == 0 else k.switch[lod - 1] * unit
				var far: float = 0.0
				if lod < last and not (no_card and lod == last - 1):
					far = k.switch[lod] * unit
				elif not k.tree:
					far = UNDER_SWITCH[1] * unit
				if force_lod >= 0:
					if lod != mini(force_lod, last):
						continue
					near = 0.0
					far = 0.0
				elif dist < near * (1.0 - FADE) - SLACK or (far > 0.0 and dist > far + SLACK):
					continue
				_put(k, i, k.slots[lod], near, far)


func _put(k: Kind, i: int, slot: Slot, near: float, far: float) -> void:
	var o := slot.n * 16
	var from := i * 12
	for j in 12:
		slot.buf[o + j] = k.xf[from + j]
	slot.buf[o + 12] = near
	slot.buf[o + 13] = far
	slot.buf[o + 14] = k.tone[i]
	slot.n += 1


func _send(slot: Slot) -> void:
	slot.mm.instance_count = slot.n
	if slot.n:
		slot.mm.buffer = slot.buf.slice(0, slot.n * 16)


## Which tree stands on a layout spot of the given canopy radius: [name, scale]. deep = false (near paths, buildings,
## clearings) leaves out what suits only the deep forest.
func pick_tree(info: Dictionary, radius: float, rng: RandomNumberGenerator, deep := true) -> Array:
	var rare := {"tree_snag_01": 0.04, "tree_oak_01": 0.6, "tree_bole_01": 0.3, "tree_bole_02": 0.35,
			"tree_spruce_04": 0.7, "tree_sapling_01": 0.6}
	var names := []
	var weights := PackedFloat32Array()
	for t in info.trees:
		var ratio: float = radius / t.canopy_radius
		var fit := exp(-pow(log(ratio) / 0.28, 2.0))
		names.append(t)
		weights.append(0.0 if not deep and t.suits == ["deep forest"] else fit * rare.get(t.name, 1.0) + 0.00001)
	var t: Dictionary = names[rng.rand_weighted(weights)]
	return [t.name, clampf(radius / t.canopy_radius, 0.72, 1.3)]
