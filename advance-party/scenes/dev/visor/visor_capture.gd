# Contact sheets and GPU timings for the helmet visor, over the walk scene's crater and sky from
# the player spawn. Fixed views, fixed frame counts, so two rounds differ only by the change.
#
#   G:\Godot\Godot_v4.6.2-stable_win64_GDSCRIPTONLY.exe --path advance-party --position -4000,-4000 --resolution 1920x1080 --fixed-fps 60 res://scenes/dev/visor/visor_capture.tscn -- --mode=all --out=<abs dir>
#
# Modes (tiles in reading order, 4 a row)
#   frost   noon: glass only, frost 0.3, 0.6, 1. Midnight: the same.
#   sun     frost 0.6 and 1 facing the low morning sun, then the low evening sun
#   dust    dust 0.5 and 1 at noon, dust 1 facing the low sun, dust 1 halfway through a wipe
#   rain    overcast noon: rain 0.3, rain 1, rain 1 half a second on. Midnight: rain 0.3, rain 1
#   suit    the Soft suit moment in 8 frames over frost 0.8 at noon
#   strain  strain 0.5 three times a quarter pulse apart, blackout 0.3, 0.6, 0.9
#   hud     the game HUD over frost 1 midnight, frost 1 noon, rain 1 with dust 1, frost 1 at the sun
#   all     every mode above, a sheet each. A comma list (--mode=rain,suit) runs those modes.
#   perf    GPU ms with the visor off and at its heaviest. Use --disable-vsync, no --fixed-fps.
# Options: --out=<dir>  --frames=1 saves each tile at full size too
#
# Rubric. Gates: the middle 70% stays readable in every tile but blackout; a layer at 0 changes
# nothing but the glass; no regular grid shows in drops, specks or crystals.
#   Glass   a curved visor: dark only at the very edge and corners, a faint reflection arc, a hint
#           of colour split in the corners. Never a frame line or a vignette into the middle third.
#   Frost   ice ferns grown in from the edges, thick in the corners, lit by the scene behind,
#           bright points near the sun, blue-grey at night. Never a white fog sheet or a ring.
#   Dust    fine tan specks and a thin film, heavier low, lit against the sun. Never a brown filter.
#   Rain    few big drops that land, sit and run in jerks with droplet trails, each showing the
#           scene upside down. Never a grid of drops or parallel lines at one speed.
#   Strain  the view closes in from the edges, darker, greyer and softer, with a slow pulse; the
#           middle stays sharp. Blackout carries on to black. The wake opens grey and soft, then
#           clears. The world sheet is strain_capture.tscn.
#   Suit    a warm front from the centre to the rim, frost breaking up into drops that run off,
#           a brief bright edge, clean glass after. Never a hard circle wipe or frost popping out.
extends Node

const AtmoGlobals = preload("res://scripts/world/atmo_globals.gd")

const NOON: float = 0.3333
const MIDNIGHT: float = 0.8333
# The sun about 20 degrees up, clear of the crater rim.
const MORNING_SUN: float = 0.10
const EVENING_SUN: float = 0.566
const BASE_YAW: float = 0.6
const BASE_PITCH: float = -0.05
const TILE_W: int = 470
const TILE_H: int = 264
const COLS: int = 4
const SETTLE: int = 8
const WARMUP: int = 60

var _opts: Dictionary = {}
var _tiles: Array[Image] = []
var _names: PackedStringArray = PackedStringArray()

@onready var _walk: Node3D = $Walk
@onready var _player: CharacterBody3D = $Walk/Player
@onready var _atmo: Node3D = $Walk/Atmosphere
@onready var _visor: Control = $UI/Visor
@onready var _hud: Control = $UI/Hud


func _enter_tree() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_position(Vector2i(-4000, -4000))


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			var eq: int = arg.find("=")
			_opts[arg.substr(2, eq - 2)] = arg.substr(eq + 1)
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	(_walk.get_node("Hud") as CanvasLayer).visible = false
	_hud.process_mode = Node.PROCESS_MODE_DISABLED
	_run.call_deferred()


func _run() -> void:
	_planet(NOON, 0.0, 0.0, 0.0)
	_layers(0.0, 0.0, 0.0)
	_look(BASE_YAW, BASE_PITCH)
	await _frames(WARMUP)
	var mode: String = String(_opts.get("mode", "all"))
	var modes: PackedStringArray = mode.split(",", false)
	if mode == "all":
		modes = PackedStringArray(["frost", "sun", "dust", "rain", "suit", "strain", "hud"])
	for m: String in modes:
		_tiles.clear()
		_names.clear()
		match m:
			"frost":
				await _frost()
			"sun":
				await _sun()
			"dust":
				await _dust()
			"rain":
				await _rain()
			"suit":
				await _suit()
			"strain":
				await _strain()
			"hud":
				await _hud_sheet()
			"perf":
				await _perf()
			_:
				push_error("visor_capture: unknown mode " + m)
		if not _tiles.is_empty():
			_write_sheet(m)
	get_tree().quit()


func _frames(n: int) -> void:
	for i: int in range(n):
		await RenderingServer.frame_post_draw


## Clock, sky stages and the planet globals the crater and sky read. rain also sets overcast.
func _planet(t: float, sky: float, rain: float, frost_ground: float) -> void:
	_walk.call(&"set_clock", t)
	AtmoGlobals.set_value(&"stage_sky", sky)
	AtmoGlobals.set_value(&"stage_clouds", rain)
	AtmoGlobals.set_value(&"stage_rain", rain)
	AtmoGlobals.set_value(&"planet_pressure", 6.5 if rain > 0.0 else (2.0 if sky >= 0.5 else 0.6))
	AtmoGlobals.set_value(&"planet_humidity", 100.0 * rain)
	AtmoGlobals.set_value(&"planet_wetness", rain)
	AtmoGlobals.set_value(&"planet_frost", frost_ground)


func _layers(frost: float, dust: float, rain: float) -> void:
	_visor.set(&"test_frost", frost)
	_visor.set(&"test_dust", dust)
	_visor.set(&"test_rain", rain)
	_visor.set(&"strain", 0.0)
	_visor.set(&"blackout", 0.0)


func _look(yaw: float, pitch: float) -> void:
	_player.call(&"set_look", yaw, pitch)


## Faces the sun at day_time t, with the sun up and left of the crosshair, near the frosted corner.
func _look_at_sun(t: float) -> void:
	var sd: Vector3 = _atmo.call(&"sun_direction", t)
	var sun_yaw: float = atan2(-sd.x, -sd.z)
	var elevation: float = asin(clampf(sd.y, -1.0, 1.0))
	_look(sun_yaw - 0.55, elevation - 0.42)


func _grab(text: String) -> void:
	await _frames(SETTLE)
	_tiles.append(get_viewport().get_texture().get_image())
	_names.append(text)


func _frost() -> void:
	for t: float in [NOON, MIDNIGHT]:
		_planet(t, 0.0, 0.0, 1.0)
		_look(BASE_YAW, BASE_PITCH)
		for f: float in [0.0, 0.3, 0.6, 1.0]:
			_layers(f, 0.0, 0.0)
			await _grab("frost %.1f t=%.3f" % [f, t])


func _sun() -> void:
	for t: float in [MORNING_SUN, EVENING_SUN]:
		_planet(t, 0.0, 0.0, 1.0)
		_look_at_sun(t)
		for f: float in [0.6, 1.0]:
			_layers(f, 0.0, 0.0)
			await _grab("sun frost %.1f t=%.3f" % [f, t])


func _dust() -> void:
	_planet(NOON, 0.0, 0.0, 1.0)
	_look(BASE_YAW, BASE_PITCH)
	for d: float in [0.5, 1.0]:
		_layers(0.0, d, 0.0)
		await _grab("dust %.1f" % d)
	_planet(MORNING_SUN, 0.0, 0.0, 1.0)
	_look_at_sun(MORNING_SUN)
	_layers(0.0, 1.0, 0.0)
	await _grab("dust 1 at the sun")
	_planet(NOON, 0.0, 0.0, 1.0)
	_look(BASE_YAW, BASE_PITCH)
	await _frames(SETTLE)
	_visor.call(&"wipe_dust")
	var half: int = int(round(float(_visor.get(&"wipe_seconds")) * 60.0 * 0.5))
	await _frames(maxi(half - 1, 0))
	_tiles.append(get_viewport().get_texture().get_image())
	_names.append("dust 1 mid wipe")


func _rain() -> void:
	_planet(NOON, 1.0, 1.0, 0.0)
	_look(BASE_YAW, BASE_PITCH)
	_layers(0.0, 0.0, 0.3)
	await _grab("rain 0.3 noon")
	_layers(0.0, 0.0, 1.0)
	await _grab("rain 1 noon")
	await _frames(30 - SETTLE)
	await _grab("rain 1 noon +0.5 s")
	_planet(MIDNIGHT, 1.0, 1.0, 0.0)
	_layers(0.0, 0.0, 0.3)
	await _grab("rain 0.3 midnight")
	_layers(0.0, 0.0, 1.0)
	await _grab("rain 1 midnight")


func _suit() -> void:
	_planet(NOON, 1.0, 0.0, 1.0)
	_look(BASE_YAW, BASE_PITCH)
	_layers(0.8, 0.0, 0.0)
	# The sky eases toward stage_sky for a couple of seconds.
	await _frames(WARMUP * 2)
	var duration: float = float(_visor.get(&"soft_suit_seconds"))
	var shots: int = 8
	_visor.call(&"play_soft_suit")
	var elapsed: float = 0.0
	var next: int = 0
	var dt: float = 1.0 / 60.0
	while next < shots:
		var mark: float = duration * float(next) / float(shots - 1)
		if elapsed + 0.5 * dt >= mark:
			_tiles.append(get_viewport().get_texture().get_image())
			_names.append("soft suit %.1f s" % elapsed)
			next += 1
			continue
		await RenderingServer.frame_post_draw
		elapsed += dt
	_visor.call(&"set_soft_suit_reached", false)


func _strain() -> void:
	_planet(NOON, 1.0, 0.0, 1.0)
	_look(BASE_YAW, BASE_PITCH)
	_layers(0.0, 0.0, 0.0)
	_visor.set(&"strain", 0.5)
	# A quarter of the pulse apart, so one of the three lands near a peak.
	await _grab("strain 0.5 a")
	await _frames(17)
	await _grab("strain 0.5 b")
	await _frames(17)
	await _grab("strain 0.5 c")
	_visor.set(&"strain", 0.0)
	for b: float in [0.3, 0.6, 0.9]:
		_visor.set(&"blackout", b)
		await _grab("blackout %.1f" % b)
	_visor.set(&"blackout", 0.0)


func _hud_sheet() -> void:
	_hud.process_mode = Node.PROCESS_MODE_INHERIT
	_hud.visible = true
	_planet(MIDNIGHT, 0.0, 0.0, 1.0)
	_look(BASE_YAW, BASE_PITCH)
	_layers(1.0, 0.0, 0.0)
	await _grab("hud frost 1 midnight")
	_planet(NOON, 0.0, 0.0, 1.0)
	await _grab("hud frost 1 noon")
	_planet(NOON, 1.0, 1.0, 0.0)
	_layers(0.0, 1.0, 1.0)
	await _grab("hud rain 1 dust 1")
	_planet(MORNING_SUN, 0.0, 0.0, 1.0)
	_look_at_sun(MORNING_SUN)
	_layers(1.0, 0.0, 0.0)
	await _grab("hud frost 1 at the sun")
	_hud.visible = false
	_hud.process_mode = Node.PROCESS_MODE_DISABLED


func _perf() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var vp: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	_planet(NOON, 1.0, 1.0, 0.0)
	_look(BASE_YAW, BASE_PITCH)
	# Other programs share the GPU, so the cases take turns in short blocks and the report leans on
	# the low end of each case's frame times, where the least outside work landed.
	var cases: Array[String] = ["off", "glass", "heavy", "heavy flat", "heavy strain"]
	var samples: Dictionary = {}
	for c: String in cases:
		samples[c] = PackedFloat64Array()
	for block: int in range(8):
		for c: String in cases:
			_visor.set(&"enabled", c != "off")
			_visor.set(&"refraction", 0.0 if c == "heavy flat" else 1.0)
			_visor.set(&"strain", 0.75 if c == "heavy strain" else 0.0)
			var heavy: float = 1.0 if c.begins_with("heavy") else 0.0
			_layers(heavy, heavy, heavy)
			await _frames(20)
			var got: PackedFloat64Array = samples[c]
			for i: int in range(60):
				await RenderingServer.frame_post_draw
				got.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
			samples[c] = got
	var size: Vector2i = get_viewport().get_visible_rect().size
	for c: String in cases:
		var got: PackedFloat64Array = samples[c]
		got.sort()
		var n: int = got.size()
		print("PERF %-10s %dx%d gpu_ms min=%.3f p10=%.3f median=%.3f n=%d" % [c, size.x, size.y, got[0], got[n / 10], got[n / 2], n])
	_visor.set(&"enabled", true)
	_visor.set(&"refraction", 1.0)
	_visor.set(&"strain", 0.0)


func _write_sheet(mode: String) -> void:
	var out_dir: String = String(_opts.get("out", ProjectSettings.globalize_path("res://scenes/dev/visor/sheets/tmp")))
	DirAccess.make_dir_recursive_absolute(out_dir)
	var rows: int = int(ceil(float(_tiles.size()) / float(COLS)))
	var sheet: Image = Image.create_empty(COLS * TILE_W, rows * TILE_H, false, Image.FORMAT_RGB8)
	sheet.fill(Color(0.05, 0.05, 0.05))
	for i: int in range(_tiles.size()):
		var img: Image = _tiles[i]
		img.convert(Image.FORMAT_RGB8)
		if _opts.get("frames", "0") == "1":
			img.save_png(out_dir.path_join("%s_%02d.png" % [mode, i]))
		var small: Image = img.duplicate() as Image
		small.resize(TILE_W, TILE_H, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(small, Rect2i(0, 0, TILE_W, TILE_H), Vector2i((i % COLS) * TILE_W, (i / COLS) * TILE_H))
	var path: String = out_dir.path_join("%s.png" % mode)
	sheet.save_png(path)
	print("SHEET %s  %s" % [path, " | ".join(_names)])
