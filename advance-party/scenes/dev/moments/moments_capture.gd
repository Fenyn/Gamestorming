# Contact sheets and GPU timings for the Clouds, Thaw and First rain moments, over the real basin
# from eye height, with fixed particle seeds.
#
#   Godot --path advance-party --position -4000,-4000 --resolution 940x528 --fixed-fps 60 \
#       res://scenes/dev/moments/moments_capture.tscn -- --moment=clouds --out=<abs dir> --label=r01
#
# Options
#   --moment=clouds|thaw|rain   --views=spawn,far (default: every view of the moment)
#   --seed=7  --scale=0.4  --cols=5  --frames=1 (also save each tile)
#   --perf=1  GPU ms at the first view: the moment held at its peak, then the same frame with the
#             moment's effects hidden. Run at --resolution 1920x1080.
#   --perf_walk=6  with --perf: the camera walks north at this many m/s while measuring
#   --clearing=1  rain only: 6 tiles across the storm's fade, one sheet per view,
#             <out>/clearing_<view>.png
#   --splash_debug=1  rain only: splashes drawn magenta
# Each view plays the moment once: 8 tiles from its start to its end, then 2 tiles of the steady
# state after it. One sheet per view, <out>/<moment>_<view>.png.
extends Node

const AtmoGlobals = preload("res://scripts/world/atmo_globals.gd")

const BASIN_DEV: String = "res://scenes/dev/moments/moments_basin.tscn"
const PLANET_JSON: String = "res://data/planet.json"
const VIEW_SCRIPT: String = "res://scripts/world/planet_view.gd"
const SCENES: Dictionary = {
	"clouds": "res://scenes/fx/stages/clouds.tscn",
	"thaw": "res://scenes/fx/stages/thaw.tscn",
	"rain": "res://scenes/fx/stages/first_rain.tscn",
}
const NOON: float = 1.0 / 3.0
const MIDNIGHT: float = 5.0 / 6.0
const EYE: float = 1.7
const MAX_SHEET_PX: int = 1900
const FRAME: float = 1.0 / 60.0

# view: camera x, z; look target x, height above the camera's ground, z; fov; night
const VIEWS: Dictionary = {
	"clouds": {
		"spawn": [0.5, 8.0, 10.0, 9.0, 30.0, 70.0, false],
		"far": [70.0, -20.0, -20.0, 7.0, -6.0, 70.0, false],
	},
	"thaw": {
		"travel": [0.5, 8.0, 0.5, -2.2, 40.0, 70.0, false],
		"feet": [0.5, 8.0, 0.5, -3.0, 8.6, 80.0, false],
	},
	"rain": {
		"east": [0.5, 8.0, 60.5, 2.5, 8.0, 70.0, false],
		"pond": [0.5, 8.0, -5.0, -2.5, 62.0, 70.0, false],
		"shore": [-3.0, 38.0, -5.0, -2.0, 62.0, 70.0, false],
		"night": [0.5, 8.0, 60.5, 0.5, 8.0, 70.0, true],
	},
}
# Seconds into the moment held for --perf.
const PEAK: Dictionary = {"clouds": 5.0, "thaw": 9.0, "rain": 14.0}
# Seconds after the end for the two steady-state tiles.
const STEADY: Array[float] = [2.5, 7.0]
const CLEARING_TILES: int = 6
# Seconds run between views so the last view's particles are gone.
const CLEAR_SECONDS: float = 6.0

var _opts: Dictionary = {}
var _world: Node3D = null
var _atmo: Node3D = null
var _cam: Camera3D = null
var _lamp: SpotLight3D = null
var _label: Label = null
var _moment: Node = null
var _moment_id: String = ""
var _light_fraction: float = 2.0 / 3.0
var _ramp: float = 30.0 / 720.0
var _day_seconds: float = 720.0
var _tiles: Array[Image] = []


func _enter_tree() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_position(Vector2i(-4000, -4000))


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			var eq: int = arg.find("=")
			_opts[arg.substr(2, eq - 2)] = arg.substr(eq + 1)
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var game: Node = get_node_or_null(^"/root/Game")
	if game != null:
		game.set(&"paused", true)
	var planet: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PLANET_JSON))
	var day: Dictionary = planet["day"]
	_light_fraction = float(day["light_seconds"]) / float(day["seconds"])
	_day_seconds = float(day["seconds"])
	_ramp = float(day["ramp_seconds"]) / float(day["seconds"])
	_world = (load(BASIN_DEV) as PackedScene).instantiate() as Node3D
	add_child(_world)
	_atmo = _world.get_node("Atmosphere") as Node3D
	_atmo.set(&"light_fraction", _light_fraction)
	_cam = _world.get_node("Camera3D") as Camera3D
	_lamp = _cam.get_node("Lamp") as SpotLight3D
	_moment_id = String(_opts.get("moment", "clouds"))
	_moment = (load(String(SCENES[_moment_id])) as PackedScene).instantiate()
	_world.get_node("Moments").add_child(_moment)
	if _opts.get("splash_debug", "0") == "1":
		var splashes: GPUParticles3D = _moment.find_child("Splashes", true, false) as GPUParticles3D
		var look: ShaderMaterial = (splashes.draw_pass_1 as PrimitiveMesh).material as ShaderMaterial
		look.set_shader_parameter(&"albedo", Color(1.0, 0.0, 1.0))
		look.set_shader_parameter(&"glow", 1.0)
		look.set_shader_parameter(&"opacity", 1.0)
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)
	_label = Label.new()
	_label.position = Vector2(10.0, 6.0)
	_label.add_theme_font_size_override(&"font_size", 24)
	_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_label.add_theme_constant_override(&"outline_size", 6)
	layer.add_child(_label)
	_run.call_deferred()


func _run() -> void:
	_set_state(NOON)
	for i: int in range(40):
		await RenderingServer.frame_post_draw
	await get_tree().physics_frame
	await get_tree().physics_frame
	var views: Dictionary = VIEWS[_moment_id]
	var names: PackedStringArray = PackedStringArray(views.keys())
	if _opts.has("views"):
		names = String(_opts["views"]).split(",")
	if _opts.get("perf", "0") == "1":
		await _perf(String(names[0]), views[names[0]])
		get_tree().quit()
		return
	if _opts.get("clearing", "0") == "1":
		for view_name: String in names:
			await _capture_clearing(view_name, views[view_name])
		get_tree().quit()
		return
	var first: bool = true
	for view_name: String in names:
		await _capture_view(view_name, views[view_name], first)
		first = false
	get_tree().quit()


func _sun(t: float) -> float:
	var u: float = fposmod(t, 1.0)
	if u >= _light_fraction:
		return 0.0
	return clampf(minf(u, _light_fraction - u) / _ramp, 0.0, 1.0)


## The planet as it stands when the moment fires; the moment then animates its own globals.
func _set_state(t: float) -> void:
	AtmoGlobals.set_value(&"day_time", t)
	AtmoGlobals.set_value(&"sun_factor", _sun(t))
	AtmoGlobals.set_value(&"stage_sky", 1.0)
	AtmoGlobals.set_value(&"planet_growth", 0.0)
	match _moment_id:
		"clouds":
			AtmoGlobals.set_value(&"planet_pressure", 2.5)
			AtmoGlobals.set_value(&"planet_heat", 240.0)
			AtmoGlobals.set_value(&"planet_humidity", 0.0)
			AtmoGlobals.set_value(&"planet_frost", 1.0)
			AtmoGlobals.set_value(&"planet_wetness", 0.0)
			AtmoGlobals.set_value(&"stage_thaw", 0.0)
			AtmoGlobals.set_value(&"stage_rain", 0.0)
			AtmoGlobals.set_value(&"pond_level", 0.0)
		"thaw":
			AtmoGlobals.set_value(&"planet_pressure", 7.0)
			AtmoGlobals.set_value(&"planet_heat", 273.0)
			AtmoGlobals.set_value(&"planet_humidity", 40.0)
			_follow_frost()
			AtmoGlobals.set_value(&"planet_wetness", float(_opts.get("wetness", "0")))
			AtmoGlobals.set_value(&"stage_clouds", 1.0)
			AtmoGlobals.set_value(&"stage_rain", 0.0)
			AtmoGlobals.set_value(&"pond_level", 0.0)
		"rain":
			AtmoGlobals.set_value(&"planet_pressure", 10.0)
			AtmoGlobals.set_value(&"planet_heat", 274.0)
			AtmoGlobals.set_value(&"planet_humidity", 100.0)
			AtmoGlobals.set_value(&"planet_frost", 0.0)
			AtmoGlobals.set_value(&"planet_wetness", 1.0)
			AtmoGlobals.set_value(&"stage_clouds", 1.0)
			AtmoGlobals.set_value(&"stage_thaw", 1.0)


## Frost as planet_view sets it through the Thaw moment: its frost_at_thaw floor (or --frost),
## cleared as stage_thaw goes from frost_clear_from to 1. No smoothing.
func _follow_frost() -> void:
	var view: Script = load(VIEW_SCRIPT) as Script
	var floor_at: float = float(_opts.get("frost", str(view.get_property_default_value(&"frost_at_thaw"))))
	var clear_from: float = float(view.get_property_default_value(&"frost_clear_from"))
	var thaw: float = AtmoGlobals.get_value(&"stage_thaw")
	AtmoGlobals.set_value(&"planet_frost", floor_at * (1.0 - smoothstep(clear_from, 1.0, thaw)))


func _ground_at(x: float, z: float) -> float:
	var space: PhysicsDirectSpaceState3D = _world.get_world_3d().direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(x, 500.0, z), Vector3(x, -500.0, z))
	q.collision_mask = 1
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return 0.0
	var p: Vector3 = hit["position"]
	return p.y


func _aim(v: Array) -> void:
	var x: float = v[0]
	var z: float = v[1]
	var g: float = _ground_at(x, z)
	var pos: Vector3 = Vector3(x, g + EYE, z)
	var target: Vector3 = Vector3(float(v[2]), g + float(v[3]), float(v[4]))
	_cam.fov = float(v[5])
	_cam.look_at_from_position(pos, target, Vector3.UP)
	print("VIEW camera %s looking at %s" % [str(pos), str(target)])


func _readout() -> String:
	match _moment_id:
		"clouds":
			return "clouds %.2f vent %.2f" % [AtmoGlobals.get_value(&"stage_clouds"), float(_moment.call(&"vent_force"))]
		"thaw":
			return "thaw %.3f" % AtmoGlobals.get_value(&"stage_thaw")
		"rain":
			return "rain %.2f drops %.2f pond %.2f" % [AtmoGlobals.get_value(&"stage_rain"), float(_moment.get(&"rain_intensity")), AtmoGlobals.get_value(&"pond_level")]
	return ""


func _capture_view(view_name: String, v: Array, first: bool) -> void:
	var night: bool = v[6]
	_set_state(MIDNIGHT if night else NOON)
	_lamp.visible = night
	_aim(v)
	_moment.call(&"reset")
	if _moment_id == "thaw":
		_follow_frost()
	_moment.call(&"fix_seed", int(_opts.get("seed", "7")))
	var clear: int = 30 if first else int(CLEAR_SECONDS * 60.0)
	for i: int in range(clear):
		await RenderingServer.frame_post_draw
	_tiles.clear()
	var duration: float = float(_moment.get(&"duration"))
	var marks: Array[float] = []
	for i: int in range(8):
		marks.append(duration * float(i) / 7.0)
	for s: float in STEADY:
		marks.append(duration + s)
	var tag: String = String(_opts.get("label", ""))
	_label.text = "%s %s %s 0.0s" % [tag, _moment_id, view_name]
	if _opts.get("debug", "0") == "1":
		for node: Node in _moment.find_children("*", "Node3D", true, false):
			if node.get_parent() is Node3D:
				continue
			print("FX %s at %s" % [node.name, str((node as Node3D).global_position)])
	_moment.call(&"play")
	var elapsed: float = 0.0
	var next: int = 0
	while next < marks.size():
		await RenderingServer.frame_post_draw
		elapsed += FRAME
		if _moment_id == "thaw":
			_follow_frost()
		_label.text = "%s %s %s %.1fs  %s" % [tag, _moment_id, view_name, elapsed, _readout()]
		if elapsed + 0.5 * FRAME >= marks[next]:
			_tiles.append(get_viewport().get_texture().get_image())
			next += 1
	_write_sheet("%s_%s.png" % [_moment_id, view_name])


## First rain only: the storm at full, then CLEARING_TILES frames across its fade, from the clock
## the weather reads. The storm starts on tick 0 with the sun at noon.
func _capture_clearing(view_name: String, v: Array) -> void:
	var night: bool = v[6]
	_set_state(MIDNIGHT if night else NOON)
	_lamp.visible = night
	_aim(v)
	var tps: float = float(GameData.TICKS_PER_SECOND)
	var hold_end: int = int(round((float(_moment.get(&"duration")) + float(_moment.get(&"storm_hold"))) * tps))
	var fade: float = float(_moment.get(&"storm_fade"))
	var noon_tick: int = int(round(NOON * _day_seconds * tps))
	_moment.call(&"reset")
	_moment.call(&"fix_seed", int(_opts.get("seed", "7")))
	_moment.call(&"set_clock", 0, hold_end, noon_tick + hold_end)
	_moment.call(&"set_reached")
	for i: int in range(240):
		await RenderingServer.frame_post_draw
	_tiles.clear()
	var tag: String = String(_opts.get("label", ""))
	var elapsed: float = 0.0
	var next: int = 0
	while next < CLEARING_TILES:
		var tick: int = hold_end + int(round(elapsed * tps))
		_moment.call(&"set_clock", 0, tick, noon_tick + tick)
		_label.text = "%s clearing %s %.1fs  rain %.2f" % [tag, view_name, elapsed, AtmoGlobals.get_value(&"stage_rain")]
		await RenderingServer.frame_post_draw
		if elapsed + 0.5 * FRAME >= fade * float(next) / float(CLEARING_TILES - 1):
			_tiles.append(get_viewport().get_texture().get_image())
			next += 1
		elapsed += FRAME
	_write_sheet("clearing_%s.png" % view_name)


func _perf(view_name: String, v: Array) -> void:
	_label.visible = false
	var night: bool = v[6]
	_set_state(MIDNIGHT if night else NOON)
	_lamp.visible = night
	_aim(v)
	var vp: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	_moment.call(&"reset")
	_moment.call(&"play")
	var peak: float = float(PEAK[_moment_id])
	var elapsed: float = 0.0
	while elapsed < peak:
		await RenderingServer.frame_post_draw
		elapsed += FRAME
	_moment.set_process(false)
	# Frame time counts particle processing and height field renders, which the viewport's GPU
	# time leaves out, so frames run unsynced while measuring.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for i: int in range(90):
		await RenderingServer.frame_post_draw
	var emitting: Dictionary = {}
	for node: Node in _moment.find_children("*", "GPUParticles3D", true, false):
		emitting[node] = (node as GPUParticles3D).emitting
	# Other programs share the GPU, so on and off alternate and each keeps its lowest average.
	# Off stops emitting as well as drawing, and waits for the last particles to die.
	var at_peak: Vector3 = Vector3(INF, INF, INF)
	var base: Vector3 = Vector3(INF, INF, INF)
	for round_i: int in range(3):
		_show_effects(true, emitting)
		for i: int in range(240):
			await RenderingServer.frame_post_draw
		var shown: Vector3 = await _measure(vp)
		at_peak = Vector3(minf(at_peak.x, shown.x), minf(at_peak.y, shown.y), minf(at_peak.z, shown.z))
		_show_effects(false, emitting)
		for i: int in range(240):
			await RenderingServer.frame_post_draw
		var hidden: Vector3 = await _measure(vp)
		base = Vector3(minf(base.x, hidden.x), minf(base.y, hidden.y), minf(base.z, hidden.z))
		print("PERF round %d on gpu %.3f frame %.3f  off gpu %.3f frame %.3f" % [round_i, shown.x, shown.z, hidden.x, hidden.z])
	var size: Vector2i = get_viewport().get_visible_rect().size
	print("PERF %s %s %dx%d  on gpu_ms=%.3f frame_ms=%.3f  off gpu_ms=%.3f frame_ms=%.3f  added gpu_ms=%.3f frame_ms=%.3f" % [_moment_id, view_name, size.x, size.y, at_peak.x, at_peak.z, base.x, base.z, at_peak.x - base.x, at_peak.z - base.z])


func _show_effects(on: bool, emitting: Dictionary) -> void:
	for node: Node in _moment.find_children("*", "", true, false):
		if node is GPUParticles3D:
			var p: GPUParticles3D = node as GPUParticles3D
			p.visible = on
			p.emitting = on and bool(emitting.get(node, false))
		elif node is GPUParticlesCollision3D:
			(node as GPUParticlesCollision3D).visible = on
			if on and node is GPUParticlesCollisionHeightField3D:
				RenderingServer.particles_collision_height_field_update((node as VisualInstance3D).get_base())


## Average viewport GPU ms, viewport CPU ms and whole frame ms.
func _measure(vp: RID) -> Vector3:
	var gpu: float = 0.0
	var cpu: float = 0.0
	var n: int = 180
	var walk: float = float(_opts.get("perf_walk", "0"))
	var start: Vector3 = _cam.global_position
	var t0: int = Time.get_ticks_usec()
	for i: int in range(n):
		_cam.global_position = start + Vector3(0.0, 0.0, walk * float(i) / 60.0)
		await RenderingServer.frame_post_draw
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
	var frame: float = float(Time.get_ticks_usec() - t0) / 1000.0 / float(n)
	_cam.global_position = start
	return Vector3(gpu / float(n), cpu / float(n), frame)


func _write_sheet(file_name: String) -> void:
	if _tiles.is_empty():
		push_error("moments_capture: no tiles")
		return
	var out_dir: String = String(_opts.get("out", ProjectSettings.globalize_path("res://scenes/dev/moments/sheets/tmp")))
	DirAccess.make_dir_recursive_absolute(out_dir)
	var scale: float = float(_opts.get("scale", "0.4"))
	var cols: int = maxi(int(_opts.get("cols", "5")), 1)
	var tw: int = int(round(float(_tiles[0].get_width()) * scale))
	var th: int = int(round(float(_tiles[0].get_height()) * scale))
	var rows: int = int(ceil(float(_tiles.size()) / float(cols)))
	var sheet: Image = Image.create_empty(cols * tw, rows * th, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.05, 0.05, 0.05))
	for i: int in range(_tiles.size()):
		var img: Image = _tiles[i]
		img.convert(Image.FORMAT_RGBA8)
		if _opts.get("frames", "0") == "1":
			img.save_png(out_dir.path_join("%s_%02d.png" % [file_name.get_basename(), i]))
		var small: Image = img.duplicate() as Image
		small.resize(tw, th, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(small, Rect2i(0, 0, tw, th), Vector2i((i % cols) * tw, (i / cols) * th))
	var path: String = out_dir.path_join(file_name)
	sheet.save_png(path)
	if sheet.get_width() > MAX_SHEET_PX or sheet.get_height() > MAX_SHEET_PX:
		push_warning("moments_capture: sheet is %dx%d, over %d px" % [sheet.get_width(), sheet.get_height(), MAX_SHEET_PX])
	print("SHEET ", path)
