## Machine looks in world.tscn, driven through the Game autoload: port fittings, working effects,
## the build dissolve, brownout and the lab pulse, with contact sheets of each.
##   G:\Godot\Godot_v4.6.2-stable_win64_GDSCRIPTONLY.exe --path advance-party --position -4000,-4000 --resolution 1920x1080 --fixed-fps 60 res://scenes/dev/machines/fx_check.tscn
## With no mode it runs the checks and ends SPIKE RESULT. Options after "--":
##   --mode=ports --family=belt|fluid|none   one sheet, a row per machine, a tile per rotation
##   --mode=port_eye                         every belt and pipe port from 6 m at eye height
##   --mode=working                          each working effect at noon, dusk and night
##   --mode=plumes                           the four terraformer plumes from 120 m
##   --mode=dissolve                         the build dissolve in six frames
##   --mode=brownout                         a machine at satisfaction 1.0, 0.7, 0.4 and 0
##   --mode=inserter [--cases=0,2] [--verbose] the swing check, and its sheet when windowed
##   --mode=look --def=<id> [--dist= --h= --bearing= --time=noon|dusk|night --plume --force --hold=<frames>]
##                                           one full frame of a working machine, for looking closely
##   --mode=set                              the water extractor beside its neighbours at 3 m, and
##                                           in a row with look-alikes at 10 m
##   --mode=tank                             the tank between an extractor and an electrolyser
##                                           from 3 m and 10 m at eye height, from two sides
##   --checks=blueprint,working,brownout,cost,swing   run only these checks
##   --trace=<def id>                        print that machine's view and effect state while fed
##   --out=<png>                             where a sheet goes (default sheets/<name>.png)
## Particles run only while a camera sees them, so every check and sheet aims the camera at what
## it measures before it waits for the effects to fill.
## The checks feed machines by writing into the sim (Sim.machines.insert, fluid_insert), as a
## belt or pipe would: a dev fixture, not something presentation code does.
extends Node

const Placement = preload("res://scripts/views/placement.gd")
const EntityView = preload("res://scripts/views/entity_view.gd")
const Looks = preload("res://scripts/views/looks.gd")
const Geo = preload("res://tools/audit/audit_geo.gd")

## Inserter layouts: what stands behind it and in front. "belt" runs across the inserter's line,
## "belt_along" along it, "empty" is nothing.
const SWING_CASES: Array[Array] = [
	[&"belt", &"crate"],
	[&"crate", &"belt_along"],
	[&"belt_along", &"smelter"],
	[&"smelter", &"belt"],
	[&"belt", &"belt"],
	[&"crate", &"crate"],
	[&"assembler", &"lab"],
	[&"empty", &"crate"],
	[&"belt", &"regolith_oven"],
]
## Items swung in each layout: the widest and tallest, a wide flat one, and the smallest.
const SWING_ITEMS: Array[StringName] = [&"frame", &"iron_plate", &"air_sample"]
const SWING_STEPS: int = 40
## Parts of a neighbour that move or glow, left out of its solid.
const NEIGHBOUR_SKIP: Array[String] = ["Arm", "Rotor", "Held", "Lamp", "Fx"]
## A machine's held item stops this far or less from its face; a belt item sets down within
## BELT_HANDOVER of where the belt draws it.
const FACE_GAP_MAX: float = 0.10
const BELT_HANDOVER: float = 0.05

const FREE: Dictionary = {"free_build": true, "free_power": true, "all_unlocked": true}
const SHEET_DIR: String = "res://scenes/dev/machines/sheets/"
const TILE: Vector2i = Vector2i(400, 225)
const EYE: float = 1.7
## The terraformers, whose columns must show across the basin. Every other machine's working
## particles stop drawing by NEAR_MAX metres.
const FAR_KINDS: Array[StringName] = [&"regolith_oven", &"dust_spreader", &"ice_vaporiser", &"pfc_emitter"]
const NEAR_MAX: float = 60.0
## Effects must add no more than this to a frame of COST_COUNT working machines, in milliseconds.
const COST_BUDGET_MS: float = 1.0
const COST_COUNT: int = 60
const COST_ROUNDS: int = 6
## The frame rate the budget is for.
const FRAME_RATE: float = 60.0
## Kinds that keep working through the whole measure on one feed, the four columns among them.
const COST_KINDS: Array[StringName] = [&"smelter", &"regolith_oven", &"dust_spreader", &"ice_vaporiser", &"pfc_emitter", &"grow_box", &"water_extractor"]
## Open flat ground inside the build circle, clear of deposits, the pond and the no-build spots.
const WORK_ROW: Vector2i = Vector2i(12, 6)
## The sheets' row: one machine every SHEET_STEP cells east, clear of the no-build spot at (-60, 10).
const SHEET_ROW: Vector2i = Vector2i(-60, 16)
const SHEET_STEP: int = 11
## The plume sheet's column of terraformers on the basin's west side, seen from PLUME_RANGE metres
## east, which stays inside the build circle.
const PLUME_AT: Vector2i = Vector2i(-56, -30)
const PLUME_STEP: int = 15
const PLUME_RANGE: float = 120.0
const PLUME_LABEL_H: int = 70
## Where the warm-up camera stands from the middle of the sheet row, seeing all of it.
const OVERVIEW_FROM: Vector3 = Vector3(0.0, 30.0, 95.0)
## A terraformer column takes its 8 to 10 s particle life to reach full height, and the other
## effects (lives up to 3.2 s) start when the camera comes within their range.
const COLUMN_WARM_FRAMES: int = 660
const TILE_WARM_FRAMES: int = 200
const COST_ORIGIN: Vector2i = Vector2i(-60, -50)
## On the iron deposit.
const DRILL_AT: Vector2i = Vector2i(-41, -24)
## The extractor set: SET_RUN pipe cells from the lander's water port to the extractor, seen from
## SET_EYE_DIST metres at eye height on compass bearing SET_BEARING.
const SET_RUN: int = 5
const SET_EYE_DIST: float = 3.0
const SET_BEARING: float = 50.0
## The machines the extractor must not be taken for, in a row from LINEUP_AT every LINEUP_STEP
## cells east, seen from LINEUP_DIST metres south.
const LINEUP: Array[StringName] = [&"water_extractor", &"ice_vaporiser", &"regolith_oven", &"electrolyser", &"tank"]
const LINEUP_AT: Vector2i = Vector2i(16, -8)
const LINEUP_STEP: int = 5
const LINEUP_DIST: float = 10.0
## The tank sheet: TANK_ROW from LINEUP_AT every TANK_STEP cells east, the extractor piped to the
## tank's north-west nozzle, seen at eye height from each of TANK_DISTS metres on each compass
## bearing in TANK_SIDES.
const TANK_ROW: Array[StringName] = [&"water_extractor", &"tank", &"electrolyser"]
const TANK_STEP: int = 4
const TANK_DISTS: Array[float] = [3.0, 10.0]
const TANK_SIDES: Dictionary = {"north-east": 135.0, "south-west": -45.0}
const TANK_TILE: Vector2i = Vector2i(900, 506)
## Pressure added over the air sampler's base_kpa so it works through the check.
const SAMPLER_MARGIN_KPA: float = 0.2
## Frames fed machines run before their effects are read: longer than the slowest checked cycle
## (the chemical plant's 4 s), so a machine whose sign is a burst per cycle has made one.
const WORK_WAIT_FRAMES: int = 300
## Techs that cost survey packs alone, in the order their needs allow.
const RESEARCH_ORDER: Array[StringName] = [&"automation", &"logistics", &"power_storage", &"sorting", &"albedo"]

## What each working kind needs to run in the check game: items or fluid put straight into it, a
## recipe to pick, fluid drained so it never fills. The drill, the air sampler and the water
## extractor need no input.
const WORKERS: Array[Dictionary] = [
	{"def": &"smelter", "items": {&"iron_ore": 60}},
	{"def": &"assembler", "recipe": &"gear", "items": {&"iron_plate": 60}},
	{"def": &"lab", "items": {&"survey_pack": 40}},
	{"def": &"regolith_oven", "items": {&"carbonate": 50}},
	{"def": &"dust_spreader", "items": {&"dark_dust": 50}},
	{"def": &"ice_vaporiser", "items": {&"ice": 50}},
	{"def": &"air_sampler"},
	{"def": &"chemical_plant", "recipe": &"pfc_gas", "items": {&"fluorite": 30}, "drain": [&"pfc_gas"]},
	{"def": &"pfc_emitter", "fluids": {&"pfc_gas": 100.0}},
	{"def": &"electrolyser", "fluids": {&"water": 100.0}, "drain": [&"oxygen"]},
	{"def": &"grow_box", "fluids": {&"water": 100.0}},
	{"def": &"water_extractor", "drain": [&"water"]},
]

const PORT_FAMILIES: Dictionary = {
	"belt": [&"drill", &"smelter", &"crate", &"regolith_oven", &"dust_spreader", &"ice_vaporiser"],
	"fluid": [&"chemical_plant", &"pfc_emitter", &"electrolyser", &"grow_box", &"water_pump", &"water_extractor", &"tank"],
	"none": [&"assembler", &"lab", &"air_sampler"],
}

var _opts: Dictionary = {}
var _failures: int = 0

var _research_done: int = 0

@onready var _cam: Camera3D = $Camera
@onready var _caption: Label = $Caption/Text
@onready var _stage: Node3D = $Stage
@onready var _views: Node = $World/Views


func _enter_tree() -> void:
	var world: Node = get_node("World")
	world.set(&"manage_mouse", false)
	get_node("World/Player").set(&"capture_mouse_when_enabled", false)
	get_node("World/UI/Hud").set(&"manage_mouse", false)
	Game.autosave_seconds = 0.0
	Game.save_path = "user://fx_check_save.bin"


func _ready() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			var eq: int = arg.find("=")
			_opts[arg.substr(2, eq - 2)] = arg.substr(eq + 1)
		elif arg.begins_with("--"):
			_opts[arg.substr(2)] = "true"
	EventBus.sim_event.connect(_count_research)
	_run.call_deferred()


func _count_research(e: Dictionary) -> void:
	if e.get("type") == Events.RESEARCH_DONE:
		_research_done += 1


func _run() -> void:
	await _frames(10)
	var mode: String = str(_opts.get("mode", ""))
	(get_node("World/UI") as CanvasLayer).visible = false
	_cam.make_current()
	match mode:
		"ports":
			var family: String = str(_opts.get("family", "belt"))
			await _ports_sheet(family, _out("ports_%s.png" % family))
		"port_eye":
			await _port_eye_sheet(_out("ports_eye.png"))
		"working":
			await _working_sheets()
		"plumes":
			await _plume_sheet(_out("plumes_120m.png"))
		"dissolve":
			await _dissolve_sheet(_out("build_dissolve.png"))
		"brownout":
			await _brownout_sheet(_out("brownout.png"))
		"inserter":
			await _swing_check(_out("inserter_swing.png"))
		"look":
			await _look_frame(_out("look.png"))
		"set":
			await _set_sheet(_out("extractor_set.png"))
		"tank":
			await _tank_sheet(_out("tank.png"))
		_:
			await _checks()
	print("SPIKE RESULT: %s" % ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	get_tree().quit(0 if _failures == 0 else 1)


# --- helpers ----------------------------------------------------------------------------------

func _check(label: String, ok: bool, detail: String) -> void:
	if not ok:
		_failures += 1
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", label, detail])


func _frames(count: int) -> void:
	for i: int in range(count):
		await get_tree().process_frame


func _out(file_name: String) -> String:
	var given: String = str(_opts.get("out", ""))
	if given != "":
		return given
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHEET_DIR))
	return ProjectSettings.globalize_path(SHEET_DIR + file_name)


func _step_to(day_tick: int) -> void:
	var clock: Dictionary = Game.sim.time_of_day()
	var day_ticks: int = clock["day_ticks"]
	Game.step(posmod(day_tick - int(clock["day_tick"]), day_ticks))


func _noon() -> int:
	return Game.data.planet.light_ticks / 2


## The camera `dist` metres from `ground` (a point on the ground) along compass bearing
## `bearing_deg` (0 stands south of it looking north, 90 east of it looking west), `eye` metres up,
## looking at the point `look_h` above `ground`.
func _aim_camera(ground: Vector3, look_h: float, dist: float, bearing_deg: float, eye: float = EYE) -> void:
	var b: float = deg_to_rad(bearing_deg)
	var from: Vector3 = Vector3(ground.x + sin(b) * dist, ground.y + eye, ground.z + cos(b) * dist)
	_cam.look_at_from_position(from, ground + Vector3(0.0, look_h, 0.0), Vector3.UP)


## As _aim_camera, but turns round the machine to the first bearing from which no rock or rise of
## the terrain stands between the camera and the machine across the middle of the frame.
func _aim_clear(ground: Vector3, look_h: float, dist: float, bearing_deg: float) -> void:
	var space: PhysicsDirectSpaceState3D = _cam.get_world_3d().direct_space_state
	for turn: float in [0.0, 180.0, -40.0, 40.0, 140.0, -140.0, 90.0, -90.0]:
		var b: float = deg_to_rad(bearing_deg + turn)
		var from: Vector3 = Vector3(ground.x + sin(b) * dist, ground.y + EYE, ground.z + cos(b) * dist)
		var ahead: Vector3 = Vector3(ground.x - from.x, 0.0, ground.z - from.z).normalized()
		var clear: bool = true
		for fan: float in [-40.0, -20.0, 0.0, 20.0, 40.0]:
			var dir: Vector3 = ahead.rotated(Vector3.UP, deg_to_rad(fan))
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + dir * (dist - 2.0), 1)
			if not space.intersect_ray(q).is_empty():
				clear = false
				break
		if clear:
			_aim_camera(ground, look_h, dist, bearing_deg + turn)
			return
	_aim_camera(ground, look_h, dist, bearing_deg)


## The frame as a tile. `zoom` 2 keeps the middle half of the screen, as the player sees it round
## the crosshair, at twice the scale.
func _grab(caption: String, zoom: float = 1.0) -> Image:
	_caption.text = caption
	await _frames(3)
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	if zoom > 1.0:
		var size: Vector2i = Vector2i(roundi(img.get_width() / zoom), roundi(img.get_height() / zoom))
		var label_h: int = 120
		var cut: Image = img.get_region(Rect2i((img.get_size() - size) / 2, size))
		cut.blit_rect(img, Rect2i(0, 0, size.x, mini(label_h, size.y)), Vector2i.ZERO)
		img = cut
	img.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)
	return img


## The whole frame, at the window's size.
func _grab_full(caption: String) -> Image:
	_caption.text = caption
	await _frames(3)
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img


func _save_sheet(tiles: Array[Image], cols: int, path: String) -> void:
	var rows: int = ceili(float(tiles.size()) / float(cols))
	var tile: Vector2i = tiles[0].get_size() if not tiles.is_empty() else TILE
	var sheet: Image = Image.create(tile.x * cols, tile.y * rows, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.05, 0.05, 0.06))
	for i: int in range(tiles.size()):
		sheet.blit_rect(tiles[i], Rect2i(Vector2i.ZERO, tile), Vector2i(i % cols, i / cols) * tile)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var err: int = sheet.save_png(path)
	print("SHEET %s %dx%d err=%d" % [path, sheet.get_width(), sheet.get_height(), err])
	if err != OK:
		_check("sheet saved", false, path)


func _clear_stage() -> void:
	for c: Node in _stage.get_children():
		_stage.remove_child(c)
		c.free()


## Stands scene `piece` for def `def_id` at `origin` turned `turns` quarter turns, on the stage.
func _stand_scene(sim: Sim, def_id: StringName, piece: StringName, origin: Vector2i, rotation: int, turns: int) -> Node3D:
	var def: GameData.MachineDef = sim.data.machine(def_id)
	var node: Node3D = Placement.scene(piece).instantiate() as Node3D
	node.transform = Placement.entity_transform(sim, def, origin, rotation, turns)
	_stage.add_child(node)
	return node


## A machine with two belt cells on each belt port and two pipe cells on each fluid port, as
## scenes on the stage. Returns the footprint centre on the ground.
func _stand_with_links(sim: Sim, def_id: StringName, origin: Vector2i, rotation: int) -> Vector3:
	var def: GameData.MachineDef = sim.data.machine(def_id)
	var node: Node3D = _stand_scene(sim, def_id, def_id, origin, rotation, rotation)
	var fluid_ports: Array[Dictionary] = def.fluid_ports
	if def.kind == &"tank":
		fluid_ports = _edge_ports(def.size)
	for port: Dictionary in Grid.place_ports(def.ports, def.size, origin, rotation):
		var side: int = port["side"]
		var facing: int = side if port["dir"] == &"out" else Grid.opposite(side)
		var cell: Vector2i = port["outside"]
		for k: int in range(2):
			_stand_scene(sim, &"belt", Placement.BELT_STRAIGHT, cell + Grid.dir_vec(side) * k, facing, Placement.scene_turns(Placement.BELT_STRAIGHT, facing))
	for port: Dictionary in Grid.place_ports(fluid_ports, def.size, origin, rotation):
		var side: int = port["side"]
		var cell: Vector2i = port["outside"]
		var last: Node3D = null
		for k: int in range(2):
			last = _stand_scene(sim, &"pipe", &"pipe", cell + Grid.dir_vec(side) * k, side, side)
		# The far end joins nothing, so it wears a cap, as the world places one.
		var mark: Node3D = last.get_node(^"pipe_port_1") as Node3D
		var out: Vector3 = Vector3(float(Grid.dir_vec(side).x), 0.0, float(Grid.dir_vec(side).y))
		var cap: Node3D = (load("res://scenes/machines/pipe_cap.tscn") as PackedScene).instantiate() as Node3D
		cap.position = Vector3(last.position.x, last.position.y + mark.position.y, last.position.z) + out * 0.5
		cap.basis = Basis(Vector3.UP, atan2(-out.x, -out.z))
		_stage.add_child(cap)
	return node.position


## A port on every edge cell of a `size` footprint, as a tank joins pipes (docs/contracts.md).
static func _edge_ports(size: Vector2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for x: int in range(size.x):
		out.append({"cell": Vector2i(x, 0), "side": Grid.N, "dir": &"in"})
		out.append({"cell": Vector2i(x, size.y - 1), "side": Grid.S, "dir": &"in"})
	for z: int in range(size.y):
		out.append({"cell": Vector2i(0, z), "side": Grid.W, "dir": &"in"})
		out.append({"cell": Vector2i(size.x - 1, z), "side": Grid.E, "dir": &"in"})
	return out


# --- port sheets ------------------------------------------------------------------------------

func _ports_sheet(family: String, path: String) -> void:
	Game.new_game(FREE)
	await _frames(3)
	_step_to(_noon())
	Game.paused = true
	var sim: Sim = Game.sim
	var ids: Array = PORT_FAMILIES[family]
	var rotations: int = 4
	var spots: Array[Dictionary] = []
	for row: int in range(ids.size()):
		for r: int in range(rotations):
			var def_id: StringName = ids[row]
			var origin: Vector2i = Vector2i(-30 + 13 * r, -78 + 12 * row)
			var centre: Vector3 = _stand_with_links(sim, def_id, origin, r)
			spots.append({"def": def_id, "rotation": r, "centre": centre})
	await _frames(20)
	var tiles: Array[Image] = []
	for s: Dictionary in spots:
		var def_id: StringName = s["def"]
		var c: Vector3 = s["centre"]
		_aim_camera(c, 0.6, 6.0, 35.0)
		tiles.append(await _grab("%s r%d" % [def_id, int(s["rotation"])], 2.0))
	_save_sheet(tiles, rotations, path)
	_clear_stage()
	Game.paused = false


## Every port of every belt and pipe machine as the player sees it from 6 m at eye height, 35
## degrees off the port's axis: a native-size crop round the middle of a 1600 x 900 frame.
func _port_eye_sheet(path: String) -> void:
	Game.new_game(FREE)
	await _frames(3)
	_step_to(_noon())
	Game.paused = true
	var sim: Sim = Game.sim
	var shots: Array[Dictionary] = []
	var row: int = 0
	for family: String in ["belt", "fluid"]:
		for id: StringName in PORT_FAMILIES[family]:
			var def: GameData.MachineDef = sim.data.machine(id)
			var origin: Vector2i = Vector2i(-30 + 13 * (row % 4), -78 + 12 * (row / 4))
			_stand_with_links(sim, id, origin, 0)
			for p: Dictionary in Grid.place_ports(def.ports + def.fluid_ports, def.size, origin, 0):
				var cell: Vector2i = p["cell"]
				var sv: Vector2i = Grid.dir_vec(int(p["side"]))
				var edge: Vector3 = Vector3(float(cell.x) + 0.5 + float(sv.x) * 0.5, sim.height_at(origin), float(cell.y) + 0.5 + float(sv.y) * 0.5)
				var bearing: float = rad_to_deg(atan2(float(sv.x), float(sv.y)))
				shots.append({"label": "%s %s" % [id, p["dir"]], "at": edge, "bearing": bearing + 35.0})
			row += 1
	await _frames(20)
	var tiles: Array[Image] = []
	for s: Dictionary in shots:
		_aim_camera(s["at"], 0.4, 6.0, float(s["bearing"]))
		_caption.text = str(s["label"])
		await _frames(3)
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var mid: Image = img.get_region(Rect2i((img.get_size() - Vector2i(480, 270)) / 2, Vector2i(480, 270)))
		mid.blit_rect(img, Rect2i(0, 0, 480, 70), Vector2i.ZERO)
		tiles.append(mid)
	var cols: int = 3
	var rows: int = ceili(float(tiles.size()) / float(cols))
	var sheet: Image = Image.create(480 * cols, 270 * rows, false, Image.FORMAT_RGBA8)
	for i: int in range(tiles.size()):
		sheet.blit_rect(tiles[i], Rect2i(0, 0, 480, 270), Vector2i(i % cols, i / cols) * Vector2i(480, 270))
	var err: int = sheet.save_png(path)
	print("SHEET %s %dx%d err=%d" % [path, sheet.get_width(), sheet.get_height(), err])
	_clear_stage()
	Game.paused = false


# --- the checks -------------------------------------------------------------------------------

## `--checks=working,cost` runs only those; the names are blueprint, working, brownout, cost, swing.
func _checks() -> void:
	var only: PackedStringArray = str(_opts.get("checks", "blueprint,working,brownout,cost,swing")).split(",")
	if only.has("blueprint"):
		await _blueprint_check()
	if only.has("working"):
		await _working_check()
	if only.has("brownout"):
		await _brownout_check()
	if only.has("cost"):
		await _cost_check()
	if only.has("swing"):
		await _swing_check("")


## A blueprint (a game without free_build) shows its hologram and no effect: its Fx node is hidden,
## nothing emits, and the ghost material is on none of the effect meshes.
func _blueprint_check() -> void:
	Game.new_game({"free_power": true, "all_unlocked": true})
	await _frames(3)
	var id: int = _place(&"regolith_oven", _spot(0), 0)
	await _frames(5)
	var v: Node3D = _views.call(&"view", id) as Node3D
	var fx: Node3D = (v.get(&"model") as Node3D).get_node_or_null(^"Fx") as Node3D if v != null else null
	var ghosted: int = 0
	if fx != null:
		for n: Node in fx.find_children("*", "GeometryInstance3D", true, false):
			var g: GeometryInstance3D = n as GeometryInstance3D
			if g.material_override != null and g.material_override == Looks.ghost(Looks.BLUEPRINT):
				ghosted += 1
	var ok: bool = v != null and not bool(v.get(&"built")) and fx != null and not fx.visible and not bool(fx.call(&"is_emitting")) and ghosted == 0
	_check("a blueprint shows no effect and its effects keep their own materials", ok, "view %s, built %s, fx shown %s, emitting %s, ghosted effect meshes %d" % [str(v != null), str(v.get(&"built") if v != null else null), str(fx.visible if fx != null else null), str(fx.call(&"is_emitting") if fx != null else null), ghosted])


## Spot `i` of the working row.
func _spot(i: int) -> Vector2i:
	return WORK_ROW + Vector2i(6 * (i % 6), 7 * (i / 6))


## Places every WORKERS kind on the working rows (or, `spread`, one long row with room for a camera
## between them) and the drill on its ore. Def id -> entity id.
func _place_workers(spread: bool = false) -> Dictionary:
	var out: Dictionary = {}
	for i: int in range(WORKERS.size()):
		var def_id: StringName = WORKERS[i]["def"]
		var id: int = _place(def_id, SHEET_ROW + Vector2i(SHEET_STEP * i, 0) if spread else _spot(i), 0)
		if id != 0:
			out[def_id] = id
	var drill: int = _place(&"drill", DRILL_AT, 0)
	if drill != 0:
		out[&"drill"] = drill
	return out


## Puts in what each WORKERS machine works on, takes out what it made so its output never blocks,
## picks its recipe, and keeps research going for labs.
func _feed(sim: Sim, ids: Dictionary) -> void:
	for w: Dictionary in WORKERS:
		var id: int = ids.get(w["def"], 0)
		if id == 0:
			continue
		if w.has("recipe") and sim.machine_view(id).get("recipe", &"") != w["recipe"]:
			Game.send(Cmd.set_recipe(id, w["recipe"]))
		var items: Dictionary = w.get("items", {})
		for item: StringName in items:
			sim.machines.insert(sim, id, item, int(items[item]), true)
		var fluids: Dictionary = w.get("fluids", {})
		for fluid: StringName in fluids:
			sim.machines.fluid_insert(id, fluid, float(fluids[fluid]))
		var made: Dictionary = sim.machines.takeable(id, false)
		for item: StringName in made:
			sim.machines.take(sim, id, item, int(made[item]), false)
		for fluid: StringName in w.get("drain", []):
			sim.machines.fluid_take(id, fluid, 1000.0)
	for tech: StringName in RESEARCH_ORDER:
		if bool(Game.send(Cmd.research(tech)).get("ok", false)):
			break


## Waits `count` frames, feeding `ids` every 20.
func _keep_fed(sim: Sim, ids: Dictionary, count: int) -> void:
	var seen: Dictionary = {}
	for k: int in range(count):
		if k % 20 == 0:
			_feed(sim, ids)
			if _opts.has("trace"):
				var v: Node3D = _views.call(&"view", int(ids.get(StringName(str(_opts["trace"])), 0))) as Node3D
				var fx: Node3D = _fx_of(v) if v != null else null
				var now: String = "view %d fx %d working %s emitting %s rate %.2f building %s" % [
					v.get_instance_id() if v != null else 0, fx.get_instance_id() if fx != null else 0,
					str(v.get(&"working")) if v != null else "-", str(fx.call(&"is_emitting")) if fx != null else "-",
					float(fx.get(&"rate")) if fx != null else 0.0, str(v.call(&"is_building")) if v != null else "-"]
				if seen.get("last", "") != now:
					print("  frame %d tick %d: %s" % [k, sim.tick, now])
					seen["last"] = now
		await get_tree().process_frame


## Waits up to `count` frames for view `v` to start its build line.
func _await_build(v: Node3D, count: int) -> void:
	for k: int in range(count):
		if v == null or bool(v.call(&"is_building")):
			return
		await get_tree().process_frame


## Working particles of every machine but the terraformers stop drawing by NEAR_MAX metres, and
## each terraformer has a column that draws at any distance.
func _range_check(ids: Dictionary) -> void:
	var bad: Array[String] = []
	for def_id: StringName in ids:
		var fx: Node3D = _fx_of(_views.call(&"view", int(ids[def_id])) as Node3D)
		if fx == null:
			continue
		var unbounded: int = 0
		for n: Node in fx.find_children("*", "GPUParticles3D", true, false):
			var p: GPUParticles3D = n as GPUParticles3D
			var role: String = str(p.get_meta(&"fx_role", ""))
			if role != "work" and role != "cycle":
				continue
			if p.visibility_range_end <= 0.0:
				unbounded += 1
				if not FAR_KINDS.has(def_id):
					bad.append("%s %s draws at any range" % [def_id, p.name])
			elif p.visibility_range_end > NEAR_MAX and not FAR_KINDS.has(def_id):
				bad.append("%s %s draws to %.0f m" % [def_id, p.name, p.visibility_range_end])
		if FAR_KINDS.has(def_id) and unbounded == 0:
			bad.append("%s has no column that draws at any range" % def_id)
	_check("small effects stop drawing by %.0f m and the four columns draw at any range" % NEAR_MAX, bad.is_empty() and ids.has(&"pfc_emitter"), "; ".join(bad))


## The Fx node of view `v`, or null.
static func _fx_of(v: Node3D) -> Node3D:
	if v == null:
		return null
	return (v.get(&"model") as Node3D).get_node_or_null(^"Fx") as Node3D


## Whether effects `fx` show their machine working: its particles emit, a lit part is lit past
## idle, or its cycle burst has fired since it had fired `bursts_before` times.
static func _shows_work(fx: Node3D, bursts_before: int = -1) -> bool:
	if bursts_before >= 0 and int(fx.get(&"bursts")) > bursts_before:
		return true
	return bool(fx.call(&"is_emitting")) or float(fx.call(&"lit_level")) > EntityView.GLOW_IDLE * 2.0


## Idle machines show nothing, every working kind shows its effect, the build dissolve hands back
## the machine's own materials, and a lab flashes once per research finished, other machines never.
func _working_check() -> void:
	Game.new_game(FREE)
	await _frames(3)
	_step_to(_noon())
	var sim: Sim = Game.sim
	var ids: Dictionary = _place_workers()
	var placed: int = ids.size()
	var lab_view: Node3D = _views.call(&"view", int(ids.get(&"lab", 0))) as Node3D
	await _await_build(lab_view, 30)
	await _frames(4)
	var mid_build: bool = lab_view != null and bool(lab_view.call(&"is_building")) and _any_dissolve(lab_view.get(&"model") as Node3D)
	await _frames(120)
	_range_check(ids)
	var leftovers: Array[String] = []
	for def_id: StringName in ids:
		var v: Node3D = _views.call(&"view", int(ids[def_id])) as Node3D
		var bad: String = _build_leftover(v)
		if bad != "":
			leftovers.append("%s: %s" % [def_id, bad])
	_check("the build line rises through a new machine and then hands back its own materials", mid_build and leftovers.is_empty(), "dissolving %s mid-build; after it: %s" % [str(mid_build), "; ".join(leftovers) if not leftovers.is_empty() else "all own materials"])
	# Machines that need no input (the drill on its ore, the air sampler) start at once; the rest
	# wait for their feed.
	var busy: Array[String] = []
	var idle_seen: int = 0
	for w: Dictionary in WORKERS:
		if not w.has("items") and not w.has("fluids"):
			continue
		var fx: Node3D = _fx_of(_views.call(&"view", int(ids.get(w["def"], 0))) as Node3D)
		if fx == null:
			continue
		idle_seen += 1
		if _shows_work(fx):
			busy.append(str(w["def"]))
	_check("idle machines show no working effect", busy.is_empty() and idle_seen >= 9, "%d idle machines looked at; showing work: %s" % [idle_seen, ", ".join(busy)])
	# The air sampler works from base_kpa of pressure up, which the planet reaches at Blue sky.
	var sampler: GameData.MachineDef = sim.data.machine(&"air_sampler")
	sim.planet.add_terraform(&"pressure", maxf(sampler.base_kpa - sim.planet.pressure(), 0.0) + SAMPLER_MARGIN_KPA)
	var bursts: Dictionary = {}
	for def_id: StringName in ids:
		var fx: Node3D = _fx_of(_views.call(&"view", int(ids[def_id])) as Node3D)
		bursts[def_id] = int(fx.get(&"bursts")) if fx != null else 0
	await _keep_fed(sim, ids, WORK_WAIT_FRAMES)
	var quiet: Array[String] = []
	var shown: Array[String] = []
	for def_id: StringName in ids:
		var v: Node3D = _views.call(&"view", int(ids[def_id])) as Node3D
		var fx: Node3D = _fx_of(v)
		if fx == null or not bool(fx.call(&"has_working_effect")):
			quiet.append("%s (no effects)" % def_id)
		elif bool(v.get(&"working")) and _shows_work(fx, int(bursts[def_id])):
			shown.append("%s %.2f" % [def_id, float(fx.get(&"rate"))])
		else:
			quiet.append("%s (working %s)" % [def_id, str(v.get(&"working"))])
	_check("every working kind shows its effect", quiet.is_empty() and placed == WORKERS.size() + 1, "%d of %d placed; shown (rate): %s; not shown: %s" % [placed, WORKERS.size() + 1, ", ".join(shown), ", ".join(quiet)])
	var lab_fx: Node3D = _fx_of(lab_view)
	# A second lab with no packs: built and powered but idle, so it must not flash.
	var idle_lab: int = _place(&"lab", _spot(WORKERS.size() + 1), 0)
	await _frames(100)
	var done_before: int = _research_done
	var pulses_before: int = int(lab_fx.get(&"pulses")) if lab_fx != null else 0
	var ticks: int = 0
	while _research_done - done_before < 2 and ticks < 3000:
		_feed(sim, {&"lab": ids.get(&"lab", 0)})
		Game.step(20)
		ticks += 20
		await _frames(1)
	var pulses: int = (int(lab_fx.get(&"pulses")) if lab_fx != null else 0) - pulses_before
	var done: int = _research_done - done_before
	var others: int = 0
	for def_id: StringName in ids:
		if def_id != &"lab":
			var fx: Node3D = _fx_of(_views.call(&"view", int(ids[def_id])) as Node3D)
			if fx != null:
				others += int(fx.get(&"pulses"))
	var idle_fx: Node3D = _fx_of(_views.call(&"view", idle_lab) as Node3D)
	var idle_pulses: int = int(idle_fx.get(&"pulses")) if idle_fx != null else -1
	_check("a working lab flashes once per research finished, and no other machine does", done >= 1 and pulses == done and others == 0 and idle_pulses == 0, "%d research finished in %d ticks, %d lab flashes, %d flashes elsewhere, %d on an idle lab" % [done, ticks, pulses, others, idle_pulses])


## True when some mesh under `model` wears a build-dissolve material.
static func _any_dissolve(model: Node3D) -> bool:
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		for i: int in range(mi.get_surface_override_material_count()):
			var m: ShaderMaterial = mi.get_surface_override_material(i) as ShaderMaterial
			if m != null and m.shader == Looks.DISSOLVE_SHADER:
				return true
	return false


## What the build line left behind on view `v`'s meshes, or "": an overlay, a dissolve material, or
## an override that is not the working glow.
static func _build_leftover(v: Node3D) -> String:
	if v == null:
		return "no view"
	if bool(v.call(&"is_building")):
		return "still building"
	var model: Node3D = v.get(&"model") as Node3D
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.material_overlay != null:
			return "%s keeps an overlay" % mi.name
		for i: int in range(mi.get_surface_override_material_count()):
			var m: Material = mi.get_surface_override_material(i)
			if m != null and m != Looks.glow():
				return "%s surface %d keeps %s" % [mi.name, i, str(m)]
	return ""


## Lit parts dim with power: a working smelter at night, its mouth measured on screen at power 1.0,
## 0.4 and 0, against the same machine idle. Each is the mean of eight frames, so the flicker
## averages out. At no power the mouth is no brighter than idle and its effects show nothing.
func _brownout_check() -> void:
	Game.new_game(FREE)
	await _frames(3)
	_step_to(_night())
	var sim: Sim = Game.sim
	var at: Vector2i = _spot(0)
	var id: int = _place(&"smelter", at, 0)
	await _frames(100)
	await _keep_fed(sim, {&"smelter": id}, 60)
	Game.paused = true
	var v: Node3D = _views.call(&"view", id) as Node3D
	var fx: Node3D = _fx_of(v)
	var mouth: Vector3 = _glow_point(v)
	_cam.look_at_from_position(mouth + v.global_basis * Vector3(0.0, 0.3, -2.5), mouth, Vector3.UP)
	var lum: Dictionary = {}
	var emits: Dictionary = {}
	for s: float in [1.0, 0.4, 0.0, -1.0]:
		if s < 0.0:
			v.call(&"apply_state", false, 0.0, 1.0)
		else:
			v.call(&"apply_state", true, 0.6, s)
		lum[s] = await _mean_luminance(mouth, 8)
		emits[s] = fx != null and bool(fx.call(&"is_emitting"))
	Game.paused = false
	var ok: bool = float(lum[1.0]) > float(lum[0.4]) + 0.02 and float(lum[0.4]) > float(lum[0.0]) + 0.01 and float(lum[0.0]) <= float(lum[-1.0]) + 0.005 and bool(emits[1.0]) and not bool(emits[0.0])
	_check("lit parts dim at 0.4 power and go dark at none", ok, "mouth luminance at power 1.0 %.3f, 0.4 %.3f, 0 %.3f, idle %.3f; smoke at 1.0 %s, at 0 %s" % [float(lum[1.0]), float(lum[0.4]), float(lum[0.0]), float(lum[-1.0]), str(emits[1.0]), str(emits[0.0])])


## The world point of view `v`'s lit part: its glow marker.
static func _glow_point(v: Node3D) -> Vector3:
	var marker: Node3D = (v.get(&"model") as Node3D).get_node_or_null(^"glow") as Node3D
	return marker.global_position if marker != null else v.global_position + Vector3.UP


## Mean luminance (0..1) of a 40 px square round world point `p` over `count` frames.
func _mean_luminance(p: Vector3, count: int) -> float:
	await _frames(4)
	var sum: float = 0.0
	for k: int in range(count):
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		# The camera projects into the viewport's base size; the image is the window's size.
		var c: Vector2 = _cam.unproject_position(p) / get_viewport().get_visible_rect().size * Vector2(img.get_size())
		var n: int = 0
		var total: float = 0.0
		for y: int in range(int(c.y) - 20, int(c.y) + 20, 2):
			for x: int in range(int(c.x) - 20, int(c.x) + 20, 2):
				if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
					total += img.get_pixel(x, y).get_luminance()
					n += 1
		sum += total / float(maxi(n, 1))
		if _opts.has("verbose") and k == 0:
			print("  luminance at %s of %s: %.3f over %d px, centre %s" % [str(c), str(img.get_size()), total / float(maxi(n, 1)), n, str(img.get_pixel(int(c.x), int(c.y)))])
		await get_tree().process_frame
	return sum / float(count)


func _night() -> int:
	var p: GameData.PlanetDef = Game.data.planet
	return p.light_ticks + (p.day_ticks - p.light_ticks) / 2


func _dusk() -> int:
	var p: GameData.PlanetDef = Game.data.planet
	return p.light_ticks - p.ramp_ticks


## What COST_COUNT working machines' effects add to a frame: GPU and CPU render time with the effects
## shown against hidden, and the CPU time of the drive() calls the views make each tick. The sim is
## paused while the frames are timed, so its ticks do not land in one half more than the other;
## the machines stay working and their particles keep running. The halves alternate COST_ROUNDS
## times and each takes the median of its frames.
func _cost_check() -> void:
	Game.new_game(FREE)
	await _frames(3)
	_step_to(_noon())
	var sim: Sim = Game.sim
	var ids: Dictionary = {}
	var placed: Array[int] = []
	var col: int = 0
	var row: int = 0
	var kinds: Array[StringName] = COST_KINDS.duplicate()
	if _opts.has("cost_kinds"):
		kinds.clear()
		for k: String in str(_opts["cost_kinds"]).split(","):
			kinds.append(StringName(k))
	while placed.size() < COST_COUNT and row < 12:
		var def_id: StringName = kinds[placed.size() % kinds.size()]
		var id: int = _place(def_id, COST_ORIGIN + Vector2i(4 * col, 4 * row), 0)
		if id != 0:
			placed.append(id)
			ids[id] = def_id
		col += 1
		if col == 10:
			col = 0
			row += 1
	await _frames(100)
	for id: int in placed:
		_feed(sim, {ids[id]: id})
	await _frames(120)
	_aim_camera(Vector3(float(COST_ORIGIN.x) + 20.0, sim.height_at(COST_ORIGIN), float(COST_ORIGIN.y) + 12.0), 0.0, 34.0, 180.0, 16.0)
	Game.paused = true
	# Particles run only while seen, so the columns fill in view before anything is measured.
	await _frames(COLUMN_WARM_FRAMES)
	var rid: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var working: int = _count_working(placed)
	var fxs: Dictionary = {}
	var views: Array[Node3D] = []
	for id: int in placed:
		var v: Node3D = _views.call(&"view", id) as Node3D
		views.append(v)
		fxs[id] = _fx_of(v)
	var on_gpu: PackedFloat32Array = PackedFloat32Array()
	var on_cpu: PackedFloat32Array = PackedFloat32Array()
	var off_gpu: PackedFloat32Array = PackedFloat32Array()
	var off_cpu: PackedFloat32Array = PackedFloat32Array()
	for round_i: int in range(COST_ROUNDS):
		await _frame_cost(rid, 60, on_gpu, on_cpu)
		_show_fx(placed, fxs, false)
		await _frame_cost(rid, 60, off_gpu, off_cpu)
		_show_fx(placed, fxs, true)
	var gpu: float = _median(on_gpu) - _median(off_gpu)
	var cpu: float = _median(on_cpu) - _median(off_cpu)
	var drive_ms: float = _drive_cost(views)
	working = mini(working, _count_working(placed))
	Game.paused = false
	var added: float = gpu + cpu + drive_ms
	print("  cost: %d placed, %d working; frame medians with effects GPU %.3f CPU %.3f ms, without GPU %.3f CPU %.3f ms; drive %.3f ms a frame" % [placed.size(), working, _median(on_gpu), _median(on_cpu), _median(off_gpu), _median(off_cpu), drive_ms])
	_check("%d working machines' effects add at most %.1f ms a frame" % [COST_COUNT, COST_BUDGET_MS], placed.size() >= COST_COUNT and working >= COST_COUNT * 9 / 10 and added <= COST_BUDGET_MS, "%d placed, %d working, effects add %.3f ms (GPU %+.3f, CPU render %+.3f, drive %.3f)" % [placed.size(), working, added, gpu, cpu, drive_ms])


## Shows or hides the Fx nodes. Hidden particles neither draw nor run, so shown again they carry on
## from the state they had, and every measured frame has full columns.
func _show_fx(placed: Array[int], fxs: Dictionary, on: bool) -> void:
	for id: int in placed:
		var fx: Node3D = fxs[id]
		if fx != null:
			fx.visible = on


## The CPU milliseconds a frame spends in the effects' share of the views' ticks: apply_state on
## every view with its Fx node, less the same without it, times the ticks in a frame.
func _drive_cost(views: Array[Node3D]) -> float:
	var reps: int = 200
	var fxs: Array[Node3D] = []
	for v: Node3D in views:
		fxs.append(v.get(&"_fx") as Node3D)
	var with_fx: int = _time_apply(views, reps)
	for v: Node3D in views:
		v.set(&"_fx", null)
	var without: int = _time_apply(views, reps)
	for i: int in range(views.size()):
		views[i].set(&"_fx", fxs[i])
	var per_tick_ms: float = float(maxi(with_fx - without, 0)) / float(reps) / 1000.0
	return per_tick_ms * float(GameData.TICKS_PER_SECOND) / FRAME_RATE


func _time_apply(views: Array[Node3D], reps: int) -> int:
	var t0: int = Time.get_ticks_usec()
	for r: int in range(reps):
		for v: Node3D in views:
			v.call(&"apply_state", bool(v.get(&"working")), float(r % 10) * 0.1, float(v.get(&"satisfaction")))
	return Time.get_ticks_usec() - t0


static func _median(values: PackedFloat32Array) -> float:
	if values.is_empty():
		return 0.0
	var s: PackedFloat32Array = values.duplicate()
	s.sort()
	return s[s.size() / 2]


func _count_working(ids: Array[int]) -> int:
	var n: int = 0
	for id: int in ids:
		if bool((_views.call(&"view", id) as Node3D).get(&"working")):
			n += 1
	return n


## Appends `count` frames' GPU and CPU render milliseconds, after the frames effects take to ease in
## or out, and returns their means.
func _frame_cost(rid: RID, count: int, gpu_out: PackedFloat32Array = PackedFloat32Array(), cpu_out: PackedFloat32Array = PackedFloat32Array()) -> Vector2:
	await _frames(40)
	var gpu: float = 0.0
	var cpu: float = 0.0
	for k: int in range(count):
		await RenderingServer.frame_post_draw
		var g: float = RenderingServer.viewport_get_measured_render_time_gpu(rid)
		var c: float = RenderingServer.viewport_get_measured_render_time_cpu(rid)
		gpu_out.append(g)
		cpu_out.append(c)
		gpu += g
		cpu += c
	return Vector2(gpu / float(count), cpu / float(count))


# --- effect sheets ----------------------------------------------------------------------------

## A game at `day_tick` with every working kind placed and fed, past its build line. Def -> id.
func _working_game(day_tick: int) -> Dictionary:
	Game.new_game(FREE)
	await _frames(3)
	_step_to(day_tick)
	var ids: Dictionary = _place_workers(true)
	# Particles only run while some camera sees them, so the warm-up looks down the whole row.
	var mid: Vector3 = Vector3(float(SHEET_ROW.x + SHEET_STEP * WORKERS.size() / 2), 0.0, float(SHEET_ROW.y))
	_cam.look_at_from_position(mid + OVERVIEW_FROM, mid + Vector3(0.0, 8.0, 0.0), Vector3.UP)
	await _frames(100)
	await _keep_fed(Game.sim, ids, COLUMN_WARM_FRAMES)
	return ids


## A tile of working machine `id` framed to show its effect.
func _work_tile(id: int, caption: String, far: bool, ids: Dictionary) -> Image:
	var v: Node3D = _views.call(&"view", id) as Node3D
	var def_id: StringName = v.get(&"def_id")
	var def: GameData.MachineDef = Game.sim.data.machine(def_id)
	var reach: float = float(maxi(def.size.x, def.size.y))
	var c: Vector3 = v.global_position
	if far:
		_aim_clear(c, 7.0, 24.0, 20.0)
	else:
		_aim_clear(c, 0.7, 2.6 + reach * 1.7, 25.0)
	# The air sampler cannot work below Blue sky's pressure, so its look is set by hand on a paused
	# game, as a dev tool may.
	var forced: bool = not bool(v.get(&"working"))
	if forced:
		Game.paused = true
		v.call(&"apply_state", true, 0.5, 1.0)
		await _frames(TILE_WARM_FRAMES)
	else:
		await _keep_fed(Game.sim, ids, TILE_WARM_FRAMES)
	var img: Image = await _grab(caption + ("  (set working)" if forced else ""))
	if forced:
		Game.paused = false
	img.resize(300, 169, Image.INTERPOLATE_LANCZOS)
	return img


## Every working kind at noon, dusk and night: two kinds a row, three tiles each.
func _working_sheets() -> void:
	var times: Array[int] = [_noon(), _dusk(), _night()]
	var names: Array[String] = ["noon", "dusk", "night"]
	var by_kind: Dictionary = {}
	for t: int in range(times.size()):
		var ids: Dictionary = await _working_game(times[t])
		for def_id: StringName in ids:
			if not by_kind.has(def_id):
				by_kind[def_id] = []
			var far: bool = FAR_KINDS.has(def_id)
			(by_kind[def_id] as Array).append(await _work_tile(int(ids[def_id]), "%s  %s" % [def_id, names[t]], far, ids))
	var tiles: Array[Image] = []
	for def_id: StringName in by_kind:
		for img: Image in by_kind[def_id]:
			tiles.append(img)
	_save_sheet(tiles, 6, _out("working_effects.png"))


## One whole frame of working machine --def (default regolith_oven) from --dist metres (default
## 15), looking --h metres up it (default 4), at --time noon, dusk or night: for looking closely.
func _look_frame(path: String) -> void:
	var times: Dictionary = {"noon": _noon(), "dusk": _dusk(), "night": _night()}
	var day_tick: int = int(times.get(str(_opts.get("time", "noon")), _noon()))
	var plume: bool = _opts.has("plume")
	var ids: Dictionary = {}
	if plume:
		ids = await _plume_game(day_tick)
	else:
		ids = await _working_game(day_tick)
	var def_id: StringName = StringName(str(_opts.get("def", "regolith_oven")))
	var v: Node3D = _views.call(&"view", int(ids.get(def_id, 0))) as Node3D
	if v == null:
		_check("a %s to look at" % def_id, false, "not placed")
		return
	if plume:
		_plume_camera(v, float(_opts.get("dist", "120")))
	else:
		_aim_camera(v.global_position, float(_opts.get("h", "4")), float(_opts.get("dist", "15")), float(_opts.get("bearing", "20")), EYE)
	_caption.text = "%s  %s m" % [def_id, str(_opts.get("dist", "15"))]
	if _opts.has("force"):
		Game.paused = true
		v.call(&"apply_state", true, 0.5, 1.0)
	await _frames(int(_opts.get("hold", "3")))
	var fx: Node3D = _fx_of(v)
	if fx != null:
		for p: Node in fx.find_children("*", "GPUParticles3D", true, false):
			var gp: GPUParticles3D = p as GPUParticles3D
			print("  %s emitting %s ratio %.2f amount %d, particles in %s" % [gp.name, str(gp.emitting), gp.amount_ratio, gp.amount, str(gp.capture_aabb())])
		print("  working %s rate %.2f" % [str(v.get(&"working")), float(fx.get(&"rate"))])
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	print("SHEET %s err=%d" % [path, img.save_png(path)])


## The four terraformer columns from 120 m at noon, dusk and night.
func _plume_sheet(path: String) -> void:
	# One frame a time of day with all four in it, cut to the middle quarter at full resolution so
	# the sheet shows what the player sees, not a shrunk copy.
	var tiles: Array[Image] = []
	var names: Array[String] = ["noon", "dusk", "night"]
	var times: Array[int] = [_noon(), _dusk(), _night()]
	for i: int in range(times.size()):
		await _plume_game(times[i])
		_caption.text = "%s, %.0f m" % [names[i], PLUME_RANGE]
		await _frames(3)
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var size: Vector2i = img.get_size() / 2
		var cut: Image = img.get_region(Rect2i((img.get_size() - size) / 2, size))
		cut.blit_rect(img, Rect2i(0, 0, size.x, mini(PLUME_LABEL_H, size.y)), Vector2i.ZERO)
		tiles.append(cut)
	_save_sheet(tiles, 1, path)


## A fresh game at `day_tick` with the FAR_KINDS working in a column down the basin's west side.
func _plume_game(day_tick: int) -> Dictionary:
	Game.new_game(FREE)
	await _frames(3)
	_step_to(day_tick)
	var ids: Dictionary = {}
	for i: int in range(FAR_KINDS.size()):
		var id: int = _place(FAR_KINDS[i], PLUME_AT + Vector2i(0, PLUME_STEP * i), 0)
		if id != 0:
			ids[FAR_KINDS[i]] = id
	var mid: Vector3 = Vector3(float(PLUME_AT.x), 0.0, float(PLUME_AT.y + PLUME_STEP * (FAR_KINDS.size() - 1) / 2))
	_cam.look_at_from_position(mid + Vector3(PLUME_RANGE, EYE, 0.0), mid + Vector3(0.0, 8.0, 0.0), Vector3.UP)
	await _frames(100)
	await _keep_fed(Game.sim, ids, COLUMN_WARM_FRAMES)
	return ids


## The camera at eye height `metres` east of view `v`, looking at its column.
func _plume_camera(v: Node3D, metres: float) -> void:
	var c: Vector3 = v.global_position
	var from: Vector3 = c + Vector3(metres, 0.0, 0.0)
	var cell: Vector2i = Vector2i(floori(from.x), floori(from.z))
	_cam.look_at_from_position(Vector3(from.x, Game.sim.height_at(cell) + EYE, from.z), c + Vector3(0.0, 8.0, 0.0), Vector3.UP)


## A regolith oven's build line in six frames from start to finish, slowed ten times, at dusk.
func _dissolve_sheet(path: String) -> void:
	Game.new_game(FREE)
	await _frames(3)
	_step_to(_dusk())
	var at: Vector2i = _spot(0)
	Engine.time_scale = 0.1
	var id: int = _place(&"regolith_oven", at, 0)
	var v: Node3D = _views.call(&"view", id) as Node3D
	_aim_camera(v.global_position, 1.2, 7.0, 30.0, 1.7)
	await _await_build(v, 60)
	var tiles: Array[Image] = []
	for share: float in [0.05, 0.25, 0.45, 0.65, 0.85, 1.01]:
		while _build_share(v) < share and bool(v.call(&"is_building")):
			await get_tree().process_frame
		var img: Image = await _grab("build %.0f%%" % (minf(_build_share(v), 1.0) * 100.0) if bool(v.call(&"is_building")) else "built")
		img.resize(300, 169, Image.INTERPOLATE_LANCZOS)
		tiles.append(img)
	Engine.time_scale = 1.0
	_save_sheet(tiles, 6, path)


## How far view `v`'s build line has risen, 0 to 1; 1 once built.
static func _build_share(v: Node3D) -> float:
	var left: float = float(v.get(&"_build_left"))
	if left < 0.0:
		return 1.0
	return 1.0 - left / float(v.get(&"_build_seconds"))


## A smelter and a regolith oven at night, working, at power 1.0, 0.7, 0.4 and 0.
func _brownout_sheet(path: String) -> void:
	var ids: Dictionary = await _working_game(_night())
	Game.paused = true
	var tiles: Array[Image] = []
	for def_id: StringName in [&"smelter", &"regolith_oven"]:
		var v: Node3D = _views.call(&"view", int(ids.get(def_id, 0))) as Node3D
		if v == null:
			continue
		_aim_camera(v.global_position, 1.0, 6.5, 30.0, 1.7)
		for s: float in [1.0, 0.7, 0.4, 0.0]:
			v.call(&"apply_state", true, 0.6, s)
			tiles.append(await _grab("%s at power %.1f" % [def_id, s]))
	Game.paused = false
	_save_sheet(tiles, 4, path)


## The water extractor working at noon as the player meets it: from eye height at SET_EYE_DIST
## beside an electrolyser, a grow box and a pipe run to the lander's water port. Then from
## LINEUP_DIST in a row with the machines it must not be taken for.
func _set_sheet(path: String) -> void:
	Game.new_game(FREE)
	await _frames(3)
	_step_to(_noon())
	var sim: Sim = Game.sim
	var lander: GameData.MachineDef = sim.data.machine(sim.data.rules.lander)
	var water: Dictionary = {}
	for p: Dictionary in Grid.place_ports(lander.fluid_ports, lander.size, sim.data.map.lander_cell, sim.data.map.lander_rotation):
		if p.get("fluid", &"") == &"water":
			water = p
	var ex: GameData.MachineDef = sim.data.machine(&"water_extractor")
	# Turned so its port faces the lander's, SET_RUN pipe cells east of it along the same row.
	var turn: int = posmod(Grid.opposite(int(water["side"])) - int(ex.fluid_ports[0]["side"]), 4)
	var outside: Vector2i = water["outside"]
	var run_end: Vector2i = outside + Grid.dir_vec(int(water["side"])) * (SET_RUN - 1)
	var at_zero: Dictionary = Grid.place_ports(ex.fluid_ports, ex.size, Vector2i.ZERO, turn)[0]
	var zero_outside: Vector2i = at_zero["outside"]
	var ex_origin: Vector2i = run_end - zero_outside
	var ids: Dictionary = {}
	ids[&"water_extractor"] = _place(&"water_extractor", ex_origin, turn)
	for k: int in range(SET_RUN):
		_place(&"pipe", outside + Grid.dir_vec(int(water["side"])) * k, 0)
	ids[&"electrolyser"] = _place(&"electrolyser", outside + Vector2i(SET_RUN - 3, -4), 0)
	ids[&"grow_box"] = _place(&"grow_box", outside + Vector2i(SET_RUN - 3, 2), 0)
	var v: Node3D = _views.call(&"view", int(ids[&"water_extractor"])) as Node3D
	var tiles: Array[Image] = []
	if v != null:
		_aim_camera(v.global_position, 0.5, SET_EYE_DIST, SET_BEARING)
		await _frames(100)
		await _keep_fed(sim, ids, TILE_WARM_FRAMES)
		tiles.append(await _grab_full("water extractor, %.0f m, eye height" % SET_EYE_DIST))
	else:
		_check("a water extractor for the set", false, "not placed")
	# The lineup, working where it can, on open ground east of the set.
	var row: Dictionary = {}
	for i: int in range(LINEUP.size()):
		var at: Vector2i = LINEUP_AT + Vector2i(LINEUP_STEP * i, 0)
		row[LINEUP[i]] = _place(LINEUP[i], at, 0)
	var mid: Vector2i = LINEUP_AT + Vector2i(LINEUP_STEP * (LINEUP.size() - 1) / 2 + 1, 1)
	_aim_camera(Vector3(float(mid.x), sim.height_at(mid), float(mid.y)), 1.0, LINEUP_DIST, 0.0)
	await _frames(100)
	await _keep_fed(sim, row, TILE_WARM_FRAMES)
	var names: PackedStringArray = []
	for d: StringName in LINEUP:
		names.append(String(d).replace("_", " "))
	tiles.append(await _grab_full("%.0f m: %s" % [LINEUP_DIST, ", ".join(names)]))
	for t: Image in tiles:
		t.resize(1200, 675, Image.INTERPOLATE_LANCZOS)
	_save_sheet(tiles, 1, path)


## The tank at noon between a working water extractor and electrolyser, with the extractor's pipe
## joined to the tank's north-west nozzle and the other nozzles open.
func _tank_sheet(path: String) -> void:
	Game.new_game(FREE)
	await _frames(3)
	_step_to(_noon())
	var sim: Sim = Game.sim
	var row: Dictionary = {}
	for i: int in range(TANK_ROW.size()):
		row[TANK_ROW[i]] = _place(TANK_ROW[i], LINEUP_AT + Vector2i(TANK_STEP * i, 0), 0)
	var ex: GameData.MachineDef = sim.data.machine(&"water_extractor")
	var ex_out: Vector2i = Grid.place_ports(ex.fluid_ports, ex.size, LINEUP_AT, 0)[0]["outside"]
	var tank_at: Vector2i = LINEUP_AT + Vector2i(TANK_STEP * TANK_ROW.find(&"tank"), 0)
	for x: int in range(ex_out.x, tank_at.x + 1):
		_place(&"pipe", Vector2i(x, ex_out.y), 0)
	var v: Node3D = _views.call(&"view", int(row.get(&"tank", 0))) as Node3D
	if v == null:
		_check("a tank for the sheet", false, "not placed")
		return
	# --dist=<m> takes that distance alone at full size, for looking closely.
	var dists: Array[float] = TANK_DISTS
	if _opts.has("dist"):
		dists = [float(_opts["dist"])]
	var tiles: Array[Image] = []
	for dist: float in dists:
		for side: String in TANK_SIDES:
			_aim_camera(v.global_position, 1.0, dist, float(TANK_SIDES[side]))
			await _keep_fed(sim, row, TILE_WARM_FRAMES)
			var img: Image = await _grab_full("tank, %s m, eye height, from the %s" % [str(dist).trim_suffix(".0"), side])
			if not _opts.has("dist"):
				img.resize(TANK_TILE.x, TANK_TILE.y, Image.INTERPOLATE_LANCZOS)
			tiles.append(img)
	_save_sheet(tiles, TANK_SIDES.size(), path)


# --- inserter swing ---------------------------------------------------------------------------

func _place(def_id: StringName, origin: Vector2i, rotation: int) -> int:
	var r: Dictionary = Game.send(Cmd.place(def_id, origin, rotation))
	if not bool(r.get("ok", false)):
		print("  note: place %s at %s refused: %s" % [def_id, str(origin), str(r.get("error", ""))])
	return int(r.get("id", 0))


## The origin that puts `def_id` (rotation 0) over `cell` with the middle of its edge facing back
## along `toward` on that cell.
func _origin_over(sim: Sim, def_id: StringName, cell: Vector2i, toward: int) -> Vector2i:
	var size: Vector2i = sim.data.machine(def_id).size
	match toward:
		Grid.N:
			return Vector2i(cell.x - (size.x - 1) / 2, cell.y - size.y + 1)
		Grid.S:
			return Vector2i(cell.x - (size.x - 1) / 2, cell.y)
		Grid.E:
			return Vector2i(cell.x, cell.y - (size.y - 1) / 2)
	return Vector2i(cell.x - size.x + 1, cell.y - (size.y - 1) / 2)


## An inserter at `at` facing `r` with `back` behind it and `front` before it, placed through Game.
func _lay_inserter(sim: Sim, at: Vector2i, r: int, back: StringName, front: StringName) -> Dictionary:
	var fwd: Vector2i = Grid.dir_vec(r)
	var whats: Array[StringName] = [back, front]
	var cells: Array[Vector2i] = [at - fwd, at + fwd]
	var toward: Array[int] = [Grid.opposite(r), r]
	var ids: Array[int] = [0, 0]
	for i: int in range(2):
		match whats[i]:
			&"empty":
				pass
			&"belt":
				ids[i] = _place(&"belt", cells[i], Grid.turn(r, 1))
			&"belt_along":
				ids[i] = _place(&"belt", cells[i], r)
			_:
				ids[i] = _place(whats[i], _origin_over(sim, whats[i], cells[i], toward[i]), 0)
	var id: int = _place(&"inserter", at, r)
	return {"id": id, "at": at, "r": r, "cells": cells, "ids": ids, "whats": whats, "name": "%s > %s r%d" % [back, front, r]}


## The solid parts of view `id` within reach of an inserter at `at`.
func _solid_near(id: int, at: Vector2i) -> Geo.Soup:
	var v: Node3D = _views.call(&"view", id) as Node3D
	var model: Node3D = v.get(&"model") as Node3D
	var whole: Geo.Soup = Geo.soup_of(model, model.global_transform, NEIGHBOUR_SKIP)
	var reach: AABB = AABB(Vector3(float(at.x) - 1.2, -1.0, float(at.y) - 1.2), Vector3(3.4, 4.0, 3.4))
	var keep: PackedVector3Array = PackedVector3Array()
	for t: int in range(whole.count()):
		if whole.tri_box(t).intersects(reach):
			keep.append(whole.tris[t * 3])
			keep.append(whole.tris[t * 3 + 1])
			keep.append(whole.tris[t * 3 + 2])
	var out: Geo.Soup = Geo.Soup.new()
	out.add(keep, Transform3D.IDENTITY)
	return out


static func _crossing(a: Geo.Soup, b: Geo.Soup) -> int:
	if a.count() == 0 or b.count() == 0 or not a.box.intersects(b.box):
		return 0
	return Geo.crossings(a, b, a.box.intersection(b.box).grow(0.01), 20)


## How far the held item of view `v` stands short of `solid` along `dir`: rays from the plane of
## the item's front, across the hand's width, from just under the item up to the top of the arm
## over it. So an intake's floor lip and hood count as its face and the open mouth between them
## does not. INF when nothing is in front.
func _gap_ahead(v: Node3D, solid: Geo.Soup, dir: Vector3) -> float:
	var held: MeshInstance3D = v.call(&"held_node") as MeshInstance3D
	if held == null or not held.visible:
		return INF
	var item: Geo.Soup = Geo.soup_of(held, held.global_transform)
	var across: Vector3 = Vector3.UP.cross(dir).normalized()
	var c: Vector3 = item.box.get_center()
	var front: Vector3 = c + dir * absf(item.box.size.dot(dir.abs())) * 0.5
	var arm: Node3D = (v.get(&"model") as Node3D).get_node(^"Arm") as Node3D
	var lifted: float = Geo.soup_of(arm, arm.global_transform).box.end.y
	var best: float = INF
	var w: float = -EntityView.FACE_HALF_WIDTH
	while w <= EntityView.FACE_HALF_WIDTH + 0.001:
		var h: float = item.box.position.y - 0.02
		while h <= lifted:
			var from: Vector3 = Vector3(front.x, h, front.z) + across * w
			best = minf(best, Geo.ray_hit(solid, from, dir))
			h += 0.025
		w += 0.025
	return best


## Every SWING_CASES layout at four rotations, swung through SWING_STEPS poses with each
## SWING_ITEMS item. Nothing of the arm, hand or held item may pass through a neighbour or the
## inserter's own base; on a belt the finger tips set the item down within BELT_HANDOVER of where
## the belt draws it; at a machine the item stops 0 to FACE_GAP_MAX short of its face.
func _swing_check(sheet_path: String) -> void:
	Game.new_game(FREE)
	await _frames(3)
	_step_to(_noon())
	Game.paused = true
	var sim: Sim = Game.sim
	var layouts: Array[Dictionary] = []
	var only: String = str(_opts.get("cases", ""))
	for i: int in range(SWING_CASES.size()):
		if only != "" and not only.split(",").has(str(i)):
			continue
		for r: int in range(4):
			layouts.append(_lay_inserter(sim, Vector2i(20 + 8 * r, -44 + 8 * i), r, SWING_CASES[i][0], SWING_CASES[i][1]))
	# Past the build line, then the views stop posing arms so pose_swing's pose stays.
	await _frames(100)
	_views.set_process(false)
	var clips: Array[String] = []
	var handovers: Array[String] = []
	var worst_tip: float = 0.0
	var gap_lo: float = INF
	var gap_hi: float = 0.0
	var poses: int = 0
	var started: int = Time.get_ticks_msec()
	for lay: Dictionary in layouts:
		var id: int = lay["id"]
		var v: Node3D = _views.call(&"view", id) as Node3D
		if v == null:
			clips.append("%s: no inserter placed" % str(lay["name"]))
			continue
		var at: Vector2i = lay["at"]
		var model: Node3D = v.get(&"model") as Node3D
		var body: MeshInstance3D = model.get_node(^"Body") as MeshInstance3D
		var solids: Array[Array] = [["own base", Geo.soup_of(body, body.global_transform)]]
		var ids: Array[int] = lay["ids"]
		var whats: Array[StringName] = lay["whats"]
		var end_solid: Array[Geo.Soup] = [null, null]
		for i: int in range(2):
			if ids[i] != 0:
				end_solid[i] = _solid_near(ids[i], at)
				solids.append([str(whats[i]), end_solid[i]])
		var arm: Node3D = model.get_node(^"Arm") as Node3D
		v.call(&"pose_swing", 0.0, &"")
		if _opts.has("verbose"):
			print("  %s ends %s" % [str(lay["name"]), str(v.get(&"_ends"))])
		for item: StringName in SWING_ITEMS:
			for k: int in range(SWING_STEPS + 1):
				var q: float = float(k) / float(SWING_STEPS)
				v.call(&"pose_swing", q, item)
				poses += 1
				var parts: Array[Array] = [["arm", Geo.soup_of(arm, arm.global_transform)]]
				var held: MeshInstance3D = v.call(&"held_node") as MeshInstance3D
				if held != null and held.visible:
					parts.append(["item", Geo.soup_of(held, held.global_transform)])
				for s: Array in solids:
					for p: Array in parts:
						var n: int = _crossing(p[1] as Geo.Soup, s[1] as Geo.Soup)
						if n > 0:
							var what: String = str(p[0])
							if what == "arm":
								for part: Node in [arm] + arm.find_children("*", "MeshInstance3D", true, false):
									var pm: MeshInstance3D = part as MeshInstance3D
									var one: Geo.Soup = Geo.Soup.new()
									one.add(Geo.mesh_tris(pm.mesh), pm.global_transform)
									if _crossing(one, s[1] as Geo.Soup) > 0:
										what += " " + String(pm.name)
							clips.append("%s, %s at q %.3f: %s through %s" % [str(lay["name"]), item, q, what, str(s[0])])
			for i: int in range(2):
				if whats[i] == &"empty":
					continue
				var dir: Vector3 = (v.global_basis * (Vector3.BACK if i == 0 else Vector3.FORWARD)).normalized()
				var belt: bool = whats[i] == &"belt" or whats[i] == &"belt_along"
				var q_end: float = 1.0 if i == 1 else 0.0
				v.call(&"pose_swing", q_end, item)
				var cells: Array[Vector2i] = lay["cells"]
				if belt:
					var side: int = int(lay["r"]) if i == 0 else Grid.opposite(int(lay["r"]))
					var hp: Vector3 = Placement.belt_hand_point(sim, cells[i], side)
					var off: float = (v.call(&"arm_tip") as Vector3).distance_to(hp)
					worst_tip = maxf(worst_tip, off)
					if off > BELT_HANDOVER:
						handovers.append("%s, %s: tip %.3f m from the belt's handover point" % [str(lay["name"]), item, off])
				else:
					var gap: float = _gap_ahead(v, end_solid[i], dir)
					gap_lo = minf(gap_lo, gap)
					gap_hi = maxf(gap_hi, gap if gap < INF else 0.0)
					if gap < 0.0 or gap > FACE_GAP_MAX:
						handovers.append("%s, %s, %s end: item %.3f m short of the face" % [str(lay["name"]), item, "pick-up" if i == 0 else "drop", gap])
	print("  %d poses in %d ms; belt handover worst %.3f m; machine face gap %.3f to %.3f m" % [poses, Time.get_ticks_msec() - started, worst_tip, gap_lo, gap_hi])
	_check("the arm, hand and held item pass through nothing at any pose", clips.is_empty(), "%d clips: %s" % [clips.size(), "; ".join(clips.slice(0, 8))])
	_check("items change hands at the belt's point and just short of a machine", handovers.is_empty(), "%d: %s" % [handovers.size(), "; ".join(handovers.slice(0, 8))])
	if sheet_path != "" and DisplayServer.get_name() != "headless":
		await _swing_sheet(layouts, sheet_path)
	_views.set_process(true)
	Game.paused = false


func _swing_sheet(layouts: Array[Dictionary], path: String) -> void:
	var tiles: Array[Image] = []
	var shares: Array[float] = [0.0, EntityView.SWING_LIFT * 0.5, EntityView.SWING_LIFT, 0.5, EntityView.SWING_OUT, 1.0]
	for lay: Dictionary in layouts:
		if int(lay["r"]) != 1 or int(lay["id"]) == 0:
			continue
		var v: Node3D = _views.call(&"view", int(lay["id"])) as Node3D
		var at: Vector2i = lay["at"]
		var ground: Vector3 = Vector3(float(at.x) + 0.5, v.global_position.y, float(at.y) + 0.5)
		for q: float in shares:
			v.call(&"pose_swing", q, &"frame")
			_aim_camera(ground, 0.55, 2.6, 0.0, 1.1)
			var img: Image = await _grab("%s  q %.2f" % [str(lay["name"]), q], 2.0)
			img.resize(300, 169, Image.INTERPOLATE_LANCZOS)
			tiles.append(img)
	_save_sheet(tiles, 6, path)
