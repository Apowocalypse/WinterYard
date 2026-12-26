extends Node
## The luggage box in the speeder's tail. The lid is a door of interact.gd; here the tub is drawn only while the lid is not quite shut, its lamp follows
## the lid. Whatever sits on `seat` looks along its x axis: always towards the pavement. Child of street.gd.

const RISE := 0.11                                # so much the tray lifts what sits on it, once the lid is out of the way
const LAMP := [0.10, 0.045]                       # strength by day and at dusk
var lid: Node3D
var tub: Node3D
var tray: Node3D
var seat: Node3D
var _lamp := OmniLight3D.new()
var _strip: BaseMaterial3D
var _glow := 1.0


func _init(vehicles: Node3D) -> void:
	name = "speeder_box"
	lid = vehicles.find_child("st_vehicles_speeder_box_lid", true, false)
	tub = vehicles.find_child("st_vehicles_speeder_box", true, false)
	tray = vehicles.find_child("st_vehicles_speeder_box_tray", true, false)
	seat = vehicles.find_child("st_vehicles_speeder_box_seat", true, false)
	seat.rotation.y = PI / 2.0                        # from aft to the pavement
	tub.visible = false
	_lamp.position = Vector3(3.90, 1.19, 0.0)         # below the strip; the speeder's own axes
	_lamp.light_color = Color(1.0, 0.95, 0.88)
	_lamp.omni_range = 0.6
	_lamp.omni_attenuation = 1.0
	_lamp.light_specular = 0.2
	tub.add_child(_lamp)
	for i in (tub as MeshInstance3D).mesh.get_surface_count():      # a strip of its own: bright whenever the box is open, whatever the day does to the others
		var m := (tub as MeshInstance3D).mesh.surface_get_material(i) as BaseMaterial3D
		if m.resource_name.begins_with("st_glow"):
			_strip = m.duplicate()
			_strip.resource_name = "speeder_box_strip"
			_glow = m.emission_energy_multiplier
			(tub as MeshInstance3D).set_surface_override_material(i, _strip)


## is it open, or on its way?
func is_open() -> bool:
	return lid.get_meta("use_open", false)


func _process(_delta: float) -> void:
	var at: float = lid.get_meta("use_at", 0.0)
	tub.visible = at > 0.0
	tray.position.y = RISE * smoothstep(0.4, 1.0, at)
	if at > 0.0:
		var street := get_parent()
		_lamp.light_energy = LAMP[int(street.dusk)] * at * float(street.lights)
		_strip.emission_energy_multiplier = _glow * (0.5 if street.dusk else 0.9) * at * float(street.lights)
