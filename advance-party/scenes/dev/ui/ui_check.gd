## Off-screen run of hud.tscn alone on the real Game autoload, driven by sim commands, EventBus
## signals and input events pushed into the Viewport and the engine's Input state (never to the OS).
##   G:\Godot\Godot_v4.6.2-stable_win64_GDSCRIPTONLY.exe --path advance-party --position -4000,-4000 --resolution 1920x1080 --fixed-fps 60 res://scenes/dev/ui/ui_check.tscn
## Replaces Game.sim with sims built from in-memory copies of data/ with the planet start pinned,
## so the expected readings below hold when data/ is tuned. No file in data/ changes. Settings are
## put back as they were found and saved once at the end.
extends Node

const UiText = preload("res://scripts/ui/ui_text.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const ItemTile = preload("res://scripts/ui/item_tile.gd")
const Hotbar = preload("res://scripts/ui/hotbar.gd")
const ReadingsStrip = preload("res://scripts/ui/readings_strip.gd")
const BuildMenu = preload("res://scripts/ui/build_menu.gd")
const BuildEntry = preload("res://scripts/ui/build_entry.gd")
const CostChip = preload("res://scripts/ui/cost_chip.gd")
const RecipeRow = preload("res://scripts/ui/recipe_row.gd")
const InventoryScreen = preload("res://scripts/ui/inventory_screen.gd")
const MachinePanel = preload("res://scripts/ui/machine_panel.gd")
const LookPrompt = preload("res://scripts/ui/look_prompt.gd")
const Toast = preload("res://scripts/ui/toast.gd")
const ResearchScreen = preload("res://scripts/ui/research_screen.gd")
const TechNode = preload("res://scripts/ui/tech_node.gd")
const PlanetScreen = preload("res://scripts/ui/planet_screen.gd")
const SettingsScreen = preload("res://scripts/ui/settings_screen.gd")
const PauseMenu = preload("res://scripts/ui/pause_menu.gd")
const MetersPanel = preload("res://scripts/ui/meters_panel.gd")
const PackMarkers = preload("res://scripts/ui/pack_markers.gd")
const HoverBox = preload("res://scripts/ui/hover_box.gd")
const Tracker = preload("res://scripts/ui/tracker.gd")
const TickBox = preload("res://scripts/ui/tick_box.gd")
const GoalMarker = preload("res://scripts/ui/goal_marker.gd")
const ControlsScreen = preload("res://scripts/ui/controls_screen.gd")
const Placement = preload("res://scripts/views/placement.gd")
const HUD_SCENE: PackedScene = preload("res://scenes/ui/hud.tscn")
const DATA_DIR: String = "res://data/"

## Design 4.1 and 4.2: Heat = 210 + forcing + 2 log2(P / 0.6), start at 0.6 kPa, no forcing, dry.
## Design 8 and 10 for the machine numbers, the lander's kit and its stock. Pinned so a balance
## pass on data/ does not move the expected texts below.
const PINNED: Dictionary = {
	"planet": {
		"start": {"pressure_kpa": 0.6, "forcing_k": 0, "humidity": 0, "dry_ice_kpa": 1.5, "day_seconds": 0},
		"heat": {"base_k": 210, "k_per_doubling": 2, "reference_kpa": 0.6},
		"dry_ice": {"min_heat_k": 240, "kpa_per_minute": 0.5},
		"leak": {"floor_kpa": 0.6, "fraction_per_minute": 0.01}},
	"machines": {
		"solar_panel": {"supply_kw": 5}, "lander": {"supply_kw": 15}, "battery": {"capacity_kj": 3000, "rate_kw": 10}, "tank": {"capacity": 1000},
		"regolith_oven": {"per_unit": 0.005}, "dust_spreader": {"per_unit": 0.02}, "pfc_emitter": {"per_unit": 0.005}, "ice_vaporiser": {"per_unit": 0.25},
		"water_extractor": {"per_second": 2, "fluid_capacity": 100}},
	"rules": {
		"start_kit": {"solar_panel": 2, "power_pole": 6, "drill": 2, "smelter": 1, "regolith_oven": 1, "lab": 1, "iron_plate": 50, "copper_plate": 25, "ration": 1},
		"lander_stock": {"oxygen": 1200, "water": 300},
		"lander_low": {"oxygen": 400, "water": 100},
		"survival": {"air_seconds": 180, "water_seconds": 600, "oxygen_per_air_second": 1, "water_per_full_meter": 100, "blackout_seconds": 10}}}
## No leak, so a pressure change stays exactly what the check added.
const NO_LEAK: Dictionary = {"planet": {"leak": {"fraction_per_minute": 0}}}
const ALL: Dictionary = {"free_build": true, "free_power": true, "all_unlocked": true}
const FREE: Dictionary = {"free_build": true, "free_power": true}
const FREE_CELL: Vector2i = Vector2i(10, 10)
const EM_DASH: String = "\u2014"
const MAX_LABEL: int = 60
const MAX_SENTENCES: int = 2
## HUD plate name to its path under the HUD.
const PLATES: Dictionary = {"Readings": "Readings", "Clock": "TopRight/Clock", "Power": "TopRight/Power", "Tracker": "TopRight/Tracker", "Meters": "Meters"}
const SETTING_FIELDS: Array[String] =["air_enabled", "water_enabled", "food_enabled", "mouse_sensitivity", "fog_quality", "ssao_quality", "goals_enabled"]

class ErrorCatcher extends Logger:
	var errors: Array[String] = []
	var warnings: Array[String] = []
	var _mutex: Mutex = Mutex.new()

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		_mutex.lock()
		if error_type == Logger.ERROR_TYPE_WARNING:
			warnings.append("%s %s" % [code, rationale])
		else:
			errors.append("%s:%d %s %s" % [file, line, code, rationale])
		_mutex.unlock()


## Stands in for the visor in world.tscn; the HUD reads only its blackout.
class FakeVisor extends Control:
	var blackout: float = 0.0


## Stands in for the player: like scripts/player/player.gd it polls Input in _physics_process while
## its controls are on, and turns them off while a screen is open.
class StandIn extends Node:
	var enabled: bool = true
	var open_id: int = 0
	var opens: int = 0
	var clicks: int = 0

	func _ready() -> void:
		EventBus.modal_changed.connect(_on_modal)

	func _exit_tree() -> void:
		EventBus.modal_changed.disconnect(_on_modal)

	func _on_modal(open: bool) -> void:
		enabled = not open

	func _physics_process(_delta: float) -> void:
		if not enabled:
			return
		if Input.is_action_just_pressed(&"interact"):
			opens += 1
			EventBus.machine_open_requested.emit(open_id)
		if Input.is_action_just_pressed(&"primary"):
			clicks += 1


var _catcher: ErrorCatcher = ErrorCatcher.new()
var _failures: int = 0
var _raw: Dictionary = {}
var _hud: Control = null
var _requests: Array[StringName] = []
var _modal: Array[bool] = []
var _events: Array[Dictionary] = []
var _sentence: RegEx = RegEx.create_from_string("[.!?](\\s|$)")
var _settings_before: Dictionary = {}


func _init() -> void:
	OS.add_logger(_catcher)


func _ready() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	Game.paused = true
	for f: String in SETTING_FIELDS:
		_settings_before[f] = Settings.get(f)
	Settings.air_enabled = true
	Settings.water_enabled = true
	Settings.food_enabled = true
	Settings.goals_enabled = true
	_raw = GameData.read_dir(DATA_DIR)
	EventBus.build_select_requested.connect(func(id: StringName) -> void: _requests.append(id))
	EventBus.modal_changed.connect(func(open: bool) -> void: _modal.append(open))
	EventBus.sim_event.connect(func(e: Dictionary) -> void: _events.append(e))
	Game.replace_sim(_fresh())
	_hud = HUD_SCENE.instantiate() as Control
	_hud.set(&"manage_mouse", false)
	add_child(_hud)
	_run.call_deferred()


func _run() -> void:
	await _frames(2)
	await _check_readings()
	await _check_hotbar()
	await _check_build_menu()
	await _check_inventory()
	await _check_lander_panel()
	await _check_lander_stock()
	await _check_stock_hover()
	await _check_fluid_mix()
	await _check_picker()
	await _check_blueprint()
	await _check_toast()
	await _check_banner()
	await _check_modal()
	await _check_e_race()
	await _check_research()
	await _check_screen_fit()
	await _check_whole_rows()
	await _check_research_lines()
	await _check_planet_rates()
	await _check_planet_rule()
	await _check_stages()
	await _check_settings()
	await _check_pause_menu()
	await _check_esc()
	await _check_meters()
	await _check_soft_suit()
	await _check_blackout_and_markers()
	await _check_blackout_fade()
	await _check_cost_chips()
	await _check_hover_box()
	await _check_panels()
	await _check_goal_labels()
	await _check_tracker_parts()
	await _check_pins()
	await _check_goal_tags()
	await _check_working_steps()
	await _check_goal_markers()
	await _check_marker_anchor()
	await _check_no_power()
	await _check_tracker_power()
	await _check_packed_chip()
	await _check_goal_events()
	await _check_tracker_fit()
	await _check_tracker_in_view()
	await _check_goals_setting()
	await _check_controls()
	await _check_text()
	await _measure()
	_restore_settings()
	_check("12 no script errors", _catcher.errors.is_empty(), "%d errors, first: %s" % [_catcher.errors.size(), _catcher.errors[0] if not _catcher.errors.is_empty() else "none"])
	print("SPIKE RESULT: %s" % ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	get_tree().quit(0 if _failures == 0 else 1)


# --- helpers ----------------------------------------------------------------------------------

func _check(label: String, ok: bool, detail: String) -> void:
	if not ok:
		_failures += 1
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", label, detail])


func _merge(base: Dictionary, over: Dictionary) -> Dictionary:
	var out: Dictionary = base.duplicate(true)
	for key: Variant in over:
		var v: Variant = over[key]
		if v is Dictionary and out.get(key) is Dictionary:
			out[key] = _merge(out[key], v)
		else:
			out[key] = v
	return out


func _fresh(over: Dictionary = {}, options: Dictionary = {}) -> Sim:
	var data: GameData = GameData.from_dicts(_merge(_merge(_raw, PINNED), over))
	if not data.is_valid():
		push_error("ui_check data: %s" % "; ".join(data.errors))
	Game.data = data
	return Sim.new_game(data, options)


## A new game on the pinned data with recipe `old` renamed `new` in recipes.json and in every
## tech's recipe list, so the recipe's id no longer matches the item it makes.
func _renamed_recipe(old: StringName, new: StringName, options: Dictionary) -> Sim:
	var raw: Dictionary = _merge(_raw, PINNED)
	var recipes: Dictionary = raw["recipes"]
	recipes[String(new)] = recipes[String(old)]
	recipes.erase(String(old))
	var techs: Dictionary = raw["techs"]
	var lists: Array = [techs["start"]]
	lists.append_array((techs["techs"] as Dictionary).values())
	for entry: Variant in lists:
		var row: Dictionary = entry
		var listed: Variant = row.get("recipes")
		if listed is Array and (listed as Array).has(String(old)):
			var names: Array = (listed as Array).duplicate()
			names[names.find(String(old))] = String(new)
			row["recipes"] = names
	var data: GameData = GameData.from_dicts(raw)
	if not data.is_valid():
		push_error("ui_check renamed data: %s" % "; ".join(data.errors))
	Game.data = data
	return Sim.new_game(data, options)


func _install(sim: Sim) -> void:
	_hud.call(&"close_screen")
	Game.replace_sim(sim)
	_events.clear()
	await _frames(2)


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame


func _step(n: int) -> void:
	for i: int in n:
		Game.sim.step()
		for e: Dictionary in Game.sim.drain_events():
			EventBus.sim_event.emit(e)


func _action(action: StringName) -> void:
	var down: InputEventAction = InputEventAction.new()
	down.action = action
	down.pressed = true
	get_viewport().push_input(down, true)
	var up: InputEventAction = InputEventAction.new()
	up.action = action
	up.pressed = false
	get_viewport().push_input(up, true)
	await _frames(2)


## Presses or releases `action` inside a physics frame the way a real key does: the engine's Input
## state changes first, then the event reaches the viewport, then nodes run _physics_process.
func _physics_input(action: StringName, down: bool) -> void:
	await get_tree().physics_frame
	if down:
		Input.action_press(action)
	else:
		Input.action_release(action)
	var ev: InputEventAction = InputEventAction.new()
	ev.action = action
	ev.pressed = down
	get_viewport().push_input(ev, true)


func _move_mouse(pos: Vector2) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	get_viewport().push_input(motion, true)


func _click(target: Control, shift: bool = false) -> void:
	if target == null:
		return
	var pos: Vector2 = target.get_global_rect().get_center()
	_move_mouse(pos)
	await _frames(1)
	for pressed: bool in [true, false]:
		var mb: InputEventMouseButton = InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = pressed
		mb.shift_pressed = shift
		mb.position = pos
		mb.global_position = pos
		mb.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		get_viewport().push_input(mb, true)
	await _frames(2)


func _backpack_count(item: StringName) -> int:
	var n: int = 0
	for slot: Dictionary in Game.sim.backpack_slots():
		if slot["item"] == item:
			n += int(slot["count"])
	return n


func _stage_name(index: int) -> String:
	var stages: Array = (_raw["planet"] as Dictionary)["stages"]
	return str((stages[index] as Dictionary)["name"])


func _tile_pairs(tiles: Array[ItemTile]) -> Array:
	var out: Array = []
	for t: ItemTile in tiles:
		if t.item != &"":
			out.append([String(t.item), t.count])
	return out


func _pairs(rows: Array[PackedStringArray]) -> Array:
	var out: Array = []
	for r: PackedStringArray in rows:
		out.append(Array(r))
	return out


## The lander's Water as its rows show it.
func _shown_water() -> float:
	var fluids: Dictionary = Game.sim.machine_view(Game.sim.lander_id()).get("fluids", {})
	return float(int(UiText.amount(float(fluids.get(&"water", 0.0)))))


## [Air, Water] seconds left.
func _meter_seconds() -> Array:
	var m: Dictionary = Game.sim.meters()
	return [float((m["air"] as Dictionary)["seconds"]), float((m["water"] as Dictionary)["seconds"])]


func _tile_for(tiles: Array[ItemTile], item: StringName) -> ItemTile:
	for t: ItemTile in tiles:
		if t.item == item:
			return t
	return null


func _of_type(type: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in _events:
		if e["type"] == type:
			out.append(e)
	return out


func _screen_name() -> String:
	var s: Control = _hud.call(&"open_screen") as Control
	return String(s.name) if s != null else ""


func _row_state(view: Dictionary, tech: StringName) -> StringName:
	for row: Dictionary in view["techs"]:
		if row["id"] == tech:
			return row["state"]
	return &""


func _warnings_about(text: String) -> int:
	var n: int = 0
	for w: String in _catcher.warnings:
		if w.contains(text):
			n += 1
	return n


func _restore_settings() -> void:
	for f: String in SETTING_FIELDS:
		Settings.set(f, _settings_before[f])
	Settings.save_settings()


# --- checks -----------------------------------------------------------------------------------

## Catches: labels filled once at start and never refreshed, missing units, locked rows shown.
func _check_readings() -> void:
	await _install(_fresh())
	var strip: ReadingsStrip = _hud.get_node("Readings") as ReadingsStrip
	var start: PackedStringArray = strip.value_texts()
	_check("1 readings: start values with units", start == PackedStringArray(["210.0 K", "0.60 kPa", "0.0 %"]),
		"Heat 210 + 0 + 2 log2(0.6/0.6) = 210, Pressure 0.6, Water 0; got %s" % [start])
	_check("1 readings: next stage is the first stage in data, at 0", strip.stage_text() == _stage_name(0) and strip.stage_progress() == 0.0,
		"want %s at 0, got %s at %.3f" % [_stage_name(0), strip.stage_text(), strip.stage_progress()])
	Game.sim.planet.add_terraform(&"pressure", 0.6)
	_step(1)
	await _frames(2)
	var after: PackedStringArray = strip.value_texts()
	_check("1 readings: follow a pressure change within a frame", after == PackedStringArray(["212.0 K", "1.20 kPa", "0.0 %"]),
		"P 1.2 less one tick of leak (0.6 x 0.01 / 1200) = 1.199995, Heat 210 + 2 log2(2) = 212.0; got %s" % [after])
	_check("1 readings: stage bar moves with pressure", strip.stage_progress() > 0.0 and strip.stage_progress() < 1.0, "progress %.4f" % strip.stage_progress())


## Catches: slots off by one, the toggle never clearing the hand, the highlight ignoring build
## mode, dimming that ignores the packed machines in the backpack.
func _check_hotbar() -> void:
	await _install(_fresh())
	var bar: Hotbar = _hud.get_node("Hotbar") as Hotbar
	var defs: Array[StringName] = []
	for i: int in 8:
		defs.append(bar.slot_def(i))
	var want: Array[StringName] = [&"solar_panel", &"power_pole", &"drill", &"smelter", &"crate", &"lab", &"regolith_oven", &""]
	_check("2 hotbar: first eight unlocked machines in data order", defs == want,
		"design 5.2 start machines in machines.json order, slot 8 empty; got %s" % [defs])
	_requests.clear()
	await _action(&"hotbar_2")
	_check("2 hotbar: key 2 asks for slot 2's machine", _requests == ([&"power_pole"] as Array[StringName]), "got %s" % [_requests])
	await _action(&"hotbar_2")
	_check("2 hotbar: key 2 again asks for an empty hand", _requests == ([&"power_pole", &""] as Array[StringName]), "got %s" % [_requests])
	EventBus.build_selection_changed.emit(&"drill", 0)
	await _frames(2)
	_check("2 hotbar: build_selection_changed(drill) moves the highlight to slot 3", bar.highlighted_index() == 2, "highlight %d" % bar.highlighted_index())
	var facings: Array[Vector2] = [bar.slot(2).facing]
	for r: int in [1, 2, 3]:
		EventBus.build_selection_changed.emit(&"drill", r)
		await _frames(2)
		facings.append(bar.slot(2).facing)
	var cam: Camera3D = get_viewport().get_camera_3d()
	var east_seen_from_south: Vector2 = Hotbar.facing_on_screen(1, cam)
	var turned: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(-90.0)), Vector3.ZERO)
	var probe: Camera3D = Camera3D.new()
	add_child(probe)
	probe.global_transform = turned
	var east_looking_east: Vector2 = Hotbar.facing_on_screen(1, probe)
	probe.queue_free()
	_check("2 hotbar: the held slot's arrow turns with each R and reads from the camera",
		facings == ([Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)] as Array[Vector2]) and bar.slot(0).facing == Vector2.ZERO
		and east_seen_from_south == Vector2(1, 0) and east_looking_east.is_equal_approx(Vector2(0, -1)),
		"camera faces north (-z): rotation 0 north is up, 1 east right, 2 south down, 3 west left; facing east, east is up; got %s, other slot %s, looking east %s"
		% [facings, bar.slot(0).facing, east_looking_east])
	EventBus.build_selection_changed.emit(&"", 0)
	await _frames(2)
	var framed: Array[int] = []
	for i: int in 8:
		if bar.slot(i).state != 0:
			framed.append(i)
	_check("2 hotbar: an empty hand clears the highlight, the arrow and every frame", bar.highlighted_index() == -1 and framed.is_empty() and bar.slot(2).facing == Vector2.ZERO,
		"highlight %d, framed slots %s, arrow %s" % [bar.highlighted_index(), framed, bar.slot(2).facing])
	var faded_before: bool = bar.slot_faded(2)
	Game.send(Cmd.take(Game.sim.lander_id(), &"drill", 2))
	await _frames(2)
	_check("2 hotbar: drill dimmed with an empty backpack, bright with 2 packed drills, solar still dimmed",
		faded_before and not bar.slot_faded(2) and bar.slot_faded(0), "before %s after %s solar %s" % [faded_before, bar.slot_faded(2), bar.slot_faded(0)])


## Catches: locked machines or the fixed lander listed, a click that leaves the menu open or does
## not reach the hotbar.
func _check_build_menu() -> void:
	await _install(_fresh())
	_modal.clear()
	_requests.clear()
	await _action(&"build_menu")
	var menu: BuildMenu = _hud.get_node("BuildMenu") as BuildMenu
	var expected: Array[StringName] = []
	for id: StringName in Game.data.machines:
		if not Game.data.machines[id].fixed and Game.sim.is_machine_unlocked(id):
			expected.append(id)
	var listed: Array[StringName] = menu.listed()
	_check("3 build menu: lists exactly the unlocked machines", menu.visible and listed == expected and listed.size() == 7,
		"design 5.2 starts with 7; want %s got %s" % [expected, listed])
	await _click(menu.entry_for(&"crate"))
	_check("3 build menu: a click asks for the machine and closes the menu", _requests == ([&"crate"] as Array[StringName]) and _modal == ([true, false] as Array[bool]) and not menu.visible,
		"requests %s modal %s visible %s" % [_requests, _modal, menu.visible])
	await _install(_fresh({}, ALL))
	var bar: Hotbar = _hud.get_node("Hotbar") as Hotbar
	_requests.clear()
	await _action(&"build_menu")
	var all: Array[StringName] = menu.listed()
	_check("3 build menu: all_unlocked lists every machine but the lander", all.size() == 24 and not all.has(&"lander") and all.has(&"water_extractor"),
		"design 8 lists 25 machines with the lander and the water extractor; got %d" % all.size())
	var no_icon: Array[String] = []
	for id: StringName in all:
		if ((menu.entry_for(id) as Node).get_node("Row/Tile/Icon") as TextureRect).texture == null:
			no_icon.append(String(id))
	_check("3 build menu: every machine shows its icon, not its initials", no_icon.is_empty(), "no icon in assets/ui/icons/machines for %s" % [no_icon])
	await _click(menu.entry_for(&"lab"))
	_check("3 build menu: a machine not on the bar goes into the chosen slot", bar.slot_def(bar.selected_index()) == &"lab" and _requests == ([&"lab"] as Array[StringName]),
		"slot %d holds %s, requests %s" % [bar.selected_index(), bar.slot_def(bar.selected_index()), _requests])


## Catches: tiles out of step with the backpack, shift-click ignored, cancel hitting the wrong row.
func _check_inventory() -> void:
	await _install(_fresh())
	var lander: int = Game.sim.lander_id()
	Game.send(Cmd.take(lander, &"iron_plate", 20))
	Game.send(Cmd.take(lander, &"copper_plate", 10))
	await _action(&"inventory")
	var inv: InventoryScreen = _hud.get_node("Inventory") as InventoryScreen
	var tiles: Array[ItemTile] = inv.backpack_tiles()
	var same: bool = tiles.size() == Game.sim.backpack_slots().size()
	var i: int = 0
	for slot: Dictionary in Game.sim.backpack_slots():
		if i < tiles.size() and (tiles[i].item != slot["item"] or tiles[i].count != int(slot["count"])):
			same = false
		i += 1
	_check("4 inventory: tiles match backpack_slots", same and _tile_pairs(tiles) == [["iron_plate", 20], ["copper_plate", 10]],
		"24 slots, iron 20 then copper 10 taken from the lander; got %s" % [_tile_pairs(tiles)])
	await _click(inv.recipe_row(&"gear"))
	var rows: Array[Control] = inv.queue_rows()
	_check("4 inventory: a click queues one gear", _backpack_count(&"iron_plate") == 18 and rows.size() == 1 and (rows[0].get_node("Count") as Label).text == UiText.COUNT % 1,
		"gear takes 2 iron plate: 20 - 2 = 18; got %d, rows %d" % [_backpack_count(&"iron_plate"), rows.size()])
	await _click(inv.recipe_row(&"gear"), true)
	rows = inv.queue_rows()
	_check("4 inventory: shift-click queues five", _backpack_count(&"iron_plate") == 8 and rows.size() == 2 and (rows[1].get_node("Count") as Label).text == UiText.COUNT % 5,
		"5 gears take 10: 18 - 10 = 8; got %d, rows %d" % [_backpack_count(&"iron_plate"), rows.size()])
	if rows.size() >= 2:
		await _click(rows[1].get_node("Cancel") as Control)
	rows = inv.queue_rows()
	_check("4 inventory: cancel on row 2 returns its inputs", _backpack_count(&"iron_plate") == 18 and rows.size() == 1 and (rows[0].get_node("Count") as Label).text == UiText.COUNT % 1,
		"8 + 10 = 18; got %d, rows %d" % [_backpack_count(&"iron_plate"), rows.size()])


## Catches: the panel showing a stale buffer after a take, the take hitting the wrong stack, the
## lander's fluids shown twice or not as value rows.
func _check_lander_panel() -> void:
	await _install(_fresh())
	var lander: int = Game.sim.lander_id()
	EventBus.machine_open_requested.emit(lander)
	await _frames(2)
	var panel: MachinePanel = _hud.get_node("MachinePanel") as MachinePanel
	var kit: Array = [["solar_panel", 2], ["power_pole", 6], ["drill", 2], ["smelter", 1], ["regolith_oven", 1], ["lab", 1],
		["iron_plate", 50], ["copper_plate", 25], ["ration", 1]]
	var from_view: Array = []
	for slot: Variant in Game.sim.machine_view(lander)["outputs"]:
		var sd: Dictionary = slot
		if sd["item"] != &"":
			from_view.append([String(sd["item"]), int(sd["count"])])
	var shown: Array = _tile_pairs(panel.output_tiles())
	_check("5 lander panel: storage shows the starting kit", panel.visible and shown == kit and shown == from_view,
		"design 10 kit in rules order; got %s" % [shown])
	var stats: Dictionary = panel.stat_texts()
	var fluid_box: Control = panel.get_node("Box/Left/Fluids") as Control
	_check("5 lander panel: Output, Oxygen 1200 and Water 300 as value rows, with no fluid tiles",
		stats == {"Output": "15.0 kW", "Oxygen": "1200", "Water": "300"} and stats.keys() == ["Output", "Oxygen", "Water"]
		and not fluid_box.visible and panel.warned_stats().is_empty(), "design 10 lander stock, 15 kW; got %s, tiles shown %s, warned %s" % [stats, fluid_box.visible, panel.warned_stats()])
	await _click(_tile_for(panel.output_tiles(), &"drill"))
	var left: Array = _tile_pairs(panel.output_tiles())
	_check("5 lander panel: clicking the drill stack moves it to the backpack and the panel updates",
		_backpack_count(&"drill") == 2 and _tile_for(panel.output_tiles(), &"drill") == null and _tile_pairs(panel.backpack_tiles()) == [["drill", 2]],
		"backpack drill %d, storage now %s" % [_backpack_count(&"drill"), left])
	await _click(_tile_for(panel.backpack_tiles(), &"drill"))
	_check("5 lander panel: clicking the backpack drill puts it back", _backpack_count(&"drill") == 0 and _tile_for(panel.output_tiles(), &"drill") != null,
		"backpack drill %d" % _backpack_count(&"drill"))


## Catches: no picker for a pick-mode crafter, a pick that sends the wrong recipe, a panel that
## keeps the id it opened first.
func _check_picker() -> void:
	var sim: Sim = _fresh({}, ALL)
	var id: int = int(sim.apply(Cmd.place(&"assembler", FREE_CELL, 0)).get("id", 0))
	await _install(sim)
	EventBus.machine_open_requested.emit(id)
	await _frames(2)
	var panel: MachinePanel = _hud.get_node("MachinePanel") as MachinePanel
	var names: Array[String] = []
	var circuit: Button = null
	for b: Button in panel.pick_buttons():
		names.append(b.text)
		if b.get_meta(&"recipe", &"") == &"circuit":
			circuit = b
	_check("6 picker: an assembler shows its unlocked recipes", panel.machine_id == id and names.size() == 7 and circuit != null,
		"design 9: gear, wire, circuit, frame, dark dust, survey pack, atmosphere pack; got %s" % [names])
	await _click(circuit)
	var set_events: Array[Dictionary] = _of_type(Events.RECIPE_SET)
	_check("6 picker: choosing Circuit sends set_recipe", Game.sim.machine_view(id).get("recipe") == &"circuit" and set_events.size() == 1 and circuit != null and circuit.button_pressed,
		"recipe %s, recipe_set events %d" % [Game.sim.machine_view(id).get("recipe"), set_events.size()])


## Catches: parts listed from the cost alone, delivered counts read once and never refreshed, a
## blocked reason that never shows.
func _check_blueprint() -> void:
	await _install(_fresh())
	var lander: int = Game.sim.lander_id()
	Game.send(Cmd.take(lander, &"copper_plate", 3))
	var r: Dictionary = Game.send(Cmd.place(&"solar_panel", FREE_CELL, 0))
	var id: int = int(r.get("id", 0))
	EventBus.look_target_changed.emit({"kind": "blueprint", "id": id, "def": &"solar_panel"})
	await _frames(2)
	var prompt: LookPrompt = _hud.get_node("Prompt") as LookPrompt
	var view: Dictionary = Game.sim.blueprint_view(id)
	var texts: Array[PackedStringArray] = prompt.part_texts()
	var counts: Array[String] = []
	for t: PackedStringArray in texts:
		counts.append(t[1])
	var needed: Dictionary = view.get("needed", {})
	var delivered: Dictionary = view.get("delivered", {})
	var from_view: Array[String] = []
	for key: Variant in needed:
		from_view.append("%d/%d" % [int(delivered.get(key, 0)), int(needed[key])])
	_check("7 blueprint: each part shows delivered over needed", r.get("built") == false and prompt.visible and counts == (["3/4", "0/2"] as Array[String]) and counts == from_view,
		"design 8 solar panel costs 4 copper, 2 iron; 3 copper carried; got %s, view %s" % [counts, from_view])
	_check("7 blueprint: names and keys", texts.size() == 2 and texts[0][0] == Game.data.item(&"copper_plate").name and prompt.key_texts().has("%s %s" % [UiText.key_label(&"interact"), UiText.ADD_PARTS]),
		"keys %s" % [prompt.key_texts()])
	Game.send(Cmd.take(lander, &"iron_plate", 1))
	Game.send(Cmd.contribute(id))
	await _frames(2)
	counts.clear()
	for t: PackedStringArray in prompt.part_texts():
		counts.append(t[1])
	_check("7 blueprint: counts follow a delivery", counts == (["3/4", "1/2"] as Array[String]), "one iron added; got %s" % [counts])
	_check("7 blueprint: no blocked line while blueprint_view.blocked is empty", view.has("blocked") and StringName(str(view["blocked"])) == &"" and prompt.blocked_text() == ""
		and UiText.error_label(&"fluid_mix", Game.data, &"") == "Fluids would mix", "view %s, prompt '%s'" % [view, prompt.blocked_text()])
	EventBus.look_target_changed.emit({"kind": "none"})


## Catches: no stock rows on the lander's prompt or panel, rows read once and never refreshed, the
## low line taken as "under" when rules.lander_low says "at or under", the line read from anywhere
## but data, a notice repeated on every refill while low, none at zero, one for a game that starts
## low, a refill that leaves a meter short or is refused without saying so or naming the wrong fluid.
func _check_lander_stock() -> void:
	var quick: Dictionary = {"rules": {"survival": {"air_seconds": 10, "water_seconds": 10}}}
	await _install(_fresh(_merge(quick, {"rules": {"lander_stock": {"oxygen": 411, "water": 201}}})))
	var lander: int = Game.sim.lander_id()
	var prompt: LookPrompt = _hud.get_node("Prompt") as LookPrompt
	var notice: Toast = _hud.get_node("Notice") as Toast
	var toast: Toast = _hud.get_node("Toast") as Toast
	notice.hide()
	EventBus.look_target_changed.emit({"kind": "machine", "id": lander, "def": &"lander"})
	await _frames(2)
	var start: Array = [_pairs(prompt.part_texts()), Array(prompt.warned_parts()), notice.shown_text()]
	_check("30 lander stock: the lander's prompt shows its Oxygen and Water", start == [[["Oxygen", "411"], ["Water", "201"]], [], ""],
		"got %s" % [start])
	var seen: Array = []
	for n: int in [200, 20, 20]:
		notice.hide()
		toast.hide()
		_step(n)
		Game.send(Cmd.refill())
		await _frames(2)
		seen.append([_pairs(prompt.part_texts()), Array(prompt.warned_parts()), notice.shown_text(), notice.shown_caption(), toast.shown_text()])
	_check("30 lander stock: one notice as each fluid falls under its line, none while it stays under",
		seen == [[[["Oxygen", "401"], ["Water", "101"]], [], "", "", ""],
			[[["Oxygen", "400"], ["Water", "91"]], ["Oxygen", "Water"], "Oxygen and Water low", "Lander", ""],
			[[["Oxygen", "399"], ["Water", "81"]], ["Oxygen", "Water"], "", "", ""]],
		"air 10 s at 1 Oxygen a second, Water 10 s at 100 a meter; refills after 200, 20, 20 ticks take 10/100, 1/10, 1/10 from 411/201; lines 400 and 100 from rules.lander_low, 400 itself reads low; got %s" % [seen])
	EventBus.look_target_changed.emit({"kind": "none"})
	await _install(_fresh(_merge(quick, {"rules": {"lander_stock": {"oxygen": 15, "water": 150}}})))
	notice.hide()
	EventBus.look_target_changed.emit({"kind": "machine", "id": lander, "def": &"lander"})
	await _frames(2)
	var loaded: Array = [_pairs(prompt.part_texts()), Array(prompt.warned_parts()), notice.shown_text()]
	_step(200)
	Game.send(Cmd.refill())
	await _frames(2)
	var water_low: Array = [notice.shown_text(), toast.shown_text()]
	_check("30 lander stock: a game that starts low shows it in the rows but sends no notice, the next fall does",
		loaded == [[["Oxygen", "15"], ["Water", "150"]], ["Oxygen"], ""] and water_low == ["Water low", ""],
		"15 is under 400 from the start; the refill takes 10 and 100, so Water goes 150 to 50; got %s then %s" % [loaded, water_low])
	EventBus.look_target_changed.emit({"kind": "none"})
	EventBus.machine_open_requested.emit(lander)
	await _frames(2)
	var panel: MachinePanel = _hud.get_node("MachinePanel") as MachinePanel
	var refill: Button = panel.get_node("Box/Left/Actions/Refill") as Button
	notice.hide()
	toast.hide()
	_step(200)
	await _click(refill)
	var part: Array = [panel.stat_texts(), Array(panel.warned_stats()), notice.shown_text(), toast.shown_text(), _meter_seconds()]
	var notice_rect: Rect2 = notice.get_global_rect()
	_check("30 refill: a refill the lander cannot cover says which meters are short, and the stock reaching 0 says so once, above the panel",
		part == [{"Output": "15.0 kW", "Oxygen": "0", "Water": "0"}, ["Oxygen", "Water"], "Out of Oxygen and Water", "Air and Water not full", [5.0, 5.0]]
		and not notice_rect.intersects(panel.get_global_rect()),
		"5 Oxygen buys 5 s of Air, 50 Water half a meter; got %s, notice %s, panel %s" % [part, notice_rect, panel.get_global_rect()])
	notice.hide()
	toast.hide()
	await _click(refill)
	var refused: Array = [toast.shown_text(), notice.shown_text(), _meter_seconds()]
	_check("30 refill: a refill at an empty lander names the fluids it is out of", refused == ["Out of Oxygen and Water", "", [5.0, 5.0]],
		"lander_empty; got %s" % [refused])
	_hud.call(&"close_screen")
	await _frames(2)
	EventBus.look_target_changed.emit({"kind": "machine", "id": lander, "def": &"lander"})
	EventBus.command_refused.emit(&"lander_empty", {})
	await _frames(20)
	var toast_rect: Rect2 = toast.get_global_rect()
	var prompt_rect: Rect2 = prompt.get_global_rect()
	_check("30 refill: the toast drops below the lander's prompt instead of covering its rows",
		toast.visible and prompt.visible and toast_rect.position.y >= prompt_rect.end.y + 8.0 and absf(toast_rect.get_center().x - 960.0) <= 1.0,
		"toast %s, prompt %s" % [toast_rect, prompt_rect])
	EventBus.look_target_changed.emit({"kind": "none"})
	await _frames(20)
	_check("30 refill: with no prompt the toast goes back to its place under the crosshair", is_equal_approx(toast.get_global_rect().position.y, 596.0),
		"crosshair at 540, toast 56 below; got %s" % [toast.get_global_rect()])


## Catches: a notice that fires again each time a stock trickling in by pipe climbs back over its
## line and the next refill pulls it under, at the low line and at empty. Two minutes each of a
## water extractor piped into the lander's Water port: refilled every second the shown Water is over
## its line of 100, then refilled every second from 4. Water is a 40 s meter, so a second of it
## costs 2.5 Water against the extractor's 2 a second, and the stock goes back and forth across the
## line. It never climbs a full meter (100) clear, so each line reports once.
func _check_stock_hover() -> void:
	var notice: Toast = _hud.get_node("Notice") as Toast
	var got: Array = []
	var falls: Array[int] = []
	for start: int in [110, 4]:
		var over: Dictionary = {"rules": {"survival": {"water_seconds": 40}, "lander_stock": {"water": start}}}
		await _install(_fresh(over, ALL))
		var built: bool = bool(Game.send(Cmd.place(&"water_extractor", Vector2i(3, 1), 0)).get("ok", false)) \
			and bool(Game.send(Cmd.place(&"pipe", Vector2i(3, 0), 0)).get("ok", false))
		var line: float = 100.0 if start > 100 else 0.0
		var notices: Array[String] = []
		var crossings: int = 0
		var peak: float = 0.0
		notice.hide()
		for second: int in 120:
			_step(20)
			await _frames(1)
			var before: float = _shown_water()
			peak = maxf(peak, before)
			if before > line:
				Game.send(Cmd.refill())
			await _frames(1)
			var after: float = _shown_water()
			if before > line and after <= line:
				crossings += 1
			if notice.visible:
				notices.append(notice.shown_text())
				notice.hide()
		got.append([built, notices, crossings >= 10, peak < line + 100.0])
		falls.append(crossings)
	_check("30 lander stock: a stock that hovers at its low line or at nothing for two minutes gives one notice each",
		got == [[true, ["Water low"], true, true], [true, ["Out of Water"], true, true]],
		"[built, notices, at least 10 falls through the line, never a full meter clear] for Water from 110 against the line of 100, then from 4 against nothing; falls %s; got %s" % [falls, got])
	_hud.call(&"close_screen")


## Catches: the refusal a player meets first when piping the lander, a pipe joining its Oxygen and
## Water ports, reaching the player with no label or with fluids that are not the ones in the
## refusal's detail; build mode's refusals, which carry only the code, losing their label.
func _check_fluid_mix() -> void:
	await _install(_fresh({}, ALL))
	var toast: Toast = _hud.get_node("Toast") as Toast
	var e: Dictionary = Game.sim.entity(Game.sim.lander_id())
	var def: GameData.MachineDef = Game.data.machine(&"lander")
	var ports: Array[Dictionary] = Grid.place_ports(def.fluid_ports, def.size, e["origin"], int(e["rotation"]))
	var outsides: Array[Vector2i] = []
	for p: Dictionary in ports:
		outsides.append(p["outside"])
	var laid: Array[bool] = []
	for cell: Vector2i in [Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3), Vector2i(3, 2), Vector2i(3, 1)]:
		laid.append(bool(UiKit.send(Cmd.place(&"pipe", cell, 0)).get("ok", false)))
	toast.hide()
	var r: Dictionary = UiKit.send(Cmd.place(&"pipe", Vector2i(3, 0), 0))
	await _frames(1)
	var named: String = toast.shown_text()
	_check("31 fluid mix: a pipe joining the lander's Oxygen line to its Water port is refused, and the toast names both fluids",
		outsides == ([Vector2i(0, 3), Vector2i(3, 0)] as Array[Vector2i]) and not laid.has(false) and r.get("error") == &"fluid_mix"
		and r.get("fluids") == ([&"oxygen", &"water"] as Array[StringName]) and toast.visible and named == "Oxygen and Water would mix",
		"lander at -2,-2: Oxygen port outside 0,3, Water port outside 3,0; ports %s, laid %s, got %s %s '%s'" % [outsides, laid, r.get("error"), r.get("fluids"), named])
	toast.hide()
	EventBus.command_refused.emit(&"fluid_mix", {})
	await _frames(1)
	var bare: Array[String] = [toast.shown_text(), UiText.error_label(&"fluid_mix", Game.data, &"", {"fluids": []}),
		UiText.error_label(&"fluid_mix", Game.data, &"", {"fluids": [&"water"]}),
		UiText.error_label(&"fluid_mix", Game.data, &"", {"fluids": [&"water", &"iron_plate"]})]
	_check("31 fluid mix: with no detail, or one that does not name two fluids, the toast says Fluids would mix",
		bare == (["Fluids would mix", "Fluids would mix", "Fluids would mix", "Fluids would mix"] as Array[String]),
		"a refusal with no detail, an empty list, one fluid, a fluid and an item; got %s" % [bare])
	var three: String = UiText.error_label(&"fluid_mix", Game.data, &"", {"fluids": [&"oxygen", &"pfc_gas", &"water"]})
	_check("31 fluid mix: three fluids are all named, in the detail's order", three == "Oxygen, PFC gas and Water would mix",
		"ascending ids oxygen, pfc_gas, water; got '%s'" % three)


## Catches: a toast that never hides, a label table missing a code, needs_stage without the stage.
func _check_toast() -> void:
	await _install(_fresh())
	var toast: Toast = _hud.get_node("Toast") as Toast
	EventBus.command_refused.emit(&"blocked", {})
	await _frames(1)
	_check("8 toast: blocked shows its label", toast.visible and toast.shown_text() == str(UiText.ERRORS[&"blocked"]), "got '%s'" % toast.shown_text())
	EventBus.build_selection_changed.emit(&"water_pump", 0)
	EventBus.command_refused.emit(&"needs_stage", {})
	await _frames(1)
	var want: String = UiText.NEEDS_STAGE % _stage_name(4)
	_check("8 toast: needs_stage names the stage from data", toast.shown_text() == want, "want '%s' got '%s'" % [want, toast.shown_text()])
	await _frames(150)
	_check("8 toast: hidden again after about two seconds", not toast.visible, "visible %s after 2.5 s" % toast.visible)
	EventBus.build_selection_changed.emit(&"", 0)
	var world_codes: Array[String] = []
	for code: StringName in [&"out_of_reach", &"player_inside", &"bad_save"]:
		EventBus.command_refused.emit(code, {})
		await _frames(1)
		world_codes.append(toast.shown_text())
	_check("8 toast: build mode's own refusals and the world's unreadable save have plain labels", world_codes == (["Too far", "In the way", "Could not read the save"] as Array[String]),
		"got %s" % [world_codes])
	await _frames(150)
	var warned_before: int = _warnings_about("no_such_code")
	EventBus.command_refused.emit(&"no_such_code", {})
	EventBus.command_refused.emit(&"no_such_code", {})
	await _frames(1)
	_check("8 toast: a code with no label shows nothing and is logged once", not toast.visible and _warnings_about("no_such_code") - warned_before == 1,
		"visible %s '%s', warnings %d" % [toast.visible, toast.shown_text(), _warnings_about("no_such_code") - warned_before])


## Catches: a banner that fires on the sim's stage event instead of the moment, or shows the id.
func _check_banner() -> void:
	await _install(_fresh({"planet": {"start": {"pressure_kpa": 2.5}}}))
	var banner: Label = _hud.get_node("Banner") as Label
	_step(1)
	await _frames(2)
	var fired: Array[Dictionary] = _of_type(Events.STAGE)
	_check("9 banner: the sim's stage event alone shows nothing", fired.size() == 1 and not banner.visible,
		"2.5 kPa start passes the first stage only; events %d, banner visible %s" % [fired.size(), banner.visible])
	EventBus.stage_moment_started.emit(&"blue_sky")
	await _frames(2)
	_check("9 banner: stage_moment_started shows the stage name", banner.visible and banner.text == _stage_name(0), "text '%s'" % banner.text)
	await _frames(400)
	_check("9 banner: fades out", not banner.visible, "visible %s" % banner.visible)


## Catches: true sent again when one screen replaces another, false never sent.
func _check_modal() -> void:
	await _install(_fresh())
	_modal.clear()
	await _action(&"inventory")
	await _action(&"build_menu")
	EventBus.machine_open_requested.emit(Game.sim.lander_id())
	await _frames(2)
	var open_now: String = _screen_name()
	await _action(&"pause")
	_check("10 modal: three screens in a row then Esc give true once and false once",
		_modal == ([true, false] as Array[bool]) and open_now == "MachinePanel" and _screen_name() == "",
		"modal %s, open was %s" % [_modal, open_now])
	_modal.clear()
	await _action(&"build_menu")
	await _action(&"build_menu")
	await _action(&"inventory")
	await _action(&"inventory")
	await _action(&"research")
	await _action(&"research")
	await _action(&"planet")
	await _action(&"planet")
	_check("10 modal: the same key opens and closes each screen", _modal == ([true, false, true, false, true, false, true, false] as Array[bool]), "modal %s" % [_modal])


## Catches: E closing the machine panel and the player's poll of the same press reopening it, a
## click on the world while a screen is open reaching build mode.
func _check_e_race() -> void:
	await _install(_fresh())
	var lander: int = Game.sim.lander_id()
	var stand: StandIn = StandIn.new()
	stand.open_id = lander
	add_child(stand)
	var panel: MachinePanel = _hud.get_node("MachinePanel") as MachinePanel
	_modal.clear()
	EventBus.machine_open_requested.emit(lander)
	await _frames(2)
	await _physics_input(&"interact", true)
	await _frames(3)
	var held_modal: Array[bool] = _modal.duplicate()
	var held_opens: int = stand.opens
	var held_visible: bool = panel.visible
	await _physics_input(&"interact", false)
	await _frames(2)
	_check("13 E: E closes the panel, the same press polled by the player does not reopen it, false waits for the key to come up",
		held_modal == ([true] as Array[bool]) and held_opens == 0 and not held_visible and _modal == ([true, false] as Array[bool]) and not panel.visible,
		"while held: modal %s, opens %d, visible %s; after release: modal %s, visible %s" % [held_modal, held_opens, held_visible, _modal, panel.visible])
	await _physics_input(&"interact", true)
	await _frames(2)
	await _physics_input(&"interact", false)
	await _frames(2)
	_check("13 E: a new E press with nothing open opens the panel", stand.opens == 1 and panel.visible and _modal == ([true, false, true] as Array[bool]),
		"opens %d, visible %s, modal %s" % [stand.opens, panel.visible, _modal])
	_hud.call(&"close_screen")
	await _frames(2)
	await _action(&"build_menu")
	var menu: Control = _hud.get_node("BuildMenu") as Control
	var before: int = stand.clicks
	await _physics_input(&"primary", true)
	var mb: InputEventMouseButton = InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	mb.position = Vector2(40, 540)
	mb.global_position = mb.position
	get_viewport().push_input(mb, true)
	await _frames(2)
	await _physics_input(&"primary", false)
	await _frames(2)
	_check("13 click: a click on the world beside the open build menu reaches nothing", stand.clicks == before and menu.visible,
		"player clicks %d -> %d, menu visible %s" % [before, stand.clicks, menu.visible])
	_hud.call(&"close_screen")
	stand.queue_free()
	await _frames(2)


## Catches: a node state out of step with research_view, a click on a locked node sending a
## command, paid counts that do not follow the lab's rounds, a lab status that never clears, the
## build menu's New marker never clearing.
func _check_research() -> void:
	await _install(_fresh({}, FREE))
	await _action(&"research")
	var screen: ResearchScreen = _hud.get_node("Research") as ResearchScreen
	var view: Dictionary = Game.sim.research_view()
	var mismatched: Array[String] = []
	for row: Dictionary in view["techs"]:
		var node: TechNode = screen.node_for(row["id"])
		var clickable: bool = row["state"] == &"open" or row["state"] == &"current"
		if node == null or node.state != row["state"] or node.disabled == clickable:
			mismatched.append(String(row["id"]))
	var texts: Array[String] = []
	for id: StringName in [&"automation", &"logistics", &"sorting", &"power_storage", &"hydrology", &"fluid_handling"]:
		texts.append(screen.node_for(id).state_text())
	_check("14 research: every node's state and clickability follow research_view", screen.visible and mismatched.is_empty()
		and texts == (["Ready", "Ready", "Needs Logistics", "Needs Automation", "Needs Ice processing", "Needs Air sampling, Life support"] as Array[String]),
		"techs.json needs; mismatched %s, texts %s" % [mismatched, texts])
	var spills: Array[String] = []
	for row: Dictionary in view["techs"]:
		var tn: TechNode = screen.node_for(row["id"])
		for node: Node in tn.find_children("*", "Label", true, false):
			var label: Label = node as Label
			var font: Font = label.get_theme_font(&"font")
			var w: float = font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size(&"font_size")).x
			if label.is_visible_in_tree() and (w > label.size.x or not tn.get_global_rect().encloses(label.get_global_rect())):
				spills.append("%s '%s' %.0f px in %.0f" % [row["id"], label.text, w, label.size.x])
	_check("14 research: every label's whole text fits inside its tech's node", spills.is_empty(), "; ".join(spills))
	var cells: Array[Vector2i] = [screen.cell_of(&"automation"), screen.cell_of(&"life_support"), screen.cell_of(&"sorting"), screen.cell_of(&"fluid_handling"), screen.cell_of(&"hydrology")]
	_check("14 research: one column per depth, rows by the mean row of needs, a line per need",
		cells == ([Vector2i(0, 0), Vector2i(0, 2), Vector2i(1, 3), Vector2i(2, 1), Vector2i(4, 0)] as Array[Vector2i]) and screen.line_count() == 10,
		"three roots in data order, sorting under the three Automation techs, fluid handling second under air sampling, ten needs in techs.json; got %s, lines %d" % [cells, screen.line_count()])
	var gap_left: float = screen.node_for(&"automation").position.x + screen.node_for(&"automation").size.x
	var gap_right: float = screen.node_for(&"sorting").position.x
	var lanes: Array[float] = [screen.upright_of(&"automation"), screen.upright_of(&"logistics")]
	_check("14 research: two techs in one column send their lines down separate uprights", lanes[0] != lanes[1]
		and lanes[0] > gap_left and lanes[0] < gap_right and lanes[1] > gap_left and lanes[1] < gap_right,
		"Automation and Logistics both feed column 1; gap %.0f..%.0f, uprights %s" % [gap_left, gap_right, lanes])
	_events.clear()
	await _click(screen.node_for(&"sorting"))
	_check("14 research: a click on a locked tech sends nothing", _of_type(Events.RESEARCH_STARTED).is_empty() and Game.sim.research_view()["current"] == &"",
		"events %d, current '%s'" % [_of_type(Events.RESEARCH_STARTED).size(), Game.sim.research_view()["current"]])
	await _click(screen.node_for(&"logistics"))
	var started: Array[Dictionary] = _of_type(Events.RESEARCH_STARTED)
	var node: TechNode = screen.node_for(&"logistics")
	_check("14 research: a click on a ready tech starts it, and with no lab it says so", started.size() == 1 and started[0]["tech"] == &"logistics"
		and node.state == &"current" and node.state_text() == UiText.NO_LAB, "events %s, state %s '%s'" % [started, node.state, node.state_text()])
	var lab: int = int(Game.send(Cmd.place(&"lab", FREE_CELL, 0)).get("id", 0))
	await _frames(2)
	var no_pack: String = node.state_text()
	Game.sim.backpack.add(&"survey_pack", 20)
	Game.send(Cmd.put(lab, &"survey_pack", 20))
	await _frames(2)
	_check("14 research: the label names the missing pack, then clears when the lab holds it",
		no_pack == UiText.NO_PACK_IN_LABS % "Survey pack" and node.state_text() == "Researching", "got '%s' then '%s'" % [no_pack, node.state_text()])
	_step(59)
	await _frames(1)
	var p59: String = node.paid_texts()[0]
	_step(1)
	await _frames(1)
	var p60: String = node.paid_texts()[0]
	_step(60)
	await _frames(1)
	var p120: String = node.paid_texts()[0]
	_check("14 research: paid follows the lab's 3 s rounds", [p59, p60, p120] == ["0/15", "1/15", "2/15"],
		"lab 3 s = 60 ticks at full power, Logistics costs 15; got %s %s %s" % [p59, p60, p120])
	await _click(node)
	var stopped: StringName = Game.sim.research_view()["current"]
	await _click(node)
	_check("14 research: a click on the current tech stops it, paid packs stay", stopped == &"" and Game.sim.research_view()["current"] == &"logistics" and node.paid_texts()[0] == "2/15",
		"after first click '%s', after second '%s', paid %s" % [stopped, Game.sim.research_view()["current"], node.paid_texts()[0]])
	_events.clear()
	_step(13 * 60)
	await _frames(2)
	var notice: Toast = _hud.get_node("Notice") as Toast
	_check("14 research: research_done shows a notice with the tech name and one icon per unlock",
		_of_type(Events.RESEARCH_DONE).size() == 1 and notice.shown_text() == "Logistics" and notice.icon_count() == 2 and node.state == &"done" and node.disabled
		and screen.node_for(&"sorting").state_text() == "Ready", "13 more rounds; belt and inserter; notice '%s' icons %d, state %s, sorting '%s'"
		% [notice.shown_text(), notice.icon_count(), node.state, screen.node_for(&"sorting").state_text()])
	await _action(&"build_menu")
	var menu: BuildMenu = _hud.get_node("BuildMenu") as BuildMenu
	var marked: Array[String] = []
	for id: StringName in menu.listed():
		if (menu.entry_for(id) as BuildEntry).is_marked_new():
			marked.append(String(id))
	await _action(&"build_menu")
	await _action(&"build_menu")
	var still: Array[String] = []
	for id: StringName in menu.listed():
		if (menu.entry_for(id) as BuildEntry).is_marked_new():
			still.append(String(id))
	_check("14 research: New marks the unlocked machines until the build menu has closed once", marked == (["belt", "inserter"] as Array[String]) and still.is_empty(),
		"first open %s, after close and reopen %s" % [marked, still])
	_hud.call(&"close_screen")
	await _install(_fresh({}, FREE))
	Game.sim.research.load_state(Game.sim, {"done": ["automation"]})
	await _action(&"research")
	var loaded: PackedStringArray = (_hud.get_node("Research") as ResearchScreen).node_for(&"automation").paid_texts()
	_check("14 research: a done tech shows its whole cost paid, even with no paid count saved", loaded == PackedStringArray(["10/10"]),
		"Automation costs 10 Survey packs; got %s" % [loaded])
	_hud.call(&"close_screen")
	await _install(_fresh({}, FREE))
	Game.sim.research.load_state(Game.sim, {"done": ["automation", "air_sampling"]})
	await _action(&"research")
	var half: String = (_hud.get_node("Research") as ResearchScreen).node_for(&"fluid_handling").state_text()
	_check("14 research: a tech with two needs names only the one still open", half == "Needs Life support",
		"Fluid handling needs Air sampling and Life support, Air sampling done; got '%s'" % half)
	_hud.call(&"close_screen")


## Catches: a tree wider than the screen drawn off its edges, a scroll area that cannot reach the
## last column, a HUD plate drawn under an open screen, a plate hidden when no screen meets it.
func _check_screen_fit() -> void:
	var window: Window = get_window()
	var size_before: Vector2i = window.size
	window.size = Vector2i(1600, 900)
	await _frames(3)
	var seen: Rect2 = get_viewport().get_visible_rect()
	var results: Array[String] = []
	var ok: bool = true
	for extra: bool in [false, true]:
		var over: Dictionary = {"techs": {"techs": {"deep_test": {"name": "Deep test", "cost": {"survey_pack": 1}, "needs": ["hydrology"]}}}} if extra else {}
		await _install(_fresh(over, FREE))
		await _action(&"research")
		await _frames(2)
		var screen: ResearchScreen = _hud.get_node("Research") as ResearchScreen
		var scroll: ScrollContainer = screen.scroll_box()
		var tree_w: float = (scroll.get_node("Tree") as Control).size.x
		var bar: HScrollBar = scroll.get_h_scroll_bar()
		var last: TechNode = screen.node_for(&"deep_test" if extra else &"hydrology")
		scroll.scroll_horizontal = int(bar.max_value)
		await _frames(2)
		var panel: Rect2 = screen.get_global_rect()
		var area: Rect2 = _hud.call(&"screen_area")
		var inside: bool = area.grow(-screen.screen_margin + 0.5).encloses(panel) and seen.encloses(area)
		var reach: bool = scroll.get_global_rect().grow(0.5).encloses(last.get_global_rect())
		var scrolls: bool = bar.visible and bar.max_value >= tree_w if extra else not bar.visible
		var column: int = screen.cell_of(last.tech_id).x if last != null else -1
		var hotbar: Rect2 = (_hud.get_node("Hotbar") as Control).get_global_rect()
		var lowest: float = 0.0
		for n: Node in scroll.get_node("Tree/Nodes").get_children():
			lowest = maxf(lowest, (n as Control).get_global_rect().end.y)
		var bar_gap: float = bar.get_global_rect().position.y - lowest if bar.visible else INF
		results.append("%d columns: panel %s in %s, hotbar %s, tree %.0f wide, bar %s max %.0f, %.0f px under the lowest node, down bar %s, last node %s"
			% [column + 1, panel, area, hotbar, tree_w, bar.visible, bar.max_value, bar_gap, scroll.get_v_scroll_bar().visible, last.get_global_rect()])
		if not (inside and reach and scrolls and column == (5 if extra else 4)) or scroll.get_v_scroll_bar().visible or panel.intersects(hotbar) or bar_gap < screen.scroll_gap - 0.5:
			ok = false
		var covered: PackedStringArray = _hud.call(&"covered_plates")
		var under: Array[String] = _plates_under(panel.grow(float(_hud.get(&"screen_gap")) - 0.5))
		var steady: bool = true
		for i: int in 4:
			await _frames(1)
			if _hud.call(&"covered_plates") != covered:
				steady = false
		results.append("covered %s, plates under the panel %s, steady %s" % [covered, under, steady])
		if covered.is_empty() or not under.is_empty() or not steady:
			ok = false
		_hud.call(&"close_screen")
		await _frames(2)
		var after: PackedStringArray = _hud.call(&"covered_plates")
		if not after.is_empty():
			ok = false
			results.append("still covered after closing: %s" % [after])
	_check("26 fit: at 1600x900 the tree fits five columns above the hotbar, scrolls to a sixth with a gap over its scroll bar, and hides the plates it covers", ok and seen.size == Vector2(1920, 1080),
		"visible rect %s; %s" % [seen, "; ".join(results)])
	await _install(_fresh({}, ALL))
	var smelter: int = int(Game.send(Cmd.place(&"smelter", FREE_CELL, 0)).get("id", 0))
	var met: Array[String] = []
	var covers: Array[String] = []
	for which: Variant in [&"build_menu", &"inventory", &"research", &"planet", smelter, Game.sim.lander_id(), &"pause"]:
		if which is int:
			EventBus.machine_open_requested.emit(int(which))
			await _frames(3)
		else:
			await _action(StringName(which))
		await _frames(2)
		var open: Control = _hud.call(&"open_screen") as Control
		var panel_rect: Rect2 = open.get_global_rect() if open != null else Rect2()
		for plate_name: String in _plates_under(panel_rect.grow(float(_hud.get(&"screen_gap")) - 0.5)):
			met.append("%s under or against %s" % [plate_name, open.name])
		if panel_rect.intersects((_hud.get_node("Hotbar") as Control).get_global_rect()):
			met.append("%s meets the hotbar" % open.name)
		var hidden: PackedStringArray = _hud.call(&"covered_plates")
		covers.append("%s %s" % [open.name, hidden])
		for plate_name: String in hidden:
			var shown_at: Rect2 = _plate(plate_name).get_meta(&"shown_rect", Rect2())
			if not panel_rect.grow(float(_hud.get(&"screen_gap"))).intersects(shown_at):
				met.append("%s hidden with %s clear of where it shows" % [plate_name, open.name])
		_hud.call(&"close_screen")
		await _frames(2)
	_check("26 fit: on every screen, no plate shows under the panel, none hides needlessly, and the hotbar stays clear", met.is_empty(), "%s; %s" % ["; ".join(met), ", ".join(covers)])
	window.size = size_before
	await _frames(3)


## Catches: a scrolling list whose edge cuts a row, at the top or the end of its travel, at either
## window size.
func _check_whole_rows() -> void:
	var window: Window = get_window()
	var size_before: Vector2i = window.size
	var results: Array[String] = []
	var ok: bool = true
	for s: Vector2i in [Vector2i(1920, 1080), Vector2i(1600, 900)]:
		window.size = s
		await _frames(3)
		await _install(_fresh({}, ALL))
		await _action(&"build_menu")
		var menu: BuildMenu = _hud.get_node("BuildMenu") as BuildMenu
		var build_cut: String = await _cut_rows(menu.scroll_box(), menu.get_node("Box/Scroll/Grid") as Container, 5)
		_hud.call(&"close_screen")
		await _action(&"inventory")
		var inv: InventoryScreen = _hud.get_node("Inventory") as InventoryScreen
		var craft_cut: String = await _cut_rows(inv.recipe_scroll(), inv.get_node("Box/Right/Scroll/List") as Container, 4)
		_hud.call(&"close_screen")
		await _frames(2)
		results.append("%s: build menu %s, crafting %s" % [s, build_cut, craft_cut])
		if not build_cut.begins_with("ok") or not craft_cut.begins_with("ok"):
			ok = false
	window.size = size_before
	await _frames(3)
	_check("29 whole rows: the build menu shows 5 whole rows and the crafting list 4, at the top and the end of their scroll, at 1920x1080 and 1600x900", ok,
		"; ".join(results))


## Catches: a line that skips a column drawn through the nodes of the column it skips, a line
## through a node it does not join, two techs' lines sharing a stretch that leads to different
## techs, at either window size.
func _check_research_lines() -> void:
	var window: Window = get_window()
	var size_before: Vector2i = window.size
	var results: Array[String] = []
	var ok: bool = true
	var long_route: PackedVector2Array = PackedVector2Array()
	for s: Vector2i in [Vector2i(1920, 1080), Vector2i(1600, 900)]:
		window.size = s
		await _frames(3)
		await _install(_fresh({}, FREE))
		await _action(&"research")
		await _frames(2)
		var screen: ResearchScreen = _hud.get_node("Research") as ResearchScreen
		var rects: Dictionary = {}
		for key: Variant in Game.data.techs:
			var node: TechNode = screen.node_for(StringName(key))
			rects[StringName(key)] = Rect2(node.position, node.size)
		var segs: Array = []
		var problems: Array[String] = []
		for key: Variant in Game.data.techs:
			var to: StringName = StringName(key)
			for from: StringName in Game.data.tech(to).needs:
				var pts: PackedVector2Array = screen.route(from, to)
				var a: Rect2 = rects[from]
				var b: Rect2 = rects[to]
				if pts.size() < 2 or pts[0] != Vector2(a.end.x, a.get_center().y) or pts[pts.size() - 1] != Vector2(b.position.x, b.get_center().y):
					problems.append("%s>%s ends %s" % [from, to, pts])
					continue
				for i: int in pts.size() - 1:
					var p: Vector2 = pts[i]
					var q: Vector2 = pts[i + 1]
					if p.x != q.x and p.y != q.y:
						problems.append("%s>%s slants %s %s" % [from, to, p, q])
					var seg: Rect2 = Rect2(p, Vector2.ZERO).expand(q).grow(1.0)
					for id: Variant in rects:
						var first_on_from: bool = id == from and i == 0
						var last_on_to: bool = id == to and i == pts.size() - 2
						if not first_on_from and not last_on_to and seg.intersects(rects[id]):
							problems.append("%s>%s crosses %s at %s %s" % [from, to, id, p, q])
					segs.append([from, to, p, q])
		for i: int in segs.size():
			for j: int in range(i + 1, segs.size()):
				var u: Array = segs[i]
				var v: Array = segs[j]
				if u[0] == v[0] or u[1] == v[1]:
					continue
				var shared: float = _shared_length(u[2], u[3], v[2], v[3])
				if shared > 0.0:
					problems.append("%s>%s and %s>%s share %.0f px" % [u[0], u[1], v[0], v[1], shared])
		if s == Vector2i(1920, 1080):
			long_route = screen.route(&"life_support", &"fluid_handling")
		results.append("%s: %s" % [s, "ok" if problems.is_empty() else "; ".join(problems)])
		if not problems.is_empty():
			ok = false
		_hud.call(&"close_screen")
		await _frames(2)
	window.size = size_before
	await _frames(3)
	var want: PackedVector2Array = PackedVector2Array([Vector2(290, 562), Vector2(338, 562), Vector2(687, 562), Vector2(687, 467), Vector2(708, 467)])
	_check("32 research lines: no line meets a node it does not join, and lines to different techs share no stretch, at 1920x1080 and 1600x900",
		ok and long_route == want, "Life support to Fluid handling runs through the gap under Air sampling at y 562 and turns up beside Fluid handling; got %s; %s"
		% [long_route, "; ".join(results)])


## Pixels two axis-aligned segments run along each other.
func _shared_length(p0: Vector2, p1: Vector2, q0: Vector2, q1: Vector2) -> float:
	if p0.y == p1.y and q0.y == q1.y and p0.y == q0.y:
		return minf(maxf(p0.x, p1.x), maxf(q0.x, q1.x)) - maxf(minf(p0.x, p1.x), minf(q0.x, q1.x))
	if p0.x == p1.x and q0.x == q1.x and p0.x == q0.x:
		return minf(maxf(p0.y, p1.y), maxf(q0.y, q1.y)) - maxf(minf(p0.y, p1.y), minf(q0.y, q1.y))
	return 0.0


## "ok, n rows" when `scroll` shows `rows` whole rows of `list` with its edges on row edges, at the
## top and at the end of its travel; otherwise what is cut.
func _cut_rows(scroll: ScrollContainer, list: Container, rows: int) -> String:
	var view: Rect2 = scroll.get_global_rect()
	var problems: Array[String] = []
	var shown: Array[int] = []
	for at_end: bool in [false, true]:
		scroll.scroll_vertical = 100000 if at_end else 0
		await _frames(2)
		var tops: Dictionary = {}
		for c: Node in list.get_children():
			var r: Rect2 = (c as Control).get_global_rect()
			var top_in: bool = r.position.y >= view.position.y - 0.5 and r.position.y < view.end.y - 0.5
			var end_in: bool = r.end.y > view.position.y + 0.5 and r.end.y <= view.end.y + 0.5
			if top_in != end_in:
				problems.append("%s cut at %s (view %s)" % [c.name, r, view])
			elif top_in:
				tops[roundi(r.position.y)] = r.end.y
		var first: float = INF
		var last: float = -INF
		for y: Variant in tops:
			first = minf(first, float(y))
			last = maxf(last, float(tops[y]))
		if absf(first - view.position.y) > 0.5 or absf(last - view.end.y) > 0.5:
			problems.append("rows span %.0f..%.0f in a view of %.0f..%.0f" % [first, last, view.position.y, view.end.y])
		shown.append(tops.size())
	scroll.scroll_vertical = 0
	if problems.is_empty() and shown == ([rows, rows] as Array[int]):
		return "ok, %d rows" % rows
	return "%s rows shown; %s" % [shown, "; ".join(problems)]


func _plate(plate_name: String) -> Control:
	return _hud.get_node(str(PLATES[plate_name])) as Control


## Names of the HUD plates showing that meet `r`.
func _plates_under(r: Rect2) -> Array[String]:
	var out: Array[String] = []
	for plate_name: String in PLATES:
		var plate: Control = _plate(plate_name)
		if plate != null and plate.is_visible_in_tree() and plate.get_global_rect().intersects(r):
			out.append(plate_name)
	return out


## Catches: a change per minute with the wrong sign, unit or time base, or one that keeps an old
## change after the reading stops.
func _check_planet_rates() -> void:
	await _install(_fresh(NO_LEAK))
	await _action(&"planet")
	var screen: PlanetScreen = _hud.get_node("Planet") as PlanetScreen
	var order: Array[StringName] = screen.reading_order()
	var locked: PackedStringArray = screen.reading_texts(&"shield")
	var first: PackedStringArray = screen.reading_texts(&"pressure")
	_check("15 planet: seven readings in design order, the four not in the demo read Locked",
		order == ([&"heat", &"pressure", &"humidity", &"shield", &"soil", &"life", &"oxygen"] as Array[StringName]) and locked == PackedStringArray(["Locked", "", ""])
		and first == PackedStringArray(["0.60 kPa", "", "60 kPa"]), "order %s, shield %s, pressure %s" % [order, locked, first])
	Game.sim.planet.add_terraform(&"pressure", 0.6)
	_step(600)
	await _frames(2)
	var up: Array = [screen.reading_texts(&"pressure")[1], screen.reading_texts(&"heat")[1], screen.reading_texts(&"humidity")[1]]
	_step(600)
	await _frames(2)
	var flat: Array = [screen.reading_texts(&"pressure")[1], screen.reading_texts(&"heat")[1]]
	Game.sim.planet.add_terraform(&"pressure", -0.6)
	_step(600)
	await _frames(2)
	var down: Array = [screen.reading_texts(&"pressure")[1], screen.reading_texts(&"heat")[1]]
	_check("15 planet: change per minute over the last 30 s, signed, in the reading's unit",
		up == ["+1.20 kPa/min", "+4.0 K/min", "0.0 %/min"] and flat == ["0.00 kPa/min", "0.0 K/min"] and down == ["-1.20 kPa/min", "-4.0 K/min"],
		"0.6 kPa in 30 s = 1.2 a minute, Heat 210 + 2 log2(1.2/0.6) = 212 so 2 K in 30 s; got %s, %s, %s" % [up, flat, down])
	_hud.call(&"close_screen")


## Catches: a rule built from the wrong data (a per-minute rate shown per tick, a stage factor
## missed, thresholds out of order or split), a hover that does not switch the rule or a click
## that does not keep it, the panel changing size as the rule changes.
func _check_planet_rule() -> void:
	await _install(_fresh())
	await _action(&"planet")
	var screen: PlanetScreen = _hud.get_node("Planet") as PlanetScreen
	var heat: Array = screen.rule_texts()
	var size_heat: Vector2 = screen.size
	_check("27 planet rule: opens on Heat, what raises it and the stages at its thresholds", heat == [&"heat", "Heat", [
		["Raised by", ""], ["Thicker air", "+2 K each time Pressure doubles"], ["Dark dust", "+0.02 K each"], ["PFC gas", "+0.005 K each"],
		["At", ""], ["240 K", "Clouds"], ["273 K", "Thaw, First rain"]]],
		"design 4.1 Heat = 210 + forcing + 2 log2(P / 0.6); dust spreader 0.02 K and PFC emitter 0.005 K per unit; got %s" % [heat])
	_move_mouse(screen.reading_row(&"pressure").get_global_rect().get_center())
	await _frames(2)
	var pressure: Array = screen.rule_texts()
	var size_pressure: Vector2 = screen.size
	_check("27 planet rule: hovering Pressure shows its sources, its leak and its thresholds in order", pressure == [&"pressure", "Pressure", [
		["Raised by", ""], ["Carbonate", "+0.005 kPa each"], ["Dry ice", "+0.5 kPa/min at 240 K or more, 1.5 kPa in all"],
		["Lowered by", ""], ["Leak", "-1 %/min of the Pressure above 0.6 kPa"],
		["At", ""], ["Above 0.61 kPa", "Thaw, First rain"], ["2 kPa", "Blue sky"], ["6.3 kPa", "Soft suit"]]] and size_pressure == size_heat,
		"design 4.2: oven 0.005 kPa per Carbonate, dry ice 0.5 kPa a minute from 240 K, 1 %% a minute above 0.6 kPa; size %s then %s; got %s" % [size_heat, size_pressure, pressure])
	_move_mouse(Vector2(4, 600))
	await _frames(2)
	var back: StringName = screen.rule_texts()[0]
	await _click(screen.reading_row(&"humidity"))
	_move_mouse(Vector2(4, 600))
	await _frames(2)
	var water: Array = screen.rule_texts()
	_check("27 planet rule: leaving falls back to the reading clicked last, and Water's rule doubles after Thaw", back == &"heat" and water == [&"humidity", "Water", [
		["Raised by", ""], ["Ice", "+0.25 % each, 0.5 % after Thaw"], ["Ground melt", "+2 %/min after Thaw"], ["At", ""], ["100 %", "First rain"]]],
		"Thaw doubles humidity_factor and adds 2 %%/min ground melt; after leaving %s; got %s" % [back, water])
	_move_mouse(screen.reading_row(&"shield").get_global_rect().get_center())
	await _frames(2)
	var shield: Array = screen.rule_texts()
	_check("27 planet rule: a locked reading has no rule", shield == [&"shield", "Shield", [["Locked", ""]]], "got %s" % [shield])
	_move_mouse(Vector2(4, 600))
	_hud.call(&"close_screen")
	await _frames(2)


## Catches: a stage row marked fired before the sim fires it, the day read from the clock instead
## of the fire tick, condition bars not measured from the start value, stage hovers left unfilled.
func _check_stages() -> void:
	await _install(_fresh(NO_LEAK))
	Game.sim.planet.add_terraform(&"pressure", 0.7)
	_step(1)
	await _action(&"planet")
	var screen: PlanetScreen = _hud.get_node("Planet") as PlanetScreen
	var row: Array = screen.stage_texts(&"blue_sky")
	var cond: Array = (row[1] as Array)[0]
	_check("16 stages: a condition bar runs from the start value to the threshold", row[0] == "Not yet" and is_equal_approx(float(cond[0]), 0.5)
		and cond[1] == "1.30 / 2 kPa" and is_equal_approx(float(cond[0]), float(Game.sim.next_stage()["progress"])),
		"(1.3 - 0.6) / (2 - 0.6) = 0.5; got %s" % [row])
	var thaw: Array = (screen.stage_texts(&"thaw")[1] as Array)
	_check("16 stages: one bar per condition", thaw.size() == 2 and (screen.stage_texts(&"first_rain")[1] as Array).size() == 3, "thaw %d bars" % thaw.size())
	var opens: Array[String] = [screen.stage_row(&"blue_sky").tooltip_text, screen.stage_row(&"clouds").tooltip_text, screen.stage_row(&"soft_suit").tooltip_text]
	_check("16 stages: each row's hover says what the stage opens, numbers from data", opens == ([
		"The air sampler starts working.",
		"The dry ice vents and adds 1.5 kPa of Pressure. Solar panels drop from 5 kW to 4 kW.",
		"Suit air lasts 360 s, up from 180 s."] as Array[String]), "got %s" % [opens])
	var locked: Control = screen.locked_row()
	_check("16 stages: the next tier is one Locked row", (locked.get_node("Box/Head/Name") as Label).text == "Locked" and (locked.get_node("Box/Head/Index") as Label).text == "6",
		"five demo stages then 6")
	_hud.call(&"close_screen")
	var day: Dictionary = {"planet": {"start": {"pressure_kpa": 2.5, "day_seconds": 59.95}, "day": {"seconds": 60, "light_seconds": 40, "ramp_seconds": 5}}}
	await _install(_fresh(day))
	await _action(&"planet")
	var before: Array = screen.stage_texts(&"blue_sky")
	_step(1)
	await _frames(2)
	var fired: Array = screen.stage_texts(&"blue_sky")
	var style: StringName = screen.stage_row(&"blue_sky").theme_type_variation
	_step(1200)
	await _frames(2)
	var later: Array = screen.stage_texts(&"blue_sky")
	var clock: int = int(Game.sim.time_of_day()["day"])
	_check("16 stages: Not yet while the conditions hold but the sim has not fired it, then the day it fired",
		before[0] == "Not yet" and float(((before[1] as Array)[0] as Array)[0]) == 1.0 and fired[0] == "Day 2" and style == &"StageRowFired" and later[0] == "Day 2" and clock == 3,
		"start tick 1199 of a 1200-tick day fires at tick 1 on day 2; the clock is on day 3 after 1200 more; got %s, %s, %s, clock %d" % [before[0], fired[0], later[0], clock])
	_hud.call(&"close_screen")


## Catches: a settings toggle that never reaches the sim, a meter row shown while switched off.
func _check_settings() -> void:
	await _install(_fresh())
	await _action(&"pause")
	var pause: PauseMenu = _hud.get_node("PauseMenu") as PauseMenu
	await _click(pause.button("Settings"))
	var screen: SettingsScreen = _hud.get_node("Settings") as SettingsScreen
	var opened: String = _screen_name()
	await _click(screen.toggle_button(&"air", false))
	await _frames(2)
	var meters: MetersPanel = _hud.get_node("Meters") as MetersPanel
	var off: Array = [Settings.air_enabled, bool(Game.sim.meters()["air"]["on"]), meters.is_row_visible(&"air"), meters.is_row_visible(&"water")]
	await _click(screen.toggle_button(&"air", true))
	await _frames(2)
	var on: Array = [Settings.air_enabled, bool(Game.sim.meters()["air"]["on"]), meters.is_row_visible(&"air")]
	_check("17 settings: Air off reaches the sim and hides the row, on brings both back", opened == "Settings" and off == [false, false, false, true] and on == [true, true, true],
		"screen %s, off %s, on %s" % [opened, off, on])
	await _click(screen.quality_button(&"fog", 1))
	_check("17 settings: Fog Low sets fog_quality 1", Settings.fog_quality == 1 and screen.quality_button(&"fog", 1).button_pressed and not screen.quality_button(&"fog", 2).button_pressed,
		"fog_quality %d" % Settings.fog_quality)
	await _action(&"pause")
	_check("17 settings: Esc goes back to the pause menu", _screen_name() == "PauseMenu", "open %s" % _screen_name())
	_hud.call(&"close_screen")
	await _frames(2)


## Catches: the menu not pausing the game or not putting it back, Load offered with no save, New
## game acting without asking. Save is never pressed here: it would write over the player's save.
func _check_pause_menu() -> void:
	await _install(_fresh())
	Game.paused = false
	await _action(&"pause")
	var pause: PauseMenu = _hud.get_node("PauseMenu") as PauseMenu
	var paused_open: bool = Game.paused
	var save_off: bool = not pause.button("Save").disabled
	var load_off: bool = pause.button("Load").disabled == not Game.has_save()
	var sim_before: Sim = Game.sim
	await _click(pause.button("NewGame"))
	var asked: bool = pause.asking == &"new_game" and Game.sim == sim_before and not pause.button("NewGame").visible
	await _click(pause.get_node("Box/Confirm/Row/No") as Control)
	var back: bool = pause.asking == &"" and pause.button("NewGame").visible
	await _action(&"pause")
	var paused_after: bool = Game.paused
	Game.paused = true
	_check("18 pause menu: pauses while open and restores after, Load follows Game.has_save, New game asks once",
		paused_open and not paused_after and save_off and load_off and asked and back and _screen_name() == "",
		"paused open %s after %s, save ok %s, load ok %s, asked %s, back %s" % [paused_open, paused_after, save_off, load_off, asked, back])


## Catches: the pause menu opening over another screen, Esc not closing the top screen.
func _check_esc() -> void:
	await _install(_fresh())
	await _action(&"inventory")
	await _action(&"pause")
	var after_one: String = _screen_name()
	await _action(&"pause")
	var after_two: String = _screen_name()
	await _action(&"research")
	var research_blocked: String = _screen_name()
	await _action(&"pause")
	await _action(&"planet")
	await _action(&"pause")
	var planet_closed: String = _screen_name()
	_check("19 Esc: closes the open screen first, opens the pause menu only with none open, other keys wait",
		after_one == "" and after_two == "PauseMenu" and research_blocked == "PauseMenu" and planet_closed == "",
		"inventory + Esc -> '%s', Esc -> '%s', T on pause -> '%s', planet + Esc -> '%s'" % [after_one, after_two, research_blocked, planet_closed])


## Catches: a low meter that never changes colour, thresholds off by a tick, a pulse that never runs.
func _check_meters() -> void:
	await _install(_fresh({"rules": {"survival": {"air_seconds": 10}}}))
	var meters: MetersPanel = _hud.get_node("Meters") as MetersPanel
	var styles: Array[StringName] = []
	for n: int in [150, 1, 29, 1]:
		_step(n)
		await _frames(1)
		styles.append(meters.bar_style(&"air"))
	var low_alpha: float = 1.0
	for i: int in 40:
		await _frames(1)
		low_alpha = minf(low_alpha, meters.bar_alpha(&"air"))
	_check("20 meters: Air turns amber under a quarter and red under a tenth",
		styles == ([&"MeterBar", &"MeterBarLow", &"MeterBarLow", &"MeterBarCritical"] as Array[StringName]),
		"10 s = 200 ticks: 50 left is a quarter, 49 is under; 20 left is a tenth, 19 under; got %s" % [styles])
	_check("20 meters: the red bar pulses", low_alpha < 0.8, "lowest alpha over 40 frames %.2f" % low_alpha)


## Catches: the Air bar jumping to its new length before the Soft suit moment, or never growing.
func _check_soft_suit() -> void:
	await _install(_fresh({"planet": {"start": {"pressure_kpa": 6.5}}}))
	var meters: MetersPanel = _hud.get_node("Meters") as MetersPanel
	var start: float = meters.bar_width(&"air")
	_step(1)
	await _frames(2)
	var fired: float = meters.bar_width(&"air")
	EventBus.stage_moment_started.emit(&"soft_suit")
	await _frames(100)
	var grown: float = meters.bar_width(&"air")
	_check("21 meters: Soft suit grows the Air bar over its moment", start == 190.0 and fired == 190.0 and grown == 380.0
		and float(Game.sim.meters()["air"]["full_seconds"]) == 360.0, "180 s to 360 s doubles 190 px; got %.0f, %.0f, %.0f" % [start, fired, grown])


## Catches: a blackout leaving a screen open, a pack marker on the wrong side when the pack is
## behind the camera, a distance from the wrong point, a marker drawn on the pack it marks or on a
## HUD plate, a marker for a pack the look prompt already names.
func _check_blackout_and_markers() -> void:
	await _install(_fresh({"rules": {"survival": {"air_seconds": 10}}}))
	Game.send(Cmd.take(Game.sim.lander_id(), &"iron_plate", 5))
	await _action(&"inventory")
	_step(405)
	await _frames(2)
	var black: Array[Dictionary] = _of_type(Events.BLACKOUT)
	_check("22 blackout: closes the open screen", black.size() == 1 and _screen_name() == "" and not bool(_hud.call(&"is_modal")),
		"200 ticks of air then 200 at zero; blackouts %d, open '%s'" % [black.size(), _screen_name()])
	var pack: int = int(black[0]["pack"]) if not black.is_empty() else 0
	Game.send(Cmd.set_pack_position(pack, [8, 0, 6]))
	await _frames(2)
	var markers: PackMarkers = _hud.get_node("PackMarkers") as PackMarkers
	var cam: Camera3D = get_viewport().get_camera_3d()
	var got: Array = []
	for m: Dictionary in markers.marks():
		got.append([m["position"], m["text"], m["edge"]])
	var ahead: Dictionary = markers.place(cam, Vector3(0, 0, -10))
	var left: Dictionary = markers.place(cam, Vector3(-30, 0, -10))
	var behind: Dictionary = markers.place(cam, Vector3(0, 0, 10))
	_check("22 pack marker: behind and right of the camera sits on the right edge", got == [[Vector2(1864, 540), "10 m", true]],
		"camera at the origin facing -Z, edge inset 56; (8, 0, 6) is behind on the right, sqrt(64 + 36) = 10 m; got %s" % [got])
	_check("22 pack marker: ahead above the pack with its text above it, far left on the left edge, straight behind lifted above the hotbar",
		ahead["position"] == Vector2(960, 418) and ahead["text"] == "10 m" and not ahead["edge"] and ahead["label_above"] and left["position"] == Vector2(56, 540)
		and left["text"] == "32 m" and behind["position"] == Vector2(960, 933),
		("75 deg fov on 1080 rows: f = 540 / tan 37.5 = 703.7 px; the pack's top corner nearest the camera, 1.31 m up at 9.64 m, sits at 540 - 1.31 x 703.7 / 9.64 = 444.4,"
		+ " so 444.4 - 10 gap - 16 half diamond = 418; sqrt(900 + 100) = 31.6; behind would sit at 1080 - 56 = 1024, on the hotbar (top 980); its arrow's outline ends"
		+ " 13 + 24 + 3.5 = 40.5 px below its centre, which must stay 6 px above the hotbar, so floor(974 - 40.5) = 933; ahead %s, left %s, behind %s")
		% [ahead, left, behind])
	var near: Dictionary = markers.place(cam, Vector3(0.5, -1.7, -3.5))
	var edge_near: Dictionary = markers.place(cam, Vector3(1.0, -1.7, 2.0))
	_check("22 pack marker: none for a pack in view within reach, still one for a pack within reach behind", bool(near["hidden"]) and not bool(edge_near["hidden"]) and edge_near["edge"],
		"InteractRay 4 m; (0.5, -1.7, -3.5) is in view, nearest point of its box sqrt(0.14^2 + 0.39^2 + 3.14^2) = 3.2 m; (1, -1.7, 2) is behind; got %s, %s" % [near, edge_near])
	EventBus.look_target_changed.emit({"kind": "machine", "id": Game.sim.lander_id(), "def": &"lander"})
	await _frames(2)
	var keep_out: Array[Rect2] = []
	var kept: Array[String] = []
	for path: String in ["Readings", "TopRight/Clock", "TopRight/Power", "TopRight/Tracker", "Meters", "Hotbar", "Prompt", "Toast", "Notice"]:
		var part: Control = _hud.get_node(path) as Control
		if part.is_visible_in_tree():
			keep_out.append(part.get_global_rect())
			kept.append(path)
	var prompt: Rect2 = (_hud.get_node("Prompt") as Control).get_global_rect()
	var f: float = 540.0 / tan(deg_to_rad(cam.fov * 0.5))
	var on_prompt: Vector3 = Vector3((prompt.get_center().x - 960.0) * 30.0 / f, (540.0 - prompt.get_center().y - 26.0) * 29.64 / f - 1.31, -30.0)
	var moved: Dictionary = markers.place(cam, on_prompt)
	var moved_rect: Rect2 = markers.mark_rect(moved)
	_check("22 pack marker: a marker that would sit on the look prompt moves above it", not bool(moved["hidden"]) and not bool(moved["edge"])
		and moved_rect.end.y <= prompt.position.y - markers.keep_gap + 0.5 and not moved_rect.intersects(markers.pack_box(cam, on_prompt)),
		"pack at %s puts the marker's centre on the prompt %s; got %s drawn over %s" % [on_prompt, prompt, moved, moved_rect])
	var screen: Rect2 = Rect2(Vector2.ZERO, Vector2(1920, 1080))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var bad: Array[String] = []
	for i: int in 400:
		var world: Vector3 = Vector3(rng.randf_range(-60.0, 60.0), rng.randf_range(-30.0, 30.0), rng.randf_range(-60.0, 60.0))
		var m: Dictionary = markers.place(cam, world)
		if bool(m["hidden"]):
			continue
		var drawn: Rect2 = markers.mark_rect(m)
		var clear: bool = screen.encloses(drawn)
		for r: Rect2 in keep_out:
			if r.grow(markers.keep_gap - 0.5).intersects(drawn):
				clear = false
		if not clear:
			bad.append("%s -> %s" % [world, drawn])
	_check("22 pack marker: for 400 seeded pack spots, the marker, its arrow and its text stay on screen and off every HUD plate in view",
		bad.is_empty() and kept.has("Readings") and kept.has("TopRight/Clock") and kept.has("Meters") and kept.has("Hotbar") and kept.has("Prompt")
		and keep_out == (_hud.call(&"marker_keep_out") as Array[Rect2]),
		"seed 7; keep out %s; %d bad, first %s" % [kept, bad.size(), bad[0] if not bad.is_empty() else "none"])
	rng.seed = 11
	var covers: Array[String] = []
	var shown_near: Array[String] = []
	var counts: Dictionary = {"shown": 0, "hidden in reach": 0, "hidden out of reach": 0, "partly behind": 0, "off screen": 0}
	for i: int in 400:
		var ahead_m: float = rng.randf_range(1.0, 60.0) if i % 2 == 0 else rng.randf_range(1.0, 8.0)
		var bearing: float = deg_to_rad(rng.randf_range(-70.0, 70.0))
		var world: Vector3 = Vector3(sin(bearing) * ahead_m, rng.randf_range(-6.0, 1.0), -cos(bearing) * ahead_m)
		var box: Rect2 = Rect2()
		var behind_any: bool = false
		var corner_in: bool = false
		for corner: int in 8:
			var c: Vector3 = world + Vector3(0.36 if (corner & 1) != 0 else -0.36, 1.31 if (corner & 2) != 0 else 0.0, 0.36 if (corner & 4) != 0 else -0.36)
			if cam.is_position_behind(c):
				behind_any = true
				continue
			var s: Vector2 = cam.unproject_position(c)
			corner_in = corner_in or screen.has_point(s)
			box = Rect2(s, Vector2.ZERO) if corner == 0 else box.expand(s)
		var in_view: bool = not behind_any and box.intersects(screen)
		var nearest: Vector3 = Vector3.ZERO.clamp(world - Vector3(0.36, 0.0, 0.36), world + Vector3(0.36, 1.31, 0.36))
		var m: Dictionary = markers.place(cam, world)
		if behind_any and not (corner_in and nearest.length() <= 4.0):
			counts["partly behind"] = int(counts["partly behind"]) + 1
			continue
		if not in_view and not corner_in:
			counts["off screen"] = int(counts["off screen"]) + 1
			continue
		if nearest.length() <= 4.0:
			if bool(m["hidden"]):
				counts["hidden in reach"] = int(counts["hidden in reach"]) + 1
			else:
				shown_near.append("%s at %.1f m" % [world, nearest.length()])
			continue
		if bool(m["hidden"]):
			counts["hidden out of reach"] = int(counts["hidden out of reach"]) + 1
			continue
		counts["shown"] = int(counts["shown"]) + 1
		var drawn: Rect2 = markers.mark_rect(m)
		var on_plate: bool = false
		for r: Rect2 in keep_out:
			on_plate = on_plate or r.grow(markers.keep_gap - 0.5).intersects(drawn)
		if drawn.intersects(box) or not screen.encloses(drawn) or on_plate:
			covers.append("%s: marker %s, pack %s" % [world, drawn, box])
	_check("22 pack marker: for 400 seeded packs in view, the marker never meets the pack or a HUD plate on screen and is gone within reach",
		covers.is_empty() and shown_near.is_empty() and int(counts["shown"]) >= 120 and int(counts["hidden in reach"]) >= 20
		and int(counts["hidden out of reach"]) * 20 <= int(counts["shown"]),
		"seed 11, the pack's box 0.72 x 1.31 x 0.72 m projected by its 8 corners, reach 4 m to its nearest point; %s; %d covering, first %s; %d shown in reach, first %s"
		% [counts, covers.size(), covers[0] if not covers.is_empty() else "none", shown_near.size(), shown_near[0] if not shown_near.is_empty() else "none"])
	EventBus.look_target_changed.emit({"kind": "none"})


## Catches: a HUD part drawn over the black screen, an Air meter that fades with the rest or not at
## all, a HUD left faded once the visor opens, a toast that ignores the fade, a HUD that fades with
## no visor there or keeps an old visor's value after it is gone.
func _check_blackout_fade() -> void:
	await _install(_fresh())
	EventBus.build_selection_changed.emit(&"drill", 1)
	EventBus.look_target_changed.emit({"kind": "machine", "id": Game.sim.lander_id(), "def": &"lander"})
	EventBus.command_refused.emit(&"blocked", {})
	await _frames(12)
	var before: Vector2 = _hud_alphas()
	var visor: FakeVisor = FakeVisor.new()
	add_child(visor)
	_hud.set(&"visor_path", _hud.get_path_to(visor))
	visor.blackout = 0.3
	await _frames(1)
	var parts_at_03: Array[float] = []
	for path: String in ["Crosshair", "Hotbar/Slot3", "PackMarkers", "Readings", "Toast", "Meters/Box/Water", "Meters/Box/Air"]:
		parts_at_03.append(snappedf(_alpha_of(_hud.get_node(path) as CanvasItem), 0.001))
	var off: Array[String] = []
	var at_black: Vector2 = Vector2(-1, -1)
	var steps: Array[float] = []
	for f: int in 96:
		steps.append(float(f + 1) / 96.0)
	for f: int in 72:
		steps.append(1.0)
	for f: int in 120:
		steps.append(1.0 - float(f + 1) / 120.0)
	for i: int in steps.size():
		var b: float = steps[i]
		visor.blackout = b
		await _frames(1)
		var want: Vector2 = Vector2(clampf(1.0 - b / 0.6, 0.0, 1.0), clampf((1.0 - b) / 0.4, 0.0, 1.0))
		var got: Vector2 = _hud_alphas()
		if absf(got.x - want.x) > 0.001 or absf(got.y - want.y) > 0.001:
			off.append("blackout %.3f: want %s got %s" % [b, want, got])
		if i == 95:
			at_black = got
	_check("28 blackout fade: the HUD follows the visor across a blackout, the Air meter last, nothing at full black, all back after",
		off.is_empty() and before == Vector2.ONE and at_black == Vector2.ZERO and _hud_alphas() == Vector2.ONE
		and parts_at_03 == ([0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 1.0] as Array[float]),
		("close 96 frames, hold 72, open 120; everything else 1 - b / 0.6, the Air meter (1 - b) / 0.4; at 0.3 crosshair, held slot, pack marker, readings, toast,"
		+ " water row then air row; got %s at 0.3, %s at black; %d frames off, first %s") % [parts_at_03, at_black, off.size(), off[0] if not off.is_empty() else "none"])
	visor.blackout = 1.0
	await _frames(1)
	var dark: Vector2 = _hud_alphas()
	remove_child(visor)
	visor.free()
	await _frames(1)
	var gone: Vector2 = _hud_alphas()
	_hud.set(&"visor_path", ^"../Visor")
	await _frames(1)
	_check("28 blackout fade: no visor, or one that is gone, leaves the HUD as it is", dark == Vector2.ZERO and gone == Vector2.ONE and _hud_alphas() == Vector2.ONE,
		"at black %s, after the visor is freed %s, with the default path and no visor %s" % [dark, gone, _hud_alphas()])
	EventBus.build_selection_changed.emit(&"", 0)
	EventBus.look_target_changed.emit({"kind": "none"})


## [brightest HUD part outside the Air row, the Air row] as drawn, each 0 to 1.
func _hud_alphas() -> Vector2:
	var air: CanvasItem = _hud.get_node("Meters/Box/Air") as CanvasItem
	var most: float = 0.0
	for c: CanvasItem in _drawn_items(_hud):
		if c == air or air.is_ancestor_of(c):
			continue
		most = maxf(most, _alpha_of(c))
	return Vector2(snappedf(most, 0.001), snappedf(_alpha_of(air), 0.001))


## The alpha `c` is drawn with: its own self_modulate times the modulate of it and every parent up
## to the HUD.
func _alpha_of(c: CanvasItem) -> float:
	var a: float = c.self_modulate.a
	var n: Node = c
	while n != null and n != _hud.get_parent():
		var ci: CanvasItem = n as CanvasItem
		if ci != null:
			a *= ci.modulate.a
		n = n.get_parent()
	return a


## Every visible item under `node` that draws something itself: not a plain layout container and
## not a bare Control with nothing drawn on it.
func _drawn_items(node: Node) -> Array[CanvasItem]:
	var out: Array[CanvasItem] = []
	for child: Node in node.get_children():
		var c: CanvasItem = child as CanvasItem
		if c == null or not c.is_visible_in_tree():
			continue
		var layout_only: bool = (c is BoxContainer or c is GridContainer or c is MarginContainer or c is ScrollContainer or c is CenterContainer
			or c is FlowContainer) or (c.get_class() == "Control" and c.get_script() == null and c.get_signal_connection_list(&"draw").is_empty())
		if not layout_only:
			out.append(c)
		out.append_array(_drawn_items(c))
	return out


## Catches: a cost count not warning when the backpack is short, a warning against the wrong item.
func _check_cost_chips() -> void:
	await _install(_fresh())
	var lander: int = Game.sim.lander_id()
	Game.send(Cmd.take(lander, &"copper_plate", 3))
	Game.send(Cmd.take(lander, &"iron_plate", 2))
	await _action(&"build_menu")
	var menu: BuildMenu = _hud.get_node("BuildMenu") as BuildMenu
	var shown: Array = []
	for c: CostChip in (menu.entry_for(&"solar_panel") as BuildEntry).chips():
		shown.append([String(c.item), c.count_text(), c.short, c.tooltip_text])
	_check("23 cost chips: count, warning when the backpack holds fewer, item name on hover",
		shown == [["copper_plate", "4", true, "Copper plate"], ["iron_plate", "2", false, "Iron plate"]],
		"solar panel 4 copper 2 iron; holding 3 copper, 2 iron; got %s" % [shown])
	await _action(&"inventory")
	var inv: InventoryScreen = _hud.get_node("Inventory") as InventoryScreen
	var gear: Array = []
	for c: CostChip in (inv.recipe_row(&"gear") as RecipeRow).chips():
		gear.append([String(c.item), c.count_text(), c.short])
	Game.send(Cmd.put(lander, &"iron_plate", 1))
	await _frames(2)
	for c: CostChip in (inv.recipe_row(&"gear") as RecipeRow).chips():
		gear.append([String(c.item), c.count_text(), c.short])
	_check("23 cost chips: the hand recipe list warns the same way", gear == [["iron_plate", "2", false], ["iron_plate", "2", true]],
		"gear needs 2 iron; 2 then 1 held; got %s" % [gear])
	_hud.call(&"close_screen")


## Catches: a hover drawn over a control, hover text left from the last control, a hover too long
## for its strip.
func _check_hover_box() -> void:
	var sim: Sim = _fresh({}, ALL)
	var battery: int = int(sim.apply(Cmd.place(&"battery", Vector2i(16, 10), 0)).get("id", 0))
	var assembler: int = int(sim.apply(Cmd.place(&"assembler", Vector2i(20, 10), 0)).get("id", 0))
	await _install(sim)
	await _action(&"build_menu")
	var menu: BuildMenu = _hud.get_node("BuildMenu") as BuildMenu
	var entry: BuildEntry = menu.entry_for(&"drill") as BuildEntry
	var box: HoverBox = _hud.get_node("HoverBox") as HoverBox
	var spots: Array = [[entry.get_global_rect().position + Vector2(120, 22), entry.tooltip_text],
		[entry.chips()[0].get_global_rect().get_center(), Game.data.item(&"gear").name]]
	var got: Array = []
	var ok: bool = true
	for spot: Variant in spots:
		_move_mouse(Vector2((spot as Array)[0]))
		await _frames(2)
		got.append(box.shown_text())
		if box.shown_text() != str((spot as Array)[1]) or not box.get_global_rect().is_equal_approx(box.strip_rect(menu)):
			ok = false
	_move_mouse(Vector2(4, 600))
	await _frames(2)
	var cleared: String = box.shown_text()
	_check("24 hover: with a screen open an entry's and a cost chip's hovers go in the strip, and leave with the mouse", ok and cleared == "" and entry.tooltip_text != "",
		"got %s, after leaving '%s'" % [got, cleared])
	_hud.call(&"close_screen")
	await _frames(2)
	var overlaps: Array[String] = []
	var long: Array[String] = []
	var tried: int = 0
	var label: Label = box.get_node("Text") as Label
	var strips: Array = []
	var strips_ok: bool = true
	for which: Variant in [&"build_menu", &"inventory", &"research", &"planet", Game.sim.lander_id(), battery, assembler, &"pause", &"settings", &"controls"]:
		if which is int:
			EventBus.machine_open_requested.emit(int(which))
			await _frames(3)
		elif which == &"settings" or which == &"controls":
			await _action(&"pause")
			await _click((_hud.get_node("PauseMenu") as PauseMenu).button("Settings" if which == &"settings" else "Controls"))
		else:
			await _action(StringName(which))
		await _frames(2)
		var panel: Control = _hud.call(&"open_screen") as Control
		if panel == null:
			overlaps.append("%s did not open" % [which])
			continue
		var has_hovers: bool = not _with_hovers(panel).is_empty()
		strips.append("%s %s/%s" % [panel.name, has_hovers, box.visible])
		if box.visible != has_hovers or box.has_strip(panel) != has_hovers:
			strips_ok = false
		var band: Rect2 = box.strip_rect(panel)
		_overlaps(panel, band, panel.get_global_rect(), overlaps, String(panel.name))
		for c: Control in _with_hovers(panel):
			var at: Vector2 = c.get_global_rect().get_center()
			if not panel.get_global_rect().has_point(at):
				continue
			_move_mouse(at)
			await _frames(1)
			tried += 1
			if box.shown_text() != "" and label.get_line_count() > 2:
				long.append("%s: %d lines '%s'" % [panel.name, label.get_line_count(), box.shown_text()])
		_move_mouse(Vector2(4, 600))
		_hud.call(&"close_screen")
		await _frames(2)
	_check("24 hover: no screen puts a control in its hover strip", overlaps.is_empty(), "; ".join(overlaps))
	_check("24 hover: every hover on every screen fits the strip's two lines", long.is_empty() and tried > 100, "%d hovers tried; %s" % [tried, "; ".join(long)])
	_check("24 hover: a screen shows its hover strip only when it has hovers, so Settings has one and Controls none",
		strips_ok and strips.has("Settings true/true") and strips.has("Controls false/false"), "[has hovers/strip shown] %s" % [", ".join(strips)])


## Adds to `out` each visible control under `node` whose visible part (clipped by `clip`) meets `band`.
func _overlaps(node: Node, band: Rect2, clip: Rect2, out: Array[String], where: String) -> void:
	for child: Node in node.get_children():
		var c: Control = child as Control
		if c == null or not c.is_visible_in_tree() or c.top_level:
			continue
		var r: Rect2 = c.get_global_rect().intersection(clip)
		if r.has_area() and r.intersects(band):
			out.append("%s/%s %s" % [where, c.name, r])
		_overlaps(c, band, r if c.clip_contents else clip, out, where)


func _with_hovers(node: Node) -> Array[Control]:
	var out: Array[Control] = []
	for child: Node in node.get_children():
		var c: Control = child as Control
		if c == null or not c.is_visible_in_tree():
			continue
		if c.tooltip_text != "":
			out.append(c)
		out.append_array(_with_hovers(c))
	return out


## Catches: a fixed-size machine panel, a panel opened for a belt with nothing in it, power and
## fluid rows read from the wrong keys of Sim.power_view and Sim.fluid_view, a charging battery
## shown as giving power.
func _check_panels() -> void:
	var sim: Sim = _fresh({"planet": {"start": {"day_seconds": 240}}}, {"free_build": true, "all_unlocked": true})
	var smelter: int = int(sim.apply(Cmd.place(&"smelter", FREE_CELL, 0)).get("id", 0))
	var solar: int = int(sim.apply(Cmd.place(&"solar_panel", Vector2i(30, 10), 0)).get("id", 0))
	sim.apply(Cmd.place(&"solar_panel", Vector2i(30, 13), 0))
	var pole: int = int(sim.apply(Cmd.place(&"power_pole", Vector2i(33, 12), 0)).get("id", 0))
	var battery: int = int(sim.apply(Cmd.place(&"battery", Vector2i(34, 13), 0)).get("id", 0))
	var lone: int = int(sim.apply(Cmd.place(&"battery", Vector2i(60, 10), 0)).get("id", 0))
	var tank: int = int(sim.apply(Cmd.place(&"tank", Vector2i(16, 20), 0)).get("id", 0))
	var belt: int = int(sim.apply(Cmd.place(&"belt", Vector2i(20, 10), 0)).get("id", 0))
	for i: int in 1200:
		sim.step()
	sim.drain_events()
	await _install(sim)
	var panel: MachinePanel = _hud.get_node("MachinePanel") as MachinePanel
	EventBus.machine_open_requested.emit(Game.sim.lander_id())
	await _frames(3)
	var lander_rect: Rect2 = panel.get_global_rect()
	EventBus.machine_open_requested.emit(smelter)
	await _frames(3)
	var smelter_rect: Rect2 = panel.get_global_rect()
	var screen: Rect2 = Rect2(Vector2.ZERO, Vector2(1920, 1080))
	_check("25 machine panel: sized to its contents and centred above the hotbar", screen.encloses(lander_rect) and smelter_rect.size.x < lander_rect.size.x
		and smelter_rect.size.y < lander_rect.size.y and absf(smelter_rect.get_center().x - 960.0) <= 1.0 and absf(lander_rect.get_center().y - 486.0) <= 1.0,
		"hotbar top 980, 8 px gap, so the area is 0..972 with its centre at 486; lander %s, smelter %s" % [lander_rect, smelter_rect])
	var shown: Dictionary = {}
	for id: int in [Game.sim.lander_id(), solar, pole, battery, lone, tank]:
		EventBus.machine_open_requested.emit(id)
		await _frames(3)
		shown[id] = panel.stat_texts() if panel.visible and panel.machine_id == id else {"not open": ""}
	_check("25 machine panel: the lander shows its output and its stock", shown[Game.sim.lander_id()] == {"Output": "15.0 kW", "Oxygen": "1200", "Water": "300"},
		"design 8 lander 15 kW day and night, design 10 stock untouched by 60 s with no refill; got %s" % [shown[Game.sim.lander_id()]])
	_check("25 machine panel: a solar panel shows its output and its network", shown[solar] == {"Output": "5.0 kW", "Supply": "10.0 kW", "Demand": "0.0 kW"},
		"5 kW in full sun at 240 s of a 480 s light, two panels on one pole; got %s" % [shown[solar]])
	_check("25 machine panel: a pole shows its network only", shown[pole] == {"Supply": "10.0 kW", "Demand": "0.0 kW"}, "got %s" % [shown[pole]])
	_check("25 machine panel: a charging battery shows its charge and reads Charging", shown[battery] == {"Charging": "10.0 kW", "Stored": "600 / 3000 kJ", "Supply": "10.0 kW", "Demand": "0.0 kW"},
		"10 kW spare at its 10 kW rate for 60 s = 600 kJ of 3000; got %s" % [shown[battery]])
	_check("25 machine panel: a battery off every network says so", shown[lone] == {"Output": "0.0 kW", "Stored": "0 / 3000 kJ", UiText.NO_NETWORK: ""},
		"no pole within reach; got %s" % [shown[lone]])
	_check("25 machine panel: a tank shows its network's fluid and fill", shown[tank] == {"Fluid": "Empty", "Amount": "0 / 1000"},
		"design 8 tank 1000 units, nothing in it; got %s" % [shown[tank]])
	_hud.call(&"close_screen")
	await _frames(2)
	EventBus.machine_open_requested.emit(belt)
	await _frames(2)
	_check("25 machine panel: a belt opens nothing", _screen_name() == "" and UiKit.panel_kind(Game.sim, belt) == &"" and UiKit.panel_kind(Game.sim, battery) == &"power",
		"open '%s'" % _screen_name())


# --- tracker, pins, goal tags, goal markers, controls -------------------------------------------

func _tracker() -> Tracker:
	return _hud.get_node("TopRight/Tracker") as Tracker


func _goal_marker() -> GoalMarker:
	return _hud.get_node("GoalMarker") as GoalMarker


## `sim` as a save brings it back with goal `goal` current ("" for every goal done) and the steps
## in `done` ticked.
func _at_goal(sim: Sim, goal: String, done: Array = []) -> Sim:
	var d: Dictionary = sim.to_dict()
	d["goals"] = {"goal": goal, "steps": done}
	return Sim.from_dict(d, sim.data)


func _set_goals(on: bool) -> void:
	Settings.goals_enabled = on
	Settings.changed.emit()
	await _frames(2)


func _right_click(target: Control) -> void:
	if target == null:
		return
	var pos: Vector2 = target.get_global_rect().get_center()
	_move_mouse(pos)
	await _frames(1)
	for pressed: bool in [true, false]:
		var mb: InputEventMouseButton = InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_RIGHT
		mb.pressed = pressed
		mb.position = pos
		mb.global_position = pos
		mb.button_mask = MOUSE_BUTTON_MASK_RIGHT if pressed else 0
		get_viewport().push_input(mb, true)
	await _frames(2)


## [label, value] per step row.
func _step_labels() -> Array:
	var out: Array = []
	for s: Variant in _tracker().step_texts():
		var row: Array = s
		out.append([row[0], row[1]])
	return out


## "kind:id" per pin, oldest first.
func _pin_ids(tracker: Tracker) -> Array:
	var out: Array = []
	for p: Dictionary in tracker.pins():
		out.append("%s:%s" % [p["kind"], p["id"]])
	return out


## [Goal-tagged machine ids, New-marked machine ids] in the open build menu.
func _menu_marks(menu: BuildMenu) -> Array:
	var goal: Array = []
	var fresh: Array = []
	for id: StringName in menu.listed():
		var entry: BuildEntry = menu.entry_for(id) as BuildEntry
		if entry.is_goal():
			goal.append(String(id))
		if entry.is_marked_new():
			fresh.append(String(id))
	return [goal, fresh]


func _recipe_tags(inv: InventoryScreen) -> Array:
	var out: Array = []
	for r: GameData.RecipeDef in Game.data.hand_recipes():
		var row: RecipeRow = inv.recipe_row(r.id) as RecipeRow
		if row != null and row.is_goal():
			out.append(String(r.id))
	return out


func _tech_tags(screen: ResearchScreen) -> Array:
	var out: Array = []
	for row: Dictionary in Game.sim.research_view()["techs"]:
		var node: TechNode = screen.node_for(row["id"])
		if node != null and node.is_goal():
			out.append(String(row["id"]))
	return out


## [kind, item or def or fluid] of a goals_view marker.
func _marker_pair(m: Dictionary) -> Array:
	for key: String in ["item", "def", "fluid"]:
		if m.has(key):
			return [String(m.get("kind", "")), String(m[key])]
	return [String(m.get("kind", "")), ""]


## Catches: a step type with no label template, a name read from the wrong table, a goal count off
## by one, a counted step without its value, a goal list left up once every goal is done.
func _check_goal_labels() -> void:
	var base: Sim = _fresh({}, FREE)
	var tracker: Tracker = _tracker()
	var bad: Array[String] = []
	var shown: Dictionary = {}
	var layout: Array[String] = []
	var currents: int = 0
	for g: GameData.GoalDef in base.data.goals:
		var before: Array = []
		for st: GameData.StepDef in g.steps:
			await _install(_at_goal(base, String(g.id), before))
			if before.is_empty():
				var texts: PackedStringArray = tracker.goal_texts()
				var labels: Array = _step_labels()
				shown[String(g.id)] = [texts[0], texts[1], labels]
				if texts[1] == "" or labels.size() != g.steps.size() or not tracker.parts_shown().has("Goal"):
					bad.append("%s %s %s" % [g.id, texts, labels])
				for l: Variant in labels:
					if str((l as Array)[0]) == "":
						bad.append("%s has an empty step label" % g.id)
			for p: String in _tracker_layout_problems(tracker):
				layout.append("%s/%s: %s" % [g.id, st.id, p])
			currents += 1
			before.append(String(st.id))
	_check("40 tracker: every goal in goals.json renders a name and a label for each step", bad.is_empty() and shown.size() == 18,
		"18 goals; %d bad, first %s" % [bad.size(), bad[0] if not bad.is_empty() else "none"])
	_check("40 tracker: with each step of each goal current in turn, no label is cut short, no fact runs past 3 lines and every tick box sits on its line",
		layout.is_empty() and currents == 47, "47 steps in goals.json, counted by hand; got %d; %d problems: %s" % [currents, layout.size(), "; ".join(layout.slice(0, 5))])
	var want: Dictionary = {
		"unpack": ["Goal 1/18", "Unpack the Lander", [["Lander kit", "0/13"]]],
		"iron": ["Goal 3/18", "Iron", [["Drill", ""], ["Smelter", ""], ["Smelter running", ""]]],
		"research": ["Goal 5/18", "Research", [["Lab", ""], ["Survey pack", ""], ["Lab running", ""]]],
		"life_support": ["Goal 6/18", "Life support", [["Life support researched", ""], ["Water extractor", ""], ["Electrolyser", ""], ["Grow box", ""]]],
		"supply": ["Goal 7/18", "Lander supply", [["Water piped to the Lander", ""], ["Oxygen piped to the Lander", ""], ["Grow box running", ""]]],
		"belts": ["Goal 8/18", "Belts", [["Logistics researched", ""], ["Belt", "0/10"], ["Inserter", "0/2"]]],
		"blue_sky": ["Goal 11/18", "Blue sky", [["Regolith oven", "0/2"], ["Blue sky", ""]]],
		"rain": ["Goal 17/18", "First rain", [["Thaw", ""], ["First rain", ""]]],
		"pump": ["Goal 18/18", "Water pump", [["Hydrology researched", ""], ["Water pump", ""]]],
	}
	var off: Array[String] = []
	for id: String in want:
		if shown.get(id) != want[id]:
			off.append("%s %s" % [id, shown.get(id)])
	_check("40 tracker: step labels fill their templates with names from data, and counted steps show value/target", off.is_empty(),
		"start kit 2 solar + 6 poles + 2 drills + smelter + oven + lab = 13 packed machines; 10 belts, 2 inserters, 2 ovens; %s"
		% ["; ".join(off) if not off.is_empty() else "all match"])
	await _install(_at_goal(base, ""))
	_check("40 tracker: once every goal is done the Goal part and the empty plate hide", tracker.parts_shown().is_empty() and not tracker.visible,
		"parts %s, visible %s" % [tracker.parts_shown(), tracker.visible])


## Catches: a part shown with nothing in it or hidden with something to show, Research shown with no
## lab, paid packs summed wrong, blueprint counts that ignore the backpack or count a part twice,
## a key chip or fact under a step that has none, a stage bar that disagrees with the HUD's.
func _check_tracker_parts() -> void:
	var tracker: Tracker = _tracker()
	tracker.load_state({})
	await _install(_fresh())
	var start: PackedStringArray = tracker.parts_shown()
	var kit: Array = tracker.step_detail(0)
	_check("40 tracker: a new game shows the Goal part alone, and Lander kit has no key and no fact",
		start == PackedStringArray(["Goal"]) and tracker.visible and kit.slice(0, 4) == ["", "", "", false],
		"no lab, no blueprint, no pin; got %s, detail %s" % [start, kit])
	await _set_goals(false)
	var off: PackedStringArray = tracker.parts_shown()
	var off_visible: bool = tracker.visible
	await _set_goals(true)
	_check("40 tracker: Goals off hides the Goal part, and the plate with it when nothing else shows", off.is_empty() and not off_visible,
		"got %s, visible %s" % [off, off_visible])

	var base: Sim = _fresh({}, FREE)
	await _install(_at_goal(base, "iron"))
	var iron: Array = tracker.step_detail(0)
	var iron_rest: Array = [tracker.step_detail(1).slice(0, 4), tracker.step_detail(2).slice(0, 4)]
	_check("40 tracker: the current built step shows the Build key and the machine's hover, the steps after it nothing",
		iron.slice(0, 4) == [UiText.key_label(&"build_menu"), "Build", UiText.machine_hover(Game.data, &"drill"), false]
		and iron_rest == [["", "", "", false], ["", "", "", false]], "Iron: Drill current; got %s, then %s" % [iron, iron_rest])
	var sky: Sim = _fresh(NO_LEAK, FREE)
	sky.planet.add_terraform(&"pressure", 0.7)
	sky.step()
	sky.drain_events()
	await _install(_at_goal(sky, "blue_sky", ["ovens"]))
	var stage: Array = tracker.step_detail(1)
	var readings: ReadingsStrip = _hud.get_node("Readings") as ReadingsStrip
	_check("40 tracker: a stage step that is the next stage shows the Planet key, the stage hover and the Next stage bar's progress",
		stage.slice(0, 4) == [UiText.key_label(&"planet"), "Planet", UiText.stage_hover(Game.data, &"blue_sky"), true]
		and is_equal_approx(float(stage[4]), 0.5) and is_equal_approx(readings.stage_progress(), 0.5),
		"Blue sky needs 2 kPa; 0.6 + 0.7 = 1.3 kPa is (1.3 - 0.6) / (2 - 0.6) = 0.5 of the way; HUD bar %.3f; got %s" % [readings.stage_progress(), stage])

	await _install(_fresh({}, FREE))
	var before_lab: PackedStringArray = tracker.parts_shown()
	var lab: int = int(Game.send(Cmd.place(&"lab", FREE_CELL, 0)).get("id", 0))
	await _frames(2)
	var none: PackedStringArray = tracker.research_texts()
	Game.send(Cmd.research(&"logistics"))
	await _frames(2)
	var chosen: PackedStringArray = tracker.research_texts()
	Game.sim.backpack.add(&"survey_pack", 20)
	Game.send(Cmd.put(lab, &"survey_pack", 20))
	_step(60)
	await _frames(2)
	var paid: PackedStringArray = tracker.research_texts()
	Game.send(Cmd.remove(lab))
	await _frames(2)
	var gone: PackedStringArray = tracker.parts_shown()
	_check("40 tracker: Research hides with no lab, reads None with the Research key while nothing is chosen, then the tech and packs paid",
		not before_lab.has("Research") and none == PackedStringArray([UiText.NONE, "", UiText.key_label(&"research")])
		and chosen == PackedStringArray(["Logistics", "0/15", ""]) and paid == PackedStringArray(["Logistics", "1/15", ""]) and not gone.has("Research"),
		"Logistics costs 15 survey packs, one paid per 3 s round of 60 ticks; got %s, %s, %s, %s, then %s" % [before_lab, none, chosen, paid, gone])

	await _install(_fresh())
	var carried: Array = [_backpack_count(&"copper_plate"), _backpack_count(&"iron_plate")]
	Game.send(Cmd.place(&"solar_panel", FREE_CELL, 0))
	Game.send(Cmd.place(&"smelter", Vector2i(20, 10), 0))
	Game.send(Cmd.take(Game.sim.lander_id(), &"iron_plate", 5))
	await _frames(2)
	var five: Array = tracker.blueprint_texts()
	Game.send(Cmd.take(Game.sim.lander_id(), &"iron_plate", 3))
	await _frames(2)
	var eight: Array = tracker.blueprint_texts()
	_check("40 tracker: Blueprints counts the blueprints waiting and, per part, the backpack over what they still need",
		carried == [0, 0] and five == ["Blueprints 2", [["Copper plate", "0/4", true], ["Iron plate", "5/8", true]]]
		and eight == ["Blueprints 2", [["Copper plate", "0/4", true], ["Iron plate", "8/8", false]]],
		"design 8: solar panel 4 copper 2 iron, smelter 6 iron, nothing carried when placed, so 4 copper and 2 + 6 = 8 iron missing; got %s then %s"
		% [five, eight])
	tracker.toggle_pin(Tracker.MACHINE, &"solar_panel")
	tracker.toggle_pin(Tracker.RECIPE, &"survey_pack")
	await _frames(2)
	var pinned: Array = tracker.pin_texts()
	var parts: PackedStringArray = tracker.parts_shown()
	tracker.load_state({})
	await _frames(2)
	_check("40 tracker: a pinned machine lists its build cost and a pinned recipe its inputs for one craft, against the backpack",
		pinned == [["Solar panel", [["Copper plate", "0/4", true], ["Iron plate", "8/2", false]]], ["Survey pack", [["Gear", "0/1", true], ["Wire", "0/1", true]]]]
		and parts == PackedStringArray(["Goal", "Blueprints", "Pinned"]) and not tracker.parts_shown().has("Pinned"),
		"solar panel 4 copper 2 iron with 8 iron carried; survey pack 1 gear 1 wire; got %s, parts %s" % [pinned, parts])


## Catches: a right click that picks the machine or queues a craft instead of pinning, a pin that
## never comes off, a fourth pin that grows the list or drops the newest, a chip that says Pin over a
## pinned entry, pins lost by a save and load, pins kept into a new game, a save from before pins
## that will not load.
func _check_pins() -> void:
	var tracker: Tracker = _tracker()
	tracker.load_state({})
	await _install(_fresh({}, FREE))
	await _action(&"build_menu")
	var menu: BuildMenu = _hud.get_node("BuildMenu") as BuildMenu
	var solar: BuildEntry = menu.entry_for(&"solar_panel") as BuildEntry
	_requests.clear()
	await _right_click(solar)
	var on: Array = [tracker.is_pinned(Tracker.MACHINE, &"solar_panel"), solar.is_pinned(), Array(menu.pin_chip()), _requests.size(), menu.visible]
	await _right_click(solar)
	var off: Array = [tracker.is_pinned(Tracker.MACHINE, &"solar_panel"), solar.is_pinned(), Array(menu.pin_chip())]
	_check("41 pins: right mouse on a build menu entry pins it, marks it and the chip reads RMB Unpin; again unpins it",
		on == [true, true, ["RMB", "Unpin"], 0, true] and off == [false, false, ["RMB", "Pin"]],
		"secondary is the right mouse button; pinned %s, unpinned %s" % [on, off])
	for id: StringName in [&"solar_panel", &"power_pole", &"drill", &"smelter"]:
		await _right_click(menu.entry_for(id))
	var four: Array = _pin_ids(tracker)
	var marked: Array = []
	for id: StringName in menu.listed():
		if (menu.entry_for(id) as BuildEntry).is_pinned():
			marked.append(String(id))
	_check("41 pins: a fourth pin replaces the oldest, and only pinned entries carry the mark",
		four == ["machine:power_pole", "machine:drill", "machine:smelter"] and marked == ["power_pole", "drill", "smelter"],
		"max_pins 3; got %s, marked %s" % [four, marked])
	_hud.call(&"close_screen")
	await _frames(2)
	await _action(&"inventory")
	var inv: InventoryScreen = _hud.get_node("Inventory") as InventoryScreen
	var gear: RecipeRow = inv.recipe_row(&"gear") as RecipeRow
	var queued: int = _of_type(Events.CRAFT_QUEUED).size()
	await _right_click(gear)
	var inv_on: Array = [tracker.is_pinned(Tracker.RECIPE, &"gear"), gear.is_pinned(), Array(inv.pin_chip()), _of_type(Events.CRAFT_QUEUED).size() - queued]
	var listed: Array = _pin_ids(tracker)
	await _right_click(gear)
	var inv_off: Array = [tracker.is_pinned(Tracker.RECIPE, &"gear"), gear.is_pinned(), Array(inv.pin_chip())]
	_hud.call(&"close_screen")
	await _frames(2)
	_check("41 pins: right mouse on a hand recipe pins it without queuing a craft; again unpins it",
		inv_on == [true, true, ["RMB", "Unpin"], 0] and inv_off == [false, false, ["RMB", "Pin"]] and listed == ["machine:drill", "machine:smelter", "recipe:gear"],
		"pinned %s, list %s, unpinned %s" % [inv_on, listed, inv_off])
	tracker.load_state({})
	tracker.toggle_pin(Tracker.MACHINE, &"solar_panel")
	tracker.toggle_pin(Tracker.RECIPE, &"survey_pack")
	var path_before: String = Game.save_path
	Game.save_path = "user://ui_check_save.bin"
	var saved: bool = Game.save_game()
	tracker.load_state({})
	var cleared: Array = _pin_ids(tracker)
	var loaded: bool = Game.load_game()
	await _frames(2)
	var back: Array = _pin_ids(tracker)
	Game.new_game()
	await _frames(2)
	var fresh: Array = _pin_ids(tracker)
	tracker.toggle_pin(Tracker.MACHINE, &"drill")
	var f: FileAccess = FileAccess.open(Game.save_path, FileAccess.WRITE)
	f.store_buffer(var_to_bytes({"version": 1, "sim": Game.sim.to_bytes(), "player": {}}))
	f.close()
	var old_loaded: bool = Game.load_game()
	await _frames(2)
	var old: Array = _pin_ids(tracker)
	for p: String in [Game.save_path, Game.bad_save_path()]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	Game.save_path = path_before
	_check("41 pins: pins come back with Game.load_game, a new game clears them, and a save without them loads with none",
		saved and cleared.is_empty() and loaded and back == ["machine:solar_panel", "recipe:survey_pack"] and fresh.is_empty() and old_loaded and old.is_empty(),
		"save format 1 with and without the hud key; saved %s, loaded %s -> %s, new game %s, old save %s -> %s" % [saved, loaded, back, fresh, old_loaded, old])


## Catches: a Goal tag on the wrong entry or on a step already done, a have step that tags the item
## instead of the recipe that makes it, New and Goal both showing, tags that stay with Goals off.
func _check_goal_tags() -> void:
	var tracker: Tracker = _tracker()
	tracker.load_state({})
	var base: Sim = _fresh({}, FREE)
	var menu: BuildMenu = _hud.get_node("BuildMenu") as BuildMenu
	var inv: InventoryScreen = _hud.get_node("Inventory") as InventoryScreen
	var screen: ResearchScreen = _hud.get_node("Research") as ResearchScreen
	await _install(_at_goal(base, "power"))
	menu.mark_new([&"solar_panel", &"crate"])
	await _action(&"build_menu")
	var power: Array = _menu_marks(menu)
	_hud.call(&"close_screen")
	await _install(_at_goal(base, "power", ["solar"]))
	await _action(&"build_menu")
	var pole_only: Array = _menu_marks(menu)
	_hud.call(&"close_screen")
	_check("42 goal tags: a built step tags its machine in the build menu until it is done, and Goal shows in place of New",
		power == [["solar_panel", "power_pole"], ["crate"]] and pole_only == [["power_pole"], []],
		"Power: 2 solar panels and a pole, solar panel and crate marked new; got %s, then with solar done %s" % [power, pole_only])
	var renamed: Sim = _renamed_recipe(&"survey_pack", &"pack_bench", FREE)
	await _install(_at_goal(renamed, "research"))
	await _action(&"inventory")
	var recipes: Array = _recipe_tags(inv)
	_hud.call(&"close_screen")
	await _action(&"build_menu")
	var lab_tag: Array = _menu_marks(menu)[0]
	_hud.call(&"close_screen")
	Game.data = base.data
	await _install(_at_goal(base, "life_support"))
	await _action(&"research")
	var techs: Array = _tech_tags(screen)
	_hud.call(&"close_screen")
	await _action(&"build_menu")
	var locked: Array = _menu_marks(menu)[0]
	_hud.call(&"close_screen")
	_check("42 goal tags: a have step tags the recipe that makes the item, a researched step its tech, and nothing else carries a tag",
		recipes == ["pack_bench"] and lab_tag == ["lab"] and techs == ["life_support"] and locked.is_empty(),
		("Research: lab and a survey pack, with the survey_pack recipe renamed pack_bench so the recipe and item ids differ; Life support: the tech,"
		+ " then machines it unlocks; got recipes %s, machines %s, techs %s, locked machines %s") % [recipes, lab_tag, techs, locked])
	await _set_goals(false)
	await _action(&"research")
	var techs_off: Array = _tech_tags(screen)
	_hud.call(&"close_screen")
	await _install(_at_goal(base, "research"))
	await _action(&"inventory")
	var recipes_off: Array = _recipe_tags(inv)
	_hud.call(&"close_screen")
	await _action(&"build_menu")
	var machines_off: Array = _menu_marks(menu)[0]
	_hud.call(&"close_screen")
	await _set_goals(true)
	_check("42 goal tags: Goals off takes every tag away", techs_off.is_empty() and recipes_off.is_empty() and machines_off.is_empty(),
		"got techs %s, recipes %s, machines %s" % [techs_off, recipes_off, machines_off])


## Catches: a working step with none of its machine built that gives the player no key chip and no
## Goal tag, a chip or tag that stays once one is built, a marker that does not move to the new
## machine, a working step that shows the Build chip while its machine stands.
func _check_working_steps() -> void:
	var tracker: Tracker = _tracker()
	tracker.load_state({})
	var gm: GoalMarker = _goal_marker()
	var menu: BuildMenu = _hud.get_node("BuildMenu") as BuildMenu
	var build_key: String = UiText.key_label(&"build_menu")
	await _install(_at_goal(_fresh({}, ALL), "greenhouse", ["fluids", "tech", "plant"]))
	await _action(&"build_menu")
	var tags_before: Array = _menu_marks(menu)[0]
	_hud.call(&"close_screen")
	var before: Array = [Array(tracker.goal_texts()), tracker.step_detail(3).slice(0, 2), tags_before, gm.target().is_empty()]
	var emitter: int = int(Game.send(Cmd.place(&"pfc_emitter", FREE_CELL, 0)).get("id", 0))
	_step(1)
	await _frames(3)
	await _action(&"build_menu")
	var tags_after: Array = _menu_marks(menu)[0]
	_hud.call(&"close_screen")
	var after: Array = [tracker.step_detail(3).slice(0, 3), tags_after, int(gm.target().get("id", 0)) == emitter and emitter != 0]
	_check("49 working step: with PFC emitter running current and no emitter built, the step shows the Build key and the emitter's build menu entry the Goal tag",
		before == [["Goal 15/18", "Greenhouse gas"], [build_key, "Build"], ["pfc_emitter"], true],
		"Greenhouse gas with Fluid handling, the tech and the plant done; got [goal, key chip, tagged entries, no marker target] %s" % [before])
	_check("49 working step: once an emitter is built the key chip and the tag go, and the marker points at the emitter",
		after == [["", "", UiText.machine_hover(Game.data, &"pfc_emitter")], [], true],
		"placed at %s as entity %d; got [key, screen, fact], tagged entries, marker on it %s" % [FREE_CELL, emitter, after])
	var none: Sim = _fresh({}, ALL)
	var built: Sim = _fresh({}, ALL)
	var placed: Dictionary = {}
	for g: GameData.GoalDef in built.data.goals:
		for st: GameData.StepDef in g.steps:
			if st.type == &"working" and not placed.has(st.ref):
				var n: int = placed.size()
				placed[st.ref] = int(built.apply(Cmd.place(st.ref, Vector2i(10 + 4 * (n % 4), 10 + 4 * floori(n / 4.0)), 0)).get("id", 0))
	built.drain_events()
	var wrong: Array[String] = []
	var tried: int = 0
	for g: GameData.GoalDef in built.data.goals:
		var done: Array = []
		for i: int in g.steps.size():
			var st: GameData.StepDef = g.steps[i]
			if st.type == &"working":
				for has_one: bool in [false, true]:
					await _install(_at_goal(built if has_one else none, String(g.id), done))
					var key: String = str(tracker.step_detail(i)[0])
					var tagged: bool = tracker.goal_tags(Tracker.MACHINE).has(st.ref)
					tried += 1
					if key != ("" if has_one else build_key) or tagged == has_one:
						wrong.append("%s/%s %s: key '%s', tagged %s" % [g.id, st.id, "built" if has_one else "none built", key, tagged])
			done.append(String(st.id))
	var unplaced: Array = []
	for def_id: Variant in placed:
		if int(placed[def_id]) == 0:
			unplaced.append(def_id)
	_check("49 working step: each working step in goals.json shows the Build key and tags its machine with none built, and neither once one is built",
		wrong.is_empty() and unplaced.is_empty() and tried == 16, "8 working steps, each with and without its machine, counted by hand; tried %d; unplaced %s; %s"
		% [tried, unplaced, "; ".join(wrong)])


## Catches: a deposit marker on the deposit's centre or on the wrong cell, a port marker on the
## lander's middle, a marker on a machine already at work, a machine search every frame, a marker
## left up with Goals off or for a step that is not current.
func _check_goal_markers() -> void:
	_tracker().load_state({})
	var gm: GoalMarker = _goal_marker()
	var base: Sim = _fresh({}, FREE)
	await _install(_at_goal(base, "iron"))
	var cam: Camera3D = get_viewport().get_camera_3d()
	var iron: Array = [_marker_pair(_tracker().current_marker()), gm.nearest_deposit_cell(Game.sim, &"iron_ore", Vector2i(0, 0)),
		gm.nearest_deposit_cell(Game.sim, &"iron_ore", Vector2i(-40, 0)), gm.target().get("cell")]
	_check("43 goal marker: the drill step points at the iron ore cell nearest the camera",
		iron == [["deposit", "iron_ore"], Vector2i(-35, -15), Vector2i(-40, -15), Vector2i(-35, -15)],
		"camera at %s; iron_ore 12 x 12 centred on (-40, -20) covers x -46..-35, z -26..-15, so from (0, 0) the nearest cell is (-35, -15) and from (-40, 0) it is (-40, -15); got %s"
		% [cam.global_position if cam != null else Vector3.INF, iron])
	var cam_at: Transform3D = cam.global_transform
	var ore_floor: float = Game.sim.height_at(Vector2i(-35, -15))
	cam.global_position = Vector3(-34.5, ore_floor + 1.6, -13.5)
	cam.look_at(Vector3(-34.5, ore_floor, -14.5))
	await _frames(2)
	var ore_near: Array = [gm.target().get("cell"), gm.marks().size()]
	cam.global_transform = cam_at
	await _install(_at_goal(base, "unpack"))
	var lander_t: Dictionary = gm.target()
	var lander_at: Vector3 = lander_t.get("world", Vector3.INF)
	await _install(_at_goal(base, "supply"))
	var water_cell: Variant = gm.target().get("cell")
	var water_pair: Array = _marker_pair(_tracker().current_marker())
	var port_floor: float = Game.sim.height_at(Vector2i(3, 0))
	cam.global_position = Vector3(3.5, port_floor + 1.6, 1.5)
	cam.look_at(Vector3(3.5, port_floor, 0.5))
	await _frames(2)
	var port_marks: Array[Dictionary] = gm.marks()
	var port_near: Array = [port_marks.size()]
	if port_marks.size() == 1:
		var m: Dictionary = port_marks[0]
		port_near.append_array([bool(m["edge"]), gm.mark_rect(m).intersects(gm.pack_box(cam, gm.target().get("world", Vector3.ZERO))), m["text"]])
	cam.global_transform = cam_at
	await _frames(2)
	_check("43 goal marker: a port marker stays over its cell within reach, and a deposit marker goes within reach like a pack's",
		port_near == [1, false, false, "2 m"] and ore_near == [Vector2i(-35, -15), 0],
		("eyes 1.6 m up, 1 m from the cell's centre, looking at it: the port cell's 1 x 0.4 x 1 m box is sqrt(1.2^2 + 0.5^2) = 1.3 m away and sqrt(1.6^2 + 1) = 1.9 m"
		+ " to its centre, the ore cell's 1 x 1.5 x 1 m box sqrt(0.1^2 + 0.5^2) = 0.5 m away, reach 4 m; got port [marks, edge, on the box, text] %s, ore [cell, marks] %s")
		% [port_near, ore_near])
	await _install(_at_goal(base, "supply", ["water"]))
	var oxygen_cell: Variant = gm.target().get("cell")
	_check("43 goal marker: Lander kit marks the lander, and each piped step the cell outside the lander's port for its fluid",
		int(lander_t.get("id", 0)) == Game.sim.lander_id() and Vector2(lander_at.x, lander_at.z) == Vector2(0.5, 0.5)
		and water_pair == ["lander_port", "water"] and water_cell == Vector2i(3, 0) and oxygen_cell == Vector2i(0, 3)
		and GoalMarker.lander_port_cell(Game.sim, &"oxygen") == Vector2i(0, 3),
		"lander 5 x 5 at (-2, -2) centres on (0.5, 0.5); Water port outside (3, 0), Oxygen outside (0, 3); got %s at %s, water %s, oxygen %s"
		% [lander_t.get("id"), lander_at, water_cell, oxygen_cell])
	var two: Sim = _fresh({}, FREE)
	var busy: int = int(two.apply(Cmd.place(&"smelter", FREE_CELL, 0)).get("id", 0))
	var idle: int = int(two.apply(Cmd.place(&"smelter", Vector2i(20, 10), 0)).get("id", 0))
	two.backpack.add(&"iron_ore", 10)
	two.apply(Cmd.put(busy, &"iron_ore", 10))
	for i: int in 5:
		two.step()
	two.drain_events()
	await _install(_at_goal(two, "iron", ["drill", "smelter"]))
	var searched_from: int = gm.searches()
	await _frames(90)
	var searched: int = gm.searches() - searched_from
	var working: Array = [bool(Game.sim.machine_view(busy).get("working", false)), bool(Game.sim.machine_view(idle).get("working", false))]
	_check("43 goal marker: Smelter running points at the idle smelter over the nearer working one, searching at most twice a second",
		working == [true, false] and int(gm.target().get("id", 0)) == idle and gm.idle_machine(Game.sim, &"smelter", Vector3.ZERO) == idle
		and searched >= 2 and searched <= 3, "smelters at (10, 10) with ore and at (20, 10) empty; working %s, target %s, idle %d; 90 frames at 60 fps are 1.5 s, a search each 0.5 s; got %d"
		% [working, gm.target().get("id"), idle, searched])
	await _set_goals(false)
	var off: Array = [gm.target().is_empty(), gm.marks().is_empty(), _tracker().current_marker().is_empty()]
	await _set_goals(true)
	_check("43 goal marker: Goals off takes the marker away", off == [true, true, true], "got %s" % [off])


## Catches: a machine marker anchored on its footprint box at full height, whose near top corners
## stand above a rounded model and lift the marker well clear of it at 10 m, and a marker that sinks
## into the model.
func _check_marker_anchor() -> void:
	_tracker().load_state({})
	var gm: GoalMarker = _goal_marker()
	await _install(_at_goal(_fresh({}, FREE), "unpack"))
	var cam: Camera3D = get_viewport().get_camera_3d()
	var cam_at: Transform3D = cam.global_transform
	var sim: Sim = Game.sim
	var lander: int = sim.lander_id()
	var def: GameData.MachineDef = sim.def_of(lander)
	var rot: int = sim.rotation_of(lander)
	var base: Transform3D = Placement.entity_transform(sim, def, sim.origin_of(lander), rot, rot)
	var verts: PackedVector3Array = _model_vertices(&"lander", base)
	var height: float = float(Placement.info(&"lander")["height"])
	var rs: Vector2i = Grid.rotated_size(def.size, rot)
	var half: float = float(maxi(rs.x, rs.y)) * 0.5
	var origin: Vector2 = gm.get_global_rect().position
	var eye: float = 1.6
	var got: Array = []
	var old: Array = []
	var ok: bool = not verts.is_empty()
	for az: float in [0.0, 45.0]:
		var a: float = deg_to_rad(az)
		cam.global_position = base.origin + Vector3(sin(a), 0.0, cos(a)) * sqrt(100.0 - eye * eye) + Vector3(0.0, eye, 0.0)
		cam.look_at(base.origin + Vector3(0.0, eye, 0.0))
		await _frames(2)
		var top: float = INF
		for v: Vector3 in verts:
			top = minf(top, cam.unproject_position(v).y - origin.y)
		var box_top: float = INF
		for c: int in 8:
			var corner: Vector3 = base.origin + Vector3(half if (c & 1) != 0 else -half, height if (c & 2) != 0 else 0.0, half if (c & 4) != 0 else -half)
			box_top = minf(box_top, cam.unproject_position(corner).y - origin.y)
		var marks: Array[Dictionary] = gm.marks()
		if marks.size() != 1:
			ok = false
			got.append("%d marks" % marks.size())
			continue
		var m: Dictionary = marks[0]
		var tip: float = Vector2(m["position"]).y + gm.radius + PackMarkers.OUTLINE
		var gap: float = top - tip
		got.append([str(m["text"]), snappedf(gap, 0.1)])
		old.append(snappedf(top - box_top, 0.1))
		if str(m["text"]) != "10 m" or gap < 0.0 or gap > 12.0:
			ok = false
	var marker: Dictionary = _tracker().current_marker()
	var t0: int = Time.get_ticks_usec()
	for i: int in 200:
		gm.update_goal(Game.sim, marker, 0.016)
	var per_frame: float = float(Time.get_ticks_usec() - t0) / 200.0
	var reads: PackedStringArray = PackedStringArray()
	var fresh: GoalMarker = GoalMarker.new()
	for id: StringName in [&"lander", &"chemical_plant", &"drill"]:
		var t1: int = Time.get_ticks_usec()
		var n: int = fresh.model_hull(id).size()
		reads.append("%s %d points %d us" % [id, n, Time.get_ticks_usec() - t1])
	fresh.free()
	print("INFO  GoalMarker over the lander %.0f us per frame; first hull read: %s" % [per_frame, ", ".join(reads)])
	cam.global_transform = cam_at
	await _frames(2)
	_check("53 goal marker: over the lander at 10 m the diamond's lower tip sits 0 to 12 px above the top of the model as drawn",
		ok and got.size() == 2, ("camera 10 m from the lander's base centre, eyes 1.6 m up, looking level from the south and the south-east; gap 10 px plus"
		+ " whole-pixel rounding; got [text, px] %s; the old footprint box's top stood %s px above the model") % [got, old])


## Every vertex of machine scene `id`'s meshes, Fx aside, placed by `xf`.
func _model_vertices(id: StringName, xf: Transform3D) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var ps: PackedScene = Placement.scene(id)
	if ps == null:
		return out
	var root: Node3D = ps.instantiate() as Node3D
	var fx: Node = root.get_node_or_null(^"Fx")
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh == null or (fx != null and fx.is_ancestor_of(mi)):
			continue
		var rest: Transform3D = Transform3D.IDENTITY
		var at: Node = mi
		while at != null and at != root:
			rest = (at as Node3D).transform * rest
			at = at.get_parent()
		for v: Vector3 in mi.mesh.get_faces():
			out.append(xf * rest * v)
	root.free()
	return out


## Catches: an unpowered machine whose prompt says nothing, a No power line that stays once a pole
## brings power, one read from whether the lander has a network rather than from the machine's own
## power, a line under the keys or in the plain colour, and a No power line on a machine that draws
## nothing, on a blueprint, or on a machine at part power.
func _check_no_power() -> void:
	var prompt: LookPrompt = _hud.get_node("Prompt") as LookPrompt
	var keys: Array = ["%s %s" % [UiText.key_label(&"interact"), UiText.OPEN], "%s %s" % [UiText.key_label(&"secondary"), UiText.REMOVE]]
	var ore: Vector2i = Vector2i(-36, -16)
	var chain: Array[Vector2i] = [Vector2i(-4, -4), Vector2i(-14, -10), Vector2i(-24, -14)]
	var last_pole: Vector2i = Vector2i(-34, -14)
	var sim: Sim = _fresh({}, {"free_build": true})
	var drill: int = int(sim.apply(Cmd.place(&"drill", ore, 0)).get("id", 0))
	var crate: int = int(sim.apply(Cmd.place(&"crate", FREE_CELL, 0)).get("id", 0))
	for cell: Vector2i in chain:
		sim.apply(Cmd.place(&"power_pole", cell, 0))
	sim.drain_events()
	await _install(sim)
	_step(1)
	EventBus.look_target_changed.emit({"kind": "machine", "id": drill, "def": &"drill"})
	await _frames(2)
	var name_rect: Rect2 = (prompt.get_node("Box/Name") as Control).get_global_rect()
	var line_rect: Rect2 = (prompt.get_node("Box/Power") as Control).get_global_rect()
	var keys_rect: Rect2 = (prompt.get_node("Box/Keys") as Control).get_global_rect()
	var off: Array = [prompt.power_line(), name_rect.end.y <= line_rect.position.y and line_rect.end.y <= keys_rect.position.y,
		Array(prompt.key_texts()), Game.sim.network_of(Game.sim.lander_id()) != 0, drill != 0]
	Game.send(Cmd.place(&"power_pole", last_pole, 0))
	_step(1)
	await _frames(2)
	var on: Array = [prompt.power_line(), Game.sim.satisfaction(drill) > 0.0, Array(prompt.key_texts())]
	EventBus.look_target_changed.emit({"kind": "machine", "id": crate, "def": &"crate"})
	await _frames(2)
	var crate_line: Array = [prompt.power_line(), crate != 0, Game.sim.satisfaction(crate)]
	var part: Sim = _fresh({"machines": {"lander": {"supply_kw": 1}}, "rules": {"idle_power_share": 1}}, {"free_build": true})
	var part_drill: int = int(part.apply(Cmd.place(&"drill", ore, 0)).get("id", 0))
	var poles: Array[Vector2i] = chain.duplicate()
	poles.append(last_pole)
	for cell: Vector2i in poles:
		part.apply(Cmd.place(&"power_pole", cell, 0))
	part.drain_events()
	await _install(part)
	_step(1)
	EventBus.look_target_changed.emit({"kind": "machine", "id": part_drill, "def": &"drill"})
	await _frames(2)
	var part_line: Array = [prompt.power_line(), Game.sim.satisfaction(part_drill)]
	var bp_sim: Sim = _fresh()
	var bp: int = int(bp_sim.apply(Cmd.place(&"drill", ore, 0)).get("id", 0))
	bp_sim.drain_events()
	await _install(bp_sim)
	_step(1)
	EventBus.look_target_changed.emit({"kind": "blueprint", "id": bp, "def": &"drill"})
	await _frames(2)
	var bp_line: Array = [prompt.power_line(), prompt.part_texts().size(), UiKit.unpowered(Game.sim, bp), Game.sim.is_built(bp)]
	EventBus.look_target_changed.emit({"kind": "none"})
	await _frames(2)
	_check("50 no power: an unpowered drill's prompt shows No power under its name, in the warning colour, above its keys",
		off == [["No power", true], true, keys, true, true],
		"drill on iron ore at %s, poles at %s link the lander but none reaches the drill; got [line, between name and keys, keys, lander on a network, placed] %s" % [ore, chain, off])
	_check("50 no power: the line goes on the tick a pole brings the drill power", on == [[], true, keys],
		"pole at %s, 1 cell from the drill's corner (-35, -15), supply radius 6; got [line, has power, keys] %s" % [last_pole, on])
	_check("50 no power: nothing for a crate, a drill blueprint, or a drill at 25 % power",
		crate_line == [[], true, 0.0] and part_line == [[], 0.25] and bp_line == [[], 2, false, false],
		("a crate draws nothing and is on no network; lander at 1 kW and every consumer counted as working, so the 4 kW drill gets 1/4; the blueprint"
		+ " lists gear and iron; got crate [line, placed, satisfaction] %s, part %s, blueprint [line, part rows, unpowered, built] %s") % [crate_line, part_line, bp_line])


## Catches: an unpowered machine the goal marker points at with no reason on the tracker, a No
## power value that stays once power comes or shows in the plain colour, one on a step that is not
## current, one with only a blueprint standing, and a deposit-marked working step that never says it.
func _check_tracker_power() -> void:
	var tracker: Tracker = _tracker()
	tracker.load_state({})
	var gm: GoalMarker = _goal_marker()
	var sim: Sim = _fresh({}, {"free_build": true})
	var smelter: int = int(sim.apply(Cmd.place(&"smelter", FREE_CELL, 0)).get("id", 0))
	sim.drain_events()
	await _install(_at_goal(sim, "iron", ["drill", "smelter"]))
	await _frames(3)
	var off: Array = [_step_labels(), tracker.step_value_warned(2), gm.power_target() == smelter and smelter != 0]
	Game.send(Cmd.place(&"power_pole", Vector2i(4, 4), 0))
	Game.send(Cmd.place(&"power_pole", Vector2i(12, 10), 0))
	_step(1)
	await _frames(3)
	var on: Array = [_step_labels(), tracker.step_value_warned(2), Game.sim.satisfaction(smelter) > 0.0]
	_check("51 no power: Smelter running shows No power in the warning colour while the idle smelter the marker picks has no power",
		off == [[["Drill", ""], ["Smelter", ""], ["Smelter running", "No power"]], true, true],
		"smelter at %s, no pole; got [steps, warned, marker picked it] %s" % [FREE_CELL, off])
	_check("51 no power: the value goes once a pole brings the smelter power",
		on == [[["Drill", ""], ["Smelter", ""], ["Smelter running", ""]], false, true],
		"poles at (4, 4) beside the lander and (12, 10) beside the smelter, 10 cells apart, link radius 12; got %s" % [on])
	var oven_sim: Sim = _fresh({}, {"free_build": true})
	var oven: int = int(oven_sim.apply(Cmd.place(&"regolith_oven", FREE_CELL, 0)).get("id", 0))
	oven_sim.drain_events()
	await _install(_at_goal(oven_sim, "air", ["oven"]))
	await _frames(3)
	var baking: Array = [str(_step_labels()[1][1]), tracker.step_value_warned(1), gm.target().has("cell"), gm.power_target() == oven and oven != 0]
	var grow: Sim = _fresh({}, {"free_build": true, "all_unlocked": true})
	grow.apply(Cmd.place(&"grow_box", FREE_CELL, 0))
	grow.drain_events()
	await _install(_at_goal(grow, "supply"))
	await _frames(3)
	var later: Array = [str(_step_labels()[2][1]), tracker.power_def(), gm.power_target()]
	var bp_sim: Sim = _fresh()
	bp_sim.apply(Cmd.place(&"smelter", FREE_CELL, 0))
	bp_sim.drain_events()
	await _install(_at_goal(bp_sim, "iron", ["drill", "smelter"]))
	await _frames(3)
	var bp: Array = [str(_step_labels()[2][1]), str(tracker.step_detail(2)[0]), tracker.power_def()]
	_check("51 no power: a working step marked on a deposit says No power for its idle machine; a later working step and a blueprint-only one say nothing",
		baking == ["No power", true, true, true] and later == ["", &"", 0] and bp == ["", UiText.key_label(&"build_menu"), &""],
		("Thicker air with an oven at %s and no pole: the marker stays on the carbonate; Lander supply with a grow box but Water piped current;"
		+ " Iron with only a smelter blueprint; got oven [value, warned, marker on a cell, picked] %s, grow box [value, power def, picked] %s, blueprint [value, key, power def] %s")
		% [FREE_CELL, baking, later, bp])


## Catches: an entry that shows the part costs in red while the backpack holds the machine packed,
## a packed chip in the warning colour or without the held count, one that stays once the last
## packed one is placed, one on every entry once any machine is packed, and a pin that drops the
## part cost.
func _check_packed_chip() -> void:
	var tracker: Tracker = _tracker()
	tracker.load_state({})
	await _install(_fresh())
	Game.send(Cmd.take(Game.sim.lander_id(), &"solar_panel", 2))
	tracker.toggle_pin(Tracker.MACHINE, &"solar_panel")
	await _frames(2)
	var pinned: Array = tracker.pin_texts()
	await _action(&"build_menu")
	var menu: BuildMenu = _hud.get_node("BuildMenu") as BuildMenu
	var seen: Array = [_chip_texts(menu, &"solar_panel")]
	var drill: Array = _chip_texts(menu, &"drill")
	var first: Dictionary = Game.send(Cmd.place(&"solar_panel", FREE_CELL, 0))
	await _frames(2)
	seen.append(_chip_texts(menu, &"solar_panel"))
	var second: Dictionary = Game.send(Cmd.place(&"solar_panel", Vector2i(10, 13), 0))
	await _frames(2)
	seen.append(_chip_texts(menu, &"solar_panel"))
	_hud.call(&"close_screen")
	tracker.load_state({})
	await _frames(2)
	_check("52 packed chip: 2 packed solar panels show one x2 chip, x1 after one is placed, then the part costs after the second",
		seen == [[["solar_panel", "x2", false, "Solar panel"]], [["solar_panel", "x1", false, "Solar panel"]],
		[["copper_plate", "4", true, "Copper plate"], ["iron_plate", "2", true, "Iron plate"]]] and bool(first.get("built", false)) and bool(second.get("built", false)),
		"2 taken from the lander, no plates held; each placed with a packed one builds at once; got %s, built %s %s" % [seen, first.get("built"), second.get("built")])
	_check("52 packed chip: an entry with none packed keeps its costs, and the solar panel's pin keeps its parts",
		drill == [["gear", "3", true, "Gear"], ["iron_plate", "3", true, "Iron plate"]]
		and pinned == [["Solar panel", [["Copper plate", "0/4", true], ["Iron plate", "0/2", true]]]],
		"drill costs 3 gear, 3 iron; got drill %s, pin %s" % [drill, pinned])


## [item, count text, short, hover] per cost chip of `id`'s entry in the open build menu.
func _chip_texts(menu: BuildMenu, id: StringName) -> Array:
	var out: Array = []
	var entry: BuildEntry = menu.entry_for(id) as BuildEntry
	if entry == null:
		return out
	for c: CostChip in entry.chips():
		out.append([String(c.item), c.count_text(), c.short, c.tooltip_text])
	return out


## Catches: a done step that neither ticks nor flashes, a finished goal that jumps straight to the
## next, a hold that never ends, a burst of finished goals that holds on an old one.
func _check_goal_events() -> void:
	var tracker: Tracker = _tracker()
	tracker.load_state({})
	await _install(_at_goal(_fresh({}, FREE), "power"))
	Game.send(Cmd.place(&"solar_panel", FREE_CELL, 0))
	Game.send(Cmd.place(&"solar_panel", Vector2i(10, 13), 0))
	_step(1)
	await _frames(2)
	var row: Control = tracker.step_rows()[0]
	var head: Control = row.get_node("Head") as Control
	var flashing: bool = head.modulate != Color.WHITE
	var ticked: Array = [(tracker.step_texts()[0] as Array)[2], (tracker.step_texts()[1] as Array)[3]]
	await _frames(45)
	var settled: Array = [head.modulate == Color.WHITE, is_equal_approx(row.modulate.a, tracker.done_alpha)]
	_check("44 goal events: goal_step_done ticks the row with a short highlight, dims it, and moves the key to the next step",
		flashing and ticked == [true, true] and settled == [true, true], "flash_seconds 0.6; flashing %s, [ticked, next current] %s, after 45 frames %s"
		% [flashing, ticked, settled])
	Game.send(Cmd.place(&"power_pole", Vector2i(13, 12), 0))
	_step(1)
	await _frames(2)
	var name_label: Label = tracker.get_node("Box/Goal/Name") as Label
	var held: Array = [tracker.holding(), Array(tracker.goal_texts()), tracker.current_marker().is_empty(),
		name_label.get_theme_color(&"font_color") == tracker.get_theme_color(&"accent", &"Hud"), [(tracker.step_texts()[0] as Array)[2], (tracker.step_texts()[1] as Array)[2]]]
	await _frames(80)
	var next: Array = [tracker.holding(), Array(tracker.goal_texts())]
	_check("44 goal events: goal_done holds the finished name in the accent with every step ticked, then the next goal comes in",
		held == [true, ["Goal 2/18", "Power"], true, true, [true, true]] and next == [false, ["Goal 3/18", "Iron"]],
		"hold_seconds 1.2 = 72 frames; during %s, after 80 frames %s" % [held, next])
	var ready: Sim = _fresh({}, FREE)
	ready.apply(Cmd.place(&"solar_panel", FREE_CELL, 0))
	ready.apply(Cmd.place(&"solar_panel", Vector2i(10, 13), 0))
	ready.apply(Cmd.place(&"power_pole", Vector2i(13, 12), 0))
	ready.apply(Cmd.place(&"drill", Vector2i(-40, -20), 0))
	var smelter: int = int(ready.apply(Cmd.place(&"smelter", Vector2i(20, 10), 0)).get("id", 0))
	var oven: int = int(ready.apply(Cmd.place(&"regolith_oven", Vector2i(24, 10), 0)).get("id", 0))
	ready.backpack.add(&"iron_ore", 10)
	ready.backpack.add(&"carbonate", 10)
	ready.apply(Cmd.put(smelter, &"iron_ore", 10))
	ready.apply(Cmd.put(oven, &"carbonate", 10))
	for i: int in 5:
		ready.step()
	ready.drain_events()
	await _install(_at_goal(ready, "power"))
	for i: int in 3:
		_step(1)
		await _frames(1)
	await _frames(2)
	var burst: Array = [_of_type(Events.GOAL_DONE).size(), tracker.holding(), Array(tracker.goal_texts())]
	_check("44 goal events: three goal_done a tick apart leave the tracker on the latest goal at once",
		burst == [3, false, ["Goal 5/18", "Research"]], "Power, Iron and Thicker air each ready before the first tick; got %s" % [burst])


## Every tracker part at its fullest: Life support with the extractor's hover under the current
## step, Logistics researching, four blueprints missing six parts.
func _full_tracker_sim() -> Sim:
	var sim: Sim = _fresh({}, {"free_power": true})
	sim.apply(Cmd.take(sim.lander_id(), &"lab", 1))
	sim.apply(Cmd.place(&"lab", Vector2i(20, 10), 0))
	sim.apply(Cmd.research(&"logistics"))
	sim.apply(Cmd.place(&"solar_panel", FREE_CELL, 0))
	sim.apply(Cmd.place(&"regolith_oven", Vector2i(10, 14), 0))
	sim.apply(Cmd.place(&"lab", Vector2i(14, 10), 0))
	sim.apply(Cmd.place(&"drill", Vector2i(-40, -20), 0))
	sim.drain_events()
	return _at_goal(sim, "life_support", ["tech"])


func _pin_full(tracker: Tracker) -> void:
	tracker.load_state({})
	tracker.toggle_pin(Tracker.MACHINE, &"lab")
	tracker.toggle_pin(Tracker.MACHINE, &"regolith_oven")
	tracker.toggle_pin(Tracker.RECIPE, &"survey_pack")


## Labels cut short or outside the plate, autowrapped text past its line limit, tick boxes off their
## label's first line.
func _tracker_layout_problems(tracker: Tracker) -> Array[String]:
	var out: Array[String] = []
	var plate: Rect2 = tracker.get_global_rect()
	for node: Node in tracker.find_children("*", "Label", true, false):
		var label: Label = node as Label
		if not label.is_visible_in_tree():
			continue
		var font: Font = label.get_theme_font(&"font")
		var fs: int = label.get_theme_font_size(&"font_size")
		var r: Rect2 = label.get_global_rect()
		if not plate.encloses(r):
			out.append("'%s' %s outside the plate %s" % [label.text, r, plate])
		if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
			var w: float = font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			if w > label.size.x + 0.5:
				out.append("'%s' %.0f px in %.0f" % [label.text, w, label.size.x])
		elif label.max_lines_visible > 0 and label.get_line_count() > label.max_lines_visible:
			out.append("'%s...' wraps to %d lines, %d shown" % [label.text.left(24), label.get_line_count(), label.max_lines_visible])
	for row: Control in tracker.step_rows():
		var tick: TickBox = row.get_node("Head/Tick") as TickBox
		var step_name: Label = row.get_node("Head/Name") as Label
		var font: Font = step_name.get_theme_font(&"font")
		var line_mid: float = step_name.global_position.y + font.get_height(step_name.get_theme_font_size(&"font_size")) * 0.5
		var box_mid: float = tick.global_position.y + tick.box_rect().get_center().y
		if absf(line_mid - box_mid) > 1.0:
			out.append("tick for '%s' at %.1f, its first line at %.1f" % [step_name.text, box_mid, line_mid])
	return out


## Catches: a tracker taller than the room under it, pins that keep their rows when there is no
## room, Blueprints cut before the pins, a label cut short, a tick box off its label's line, the
## plate on the hotbar, the look prompt, a toast or the notice, text set again on a frame where
## nothing changed.
func _check_tracker_fit() -> void:
	var tracker: Tracker = _tracker()
	await _install(_full_tracker_sim())
	_pin_full(tracker)
	EventBus.look_target_changed.emit({"kind": "machine", "id": Game.sim.lander_id(), "def": &"lander"})
	EventBus.command_refused.emit(&"blocked", {})
	var notice: Toast = _hud.get_node("Notice") as Toast
	notice.show_text("Logistics")
	await _frames(6)
	var parts: PackedStringArray = tracker.parts_shown()
	var plate: Rect2 = tracker.get_global_rect()
	var met: Array[String] = []
	var toast: Toast = _hud.get_node("Toast") as Toast
	var others: Dictionary = {"hotbar": (_hud.get_node("Hotbar") as Control).get_global_rect(), "prompt": (_hud.get_node("Prompt") as Control).get_global_rect(),
		"toast": toast.rest_rect(), "notice": notice.get_global_rect()}
	for key: String in others:
		if plate.intersects(others[key]):
			met.append("%s %s" % [key, others[key]])
	var problems: Array[String] = []
	var window: Window = get_window()
	var size_before: Vector2i = window.size
	for s: Vector2i in [Vector2i(1920, 1080), Vector2i(1600, 900), Vector2i(1280, 720)]:
		window.size = s
		await _frames(4)
		for p: String in _tracker_layout_problems(tracker):
			problems.append("%dx%d %s" % [s.x, s.y, p])
		if get_viewport().get_visible_rect().size != Vector2(1920, 1080):
			problems.append("%dx%d shows %s" % [s.x, s.y, get_viewport().get_visible_rect().size])
	window.size = size_before
	await _frames(4)
	_check("45 tracker fit: Goal, Research, Blueprints and three pins together fit above the bottom margin, clear of the hotbar, prompt, toast and notice",
		parts == PackedStringArray(["Goal", "Research", "Blueprints", "Pinned"]) and plate.end.y <= 1080.0 - tracker.bottom_margin and met.is_empty(),
		"plate %s, bottom margin %.0f; parts %s; meets %s" % [plate, tracker.bottom_margin, parts, met])
	_check("45 tracker fit: no tracker label is cut short or past its line limit, and every tick box sits on its label's first line at 1920, 1600 and 1280 wide",
		problems.is_empty(), "%d problems: %s" % [problems.size(), "; ".join(problems.slice(0, 6))])
	var applies: int = tracker.apply_count()
	var nodes: int = tracker.find_children("*", "", true, false).size()
	await _frames(30)
	_check("45 tracker fit: a frame where nothing changed redraws no part and builds no node", tracker.apply_count() == applies
		and tracker.find_children("*", "", true, false).size() == nodes, "applies %d -> %d, nodes %d -> %d"
		% [applies, tracker.apply_count(), nodes, tracker.find_children("*", "", true, false).size()])
	var margin: float = tracker.bottom_margin
	tracker.bottom_margin = -2000.0
	await _frames(6)
	var full_h: float = tracker.size.y
	var full_pins: Array = tracker.pin_texts()
	var top: float = tracker.global_position.y
	tracker.bottom_margin = 1080.0 - (top + full_h - 1.0)
	await _frames(6)
	var squeezed: Array = [tracker.pin_texts(), (tracker.blueprint_texts()[1] as Array).size(), tracker.get_global_rect().end.y <= 1080.0 - tracker.bottom_margin + 0.5]
	var pins_h: float = tracker.size.y
	tracker.bottom_margin = 1080.0 - (top + pins_h - 1.0)
	await _frames(6)
	var tight: Array = [tracker.pin_texts(), (tracker.blueprint_texts()[1] as Array).size(), tracker.get_global_rect().end.y <= 1080.0 - tracker.bottom_margin + 0.5]
	tracker.bottom_margin = margin
	await _frames(6)
	var names_only: Array = [["Lab", []], ["Regolith oven", []], ["Survey pack", []]]
	_check("45 tracker fit: with too little room the pins drop their part rows first, then Blueprints drops to three rows",
		(full_pins[0] as Array)[1] != [] and squeezed == [names_only, 5, true] and tight == [names_only, 3, true],
		"full height %.0f; one px short %s; one px short again at %.0f %s" % [full_h, squeezed, pins_h, tight])
	EventBus.look_target_changed.emit({"kind": "none"})
	tracker.load_state({})
	await _frames(2)


## Catches: an inventory or build menu wide enough to hide the tracker while the player crafts for a
## pin, Pinned rows left at the counts from before a craft was queued or finished.
func _check_tracker_in_view() -> void:
	var tracker: Tracker = _tracker()
	var window: Window = get_window()
	var size_before: Vector2i = window.size
	var gap: float = float(_hud.get(&"screen_gap"))
	var results: Array[String] = []
	var ok: bool = true
	for s: Vector2i in [Vector2i(1920, 1080), Vector2i(1600, 900)]:
		window.size = s
		await _frames(3)
		var sim: Sim = _fresh({}, FREE)
		sim.apply(Cmd.take(sim.lander_id(), &"iron_plate", 20))
		await _install(sim)
		tracker.load_state({})
		tracker.toggle_pin(Tracker.MACHINE, &"drill")
		await _frames(2)
		for which: StringName in [&"build_menu", &"inventory"]:
			await _action(which)
			await _frames(2)
			var panel: Rect2 = (_hud.call(&"open_screen") as Control).get_global_rect()
			var plate: Rect2 = tracker.get_global_rect()
			var covered: PackedStringArray = _hud.call(&"covered_plates")
			var shown: bool = tracker.is_visible_in_tree() and not covered.has("Tracker")
			results.append("%dx%d %s ends at x %.0f, tracker from x %.0f, tracker shown %s" % [s.x, s.y, which, panel.end.x, plate.position.x, shown])
			if not shown or plate.position.x - panel.end.x <= gap:
				ok = false
			if which != &"inventory":
				_hud.call(&"close_screen")
				await _frames(2)
				continue
			var before: Array = tracker.pin_texts()
			var inv: InventoryScreen = _hud.get_node("Inventory") as InventoryScreen
			inv.recipe_scroll().scroll_vertical = 0
			await _frames(1)
			await _click(inv.recipe_row(&"gear"))
			await _frames(2)
			var queued: Array = tracker.pin_texts()
			var ticks: int = 0
			while _of_type(Events.CRAFT_DONE).is_empty() and ticks < 100:
				_step(1)
				ticks += 1
			await _frames(2)
			var done: Array = tracker.pin_texts()
			var still: bool = tracker.is_visible_in_tree()
			_hud.call(&"close_screen")
			await _frames(2)
			results.append("pins %s, queued %s, done after %d ticks %s, still shown %s" % [before, queued, ticks, done, still])
			var want: Array = [[["Drill", [["Gear", "0/3", true], ["Iron plate", "20/3", false]]]],
				[["Drill", [["Gear", "0/3", true], ["Iron plate", "18/3", false]]]],
				[["Drill", [["Gear", "1/3", true], ["Iron plate", "18/3", false]]]]]
			if [before, queued, done] != want or not still:
				ok = false
	window.size = size_before
	await _frames(3)
	tracker.load_state({})
	await _frames(2)
	_check("48 tracker in view: with a pin set, the build menu and the inventory leave the tracker showing at 1920x1080 and 1600x900, and its Pinned rows follow a craft",
		ok, ("screen_gap %.0f; Drill costs 3 gears and 3 iron plates, 20 plates held, a gear takes 2 plates when queued and gives 1 when done; %s")
		% [gap, "; ".join(results)])


## Catches: a Goals toggle that does not reach Settings, a Goal part that stays, Goals off taking
## the other parts with it.
func _check_goals_setting() -> void:
	var tracker: Tracker = _tracker()
	await _install(_full_tracker_sim())
	_pin_full(tracker)
	await _frames(2)
	await _action(&"pause")
	await _click((_hud.get_node("PauseMenu") as PauseMenu).button("Settings"))
	var settings: SettingsScreen = _hud.get_node("Settings") as SettingsScreen
	var off_button: Button = settings.toggle_button(&"goals", false)
	await _click(off_button)
	var hover: String = off_button.tooltip_text
	_hud.call(&"close_screen")
	await _frames(3)
	var parts_off: PackedStringArray = tracker.parts_shown()
	var stored: bool = Settings.goals_enabled
	await _set_goals(true)
	var parts_on: PackedStringArray = tracker.parts_shown()
	tracker.load_state({})
	await _frames(2)
	_check("46 goals setting: Goals off hides the Goal part and keeps Research, Blueprints and Pinned",
		not stored and parts_off == PackedStringArray(["Research", "Blueprints", "Pinned"]) and parts_on == PackedStringArray(["Goal", "Research", "Blueprints", "Pinned"])
		and hover == "Off hides the goal list, the Goal tags and the goal markers.", "stored %s; off %s, on %s; hover '%s'" % [stored, parts_off, parts_on, hover])


## Catches: an action the player uses missing from the Controls screen, a row with no key, a key not
## read from the InputMap, Back or Esc that leave the pause menu closed.
func _check_controls() -> void:
	await _install(_fresh())
	await _action(&"pause")
	var pm: PauseMenu = _hud.get_node("PauseMenu") as PauseMenu
	await _click(pm.button("Controls"))
	var screen: ControlsScreen = _hud.get_node("Controls") as ControlsScreen
	var opened: String = _screen_name()
	var rows: Array = []
	for r: Variant in screen.rows():
		rows.append([(r as Array)[0], Array((r as Array)[1])])
	var listed: Dictionary = {}
	for row: Variant in UiText.CONTROL_ROWS:
		for a: Variant in (row as Array)[1]:
			listed[StringName(a)] = true
	var missing: Array[String] = []
	for a: StringName in InputMap.get_actions():
		if not String(a).begins_with("ui_") and not listed.has(a):
			missing.append(String(a))
	var want: Array = [["Move", ["W", "A", "S", "D"]], ["Look", ["Mouse"]], ["Jump", ["Space"]], ["Sprint", ["Shift"]], ["Mine or place", ["LMB"]],
		["Remove or cancel", ["RMB"]], ["Open or add parts", ["E"]], ["Build menu", ["Q"]], ["Rotate", ["R"]], ["Helmet lamp", ["F"]], ["Inventory", ["Tab"]],
		["Research", ["T"]], ["Planet", ["P"]], ["Hotbar", ["1", "2", "3", "4", "5", "6", "7", "8"]], ["Menu", ["Escape"]]]
	_check("47 controls: the pause menu's Controls lists every action the player uses with its key from the InputMap",
		opened == "Controls" and rows == want and missing.is_empty(), "project.godot [input]; open '%s', missing %s, rows %s" % [opened, missing, rows])
	var hover_box: HoverBox = _hud.get_node("HoverBox") as HoverBox
	var bare: Array = [hover_box.visible, hover_box.has_strip(screen), _with_hovers(screen).size(),
		roundf(screen.get_global_rect().end.y - (screen.get_node("Box/Back") as Control).get_global_rect().end.y)]
	_check("47 controls: no hovers and no hover strip, so the panel ends a plain margin below Back", bare == [false, false, 0, 22.0],
		"ScreenPanelPlain bottom margin 22, ScreenPanel 76 with the strip; got [strip shown, has strip, hovers, px under Back] %s" % [bare])
	await _click(screen.get_node("Box/Back") as Control)
	var back_to: String = _screen_name()
	await _click(pm.button("Controls"))
	await _action(&"pause")
	var esc_to: String = _screen_name()
	_hud.call(&"close_screen")
	await _frames(2)
	_check("47 controls: Back and Esc both return to the pause menu", back_to == "PauseMenu" and esc_to == "PauseMenu", "back '%s', Esc '%s'" % [back_to, esc_to])


## Catches: em dashes, explaining sentences on screen, long hovers.
func _check_text() -> void:
	var sim: Sim = _fresh({}, ALL)
	var lander: int = sim.lander_id()
	var smelter: int = int(sim.apply(Cmd.place(&"smelter", FREE_CELL, 0)).get("id", 0))
	var assembler: int = int(sim.apply(Cmd.place(&"assembler", Vector2i(14, 10), 0)).get("id", 0))
	var battery: int = int(sim.apply(Cmd.place(&"battery", Vector2i(18, 10), 0)).get("id", 0))
	var tank: int = int(sim.apply(Cmd.place(&"tank", Vector2i(22, 10), 0)).get("id", 0))
	sim.apply(Cmd.take(lander, &"iron_plate", 20))
	sim.apply(Cmd.craft(&"gear", 2))
	await _install(sim)
	var problems: Array[String] = []
	var seen: int = 0
	EventBus.look_target_changed.emit({"kind": "deposit", "item": &"iron_ore"})
	EventBus.build_selection_changed.emit(&"drill", 0)
	EventBus.command_refused.emit(&"needs_prereq", {})
	_hud.get_node("Banner").call(&"show_stage", _stage_name(4))
	(_hud.get_node("Notice") as Toast).show_text("Fluid handling", UiText.RESEARCH_DONE)
	await _frames(2)
	seen += _audit(_hud, problems)
	for action: StringName in [&"build_menu", &"inventory", &"research", &"planet"]:
		await _action(action)
		seen += _audit(_hud, problems)
	for id: int in [lander, smelter, assembler, battery, tank]:
		EventBus.machine_open_requested.emit(id)
		await _frames(2)
		seen += _audit(_hud, problems)
	_hud.call(&"close_screen")
	await _action(&"pause")
	seen += _audit(_hud, problems)
	var pause: PauseMenu = _hud.get_node("PauseMenu") as PauseMenu
	await _click(pause.button("Quit"))
	seen += _audit(_hud, problems)
	await _click(pause.get_node("Box/Confirm/Row/No") as Control)
	await _click(pause.button("Settings"))
	seen += _audit(_hud, problems)
	_hud.call(&"close_screen")
	for id: StringName in Game.data.machines:
		_audit_hover("hover %s" % id, UiText.machine_hover(Game.data, id), problems)
	for st: GameData.StageDef in Game.data.planet.stages:
		_audit_hover("stage %s" % st.id, UiText.stage_hover(Game.data, st.id), problems)
		_audit_hover("stage opens %s" % st.id, UiText.stage_opens(Game.data, st.id), problems)
	for m: StringName in Sim.METERS:
		_audit_hover("meter %s" % m, UiText.meter_hover(Game.data, m), problems)
	for key: Variant in UiText.SETTING_HOVER:
		_audit_hover("setting %s" % key, str(UiText.SETTING_HOVER[key]), problems)
	for code: Variant in UiText.ERRORS:
		_audit_label("error %s" % code, str(UiText.ERRORS[code]), problems)
	_check("11 text audit: no em dash, labels at most 60 characters, hovers at most two sentences", problems.is_empty() and seen > 300,
		"%d texts seen; %s" % [seen, "; ".join(problems)])
	var bare: Array[String] = []
	for id: StringName in Game.data.machines:
		if UiText.machine_hover(Game.data, id) == "":
			bare.append("no hover for %s" % id)
	var digit: RegEx = RegEx.create_from_string("\\d")
	for table: Dictionary in [UiText.MACHINE_HOVER, UiText.METER_HOVER, UiText.STAGE_OPENS, UiText.SETTING_HOVER]:
		for key: Variant in table:
			if digit.search(str(table[key])) != null:
				bare.append("a number in the %s template" % key)
	var extractor: String = UiText.machine_hover(Game.data, &"water_extractor")
	var lander_hover: String = UiText.machine_hover(Game.data, &"lander")
	_check("11 hovers: every machine has one, no template writes a number of its own, and the extractor's and lander's read from data",
		bare.is_empty() and extractor == "Makes 2 Water a second from the ground under it. Holds 100 Water and stops when full."
		and lander_hover == "Makes 15 kW day and night. Refills the suit from its Oxygen and Water, which come back only by pipe.",
		"design 8 extractor 2 a second, 100 held; %s; got '%s' and '%s'" % [bare, extractor, lander_hover])
	var plain: Array[String] = [UiText.machine_hover(Game.data, &"assembler"), UiText.meter_hover(Game.data, &"air"),
		str(UiText.SETTING_HOVER[&"air"]), str(UiText.SETTING_HOVER[&"water"]), str(UiText.SETTING_HOVER[&"food"]),
		str(UiText.SETTING_HOVER[&"ssao"]), UiText.LOST_HOVER]
	_check("11 hovers: the reworded hovers say what a thing does and stop", plain == ([
		"Makes the part picked in its panel. Inserters and hands can feed it, but belts cannot.",
		"Refills at the lander. You black out 10 s after it reaches zero.",
		"Off hides the Air meter and stops it draining.",
		"Off hides the Water meter and stops it draining.",
		"Off hides the Food meter and stops it draining.",
		"Sets the shade in corners and under machines, and how soft shadow edges are.",
		"You lose any progress since the last save."] as Array[String]), "blackout 10 s from data; got %s" % [plain])
	await _action(&"build_menu")
	var row: Control = (_hud.get_node("Readings/Box/Rows") as Node).get_child(0) as Control
	_move_mouse(row.get_global_rect().get_center())
	await _frames(2)
	var hovered: Control = get_viewport().gui_get_hovered_control()
	var strip_text: String = (_hud.get_node("HoverBox") as HoverBox).shown_text()
	_check("11 hovers: a reading's hover is reachable while a screen leaves the strip in view, and shows in the screen's hover strip",
		row.is_visible_in_tree() and hovered == row and row.tooltip_text != "" and strip_text == row.tooltip_text,
		"build menu open; hovered %s, strip '%s'" % [hovered.get_path() if hovered != null else "nothing", strip_text])
	_move_mouse(Vector2(4, 1076))
	_hud.call(&"close_screen")
	EventBus.build_selection_changed.emit(&"", 0)


## Not a check: the HUD polls the sim every frame, so print what one frame of that costs.
func _measure() -> void:
	var sim: Sim = _fresh({}, ALL)
	var lander: int = sim.lander_id()
	for item: StringName in [&"iron_plate", &"copper_plate", &"drill", &"power_pole"]:
		sim.apply(Cmd.take(lander, item, 50))
	sim.apply(Cmd.craft(&"gear", 3))
	sim.apply(Cmd.place(&"lab", FREE_CELL, 0))
	sim.apply(Cmd.research(&"logistics"))
	await _install(sim)
	EventBus.build_selection_changed.emit(&"drill", 0)
	var lines: PackedStringArray = PackedStringArray()
	for state: String in ["hud only", "lander prompt", "build menu", "inventory", "lander panel", "research", "planet", "pause menu", "settings"]:
		_hud.call(&"close_screen")
		EventBus.look_target_changed.emit({"kind": "machine", "id": lander, "def": &"lander"} if state == "lander prompt" else {"kind": "none"})
		match state:
			"build menu":
				await _action(&"build_menu")
			"inventory":
				await _action(&"inventory")
			"lander panel":
				EventBus.machine_open_requested.emit(lander)
			"research":
				await _action(&"research")
			"planet":
				await _action(&"planet")
			"pause menu":
				await _action(&"pause")
			"settings":
				await _action(&"pause")
				await _click((_hud.get_node("PauseMenu") as PauseMenu).button("Settings"))
		await _frames(2)
		var start: int = Time.get_ticks_usec()
		for i: int in 200:
			_hud.call(&"_process", 0.016)
		lines.append("%s %.0f us" % [state, float(Time.get_ticks_usec() - start) / 200.0])
	print("INFO  hud _process per frame: %s" % ", ".join(lines))
	_hud.call(&"close_screen")
	await _frames(2)
	var parts: PackedStringArray = PackedStringArray()
	for path: String in ["Readings", "Meters", "Hotbar", "PackMarkers"]:
		var node: Node = _hud.get_node(path)
		var t0: int = Time.get_ticks_usec()
		for i: int in 200:
			node.call(&"refresh", Game.sim)
		parts.append("%s %.0f us" % [path, float(Time.get_ticks_usec() - t0) / 200.0])
	var t1: int = Time.get_ticks_usec()
	for i: int in 200:
		Game.sim.time_of_day()
		Game.sim.readings()
		Game.sim.next_stage()
		Game.sim.meters()
	parts.append("sim queries %.0f us" % (float(Time.get_ticks_usec() - t1) / 200.0))
	var tracker: Tracker = _tracker()
	var t2: int = Time.get_ticks_usec()
	for i: int in 200:
		tracker.refresh(Game.sim, 0.016)
	parts.append("Tracker idle %.0f us" % (float(Time.get_ticks_usec() - t2) / 200.0))
	var t3: int = Time.get_ticks_usec()
	for i: int in 200:
		tracker.set(&"_dirty", true)
		tracker.refresh(Game.sim, 0.016)
	parts.append("Tracker re-read %.0f us" % (float(Time.get_ticks_usec() - t3) / 200.0))
	var gm: GoalMarker = _goal_marker()
	var marker: Dictionary = tracker.current_marker()
	var t4: int = Time.get_ticks_usec()
	for i: int in 200:
		gm.update_goal(Game.sim, marker, 0.016)
	parts.append("GoalMarker %.0f us" % (float(Time.get_ticks_usec() - t4) / 200.0))
	print("INFO  hud parts per frame: %s" % ", ".join(parts))
	EventBus.build_selection_changed.emit(&"", 0)


func _audit(node: Node, problems: Array[String]) -> int:
	var n: int = 0
	var c: Control = node as Control
	if c != null and c.is_visible_in_tree():
		if c is Label and c.has_meta(&"hover_copy"):
			_audit_hover(str(c.get_path()), (c as Label).text, problems)
			n += 1
		elif c is Label:
			_audit_label(str(c.get_path()), (c as Label).text, problems)
			n += 1
		elif c is Button:
			_audit_label(str(c.get_path()), (c as Button).text, problems)
			n += 1
		if c.tooltip_text != "":
			_audit_hover(str(c.get_path()), c.tooltip_text, problems)
			n += 1
	for child: Node in node.get_children():
		n += _audit(child, problems)
	return n


func _audit_label(where: String, text: String, problems: Array[String]) -> void:
	if text.contains(EM_DASH):
		problems.append("%s: em dash in '%s'" % [where, text])
	if text.length() > MAX_LABEL:
		problems.append("%s: %d characters: '%s'" % [where, text.length(), text])


func _audit_hover(where: String, text: String, problems: Array[String]) -> void:
	if text.contains(EM_DASH):
		problems.append("%s: em dash in hover '%s'" % [where, text])
	if text.contains("{"):
		problems.append("%s: unfilled hover '%s'" % [where, text])
	var sentences: int = _sentence.search_all(text).size()
	if sentences > MAX_SENTENCES:
		problems.append("%s: %d sentences in '%s'" % [where, sentences, text])
