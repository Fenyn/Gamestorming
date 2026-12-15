## The night frost against the ground at midnight, from the light check's view
## (scenes/dev/light/light_check.gd: its camera, frost 1, heat 210 K, no rain, no lamp, no HUD),
## with the visor off and on. Light is mean linear luminance (Rec. 709) as the light check reads it.
##   & $godot --path advance-party --position -4000,-4000 --resolution 1920x1080 --fixed-fps 60 res://scenes/dev/visor/night_frost_check.tscn -- --out=r14
## Options: --pressure=0.6,2.0 (kPa, one frame pair each)
## Prints NIGHT lines and saves night_<kPa>_off.png and night_<kPa>_on.png under sheets/<out>/.
extends Node

const AtmoGlobals = preload("res://scripts/world/atmo_globals.gd")

const SHEETS: String = "res://scenes/dev/visor/sheets/"
const PLANET_JSON: String = "res://data/planet.json"
const FREE: Dictionary = {"free_build": true, "free_power": true, "all_unlocked": true}
# The light check's view and rows.
const EYE: float = 1.7
const CAMERA_XZ: Vector2 = Vector2(-15.0, 25.0)
const TARGET_XZ: Vector2 = Vector2(-14.0, -10.0)
const PITCH_DEG: float = -4.0
const FOV: float = 70.0
const DRILL_CELL: Vector2i = Vector2i(-42, -22)
const SMELTER_CELL: Vector2i = Vector2i(-12, -2)
const GROUND_ROWS: Vector2 = Vector2(0.68, 0.96)
const SKY_ROWS: Vector2 = Vector2(0.02, 0.14)
const MIDNIGHT: float = 5.0 / 6.0
## A pixel counts as fern where the visor lifts it by more than this.
const FERN_LIFT: float = 0.004

var _opts: Dictionary = {}
var _planet: Dictionary = {}
var _dir: String = ""

@onready var _world: Node3D = $World
@onready var _visor: Control = $World/UI/Visor


func _enter_tree() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	var world: Node = get_node("World")
	world.set(&"manage_mouse", false)
	world.get_node("Player").set(&"capture_mouse_when_enabled", false)
	world.get_node("UI/Hud").set(&"manage_mouse", false)
	Game.autosave_seconds = 0.0
	Game.save_path = "user://visor_night_check_save.bin"


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			var eq: int = arg.find("=")
			_opts[arg.substr(2, eq - 2)] = arg.substr(eq + 1)
	_dir = ProjectSettings.globalize_path(SHEETS + str(_opts.get("out", "r14")) + "/")
	DirAccess.make_dir_recursive_absolute(_dir)
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	_planet = JSON.parse_string(FileAccess.get_file_as_string(PLANET_JSON))
	_run.call_deferred()


func _run() -> void:
	Game.paused = true
	Game.new_game(FREE)
	await _frames(5)
	Game.send(Cmd.place(&"drill", DRILL_CELL, 0))
	Game.send(Cmd.place(&"smelter", SMELTER_CELL, 0))
	_world.get_node("PlanetView").set_process(false)
	(_world.get_node("UI/Hud") as CanvasItem).visible = false
	(_world.get_node("Player/Head/Camera3D/Lamp") as SpotLight3D).visible = false
	var cam: Camera3D = Camera3D.new()
	cam.fov = FOV
	cam.far = 4000.0
	add_child(cam)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var pos: Vector3 = Vector3(CAMERA_XZ.x, _ground_at(CAMERA_XZ.x, CAMERA_XZ.y) + EYE, CAMERA_XZ.y)
	var flat: Vector3 = Vector3(TARGET_XZ.x - CAMERA_XZ.x, 0.0, TARGET_XZ.y - CAMERA_XZ.y).normalized()
	var pitch: float = deg_to_rad(PITCH_DEG)
	cam.look_at_from_position(pos, pos + flat * cos(pitch) + Vector3.UP * sin(pitch), Vector3.UP)
	cam.current = true
	for p: String in str(_opts.get("pressure", "0.6,2.0")).split(","):
		await _pair(float(p))
	get_tree().quit()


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


## The light check's stage rule: a stage is on where its readings meet every condition.
func _stage_on(id: String, pressure: float) -> bool:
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


func _set_midnight(pressure: float) -> void:
	AtmoGlobals.set_value(&"day_time", MIDNIGHT)
	AtmoGlobals.set_value(&"sun_factor", 0.0)
	AtmoGlobals.set_value(&"planet_pressure", pressure)
	AtmoGlobals.set_value(&"stage_sky", 1.0 if _stage_on("blue_sky", pressure) else 0.0)
	AtmoGlobals.set_value(&"planet_heat", 210.0)
	AtmoGlobals.set_value(&"planet_humidity", 0.0)
	AtmoGlobals.set_value(&"planet_frost", 1.0)
	AtmoGlobals.set_value(&"planet_wetness", 0.0)
	AtmoGlobals.set_value(&"planet_growth", 0.0)
	AtmoGlobals.set_value(&"pond_level", 0.0)
	AtmoGlobals.set_value(&"stage_clouds", 1.0 if _stage_on("clouds", pressure) else 0.0)
	AtmoGlobals.set_value(&"stage_thaw", 0.0)
	AtmoGlobals.set_value(&"stage_rain", 0.0)


func _grab(file_name: String) -> Image:
	await _frames(40)
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.save_png(_dir + file_name)
	return img


func _luma(c: Color) -> float:
	var l: Color = c.srgb_to_linear()
	return 0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b


func _mean_rows(img: Image, rows: Vector2) -> float:
	var sum: float = 0.0
	var n: int = 0
	for y: int in range(int(rows.x * float(img.get_height())), int(rows.y * float(img.get_height())), 6):
		for x: int in range(0, img.get_width(), 6):
			sum += _luma(img.get_pixel(x, y))
			n += 1
	return sum / float(maxi(n, 1))


func _pair(pressure: float) -> void:
	_set_midnight(pressure)
	_visor.set(&"enabled", false)
	var off: Image = await _grab("night_%.1f_off.png" % pressure)
	_visor.set(&"enabled", true)
	var on: Image = await _grab("night_%.1f_on.png" % pressure)
	var ground: float = _mean_rows(off, GROUND_ROWS)
	print("NIGHT %.1f kPa frost %.2f | ground off %.4f on %.4f | sky off %.4f on %.4f" % [pressure, float(_visor.call(&"frost_amount")), ground, _mean_rows(on, GROUND_ROWS), _mean_rows(off, SKY_ROWS), _mean_rows(on, SKY_ROWS)])
	var ferns: PackedFloat32Array = PackedFloat32Array()
	var ground_ferns: PackedFloat32Array = PackedFloat32Array()
	var top_off: float = 0.0
	var n: int = 0
	var lo: int = int(GROUND_ROWS.x * float(off.get_height()))
	var hi: int = int(GROUND_ROWS.y * float(off.get_height()))
	for y: int in range(0, off.get_height(), 2):
		for x: int in range(0, off.get_width(), 2):
			var a: float = _luma(off.get_pixel(x, y))
			var b: float = _luma(on.get_pixel(x, y))
			top_off = maxf(top_off, a)
			n += 1
			if b - a > FERN_LIFT:
				ferns.append(b)
				if y >= lo and y < hi:
					ground_ferns.append(b)
	print("NIGHT %.1f kPa brightest without the visor %.4f" % [pressure, top_off])
	_print_ferns("all ferns", pressure, ferns, n, ground)
	_print_ferns("ferns over the ground rows", pressure, ground_ferns, n, ground)


func _print_ferns(what: String, pressure: float, list: PackedFloat32Array, total: int, ground: float) -> void:
	if list.is_empty():
		print("NIGHT %.1f kPa %s: none" % [pressure, what])
		return
	list.sort()
	var sum: float = 0.0
	for l: float in list:
		sum += l
	var count: int = list.size()
	var mean: float = sum / float(count)
	var p90: float = list[int(float(count - 1) * 0.9)]
	print("NIGHT %.1f kPa %s: %.1f%% of the frame, mean %.4f p90 %.4f max %.4f | mean %.2fx ground, p90 %.2fx" % [pressure, what, 100.0 * float(count) / float(total), mean, p90, list[count - 1], mean / ground, p90 / ground])
