class_name Player
extends CharacterBody3D
## First-person walker. Interaction lives in Interactor, building in BuildTool.

const WALK_SPEED: float = 4.0
const SPRINT_SPEED: float = 6.5
const ACCEL: float = 12.0
const GRAVITY: float = 9.8
const LOOK_SENSITIVITY: float = 0.0025
const RADIUS: float = 0.3
const HEIGHT: float = 1.75
const EYE: float = 1.6
const CROUCH_HEIGHT: float = 1.1
const CROUCH_EYE: float = 0.95
const CROUCH_SPEED: float = 2.0
const JUMP_SPEED: float = 4.2

const LOCK_BLEND: float = 0.25
## After the camera comes back, mouse look stays off this long (s), so motion made for a work or
## a screen does not turn the head.
const LOOK_GRACE: float = 0.15

var crouched: bool = false
## Mouse look and work motion are ignored until this time (msec, Time.get_ticks_msec).
var _quiet_until: int = 0
## Set when the camera comes back; movement keys held from a work stay ignored until released.
var _hold_moves: bool = false
## True while a MachineWork holds the camera or a screen is open: no walking, no mouse look.
var locked: bool = false
## True while a screen (order desk, letters) has the mouse.
var screen: bool = false
## Free mouse (Tab): the cursor is shown and the view stops turning; the aim ray follows the cursor
## so it can click the HUD and build or use what is under it. Off by default.
var free_mouse: bool = false
var _ray_reach: float = 6.5
var _lock_tween: Tween = null
var _fov: float = 75.0

@onready var head: Node3D = %Head
@onready var _shape: CollisionShape3D = %BodyShape
@onready var _capsule: CapsuleShape3D = _shape.shape as CapsuleShape3D
@onready var camera: Camera3D = %Camera
@onready var ray: RayCast3D = %Ray
@onready var interactor: Interactor = %Interactor
@onready var build_tool: BuildTool = %BuildTool


func bind(sim: VesselSim) -> void:
	interactor.bind(sim, self)
	build_tool.bind(sim, self)


func _ready() -> void:
	_fov = camera.fov
	_ray_reach = ray.target_position.length()
	if not OS.get_cmdline_user_args().has("--no-capture"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Moves the camera to a fixed view (world transform) for hand work.
func lock_view(view: Transform3D, fov: float) -> void:
	locked = true
	velocity = Vector3.ZERO
	_quiet_for(LOCK_BLEND)
	var from: Transform3D = camera.global_transform
	camera.top_level = true
	camera.global_transform = from
	_blend_camera(view, fov)


## Stops the player and frees the mouse for a screen.
func open_screen() -> void:
	screen = true
	locked = true
	velocity = Vector3.ZERO
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close_screen() -> void:
	screen = false
	locked = false
	_settle(0.0)
	if not free_mouse and not OS.get_cmdline_user_args().has("--no-capture"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func set_free_mouse(on: bool) -> void:
	free_mouse = on
	if on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		_settle(0.0)
		if not OS.get_cmdline_user_args().has("--no-capture"):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## World direction of the aim: the view's centre, or the cursor in free mouse.
func aim_dir() -> Vector3:
	return (ray.global_transform.basis * ray.target_position).normalized()


func _process(_delta: float) -> void:
	var local: Vector3 = Vector3.FORWARD
	if free_mouse and not locked:
		local = camera.project_local_ray_normal(get_viewport().get_mouse_position())
	ray.target_position = local * _ray_reach


## Gives the camera back to the head.
func unlock_view() -> void:
	if not locked:
		return
	locked = false
	_settle(LOCK_BLEND)
	_blend_camera(head.global_transform, _fov, func() -> void:
		camera.top_level = false
		camera.transform = Transform3D.IDENTITY)


## True while the camera is moving into or out of a locked view, or just after: mouse motion then
## belongs to nothing.
func is_settling() -> bool:
	return Time.get_ticks_msec() < _quiet_until


func _quiet_for(seconds: float) -> void:
	_quiet_until = Time.get_ticks_msec() + roundi(seconds * 1000.0)


## Leaving a work or a screen: drop the mouse motion and held keys that were meant for it.
func _settle(blend: float) -> void:
	velocity = Vector3.ZERO
	_quiet_for(blend + LOOK_GRACE)
	_hold_moves = true


func _blend_camera(to: Transform3D, fov: float, done: Callable = Callable()) -> void:
	if _lock_tween != null and _lock_tween.is_valid():
		_lock_tween.kill()
	_lock_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_lock_tween.tween_property(camera, "global_transform", to, LOCK_BLEND)
	_lock_tween.tween_property(camera, "fov", fov, LOCK_BLEND)
	if done.is_valid():
		_lock_tween.chain().tween_callback(done)


## A short camera jolt (for a batch landing).
func jolt(strength: float) -> void:
	if not locked:
		return
	var base: Vector3 = camera.position
	var t: Tween = create_tween()
	t.tween_property(camera, "position", base + Vector3(0.0, -strength, 0.0), 0.04)
	t.tween_property(camera, "position", base, 0.12).set_trans(Tween.TRANS_SINE)


func _unhandled_input(event: InputEvent) -> void:
	if screen:
		return
	var captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event.is_action_pressed("free_mouse") and not locked:
		set_free_mouse(not free_mouse)
		get_viewport().set_input_as_handled()
		return
	if locked:
		if event.is_action_pressed("pause"):
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and not captured:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and captured:
		if is_settling():
			return
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		rotate_y(-motion.relative.x * LOOK_SENSITIVITY)
		head.rotation.x = clampf(head.rotation.x - motion.relative.y * LOOK_SENSITIVITY, -1.5, 1.5)
	elif event.is_action_pressed("pause"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and not captured \
			and not free_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if locked:
		velocity = Vector3.ZERO
		return
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif Input.is_action_just_pressed("jump") and not crouched:
		velocity.y = JUMP_SPEED
	_update_crouch(delta)
	var input: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if _hold_moves:
		if input == Vector2.ZERO:
			_hold_moves = false
		input = Vector2.ZERO
	var dir: Vector3 = (transform.basis * Vector3(input.x, 0.0, input.y)).normalized()
	var speed: float = SPRINT_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED
	if crouched:
		speed = CROUCH_SPEED
	var flat: Vector3 = Vector3(velocity.x, 0.0, velocity.z).lerp(dir * speed, minf(1.0, ACCEL * delta))
	velocity.x = flat.x
	velocity.z = flat.z
	move_and_slide()


func _update_crouch(delta: float) -> void:
	var want: bool = Input.is_action_pressed("crouch")
	if want and not crouched:
		crouched = true
		_set_height(CROUCH_HEIGHT)
	elif not want and crouched and not test_move(global_transform, Vector3.UP * (HEIGHT - CROUCH_HEIGHT)):
		crouched = false
		_set_height(HEIGHT)
	var eye: float = CROUCH_EYE if crouched else EYE
	head.position.y = move_toward(head.position.y, eye, delta * 6.0)


func _set_height(h: float) -> void:
	_capsule.height = h
	_shape.position.y = h * 0.5


## The machine view the crosshair is on within reach, or null.
func aimed_view(reach: float) -> MachineView:
	if not ray.is_colliding():
		return null
	if camera.global_position.distance_to(ray.get_collision_point()) > reach:
		return null
	return ray.get_collider() as MachineView


## The belt or pipe the crosshair is on within reach, or null.
func aimed_link(reach: float) -> LinkView:
	if not ray.is_colliding():
		return null
	if camera.global_position.distance_to(ray.get_collision_point()) > reach:
		return null
	var hit: Object = ray.get_collider()
	if hit is LinkView:
		return hit as LinkView
	var node: Node = hit as Node
	if node != null and node.get_parent() is LinkView:
		return node.get_parent() as LinkView
	return null


## The world point the crosshair is on. Only meaningful while aimed_view() is not null.
func aimed_point() -> Vector3:
	return ray.get_collision_point()
