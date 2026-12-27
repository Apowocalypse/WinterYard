extends Node3D
## Trellis with ivy, bench, grit bin and snow shovel on the yard side of the house. Child of the house, at its origin; `model` = back.glb.
## Lit by sky and lamps like the yard's own things, nothing baked, nothing to switch. Wood, iron and snow are the yard's own materials (props.glb).
const YARDS := "res://yard/parts/props/props.glb"
const NEAR := {"back_climber_twigs": 60.0, "back_trellis_snow": 60.0, "back_shovel_snow": 45.0, "back_bin_snow": 80.0, "back_bench_snow": 100.0}      # drawn up to here, metres
## boxes to walk against: middle, size (Godot metres in the house): bench (seat), grit bin, blade of the shovel. None on the trellis: the wall behind it stops everybody
const SOLID := [[Vector3(9.34, 0.22, -20.345), Vector3(1.36, 0.46, 0.44)], [Vector3(10.33, 0.22, -20.31), Vector3(0.44, 0.50, 0.39)], [Vector3(10.79, 0.17, -20.17), Vector3(0.42, 0.34, 0.34)]]


func _ready() -> void:
	var own := {}
	if ResourceLoader.exists(YARDS):                 # the house's own small project has no yard: there the plain colours of the file stay
		var props := (load(YARDS) as PackedScene).instantiate()
		for mi: MeshInstance3D in props.find_children("*", "MeshInstance3D", true, false):
			for i in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(i)
				if m:
					own[m.resource_name] = m
		props.free()
	for mi: MeshInstance3D in $model.find_children("back_*", "MeshInstance3D", true, false):
		mi.visibility_range_end = NEAR.get(String(mi.name), 0.0)
		if mi.name in NEAR or ("climber" in mi.name and mi.name != "back_climber_leaves"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mi.mesh.get_surface_count():
			var n := mi.mesh.surface_get_material(i).resource_name
			if own.has(n):
				mi.set_surface_override_material(i, own[n])
			else:
				(mi.mesh.surface_get_material(i) as BaseMaterial3D).vertex_color_use_as_albedo = true      # the importer forgets it on the first surface: the leaves would be white
	var body := StaticBody3D.new()
	add_child(body)
	for b: Array in SOLID:
		var c := CollisionShape3D.new()
		c.shape = BoxShape3D.new()
		(c.shape as BoxShape3D).size = b[1]
		c.position = b[0]
		body.add_child(c)
