## Visor frames from the real world (world.tscn with its HUD) for the strain and blackout sheet.
##   & $godot --path advance-party --position -4000,-4000 --resolution 1600x900 --fixed-fps 60 res://scenes/dev/visor/strain_capture.tscn -- --mode=strain --out=r13
## --mode=strain: strain 0, 0.25, 0.5, 0.75 and 1 at noon and at midnight, a rain frame, the night
##   frost and dust frame, six frames across the blackout and the frame for this screen size.
## --mode=size: only the frame for this screen size (run at 1920x1080 and 2560x1080).
## --mode=sheet: builds strain_sheet.png from the frames already saved under sheets/<out>/.
## Prints night light levels with the visor on and off as NIGHT lines.
extends Node

const PlayerScript = preload("res://scripts/player/player.gd")
const SurvivalScript = preload("res://scripts/world/survival_view.gd")

const SHEETS: String = "res://scenes/dev/visor/sheets/"
const CHECK_SAVE: String = "user://visor_check_save.bin"
## world.tscn's spawn, looking past the lander's east side.
const STAND: Vector2 = Vector2(-4.5, 9.0)
const LOOK_AT: Vector3 = Vector3(4.0, 1.6, -2.0)
const STRAINS: Array[float] = [0.0, 0.25, 0.5, 0.75, 1.0]
const SHEET_COLS: int = 6
const TILE_W: int = 313
const SIZES: Array[String] = ["size_1600x900", "size_1920x1080", "size_2560x1080"]

var _opts: Dictionary = {}
var _dir: String = ""

@onready var _player: PlayerScript = $World/Player as PlayerScript
@onready var _head: Node3D = $World/Player/Head
@onready var _world: Node3D = $World
@onready var _visor: Control = $World/UI/Visor
@onready var _survival: SurvivalScript = $World/SurvivalView as SurvivalScript


func _enter_tree() -> void:
	get_node("World").set(&"manage_mouse", false)
	get_node("World/Player").set(&"capture_mouse_when_enabled", false)
	get_node("World/UI/Hud").set(&"manage_mouse", false)
	Game.autosave_seconds = 0.0
	Game.save_path = CHECK_SAVE


func _ready() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			var eq: int = arg.find("=")
			_opts[arg.substr(2, eq - 2)] = arg.substr(eq + 1)
	_dir = ProjectSettings.globalize_path(SHEETS + str(_opts.get("out", "r13")) + "/")
	DirAccess.make_dir_recursive_absolute(_dir)
	_run.call_deferred()


func _run() -> void:
	await _frames(10)
	match str(_opts.get("mode", "strain")):
		"strain":
			await _strain_frames()
			await _size_frame()
		"size":
			await _size_frame()
		"sheet":
			_sheet()
	get_tree().quit()


func _frames(count: int) -> void:
	for i: int in range(count):
		await get_tree().process_frame


func _ground(x: float, z: float) -> float:
	var space: PhysicsDirectSpaceState3D = _world.get_world_3d().direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(x, 400.0, z), Vector3(x, -50.0, z), 1)
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return 0.0
	var p: Vector3 = hit["position"]
	return p.y


func _view() -> void:
	_player.global_position = Vector3(STAND.x, _ground(STAND.x, STAND.y) + 0.05, STAND.y)
	_player.velocity = Vector3.ZERO
	await _frames(10)
	var d: Vector3 = LOOK_AT - _head.global_position
	_player.set_look(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
	await _frames(3)


func _step_to(day_tick: int) -> void:
	var clock: Dictionary = Game.sim.time_of_day()
	var day_ticks: int = clock["day_ticks"]
	Game.step(posmod(day_tick - int(clock["day_tick"]), day_ticks))


func _noon() -> int:
	return Game.data.planet.light_ticks / 2


func _midnight() -> int:
	return (Game.data.planet.light_ticks + Game.data.planet.day_ticks) / 2


func _air_ticks() -> int:
	var air: Dictionary = Game.sim.meters()["air"]
	return roundi(float(air["seconds"]) * GameData.TICKS_PER_SECOND)


func _grab(file_name: String) -> Image:
	await _frames(20)
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var err: int = img.save_png(_dir + file_name + ".png")
	print("FRAME %s %dx%d strain %.3f blackout %.3f err=%d" % [file_name, img.get_width(), img.get_height(), float(_visor.get(&"strain")), float(_visor.get(&"blackout")), err])
	return img


## Paused at `day_tick` with air run out and the blackout count at 0: strain 0, about to rise.
func _air_out_at(day_tick: int) -> void:
	Game.paused = true
	Game.send(Cmd.set_survival(false, false, false))
	_step_to(day_tick - _air_ticks())
	await _view()
	Game.send(Cmd.set_survival(true, false, false))
	Game.step(_air_ticks())


## Strain frames at `day_tick` named `<label>_s000` and so on. Leaves the count one tick short of
## the blackout.
func _strain_row(day_tick: int, label: String) -> void:
	await _air_out_at(day_tick)
	var bt: int = Game.sim.data.rules.blackout_ticks
	var done: int = 0
	for s: float in STRAINS:
		var count: int = mini(roundi(float(bt) * s), bt - 1)
		Game.step(count - done)
		done = count
		await _grab("%s_s%03d" % [label, roundi(s * 100.0)])


func _strain_frames() -> void:
	Game.new_game()
	await _frames(3)
	await _strain_row(_noon(), "noon")
	# Rain at strain 0.75, from the test values.
	var bt: int = Game.sim.data.rules.blackout_ticks
	Game.paused = true
	_visor.set(&"use_sim", false)
	_visor.set(&"test_frost", 0.0)
	_visor.set(&"test_rain", 0.7)
	_visor.set(&"strain", 0.75)
	_survival.process_mode = Node.PROCESS_MODE_DISABLED
	await _grab("noon_rain_s075")
	_survival.process_mode = Node.PROCESS_MODE_INHERIT
	_visor.set(&"test_rain", 0.0)
	_visor.set(&"use_sim", true)
	await _frames(3)
	print("count before the close %d of %d" % [int(roundi(float(Game.sim.blackout_share()) * float(bt))), bt])

	Game.paused = false
	var marks: Array[String] = ["close_33", "close_67", "hold", "open_75", "open_45", "open_15"]
	for mark: String in marks:
		for f: int in range(900):
			var black: float = float(_visor.get(&"blackout"))
			var phase: int = _survival.phase
			if mark == "close_33" and phase == SurvivalScript.Phase.CLOSING and black >= 0.33:
				break
			if mark == "close_67" and phase == SurvivalScript.Phase.CLOSING and black >= 0.67:
				break
			if mark == "hold" and phase == SurvivalScript.Phase.HOLDING:
				break
			if mark == "open_75" and phase == SurvivalScript.Phase.OPENING and black <= 0.75:
				break
			if mark == "open_45" and phase == SurvivalScript.Phase.OPENING and black <= 0.45:
				break
			if mark == "open_15" and phase == SurvivalScript.Phase.OPENING and black <= 0.15:
				break
			await _frames(1)
		# No settling frames here: the close and the wake move on every frame.
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.save_png(_dir + "blackout_" + mark + ".png")
		print("FRAME blackout_%s strain %.3f blackout %.3f haze %.3f" % [mark, float(_visor.get(&"strain")), float(_visor.get(&"blackout")), _haze()])
	for f: int in range(600):
		if _survival.phase == SurvivalScript.Phase.NONE:
			break
		await _frames(1)

	await _air_out_at(_midnight())
	_visor.set(&"enabled", false)
	var bare: Image = await _grab("night_visor_off")
	_visor.set(&"enabled", true)
	var lit: Image = await _grab("night_visor_on")
	_night_levels(bare, lit, "frost from the sim %.3f" % float(_visor.call(&"frost_amount")))
	var frost_now: float = float(_visor.call(&"frost_amount"))
	_visor.set(&"use_sim", false)
	_visor.set(&"test_frost", frost_now)
	_visor.set(&"test_dust", 0.8)
	var dusty: Image = await _grab("night_frost_dust")
	_night_levels(bare, dusty, "frost %.3f and dust 0.8" % frost_now)
	_visor.set(&"test_frost", 0.0)
	_visor.set(&"test_dust", 0.0)
	_visor.set(&"use_sim", true)
	await _strain_row(_midnight(), "night")


func _haze() -> float:
	var mat: ShaderMaterial = (_visor.get_node(^"Glass") as ColorRect).material as ShaderMaterial
	return float(mat.get_shader_parameter(&"haze_blur"))


## Noon, full frost and heavy dust from the test values, no strain: the seam and HUD check.
func _size_frame() -> void:
	if Game.sim == null or _opts.get("mode", "") == "size":
		Game.new_game()
		await _frames(3)
	Game.paused = true
	Game.send(Cmd.set_survival(false, false, false))
	_step_to(_noon())
	await _view()
	_visor.set(&"use_sim", false)
	_visor.set(&"test_frost", 1.0)
	_visor.set(&"test_dust", 0.8)
	var size: Vector2i = get_window().size
	await _grab("size_%dx%d" % [size.x, size.y])


## Mean, 99th percentile and top light (Rec. 601 luma, 0 to 1) of `img` inside `r`.
func _levels(img: Image, r: Rect2i) -> Vector3:
	var lums: PackedFloat32Array = PackedFloat32Array()
	var total: float = 0.0
	for y: int in range(r.position.y, r.end.y, 2):
		for x: int in range(r.position.x, r.end.x, 2):
			var c: Color = img.get_pixel(x, y)
			var l: float = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
			lums.append(l)
			total += l
	lums.sort()
	var n: int = lums.size()
	return Vector3(total / float(n), lums[int(float(n - 1) * 0.99)], lums[n - 1])


func _night_levels(bare: Image, lit: Image, what: String) -> void:
	var w: int = bare.get_width()
	var h: int = bare.get_height()
	var regions: Dictionary = {
		"frame": Rect2i(0, 0, w, h),
		"top left corner": Rect2i(0, 0, w / 5, h / 4),
		"bottom right corner": Rect2i(w * 4 / 5, h * 3 / 4, w / 5, h / 4),
		"bottom band": Rect2i(0, h * 3 / 4, w, h / 4),
		"centre": Rect2i(w * 2 / 5, h * 2 / 5, w / 5, h / 5),
	}
	print("NIGHT %s" % what)
	for key: String in regions:
		var r: Rect2i = regions[key]
		var off: Vector3 = _levels(bare, r)
		var on: Vector3 = _levels(lit, r)
		print("NIGHT   %-20s off mean %.3f p99 %.3f max %.3f | on mean %.3f p99 %.3f max %.3f" % [key, off.x, off.y, off.z, on.x, on.y, on.z])


func _load(file_name: String) -> Image:
	var img: Image = Image.load_from_file(_dir + file_name + ".png")
	if img == null:
		print("missing %s" % file_name)
	return img


func _sheet() -> void:
	var rows: Array[Array] = [
		["noon_s000", "noon_s025", "noon_s050", "noon_s075", "noon_s100", "noon_rain_s075"],
		["night_s000", "night_s025", "night_s050", "night_s075", "night_s100", "night_frost_dust"],
		["blackout_close_33", "blackout_close_67", "blackout_hold", "blackout_open_75", "blackout_open_45", "blackout_open_15"],
	]
	var tile_h: int = TILE_W * 9 / 16
	var size_w: int = TILE_W * 2
	var size_h: int = size_w * 9 / 16
	var sheet: Image = Image.create(TILE_W * SHEET_COLS, tile_h * rows.size() + size_h, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.12, 0.12, 0.12))
	for r: int in range(rows.size()):
		var names: Array = rows[r]
		for c: int in range(names.size()):
			var img: Image = _load(str(names[c]))
			if img == null:
				continue
			img.resize(TILE_W, tile_h, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(img, Rect2i(0, 0, TILE_W, tile_h), Vector2i(c * TILE_W, r * tile_h))
	for i: int in range(SIZES.size()):
		var img: Image = _load(SIZES[i])
		if img == null:
			continue
		var h: int = roundi(float(size_w) * float(img.get_height()) / float(img.get_width()))
		img.resize(size_w, h, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(img, Rect2i(0, 0, size_w, h), Vector2i(i * size_w, rows.size() * tile_h))
	var err: int = sheet.save_png(_dir + "strain_sheet.png")
	print("SHEET %sstrain_sheet.png %dx%d err=%d" % [_dir, sheet.get_width(), sheet.get_height(), err])
