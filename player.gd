extends CharacterBody3D
## First person walker. WASD, mouse, Shift runs, Caps Lock switches a slow walk on and off, C crouching, Space jumps, the right mouse button zooms while it is held, a click catches the mouse.
## The debug menu relies on: group "player", walk_speed, run_speed, a child Camera3D, movement in _physics_process.

const STEP := 0.32
const EYE := 1.7
const LOW_EYE := 1.0
const BODY := 1.74                 # height of the capsule, standing and crouched
const LOW_BODY := 1.1
const ZOOM_FOV := 28.0             # degrees, with the right mouse button held
const ZOOM_TIME := 0.15
const TURN := 0.0022               # radians per dot of the mouse

@export var walk_speed := 2.3
@export var run_speed := 5.5
@export var slow_speed := 1.4
@export var crouch_speed := 1.0
var slow := false                  # Caps Lock
var crouch := false                # C: wants to be down
var low := false                   # is down; stays so until there is room above
var hover := false                 # aerial view: glides level, does not fall
var still := false                 # the menu is open: no walking, looking, zoom
var smooth := false                 # the camera is drawn between two steps of the physics (graphics.gd)
var _from := Vector3.INF           # the eyes before the last step
var _shift := Vector3.ZERO         # how far the camera now is from the body's true eyes
var _hangs := 0.0                  # seconds in the air without falling: wedged between two slopes
var _zooming := false
var _zoom := 0.0                   # 0 to 1
var _wide := 0.0                   # the field of view without the zoom, whoever set it
var _set := 0.0                    # the one the zoom has set

@onready var cam: Camera3D = $camera
@onready var shape: CollisionShape3D = $shape


func _ready() -> void:
	process_priority = -10             # before all that asks where the camera is
	get_tree().physics_frame.connect(_before_step)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and _caught():
		var turn := TURN
		if _zoom > 0.0:                # as many dots of the mouse for a way across the screen as without it
			turn *= tan(deg_to_rad(cam.fov) / 2.0) / tan(deg_to_rad(_wide) / 2.0)
		rotate_y(-e.relative.x * turn)
		cam.rotation.x = clampf(cam.rotation.x - e.relative.y * turn, -1.5, 1.5)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT:
		_zooming = e.pressed and _caught()
	elif e is InputEventMouseButton and e.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e is InputEventKey and e.pressed and not e.echo and is_physics_processing() and not hover:      # not while flying
		if e.physical_keycode == KEY_CAPSLOCK:
			slow = not slow
		elif e.physical_keycode == KEY_C:
			crouch = not crouch


func _caught() -> bool:
	return not still and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


## The camera is back at the true eyes before anything moves or looks.
func _before_step() -> void:
	_to_the_eyes()
	_from = cam.global_position


func _to_the_eyes() -> void:
	cam.position -= _shift
	_shift = Vector3.ZERO


## The zoom, walking and flying. An open menu frees the mouse and so ends it; whoever sets the camera's field of view meanwhile sets the wide one.
func _process(delta: float) -> void:
	_to_the_eyes()
	var way := cam.global_position - _from
	if smooth and way.length() < 4.0:          # flying at full speed makes 3 m in a step
		_shift = global_basis.inverse() * way * (Engine.get_physics_interpolation_fraction() - 1.0)
		cam.position += _shift
	if _zooming and not (_caught() and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)):
		_zooming = false
	if _zoom == 0.0 and not _zooming:
		return
	if _zoom == 0.0 or not is_equal_approx(cam.fov, _set):
		_wide = cam.fov
	_zoom = move_toward(_zoom, float(_zooming), delta / ZOOM_TIME)
	_set = lerpf(_wide, ZOOM_FOV, smoothstep(0.0, 1.0, _zoom))
	cam.fov = _set


func _key(k: Key) -> float:
	return float(not still and Input.is_physical_key_pressed(k))


func _physics_process(delta: float) -> void:
	var want := Vector3(_key(KEY_D) - _key(KEY_A), 0, _key(KEY_S) - _key(KEY_W))
	want = (basis * want).normalized() * (crouch_speed if low else run_speed if _key(KEY_SHIFT) else slow_speed if slow else walk_speed)
	if hover:
		position += want * 6.0 * delta
		return
	if crouch and not low and is_on_floor():
		_lower(true)
	elif low and not crouch and not test_move(global_transform, Vector3.UP * (BODY - LOW_BODY)):
		_lower(false)
	var ease := 1.0 - exp(-delta * (12.0 if is_on_floor() else 2.0))
	velocity.x = lerpf(velocity.x, want.x, ease)
	velocity.z = lerpf(velocity.z, want.z, ease)
	if (is_on_floor() or _hangs > 0.1) and _key(KEY_SPACE) and not low:
		velocity.y = 3.6
	elif not is_on_floor():
		velocity.y -= 9.8 * delta
	var before := position.y
	if is_on_floor() and velocity.y <= 0.0:
		_step_up(delta)
	move_and_slide()
	_hangs = 0.0 if is_on_floor() or absf(position.y - before) > 0.002 else _hangs + delta
	# the eyes follow a step softly
	var jolt := position.y - before
	if absf(jolt) > 0.05 and absf(jolt) < 0.5 and is_on_floor():
		cam.position.y -= jolt
	cam.position.y = lerpf(cam.position.y, LOW_EYE if low else EYE, 1.0 - exp(-delta * 12.0))


## the body's height; the feet stay where they are
func _lower(down: bool) -> void:
	low = down
	(shape.shape as CapsuleShape3D).height = LOW_BODY if down else BODY
	shape.position.y = (LOW_BODY if down else BODY) / 2.0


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
	_to_the_eyes()
	_from = Vector3.INF
	hover = high
	crouch = false
	_lower(false)
	velocity = Vector3.ZERO
	global_position = where
	var d := look - (where + Vector3(0, EYE, 0))
	rotation = Vector3(0, atan2(-d.x, -d.z), 0)
	cam.rotation = Vector3(atan2(d.y, Vector2(d.x, d.z).length()), 0, 0)
	cam.position.y = EYE
