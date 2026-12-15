# Contact sheets and frame timings for the atmosphere, from fixed cameras.
#
#   Godot --path advance-party --position -4000,-4000 --resolution 940x528 --fixed-fps 60 \
#       res://scenes/dev/atmosphere/atmo_capture.tscn -- --mode=grid --stage=0 --out=<abs dir>
#
# Modes
#   grid     8 times of day, a sun-facing view then a south view. --stage=0|1
#   zenith   straight up at noon and midnight, stage 0 and 1
#   moment   the Blue sky moment in 8 frames. --start=<day_time>
#   clouds   noon with stage_clouds 0.5, 1 and stage_rain 1, sun view then straight up
#   quality  fog and SSAO quality 0, 1, 2 at noon and dawn
#   perf     GPU time of the noon view at each quality. Run at --resolution 1920x1080.
# Options
#   --out=<dir>  --scene=res://...  --scale=0.5  --cols=4  --frames=1  --label=r01
extends Node

const AtmoGlobals = preload("res://scripts/world/atmo_globals.gd")

const DEV_SCENE: String = "res://scenes/dev/atmosphere/atmo_dev.tscn"
const BLUE_SKY_SCENE: String = "res://scenes/fx/stages/blue_sky.tscn"
const PLANET_JSON: String = "res://data/planet.json"
const MAX_SHEET_PX: int = 1900

# Read from data/planet.json "day", standing in for the sim driver.
var day_seconds: float = 0.0
var ramp_seconds: float = 0.0
var light_fraction: float = 0.0

@export var settle_frames: int = 16
@export var warmup_frames: int = 40
@export var cam_height: float = 1.7

const TIMES: Array[float] = [0.01, 0.10, 0.3333, 0.52, 0.658, 0.72, 0.8333, 0.96]
const TIME_NAMES: Array[String] = ["dawn", "morning", "noon", "afternoon", "dusk", "early night", "midnight", "late night"]

var _opts: Dictionary = {}
var _world: Node3D = null
var _atmo: Node3D = null
var _cam: Camera3D = null
var _label: Label = null
var _tiles: Array[Image] = []
var _tile_names: PackedStringArray = PackedStringArray()
var _base: Vector3 = Vector3.ZERO


func _enter_tree() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_position(Vector2i(-4000, -4000))


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			var eq: int = arg.find("=")
			_opts[arg.substr(2, eq - 2)] = arg.substr(eq + 1)
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var planet: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PLANET_JSON))
	var day: Dictionary = planet["day"]
	day_seconds = float(day["seconds"])
	ramp_seconds = float(day["ramp_seconds"])
	light_fraction = float(day["light_seconds"]) / day_seconds
	var scene_path: String = String(_opts.get("scene", DEV_SCENE))
	var packed: PackedScene = load(scene_path) as PackedScene
	_world = packed.instantiate() as Node3D
	add_child(_world)
	_atmo = _world.get_node("Atmosphere") as Node3D
	_cam = _world.get_node("Camera3D") as Camera3D
	_atmo.set(&"light_fraction", light_fraction)
	# --atmo.<export>=<float> overrides an atmosphere export, for tuning runs
	var env: Environment = (_atmo.get_node("WorldEnvironment") as WorldEnvironment).environment
	for key: String in _opts.keys():
		if key.begins_with("atmo."):
			_atmo.set(StringName(key.substr(5)), float(_opts[key]))
		elif key.begins_with("env."):
			env.set(StringName(key.substr(4)), float(_opts[key]))
		elif key.begins_with("sun."):
			# int and bool properties take the float converted to their own type
			var sun: Node = _atmo.get_node("Sun")
			var prop: StringName = StringName(key.substr(4))
			var current: Variant = sun.get(prop)
			var value: float = float(_opts[key])
			if current is bool:
				sun.set(prop, value != 0.0)
			elif current is int:
				sun.set(prop, int(value))
			else:
				sun.set(prop, value)
	if _opts.has("rs.dir_shadow_size") or _opts.has("rs.shadow_16bit"):
		var size: int = int(_opts.get("rs.dir_shadow_size", "4096"))
		var bits16: bool = String(_opts.get("rs.shadow_16bit", "1")) != "0"
		RenderingServer.directional_shadow_atlas_set_size(size, bits16)
	if _opts.has("fov"):
		_cam.fov = float(_opts["fov"])
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)
	_label = Label.new()
	_label.position = Vector2(10.0, 6.0)
	_label.add_theme_font_size_override(&"font_size", 26)
	_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_label.add_theme_constant_override(&"outline_size", 6)
	layer.add_child(_label)
	_run.call_deferred()


func _run() -> void:
	_set_planet(0.3333, 0.0, 0.0, 0.0, 0.6)
	for i: int in range(warmup_frames):
		await RenderingServer.frame_post_draw
	if _opts.has("at"):
		await _stand_on_ground()
	if _opts.has("quality"):
		var q: int = int(_opts["quality"])
		_atmo.call(&"set_quality", q, q)
	var mode: String = String(_opts.get("mode", "grid"))
	match mode:
		"grid":
			await _grid()
		"zenith":
			await _zenith()
		"moment":
			await _moment()
		"clouds":
			await _clouds()
		"quality":
			await _quality()
		"perf":
			await _perf()
		"shadow":
			await _shadow()
		_:
			push_error("atmo_capture: unknown mode " + mode)
	if mode != "perf":
		_write_sheet()
	get_tree().quit()


func _ground_at(x: float, z: float) -> float:
	var space: PhysicsDirectSpaceState3D = _world.get_world_3d().direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(x, 2000.0, z), Vector3(x, -2000.0, z))
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		push_warning("atmo_capture: no ground under %.1f,%.1f" % [x, z])
		return 0.0
	var p: Vector3 = hit["position"]
	return p.y


## --at=x,z puts the camera on the ground of the loaded scene at that point.
func _stand_on_ground() -> void:
	var parts: PackedStringArray = String(_opts["at"]).split(",")
	var x: float = float(parts[0])
	var z: float = float(parts[1])
	await get_tree().physics_frame
	await get_tree().physics_frame
	var ground: float = _ground_at(x, z)
	_base = Vector3(x, ground, z)
	print("GROUND %.2f at %.1f,%.1f" % [ground, x, z])


func _sun_factor(t: float) -> float:
	var u: float = fposmod(t, 1.0)
	if u >= light_fraction:
		return 0.0
	var ramp: float = ramp_seconds / day_seconds
	return clampf(minf(u, light_fraction - u) / ramp, 0.0, 1.0)


func _set_planet(t: float, sky: float, clouds: float, rain: float, pressure: float) -> void:
	AtmoGlobals.set_value(&"day_time", fposmod(t, 1.0))
	AtmoGlobals.set_value(&"sun_factor", _sun_factor(t))
	AtmoGlobals.set_value(&"stage_sky", sky)
	AtmoGlobals.set_value(&"stage_clouds", clouds)
	AtmoGlobals.set_value(&"stage_rain", rain)
	AtmoGlobals.set_value(&"planet_pressure", pressure)
	AtmoGlobals.set_value(&"planet_humidity", 100.0 * rain)


func _pressure_for(sky: float) -> float:
	return float(_opts.get("pressure", "2.0" if sky >= 0.5 else "0.6"))


func _aim(view: String, t: float) -> void:
	var pos: Vector3 = _base + Vector3(0.0, cam_height, 0.0)
	var forward: Vector3 = Vector3.BACK
	var up: Vector3 = Vector3.UP
	match view:
		"sun":
			var sd: Vector3 = _atmo.call(&"sun_direction", t)
			var md: Vector3 = _atmo.call(&"moon_a_direction", t)
			var target: Vector3 = Vector3.BACK
			if sd.y > -0.05:
				target = sd
			elif md.y > 0.05:
				target = md
			var flat: Vector3 = Vector3(target.x, 0.0, target.z).normalized()
			forward = (flat * cos(deg_to_rad(10.0)) + Vector3.UP * sin(deg_to_rad(10.0))).normalized()
			_cam.fov = 62.0
		"south":
			forward = (Vector3.BACK * cos(deg_to_rad(16.0)) + Vector3.UP * sin(deg_to_rad(16.0))).normalized()
			_cam.fov = 70.0
		"up":
			forward = Vector3.UP
			up = Vector3.FORWARD
			_cam.fov = 100.0
		"sweep":
			forward = (Vector3.BACK * cos(deg_to_rad(28.0)) + Vector3.UP * sin(deg_to_rad(28.0))).normalized()
			_cam.fov = 88.0
		"sweep_east":
			forward = (Vector3.RIGHT * cos(deg_to_rad(28.0)) + Vector3.UP * sin(deg_to_rad(28.0))).normalized()
			_cam.fov = 88.0
		"east", "northwest":
			var flat_dir: Vector3 = Vector3.RIGHT if view == "east" else Vector3(-1.0, 0.0, -1.0).normalized()
			var pitch: float = deg_to_rad(float(_opts.get("pitch", "-3")))
			forward = (flat_dir * cos(pitch) + Vector3.UP * sin(pitch)).normalized()
		"machines":
			forward = (Vector3(1.0, 0.0, -0.35).normalized() * cos(deg_to_rad(-14.0)) + Vector3.UP * sin(deg_to_rad(-14.0))).normalized()
		"props":
			pos = _base + Vector3(-3.0, 2.4, 1.0)
			forward = (Vector3(5.0, -1.4, 10.0)).normalized()
			_cam.fov = 62.0
	_cam.look_at_from_position(pos, pos + forward, up)


func _grab(text: String) -> void:
	_label.text = text
	for i: int in range(settle_frames):
		await RenderingServer.frame_post_draw
	_tiles.append(get_viewport().get_texture().get_image())
	_tile_names.append(text)
	if _opts.get("debug", "0") == "1":
		var env: Environment = (_atmo.get_node("WorldEnvironment") as WorldEnvironment).environment
		print("%s | amb %.3f sky_share %.2f exp %.3f fog %.4f vol %.4f" % [text, env.ambient_light_energy, env.ambient_light_sky_contribution, env.tonemap_exposure, env.fog_density, env.volumetric_fog_density])


func _grid() -> void:
	var sky: float = float(_opts.get("stage", "0"))
	var pressure: float = _pressure_for(sky)
	for view: String in ["sun", "south"]:
		for i: int in range(TIMES.size()):
			var t: float = TIMES[i]
			_set_planet(t, sky, 0.0, 0.0, pressure)
			_aim(view, t)
			await _grab("%s %s  t=%.3f  sky=%d" % [view, TIME_NAMES[i], t, int(sky)])


func _zenith() -> void:
	for t: float in [0.3333, 0.8333]:
		for sky: float in [0.0, 1.0]:
			_set_planet(t, sky, 0.0, 0.0, _pressure_for(sky))
			_aim("up", t)
			await _grab("up %s sky=%d" % ["noon" if t < 0.5 else "midnight", int(sky)])


func _clouds() -> void:
	var cases: Array[Vector3] = [Vector3(0.5, 0.0, 0.3333), Vector3(1.0, 0.0, 0.3333), Vector3(1.0, 1.0, 0.3333), Vector3(1.0, 0.0, 0.64)]
	for view: String in ["sun", "up"]:
		for c: Vector3 in cases:
			_set_planet(c.z, 1.0, c.x, c.y, 2.4)
			_aim(view, c.z)
			await _grab("%s clouds=%.1f rain=%.0f t=%.3f" % [view, c.x, c.y, c.z])


func _quality() -> void:
	var sky: float = float(_opts.get("stage", "0"))
	for t: float in [0.3333, 0.06]:
		for q: int in range(3):
			_set_planet(t, sky, 0.0, 0.0, _pressure_for(sky))
			_atmo.call(&"set_quality", q, q)
			_aim("props" if t > 0.2 else "sun", t)
			await _grab("fog/ssao q%d  t=%.3f  sky=%d" % [q, t, int(sky)])
	_atmo.call(&"apply_quality")


## Low-sun shadows on the floor from eye height. --times=a,b,... --views=east,northwest
## --machines=1 adds a noon tile with a smelter and a power pole standing on the floor.
func _shadow() -> void:
	var sky: float = float(_opts.get("stage", "0"))
	var times: PackedStringArray = String(_opts.get("times", "0.01,0.03,0.06,0.10,0.3333,0.62")).split(",")
	var views: PackedStringArray = String(_opts.get("views", "east,northwest")).split(",")
	var tag: String = String(_opts.get("label", ""))
	for view: String in views:
		for ts: String in times:
			var t: float = float(ts)
			_set_planet(t, sky, 0.0, 0.0, _pressure_for(sky))
			_aim(view, t)
			await _grab("%s %s t=%.3f sky=%d" % [tag, view, t, int(sky)])
	if _opts.get("machines", "0") == "1":
		await get_tree().physics_frame
		var spots: Array[Vector3] = [Vector3(6.0, 0.0, -1.5), Vector3(5.0, 0.0, 1.8)]
		var paths: Array[String] = ["res://scenes/machines/smelter.tscn", "res://scenes/machines/power_pole.tscn"]
		for i: int in range(paths.size()):
			var m: Node3D = (load(paths[i]) as PackedScene).instantiate() as Node3D
			var x: float = _base.x + spots[i].x
			var z: float = _base.z + spots[i].z
			_world.add_child(m)
			m.global_position = Vector3(x, _ground_at(x, z), z)
		_set_planet(0.3333, sky, 0.0, 0.0, _pressure_for(sky))
		_aim("machines", 0.3333)
		await _grab("%s machines t=0.333 sky=%d" % [tag, int(sky)])


func _moment() -> void:
	var start: float = float(_opts.get("start", "0.3333"))
	var view: String = String(_opts.get("view", "sweep"))
	var t: float = start
	_set_planet(t, 0.0, 0.0, 0.0, 2.0)
	_aim(view, t)
	for i: int in range(settle_frames):
		await RenderingServer.frame_post_draw
	var moment: Node = (load(BLUE_SKY_SCENE) as PackedScene).instantiate()
	add_child(moment)
	var duration: float = float(moment.get(&"duration"))
	var shots: int = int(_opts.get("shots", "8"))
	var marks: Array[float] = []
	for i: int in range(shots):
		marks.append(duration * float(i) / float(shots - 1))
	moment.call(&"play")
	var elapsed: float = 0.0
	var next: int = 0
	var frame_dt: float = 1.0 / 60.0
	while next < marks.size():
		elapsed += frame_dt
		t += frame_dt / day_seconds
		AtmoGlobals.set_value(&"day_time", fposmod(t, 1.0))
		AtmoGlobals.set_value(&"sun_factor", _sun_factor(t))
		_label.text = "blue sky %.1fs  t=%.3f  sky=%.2f  lift=%.2f" % [elapsed, t, AtmoGlobals.get_value(&"stage_sky"), float(_atmo.get(&"exposure_lift"))]
		await RenderingServer.frame_post_draw
		if elapsed + 0.5 * frame_dt >= marks[next]:
			_tiles.append(get_viewport().get_texture().get_image())
			_tile_names.append(_label.text)
			next += 1
	moment.queue_free()


func _perf() -> void:
	_label.visible = false
	var vp: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var cases: Array[String] = ["noon sky0", "noon sky0.5", "noon sky1", "noon sky1 clouds1", "noon sky1 rain1", "midnight sky0"]
	for q: int in range(3):
		_atmo.call(&"set_quality", q, q)
		for c: String in cases:
			var sky: float = 1.0 if c.contains("sky1") else (0.5 if c.contains("sky0.5") else 0.0)
			var clouds: float = 1.0 if c.contains("clouds") or c.contains("rain") else 0.0
			var rain: float = 1.0 if c.contains("rain") else 0.0
			var t: float = 0.8333 if c.contains("midnight") else 0.3333
			_set_planet(t, sky, clouds, rain, _pressure_for(sky))
			_aim("south", t)
			for i: int in range(60):
				await RenderingServer.frame_post_draw
			var gpu: float = 0.0
			var cpu: float = 0.0
			var n: int = 120
			for i: int in range(n):
				await RenderingServer.frame_post_draw
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
				cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
			var size: Vector2i = get_viewport().get_visible_rect().size
			print("PERF q%d %s %dx%d gpu_ms=%.3f cpu_ms=%.3f" % [q, c, size.x, size.y, gpu / float(n), cpu / float(n)])


func _write_sheet() -> void:
	if _tiles.is_empty():
		push_error("atmo_capture: no tiles")
		return
	var out_dir: String = String(_opts.get("out", ProjectSettings.globalize_path("res://scenes/dev/atmosphere/sheets/tmp")))
	DirAccess.make_dir_recursive_absolute(out_dir)
	var scale: float = float(_opts.get("scale", "0.5"))
	var cols: int = maxi(int(_opts.get("cols", "4")), 1)
	var tw: int = int(round(float(_tiles[0].get_width()) * scale))
	var th: int = int(round(float(_tiles[0].get_height()) * scale))
	var rows: int = int(ceil(float(_tiles.size()) / float(cols)))
	var sheet: Image = Image.create_empty(cols * tw, rows * th, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.05, 0.05, 0.05))
	for i: int in range(_tiles.size()):
		var img: Image = _tiles[i]
		img.convert(Image.FORMAT_RGBA8)
		if _opts.get("frames", "0") == "1":
			img.save_png(out_dir.path_join("f_%02d.png" % i))
		var small: Image = img.duplicate() as Image
		small.resize(tw, th, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(small, Rect2i(0, 0, tw, th), Vector2i((i % cols) * tw, (i / cols) * th))
	var path: String = out_dir.path_join("sheet.png")
	sheet.save_png(path)
	if sheet.get_width() > MAX_SHEET_PX or sheet.get_height() > MAX_SHEET_PX:
		push_warning("atmo_capture: sheet is %dx%d, over %d px" % [sheet.get_width(), sheet.get_height(), MAX_SHEET_PX])
	print("SHEET ", path)
