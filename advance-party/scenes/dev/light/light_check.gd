# Ground and sky light in the real world scene, before and after Blue sky, from one fixed view
# that holds the lander, a placed smelter, a drill on the iron deposit and the iron patch. The
# check drives the shader globals itself with PlanetView stopped, so only the air changes between
# columns: frost 1, heat 210 K, no rain, no lamp, no HUD. Blue sky and Clouds are on where the
# pressure alone would have reached them (Clouds by 6.3 kPa).
#
#   Godot --path advance-party --position -4000,-4000 --resolution 1920x1080 --fixed-fps 60 \
#       res://scenes/dev/light/light_check.tscn -- --mode=table
#
# Modes
#   table  mean linear luminance of the ground and the sky at each sun factor and pressure
#   curve  ground luminance every 15 s across dusk into night and night into dawn
#   sheet  before and after Blue sky at four sun factors, six frames from dusk into night, and
#          night with the lamp off and on. <out>/light_sheet.png
#   check  noon shade in the east gap at 0.6 kPa against lit ground, and the midnight ground;
#          ends LIGHT CHECK: PASS or FAIL and exits 1 on a fail
#   shade  the thin-air noon shade before (skylight_thin_high 0) and after, as numbers and as
#          <out>/shade_sheet.png
# Options
#   --out=<dir>  --scale=0.245  --cols=4  --settle=40  --atmo.<export>=<float>
#   probe mode: --t=<day_time,...> --p=<kPa>, and --sf=<sun_factor> --clouds=<0..1> to override
extends Node

const AtmoGlobals = preload("res://scripts/world/atmo_globals.gd")

const PLANET_JSON: String = "res://data/planet.json"
const FREE: Dictionary = {"free_build": true, "free_power": true, "all_unlocked": true}
const MAX_SHEET_PX: int = 1900
const EYE: float = 1.7
const CAMERA_XZ: Vector2 = Vector2(-15.0, 25.0)
const TARGET_XZ: Vector2 = Vector2(-14.0, -10.0)
const PITCH_DEG: float = -4.0
const FOV: float = 70.0
# From data/map.json and play_check: a drill on the iron deposit, a smelter on free floor.
const DRILL_CELL: Vector2i = Vector2i(-42, -22)
const SMELTER_CELL: Vector2i = Vector2i(-12, -2)
const PRESSURES: Array[float] = [0.6, 2.0, 6.3, 20.0]
const SUN_FACTORS: Array[float] = [0.05, 0.1, 0.2, 0.4, 1.0]
const SHEET_FACTORS: Array[float] = [0.05, 0.1, 0.2, 0.4]
# Screen rows, as shares of the height, averaged for the ground and for the sky.
const GROUND_ROWS: Vector2 = Vector2(0.68, 0.96)
const SKY_ROWS: Vector2 = Vector2(0.02, 0.14)
# The ui shot lander_prompt_0: the east gap from beside the lander at day tick 5300 of day 1,
# where the south wall of the gap and the spire gate_south shade the gap floor.
const GAP_EYE: Vector3 = Vector3(0.5, 1.7, 8.0)
const GAP_FOV: float = 75.0
const GAP_T: float = 5300.0 / 14400.0
# A point on that shadow at 1920x1080; the close view stands this far short of it, at eye height.
const BAND_PX: Vector2 = Vector2(930.0, 535.0)
const BAND_BACK: float = 25.0
const BAND_FOV: float = 50.0
# Sun about 15 degrees up on the first morning.
const DAWN_T: float = 0.075
# Acceptance: noon shade in thin air against lit ground, and the midnight ground level.
const SHADE_RANGE: Vector2 = Vector2(0.05, 0.10)
const NIGHT_GROUND: float = 0.037
const NIGHT_TOL: float = 0.002
# The lander and two white machines beside it, shot from 14 m south (sunlit) and north (shaded).
const LANDER_XZ: Vector2 = Vector2(0.5, 0.5)
const LANDER_BACK: float = 14.0
const LANDER_FOV: float = 60.0
const WHITE_MACHINES: Array = [[&"smelter", Vector2i(5, -1)], [&"lab", Vector2i(-8, -2)]]

var _opts: Dictionary = {}
var _planet: Dictionary = {}
var _day_seconds: float = 720.0
var _ramp_seconds: float = 30.0
var _light_fraction: float = 2.0 / 3.0
var _cam: Camera3D = null
var _label: Label = null
var _lamp: SpotLight3D = null
var _tiles: Array[Image] = []
var _exit_code: int = 0

@onready var _world: Node3D = $World


func _enter_tree() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_position(Vector2i(-4000, -4000))
	var world: Node = get_node("World")
	world.set(&"manage_mouse", false)
	world.get_node("Player").set(&"capture_mouse_when_enabled", false)
	world.get_node("UI/Hud").set(&"manage_mouse", false)
	Game.autosave_seconds = 0.0
	Game.save_path = "user://light_check_save.bin"


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			var eq: int = arg.find("=")
			_opts[arg.substr(2, eq - 2)] = arg.substr(eq + 1)
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	_planet = JSON.parse_string(FileAccess.get_file_as_string(PLANET_JSON))
	var day: Dictionary = _planet["day"]
	_day_seconds = float(day["seconds"])
	_ramp_seconds = float(day["ramp_seconds"])
	_light_fraction = float(day["light_seconds"]) / _day_seconds
	var atmo: Node = _world.get_node("Atmosphere")
	for key: String in _opts.keys():
		if key.begins_with("atmo."):
			atmo.set(StringName(key.substr(5)), float(_opts[key]))
	_run.call_deferred()


func _run() -> void:
	Game.paused = true
	Game.new_game(FREE)
	await _frames(5)
	for placed: Array in [[&"drill", DRILL_CELL], [&"smelter", SMELTER_CELL]]:
		var r: Dictionary = Game.send(Cmd.place(placed[0], placed[1], 0))
		print("PLACE %s at %s: %s" % [str(placed[0]), str(placed[1]), str(r.get("ok", false)) if bool(r.get("ok", false)) else str(r.get("error", ""))])
	_world.get_node("PlanetView").set_process(false)
	(_world.get_node("UI") as CanvasLayer).visible = false
	_lamp = _world.get_node("Player/Head/Camera3D/Lamp") as SpotLight3D
	_lamp.visible = false
	_cam = Camera3D.new()
	_cam.far = 4000.0
	add_child(_cam)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_lander_view()
	_cam.current = true
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)
	_label = Label.new()
	_label.position = Vector2(12.0, 8.0)
	_label.add_theme_font_size_override(&"font_size", 34)
	_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_label.add_theme_constant_override(&"outline_size", 8)
	layer.add_child(_label)
	_set_planet(0.3333, 0.6)
	await _frames(60)
	match String(_opts.get("mode", "table")):
		"table":
			await _table()
		"curve":
			await _curve()
		"sheet":
			await _sheet()
		"probe":
			for ts: String in String(_opts.get("t", "0.0417")).split(","):
				var m: Vector2 = await _measure(float(ts), float(_opts.get("p", "0.6")))
				print("PROBE_LUMA t %s ground %.4f sky %.4f" % [ts, m.x, m.y])
		"check":
			await _check()
		"shade":
			await _shade_sheet()
	get_tree().quit(_exit_code)


## The fixed view of the lander, the smelter, the drill and the iron patch.
func _lander_view() -> void:
	var g: float = _ground_at(CAMERA_XZ.x, CAMERA_XZ.y)
	var pos: Vector3 = Vector3(CAMERA_XZ.x, g + EYE, CAMERA_XZ.y)
	var flat: Vector3 = Vector3(TARGET_XZ.x - CAMERA_XZ.x, 0.0, TARGET_XZ.y - CAMERA_XZ.y).normalized()
	var pitch: float = deg_to_rad(PITCH_DEG)
	_cam.fov = FOV
	_cam.look_at_from_position(pos, pos + flat * cos(pitch) + Vector3.UP * sin(pitch), Vector3.UP)


func _aim(pos: Vector3, target: Vector3, fov: float) -> void:
	_cam.fov = fov
	_cam.look_at_from_position(pos, target, Vector3.UP)


func _frames(n: int) -> void:
	for i: int in range(n):
		await RenderingServer.frame_post_draw


func _ground_at(x: float, z: float) -> float:
	var space: PhysicsDirectSpaceState3D = _world.get_world_3d().direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(x, 400.0, z), Vector3(x, -50.0, z), 1)
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return 0.0
	var p: Vector3 = hit["position"]
	return p.y


func _sun_factor(t: float) -> float:
	var u: float = fposmod(t, 1.0)
	if u >= _light_fraction:
		return 0.0
	var ramp: float = _ramp_seconds / _day_seconds
	return clampf(minf(u, _light_fraction - u) / ramp, 0.0, 1.0)


## The day_time on the dawn ramp with this sun factor.
func _dawn_time(factor: float) -> float:
	return factor * _ramp_seconds / _day_seconds


## Stage on or off at this pressure with no heat from machines, by the heat and stage rules in
## planet.json, so the columns show the sky the game would show there.
func _stage_reached(id: String, pressure: float) -> bool:
	var heat_rule: Dictionary = _planet["heat"]
	var heat: float = float(heat_rule["base_k"]) + float(heat_rule["k_per_doubling"]) * log(pressure / float(heat_rule["reference_kpa"])) / log(2.0)
	var stages: Array = _planet["stages"]
	for s: Dictionary in stages:
		if String(s["id"]) != id:
			continue
		var conds: Array = s["when"]
		for c: Dictionary in conds:
			var v: float = heat if String(c["reading"]) == "heat" else pressure
			if c.has("at_least") and v < float(c["at_least"]):
				return false
			if c.has("above") and v <= float(c["above"]):
				return false
		return true
	return false


func _set_planet(t: float, pressure: float) -> void:
	AtmoGlobals.set_value(&"day_time", fposmod(t, 1.0))
	AtmoGlobals.set_value(&"sun_factor", float(_opts.get("sf", str(_sun_factor(t)))))
	AtmoGlobals.set_value(&"planet_pressure", pressure)
	AtmoGlobals.set_value(&"stage_sky", 1.0 if _stage_reached("blue_sky", pressure) else 0.0)
	AtmoGlobals.set_value(&"planet_heat", 210.0)
	AtmoGlobals.set_value(&"planet_humidity", 0.0)
	AtmoGlobals.set_value(&"planet_frost", 1.0)
	AtmoGlobals.set_value(&"planet_wetness", 0.0)
	AtmoGlobals.set_value(&"planet_growth", 0.0)
	AtmoGlobals.set_value(&"pond_level", 0.0)
	var clouds: float = 1.0 if _stage_reached("clouds", pressure) else 0.0
	AtmoGlobals.set_value(&"stage_clouds", float(_opts.get("clouds", str(clouds))))
	AtmoGlobals.set_value(&"stage_thaw", 0.0)
	AtmoGlobals.set_value(&"stage_rain", 0.0)


## Mean linear luminance of the rows between `rows.x` and `rows.y` of the frame.
func _mean_luma(img: Image, rows: Vector2) -> float:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var sum: float = 0.0
	var n: int = 0
	for y: int in range(int(rows.x * float(h)), int(rows.y * float(h)), 6):
		for x: int in range(0, w, 6):
			var c: Color = img.get_pixel(x, y).srgb_to_linear()
			sum += 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			n += 1
	return sum / float(maxi(n, 1))


func _measure(t: float, pressure: float) -> Vector2:
	_set_planet(t, pressure)
	var shown: bool = _label.visible
	_label.visible = false
	await _frames(int(_opts.get("settle", "40")))
	var img: Image = get_viewport().get_texture().get_image()
	_label.visible = shown
	if _opts.get("debug", "0") == "1":
		var atmo: Node = _world.get_node("Atmosphere")
		var env: Environment = (atmo.get_node("WorldEnvironment") as WorldEnvironment).environment
		var sun: DirectionalLight3D = atmo.get_node("Sun") as DirectionalLight3D
		var share: float = env.ambient_light_sky_contribution
		print("PROBE t %.4f p %.1f | sun %.3f vis %s | flat %.3f %s share %.2f | exp %.3f | fog %.4f vol %.4f" % [t, pressure, sun.light_energy, str(sun.visible), env.ambient_light_energy * (1.0 - share), str(env.ambient_light_color), share, env.tonemap_exposure, env.fog_density, env.volumetric_fog_density])
	return Vector2(_mean_luma(img, GROUND_ROWS), _mean_luma(img, SKY_ROWS))


func _table() -> void:
	_label.visible = false
	for f: float in SUN_FACTORS:
		var times: Array[float] = [_dawn_time(f)]
		if f >= 1.0:
			times.append(1.0 / 3.0)
		for t: float in times:
			var cells: PackedStringArray = PackedStringArray()
			for p: float in PRESSURES:
				var m: Vector2 = await _measure(t, p)
				cells.append("%.4f / %.4f" % [m.x, m.y])
			print("TABLE sun %.2f t %.4f | %s" % [f, t, " | ".join(cells)])


func _curve() -> void:
	_label.visible = false
	var p: float = float(_opts.get("pressure", "2.0"))
	var step: float = 15.0 / _day_seconds
	for span: Vector2 in [Vector2(_light_fraction - 0.03, _light_fraction + 0.09), Vector2(0.94, 1.03)]:
		var t: float = span.x
		var line: PackedStringArray = PackedStringArray()
		while t <= span.y + 1e-6:
			var m: Vector2 = await _measure(t, p)
			line.append("%.4f:%.4f" % [fposmod(t, 1.0), m.x])
			t += step
		print("CURVE p %.1f | %s" % [p, " ".join(line)])


func _grab(text: String, t: float, pressure: float) -> void:
	_label.text = text
	_set_planet(t, pressure)
	await _frames(int(_opts.get("settle", "40")))
	var img: Image = get_viewport().get_texture().get_image()
	print("TILE %s ground %.4f sky %.4f" % [text, _mean_luma(img, GROUND_ROWS), _mean_luma(img, SKY_ROWS)])
	_tiles.append(img)


func _sheet() -> void:
	for f: float in SHEET_FACTORS:
		await _grab("sun %.2f  0.6 kPa" % f, _dawn_time(f), 0.6)
		await _grab("sun %.2f  2.0 kPa" % f, _dawn_time(f), 2.0)
	var dusk: Array[float] = [_light_fraction - _dawn_time(0.4), _light_fraction - _dawn_time(0.1), _light_fraction, _light_fraction + 0.02, _light_fraction + 0.05, _light_fraction + 0.1]
	for t: float in dusk:
		var after: float = (t - _light_fraction) * _day_seconds
		await _grab("dusk %+.0f s  sun %.2f  2.0 kPa" % [after, _sun_factor(t)], t, 2.0)
	var night: float = 5.0 / 6.0
	await _grab("midnight  2.0 kPa  lamp off", night, 2.0)
	_lamp.visible = true
	_lamp.global_transform = _cam.global_transform
	await _grab("midnight  2.0 kPa  lamp on", night, 2.0)
	_lamp.visible = false
	_write_sheet("light_sheet.png")


func _grab_frame() -> Image:
	await _frames(int(_opts.get("settle", "40")))
	return get_viewport().get_texture().get_image()


## The close view of the gap's shadow: [eye, target]. A ray through BAND_PX of the gap view finds
## the shadowed floor, and the eye stands BAND_BACK m short of it along the sight line.
func _band_view() -> Array:
	_aim(GAP_EYE, GAP_EYE + Vector3.RIGHT, GAP_FOV)
	var at: Vector2 = BAND_PX * get_viewport().get_visible_rect().size / Vector2(1920.0, 1080.0)
	var from: Vector3 = _cam.project_ray_origin(at)
	var space: PhysicsDirectSpaceState3D = _world.get_world_3d().direct_space_state
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + _cam.project_ray_normal(at) * 1500.0, 1))
	if hit.is_empty():
		push_error("light_check: no ground under the shadow band point")
		return [GAP_EYE, GAP_EYE + Vector3.RIGHT]
	var mid: Vector3 = hit["position"]
	var sight: Vector2 = Vector2(mid.x - GAP_EYE.x, mid.z - GAP_EYE.z).normalized()
	var back: Vector2 = Vector2(mid.x, mid.z) - sight * BAND_BACK
	print("BAND point (%.1f, %.2f, %.1f), close view from (%.1f, %.1f)" % [mid.x, mid.y, mid.z, back.x, back.y])
	return [Vector3(back.x, _ground_at(back.x, back.y) + EYE, back.y), mid]


## Over the pixels of the close view that the sun's shadow darkens by more than half: the median
## and 90th percentile of on-screen linear light there against the same pixel with sun shadows off.
func _shade_ratio(t: float, pressure: float, view: Array) -> Vector2:
	_aim(view[0] as Vector3, view[1] as Vector3, BAND_FOV)
	_set_planet(t, pressure)
	_label.visible = false
	var shaded: Image = await _grab_frame()
	var sun: DirectionalLight3D = _world.get_node("Atmosphere/Sun") as DirectionalLight3D
	sun.shadow_enabled = false
	var open: Image = await _grab_frame()
	sun.shadow_enabled = true
	_label.visible = true
	var ratios: Array[float] = []
	for y: int in range(0, shaded.get_height(), 3):
		for x: int in range(0, shaded.get_width(), 3):
			var lit: float = open.get_pixel(x, y).srgb_to_linear().get_luminance()
			var dark: float = shaded.get_pixel(x, y).srgb_to_linear().get_luminance()
			if lit > 0.05 and dark < lit * 0.5:
				ratios.append(dark / lit)
	if ratios.is_empty():
		return Vector2(-1.0, -1.0)
	ratios.sort()
	return Vector2(ratios[ratios.size() / 2], ratios[ratios.size() * 9 / 10])


## Share of pixels in the middle of the frame with a channel at 0.98 or more, and the 99.5th
## percentile of their linear luminance.
func _white_stats(img: Image) -> Vector2:
	var lum: Array[float] = []
	var clipped: int = 0
	for y: int in range(int(0.2 * img.get_height()), int(0.8 * img.get_height()), 2):
		for x: int in range(0, img.get_width(), 2):
			var c: Color = img.get_pixel(x, y)
			if maxf(c.r, maxf(c.g, c.b)) >= 0.98:
				clipped += 1
			lum.append(c.srgb_to_linear().get_luminance())
	lum.sort()
	return Vector2(float(clipped) / float(maxi(lum.size(), 1)), lum[mini(lum.size() * 995 / 1000, lum.size() - 1)])


## Items 1 and 2 of the thin-air shade fix: noon shade in the gap at 0.6 kPa within SHADE_RANGE
## of lit ground, and midnight ground at NIGHT_GROUND.
func _check() -> void:
	var view: Array = _band_view()
	var noon: Vector2 = await _shade_ratio(GAP_T, 0.6, view)
	_lander_view()
	var night_thin: Vector2 = await _measure(5.0 / 6.0, 0.6)
	var night_air: Vector2 = await _measure(5.0 / 6.0, 2.0)
	var ok_shade: bool = noon.x >= SHADE_RANGE.x and noon.x <= SHADE_RANGE.y
	var ok_night: bool = absf(night_thin.x - NIGHT_GROUND) <= NIGHT_TOL and absf(night_air.x - NIGHT_GROUND) <= NIGHT_TOL
	print("%s  noon shade in thin air %.3f of lit (90th %.3f), want %.2f to %.2f" % ["PASS" if ok_shade else "FAIL", noon.x, noon.y, SHADE_RANGE.x, SHADE_RANGE.y])
	print("%s  midnight ground %.4f at 0.6 kPa, %.4f at 2.0 kPa, want %.3f within %.3f" % ["PASS" if ok_night else "FAIL", night_thin.x, night_air.x, NIGHT_GROUND, NIGHT_TOL])
	_exit_code = 0 if ok_shade and ok_night else 1
	print("LIGHT CHECK: %s" % ("PASS" if _exit_code == 0 else "FAIL"))


## Before (skylight_thin_high 0) and after: the numbers for the thin-air shade fix, then a sheet of
## the gap, the shadow up close, the lander's sunlit and shaded sides, dawn, midnight, and the gap
## and the lander's shaded side after Blue sky. <out>/shade_sheet.png
func _shade_sheet() -> void:
	for placed: Array in WHITE_MACHINES:
		var r: Dictionary = Game.send(Cmd.place(placed[0], placed[1], 0))
		print("PLACE %s at %s: %s" % [str(placed[0]), str(placed[1]), str(r.get("ok", false)) if bool(r.get("ok", false)) else str(r.get("error", ""))])
	await _frames(5)
	var view: Array = _band_view()
	var atmo: Node = _world.get_node("Atmosphere")
	var after: float = float(atmo.get(&"skylight_thin_high"))
	var look: Vector3 = Vector3(LANDER_XZ.x, _ground_at(LANDER_XZ.x, LANDER_XZ.y) + 2.0, LANDER_XZ.y)
	var south: Vector3 = Vector3(LANDER_XZ.x, _ground_at(LANDER_XZ.x, LANDER_XZ.y + LANDER_BACK) + EYE, LANDER_XZ.y + LANDER_BACK)
	var north: Vector3 = Vector3(LANDER_XZ.x, _ground_at(LANDER_XZ.x, LANDER_XZ.y - LANDER_BACK) + EYE, LANDER_XZ.y - LANDER_BACK)
	for state: Array in [["before", 0.0], ["after", after]]:
		var tag: String = String(state[0])
		atmo.set(&"skylight_thin_high", float(state[1]))
		var noon_thin: Vector2 = await _shade_ratio(GAP_T, 0.6, view)
		var noon_air: Vector2 = await _shade_ratio(GAP_T, 2.0, view)
		var dawn: Vector2 = await _shade_ratio(DAWN_T, 0.6, view)
		_lander_view()
		var g_thin: Vector2 = await _measure(1.0 / 3.0, 0.6)
		var g_air: Vector2 = await _measure(1.0 / 3.0, 2.0)
		var night: Vector2 = await _measure(5.0 / 6.0, 0.6)
		print("SHADE %s | shade/lit at noon: 0.6 kPa %.3f (90th %.3f), 2.0 kPa %.3f (90th %.3f) | dawn 0.6 kPa %.3f (90th %.3f)" % [tag, noon_thin.x, noon_thin.y, noon_air.x, noon_air.y, dawn.x, dawn.y])
		print("SHADE %s | noon ground 0.6 kPa %.4f, 2.0 kPa %.4f | noon sky 0.6 kPa %.4f, 2.0 kPa %.4f | midnight ground %.4f" % [tag, g_thin.x, g_air.x, g_thin.y, g_air.y, night.x])
		_aim(GAP_EYE, GAP_EYE + Vector3.RIGHT, GAP_FOV)
		await _grab("%s  east gap  noon  0.6 kPa" % tag, GAP_T, 0.6)
		_aim(view[0] as Vector3, view[1] as Vector3, BAND_FOV)
		await _grab("%s  gap shadow from 25 m" % tag, GAP_T, 0.6)
		for side: Array in [["sunlit", south], ["shaded", north]]:
			_aim(side[1] as Vector3, look, LANDER_FOV)
			await _grab("%s  lander %s side  noon" % [tag, String(side[0])], GAP_T, 0.6)
			var w: Vector2 = _white_stats(_tiles[_tiles.size() - 1])
			print("WHITE %s %s side | pixels at 0.98 or more %.4f, 99.5th percentile luminance %.3f" % [tag, String(side[0]), w.x, w.y])
		_aim(south, look, LANDER_FOV)
		await _grab("%s  dawn  sun 15 deg" % tag, DAWN_T, 0.6)
		_lander_view()
		await _grab("%s  midnight  0.6 kPa" % tag, 5.0 / 6.0, 0.6)
		_aim(GAP_EYE, GAP_EYE + Vector3.RIGHT, GAP_FOV)
		await _grab("%s  Blue sky noon  east gap" % tag, GAP_T, 2.0)
		_aim(north, look, LANDER_FOV)
		await _grab("%s  Blue sky noon  lander shaded" % tag, GAP_T, 2.0)
		var w_air: Vector2 = _white_stats(_tiles[_tiles.size() - 1])
		print("WHITE %s shaded side after Blue sky | pixels at 0.98 or more %.4f, 99.5th percentile luminance %.3f" % [tag, w_air.x, w_air.y])
	atmo.set(&"skylight_thin_high", after)
	_write_sheet("shade_sheet.png")


func _write_sheet(file_name: String) -> void:
	var out_dir: String = String(_opts.get("out", ProjectSettings.globalize_path("res://scenes/dev/light/sheets/tmp")))
	DirAccess.make_dir_recursive_absolute(out_dir)
	var scale: float = float(_opts.get("scale", "0.245"))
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
			img.save_png(out_dir.path_join("%s_%02d.png" % [file_name.get_basename(), i]))
		var small: Image = img.duplicate() as Image
		small.resize(tw, th, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(small, Rect2i(0, 0, tw, th), Vector2i((i % cols) * tw, (i / cols) * th))
	var path: String = out_dir.path_join(file_name)
	sheet.save_png(path)
	if sheet.get_width() > MAX_SHEET_PX or sheet.get_height() > MAX_SHEET_PX:
		push_warning("light_check: sheet is %dx%d, over %d px" % [sheet.get_width(), sheet.get_height(), MAX_SHEET_PX])
	print("SHEET ", path)
