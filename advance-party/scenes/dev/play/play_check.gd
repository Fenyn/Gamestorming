## Scripted run of the first playable loop in world.tscn: placing, ghosts, blueprints, belts,
## inserters, hand mining and removal, driven through the player's and the HUD's own signals.
##   G:\Godot\Godot_v4.6.2-stable_win64_GDSCRIPTONLY.exe --path advance-party --position -4000,-4000 --resolution 1600x900 --fixed-fps 60 res://scenes/dev/play/play_check.tscn
## Options after "--": --mode=shots saves the screenshots in shots/ (same window flags).
##                     --mode=survival saves the dropped pack and blackout sheets in shots/.
##                     --mode=joins saves the pipe, side feed and first view sheets in shots/.
##                     --mode=perf prints the frame time over a 500-cell belt layout at noon
##                     and at night (--resolution 1920x1080 --disable-vsync, no --fixed-fps).
##                     --mode=outline --tag=before|after saves the ghost outline tiles in
##                     shots/ghost_outline/ and the before and after sheet
##                     shots/ghost_outline_sheet.png (--resolution 1920x1080); after also prints
##                     the outline's contrast. --mode=outline_perf prints the frame time with 60
##                     blueprints in view (as perf).
##                     --mode=power saves shots/power_sheet.png: no-power signs, pole reach and
##                     the links between poles.
##                     --mode=power_perf prints the frame time with 60 unpowered machines and 12
##                     poles' reach and links in view, with and without the signs, rings and
##                     links (as perf).
##                     --only=<section> runs one section: packed, splitter, blackout, recover,
##                     pack_load, dust, drill, belts, inserter, pipes, side_feed, jam, pack_rest,
##                     hand_over, aim, aim_through, life, pump, body, dev_keys, spawn, bad_save,
##                     start, ghost_look, power, onboarding. The life section also saves
##                     shots/life_support_sheet.png; onboarding saves shots/onboarding/.
extends Node

const Placement = preload("res://scripts/views/placement.gd")
const Looks = preload("res://scripts/views/looks.gd")
const EntityView = preload("res://scripts/views/entity_view.gd")
const ViewsScript = preload("res://scripts/views/views.gd")
const BeltItems = preload("res://scripts/views/belt_items.gd")
const BuildMode = preload("res://scripts/build/build_mode.gd")
const PlayerScript = preload("res://scripts/player/player.gd")
const WorldScript = preload("res://scripts/world/world.gd")
const DevKeys = preload("res://scripts/dev/dev_keys.gd")
const SurvivalScript = preload("res://scripts/world/survival_view.gd")

const SHOT_DIR: String = "res://scenes/dev/play/shots/"
## The checks save here, never over the player's own slot.
const CHECK_SAVE: String = "user://play_check_save.bin"
const FREE: Dictionary = {"free_build": true, "free_power": true, "all_unlocked": true}
const EPS: float = 0.002

# Hand-worked from data/map.json, data/machines.json, data/rules.json and basin.tscn.
const LANDER_CELL: Vector2i = Vector2i(-2, -2)
## The 5 x 5 lander at cell (-2, -2) has its footprint centre at (-2 + 2.5, -2 + 2.5).
const LANDER_CENTRE: Vector2 = Vector2(0.5, 0.5)
## world.tscn's spawn: south-west of the lander, facing 22 degrees north of east toward the gate.
const SPAWN_XZ: Vector2 = Vector2(-4.5, 9.0)
## Belt rails stand 0.30 m over a belt's base and items ride on the surface at 0.225 m, so an item
## lifted 0.005 m clear of a rail rides 0.08 m over the surface. A fitting reaches 0.30 m in.
const RAIL_LIFT: float = 0.08
const FITTING_DEPTH: float = 0.30
## Its centre (93.5, 0.5) is 93.5 m out, past the 90 m build disc.
const OUTSIDE_CELL: Vector2i = Vector2i(93, 0)
const DRILL_ORIGIN: Vector2i = Vector2i(-42, -22)
## A 2 x 2 drill at (-42, -22) covers x -42..-40 and z -22..-20.
const DRILL_RECT: Rect2 = Rect2(-42.0, -22.0, 2.0, 2.0)
## rules.json hand_mine_seconds 1 at 20 ticks a second.
const HAND_MINE_TICKS: int = 20
## machines.json belts run 2 cells a second: 1/30 cell a frame at 60 fps. Across a corner the
## chord the check measures along runs up to 1.4 times faster, so 0.1 still catches a slot pop (0.5).
const MAX_STEP: float = 0.1
## machines.json crate cost.
const CRATE_PLATES: int = 4
## The splitter layout's splitter; its drill stands on the iron deposit 3 cells south.
const SPLITTER_CELL: Vector2i = Vector2i(-44, -21)
## Where the player is when air runs out: open ground west of the lander, lifted so the pack has
## to fall to the terrain under them.
const FALL_XZ: Vector2 = Vector2(-34.5, -16.5)
const FALL_LIFT: float = 4.0
## A cell clear of the fall point and the lander, for the crate the start check saves.
const START_CRATE: Vector2i = Vector2i(-30, -16)
## Open build ground east of the lander: a 4 x 4 grid of pipe shapes, 4 cells apart, at x 39..53
## and z -1..13, clear of the basalt at x 39..50, z 24..35.
const PIPE_FIELD: Vector2i = Vector2i(40, 0)
## Pipe link bits N 1, E 2, S 4, W 8 to [piece, quarter turns clockwise]. At rest the straight
## joins N S, the elbow S W, the tee S W E; a turn takes each side one step clockwise. One link or
## none runs straight along the link, or along the pipe's own rotation 0 (north).
const PIPE_WANT: Array = [["pipe_straight", 0], ["pipe_straight", 0], ["pipe_straight", 1], ["pipe_elbow", 2],
	["pipe_straight", 0], ["pipe_straight", 0], ["pipe_elbow", 3], ["pipe_tee", 3],
	["pipe_straight", 1], ["pipe_elbow", 1], ["pipe_straight", 1], ["pipe_tee", 2],
	["pipe_elbow", 0], ["pipe_tee", 1], ["pipe_tee", 0], ["pipe_cross", 0]]
## The edges each of those shapes has a pipe end on: the links, or N S and E W for the straights.
const PIPE_ENDS: Array[int] = [5, 5, 10, 3, 5, 5, 6, 7, 10, 9, 10, 11, 12, 13, 14, 15]
## A 2 x 2 tank south of the pipe grid.
const TANK_CELL: Vector2i = Vector2i(44, 20)
## Where each machine stands for the aiming check: open ground north-east of the lander.
const AIM_FIELD: Vector2i = Vector2i(60, -20)
## Built for free but with no power: a smelter takes ore but never smelts it.
const UNPOWERED: Dictionary = {"free_build": true, "free_power": false, "all_unlocked": true}
## The blocked intake check: belts from a crate to the smelter, and how long the jam is watched.
const JAM_BELTS: int = 3
const JAM_SECONDS: int = 5
## The pack check's crate, on the aiming field, and how far from the player a pack may land.
const PACK_CRATE: Vector2i = Vector2i(60, -20)
const PACK_RADIUS: float = 1.5
## Hand-worked from the collider boxes of wind_turbine.tscn and drill.tscn. A turbine at
## AIM_TURBINE, on the iron, has nothing between 0.08 m and its rotor (2.1 m) along a line 0.3 m
## north of its centre; a drill has nothing between 0.25 m and 0.75 m along a line 0.45 m south of
## its centre. Views along those lines from the east reach a belt two cells west of the turbine
## and one west of the drill.
const AIM_TURBINE: Vector2i = Vector2i(-42, -18)
const TURBINE_GAP_Z: float = -17.3
const DRILL_GAP_Z: float = -20.55
## Free ends of the 16 link shapes in PIPE_WANT, a bit per side: the straight's ends less its link.
const PIPE_CAPS: Array[int] = [5, 4, 8, 0, 1, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0]
## The life support set by the lander. The lander's oxygen port is served from (0, 3) and its water
## port from (3, 0). The electrolyser, turned twice, takes water in from (2, 5) and puts oxygen out
## to (-1, 6); the grow box takes water from (3, 2); the extractor puts water out to (2, 6).
const LIFE_ELECTROLYSER: Vector2i = Vector2i(0, 5)
const LIFE_GROW_BOX: Vector2i = Vector2i(4, 1)
const LIFE_EXTRACTOR: Vector2i = Vector2i(2, 7)
## Each pipe with the sides it joins (N 1, E 2, S 4, W 8), worked out from the layout.
const LIFE_WATER: Dictionary = {Vector2i(3, 0): 12, Vector2i(3, 1): 5, Vector2i(3, 2): 7, Vector2i(3, 3): 9,
	Vector2i(2, 3): 6, Vector2i(2, 4): 5, Vector2i(2, 5): 13, Vector2i(2, 6): 5}
const LIFE_OXYGEN: Dictionary = {Vector2i(0, 3): 9, Vector2i(-1, 3): 6, Vector2i(-1, 4): 5, Vector2i(-1, 5): 5, Vector2i(-1, 6): 3}
## Each port pipe, the side its end meets the fitting on, and the fitting's edge midpoint.
const LIFE_PORTS: Array = [["lander oxygen", Vector2i(0, 3), Grid.N, Vector2(0.5, 3.0)], ["lander water", Vector2i(3, 0), Grid.W, Vector2(3.0, 0.5)],
	["electrolyser water", Vector2i(2, 5), Grid.W, Vector2(2.0, 5.5)], ["electrolyser oxygen", Vector2i(-1, 6), Grid.E, Vector2(0.0, 6.5)],
	["grow box water", Vector2i(3, 2), Grid.E, Vector2(4.0, 2.5)], ["extractor water", Vector2i(2, 6), Grid.S, Vector2(2.5, 7.0)]]
## Touches the oxygen pipe at (0, 3) and the water pipe at (2, 3).
const LIFE_BRIDGE: Vector2i = Vector2i(1, 3)
## The lander's oxygen pipe at (0, 3) and its water line from (3, 0) round to (2, 3): each touches
## the bridge, so a built bridge would join the two.
const LIFE_LINES: Array[Vector2i] = [Vector2i(0, 3), Vector2i(3, 0), Vector2i(3, 1), Vector2i(3, 2), Vector2i(3, 3), Vector2i(2, 3)]
## A pipe two cells south of the bridge that touches nothing.
const LIFE_LONE: Vector2i = Vector2i(1, 5)
const LIFE_SECONDS: int = 60
## A 2 x 2 pump on the north rim of the pond (centre (-5, 62), radius 18): its cell centres are
## 17.5 m and 16.5 m from the pond's centre, and its port's outside cell (-6, 43) is 18.5 m out,
## a build cell.
const PUMP_ORIGIN: Vector2i = Vector2i(-6, 44)
const PUMP_SHORE: Vector2i = Vector2i(-6, 43)
## The pipe drag check: the lander's oxygen port feeds a line down x 0 from (0, 3) to (0, 6), its
## water port a line down x 3 from (3, 0) to (3, 6). A drag along z 6 from x -1 to x 4 joins (-1, 6)
## and (1, 6) to the oxygen line and (4, 6) to the water line, and passes over both lines; (2, 6)
## would join the two, so the sim refuses it. Each cell with the piece, turn and caps it should end
## with, worked out from PIPE_WANT and PIPE_CAPS by its links.
const DRAG_OXYGEN: Array[Vector2i] = [Vector2i(0, 3), Vector2i(0, 4), Vector2i(0, 5), Vector2i(0, 6)]
const DRAG_WATER: Array[Vector2i] = [Vector2i(3, 0), Vector2i(3, 1), Vector2i(3, 2), Vector2i(3, 3), Vector2i(3, 4), Vector2i(3, 5), Vector2i(3, 6)]
const DRAG_WANT: Array[String] = ["(-1, 6) pipe_straight 1 caps 8", "(0, 6) pipe_tee 2 caps 0", "(1, 6) pipe_straight 1 caps 2",
	"(2, 6) none", "(3, 6) pipe_elbow 2 caps 0", "(4, 6) pipe_straight 1 caps 2"]
## The body check's data: rules.player changed to walk 3 m/s, sprint 7 m/s and gravity 12 m/s².
const BODY_RULES: Dictionary = {"walk_speed": 3, "sprint_speed": 7, "gravity": 12}
## Flat build ground east of the lander; the runs go east from here along z 8.5.
const BODY_START: Vector2 = Vector2(20.5, 8.5)


class ErrorCatcher extends Logger:
	var errors: Array[String] = []
	## While true, errors land in `expected` instead: a check that feeds in a broken save.
	var expecting: bool = false
	var expected: Array[String] = []
	var _mutex: Mutex = Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == Logger.ERROR_TYPE_WARNING:
			return
		_mutex.lock()
		if expecting:
			expected.append("%s:%d %s %s" % [file, line, code, rationale])
		else:
			errors.append("%s:%d %s %s" % [file, line, code, rationale])
		_mutex.unlock()


## A belt line for the motion check: cells in travel order with the side items enter each by.
class Line:
	extends RefCounted
	var cells: Array[Vector2i] = []
	var entries: Array[int] = []
	var exits: Array[int] = []
	var last: Array[float] = []
	var biggest: float = 0.0


var _catcher: ErrorCatcher = ErrorCatcher.new()
## The mouse switches world.tscn gave the world, the player and the HUD.
var _scene_mouse: Array[bool] = []
var _opts: Dictionary = {}
var _failures: int = 0
var _refused: Array[StringName] = []
## The detail each refusal came with, cleared only by the checks that read it.
var _refused_details: Array = []
var _opened: Array[int] = []

@onready var _world: Node3D = $World
@onready var _player: PlayerScript = $World/Player as PlayerScript
@onready var _head: Node3D = $World/Player/Head
@onready var _views: ViewsScript = $World/Views as ViewsScript
@onready var _build: BuildMode = $World/BuildMode as BuildMode
@onready var _top: Camera3D = $TopCamera
@onready var _ws: WorldScript = $World as WorldScript
@onready var _hud: Control = $World/UI/Hud
@onready var _visor: Control = $World/UI/Visor
@onready var _survival: SurvivalScript = $World/SurvivalView as SurvivalScript


func _init() -> void:
	OS.add_logger(_catcher)


func _enter_tree() -> void:
	# Runs before the world's, player's and HUD's _ready, which is where they would take the mouse.
	# What world.tscn set is kept for the mouse check, then every switch is forced off.
	var world: Node = get_node("World")
	var player: Node = get_node("World/Player")
	var hud: Node = get_node("World/UI/Hud")
	_scene_mouse = [bool(world.get(&"manage_mouse")), bool(player.get(&"capture_mouse_when_enabled")), bool(hud.get(&"manage_mouse"))]
	world.set(&"manage_mouse", false)
	player.set(&"capture_mouse_when_enabled", false)
	hud.set(&"manage_mouse", false)
	Game.autosave_seconds = 0.0
	Game.save_path = CHECK_SAVE


func _ready() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			var eq: int = arg.find("=")
			_opts[arg.substr(2, eq - 2)] = arg.substr(eq + 1)
	EventBus.command_refused.connect(_on_refused)
	EventBus.machine_open_requested.connect(_on_opened)
	_run.call_deferred()


## `detail` is null when the emitter left it out.
func _on_refused(error: StringName, detail: Variant = null) -> void:
	_refused.append(error)
	_refused_details.append(detail)


func _on_opened(id: int) -> void:
	_opened.append(id)


func _run() -> void:
	await _frames(10)
	match str(_opts.get("mode", "")):
		"perf":
			await _perf()
			get_tree().quit()
			return
		"shots":
			await _shots()
			_finish()
			return
		"survival":
			await _survival_shots()
			_finish()
			return
		"joins":
			await _joins_shots()
			_finish()
			return
		"ghost":
			await _ghost_sheet(str(_opts.get("out", ProjectSettings.globalize_path(SHOT_DIR) + "ghost_blocked_sheet.png")))
			_finish()
			return
		"outline":
			await _outline_shots(str(_opts.get("tag", "after")))
			_finish()
			return
		"outline_perf":
			await _outline_perf()
			get_tree().quit()
			return
		"power":
			await _power_shots()
			_finish()
			return
		"power_perf":
			await _power_perf()
			get_tree().quit()
			return
	if _opts.has("only"):
		await _run_only(str(_opts["only"]))
		_finish()
		return
	_check_fresh()
	await _check_place_drill()
	await _check_ghost()
	await _check_blueprint()
	Game.new_game(FREE)
	await _frames(3)
	_check_rotation()
	await _check_belt_shapes()
	await _check_belt_items()
	await _check_hand_mining()
	await _check_inserter()
	await _check_remove()
	await _check_new_game()
	await _check_hud_joins()
	await _check_save_load()
	await _check_dev_keys()
	await _check_packed_items()
	await _check_splitter_exit()
	await _check_blackout()
	await _check_recover_pack()
	await _check_pack_load()
	await _check_pack_rest()
	await _check_visor_dust_paused()
	await _check_pipe_pieces()
	await _check_side_feed()
	await _check_blocked_intake()
	await _check_hand_over()
	await _check_aim_every_machine()
	await _check_aim_through()
	await _check_life_support()
	await _check_pump_on_pan()
	await _check_body_rules()
	await _check_ghost_look()
	await _check_power()
	await _check_onboarding()
	await _check_spawn_view()
	await _check_bad_save()
	await _check_dev_scene_never_autosaves()
	# Last: it frees this scene's world to start main.tscn's.
	await _check_continue_on_start()
	_finish()


## One section by name, for working on it: --only=packed and so on.
func _run_only(section: String) -> void:
	match section:
		"packed":
			await _check_packed_items()
		"splitter":
			await _check_splitter_exit()
		"blackout":
			await _check_blackout()
		"recover":
			await _check_blackout()
			await _check_recover_pack()
		"pack_load":
			await _check_blackout()
			await _check_pack_load()
		"dust":
			await _check_visor_dust_paused()
		"drill":
			await _check_place_drill()
		"belts":
			Game.new_game(FREE)
			await _frames(3)
			await _check_belt_items()
		"inserter":
			# The inserter feeds the ore the belt check's crates collect.
			Game.new_game(FREE)
			await _frames(3)
			await _check_belt_items()
			await _check_inserter()
		"pipes":
			await _check_pipe_pieces()
		"side_feed":
			await _check_side_feed()
		"jam":
			await _check_blocked_intake()
		"pack_rest":
			await _check_pack_rest()
		"hand_over":
			await _check_hand_over()
		"aim":
			await _check_aim_every_machine()
		"aim_through":
			await _check_aim_through()
		"life":
			await _check_life_support()
		"pump":
			await _check_pump_on_pan()
		"body":
			await _check_body_rules()
		"dev_keys":
			await _check_dev_keys()
		"spawn":
			await _check_spawn_view()
		"bad_save":
			await _check_bad_save()
		"start":
			await _check_dev_scene_never_autosaves()
			await _check_continue_on_start()
		"ghost_look":
			await _check_ghost_look()
		"power":
			await _check_power()
		"onboarding":
			await _check_onboarding()
		_:
			_check("a section called %s" % section, false, "no such section")


func _finish() -> void:
	var first: String = _catcher.errors[0] if not _catcher.errors.is_empty() else "none"
	_check("no script or shader errors", _catcher.errors.is_empty(), "%d errors, first: %s" % [_catcher.errors.size(), first])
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


func _ground(x: float, z: float) -> float:
	var space: PhysicsDirectSpaceState3D = _world.get_world_3d().direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(x, 400.0, z), Vector3(x, -50.0, z), 1)
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return 0.0
	var p: Vector3 = hit["position"]
	return p.y


func _stand(x: float, z: float) -> void:
	_player.global_position = Vector3(x, _ground(x, z) + 0.05, z)
	_player.velocity = Vector3.ZERO
	await _frames(10)


func _aim(target: Vector3) -> void:
	var d: Vector3 = target - _head.global_position
	_player.set_look(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
	await _frames(3)


func _aim_ground(x: float, z: float) -> void:
	await _aim(Vector3(x, _ground(x, z), z))


func _aim_footprint(def_id: StringName, origin: Vector2i, rotation: int) -> void:
	var c: Vector2 = Placement.footprint_centre(Game.sim.data.machine(def_id), origin, rotation)
	await _aim_ground(c.x, c.y)


func _click() -> void:
	_player.primary_pressed.emit()
	_player.primary_released.emit()
	await _frames(2)


func _send(cmd: Dictionary) -> Dictionary:
	var r: Dictionary = Game.send(cmd)
	if not bool(r.get("ok", false)):
		print("  note: %s refused with %s" % [str(cmd.get("type", "")), str(r.get("error", ""))])
	return r


func _place(def_id: StringName, origin: Vector2i, rotation: int) -> int:
	var r: Dictionary = _send(Cmd.place(def_id, origin, rotation))
	return int(r.get("id", 0))


## The material_override of the first mesh under `root` (a model or the ghost).
func _paint(root: Node) -> Material:
	for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
		var g: GeometryInstance3D = n as GeometryInstance3D
		if g.name != &"Lamp":
			return g.material_override
	return null


func _bodies(root: Node) -> int:
	if root == null:
		return 0
	return root.find_children("*", "CollisionObject3D", true, false).size()


## The ground rectangle a view's collider boxes cover.
func _collider_rect(v: EntityView) -> Rect2:
	var lo: Vector2 = Vector2.INF
	var hi: Vector2 = -Vector2.INF
	for n: Node in v.find_children("*", "CollisionShape3D", true, false):
		var cs: CollisionShape3D = n as CollisionShape3D
		var box: BoxShape3D = cs.shape as BoxShape3D
		if box == null:
			continue
		for i: int in range(8):
			var corner: Vector3 = Vector3(float(i & 1) - 0.5, float((i >> 1) & 1) - 0.5, float((i >> 2) & 1) - 0.5) * box.size
			var w: Vector3 = cs.global_transform * corner
			lo = Vector2(minf(lo.x, w.x), minf(lo.y, w.z))
			hi = Vector2(maxf(hi.x, w.x), maxf(hi.y, w.z))
	return Rect2(lo, hi - lo)


func _count(sim: Sim, id: int, item: StringName) -> int:
	var n: int = 0
	var v: Dictionary = sim.machine_view(id)
	for key: String in ["inputs", "outputs"]:
		var slots: Array = v.get(key, [])
		for s: Variant in slots:
			var slot: Dictionary = s
			if slot["item"] == item:
				n += int(slot["count"])
	return n


func _backpack(sim: Sim, item: StringName) -> int:
	var n: int = 0
	for slot: Dictionary in sim.backpack_slots():
		if slot["item"] == item:
			n += int(slot["count"])
	return n


## A key as the keyboard sends it, through Input like a real press.
func _key(code: Key, pressed: bool) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _tap(code: Key, hold_frames: int = 2) -> void:
	_key(code, true)
	await _frames(hold_frames)
	_key(code, false)
	await _frames(4)


## The window pixel for a point in the HUD's canvas (the window is scaled from 1920 x 1080).
func _window_point(canvas: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * canvas


func _screen_centre() -> Vector2:
	return get_viewport().get_visible_rect().size * 0.5


func _mouse_move(canvas: Vector2, relative: Vector2 = Vector2.ZERO) -> void:
	var ev: InputEventMouseMotion = InputEventMouseMotion.new()
	var at: Vector2 = _window_point(canvas)
	ev.position = at
	ev.global_position = at
	ev.relative = relative
	ev.screen_relative = relative
	Input.parse_input_event(ev)


func _mouse_button(button: MouseButton, canvas: Vector2, pressed: bool) -> void:
	var ev: InputEventMouseButton = InputEventMouseButton.new()
	var at: Vector2 = _window_point(canvas)
	ev.button_index = button
	ev.pressed = pressed
	ev.position = at
	ev.global_position = at
	if pressed:
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if button == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT
	Input.parse_input_event(ev)


## Moves the pointer to `canvas`, then presses and releases `button` there. Returns the control
## the pointer was over when it pressed.
func _real_click(button: MouseButton, canvas: Vector2, hold_frames: int = 2) -> Control:
	_mouse_move(canvas)
	await _frames(2)
	var over: Control = get_viewport().gui_get_hovered_control()
	_mouse_button(button, canvas, true)
	await _frames(hold_frames)
	_mouse_button(button, canvas, false)
	await _frames(4)
	return over


func _vec(dir: int) -> Vector3:
	var d: Vector2i = Grid.dir_vec(dir)
	return Vector3(float(d.x), 0.0, float(d.y))


func _near(a: Vector3, b: Vector3) -> bool:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z)) <= EPS


# --- 1. a fresh game --------------------------------------------------------------------------

func _check_fresh() -> void:
	var sim: Sim = Game.sim
	var ids: Array[int] = _views.ids()
	var lander: int = sim.lander_id()
	_check("fresh game shows one view, the lander", ids.size() == 1 and ids[0] == lander, "views %s, lander id %d" % [str(ids), lander])
	var e: Dictionary = sim.entity(lander)
	var v: EntityView = _views.view(lander)
	var at: Vector3 = v.global_position if v != null else Vector3.INF
	var origin: Vector2i = e.get("origin", Vector2i.ZERO)
	_check("lander view on the map's cell", origin == LANDER_CELL and absf(at.x - LANDER_CENTRE.x) <= EPS and absf(at.z - LANDER_CENTRE.y) <= EPS,
		"entity origin %s, view at (%.3f, %.3f), want (%.1f, %.1f)" % [str(origin), at.x, at.z, LANDER_CENTRE.x, LANDER_CENTRE.y])
	_check("lander uses its scene", v != null and v.piece == &"lander" and v.model.get_node_or_null(^"Body") != null, "piece %s" % (String(v.piece) if v != null else "none"))
	var p: Vector3 = _player.global_position
	var off: float = Vector2(p.x, p.z).distance_to(SPAWN_XZ)
	_check("player on the floor at spawn", _player.is_on_floor() and off <= 0.5, "at (%.2f, %.2f, %.2f), %.2f m from the marker, on_floor %s" % [p.x, p.y, p.z, off, str(_player.is_on_floor())])


# --- 2. a packed drill from the lander --------------------------------------------------------

func _check_place_drill() -> void:
	var sim: Sim = Game.sim
	var took: Dictionary = _send(Cmd.take(sim.lander_id(), &"drill", 1))
	_check("take a packed drill from the lander", bool(took.get("ok", false)) and int(took.get("moved", 0)) == 1, str(took))
	EventBus.build_select_requested.emit(&"drill")
	await _stand(-41.0, -16.5)
	await _aim_footprint(&"drill", DRILL_ORIGIN, 0)
	var ghost_at: Vector2i = _build.ghost_origin
	await _click()
	var id: int = sim.entity_at(DRILL_ORIGIN)
	var e: Dictionary = sim.entity(id)
	_check("drill placed on iron builds at once", id != 0 and e.get("def", &"") == &"drill" and bool(e.get("built", false)) and e.get("origin", Vector2i.ZERO) == DRILL_ORIGIN,
		"ghost origin %s, entity %s" % [str(ghost_at), str(e)])
	var v: EntityView = _views.view(id)
	var at: Vector3 = v.global_position if v != null else Vector3.INF
	_check("drill view centred on its cells", v != null and v.built and absf(at.x + 41.0) <= EPS and absf(at.z + 21.0) <= EPS, "view at (%.3f, %.3f), want (-41, -21)" % [at.x, at.z])
	var rect: Rect2 = _collider_rect(v) if v != null else Rect2()
	_check("drill collider stays inside its four cells", v != null and rect.size.x > 0.0 and DRILL_RECT.grow(0.01).encloses(rect), "collider %s, cells %s" % [str(rect), str(DRILL_RECT)])
	_player.secondary_pressed.emit()
	_player.secondary_released.emit()
	await _aim(Vector3(-41.0, 1.6, -21.0))
	var target: Object = _player.look_target
	var traced: int = int(target.get_meta(&"entity_id", 0)) if target != null else 0
	_check("collider traces to the drill's entity id", traced == id and _build.look_info.get("kind", "") == "machine" and int(_build.look_info.get("id", 0)) == id,
		"ray hit %s, meta %d, look info %s" % [str(target), traced, str(_build.look_info)])
	# Colliders hug the solid parts, so the ground under the drill must stand for it: each of its
	# four cells, and the ground just inside its south edge, between the legs nearest the player.
	var wrong: Array[String] = []
	for spot: Vector2 in [Vector2(-41.5, -21.5), Vector2(-40.5, -21.5), Vector2(-41.5, -20.5), Vector2(-40.5, -20.5), Vector2(-41.0, -20.1)]:
		await _aim_ground(spot.x, spot.y)
		if _build.look_info.get("kind", "") != "machine" or int(_build.look_info.get("id", 0)) != id:
			wrong.append("ground (%.1f, %.1f): %s" % [spot.x, spot.y, str(_build.look_info)])
	_check("the ground on each of the drill's cells and between its legs targets the drill", wrong.is_empty(), "; ".join(wrong) if not wrong.is_empty() else "4 cells and the ground inside the south edge all give the drill")
	# Cell (-43, -21) is the next iron cell west of the drill, with nothing built on it.
	var free: Vector2i = Vector2i(-43, -21)
	await _aim_ground(float(free.x) + 0.5, float(free.y) + 0.5)
	_check("an empty iron cell beside the drill targets the deposit", sim.entity_at(free) == 0 and sim.deposit_at(free) == &"iron_ore" and _build.look_info.get("kind", "") == "deposit",
		"cell %s holds entity %d and %s; look info %s" % [str(free), sim.entity_at(free), str(sim.deposit_at(free)), str(_build.look_info)])


# --- 3. the ghost -----------------------------------------------------------------------------

func _check_ghost() -> void:
	EventBus.build_select_requested.emit(&"crate")
	await _stand(0.5, 8.5)
	await _aim_ground(0.5, 6.5)
	var g: Node3D = _build.ghost
	_check("ghost green on free floor", g != null and g.visible and _build.ghost_ok and _build.ghost_origin == Vector2i(0, 6) and _paint(g) == Looks.ghost(Looks.GHOST_OK),
		"origin %s, ok %s, error '%s'" % [str(_build.ghost_origin), str(_build.ghost_ok), _build.ghost_error])
	_check("ghost has no collider and stays out of the look target", _bodies(g) == 0 and _player.look_target == null and _build.look_info.get("kind", "") == "none",
		"%d bodies, look target %s" % [_bodies(g), str(_player.look_target)])
	await _aim_ground(0.5, 2.5)
	_check("ghost red on a lander cell", _build.ghost != null and not _build.ghost_ok and _build.ghost_error == Cmd.BLOCKED and _paint(_build.ghost) == Looks.ghost(Looks.GHOST_BAD),
		"origin %s, error '%s'" % [str(_build.ghost_origin), _build.ghost_error])
	await _stand(88.5, 0.5)
	await _aim_ground(93.5, 0.5)
	_check("ghost red outside the build disc", _build.ghost_origin == OUTSIDE_CELL and _build.ghost_error == Cmd.OUTSIDE_AREA and _paint(_build.ghost) == Looks.ghost(Looks.GHOST_BAD),
		"origin %s, error '%s'" % [str(_build.ghost_origin), _build.ghost_error])
	EventBus.build_select_requested.emit(&"drill")
	await _stand(0.5, 9.0)
	await _aim_footprint(&"drill", Vector2i(0, 5), 0)
	_check("drill ghost red off a deposit", _build.ghost_origin == Vector2i(0, 5) and _build.ghost_error == Cmd.NEEDS_DEPOSIT and _paint(_build.ghost) == Looks.ghost(Looks.GHOST_BAD),
		"origin %s, error '%s'" % [str(_build.ghost_origin), _build.ghost_error])
	EventBus.build_select_requested.emit(&"")
	await _frames(2)
	_check("empty hand drops the ghost", _build.ghost == null, "ghost %s" % str(_build.ghost))


# --- 4. a blueprint fed from the backpack -----------------------------------------------------

func _check_blueprint() -> void:
	var sim: Sim = Game.sim
	var cell: Vector2i = Vector2i(3, 6)
	EventBus.build_select_requested.emit(&"crate")
	await _stand(3.5, 9.0)
	await _aim_ground(3.5, 6.5)
	await _click()
	var id: int = sim.entity_at(cell)
	var e: Dictionary = sim.entity(id)
	var v: EntityView = _views.view(id)
	var body: CollisionObject3D = v.model.get_node_or_null(^"Collider") as CollisionObject3D if v != null else null
	_check("crate with no parts in the backpack is a blueprint view", id != 0 and not bool(e.get("built", true)) and v != null and not v.built and _paint(v.model) == Looks.ghost(Looks.BLUEPRINT),
		"entity %s, paint %s" % [str(e), str(_paint(v.model)) if v != null else "none"])
	_check("blueprint collider on the machines layer", body != null and body.collision_layer == 4, "layer %d" % (body.collision_layer if body != null else -1))
	var took: Dictionary = _send(Cmd.take(sim.lander_id(), &"iron_plate", CRATE_PLATES))
	EventBus.build_select_requested.emit(&"")
	await _aim(Vector3(3.5, 0.4, 6.5))
	var looked: Dictionary = _build.look_info.duplicate()
	_player.interact_pressed.emit()
	await _frames(2)
	e = sim.entity(id)
	var after: EntityView = _views.view(id)
	var at: Vector3 = after.global_position if after != null else Vector3.INF
	_check("E on the blueprint feeds it and it builds on the same cell", looked.get("kind", "") == "blueprint" and bool(took.get("ok", false)) and bool(e.get("built", false)) and after == v and v.built
		and _paint(v.model) == null and absf(at.x - 3.5) <= EPS and absf(at.z - 6.5) <= EPS and sim.entity_at(cell) == id,
		"looked at %s, entity %s, view at (%.2f, %.2f)" % [str(looked), str(e), at.x, at.z])
	_opened.clear()
	_player.interact_pressed.emit()
	await _frames(1)
	_check("E on a built machine asks the HUD to open it", _opened.size() == 1 and _opened[0] == id, "opened %s" % str(_opened))


# --- 5. rotation ------------------------------------------------------------------------------

## Every sim port of `v` against its scene marker: the marker sits in the port's cell, the cell it
## serves lies one step out along the port side, and the scene's own facing agrees with that side.
func _port_errors(v: EntityView, label: String) -> Array[String]:
	var sim: Sim = Game.sim
	var e: Dictionary = sim.entity(v.entity_id)
	var def: GameData.MachineDef = sim.data.machine(v.def_id)
	var out: Array[String] = []
	for port: Dictionary in Grid.place_ports(def.ports, def.size, e["origin"], e["rotation"]):
		var is_out: bool = port["dir"] == &"out"
		var m: Node3D = v.model.get_node_or_null(NodePath("belt_out" if is_out else "belt_in")) as Node3D
		if m == null:
			out.append("%s: no %s marker" % [label, "belt_out" if is_out else "belt_in"])
			continue
		var d: Vector3 = _vec(int(port["side"]))
		var scene_dir: Vector3 = (v.model.global_basis * (Vector3.FORWARD if is_out else Vector3.BACK)).normalized()
		var mp: Vector3 = m.global_position
		var inside: Vector2i = Placement.cell_of(mp - d * 0.25)
		var beyond: Vector2i = Placement.cell_of(mp + d * 0.75)
		if scene_dir.dot(d) < 0.99 or inside != port["cell"] or beyond != port["outside"]:
			out.append("%s r%d %s: marker cell %s serves %s, sim %s serves %s, scene faces %s, side %d" % [label, int(e["rotation"]), port["dir"], str(inside), str(beyond), str(port["cell"]), str(port["outside"]), str(scene_dir.round()), int(port["side"])])
	return out


func _check_rotation() -> void:
	var sim: Sim = Game.sim
	var errors: Array[String] = []
	for r: int in range(4):
		var id: int = _place(&"drill", Vector2i(-41, -24), r)
		var v: EntityView = _views.view(id)
		if v == null:
			errors.append("drill r%d: no view" % r)
			continue
		errors.append_array(_port_errors(v, "drill"))
		_send(Cmd.remove(id))
	_check("drill output marker over the sim's port in all 4 rotations", errors.is_empty(), "; ".join(errors) if not errors.is_empty() else "4 rotations agree")
	errors.clear()
	for r: int in range(4):
		var id: int = _place(&"smelter", Vector2i(20, -10), r)
		var v: EntityView = _views.view(id)
		if v == null:
			errors.append("smelter r%d: no view" % r)
			continue
		errors.append_array(_port_errors(v, "smelter"))
		_send(Cmd.remove(id))
	_check("smelter input and output markers over the sim's ports in all 4 rotations", errors.is_empty(), "; ".join(errors) if not errors.is_empty() else "8 ports agree")
	errors.clear()
	for r: int in range(4):
		var id: int = _place(&"belt", Vector2i(20, -5), r)
		var v: EntityView = _views.view(id)
		if v == null:
			errors.append("belt r%d: no view" % r)
			continue
		var travel: Vector3 = (v.model.get_node(^"belt_out") as Node3D).global_position - (v.model.get_node(^"belt_in") as Node3D).global_position
		if travel.normalized().dot(_vec(r)) < 0.99:
			errors.append("belt r%d runs %s, sim %s" % [r, str(travel.round()), str(_vec(r))])
		_send(Cmd.remove(id))
	_check("belt runs the sim's way in all 4 rotations", errors.is_empty(), "; ".join(errors) if not errors.is_empty() else "4 rotations agree")
	_check("rotation views all freed", sim.entity_at(Vector2i(-41, -24)) == 0 and _views.ids().size() == 1, "views left %s" % str(_views.ids()))


# --- 6. belt pieces ---------------------------------------------------------------------------

func _piece_at(cell: Vector2i) -> StringName:
	var v: EntityView = _views.view(Game.sim.entity_at(cell))
	return v.piece if v != null else &""


func _marker(cell: Vector2i, marker: String) -> Vector3:
	var v: EntityView = _views.view(Game.sim.entity_at(cell))
	if v == null:
		return Vector3.INF
	return (v.model.get_node(NodePath(marker)) as Node3D).global_position


func _check_belt_shapes() -> void:
	var sim: Sim = Game.sim
	for x: int in range(15, 18):
		_place(&"belt", Vector2i(x, 10), Grid.E)
	var run: Array[StringName] = [_piece_at(Vector2i(15, 10)), _piece_at(Vector2i(16, 10)), _piece_at(Vector2i(17, 10))]
	_check("straight run uses straight pieces", run == [&"belt_straight", &"belt_straight", &"belt_straight"], str(run))

	_place(&"belt", Vector2i(15, 14), Grid.E)
	_place(&"belt", Vector2i(16, 14), Grid.E)
	_place(&"belt", Vector2i(17, 14), Grid.N)
	_place(&"belt", Vector2i(17, 13), Grid.N)
	var corner: Vector2i = Vector2i(17, 14)
	# Facing north, fed from the west: enters by the west edge (17, 14.5), leaves by the north edge (17.5, 14).
	var left_ok: bool = _piece_at(corner) == &"belt_corner_left" and _near(_marker(corner, "belt_in"), Vector3(17.0, 0.0, 14.5)) and _near(_marker(corner, "belt_out"), Vector3(17.5, 0.0, 14.0))
	_check("east then north makes a left corner", left_ok, "piece %s, in %s, out %s" % [_piece_at(corner), str(_marker(corner, "belt_in")), str(_marker(corner, "belt_out"))])

	_place(&"belt", Vector2i(15, 18), Grid.E)
	_place(&"belt", Vector2i(16, 18), Grid.E)
	_place(&"belt", Vector2i(17, 18), Grid.S)
	_place(&"belt", Vector2i(17, 19), Grid.S)
	var right: Vector2i = Vector2i(17, 18)
	# Facing south, fed from the west: enters by the west edge (17, 18.5), leaves by the south edge (17.5, 19).
	var right_ok: bool = _piece_at(right) == &"belt_corner_right" and _near(_marker(right, "belt_in"), Vector3(17.0, 0.0, 18.5)) and _near(_marker(right, "belt_out"), Vector3(17.5, 0.0, 19.0))
	_check("east then south makes a right corner", right_ok, "piece %s, in %s, out %s" % [_piece_at(right), str(_marker(right, "belt_in")), str(_marker(right, "belt_out"))])

	_send(Cmd.remove(sim.entity_at(Vector2i(16, 14))))
	var back: bool = _piece_at(corner) == &"belt_straight" and _near(_marker(corner, "belt_in"), Vector3(17.5, 0.0, 15.0)) and _near(_marker(corner, "belt_out"), Vector3(17.5, 0.0, 14.0))
	_check("removing the side feeder turns the corner straight", back, "piece %s, in %s" % [_piece_at(corner), str(_marker(corner, "belt_in"))])
	_place(&"belt", Vector2i(16, 14), Grid.E)
	_place(&"belt", Vector2i(17, 15), Grid.N)
	_check("a feeder behind keeps it straight beside a side feeder", _piece_at(corner) == &"belt_straight", "piece %s" % _piece_at(corner))
	_send(Cmd.rotate(sim.entity_at(Vector2i(17, 15))))
	_check("turning the behind feeder away brings the corner back", _piece_at(corner) == &"belt_corner_left", "piece %s" % _piece_at(corner))

	# Drag from (15, 22) east to (18, 22), then south to (18, 24).
	EventBus.build_select_requested.emit(&"belt")
	await _stand(16.5, 27.0)
	await _aim_ground(15.5, 22.5)
	_player.primary_pressed.emit()
	for target: Vector2 in [Vector2(16.5, 22.5), Vector2(17.5, 22.5), Vector2(18.5, 22.5), Vector2(18.5, 23.5), Vector2(18.5, 24.5)]:
		await _aim_ground(target.x, target.y)
	_player.primary_released.emit()
	await _frames(2)
	var want: Array = [[Vector2i(15, 22), Grid.E], [Vector2i(16, 22), Grid.E], [Vector2i(17, 22), Grid.E], [Vector2i(18, 22), Grid.S], [Vector2i(18, 23), Grid.S], [Vector2i(18, 24), Grid.S]]
	var got: Array[String] = []
	var drag_ok: bool = true
	for w: Variant in want:
		var pair: Array = w
		var cell: Vector2i = pair[0]
		var e: Dictionary = sim.entity(sim.entity_at(cell))
		var rot: int = int(e.get("rotation", -1))
		got.append("%s r%d" % [str(cell), rot])
		if e.get("def", &"") != &"belt" or rot != int(pair[1]):
			drag_ok = false
	_check("dragging lays belts facing the drag", drag_ok and _piece_at(Vector2i(18, 22)) == &"belt_corner_right", ", ".join(got) + ", turn piece %s" % _piece_at(Vector2i(18, 22)))
	_player.secondary_pressed.emit()
	_player.secondary_released.emit()


# --- 7. items on belts ------------------------------------------------------------------------

func _make_line(cells: Array[Vector2i], exits: Array[int], first_entry: int) -> Line:
	var line: Line = Line.new()
	line.cells = cells
	line.exits = exits
	for i: int in range(cells.size()):
		line.entries.append(first_entry if i == 0 else Grid.dir_between(cells[i], cells[i - 1]))
	return line


## Distance along the line in cells: the index of the item's cell plus how far it is across the
## chord from that cell's entry edge to its exit edge.
func _along(line: Line, cell: Vector2i, p: Vector3) -> float:
	var k: int = line.cells.find(cell)
	if k < 0:
		return -1.0
	var centre: Vector3 = Vector3(float(cell.x) + 0.5, 0.0, float(cell.y) + 0.5)
	var a: Vector3 = centre + _vec(line.entries[k]) * 0.5
	var b: Vector3 = centre + _vec(line.exits[k]) * 0.5
	var ab: Vector3 = b - a
	var t: float = Vector2(p.x - a.x, p.z - a.z).dot(Vector2(ab.x, ab.z)) / Vector2(ab.x, ab.z).length_squared()
	return float(k) + clampf(t, 0.0, 1.0)


## Compares this frame's items on `line` with the last frame's, front first. At most one item
## leaves the front between frames, so the lists line up with no shift or a shift of one.
func _motion_error(line: Line, now: Array[float]) -> String:
	now.sort()
	now.reverse()
	var before: Array[float] = line.last
	line.last = now
	if before.is_empty() or now.is_empty():
		return ""
	var worst: String = ""
	for shift: int in range(2):
		var bad: String = ""
		var biggest: float = 0.0
		for j: int in range(mini(before.size() - shift, now.size())):
			var step: float = now[j] - before[j + shift]
			biggest = maxf(biggest, step)
			if step < -0.001:
				bad = "moved back %.3f cells" % -step
				break
			if step > MAX_STEP:
				bad = "jumped %.3f cells" % step
				break
		if bad == "":
			line.biggest = maxf(line.biggest, biggest)
			return ""
		if worst == "":
			worst = bad
	return worst


## Why item centre `p` on `cell` is out of place, or "". An item sits on the surface inside its
## cell, except that it may ride up to RAIL_LIFT over the surface (crossing a side rail or a
## fitting's sill) and stand up to FITTING_DEPTH past an edge where a machine's fitting opens.
func _misplaced(bi: BeltItems, cell: Vector2i, p: Vector3, top: float) -> String:
	var lo: Vector2 = Vector2(float(cell.x), float(cell.y))
	var past: PackedFloat32Array = PackedFloat32Array([lo.y - p.z, p.x - lo.x - 1.0, p.z - lo.y - 1.0, lo.x - p.x])
	var g: Placement.BeltGeo = bi.geo.get(cell)
	for side: int in range(4):
		if past[side] <= 0.001:
			continue
		if g == null or g.mouth_depth[side] <= 0.0:
			return "%.3f m past the %s edge with no fitting there" % [past[side], "NESW"[side]]
		if past[side] > FITTING_DEPTH + 0.001:
			return "%.3f m into the fitting on the %s edge, deeper than %.2f" % [past[side], "NESW"[side], FITTING_DEPTH]
	var lift: float = p.y - top
	if lift < -0.01:
		return "%.3f m under the surface" % -lift
	if lift > RAIL_LIFT + 0.001:
		return "%.3f m over the surface, more than a rail needs" % lift
	return ""


func _surface_y(cell: Vector2i) -> float:
	var v: EntityView = _views.view(Game.sim.entity_at(cell))
	if v == null:
		return INF
	var s: MeshInstance3D = v.model.get_node_or_null(^"Surface") as MeshInstance3D
	if s == null:
		return INF
	return s.global_position.y + s.mesh.get_aabb().end.y


func _check_belt_items() -> void:
	var sim: Sim = Game.sim
	# Line A: a drill facing north at (-44, -20) feeds five belts north to a crate at (-44, -26).
	_place(&"drill", Vector2i(-44, -20), Grid.N)
	var a_cells: Array[Vector2i] = []
	var a_exits: Array[int] = []
	for z: int in range(-21, -26, -1):
		_place(&"belt", Vector2i(-44, z), Grid.N)
		a_cells.append(Vector2i(-44, z))
		a_exits.append(Grid.N)
	var crate_a: int = _place(&"crate", Vector2i(-44, -26), 0)
	# Line B: two belts north, a corner to the east and two more east into a crate facing east.
	_place(&"drill", Vector2i(-38, -18), Grid.N)
	var b_cells: Array[Vector2i] = [Vector2i(-38, -19), Vector2i(-38, -20), Vector2i(-38, -21), Vector2i(-37, -21), Vector2i(-36, -21)]
	var b_exits: Array[int] = [Grid.N, Grid.N, Grid.E, Grid.E, Grid.E]
	for i: int in range(b_cells.size()):
		_place(&"belt", b_cells[i], b_exits[i])
	var crate_b: int = _place(&"crate", Vector2i(-35, -21), Grid.E)
	# Line C loads from the side twice: the drill pushes into the south side of a belt running west,
	# which feeds the east side of a straight belt that has an empty belt behind it.
	_place(&"drill", Vector2i(-41, -24), Grid.N)
	var c_cells: Array[Vector2i] = [Vector2i(-41, -25), Vector2i(-42, -25), Vector2i(-42, -26)]
	var c_exits: Array[int] = [Grid.W, Grid.N, Grid.N]
	for i: int in range(c_cells.size()):
		_place(&"belt", c_cells[i], c_exits[i])
	_place(&"belt", Vector2i(-42, -24), Grid.N)
	var crate_c: int = _place(&"crate", Vector2i(-42, -27), 0)
	var lines: Array[Line] = [_make_line(a_cells, a_exits, Grid.S), _make_line(b_cells, b_exits, Grid.S), _make_line(c_cells, c_exits, Grid.S)]
	var c_pieces: Array[StringName] = [_piece_at(c_cells[0]), _piece_at(c_cells[1])]
	var b_corner: StringName = _piece_at(Vector2i(-38, -21))

	var frames: int = 480
	var count_bad: int = 0
	var count_note: String = ""
	var bound_bad: int = 0
	var bound_note: String = ""
	var motion_bad: int = 0
	var motion_note: String = ""
	var most: int = 0
	for f: int in range(frames):
		await _frames(1)
		var bi: BeltItems = _views.belt_items
		var want: int = sim.belt_items().size()
		most = maxi(most, want)
		if bi.drawn_count() != want:
			count_bad += 1
			if count_note == "":
				count_note = "frame %d drew %d of %d" % [f, bi.drawn_count(), want]
		var on_a: Array[float] = []
		var on_b: Array[float] = []
		var on_c: Array[float] = []
		var per_line: Array = [on_a, on_b, on_c]
		for i: int in range(bi.item_count()):
			var cell: Vector2i = bi.item_cell(i)
			var p: Vector3 = bi.item_position(i)
			var top: float = _surface_y(cell)
			var why: String = _misplaced(bi, cell, p, top)
			if why != "":
				bound_bad += 1
				if bound_note == "":
					bound_note = "frame %d item at %s on cell %s (surface %.3f): %s" % [f, str(p), str(cell), top, why]
			for li: int in range(lines.size()):
				var d: float = _along(lines[li], cell, p)
				if d >= 0.0:
					var on_line: Array[float] = per_line[li]
					on_line.append(d)
		for li: int in range(lines.size()):
			var on_line: Array[float] = per_line[li]
			var err: String = _motion_error(lines[li], on_line)
			if err != "":
				motion_bad += 1
				if motion_note == "":
					motion_note = "frame %d line %s %s" % [f, "ABC"[li], err]
	var in_a: int = _count(sim, crate_a, &"iron_ore")
	var in_b: int = _count(sim, crate_b, &"iron_ore")
	var in_c: int = _count(sim, crate_c, &"iron_ore")
	_check("drawn belt items match belt_items() every frame", count_bad == 0 and most > 0, "%d of %d frames wrong, up to %d items; %s" % [count_bad, frames, most, count_note])
	_check("every belt item on its cell's surface, over a rail or in a fitting's mouth", bound_bad == 0, "%d misplaced; %s" % [bound_bad, bound_note])
	_check("belt items never move back or jump, side loads included", motion_bad == 0 and in_a > 0 and in_b > 0 and in_c > 0, "%d bad frames, largest step %.3f cells a frame, crates got %d, %d and %d ore; %s" % [motion_bad, maxf(lines[0].biggest, maxf(lines[1].biggest, lines[2].biggest)), in_a, in_b, in_c, motion_note])
	_check("line B turns on a right corner, line C stays straight", b_corner == &"belt_corner_right" and c_pieces == [&"belt_straight", &"belt_straight"], "B corner %s, C %s" % [b_corner, str(c_pieces)])


# --- 9. hand mining ---------------------------------------------------------------------------

func _check_hand_mining() -> void:
	var sim: Sim = Game.sim
	await _stand(-42.5, -20.5)
	await _aim(Vector3(-43.5, 0.15, -22.5))
	var belt: int = sim.entity_at(Vector2i(-44, -23))
	_check("a belt lying on a deposit is the look target", int(_build.look_info.get("id", 0)) == belt and belt != 0, "look info %s, belt id %d" % [str(_build.look_info), belt])
	await _stand(-41.5, -12.0)
	await _aim_ground(-40.5, -15.5)
	Game.paused = true
	var start: int = _backpack(sim, &"iron_ore")
	_player.primary_pressed.emit()
	var mining: Dictionary = sim.mining()
	Game.step(HAND_MINE_TICKS - 1)
	var at_19: int = _backpack(sim, &"iron_ore") - start
	Game.step(1)
	var at_20: int = _backpack(sim, &"iron_ore") - start
	Game.step(HAND_MINE_TICKS)
	var at_40: int = _backpack(sim, &"iron_ore") - start
	_player.primary_released.emit()
	var stopped: bool = sim.mining().is_empty()
	Game.step(HAND_MINE_TICKS * 2)
	var after: int = _backpack(sim, &"iron_ore") - start
	Game.paused = false
	var cell: Vector2i = mining.get("cell", Vector2i.ZERO)
	_check("holding left on iron mines the cell looked at", mining.get("item", &"") == &"iron_ore" and cell == Vector2i(-41, -16), "mining %s, aimed at cell (-41, -16)" % str(mining))
	_check("hand mining adds one ore per 20 ticks", at_19 == 0 and at_20 == 1 and at_40 == 2, "after 19, 20, 40 ticks: %d, %d, %d" % [at_19, at_20, at_40])
	_check("releasing left stops mining", stopped and after == 2, "stopped %s, ore 40 ticks later %d" % [str(stopped), after])


# --- 8. an inserter ---------------------------------------------------------------------------

func _check_inserter() -> void:
	var sim: Sim = Game.sim
	var crate: int = _place(&"crate", Vector2i(20, 0), 0)
	var smelter: int = _place(&"smelter", Vector2i(22, 0), 0)
	for id: int in [sim.entity_at(Vector2i(-44, -26)), sim.entity_at(Vector2i(-35, -21))]:
		_send(Cmd.take(id, &"iron_ore", 20))
	var have: int = _backpack(sim, &"iron_ore")
	_send(Cmd.put(crate, &"iron_ore", have))
	var crate_before: int = _count(sim, crate, &"iron_ore")
	var ins: int = _place(&"inserter", Vector2i(21, 0), Grid.E)
	var v: EntityView = _views.view(ins)
	await _frames(2)
	var crate_tris: PackedVector3Array = _tris_of(_views.view(crate).model, ["Fx"])
	var smelter_tris: PackedVector3Array = _tris_of(_views.view(smelter).model, ["Fx"])
	var shown_bad: int = 0
	var was: bool = false
	var last_tip: Vector3 = Vector3.INF
	var stops: Array[String] = []
	for f: int in range(300):
		await _frames(1)
		var h: bool = sim.inserter_view(ins).get("held", &"") != &""
		var shown: bool = v.held_node() != null and v.held_node().visible
		if shown != h:
			shown_bad += 1
		if h and not was:
			stops.append(_hand_stop(v.arm_tip(), crate_tris, Grid.W, "crate pick at frame %d" % f))
		if was and not h:
			stops.append(_hand_stop(last_tip, smelter_tris, Grid.E, "smelter drop at frame %d" % f))
		was = h
		last_tip = v.arm_tip()
	var crate_after: int = _count(sim, crate, &"iron_ore")
	var smelted: Dictionary = sim.machine_view(smelter)
	_check("inserter moves ore from the crate to the smelter", have > 0 and crate_after < crate_before and (_count(sim, smelter, &"iron_ore") > 0 or bool(smelted.get("working", false)) or _count(sim, smelter, &"iron_plate") > 0),
		"put %d, crate %d -> %d, smelter %s" % [have, crate_before, crate_after, str(smelted.get("inputs", []))])
	_check("held item shows only while held", shown_bad == 0, "%d frames disagree" % shown_bad)
	var stop_bad: Array[String] = []
	for s: String in stops:
		if not s.begins_with("ok "):
			stop_bad.append(s)
	_check("at the crate and the smelter the hand stops 0 to 10 cm outside the mesh", stops.size() > 2 and stop_bad.is_empty(),
		"%d stops; %s" % [stops.size(), "; ".join(_thin(stop_bad)) if not stop_bad.is_empty() else "; ".join(_thin(stops))])


# --- 10. removal and a refused command --------------------------------------------------------

func _check_remove() -> void:
	var sim: Sim = Game.sim
	var cell: Vector2i = Vector2i(15, 10)
	var id: int = sim.entity_at(cell)
	await _stand(15.5, 13.0)
	await _aim(Vector3(15.5, 0.15, 10.5))
	var looked: Dictionary = _build.look_info.duplicate()
	_player.secondary_pressed.emit()
	await _frames(5)
	_player.secondary_released.emit()
	await _frames(2)
	_check("a short right click removes nothing", sim.entity_at(cell) == id and _views.view(id) != null, "looked at %s" % str(looked))
	var held_frames: int = ceili(_build.remove_hold_seconds * 60.0) + 6
	var v: EntityView = _views.view(id)
	var ref: WeakRef = weakref(v)
	_player.secondary_pressed.emit()
	await _frames(held_frames)
	_player.secondary_released.emit()
	await _frames(2)
	_check("holding right removes the belt, its view and its cell", sim.entity(id).is_empty() and sim.entity_at(cell) == 0 and _views.view(id) == null and ref.get_ref() == null,
		"entity %s, cell holds %d, view %s, node alive %s" % [str(sim.entity(id)), sim.entity_at(cell), str(_views.view(id)), str(ref.get_ref() != null)])
	_refused.clear()
	EventBus.build_select_requested.emit(&"belt")
	await _aim_ground(16.5, 10.5)
	await _click()
	_check("placing on a taken cell reports the sim's error", _refused.size() == 1 and _refused[0] == Cmd.BLOCKED, "refused %s, ghost error '%s'" % [str(_refused), _build.ghost_error])
	EventBus.build_select_requested.emit(&"")


# --- 11. a new game ---------------------------------------------------------------------------

func _check_new_game() -> void:
	await _frames(3)
	var refs: Array[WeakRef] = []
	for id: int in _views.ids():
		refs.append(weakref(_views.view(id)))
	var views_before: int = refs.size()
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	Game.new_game()
	await _frames(3)
	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var alive: int = 0
	for r: WeakRef in refs:
		if r.get_ref() != null:
			alive += 1
	var ids: Array[int] = _views.ids()
	# Views holds one node per view plus BeltItems; anything more is a view nobody freed.
	var children: int = _views.get_child_count()
	_check("new game frees every old view and shows the lander alone", alive == 0 and ids.size() == 1 and ids[0] == Game.sim.lander_id() and children == 2 and _views.belt_items.drawn_count() == 0,
		"%d old views, %d still alive, views now %s, %d nodes under Views" % [views_before, alive, str(ids), children])
	_check("no orphan nodes after a new game", orphans_after <= orphans_before, "orphans %d before, %d after" % [orphans_before, orphans_after])


# --- 12. the HUD, driven by real keys and clicks -----------------------------------------------

## Holds W and moves the mouse for `frames` frames. Returns [metres moved, radians turned].
func _try_move_and_look(frames: int) -> Array[float]:
	var p0: Vector3 = _player.global_position
	var yaw0: float = _player.rotation.y
	_key(KEY_W, true)
	_mouse_move(_screen_centre(), Vector2(120.0, 0.0))
	await _frames(frames)
	_key(KEY_W, false)
	await _frames(2)
	var p1: Vector3 = _player.global_position
	var out: Array[float] = [Vector2(p1.x - p0.x, p1.z - p0.z).length(), absf(angle_difference(yaw0, _player.rotation.y))]
	return out


func _screen() -> Control:
	return _hud.call(&"open_screen") as Control


func _modal() -> bool:
	return bool(_hud.call(&"is_modal"))


## A point on the left edge of the screen, halfway down, where no HUD part or screen sits.
func _outside_point() -> Vector2:
	return Vector2(40.0, _screen_centre().y)


## Holds `button` at `canvas` for `frames` frames. True when the sim mined at any point meanwhile.
func _hold_button(button: MouseButton, canvas: Vector2, frames: int) -> bool:
	var mined: bool = false
	_mouse_move(canvas)
	await _frames(2)
	_mouse_button(button, canvas, true)
	for i: int in range(frames):
		await _frames(1)
		if not Game.sim.mining().is_empty():
			mined = true
	_mouse_button(button, canvas, false)
	await _frames(4)
	return mined


func _check_hud_joins() -> void:
	Game.new_game()
	await _frames(3)
	var sim: Sim = Game.sim
	var panel: Control = _hud.get_node(^"MachinePanel")
	var menu: Control = _hud.get_node(^"BuildMenu")
	var inventory: Control = _hud.get_node(^"Inventory")
	var hotbar: Control = _hud.get_node(^"Hotbar")
	var prompt: Control = _hud.get_node(^"Prompt")
	var toast: Control = _hud.get_node(^"Toast")
	_send(Cmd.take(sim.lander_id(), &"smelter", 1))
	var smelter: int = _place(&"smelter", Vector2i(4, 6), 0)
	var blueprint: int = _place(&"smelter", Vector2i(7, 6), 0)

	await _stand(6.0, 11.5)
	await _aim(Vector3(5.0, 0.6, 7.0))
	var on_machine: Array = [str(prompt.get(&"kind")), int(prompt.get(&"target_id")), prompt.visible]
	await _aim(Vector3(8.0, 0.6, 7.0))
	var on_blueprint: Array = [str(prompt.get(&"kind")), int(prompt.get(&"target_id")), prompt.visible]
	await _stand(-41.5, -12.0)
	await _aim_ground(-40.5, -15.5)
	var on_deposit: Array = [str(prompt.get(&"kind")), prompt.visible, str(_build.look_info.get("item", ""))]
	_check("the look prompt follows the crosshair to a machine, a blueprint and a deposit",
		sim.is_built(smelter) and not sim.is_built(blueprint) and on_machine == ["machine", smelter, true] and on_blueprint == ["blueprint", blueprint, true] and on_deposit == ["deposit", true, "iron_ore"],
		"machine %s, blueprint %s, deposit %s" % [str(on_machine), str(on_blueprint), str(on_deposit)])

	# E opens the panel, E again closes it, and the press that closed it opens nothing.
	await _stand(6.0, 11.5)
	await _aim(Vector3(5.0, 0.6, 7.0))
	_opened.clear()
	await _tap(KEY_E)
	var opened: bool = _screen() == panel and int(panel.get(&"machine_id")) == smelter
	var open_state: Array = [_player.controls_enabled, _ws.mouse_wanted]
	var locked: Array[float] = await _try_move_and_look(20)
	_check("E on a built machine opens its panel", opened and _opened.size() == 1 and _opened[0] == smelter, "screen %s, machine %s, open requests %s" % [str(_screen()), str(panel.get(&"machine_id")), str(_opened)])
	_check("the player cannot move or look while the panel is open", open_state == [false, Input.MOUSE_MODE_VISIBLE] and locked[0] < 0.01 and locked[1] < 1e-5,
		"controls and mouse %s, moved %.3f m, turned %.5f rad" % [str(open_state), locked[0], locked[1]])
	_key(KEY_E, true)
	await _frames(6)
	var held_state: Array = [_screen() == null, _modal(), _player.controls_enabled]
	_key(KEY_E, false)
	await _frames(6)
	_check("E again closes the panel, hands back control once E is up, and does not reopen it",
		held_state == [true, true, false] and _screen() == null and not _modal() and _player.controls_enabled and _ws.mouse_wanted == Input.MOUSE_MODE_CAPTURED and _opened.size() == 1,
		"while E held [closed, modal, controls] %s; after: screen %s, modal %s, controls %s, open requests %s" % [str(held_state), str(_screen()), str(_modal()), str(_player.controls_enabled), str(_opened)])
	var free: Array[float] = await _try_move_and_look(20)
	_check("the player moves and looks again after the panel closes", free[0] > 0.3 and free[1] > 0.01, "moved %.3f m, turned %.4f rad" % [free[0], free[1]])

	# One owner for the mouse.
	var modes: Array[int] = []
	await _tap(KEY_Q)
	modes.append(_ws.mouse_wanted)
	await _tap(KEY_TAB)
	var switched: bool = _screen() == inventory and _modal()
	modes.append(_ws.mouse_wanted)
	await _tap(KEY_TAB)
	modes.append(_ws.mouse_wanted)
	await _tap(KEY_Q)
	modes.append(_ws.mouse_wanted)
	await _tap(KEY_Q)
	modes.append(_ws.mouse_wanted)
	var want: Array[int] = [Input.MOUSE_MODE_VISIBLE, Input.MOUSE_MODE_VISIBLE, Input.MOUSE_MODE_CAPTURED, Input.MOUSE_MODE_VISIBLE, Input.MOUSE_MODE_CAPTURED]
	var scene_ok: bool = _scene_mouse.size() == 3 and _scene_mouse[0] and not _scene_mouse[1] and not _scene_mouse[2]
	_check("the world alone sets the mouse: shown while a screen is open, captured after, across a switch and a second open",
		scene_ok and modes == want and switched and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE,
		"world.tscn switches [world, player, hud] %s; wanted after Q, Tab, Tab, Q, Q %s; Input.mouse_mode %d" % [str(_scene_mouse), str(modes), Input.mouse_mode])

	# A click on a build menu entry takes the machine and places nothing.
	await _aim_ground(6.0, 9.0)
	_refused.clear()
	var count_before: int = sim.entities().size()
	await _tap(KEY_Q)
	await _frames(2)
	var listed: Array = menu.call(&"listed")
	var pick: StringName = &"belt" if listed.has(&"belt") else (StringName(listed[0]) if not listed.is_empty() else &"")
	var entry: Control = menu.call(&"entry_for", pick) as Control
	var over: Control = null
	if entry != null:
		over = await _real_click(MOUSE_BUTTON_LEFT, entry.get_global_rect().get_center())
	await _frames(6)
	var on_entry: bool = over != null and entry != null and (over == entry or entry.is_ancestor_of(over))
	_check("a click on a build menu entry puts its ghost in the hand and places nothing",
		on_entry and _screen() == null and _build.hand == pick and _build.ghost != null and sim.entities().size() == count_before and _refused.is_empty(),
		"picked %s over %s; screen %s, hand %s, ghost %s, entities %d -> %d, refused %s" % [pick, str(over), str(_screen()), _build.hand, str(_build.ghost), count_before, sim.entities().size(), str(_refused)])
	var slot: int = int(hotbar.call(&"index_of", pick))
	_check("the hotbar frames the machine the menu put in the hand", slot >= 0 and int(hotbar.call(&"highlighted_index")) == slot and StringName(hotbar.get(&"hand")) == pick,
		"slot %d, framed %d, hotbar hand %s" % [slot, int(hotbar.call(&"highlighted_index")), str(hotbar.get(&"hand"))])

	# Right click in the world with nothing over the crosshair empties the hand.
	var world_over: Control = await _real_click(MOUSE_BUTTON_RIGHT, _screen_centre())
	var visor_quiet: bool = _visor.mouse_filter == Control.MOUSE_FILTER_IGNORE
	for n: Node in _visor.find_children("*", "Control", true, false):
		if (n as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
			visor_quiet = false
	_check("the visor never takes a click from the HUD or the world", visor_quiet and world_over == null and on_entry and _build.hand == &"",
		"visor and children ignore the mouse %s, control under a world click %s, under the menu click %s" % [str(visor_quiet), str(world_over), str(over)])

	# Clicks on a screen, or beside it, never mine or remove.
	await _stand(-41.5, -12.0)
	await _aim_ground(-40.5, -15.5)
	var ore_before: int = _backpack(sim, &"iron_ore")
	await _tap(KEY_TAB)
	await _frames(2)
	var inv_corner: Vector2 = inventory.get_global_rect().position + Vector2(14.0, 14.0)
	var mined: bool = await _hold_button(MOUSE_BUTTON_LEFT, inv_corner, 40)
	mined = await _hold_button(MOUSE_BUTTON_LEFT, _outside_point(), 40) or mined
	await _tap(KEY_TAB)
	for i: int in range(40):
		await _frames(1)
		mined = mined or not sim.mining().is_empty()
	_check("holding left on the inventory or beside it never mines the deposit looked at", not mined and _backpack(sim, &"iron_ore") == ore_before and not _modal(),
		"mined %s, ore %d -> %d" % [str(mined), ore_before, _backpack(sim, &"iron_ore")])
	await _stand(6.0, 11.5)
	await _aim(Vector3(5.0, 0.6, 7.0))
	await _tap(KEY_E)
	await _frames(2)
	var hold: int = ceili(_build.remove_hold_seconds * 60.0) + 20
	var panel_corner: Vector2 = panel.get_global_rect().position + Vector2(14.0, 14.0)
	var was_open: bool = _screen() == panel
	await _hold_button(MOUSE_BUTTON_RIGHT, panel_corner, hold)
	await _hold_button(MOUSE_BUTTON_RIGHT, _outside_point(), hold)
	await _hold_button(MOUSE_BUTTON_LEFT, _outside_point(), 10)
	await _tap(KEY_E)
	await _frames(hold)
	_check("holding right or left on the machine panel or beside it removes and places nothing", was_open and not sim.entity(smelter).is_empty() and sim.entities().size() == count_before and not _modal(),
		"panel was open %s, smelter %s, entities %d" % [str(was_open), str(sim.entity(smelter)), sim.entities().size()])

	# Hotbar keys 1 to 8.
	var keys: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8]
	var bad: Array[String] = []
	var tried: int = 0
	for i: int in range(keys.size()):
		var def_id: StringName = hotbar.call(&"slot_def", i)
		if def_id == &"":
			continue
		tried += 1
		await _tap(keys[i])
		if _build.hand != def_id or int(hotbar.call(&"highlighted_index")) != i:
			bad.append("key %d: hand %s, framed %d" % [i + 1, _build.hand, int(hotbar.call(&"highlighted_index"))])
		await _tap(keys[i])
		if _build.hand != &"":
			bad.append("key %d again: hand %s" % [i + 1, _build.hand])
	_check("hotbar keys take each slot's machine and a second press empties the hand", tried > 0 and bad.is_empty(), "%d slots tried; %s" % [tried, "; ".join(bad)])
	var turns: Array[int] = []
	var on_turn: Callable = func(def_id: StringName, rotation: int) -> void: turns.append(rotation)
	EventBus.build_selection_changed.connect(on_turn)
	await _tap(keys[0])
	var r0: int = _build.hand_rotation
	await _tap(KEY_R)
	await _tap(KEY_R)
	EventBus.build_selection_changed.disconnect(on_turn)
	var r2: int = (r0 + 2) % 4
	_check("R turns the machine in hand and tells the HUD", _build.hand_rotation == r2 and turns.size() >= 3 and turns[turns.size() - 1] == r2, "rotation %d -> %d, HUD told %s" % [r0, _build.hand_rotation, str(turns)])

	# A refused place shows the toast, for the sim's refusal and for build mode's own.
	# Slot 1 holds an unlocked machine, so the sim's answer on the smelter's cell is blocked.
	if _build.hand != StringName(hotbar.call(&"slot_def", 0)):
		await _tap(keys[0])
	await _aim_ground(5.0, 7.0)
	_refused.clear()
	await _real_click(MOUSE_BUTTON_LEFT, _screen_centre())
	var blocked_text: String = str(toast.call(&"shown_text"))
	await _aim_ground(_player.global_position.x + 0.05, _player.global_position.z + 0.05)
	await _real_click(MOUSE_BUTTON_LEFT, _screen_centre())
	var inside_text: String = str(toast.call(&"shown_text"))
	_check("a refused place shows the HUD toast, and so does a ghost on the player", _refused.size() == 2 and _refused[0] == Cmd.BLOCKED and blocked_text == "Blocked" and _refused[1] == &"player_inside" and inside_text != "",
		"refused %s, toasts '%s' and '%s'" % [str(_refused), blocked_text, inside_text])
	EventBus.build_select_requested.emit(&"")
	await _frames(2)


# --- 13. save and load ------------------------------------------------------------------------

func _write_bytes(path: String, bytes: PackedByteArray) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func _remove_check_save() -> void:
	for path: String in [CHECK_SAVE, CHECK_SAVE + ".tmp", Game.bad_save_path()]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _sorted_entity_ids(sim: Sim) -> Array[int]:
	var out: Array[int] = []
	for e: Dictionary in sim.entities():
		out.append(int(e["id"]))
	out.sort()
	return out


## True when the player's controls, the mouse the world wants and the HUD's open screen agree.
func _controls_sane() -> bool:
	var modal: bool = _modal()
	var mode: int = Input.MOUSE_MODE_VISIBLE if modal else Input.MOUSE_MODE_CAPTURED
	return _player.controls_enabled == not modal and _ws.mouse_wanted == mode and (_screen() != null) == modal


func _check_save_load() -> void:
	_remove_check_save()
	Game.new_game(FREE)
	await _frames(3)
	var sim: Sim = Game.sim
	_place(&"drill", Vector2i(-38, -20), Grid.E)
	for x: int in [-36, -35, -34]:
		_place(&"belt", Vector2i(x, -20), Grid.E)
	var crate: int = _place(&"crate", Vector2i(-33, -20), Grid.E)
	Game.step(120)
	await _stand(-34.5, -16.5)
	await _aim(Vector3(-32.5, 0.5, -19.5))
	var saves: Array[int] = [0]
	var on_saved: Callable = func() -> void: saves[0] += 1
	Game.saved.connect(on_saved)
	var ok: bool = Game.save_game()
	Game.saved.disconnect(on_saved)
	var saved_bytes: PackedByteArray = sim.to_bytes()
	var saved_tick: int = sim.tick
	var stood: Vector3 = _player.global_position
	var yaw: float = _player.rotation.y
	var pitch: float = _head.rotation.x
	var wrapper: Variant = bytes_to_var(FileAccess.get_file_as_bytes(CHECK_SAVE))
	var file_sim: PackedByteArray = (wrapper as Dictionary).get("sim", PackedByteArray()) if wrapper is Dictionary else PackedByteArray()
	_check("save writes the sim and the player to the one slot", ok and saves[0] == 1 and Game.has_save() and file_sim == saved_bytes and not FileAccess.file_exists(CHECK_SAVE + ".tmp"),
		"saved %s, signal %d, file sim %d bytes, game %d bytes" % [str(ok), saves[0], file_sim.size(), saved_bytes.size()])

	Game.step(200)
	_place(&"crate", Vector2i(-30, -16), 0)
	var refs: Array[WeakRef] = []
	for id: int in _views.ids():
		refs.append(weakref(_views.view(id)))
	await _stand(0.5, 8.0)
	var loaded: bool = Game.load_game()
	var same: bool = Game.sim.to_bytes() == saved_bytes
	var loaded_tick: int = Game.sim.tick
	var at: Vector3 = _player.global_position
	var turned: float = absf(angle_difference(yaw, _player.rotation.y)) + absf(pitch - _head.rotation.x)
	await _frames(5)
	var alive: int = 0
	for r: WeakRef in refs:
		if r.get_ref() != null:
			alive += 1
	var ids: Array[int] = _views.ids()
	var want_ids: Array[int] = _sorted_entity_ids(Game.sim)
	_check("load after 200 more ticks gives back the saved sim byte for byte", loaded and same and Game.sim != sim and loaded_tick == saved_tick and sim.tick >= saved_tick + 200,
		"loaded %s, same bytes %s, tick %d, saved at %d, the old game at %d" % [str(loaded), str(same), loaded_tick, saved_tick, sim.tick])
	_check("load stands the player where they stood, looking the same way", at.distance_to(stood) < 0.001 and turned < 1e-4,
		"at %s, stood %s, look off by %.6f rad" % [str(at), str(stood), turned])
	_check("views show the loaded base with no stale nodes", alive == 0 and ids == want_ids and _views.get_child_count() == ids.size() + 1 and Game.sim.entity_at(Vector2i(-30, -16)) == 0 and _views.belt_items.drawn_count() == Game.sim.belt_items().size(),
		"%d old views alive, views %s, entities %s, %d nodes under Views" % [alive, str(ids), str(want_ids), _views.get_child_count()])

	var good: PackedByteArray = FileAccess.get_file_as_bytes(CHECK_SAVE)
	var before: Sim = Game.sim
	var before_bytes: PackedByteArray = before.to_bytes()
	var results: Array[bool] = []
	_catcher.expecting = true
	_write_bytes(CHECK_SAVE, good.slice(0, good.size() / 2))
	results.append(Game.load_game())
	_write_bytes(CHECK_SAVE, var_to_bytes({"version": Game.SAVE_FORMAT, "sim": PackedByteArray([1, 2, 3, 4]), "player": {}}))
	results.append(Game.load_game())
	_write_bytes(CHECK_SAVE, var_to_bytes({"version": Game.SAVE_FORMAT + 1, "sim": file_sim, "player": {}}))
	results.append(Game.load_game())
	_catcher.expecting = false
	_write_bytes(CHECK_SAVE, good)
	_check("a cut, a garbled and a newer save are refused and the running game stays", results == [false, false, false] and Game.sim == before and Game.sim.to_bytes() == before_bytes,
		"results %s, %d errors logged as expected" % [str(results), _catcher.expected.size()])

	# Load from the pause menu with its own button.
	await _stand(0.5, 8.0)
	await _tap(KEY_ESCAPE)
	await _frames(2)
	var pause: Control = _hud.get_node(^"PauseMenu")
	var paused_open: bool = _screen() == pause and Game.paused
	var load_button: Button = pause.call(&"button", "Load") as Button
	var pressed_on: Control = null
	var swapped_in: Array[PackedByteArray] = []
	var on_swap: Callable = func() -> void: swapped_in.append(Game.sim.to_bytes())
	Game.sim_replaced.connect(on_swap)
	if load_button != null:
		pressed_on = await _real_click(MOUSE_BUTTON_LEFT, load_button.get_global_rect().get_center())
	await _frames(6)
	Game.sim_replaced.disconnect(on_swap)
	var from_save: bool = swapped_in.size() == 1 and swapped_in[0] == saved_bytes
	_check("Load on the pause menu loads and hands back the controls", paused_open and pressed_on == load_button and from_save and _screen() == null and not Game.paused and _controls_sane() and _player.global_position.distance_to(stood) < 0.1,
		"menu was open %s, clicked %s, loads %d, from the save %s, screen %s, paused %s, controls %s, mouse wanted %d, player %s" % [str(paused_open), str(pressed_on), swapped_in.size(), str(from_save), str(_screen()), str(Game.paused), str(_player.controls_enabled), _ws.mouse_wanted, str(_player.global_position)])

	# Load while the machine panel shows a machine that is in the save.
	await _aim(Vector3(-32.5, 0.5, -19.5))
	await _tap(KEY_E)
	var panel_open: bool = _screen() == _hud.get_node(^"MachinePanel") and Game.sim.entity_at(Vector2i(-33, -20)) == crate
	var reloaded: bool = Game.load_game()
	await _frames(6)
	var sane_open: bool = _controls_sane()
	if _screen() != null:
		await _tap(KEY_E)
	await _frames(4)
	_check("load with the machine panel open keeps controls, mouse and screen in step", panel_open and reloaded and sane_open and _controls_sane() and _screen() == null,
		"panel open %s, loaded %s, in step while open %s, after close %s" % [str(panel_open), str(reloaded), str(sane_open), str(_controls_sane())])
	_remove_check_save()


# --- 14. dev keys -----------------------------------------------------------------------------

func _check_dev_keys() -> void:
	var state: SceneState = (load("res://scenes/main.tscn") as PackedScene).get_state()
	var in_main: bool = false
	for i: int in range(state.get_node_count()):
		if state.get_node_name(i) != &"DevKeys":
			continue
		for p: int in range(state.get_node_property_count(i)):
			if state.get_node_property_name(i, p) == &"enabled" and state.get_node_property_value(i, p) == true:
				in_main = true
	var in_world: bool = false
	for n: Node in _world.find_children("*", "", true, false):
		if n.get_script() == DevKeys:
			in_world = true
	_check("dev keys sit in main.tscn switched on, and not in world.tscn", in_main and not in_world, "in main %s, in world %s" % [str(in_main), str(in_world)])

	var keys: DevKeys = DevKeys.new()
	keys.enabled = true
	add_child(keys)
	Game.new_game()
	await _frames(3)
	var sim: Sim = Game.sim
	var locked: Array[StringName] = []
	for id: StringName in sim.data.machines:
		if not sim.is_machine_unlocked(id) and not sim.data.machine(id).fixed:
			locked.append(id)
	var locked_recipes: Array[StringName] = []
	for id: StringName in sim.data.recipes:
		if not sim.is_recipe_unlocked(id):
			locked_recipes.append(id)
	# The same node switched on, standing in an exported build.
	keys.debug_build = false
	var stack_before: int = _backpack(sim, &"iron_plate")
	await _tap(KEY_F9)
	await _tap(KEY_F10)
	var unlocked_off: int = 0
	for id: StringName in locked:
		if sim.is_machine_unlocked(id):
			unlocked_off += 1
	Game.step(1)
	var first_stage: StringName = sim.data.planet.stages[0].id
	var off_ok: bool = not locked.is_empty() and unlocked_off == 0 and _backpack(sim, &"iron_plate") == stack_before and not sim.planet.has_stage(first_stage) and not Game.is_dev_game()
	keys.debug_build = true
	_check("outside a debug build the dev keys do nothing, though switched on", off_ok and keys.is_on(),
		"%d of %d locked machines unlocked, iron plates %d -> %d, %s fired %s, marked %s" % [unlocked_off, locked.size(), stack_before, _backpack(sim, &"iron_plate"), first_stage, str(sim.planet.has_stage(first_stage)), str(Game.is_dev_game())])
	await _tap(KEY_F9)
	var still: Array[String] = []
	for id: StringName in locked:
		if not Game.sim.is_machine_unlocked(id):
			still.append(String(id))
	for id: StringName in locked_recipes:
		if not Game.sim.is_recipe_unlocked(id):
			still.append(String(id))
	var short: Array[String] = []
	for item: Variant in sim.data.stacks:
		var have: int = _backpack(Game.sim, StringName(item))
		if have != int(sim.data.stacks[item]):
			short.append("%s %d" % [str(item), have])
	_check("F9 unlocks every machine and recipe and puts a stack of each solid item in the backpack", not locked.is_empty() and still.is_empty() and short.is_empty() and Game.sim == sim,
		"%d machines and %d recipes were locked; still locked %s; short %s" % [locked.size(), locked_recipes.size(), str(still), str(short)])

	Game.paused = true
	var fired: Array[StringName] = []
	var on_event: Callable = func(e: Dictionary) -> void:
		if e["type"] == Events.STAGE:
			fired.append(StringName(str(e["id"])))
	EventBus.sim_event.connect(on_event)
	var missed: Array[String] = []
	var stage_count: int = 0
	for s: GameData.StageDef in sim.data.planet.stages:
		if sim.planet.has_stage(s.id):
			continue
		stage_count += 1
		await _tap(KEY_F10)
		Game.step(1)
		if not sim.planet.has_stage(s.id):
			missed.append(String(s.id))
	EventBus.sim_event.disconnect(on_event)
	_check("F10 makes the next stage fire on the next tick, every stage in turn", stage_count > 0 and missed.is_empty() and fired.size() == stage_count,
		"%d stages, fired %s, missed %s" % [stage_count, str(fired), str(missed)])

	Game.step(3000)
	var day_before: int = int(sim.time_of_day()["day"])
	await _tap(KEY_F12)
	for i: int in range(60):
		if int(sim.time_of_day()["day"]) > day_before:
			break
		await _frames(1)
	var clock: Dictionary = sim.time_of_day()
	_check("F12 runs the sim on to the next dawn", int(clock["day_tick"]) == 0 and int(clock["day"]) == day_before + 1, "day %d -> %d, day tick %d" % [day_before, int(clock["day"]), int(clock["day_tick"])])

	Game.paused = false
	await _frames(2)
	var t0: int = sim.tick
	await _frames(30)
	var normal: int = sim.tick - t0
	_key(KEY_F11, true)
	t0 = sim.tick
	await _frames(30)
	var fast: int = sim.tick - t0
	_key(KEY_F11, false)
	await _frames(2)
	t0 = sim.tick
	await _frames(30)
	var after: int = sim.tick - t0
	# 30 frames at 60 fps are half a second: 10 ticks at 20 a second, 200 at 20 times that.
	_check("F11 held runs the sim 20 times as fast and stops when let go", absi(normal - 10) <= 1 and fast >= 185 and fast <= 210 and absi(after - 10) <= 1,
		"ticks in 30 frames: %d, held %d, after %d" % [normal, fast, after])

	# Autosave on, every 0.1 s, for 30 frames (0.5 s): the game the keys changed writes nothing; a new
	# game is another game and writes.
	_remove_check_save()
	Game.autosave_enabled = true
	Game.autosave_seconds = 0.1
	var marked: bool = Game.is_dev_game() and Game.sim == sim
	await _frames(30)
	var dev_wrote: bool = Game.has_save()
	Game.new_game()
	await _frames(30)
	var fresh_wrote: bool = Game.has_save()
	Game.autosave_seconds = 0.0
	Game.autosave_enabled = false
	_remove_check_save()
	_check("a game a dev key changed never autosaves, and the next new game does", marked and not dev_wrote and fresh_wrote,
		"marked %s, the changed game wrote %s, the new game wrote %s" % [str(marked), str(dev_wrote), str(fresh_wrote)])
	keys.queue_free()


# --- 15. packed belt items --------------------------------------------------------------------

## A drill feeds two belts north into a splitter at SPLITTER_CELL. Its left output runs west and
## turns north, its front runs north, its right runs east and turns north, each into a crate. Clear
## of the perf loops' drills, which stand on z -26 and -25. Returns the splitter's id.
func _splitter_layout() -> int:
	var at: Vector2i = SPLITTER_CELL
	_place(&"drill", at + Vector2i(0, 3), Grid.N)
	_place(&"belt", at + Vector2i(0, 2), Grid.N)
	_place(&"belt", at + Vector2i(0, 1), Grid.N)
	var splitter: int = _place(&"splitter", at, Grid.N)
	_place(&"belt", at + Vector2i(-1, 0), Grid.W)
	_place(&"belt", at + Vector2i(-2, 0), Grid.N)
	_place(&"crate", at + Vector2i(-2, -1), 0)
	_place(&"belt", at + Vector2i(0, -1), Grid.N)
	_place(&"belt", at + Vector2i(0, -2), Grid.N)
	_place(&"crate", at + Vector2i(0, -3), 0)
	_place(&"belt", at + Vector2i(1, 0), Grid.E)
	_place(&"belt", at + Vector2i(2, 0), Grid.N)
	_place(&"crate", at + Vector2i(2, -1), 0)
	return splitter


## Before the per-item path went, both paths drew the same 946,396 item places within 0 mm on this
## layout over 1,400 ticks. What stays is the front slot of every straight belt, worked out here
## from belt_items() rows alone: an item `slot + p` halves of the way from the entry edge, with
## p = (tick + fraction - (ready - slot_ticks)) / slot_ticks.
func _check_packed_items() -> void:
	Game.new_game(FREE)
	await _frames(3)
	var sim: Sim = Game.sim
	_splitter_layout()
	var base: Array[int] = _perf_base()
	await _frames(2)
	var bi: BeltItems = _views.belt_items
	var belt: GameData.MachineDef = sim.data.machine(&"belt")
	var slot_ticks: float = float(belt.slot_ticks)
	var tops: Dictionary = {}
	Game.paused = true
	var worst: float = 0.0
	var compared: int = 0
	var bad: String = ""
	for t: int in range(300):
		Game.step(1)
		var rows: Array[Dictionary] = sim.belt_items()
		for f: float in [0.0, 0.6]:
			bi.draw(sim, f)
			if bi.item_count() != rows.size():
				bad = "tick %d: %d items drawn, %d in the sim" % [sim.tick, bi.item_count(), rows.size()]
				break
			for i: int in range(rows.size()):
				var row: Dictionary = rows[i]
				var cell: Vector2i = row["cell"]
				if bi.item_cell(i) != cell or bi.item_slot(i) != int(row["slot"]):
					bad = "tick %d row %d: drawn on %s slot %d, sim %s slot %d" % [sim.tick, i, str(bi.item_cell(i)), bi.item_slot(i), str(cell), int(row["slot"])]
					break
				var e: Dictionary = sim.entity(sim.entity_at(cell))
				if int(row["slot"]) != belt.slots - 1 or e["def"] != &"belt" or _piece_at(cell) != Placement.BELT_STRAIGHT:
					continue
				# Front items going on into a fitting or up over a side rail have their own check.
				var g: Placement.BeltGeo = bi.geo.get(cell)
				if g == null or g.mouth_depth[g.exit] > 0.0 or g.exit_rise > 0.0:
					continue
				if not tops.has(cell):
					tops[cell] = _surface_y(cell)
				var dir: Vector3 = _vec(int(e["rotation"]))
				var p: float = clampf((float(sim.tick) + f - float(int(row["ready"]) - belt.slot_ticks)) / slot_ticks, 0.0, 1.0)
				var want: Vector3 = Vector3(float(cell.x) + 0.5, float(tops[cell]), float(cell.y) + 0.5) - dir * 0.5 + dir * ((float(belt.slots - 1) + p) / float(belt.slots))
				worst = maxf(worst, bi.item_position(i).distance_to(want))
				compared += 1
			if bad != "":
				break
		if bad != "":
			break
	Game.paused = false
	_check("belt items drawn from the packed arrays stand where their slot and ready tick put them", bad == "" and compared > 1000 and worst <= 0.001,
		"%d front-slot places on straight belts over 300 ticks, splitter layout and %d-cell loops, largest gap %.6f m; %s" % [compared, base[0], worst, bad if bad != "" else "rows line up"])


## Every item near the splitter, each frame, against the nearest item drawn there the frame before.
## Items only reach the three outputs through the splitter, so one that turns up far from all of
## them jumped. Before the fix an item leaving by a side moved 0.68 m in one frame, from the
## splitter's front edge to the side belt's edge.
func _check_splitter_exit() -> void:
	Game.new_game(FREE)
	await _frames(3)
	var sim: Sim = Game.sim
	var splitter: int = _splitter_layout()
	var at: Vector2i = SPLITTER_CELL
	var watched: Array[Vector2i] = [at, at + Vector2i(-1, 0), at + Vector2i(-2, 0), at + Vector2i(0, -1), at + Vector2i(0, -2), at + Vector2i(1, 0), at + Vector2i(2, 0)]
	var crates: Array[int] = [sim.entity_at(at + Vector2i(-2, -1)), sim.entity_at(at + Vector2i(0, -3)), sim.entity_at(at + Vector2i(2, -1))]
	var before: PackedVector3Array = PackedVector3Array()
	var biggest: float = 0.0
	var jumps: int = 0
	var note: String = ""
	var turned: int = 0
	for f: int in range(900):
		await _frames(1)
		var bi: BeltItems = _views.belt_items
		var now: PackedVector3Array = PackedVector3Array()
		for i: int in range(bi.item_count()):
			var cell: Vector2i = bi.item_cell(i)
			if not watched.has(cell):
				continue
			var p: Vector3 = bi.item_position(i)
			now.append(p)
			if cell == at and bi.item_slot(i) == 1 and absf(p.x - (float(at.x) + 0.5)) > 0.05:
				turned += 1
			if cell == at or before.is_empty():
				continue
			var nearest: float = INF
			for q: Vector3 in before:
				nearest = minf(nearest, p.distance_to(q))
			biggest = maxf(biggest, nearest)
			if nearest > MAX_STEP:
				jumps += 1
				if note == "":
					note = "frame %d: item on %s at %s is %.3f m from every item the frame before" % [f, str(cell), str(p), nearest]
		before = now
	var got: Array[int] = []
	for c: int in crates:
		got.append(_count(sim, c, &"iron_ore"))
	_check("an item leaving the splitter by any side slides on with no jump", splitter != 0 and jumps == 0 and turned > 0 and got[0] > 0 and got[1] > 0 and got[2] > 0,
		"%d jumps, largest step %.3f m a frame, %d frames of a front item turning off the line, crates left, front, right got %s; %s" % [jumps, biggest, turned, str(got), note])


# --- 16. blackout and dropped packs -----------------------------------------------------------

func _backpack_counts(sim: Sim) -> Dictionary:
	var out: Dictionary = {}
	for slot: Dictionary in sim.backpack_slots():
		var item: StringName = slot["item"]
		if item != &"":
			out[item] = int(out.get(item, 0)) + int(slot["count"])
	return out


## Item lists compared by id and count, whatever the key type.
func _item_key(d: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for k: Variant in d:
		if int(d[k]) != 0:
			parts.append("%s=%d" % [str(k), int(d[k])])
	parts.sort()
	return ",".join(parts)


func _add_items(a: Dictionary, b: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for d: Dictionary in [a, b]:
		for k: Variant in d:
			out[str(k)] = int(out.get(str(k), 0)) + int(d[k])
	return out


func _pack_row(sim: Sim, pack: int) -> Dictionary:
	for row: Dictionary in sim.dropped_packs():
		if int(row["id"]) == pack:
			return row
	return {}


func _row_position(row: Dictionary) -> Vector3:
	var pos: Array = row.get("position", [])
	if pos.size() < 3:
		return Vector3.INF
	return Vector3(float(pos[0]), float(pos[1]), float(pos[2]))


## Steps the sim to the tick air runs out, then `count` ticks of the blackout count: rules
## blackout_ticks of them bring the blackout.
func _air_out(count: int) -> void:
	var air: Dictionary = Game.sim.meters()["air"]
	Game.step(roundi(float(air["seconds"]) * GameData.TICKS_PER_SECOND) + count)


## How the pack model's parts meet, in the view's own frame: "" when the case stands on the view's
## origin, the tanks lie on the case top clear of each other, and the mast stands on the case with
## the beacon on its tip; otherwise what is off and by how much.
func _pack_fit(view: Node3D) -> String:
	var box: Dictionary = {}
	var to_local: Transform3D = view.global_transform.affine_inverse()
	for n: Node in view.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		box[String(view.get_path_to(mi))] = to_local * mi.global_transform * mi.mesh.get_aabb()
	var need: Array[String] = ["Model/Case/SM_Battery_T1", "Model/TankLeft/SM_Cell", "Model/TankRight/SM_Cell", "Model/Mast", "Model/Beacon"]
	for key: String in need:
		if not box.has(key):
			return "no %s" % key
	var case: AABB = box[need[0]]
	var left: AABB = box[need[1]]
	var right: AABB = box[need[2]]
	var mast: AABB = box[need[3]]
	var beacon: AABB = box[need[4]]
	var out: PackedStringArray = PackedStringArray()
	if absf(case.position.y) > 0.005:
		out.append("case bottom %.3f m off the ground" % case.position.y)
	for t: AABB in [left, right]:
		if absf(t.position.y - case.end.y) > 0.005:
			out.append("tank bottom %.3f m off the case top" % (t.position.y - case.end.y))
	if left.end.z > right.position.z:
		out.append("tanks overlap by %.3f m" % (left.end.z - right.position.z))
	if mast.position.y > case.end.y or case.end.y - mast.position.y > 0.02:
		out.append("mast foot %.3f m from the case top" % (mast.position.y - case.end.y))
	if absf(beacon.position.y - mast.end.y) > 0.005:
		out.append("beacon %.3f m off the mast tip" % (beacon.position.y - mast.end.y))
	return "; ".join(out)


## Lets frames run until the survival view gives the controls back; the frames it took.
func _wait_wake(limit: int) -> int:
	for f: int in range(limit):
		if _survival.phase == SurvivalScript.Phase.NONE:
			return f
		await _frames(1)
	return limit


func _check_blackout() -> void:
	Game.new_game()
	await _frames(3)
	var sim: Sim = Game.sim
	_send(Cmd.take(sim.lander_id(), &"smelter", 1))
	var carried: Dictionary = _backpack_counts(sim)
	await _stand(FALL_XZ.x, FALL_XZ.y)
	var calm: float = float(_visor.get(&"strain"))
	var air_on: bool = bool((sim.meters()["air"] as Dictionary)["on"])
	Game.paused = true
	var bt: int = sim.data.rules.blackout_ticks
	_air_out(bt / 2)
	await _frames(2)
	var half: float = float(_visor.get(&"strain"))
	_check("strain is 0 with air left and half way at half the blackout time", air_on and calm == 0.0 and absf(half - 0.5) < 1e-6,
		"air on %s, strain %.3f with air, %.4f at %d of %d ticks" % [str(air_on), calm, half, bt / 2, bt])

	var ground: float = _ground(FALL_XZ.x, FALL_XZ.y)
	var want: Vector3 = Vector3(FALL_XZ.x, ground, FALL_XZ.y)
	_player.global_position = want + Vector3.UP * FALL_LIFT
	_player.velocity = Vector3.ZERO
	var fired: Array[Dictionary] = []
	var on_event: Callable = func(e: Dictionary) -> void:
		if e["type"] == Events.BLACKOUT:
			fired.append(e)
	EventBus.sim_event.connect(on_event)
	Game.step(bt - bt / 2)
	EventBus.sim_event.disconnect(on_event)
	var pack: int = int(fired[0].get("pack", 0)) if fired.size() == 1 else 0
	var row: Dictionary = _pack_row(sim, pack)
	var lay: Vector3 = _row_position(row)
	var view: Node3D = _survival.pack_view(pack)
	var view_at: Vector3 = view.global_position if view != null else Vector3.INF
	var taken: bool = not _player.controls_enabled and _ws.is_holding_controls()
	_check("the blackout lays the pack on the ground under the player, who was 4 m up, and takes the controls",
		fired.size() == 1 and pack != 0 and lay.distance_to(want) < 0.01 and view_at.distance_to(want) < 0.01 and _item_key(row.get("items", {})) == _item_key(carried) and taken,
		"%d blackouts, pack %d at %s, view at %s, ground %s; items %s, carried %s; controls taken %s" % [fired.size(), pack, str(lay), str(view_at), str(want), _item_key(row.get("items", {})), _item_key(carried), str(taken)])
	var fit: String = _pack_fit(view) if view != null else "no view"
	var body: CollisionShape3D = view.get_node_or_null(^"Body/Shape") as CollisionShape3D if view != null else null
	var shape: BoxShape3D = body.shape as BoxShape3D if body != null else null
	var bottom: float = body.position.y - shape.size.y * 0.5 if shape != null else INF
	_check("the pack model sits on the ground with its parts touching and none passing through another, and its collider on the ground too",
		fit == "" and absf(bottom) < 0.005, "%s; collider bottom %.3f m" % [fit if fit != "" else "parts meet", bottom])

	var spawn: Vector3 = _ws.spawn.global_position
	var t0: int = sim.tick
	Game.paused = false
	var frames: int = 0
	var darkest: float = 0.0
	var moved_early: int = 0
	var free_during: int = 0
	var at_black: float = INF
	for f: int in range(600):
		if _survival.phase == SurvivalScript.Phase.NONE:
			break
		await _frames(1)
		frames += 1
		var black: float = float(_visor.get(&"blackout"))
		var off: float = Vector2(_player.global_position.x - spawn.x, _player.global_position.z - spawn.z).length()
		if black >= 1.0 and at_black == INF:
			at_black = off
		elif at_black == INF and off < 1.0:
			moved_early += 1
		if _survival.phase != SurvivalScript.Phase.NONE and _player.controls_enabled:
			free_during += 1
		darkest = maxf(darkest, black)
	await _frames(3)
	var end_off: float = Vector2(_player.global_position.x - spawn.x, _player.global_position.z - spawn.z).length()
	var ran: int = sim.tick - t0
	var black_end: float = float(_visor.get(&"blackout"))
	var strain_end: float = float(_visor.get(&"strain"))
	var after: Node3D = _survival.pack_view(pack)
	var after_at: Vector3 = after.global_position if after != null else Vector3.INF
	_check("the player wakes at the lander with the controls back and a clear visor, the sim running throughout",
		darkest >= 1.0 and at_black < 0.05 and moved_early == 0 and free_during == 0 and end_off < 0.05 and _player.controls_enabled and not _ws.is_holding_controls() and black_end == 0.0 and strain_end == 0.0 and not Game.paused and _screen() == null and ran >= frames / 3 - 2 and after_at.distance_to(want) < 0.01,
		"%d frames, darkest %.2f, %.3f m from the spawn at full black, %d frames at the spawn before it, %d frames with controls during, %.3f m from the spawn after, controls %s, blackout %.2f, strain %.2f, paused %s, screen %s, %d ticks ran, pack view at %s" % [frames, darkest, at_black, moved_early, free_during, end_off, str(_player.controls_enabled), black_end, strain_end, str(Game.paused), str(_screen()), ran, str(after_at)])


## Follows _check_blackout, which leaves a pack on the ground.
func _check_recover_pack() -> void:
	var sim: Sim = Game.sim
	var rows: Array[Dictionary] = sim.dropped_packs()
	var row: Dictionary = rows[0] if not rows.is_empty() else {}
	var pack: int = int(row.get("id", 0))
	var at: Vector3 = _row_position(row)
	var items: Dictionary = row.get("items", {})
	var before: Dictionary = _backpack_counts(sim)
	var seen: Array[Dictionary] = []
	var on_look: Callable = func(info: Dictionary) -> void:
		seen.append(info)
	EventBus.look_target_changed.connect(on_look)
	await _stand(at.x + 1.5, at.z + 1.0)
	await _aim(at + Vector3(0.0, 0.25, 0.0))
	await _frames(3)
	EventBus.look_target_changed.disconnect(on_look)
	var sent: bool = false
	for info: Dictionary in seen:
		if str(info.get("kind", "")) == "pack" and int(info.get("pack", 0)) == pack:
			sent = true
	var prompt: Control = _hud.get_node(^"Prompt")
	_check("the crosshair on the pack sends look_target_changed with kind pack and the prompt shows it",
		pack != 0 and sent and str(_build.look_info.get("kind", "")) == "pack" and str(prompt.get(&"kind")) == "pack" and prompt.visible,
		"pack %d, sent %s, look %s, prompt %s visible %s" % [pack, str(sent), str(_build.look_info), str(prompt.get(&"kind")), str(prompt.visible)])

	var ref: WeakRef = weakref(_survival.pack_view(pack))
	_refused.clear()
	await _tap(KEY_E)
	await _frames(3)
	var now: Dictionary = _backpack_counts(sim)
	var want: Dictionary = _add_items(before, items)
	_check("E on the pack puts its items in the backpack, and the pack and its view go",
		not items.is_empty() and _item_key(now) == _item_key(want) and _pack_row(sim, pack).is_empty() and _survival.pack_view(pack) == null and ref.get_ref() == null and _refused.is_empty(),
		"backpack %s, wanted %s, pack listed %s, view %s, refused %s" % [_item_key(now), _item_key(want), str(not _pack_row(sim, pack).is_empty()), str(ref.get_ref()), str(_refused)])

	# A second blackout on open ground carrying three kinds of item. F9 then fills the backpack with a
	# stack of each of the 23 solid items in items.json, leaving 1 of the 24 slots in rules.json:
	# the smelter goes into it and the plates stay. A second F9 fills that slot's stack too.
	# The player holds right on a crate blueprint as it comes. The visor takes longer to close than
	# build mode's remove hold, so a hold kept through the blackout would remove it.
	await _stand(-41.5, -12.0)
	var stood: Vector3 = _player.global_position
	var blueprint: int = _place(&"crate", Vector2i(-40, -10), 0)
	await _aim(Vector3(-39.5, 0.3, -9.5))
	_send(Cmd.take(sim.lander_id(), &"iron_plate", 20))
	_send(Cmd.take(sim.lander_id(), &"copper_plate", 10))
	Game.paused = true
	_air_out(sim.data.rules.blackout_ticks - 1)
	_player.secondary_pressed.emit()
	await _frames(2)
	var aimed: bool = int(_build.look_info.get("id", 0)) == blueprint and str(_build.look_info.get("kind", "")) == "blueprint"
	Game.step(1)
	Game.paused = false
	await _wait_wake(600)
	await _frames(10)
	var kept_blueprint: bool = sim.entity_at(Vector2i(-40, -10)) == blueprint
	_player.secondary_released.emit()
	_check("a remove hold running when the blackout takes the controls lets go, and the blueprint stays",
		blueprint != 0 and aimed and kept_blueprint, "blueprint %d, held on it %s, still there after the wake %s" % [blueprint, str(aimed), str(kept_blueprint)])
	rows = sim.dropped_packs()
	var second: Dictionary = rows[rows.size() - 1] if not rows.is_empty() else {}
	var id2: int = int(second.get("id", 0))
	var at2: Vector3 = _row_position(second)
	var items2: Dictionary = second.get("items", {})
	var floor_at: Vector3 = Vector3(stood.x, _ground(stood.x, stood.z), stood.z)
	var keys: DevKeys = DevKeys.new()
	keys.enabled = true
	add_child(keys)
	await _tap(KEY_F9)
	var free: int = 0
	for slot: Dictionary in sim.backpack_slots():
		if slot["item"] == &"":
			free += 1
	var before2: Dictionary = _backpack_counts(sim)
	await _stand(at2.x + 1.5, at2.z + 1.0)
	await _aim(at2 + Vector3(0.0, 0.25, 0.0))
	var view2: Node3D = _survival.pack_view(id2)
	_refused.clear()
	await _tap(KEY_E)
	await _frames(3)
	var left: String = _item_key(_pack_row(sim, id2).get("items", {}))
	var gained: String = _item_key(_add_items(before2, {"smelter": 1}))
	var partial: bool = _item_key(items2) == "copper_plate=10,iron_plate=20,smelter=1" and free == 1 and left == "copper_plate=10,iron_plate=20" and _item_key(_backpack_counts(sim)) == gained and _refused.is_empty() and is_instance_valid(view2) and _survival.pack_view(id2) == view2
	_check("with room for part of a pack E takes that part and the rest stays on the ground with its view",
		partial, "pack held %s, %d free slots after F9, left %s, backpack gained the smelter %s, refused %s, view kept %s" % [_item_key(items2), free, left, str(_item_key(_backpack_counts(sim)) == gained), str(_refused), str(is_instance_valid(view2) and _survival.pack_view(id2) == view2)])

	await _tap(KEY_F9)
	keys.queue_free()
	await _frames(2)
	var full: Dictionary = _backpack_counts(sim)
	view2 = _survival.pack_view(id2)
	await _aim(at2 + Vector3(0.0, 0.25, 0.0))
	_refused.clear()
	await _tap(KEY_E)
	await _frames(3)
	var refused_full: bool = _refused.size() == 1 and _refused[0] == Cmd.BACKPACK_FULL
	var kept: bool = _item_key(_pack_row(sim, id2).get("items", {})) == left and view2 != null and is_instance_valid(view2) and _survival.pack_view(id2) == view2
	_check("a pack dropped standing lies at the player's feet, and with a full backpack E leaves it and its view",
		id2 != 0 and id2 != pack and at2.distance_to(floor_at) < 0.01 and refused_full and kept and _item_key(_backpack_counts(sim)) == _item_key(full),
		"pack %d at %s, feet %s, refused %s, pack and view kept %s, backpack unchanged %s" % [id2, str(at2), str(floor_at), str(_refused), str(kept), str(_item_key(_backpack_counts(sim)) == _item_key(full))])


## Follows _check_blackout or _check_recover_pack, which leave a pack on the ground.
func _check_pack_load() -> void:
	_remove_check_save()
	var rows: Array[Dictionary] = Game.sim.dropped_packs()
	var row: Dictionary = rows[rows.size() - 1] if not rows.is_empty() else {}
	var pack: int = int(row.get("id", 0))
	var at: Vector3 = _row_position(row)
	await _stand(at.x + 2.0, at.z)
	var saved: bool = Game.save_game()
	var stood: Vector3 = _player.global_position

	# A fresh game, a blackout in it, and the save loaded over it while the visor still closes.
	Game.new_game()
	await _frames(3)
	var cleared: bool = _survival.pack_ids().is_empty()
	var fresh: Sim = Game.sim
	_send(Cmd.take(fresh.lander_id(), &"smelter", 1))
	Game.paused = true
	_air_out(fresh.data.rules.blackout_ticks)
	var others: Array[int] = _survival.pack_ids()
	var other: Node3D = _survival.pack_view(others[0]) if others.size() == 1 else null
	var drawn: bool = other != null
	Game.paused = false
	await _frames(30)
	var closing: bool = _survival.phase == SurvivalScript.Phase.CLOSING and float(_visor.get(&"blackout")) > 0.0
	var loaded: bool = Game.load_game()
	await _frames(3)
	var ids: Array[int] = _survival.pack_ids()
	var view: Node3D = _survival.pack_view(pack)
	var view_at: Vector3 = view.global_position if view != null else Vector3.INF
	var body: CollisionObject3D = view.get_node_or_null(^"Body") as CollisionObject3D if view != null else null
	var on_layer: bool = body != null and body.collision_layer == 16 and int(body.get_meta(&"pack", 0)) == pack
	_check("a loaded game shows its pack where it lay, on the pickup layer, and none from the game it replaced",
		pack != 0 and saved and cleared and drawn and loaded and ids.size() == 1 and ids[0] == pack and view_at.distance_to(at) < 0.01 and on_layer and not is_instance_valid(other),
		"pack %d, saved %s, new game cleared %s, other pack drawn %s, loaded %s, views %s, at %s (lay %s), pickup layer %s, other view freed %s" % [pack, str(saved), str(cleared), str(drawn), str(loaded), str(ids), str(view_at), str(at), str(on_layer), str(not is_instance_valid(other))])

	await _frames(240)
	var off: float = Vector2(_player.global_position.x - stood.x, _player.global_position.z - stood.z).length()
	_check("a load while the visor closes gives the controls back and clears it, and the player stays where the save put them",
		closing and _survival.phase == SurvivalScript.Phase.NONE and _player.controls_enabled and not _ws.is_holding_controls() and float(_visor.get(&"blackout")) == 0.0 and float(_visor.get(&"strain")) == 0.0 and off < 0.1,
		"closing at the load %s, phase %d, controls %s, blackout %.2f, strain %.2f, %.3f m from where the save stood" % [str(closing), _survival.phase, str(_player.controls_enabled), float(_visor.get(&"blackout")), float(_visor.get(&"strain")), off])
	_remove_check_save()


## Dust collects over visor dust_collect_seconds of play: one second of frames adds
## 1 / dust_collect_seconds, and a paused second adds nothing.
func _check_visor_dust_paused() -> void:
	Game.new_game()
	await _frames(3)
	Game.paused = true
	var d0: float = float(_visor.call(&"dust_amount"))
	await _frames(60)
	var d1: float = float(_visor.call(&"dust_amount"))
	Game.paused = false
	await _frames(60)
	var d2: float = float(_visor.call(&"dust_amount"))
	var per_second: float = 1.0 / float(_visor.get(&"dust_collect_seconds"))
	_check("visor dust stands still while the game is paused and collects while it runs", d1 == d0 and absf((d2 - d1) - per_second) < per_second * 0.1,
		"dust %.5f, after a paused second %.5f, after a running second %.5f (one second is %.5f)" % [d0, d1, d2, per_second])


# --- 18. pipe pieces --------------------------------------------------------------------------

## The view's turn, in quarter turns clockwise, from its basis.
func _turns_of(n: Node3D) -> int:
	var z: Vector3 = n.global_basis.z
	return posmod(roundi(-atan2(z.x, z.z) / (PI * 0.5)), 4)


## The sides of `cell` whose edge midpoint has one of view `v`'s pipe_port markers, a bit per side.
func _pipe_ends(v: EntityView, cell: Vector2i) -> int:
	var mask: int = 0
	if v == null or v.model == null:
		return -1
	for p: Vector3 in _pipe_marks(v):
		for side: int in range(4):
			var edge: Vector3 = Vector3(float(cell.x) + 0.5, 0.0, float(cell.y) + 0.5) + _vec(side) * 0.5
			if Vector2(p.x - edge.x, p.z - edge.z).length() < 0.02:
				mask |= 1 << side
	return mask


func _pipe_marks(v: EntityView) -> Array[Vector3]:
	if v == null or v.model == null:
		var none: Array[Vector3] = []
		return none
	return _marks_in(v.model)


func _marks_in(root: Node) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for c: Node in root.find_children("pipe_port*", "Node3D", true, false):
		out.append((c as Node3D).global_position)
	return out


## The caps under `holder` (a pipe view or the ghost) on `cell`: a bit per side for each cap on that
## edge's middle, on one of `model`'s pipe_port markers and facing out; -1 when a cap stands
## anywhere else or two share an edge.
func _cap_sides(holder: Node, model: Node, cell: Vector2i) -> int:
	if holder == null or model == null:
		return -1
	var caps: Node = holder.get_node_or_null(^"Caps")
	if caps == null:
		return 0
	var marks: Array[Vector3] = _marks_in(model)
	var mask: int = 0
	for c: Node in caps.get_children():
		var cap: Node3D = c as Node3D
		var at: Vector3 = cap.global_position
		var out: Vector3 = -cap.global_basis.z.normalized()
		var side: int = -1
		for s: int in range(4):
			var edge: Vector3 = Vector3(float(cell.x) + 0.5, 0.0, float(cell.y) + 0.5) + _vec(s) * 0.5
			if Vector2(at.x - edge.x, at.z - edge.z).length() < 0.005 and out.dot(_vec(s)) > 0.999:
				side = s
		var on_mark: bool = false
		for m: Vector3 in marks:
			if m.distance_to(at) < 0.005:
				on_mark = true
		if side < 0 or not on_mark or mask & (1 << side):
			return -1
		mask |= 1 << side
	return mask


## The material_override of every mesh in `holder`'s caps.
func _cap_paints(holder: Node) -> Array[Material]:
	var out: Array[Material] = []
	var caps: Node = holder.get_node_or_null(^"Caps") if holder != null else null
	if caps != null:
		for n: Node in caps.find_children("*", "GeometryInstance3D", true, false):
			out.append((n as GeometryInstance3D).material_override)
	return out


static func _all_are(paints: Array[Material], want: Material) -> bool:
	for m: Material in paints:
		if m != want:
			return false
	return true


## Each of the 16 link shapes gets its piece and turn, a removed neighbour reshapes the pipe, a pipe
## meets a tank's and the lander's fittings, and the ghost shows the piece it will be.
func _check_pipe_pieces() -> void:
	Game.new_game(FREE)
	await _frames(3)
	var sim: Sim = Game.sim
	var placed: int = 0
	var refused: int = 0
	for mask: int in range(16):
		var c: Vector2i = PIPE_FIELD + Vector2i((mask % 4) * 4, (mask / 4) * 4)
		var cells: Array[Vector2i] = [c]
		var dirs: Array[int] = [0]
		for side: int in range(4):
			if mask & (1 << side):
				cells.append(c + Grid.dir_vec(side))
				dirs.append(side)
		for k: int in range(cells.size()):
			if _place(&"pipe", cells[k], dirs[k]) != 0:
				placed += 1
			else:
				refused += 1
	await _frames(2)
	var shape_bad: Array[String] = []
	var ends_bad: Array[String] = []
	for mask: int in range(16):
		var c: Vector2i = PIPE_FIELD + Vector2i((mask % 4) * 4, (mask / 4) * 4)
		var v: EntityView = _views.view(sim.entity_at(c))
		var want: Array = PIPE_WANT[mask]
		var got_piece: StringName = v.piece if v != null else &""
		var got_turns: int = _turns_of(v) if v != null else -1
		if got_piece != StringName(want[0]) or got_turns != int(want[1]):
			shape_bad.append("links %d: %s turned %d, want %s turned %d" % [mask, got_piece, got_turns, str(want[0]), int(want[1])])
		var ends: int = _pipe_ends(v, c)
		if ends != int(PIPE_ENDS[mask]):
			ends_bad.append("links %d: ends %d, want %d" % [mask, ends, int(PIPE_ENDS[mask])])
	_check("each of the 16 link shapes shows its pipe piece and turn", refused == 0 and shape_bad.is_empty(), "%d pipes placed, %d refused; %s" % [placed, refused, "; ".join(shape_bad) if not shape_bad.is_empty() else "all 16 right"])
	_check("each pipe's ends sit on the edges it joins, running straight through for one link or none", ends_bad.is_empty(), "; ".join(ends_bad) if not ends_bad.is_empty() else "16 shapes, ends on the edges they join")

	# Hand-worked: the centres with no link or one carry 6 caps (PIPE_CAPS), and each of the 32 arms
	# joins only its centre, so it is capped on its far end. Each pipe's build line takes 0.3 s, 18
	# frames at 60 fps, before its caps take their own material.
	await _frames(30)
	var caps_bad: Array[String] = []
	var cap_count: int = 0
	var cap_paints: Array[Material] = []
	for mask: int in range(16):
		var c: Vector2i = PIPE_FIELD + Vector2i((mask % 4) * 4, (mask / 4) * 4)
		var want_at: Dictionary = {c: int(PIPE_CAPS[mask])}
		for side: int in range(4):
			if mask & (1 << side):
				want_at[c + Grid.dir_vec(side)] = 1 << side
		for cell: Vector2i in want_at:
			var v: EntityView = _views.view(sim.entity_at(cell))
			var got: int = _cap_sides(v, v.model if v != null else null, cell)
			if got != int(want_at[cell]):
				caps_bad.append("%s: caps %d, want %d" % [str(cell), got, int(want_at[cell])])
			if v != null and v.get_node_or_null(^"Caps") != null:
				cap_count += v.get_node(^"Caps").get_child_count()
				cap_paints.append_array(_cap_paints(v))
	_check("a cap closes each pipe end that joins nothing, on the end's fitting and facing out", caps_bad.is_empty() and cap_count == 38,
		"%d caps (want 38); %s" % [cap_count, "; ".join(caps_bad) if not caps_bad.is_empty() else "every free end capped, no linked end capped"])
	_check("caps on built pipes keep their own material", not cap_paints.is_empty() and _all_are(cap_paints, null), "%d cap meshes" % cap_paints.size())

	# The tee joined east, south and west loses its west pipe, then its south pipe, then gets the
	# south one back.
	var tee: Vector2i = PIPE_FIELD + Vector2i((14 % 4) * 4, (14 / 4) * 4)
	var steps: Array[String] = []
	var tee_view: Callable = func() -> String:
		var tv: EntityView = _views.view(sim.entity_at(tee))
		return "%s %d caps %d" % [tv.piece, _turns_of(tv), _cap_sides(tv, tv.model, tee)] if tv != null else "none"
	steps.append(tee_view.call())
	_send(Cmd.remove(sim.entity_at(tee + Vector2i(-1, 0))))
	steps.append(tee_view.call())
	_send(Cmd.remove(sim.entity_at(tee + Vector2i(0, 1))))
	steps.append(tee_view.call())
	_place(&"pipe", tee + Vector2i(0, 1), Grid.S)
	steps.append(tee_view.call())
	# Hand-worked: E+S+W is the tee at rest; E+S the elbow turned 3; E alone a straight turned 1,
	# open to the west so capped there (8); the cap goes when the south pipe comes back.
	_check("a pipe re-shapes and re-caps when a neighbour goes or comes", steps == ["pipe_tee 0 caps 0", "pipe_elbow 3 caps 0", "pipe_straight 1 caps 8", "pipe_elbow 3 caps 0"], " -> ".join(steps))

	# A 2 x 2 tank at TANK_CELL: a pipe on the west of its north-west cell and one on the north.
	_place(&"tank", TANK_CELL, 0)
	var west: Vector2i = TANK_CELL + Vector2i(-1, 0)
	var north: Vector2i = TANK_CELL + Vector2i(0, -1)
	_place(&"pipe", west, 0)
	_place(&"pipe", north, Grid.E)
	var tank_marks: Array[Vector3] = _pipe_marks(_views.view(sim.entity_at(TANK_CELL)))
	var tank_bad: Array[String] = []
	# West pipe: joins east only, so a straight turned 1 whose east end meets the tank's port at
	# (TANK.x, TANK.z + 0.5); north pipe: joins south only, straight turned 0, end at (TANK.x + 0.5, TANK.z).
	for pair: Array in [[west, 1, Grid.E, Vector2(float(TANK_CELL.x), float(TANK_CELL.y) + 0.5)], [north, 0, Grid.S, Vector2(float(TANK_CELL.x) + 0.5, float(TANK_CELL.y))]]:
		var cell: Vector2i = pair[0]
		var pv: EntityView = _views.view(sim.entity_at(cell))
		var meet: Vector2 = pair[3]
		var has_mark: bool = false
		for m: Vector3 in tank_marks:
			if Vector2(m.x, m.z).distance_to(meet) < 0.02:
				has_mark = true
		if pv == null or pv.piece != &"pipe_straight" or _turns_of(pv) != int(pair[1]) or not (_pipe_ends(pv, cell) & (1 << int(pair[2]))) or not has_mark:
			tank_bad.append("%s: %s turned %d, ends %d, tank fitting at %s %s" % [str(cell), pv.piece if pv != null else &"none", _turns_of(pv) if pv != null else -1, _pipe_ends(pv, cell), str(meet), str(has_mark)])
	_check("pipes beside a tank join its fittings", tank_bad.is_empty(), "; ".join(tank_bad) if not tank_bad.is_empty() else "west pipe straight 1 and north pipe straight 0, both ends on a tank fitting")

	# The lander at (-2, -2): oxygen in on cell (0, 2) south, so its pipe goes on (0, 3); water in on
	# (2, 0) east, pipe on (3, 0). Each is placed turned across its port, so only the port's link
	# turns it to face the lander.
	_place(&"pipe", Vector2i(0, 3), Grid.E)
	_place(&"pipe", Vector2i(3, 0), Grid.N)
	var lander_marks: Array[Vector3] = _pipe_marks(_views.view(sim.lander_id()))
	var lander_bad: Array[String] = []
	for pair: Array in [[Vector2i(0, 3), 0, Grid.N, Vector2(0.5, 3.0)], [Vector2i(3, 0), 1, Grid.W, Vector2(3.0, 0.5)]]:
		var cell: Vector2i = pair[0]
		var pv: EntityView = _views.view(sim.entity_at(cell))
		var meet: Vector2 = pair[3]
		var has_mark: bool = false
		for m: Vector3 in lander_marks:
			if Vector2(m.x, m.z).distance_to(meet) < 0.02:
				has_mark = true
		if pv == null or pv.piece != &"pipe_straight" or _turns_of(pv) != int(pair[1]) or not (_pipe_ends(pv, cell) & (1 << int(pair[2]))) or not has_mark:
			lander_bad.append("%s: %s turned %d, ends %d, lander fitting at %s %s" % [str(cell), pv.piece if pv != null else &"none", _turns_of(pv) if pv != null else -1, _pipe_ends(pv, cell), str(meet), str(has_mark)])
	_check("pipes on the lander's oxygen and water ports join its fittings", lander_bad.is_empty(), "; ".join(lander_bad) if not lander_bad.is_empty() else "oxygen pipe straight 0, water pipe straight 1, both ends on a lander fitting")

	# With the cross's centre gone, the empty cell between its west and south arms has a pipe on its
	# north and east sides, so the ghost there is the elbow turned 2.
	var cross: Vector2i = PIPE_FIELD + Vector2i((15 % 4) * 4, (15 / 4) * 4)
	var spot: Vector2i = cross + Vector2i(-1, 1)
	_send(Cmd.remove(sim.entity_at(cross)))
	EventBus.build_select_requested.emit(&"pipe")
	await _stand(float(spot.x) + 0.5, float(spot.y) + 4.5)
	await _aim_ground(float(spot.x) + 0.5, float(spot.y) + 0.5)
	await _frames(2)
	var ghost_piece: StringName = StringName(str(_build.get(&"_ghost_piece")))
	var ghost_turns: int = _turns_of(_build.ghost) if _build.ghost != null else -1
	_check("the pipe ghost shows the piece it will be", _build.ghost_origin == spot and ghost_piece == &"pipe_elbow" and ghost_turns == 2,
		"ghost at %s (want %s): %s turned %d, want pipe_elbow turned 2" % [str(_build.ghost_origin), str(spot), ghost_piece, ghost_turns])
	var ghost_caps: Array[String] = ["elbow %d" % _cap_sides(_build.ghost, _build.ghost, spot)]
	# North of the lone pipe at PIPE_FIELD the ghost joins it to the south, so runs north-south with
	# a cap on the north (1). On open ground it lies along the hand's rotation, capped at both ends.
	var lone_north: Vector2i = PIPE_FIELD + Vector2i(0, -1)
	await _stand(float(lone_north.x) + 0.5, float(lone_north.y) + 4.5)
	await _aim_ground(float(lone_north.x) + 0.5, float(lone_north.y) + 0.5)
	await _frames(2)
	ghost_caps.append("one link %d" % _cap_sides(_build.ghost, _build.ghost, _build.ghost_origin))
	var ghost_paint_ok: bool = _all_are(_cap_paints(_build.ghost), _paint(_build.ghost)) and not _cap_paints(_build.ghost).is_empty()
	var open: Vector2i = PIPE_FIELD + Vector2i(-2, 0)
	await _stand(float(open.x) + 0.5, float(open.y) + 4.5)
	await _aim_ground(float(open.x) + 0.5, float(open.y) + 0.5)
	await _frames(2)
	var r: int = _build.hand_rotation
	ghost_caps.append("no link %d" % _cap_sides(_build.ghost, _build.ghost, _build.ghost_origin))
	_check("the pipe ghost caps its free ends like the pipe it will be, in the ghost's paint",
		ghost_caps == ["elbow 0", "one link 1", "no link %d" % ((1 << r) | (1 << Grid.opposite(r)))] and ghost_paint_ok and _build.ghost_origin == open,
		"%s (hand turned %d), paint matches the ghost %s, ghost at %s" % [", ".join(ghost_caps), r, str(ghost_paint_ok), str(_build.ghost_origin)])
	EventBus.build_select_requested.emit(&"")
	await _frames(2)

	# Blueprints: two pipes in a line are capped on their outer ends in the blueprint hologram; once
	# the first is fed and built its cap takes the pipe's own material.
	Game.new_game({"all_unlocked": true})
	await _frames(3)
	sim = Game.sim
	var b0: int = _place(&"pipe", PIPE_FIELD, 0)
	var b1: int = _place(&"pipe", PIPE_FIELD + Vector2i(0, 1), 0)
	await _frames(2)
	var bv0: EntityView = _views.view(b0)
	var bv1: EntityView = _views.view(b1)
	var bp: String = "caps %d and %d" % [_cap_sides(bv0, bv0.model if bv0 != null else null, PIPE_FIELD), _cap_sides(bv1, bv1.model if bv1 != null else null, PIPE_FIELD + Vector2i(0, 1))]
	var holo: Material = Looks.ghost(Looks.BLUEPRINT)
	var as_blueprint: bool = bv0 != null and bv1 != null and not bv0.built and _all_are(_cap_paints(bv0), holo) and _all_are(_cap_paints(bv1), holo) and not _cap_paints(bv0).is_empty()
	_send(Cmd.take(sim.lander_id(), &"iron_plate", 1))
	_send(Cmd.contribute(b0))
	await _frames(2)
	# 2 frames into the pipe's 0.3 s build line (18 frames) it is still rising.
	var rising: bool = bv0 != null and bv0.built and bv0.is_building() and not _cap_paints(bv0).is_empty() and _all_are(_cap_paints(bv0), holo)
	var rising_seen: String = "built %s, building %s, caps in the hologram %s" % [str(bv0.built if bv0 != null else false), str(bv0.is_building() if bv0 != null else false), str(_all_are(_cap_paints(bv0), holo))]
	await _frames(30)
	var built_own: bool = bv0 != null and bv0.built and not bv0.is_building() and not _cap_paints(bv0).is_empty() and _all_are(_cap_paints(bv0), null) and _all_are(_cap_paints(bv1), holo)
	_check("blueprint pipes are capped on their open ends in the hologram, and a built one's cap takes its own material",
		bp == "caps 1 and 4" and as_blueprint and built_own, "%s (want 1 and 4), hologram %s, after building %s" % [bp, str(as_blueprint), str(built_own)])
	_check("a built pipe's caps keep the hologram while its build line rises", rising, "2 frames after the last part: " + rising_seen)
	await _check_pipe_drag()


## A drag with a pipe in hand lays a pipe on each cell it crosses, each shaped and capped by what it
## joins; a cell that would mix two fluids is refused on its own and the rest of the line is laid.
func _check_pipe_drag() -> void:
	Game.new_game(FREE)
	await _frames(3)
	var sim: Sim = Game.sim
	for cell: Vector2i in DRAG_OXYGEN + DRAG_WATER:
		_place(&"pipe", cell, 0)
	EventBus.build_select_requested.emit(&"pipe")
	await _stand(1.5, 10.5)
	_refused.clear()
	_refused_details.clear()
	var before: int = sim.entities().size()
	await _aim_ground(-0.5, 6.5)
	_player.primary_pressed.emit()
	var blocked: String = "never on (2, 6)"
	for x: float in [0.5, 1.5, 2.5, 3.5, 4.5]:
		await _aim_ground(x, 6.5)
		if _build.ghost_origin == Vector2i(2, 6):
			var red: bool = _build.ghost != null and _paint(_build.ghost) == Looks.ghost(Looks.GHOST_BAD)
			blocked = "%s %s" % [_build.ghost_error, "red" if red else "not red"]
	_player.primary_released.emit()
	await _frames(2)
	var got: Array[String] = []
	for x: int in range(-1, 5):
		var cell: Vector2i = Vector2i(x, 6)
		var v: EntityView = _views.view(sim.entity_at(cell))
		if v == null:
			got.append("%s none" % str(cell))
		else:
			got.append("%s %s %d caps %d" % [str(cell), v.piece, _turns_of(v), _cap_sides(v, v.model, cell)])
	var laid: int = sim.entities().size() - before
	var drag_refused: Array[StringName] = _refused.duplicate()
	_check("dragging a pipe lays a line shaped and capped by what each pipe joins, refusing only the cell that would mix fluids",
		got == DRAG_WANT and laid == 3 and drag_refused == [Cmd.FLUID_MIX] and blocked == "%s red" % Cmd.FLUID_MIX,
		"%s; %d laid (want 3), refusals %s, ghost on (2, 6) %s" % [", ".join(got), laid, str(drag_refused), blocked])

	# Then a click on the red ghost at (2, 6), and one on the player's own cell. The two fluid_mix
	# refusals carry the sim's answer, fluids oxygen and water in ascending order; build mode's own
	# player_inside refusal has none and sends {}.
	await _aim_ground(2.5, 6.5)
	_player.primary_pressed.emit()
	_player.primary_released.emit()
	await _frames(2)
	var toast_text: String = str(_hud.get_node(^"Toast").call(&"shown_text"))
	await _aim_ground(_player.global_position.x + 0.05, _player.global_position.z + 0.05)
	_player.primary_pressed.emit()
	_player.primary_released.emit()
	await _frames(2)
	EventBus.build_select_requested.emit(&"")
	await _frames(2)
	var want_details: Array = [[&"oxygen", &"water"], [&"oxygen", &"water"], {}]
	var details_ok: bool = _refused_details.size() == want_details.size()
	var seen: Array[String] = []
	for i: int in range(_refused_details.size()):
		var d: Variant = _refused_details[i]
		if not d is Dictionary:
			seen.append("left out")
			details_ok = false
			continue
		var detail: Dictionary = d
		seen.append(str(detail.get("fluids", "{}" if detail.is_empty() else "no fluids")))
		if i < want_details.size():
			var want: Variant = want_details[i]
			if want is Dictionary:
				details_ok = details_ok and detail.is_empty()
			else:
				details_ok = details_ok and detail.get("fluids") is Array and (detail["fluids"] as Array) == (want as Array)
	var named: bool = toast_text.contains(sim.data.item(&"oxygen").name) and toast_text.contains(sim.data.item(&"water").name)
	_check("build mode's refusals carry the sim's answer: the fluids that would mix for the dragged cell and the red ghost, {} for its own",
		_refused == [Cmd.FLUID_MIX, Cmd.FLUID_MIX, &"player_inside"] and details_ok and named,
		"refusals %s with %s, toast '%s'" % [str(_refused), ", ".join(seen), toast_text])


# --- 19. side feeds and fittings --------------------------------------------------------------

## World triangles of every visible mesh under `root`, except under nodes named in `skip`.
func _tris_of(root: Node, skip: Array[String]) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var skipped: bool = false
		var at: Node = mi
		while at != null and at != root:
			if skip.has(String(at.name)):
				skipped = true
			at = at.get_parent()
		if skipped:
			continue
		var xf: Transform3D = mi.global_transform
		for p: Vector3 in mi.mesh.get_faces():
			out.append(xf * p)
	return out


static func _box_of(tris: PackedVector3Array) -> AABB:
	if tris.is_empty():
		return AABB()
	var box: AABB = AABB(tris[0], Vector3.ZERO)
	for p: Vector3 in tris:
		box = box.expand(p)
	return box


## Edges of either triangle list that pass through a triangle of the other. Edge ends are pulled in
## 2 mm so parts that only touch do not count.
static func _crossings(a: PackedVector3Array, b: PackedVector3Array) -> int:
	return _edges_through(a, b) + _edges_through(b, a)


static func _edges_through(a: PackedVector3Array, b: PackedVector3Array) -> int:
	var n: int = 0
	var box_b: AABB = _box_of(b).grow(0.003)
	for t: int in range(0, a.size(), 3):
		for e: int in range(3):
			var p: Vector3 = a[t + e]
			var q: Vector3 = a[t + (e + 1) % 3]
			var d: Vector3 = q - p
			var length: float = d.length()
			if length < 0.005:
				continue
			p += d / length * 0.002
			q -= d / length * 0.002
			if not box_b.intersects(AABB(p, Vector3.ZERO).expand(q)):
				continue
			for s: int in range(0, b.size(), 3):
				if Geometry3D.segment_intersects_triangle(p, q, b[s], b[s + 1], b[s + 2]) != null:
					n += 1
	return n


## The triangles of `all` whose bounds meet `box`.
static func _tris_near(all: PackedVector3Array, box: AABB) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for t: int in range(0, all.size(), 3):
		var tb: AABB = AABB(all[t], Vector3.ZERO).expand(all[t + 1]).expand(all[t + 2])
		if tb.intersects(box):
			out.append(all[t])
			out.append(all[t + 1])
			out.append(all[t + 2])
	return out


func _iron_cells() -> Array[Vector2i]:
	for d: Dictionary in Game.data.map.deposits:
		if d["item"] == &"iron_ore":
			return Grid.block(d["centre"] as Vector2, d["size"] as Vector2i)
	return []


## [world transform, world triangles] of the belt item instance drawn with its origin at `p` (in
## BeltItems' frame), or [] when none is.
func _drawn_at(bi: BeltItems, p: Vector3) -> Array:
	var want: Vector3 = bi.global_transform * p
	for node: Node in bi.get_children():
		var mmi: MultiMeshInstance3D = node as MultiMeshInstance3D
		if mmi == null:
			continue
		var mm: MultiMesh = mmi.multimesh
		for j: int in range(maxi(mm.visible_instance_count, 0)):
			var xf: Transform3D = mmi.global_transform * mm.get_instance_transform(j)
			if xf.origin.distance_to(want) < 1e-4:
				var tris: PackedVector3Array = PackedVector3Array()
				for q: Vector3 in mm.mesh.get_faces():
					tris.append(xf * q)
				return [xf, tris]
	return []


## The smallest scale any item the sim holds on a belt is drawn at this frame: 0 when one is not
## drawn at all.
func _least_drawn_scale(bi: BeltItems) -> float:
	var least: float = 1.0
	for i: int in range(bi.item_count()):
		var drawn: Array = _drawn_at(bi, bi.item_position(i))
		if drawn.is_empty():
			return 0.0
		var s: Vector3 = (drawn[0] as Transform3D).basis.get_scale()
		least = minf(least, minf(s.x, minf(s.y, s.z)))
	return least


## The audit's layout (scenes/dev/audit/audit_machines.gd _belt_items): a drill on the iron facing
## north hands ore onto the south side of a belt running east; the line turns south and then east
## into a smelter turned east. Every drawn item, every frame, against the belt bodies (their
## Surface is what items ride on), the drill and the smelter: no edge of one passes through the
## other. Every item on a belt is drawn whole. Ore first shows on the belt's edge with its back in
## the drill's fitting, and once the smelter takes it, it goes on into the fitting and is last seen
## wholly inside.
func _check_side_feed() -> void:
	Game.new_game(FREE)
	await _frames(3)
	var sim: Sim = Game.sim
	var o: Vector2i = _iron_cells()[0] + Vector2i(3, 5)
	var drill: int = _place(&"drill", o, Grid.N)
	var path: Array[Array] = [[o + Vector2i(0, -1), Grid.E], [o + Vector2i(1, -1), Grid.E], [o + Vector2i(2, -1), Grid.E], [o + Vector2i(3, -1), Grid.S],
		[o + Vector2i(3, 0), Grid.S], [o + Vector2i(3, 1), Grid.S], [o + Vector2i(3, 2), Grid.E], [o + Vector2i(4, 2), Grid.E]]
	for p: Array in path:
		_place(&"belt", p[0] as Vector2i, int(p[1]))
	var smelter: int = _place(&"smelter", o + Vector2i(5, 2), Grid.E)
	await _frames(3)
	var solids: Dictionary = {}
	for e: Dictionary in sim.entities():
		var id: int = e["id"]
		var v: EntityView = _views.view(id)
		if v != null and v.kind != &"lander":
			solids[id] = _tris_of(v.model, ["Surface", "Fx"])
	var last_cell: Vector2i = o + Vector2i(4, 2)
	# The drill's out fitting opens on the north edge of its cell o; the smelter's in fitting on the
	# west edge of its cell o + (5, 2), the east edge of the last belt.
	var out_edge: float = float(o.y)
	var in_edge: float = float(o.x + 5)
	var bi: BeltItems = _views.belt_items
	var samples: int = 0
	var hits: int = 0
	var hit_note: String = ""
	var unsettled: int = 0
	var settle_note: String = ""
	# Out of the drill: the newest ore is the one furthest in (largest z). On its first frame its
	# centre is no further north of out_edge than the belt moves it in one tick, its south end still
	# in the mouth, and it is whole. Into the smelter: the front-most ore on the last cell (largest
	# x), last drawn all inside (its west extent past in_edge).
	var tick_move: float = 1.0 / float(sim.data.machine(&"belt").slots * sim.data.machine(&"belt").slot_ticks)
	var first_past: float = -INF
	var first_tail: float = INF
	var first_size: float = INF
	var new_ore: int = 0
	var last_out_z: float = -INF
	var last_in: float = INF
	var last_in_x: float = -INF
	var last_in_x_back: float = 0.0
	var swallowed: int = 0
	var least: float = 1.0
	var least_note: String = ""
	var ghosts: int = 0
	for f: int in range(900):
		await _frames(1)
		var out_z: float = -INF
		var out_past: float = 0.0
		var out_tail: float = 0.0
		var out_size: float = 0.0
		var in_x: float = -INF
		var in_back: float = 0.0
		var whole: float = _least_drawn_scale(bi)
		if whole < least:
			least = whole
			if whole <= 0.999:
				least_note = "frame %d" % f
		ghosts = maxi(ghosts, bi.ghost_count())
		for node: Node in bi.get_children():
			var mmi: MultiMeshInstance3D = node as MultiMeshInstance3D
			if mmi == null:
				continue
			var faces: PackedVector3Array = mmi.multimesh.mesh.get_faces()
			for j: int in range(maxi(mmi.multimesh.visible_instance_count, 0)):
				var xf: Transform3D = mmi.global_transform * mmi.multimesh.get_instance_transform(j)
				var item: PackedVector3Array = PackedVector3Array()
				for q: Vector3 in faces:
					item.append(xf * q)
				var box: AABB = _box_of(item)
				samples += 1
				var at: Vector3 = xf.origin
				if at.x > float(o.x) and at.x < float(o.x + 1) and at.z > float(o.y - 1) and at.z > out_z:
					out_z = at.z
					out_past = out_edge - at.z
					out_tail = box.end.z - out_edge
					var s: Vector3 = xf.basis.get_scale()
					out_size = minf(s.x, minf(s.y, s.z))
				if at.z > float(o.y + 2) and at.z < float(o.y + 3) and at.x > float(o.x + 4) and at.x > in_x:
					in_x = at.x
					in_back = box.position.x - in_edge
				for id: int in solids:
					var near: PackedVector3Array = _tris_near(solids[id], box.grow(0.01))
					if near.is_empty():
						continue
					var n: int = _crossings(item, near)
					if n > 0:
						hits += 1
						if hit_note == "":
							hit_note = "frame %d item at %s through %s (%d edges)" % [f, str(xf.origin), str(sim.entity(id).get("def", "")), n]
		for i: int in range(bi.item_count()):
			var cell: Vector2i = bi.item_cell(i)
			var p: Vector3 = bi.item_position(i)
			if bi.item_slot(i) == 1 and cell != last_cell:
				var top: float = _surface_y(cell)
				if absf(p.y - top) > 0.002:
					unsettled += 1
					if settle_note == "":
						settle_note = "frame %d front item on %s at %.3f, surface %.3f" % [f, str(cell), p.y, top]
		if out_z > last_out_z + 0.01:
			new_ore += 1
			first_past = maxf(first_past, out_past)
			first_tail = minf(first_tail, out_tail)
			first_size = minf(first_size, out_size)
		last_out_z = out_z
		# The front-most ore went into the smelter when the one now front-most is well behind it.
		if last_in_x > -INF and in_x < last_in_x - 0.05:
			swallowed += 1
			last_in = minf(last_in, last_in_x_back)
		last_in_x = in_x
		last_in_x_back = in_back
	var made: int = _count(sim, smelter, &"iron_plate") + _count(sim, smelter, &"iron_ore")
	_check("ore handed onto a belt's side and into a smelter never passes through a rail, a fitting or a wall", drill != 0 and smelter != 0 and samples > 500 and hits == 0 and made > 0,
		"%d item samples over 900 frames, %d through something; smelter holds %d; %s" % [samples, hits, made, hit_note])
	_check("side-fed ore is set down on the surface before it moves on", unsettled == 0, "%s" % (settle_note if settle_note != "" else "every front-slot item on the surface"))
	_check("every item on a belt is drawn whole, every frame", least > 0.999,
		"smallest drawn %.3f%s" % [least, (" at " + least_note) if least_note != "" else ""])
	# Started whole as far into the drill's fitting as fits (depth less reach less 5 mm), new ore was
	# first drawn with its centre 0.142 m inside the mouth.
	_check("ore first shows whole on the belt's edge with its back in the drill's fitting", new_ore > 3 and first_past >= -0.002 and first_past <= tick_move + 0.002 and first_tail > 0.0 and first_size > 0.999,
		"%d new ore; first drawn with the centre up to %.3f m out of the mouth (at most %.3f), the south end at least %.3f m in, smallest %.3f" % [new_ore, first_past, tick_move, first_tail, first_size])
	# Stopped whole short of the fitting's back, ore was last drawn with its west end 0.110 m short of
	# the mouth.
	_check("ore the smelter takes goes on into its fitting and is last drawn wholly inside", swallowed > 3 and last_in >= 0.0 and ghosts > 0,
		"%d ore went in, up to %d drawn going in at once; the least far in was last drawn with its west end %.3f m past the mouth" % [swallowed, ghosts, last_in])


## True when the belt at `cell` holds an item in `slot` that is ready to move on.
func _waiting_on(sim: Sim, cell: Vector2i, slot: int) -> bool:
	for row: Dictionary in sim.belt_items():
		var at: Vector2i = row["cell"]
		if at == cell and int(row["slot"]) == slot and int(row["ready"]) <= sim.tick:
			return true
	return false


## A crate pushes ore along JAM_BELTS belts into a smelter with no power, which fills its input and
## takes no more, so the front ore waits on the last belt. For JAM_SECONDS it is drawn whole every
## frame with its centre on the belt's end, its front in the smelter's fitting, no edge of it
## through the smelter, and nothing is drawn going in. Bugs caught: a waiting item drawn shrunk or
## not at all, one drawn on into the fitting while the sim still holds it, and the going-in shrink
## played for an item still on the belt.
func _check_blocked_intake() -> void:
	Game.new_game(UNPOWERED)
	await _frames(3)
	_send(Cmd.set_survival(false, false, false))
	var sim: Sim = Game.sim
	var def: GameData.MachineDef = sim.data.machine(&"smelter")
	var belt_def: GameData.MachineDef = sim.data.machine(&"belt")
	var port: Dictionary = {}
	for p: Dictionary in Grid.place_ports(def.ports, def.size, AIM_FIELD, Grid.N):
		if p["dir"] == &"in":
			port = p
	var mouth_cell: Vector2i = port["outside"]
	var heading: int = Grid.opposite(int(port["side"]))
	var smelter: int = _place(&"smelter", AIM_FIELD, Grid.N)
	for k: int in range(JAM_BELTS):
		_place(&"belt", mouth_cell - Grid.dir_vec(heading) * k, heading)
	var crate: int = _place(&"crate", mouth_cell - Grid.dir_vec(heading) * JAM_BELTS, heading)
	var ore: int = def.input_batches + JAM_BELTS * belt_def.slots + 2
	await _mine_ore(ore)
	_send(Cmd.put(crate, &"iron_ore", ore))
	var front: int = belt_def.slots - 1
	Game.paused = true
	var stepped: int = 0
	while stepped < 2000 and not (_count(sim, smelter, &"iron_ore") == def.input_batches and _waiting_on(sim, mouth_cell, front)):
		Game.step(10)
		stepped += 10
	Game.paused = false
	var jammed: bool = _count(sim, smelter, &"iron_ore") == def.input_batches and _waiting_on(sim, mouth_cell, front)
	var dir: Vector2i = Grid.dir_vec(heading)
	var fwd: Vector3 = Vector3(float(dir.x), 0.0, float(dir.y))
	var edge: Vector3 = Vector3(float(mouth_cell.x) + 0.5 + float(dir.x) * 0.5, 0.0, float(mouth_cell.y) + 0.5 + float(dir.y) * 0.5)
	var v: EntityView = _views.view(smelter)
	var walls: PackedVector3Array = _tris_of(v.model, ["Fx"]) if v != null else PackedVector3Array()
	var bi: BeltItems = _views.belt_items
	var t0: int = sim.tick
	var frames: int = 0
	var missing: int = 0
	var least: float = 1.0
	var off_end: float = 0.0
	var nose_least: float = INF
	var nose_most: float = -INF
	var hits: int = 0
	var ghosts: int = 0
	while sim.tick < t0 + JAM_SECONDS * GameData.TICKS_PER_SECOND and frames < JAM_SECONDS * 240:
		await _frames(1)
		frames += 1
		ghosts = maxi(ghosts, bi.ghost_count())
		var found: bool = false
		for i: int in range(bi.item_count()):
			if bi.item_cell(i) != mouth_cell or bi.item_slot(i) != front:
				continue
			var drawn: Array = _drawn_at(bi, bi.item_position(i))
			if drawn.is_empty():
				continue
			found = true
			var xf: Transform3D = drawn[0]
			var tris: PackedVector3Array = drawn[1]
			var s: Vector3 = xf.basis.get_scale()
			least = minf(least, minf(s.x, minf(s.y, s.z)))
			off_end = maxf(off_end, absf((xf.origin - edge).dot(fwd)))
			var nose: float = -INF
			for q: Vector3 in tris:
				nose = maxf(nose, (q - edge).dot(fwd))
			nose_least = minf(nose_least, nose)
			nose_most = maxf(nose_most, nose)
			if _crossings(tris, _tris_near(walls, _box_of(tris).grow(0.01))) > 0:
				hits += 1
		if not found:
			missing += 1
	var still: bool = _count(sim, smelter, &"iron_ore") == def.input_batches and _waiting_on(sim, mouth_cell, front)
	_check("a smelter with a full input leaves the front ore waiting on the belt's end, drawn whole with its front in the fitting, for %d s" % JAM_SECONDS,
		jammed and still and frames >= JAM_SECONDS * 30 and missing == 0 and least > 0.999 and off_end < 0.002 and nose_least > 0.1 and nose_most < 0.15 and hits == 0 and ghosts == 0,
		"jammed after %d ticks %s, still at the end %s; %d frames, %d without the front ore drawn; smallest %.3f; centre up to %.4f m off the belt's end; front %.3f to %.3f m into the mouth; %d frames through the smelter; up to %d drawn going in" % [stepped, str(jammed), str(still), frames, missing, least, off_end, nose_least, nose_most, hits, ghosts])


# --- pack resting place -----------------------------------------------------------------------

func _terrain_y(x: float, z: float) -> float:
	var terrain: CollisionObject3D = _world.get_node(^"Basin/Terrain") as CollisionObject3D
	var space: PhysicsDirectSpaceState3D = _world.get_world_3d().direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(x, 400.0, z), Vector3(x, -50.0, z), terrain.collision_layer)
	var skip: Array[RID] = []
	var hit: Dictionary = space.intersect_ray(q)
	while not hit.is_empty() and hit["collider"] != terrain:
		var rid: RID = hit["rid"]
		skip.append(rid)
		q.exclude = skip
		hit = space.intersect_ray(q)
	if hit.is_empty():
		return INF
	var p: Vector3 = hit["position"]
	return p.y


## Puts the player on the lowest top of a crystal or host rock in the ice field that holds them
## 0.25 m or more over the terrain. Where they stand, or Vector3.INF when no top holds them.
func _stand_on_crystal() -> Vector3:
	var solid: CollisionObject3D = _world.get_node_or_null(^"Basin/Deposits/Ice/Solid") as CollisionObject3D
	if solid == null:
		return Vector3.INF
	var space: PhysicsDirectSpaceState3D = _world.get_world_3d().direct_space_state
	var tops: Array[Vector4] = []
	for n: Node in solid.get_children():
		var cs: CollisionShape3D = n as CollisionShape3D
		if cs == null or cs.disabled or not cs.shape is ConvexPolygonShape3D:
			continue
		var points: PackedVector3Array = (cs.shape as ConvexPolygonShape3D).points
		var box: AABB = AABB(cs.global_transform * points[0], Vector3.ZERO)
		for p: Vector3 in points:
			box = box.expand(cs.global_transform * p)
		var best: Vector4 = Vector4(0.0, 0.0, 0.0, INF)
		var x: float = box.position.x
		while x <= box.end.x:
			var z: float = box.position.z
			while z <= box.end.z:
				var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(x, box.end.y + 1.0, z), Vector3(x, box.position.y - 1.0, z), solid.collision_layer)
				var hit: Dictionary = space.intersect_ray(q)
				if not hit.is_empty() and hit["collider"] == solid:
					var at: Vector3 = hit["position"]
					var normal: Vector3 = hit["normal"]
					var h: float = at.y - _terrain_y(x, z)
					if normal.angle_to(Vector3.UP) <= _player.floor_max_angle and h >= 0.25 and h < best.w:
						best = Vector4(at.x, at.y, at.z, h)
				z += 0.1
			x += 0.1
		if best.w < INF:
			tops.append(best)
	tops.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.w < b.w)
	for t: Vector4 in tops:
		_player.global_position = Vector3(t.x, t.y + 0.05, t.z)
		_player.velocity = Vector3.ZERO
		await _frames(30)
		var at: Vector3 = _player.global_position
		if _player.is_on_floor() and at.y - _terrain_y(at.x, at.z) >= 0.25:
			return at
	return Vector3.INF


## Puts the player on top of the crate's collider. Where they stand, or Vector3.INF.
func _stand_on_crate(crate: int) -> Vector3:
	var v: EntityView = _views.view(crate)
	if v == null:
		return Vector3.INF
	var top: float = -INF
	for n: Node in v.find_children("*", "CollisionShape3D", true, false):
		var cs: CollisionShape3D = n as CollisionShape3D
		var box: BoxShape3D = cs.shape as BoxShape3D
		if box != null:
			top = maxf(top, cs.global_position.y + box.size.y * 0.5)
	var rect: Rect2 = _collider_rect(v)
	var c: Vector2 = rect.get_center()
	_player.global_position = Vector3(c.x, top + 0.05, c.y)
	_player.velocity = Vector3.ZERO
	await _frames(30)
	var at: Vector3 = _player.global_position
	if _player.is_on_floor() and at.y - _terrain_y(at.x, at.z) >= 0.25:
		return at
	return Vector3.INF


## Runs the air out with the player standing at `stood` on `what`, waits for the wake, then checks
## the pack: on the terrain within PACK_RADIUS of where they stood, its lowest point within 2 cm of
## the terrain under it, and its collider clear of every rock, crystal, machine and other pack.
func _check_pack_drop(stood: Vector3, what: String) -> void:
	var sim: Sim = Game.sim
	# A blackout leaves a pack only when the backpack holds something.
	var outs: Array = sim.machine_view(sim.lander_id()).get("outputs", [])
	if not outs.is_empty():
		var slot: Dictionary = outs[0]
		_send(Cmd.take(sim.lander_id(), slot["item"], 1))
	var t_us: int = Time.get_ticks_usec()
	_survival.fall_point(1)
	var cost_ms: float = float(Time.get_ticks_usec() - t_us) / 1000.0
	var fired: Array[int] = []
	var on_event: Callable = func(e: Dictionary) -> void:
		if e["type"] == Events.BLACKOUT:
			fired.append(int(e.get("pack", 0)))
	EventBus.sim_event.connect(on_event)
	Game.paused = true
	_air_out(sim.data.rules.blackout_ticks)
	EventBus.sim_event.disconnect(on_event)
	Game.paused = false
	await _wait_wake(600)
	await _frames(3)
	var pack: int = fired[0] if fired.size() == 1 else 0
	var lay: Vector3 = _row_position(_pack_row(sim, pack))
	var view: Node3D = _survival.pack_view(pack)
	if view == null or lay == Vector3.INF:
		_check("a pack dropped by a player on %s rests on the terrain" % what, false, "%d blackouts, pack %d, view %s" % [fired.size(), pack, str(view)])
		return
	var low: Vector3 = Vector3(0.0, INF, 0.0)
	for p: Vector3 in _tris_of(view.get_node(^"Model"), []):
		if p.y < low.y:
			low = p
	var gap: float = low.y - _terrain_y(low.x, low.z)
	var moved: float = Vector2(lay.x - stood.x, lay.z - stood.z).length()
	var body: CollisionObject3D = view.get_node(^"Body") as CollisionObject3D
	var cs: CollisionShape3D = view.get_node(^"Body/Shape") as CollisionShape3D
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = cs.shape
	q.transform = cs.global_transform
	# Physics layers 1 (terrain, rocks, crystal hulls), 3 (machines) and 5 (pickups).
	q.collision_mask = 1 | 4 | 16
	q.exclude = [(_world.get_node(^"Basin/Terrain") as CollisionObject3D).get_rid(), body.get_rid()]
	var over: Array[String] = []
	for hit: Dictionary in _world.get_world_3d().direct_space_state.intersect_shape(q, 8):
		var other: Object = hit["collider"]
		over.append(str((other as Node).name) if other is Node else str(other))
	_check("a pack dropped by a player on %s rests on the terrain nearby, clear of everything else" % what,
		view.global_position.distance_to(lay) < 0.001 and moved <= PACK_RADIUS + 0.001 and absf(gap) <= 0.02 and over.is_empty(),
		"player stood %.2f m over the terrain; pack %.2f m from there, lowest point %+.3f m from the terrain under it, overlapping %s; finding the spot took %.1f ms" % [stood.y - _terrain_y(stood.x, stood.z), moved, gap, str(over) if not over.is_empty() else "nothing", cost_ms])


## Bugs caught: a pack left on a crystal's or a machine's top (in the air once the crystal gives way,
## or sitting on the machine), one dropped into a rock or a machine, one sunk into or held over the
## terrain.
func _check_pack_rest() -> void:
	Game.new_game(FREE)
	await _frames(3)
	var crate: int = _place(&"crate", PACK_CRATE, Grid.N)
	await _frames(3)
	var on_crystal: Vector3 = await _stand_on_crystal()
	if on_crystal == Vector3.INF:
		_check("the player can stand on a crystal in the ice field", false, "no hull top holds them 0.25 m up")
	else:
		await _check_pack_drop(on_crystal, "a crystal")
	var on_crate: Vector3 = await _stand_on_crate(crate)
	if on_crate == Vector3.INF:
		_check("the player can stand on a crate", false, "the crate at %s does not hold them" % str(PACK_CRATE))
	else:
		await _check_pack_drop(on_crate, "a crate")


# --- 20. the first view -----------------------------------------------------------------------

## "" when the player's camera holds the lander (its centre, at least a third of the samples across
## its width, within 12 m) and the gap between the two gate spires, with the lander's south hatch
## in view and the player clear of the lander's colliders; otherwise what is wrong.
func _spawn_view_error() -> String:
	var cam: Camera3D = _player.get_camera()
	var errs: Array[String] = []
	var eye: Vector3 = cam.global_position
	var centre: Vector3 = Vector3(LANDER_CENTRE.x, eye.y, LANDER_CENTRE.y)
	var to: Vector3 = centre - eye
	to.y = 0.0
	var across: Vector3 = Vector3.UP.cross(to).normalized()
	var seen: int = 0
	for k: int in range(21):
		if cam.is_position_in_frustum(centre + across * (-2.5 + 0.25 * float(k))):
			seen += 1
	if not cam.is_position_in_frustum(centre) or seen < 7:
		errs.append("lander %d of 21 samples in view" % seen)
	if to.length() > 12.0:
		errs.append("lander %.1f m away" % to.length())
	var hatch: Vector3 = Vector3(LANDER_CENTRE.x, 1.0, LANDER_CENTRE.y + 2.5)
	if not cam.is_position_in_frustum(hatch):
		errs.append("south hatch out of view")
	var gn: Node3D = _world.get_node(^"Basin/Landmarks/gate_north") as Node3D
	var gs: Node3D = _world.get_node(^"Basin/Landmarks/gate_south") as Node3D
	var gate: Vector3 = (gn.global_position + gs.global_position) * 0.5
	gate.y = eye.y + 5.0
	if not cam.is_position_in_frustum(gate):
		errs.append("gate gap at %s out of view" % str(gate))
	var cs: CollisionShape3D = _player.get_node(^"CollisionShape3D") as CollisionShape3D
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = cs.shape
	q.transform = cs.global_transform
	q.collision_mask = 4
	var touching: Array[Dictionary] = _world.get_world_3d().direct_space_state.intersect_shape(q, 4)
	if not touching.is_empty():
		errs.append("player inside %d machine colliders" % touching.size())
	return ", ".join(errs)


func _check_spawn_view() -> void:
	Game.new_game()
	await _frames(5)
	var p: Vector3 = _player.global_position
	var first: String = _spawn_view_error()
	_check("the first view holds the lander, its hatch and the east gate", first == "" and Vector2(p.x, p.z).distance_to(SPAWN_XZ) <= 0.5,
		"player at (%.2f, %.2f); %s" % [p.x, p.z, first if first != "" else "lander, hatch and gate in view"])
	await _stand(FALL_XZ.x, FALL_XZ.y)
	Game.paused = true
	_air_out(Game.sim.data.rules.blackout_ticks + 1)
	await _frames(2)
	var waited: int = await _wait_wake(600)
	Game.paused = false
	await _frames(2)
	p = _player.global_position
	var woke: String = _spawn_view_error()
	_check("waking from a blackout gives the same view", waited < 600 and woke == "" and Vector2(p.x, p.z).distance_to(SPAWN_XZ) <= 0.5,
		"woke after %d frames at (%.2f, %.2f); %s" % [waited, p.x, p.z, woke if woke != "" else "lander, hatch and gate in view"])


# --- 21. a save that will not load ------------------------------------------------------------

func _check_bad_save() -> void:
	_remove_check_save()
	Game.new_game()
	await _frames(3)
	var bad_path: String = Game.bad_save_path()
	var running: Sim = Game.sim
	var old_bad: PackedByteArray = PackedByteArray([9, 9, 9])
	var garbled: PackedByteArray = PackedByteArray([1, 2, 3, 4, 5, 6, 7, 8])
	_write_bytes(bad_path, old_bad)
	_write_bytes(CHECK_SAVE, garbled)
	_refused.clear()
	_catcher.expecting = true
	var first: bool = Game.load_game()
	var second: bool = Game.load_game()
	_catcher.expecting = false
	var kept: PackedByteArray = FileAccess.get_file_as_bytes(bad_path) if FileAccess.file_exists(bad_path) else PackedByteArray()
	var refusals: int = _refused.count(&"bad_save")
	_check("a save that will not load moves to the .bad file over the old one, and says so once",
		bad_path == "user://play_check_save.bad" and not first and not second and not Game.has_save() and kept == garbled and refusals == 1 and Game.sim == running,
		"bad file %s holds %s, save left %s, loads %s %s, %d bad_save refusals, same game %s" % [bad_path, str(kept), str(Game.has_save()), str(first), str(second), refusals, str(Game.sim == running)])
	var saved: bool = Game.save_game()
	var still: PackedByteArray = FileAccess.get_file_as_bytes(bad_path)
	_check("the next save leaves the bad file alone", saved and Game.has_save() and still == garbled, "saved %s, bad file %s" % [str(saved), str(still)])
	_remove_check_save()


# --- 22. aiming at machines -------------------------------------------------------------------

## Every machine from eye height on each side, 2 m and 8 m from its footprint, aimed at the point of
## its model nearest the middle of its box: the look target is that machine. Its colliders sit on
## the machines layer, carry its entity id and stay inside its cells. A machine with no scene yet is
## listed, not aimed at.
func _check_aim_every_machine() -> void:
	Game.new_game(FREE)
	await _frames(3)
	var sim: Sim = Game.sim
	var ids: Array = Game.data.machines.keys()
	ids.sort()
	var bad: Array[String] = []
	var col_bad: Array[String] = []
	var open_middles: Array[String] = []
	var skipped: Array[String] = []
	var tried: int = 0
	for key: Variant in ids:
		var def_id: StringName = StringName(str(key))
		var def: GameData.MachineDef = sim.data.machine(def_id)
		var id: int = sim.lander_id() if def.fixed else 0
		if def.fixed and def.kind != &"lander":
			continue
		if def.kind != &"belt" and def.kind != &"pipe" and Placement.scene(def_id) == null:
			skipped.append("%s (no scene)" % def_id)
			continue
		if id == 0:
			for at: Vector2i in [AIM_FIELD, _iron_cells()[0] + Vector2i(3, 5)]:
				if sim.check_place(def_id, at, 0) == Cmd.NO_ERROR:
					id = _place(def_id, at, 0)
					break
		if id == 0:
			skipped.append("%s (%s)" % [def_id, str(sim.check_place(def_id, AIM_FIELD, 0))])
			continue
		await _frames(2)
		var v: EntityView = _views.view(id)
		var rect: Rect2 = Rect2(Vector2(sim.origin_of(id)), Vector2(Grid.rotated_size(def.size, sim.rotation_of(id))))
		var bodies: Array[Node] = v.model.find_children("*", "CollisionObject3D", true, false)
		var stray: int = 0
		for b: Node in bodies:
			if (b as CollisionObject3D).collision_layer != 4 or int(b.get_meta(&"entity_id", 0)) != id:
				stray += 1
		var crect: Rect2 = _collider_rect(v)
		if bodies.is_empty() or stray > 0 or not rect.grow(0.01).encloses(crect):
			col_bad.append("%s: %d bodies, %d off the layer or id, colliders over %s, cells %s" % [def_id, bodies.size(), stray, str(crect), str(rect)])
		var tris: PackedVector3Array = _tris_of(v.model, ["Fx"])
		var box: AABB = _box_of(tris)
		var middle: Vector3 = Vector3(rect.get_center().x, box.get_center().y, rect.get_center().y)
		# Air is not the machine: the aim goes to the model's vertex nearest the middle of its box.
		var aim_at: Vector3 = middle
		var nearest: float = INF
		for p: Vector3 in tris:
			if p.distance_squared_to(middle) < nearest:
				nearest = p.distance_squared_to(middle)
				aim_at = p
		if not _in_collider(v, middle):
			open_middles.append("%s (nearest vertex %.2f m off)" % [def_id, sqrt(nearest)])
		for side: int in range(4):
			var d: Vector2i = Grid.dir_vec(side)
			var half: float = rect.size.x * 0.5 if d.x != 0 else rect.size.y * 0.5
			for dist: float in [2.0, 8.0]:
				var stand: Vector2 = rect.get_center() + Vector2(d) * (half + dist)
				await _stand(stand.x, stand.y)
				await _aim(aim_at)
				tried += 1
				if int(_build.look_info.get("id", 0)) != id:
					bad.append("%s from %s at %.0f m: %s" % [def_id, "NESW"[side], dist, str(_build.look_info)])
		if not def.fixed:
			_send(Cmd.remove(id))
			await _frames(1)
	_check("every machine is the look target from all four sides at 2 m and 8 m", bad.is_empty() and tried > 100,
		"%d aims; %s; not placed: %s" % [tried, "; ".join(bad.slice(0, 8)) if not bad.is_empty() else "all on target", ", ".join(skipped) if not skipped.is_empty() else "none"])
	_check("every machine's colliders sit on the machines layer with its id, inside its cells", col_bad.is_empty() and tried > 100,
		"; ".join(col_bad) if not col_bad.is_empty() else "%d machines" % (tried / 8))
	print("  note: the middle of the model's box is open air for %s" % (", ".join(open_middles) if not open_middles.is_empty() else "none"))


## True when world point `p` lies inside one of view `v`'s collider boxes.
func _in_collider(v: EntityView, p: Vector3) -> bool:
	for n: Node in v.find_children("*", "CollisionShape3D", true, false):
		var cs: CollisionShape3D = n as CollisionShape3D
		var shape: BoxShape3D = cs.shape as BoxShape3D
		if shape != null and AABB(-shape.size * 0.5, shape.size).has_point(cs.global_transform.affine_inverse() * p):
			return true
	return false


## Views through the open air in a machine's cells at what lies behind it, on the iron field whose
## deposit volume the view enters first: under a wind turbine's rotor at a belt and at the iron
## ground, and between a drill's legs at a belt. A rule that takes every machine whose cells the
## view crosses below its top gives the turbine or the drill each time.
func _check_aim_through() -> void:
	Game.new_game(FREE)
	await _frames(3)
	var sim: Sim = Game.sim
	var turbine: int = _place(&"wind_turbine", AIM_TURBINE, 0)
	var drill: int = _place(&"drill", DRILL_ORIGIN, 0)
	var t_belt: int = _place(&"belt", AIM_TURBINE + Vector2i(-2, 0), Grid.W)
	var d_belt: int = _place(&"belt", DRILL_ORIGIN + Vector2i(-1, 1), Grid.W)
	await _frames(2)
	var behind: Vector2i = AIM_TURBINE + Vector2i(-1, 0)
	var got: Array[String] = []
	# From 8 m east of the turbine; the belt's top is 0.3 m up.
	await _stand(-32.0, TURBINE_GAP_Z)
	await _aim(Vector3(-43.5, 0.29, TURBINE_GAP_Z))
	var t_info: Dictionary = _build.look_info.duplicate()
	got.append("turbine to belt: %s" % str(t_info))
	# From 1 m east of it, steeply enough that the view enters the deposit volume inside its cells.
	await _stand(-39.0, TURBINE_GAP_Z)
	await _aim(Vector3(-42.6, _ground(-42.6, TURBINE_GAP_Z), TURBINE_GAP_Z))
	var g_info: Dictionary = _build.look_info.duplicate()
	got.append("turbine to iron: %s" % str(g_info))
	await _stand(-32.0, DRILL_GAP_Z)
	await _aim(Vector3(-42.5, 0.29, DRILL_GAP_Z))
	var d_info: Dictionary = _build.look_info.duplicate()
	got.append("drill to belt: %s" % str(d_info))
	var ok: bool = turbine != 0 and drill != 0 and t_belt != 0 and d_belt != 0 and sim.entity_at(behind) == 0 and sim.deposit_at(behind) == &"iron_ore"
	_check("a view through the air under a turbine's rotor gives the belt behind it", ok and int(t_info.get("id", 0)) == t_belt, got[0])
	_check("a view under the rotor at the iron behind the turbine gives the deposit", ok and g_info.get("kind", "") == "deposit", got[1])
	_check("a view between a drill's legs gives the belt behind it", ok and int(d_info.get("id", 0)) == d_belt, got[2])


# --- 22b. life support -------------------------------------------------------------------------

## The life support set built by the lander with free power and run for LIFE_SECONDS: every pipe
## piece against its links, each port pipe's end on its fitting, two pipe networks, the lander's
## oxygen and water rising, a pipe that would join the networks refused with fluid_mix under a red
## ghost, and every model clear of the others and of rocks, standing on the ground. Saves
## shots/life_support_sheet.png from eye height and from above.
func _check_life_support() -> void:
	Game.new_game(FREE)
	await _frames(3)
	var sim: Sim = Game.sim
	_step_to(_noon())
	var lander: int = sim.lander_id()
	var set_ids: Array[int] = [lander]
	for row: Array in [[&"electrolyser", LIFE_ELECTROLYSER, 2], [&"grow_box", LIFE_GROW_BOX, 0], [&"water_extractor", LIFE_EXTRACTOR, 0]]:
		set_ids.append(_place(row[0], row[1], row[2]))
	var cells: Array[Vector2i] = []
	for cell: Vector2i in LIFE_WATER:
		cells.append(cell)
	for cell: Vector2i in LIFE_OXYGEN:
		cells.append(cell)
	for cell: Vector2i in cells:
		set_ids.append(_place(&"pipe", cell, 0))
	await _frames(3)
	var placed: bool = not set_ids.has(0)

	var before: Dictionary = (sim.machine_view(lander).get("fluids", {}) as Dictionary).duplicate()
	var tick0: int = sim.tick
	Game.paused = true
	for i: int in range(LIFE_SECONDS):
		Game.step(GameData.TICKS_PER_SECOND)
		await _frames(1)
	Game.paused = false
	var after: Dictionary = sim.machine_view(lander).get("fluids", {})
	var ran: int = sim.tick - tick0

	var pipe_bad: Array[String] = []
	for group: Dictionary in [LIFE_WATER, LIFE_OXYGEN]:
		for cell: Vector2i in group:
			var mask: int = group[cell]
			var v: EntityView = _views.view(sim.entity_at(cell))
			var want: Array = PIPE_WANT[mask]
			var piece: StringName = v.piece if v != null else &""
			var turns: int = _turns_of(v) if v != null else -1
			var ends: int = _pipe_ends(v, cell)
			var caps: int = _cap_sides(v, v.model if v != null else null, cell)
			if piece != StringName(want[0]) or turns != int(want[1]) or ends != mask or caps != 0:
				pipe_bad.append("%s: %s turned %d, ends %d, caps %d; want %s turned %d, ends %d" % [str(cell), piece, turns, ends, caps, str(want[0]), int(want[1]), mask])
	_check("every life support pipe shows the piece its links make, with no caps", placed and pipe_bad.is_empty(),
		"; ".join(pipe_bad) if not pipe_bad.is_empty() else "%d pipes" % cells.size())

	var port_bad: Array[String] = []
	for row: Array in LIFE_PORTS:
		var cell: Vector2i = row[1]
		var side: int = row[2]
		var meet: Vector2 = row[3]
		var pv: EntityView = _views.view(sim.entity_at(cell))
		var mv: EntityView = _views.view(sim.entity_at(cell + Grid.dir_vec(side)))
		var end: Vector3 = Vector3.INF
		for m: Vector3 in _pipe_marks(pv):
			if Vector2(m.x, m.z).distance_to(meet) < 0.02:
				end = m
		var fitting: Vector3 = Vector3.INF
		for m: Vector3 in _pipe_marks(mv):
			if Vector2(m.x, m.z).distance_to(meet) < 0.02:
				fitting = m
		if not end.is_finite() or not fitting.is_finite() or end.distance_to(fitting) > 0.02:
			port_bad.append("%s: pipe end %s, fitting %s" % [str(row[0]), str(end), str(fitting)])
	_check("each port pipe's end meets its fitting on the lander and the three machines", placed and port_bad.is_empty(),
		"; ".join(port_bad) if not port_bad.is_empty() else "%d ports" % LIFE_PORTS.size())

	var nets: Array[Dictionary] = []
	for group: Dictionary in [LIFE_WATER, LIFE_OXYGEN]:
		var seen: Dictionary = {}
		for cell: Vector2i in group:
			seen[int(sim.fluid_view(sim.entity_at(cell)).get("network", -1))] = true
		nets.append(seen)
	var water_net: int = int(nets[0].keys()[0]) if nets[0].size() == 1 else -1
	var oxygen_net: int = int(nets[1].keys()[0]) if nets[1].size() == 1 else -1
	_check("the water pipes form one network and the oxygen pipes another", water_net >= 0 and oxygen_net >= 0 and water_net != oxygen_net,
		"water pipes on networks %s, oxygen pipes on %s" % [str(nets[0].keys()), str(nets[1].keys())])

	var o0: float = float(before.get(&"oxygen", 0.0))
	var w0: float = float(before.get(&"water", 0.0))
	var o1: float = float(after.get(&"oxygen", 0.0))
	var w1: float = float(after.get(&"water", 0.0))
	_check("the lander's oxygen and water both rise over %d seconds" % LIFE_SECONDS, placed and o1 > o0 and w1 > w0,
		"%d ticks; oxygen %.2f -> %.2f (+%.2f), water %.2f -> %.2f (+%.2f)" % [ran, o0, o1, o1 - o0, w0, w1, w1 - w0])

	EventBus.build_select_requested.emit(&"pipe")
	await _stand(float(LIFE_BRIDGE.x) + 0.5, float(LIFE_BRIDGE.y) + 1.5)
	await _aim_ground(float(LIFE_BRIDGE.x) + 0.5, float(LIFE_BRIDGE.y) + 0.5)
	await _frames(2)
	var ghost_ok: bool = _build.ghost != null and _build.ghost.visible and _build.ghost_origin == LIFE_BRIDGE and not _build.ghost_ok and _build.ghost_error == Cmd.FLUID_MIX and _paint(_build.ghost) == Looks.ghost(Looks.GHOST_BAD)
	var ghost_note: String = "ghost at %s, ok %s, error '%s'" % [str(_build.ghost_origin), str(_build.ghost_ok), _build.ghost_error]
	EventBus.build_select_requested.emit(&"")
	var r: Dictionary = Game.send(Cmd.place(&"pipe", LIFE_BRIDGE, 0))
	_check("a pipe joining the water and oxygen networks is refused with fluid_mix and its ghost is red", ghost_ok and not bool(r.get("ok", true)) and r.get("error", &"") == Cmd.FLUID_MIX and sim.entity_at(LIFE_BRIDGE) == 0,
		"%s; place gave %s" % [ghost_note, str(r)])

	var boxes: Dictionary = {}
	for id: int in set_ids:
		var v: EntityView = _views.view(id)
		if v != null:
			boxes[id] = _box_of(_tris_of(v.model, ["Fx"]))
	var clash: Array[String] = []
	var keys: Array = boxes.keys()
	for i: int in range(keys.size()):
		for j: int in range(i + 1, keys.size()):
			var a: AABB = boxes[keys[i]]
			var b: AABB = boxes[keys[j]]
			var o: Vector3 = a.end.min(b.end) - a.position.max(b.position)
			if o.x > 0.01 and o.y > 0.01 and o.z > 0.01:
				clash.append("%s and %s by %s" % [_label_of(sim, keys[i]), _label_of(sim, keys[j]), str(o)])
	var terrain: CollisionObject3D = _world.get_node(^"Basin/Terrain") as CollisionObject3D
	var space: PhysicsDirectSpaceState3D = _world.get_world_3d().direct_space_state
	for id: int in boxes:
		var box: AABB = (boxes[id] as AABB).grow(-0.02)
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = box.size.max(Vector3.ONE * 0.01)
		var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		q.shape = shape
		q.transform = Transform3D(Basis.IDENTITY, box.get_center())
		q.collision_mask = terrain.collision_layer
		var skip: Array[RID] = [terrain.get_rid()]
		q.exclude = skip
		for hit: Dictionary in space.intersect_shape(q, 8):
			clash.append("%s and %s" % [_label_of(sim, id), str((hit["collider"] as Node).name)])
	_check("nothing in the life support set overlaps another piece or a rock", placed and clash.is_empty(), "; ".join(clash) if not clash.is_empty() else "%d models" % boxes.size())

	var floating: Array[String] = []
	for id: int in boxes:
		if id == lander:
			continue
		var v: EntityView = _views.view(id)
		var base: float = v.global_position.y
		var low: float = (boxes[id] as AABB).position.y
		var rect: Rect2 = Rect2(Vector2(sim.origin_of(id)), Vector2(Grid.rotated_size(sim.def_of(id).size, sim.rotation_of(id))))
		var worst: float = 0.0
		for u: float in [0.1, 0.5, 0.9]:
			for w: float in [0.1, 0.5, 0.9]:
				var t: float = _terrain_y(rect.position.x + rect.size.x * u, rect.position.y + rect.size.y * w)
				if absf(t - base) > absf(worst):
					worst = t - base
		if absf(low - base) > 0.03 or absf(worst) > 0.03:
			floating.append("%s: lowest point %+.3f from its base, ground %+.3f" % [_label_of(sim, id), low - base, worst])
	_check("every piece of the set stands on the ground, neither floating nor sunk", placed and floating.is_empty(), "; ".join(floating) if not floating.is_empty() else "%d models within 3 cm" % (boxes.size() - 1))

	await _life_shots()


# --- 22c. the pump on the pan -----------------------------------------------------------------

## After the dev key's stage function has met every stage up to First rain, a water pump on the
## pond's north rim with its port facing the shore. The pipe on the shore cell joins the pump's
## fitting and is capped on its open end. The pond's water is painted on its bed, so the bed under
## each float must lie between the float's bottom and top.
func _check_pump_on_pan() -> void:
	Game.new_game(FREE)
	await _frames(3)
	var sim: Sim = Game.sim
	var gated: StringName = sim.check_place(&"water_pump", PUMP_ORIGIN, 0)
	var keys: DevKeys = DevKeys.new()
	var tries: int = 0
	while not sim.planet.has_stage(&"first_rain") and tries < sim.data.planet.stages.size():
		keys.meet_next_stage()
		Game.step(1)
		tries += 1
	keys.free()
	var pump: int = _place(&"water_pump", PUMP_ORIGIN, 0)
	var pipe: int = _place(&"pipe", PUMP_SHORE, 0)
	await _frames(3)
	var pv: EntityView = _views.view(pump)
	var sv: EntityView = _views.view(pipe)
	var pond_cells: int = 0
	for cell: Vector2i in Grid.footprint(Vector2i(2, 2), PUMP_ORIGIN, 0):
		if sim.world.area_at(cell) == &"pond":
			pond_cells += 1
	var where: String = "before First rain the pump was refused with '%s'; %d of 4 pump cells pond, shore cell %s" % [gated, pond_cells, sim.world.area_at(PUMP_SHORE)]
	var placed: bool = gated == Cmd.NEEDS_STAGE and pump != 0 and pipe != 0 and pv != null and sv != null and pond_cells == 4 and sim.world.area_at(PUMP_SHORE) == &"build"

	# The pipe joins only the pump, to its south: straight, turned 0, capped on the north (1).
	var meet: Vector2 = Vector2(float(PUMP_SHORE.x) + 0.5, float(PUMP_SHORE.y) + 1.0)
	var end: Vector3 = Vector3.INF
	for m: Vector3 in _pipe_marks(sv):
		if Vector2(m.x, m.z).distance_to(meet) < 0.02:
			end = m
	var fitting: Vector3 = Vector3.INF
	for m: Vector3 in _pipe_marks(pv):
		if Vector2(m.x, m.z).distance_to(meet) < 0.02:
			fitting = m
	var ground: float = _terrain_y(meet.x, float(PUMP_SHORE.y) + 0.5) - (sv.global_position.y if sv != null else 0.0)
	var join: String = "pipe %s turned %d, caps %d, end %s, fitting %s, ground under the pipe %+.3f" % [sv.piece if sv != null else &"none", _turns_of(sv) if sv != null else -1,
		_cap_sides(sv, sv.model if sv != null else null, PUMP_SHORE), str(end), str(fitting), ground]
	_check("the pipe on the shore joins the pump's fitting on the pond's rim", placed and sv.piece == &"pipe_straight" and _turns_of(sv) == 0 and _cap_sides(sv, sv.model, PUMP_SHORE) == 1
		and end.is_finite() and fitting.is_finite() and end.distance_to(fitting) <= 0.02 and absf(ground) <= 0.03, "%s; %s" % [where, join])

	# The floats are the Body's parts more than 0.56 m out from the middle and no higher than 0.12 m:
	# that takes in the floats and the deck's underside resting on them, and leaves out the intake,
	# 0.55 m out at most.
	var floats: Array[String] = []
	var dry: Array[String] = []
	if placed:
		var body: MeshInstance3D = pv.model.get_node_or_null(^"Body") as MeshInstance3D
		var to_rest: Transform3D = pv.global_transform.affine_inverse()
		var rest_faces: PackedVector3Array = PackedVector3Array()
		if body != null and body.mesh != null:
			var xf: Transform3D = to_rest * body.global_transform
			for p: Vector3 in body.mesh.get_faces():
				rest_faces.append(xf * p)
		for sx: float in [-1.0, 1.0]:
			var lo: Vector3 = Vector3.INF
			var hi: Vector3 = -Vector3.INF
			for p: Vector3 in rest_faces:
				if p.x * sx >= 0.56 and p.y <= 0.12:
					lo = lo.min(p)
					hi = hi.max(p)
			if not lo.is_finite():
				dry.append("no float found")
				continue
			var beds: Vector2 = Vector2(INF, -INF)
			for k: int in range(5):
				var rest: Vector3 = Vector3((lo.x + hi.x) * 0.5, 0.0, lerpf(lo.z + 0.2, hi.z - 0.2, float(k) / 4.0))
				var w: Vector3 = pv.global_transform * rest
				var bed: float = (to_rest * Vector3(w.x, _terrain_y(w.x, w.z), w.z)).y
				beds = Vector2(minf(beds.x, bed), maxf(beds.y, bed))
				if bed < lo.y or bed > hi.y:
					dry.append("bed %+.3f at (%.2f, %.2f)" % [bed, w.x, w.z])
			floats.append("%s float %.3f..%.3f over a bed at %.3f..%.3f" % ["west" if sx < 0.0 else "east", lo.y, hi.y, beds.x, beds.y])
	_check("the painted water on the pond's bed meets both of the pump's floats", placed and floats.size() == 2 and dry.is_empty(),
		"%s; %s" % [", ".join(floats), "; ".join(dry) if not dry.is_empty() else "the bed lies between each float's bottom and top at 5 points along it"])


func _label_of(sim: Sim, id: int) -> String:
	var def: GameData.MachineDef = sim.def_of(id)
	return "%s at %s" % [def.id if def != null else &"?", str(sim.origin_of(id))]


func _life_shots() -> void:
	var ui: Node = _world.get_node(^"UI")
	ui.set(&"visible", false)
	var tiles: Array[Image] = []
	for pair: Array in [[Vector3(7.5, 1.65, 11.0), Vector3(1.5, 0.4, 3.5)], [Vector3(-5.5, 1.65, 10.5), Vector3(1.5, 0.4, 3.5)], [Vector3(-3.0, 1.65, 7.5), Vector3(1.0, 0.3, 4.5)]]:
		_look_from(pair[0], pair[1])
		await _frames(20)
		tiles.append(await _grab())
	_top.projection = Camera3D.PROJECTION_ORTHOGONAL
	_top.size = 13.0
	_top.global_transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(1.5, 30.0, 3.5))
	_top.make_current()
	await _frames(20)
	tiles.append(await _grab())
	_save_sheet(tiles, "life_support_sheet.png")
	(_player.get_camera() as Camera3D).make_current()
	ui.set(&"visible", true)


# --- 23. handing items over -------------------------------------------------------------------

## A drill fills a belt; an inserter takes from that belt into a crate (belt to machine), a second
## takes from the crate onto a belt (machine to belt), and a third from that belt onto another
## (belt to belt). The item in hand is where the inserter view draws it and an item on a belt is
## where BeltItems draws it: at a pick-up or a drop the item moves no more than 6 cm in a frame,
## the arm tip is within 5 cm of the belt item, and by a crate the hand stops 0 to 10 cm outside
## its mesh.
func _check_hand_over() -> void:
	Game.new_game(FREE)
	await _frames(3)
	var sim: Sim = Game.sim
	var o: Vector2i = _iron_cells()[0] + Vector2i(3, 5)
	_place(&"drill", o, Grid.N)
	for z: int in [o.y - 1, o.y - 2, o.y - 3]:
		_place(&"belt", Vector2i(o.x, z), Grid.N)
	var row: int = o.y - 2
	var i1: int = _place(&"inserter", Vector2i(o.x + 1, row), Grid.E)
	var crate: int = _place(&"crate", Vector2i(o.x + 2, row), 0)
	var i2: int = _place(&"inserter", Vector2i(o.x + 3, row), Grid.E)
	_place(&"belt", Vector2i(o.x + 4, row), Grid.N)
	_place(&"belt", Vector2i(o.x + 4, row - 1), Grid.N)
	var i3: int = _place(&"inserter", Vector2i(o.x + 5, row - 1), Grid.E)
	_place(&"belt", Vector2i(o.x + 6, row - 1), Grid.N)
	_place(&"belt", Vector2i(o.x + 6, row - 2), Grid.N)
	_place(&"crate", Vector2i(o.x + 6, row - 3), 0)
	await _frames(3)
	var crate_tris: PackedVector3Array = _tris_of(_views.view(crate).model, ["Fx"])
	var ins: Array[int] = [i1, i2, i3]
	var names: Array[String] = ["belt to crate", "crate to belt", "belt to belt"]
	var backs: Array[Vector2i] = [Vector2i(o.x, row), Vector2i(o.x + 2, row), Vector2i(o.x + 4, row - 1)]
	var fronts: Array[Vector2i] = [Vector2i(o.x + 2, row), Vector2i(o.x + 4, row), Vector2i(o.x + 6, row - 1)]
	var was_held: Array[StringName] = [&"", &"", &""]
	var held_at: Array[Vector3] = [Vector3.INF, Vector3.INF, Vector3.INF]
	var tip_at: Array[Vector3] = [Vector3.INF, Vector3.INF, Vector3.INF]
	var belt_before: Dictionary = {}
	var worst: Array[float] = [0.0, 0.0, 0.0]
	var notes: Array[String] = ["", "", ""]
	var tip_worst: float = 0.0
	var tip_note: String = ""
	var tip_count: int = 0
	var stops: Array[String] = []
	var hand_overs: int = 0
	var bi: BeltItems = _views.belt_items
	for f: int in range(900):
		await _frames(1)
		# This frame's belt items on each back and front cell, front-most first.
		var on_cell: Dictionary = {}
		for i: int in range(bi.item_count()):
			var cell: Vector2i = bi.item_cell(i)
			var list: Array = on_cell.get(cell, [])
			list.append([bi.item_slot(i), bi.item_position(i)])
			on_cell[cell] = list
		for k: int in range(3):
			var v: EntityView = _views.view(ins[k])
			var held: StringName = sim.inserter_view(ins[k]).get("held", &"")
			var node: MeshInstance3D = v.held_node()
			var now: Vector3 = node.global_position if node != null and node.visible else Vector3.INF
			var tip: Vector3 = v.arm_tip()
			if held != &"" and was_held[k] == &"":
				hand_overs += 1
				var back_v: EntityView = _views.view(sim.entity_at(backs[k]))
				if back_v != null and back_v.kind == &"belt":
					var from: Vector3 = _front_most(belt_before.get(backs[k], []))
					var jump: float = from.distance_to(now)
					if jump > worst[k]:
						worst[k] = jump
						notes[k] = "pick at frame %d: last on the belt %s, in hand %s" % [f, str(from), str(now)]
					tip_count += 1
					if from.distance_to(tip) > tip_worst:
						tip_worst = from.distance_to(tip)
						tip_note = "%s pick at frame %d: belt item %s, tip %s" % [names[k], f, str(from), str(tip)]
				else:
					stops.append(_hand_stop(tip, crate_tris, Grid.W, "%s pick at frame %d" % [names[k], f]))
			if held == &"" and was_held[k] != &"":
				hand_overs += 1
				var front_v: EntityView = _views.view(sim.entity_at(fronts[k]))
				if front_v != null and front_v.kind == &"belt":
					var to: Vector3 = _back_most(on_cell.get(fronts[k], []))
					var jump: float = held_at[k].distance_to(to)
					if jump > worst[k]:
						worst[k] = jump
						notes[k] = "drop at frame %d: last in hand %s, on the belt %s" % [f, str(held_at[k]), str(to)]
					tip_count += 1
					if to.distance_to(tip_at[k]) > tip_worst:
						tip_worst = to.distance_to(tip_at[k])
						tip_note = "%s drop at frame %d: tip %s, belt item %s" % [names[k], f, str(tip_at[k]), str(to)]
				else:
					stops.append(_hand_stop(tip_at[k], crate_tris, Grid.E, "%s drop at frame %d" % [names[k], f]))
			was_held[k] = held
			held_at[k] = now
			tip_at[k] = tip
		belt_before = on_cell
	_check("beside a belt the arm tip is within 5 cm of the belt item at a pick-up and a drop", tip_count > 4 and tip_worst <= 0.05,
		"%d pick-ups and drops at a belt, worst %.3f m%s" % [tip_count, tip_worst, (" (" + tip_note + ")") if tip_note != "" else ""])
	var lines: Array[String] = []
	var ok: bool = hand_overs > 6
	for k: int in range(3):
		lines.append("%s %.3f m%s" % [names[k], worst[k], (" (" + notes[k] + ")") if notes[k] != "" else ""])
		if worst[k] > 0.06:
			ok = false
	_check("an item moves no more than 6 cm at a pick-up or a drop, belt to crate, crate to belt and belt to belt", ok, "%d hand-overs; worst %s" % [hand_overs, "; ".join(lines)])
	var stop_bad: Array[String] = []
	for s: String in stops:
		if not s.begins_with("ok "):
			stop_bad.append(s)
	_check("by a crate the hand stops 0 to 10 cm outside its mesh", not stops.is_empty() and stop_bad.is_empty(),
		"%d stops; %s" % [stops.size(), "; ".join(_thin(stop_bad)) if not stop_bad.is_empty() else "; ".join(_thin(stops))])


## "ok ..." when `tip` stands 0 to 10 cm short of the mesh `tris` looking toward side `toward`, and
## no part of that mesh is behind it (as there would be with the tip inside a wall); otherwise
## what is off.
func _hand_stop(tip: Vector3, tris: PackedVector3Array, toward: int, what: String) -> String:
	var ahead: float = INF
	var behind: int = 0
	var dir: Vector3 = _vec(toward)
	for t: int in range(0, tris.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(tip, dir, tris[t], tris[t + 1], tris[t + 2])
		if hit != null:
			ahead = minf(ahead, tip.distance_to(hit as Vector3))
		if Geometry3D.ray_intersects_triangle(tip, -dir, tris[t], tris[t + 1], tris[t + 2]) != null:
			behind += 1
	var text: String = "%s: tip %s, %.3f m short of the mesh, %d faces behind it" % [what, str(tip), ahead, behind]
	return ("ok " + text) if ahead <= 0.10 and behind == 0 else text


static func _front_most(list: Array) -> Vector3:
	var best: int = -1
	var at: Vector3 = Vector3.INF
	for e: Variant in list:
		var pair: Array = e
		if int(pair[0]) > best:
			best = int(pair[0])
			at = pair[1]
	return at


static func _back_most(list: Array) -> Vector3:
	var best: int = 1 << 20
	var at: Vector3 = Vector3.INF
	for e: Variant in list:
		var pair: Array = e
		if int(pair[0]) < best:
			best = int(pair[0])
			at = pair[1]
	return at


static func _thin(list: Array[String]) -> Array[String]:
	return list.slice(0, 4)


# --- 17. continue on start and autosave -------------------------------------------------------

func _physics_frames(count: int) -> void:
	for i: int in range(count):
		await get_tree().physics_frame


## Runs east from BODY_START for a 0.5 s run-up and then 2 s, walking or sprinting, and returns the
## ground covered in the 2 s.
func _run_east(sprint: bool) -> float:
	await _stand(BODY_START.x, BODY_START.y)
	_player.set_look(-PI / 2.0, 0.0)
	await _physics_frames(5)
	if sprint:
		Input.action_press("sprint")
	Input.action_press("move_forward")
	await _physics_frames(30)
	var from: Vector3 = _player.global_position
	await _physics_frames(2 * Engine.physics_ticks_per_second)
	var to: Vector3 = _player.global_position
	Input.action_release("move_forward")
	Input.action_release("sprint")
	await _physics_frames(20)
	return Vector2(to.x - from.x, to.z - from.z).length()


## A game whose data has other rules.player numbers moves the player at them, and the next game on
## the loaded data puts the loaded numbers back.
func _check_body_rules() -> void:
	var files: Dictionary = GameData.read_dir(GameData.DEFAULT_DIR)
	var rules: Dictionary = files["rules"]
	rules["player"] = BODY_RULES.duplicate()
	var data: GameData = GameData.from_dicts(files)
	if not data.is_valid():
		_check("data with other player rules loads", false, "; ".join(data.errors))
		return
	Game.replace_sim(Sim.new_game(data, FREE))
	await _frames(3)
	var controls: bool = _player.controls_enabled
	# Hand-worked: 2 s at full speed cover 2 x 3 = 6 m walking and 2 x 7 = 14 m sprinting; the run-up
	# is past the 0.14 s that ground_accel 50 m/s² takes to reach 7 m/s.
	var walked: float = await _run_east(false)
	var sprinted: float = await _run_east(true)
	_check("a game whose rules.player says walk 3 and sprint 7 m/s moves the player that fast", controls and absf(walked - 6.0) <= 0.15 and absf(sprinted - 14.0) <= 0.3,
		"2 s walking %.3f m (want 6), sprinting %.3f m (want 14), controls %s" % [walked, sprinted, str(controls)])

	# Hand-worked at 60 physics frames a second: the jump leaves at sqrt(2 x 12 x 1.2) = 5.367 m/s and
	# loses 12/60 = 0.2 m/s a frame after the first, so it rises for 27 frames (0.45 s; sqrt(2 x 1.2
	# / 12) = 0.447 s) to 1.245 m, jump_height plus half a frame's rise. At the project's gravity of 6
	# it would rise for 38 frames.
	await _stand(BODY_START.x, BODY_START.y)
	await _physics_frames(20)
	var floor_y: float = _player.global_position.y
	var ys: PackedFloat32Array = PackedFloat32Array()
	Input.action_press("jump")
	for i: int in range(90):
		await _physics_frames(1)
		if i == 2:
			Input.action_release("jump")
		ys.append(_player.global_position.y)
	Input.action_release("jump")
	var takeoff: int = -1
	var top: int = 0
	for i: int in range(ys.size()):
		if takeoff < 0 and ys[i] > floor_y + 0.001:
			takeoff = i
		if ys[i] > ys[top]:
			top = i
	var rise_frames: int = top - takeoff + 1 if takeoff >= 0 else 0
	var peak: float = ys[top] - floor_y
	_check("with gravity 12 m/s² a jump rises for 27 frames to jump_height", absi(rise_frames - 27) <= 1 and peak >= 1.2 and peak <= 1.3,
		"rose %d frames (want 27) to %.3f m (want 1.245)" % [rise_frames, peak])

	Game.new_game(FREE)
	await _frames(3)
	var back: Array[float] = [_player.walk_speed, _player.sprint_speed, _player.gravity]
	var want: Array[float] = [Game.data.rules.walk_speed, Game.data.rules.sprint_speed, Game.data.rules.gravity]
	_check("the next game on the loaded data gives the player its numbers back", back == want, "walk, sprint, gravity %s (want %s)" % [str(back), str(want)])


func _check_dev_scene_never_autosaves() -> void:
	_remove_check_save()
	Game.new_game()
	await _frames(3)
	Game.paused = false
	Game.autosave_seconds = 0.1
	await _frames(30)
	var wrote: bool = Game.has_save()
	Game.autosave_seconds = 0.0
	_remove_check_save()
	_check("a dev scene with world.tscn in it never autosaves", not wrote and not Game.autosave_enabled and not _ws.autosave and not _ws.continue_from_save,
		"wrote %s with a 0.1 s autosave, autosave enabled %s, world autosave %s, continue %s" % [str(wrote), str(Game.autosave_enabled), str(_ws.autosave), str(_ws.continue_from_save)])


## Last section: frees this scene's world and starts main.tscn's in its place.
func _check_continue_on_start() -> void:
	var state: SceneState = (load("res://scenes/main.tscn") as PackedScene).get_state()
	var flags: Dictionary = {}
	for i: int in range(state.get_node_count()):
		if state.get_node_name(i) != &"World":
			continue
		for p: int in range(state.get_node_property_count(i)):
			flags[String(state.get_node_property_name(i, p))] = state.get_node_property_value(i, p)
	_remove_check_save()
	Game.new_game(FREE)
	await _frames(3)
	var crate: int = _place(&"crate", START_CRATE, 0)
	Game.step(40)
	await _stand(-27.5, -12.5)
	var saved: bool = Game.save_game()
	var saved_bytes: PackedByteArray = Game.sim.to_bytes()
	var stood: Vector3 = _player.global_position
	Game.new_game()
	await _frames(3)

	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.get_node(^"World").set(&"manage_mouse", false)
	main.get_node(^"World/Player").set(&"capture_mouse_when_enabled", false)
	main.get_node(^"World/UI/Hud").set(&"manage_mouse", false)
	remove_child(_world)
	_world.queue_free()
	await _frames(2)
	Game.paused = true
	add_child(main)
	var same: bool = Game.sim.to_bytes() == saved_bytes
	var world: WorldScript = main.get_node(^"World") as WorldScript
	var player: Node3D = main.get_node(^"World/Player") as Node3D
	var at: Vector3 = player.global_position
	Game.paused = false
	_check("main.tscn starts by continuing the save, with the player where they stood",
		flags.get("continue_from_save", false) == true and flags.get("autosave", false) == true and saved and crate != 0 and same and at.distance_to(stood) < 0.01,
		"main.tscn World sets %s, saved %s, same sim %s, player %s, stood %s" % [str(flags), str(saved), str(same), str(at), str(stood)])

	_remove_check_save()
	Game.autosave_seconds = 0.2
	await _frames(30)
	var wrote: bool = Game.has_save()
	Game.autosave_seconds = 0.0
	_check("the real game autosaves", Game.autosave_enabled and wrote, "autosave enabled %s, wrote %s after 0.5 s with a 0.2 s autosave" % [str(Game.autosave_enabled), str(wrote)])

	var pause: Control = main.get_node(^"World/UI/Hud/PauseMenu") as Control
	await _tap(KEY_ESCAPE)
	await _frames(2)
	var opened: bool = pause.visible and Game.paused
	var new_button: Button = pause.call(&"button", "NewGame") as Button
	if new_button != null:
		await _real_click(MOUSE_BUTTON_LEFT, new_button.get_global_rect().get_center())
	var yes: Button = pause.call(&"button", "Confirm/Row/Yes") as Button
	if yes != null and yes.is_visible_in_tree():
		await _real_click(MOUSE_BUTTON_LEFT, yes.get_global_rect().get_center())
	await _frames(4)
	var sim: Sim = Game.sim
	var spawn: Vector3 = world.spawn.global_position
	var off: float = Vector2(player.global_position.x - spawn.x, player.global_position.z - spawn.z).length()
	_check("New game on the pause menu starts fresh though a save is on disk",
		opened and Game.has_save() and sim.entity_at(START_CRATE) == 0 and sim.tick < 10 and not Game.paused and not pause.visible and off < 0.05,
		"menu opened %s, save on disk %s, crate cell %d, tick %d, paused %s, menu shown %s, %.3f m from the spawn" % [str(opened), str(Game.has_save()), sim.entity_at(START_CRATE), sim.tick, str(Game.paused), str(pause.visible), off])
	_remove_check_save()

	# The editor build is a debug build, so main.tscn's dev keys answer: F9 unlocks everything, and
	# from then on the game writes no autosave (0.2 s apart, watched for 0.5 s).
	await _tap(KEY_F9)
	var unlocked: bool = bool(Game.sim.options.get("all_unlocked", false)) and Game.sim == sim
	Game.autosave_seconds = 0.2
	await _frames(30)
	var dev_wrote: bool = Game.has_save()
	Game.autosave_seconds = 0.0
	_remove_check_save()
	_check("in main.tscn F9 works in a debug build, and that game no longer autosaves", unlocked and not dev_wrote,
		"unlocked %s, wrote %s" % [str(unlocked), str(dev_wrote)])


# --- 24. the ghost's outline and footprint ----------------------------------------------------

## Hand-worked from data/map.json and data/machines.json. A 3 x 3 regolith oven turned once at
## (4, 6) on the crater floor (height 0) covers cells x 4..6 and z 6..8, so ground x 4..7 and z 6..9.
## A 2 x 2 smelter at (434, -151) on the ice shelf (disc height 10, east of the ice deposit's x
## 410..430) covers x 434..436 and z -151..-149 at height 10.
const FOOT_OVEN: Vector2i = Vector2i(4, 6)
const FOOT_OVEN_RECT: Rect2 = Rect2(4.0, 6.0, 3.0, 3.0)
const FOOT_ICE: Vector2i = Vector2i(434, -151)
const FOOT_ICE_RECT: Rect2 = Rect2(434.0, -151.0, 2.0, 2.0)
const FOOT_ICE_HEIGHT: float = 10.0
## An oven blueprint at (10, 9) covers x 10..12 and z 9..11. An oven ghost at (4, 9) fits; one at
## (9, 9) takes four of those cells.
const GHOST_BLOCK: Vector2i = Vector2i(10, 9)
const GHOST_FREE_AT: Vector2i = Vector2i(4, 9)
const GHOST_OVER_AT: Vector2i = Vector2i(9, 9)
## A smelter blueprint (cost 6 iron plates) for the outline's life from blueprint to built.
const OUTLINE_SMELTER: Vector2i = Vector2i(14, 6)
const SMELTER_PLATES: int = 6


func _check_ghost_look() -> void:
	await _check_footprint_rects()
	await _check_outline_life()
	await _check_ghost_footprint()
	await _check_sixty_blueprints()
	await _check_stuck_blueprint()


## The world box of footprint `fp`, or an empty one.
func _foot_box(fp: MeshInstance3D) -> AABB:
	if fp == null or fp.mesh == null:
		return AABB()
	return fp.global_transform * fp.mesh.get_aabb()


func _box_on(box: AABB, rect: Rect2, y: float) -> bool:
	return absf(box.position.x - rect.position.x) <= EPS and absf(box.position.z - rect.position.y) <= EPS \
		and absf(box.size.x - rect.size.x) <= EPS and absf(box.size.z - rect.size.y) <= EPS and absf(box.position.y - y) <= EPS


func _box_text(box: AABB) -> String:
	return "x %.3f..%.3f, z %.3f..%.3f at y %.3f" % [box.position.x, box.end.x, box.position.z, box.end.z, box.position.y]


## Every mesh of `v`'s model that draws the machine: not its effects, not its status lamp.
func _look_meshes(v: EntityView) -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	if v == null or v.model == null:
		return out
	for n: Node in v.model.find_children("*", "GeometryInstance3D", true, false):
		var fx: bool = false
		var at: Node = n
		while at != null and at != v.model:
			fx = fx or at.has_meta(&"fx")
			at = at.get_parent()
		if not fx and n.name != &"Lamp":
			out.append(n as GeometryInstance3D)
	return out


## True when any material `g` draws with, or any next pass of one, is an outline band.
func _outlined(g: GeometryInstance3D) -> bool:
	var mats: Array[Material] = [g.material_override, g.material_overlay]
	var mi: MeshInstance3D = g as MeshInstance3D
	if mi != null:
		for i: int in range(mi.get_surface_override_material_count()):
			mats.append(mi.get_surface_override_material(i))
	for m: Material in mats:
		var at: Material = m
		while at != null:
			var sm: ShaderMaterial = at as ShaderMaterial
			if sm != null and (sm.shader == Looks.OUTLINE_SHADER or sm.shader == Looks.OUTLINE_HAND_SHADER):
				return true
			at = at.next_pass
	return false


func _outlined_names(v: EntityView, want: bool) -> Array[String]:
	var out: Array[String] = []
	for g: GeometryInstance3D in _look_meshes(v):
		if _outlined(g) == want:
			out.append(String(g.name))
	return out


## Catches a footprint centred on the origin cell's corner or on the model's rest origin, sized
## from the turned or the unturned size the wrong way, or stood at height 0 on the ice shelf.
func _check_footprint_rects() -> void:
	Game.new_game({"all_unlocked": true})
	await _frames(3)
	var oven: int = _place(&"regolith_oven", FOOT_OVEN, 1)
	var ice: int = _place(&"smelter", FOOT_ICE, 0)
	await _frames(2)
	var rows: Array = [["3 x 3 oven turned once", oven, FOOT_OVEN_RECT, 0.0], ["2 x 2 smelter on the ice shelf", ice, FOOT_ICE_RECT, FOOT_ICE_HEIGHT]]
	for r: Variant in rows:
		var row: Array = r
		var v: EntityView = _views.view(int(row[1]))
		var fp: MeshInstance3D = v.footprint() if v != null else null
		var box: AABB = _foot_box(fp)
		var want: Rect2 = row[2]
		var height: float = row[3]
		var ground: float = _ground(want.get_center().x, want.get_center().y)
		_check("the footprint of a %s covers its cells just over the ground" % str(row[0]),
			fp != null and _box_on(box, want, height + Looks.FOOTPRINT_LIFT) and absf(ground - height) <= 0.01,
			"footprint %s, want x %.0f..%.0f, z %.0f..%.0f at y %.3f; ground there %.3f" % [_box_text(box), want.position.x, want.end.x, want.position.y, want.end.y, height + Looks.FOOTPRINT_LIFT, ground])


## Catches an outline painted on the first mesh only, one that stays on a built machine (a material
## overlay left in place), a footprint left under a built or removed machine, and an outline or
## footprint that leaves before the build line starts rather than with it.
func _check_outline_life() -> void:
	Game.new_game({"all_unlocked": true})
	await _frames(3)
	var sim: Sim = Game.sim
	var id: int = _place(&"smelter", OUTLINE_SMELTER, 0)
	await _frames(2)
	var v: EntityView = _views.view(id)
	var meshes: int = _look_meshes(v).size()
	var bare: Array[String] = _outlined_names(v, false)
	_check("every mesh of a blueprint carries the outline, and it stands over a footprint", v != null and meshes > 1 and bare.is_empty() and v.footprint() != null,
		"%d meshes, without the outline: %s; footprint %s" % [meshes, str(bare), str(v.footprint() if v != null else null)])

	_send(Cmd.take(sim.lander_id(), &"iron_plate", SMELTER_PLATES))
	_send(Cmd.contribute(id))
	var rising: bool = false
	var foot_rising: bool = true
	var lined_rising: int = 0
	for f: int in range(30):
		await _frames(1)
		if v.is_building():
			rising = true
			foot_rising = v.footprint() != null
			lined_rising = meshes - _outlined_names(v, false).size()
			break
	_check("once built, the footprint goes as the build line starts and the outline stays on the hologram above it", rising and not foot_rising and lined_rising == meshes,
		"build line rising %s, footprint there %s, %d of %d meshes outlined" % [str(rising), str(foot_rising), lined_rising, meshes])
	for f: int in range(150):
		await _frames(1)
		if not v.is_building():
			break
	await _frames(2)
	var left: Array[String] = _outlined_names(v, true)
	_check("after the build line has risen no mesh carries the outline and no footprint is left", v.built and not v.is_building() and left.is_empty() and v.footprint() == null,
		"built %s, building %s, outlined: %s, footprint %s" % [str(v.built), str(v.is_building()), str(left), str(v.footprint())])

	var gone: int = _place(&"smelter", OUTLINE_SMELTER + Vector2i(4, 0), 0)
	await _frames(2)
	var gone_view: EntityView = _views.view(gone)
	var fp: MeshInstance3D = gone_view.footprint() if gone_view != null else null
	var had_fp: bool = fp != null
	_send(Cmd.remove(gone))
	await _frames(3)
	_check("a removed blueprint takes its footprint with it", had_fp and _views.view(gone) == null and not is_instance_valid(fp),
		"footprint before %s, view after %s, footprint still valid %s" % [str(had_fp), str(_views.view(gone)), str(is_instance_valid(fp))])


## Catches a footprint that stays where the ghost first stood, stays green when the ghost turns
## red, is drawn under a belt, or outlives the empty hand.
func _check_ghost_footprint() -> void:
	Game.new_game({"all_unlocked": true})
	await _frames(3)
	_place(&"regolith_oven", GHOST_BLOCK, 0)
	EventBus.build_select_requested.emit(&"regolith_oven")
	await _stand(8.0, 15.5)
	await _aim_footprint(&"regolith_oven", GHOST_FREE_AT, 0)
	var fp: MeshInstance3D = _build.footprint
	var box: AABB = _foot_box(fp)
	var free_rect: Rect2 = Rect2(Vector2(GHOST_FREE_AT), Vector2(3.0, 3.0))
	_check("the oven ghost on free floor has a green footprint on its cells", fp != null and fp.visible and _build.ghost_ok and _build.ghost_origin == GHOST_FREE_AT
		and fp.material_override == Looks.footprint(Looks.GHOST_OK) and _box_on(box, free_rect, Looks.FOOTPRINT_LIFT),
		"ghost at %s ok %s, footprint %s, paint %s" % [str(_build.ghost_origin), str(_build.ghost_ok), _box_text(box), str(fp.material_override if fp != null else null)])
	await _aim_footprint(&"regolith_oven", GHOST_OVER_AT, 0)
	fp = _build.footprint
	box = _foot_box(fp)
	var over_rect: Rect2 = Rect2(Vector2(GHOST_OVER_AT), Vector2(3.0, 3.0))
	_check("aimed over the oven blueprint, the footprint follows and turns red with the ghost", fp != null and fp.visible and not _build.ghost_ok and _build.ghost_error == Cmd.BLOCKED
		and fp.material_override == Looks.footprint(Looks.GHOST_BAD) and _box_on(box, over_rect, Looks.FOOTPRINT_LIFT),
		"ghost at %s error '%s', footprint %s, paint %s" % [str(_build.ghost_origin), _build.ghost_error, _box_text(box), str(fp.material_override if fp != null else null)])
	EventBus.build_select_requested.emit(&"belt")
	await _aim_ground(5.5, 12.5)
	var belt_foot: bool = _build.footprint != null and _build.footprint.visible
	EventBus.build_select_requested.emit(&"")
	await _frames(2)
	_check("a belt ghost has no footprint and an empty hand leaves none", _build.ghost == null and not belt_foot and _build.footprint == null,
		"belt footprint shown %s, after emptying the hand %s" % [str(belt_foot), str(_build.footprint)])


## Catches footprints, caps or views that outlive their blueprint.
func _check_sixty_blueprints() -> void:
	Game.new_game({"all_unlocked": true})
	await _frames(5)
	var children: int = _views.get_child_count()
	var orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var ids: Array[int] = []
	for x: int in range(40):
		ids.append(_place(&"belt", Vector2i(-24 + x, -46), Grid.E))
	for i: int in range(10):
		ids.append(_place(&"smelter", Vector2i(-24 + 4 * i, -50), 0))
		ids.append(_place(&"regolith_oven", Vector2i(-24 + 4 * i, -55), 0))
	await _frames(3)
	var feet: int = _views.find_children(String(Looks.FOOTPRINT), "MeshInstance3D", true, false).size()
	_check("60 blueprints: a footprint under each of the 20 machines and none under the 40 belts", not ids.has(0) and _views.get_child_count() == children + 60 and feet == 20,
		"%d placed, %d views added, %d footprints" % [ids.size() - ids.count(0), _views.get_child_count() - children, feet])
	for id: int in ids:
		_send(Cmd.remove(id))
	await _frames(5)
	var left_feet: int = get_tree().root.find_children(String(Looks.FOOTPRINT), "", true, false).size()
	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var nodes_after: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	_check("removing the 60 leaves no view, footprint or orphan node behind", _views.get_child_count() == children and left_feet == 0 and orphans_after == orphans,
		"views %d (was %d), footprints in the tree %d, orphan nodes %d (was %d), nodes in all %d (was %d)" % [_views.get_child_count(), children, left_feet, orphans_after, orphans, nodes_after, nodes])


## Catches a blueprint that has every part but cannot be built (its pipe would mix oxygen and water)
## looking like one that only waits for parts, and the reverse. The bridge pipe at (1, 3) goes down
## first, then the LIFE_LINES pipes, built from plates.
func _check_stuck_blueprint() -> void:
	Game.new_game({"all_unlocked": true})
	await _frames(3)
	var sim: Sim = Game.sim
	_send(Cmd.set_survival(false, false, false))
	var bridge: int = _place(&"pipe", LIFE_BRIDGE, 0)
	var lines: Array[int] = []
	for cell: Vector2i in LIFE_LINES:
		lines.append(_place(&"pipe", cell, 0))
	_send(Cmd.take(sim.lander_id(), &"iron_plate", lines.size() + 1))
	for id: int in lines:
		_send(Cmd.contribute(id))
	await _frames(6)
	var v: EntityView = _views.view(bridge)
	var lines_built: bool = true
	for id: int in lines:
		lines_built = lines_built and bool(sim.entity(id).get("built", false))
	var waiting: bool = v != null and v.is_stuck()
	_send(Cmd.contribute(bridge))
	await _frames(6)
	var blocked: StringName = sim.blueprint_view(bridge).get("blocked", &"")
	var stuck_meshes: int = 0
	for g: GeometryInstance3D in _look_meshes(v):
		var mark: Variant = g.get_instance_shader_parameter(&"stuck")
		if mark != null and float(mark) == 1.0:
			stuck_meshes += 1
	_check("a pipe blueprint that only lacks parts is not marked; with every part in and fluids that would mix it is",
		bridge != 0 and lines_built and not waiting and not bool(sim.entity(bridge).get("built", true)) and blocked == Cmd.FLUID_MIX and v.is_stuck() and stuck_meshes == _look_meshes(v).size(),
		"lines built %s; marked while lacking parts %s; then built %s, blocked '%s', marked %s on %d of %d meshes" % [str(lines_built), str(waiting),
		str(sim.entity(bridge).get("built", false)), blocked, str(v.is_stuck() if v != null else false), stuck_meshes, _look_meshes(v).size()])


# --- 25. the first five goals, played ---------------------------------------------------------

const UiText = preload("res://scripts/ui/ui_text.gd")
const Tracker = preload("res://scripts/ui/tracker.gd")
const GoalMarker = preload("res://scripts/ui/goal_marker.gd")
const LookPrompt = preload("res://scripts/ui/look_prompt.gd")
const BuildMenu = preload("res://scripts/ui/build_menu.gd")
const InventoryScreen = preload("res://scripts/ui/inventory_screen.gd")
const MachinePanel = preload("res://scripts/ui/machine_panel.gd")
const ResearchScreen = preload("res://scripts/ui/research_screen.gd")
const ONBOARD_DIR: String = SHOT_DIR + "onboarding/"
const ONBOARD_SAVE: String = "user://onboarding_check.bin"
## The walk's build spots, each inside the reach of the pole at ONBOARD_POLE: a pole powers a cell
## whose centre lies within supply_radius 6 m of its own (machines.json). The nearest cells of solar
## A (8, -2), solar B (8, 1), the smelter (6, 3), the oven (5, -4) and the lab (7, -5) lie 2.8, 2.2,
## 3, 4.1 and 5.1 m off, and the lander's (2, 0) 4 m off, so its 15 kW joins the network.
const ONBOARD_POLE: Vector2i = Vector2i(6, 0)
const ONBOARD_SOLAR_A: Vector2i = Vector2i(8, -3)
const ONBOARD_SOLAR_B: Vector2i = Vector2i(8, 1)
const ONBOARD_SMELTER: Vector2i = Vector2i(6, 3)
const ONBOARD_OVEN: Vector2i = Vector2i(3, -6)
const ONBOARD_LAB: Vector2i = Vector2i(7, -7)
## A second lab, left a blueprint: the kit holds no frames or circuits to pay for it.
const ONBOARD_LAB_BLUEPRINT: Vector2i = Vector2i(11, -9)
## A 2 x 2 drill on cells x -36..-35, z -16..-15, the iron deposit's north-east corner.
const ONBOARD_DRILL: Vector2i = Vector2i(-36, -16)
## Four kit poles from ONBOARD_POLE (6, 0) to the drill. Two poles link when their cells lie within
## link_radius 12 of each other (144 squared): 121 + 9 = 130, then 121 + 16 = 137 twice, then 81.
## The last reaches the drill's cell (-36, -15) at 0 + 16 = 16, inside supply_radius 6 squared.
const ONBOARD_LINE: Array[Vector2i] = [Vector2i(-5, -3), Vector2i(-16, -7), Vector2i(-27, -11), Vector2i(-36, -11)]
## Iron covers x -46..-35, z -26..-15 (map.json centre (-40, -20), size 12): from any cell with
## x >= -35 and z >= -15 the nearest is the corner (-35, -15), from (-41, -9) it is (-41, -15) and
## from (-36, -10) it is (-36, -15).
const IRON_CORNER: Vector2i = Vector2i(-35, -15)
const IRON_FROM_WEST: Vector2i = Vector2i(-41, -15)
const IRON_FROM_NORTH: Vector2i = Vector2i(-36, -15)
## Carbonate covers x 28..41, z -42..-29 (centre (35, -35), size 14): from any cell with x <= 28
## and z >= -29 the nearest is (28, -29).
const CARBONATE_CORNER: Vector2i = Vector2i(28, -29)
## goals.json names for goals 1 to 6, out of 18.
const ONBOARD_GOALS: Array[String] = ["Unpack the Lander", "Power", "Iron", "Thicker air", "Research", "Life support"]
## [build menu, hand recipes, techs] carrying the Goal tag as each goal opens: a built step tags
## its machine, a have step the hand recipes that make the item, a researched step its tech.
const ONBOARD_TAGS: Array = [
	[[], [], []],
	[["power_pole", "solar_panel"], [], []],
	[["drill", "smelter"], [], []],
	[["regolith_oven"], [], []],
	[["lab"], ["survey_pack"], []],
]
## The HUD plates a goal marker must never cover.
const PLATES: Array[String] = ["Readings", "TopRight/Clock", "TopRight/Power", "TopRight/Tracker", "Meters", "Hotbar", "Prompt", "Toast", "Notice"]


## Plays goals 1 to 5 from a new game with real keys and clicks, as a player who reads only the
## tracker, the Goal tags, the goal marker and the look prompt. Stops at a goal that does not finish.
func _check_onboarding() -> void:
	var master: int = AudioServer.get_bus_index(&"Master")
	var was_muted: bool = AudioServer.is_bus_mute(master)
	AudioServer.set_bus_mute(master, true)
	var goals_were: bool = Settings.goals_enabled
	_set_goals(true)
	var old_path: String = Game.save_path
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ONBOARD_DIR))
	_hud.call(&"close_screen")
	EventBus.build_select_requested.emit(&"")
	Game.paused = false
	(_player.get_camera() as Camera3D).make_current()
	Game.new_game()
	await _frames(20)
	_sound_director().call(&"reset_stats")
	var shots: Array[Image] = []
	var reached: int = 0
	if await _onboard_unpack(shots):
		reached = 1
		if await _onboard_power(shots):
			reached = 2
			if await _onboard_iron(shots):
				reached = 3
				if await _onboard_air():
					reached = 4
					if await _onboard_research(shots):
						reached = 5
	_check("the walk finishes goals 1 to 5", reached == 5, "finished %d; meters %s" % [reached, str(Game.sim.meters())])
	if shots.size() == 7:
		_save_sheet(shots, "onboarding/onboarding_sheet.png")
	_hud.call(&"close_screen")
	EventBus.build_select_requested.emit(&"")
	_set_goals(goals_were)
	AudioServer.set_bus_mute(master, was_muted)
	Game.save_path = old_path


func _onboard_unpack(shots: Array[Image]) -> bool:
	var sim: Sim = Game.sim
	var tracker: Tracker = _tracker()
	var lander: int = sim.lander_id()
	await _frames(10)
	var detail: Array = tracker.step_detail(0)
	_check("a new game opens on Goal 1/18 Unpack the Lander, its kit step at 0/13 with no key or fact under it",
		int(sim.goals_view()["index"]) == 0 and tracker.goal_texts() == PackedStringArray(["Goal 1/18", "Unpack the Lander"])
		and str(tracker.step_texts()) == str([["Lander kit", "0/13", false, false]]) and str(detail.slice(0, 4)) == str(["", "", "", false]),
		"goal %s, steps %s, detail %s" % [str(tracker.goal_texts()), str(tracker.step_texts()), str(detail)])
	var err: String = _marker_error(lander, Vector2i.ZERO, Vector3(LANDER_CENTRE.x, 0.0, LANDER_CENTRE.y))
	_check("goal 1's marker stands over the lander from the spawn, on screen and clear of the HUD plates", err == "", err if err != "" else "on the lander")
	shots.append(await _onboard_shot("01_start"))
	var tags: Array = await _goal_tagged()
	_check("goal 1 tags nothing in the build menu, the inventory or the research screen", str(tags) == str(ONBOARD_TAGS[0]), str(tags))

	var before: Vector2i = _goal_sounds()
	await _stand(0.5, 5.5)
	await _aim(Vector3(0.5, 1.2, 0.5))
	await _frames(4)
	var prompt: LookPrompt = _hud.get_node(^"Prompt") as LookPrompt
	_check("within reach of the lander its marker gives way to the look prompt, which offers E Open",
		_goal_marker().marks().is_empty() and prompt.visible and prompt.kind == "machine" and prompt.target_id == lander and prompt.key_texts() == PackedStringArray(["E Open"]),
		"marks %d; prompt %s on %d, keys %s" % [_goal_marker().marks().size(), prompt.kind, prompt.target_id, str(prompt.key_texts())])
	await _tap(KEY_E)
	await _frames(4)
	var panel: MachinePanel = _hud.get_node(^"MachinePanel") as MachinePanel
	var opened: bool = _screen() == panel and panel.machine_id == lander
	shots.append(await _onboard_shot("02_lander_kit"))
	var clicks: int = 0
	while opened and clicks < 20:
		var tile: Control = _tile_of(panel.output_tiles(), &"")
		if tile == null:
			break
		await _real_click(MOUSE_BUTTON_LEFT, tile.get_global_rect().get_center())
		await _frames(3)
		clicks += 1
	await _tap(KEY_E)
	_check("E opens the lander's panel and a click on each stack takes it", opened and clicks > 0 and _tile_of(panel.output_tiles(), &"") == null,
		"opened %s, %d clicks, solar panels %d, poles %d in the backpack" % [str(opened), clicks, _backpack(sim, &"solar_panel"), _backpack(sim, &"power_pole")])
	return await _onboard_goal_end(0, before, Vector2i(0, 1), 60, shots, "")


func _onboard_power(shots: Array[Image]) -> bool:
	var sim: Sim = Game.sim
	var tracker: Tracker = _tracker()
	var detail: Array = tracker.step_detail(0)
	_check("goal 2 lists both solar panels as 0/2 and the pole, with Q Build and the panel's hover under the first",
		str(tracker.step_texts()) == str([["Solar panel", "0/2", false, true], ["Power pole", "", false, false]])
		and str(detail.slice(0, 4)) == str(["Q", "Build", "Makes 10 kW in full daylight and nothing at night.", false]),
		"steps %s, detail %s" % [str(tracker.step_texts()), str(detail)])
	_check("goal 2 has no marker", _goal_marker().marks().is_empty() and _goal_marker().target().is_empty(), "%d marks" % _goal_marker().marks().size())
	var tags: Array = await _goal_tagged()
	_check("goal 2 tags the solar panel and the power pole in the build menu, and nothing else", str(tags) == str(ONBOARD_TAGS[1]), str(tags))

	var before: Vector2i = _goal_sounds()
	await _stand(12.5, 0.5)
	await _aim_ground(9.0, -0.5)
	await _tap(KEY_Q)
	await _frames(4)
	shots.append(await _onboard_shot("03_power_build_menu"))
	var ids: Array[int] = []
	for spot: Array in [[&"solar_panel", ONBOARD_SOLAR_A], [&"solar_panel", ONBOARD_SOLAR_B], [&"power_pole", ONBOARD_POLE]]:
		ids.append(await _menu_place(StringName(spot[0]), spot[1]))
	await _empty_hand()
	var built: int = 0
	for id: int in ids:
		if id != 0 and bool(sim.entity(id).get("built", false)):
			built += 1
	_check("two solar panels and a pole from the kit build where they are placed", built == 3, "ids %s, %d built" % [str(ids), built])
	return await _onboard_goal_end(1, before, Vector2i(1, 1), 60, shots, "")


func _onboard_iron(shots: Array[Image]) -> bool:
	var sim: Sim = Game.sim
	var tracker: Tracker = _tracker()
	var detail: Array = tracker.step_detail(0)
	_check("goal 3 opens on the drill with Q Build and the drill's hover under it",
		str(detail.slice(0, 4)) == str(["Q", "Build", UiText.machine_hover(sim.data, &"drill"), false]), str(detail))
	var tags: Array = await _goal_tagged()
	_check("goal 3 tags the drill and the smelter in the build menu, and nothing else", str(tags) == str(ONBOARD_TAGS[2]), str(tags))
	var err: String = _marker_error(0, IRON_CORNER, _cell_base(IRON_CORNER))
	_check("from the base goal 3's marker points at iron cell (-35, -15)", err == "", err if err != "" else "at the corner cell")
	var before: Vector2i = _goal_sounds()
	await _stand(-40.5, -8.5)
	await _aim_ground(-40.5, -15.5)
	await _frames(4)
	err = _marker_error(0, IRON_FROM_WEST, _cell_base(IRON_FROM_WEST))
	_check("from (-40.5, -8.5) it moves to the nearer iron cell (-41, -15)", err == "", err if err != "" else "at the nearer cell")

	# From the north, clear of the crystal cluster off the deposit's north-east corner.
	await _stand(-35.5, -9.5)
	await _menu_take(&"drill")
	await _aim_footprint(&"drill", ONBOARD_DRILL, _build.hand_rotation)
	await _frames(6)
	err = _marker_error(0, IRON_FROM_NORTH, _cell_base(IRON_FROM_NORTH))
	var foot: Node3D = _build.footprint
	_check("the drill's ghost fits on the deposit, its footprint shows, and the marker stays in view on iron cell (-36, -15)",
		_build.ghost != null and _build.ghost_ok and _build.ghost_origin == ONBOARD_DRILL and foot != null and foot.visible and err == "",
		"ghost ok %s at %s, footprint %s, marker %s" % [str(_build.ghost_ok), str(_build.ghost_origin), str(foot != null and foot.visible), err if err != "" else "on the cell"])
	var ghost_signed: bool = _build.ghost_sign != null and _build.ghost_sign.visible
	shots.append(await _onboard_shot("04_iron_drill_ghost"))
	var drill: int = await _place_here(ONBOARD_DRILL)
	await _empty_hand()
	var signed: bool = await _wait_sign(drill, true, 150)
	_check("the drill at the marker, 40 m from the base pole, shows the no-power sign as a ghost and again once built",
		ghost_signed and signed and float(sim.machine_view(drill).get("satisfaction", -1.0)) == 0.0,
		"ghost sign %s; drill %d signed %s, satisfaction %s" % [str(ghost_signed), drill, str(signed), str(sim.machine_view(drill).get("satisfaction", "none"))])

	await _stand(-37.5, -11.5)
	await _aim_ground(-37.5, -16.5)
	await _frames(4)
	var prompt: LookPrompt = _hud.get_node(^"Prompt") as LookPrompt
	var keys: PackedStringArray = prompt.key_texts()
	_check("the deposit's look prompt offers LMB Mine", prompt.kind == "deposit" and keys == PackedStringArray(["LMB Mine"]), "prompt %s %s" % [prompt.kind, str(keys)])

	await _menu_take(&"power_pole")
	var poles: Array[int] = []
	var lined: Array[String] = []
	for cell: Vector2i in ONBOARD_LINE:
		if cell == ONBOARD_LINE[ONBOARD_LINE.size() - 1]:
			# Off to the east, so the drill and its sign stand beside the ghost rather than behind it.
			await _stand(float(cell.x) + 3.5, float(cell.y) + 4.5)
		else:
			await _stand(float(cell.x) + 0.5, float(cell.y) + 4.5)
		await _aim_footprint(&"power_pole", cell, 0)
		await _frames(3)
		var to: Array[int] = _build.ghost_links.duplicate()
		var at: Vector2i = _build.ghost_origin
		var lines: int = Looks.link_count(_build.links)
		var last_pole: int = poles[poles.size() - 1] if not poles.is_empty() else sim.entity_at(ONBOARD_POLE)
		if at == cell and to.has(last_pole) and to == sim.pole_links_at(&"power_pole", cell, 0) and lines >= to.size():
			lined.append(str(cell))
		if cell == ONBOARD_LINE[ONBOARD_LINE.size() - 1]:
			shots.append(await _onboard_shot("05_iron_pole_line"))
		poles.append(await _place_here(cell))
	await _empty_hand()
	_check("each of the four poles goes where the ghost shows a line to the pole before it",
		lined.size() == ONBOARD_LINE.size(), "lines seen before placing at %s of %s" % [str(lined), str(ONBOARD_LINE)])
	await _wait_built(poles)
	var unsigned: bool = await _wait_sign(drill, false, 60)
	var sat: float = float(sim.machine_view(drill).get("satisfaction", 0.0))
	_check("four kit poles from the base pole to the drill power it and take its sign away",
		poles.count(0) == 0 and unsigned and sat > 0.0 and sim.network_of(drill) == sim.network_of(sim.entity_at(ONBOARD_POLE)),
		"poles %s, sign gone %s, satisfaction %.2f, networks drill %d, base pole %d" % [str(poles), str(unsigned), sat, sim.network_of(drill), sim.network_of(sim.entity_at(ONBOARD_POLE))])

	var ore: int = 0
	for f: int in range(400):
		ore = _output_count(sim, drill, &"iron_ore")
		if ore >= 2:
			break
		await _frames(1)
	await _stand(-34.0, -12.0)
	await _aim(Vector3(-35.0, 0.6, -15.0))
	await _frames(4)
	var on_drill: bool = prompt.kind == "machine" and prompt.target_id == drill
	var took: int = await _take_from_panel(&"iron_ore")
	_check("the powered drill fills with ore and its panel gives the ore to the backpack", ore >= 2 and on_drill and took >= 2,
		"ore in the drill %d; prompt %s on %d; took %d" % [ore, prompt.kind, prompt.target_id, took])

	await _stand(12.5, 7.5)
	var smelter: int = await _menu_place(&"smelter", ONBOARD_SMELTER)
	await _empty_hand()
	await _aim(Vector3(7.0, 0.6, 4.0))
	await _frames(40)
	err = _marker_error(smelter, Vector2i.ZERO, Vector3(7.0, 0.0, 4.0))
	_check("with the drill and the smelter built the marker moves to the idle smelter", drill != 0 and smelter != 0 and err == "",
		"drill %d, smelter %d; %s" % [drill, smelter, err if err != "" else "on the smelter"])
	await _stand(9.5, 6.5)
	await _aim(Vector3(7.0, 0.6, 4.0))
	await _frames(4)
	var on_smelter: bool = prompt.kind == "machine" and prompt.target_id == smelter and prompt.key_texts() == PackedStringArray(["E Open", "RMB Remove"])
	var put: bool = await _put_from_panel(&"iron_ore")
	_check("the smelter's look prompt offers E Open, and its panel takes the ore from a backpack click", on_smelter and put,
		"prompt %s on %d %s; put %s" % [prompt.kind, prompt.target_id, str(prompt.key_texts()), str(put)])
	return await _onboard_goal_end(2, before, Vector2i(2, 1), 200, shots, "")


func _onboard_air() -> bool:
	var sim: Sim = Game.sim
	var tracker: Tracker = _tracker()
	var detail: Array = tracker.step_detail(0)
	_check("goal 4 opens on the oven with Q Build and the oven's hover under it",
		str(detail.slice(0, 4)) == str(["Q", "Build", UiText.machine_hover(sim.data, &"regolith_oven"), false]), str(detail))
	var tags: Array = await _goal_tagged()
	_check("goal 4 tags the regolith oven in the build menu, and nothing else", str(tags) == str(ONBOARD_TAGS[3]), str(tags))
	_set_goals(false)
	await _frames(5)
	var parts_off: PackedStringArray = tracker.parts_shown()
	var tags_off: Array = await _goal_tagged()
	_set_goals(true)
	await _frames(5)
	_check("Goals off hides the Goal part and every Goal tag; on brings back Goal 4/18 Thicker air",
		not parts_off.has("Goal") and str(tags_off) == str([[], [], []]) and tracker.parts_shown().has("Goal") and tracker.goal_texts() == PackedStringArray(["Goal 4/18", "Thicker air"]),
		"off: parts %s, tags %s; on: parts %s, %s" % [str(parts_off), str(tags_off), str(tracker.parts_shown()), str(tracker.goal_texts())])

	var before: Vector2i = _goal_sounds()
	await _stand(4.5, -10.5)
	var oven: int = await _menu_place(&"regolith_oven", ONBOARD_OVEN)
	await _empty_hand()
	await _frames(4)
	var err: String = _marker_error(0, CARBONATE_CORNER, _cell_base(CARBONATE_CORNER))
	_check("with the oven built the marker points at carbonate cell (28, -29)", oven != 0 and err == "", "oven %d; %s" % [oven, err if err != "" else "at the corner cell"])
	_set_goals(false)
	await _frames(5)
	var marks_off: int = _goal_marker().marks().size()
	var parts: PackedStringArray = tracker.parts_shown()
	_check("Goals off takes the marker and the Goal part away", marks_off == 0 and _goal_marker().target().is_empty() and not parts.has("Goal"),
		"%d marks, parts %s" % [marks_off, str(parts)])

	await _stand(26.5, -25.5)
	await _aim_ground(29.5, -30.5)
	await _frames(4)
	var mined: int = await _hold_mine(&"carbonate", 2, 300)
	await _stand(4.5, -0.5)
	await _aim(Vector3(4.5, 0.6, -4.5))
	await _frames(4)
	var put: bool = await _put_from_panel(&"carbonate")
	for i: int in range(200):
		if int(sim.goals_view()["index"]) != 3:
			break
		await _frames(1)
	var moved: int = int(sim.goals_view()["index"])
	await _frames(3)
	parts = tracker.parts_shown()
	marks_off = _goal_marker().marks().size()
	_check("with Goals off the oven fed by hand still finishes goal 4 in the sim, and the HUD shows no Goal part or marker",
		mined >= 2 and put and moved == 4 and not parts.has("Goal") and marks_off == 0,
		"mined %d carbonate, put %s, index 3 -> %d, parts %s, %d marks" % [mined, str(put), moved, str(parts), marks_off])
	_set_goals(true)
	await _wait_hold()
	var texts: PackedStringArray = tracker.goal_texts()
	_check("Goals back on shows Goal 5/18 Research", tracker.is_visible_in_tree() and tracker.parts_shown().has("Goal") and texts == PackedStringArray(["Goal 5/18", "Research"]),
		"shown %s, %s" % [str(tracker.is_visible_in_tree()), str(texts)])
	var sounds: Vector2i = _goal_sounds() - before
	_check("goal 4 asks for the oven's step sound, made with Goals on, and no goal sound, since Goals is off when it finishes", sounds == Vector2i(1, 0), "step and goal sounds %s" % str(sounds))
	return moved == 4


func _onboard_research(shots: Array[Image]) -> bool:
	var tracker: Tracker = _tracker()
	var detail: Array = tracker.step_detail(0)
	_check("goal 5 opens on the lab with Q Build and the lab's hover under it, and no Research part before a lab stands",
		str(detail.slice(0, 4)) == str(["Q", "Build", UiText.machine_hover(Game.sim.data, &"lab"), false]) and not tracker.parts_shown().has("Research"),
		"detail %s, parts %s" % [str(detail), str(tracker.parts_shown())])
	var tags: Array = await _goal_tagged()
	_check("goal 5 tags the lab in the build menu and the Survey pack recipe in the inventory, and nothing else", str(tags) == str(ONBOARD_TAGS[4]), str(tags))

	var before: Vector2i = _goal_sounds()
	await _stand(8.5, -11.5)
	var lab: int = await _menu_place(&"lab", ONBOARD_LAB)
	await _frames(4)
	var research: PackedStringArray = tracker.research_texts()
	_check("with a lab built and no tech chosen the Research part reads None with the T key", lab != 0 and tracker.parts_shown().has("Research") and research == PackedStringArray(["None", "", "T"]),
		"lab %d, parts %s, research %s" % [lab, str(tracker.parts_shown()), str(research)])
	var bp: int = await _place_here(ONBOARD_LAB_BLUEPRINT)
	await _empty_hand()
	await _aim(Vector3(12.5, 1.0, -7.5))
	await _frames(6)
	var bp_texts: Array = tracker.blueprint_texts()
	_check("a second lab with no parts in the backpack waits as a blueprint, and the tracker lists its frames and circuits",
		bp != 0 and not bool(Game.sim.entity(bp).get("built", true)) and tracker.parts_shown().has("Blueprints")
		and str(bp_texts) == str(["Blueprints 1", [["Frame", "0/2", true], ["Circuit", "0/6", true]]]),
		"blueprint %d, parts %s, %s" % [bp, str(tracker.parts_shown()), str(bp_texts)])
	shots.append(await _onboard_shot("05_lab_blueprint"))
	await _hold_button(MOUSE_BUTTON_RIGHT, _screen_centre(), ceili(_build.remove_hold_seconds * 60.0) + 20)
	await _frames(4)
	_check("holding RMB on the blueprint removes it and the Blueprints part goes", Game.sim.entity(bp).is_empty() and not tracker.parts_shown().has("Blueprints"),
		"entity %s, parts %s" % [str(Game.sim.entity(bp)), str(tracker.parts_shown())])

	var inventory: InventoryScreen = _hud.get_node(^"Inventory") as InventoryScreen
	await _tap(KEY_TAB)
	await _frames(3)
	var pack_row: Control = inventory.recipe_row(&"survey_pack")
	inventory.recipe_scroll().ensure_control_visible(pack_row)
	await _frames(2)
	await _real_click(MOUSE_BUTTON_RIGHT, pack_row.get_global_rect().get_center())
	var pins: Array[Dictionary] = tracker.pins()
	var pinned: bool = pins.size() == 1 and pins[0]["kind"] == Tracker.RECIPE and pins[0]["id"] == &"survey_pack"
	_refused.clear()
	await _real_click(MOUSE_BUTTON_LEFT, pack_row.get_global_rect().get_center())
	var toast: String = str(_hud.get_node(^"Toast").call(&"shown_text"))
	var refused: Array[StringName] = _refused.duplicate()
	for id: StringName in [&"gear", &"wire"]:
		var row: Control = inventory.recipe_row(id)
		inventory.recipe_scroll().ensure_control_visible(row)
		await _frames(2)
		await _real_click(MOUSE_BUTTON_LEFT, row.get_global_rect().get_center())
	for i: int in range(120):
		if _backpack(Game.sim, &"gear") >= 1 and _backpack(Game.sim, &"wire") >= 1:
			break
		await _frames(1)
	inventory.recipe_scroll().ensure_control_visible(pack_row)
	await _frames(2)
	await _real_click(MOUSE_BUTTON_LEFT, pack_row.get_global_rect().get_center())
	for i: int in range(420):
		if _backpack(Game.sim, &"survey_pack") >= 1:
			break
		await _frames(1)
	await _frames(3)
	await _tap(KEY_TAB)
	var steps: Array = Game.sim.goals_view()["steps"]
	_check("right mouse pins the Survey pack; a click with no gear or wire says Missing items; gear, wire and then the pack craft by click",
		pinned and refused.size() == 1 and refused[0] == Cmd.MISSING_ITEMS and toast == "Missing items" and _backpack(Game.sim, &"survey_pack") == 1 and bool((steps[1] as Dictionary)["done"]),
		"pinned %s, refused %s, toast '%s', survey packs %d, step done %s" % [str(pinned), str(refused), toast, _backpack(Game.sim, &"survey_pack"), str((steps[1] as Dictionary)["done"])])

	await _check_onboard_save()

	var screen: ResearchScreen = _hud.get_node(^"Research") as ResearchScreen
	await _tap(KEY_T)
	await _frames(3)
	var node: Control = screen.node_for(&"life_support")
	if node != null:
		screen.scroll_box().ensure_control_visible(node)
		await _frames(2)
		await _real_click(MOUSE_BUTTON_LEFT, node.get_global_rect().get_center())
	await _tap(KEY_T)
	await _frames(3)
	research = tracker.research_texts()
	_check("a click on Life support in the research screen starts it, and the Research part shows 0/5", research == PackedStringArray(["Life support", "0/5", ""]), str(research))

	lab = Game.sim.entity_at(ONBOARD_LAB)
	await _stand(8.5, -12.5)
	await _aim(Vector3(8.5, 0.8, -5.5))
	await _frames(40)
	var err: String = _marker_error(lab, Vector2i.ZERO, Vector3(8.5, 0.0, -5.5))
	_check("with the pack made the marker moves to the idle lab", err == "", err if err != "" else "on the lab")
	await _stand(8.5, -9.5)
	await _aim(Vector3(8.5, 0.8, -5.5))
	await _frames(4)
	var put: bool = await _put_from_panel(&"survey_pack")
	_check("the lab's panel takes the Survey pack from a backpack click", put, str(put))
	var finished: bool = await _onboard_goal_end(4, before, Vector2i(2, 1), 200, shots, "06_goal_done")
	if not finished:
		return false
	detail = tracker.step_detail(0)
	tags = await _goal_tagged()
	_check("goal 6 tags Life support in the research screen, with T Research under its first step",
		str(tags[2]) == str(["life_support"]) and str(detail.slice(0, 3)) == str(["T", "Research", ""]), "tags %s, detail %s" % [str(tags), str(detail)])
	return true


## Saves to ONBOARD_SAVE with the Survey pack pinned, unpins it, loads, and checks the goal, its done
## steps and the pin come back. Puts Game.save_path back and deletes the file.
func _check_onboard_save() -> void:
	var tracker: Tracker = _tracker()
	var old_path: String = Game.save_path
	Game.save_path = ONBOARD_SAVE
	var saved: bool = Game.save_game()
	tracker.toggle_pin(Tracker.RECIPE, &"survey_pack")
	var unpinned: bool = tracker.pins().is_empty()
	var running: Sim = Game.sim
	var loaded: bool = Game.load_game()
	Game.save_path = old_path
	await _frames(5)
	var view: Dictionary = Game.sim.goals_view()
	var done: Array = []
	for st: Variant in view["steps"]:
		done.append(bool((st as Dictionary)["done"]))
	var pins: Array[Dictionary] = tracker.pins()
	var pin_back: bool = pins.size() == 1 and pins[0]["kind"] == Tracker.RECIPE and pins[0]["id"] == &"survey_pack"
	_check("a save mid goal 5 loads back on goal 5 with the lab and pack steps done, and the pin with it",
		saved and unpinned and loaded and Game.sim != running and int(view["index"]) == 4 and str(done) == str([true, true, false]) and pin_back and Game.save_path == old_path,
		"saved %s, unpinned %s, loaded %s, index %d, done %s, pins %s" % [str(saved), str(unpinned), str(loaded), int(view["index"]), str(done), str(pins)])
	for path: String in [ONBOARD_SAVE, ONBOARD_SAVE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Waits up to `frames` frames for goal `index` to finish, saves `shot_name` while the tracker holds
## the finished goal, and waits out the hold. Checks the sim moved on by exactly one goal, the
## tracker names the next, and the step and goal sounds asked for since `before` match `want`.
## False when the goal never finished.
func _onboard_goal_end(index: int, before: Vector2i, want: Vector2i, frames: int, shots: Array[Image], shot_name: String) -> bool:
	var tracker: Tracker = _tracker()
	for i: int in range(frames):
		if int(Game.sim.goals_view()["index"]) != index:
			break
		await _frames(1)
	var moved: int = int(Game.sim.goals_view()["index"])
	if shot_name != "" and moved == index + 1:
		await _frames(4)
		var holding: bool = tracker.holding()
		var shown: PackedStringArray = tracker.goal_texts()
		var ticked: bool = true
		for row: Variant in tracker.step_texts():
			ticked = ticked and bool((row as Array)[2])
		shots.append(await _onboard_shot(shot_name))
		_check("goal %d's tracker holds the finished goal with every step ticked before the next comes in" % (index + 1),
			holding and shown == PackedStringArray(["Goal %d/18" % (index + 1), ONBOARD_GOALS[index]]) and ticked,
			"holding %s, %s, steps %s" % [str(holding), str(shown), str(tracker.step_texts())])
	var held: bool = await _wait_hold()
	var now: int = int(Game.sim.goals_view()["index"])
	var texts: PackedStringArray = tracker.goal_texts()
	var want_texts: PackedStringArray = PackedStringArray(["Goal %d/18" % (index + 2), ONBOARD_GOALS[index + 1]])
	var seen: bool = tracker.is_visible_in_tree() and tracker.parts_shown().has("Goal")
	_check("goal %d done moves the goal index on by one, and the tracker shows %s %s once the hold ends" % [index + 1, want_texts[0], want_texts[1]],
		moved == index + 1 and now == index + 1 and held and seen and texts == want_texts,
		"index %d -> %d, %d after the hold; held %s; tracker shown %s, %s" % [index, moved, now, str(held), str(seen), str(texts)])
	var sounds: Vector2i = _goal_sounds() - before
	var last: Dictionary = _sound_director().call(&"last_play", &"goal_done")
	_check("goal %d asks for %d step sounds and %d goal sound" % [index + 1, want.x, want.y], sounds == want and not last.is_empty(),
		"step and goal sounds %s, last goal sound %s" % [str(sounds), str(last.get("stream", "none"))])
	return moved == index + 1


## Waits for the tracker to hold a finished goal and then let it go. True when it held.
func _wait_hold() -> bool:
	var tracker: Tracker = _tracker()
	var held: bool = false
	for i: int in range(150):
		if tracker.holding():
			held = true
		elif held:
			break
		await _frames(1)
	await _frames(3)
	return held


## "" when the goal marker shows one mark for target `want_id`, or ground cell `want_cell` when
## want_id is 0, whose base is at `world`: wholly on screen, over the target when it is in view or
## on the edge with its arrow pointing at it, and clear of every HUD plate. Else what is wrong.
func _marker_error(want_id: int, want_cell: Vector2i, world: Vector3) -> String:
	var gm: GoalMarker = _goal_marker()
	var t: Dictionary = gm.target()
	if t.is_empty():
		return "no target"
	if want_id != 0 and int(t.get("id", 0)) != want_id:
		return "target id %d, want %d" % [int(t.get("id", 0)), want_id]
	if want_id == 0 and t.get("cell", Vector2i(2147483647, 0)) != want_cell:
		return "target cell %s, want %s" % [str(t.get("cell", "none")), str(want_cell)]
	var marks: Array[Dictionary] = gm.marks()
	if marks.size() != 1:
		return "%d marks drawn" % marks.size()
	var m: Dictionary = marks[0]
	var drawn: Rect2 = gm.mark_rect(m)
	if not Rect2(Vector2.ZERO, gm.size).encloses(drawn):
		return "mark %s runs off the screen" % str(drawn)
	var cam: Camera3D = get_viewport().get_camera_3d()
	var p: Vector2 = m["position"]
	if bool(m["edge"]):
		var local: Vector3 = cam.global_transform.affine_inverse() * world
		var to: Vector2 = Vector2(local.x, -local.y).normalized()
		var dir: Vector2 = m["dir"]
		if dir.dot(to) < 0.999:
			return "edge arrow %s, target lies %s" % [str(dir), str(to)]
	else:
		var box: Rect2 = gm.pack_box(cam, world)
		var x: float = clampf(box.get_center().x, gm.margin, gm.size.x - gm.margin)
		if absf(p.x - x) > 1.0 or (p.y > box.position.y and p.y < box.end.y):
			return "mark at %s, target box %s" % [str(p), str(box)]
	var origin: Vector2 = gm.get_global_rect().position
	var seen: Rect2 = Rect2(drawn.position + origin, drawn.size)
	for path: String in PLATES:
		var plate: Control = _hud.get_node(path) as Control
		if plate.is_visible_in_tree() and seen.intersects(plate.get_global_rect()):
			return "mark %s overlaps %s %s" % [str(seen), path, str(plate.get_global_rect())]
	return ""


## Opens the build menu, the inventory and the research screen in turn with their keys and returns
## the ids carrying the Goal tag on each, sorted: [machines, hand recipes, techs].
func _goal_tagged() -> Array:
	var sim: Sim = Game.sim
	var menu: BuildMenu = _hud.get_node(^"BuildMenu") as BuildMenu
	var inventory: InventoryScreen = _hud.get_node(^"Inventory") as InventoryScreen
	var research: ResearchScreen = _hud.get_node(^"Research") as ResearchScreen
	var machines: Array = []
	var recipes: Array = []
	var techs: Array = []
	await _tap(KEY_Q)
	await _frames(2)
	for id: StringName in menu.listed():
		var entry: Control = menu.entry_for(id)
		if entry != null and bool(entry.call(&"is_goal")):
			machines.append(String(id))
	await _tap(KEY_Q)
	await _tap(KEY_TAB)
	await _frames(2)
	for r: GameData.RecipeDef in sim.data.hand_recipes():
		var row: Control = inventory.recipe_row(r.id)
		if row != null and bool(row.call(&"is_goal")):
			recipes.append(String(r.id))
	await _tap(KEY_TAB)
	await _tap(KEY_T)
	await _frames(2)
	for row: Dictionary in sim.research_view()["techs"]:
		var node: Control = research.node_for(StringName(str(row["id"])))
		if node != null and bool(node.call(&"is_goal")):
			techs.append(str(row["id"]))
	await _tap(KEY_T)
	machines.sort()
	recipes.sort()
	techs.sort()
	return [machines, recipes, techs]


## Puts `def_id` in hand with a real click on its build menu entry, opening the menu with Q unless
## it is open. Does nothing when it is in hand already.
func _menu_take(def_id: StringName) -> void:
	if _build.hand == def_id:
		return
	var menu: BuildMenu = _hud.get_node(^"BuildMenu") as BuildMenu
	if _screen() != menu:
		await _tap(KEY_Q)
		await _frames(2)
	var entry: Control = menu.entry_for(def_id)
	if entry == null:
		return
	menu.scroll_box().ensure_control_visible(entry)
	await _frames(2)
	await _real_click(MOUSE_BUTTON_LEFT, entry.get_global_rect().get_center())
	await _frames(4)


## Aims at `origin` for the machine in hand and places it with a real click. The id now at
## `origin`, or 0.
func _place_here(origin: Vector2i) -> int:
	await _aim_footprint(_build.hand, origin, _build.hand_rotation)
	await _frames(2)
	await _real_click(MOUSE_BUTTON_LEFT, _screen_centre())
	await _frames(3)
	return Game.sim.entity_at(origin)


func _menu_place(def_id: StringName, origin: Vector2i) -> int:
	await _menu_take(def_id)
	return await _place_here(origin)


func _empty_hand() -> void:
	if _build.hand != &"":
		await _real_click(MOUSE_BUTTON_RIGHT, _screen_centre())


## Holds the left button at the crosshair until the backpack holds `count` more `item`, or `frames`
## frames pass. How many it gained.
func _hold_mine(item: StringName, count: int, frames: int) -> int:
	var sim: Sim = Game.sim
	var start: int = _backpack(sim, item)
	var at: Vector2 = _screen_centre()
	_mouse_move(at)
	await _frames(2)
	_mouse_button(MOUSE_BUTTON_LEFT, at, true)
	for i: int in range(frames):
		await _frames(1)
		if _backpack(sim, item) - start >= count:
			break
	_mouse_button(MOUSE_BUTTON_LEFT, at, false)
	await _frames(4)
	return _backpack(sim, item) - start


## Opens the machine under the crosshair with E, clicks the backpack's `item` stack and closes the
## panel with E. True when the stack left the backpack.
func _put_from_panel(item: StringName) -> bool:
	var sim: Sim = Game.sim
	var held: int = _backpack(sim, item)
	await _tap(KEY_E)
	await _frames(3)
	var panel: MachinePanel = _hud.get_node(^"MachinePanel") as MachinePanel
	var tile: Control = _tile_of(panel.backpack_tiles(), item) if _screen() == panel else null
	if tile != null:
		await _real_click(MOUSE_BUTTON_LEFT, tile.get_global_rect().get_center())
		await _frames(3)
	if _screen() == panel:
		await _tap(KEY_E)
	return held > 0 and _backpack(sim, item) < held


## Opens the machine under the crosshair with E, clicks its output stack of `item` and closes the
## panel with E. How many `item` the backpack gained.
func _take_from_panel(item: StringName) -> int:
	var sim: Sim = Game.sim
	var start: int = _backpack(sim, item)
	await _tap(KEY_E)
	await _frames(3)
	var panel: MachinePanel = _hud.get_node(^"MachinePanel") as MachinePanel
	var tile: Control = _tile_of(panel.output_tiles(), item) if _screen() == panel else null
	if tile != null:
		await _real_click(MOUSE_BUTTON_LEFT, tile.get_global_rect().get_center())
		await _frames(3)
	if _screen() == panel:
		await _tap(KEY_E)
	return _backpack(sim, item) - start


func _output_count(sim: Sim, id: int, item: StringName) -> int:
	var n: int = 0
	var outs: Array = sim.machine_view(id).get("outputs", [])
	for s: Variant in outs:
		var slot: Dictionary = s
		if StringName(str(slot["item"])) == item:
			n += int(slot["count"])
	return n


## Waits up to `frames` frames for `id`'s no-power sign to be `on`. True when it got there.
func _wait_sign(id: int, on: bool, frames: int) -> bool:
	for f: int in range(frames):
		var v: EntityView = _views.view(id)
		if v != null and v.no_power == on and _views.signed_ids().has(id) == on:
			return true
		await _frames(1)
	return false


## The first tile holding `item`, or any item for &"", or null.
func _tile_of(tiles: Array, item: StringName) -> Control:
	for t: Variant in tiles:
		var c: Control = t as Control
		var held: StringName = c.get(&"item")
		if held != &"" and (item == &"" or held == item):
			return c
	return null


func _cell_base(cell: Vector2i) -> Vector3:
	return Vector3(float(cell.x) + 0.5, 0.0, float(cell.y) + 0.5)


func _set_goals(on: bool) -> void:
	Settings.goals_enabled = on
	Settings.changed.emit()


func _goal_sounds() -> Vector2i:
	var sd: Node = _sound_director()
	return Vector2i(int(sd.call(&"play_count", &"goal_step")), int(sd.call(&"play_count", &"goal_done")))


func _sound_director() -> Node:
	return _world.get_node(^"SoundDirector")


func _tracker() -> Tracker:
	return _hud.get_node(^"TopRight/Tracker") as Tracker


func _goal_marker() -> GoalMarker:
	return _hud.get_node(^"GoalMarker") as GoalMarker


func _onboard_shot(file_name: String) -> Image:
	await _frames(8)
	var img: Image = await _grab()
	var path: String = ProjectSettings.globalize_path(ONBOARD_DIR) + file_name + ".png"
	print("SHOT %s %dx%d err=%d" % [path, img.get_width(), img.get_height(), img.save_png(path)])
	return img


# --- 26. power made visible -------------------------------------------------------------------

## On the iron deposit (cells x -46..-35, z -26..-15), clear of its crystal clusters: a solar panel
## at (-45, -25) on cells x -45..-44, z -25..-24, and pole A at (-43, -23), whose nearest solar cell
## (-44, -24) lies 1 + 1 = 2 off squared, inside supply_radius 6 squared (36). Drill A at (-45, -21)
## has its nearest cell (-44, -21) at 1 + 4 = 5 from pole A: on its network. Drill B at (-36, -21)
## has its nearest cell (-36, -21) at 49 + 4 = 53: on none. Pole B at (-39, -23) is 16 from pole A,
## inside link_radius 12 squared (144), and reaches drill B's cell (-36, -21) at 9 + 4 = 13.
const POWER_SOLAR: Vector2i = Vector2i(-45, -25)
const POWER_POLE_A: Vector2i = Vector2i(-43, -23)
const POWER_DRILL_A: Vector2i = Vector2i(-45, -21)
const POWER_DRILL_B: Vector2i = Vector2i(-36, -21)
const POWER_POLE_B: Vector2i = Vector2i(-39, -23)
## Drill B's footprint centre: x -36 + 1, z -21 + 1.
const POWER_DRILL_B_CENTRE: Vector2 = Vector2(-35.0, -20.0)
## The hold before a sign shows is 1 s, 20 ticks.
const HOLD_TICKS: int = 20
## planet.json ramp_seconds 30: sun_factor climbs from 0 at day tick 0 by 1/600 a tick, so drill A,
## working at 4 kW on the 10 kW panel, gets 10 * (k / 600) / 4 = k / 240 of its draw at day tick k:
## 0.2 at 48, 0.25 at 60, 0.35 at 84.
const DAWN_FROM: int = 48
const DAWN_QUARTER: int = 60
const DAWN_TO: int = 84
## Pole P on open ground east of the lander: its cell centre is (20.5, 10.5), so with supply_radius 6
## its reach runs x 14.5..26.5 and z 4.5..16.5. A smelter at (22, 11) has its nearest cell (22, 11)
## 4 + 1 = 5 from P, inside 36; one at (30, 10) has (30, 10) at 100.
const RING_POLE: Vector2i = Vector2i(20, 10)
const RING_RECT: Rect2 = Rect2(14.5, 4.5, 12.0, 12.0)
const RING_IN: Vector2i = Vector2i(22, 11)
const RING_OUT: Vector2i = Vector2i(30, 10)
## A pole ghost's spot inside P's link reach, and where the player stands for the ghosts: within
## 6 m of each ghost's middle, where the player's view still finds the ground.
const RING_GHOST_POLE: Vector2i = Vector2i(24, 14)
const RING_STAND: Vector2 = Vector2(27.0, 15.5)


func _check_power() -> void:
	var paused: bool = Game.paused
	await _check_sign_hold()
	await _check_sign_partial()
	await _check_sign_blueprint()
	await _check_sign_no_draw()
	await _check_sign_clears_top()
	await _check_reach_rings()
	await _check_pole_links()
	await _check_wash_dawn()
	await _check_power_marks_cleared()
	EventBus.build_select_requested.emit(&"")
	Game.paused = paused


## Waits until no view in `ids` is raising its build line, for at most 150 frames or 5 s, whichever
## is longer: without --fixed-fps a frame can be far shorter than the line's step.
func _wait_built(ids: Array[int]) -> void:
	var until: int = Time.get_ticks_msec() + 5000
	var f: int = 0
	while f < 150 or Time.get_ticks_msec() < until:
		f += 1
		var busy: bool = false
		for id: int in ids:
			var v: EntityView = _views.view(id)
			busy = busy or (v != null and v.is_building())
		if not busy:
			return
		await _frames(1)


## The top of every mesh that draws `v`'s machine, in world space.
func _model_top(v: EntityView) -> float:
	var top: float = -INF
	for g: GeometryInstance3D in _look_meshes(v):
		var mi: MeshInstance3D = g as MeshInstance3D
		if mi != null and mi.mesh != null:
			top = maxf(top, (mi.global_transform * mi.mesh.get_aabb()).end.y)
	return top


## Catches a sign that shows the moment power is gone rather than after the hold, one over a powered
## drill, one inside or beside its machine, and one that stays once a pole brings power.
func _check_sign_hold() -> void:
	Game.paused = true
	Game.new_game(UNPOWERED)
	await _frames(3)
	_send(Cmd.set_survival(false, false, false))
	_step_to(_noon())
	_place(&"solar_panel", POWER_SOLAR, 0)
	_place(&"power_pole", POWER_POLE_A, 0)
	var a: int = _place(&"drill", POWER_DRILL_A, 0)
	var b: int = _place(&"drill", POWER_DRILL_B, 0)
	await _wait_built([a, b])
	Game.step(HOLD_TICKS / 2)
	await _frames(2)
	var early: Array[int] = _views.signed_ids()
	Game.step(HOLD_TICKS / 2 + 5)
	await _frames(2)
	var later: Array[int] = _views.signed_ids()
	var va: EntityView = _views.view(a)
	var vb: EntityView = _views.view(b)
	_check("after half the hold neither drill has a sign; after the hold the unpowered drill has one and the powered one none",
		a != 0 and b != 0 and early.is_empty() and later.size() == 1 and later[0] == b and va.satisfaction == 1.0 and vb.satisfaction == 0.0,
		"signs at 10 ticks %s, at 25 ticks %s (drills %d, %d); satisfaction %.2f and %.2f" % [str(early), str(later), a, b, va.satisfaction, vb.satisfaction])
	var signs: MultiMeshInstance3D = _views.signs()
	var at: Vector3 = Looks.sign_point(signs, 0) if Looks.sign_count(signs) == 1 else Vector3.INF
	var top: float = _model_top(vb)
	_check("the sign stands over the middle of the drill, above every part of its model",
		at.is_finite() and Vector2(at.x, at.z).distance_to(POWER_DRILL_B_CENTRE) < EPS and at.y > top,
		"%d signs, at %s; drill centre %s, model top %.2f" % [Looks.sign_count(signs), str(at), str(POWER_DRILL_B_CENTRE), top])
	var pole: int = _place(&"power_pole", POWER_POLE_B, 0)
	Game.step(1)
	await _frames(2)
	_check("a pole placed in reach takes the sign away at the next tick and frees the signs node",
		pole != 0 and _views.signed_ids().is_empty() and _views.signs() == null and vb.satisfaction > 0.0,
		"pole %d, signs %s, node %s, satisfaction %.2f" % [pole, str(_views.signed_ids()), str(_views.signs()), vb.satisfaction])


## Catches a sign over a machine that gets some power but not all: at dawn drill A gets 0.2 to 0.35
## of its draw for 36 ticks, nearly twice the hold.
func _check_sign_partial() -> void:
	Game.paused = true
	Game.new_game(UNPOWERED)
	await _frames(3)
	var sim: Sim = Game.sim
	_send(Cmd.set_survival(false, false, false))
	_place(&"solar_panel", POWER_SOLAR, 0)
	_place(&"power_pole", POWER_POLE_A, 0)
	var a: int = _place(&"drill", POWER_DRILL_A, 0)
	await _wait_built([a])
	var start: int = int(sim.time_of_day()["day_tick"])
	Game.step(DAWN_FROM - start)
	var shown: int = 0
	var quarter: float = -1.0
	var lowest: float = 1.0
	var highest: float = 0.0
	var v: EntityView = _views.view(a)
	for k: int in range(DAWN_FROM, DAWN_TO + 1):
		await _frames(1)
		if v.no_power or not _views.signed_ids().is_empty():
			shown += 1
		lowest = minf(lowest, v.satisfaction)
		highest = maxf(highest, v.satisfaction)
		if int(sim.time_of_day()["day_tick"]) == DAWN_QUARTER:
			quarter = v.satisfaction
		Game.step(1)
	_check("a drill at dawn on 0.2 to 0.35 of its draw for 36 ticks shows no sign, 0.25 at day tick 60",
		start == 0 and shown == 0 and absf(quarter - 0.25) <= 0.005 and lowest >= 0.19 and highest <= 0.36,
		"started at day tick %d; signed on %d ticks; satisfaction %.3f at tick 60, %.3f to %.3f" % [start, shown, quarter, lowest, highest])


## Catches a sign over a blueprint: an assembler (8 kW, not in the kit, so it stays a blueprint)
## with no pole near, for twice the hold.
func _check_sign_blueprint() -> void:
	Game.paused = true
	Game.new_game({"all_unlocked": true})
	await _frames(3)
	var sim: Sim = Game.sim
	var bp: int = _place(&"assembler", Vector2i(20, -14), 0)
	Game.step(HOLD_TICKS * 2)
	await _frames(3)
	var v: EntityView = _views.view(bp)
	_check("an assembler blueprint with no pole near has no sign after twice the hold",
		bp != 0 and not bool(sim.entity(bp).get("built", true)) and v != null and not v.no_power and _views.signed_ids().is_empty() and _views.signs() == null,
		"blueprint %d, built %s, signs %s" % [bp, str(sim.entity(bp).get("built", "none")), str(_views.signed_ids())])


## Catches a sign over a machine that draws nothing: at midnight a solar panel, a pole and a smelter
## share a network that makes nothing, so all three read satisfaction 0, and only the smelter, which
## draws 6 kW, may have a sign. The solar panel's nearest cell (19, -15) is 4 + 1 = 5 from the pole
## at (21, -14), the smelter's (23, -14) is 4 from it, both inside 36.
func _check_sign_no_draw() -> void:
	Game.paused = true
	Game.new_game(UNPOWERED)
	await _frames(3)
	var sim: Sim = Game.sim
	_send(Cmd.set_survival(false, false, false))
	_step_to(_midnight())
	var solar: int = _place(&"solar_panel", Vector2i(18, -16), 0)
	var pole: int = _place(&"power_pole", Vector2i(21, -14), 0)
	var smelter: int = _place(&"smelter", Vector2i(23, -14), 0)
	await _wait_built([solar, pole, smelter])
	await _power_hour(_midnight())
	var signed: Array[int] = _views.signed_ids()
	var sats: Array[float] = [sim.satisfaction(solar), sim.satisfaction(pole), sim.satisfaction(smelter)]
	_check("at midnight on a network that makes nothing the smelter has a sign and the solar panel and the pole, which draw nothing, have none",
		solar != 0 and pole != 0 and smelter != 0 and signed.size() == 1 and signed[0] == smelter,
		"signs %s (solar %d, pole %d, smelter %d); satisfaction %s" % [str(signed), solar, pole, smelter, str(sats)])


## The machine that draws power with the tallest model the build disc allows, drills aside.
func _tallest_drawing(sim: Sim) -> StringName:
	var tall: StringName = &""
	var tall_h: float = 0.0
	for id: StringName in sim.data.machines:
		var def: GameData.MachineDef = sim.data.machines[id]
		var h: float = float(Placement.info(id)["height"])
		if def.power_kw > 0.0 and def.requires_stage == &"" and def.area == &"build" and def.kind != &"drill" and h > tall_h:
			tall = id
			tall_h = h
	return tall


## Catches a disc that covers the top of its own machine on screen. The tallest machine that draws
## power, unpowered, is seen from the sheet's spot, 3.1 m from its middle with the eye 3.3 m under
## its top, and from a camera level with its top 12 m off. In each the lowest row of the sign, its
## plate drawn white, must lie above the highest row of the machine, each found by hiding it.
func _check_sign_clears_top() -> void:
	Game.paused = true
	Game.new_game(UNPOWERED)
	await _frames(3)
	var sim: Sim = Game.sim
	_send(Cmd.set_survival(false, false, false))
	_step_to(_noon())
	var tall: StringName = _tallest_drawing(sim)
	var def: GameData.MachineDef = sim.data.machine(tall)
	var id: int = _place(tall, SIGN_TALL, 0)
	await _wait_built([id])
	await _power_hour(_noon())
	var ui: Node = _world.get_node(^"UI")
	ui.set(&"visible", false)
	var mid: Vector3 = Vector3(float(SIGN_TALL.x) + float(def.size.x) * 0.5, 0.0, float(SIGN_TALL.y) + float(def.size.y) * 0.5)
	var spot: Vector4 = Looks.sign_spot(def, tall, 0)
	var top_y: float = spot.x - Looks.SIGN_GAP
	Looks.sign_material().set_shader_parameter(&"plate", Color.WHITE)
	Looks.sign_material().set_shader_parameter(&"plate_alpha", 1.0)
	# The lit glyph blooms past the disc's edge, more or less with the blink, and stars twinkle
	# beside the machine between grabs; the disc is measured against a plain backdrop.
	var env: Environment = (_world.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
	var glow_was: bool = env.glow_enabled
	var background_was: Environment.BGMode = env.background_mode
	var backdrop_was: Color = env.background_color
	env.glow_enabled = false
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.5, 0.5, 0.5)
	Looks.sign_material().set_shader_parameter(&"hold_lit", 1.0)
	await _stand(mid.x + 0.8, mid.z + float(def.size.y) * 0.5 + 2.0)
	await _aim(mid + Vector3.UP * spot.x)
	var below: Vector2i = await _sign_rows(id, _player.get_camera() as Camera3D, mid + Vector3.UP * top_y)
	var level_cam: Camera3D = Camera3D.new()
	level_cam.fov = (_player.get_camera() as Camera3D).fov
	_world.add_child(level_cam)
	var eye: Vector3 = Vector3(mid.x, top_y, mid.z + 12.0)
	level_cam.global_transform = Transform3D(Basis.IDENTITY, eye).looking_at(Vector3(mid.x, top_y, mid.z), Vector3.UP)
	level_cam.make_current()
	var level: Vector2i = await _sign_rows(id, level_cam, mid + Vector3.UP * top_y)
	(_player.get_camera() as Camera3D).make_current()
	level_cam.queue_free()
	Looks.sign_material().set_shader_parameter(&"plate", null)
	Looks.sign_material().set_shader_parameter(&"plate_alpha", null)
	Looks.sign_material().set_shader_parameter(&"hold_lit", null)
	env.glow_enabled = glow_was
	env.background_mode = background_was
	env.background_color = backdrop_was
	ui.set(&"visible", true)
	_check("the sign over the %s sits wholly above its top on screen, from below and from level" % tall,
		id != 0 and below.x >= 0 and below.y >= 0 and below.x < below.y and level.x >= 0 and level.y >= 0 and level.x < level.y,
		"from below: sign's lowest row %d, machine's highest %d; from level: %d and %d (rows down from the top)" % [below.x, below.y, level.x, level.y])


## x, the lowest row the signs draw on; y, the highest row the view of `id` draws on: each the rows
## that change when it alone is shown over the bare frame, by more than 0.3 across red, green and
## blue for the sign and 0.1 for the machine, within 80 px either side of where `cam` sees `at`.
## The sign is found with the machine hidden, so the machine's lit parts, which change with time
## through supply_light, do not count; the machine's effects stay hidden throughout, since the sign
## stands on the model's top (Placement.info's height leaves them aside). -1 when none do.
func _sign_rows(id: int, cam: Camera3D, at: Vector3) -> Vector2i:
	var signs: MultiMeshInstance3D = _views.signs()
	var view: EntityView = _views.view(id)
	if signs == null or view == null or view.model == null:
		return Vector2i(-1, -1)
	var fx: Node3D = view.model.get_node_or_null(^"Fx") as Node3D
	var fx_was: bool = fx != null and fx.visible
	if fx != null:
		fx.visible = false
	view.visible = false
	await _frames(6)
	var sign_only: Image = await _grab()
	signs.visible = false
	await _frames(4)
	var bare: Image = await _grab()
	view.visible = true
	await _frames(4)
	var machine_only: Image = await _grab()
	signs.visible = true
	if fx != null:
		fx.visible = fx_was
	var k: float = float(bare.get_width()) / get_viewport().get_visible_rect().size.x
	var mid_x: int = roundi(cam.unproject_position(at).x * k)
	var sign_low: int = -1
	var top: int = -1
	for y: int in range(bare.get_height()):
		for x: int in range(maxi(0, mid_x - 80), mini(bare.get_width(), mid_x + 81)):
			if _changed(sign_only.get_pixel(x, y), bare.get_pixel(x, y), 0.3):
				sign_low = y
			if top < 0 and _changed(machine_only.get_pixel(x, y), bare.get_pixel(x, y), 0.1):
				top = y
	return Vector2i(sign_low, top)


func _changed(a: Color, b: Color, by: float) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > by


## Where the line runs across the scan from `from` toward `to` in the change mask between `a` and
## `b`: the middle of the first run of pixels whose red, green and blue differ by more than 0.15 in
## all (the wash inside a ring changes the ground by under 0.06). Vector2.INF when none does.
func _band_middle(a: Image, b: Image, from: Vector2i, to: Vector2i) -> Vector2:
	var steps: int = maxi(absi(to.x - from.x), absi(to.y - from.y))
	var first: int = -1
	var last: int = -1
	for i: int in range(steps + 1):
		var p: Vector2i = from + (to - from) * i / steps
		var ca: Color = a.get_pixelv(p)
		var cb: Color = b.get_pixelv(p)
		var strong: bool = absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b) > 0.15
		if strong and first < 0:
			first = i
		if first >= 0:
			if not strong:
				break
			last = i
	if first < 0:
		return Vector2.INF
	var mid: float = float(first + last) * 0.5
	return Vector2(from) + Vector2(to - from) * mid / float(steps)


## Catches a ring drawn at the link radius, from the origin cell's corner, or as a diameter; rings
## for a hand with no power role; a pole ghost without its own ring; and a ghost sign that ignores
## Sim.power_at.
func _check_reach_rings() -> void:
	Game.paused = true
	Game.new_game(FREE)
	await _frames(3)
	var sim: Sim = Game.sim
	_send(Cmd.set_survival(false, false, false))
	_step_to(_noon())
	var pole: int = _place(&"power_pole", RING_POLE, 0)
	var ui: Node = _world.get_node(^"UI")
	ui.set(&"visible", false)
	await _stand(RING_STAND.x, RING_STAND.y + 8.0)
	_player.set_look(0.0, 1.2)
	EventBus.build_select_requested.emit(&"power_pole")
	await _frames(4)
	var only_built: bool = _build.rings != null and _build.ring_ids.size() == 1 and _build.ring_ids[0] == pole and not _build.ghost_ring \
		and (_build.ghost == null or not _build.ghost.visible)
	var shown: String = "rings for %s, ghost ring %s" % [str(_build.ring_ids), str(_build.ghost_ring)]
	var lift: float = sim.height_at(RING_POLE) + Looks.RING_LIFT
	var centre: Vector3 = Vector3(RING_RECT.get_center().x, lift, RING_RECT.get_center().y)
	_top.projection = Camera3D.PROJECTION_ORTHOGONAL
	_top.size = 16.0
	_top.global_transform = Transform3D(Basis.IDENTITY, centre + Vector3.UP * 40.0).looking_at(centre, Vector3.FORWARD)
	_top.make_current()
	await _frames(6)
	var with_ring: Image = await _grab()
	EventBus.build_select_requested.emit(&"")
	await _frames(6)
	var bare: Image = await _grab()
	var size: Vector2i = Vector2i(with_ring.get_width(), with_ring.get_height())
	# unproject_position works in the viewport's own size, the grab in the window's.
	var k: float = float(size.x) / get_viewport().get_visible_rect().size.x
	var c: Vector2 = _top.unproject_position(centre) * k
	var row: int = roundi(c.y)
	var col: int = roundi(c.x)
	var found: Array[Vector2] = [_band_middle(with_ring, bare, Vector2i(0, row), Vector2i(col, row)),
		_band_middle(with_ring, bare, Vector2i(size.x - 1, row), Vector2i(col, row)),
		_band_middle(with_ring, bare, Vector2i(col, 0), Vector2i(col, row)),
		_band_middle(with_ring, bare, Vector2i(col, size.y - 1), Vector2i(col, row))]
	var want: Array[Vector2] = [_top.unproject_position(Vector3(RING_RECT.position.x, lift, centre.z)) * k,
		_top.unproject_position(Vector3(RING_RECT.end.x, lift, centre.z)) * k,
		_top.unproject_position(Vector3(centre.x, lift, RING_RECT.position.y)) * k,
		_top.unproject_position(Vector3(centre.x, lift, RING_RECT.end.y)) * k]
	var off: float = 0.0
	for i: int in range(4):
		off = maxf(off, found[i].distance_to(want[i]) if found[i].is_finite() else INF)
	(_player.get_camera() as Camera3D).make_current()
	_check("with a pole in hand the built pole's reach is drawn on the ground as the circle through x 14.5 and 26.5, z 4.5 and 16.5, to 2 px",
		only_built and off <= 2.0, "%s; edges at %s, want %s (px), %.1f px off" % [shown, str(found), str(want), off])

	await _stand(RING_STAND.x, RING_STAND.y)
	var rows: Array[String] = []
	for def_id: StringName in [&"power_pole", &"smelter", &"belt", &"crate"]:
		EventBus.build_select_requested.emit(def_id)
		await _aim_footprint(def_id, RING_GHOST_POLE, 0)
		await _frames(3)
		rows.append("%s: %s %s ghost %s" % [def_id, str(_build.rings != null), str(_build.ring_ids), str(_build.ghost_ring)])
	var want_rows: Array[String] = ["power_pole: true [%d] ghost true" % pole, "smelter: true [%d] ghost false" % pole,
		"belt: false [] ghost false", "crate: false [] ghost false"]
	_check("rings show for a pole ghost, with its own, and a smelter ghost, and not for a belt or a crate ghost", rows == want_rows, str(rows))

	EventBus.build_select_requested.emit(&"smelter")
	await _aim_footprint(&"smelter", RING_IN, 0)
	await _frames(3)
	var in_net: int = sim.power_at(&"smelter", _build.ghost_origin, _build.hand_rotation)
	var in_sign: bool = _build.ghost_sign != null
	var in_at: Vector2i = _build.ghost_origin
	await _aim_footprint(&"smelter", RING_OUT, 0)
	await _frames(3)
	var out_net: int = sim.power_at(&"smelter", _build.ghost_origin, _build.hand_rotation)
	var out_sign: MultiMeshInstance3D = _build.ghost_sign
	var out_at: Vector3 = Looks.sign_point(out_sign, 0) if Looks.sign_count(out_sign) == 1 else Vector3.INF
	var ghost_top: float = -INF
	for n: Node in _build.ghost.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh != null:
			ghost_top = maxf(ghost_top, (mi.global_transform * mi.mesh.get_aabb()).end.y)
	_check("a smelter ghost in P's reach has no sign; out of it, where Sim.power_at gives 0, it has one over its middle",
		in_at == RING_IN and in_net == pole and not in_sign and _build.ghost_origin == RING_OUT and out_net == 0 and out_at.is_finite()
		and Vector2(out_at.x, out_at.z).distance_to(Vector2(31.0, 11.0)) < EPS and out_at.y > ghost_top,
		"at %s network %d, sign %s; at %s network %d, sign at %s over a ghost top of %.2f" % [str(in_at), in_net, str(in_sign), str(_build.ghost_origin), out_net, str(out_at), ghost_top])
	EventBus.build_select_requested.emit(&"")
	await _frames(2)
	_check("an empty hand takes the rings and the ghost sign away", _build.rings == null and _build.ghost_sign == null, "rings %s, sign %s" % [str(_build.rings), str(_build.ghost_sign)])
	ui.set(&"visible", true)


## Catches a wash that tints the ground inside a ring far more at dawn, when the ground is dark,
## than at noon: the frame of the walk's goal 3, a pole ghost on the iron deposit, at WASH_DAWN and
## at noon, each against the same frame with the rings hidden.
func _check_wash_dawn() -> void:
	Game.paused = true
	Game.new_game(UNPOWERED)
	await _frames(3)
	var sim: Sim = Game.sim
	_send(Cmd.set_survival(false, false, false))
	var pole: int = _place(&"power_pole", WASH_POLE, 0)
	var ui: Node = _world.get_node(^"UI")
	ui.set(&"visible", false)
	EventBus.build_select_requested.emit(&"power_pole")
	var shifts: Array[Vector2] = []
	for tick: int in [WASH_DAWN, _noon()]:
		_step_to(tick)
		await _stand(WASH_STAND.x, WASH_STAND.y)
		await _aim_footprint(&"power_pole", WASH_GHOST, 0)
		await _frames(6)
		var ring: Array = Looks.ring_of(sim, sim.data.machine(&"power_pole"), WASH_GHOST, 0)
		var reach: Vector3 = ring[1]
		shifts.append(await _wash_shift(ring[0], reach.x))
	EventBus.build_select_requested.emit(&"")
	ui.set(&"visible", true)
	_check("inside a pole ghost's ring on the dark iron ground the wash moves the ground's colour by under %.3f at dawn and at noon, and no more at dawn" % WASH_MAX_SHIFT,
		pole != 0 and shifts[0].y >= 40.0 and shifts[1].y >= 40.0 and shifts[0].x < WASH_MAX_SHIFT and shifts[1].x < WASH_MAX_SHIFT and shifts[0].x <= shifts[1].x,
		"mean shift at day tick %d %.4f over %d points; at noon %.4f over %d" % [WASH_DAWN, shifts[0].x, int(shifts[0].y), shifts[1].x, int(shifts[1].y)])


## x, the mean change across red, green and blue (0 to 1) that the rings make to the ground the
## camera sees inside the ring round `centre` of radius `r`, from 1 m out to 1.5 m short of the
## edge, against the same frame with the rings hidden; y, how many points it read.
func _wash_shift(centre: Vector3, r: float) -> Vector2:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var with_rings: Image = await _grab()
	_build.rings.visible = false
	await _frames(3)
	var bare: Image = await _grab()
	_build.rings.visible = true
	var k: float = float(with_rings.get_width()) / get_viewport().get_visible_rect().size.x
	var sum: float = 0.0
	var n: int = 0
	var radius: float = 1.0
	while radius <= r - 1.5:
		for a: int in range(36):
			var turn: float = TAU * float(a) / 36.0
			var p: Vector3 = centre + Vector3(cos(turn), 0.0, sin(turn)) * radius
			p.y = _ground(p.x, p.z)
			if cam.is_position_behind(p):
				continue
			var s: Vector2 = cam.unproject_position(p) * k
			if s.x < 0.0 or s.y < 0.0 or s.x >= float(with_rings.get_width()) or s.y >= float(with_rings.get_height()):
				continue
			var c1: Color = with_rings.get_pixel(int(s.x), int(s.y))
			var c2: Color = bare.get_pixel(int(s.x), int(s.y))
			sum += (absf(c1.r - c2.r) + absf(c1.g - c2.g) + absf(c1.b - c2.b)) / 3.0
			n += 1
		radius += 0.5
	return Vector2(sum / float(maxi(n, 1)), float(n))


## Catches a link drawn between poles that do not link or missing between two that do, a ghost line
## that does not follow Sim.pole_links_at, line ends off the poles' centres, links not read again
## when a pole is built, and lines for a hand that holds no pole.
func _check_pole_links() -> void:
	Game.paused = true
	Game.new_game(FREE)
	await _frames(3)
	var sim: Sim = Game.sim
	_send(Cmd.set_survival(false, false, false))
	_step_to(_noon())
	var a: int = _place(&"power_pole", LINK_A, 0)
	var b: int = _place(&"power_pole", LINK_B, 0)
	var c: int = _place(&"power_pole", LINK_C, 0)
	Game.step(1)
	await _frames(2)
	var ui: Node = _world.get_node(^"UI")
	ui.set(&"visible", false)
	await _stand(LINK_STAND.x, LINK_STAND.y)
	EventBus.build_select_requested.emit(&"power_pole")
	await _aim_footprint(&"power_pole", LINK_GHOST_IN, 0)
	await _frames(3)
	var pairs: Array[Vector2i] = _build.link_pairs.duplicate()
	var in_at: Vector2i = _build.ghost_origin
	var in_to: Array[int] = _build.ghost_links.duplicate()
	var in_want: Array[int] = sim.pole_links_at(&"power_pole", LINK_GHOST_IN, 0)
	var in_count: int = Looks.link_count(_build.links)
	await _aim_footprint(&"power_pole", LINK_GHOST_OUT, 0)
	await _frames(3)
	var out_at: Vector2i = _build.ghost_origin
	var out_to: Array[int] = _build.ghost_links.duplicate()
	var out_want: Array[int] = sim.pole_links_at(&"power_pole", LINK_GHOST_OUT, 0)
	var out_count: int = Looks.link_count(_build.links)
	_check("a line joins two poles 12 cells apart and none joins two 13 apart",
		pairs.size() == 1 and pairs[0] == Vector2i(a, b) and sim.pole_links() == pairs and in_count == 2,
		"poles %d, %d, %d; drawn %s, Sim.pole_links %s; %d lines with the ghost's" % [a, b, c, str(pairs), str(sim.pole_links()), in_count])
	_check("the ghost's line runs to the pole Sim.pole_links_at names 12 cells off and is gone one cell farther",
		in_at == LINK_GHOST_IN and in_want.size() == 1 and in_want[0] == a and in_to == in_want and out_at == LINK_GHOST_OUT and out_want.is_empty() and out_to.is_empty() and out_count == 1,
		"at %s lines to %s, Sim says %s; at %s lines to %s, Sim says %s, %d lines" % [str(in_at), str(in_to), str(in_want), str(out_at), str(out_to), str(out_want), out_count])

	_player.set_look(0.0, 1.2)
	await _frames(3)
	var ghost_free: bool = _build.ghost_links.is_empty() and Looks.link_count(_build.links) == 1
	var lift: float = sim.height_at(LINK_A) + Looks.RING_LIFT
	var from: Vector3 = Vector3(float(LINK_A.x) + 0.5, lift, float(LINK_A.y) + 0.5)
	var to: Vector3 = Vector3(float(LINK_B.x) + 0.5, lift, float(LINK_B.y) + 0.5)
	var mid: Vector3 = (from + to) * 0.5
	_top.projection = Camera3D.PROJECTION_ORTHOGONAL
	_top.size = 16.0
	_top.global_transform = Transform3D(Basis.IDENTITY, mid + Vector3.UP * 40.0).looking_at(mid, Vector3.FORWARD)
	_top.make_current()
	for id: int in [a, b]:
		_views.view(id).visible = false
	await _frames(6)
	var with_links: Image = await _grab()
	_build.links.visible = false
	await _frames(4)
	var bare: Image = await _grab()
	_build.links.visible = true
	for id: int in [a, b]:
		_views.view(id).visible = true
	var k: float = float(with_links.get_width()) / get_viewport().get_visible_rect().size.x
	var want_a: Vector2 = _top.unproject_position(from) * k
	var want_b: Vector2 = _top.unproject_position(to) * k
	var row: int = roundi(want_a.y)
	var first: int = -1
	var last: int = -1
	for x: int in range(with_links.get_width()):
		if _changed(with_links.get_pixel(x, row), bare.get_pixel(x, row), 0.15):
			if first < 0:
				first = x
			last = x
	(_player.get_camera() as Camera3D).make_current()
	var off: float = maxf(absf(float(first) - want_a.x), absf(float(last + 1) - want_b.x)) if first >= 0 else INF
	_check("from the top the link's line runs from one pole's centre to the other's, to 1 px",
		off <= 1.0 and ghost_free, "line from x %d to %d on row %d, centres at %.1f and %.1f (px), %.2f px off; ghost lines while looking up %s" % [first, last + 1, row, want_a.x, want_b.x, off, str(not ghost_free)])

	var d: int = _place(&"power_pole", LINK_GHOST_IN, 0)
	Game.step(1)
	await _frames(3)
	var after: Array[Vector2i] = _build.link_pairs.duplicate()
	_check("a pole built while a pole is in hand gets its line to the pole it links to at once",
		d != 0 and after == [Vector2i(a, b), Vector2i(a, d)] and after == sim.pole_links(), "pole %d; drawn %s, Sim.pole_links %s" % [d, str(after), str(sim.pole_links())])

	# At LINK_GHOST_OUT a pole ghost links only to D, one cell off; the built links are A-B and A-D.
	var rows: Array[String] = []
	for def_id: StringName in [&"power_pole", &"smelter", &"belt"]:
		EventBus.build_select_requested.emit(def_id)
		await _aim_footprint(def_id, LINK_GHOST_OUT, 0)
		await _frames(3)
		rows.append("%s: %d lines" % [def_id, Looks.link_count(_build.links)])
	EventBus.build_select_requested.emit(&"")
	await _frames(2)
	rows.append("empty hand: %d lines, node %s" % [Looks.link_count(_build.links), str(_build.links != null)])
	_check("lines show only while a pole is in hand, and an empty hand takes them away",
		rows == ["power_pole: 3 lines", "smelter: 0 lines", "belt: 0 lines", "empty hand: 0 lines, node false"], str(rows))
	ui.set(&"visible", true)


## Catches signs or rings of the old game left after a new one.
func _check_power_marks_cleared() -> void:
	Game.paused = true
	Game.new_game(UNPOWERED)
	await _frames(3)
	_send(Cmd.set_survival(false, false, false))
	_place(&"power_pole", POWER_POLE_A, 0)
	_place(&"power_pole", POWER_POLE_B, 0)
	var b: int = _place(&"drill", POWER_DRILL_B, 0)
	await _wait_built([b])
	await _power_hour(int(Game.sim.time_of_day()["day_tick"]))
	await _stand(-40.0, -10.0)
	_player.set_look(0.0, 1.2)
	EventBus.build_select_requested.emit(&"power_pole")
	await _frames(4)
	var had: bool = _views.signs() != null and _build.rings != null and _build.links != null
	var orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	Game.new_game(UNPOWERED)
	var at_once: bool = _build.rings == null and _build.links == null and _build.ghost_sign == null and _build.link_pairs.is_empty()
	await _frames(5)
	var left: int = 0
	for n: String in [String(Looks.SIGNS), String(Looks.RINGS), String(Looks.LINKS), "GhostSign"]:
		left += get_tree().root.find_children(n, "", true, false).size()
	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_check("a new game, the pole still in hand, drops the old rings and links at once and leaves no sign, ring or link node and no orphan behind",
		had and at_once and left == 0 and _views.signs() == null and _build.rings == null and _build.links == null and orphans_after <= orphans,
		"before: signs, rings and links %s; dropped at once %s; after: %d nodes, rings %s, links %s, orphans %d (was %d)" % [str(had), str(at_once), left, str(_build.ring_ids), str(_build.link_pairs), orphans_after, orphans])
	EventBus.build_select_requested.emit(&"")


## The sheet's places. A smelter with no pole for the sign at 3 to 60 m, seen from the south along
## x 17; the tallest machine that draws power; a block of 20 unpowered machines for the night crowd;
## a small powered base west of the lander for the rings; poles on the ice shelf and on the pond's
## north rim.
const SIGN_SMELTER: Vector2i = Vector2i(16, -14)
const SIGN_TALL: Vector2i = Vector2i(30, -16)
const CROWD_FROM: Vector2i = Vector2i(-26, -58)
const CROWD_DEFS: Array[StringName] = [&"smelter", &"assembler", &"lab", &"regolith_oven", &"air_sampler"]
## The ring base, seen looking north from BASE_STAND: the ghost pole 6 m ahead links to P1 (25 + 16
## = 41), P1 to P2 (100 + 16) and to P3 (100); the solar panel's nearest cell (-17, -11) is 9 + 25
## = 34 from P1, so by day the panel runs the base and at night every machine on it goes dark.
const BASE_POLES: Array[Vector2i] = [Vector2i(-14, -6), Vector2i(-4, -10), Vector2i(-14, -16)]
const BASE_MACHINES: Array = [[&"smelter", Vector2i(-12, -11)], [&"assembler", Vector2i(-7, -9)], [&"solar_panel", Vector2i(-18, -12)], [&"lab", Vector2i(-20, -6)]]
const BASE_GHOST_POLE: Vector2i = Vector2i(-9, -2)
const BASE_STAND: Vector2 = Vector2(-8.5, 4.0)
## East of the ice deposit (x 410 to 429) and its dressing, on the shelf: the ghost 5 m ahead of
## the stand links to the second pole (16 + 16 = 32, under 144), and both poles stand clear of it.
const FROST_POLES: Array[Vector2i] = [Vector2i(440, -170), Vector2i(446, -164)]
const FROST_GHOST: Vector2i = Vector2i(450, -160)
const FROST_STAND: Vector2 = Vector2(455.5, -158.5)
const POND_POLE: Vector2i = Vector2i(-7, 42)
## The links tiles: a chain of three poles east of the lander, 8 and 6 cells apart (100 squared)
## so each links the next and not the one after (400); a smelter on cells x 52..53, z -7..-6 over
## the second link's line; the ghost of a fourth pole 100 from the last, seen from 6 m east, so the
## chain runs away to the right.
const CHAIN_POLES: Array[Vector2i] = [Vector2i(40, -16), Vector2i(48, -10), Vector2i(56, -4)]
const CHAIN_SMELTER: Vector2i = Vector2i(52, -7)
const CHAIN_GHOST: Vector2i = Vector2i(64, 2)
const CHAIN_STAND: Vector2 = Vector2(70.5, 2.5)
## Three poles east of the lander along z 10: A to B is 12 cells, 144 squared, which links under
## link_radius 12; B to C is 13, 169, which does not. A ghost at (20, 22) is 144 from A and
## farther from the others; at (20, 23) it is 169 from A. Pole D is later built at (20, 22). The
## stand is 5 m south of both ghost cells.
const LINK_A: Vector2i = Vector2i(20, 10)
const LINK_B: Vector2i = Vector2i(32, 10)
const LINK_C: Vector2i = Vector2i(45, 10)
const LINK_GHOST_IN: Vector2i = Vector2i(20, 22)
const LINK_GHOST_OUT: Vector2i = Vector2i(20, 23)
const LINK_STAND: Vector2 = Vector2(20.5, 27.5)
## The walk's goal 3 frame: pole P3 of ONBOARD_LINE built, the ghost of P4 in hand, seen from where
## the walk stands to place it. Day tick 360 is 18 s into the 30 s dawn ramp, about when the walk
## gets there.
const WASH_POLE: Vector2i = Vector2i(-27, -11)
const WASH_GHOST: Vector2i = Vector2i(-36, -11)
const WASH_STAND: Vector2 = Vector2(-32.5, -6.5)
const WASH_DAWN: int = 360
## Mean change across red, green and blue, 0 to 1, that the wash may make to the ground inside a
## ring at dawn and at noon.
const WASH_MAX_SHIFT: float = 0.02
## The sheet's tiles in order; wash_dawn_before is the dawn frame under the unshaded wash of round 3,
## kept from that run.
const POWER_TILES: Array[String] = ["sign_3m", "sign_5m", "sign_30m", "sign_60m", "sign_night_lamp", "sign_tall_sky", "sign_tall_level",
	"night_base", "rings_day", "rings_night", "ghost_out", "ghost_in", "rings_frost", "rings_pond", "links_day", "links_night",
	"links_above", "wash_dawn_before", "wash_dawn", "wash_noon", "ring_tints"]


## Saves shots/power/<tile>.png for each of POWER_TILES and shots/power_sheet.png from them.
func _power_shots() -> void:
	var dir: String = ProjectSettings.globalize_path(SHOT_DIR) + "power/"
	DirAccess.make_dir_recursive_absolute(dir)
	var ui: Node = _world.get_node(^"UI")
	ui.set(&"visible", false)
	var lamp: Light3D = _player.get_node(^"Head/Camera3D/Lamp") as Light3D
	var lamp_was: bool = lamp.visible
	Looks.sign_material().set_shader_parameter(&"hold_lit", 1.0)
	(_player.get_camera() as Camera3D).make_current()
	Game.paused = true
	Game.new_game(UNPOWERED)
	await _frames(3)
	var sim: Sim = Game.sim
	_send(Cmd.set_survival(false, false, false))
	_step_to(_noon())
	var tall: StringName = _tallest_drawing(sim)
	var tall_h: float = float(Placement.info(tall)["height"])
	var ids: Array[int] = [_place(&"smelter", SIGN_SMELTER, 0), _place(tall, SIGN_TALL, 0)]
	for i: int in range(20):
		ids.append(_place(CROWD_DEFS[i % CROWD_DEFS.size()], CROWD_FROM + Vector2i((i % 5) * 5, (i / 5) * 5), 0))
	for cell: Vector2i in BASE_POLES:
		ids.append(_place(&"power_pole", cell, 0))
	for m: Variant in BASE_MACHINES:
		var row: Array = m
		ids.append(_place(StringName(row[0]), row[1], 0))
	for cell: Vector2i in FROST_POLES:
		ids.append(_place(&"power_pole", cell, 0))
	ids.append(_place(&"power_pole", POND_POLE, 0))
	ids.append(_place(&"power_pole", RING_POLE, 0))
	ids.append(_place(&"power_pole", WASH_POLE, 0))
	for cell: Vector2i in CHAIN_POLES:
		ids.append(_place(&"power_pole", cell, 0))
	ids.append(_place(&"smelter", CHAIN_SMELTER, 0))
	print("power sheet: tallest machine that draws power %s (%.2f m); placed %d of %d, the chain and its smelter %s" % [tall, tall_h, ids.size() - ids.count(0), ids.size(), str(ids.slice(ids.size() - 4))])
	await _wait_built(ids)
	await _power_hour(_noon())
	print("power sheet: %d signs" % Looks.sign_count(_views.signs()))
	var tiles: Array[Image] = []

	var mid: Vector3 = Vector3(float(SIGN_SMELTER.x) + 1.0, 0.0, float(SIGN_SMELTER.y) + 1.0)
	var sign_y: float = Looks.sign_spot(sim.data.machine(&"smelter"), &"smelter", 0).x
	for metres: float in [3.0, 5.0, 30.0, 60.0]:
		await _stand(mid.x + 0.6, mid.z + metres)
		await _aim(Vector3(mid.x, sign_y * (0.75 if metres < 10.0 else 0.6), mid.z))
		tiles.append(await _power_tile(dir, "sign_%dm" % int(metres)))
	await _power_hour(_midnight())
	lamp.visible = true
	await _stand(mid.x + 1.5, mid.z + 8.0)
	await _aim(Vector3(mid.x, sign_y * 0.6, mid.z))
	tiles.append(await _power_tile(dir, "sign_night_lamp"))
	await _power_hour(_noon())
	lamp.visible = lamp_was
	var tall_def: GameData.MachineDef = sim.data.machine(tall)
	var tall_mid: Vector3 = Vector3(float(SIGN_TALL.x) + float(tall_def.size.x) * 0.5, 0.0, float(SIGN_TALL.y) + float(tall_def.size.y) * 0.5)
	await _stand(tall_mid.x + 0.8, tall_mid.z + float(tall_def.size.y) * 0.5 + 2.0)
	await _aim(tall_mid + Vector3.UP * Looks.sign_spot(tall_def, tall, 0).x)
	tiles.append(await _power_tile(dir, "sign_tall_sky"))
	var level_cam: Camera3D = Camera3D.new()
	level_cam.fov = (_player.get_camera() as Camera3D).fov
	_world.add_child(level_cam)
	var top_y: float = Looks.sign_spot(tall_def, tall, 0).x - Looks.SIGN_GAP
	level_cam.global_transform = Transform3D(Basis.IDENTITY, Vector3(tall_mid.x, top_y, tall_mid.z + 12.0)).looking_at(Vector3(tall_mid.x, top_y, tall_mid.z), Vector3.UP)
	level_cam.make_current()
	tiles.append(await _power_tile(dir, "sign_tall_level"))
	(_player.get_camera() as Camera3D).make_current()
	level_cam.queue_free()
	await _power_hour(_midnight())
	lamp.visible = true
	var crowd_mid: Vector3 = Vector3(float(CROWD_FROM.x) + 11.0, 0.0, float(CROWD_FROM.y) + 9.0)
	await _stand(crowd_mid.x + 4.0, crowd_mid.z + 24.0)
	await _aim(crowd_mid + Vector3.UP * 1.0)
	tiles.append(await _power_tile(dir, "night_base"))
	_print_right_signs()
	lamp.visible = lamp_was
	await _power_hour(_noon())

	EventBus.build_select_requested.emit(&"power_pole")
	await _stand(BASE_STAND.x, BASE_STAND.y)
	await _aim_footprint(&"power_pole", BASE_GHOST_POLE, 0)
	tiles.append(await _power_tile(dir, "rings_day"))
	var tints: Array[Image] = [tiles[tiles.size() - 1]]
	for tint: Variant in [Color(1.0, 0.72, 0.2), Color(1.0, 0.97, 0.85), null]:
		Looks.reach_material().set_shader_parameter(&"tint", tint)
		(Looks.reach_material().next_pass as ShaderMaterial).set_shader_parameter(&"tint", tint)
		Looks.link_material().set_shader_parameter(&"tint", tint)
		if tint != null:
			await _frames(4)
			tints.append(await _grab())
	await _power_hour(_midnight())
	lamp.visible = true
	tiles.append(await _power_tile(dir, "rings_night"))
	lamp.visible = lamp_was
	await _power_hour(_noon())

	EventBus.build_select_requested.emit(&"smelter")
	await _stand(RING_STAND.x, RING_STAND.y)
	await _aim_footprint(&"smelter", RING_OUT, 0)
	tiles.append(await _power_tile(dir, "ghost_out"))
	await _aim_footprint(&"smelter", RING_IN, 0)
	tiles.append(await _power_tile(dir, "ghost_in"))

	EventBus.build_select_requested.emit(&"power_pole")
	await _stand(FROST_STAND.x, FROST_STAND.y)
	await _aim_footprint(&"power_pole", FROST_GHOST, 0)
	tiles.append(await _power_tile(dir, "rings_frost"))
	var pond: Vector3 = Vector3(float(POND_POLE.x) + 0.5, 0.0, float(POND_POLE.y) + 0.5)
	await _stand(pond.x + 7.0, pond.z - 6.0)
	await _aim(pond + Vector3(0.0, 0.0, 3.0))
	tiles.append(await _power_tile(dir, "rings_pond"))
	for hour: Array in [[_noon(), "links_day"], [_midnight(), "links_night"]]:
		await _power_hour(int(hour[0]))
		lamp.visible = str(hour[1]) == "links_night"
		await _stand(CHAIN_STAND.x, CHAIN_STAND.y)
		await _aim_footprint(&"power_pole", CHAIN_GHOST, 0)
		tiles.append(await _power_tile(dir, str(hour[1])))
		print("power sheet: %s draws %d links, pairs %s, ghost to %s" % [str(hour[1]), Looks.link_count(_build.links), str(_build.link_pairs), str(_build.ghost_links)])
	lamp.visible = lamp_was
	await _power_hour(_noon())
	for i: int in range(Looks.link_count(_build.links)):
		var ends: PackedVector3Array = Looks.link_ends(_build.links, i)
		var gap: Vector2 = _link_ground_gap(ends)
		print("power sheet: link from %s to %s over the terrain: up to %.3f m above it, up to %.3f m under it" % [str(ends[0]), str(ends[1]), gap.x, gap.y])
	var above_cam: Camera3D = Camera3D.new()
	above_cam.fov = (_player.get_camera() as Camera3D).fov
	_world.add_child(above_cam)
	var chain_mid: Vector3 = Vector3(float(CHAIN_SMELTER.x) + 1.0, sim.height_at(CHAIN_SMELTER), float(CHAIN_SMELTER.y) + 1.0)
	above_cam.global_transform = Transform3D(Basis.IDENTITY, chain_mid + Vector3(6.0, 9.0, 8.0)).looking_at(chain_mid, Vector3.UP)
	above_cam.make_current()
	tiles.append(await _power_tile(dir, "links_above"))
	(_player.get_camera() as Camera3D).make_current()
	above_cam.queue_free()
	var before: Image = Image.load_from_file(dir + "wash_dawn_before.png") if FileAccess.file_exists(dir + "wash_dawn_before.png") else null
	if before != null:
		tiles.append(before)
	for hour: Array in [[WASH_DAWN, "wash_dawn"], [_noon(), "wash_noon"]]:
		await _power_hour(int(hour[0]))
		await _stand(WASH_STAND.x, WASH_STAND.y)
		await _aim_footprint(&"power_pole", WASH_GHOST, 0)
		tiles.append(await _power_tile(dir, str(hour[1])))
	EventBus.build_select_requested.emit(&"")
	var pole_def: GameData.MachineDef = sim.data.machine(&"power_pole")
	var gap_cells: Array[Vector2i] = []
	gap_cells.append_array(BASE_POLES)
	gap_cells.append_array(FROST_POLES)
	gap_cells.append(POND_POLE)
	gap_cells.append(RING_POLE)
	for cell: Vector2i in gap_cells:
		var gap: Vector2 = _ring_ground_gap(Looks.ring_of(sim, pole_def, cell, 0))
		print("power sheet: ring of the pole at %s over the terrain: up to %.3f m above it, up to %.3f m under it" % [str(cell), gap.x, gap.y])

	var w: int = tints[0].get_width()
	var h: int = tints[0].get_height()
	var strip: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	for i: int in range(3):
		strip.blit_rect(tints[i], Rect2i(i * w / 3, 0, w / 3, h), Vector2i(i * w / 3, 0))
	print("SHOT %s err=%d" % [dir + "ring_tints.png", strip.save_png(dir + "ring_tints.png")])
	tiles.append(strip)
	Looks.sign_material().set_shader_parameter(&"hold_lit", 0.0)
	ui.set(&"visible", true)
	Game.paused = false
	_save_sheet(tiles, "power_sheet.png")


## Prints the machine under each sign right of 0.6 of the screen's width.
func _print_right_signs() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var width: float = get_viewport().get_visible_rect().size.x
	var seen: Array[String] = []
	for id: int in _views.signed_ids():
		var v: EntityView = _views.view(id)
		var at: Vector2 = cam.unproject_position(v.sign_point())
		if not cam.is_position_behind(v.sign_point()) and at.x > width * 0.6:
			seen.append("%s at %s" % [str(Game.sim.entity(id)["def"]), str(Game.sim.entity(id)["origin"])])
	print("power sheet: signs right of 0.6 of night_base's width: %s" % str(seen))


## Steps to `day_tick`, lets the views see it, then steps the sign's hold so they see that too.
func _power_hour(day_tick: int) -> void:
	_step_to(day_tick)
	await _frames(2)
	Game.step(HOLD_TICKS + 5)
	await _frames(2)


## How far a ring's line rides above the terrain at most (x) and sinks under it at most (y), in
## metres, sampled at 72 points along its edge. `ring` is a Looks.ring_of entry.
func _ring_ground_gap(ring: Array) -> Vector2:
	var centre: Vector3 = ring[0]
	var reach: Vector3 = ring[1]
	var plane_y: float = centre.y + Looks.RING_LIFT
	var above: float = 0.0
	var under: float = 0.0
	for i: int in range(72):
		var a: float = TAU * float(i) / 72.0
		var dir: Vector2 = Vector2(cos(a), sin(a))
		var x: float = centre.x + signf(dir.x) * reach.y + dir.x * reach.x
		var z: float = centre.z + signf(dir.y) * reach.z + dir.y * reach.x
		var ground: float = _terrain_y(x, z)
		if ground == INF:
			continue
		above = maxf(above, plane_y - ground)
		under = maxf(under, ground - plane_y)
	return Vector2(above, under)


## How far a link's line, `ends` as Looks.link_ends gives them, stands over the terrain at most and
## sinks under it at most, sampled every 0.25 m.
func _link_ground_gap(ends: PackedVector3Array) -> Vector2:
	var a: Vector3 = ends[0] + Vector3.UP * Looks.RING_LIFT
	var b: Vector3 = ends[1] + Vector3.UP * Looks.RING_LIFT
	var steps: int = maxi(1, ceili(a.distance_to(b) / 0.25))
	var above: float = 0.0
	var under: float = 0.0
	for i: int in range(steps + 1):
		var p: Vector3 = a.lerp(b, float(i) / float(steps))
		var ground: float = _terrain_y(p.x, p.z)
		if ground == INF:
			continue
		above = maxf(above, p.y - ground)
		under = maxf(under, ground - p.y)
	return Vector2(above, under)


func _power_tile(dir: String, tile_name: String) -> Image:
	await _frames(10)
	var img: Image = await _grab()
	print("SHOT %s err=%d" % [dir + tile_name + ".png", img.save_png(dir + tile_name + ".png")])
	return img


## Frame time with 60 unpowered smelters (six rows of ten, every 4 cells from (-24, -62)) and 12
## poles along z -38 in view, a pole in hand: the signs, rings and links shown, then hidden, three
## times each, then the links alone. Each pole links to the three either side, 30 links.
## --resolution 1920x1080 --disable-vsync, no --fixed-fps.
func _power_perf() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var ui: Node = _world.get_node(^"UI")
	ui.set(&"visible", false)
	Game.paused = true
	Game.new_game(UNPOWERED)
	await _frames(3)
	_send(Cmd.set_survival(false, false, false))
	_step_to(_noon())
	var ids: Array[int] = []
	for row: int in range(6):
		for i: int in range(10):
			ids.append(_place(&"smelter", Vector2i(-24 + 4 * i, -62 + 4 * row), 0))
	for i: int in range(12):
		ids.append(_place(&"power_pole", Vector2i(-24 + 4 * i, -38), 0))
	await _wait_built(ids)
	await _power_hour(_noon())
	await _stand(-4.5, -24.0)
	EventBus.build_select_requested.emit(&"power_pole")
	await _aim(Vector3(-4.5, 0.0, -46.0))
	await _frames(5)
	var signs: MultiMeshInstance3D = _views.signs()
	print("PERF power: %d placed, %d signs, rings for %d poles, ghost ring %s, %d links (%d between built poles)" % [ids.size() - ids.count(0), Looks.sign_count(signs), _build.ring_ids.size(), str(_build.ghost_ring), Looks.link_count(_build.links), _build.link_pairs.size()])
	var size: Vector2i = get_viewport().get_visible_rect().size
	for run: int in range(3):
		for shown: bool in [true, false]:
			signs.visible = shown
			_build.rings.visible = shown
			_build.links.visible = shown
			var ms: float = await _frame_ms()
			print("PERF power run %d %dx%d, signs, rings and links %s: frame %.3f ms, %s" % [run + 1, size.x, size.y, "shown" if shown else "hidden", ms, _render_note])
	for run: int in range(3):
		for shown: bool in [true, false]:
			_build.links.visible = shown
			var ms: float = await _frame_ms()
			print("PERF power run %d, links alone %s: frame %.3f ms" % [run + 1, "shown" if shown else "hidden", ms])
	signs.visible = true
	_build.rings.visible = true
	_build.links.visible = true
	var t0: int = Time.get_ticks_usec()
	for i: int in range(200):
		_views.call(&"_draw_signs")
	var draw_us: float = float(Time.get_ticks_usec() - t0) / 200.0
	t0 = Time.get_ticks_usec()
	for i: int in range(200):
		_build.set(&"_ring_key", "")
		_build.call(&"_update_power_marks")
	var rings_us: float = float(Time.get_ticks_usec() - t0) / 200.0
	t0 = Time.get_ticks_usec()
	for i: int in range(200):
		_build.set(&"_link_key", "")
		_build.call(&"_update_power_marks")
	var links_us: float = float(Time.get_ticks_usec() - t0) / 200.0
	t0 = Time.get_ticks_usec()
	for i: int in range(200):
		_build.set(&"_links_stale", true)
		_build.call(&"_update_power_marks")
	var reread_us: float = float(Time.get_ticks_usec() - t0) / 200.0
	t0 = Time.get_ticks_usec()
	for i: int in range(200):
		_build.call(&"_update_power_marks")
	var idle_us: float = float(Time.get_ticks_usec() - t0) / 200.0
	print("PERF power CPU: all 60 signs redrawn %.1f us; rings redrawn %.1f us; links redrawn %.1f us, with Sim.pole_links and pole_links_at read again %.1f us; upkeep with nothing changed %.1f us a physics frame" % [draw_us, rings_us, links_us, reread_us, idle_us])
	EventBus.build_select_requested.emit(&"")
	ui.set(&"visible", true)
	Game.paused = false


# --- screenshots ------------------------------------------------------------------------------

func _shot(file_name: String) -> void:
	await _frames(20)
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var path: String = ProjectSettings.globalize_path(SHOT_DIR) + file_name
	var err: int = image.save_png(path)
	print("shot %s %dx%d err=%d" % [path, image.get_width(), image.get_height(), err])


func _build_base() -> void:
	_place(&"drill", Vector2i(-38, -20), Grid.E)
	for x: int in [-36, -35, -34]:
		_place(&"belt", Vector2i(x, -20), Grid.E)
	for z: int in [-20, -19, -18]:
		_place(&"belt", Vector2i(-33, z), Grid.S)
	_place(&"smelter", Vector2i(-34, -17), Grid.S)
	for z: int in [-15, -14]:
		_place(&"belt", Vector2i(-33, z), Grid.S)
	for x: int in [-33, -32, -31]:
		_place(&"belt", Vector2i(x, -13), Grid.E)
	_place(&"crate", Vector2i(-30, -13), Grid.E)
	_place(&"crate", Vector2i(-30, -18), 0)
	_place(&"smelter", Vector2i(-28, -18), 0)


## Mines `count` ore by hand from the iron deposit at cell (-41, -16), stepping the sim.
func _mine_ore(count: int) -> void:
	await _stand(-41.5, -12.0)
	await _aim_ground(-40.5, -15.5)
	Game.paused = true
	_player.primary_pressed.emit()
	Game.step(HAND_MINE_TICKS * count)
	_player.primary_released.emit()
	Game.paused = false


## West of the base, looking east along it with the lander behind the crate.
func _overview_camera() -> void:
	await _stand(-42.5, -13.5)
	await _aim(Vector3(-31.0, 0.0, -15.5))


## Steps the sim on to `day_tick` of the current or next day.
func _step_to(day_tick: int) -> void:
	var clock: Dictionary = Game.sim.time_of_day()
	var day_ticks: int = clock["day_ticks"]
	Game.step(posmod(day_tick - int(clock["day_tick"]), day_ticks))


## Daylight runs from day tick 0 to planet light_ticks; midnight is halfway through the dark.
func _noon() -> int:
	return Game.data.planet.light_ticks / 2


func _midnight() -> int:
	return (Game.data.planet.light_ticks + Game.data.planet.day_ticks) / 2


func _shots() -> void:
	(_player.get_camera() as Camera3D).make_current()
	Game.new_game(FREE)
	await _frames(3)
	_build_base()
	var sim: Sim = Game.sim
	_step_to(_noon() - 360)
	await _mine_ore(12)
	_send(Cmd.put(sim.entity_at(Vector2i(-30, -18)), &"iron_ore", _backpack(sim, &"iron_ore")))
	var ins: int = _place(&"inserter", Vector2i(-29, -18), Grid.E)
	await _frames(60)

	await _overview_camera()
	await _shot("base_overview.png")

	# With the HUD: a machine under the crosshair, a machine in hand off the hotbar, a panel open.
	var smelter: int = sim.entity_at(Vector2i(-34, -17))
	await _stand(-35.5, -13.5)
	await _aim(Vector3(-33.0, 0.8, -16.0))
	await _shot("hud_base_noon.png")
	print("hud_base_noon looks at %s" % str(_build.look_info))
	await _tap(KEY_E)
	await _shot("hud_smelter_panel.png")
	print("hud_smelter_panel open %s on %d" % [str(_screen()), smelter])
	await _tap(KEY_E)
	await _frames(4)
	var hotbar: Control = _hud.get_node(^"Hotbar")
	var slot: int = maxi(int(hotbar.call(&"index_of", &"assembler")), 0)
	var keys: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8]
	await _tap(keys[slot])
	await _tap(KEY_R)
	await _stand(-37.0, -3.5)
	await _aim_footprint(_build.hand, Vector2i(-38, -11), _build.hand_rotation)
	await _shot("hud_ghost_hotbar.png")
	print("hud_ghost_hotbar hand %s rotation %d slot %d, ghost ok %s" % [_build.hand, _build.hand_rotation, slot, str(_build.ghost_ok)])
	EventBus.build_select_requested.emit(&"")

	EventBus.build_select_requested.emit(&"smelter")
	await _stand(-37.0, -6.5)
	await _aim_footprint(&"smelter", Vector2i(-38, -11), 0)
	await _shot("ghost_ok.png")
	await _stand(-28.5, -8.5)
	await _aim_footprint(&"smelter", Vector2i(-31, -14), 0)
	await _shot("ghost_blocked.png")
	print("ghost_blocked error %s" % _build.ghost_error)
	EventBus.build_select_requested.emit(&"")

	await _stand(-30.0, -20.5)
	await _aim(Vector3(-29.0, 0.7, -17.5))
	var v: EntityView = _views.view(ins)
	for i: int in range(240):
		await _frames(1)
		var p: float = float(sim.inserter_view(ins).get("progress", 0.0))
		if v.held_item() != &"" and p > 0.25 and p < 0.4:
			break
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path(SHOT_DIR) + "inserter_swing.png")
	print("shot inserter_swing.png held %s progress %.2f" % [v.held_item(), float(sim.inserter_view(ins).get("progress", 0.0))])

	_step_to(_midnight())
	await _overview_camera()
	await _shot("night_base.png")
	print("night day_tick %d" % int(sim.time_of_day()["day_tick"]))

	Game.new_game()
	await _frames(3)
	sim = Game.sim
	_step_to(_noon())
	_send(Cmd.take(sim.lander_id(), &"smelter", 1))
	_place(&"smelter", Vector2i(4, 6), 0)
	_place(&"smelter", Vector2i(7, 6), 0)
	await _stand(6.0, 11.5)
	await _aim(Vector3(6.0, 0.5, 7.0))
	await _shot("blueprint.png")

	Game.new_game(FREE)
	await _frames(3)
	_step_to(_noon())
	_ports_layout()
	await _frames(10)
	_top.global_transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(-36.0, 40.0, -15.0))
	_top.size = 13.0
	_top.make_current()
	await _shot("ports_sheet.png")
	_report_ports()
	(_player.get_camera() as Camera3D).make_current()


## Points the spare camera, as a perspective one, from `eye` at `at`.
func _look_from(eye: Vector3, at: Vector3) -> void:
	_top.projection = Camera3D.PROJECTION_PERSPECTIVE
	_top.fov = 60.0
	_top.global_transform = Transform3D(Basis.IDENTITY, eye).looking_at(at, Vector3.UP)
	_top.make_current()


## Three sheets for the pipe joins and the side feed, each looked at for clips, floats and gaps:
## a corner, a tee and a cross from above and at eye height; ore from a drill onto a belt's side in
## six frames a sixth of a slot apart; the first view at dawn and at noon.
func _joins_shots() -> void:
	var ui: Node = _world.get_node(^"UI")
	ui.set(&"visible", false)
	Game.new_game(FREE)
	await _frames(3)
	_send(Cmd.set_survival(false, false, false))
	_step_to(_noon())
	var centres: Array[Vector2i] = [Vector2i(40, 0), Vector2i(46, 0), Vector2i(52, 0)]
	var arms: Array[Array] = [[Grid.W, Grid.S], [Grid.W, Grid.E, Grid.S], [Grid.N, Grid.E, Grid.S, Grid.W]]
	for k: int in range(3):
		_place(&"pipe", centres[k], 0)
		for side: Variant in arms[k]:
			for n: int in [1, 2]:
				_place(&"pipe", centres[k] + Grid.dir_vec(int(side)) * n, 0)
	await _frames(5)
	var tiles: Array[Image] = []
	for c: Vector2i in centres:
		var mid: Vector3 = Vector3(float(c.x) + 0.5, 0.15, float(c.y) + 0.5)
		_look_from(mid + Vector3(0.3, 2.4, 1.1), mid)
		await _frames(20)
		tiles.append(await _grab())
		await _stand(mid.x - 1.8, mid.z + 1.8)
		(_player.get_camera() as Camera3D).make_current()
		await _aim(mid)
		await _frames(20)
		tiles.append(await _grab())
	_save_sheet(tiles, "joins_pipes_sheet.png")
	var shown: Array[String] = []
	for c: Vector2i in centres:
		var v: EntityView = _views.view(Game.sim.entity_at(c))
		shown.append("%s %s turned %d" % [str(c), v.piece if v != null else &"none", _turns_of(v) if v != null else -1])
	print("pipes: %s" % ", ".join(shown))

	Game.new_game(FREE)
	await _frames(3)
	_send(Cmd.set_survival(false, false, false))
	_step_to(_noon())
	var o: Vector2i = _iron_cells()[0] + Vector2i(3, 5)
	_place(&"drill", o, Grid.N)
	for x: int in range(3):
		_place(&"belt", o + Vector2i(x, -1), Grid.E)
	var side_cell: Vector2i = o + Vector2i(0, -1)
	# From the north-east, a little above the rails, looking into the drill's fitting across the belt.
	_look_from(Vector3(float(o.x) + 1.7, 0.9, float(o.y) - 1.7), Vector3(float(o.x) + 0.5, 0.3, float(o.y) - 0.3))
	var bi: BeltItems = _views.belt_items
	var waited: int = 0
	for f: int in range(600):
		await _frames(1)
		waited = f
		var fresh: bool = false
		for i: int in range(bi.item_count()):
			if bi.item_cell(i) == side_cell and bi.item_slot(i) == 0 and bi.item_position(i).z > float(o.y) + 0.2:
				fresh = true
		if fresh:
			break
	tiles = []
	await _frames(2)
	for i: int in range(6):
		tiles.append(await _grab())
		await _frames(3)
	_save_sheet(tiles, "joins_side_feed_sheet.png")
	print("side feed: new ore after %d frames" % waited)

	ui.set(&"visible", true)
	Game.new_game()
	await _frames(3)
	_send(Cmd.set_survival(false, false, false))
	(_player.get_camera() as Camera3D).make_current()
	await _frames(20)
	tiles = [await _grab()]
	_step_to(_noon())
	_ws.respawn()
	await _frames(20)
	tiles.append(await _grab())
	_save_sheet(tiles, "joins_first_view_sheet.png")


func _grab() -> Image:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img


## Tiles `tiles` two to a row at half size into shots/`file_name`.
func _save_sheet(tiles: Array[Image], file_name: String) -> void:
	var w: int = tiles[0].get_width() / 2
	var h: int = tiles[0].get_height() / 2
	var sheet: Image = Image.create(w * 2, h * ((tiles.size() + 1) / 2), false, Image.FORMAT_RGBA8)
	for i: int in range(tiles.size()):
		var t: Image = tiles[i].duplicate() as Image
		t.resize(w, h, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(t, Rect2i(0, 0, w, h), Vector2i((i % 2) * w, (i / 2) * h))
	var path: String = ProjectSettings.globalize_path(SHOT_DIR) + file_name
	var err: int = sheet.save_png(path)
	print("SHEET %s %dx%d err=%d" % [path, sheet.get_width(), sheet.get_height(), err])


## Four frames across a blackout (strain at three quarters, the visor half closed, full black, half
## open at the lander), then the pack it left from 2 m with its prompt and from 30 m, at noon and
## at midnight.
func _survival_shots() -> void:
	(_player.get_camera() as Camera3D).make_current()
	Game.new_game()
	await _frames(3)
	var sim: Sim = Game.sim
	_send(Cmd.take(sim.lander_id(), &"smelter", 1))
	await _stand(FALL_XZ.x, FALL_XZ.y)
	await _aim(Vector3(FALL_XZ.x - 12.0, _ground(FALL_XZ.x, FALL_XZ.y) + 1.0, FALL_XZ.y - 8.0))
	var bt: int = sim.data.rules.blackout_ticks
	Game.paused = true
	_air_out(bt * 3 / 4)
	await _frames(20)
	var tiles: Array[Image] = []
	tiles.append(await _grab())
	print("blackout frame 1 strain %.2f" % float(_visor.get(&"strain")))
	Game.step(bt - bt * 3 / 4)
	Game.paused = false
	var marks: Array[String] = ["half closed", "black", "half open"]
	for mark: String in marks:
		for f: int in range(600):
			var black: float = float(_visor.get(&"blackout"))
			var phase: int = _survival.phase
			if mark == "half closed" and phase == SurvivalScript.Phase.CLOSING and black >= 0.5:
				break
			if mark == "black" and phase == SurvivalScript.Phase.HOLDING:
				break
			if mark == "half open" and phase == SurvivalScript.Phase.OPENING and black <= 0.5:
				break
			await _frames(1)
		tiles.append(await _grab())
		print("blackout frame %s blackout %.2f strain %.2f player %s" % [mark, float(_visor.get(&"blackout")), float(_visor.get(&"strain")), str(_player.global_position)])
	_save_sheet(tiles, "blackout_sheet.png")
	await _wait_wake(600)

	_send(Cmd.set_survival(false, false, false))
	var rows: Array[Dictionary] = sim.dropped_packs()
	var at: Vector3 = _row_position(rows[0]) if not rows.is_empty() else Vector3(FALL_XZ.x, 0.0, FALL_XZ.y)
	var shots: Array[Image] = []
	var names: Array[String] = ["noon", "night"]
	for i: int in range(2):
		_step_to(_noon() if i == 0 else _midnight())
		await _stand(at.x + 2.2, at.z + 1.3)
		await _aim(at + Vector3(0.0, 0.25, 0.0))
		await _frames(20)
		var close: Image = await _grab()
		close.save_png(ProjectSettings.globalize_path(SHOT_DIR) + "pack_%s.png" % names[i])
		print("pack %s close looks at %s" % [names[i], str(_build.look_info)])
		shots.append(close)
		# 30 m off, aimed 2.5 m to one side so the crosshair does not cover the pack.
		await _stand(at.x + 30.0, at.z + 4.0)
		await _aim(at + Vector3(0.0, 0.6, 2.5))
		await _frames(20)
		var far: Image = await _grab()
		far.save_png(ProjectSettings.globalize_path(SHOT_DIR) + "pack_%s_30m.png" % names[i])
		shots.append(far)
		# The HUD marker covers the pack at this range; the bare frame shows whether the model reads.
		var markers: CanvasItem = _hud.get_node(^"PackMarkers") as CanvasItem
		markers.visible = false
		await _frames(2)
		(await _grab()).save_png(ProjectSettings.globalize_path(SHOT_DIR) + "pack_%s_30m_bare.png" % names[i])
		markers.visible = true
	_save_sheet(shots, "pack_sheet.png")


## Four moments, 9 frames apart, of the blocked smelter ghost over the crate beside the iron
## crystals: the middle quarter of the screen each, tiled 2 x 2 into one sheet at `out`.
func _ghost_sheet(out: String) -> void:
	(_player.get_camera() as Camera3D).make_current()
	Game.new_game(FREE)
	await _frames(3)
	_build_base()
	_step_to(_noon())
	Game.paused = true
	EventBus.build_select_requested.emit(&"smelter")
	await _stand(-28.5, -8.5)
	await _aim_footprint(&"smelter", Vector2i(-31, -14), 0)
	await _frames(20)
	var sheet: Image = null
	for i: int in range(4):
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var tile: Vector2i = img.get_size() / 2
		if sheet == null:
			sheet = Image.create(tile.x * 2, tile.y * 2, false, Image.FORMAT_RGBA8)
		sheet.blit_rect(img, Rect2i(img.get_size() / 4, tile), Vector2i(i % 2, i / 2) * tile)
		await _frames(9)
	var err: int = sheet.save_png(out)
	print("SHEET %s %dx%d err=%d ghost error %s" % [out, sheet.get_width(), sheet.get_height(), err, _build.ghost_error])
	Game.paused = false
	EventBus.build_select_requested.emit(&"")


# --- the ghost outline sheet --------------------------------------------------------------------

## The sheet's layout, every piece a blueprint, on open floor south-east of the lander: a regolith
## oven (3 x 3), a smelter and a wind turbine (2 x 2) in a row along z -24, and a belt run east
## along z -19 from x 8 that turns north at x 16.
const SHEET_OVEN: Vector2i = Vector2i(10, -24)
const SHEET_SMELTER: Vector2i = Vector2i(14, -24)
const SHEET_TURBINE: Vector2i = Vector2i(17, -24)
const SHEET_BELT_START: Vector2i = Vector2i(8, -19)
## Free floor north of the row for the green ghost, and the ghost's spot over the oven blueprint:
## cells 11..13 by -25..-23 take (11, -24), (12, -24), (11, -23) and (12, -23) from the oven.
const SHEET_FREE: Vector2i = Vector2i(10, -30)
const SHEET_OVER: Vector2i = Vector2i(11, -25)
## The oven the distance tiles look at, 50 m south of the lander, seen from due north.
const SHEET_FAR_OVEN: Vector2i = Vector2i(-12, -51)
## An oven on the ice shelf (disc centre (420, -160), height 10), east of the ice deposit's x 410..430.
const SHEET_ICE_OVEN: Vector2i = Vector2i(433, -151)
const SHEET_TILES: Array[String] = ["fits", "blocked", "frost_noon", "bare_noon", "dusk", "night_lamp", "sky", "d5", "d30", "d80", "building", "stuck"]
## Each tile is this much of the 1920 x 1080 frame round its centre, at full size.
const SHEET_TILE: Vector2i = Vector2i(900, 506)


func _outline_dir() -> String:
	return ProjectSettings.globalize_path(SHOT_DIR) + "ghost_outline/"


## Saves the sheet's tiles as shots/ghost_outline/<tag>_<tile>.png, then puts every before and
## after pair found there side by side in shots/ghost_outline_sheet.png.
func _outline_shots(tag: String) -> void:
	DirAccess.make_dir_recursive_absolute(_outline_dir())
	var ui: Node = _world.get_node(^"UI")
	ui.set(&"visible", false)
	(_player.get_camera() as Camera3D).make_current()
	Game.new_game({"all_unlocked": true})
	await _frames(3)
	_send(Cmd.set_survival(false, false, false))
	_step_to(_noon())
	_place(&"regolith_oven", SHEET_OVEN, 0)
	_place(&"smelter", SHEET_SMELTER, 0)
	_place(&"wind_turbine", SHEET_TURBINE, 0)
	for x: int in range(8):
		_place(&"belt", SHEET_BELT_START + Vector2i(x, 0), Grid.E)
	for z: int in range(3):
		_place(&"belt", SHEET_BELT_START + Vector2i(8, -z), Grid.N)
	_place(&"regolith_oven", SHEET_FAR_OVEN, 0)
	_place(&"regolith_oven", SHEET_ICE_OVEN, 0)
	for x: int in range(4):
		_place(&"belt", SHEET_ICE_OVEN + Vector2i(x - 1, 4), Grid.E)
	await _frames(10)

	EventBus.build_select_requested.emit(&"regolith_oven")
	await _stand(11.5, -35.0)
	await _aim_footprint(&"regolith_oven", SHEET_FREE, 0)
	await _outline_tile(tag, "fits")
	await _stand(12.5, -30.5)
	await _aim_footprint(&"regolith_oven", SHEET_OVER, 0)
	await _outline_tile(tag, "blocked")
	EventBus.build_select_requested.emit(&"")
	await _frames(3)

	var ice_c: Vector3 = Vector3(float(SHEET_ICE_OVEN.x) + 1.5, 0.0, float(SHEET_ICE_OVEN.y) + 1.5)
	ice_c.y = _ground(ice_c.x, ice_c.z) + 0.8
	await _stand(ice_c.x - 3.0, ice_c.z + 6.5)
	await _aim(ice_c)
	await _outline_tile(tag, "frost_noon")
	var oven_c: Vector3 = Vector3(float(SHEET_OVEN.x) + 1.5, 0.8, float(SHEET_OVEN.y) + 1.5)
	await _stand(oven_c.x - 3.0, oven_c.z + 6.5)
	await _aim(oven_c)
	await _outline_tile(tag, "bare_noon")
	_step_to(Game.data.planet.light_ticks * 19 / 20)
	await _stand(oven_c.x - 3.0, oven_c.z + 6.5)
	await _aim(oven_c)
	await _outline_tile(tag, "dusk")
	_step_to(_midnight())
	var lamp: Light3D = _player.get_node(^"Head/Camera3D/Lamp") as Light3D
	var lamp_was: bool = lamp.visible
	lamp.visible = true
	await _outline_tile(tag, "night_lamp")
	lamp.visible = lamp_was
	_step_to(_noon())
	var mast: Vector3 = Vector3(float(SHEET_TURBINE.x) + 1.0, 0.0, float(SHEET_TURBINE.y) + 1.0)
	var top: float = float(Placement.info(&"wind_turbine")["height"])
	await _stand(mast.x + 1.5, mast.z + 2.5)
	await _aim(mast + Vector3(0.0, top * 0.8, 0.0))
	await _outline_tile(tag, "sky")

	var far_c: Vector3 = Vector3(float(SHEET_FAR_OVEN.x) + 1.5, 0.8, float(SHEET_FAR_OVEN.y) + 1.5)
	for metres: int in [5, 30, 80]:
		await _stand(far_c.x, far_c.z + float(metres))
		await _aim(far_c)
		await _outline_tile(tag, "d%d" % metres)
	if tag == "after":
		await _outline_shimmer(far_c, 80.0)
		for metres: float in [30.0, 50.0, 80.0]:
			await _scan_shimmer(far_c, metres)
	await _outline_building(tag)
	await _outline_stuck(tag)
	ui.set(&"visible", true)
	_outline_compose()


## The bridge pipe at LIFE_BRIDGE with every part in, held back because it would join the lander's
## oxygen and water lines (built first), beside the lone pipe at LIFE_LONE, which only lacks its
## plate. Seen from the south.
func _outline_stuck(tag: String) -> void:
	var sim: Sim = Game.sim
	var bridge: int = _place(&"pipe", LIFE_BRIDGE, 0)
	_place(&"pipe", LIFE_LONE, 0)
	var lines: Array[int] = []
	for cell: Vector2i in LIFE_LINES:
		lines.append(_place(&"pipe", cell, 0))
	_send(Cmd.take(sim.lander_id(), &"iron_plate", lines.size() + 1))
	for id: int in lines:
		_send(Cmd.contribute(id))
	await _frames(6)
	_send(Cmd.contribute(bridge))
	await _stand(2.5, 8.5)
	await _aim(Vector3(1.5, 0.2, 4.0))
	await _frames(30)
	print("STUCK bridge blocked '%s', marked %s" % [sim.blueprint_view(bridge).get("blocked", &""), str(_views.view(bridge).is_stuck())])
	await _outline_tile(tag, "stuck")


## Prints how the scan lines on the blueprint oven `metres` away change as the view tilts up an
## eighth of a pixel at a time across one pixel, the lines held still, first with the distance fade
## pushed out of reach and then as shipped: per step, the pixels the lines change by more than 10
## levels. Lines too fine for the pixels flicker as they rise, and swing the count from step to step.
func _scan_shimmer(far_c: Vector3, metres: float) -> void:
	var cam: Camera3D = _player.get_camera()
	var px: float = metres * 2.0 * tan(deg_to_rad(cam.fov * 0.5)) / get_viewport().get_visible_rect().size.y
	var fill: ShaderMaterial = Looks.ghost(Looks.BLUEPRINT)
	var speed: Variant = fill.get_shader_parameter(&"line_speed")
	var lines: Variant = fill.get_shader_parameter(&"line_alpha")
	fill.set_shader_parameter(&"line_speed", 0.0)
	var box: Rect2i = Rect2i(810, 390, 300, 300)
	await _stand(far_c.x, far_c.z + metres)
	for faded: bool in [false, true]:
		fill.set_shader_parameter(&"scan_fade_near", null if faded else 1.0e5)
		fill.set_shader_parameter(&"scan_fade_far", null if faded else 2.0e5)
		var counts: Array[int] = []
		for i: int in range(9):
			await _aim(far_c + Vector3(0.0, px * float(i) / 8.0, 0.0))
			await _frames(3)
			var on: PackedByteArray = (await _grab()).get_region(box).get_data()
			fill.set_shader_parameter(&"line_alpha", 0.0)
			await _frames(2)
			var off: PackedByteArray = (await _grab()).get_region(box).get_data()
			fill.set_shader_parameter(&"line_alpha", lines)
			var n: int = 0
			for p: int in range(box.size.x * box.size.y):
				if _differ(on, off, p * 4, 10):
					n += 1
			counts.append(n)
		print("SCAN SHIMMER at %.0f m, %s: scan pixels per eighth-pixel step %s, min %d, max %d" % [metres,
			"faded" if faded else "kept", str(counts), counts.min(), counts.max()])
	fill.set_shader_parameter(&"line_speed", speed)


## A smelter on the fits tile's spot, built from the lander's plates and held halfway up its build
## line: the hologram and its outline above the line, the finished machine below it.
func _outline_building(tag: String) -> void:
	var id: int = _place(&"smelter", SHEET_FREE, 0)
	var c: Vector3 = Vector3(float(SHEET_FREE.x) + 1.0, 0.8, float(SHEET_FREE.y) + 1.0)
	await _stand(c.x - 2.0, c.z + 4.5)
	await _aim(c)
	_send(Cmd.take(Game.sim.lander_id(), &"iron_plate", SMELTER_PLATES))
	_send(Cmd.contribute(id))
	var v: EntityView = _views.view(id)
	for f: int in range(60):
		await _frames(1)
		if v != null and v.is_building():
			break
	await _frames(int(EntityView.BUILD_SECONDS * 30.0))
	Game.paused = true
	if v != null:
		v.set_process(false)
	await _outline_tile(tag, "building")
	if v != null:
		v.set_process(true)
	Game.paused = false


## Prints how many pixels the outline covers round the oven `metres` away as the view slides
## sideways an eighth of a pixel at a time across one pixel, the scan lines held still. A line that
## breaks up or flickers under slow motion changes that count from step to step.
func _outline_shimmer(far_c: Vector3, metres: float) -> void:
	var cam: Camera3D = _player.get_camera()
	var px: float = metres * 2.0 * tan(deg_to_rad(cam.fov * 0.5)) / get_viewport().get_visible_rect().size.y
	var fill: ShaderMaterial = Looks.ghost(Looks.BLUEPRINT)
	var speed: Variant = fill.get_shader_parameter(&"line_speed")
	fill.set_shader_parameter(&"line_speed", 0.0)
	var bands: Array[ShaderMaterial] = [Looks.outline(Looks.BLUEPRINT), Looks.outline(Looks.BLUEPRINT).next_pass as ShaderMaterial]
	var alphas: Array = [bands[0].get_shader_parameter(&"alpha"), bands[1].get_shader_parameter(&"alpha")]
	var counts: Array[int] = []
	var box: Rect2i = Rect2i(860, 440, 200, 200)
	for i: int in range(9):
		var shift: Vector3 = Vector3(px * float(i) / 8.0, 0.0, 0.0)
		await _stand(far_c.x + shift.x, far_c.z + metres)
		await _aim(far_c + shift)
		await _frames(3)
		var on: PackedByteArray = (await _grab()).get_region(box).get_data()
		for m: ShaderMaterial in bands:
			m.set_shader_parameter(&"alpha", 0.0)
		await _frames(2)
		var off: PackedByteArray = (await _grab()).get_region(box).get_data()
		for j: int in range(bands.size()):
			bands[j].set_shader_parameter(&"alpha", alphas[j])
		var n: int = 0
		for p: int in range(box.size.x * box.size.y):
			if _differ(on, off, p * 4, 10):
				n += 1
		counts.append(n)
	fill.set_shader_parameter(&"line_speed", speed)
	print("SHIMMER at %.0f m, %.4f m a pixel: outline pixels per eighth-pixel step %s, min %d, max %d" % [metres, px, str(counts), counts.min(), counts.max()])


func _outline_tile(tag: String, tile_name: String) -> void:
	await _frames(20)
	var tile: Image = _sheet_crop(await _grab())
	var path: String = _outline_dir() + "%s_%s.png" % [tag, tile_name]
	print("tile %s err=%d" % [path, tile.save_png(path)])
	if tag == "after":
		await _outline_contrast(tile_name)


func _sheet_crop(img: Image) -> Image:
	var size: Vector2i = img.get_size()
	return img.get_region(Rect2i((size - SHEET_TILE) / 2, SHEET_TILE))


## Prints how the outline stands out in this frame: the relative luminance (WCAG, from the sRGB
## output) of the outline's pixels against that of the bare background within 2 pixels of it, and
## the contrast ratio of the two. The outline's pixels are those that change when its alpha goes to
## 0; the background excludes them and every pixel that changes when the holograms, their outlines
## and footprints are hidden. Scan lines, stripes and the pulse are held still meanwhile.
func _outline_contrast(tile_name: String) -> void:
	var fills: Array[ShaderMaterial] = [Looks.ghost(Looks.GHOST_OK), Looks.ghost(Looks.GHOST_BAD), Looks.ghost(Looks.BLUEPRINT), Looks.build_line()]
	var kept: Array[Array] = []
	for m: ShaderMaterial in fills:
		kept.append([m.get_shader_parameter(&"line_speed"), m.get_shader_parameter(&"hatch_speed"), m.get_shader_parameter(&"pulse_depth")])
		m.set_shader_parameter(&"line_speed", 0.0)
		m.set_shader_parameter(&"hatch_speed", 0.0)
		m.set_shader_parameter(&"pulse_depth", 0.0)
	var darks: Array[ShaderMaterial] = []
	var brights: Array[ShaderMaterial] = []
	for i: int in range(Looks.TINTS.size()):
		darks.append(Looks.outline(i))
		brights.append(Looks.outline(i).next_pass as ShaderMaterial)
	var alphas: Array = []
	for m: ShaderMaterial in darks + brights:
		alphas.append(m.get_shader_parameter(&"alpha"))
	await _frames(3)
	var on: Image = _sheet_crop(await _grab())
	for m: ShaderMaterial in brights:
		m.set_shader_parameter(&"alpha", 0.0)
	await _frames(2)
	var mid: Image = _sheet_crop(await _grab())
	for m: ShaderMaterial in darks:
		m.set_shader_parameter(&"alpha", 0.0)
	await _frames(2)
	var off: Image = _sheet_crop(await _grab())
	var hidden: Array[Node3D] = []
	for id: int in _views.ids():
		var v: EntityView = _views.view(id)
		if not v.built and v.visible:
			v.visible = false
			hidden.append(v)
	for n: Node3D in [_build.ghost, _build.footprint]:
		if n != null and n.visible:
			n.visible = false
			hidden.append(n)
	_build.set_physics_process(false)
	await _frames(2)
	var bare: Image = _sheet_crop(await _grab())
	for n: Node3D in hidden:
		n.visible = true
	_build.set_physics_process(true)
	var at: int = 0
	for m: ShaderMaterial in darks + brights:
		m.set_shader_parameter(&"alpha", alphas[at])
		at += 1
	for i: int in range(fills.size()):
		fills[i].set_shader_parameter(&"line_speed", kept[i][0])
		fills[i].set_shader_parameter(&"hatch_speed", kept[i][1])
		fills[i].set_shader_parameter(&"pulse_depth", kept[i][2])
	var w: int = on.get_width()
	var h: int = on.get_height()
	var a: PackedByteArray = on.get_data()
	var m_data: PackedByteArray = mid.get_data()
	var b: PackedByteArray = off.get_data()
	var c: PackedByteArray = bare.get_data()
	# 1 where the bright band shows, 2 where only the dark band does.
	var band: PackedByteArray = PackedByteArray()
	band.resize(w * h)
	var holo: PackedByteArray = PackedByteArray()
	holo.resize(w * h)
	for p: int in range(w * h):
		var k: int = p * 4
		if _differ(a, m_data, k, 10):
			band[p] = 1
		elif _differ(m_data, b, k, 10):
			band[p] = 2
		if _differ(b, c, k, 4):
			holo[p] = 1
	var sums: Array[float] = [0.0, 0.0, 0.0]
	var counts: Array[int] = [0, 0, 0]
	var near: PackedByteArray = PackedByteArray()
	near.resize(w * h)
	for y: int in range(h):
		for x: int in range(w):
			var p: int = y * w + x
			if band[p] == 0:
				continue
			sums[band[p]] += _luminance(a, p * 4)
			counts[band[p]] += 1
			for dy: int in range(-2, 3):
				for dx: int in range(-2, 3):
					var qx: int = x + dx
					var qy: int = y + dy
					if qx >= 0 and qy >= 0 and qx < w and qy < h:
						near[qy * w + qx] = 1
	for p: int in range(w * h):
		if near[p] == 1 and band[p] == 0 and holo[p] == 0:
			sums[0] += _luminance(a, p * 4)
			counts[0] += 1
	var l_out: float = sums[0] / maxf(float(counts[0]), 1.0)
	var l_bright: float = sums[1] / maxf(float(counts[1]), 1.0)
	var l_dark: float = sums[2] / maxf(float(counts[2]), 1.0)
	print("CONTRAST %s: background %d px at luminance %.3f; bright band %d px at %.3f, %.2f:1; dark band %d px at %.3f, %.2f:1" % [tile_name,
		counts[0], l_out, counts[1], l_bright, _ratio(l_bright, l_out), counts[2], l_dark, _ratio(l_dark, l_out)])


static func _differ(x: PackedByteArray, y: PackedByteArray, k: int, by: int) -> bool:
	return absi(x[k] - y[k]) > by or absi(x[k + 1] - y[k + 1]) > by or absi(x[k + 2] - y[k + 2]) > by


## WCAG contrast ratio of two relative luminances.
static func _ratio(l1: float, l2: float) -> float:
	return (maxf(l1, l2) + 0.05) / (minf(l1, l2) + 0.05)


## WCAG relative luminance of the RGBA8 pixel at byte `k` of `data`.
static func _luminance(data: PackedByteArray, k: int) -> float:
	var lin: Array[float] = []
	for i: int in range(3):
		var s: float = float(data[k + i]) / 255.0
		lin.append(s / 12.92 if s <= 0.04045 else pow((s + 0.055) / 1.055, 2.4))
	return 0.2126 * lin[0] + 0.7152 * lin[1] + 0.0722 * lin[2]


func _outline_compose() -> void:
	var sheet: Image = Image.create(SHEET_TILE.x * 2, SHEET_TILE.y * SHEET_TILES.size(), false, Image.FORMAT_RGBA8)
	sheet.fill(Color.BLACK)
	for row: int in range(SHEET_TILES.size()):
		for col: int in range(2):
			var path: String = _outline_dir() + "%s_%s.png" % ["before" if col == 0 else "after", SHEET_TILES[row]]
			if not FileAccess.file_exists(path):
				continue
			var img: Image = Image.load_from_file(path)
			img.convert(Image.FORMAT_RGBA8)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, SHEET_TILE), Vector2i(col * SHEET_TILE.x, row * SHEET_TILE.y))
	var out: String = ProjectSettings.globalize_path(SHOT_DIR) + "ghost_outline_sheet.png"
	print("SHEET %s %dx%d err=%d" % [out, sheet.get_width(), sheet.get_height(), sheet.save_png(out)])


## Frame time with 60 blueprints in view: a run of 40 belts along z -46 from x -24, ten smelters
## along z -50 and ten ovens along z -55, all from x -24 every 4 cells. Prints three runs, then the
## same view with no blueprints. --resolution 1920x1080 --disable-vsync, no --fixed-fps.
func _outline_perf() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var ui: Node = _world.get_node(^"UI")
	ui.set(&"visible", false)
	Game.new_game({"all_unlocked": true})
	await _frames(3)
	_send(Cmd.set_survival(false, false, false))
	_step_to(_noon())
	var placed: int = 0
	for x: int in range(40):
		placed += 1 if _place(&"belt", Vector2i(-24 + x, -46), Grid.E) != 0 else 0
	for i: int in range(10):
		placed += 1 if _place(&"smelter", Vector2i(-24 + 4 * i, -50), 0) != 0 else 0
		placed += 1 if _place(&"regolith_oven", Vector2i(-24 + 4 * i, -55), 0) != 0 else 0
	await _stand(-4.5, -28.0)
	await _aim(Vector3(-4.5, 0.0, -50.0))
	var cam: Camera3D = get_viewport().get_camera_3d()
	var seen: int = 0
	for id: int in _views.ids():
		var v: EntityView = _views.view(id)
		if not v.built and cam.is_position_in_frustum(v.global_position):
			seen += 1
	var size: Vector2i = get_viewport().get_visible_rect().size
	for run: int in range(3):
		var ms: float = await _frame_ms()
		print("PERF outline run %d %dx%d, %d blueprints placed, %d in view: frame %.3f ms, %s" % [run + 1, size.x, size.y, placed, seen, ms, _render_note])
	Game.new_game({"all_unlocked": true})
	await _frames(3)
	_step_to(_noon())
	await _stand(-4.5, -28.0)
	await _aim(Vector3(-4.5, 0.0, -50.0))
	var empty: float = await _frame_ms()
	print("PERF outline same view, no blueprints: frame %.3f ms, %s" % [empty, _render_note])
	ui.set(&"visible", true)


## Each machine with a belt port at rotation 0 and a belt on every port: out ports get a belt
## leading away, in ports a belt leading in.
func _ports_layout() -> void:
	var sim: Sim = Game.sim
	var spots: Array = [[&"drill", Vector2i(-44, -19)], [&"smelter", Vector2i(-44, -12)], [&"crate", Vector2i(-40, -12)],
		[&"regolith_oven", Vector2i(-37, -12)], [&"dust_spreader", Vector2i(-32, -12)], [&"ice_vaporiser", Vector2i(-28, -12)]]
	for s: Variant in spots:
		var spot: Array = s
		var def_id: StringName = spot[0]
		var origin: Vector2i = spot[1]
		_place(def_id, origin, 0)
		var def: GameData.MachineDef = sim.data.machine(def_id)
		for port: Dictionary in Grid.place_ports(def.ports, def.size, origin, 0):
			var side: int = port["side"]
			var facing: int = side if port["dir"] == &"out" else Grid.opposite(side)
			_place(&"belt", port["outside"], facing)


## Prints where each scene marker sits against the port the data defines.
func _report_ports() -> void:
	var sim: Sim = Game.sim
	for id: int in _views.ids():
		var v: EntityView = _views.view(id)
		if v.kind == &"belt" or v.kind == &"lander":
			continue
		var errors: Array[String] = _port_errors(v, String(v.def_id))
		print("ports %s: %s" % [v.def_id, "markers agree with data" if errors.is_empty() else "; ".join(errors)])


# --- frame time -------------------------------------------------------------------------------

## A rectangle of belts running clockwise round x0..x1, z0..z1.
func _loop(x0: int, z0: int, x1: int, z1: int) -> int:
	var n: int = 0
	for x: int in range(x0, x1):
		n += 1 if _place(&"belt", Vector2i(x, z0), Grid.E) != 0 else 0
	for z: int in range(z0, z1):
		n += 1 if _place(&"belt", Vector2i(x1, z), Grid.S) != 0 else 0
	for x: int in range(x1, x0, -1):
		n += 1 if _place(&"belt", Vector2i(x, z1), Grid.W) != 0 else 0
	for z: int in range(z1, z0, -1):
		n += 1 if _place(&"belt", Vector2i(x0, z), Grid.N) != 0 else 0
	return n


## Five drills on the north edge of each deposit (its west x and north z first) feed a loop of
## belts x0..x1, z0..(north z - 1) just north of it, inside the build disc. [belt cells, drills].
func _perf_base() -> Array[int]:
	var deposits: Array = [[-46, -26, -52, -58, -19], [-36, 29, -42, -3, -9], [28, -42, 25, -66, 55], [39, 24, 36, -4, 69]]
	var belts: int = 0
	var drills: int = 0
	for d: Variant in deposits:
		var row: Array = d
		var dx: int = row[0]
		var dz: int = row[1]
		belts += _loop(int(row[2]), int(row[3]), int(row[4]), dz - 1)
		for i: int in range(5):
			drills += 1 if _place(&"drill", Vector2i(dx + 2 * i, dz), 0) != 0 else 0
	return [belts, drills]


func _perf() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Game.new_game(FREE)
	await _frames(3)
	var sim: Sim = Game.sim
	var base: Array[int] = _perf_base()
	var belts: int = base[0]
	var drills: int = base[1]
	Game.step(1000)
	var working: int = 0
	for e: Dictionary in sim.entities():
		if bool(sim.machine_view(int(e["id"])).get("working", false)):
			working += 1
	await _stand(-16.0, -22.0)
	await _aim(Vector3(-40.0, 0.0, -45.0))
	var size: Vector2i = get_viewport().get_visible_rect().size
	var hud_on: bool = _hud.visible and _visor.visible and get_node_or_null(^"World/SoundDirector") != null
	for when: String in ["noon", "midnight"]:
		_step_to(_noon() if when == "noon" else _midnight())
		var ms: float = await _frame_ms()
		print("PERF %s %dx%d average frame %.2f ms (%.0f fps), %s; HUD, visor and sound %s; %d belt cells, %d items, %d drills, %d working" % [when, size.x, size.y, ms, 1000.0 / ms, _render_note, str(hud_on), belts, sim.belt_items().size(), drills, working])

	var t0: int = Time.get_ticks_usec()
	for i: int in range(240):
		_views._process(1.0 / 60.0)
	print("PERF views per frame (belt items, arms, glow) %.3f ms" % (float(Time.get_ticks_usec() - t0) / 1000.0 / 240.0))
	Game.paused = true
	var tick_us: int = 0
	for i: int in range(100):
		Game.step(1)
		t0 = Time.get_ticks_usec()
		_views._process(1.0 / 60.0)
		tick_us += Time.get_ticks_usec() - t0
	print("PERF views on a frame after a sim step (rereads items and machines) %.3f ms" % (float(tick_us) / 1000.0 / 100.0))
	var read_us: int = 0
	var refresh_us: int = 0
	var list_us: int = 0
	var packed_us: int = 0
	for i: int in range(100):
		Game.step(1)
		t0 = Time.get_ticks_usec()
		var listed: Array[Dictionary] = sim.belt_items()
		list_us += Time.get_ticks_usec() - t0
		t0 = Time.get_ticks_usec()
		sim.belt_items_packed()
		packed_us += Time.get_ticks_usec() - t0
		t0 = Time.get_ticks_usec()
		_views.belt_items.draw(sim, 0.5)
		read_us += Time.get_ticks_usec() - t0
		t0 = Time.get_ticks_usec()
		for id: int in _views.ids():
			var v: EntityView = _views.view(id)
			if v.kind != &"belt":
				v.refresh(sim)
		refresh_us += Time.get_ticks_usec() - t0
		if listed.is_empty():
			break
	print("PERF of that: belt item read and draw %.3f ms, of which Sim.belt_items_packed() %.3f ms; machine view refresh %.3f ms. Sim.belt_items(), no longer drawn from, %.3f ms" % [float(read_us) / 100000.0, float(packed_us) / 100000.0, float(refresh_us) / 100000.0, float(list_us) / 100000.0])
	t0 = Time.get_ticks_usec()
	Game.step(100)
	print("PERF one sim step %.3f ms, so %.3f ms a frame at 60 fps" % [float(Time.get_ticks_usec() - t0) / 1000.0 / 100.0, float(Time.get_ticks_usec() - t0) / 1000.0 / 100.0 / 3.0])
	_views.set_process(false)
	var still: float = await _frame_ms()
	print("PERF frame with the sim paused and views stopped %.2f ms, %s" % [still, _render_note])
	_views.set_process(true)
	Game.paused = false
	Game.new_game()
	await _frames(3)
	var empty: float = await _frame_ms()
	print("PERF frame with a fresh game, same camera %.2f ms, %s" % [empty, _render_note])


var _render_note: String = ""


## Average wall time of 240 frames after 120 to settle. Also leaves the render's own CPU and GPU
## times in _render_note, which other programs on the GPU sway less than wall time.
func _frame_ms() -> float:
	var vp: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	for i: int in range(120):
		await get_tree().process_frame
	var cpu: float = 0.0
	var gpu: float = 0.0
	var process_us: int = 0
	var worst_us: int = 0
	var t0: int = Time.get_ticks_usec()
	for i: int in range(240):
		await get_tree().process_frame
		# From process_frame to frame_pre_draw: every node's _process this frame, the sim's steps in
		# Game's among them.
		var p0: int = Time.get_ticks_usec()
		await RenderingServer.frame_pre_draw
		var took: int = Time.get_ticks_usec() - p0
		process_us += took
		worst_us = maxi(worst_us, took)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0 / 240.0
	_render_note = "render cpu %.2f ms, gpu %.2f ms, every _process %.2f ms (worst frame %.2f ms)" % [cpu / 240.0, gpu / 240.0, float(process_us) / 1000.0 / 240.0, float(worst_us) / 1000.0]
	return ms
