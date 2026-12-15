extends SceneTree
## The basin ground under the real sky (scenes/world/atmosphere.tscn), in an off-screen window
## that never takes focus. Every global goes through AtmoGlobals.
##
## Godot --path advance-party --position -4000,-4000 --resolution 1240x698 -s res://scenes/dev/world/capture_atmo.gd -- --mode=pond --out=<abs dir> --label=r09
## Modes:
##   glare   sun-facing views from the lander, five times of day, stage_sky 0 and 1, wet dawn, night
##   pond    pond_level 0, 0.5, 1 at noon sky 0, noon sky 1, dusk and night
##   rain    stage_rain 0, 0.5, 1 over the floor and over the full pond
##   thaw    stage_thaw on the floor (0.04, 0.3, 0.6, 1), on the ice shelf looking out (0.3, 0.6, 1)
##           and looking back (0.6, 0.65)
##   dryice  sublimate 0, 0.25, 0.5, 0.75, 0.9, 1 on the patch at (10, 30)
##   perf    GPU time at the spawn at noon, frozen and dry, then rain 1 with the pond full, with
##           and without volumetric fog, then with the terrain drawn plain and with the scatter
##           hidden, vsync off. Run at --resolution 1920x1080.
##   edge    the frost edge at stage_thaw 0.02 to 0.14, planet_frost 0.45 beside 0; along.png, feet.png
##   drying  stage_rain 1 down to 0 on the floor with thaw 1; drying.png
##   rings   eight frames of the pond at rain 1, 0.1 s apart, with flicker counts; rings.png
##   veneer  rime_strength r09 / r10 / --veneer=<v> at frost 1, and at the melt line; veneer.png
##   dressing  a drill and two belt runs on the iron ore with the deposit dressing left as built
##           (before) and giving way (after), at eye height and from above; dressing.png
##   shore   the pond at levels 0.4, 0.8 and 1 from its south shore, from 2 m outside the full
##           waterline, from the crater rim and standing at its middle; shore.png
##   puddles the r09 clearing view and one puddle up close at noon, low sun and in the storm;
##           puddles.png
##   streak  the ui shot lander_prompt_0 and its dark band and dark blocks up close; streak.png
##   cut     --ref=<abs path to an older terrain shader>: with shader time stopped, each of three
##           cameras at frozen dawn, Thaw and First rain drawn with the older shader and the
##           current one, and the difference; cut.png, cut_diff.png
##   perf_ab --ref=<abs path> [--rounds=5]: GPU time of the perf views, the older shader and the
##           current one taking turns in one session, vsync off
##   items   --ref=<abs path>: rill traces after the Thaw and light rain, older shader left and
##           current right; items.png

const AtmoGlobals = preload("res://scripts/world/atmo_globals.gd")
const VIEWS_SCRIPT := "res://scripts/views/views.gd"

const SCENE := "res://scenes/dev/world/world_atmo.tscn"
const PLANET_JSON := "res://data/planet.json"
const GLARE_TIMES: Array[float] = [0.01, 0.03, 0.10, 0.3333, 0.658]
const NOON := 0.3333
const DUSK := 0.658
const NIGHT := 0.8333
const EYE := 1.7
const SETTLE_FRAMES := 40
const MAX_SHEET := 1900
const FROZEN := {
	"planet_frost": 1.0, "planet_wetness": 0.0, "planet_growth": 0.0, "planet_humidity": 0.0,
	"stage_clouds": 0.0, "stage_thaw": 0.0, "stage_rain": 0.0, "pond_level": 0.0,
}
const THAWED := {
	"planet_frost": 0.0, "planet_wetness": 0.2, "planet_growth": 0.0, "planet_humidity": 20.0,
	"stage_clouds": 1.0, "stage_thaw": 1.0, "stage_rain": 0.0, "pond_level": 0.0,
}
const RAINED := {
	"planet_frost": 0.0, "planet_wetness": 1.0, "planet_growth": 0.0, "planet_humidity": 100.0,
	"stage_clouds": 1.0, "stage_thaw": 1.0, "stage_rain": 0.0, "pond_level": 1.0,
}
const POND_AT := Vector3(-5.0, 0.0, 62.0)
const POND_CAM := Vector2(-5.0, 86.0)
# The spawn before round 13, kept so the views and the frame-time baseline stay comparable.
const SPAWN := Vector2(0.5, 8.0)
const SHELF_CAM := Vector3(455.0, 10.0, -175.0)
const SHELF_LOOK := Vector3(405.0, 9.0, -150.0)
const SHELF_IN := Vector3(385.0, 0.0, -147.0)
const SHELF_OUT_LOOK := Vector3(457.0, 0.0, -174.0)
const DRY_ICE_AT := Vector3(10.0, 0.0, 30.0)
# planet_frost while the Thaw moment plays, as the planet view sets it
const EDGE_FROST := 0.45
const EDGE_STATE := {
	"planet_frost": EDGE_FROST, "planet_wetness": 0.05, "planet_growth": 0.0, "planet_humidity": 5.0,
	"stage_clouds": 1.0, "stage_thaw": 0.0, "stage_rain": 0.0, "pond_level": 0.0,
}
const VENEER_R10 := 0.75
const POND_WATER_Y := -0.15
const RING_NEAR_M := 20.0
const FLICKER_STEP := 0.04
const FLICKER_BRIGHT := 0.1
# A drill over the north edge of the iron ore by its middle cluster, a belt run west to east
# across the ore through the west and east middle clusters, and a second run along the north edge
# past the drill's chute through the north middle cluster.
const DRESS_DRILL := Vector2i(-41, -27)
const DRESS_BELT_Z := -21
const DRESS_BELT_X := Vector2i(-50, -31)
const DRESS_NORTH_Z := -28
const DRESS_NORTH_X := Vector2i(-45, -36)
const DRESS_EYES: Array = [
	["belt through the west cluster", Vector2(-50.5, -25.5), Vector3(-47.0, 0.3, -20.5)],
	["drill on the north edge", Vector2(-36.5, -32.0), Vector3(-40.5, 0.4, -26.5)],
]
const DRESS_TOP := Vector3(-42.5, 10.0, -24.0)
const SHORE_LEVELS: Array[float] = [0.4, 0.8, 1.0]
const SHORE_EYE := Vector2(-5.0, 87.0)
# Two metres outside the full waterline on the south side, looking down into the shallows.
const EDGE_EYE := Vector2(-3.0, 82.0)
const EDGE_LOOK := Vector3(-6.0, -0.3, 72.0)
const RIM_EYE := Vector2(-9.0, 121.0)
# Standing at the middle of the pan, looking south over the water to the shore.
const MID_LOOK := Vector3(-5.0, -0.3, 70.0)
# The r09 clearing view (moments_capture "shore"): eye, look target x, height above the eye's
# ground, z, and fov; the puddle under the screen point PUDDLE_PX.
const CLEAR_EYE := Vector2(-3.0, 38.0)
const CLEAR_LOOK := Vector3(-5.0, -2.0, 62.0)
const CLEAR_FOV := 70.0
const PUDDLE_PX := Vector2(0.47, 0.89)
const LOW_SUN := 0.06
# scenes/dev/ui/ui_shots.gd lander_prompt_0: day_seconds 240 plus 500 ticks at 20 a second, of a
# 720 s day; its camera at (0.5, 1.7, 8) looks due east with fov 75.
const STREAK_T := (240.0 * 20.0 + 500.0) / (720.0 * 20.0)
const STREAK_EYE := Vector3(0.5, 1.7, 8.0)
# Points on the dark band in that 1920x1080 shot.
const STREAK_PX: Array[Vector2] = [Vector2(830, 505), Vector2(850, 525), Vector2(880, 535), Vector2(930, 535), Vector2(1000, 535), Vector2(1200, 560), Vector2(1300, 560)]
const STREAK_LIFT := 0.1
const TERRAIN_SHADER := "res://shaders/terrain.gdshader"
# cut: largest channel step, in 1/255, that a pixel may move; frames held with shader time stopped.
const CUT_TOLERANCE := 2
const CUT_HOLD_FRAMES := 12
const CUT_SCALE := 0.375
const CUT_DAWN := 0.03
const CUT_THAW := 0.3
const CUT_RAIN := 0.6
const CUT_POND := 0.6
const CUT_POND_EYE := Vector2(-5.0, 95.0)
const ITEMS_TOP := Vector2(-6.0, 0.0)
const ITEMS_TOP_UP := 9.0
const ITEMS_LIGHT_RAIN := 0.12
const ITEMS_SUN_T := 0.07
const ITEMS_SCALE := 0.45
const FRONT_AHEAD := 12.0
const FRONT_UP := 6.0

var opts: Dictionary = {}
var fbm: Image
var thaw: Dictionary = {}
var world: Node3D
var atmo: Node3D
var cam: Camera3D
var label: Label
var light_fraction: float = 0.6667
var ramp: float = 0.04
var tiles: Array[Image] = []


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			var eq: int = arg.find("=")
			opts[arg.substr(2, eq - 2)] = arg.substr(eq + 1)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_position(Vector2i(-4000, -4000))
	_run()


func _run() -> void:
	await process_frame
	var planet: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PLANET_JSON)) as Dictionary
	var day: Dictionary = planet["day"] as Dictionary
	var day_seconds: float = float(day["seconds"])
	light_fraction = float(day["light_seconds"]) / day_seconds
	ramp = float(day["ramp_seconds"]) / day_seconds
	world = (load(SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(world)
	atmo = world.get_node("Atmosphere") as Node3D
	atmo.set(&"light_fraction", light_fraction)
	cam = world.get_node("Camera3D") as Camera3D
	var layer := CanvasLayer.new()
	root.add_child(layer)
	label = Label.new()
	label.position = Vector2(10.0, 6.0)
	label.add_theme_font_size_override(&"font_size", 28)
	label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	label.add_theme_constant_override(&"outline_size", 7)
	layer.add_child(label)
	_set_state(NOON, 0.0, FROZEN)
	for i in range(60):
		await RenderingServer.frame_post_draw
	var mode: String = String(opts.get("mode", "glare"))
	match mode:
		"glare":
			await _glare()
			_write_sheet(4, 0.5)
		"pond":
			await _pond()
			_write_sheet(3, 0.5)
		"rain":
			await _rain()
			_write_sheet(3, 0.5)
		"thaw":
			await _thaw()
			_write_sheet(3, 0.5)
		"dryice":
			await _dry_ice()
			_write_sheet(3, 0.5)
		"perf":
			await _perf()
		"edge":
			await _edge()
		"drying":
			await _drying()
		"rings":
			await _rings()
		"veneer":
			await _veneer()
		"dressing":
			await _dressing()
		"shore":
			await _shore()
		"puddles":
			await _puddles()
		"streak":
			await _streak()
		"cut":
			await _cut()
		"perf_ab":
			await _perf_ab()
		"items":
			await _items()
		"front":
			await _front()
		_:
			push_error("capture_atmo: unknown mode " + mode)
	quit()


func _glare() -> void:
	var prefix: String = String(opts.get("label", ""))
	for sky in [0.0, 1.0]:
		for t in GLARE_TIMES:
			_set_state(t, sky, FROZEN)
			_aim_sun(t)
			await _grab("%s t=%.3f sky=%d sun=%.2f" % [prefix, t, int(sky), _sun_factor(t)])
	_set_state(0.01, 0.0, RAINED.merged({"stage_rain": 1.0}, true))
	_aim_sun(0.01)
	await _grab("%s wet, rain 1, t=0.010 sky=0" % prefix)
	_set_state(NIGHT, 0.0, FROZEN)
	_aim_flat(Vector3(0.0, EYE, 0.0), Vector3.RIGHT)
	await _grab("%s night t=0.833 sky=0 to gap" % prefix)


func _pond() -> void:
	var lights: Array = [["noon sky 0", NOON, 0.0], ["noon sky 1", NOON, 1.0], ["dusk sky 1", DUSK, 1.0], ["night sky 1", NIGHT, 1.0]]
	var from: Vector3 = _ground(POND_CAM) + Vector3.UP * EYE
	for l_v in lights:
		var l: Array = l_v as Array
		for level in [0.0, 0.5, 1.0]:
			var state: Dictionary = RAINED.merged({"pond_level": level, "stage_clouds": float(l[2])}, true)
			_set_state(float(l[1]), float(l[2]), state)
			cam.fov = 50.0
			cam.look_at_from_position(from, POND_AT + Vector3(0.0, -1.0, 0.0), Vector3.UP)
			await _grab("pond %.1f  %s" % [level, String(l[0])])


func _rain() -> void:
	var floor_from: Vector3 = _ground(SPAWN) + Vector3.UP * EYE
	var pond_from: Vector3 = _ground(POND_CAM) + Vector3.UP * EYE
	for rain in [0.0, 0.5, 1.0]:
		_set_state(NOON, 1.0, RAINED.merged({"stage_rain": rain}, true))
		cam.fov = 62.0
		cam.look_at_from_position(floor_from, floor_from + Vector3(-1.0, -0.08, -1.0), Vector3.UP)
		await _grab("rain %.1f  floor, noon sky 1" % rain)
	for rain in [0.0, 0.5, 1.0]:
		_set_state(NOON, 1.0, RAINED.merged({"stage_rain": rain}, true))
		cam.fov = 50.0
		cam.look_at_from_position(pond_from, POND_AT + Vector3(0.0, -1.0, 0.0), Vector3.UP)
		await _grab("rain %.1f  pond full, noon sky 1" % rain)


func _thaw() -> void:
	var floor_from: Vector3 = _ground(SPAWN) + Vector3.UP * EYE
	for s in [0.04, 0.3, 0.6, 1.0]:
		_set_state(NOON, 1.0, THAWED.merged({"stage_thaw": s}, true))
		cam.fov = 62.0
		cam.look_at_from_position(floor_from, floor_from + Vector3(0.0, -0.06, -1.0), Vector3.UP)
		await _grab("thaw %.2f  floor" % s)
	# from the shelf's near edge looking out: the line crosses the view about 30 m ahead at 0.6
	var inner_from: Vector3 = _ground(Vector2(SHELF_IN.x, SHELF_IN.z)) + Vector3.UP * EYE
	var inner_look: Vector3 = _ground(Vector2(SHELF_OUT_LOOK.x, SHELF_OUT_LOOK.z)) + Vector3.UP * 0.5
	for s in [0.3, 0.6, 1.0]:
		_set_state(NOON, 1.0, THAWED.merged({"stage_thaw": s}, true))
		cam.fov = 62.0
		cam.look_at_from_position(inner_from, inner_look, Vector3.UP)
		await _grab("thaw %.2f  ice shelf, looking out" % s)
	var shelf_from: Vector3 = _ground(Vector2(SHELF_CAM.x, SHELF_CAM.z)) + Vector3.UP * EYE
	for s in [0.6, 0.65]:
		_set_state(NOON, 1.0, THAWED.merged({"stage_thaw": s}, true))
		cam.fov = 62.0
		cam.look_at_from_position(shelf_from, SHELF_LOOK, Vector3.UP)
		await _grab("thaw %.2f  ice shelf, looking back" % s)


func _dry_ice() -> void:
	var slabs: Array[GeometryInstance3D] = []
	for n in world.find_children("Slab", "MeshInstance3D", true, false):
		slabs.append(n as GeometryInstance3D)
	var from: Vector3 = _ground(Vector2(DRY_ICE_AT.x - 7.0, DRY_ICE_AT.z + 6.0)) + Vector3.UP * EYE
	for s in [0.0, 0.25, 0.5, 0.75, 0.9, 1.0]:
		_set_state(NOON, 1.0, FROZEN.merged({"stage_clouds": 0.5}, true))
		for slab in slabs:
			slab.set_instance_shader_parameter(&"sublimate", s)
		cam.fov = 55.0
		cam.look_at_from_position(from, DRY_ICE_AT, Vector3.UP)
		await _grab("dry ice sublimate %.2f" % s)


func _perf() -> void:
	label.visible = false
	var vp: RID = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	# See _perf_ab: with vsync the GPU drops its clock and the times read up to twice as long.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var spawn: Vector3 = _ground(SPAWN) + Vector3.UP * EYE
	var cases: Array = [
		["noon sky0 frozen, east", 0.0, FROZEN, Vector3.RIGHT, true],
		["noon sky1 rain1 pond1, east", 1.0, RAINED.merged({"stage_rain": 1.0}, true), Vector3.RIGHT, true],
		["noon sky1 rain1 pond1, toward pond", 1.0, RAINED.merged({"stage_rain": 1.0}, true), Vector3(-0.1, 0.0, 1.0), true],
		["noon sky0 frozen, east, no volumetric fog", 0.0, FROZEN, Vector3.RIGHT, false],
		["noon sky1 rain1 pond1, toward pond, no volumetric fog", 1.0, RAINED.merged({"stage_rain": 1.0}, true), Vector3(-0.1, 0.0, 1.0), false],
		# The share of single parts: the terrain drawn with a plain material, the scatter hidden.
		["noon sky0 frozen, east, plain terrain", 0.0, FROZEN, Vector3.RIGHT, true, "plain"],
		["noon sky1 rain1 pond1, toward pond, plain terrain", 1.0, RAINED.merged({"stage_rain": 1.0}, true), Vector3(-0.1, 0.0, 1.0), true, "plain"],
		["noon sky0 frozen, east, no scatter", 0.0, FROZEN, Vector3.RIGHT, true, "scatter"],
	]
	var env: Environment = null
	var we: Node = world.get_tree().root.find_child("*Environment*", true, false)
	if we is WorldEnvironment:
		env = (we as WorldEnvironment).environment
	print("PERF environment %s, volumetric fog %s" % [str(we), str(env.volumetric_fog_enabled) if env != null else "?"])
	var chunks: Array[MeshInstance3D] = []
	var shipped: Array[Material] = []
	for n in world.find_children("Chunk_*", "MeshInstance3D", true, false):
		chunks.append(n as MeshInstance3D)
		shipped.append((n as MeshInstance3D).material_override)
	var plain := StandardMaterial3D.new()
	plain.albedo_color = Color(0.6, 0.42, 0.33)
	var scatter: Node3D = world.find_child("Scatter", true, false) as Node3D
	for c_v in cases:
		var c: Array = c_v as Array
		var part: String = String(c[5]) if c.size() > 5 else ""
		for k in range(chunks.size()):
			chunks[k].material_override = plain if part == "plain" else shipped[k]
		if scatter != null:
			scatter.visible = part != "scatter"
		if env != null:
			env.volumetric_fog_enabled = bool(c[4])
		_set_state(NOON, float(c[1]), c[2] as Dictionary)
		cam.fov = 62.0
		cam.look_at_from_position(spawn, spawn + (c[3] as Vector3), Vector3.UP)
		for i in range(60):
			await RenderingServer.frame_post_draw
		var gpu: float = 0.0
		var cpu: float = 0.0
		var frames: int = 120
		for i in range(frames):
			await RenderingServer.frame_post_draw
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
		var size: Vector2i = root.size
		print("PERF %s %dx%d gpu_ms=%.3f cpu_ms=%.3f" % [String(c[0]), size.x, size.y, gpu / frames, cpu / frames])


func _sun_factor(t: float) -> float:
	var u: float = fposmod(t, 1.0)
	if u >= light_fraction:
		return 0.0
	return clampf(minf(u, light_fraction - u) / ramp, 0.0, 1.0)


func _set_state(t: float, sky: float, globals: Dictionary) -> void:
	AtmoGlobals.set_value(&"day_time", fposmod(t, 1.0))
	AtmoGlobals.set_value(&"sun_factor", _sun_factor(t))
	AtmoGlobals.set_value(&"stage_sky", sky)
	AtmoGlobals.set_value(&"planet_pressure", 2.0 if sky >= 0.5 else 0.6)
	for key in globals.keys():
		AtmoGlobals.set_value(StringName(String(key)), float(globals[key]))


func _ground(xz: Vector2) -> Vector3:
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(xz.x, 500.0, xz.y), Vector3(xz.x, -100.0, xz.y), 1)
	var hit: Dictionary = space.intersect_ray(q)
	var y: float = 0.0
	if not hit.is_empty():
		y = (hit["position"] as Vector3).y
	return Vector3(xz.x, y, xz.y)


func _aim_sun(t: float) -> void:
	var sd: Vector3 = atmo.call(&"sun_direction", t)
	_aim_flat(Vector3(0.0, EYE, 0.0), Vector3(sd.x, 0.0, sd.z))


func _aim_flat(pos: Vector3, dir: Vector3) -> void:
	cam.fov = 62.0
	cam.look_at_from_position(pos, pos + dir.normalized(), Vector3.UP)


func _grab(text: String) -> void:
	label.text = text
	for i in range(SETTLE_FRAMES):
		await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	tiles.append(img)


func _write_sheet(cols: int, scale: float, sheet_name: String = "sheet") -> void:
	var out_dir: String = String(opts.get("out", ProjectSettings.globalize_path("res://scenes/dev/world/sheets/tmp")))
	DirAccess.make_dir_recursive_absolute(out_dir)
	var prefix: String = "f" if sheet_name == "sheet" else sheet_name
	var tw: int = int(round(tiles[0].get_width() * scale))
	var th: int = int(round(tiles[0].get_height() * scale))
	var rows: int = ceili(float(tiles.size()) / cols)
	var sheet := Image.create_empty(cols * tw, rows * th, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.05, 0.05, 0.05))
	for i in range(tiles.size()):
		tiles[i].save_png(out_dir.path_join("%s_%02d.png" % [prefix, i]))
		var small: Image = tiles[i].duplicate() as Image
		small.resize(tw, th, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(small, Rect2i(0, 0, tw, th), Vector2i((i % cols) * tw, (i / cols) * th))
	if sheet.get_width() > MAX_SHEET or sheet.get_height() > MAX_SHEET:
		push_error("capture_atmo: sheet %dx%d is over %d px" % [sheet.get_width(), sheet.get_height(), MAX_SHEET])
	var path: String = out_dir.path_join(sheet_name + ".png")
	sheet.save_png(path)
	print("SHEET %s %dx%d" % [path, sheet.get_width(), sheet.get_height()])
	tiles.clear()


# The frost edge as the line leaves the lander, with the frost the planet view now holds at Thaw
# beside the old frost-free reading. Along: from the spawn looking north, the way the line runs.
# Feet: standing just behind the edge, looking down at it.
func _edge() -> void:
	await _load_fbm()
	var floor_from: Vector3 = _ground(SPAWN) + Vector3.UP * EYE
	var thaws: Array[float] = [0.02, 0.06, 0.10, 0.14]
	var frosts: Array[float] = [EDGE_FROST, 0.0]
	for s in thaws:
		for f in frosts:
			_set_state(NOON, 1.0, EDGE_STATE.merged({"stage_thaw": s, "planet_frost": f}, true))
			cam.fov = 62.0
			cam.look_at_from_position(floor_from, floor_from + Vector3(0.0, -0.06, -1.0), Vector3.UP)
			await _grab("thaw %.2f  frost %.2f  along" % [s, f])
	_write_sheet(2, 0.65, "along")
	for s in thaws:
		var t: float = _edge_on_ray(s)
		print("EDGE thaw=%.2f edge %.1f m north of the origin" % [s, t])
		var feet: Vector3 = _ground(Vector2(SPAWN.x, -(t - 1.5))) + Vector3.UP * EYE
		var at: Vector3 = _ground(Vector2(SPAWN.x, -t))
		for f in frosts:
			_set_state(NOON, 1.0, EDGE_STATE.merged({"stage_thaw": s, "planet_frost": f}, true))
			cam.fov = 62.0
			cam.look_at_from_position(feet, at, Vector3.UP)
			await _grab("thaw %.2f  frost %.2f  feet" % [s, f])
	_write_sheet(2, 0.65, "feet")


# The frost veneer at planet_frost 1, sky 0, from the lander toward the sun at noon and t 0.1:
# the r09 frames from disk, rime_strength as in r10, and --veneer=<value>. Then the melt line at
# the feet, thaw 0.06 and frost 0.45, for r10 and the new value, and looking along it.
# Run at --resolution 940x528 so the r09 frames match.
func _veneer() -> void:
	await _load_fbm()
	var mat: ShaderMaterial = load("res://shaders/terrain_material.tres") as ShaderMaterial
	var new_value: float = float(String(opts.get("veneer", "0.35")))
	var r09_dir: String = ProjectSettings.globalize_path("res://scenes/dev/world/sheets/r09/glare")
	var times: Array = [[NOON, "f_03.png"], [0.10, "f_02.png"]]
	for t_v in times:
		var row: Array = t_v as Array
		var t: float = float(row[0])
		var old: Image = Image.load_from_file(r09_dir.path_join(String(row[1])))
		old.convert(Image.FORMAT_RGBA8)
		tiles.append(old)
		for v in [VENEER_R10, new_value]:
			mat.set_shader_parameter(&"rime_strength", v)
			_set_state(t, 0.0, FROZEN)
			_aim_sun(t)
			await _grab("rime_strength %.2f  t=%.3f sky=0 frost 1" % [v, t])
	var s: float = 0.06
	var at_t: float = _edge_on_ray(s)
	var feet: Vector3 = _ground(Vector2(SPAWN.x, -(at_t - 1.5))) + Vector3.UP * EYE
	var at: Vector3 = _ground(Vector2(SPAWN.x, -at_t))
	for v in [VENEER_R10, new_value]:
		mat.set_shader_parameter(&"rime_strength", v)
		_set_state(NOON, 1.0, EDGE_STATE.merged({"stage_thaw": s}, true))
		cam.fov = 62.0
		cam.look_at_from_position(feet, at, Vector3.UP)
		await _grab("rime_strength %.2f  thaw 0.06 frost 0.45 feet" % v)
	var floor_from: Vector3 = _ground(SPAWN) + Vector3.UP * EYE
	mat.set_shader_parameter(&"rime_strength", new_value)
	_set_state(NOON, 1.0, EDGE_STATE.merged({"stage_thaw": 0.02}, true))
	cam.fov = 62.0
	cam.look_at_from_position(floor_from, floor_from + Vector3(0.0, -0.06, -1.0), Vector3.UP)
	await _grab("rime_strength %.2f  thaw 0.02 frost 0.45 along" % new_value)
	_write_sheet(3, 0.66, "veneer")


# Rain easing off after the storm, thaw done, pond full and the ground left wet.
func _drying() -> void:
	var floor_from: Vector3 = _ground(SPAWN) + Vector3.UP * EYE
	for rain in [1.0, 0.75, 0.5, 0.25, 0.1, 0.0]:
		_set_state(NOON, 1.0, RAINED.merged({"stage_rain": rain}, true))
		cam.fov = 62.0
		cam.look_at_from_position(floor_from, floor_from + Vector3(-1.0, -0.08, -1.0), Vector3.UP)
		await _grab("rain %.2f  floor, thaw 1, noon sky 1" % rain)
	_write_sheet(3, 0.5, "drying")


# Near rings first: stills from the south shore and looking down from the water's edge. Then
# eight frames 0.1 s apart from the r09 pond view at rain 1. Prints how many water pixels change
# brightness between frames, near (within RING_NEAR_M) and far, and adds a tile with the largest
# change per pixel, four times brighter, the far water tinted.
func _rings() -> void:
	var shore: Vector3 = _ground(Vector2(POND_AT.x, POND_AT.z + 17.0)) + Vector3.UP * EYE
	var edge: Vector3 = _ground(Vector2(POND_AT.x, POND_AT.z + 15.8)) + Vector3.UP * EYE
	for rain in [0.5, 1.0]:
		_set_state(NOON, 1.0, RAINED.merged({"stage_rain": rain}, true))
		cam.fov = 50.0
		cam.look_at_from_position(shore, Vector3(POND_AT.x, -0.15, POND_AT.z - 2.0), Vector3.UP)
		await _grab("rain %.1f  pond from the south shore" % rain)
	cam.look_at_from_position(edge, Vector3(POND_AT.x, -0.15, POND_AT.z + 13.5), Vector3.UP)
	await _grab("rain 1.0  looking down at the water's edge")
	_write_sheet(3, 0.5, "rings_near")
	label.visible = false
	await _flicker(shore, Vector3(POND_AT.x, -0.15, POND_AT.z - 2.0), "shore")
	_write_sheet(3, 0.5, "rings_shore")
	await _flicker(_ground(POND_CAM) + Vector3.UP * EYE, POND_AT + Vector3(0.0, -1.0, 0.0), "r09 view")
	_write_sheet(3, 0.5, "rings")


func _flicker(from: Vector3, look: Vector3, tag: String) -> void:
	_set_state(NOON, 1.0, RAINED.merged({"stage_rain": 1.0}, true))
	cam.fov = 50.0
	cam.look_at_from_position(from, look, Vector3.UP)
	for i in range(SETTLE_FRAMES):
		await RenderingServer.frame_post_draw
	print("RINGS %s" % tag)
	var frames: Array[Image] = []
	for i in range(8):
		await create_timer(0.1).timeout
		await RenderingServer.frame_post_draw
		var img: Image = root.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		frames.append(img)
	var w: int = frames[0].get_width()
	var h: int = frames[0].get_height()
	# 0 not water, 1 water within RING_NEAR_M of the eye, 2 water further off
	var zone := PackedByteArray()
	zone.resize(w * h)
	var shore_r: float = 15.3
	for y in range(h):
		for x in range(w):
			var dir: Vector3 = cam.project_ray_normal(Vector2(x, y))
			var z: int = 0
			if dir.y < -1e-4:
				var k: float = (POND_WATER_Y - from.y) / dir.y
				var hit: Vector3 = from + dir * k
				if Vector2(hit.x - POND_AT.x, hit.z - POND_AT.z).length() < shore_r - 1.0:
					z = 1 if Vector2(hit.x - from.x, hit.z - from.z).length() < RING_NEAR_M else 2
			zone[y * w + x] = z
	var diff := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var peak := PackedFloat32Array()
	peak.resize(w * h)
	# a bright point is one well above the mean of its zone
	var first: PackedByteArray = frames[0].get_data()
	var sums: Array[float] = [0.0, 0.0, 0.0]
	var sizes: Array[int] = [0, 0, 0]
	for j in range(w * h):
		sums[zone[j]] += (0.2126 * first[j * 4] + 0.7152 * first[j * 4 + 1] + 0.0722 * first[j * 4 + 2]) / 255.0
		sizes[zone[j]] += 1
	var bright_at: Array[float] = [1.0, 1.0, 1.0]
	for z in range(3):
		bright_at[z] = sums[z] / maxf(float(sizes[z]), 1.0) + FLICKER_BRIGHT
	print("RINGS zone means: near %.3f far %.3f; bright above near %.3f far %.3f" % [bright_at[1] - FLICKER_BRIGHT, bright_at[2] - FLICKER_BRIGHT, bright_at[1], bright_at[2]])
	for i in range(frames.size() - 1):
		var a: PackedByteArray = frames[i].get_data()
		var b: PackedByteArray = frames[i + 1].get_data()
		var counts: Array[int] = [0, 0, 0]
		var bright: Array[int] = [0, 0, 0]
		var totals: Array[int] = [0, 0, 0]
		for j in range(w * h):
			var z: int = zone[j]
			var la: float = (0.2126 * a[j * 4] + 0.7152 * a[j * 4 + 1] + 0.0722 * a[j * 4 + 2]) / 255.0
			var lb: float = (0.2126 * b[j * 4] + 0.7152 * b[j * 4 + 1] + 0.0722 * b[j * 4 + 2]) / 255.0
			var dl: float = absf(la - lb)
			peak[j] = maxf(peak[j], dl)
			totals[z] += 1
			if dl > FLICKER_STEP:
				counts[z] += 1
				if maxf(la, lb) > bright_at[z]:
					bright[z] += 1
		print("RINGS pair %d-%d  near: %d of %d px change, %d bright   far: %d of %d px change, %d bright" % [i, i + 1, counts[1], totals[1], bright[1], counts[2], totals[2], bright[2]])
	for j in range(w * h):
		var v: float = clampf(peak[j] * 4.0, 0.0, 1.0)
		var tint: Color = Color(v, v, v) if zone[j] != 2 else Color(v, v * 0.6 + 0.1, v * 0.6 + 0.1)
		diff.set_pixel(j % w, j / w, tint)
	tiles.append_array(frames)
	tiles.append(diff)


func _load_fbm() -> void:
	var tex: NoiseTexture2D = load("res://shaders/terrain_noise_fbm.tres") as NoiseTexture2D
	var img: Image = tex.get_image()
	while img == null:
		await tex.changed
		img = tex.get_image()
	img.convert(Image.FORMAT_RGBA8)
	fbm = img
	var mat: ShaderMaterial = load("res://shaders/terrain_material.tres") as ShaderMaterial
	for key in ["thaw_reach", "thaw_warp", "thaw_curve", "thaw_breakup"]:
		var v: Variant = mat.get_shader_parameter(key)
		if v == null:
			v = RenderingServer.shader_get_parameter_default(mat.shader.get_rid(), key)
		thaw[key] = float(v)


# Bilinear, repeating, like the shader's sampler at the top mip.
func _fbm(uv: Vector2) -> float:
	var w: int = fbm.get_width()
	var h: int = fbm.get_height()
	var x: float = uv.x * w - 0.5
	var y: float = uv.y * h - 0.5
	var x0: int = floori(x)
	var y0: int = floori(y)
	var fx: float = x - x0
	var fy: float = y - y0
	var a: float = fbm.get_pixel(posmod(x0, w), posmod(y0, h)).r
	var b: float = fbm.get_pixel(posmod(x0 + 1, w), posmod(y0, h)).r
	var c: float = fbm.get_pixel(posmod(x0, w), posmod(y0 + 1, h)).r
	var d: float = fbm.get_pixel(posmod(x0 + 1, w), posmod(y0 + 1, h)).r
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)


# Distance north of the origin, along x = SPAWN.x, where the frost edge first sits at stage_thaw s.
# Mirrors thaw_state in shaders/terrain_common.gdshaderinc (thaw_origin is the origin).
func _edge_on_ray(s: float) -> float:
	var front: float = pow(s, float(thaw["thaw_curve"])) * float(thaw["thaw_reach"])
	var t: float = 0.0
	while t < 400.0:
		var xz := Vector2(SPAWN.x, -t)
		var warp: float = (_fbm(xz / 157.0) - 0.5) * float(thaw["thaw_warp"])
		var ragged: float = (_fbm(xz / 3.7 + Vector2(0.31, 0.83)) - 0.5) * float(thaw["thaw_breakup"])
		if xz.length() + warp + ragged - front >= 0.0:
			return t
		t += 0.05
	return t


# A free-build game with a drill and a belt run on the iron ore, drawn by the real views. Before:
# the dressing stays as the build placed it. After: it gives way to the machines. Frozen noon.
func _dressing() -> void:
	var game: Node = root.get_node(^"Game")
	game.call(&"new_game", {"free_build": true, "all_unlocked": true})
	game.set(&"paused", true)
	var r: Dictionary = game.call(&"send", Cmd.place(&"drill", DRESS_DRILL, 0))
	print("DRESS drill ", r)
	for x in range(DRESS_BELT_X.x, DRESS_BELT_X.y + 1):
		var rb: Dictionary = game.call(&"send", Cmd.place(&"belt", Vector2i(x, DRESS_BELT_Z), 1))
		if not bool(rb.get("ok", false)):
			print("DRESS belt at %d refused: %s" % [x, rb])
	for x in range(DRESS_NORTH_X.x, DRESS_NORTH_X.y + 1):
		var rn: Dictionary = game.call(&"send", Cmd.place(&"belt", Vector2i(x, DRESS_NORTH_Z), 1))
		if not bool(rn.get("ok", false)):
			print("DRESS north belt at %d refused: %s" % [x, rn])
	var views := Node3D.new()
	views.name = "Views"
	views.set_script(load(VIEWS_SCRIPT))
	world.add_child(views)
	var dressing: Node = world.find_child("Dressing", true, false)
	if dressing != null:
		print("DRESS tracking %d pieces, %d hidden" % [int(dressing.call(&"piece_count")), int(dressing.call(&"hidden_count"))])
	else:
		print("DRESS no Dressing node in the basin")
	for run_v in [["before", false], ["after", true]]:
		var run: Array = run_v as Array
		if dressing != null:
			dressing.call(&"set_active", bool(run[1]))
		_set_state(NOON, 0.0, FROZEN)
		for e_v in DRESS_EYES:
			var e: Array = e_v as Array
			var from: Vector3 = _ground(e[1] as Vector2) + Vector3.UP * EYE
			cam.fov = 62.0
			cam.look_at_from_position(from, e[2] as Vector3, Vector3.UP)
			await _grab("%s  %s" % [String(run[0]), String(e[0])])
		cam.fov = 55.0
		cam.look_at_from_position(DRESS_TOP, Vector3(DRESS_TOP.x, 0.0, DRESS_TOP.z), Vector3(0.0, 0.0, -1.0))
		await _grab("%s  from above, north up" % String(run[0]))
	_write_sheet(3, 0.5, "dressing")


# The pond at three levels from its south shore at eye height, from the crater rim and standing at
# its middle.
func _shore() -> void:
	var views: Array = [
		["south shore", _ground(SHORE_EYE) + Vector3.UP * EYE, 62.0, POND_AT + Vector3(0.0, -0.3, 0.0)],
		["waterline", _ground(EDGE_EYE) + Vector3.UP * EYE, 62.0, EDGE_LOOK],
		["crater rim", _ground(RIM_EYE) + Vector3.UP * EYE, 38.0, POND_AT + Vector3(0.0, -0.3, 0.0)],
		["middle", _ground(Vector2(POND_AT.x, POND_AT.z)) + Vector3.UP * EYE, 62.0, MID_LOOK],
	]
	for v_v in views:
		var v: Array = v_v as Array
		print("SHORE %s eye %s" % [String(v[0]), str(v[1])])
		for level in SHORE_LEVELS:
			_set_state(NOON, 1.0, RAINED.merged({"pond_level": level}, true))
			cam.fov = float(v[2])
			cam.look_at_from_position(v[1] as Vector3, v[3] as Vector3, Vector3.UP)
			await _grab("pond %.1f  from the %s" % [level, String(v[0])])
	_write_sheet(3, 0.5, "shore")


# The r09 clearing view, then the puddle under PUDDLE_PX from the side away from the sun, as far
# off as puts the sun's mirror image on it, at noon and a low sun after the rain and in the storm.
func _puddles() -> void:
	var g: float = _ground(CLEAR_EYE).y
	var from := Vector3(CLEAR_EYE.x, g + EYE, CLEAR_EYE.y)
	var look := Vector3(CLEAR_LOOK.x, g + CLEAR_LOOK.y, CLEAR_LOOK.z)
	cam.fov = CLEAR_FOV
	cam.look_at_from_position(from, look, Vector3.UP)
	await process_frame
	var dir: Vector3 = cam.project_ray_normal(Vector2(root.size) * PUDDLE_PX)
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 60.0, 1))
	var puddle: Vector3 = from + dir * 3.0 if hit.is_empty() else hit["position"] as Vector3
	print("PUDDLE at %s" % str(puddle))
	var cases: Array = [["noon, rain 0", NOON, 0.0], ["noon, rain 0.35", NOON, 0.35], ["low sun, rain 0", LOW_SUN, 0.0], ["storm, rain 1", NOON, 1.0]]
	for c_v in cases:
		var c: Array = c_v as Array
		var t: float = float(c[1])
		_set_state(t, 1.0, RAINED.merged({"stage_rain": float(c[2])}, true))
		cam.fov = CLEAR_FOV
		cam.look_at_from_position(from, look, Vector3.UP)
		await _grab("%s  r09 clearing view" % String(c[0]))
		var sd: Vector3 = atmo.call(&"sun_direction", t)
		var flat: Vector2 = Vector2(sd.x, sd.z).normalized()
		var elev: float = asin(clampf(sd.y, 0.05, 0.95))
		var d: float = clampf(EYE / tan(elev), 2.5, 9.0)
		var eye: Vector3 = _ground(Vector2(puddle.x, puddle.z) - flat * d) + Vector3.UP * EYE
		cam.fov = 50.0
		cam.look_at_from_position(eye, puddle, Vector3.UP)
		print("PUDDLE %s sun elevation %.1f deg, eye %.1f m off" % [String(c[0]), rad_to_deg(asin(sd.y)), d])
		await _grab("%s  puddle, facing the sun, %.1f m" % [String(c[0]), d])
	_write_sheet(2, 0.5, "puddles")


# The ui shot lander_prompt_0 again, what lies under the points of its dark band, then the band
# closer along the sight line, and the same close view with the sun's shadows off and with the
# terrain drawn plain; then the dark blocks right of the gap from the same eye and up close.
func _streak() -> void:
	_set_state(STREAK_T, 0.0, FROZEN)
	cam.fov = 75.0
	cam.look_at_from_position(STREAK_EYE, STREAK_EYE + Vector3.RIGHT, Vector3.UP)
	for i in range(4):
		await process_frame
	var sd: Vector3 = atmo.call(&"sun_direction", STREAK_T)
	print("STREAK day_time %.4f sun %s, elevation %.1f deg, azimuth from +x %.1f deg" % [STREAK_T, sd, rad_to_deg(asin(sd.y)), rad_to_deg(atan2(sd.z, sd.x))])
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var band: Array[Vector3] = []
	for px in STREAK_PX:
		var at: Vector2 = px * Vector2(root.size) / Vector2(1920.0, 1080.0)
		var from: Vector3 = cam.project_ray_origin(at)
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + cam.project_ray_normal(at) * 1500.0, 1))
		if hit.is_empty():
			print("STREAK px %s: no hit" % px)
			continue
		var p: Vector3 = hit["position"]
		band.append(p)
		print("STREAK px %s hits %s at (%.1f, %.2f, %.1f), %.0f m off, normal %s" % [px, (hit["collider"] as Node).name, p.x, p.y, p.z, p.distance_to(from), hit["normal"]])
	var mid: Vector3 = band[3] if band.size() > 3 else Vector3(120.0, 1.2, -6.0)
	var sight: Vector3 = Vector3(mid.x - STREAK_EYE.x, 0.0, mid.z - STREAK_EYE.z).normalized()
	var light: DirectionalLight3D = null
	for n in atmo.find_children("*", "DirectionalLight3D", true, false):
		if light == null:
			light = n as DirectionalLight3D
	var chunks: Array[MeshInstance3D] = []
	var shipped: Array[Material] = []
	for n in world.find_child("Terrain", true, false).get_children():
		if n is MeshInstance3D:
			chunks.append(n as MeshInstance3D)
			shipped.append((n as MeshInstance3D).material_override)
	var plain := StandardMaterial3D.new()
	plain.albedo_color = Color(0.6, 0.42, 0.33)
	var near: Vector3 = _ground(Vector2(mid.x, mid.z) - Vector2(sight.x, sight.z) * 25.0) + Vector3.UP * EYE
	var views: Array = [
		["the ui shot's camera, fov 75", STREAK_EYE, STREAK_EYE + Vector3.RIGHT, 75.0, ""],
		["same eye, fov 8 on the band", STREAK_EYE, mid, 8.0, ""],
		["60 m along the sight line", _ground(Vector2(mid.x, mid.z) - Vector2(sight.x, sight.z) * 60.0) + Vector3.UP * EYE, mid, 40.0, ""],
		["25 m along the sight line", near, mid, 50.0, ""],
		["25 m, sun shadows off", near, mid, 50.0, "shadow"],
		["25 m, terrain drawn plain", near, mid, 50.0, "plain"],
		["above the band, 30 m up", mid + Vector3(-sight.x * 25.0, 30.0, -sight.z * 25.0), mid, 50.0, ""],
		["same eye, fov 14 on the dark blocks", STREAK_EYE, Vector3(45.0, 1.0, 30.0), 14.0, ""],
		["dark blocks from 14 m", _ground(Vector2(31.0, 30.0)) + Vector3.UP * EYE, Vector3(45.0, 0.8, 30.0), 50.0, ""],
		# A trial of the change proposed for scripts/world/atmosphere.gd: thin air keeps STREAK_LIFT
		# of skylight at noon, where it now fades to none.
		["trial: thin skylight %.2f kept at noon" % STREAK_LIFT, STREAK_EYE, STREAK_EYE + Vector3.RIGHT, 75.0, "lift"],
		["trial: 25 m, thin skylight %.2f kept" % STREAK_LIFT, near, mid, 50.0, "lift"],
		["trial: fov 8 on the band, skylight kept", STREAK_EYE, mid, 8.0, "lift"],
	]
	var kept: Dictionary = {}
	for key in [&"skylight_thin", &"skylight_fade_from", &"skylight_fade_to"]:
		kept[key] = atmo.get(key)
	for v_v in views:
		var v: Array = v_v as Array
		var part: String = String(v[4])
		if light != null:
			light.shadow_enabled = part != "shadow"
		for k in range(chunks.size()):
			chunks[k].material_override = plain if part == "plain" else shipped[k]
		if part == "lift":
			atmo.set(&"skylight_thin", STREAK_LIFT)
			atmo.set(&"skylight_fade_from", 2.0)
			atmo.set(&"skylight_fade_to", 3.0)
		cam.fov = float(v[3])
		cam.look_at_from_position(v[1] as Vector3, v[2] as Vector3, Vector3.UP)
		await _grab(String(v[0]))
	if light != null:
		light.shadow_enabled = true
	for key in kept.keys():
		atmo.set(key, kept[key])
	# In shadow against lit: pixels of the 25 m view that the sun's shadow darkens by over a half,
	# as shipped and with the trial skylight.
	for pair in [[3, 4, "as shipped"], [10, 4, "trial skylight"]]:
		var a: Image = tiles[int(pair[0])]
		var b: Image = tiles[int(pair[1])]
		var ratios: Array[float] = []
		for y in range(0, a.get_height(), 3):
			for x in range(0, a.get_width(), 3):
				var la: float = a.get_pixel(x, y).srgb_to_linear().get_luminance()
				var lb: float = b.get_pixel(x, y).srgb_to_linear().get_luminance()
				if lb > 0.05 and tiles[3].get_pixel(x, y).srgb_to_linear().get_luminance() < lb * 0.5:
					ratios.append(la / lb)
		ratios.sort()
		if not ratios.is_empty():
			print("STREAK %s: shadowed pixels %d, on-screen linear light in shadow against lit: median %.3f, 90th %.3f" % [String(pair[2]), ratios.size(), ratios[ratios.size() / 2], ratios[ratios.size() * 9 / 10]])
	_write_sheet(3, 0.5, "streak")


# Every drawn instance that uses the shipped terrain material, with that material.
func _terrain_users() -> Array:
	var out: Array = []
	for n in world.find_children("*", "GeometryInstance3D", true, false):
		var g: GeometryInstance3D = n as GeometryInstance3D
		var m: ShaderMaterial = g.material_override as ShaderMaterial
		if m != null and m.shader != null and m.shader.resource_path == TERRAIN_SHADER:
			out.append([g, m])
	return out


# The shipped terrain material drawn with the shader at --ref, every parameter carried over.
func _ref_material(shipped: ShaderMaterial) -> ShaderMaterial:
	var path: String = String(opts.get("ref", ""))
	if path.is_empty() or not FileAccess.file_exists(path):
		push_error("capture_atmo: --ref=<abs path to a terrain shader> is missing or not found: " + path)
		return null
	var sh := Shader.new()
	sh.code = FileAccess.get_file_as_string(path)
	var m := ShaderMaterial.new()
	m.shader = sh
	for u in shipped.shader.get_shader_uniform_list():
		var uname: StringName = StringName(String((u as Dictionary)["name"]))
		m.set_shader_parameter(uname, shipped.get_shader_parameter(uname))
	return m


func _use(users: Array, ref_mat: ShaderMaterial, use_ref: bool) -> void:
	for u_v in users:
		var u: Array = u_v as Array
		(u[0] as GeometryInstance3D).material_override = ref_mat if use_ref else u[1] as ShaderMaterial


func _frame() -> Image:
	var img: Image = root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img


# Largest channel step per pixel between two frames, in 1/255: [image of the steps, count over
# CUT_TOLERANCE, largest step]. The image is the step times 16 in grey, red where over the tolerance.
func _difference(a: Image, b: Image) -> Array:
	var w: int = a.get_width()
	var h: int = a.get_height()
	var da: PackedByteArray = a.get_data()
	var db: PackedByteArray = b.get_data()
	var out := PackedByteArray()
	out.resize(w * h * 4)
	var over: int = 0
	var worst: int = 0
	for i in range(w * h):
		var o: int = i * 4
		var d: int = maxi(maxi(absi(da[o] - db[o]), absi(da[o + 1] - db[o + 1])), absi(da[o + 2] - db[o + 2]))
		worst = maxi(worst, d)
		var g: int = mini(d * 16, 255)
		if d > CUT_TOLERANCE:
			over += 1
			out[o] = 255
			out[o + 1] = 0
			out[o + 2] = 0
		else:
			out[o] = g
			out[o + 1] = g
			out[o + 2] = g
		out[o + 3] = 255
	return [Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, out), over, worst]


# The same cameras at frozen dawn, mid Thaw and First rain, drawn with the shader at --ref and with
# the shipped one while shader time stands still. A second frame of the shipped shader gives the
# frame-to-frame noise.
func _cut() -> void:
	var users: Array = _terrain_users()
	if users.is_empty():
		push_error("capture_atmo: no instance uses " + TERRAIN_SHADER)
		return
	var ref_mat: ShaderMaterial = _ref_material((users[0] as Array)[1] as ShaderMaterial)
	if ref_mat == null:
		return
	print("CUT %d instances use the terrain material" % users.size())
	var spawn: Vector3 = _ground(SPAWN) + Vector3.UP * EYE
	var pond_eye: Vector3 = _ground(CUT_POND_EYE) + Vector3.UP * EYE
	var clear_eye: Vector3 = _ground(CLEAR_EYE) + Vector3.UP * EYE
	var cams: Array = [
		["spawn, east", spawn, spawn + Vector3.RIGHT, 62.0],
		["spawn, toward the pond", spawn, spawn + Vector3(-0.1, -0.05, 1.0), 62.0],
		["33 m south of the pond", pond_eye, POND_AT + Vector3(0.0, -1.0, 0.0), 50.0],
		["the r09 clearing", clear_eye, Vector3(CLEAR_LOOK.x, clear_eye.y + CLEAR_LOOK.y, CLEAR_LOOK.z), CLEAR_FOV],
	]
	var states: Array = [
		["frozen dawn", CUT_DAWN, 0.0, FROZEN],
		["Thaw", NOON, 1.0, EDGE_STATE.merged({"stage_thaw": CUT_THAW}, true)],
		["First rain", NOON, 1.0, RAINED.merged({"stage_rain": CUT_RAIN, "pond_level": CUT_POND}, true)],
	]
	var diffs: Array[Image] = []
	var befores: Array[Image] = []
	for s_v in states:
		var s: Array = s_v as Array
		for c_v in cams:
			var c: Array = c_v as Array
			Engine.time_scale = 1.0
			_use(users, ref_mat, false)
			_set_state(float(s[1]), float(s[2]), s[3] as Dictionary)
			cam.fov = float(c[3])
			cam.look_at_from_position(c[1] as Vector3, c[2] as Vector3, Vector3.UP)
			label.text = "%s  %s" % [String(s[0]), String(c[0])]
			for i in range(SETTLE_FRAMES):
				await RenderingServer.frame_post_draw
			Engine.time_scale = 0.0
			for i in range(CUT_HOLD_FRAMES):
				await RenderingServer.frame_post_draw
			var now_a: Image = _frame()
			for i in range(CUT_HOLD_FRAMES):
				await RenderingServer.frame_post_draw
			var now_b: Image = _frame()
			_use(users, ref_mat, true)
			for i in range(SETTLE_FRAMES):
				await RenderingServer.frame_post_draw
			var before: Image = _frame()
			_use(users, ref_mat, false)
			var noise: Array = _difference(now_a, now_b)
			var d: Array = _difference(before, now_a)
			print("CUT %s, %s: before against after %d px over %d/255, largest %d/255; frame noise %d px over, largest %d" % [String(s[0]), String(c[0]), int(d[1]), CUT_TOLERANCE, int(d[2]), int(noise[1]), int(noise[2])])
			tiles.append(now_a)
			diffs.append(d[0] as Image)
			befores.append(before)
	Engine.time_scale = 1.0
	_write_sheet(4, CUT_SCALE, "cut")
	tiles = diffs
	_write_sheet(4, CUT_SCALE, "cut_diff")
	tiles = befores
	_write_sheet(4, CUT_SCALE, "cut_before")


# GPU time of the perf views drawn with the shader at --ref and with the shipped one, taking
# turns in each round, the first shader changing from round to round.
func _perf_ab() -> void:
	label.visible = false
	var users: Array = _terrain_users()
	var ref_mat: ShaderMaterial = _ref_material((users[0] as Array)[1] as ShaderMaterial) if not users.is_empty() else null
	if ref_mat == null:
		return
	var vp: RID = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var spawn: Vector3 = _ground(SPAWN) + Vector3.UP * EYE
	var cases: Array = [
		["frozen, east", NOON, 0.0, FROZEN, Vector3.RIGHT],
		["Thaw, east", NOON, 1.0, EDGE_STATE.merged({"stage_thaw": CUT_THAW}, true), Vector3.RIGHT],
		["rain 1 pond 1, toward pond", NOON, 1.0, RAINED.merged({"stage_rain": 1.0}, true), Vector3(-0.1, 0.0, 1.0)],
	]
	var rounds: int = int(String(opts.get("rounds", "5")))
	var times: Dictionary = {}
	# With vsync the GPU idles part of each frame and drops its clock, so the same frame measured
	# anywhere from 2.5 to 5.5 ms in round 13. Unthrottled it holds its boost clock.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for r in range(rounds):
		for turn in range(2):
			var use_ref: bool = (turn == 0) == (r % 2 == 0)
			_use(users, ref_mat, use_ref)
			for c_v in cases:
				var c: Array = c_v as Array
				_set_state(float(c[1]), float(c[2]), c[3] as Dictionary)
				cam.fov = 62.0
				cam.look_at_from_position(spawn, spawn + (c[4] as Vector3), Vector3.UP)
				for i in range(60):
					await RenderingServer.frame_post_draw
				var gpu: float = 0.0
				var frames: int = 120
				for i in range(frames):
					await RenderingServer.frame_post_draw
					gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
				var key: String = "%s|%s" % ["before" if use_ref else "after", String(c[0])]
				if not times.has(key):
					times[key] = []
				(times[key] as Array).append(gpu / frames)
				var smi: Array = []
				OS.execute("nvidia-smi", ["--query-gpu=utilization.gpu,clocks.gr,pstate", "--format=csv,noheader"], smi)
				var gpu_state: String = String(smi[0]).strip_edges() if not smi.is_empty() else "?"
				print("PERFAB round %d %s %s %dx%d gpu_ms=%.3f  (gpu %s)" % [r + 1, "before" if use_ref else "after", String(c[0]), root.size.x, root.size.y, gpu / frames, gpu_state])
	for c_v in cases:
		var c: Array = c_v as Array
		var b: Array = times["before|" + String(c[0])] as Array
		var a: Array = times["after|" + String(c[0])] as Array
		var gains: Array[float] = []
		for i in range(mini(a.size(), b.size())):
			gains.append(float(b[i]) - float(a[i]))
		print("PERFAB %s: before %s, after %s, before less after per round %s" % [String(c[0]), _spread(b), _spread(a), _spread(gains)])


# Rill traces after the Thaw and the ground in light rain, each view drawn with the shader at --ref
# (left) and the shipped one (right), with the count of pixels that moved.
func _items() -> void:
	var users: Array = _terrain_users()
	var ref_mat: ShaderMaterial = _ref_material((users[0] as Array)[1] as ShaderMaterial) if not users.is_empty() else null
	if ref_mat == null:
		return
	var spawn: Vector3 = _ground(SPAWN) + Vector3.UP * EYE
	var sd: Vector3 = atmo.call(&"sun_direction", ITEMS_SUN_T)
	var to_sun := Vector3(sd.x, 0.0, sd.z).normalized()
	var top: Vector3 = _ground(ITEMS_TOP) + Vector3.UP * ITEMS_TOP_UP
	var clear: Vector3 = _ground(CLEAR_EYE) + Vector3.UP * EYE
	var clear_look := Vector3(CLEAR_LOOK.x, clear.y + CLEAR_LOOK.y, CLEAR_LOOK.z)
	var views: Array = [
		["thawed, rills from %d m up" % int(ITEMS_TOP_UP), NOON, THAWED, top, top + Vector3(0.0, -1.0, -0.35), 60.0],
		["thawed, rills at eye height", NOON, THAWED, spawn, spawn + Vector3(-1.0, -0.12, -1.0), 62.0],
		["rain %.2f, floor" % ITEMS_LIGHT_RAIN, NOON, RAINED.merged({"stage_rain": ITEMS_LIGHT_RAIN}, true), spawn, spawn + Vector3(-1.0, -0.08, -1.0), 62.0],
		["rain %.2f, toward the sun" % ITEMS_LIGHT_RAIN, ITEMS_SUN_T, RAINED.merged({"stage_rain": ITEMS_LIGHT_RAIN}, true), spawn, spawn + to_sun + Vector3(0.0, -0.1, 0.0), 62.0],
		["rain 0, wet, toward the sun", ITEMS_SUN_T, RAINED, spawn, spawn + to_sun + Vector3(0.0, -0.1, 0.0), 62.0],
		["rain %.2f, wetness %.2f, the r09 clearing" % [ITEMS_LIGHT_RAIN, ITEMS_LIGHT_RAIN], NOON, RAINED.merged({"stage_rain": ITEMS_LIGHT_RAIN, "planet_wetness": ITEMS_LIGHT_RAIN, "pond_level": 0.0}, true), clear, clear_look, CLEAR_FOV],
	]
	await _pairs(users, ref_mat, views, "items")


# The melt line crossing the dust in the pond's hollow, set FRONT_AHEAD m in front of the eye and
# under a camera FRONT_UP m up, drawn with the shader at --ref (left) and the shipped one.
func _front() -> void:
	var users: Array = _terrain_users()
	var ref_mat: ShaderMaterial = _ref_material((users[0] as Array)[1] as ShaderMaterial) if not users.is_empty() else null
	if ref_mat == null:
		return
	await _load_fbm()
	var eye: Vector3 = _ground(CUT_POND_EYE) + Vector3.UP * EYE
	var ahead: Vector2 = CUT_POND_EYE + (Vector2(POND_AT.x, POND_AT.z) - CUT_POND_EYE).normalized() * FRONT_AHEAD
	var top: Vector3 = _ground(ahead) + Vector3.UP * FRONT_UP
	var top_look: Vector3 = _ground(ahead + Vector2(0.0, -FRONT_UP * 0.35))
	var views: Array = []
	for f in [EDGE_FROST, 0.0]:
		var state: Dictionary = EDGE_STATE.merged({"stage_thaw": _thaw_at(ahead), "planet_frost": f}, true)
		views.append(["melt line %d m ahead, frost %.2f" % [int(FRONT_AHEAD), f], NOON, state, eye, POND_AT + Vector3(0.0, -1.0, 0.0), 50.0])
		views.append(["melt line from %d m up, frost %.2f" % [int(FRONT_UP), f], NOON, state, top, top_look, 60.0])
	await _pairs(users, ref_mat, views, "front")


# stage_thaw that puts the melt line at xz, leaving out the fine breakup so the line stays ragged there.
func _thaw_at(xz: Vector2) -> float:
	var warp: float = (_fbm(xz / 157.0) - 0.5) * float(thaw["thaw_warp"])
	return pow((xz.length() + warp) / float(thaw["thaw_reach"]), 1.0 / float(thaw["thaw_curve"]))


func _pairs(users: Array, ref_mat: ShaderMaterial, views: Array, sheet_name: String) -> void:
	for v_v in views:
		var v: Array = v_v as Array
		Engine.time_scale = 1.0
		_use(users, ref_mat, true)
		_set_state(float(v[1]), 1.0, v[2] as Dictionary)
		cam.fov = float(v[5])
		cam.look_at_from_position(v[3] as Vector3, v[4] as Vector3, Vector3.UP)
		label.text = String(v[0])
		for i in range(SETTLE_FRAMES):
			await RenderingServer.frame_post_draw
		Engine.time_scale = 0.0
		for i in range(CUT_HOLD_FRAMES):
			await RenderingServer.frame_post_draw
		var before: Image = _frame()
		_use(users, ref_mat, false)
		for i in range(SETTLE_FRAMES):
			await RenderingServer.frame_post_draw
		var after: Image = _frame()
		tiles.append(before)
		tiles.append(after)
		var d: Array = _difference(before, after)
		print("%s %s: %d px over %d/255, largest %d/255" % [sheet_name.to_upper(), String(v[0]), int(d[1]), CUT_TOLERANCE, int(d[2])])
		var out_dir: String = String(opts.get("out", ProjectSettings.globalize_path("res://scenes/dev/world/sheets/tmp")))
		DirAccess.make_dir_recursive_absolute(out_dir)
		(d[0] as Image).save_png(out_dir.path_join("%s_diff_%02d.png" % [sheet_name, tiles.size() / 2 - 1]))
	Engine.time_scale = 1.0
	_use(users, ref_mat, false)
	_write_sheet(2, ITEMS_SCALE, sheet_name)


func _spread(values: Array) -> String:
	var v: Array[float] = []
	for x in values:
		v.append(float(x))
	v.sort()
	if v.is_empty():
		return "none"
	return "min %.2f median %.2f max %.2f ms" % [v[0], v[v.size() / 2], v[v.size() - 1]]

