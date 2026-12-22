extends CharacterBody3D
## First person walker. WASD, mouse, Shift runs, Space jumps, Esc frees the mouse, a click catches it again.
## The debug menu relies on: group "player", walk_speed, run_speed, a child Camera3D, movement in _physics_process.

const STEP := 0.32
const EYE := 1.7

@export var walk_speed := 1.9
@export var run_speed := 5.5
var hover := false                 # aerial view: glides level, does not fall
var auto := Vector3.ZERO           # a test drives the body with this instead of the keys

@onready var cam: Camera3D = $camera


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-e.relative.x * 0.0022)
		cam.rotation.x = clampf(cam.rotation.x - e.relative.y * 0.0022, -1.5, 1.5)
	elif e is InputEventMouseButton and e.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e is InputEventKey and e.pressed and e.physical_keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _key(k: Key) -> float:
	return float(Input.is_physical_key_pressed(k))


func _physics_process(delta: float) -> void:
	var want := Vector3(_key(KEY_D) - _key(KEY_A), 0, _key(KEY_S) - _key(KEY_W))
	want = (basis * want).normalized() * (run_speed if Input.is_physical_key_pressed(KEY_SHIFT) else walk_speed)
	if auto != Vector3.ZERO:
		want = auto
	if hover:
		position += want * 6.0 * delta
		return
	var ease := 1.0 - exp(-delta * (12.0 if is_on_floor() else 2.0))
	velocity.x = lerpf(velocity.x, want.x, ease)
	velocity.z = lerpf(velocity.z, want.z, ease)
	if is_on_floor():
		if Input.is_physical_key_pressed(KEY_SPACE):
			velocity.y = 3.6
	else:
		velocity.y -= 9.8 * delta
	var before := position.y
	if is_on_floor() and velocity.y <= 0.0:
		_step_up(delta)
	move_and_slide()
	# the eyes follow a step softly
	var jolt := position.y - before
	if absf(jolt) > 0.05 and absf(jolt) < 0.5 and is_on_floor():
		cam.position.y -= jolt
	cam.position.y = lerpf(cam.position.y, EYE, 1.0 - exp(-delta * 12.0))


## walk up anything lower than STEP that has a floor on top
func _step_up(delta: float) -> void:
	var ahead := Vector3(velocity.x, 0, velocity.z) * delta
	if ahead.length() < 0.001 or not test_move(global_transform, ahead):
		return
	var reach := ahead.normalized() * maxf(ahead.length(), 0.10)      # far enough that the round foot stands on the edge
	for high: float in [STEP, 0.22, 0.12]:         # the lower ones for a sill under a low lintel
		var up := global_transform
		if test_move(up, Vector3.UP * high):
			continue
		up.origin.y += high
		if test_move(up, reach):
			continue
		up.origin += reach
		var hit := KinematicCollision3D.new()
		if test_move(up, Vector3.DOWN * high, hit) and hit.get_normal().y > 0.7:
			global_position.y += high + hit.get_travel().y + 0.005
			return


func put(where: Vector3, look: Vector3, high := false) -> void:
	hover = high
	velocity = Vector3.ZERO
	global_position = where
	var d := look - (where + Vector3(0, EYE, 0))
	rotation = Vector3(0, atan2(-d.x, -d.z), 0)
	cam.rotation = Vector3(atan2(d.y, Vector2(d.x, d.z).length()), 0, 0)
	cam.position.y = EYE
