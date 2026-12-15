## Scripted run of walk.tscn: player, crater and sky together.
##   G:\Godot\Godot_v4.6.2-stable_win64_GDSCRIPTONLY.exe --path advance-party --position -4000,-4000 --resolution 1600x900 --fixed-fps 60 res://scenes/dev/walk/walk_check.tscn
## Options after "--": --mutate=mask|spawn breaks one thing in memory to prove a check fails.
##                     --mode=perf prints the average frame time (use --resolution 1920x1080 --disable-vsync, no --fixed-fps).
extends Node

const AtmoGlobals = preload("res://scripts/world/atmo_globals.gd")

const WALK_SCENE: String = "res://scenes/dev/walk/walk.tscn"
const SHOT_DIR: String = "res://scenes/dev/walk/shots/"

# Hand-read from basin.tscn, lander.tscn and designs/advance-party.md section 20.
const SPAWN_XZ: Vector2 = Vector2(0.5, 8.0)
const LANDER_HALF: float = 2.5
const IRON_CENTRE: Vector2 = Vector2(-40.0, -20.0)
const IRON_HALF: float = 6.0
const RIM_CREST: float = 120.0
const NOON: float = 0.3333
const MIDNIGHT: float = 0.8333

class ErrorCatcher extends Logger:
	var errors: Array[String] = []
	var _mutex: Mutex = Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == Logger.ERROR_TYPE_WARNING:
			return
		_mutex.lock()
		errors.append("%s:%d %s %s" % [file, line, code, rationale])
		_mutex.unlock()

var _catcher: ErrorCatcher = ErrorCatcher.new()
var _opts: Dictionary = {}
var _failures: int = 0
var _walk: Node3D = null
var _player: CharacterBody3D = null
var _blue_finished: int = 0


func _init() -> void:
	OS.add_logger(_catcher)


func _ready() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			var eq: int = arg.find("=")
			_opts[arg.substr(2, eq - 2)] = arg.substr(eq + 1)
	_walk = (load(WALK_SCENE) as PackedScene).instantiate() as Node3D
	_walk.set(&"auto_clock", false)
	_walk.set(&"capture_mouse", false)
	if _opts.get("mutate", "") == "spawn":
		(_walk.get_node("Basin/player_spawn") as Marker3D).position += Vector3(30.0, 0.0, 0.0)
	add_child(_walk)
	_player = _walk.get_node("Player") as CharacterBody3D
	if _opts.get("mutate", "") == "mask":
		_player.collision_mask |= 8
	_run.call_deferred()


func _check(label: String, ok: bool, detail: String) -> void:
	if not ok:
		_failures += 1
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", label, detail])


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _secs(seconds: float) -> int:
	return int(round(seconds * float(Engine.physics_ticks_per_second)))


func _ground(x: float, z: float) -> float:
	var space: PhysicsDirectSpaceState3D = _walk.get_world_3d().direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(x, 400.0, z), Vector3(x, -50.0, z), 1)
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return 0.0
	var p: Vector3 = hit["position"]
	return p.y


func _place(x: float, z: float, yaw: float, pitch: float) -> void:
	_player.global_position = Vector3(x, _ground(x, z) + 0.05, z)
	_player.velocity = Vector3.ZERO
	_player.set_look(yaw, pitch)
	await _frames(15)


## Yaw that points the player's forward (-Z) along a ground direction.
func _yaw_to(dx: float, dz: float) -> float:
	return atan2(-dx, -dz)


func _hold_for(actions: Array[String], seconds: float) -> void:
	for a: String in actions:
		Input.action_press(a)
	await _frames(_secs(seconds))
	for a: String in actions:
		Input.action_release(a)


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _run() -> void:
	if _opts.get("mode", "") == "perf":
		await _perf()
		return
	_walk.call(&"set_clock", NOON)
	await _frames(_secs(1.0))
	if _opts.get("only", "") == "gap":
		await _check_gap()
		get_tree().quit()
		return
	_check_spawn()
	await _check_flat_walk()
	await _check_deposit()
	await _check_rim()
	await _check_gap()
	await _check_lander()
	await _check_clock()
	await _shots()
	await _check_blue_sky()
	_check("no script or shader errors", _catcher.errors.is_empty(), "%d errors, first: %s" % [_catcher.errors.size(), _catcher.errors[0] if not _catcher.errors.is_empty() else "none"])
	print("SPIKE RESULT: %s" % ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	get_tree().quit(0 if _failures == 0 else 1)


func _check_spawn() -> void:
	var p: Vector3 = _player.global_position
	var off: float = _flat(p).distance_to(SPAWN_XZ)
	_check("spawn on the floor", absf(p.y) <= 0.05 and _player.is_on_floor(), "y=%.3f on_floor=%s" % [p.y, str(_player.is_on_floor())])
	_check("spawn within 1 m of the marker", off <= 1.0, "player (%.2f, %.2f), marker (%.1f, %.1f), %.1f m apart" % [p.x, p.z, SPAWN_XZ.x, SPAWN_XZ.y, off])
	_check("spawn outside the lander", absf(p.x) > LANDER_HALF or absf(p.z) > LANDER_HALF, "(%.2f, %.2f), lander box +-%.1f" % [p.x, p.z, LANDER_HALF])


func _check_flat_walk() -> void:
	await _place(SPAWN_XZ.x, SPAWN_XZ.y, -PI * 0.5, 0.0)
	var start: Vector3 = _player.global_position
	var max_dy: float = 0.0
	Input.action_press("move_forward")
	for i: int in _secs(6.0):
		await _frames(1)
		max_dy = maxf(max_dy, absf(_player.global_position.y))
	Input.action_release("move_forward")
	var moved: float = _flat(_player.global_position).distance_to(_flat(start))
	_check("flat walk 6 s covers 25 m", moved >= 25.0, "%.2f m to (%.1f, %.1f)" % [moved, _player.global_position.x, _player.global_position.z])
	_check("flat walk stays at height 0", max_dy <= 0.3, "worst |y| %.3f" % max_dy)


func _check_deposit() -> void:
	# West edge is x=-46, so 3 m west is x=-49. Two seconds of walking is about 10 m, which ends mid-rectangle.
	var west: float = IRON_CENTRE.x - IRON_HALF
	await _place(west - 3.0, IRON_CENTRE.y, -PI * 0.5, 0.0)
	await _hold_for(["move_forward"], 2.0)
	var p: Vector3 = _player.global_position
	var inside: bool = absf(p.x - IRON_CENTRE.x) < IRON_HALF and absf(p.z - IRON_CENTRE.y) < IRON_HALF
	_check("walks onto the iron deposit", inside, "ended (%.2f, %.2f), rectangle x %.0f..%.0f" % [p.x, p.z, west, west + 2.0 * IRON_HALF])
	_player.set_look(-PI * 0.5, -deg_to_rad(45.0))
	await _frames(3)
	var target: Object = _player.look_target
	var want: Node = _walk.get_node("Basin/Deposits/IronOre")
	_check("look target is the iron deposit", target == want, "target=%s" % str(target))
	var item: Variant = target.get_meta(&"item_id", &"") if target is Node else &""
	_check("deposit reports iron_ore", typeof(item) == TYPE_STRING_NAME and item == &"iron_ore", "item_id=%s" % str(item))


func _check_rim() -> void:
	var bearings: Array = [["north", Vector2(0.0, -1.0)], ["south", Vector2(0.0, 1.0)], ["west", Vector2(-1.0, 0.0)], ["north-east", Vector2(1.0, -1.0).normalized()]]
	for b_v: Variant in bearings:
		var b: Array = b_v as Array
		var dir: Vector2 = b[1] as Vector2
		await _place(dir.x * 100.0, dir.y * 100.0, _yaw_to(dir.x, dir.y), 0.0)
		var worst: float = 0.0
		Input.action_press("move_forward")
		Input.action_press("sprint")
		for i: int in _secs(20.0):
			if i % _secs(0.4) == 0:
				Input.action_press("jump")
			elif i % _secs(0.4) == 3:
				Input.action_release("jump")
			await _frames(1)
			worst = maxf(worst, _flat(_player.global_position).length())
		Input.action_release("move_forward")
		Input.action_release("sprint")
		Input.action_release("jump")
		_check("rim holds %s" % String(b[0]), worst <= 121.0, "furthest %.2f m from the origin" % worst)


func _check_gap() -> void:
	await _place(85.0, 0.0, -PI * 0.5, 0.0)
	await _hold_for(["move_forward", "sprint"], 30.0)
	var p: Vector3 = _player.global_position
	var wall: String = "none"
	if _player.get_slide_collision_count() > 0:
		var c: KinematicCollision3D = _player.get_slide_collision(0)
		wall = "%s normal %s" % [str(c.get_collider()), str(c.get_normal())]
	_check("gap is open to the east", p.x > 140.0, "ended (%.1f, %.2f, %.1f), ground %.2f, blocked by %s" % [p.x, p.y, p.z, _ground(p.x, p.z), wall])


func _check_lander() -> void:
	await _place(SPAWN_XZ.x, SPAWN_XZ.y, 0.0, 0.0)
	await _hold_for(["move_forward"], 5.0)
	var p: Vector3 = _player.global_position
	_check("lander stops the player", p.z > LANDER_HALF and p.z < LANDER_HALF + 1.0, "ended (%.2f, %.2f), lander face at z=%.1f" % [p.x, p.z, LANDER_HALF])


func _check_clock() -> void:
	var sun: DirectionalLight3D = _walk.get_node("Atmosphere/Sun") as DirectionalLight3D
	_walk.call(&"set_clock", NOON)
	await _frames(5)
	_check("noon sun is lit", sun.visible and sun.light_energy > 0.0, "visible=%s energy=%.3f" % [str(sun.visible), sun.light_energy])
	_walk.call(&"set_clock", MIDNIGHT)
	await _frames(5)
	_check("midnight sun is off", (not sun.visible) or sun.light_energy == 0.0, "visible=%s energy=%.3f" % [str(sun.visible), sun.light_energy])


func _check_blue_sky() -> void:
	var moment: Node = _walk.get_node("BlueSky")
	moment.connect(&"finished", func() -> void: _blue_finished += 1)
	var duration: float = float(moment.get(&"duration"))
	_walk.call(&"play_blue_sky")
	var elapsed: float = 0.0
	var fired_at: float = -1.0
	while elapsed < duration + 2.0:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		if fired_at < 0.0 and _blue_finished > 0:
			fired_at = elapsed
	_check("blue sky finishes once at its duration", _blue_finished == 1 and absf(fired_at - duration) <= 0.2, "fired %d times, first at %.2f s, duration %.1f s" % [_blue_finished, fired_at, duration])
	_check("blue sky ends with stage_sky 1", AtmoGlobals.get_value(&"stage_sky") == 1.0, "stage_sky=%.3f" % AtmoGlobals.get_value(&"stage_sky"))
	_walk.call(&"play_blue_sky")
	await _frames(_secs(1.0))
	_check("second call does nothing", _blue_finished == 1 and not bool(moment.call(&"is_playing")), "finished %d times, playing=%s" % [_blue_finished, str(moment.call(&"is_playing"))])


func _shot(file_name: String, t: float, yaw: float, pitch: float, sky: float, lamp: bool) -> void:
	_walk.call(&"set_clock", t)
	AtmoGlobals.set_value(&"stage_sky", sky)
	AtmoGlobals.set_value(&"planet_pressure", 2.0 if sky >= 0.5 else 0.6)
	await _place(SPAWN_XZ.x, SPAWN_XZ.y, yaw, pitch)
	if lamp != _player.get(&"lamp_on"):
		Input.action_press("lamp")
		await _frames(3)
		Input.action_release("lamp")
	await _frames(30)
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var path: String = ProjectSettings.globalize_path(SHOT_DIR) + file_name
	var err: int = image.save_png(path)
	print("shot %s %dx%d err=%d" % [path, image.get_width(), image.get_height(), err])


func _shots() -> void:
	(_player.get_camera() as Camera3D).make_current()
	var east: float = -PI * 0.5
	var slight: float = deg_to_rad(4.0)
	await _shot("spawn_morning.png", 0.10, east, slight, 0.0, false)
	await _shot("floor_noon_blue.png", NOON, PI, deg_to_rad(8.0), 1.0, false)
	await _shot("midnight_lamp.png", MIDNIGHT, 0.0, -deg_to_rad(5.0), 0.0, true)
	await _shot("dawn_gap.png", 0.01, east, slight, 0.0, false)
	await _shot("noon_east.png", NOON, east, slight, 0.0, false)
	await _shot("sun_west_dusk.png", 0.64, PI * 0.5, slight, 0.0, false)
	AtmoGlobals.set_value(&"stage_sky", 0.0)
	_walk.call(&"set_clock", NOON)


func _perf() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	(_player.get_camera() as Camera3D).make_current()
	_walk.call(&"set_clock", NOON)
	await _place(SPAWN_XZ.x, SPAWN_XZ.y, -PI * 0.5, 0.0)
	for i: int in 120:
		await get_tree().process_frame
	var t0: int = Time.get_ticks_usec()
	for i: int in 240:
		await get_tree().process_frame
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0 / 240.0
	var size: Vector2i = get_viewport().get_visible_rect().size
	print("PERF %dx%d average frame %.2f ms (%.0f fps)" % [size.x, size.y, ms, 1000.0 / ms])
	get_tree().quit()
