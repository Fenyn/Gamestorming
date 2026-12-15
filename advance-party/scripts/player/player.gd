extends CharacterBody3D

signal primary_pressed()
signal primary_released()
signal secondary_pressed()
signal secondary_released()
signal interact_pressed()
signal rotate_pressed()
signal hotbar_selected(index: int)

const HOTBAR_SLOTS: int = 8
const INTERACT_MASK: int = 4 | 8 | 16
const TERRAIN_MASK: int = 1

@export_group("Movement")
@export var jump_height: float = 1.2
@export var ground_accel: float = 50.0
@export var ground_decel: float = 70.0
@export var air_accel: float = 12.0

@export_group("Look")
@export var radians_per_pixel: float = 0.0022
@export var max_pitch_degrees: float = 85.0

@export_group("Camera motion")
## Scales head bob and landing dip. 0 switches both off.
@export var head_motion_scale: float = 1.0
@export var bob_amplitude: float = 0.035
@export var bob_cycles_per_metre: float = 0.35
@export var dip_per_speed: float = 0.02
@export var dip_max: float = 0.15
@export var dip_recovery: float = 9.0

@export_group("Mouse")
## When false the player never touches the mouse mode. Test scenes turn this off.
@export var capture_mouse_when_enabled: bool = true

## Top speeds in m/s and gravity in m/s², from rules.player in data/rules.json. The world scene sets
## them from the running game's data; a player scene with no world takes the data Game loaded.
var walk_speed: float = 0.0
var sprint_speed: float = 0.0
var gravity: float = 0.0
var speed_scale: float = 1.0
var can_sprint: bool = true

var controls_enabled: bool = true:
	set(value):
		controls_enabled = value
		if is_node_ready():
			_apply_mouse_mode()

var look_target: Object = null
var look_point: Vector3 = Vector3.ZERO
var ground_point: Vector3 = Vector3.ZERO
var has_ground_point: bool = false

var lamp_on: bool:
	get:
		return _lamp.visible

var _pitch: float = 0.0
var _bob_phase: float = 0.0
var _bob_blend: float = 0.0
var _dip: float = 0.0
var _was_on_floor: bool = true

@onready var _head: Node3D = $Head
@onready var _camera: Camera3D = $Head/Camera3D
@onready var _lamp: SpotLight3D = $Head/Camera3D/Lamp
@onready var _interact_ray: RayCast3D = $Head/InteractRay
@onready var _ground_ray: RayCast3D = $Head/GroundRay


func _ready() -> void:
	if Game.data != null and Game.data.is_valid():
		use_rules(Game.data.rules)
	floor_snap_length = 0.3
	floor_stop_on_slope = true
	_interact_ray.collision_mask = INTERACT_MASK
	_ground_ray.collision_mask = TERRAIN_MASK
	_apply_mouse_mode()


func _exit_tree() -> void:
	if controls_enabled and capture_mouse_when_enabled:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Takes walk_speed, sprint_speed and gravity from `rules`.
func use_rules(rules: GameData.RulesDef) -> void:
	walk_speed = rules.walk_speed
	sprint_speed = rules.sprint_speed
	gravity = rules.gravity


func get_camera() -> Camera3D:
	return _camera


func set_look(yaw: float, pitch: float) -> void:
	rotation.y = yaw
	_pitch = clampf(pitch, -deg_to_rad(max_pitch_degrees), deg_to_rad(max_pitch_degrees))
	_head.rotation.x = _pitch


func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled:
		return
	if event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		var step: float = radians_per_pixel * Settings.mouse_sensitivity
		set_look(rotation.y - motion.relative.x * step, _pitch - motion.relative.y * step)


func _physics_process(delta: float) -> void:
	_update_rays()
	if controls_enabled:
		_emit_input_signals()
	_move(delta)
	_update_camera_motion(delta)


func _apply_mouse_mode() -> void:
	if not capture_mouse_when_enabled:
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if controls_enabled else Input.MOUSE_MODE_VISIBLE


func _move(delta: float) -> void:
	var input_dir: Vector2 = Vector2.ZERO
	var wants_sprint: bool = false
	if controls_enabled:
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		wants_sprint = Input.is_action_pressed("sprint") and can_sprint
	var top_speed: float = (sprint_speed if wants_sprint else walk_speed) * speed_scale
	var wish: Vector3 = (global_transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)) * top_speed
	var horizontal: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	var accel: float
	if not is_on_floor():
		accel = air_accel
	elif wish.length_squared() > 0.0001:
		accel = ground_accel
	else:
		accel = ground_decel
	horizontal = horizontal.move_toward(wish, accel * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	if is_on_floor():
		velocity.y = 0.0
		if controls_enabled and Input.is_action_just_pressed("jump"):
			velocity.y = sqrt(2.0 * gravity * jump_height)
	else:
		velocity.y -= gravity * delta

	var fall_speed: float = -velocity.y
	move_and_slide()
	var on_floor: bool = is_on_floor()
	if on_floor and not _was_on_floor and fall_speed > 0.0:
		_dip = minf(fall_speed * dip_per_speed, dip_max)
	_was_on_floor = on_floor


func _update_camera_motion(delta: float) -> void:
	var speed: float = Vector2(velocity.x, velocity.z).length()
	var walking: bool = is_on_floor() and speed > 0.5
	_bob_blend = move_toward(_bob_blend, 1.0 if walking else 0.0, delta * 8.0)
	if walking:
		_bob_phase += speed * bob_cycles_per_metre * TAU * delta
	_dip = move_toward(_dip, 0.0, dip_recovery * delta * maxf(_dip, 0.02))
	var bob: Vector3 = Vector3(
		cos(_bob_phase) * bob_amplitude * 0.5,
		sin(_bob_phase * 2.0) * bob_amplitude,
		0.0
	) * _bob_blend
	_camera.position = (bob + Vector3(0.0, -_dip, 0.0)) * head_motion_scale


func _update_rays() -> void:
	_interact_ray.force_raycast_update()
	_ground_ray.force_raycast_update()
	if _interact_ray.is_colliding():
		look_target = _interact_ray.get_collider()
		look_point = _interact_ray.get_collision_point()
	else:
		look_target = null
		look_point = _interact_ray.to_global(_interact_ray.target_position)
	has_ground_point = _ground_ray.is_colliding()
	if has_ground_point:
		ground_point = _ground_ray.get_collision_point()


func _emit_input_signals() -> void:
	if Input.is_action_just_pressed("primary"):
		primary_pressed.emit()
	if Input.is_action_just_released("primary"):
		primary_released.emit()
	if Input.is_action_just_pressed("secondary"):
		secondary_pressed.emit()
	if Input.is_action_just_released("secondary"):
		secondary_released.emit()
	if Input.is_action_just_pressed("interact"):
		interact_pressed.emit()
	if Input.is_action_just_pressed("rotate"):
		rotate_pressed.emit()
	if Input.is_action_just_pressed("lamp"):
		_lamp.visible = not _lamp.visible
	for i: int in HOTBAR_SLOTS:
		if Input.is_action_just_pressed("hotbar_%d" % (i + 1)):
			hotbar_selected.emit(i)
