extends Node3D
## Walk through the yard. 1 to 8 jump to the places, N day or dusk, L all lights, K snowfall, F fog, E uses gates, cage door, ring switch, notebook and cup, F11 full screen.

## key -> place: plan position (x east, y north), point looked at (x, y, height)
const PLACES := {
	"start": [Vector2(12.4, 21.4), Vector3(9.0, 48.0, 1.5)],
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

@onready var player: CharacterBody3D = $player
@onready var yard: Node3D = $yard


func _ready() -> void:
	for key in ["lights_key", "snow_key", "fog_key"]:       # the F1 menu then names L, K and F
		add_to_group(key)
	go("start")


func go(place: String) -> void:
	var p: Array = PLACES[place]
	var high := place == "aerial"
	var y := AERIAL_HEIGHT if high else ground(p[0].x, p[0].y) + 0.05
	player.put(Vector3(p[0].x, y, -p[0].y), Vector3(p[1].x, p[1].z, -p[1].y), high)


## height of the snow, from the terrain itself
func ground(x: float, y: float) -> float:
	var from := Vector3(x, 3.0 if x > -140 else 30.0, -y)
	get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from + Vector3(0, 27, 0), from - Vector3(0, 40, 0))
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else 0.0


func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo:
		return
	var k: Key = (e as InputEventKey).physical_keycode
	if k >= KEY_1 and k <= KEY_8:
		go(PLACES.keys()[k - KEY_0])
	elif k == KEY_N:
		yard.dusk = not yard.dusk
	elif k == KEY_L:
		yard.set_lights(not yard.lights)
	elif k == KEY_K:
		yard.set_snowfall(not yard.snowfall)
	elif k == KEY_F:
		yard.set_fog(not yard.fog)
	elif k == KEY_F11:
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
