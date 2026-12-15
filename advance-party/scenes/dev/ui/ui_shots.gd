## Screenshots of the HUD and screens over the crater and sky, for review, and contact sheets.
##   G:\Godot\Godot_v4.6.2-stable_win64_GDSCRIPTONLY.exe --path advance-party --position -4000,-4000 --resolution 1920x1080 --fixed-fps 60 res://scenes/dev/ui/ui_shots.tscn
## Writes PNGs, contact_sheet.png and tracker_sheet.png to scenes/dev/ui/shots/. The tracker shots
## are scaled to at most SMALL_WIDTH wide. Replaces Game.sim with sims built from in-memory copies
## of data/; no file in data/ changes.
extends Node3D

const AtmoGlobals = preload("res://scripts/world/atmo_globals.gd")
const Tracker = preload("res://scripts/ui/tracker.gd")
const SMALL_WIDTH: int = 1600
const HUD_SCENE: PackedScene = preload("res://scenes/ui/hud.tscn")
const VISOR_SCENE: PackedScene = preload("res://scenes/ui/visor.tscn")
const PACK_SCENE: PackedScene = preload("res://scenes/world/dropped_pack.tscn")
const DATA_DIR: String = "res://data/"
const SHOT_DIR: String = "res://scenes/dev/ui/shots/"
const ALL: Dictionary = {"free_build": true, "free_power": true, "all_unlocked": true}
const FREE: Dictionary = {"free_build": true, "free_power": true}
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const Placement = preload("res://scripts/views/placement.gd")
const SHEET_COLUMNS: int = 5
const SHEET_THUMB: Vector2i = Vector2i(368, 207)
const SHEET_GAP: int = 6

var _raw: Dictionary = {}
var _hud: Control = null
var _shots: Array[String] = []
var _tracker_shots: Array[String] = []
var _camera_rest: Transform3D

@onready var _atmosphere: Node3D = $Atmosphere
@onready var _camera: Camera3D = $Camera3D


func _ready() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	Game.set(&"paused", true)
	_camera_rest = _camera.transform
	_raw = GameData.read_dir(DATA_DIR)
	Game.replace_sim(_fresh(240.0))
	_hud = HUD_SCENE.instantiate() as Control
	_hud.set(&"manage_mouse", false)
	add_child(_hud)
	_run.call_deferred()


func _fresh(day_seconds: float, options: Dictionary = {}, over: Dictionary = {}) -> Sim:
	var raw: Dictionary = _merge(_raw, over)
	(raw["planet"] as Dictionary)["start"]["day_seconds"] = day_seconds
	var data: GameData = GameData.from_dicts(raw)
	Game.data = data
	_atmosphere.set(&"light_fraction", float(data.planet.light_ticks) / float(data.planet.day_ticks))
	return Sim.new_game(data, options)


func _merge(base: Dictionary, over: Dictionary) -> Dictionary:
	var out: Dictionary = base.duplicate(true)
	for key: Variant in over:
		var v: Variant = over[key]
		if v is Dictionary and out.get(key) is Dictionary:
			out[key] = _merge(out[key], v)
		else:
			out[key] = v
	return out


## Sky and sun to match the sim clock, as the planet view would set them.
func _sky() -> void:
	var clock: Dictionary = Game.sim.time_of_day()
	AtmoGlobals.set_value(&"day_time", float(clock["day_tick"]) / float(clock["day_ticks"]))
	AtmoGlobals.set_value(&"sun_factor", float(clock["sun"]))


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame


func _step(n: int) -> void:
	for i: int in n:
		Game.sim.step()
		for e: Dictionary in Game.sim.drain_events():
			EventBus.sim_event.emit(e)


## Runs `total` ticks spread over frames, so the HUD samples along the way.
func _play(total: int, per_frame: int) -> void:
	var done: int = 0
	while done < total:
		var n: int = mini(per_frame, total - done)
		_step(n)
		done += n
		await _frames(1)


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


func _mouse(pos: Vector2) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	get_viewport().push_input(motion, true)


func _click(target: Control) -> void:
	var pos: Vector2 = target.get_global_rect().get_center()
	_mouse(pos)
	await _frames(1)
	for pressed: bool in [true, false]:
		var mb: InputEventMouseButton = InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = pressed
		mb.position = pos
		mb.global_position = pos
		mb.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		get_viewport().push_input(mb, true)
	await _frames(2)


func _hover(pos: Vector2) -> void:
	_mouse(pos)
	await _frames(45)


func _install(sim: Sim) -> void:
	_hud.call(&"close_screen")
	_hud.get_node("Toast").hide()
	_hud.get_node("Notice").hide()
	_hud.get_node("Banner").hide()
	_mouse(Vector2(1916, 1076))
	_camera.transform = _camera_rest
	Game.replace_sim(sim)
	EventBus.look_target_changed.emit({"kind": "none"})
	EventBus.build_selection_changed.emit(&"", 0)
	_sky()
	await _frames(3)


func _shot(file_name: String) -> void:
	_sky()
	await _frames(8)
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var path: String = ProjectSettings.globalize_path(SHOT_DIR) + file_name
	var err: int = image.save_png(path)
	_shots.append(path)
	print("shot %s %dx%d err=%d" % [path, image.get_width(), image.get_height(), err])


## A base a few minutes in: kit unpacked near the lander, pressure up, meters drained a little.
func _base(day_seconds: float) -> Sim:
	var sim: Sim = _fresh(day_seconds)
	var lander: int = sim.lander_id()
	for item: StringName in [&"power_pole", &"solar_panel", &"smelter", &"iron_plate", &"copper_plate", &"drill"]:
		sim.apply(Cmd.take(lander, item, 50))
	sim.apply(Cmd.place(&"power_pole", Vector2i(4, 0), 0))
	sim.apply(Cmd.place(&"solar_panel", Vector2i(6, -2), 0))
	sim.apply(Cmd.place(&"smelter", Vector2i(6, 1), 0))
	sim.planet.add_terraform(&"pressure", 0.55)
	for i: int in 2400:
		sim.step()
	sim.drain_events()
	return sim


## A lab on free power with survey packs in it, for the research shots.
func _lab_base(options: Dictionary) -> Array:
	var sim: Sim = _fresh(240.0, options)
	var lab: int = int(sim.apply(Cmd.place(&"lab", Vector2i(10, 10), 0)).get("id", 0))
	sim.backpack.add(&"survey_pack", 50)
	sim.apply(Cmd.put(lab, &"survey_pack", 50))
	return [sim, lab]


func _run() -> void:
	await _frames(4)
	await _install(_base(120.0))
	EventBus.build_selection_changed.emit(&"drill", 1)
	EventBus.look_target_changed.emit({"kind": "deposit", "item": &"iron_ore"})
	await _shot("hud_day.png")

	await _install(_base(600.0))
	EventBus.look_target_changed.emit({"kind": "machine", "id": Game.sim.lander_id(), "def": &"lander"})
	await _shot("hud_night.png")

	await _install(_fresh(240.0))
	EventBus.look_target_changed.emit({"kind": "machine", "id": Game.sim.lander_id(), "def": &"lander"})
	await _shot("lander_prompt_1200.png")

	var quick: Dictionary = {"rules": {"survival": {"air_seconds": 20, "water_seconds": 20}}}
	await _install(_fresh(240.0, {}, _merge(quick, {"rules": {"lander_stock": {"oxygen": 410, "water": 1000}}})))
	for trip: int in 8:
		_step(400)
		UiKit.send(Cmd.refill())
	EventBus.look_target_changed.emit({"kind": "machine", "id": Game.sim.lander_id(), "def": &"lander"})
	await _shot("lander_prompt_250.png")

	await _install(_fresh(240.0, {}, _merge(quick, {"rules": {"lander_stock": {"oxygen": 20, "water": 100}}})))
	_step(400)
	UiKit.send(Cmd.refill())
	_step(100)
	UiKit.send(Cmd.refill())
	EventBus.look_target_changed.emit({"kind": "machine", "id": Game.sim.lander_id(), "def": &"lander"})
	await _shot("lander_prompt_0.png")
	EventBus.machine_open_requested.emit(Game.sim.lander_id())
	await _shot("machine_lander_empty.png")

	var bp: Sim = _base(120.0)
	bp.apply(Cmd.take(bp.lander_id(), &"iron_plate", 50))
	var oven_bp: int = int(bp.apply(Cmd.place(&"regolith_oven", Vector2i(10, 6), 0)).get("id", 0))
	await _install(bp)
	_camera.rotate_object_local(Vector3.RIGHT, deg_to_rad(-38.0))
	EventBus.look_target_changed.emit({"kind": "blueprint", "id": oven_bp, "def": &"regolith_oven"})
	await _shot("hud_blueprint_target.png")

	await _install(_base(120.0))
	EventBus.build_selection_changed.emit(&"smelter", 0)
	EventBus.command_refused.emit(&"blocked", {})
	await _shot("hud_toast.png")

	await _install(_base(120.0))
	EventBus.sim_event.emit({"type": Events.RESEARCH_DONE, "tech": &"fluid_handling",
		"machines": [&"pipe", &"tank", &"chemical_plant"], "recipes": [&"melt_ice"]})
	await _shot("hud_research_done.png")

	var bm: Sim = _fresh(240.0, ALL)
	bm.apply(Cmd.take(bm.lander_id(), &"iron_plate", 6))
	bm.apply(Cmd.take(bm.lander_id(), &"copper_plate", 3))
	await _install(bm)
	(_hud.get_node("BuildMenu") as Node).call(&"mark_new", [&"belt", &"inserter"])
	await _action(&"build_menu")
	var entry: Control = (_hud.get_node("BuildMenu") as Node).call(&"entry_for", &"solar_panel") as Control
	await _hover(entry.get_global_rect().position + Vector2(130, 24))
	await _shot("build_menu.png")

	await _install(_fresh(240.0, ALL))
	await _action(&"build_menu")
	var menu: Node = _hud.get_node("BuildMenu")
	var extractor: Control = menu.call(&"entry_for", &"water_extractor") as Control
	(menu.call(&"scroll_box") as ScrollContainer).ensure_control_visible(extractor)
	await _frames(3)
	await _hover(extractor.get_global_rect().position + Vector2(130, 24))
	await _shot("build_menu_extractor.png")

	var pk: Sim = _fresh(240.0)
	for item: StringName in [&"solar_panel", &"drill", &"regolith_oven", &"lab"]:
		pk.apply(Cmd.take(pk.lander_id(), item, 2))
	pk.apply(Cmd.take(pk.lander_id(), &"iron_plate", 6))
	await _install(pk)
	await _action(&"build_menu")
	var drill_entry: Control = (_hud.get_node("BuildMenu") as Node).call(&"entry_for", &"drill") as Control
	var drill_chip: Control = (drill_entry.call(&"chips") as Array)[0] as Control
	await _hover(drill_chip.get_global_rect().get_center())
	await _shot("build_menu_packed.png")

	var np: Sim = _fresh(240.0, {"free_build": true})
	var np_smelter: int = int(np.apply(Cmd.place(&"smelter", Vector2i(10, 10), 0)).get("id", 0))
	np.drain_events()
	await _install(_at_goal(np, "iron", ["drill", "smelter"]))
	var smelter_model: Node3D = _stand_model(np_smelter)
	_view_from(smelter_model.global_position, 8.0, 20.0, 1.6)
	_camera.rotate_object_local(Vector3.UP, deg_to_rad(-10.0))
	EventBus.look_target_changed.emit({"kind": "machine", "id": np_smelter, "def": &"smelter"})
	await _shot("prompt_no_power.png")
	smelter_model.queue_free()

	await _install(_at_goal(_fresh(240.0, FREE), "unpack"))
	var lander_model: Node3D = _stand_model(Game.sim.lander_id())
	for az: float in [0.0, 45.0]:
		_view_from(lander_model.global_position, 10.0, az, 1.6)
		await _shot("marker_lander_10m_%d.png" % roundi(az))
	lander_model.queue_free()

	var inv: Sim = _fresh(240.0)
	var lander: int = inv.lander_id()
	for item: StringName in [&"iron_plate", &"copper_plate", &"ration", &"drill", &"power_pole"]:
		inv.apply(Cmd.take(lander, item, 50))
	inv.apply(Cmd.craft(&"gear", 3))
	inv.apply(Cmd.craft(&"wire", 4))
	for i: int in 30:
		inv.step()
	inv.drain_events()
	await _install(inv)
	await _action(&"inventory")
	await _shot("inventory.png")

	var sm: Sim = _fresh(240.0, ALL)
	var smelter: int = int(sm.apply(Cmd.place(&"smelter", Vector2i(10, 10), 0)).get("id", 0))
	sm.backpack.add(&"iron_ore", 30)
	sm.backpack.add(&"copper_ore", 12)
	sm.backpack.add(&"gear", 8)
	sm.apply(Cmd.put(smelter, &"iron_ore", 30))
	for i: int in 250:
		sm.step()
	sm.drain_events()
	await _install(sm)
	EventBus.machine_open_requested.emit(smelter)
	await _shot("machine_smelter.png")

	await _install(_fresh(240.0))
	EventBus.machine_open_requested.emit(Game.sim.lander_id())
	await _shot("machine_lander.png")

	var pw: Sim = _fresh(240.0, {"free_build": true, "all_unlocked": true})
	pw.apply(Cmd.place(&"solar_panel", Vector2i(10, 10), 0))
	pw.apply(Cmd.place(&"solar_panel", Vector2i(10, 13), 0))
	pw.apply(Cmd.place(&"power_pole", Vector2i(13, 12), 0))
	var battery: int = int(pw.apply(Cmd.place(&"battery", Vector2i(14, 13), 0)).get("id", 0))
	for i: int in 1200:
		pw.step()
	pw.drain_events()
	await _install(pw)
	EventBus.machine_open_requested.emit(battery)
	await _shot("machine_battery.png")

	await _install(_fresh(240.0, FREE))
	await _action(&"research")
	await _shot("research_start.png")

	var mid: Array = _lab_base(FREE)
	var mid_sim: Sim = mid[0]
	mid_sim.apply(Cmd.research(&"automation"))
	for i: int in 600:
		mid_sim.step()
	mid_sim.apply(Cmd.research(&"logistics"))
	for i: int in 330:
		mid_sim.step()
	mid_sim.drain_events()
	await _install(mid_sim)
	await _action(&"research")
	await _shot("research_mid.png")

	var late: Array = _lab_base(FREE)
	var late_sim: Sim = late[0]
	late_sim.research.load_state(late_sim, {"current": "wind_power", "done": ["automation", "logistics", "power_storage", "albedo", "air_sampling"],
		"paid": {"wind_power": {"survey_pack": 15}, "sorting": {"survey_pack": 6}}})
	await _install(late_sim)
	await _action(&"research")
	await _shot("research_late.png")

	await _install(_fresh(240.0, FREE, {"techs": {"techs": {"deep_test": {"name": "Deep test", "cost": {"survey_pack": 1}, "needs": ["hydrology"]}}}}))
	await _action(&"research")
	var tree_node: Control = (_hud.get_node("Research") as Node).call(&"node_for", &"logistics") as Control
	await _hover(tree_node.get_global_rect().get_center())
	await _shot("research_six_columns.png")

	var window: Window = get_window()
	var size_before: Vector2i = window.size
	for s: Vector2i in [Vector2i(1920, 1080), Vector2i(1600, 900)]:
		window.size = s
		await _frames(3)
		var fluid: Array = _lab_base(FREE)
		var fluid_sim: Sim = fluid[0]
		fluid_sim.research.load_state(fluid_sim, {"current": "fluid_handling", "done": ["automation", "life_support", "air_sampling"],
			"paid": {"fluid_handling": {"survey_pack": 8}}})
		await _install(fluid_sim)
		await _action(&"research")
		await _shot("research_life_support_%dx%d.png" % [s.x, s.y])
	_hud.call(&"close_screen")
	window.size = size_before
	await _frames(3)

	await _install(_base(120.0))
	await _action(&"planet")
	for i: int in 30:
		Game.sim.planet.add_terraform(&"pressure", 0.012)
		Game.sim.planet.add_terraform(&"forcing", 0.04)
		await _play(20, 20)
	var reading: Control = (_hud.get_node("Planet") as Node).call(&"reading_row", &"pressure") as Control
	await _hover(reading.get_global_rect().get_center())
	await _shot("planet_start.png")

	var two: Sim = _base(120.0)
	two.planet.add_terraform(&"pressure", 1.6)
	two.planet.add_terraform(&"forcing", 26.0)
	for i: int in 3000:
		two.step()
	two.drain_events()
	await _install(two)
	await _action(&"planet")
	for i: int in 30:
		Game.sim.planet.add_terraform(&"pressure", 0.02)
		Game.sim.planet.add_terraform(&"forcing", 0.05)
		await _play(20, 20)
	var stage_row: Control = (_hud.get_node("Planet") as Node).call(&"stage_row", &"soft_suit") as Control
	await _hover(stage_row.get_global_rect().position + Vector2(60, 16))
	await _shot("planet_two_stages.png")

	await _install(_base(120.0))
	await _action(&"pause")
	await _hover((_hud.get_node("PauseMenu/Box/NewGame") as Control).get_global_rect().get_center())
	await _shot("pause_menu.png")

	await _install(_base(120.0))
	await _action(&"pause")
	await _click(_hud.get_node("PauseMenu/Box/Settings") as Control)
	await _hover((_hud.get_node("Settings/Box/Rows/Air/Off") as Control).get_global_rect().get_center())
	await _shot("settings.png")

	var low: Sim = _fresh(240.0, {}, {"rules": {"survival": {"air_seconds": 20}}})
	for trip: int in 2:
		low.apply(Cmd.take(low.lander_id(), &"iron_plate", 5))
		for i: int in 600:
			low.step()
	for e: Dictionary in low.drain_events():
		if e["type"] == Events.BLACKOUT:
			var pos: Array = [-14, 0, 9] if int(e["pack"]) == 1 else [14, 0, 20]
			low.apply(Cmd.set_pack_position(int(e["pack"]), pos))
	for i: int in 365:
		low.step()
	low.drain_events()
	await _install(low)
	await _shot("hud_low_air_pack.png")

	await _install(_base(120.0))
	_hud.get_node("Banner").call(&"show_stage", Game.data.planet.stages[0].name)
	await _shot("stage_banner.png")

	var models: Array[Node3D] = await _packs([Vector2(12.5, 7.0), Vector2(30.5, 13.0)])
	await _shot("hud_pack_mid.png")
	_free_all(models)
	models = await _packs([Vector2(3.0, 8.3), Vector2(30.5, 13.0)])
	var near_pack: Dictionary = Game.sim.dropped_packs()[0]
	EventBus.look_target_changed.emit({"kind": "pack", "pack": int(near_pack["id"])})
	await _shot("hud_pack_near.png")
	_free_all(models)

	var visor: Control = VISOR_SCENE.instantiate() as Control
	visor.name = &"Visor"
	visor.set(&"use_sim", false)
	add_child(visor)
	move_child(visor, _hud.get_index())
	_hud.set(&"visor_path", ^"../Visor")
	await _install(_base(120.0))
	EventBus.build_selection_changed.emit(&"drill", 1)
	EventBus.command_refused.emit(&"blocked", {})
	for b: float in [0.45, 0.85]:
		visor.set(&"blackout", b)
		await _shot("hud_blackout_%02d.png" % roundi(b * 100.0))
	visor.queue_free()
	await _frames(1)

	await _tracker_run()
	_sheet(_shots, "contact_sheet.png")
	_sheet(_tracker_shots, "tracker_sheet.png")
	get_tree().quit(0)


func _tracker() -> Tracker:
	return _hud.get_node("TopRight/Tracker") as Tracker


## `sim` as a save brings it back with goal `goal` current and the steps in `done` ticked.
func _at_goal(sim: Sim, goal: String, done: Array = []) -> Sim:
	var d: Dictionary = sim.to_dict()
	d["goals"] = {"goal": goal, "steps": done}
	return Sim.from_dict(d, sim.data)


## The shot scaled down to SMALL_WIDTH when wider, for the tracker sheet.
func _small_shot(file_name: String) -> void:
	_sky()
	await _frames(8)
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if image.get_width() > SMALL_WIDTH:
		image.resize(SMALL_WIDTH, roundi(float(image.get_height()) * float(SMALL_WIDTH) / float(image.get_width())), Image.INTERPOLATE_LANCZOS)
	var path: String = ProjectSettings.globalize_path(SHOT_DIR) + file_name
	var err: int = image.save_png(path)
	_tracker_shots.append(path)
	print("shot %s %dx%d err=%d" % [path, image.get_width(), image.get_height(), err])


## Goal, Research, Blueprints and pins together: Life support with the extractor's hover under the
## current step, Logistics researching, four blueprints missing six parts.
func _full_tracker() -> Sim:
	var sim: Sim = _fresh(240.0, {"free_power": true})
	sim.apply(Cmd.take(sim.lander_id(), &"lab", 1))
	var lab: int = int(sim.apply(Cmd.place(&"lab", Vector2i(20, 10), 0)).get("id", 0))
	sim.backpack.add(&"survey_pack", 20)
	sim.apply(Cmd.put(lab, &"survey_pack", 20))
	sim.apply(Cmd.research(&"logistics"))
	sim.apply(Cmd.place(&"solar_panel", Vector2i(10, 10), 0))
	sim.apply(Cmd.place(&"regolith_oven", Vector2i(10, 14), 0))
	sim.apply(Cmd.place(&"lab", Vector2i(14, 10), 0))
	sim.apply(Cmd.place(&"drill", Vector2i(-40, -20), 0))
	sim.apply(Cmd.take(sim.lander_id(), &"iron_plate", 6))
	for i: int in 200:
		sim.step()
	sim.drain_events()
	return _at_goal(sim, "life_support", ["tech"])


func _tracker_run() -> void:
	var tracker: Tracker = _tracker()
	tracker.load_state({})
	await _install(_fresh(240.0))
	await _small_shot("tracker_goal_1.png")

	await _install(_at_goal(_fresh(240.0, {"free_build": true, "free_power": true}), "iron"))
	await _frames(2)
	var target: Dictionary = (_hud.get_node("GoalMarker") as Node).call(&"target") as Dictionary
	if target.has("world"):
		var at: Vector3 = target["world"]
		_camera.look_at(at)
		_camera.rotate_object_local(Vector3.UP, deg_to_rad(12.0))
		_camera.rotate_object_local(Vector3.RIGHT, deg_to_rad(4.0))
	await _small_shot("tracker_goal_3_marker.png")

	var window: Window = get_window()
	var size_before: Vector2i = window.size
	for s: Vector2i in [Vector2i(1920, 1080), Vector2i(1600, 900), Vector2i(1280, 720)]:
		window.size = s
		await _frames(3)
		await _install(_full_tracker())
		tracker.load_state({})
		tracker.toggle_pin(Tracker.MACHINE, &"regolith_oven")
		tracker.toggle_pin(Tracker.RECIPE, &"survey_pack")
		await _small_shot("tracker_full.png" if s.x == 1920 else "tracker_full_%d.png" % s.x)
	window.size = size_before
	await _frames(3)
	tracker.load_state({})

	var power: Sim = _at_goal(_fresh(240.0, {"free_build": true, "free_power": true}), "power")
	power.apply(Cmd.place(&"solar_panel", Vector2i(10, 10), 0))
	power.apply(Cmd.place(&"solar_panel", Vector2i(10, 13), 0))
	power.drain_events()
	await _install(power)
	Game.send(Cmd.place(&"power_pole", Vector2i(13, 12), 0))
	_step(1)
	await _small_shot("tracker_goal_done.png")

	await _install(_at_goal(_fresh(240.0, {"free_build": true, "free_power": true}), "power"))
	tracker.toggle_pin(Tracker.MACHINE, &"smelter")
	(_hud.get_node("BuildMenu") as Node).call(&"mark_new", [&"crate"])
	await _action(&"build_menu")
	var smelter_entry: Control = (_hud.get_node("BuildMenu") as Node).call(&"entry_for", &"smelter") as Control
	await _hover(smelter_entry.get_global_rect().position + Vector2(130, 24))
	await _small_shot("build_menu_goal_pin.png")
	_hud.call(&"close_screen")
	tracker.load_state({})

	var inv: Sim = _at_goal(_fresh(240.0), "research")
	for item: StringName in [&"iron_plate", &"copper_plate"]:
		inv.apply(Cmd.take(inv.lander_id(), item, 20))
	await _install(inv)
	tracker.toggle_pin(Tracker.RECIPE, &"frame")
	await _action(&"inventory")
	var inventory: Node = _hud.get_node("Inventory")
	var survey_row: Control = inventory.call(&"recipe_row", &"survey_pack") as Control
	(inventory.call(&"recipe_scroll") as ScrollContainer).ensure_control_visible(survey_row)
	await _frames(3)
	var frame_row: Control = inventory.call(&"recipe_row", &"frame") as Control
	await _hover(frame_row.get_global_rect().position + Vector2(120, 20))
	await _small_shot("inventory_goal_pin.png")
	_hud.call(&"close_screen")
	tracker.load_state({})

	await _install(_at_goal(_fresh(240.0, {"free_build": true, "free_power": true}), "life_support"))
	await _action(&"research")
	await _small_shot("research_goal.png")
	_hud.call(&"close_screen")

	await _install(_fresh(240.0))
	await _action(&"pause")
	await _click(_hud.get_node("PauseMenu/Box/Controls") as Control)
	await _small_shot("controls.png")
	_hud.call(&"close_screen")

	await _install(_fresh(240.0))
	await _action(&"pause")
	await _click(_hud.get_node("PauseMenu/Box/Settings") as Control)
	await _hover((_hud.get_node("Settings/Box/Rows/Goals/Off") as Control).get_global_rect().get_center())
	await _small_shot("settings_goals.png")
	_hud.call(&"close_screen")


## The model of entity `id` of Game.sim stood where the world's views would put it.
func _stand_model(id: int) -> Node3D:
	var sim: Sim = Game.sim
	var def: GameData.MachineDef = sim.def_of(id)
	var rot: int = sim.rotation_of(id)
	var model: Node3D = Placement.scene(def.id).instantiate() as Node3D
	add_child(model)
	model.global_transform = Placement.entity_transform(sim, def, sim.origin_of(id), rot, rot)
	return model


## The camera `metres` from `base`, eyes `eye` metres up, from compass bearing `az` degrees (0 is
## south of it), looking level at it.
func _view_from(base: Vector3, metres: float, az: float, eye: float) -> void:
	var a: float = deg_to_rad(az)
	_camera.global_position = base + Vector3(sin(a), 0.0, cos(a)) * sqrt(metres * metres - eye * eye) + Vector3(0.0, eye, 0.0)
	_camera.look_at(base + Vector3(0.0, eye, 0.0))


## Moves the first packs of a sim with two blackouts behind it to `spots` (x, z) on the ground,
## stands a pack model at each and installs the sim. Returns the models.
func _packs(spots: Array[Vector2]) -> Array[Node3D]:
	var sim: Sim = _fresh(240.0, {}, {"rules": {"survival": {"air_seconds": 20}}})
	for trip: int in 2:
		sim.apply(Cmd.take(sim.lander_id(), &"iron_plate", 5))
		for i: int in 600:
			sim.step()
	var packs: Array[int] = []
	for e: Dictionary in sim.drain_events():
		if e["type"] == Events.BLACKOUT:
			packs.append(int(e["pack"]))
	var models: Array[Node3D] = []
	for i: int in mini(packs.size(), spots.size()):
		var at: Vector3 = _ground(spots[i])
		sim.apply(Cmd.set_pack_position(packs[i], [at.x, at.y, at.z]))
		var model: Node3D = PACK_SCENE.instantiate() as Node3D
		add_child(model)
		model.position = at
		models.append(model)
	await _install(sim)
	return models


## The terrain point under (x, z).
func _ground(xz: Vector2) -> Vector3:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(xz.x, 200.0, xz.y), Vector3(xz.x, -200.0, xz.y), 1)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.has("position"):
		return Vector3(xz.x, 0.0, xz.y)
	var at: Vector3 = hit["position"]
	return at


func _free_all(nodes: Array[Node3D]) -> void:
	for n: Node3D in nodes:
		n.queue_free()


## `shots` scaled into one sheet, SHEET_COLUMNS across, in the order taken.
func _sheet(shots: Array[String], file_name: String) -> void:
	var rows: int = ceili(float(shots.size()) / float(SHEET_COLUMNS))
	var w: int = SHEET_COLUMNS * SHEET_THUMB.x + (SHEET_COLUMNS + 1) * SHEET_GAP
	var h: int = rows * SHEET_THUMB.y + (rows + 1) * SHEET_GAP
	var sheet: Image = Image.create(w, h, false, Image.FORMAT_RGB8)
	sheet.fill(Color(0.08, 0.08, 0.09))
	for i: int in shots.size():
		var img: Image = Image.load_from_file(shots[i])
		if img == null:
			continue
		img.convert(Image.FORMAT_RGB8)
		img.resize(SHEET_THUMB.x, SHEET_THUMB.y, Image.INTERPOLATE_LANCZOS)
		@warning_ignore("integer_division")
		var at: Vector2i = Vector2i(SHEET_GAP + (i % SHEET_COLUMNS) * (SHEET_THUMB.x + SHEET_GAP), SHEET_GAP + (i / SHEET_COLUMNS) * (SHEET_THUMB.y + SHEET_GAP))
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, SHEET_THUMB), at)
	var path: String = ProjectSettings.globalize_path(SHOT_DIR) + file_name
	print("sheet %s %dx%d err=%d" % [path, w, h, sheet.save_png(path)])
