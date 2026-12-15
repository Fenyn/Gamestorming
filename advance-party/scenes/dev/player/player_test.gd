extends Node3D

const SHOT_DIR: String = "res://scenes/dev/player/shots/"

var _failures: int = 0
var _signals: Array[String] = []

@onready var _player: CharacterBody3D = $Player
@onready var _env: WorldEnvironment = $WorldEnvironment
@onready var _sun: DirectionalLight3D = $Sun


func _ready() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	_player.capture_mouse_when_enabled = false
	_player.primary_pressed.connect(func() -> void: _signals.append("primary_pressed"))
	_player.primary_released.connect(func() -> void: _signals.append("primary_released"))
	_player.secondary_pressed.connect(func() -> void: _signals.append("secondary_pressed"))
	_player.secondary_released.connect(func() -> void: _signals.append("secondary_released"))
	_player.interact_pressed.connect(func() -> void: _signals.append("interact_pressed"))
	_player.rotate_pressed.connect(func() -> void: _signals.append("rotate_pressed"))
	_player.hotbar_selected.connect(func(i: int) -> void: _signals.append("hotbar_%d" % i))
	_run.call_deferred()


func _check(label: String, ok: bool, detail: String) -> void:
	if not ok:
		_failures += 1
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", label, detail])


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _reset(pos: Vector3, yaw: float, pitch: float) -> void:
	_player.global_position = pos
	_player.velocity = Vector3.ZERO
	_player.set_look(yaw, pitch)
	await _frames(10)


func _hold(action: String, seconds: float) -> void:
	Input.action_press(action)
	await _frames(int(round(seconds * float(Engine.physics_ticks_per_second))))
	Input.action_release(action)


func _tap(action: String) -> void:
	Input.action_press(action)
	await _frames(3)
	Input.action_release(action)
	await _frames(3)


func _run() -> void:
	await _frames(5)
	_check("mouse not captured", Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, "mode=%d" % Input.mouse_mode)

	# Walk and sprint: 2 s each, start from rest.
	await _reset(Vector3(0, 0.02, 60), 0.0, 0.0)
	var start: Vector3 = _player.global_position
	await _hold("move_forward", 2.0)
	var walked: float = start.distance_to(_player.global_position)
	_check("walk 2 s ~10 m", absf(walked - 10.0) <= 1.0, "%.2f m" % walked)

	await _reset(Vector3(0, 0.02, 60), 0.0, 0.0)
	start = _player.global_position
	Input.action_press("sprint")
	await _hold("move_forward", 2.0)
	Input.action_release("sprint")
	var sprinted: float = start.distance_to(_player.global_position)
	_check("sprint 2 s ~16 m", absf(sprinted - 16.0) <= 1.6, "%.2f m" % sprinted)

	# Stop is crisp: after release the body halts within 0.25 s.
	await _reset(Vector3(0, 0.02, 60), 0.0, 0.0)
	await _hold("move_forward", 1.0)
	await _frames(15)
	var stop_speed: float = _player.velocity.length()
	_check("stops within 0.25 s", stop_speed < 0.01, "speed=%.3f" % stop_speed)

	# Speed scale and can_sprint.
	await _reset(Vector3(0, 0.02, 60), 0.0, 0.0)
	_player.speed_scale = 0.6
	_player.can_sprint = false
	Input.action_press("sprint")
	Input.action_press("move_forward")
	await _frames(60)
	var scaled_speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	Input.action_release("move_forward")
	Input.action_release("sprint")
	_player.speed_scale = 1.0
	_player.can_sprint = true
	_check("scale 0.6, no sprint = 3 m/s", absf(scaled_speed - 3.0) <= 0.15, "%.3f m/s" % scaled_speed)

	# Jump.
	await _reset(Vector3(0, 0.02, 60), 0.0, 0.0)
	await _frames(10)
	var floor_y: float = _player.global_position.y
	Input.action_press("jump")
	var peak: float = floor_y
	for i: int in 120:
		await _frames(1)
		if i == 2:
			Input.action_release("jump")
		peak = maxf(peak, _player.global_position.y)
	var jump_h: float = peak - floor_y
	var expected_h: float = float(_player.jump_height)
	_check("jump peak = jump_height", absf(jump_h - expected_h) <= expected_h * 0.1, "%.3f m (want %.2f)" % [jump_h, expected_h])
	_check("jump returns to floor", _player.is_on_floor() and absf(_player.global_position.y - floor_y) < 0.05, "y=%.3f floor=%.3f" % [_player.global_position.y, floor_y])

	# Look target.
	await _reset(Vector3(0, 0.02, 0), 0.0, 0.0)
	_check("crate at 2.25 m is target", _player.look_target == $CrateNear, "target=%s" % str(_player.look_target))
	_check("look_point on crate face", absf(_player.look_point.z - (-2.25)) < 0.05, "z=%.3f" % _player.look_point.z)
	await _reset(Vector3(30, 0.02, 0), 0.0, 0.0)
	_check("crate at 6 m gives null", _player.look_target == null, "target=%s" % str(_player.look_target))
	await _reset(Vector3(0, 0.02, 0.0), 0.0, 0.0)
	_player.set_look(deg_to_rad(-90.0), 0.0)
	await _frames(3)
	_check("turned away from crate gives null", _player.look_target == null, "target=%s" % str(_player.look_target))

	# Ground point.
	await _reset(Vector3(0, 0.02, 30), 0.0, -deg_to_rad(45.0))
	_check("ground_point found at 45 deg down", _player.has_ground_point, "has=%s" % str(_player.has_ground_point))
	var gp: Vector3 = _player.ground_point
	_check("ground_point on floor where camera points", absf(gp.y) < 0.02 and absf(gp.z - 28.35) < 0.06, "gp=%s" % str(gp))
	await _reset(Vector3(0, 0.02, 30), 0.0, -deg_to_rad(10.0))
	_check("no ground_point beyond 8 m", not _player.has_ground_point, "has=%s" % str(_player.has_ground_point))

	# Mouse look.
	await _reset(Vector3(0, 0.02, 60), 0.0, 0.0)
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.relative = Vector2(100, 0)
	_player._unhandled_input(motion)
	var want_yaw: float = -0.22 * float(Settings.mouse_sensitivity)
	_check("mouse x turns yaw", absf(_player.rotation.y - want_yaw) < 0.005, "yaw=%.4f want=%.4f" % [_player.rotation.y, want_yaw])
	motion = InputEventMouseMotion.new()
	motion.relative = Vector2(0, -100000)
	_player._unhandled_input(motion)
	var head: Node3D = _player.get_camera().get_parent() as Node3D
	_check("pitch clamps up at 85 deg", absf(head.rotation.x - deg_to_rad(85.0)) < 0.001, "pitch=%.4f" % head.rotation.x)
	motion = InputEventMouseMotion.new()
	motion.relative = Vector2(0, 100000)
	_player._unhandled_input(motion)
	_check("pitch clamps down at -85 deg", absf(head.rotation.x + deg_to_rad(85.0)) < 0.001, "pitch=%.4f" % head.rotation.x)
	_player.controls_enabled = false
	var yaw_before: float = _player.rotation.y
	motion = InputEventMouseMotion.new()
	motion.relative = Vector2(500, 0)
	_player._unhandled_input(motion)
	_check("no look when controls disabled", _player.rotation.y == yaw_before, "yaw=%.4f" % _player.rotation.y)
	Input.action_press("move_forward")
	await _frames(30)
	Input.action_release("move_forward")
	_check("no move when controls disabled", _player.velocity.length() < 0.01, "speed=%.3f" % _player.velocity.length())
	_signals.clear()
	await _tap("interact")
	_check("no signals when controls disabled", _signals.is_empty(), str(_signals))
	_player.controls_enabled = true

	# Ramp climb and hold.
	await _reset(Vector3(15, 0.02, -4), 0.0, 0.0)
	await _hold("move_forward", 2.0)
	await _frames(30)
	var ramp_y: float = _player.global_position.y
	_check("climbs the 30 deg ramp", ramp_y > 1.0 and ramp_y < 5.0, "y=%.3f" % ramp_y)
	var rest_pos: Vector3 = _player.global_position
	await _frames(120)
	var drift: float = rest_pos.distance_to(_player.global_position)
	_check("does not slide on ramp", drift < 0.03, "drift=%.4f m" % drift)

	# Signals.
	_signals.clear()
	await _tap("primary")
	await _tap("secondary")
	await _tap("interact")
	await _tap("rotate")
	await _tap("hotbar_3")
	var want_signals: Array[String] = [
		"primary_pressed", "primary_released", "secondary_pressed", "secondary_released",
		"interact_pressed", "rotate_pressed", "hotbar_2",
	]
	_check("input signals fire once each", _signals == want_signals, str(_signals))

	# Lamp.
	_check("lamp off by default", not _player.lamp_on, "on=%s" % str(_player.lamp_on))
	await _tap("lamp")
	_check("lamp toggles on", _player.lamp_on, "on=%s" % str(_player.lamp_on))
	await _tap("lamp")
	_check("lamp toggles off", not _player.lamp_on, "on=%s" % str(_player.lamp_on))

	# Head motion off switch.
	await _reset(Vector3(0, 0.02, 60), 0.0, 0.0)
	_player.head_motion_scale = 0.0
	var cam: Camera3D = _player.get_camera()
	var max_off: float = 0.0
	Input.action_press("move_forward")
	for i: int in 60:
		await _frames(1)
		max_off = maxf(max_off, cam.position.length())
	Input.action_release("move_forward")
	_check("head motion scale 0 keeps camera still", max_off == 0.0, "offset=%.5f" % max_off)
	_player.head_motion_scale = 1.0
	await _reset(Vector3(0, 0.02, 60), 0.0, 0.0)
	Input.action_press("move_forward")
	for i: int in 60:
		await _frames(1)
		max_off = maxf(max_off, cam.position.length())
	Input.action_release("move_forward")
	_check("head bob moves camera while walking", max_off > 0.01 and max_off < 0.06, "offset=%.5f" % max_off)

	await _shots()
	print("SPIKE RESULT: %s" % ("PASS" if _failures == 0 else "FAIL"))
	get_tree().quit(0 if _failures == 0 else 1)


func _save_shot(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var dir: String = ProjectSettings.globalize_path(SHOT_DIR)
	DirAccess.make_dir_recursive_absolute(dir)
	var err: int = image.save_png(dir + file_name)
	print("shot %s %dx%d err=%d" % [file_name, image.get_width(), image.get_height(), err])


func _shots() -> void:
	await _reset(Vector3(-1.5, 0.02, 6), deg_to_rad(-12.0), -deg_to_rad(8.0))
	await _frames(20)
	await _save_shot("spawn.png")

	var env: Environment = _env.environment
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.01, 0.02)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.02, 0.02, 0.03)
	_sun.light_energy = 0.0
	await _reset(Vector3(-1.5, 0.02, 6), deg_to_rad(-12.0), -deg_to_rad(8.0))
	await _tap("lamp")
	await _frames(20)
	await _save_shot("lamp.png")
