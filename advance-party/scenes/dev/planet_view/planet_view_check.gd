## Drives the real sim through PlanetView and checks the shader globals and the stage moments.
##   G:\Godot\Godot_v4.6.2-stable_win64_GDSCRIPTONLY.exe --path advance-party --position -4000,-4000 --resolution 1600x900 --fixed-fps 60 res://scenes/dev/planet_view/planet_view_check.tscn
## Replaces Game.sim with sims built from in-memory copies of data/. No file in data/ changes.
extends Node3D

const AtmoGlobals = preload("res://scripts/world/atmo_globals.gd")

const VIEW_SCENE: PackedScene = preload("res://scenes/world/planet_view.tscn")
const DATA_DIR: String = "res://data/"
const SHOT_DIR: String = "res://scenes/dev/planet_view/shots/"
const FREE: Dictionary = {"free_build": true, "free_power": true, "all_unlocked": true}
const TICKS_PER_SECOND: int = 20

# Worked out from data/planet.json: day 720 s with 480 s of light, 30 s ramps.
const NOON_SECONDS: float = 240.0
const MIDNIGHT_SECONDS: float = 600.0
const DAY_TICKS: float = 14400.0
const SETTLE_SECONDS: float = 6.0

class ErrorCatcher extends Logger:
	var errors: Array[String] = []
	var _mutex: Mutex = Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == Logger.ERROR_TYPE_WARNING:
			return
		_mutex.lock()
		errors.append("%s:%d %s %s" % [file, line, code, rationale])
		_mutex.unlock()

var _catcher: ErrorCatcher = ErrorCatcher.new()
var _failures: int = 0
var _raw: Dictionary = {}
var _view: Node = null
var _events: Array[Dictionary] = []
var _started: Array[StringName] = []
var _finished: Array[StringName] = []
var _saved_data: GameData = null
var _saved_paused: bool = false
var _bus_started: Array[StringName] = []
var _bus_finished: Array[StringName] = []

@onready var _atmosphere: Node3D = $Atmosphere


func _init() -> void:
	OS.add_logger(_catcher)


func _ready() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	_raw = GameData.read_dir(DATA_DIR)
	_saved_data = Game.data
	# The check steps the sim itself; Game would otherwise step it on frames the check awaits.
	_saved_paused = Game.paused
	Game.paused = true
	EventBus.stage_moment_started.connect(func(id: StringName) -> void: _bus_started.append(id))
	EventBus.stage_moment_finished.connect(func(id: StringName) -> void: _bus_finished.append(id))
	_view = $PlanetView
	_run.call_deferred()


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


func _make_data(planet_start: Dictionary) -> GameData:
	return GameData.from_dicts(_merge(_raw.duplicate(true), {"planet": {"start": planet_start}}))


func _fresh(planet_start: Dictionary, options: Dictionary = {}) -> Sim:
	var data: GameData = _make_data(planet_start)
	Game.data = data
	return Sim.new_game(data, options)


## Puts `sim` into Game and builds a new PlanetView on it.
func _install(sim: Sim) -> void:
	Game.sim = sim
	_rebuild_view()
	await _frames(1)


func _rebuild_view() -> void:
	if _view != null:
		remove_child(_view)
		_view.free()
	AtmoGlobals.reset()
	_events.clear()
	_started.clear()
	_finished.clear()
	_bus_started.clear()
	_bus_finished.clear()
	_view = VIEW_SCENE.instantiate()
	add_child(_view)
	_view.connect(&"stage_moment_started", func(id: StringName) -> void: _started.append(id))
	_view.connect(&"stage_moment_finished", func(id: StringName) -> void: _finished.append(id))
	var data: GameData = Game.data
	_atmosphere.set(&"light_fraction", float(data.planet.light_ticks) / float(data.planet.day_ticks))


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame


func _seconds(seconds: float) -> void:
	var elapsed: float = 0.0
	while elapsed < seconds:
		await get_tree().process_frame
		elapsed += get_process_delta_time()


func _step(n: int) -> void:
	for i: int in n:
		Game.sim.step()
		for e: Dictionary in Game.sim.drain_events():
			_events.append(e)
			EventBus.sim_event.emit(e)


## Steps until an event of `type` arrives, at most `limit` ticks. Returns the ticks stepped, or -1.
func _step_until(type: StringName, limit: int) -> int:
	for i: int in limit:
		var seen: int = _events.size()
		_step(1)
		for j: int in range(seen, _events.size()):
			if _events[j]["type"] == type:
				return i + 1
	return -1


func _g(name: StringName) -> float:
	return AtmoGlobals.get_value(name)


func _near(a: float, b: float, tol: float) -> bool:
	return absf(a - b) <= tol


func _shot(file_name: String) -> void:
	await _frames(10)
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var path: String = ProjectSettings.globalize_path(SHOT_DIR) + file_name
	var err: int = image.save_png(path)
	print("shot %s %dx%d err=%d" % [path, image.get_width(), image.get_height(), err])


func _oven_sim(start: Dictionary) -> Sim:
	var sim: Sim = _fresh(start, FREE)
	var oven: int = int(sim.apply(Cmd.place(&"regolith_oven", Vector2i(30, 10), 0))["id"])
	sim.backpack.add(&"carbonate", 10)
	sim.apply(Cmd.put(oven, &"carbonate", 10))
	return sim


func _run() -> void:
	await _frames(2)
	await _check_fresh()
	await _check_clock()
	await _check_blue_sky_day()
	await _check_blue_sky_night()
	await _check_clouds_stage()
	await _check_no_node_stage()
	await _check_first_rain_night()
	await _check_resync()
	await _check_frost()
	_check("no script or shader errors", _catcher.errors.is_empty(), "%d errors, first: %s" % [_catcher.errors.size(), _catcher.errors[0] if not _catcher.errors.is_empty() else "none"])
	print("SPIKE RESULT: %s" % ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	Game.data = _saved_data
	Game.paused = _saved_paused
	get_tree().quit(0 if _failures == 0 else 1)


func _check_fresh() -> void:
	var start: Dictionary = _raw["planet"]["start"]
	var heat: Dictionary = _raw["planet"]["heat"]
	await _install(_fresh({"day_seconds": NOON_SECONDS}))
	var p: float = _g(&"planet_pressure")
	var h: float = _g(&"planet_heat")
	_check("fresh game: pressure and heat are the start values", _near(p, float(start["pressure_kpa"]), 1e-4) and _near(h, float(heat["base_k"]), 1e-3), "pressure %.4f heat %.3f" % [p, h])
	var stages: float = _g(&"stage_sky") + _g(&"stage_clouds") + _g(&"stage_thaw") + _g(&"stage_rain")
	_check("fresh game: frost 1, wetness 0, pond 0, every stage 0", _g(&"planet_frost") == 1.0 and _g(&"planet_wetness") == 0.0 and _g(&"pond_level") == 0.0 and stages == 0.0, "frost %.3f wet %.3f pond %.3f stages %.3f" % [_g(&"planet_frost"), _g(&"planet_wetness"), _g(&"pond_level"), stages])
	await _shot("start_noon.png")


func _check_clock() -> void:
	await _install(_fresh({"day_seconds": 0}))
	_step(300)
	await _frames(1)
	_check("clock: 300 ticks in, mid dawn ramp", _near(_g(&"day_time"), 0.0208333, 1e-5) and _near(_g(&"sun_factor"), 0.5, 1e-5), "day_time %.5f sun %.4f" % [_g(&"day_time"), _g(&"sun_factor")])
	_step(4500)
	await _frames(1)
	_check("clock: noon", _near(_g(&"day_time"), 0.3333333, 1e-5) and _g(&"sun_factor") == 1.0, "day_time %.5f sun %.4f" % [_g(&"day_time"), _g(&"sun_factor")])
	_step(7200)
	await _frames(1)
	_check("clock: midnight", _near(_g(&"day_time"), 0.8333333, 1e-5) and _g(&"sun_factor") == 0.0, "day_time %.5f sun %.4f" % [_g(&"day_time"), _g(&"sun_factor")])


func _check_blue_sky_day() -> void:
	await _install(_oven_sim({"pressure_kpa": 1.995, "dry_ice_kpa": 0, "day_seconds": NOON_SECONDS}))
	_check("blue sky day: not fired and sky 0 at the start", _g(&"stage_sky") == 0.0 and _started.is_empty(), "sky %.3f" % _g(&"stage_sky"))
	var ticks: int = _step_until(&"stage", 1000)
	var moment: Node = _view.get_node("BlueSky")
	_check("blue sky day: moment is playing in the same step as the stage event", ticks > 0 and bool(moment.call(&"is_playing")) and _started == [&"blue_sky"], "ticks %d playing %s started %s" % [ticks, str(moment.call(&"is_playing")), str(_started)])
	var duration: float = float(moment.get(&"duration"))
	await _seconds(duration * 0.5)
	var mid: float = _g(&"stage_sky")
	_check("blue sky day: sky is part way at half duration", mid > 0.1 and mid < 0.9, "stage_sky %.3f" % mid)
	await _shot("blue_sky_mid.png")
	await _seconds(duration * 0.5 + 1.0)
	_check("blue sky day: sky 1, finished once, started once", _g(&"stage_sky") == 1.0 and _finished == [&"blue_sky"] and _started == [&"blue_sky"], "sky %.3f started %s finished %s" % [_g(&"stage_sky"), str(_started), str(_finished)])
	await _shot("blue_sky_done.png")


func _check_blue_sky_night() -> void:
	await _install(_oven_sim({"pressure_kpa": 1.995, "dry_ice_kpa": 0, "day_seconds": MIDNIGHT_SECONDS}))
	var ticks: int = _step_until(&"stage", 1000)
	var moment: Node = _view.get_node("BlueSky")
	await _seconds(0.5)
	_check("blue sky night: stage fires but the moment does not start", ticks > 0 and not bool(moment.call(&"is_playing")) and _started.is_empty() and _g(&"stage_sky") == 0.0, "ticks %d playing %s sky %.3f" % [ticks, str(moment.call(&"is_playing")), _g(&"stage_sky")])
	var to_dawn: int = _step_until(&"dawn", 3000)
	await _frames(1)
	_check("blue sky night: still held on the dawn tick, sun factor 0", to_dawn > 0 and not bool(moment.call(&"is_playing")) and _started.is_empty() and _bus_started.is_empty(), "ticks to dawn %d playing %s started %s" % [to_dawn, str(moment.call(&"is_playing")), str(_started)])
	_step(1)
	await _frames(1)
	_check("blue sky night: moment starts one tick after dawn, sun factor above 0", bool(moment.call(&"is_playing")) and _started == [&"blue_sky"] and _bus_started == [&"blue_sky"], "sun %.4f playing %s started %s bus %s" % [_g(&"sun_factor"), str(moment.call(&"is_playing")), str(_started), str(_bus_started)])


## Forcing that sits half a unit of dark dust short of the heat Clouds needs at the starting
## pressure, from planet.json and machines.json, so one unit in the spreader fires the stage.
func _forcing_below_clouds() -> float:
	var planet: Dictionary = _raw["planet"]
	var heat_rule: Dictionary = planet["heat"]
	var need: float = 0.0
	for s: Dictionary in planet["stages"] as Array:
		if String(s["id"]) == "clouds":
			for c: Dictionary in s["when"] as Array:
				if String(c["reading"]) == "heat":
					need = float(c["at_least"])
	var start: Dictionary = planet["start"]
	var from_air: float = float(heat_rule["k_per_doubling"]) * log(float(start["pressure_kpa"]) / float(heat_rule["reference_kpa"])) / log(2.0)
	var machines: Dictionary = _raw["machines"]
	var spreader: Dictionary = machines["dust_spreader"]
	return need - float(heat_rule["base_k"]) - from_air - 0.5 * float(spreader["per_unit"])


func _check_clouds_stage() -> void:
	var sim: Sim = _fresh({"forcing_k": _forcing_below_clouds(), "dry_ice_kpa": 0, "day_seconds": NOON_SECONDS}, FREE)
	var spreader: int = int(sim.apply(Cmd.place(&"dust_spreader", Vector2i(30, 10), 0))["id"])
	sim.backpack.add(&"dark_dust", 1)
	sim.apply(Cmd.put(spreader, &"dark_dust", 1))
	await _install(sim)
	var moment: Node = _view.get_node("Clouds")
	var before: float = _g(&"stage_clouds")
	var ticks: int = _step_until(&"stage", 200)
	await _frames(1)
	_check("clouds stage: the Clouds moment starts on its event at noon", before == 0.0 and ticks > 0 and bool(moment.call(&"is_playing")) and _started == [&"clouds"] and _bus_started == [&"clouds"], "before %.1f ticks %d playing %s started %s" % [before, ticks, str(moment.call(&"is_playing")), str(_started)])
	var duration: float = float(moment.get(&"duration"))
	await _seconds(duration * 0.6)
	var mid: float = _g(&"stage_clouds")
	_check("clouds stage: stage_clouds part way at 0.6 of the moment", mid > 0.1 and mid < 0.9, "stage_clouds %.3f" % mid)
	await _seconds(duration * 0.4 + 1.0)
	_check("clouds stage: stage_clouds 1 and finished once", _g(&"stage_clouds") == 1.0 and _finished == [&"clouds"] and _bus_finished == [&"clouds"], "stage_clouds %.3f finished %s" % [_g(&"stage_clouds"), str(_finished)])


func _check_no_node_stage() -> void:
	await _install(_fresh({"pressure_kpa": 6.5, "dry_ice_kpa": 0, "day_seconds": NOON_SECONDS}))
	var ticks: int = _step_until(&"stage", 10)
	_step(2)
	await _seconds(20.0)
	var soft: int = _bus_started.count(&"soft_suit")
	_check("no-node stage: Soft suit is announced once at its event and never finishes", ticks > 0 and soft == 1 and not _bus_finished.has(&"soft_suit") and not _started.has(&"soft_suit"), "bus started %s bus finished %s view started %s" % [str(_bus_started), str(_bus_finished), str(_started)])


func _check_first_rain_night() -> void:
	var all_stages: Dictionary = {"pressure_kpa": 10.0, "forcing_k": 63.0, "humidity": 100.0, "dry_ice_kpa": 0, "day_seconds": MIDNIGHT_SECONDS}
	await _install(_fresh(all_stages))
	var rain: Node = _view.get_node("FirstRain")
	_step(1)
	await _frames(1)
	_check("first rain night: held at midnight with no rain", not bool(rain.call(&"is_playing")) and not _bus_started.has(&"first_rain") and _g(&"stage_rain") == 0.0, "playing %s rain %.2f bus %s" % [str(rain.call(&"is_playing")), _g(&"stage_rain"), str(_bus_started)])
	_step(100)
	var saved: Sim = Sim.from_bytes(Game.sim.to_bytes(), Game.data)
	await _install(_fresh({"day_seconds": NOON_SECONDS}))
	Game.sim = saved
	_view.call(&"resync")
	await _frames(1)
	rain = _view.get_node("FirstRain")
	var thaw: Node = _view.get_node("Thaw")
	_check("first rain night: a game saved before dawn loads with Thaw and First rain held", not bool(rain.call(&"is_done")) and not bool(thaw.call(&"is_done")) and _bus_started.is_empty() and _g(&"stage_thaw") == 0.0, "rain done %s thaw done %s bus %s" % [str(rain.call(&"is_done")), str(thaw.call(&"is_done")), str(_bus_started)])
	var to_dawn: int = _step_until(&"dawn", 3000)
	_step(1)
	await _frames(1)
	_check("first rain night: both play once the sun is up after the load", to_dawn > 0 and bool(rain.call(&"is_playing")) and bool(thaw.call(&"is_playing")) and _bus_started.count(&"first_rain") == 1, "ticks to dawn %d bus %s" % [to_dawn, str(_bus_started)])
	await _seconds(float(rain.get(&"duration")) * 0.6)
	await _shot("first_rain_dawn.png")


func _check_resync() -> void:
	var fired: Sim = _fresh({"pressure_kpa": 2.5, "forcing_k": 30, "dry_ice_kpa": 0, "day_seconds": NOON_SECONDS})
	fired.step()
	fired.drain_events()
	var fired_ids: Array[StringName] = []
	for row: Dictionary in fired.stages():
		if row["fired"]:
			fired_ids.append(row["id"])
	var fresh: Sim = _fresh({"day_seconds": NOON_SECONDS})
	await _install(fresh)
	Game.sim = fired
	_view.call(&"resync")
	await _frames(1)
	var moment: Node = _view.get_node("BlueSky")
	_check("resync: fired stages read 1 with no moment started", fired_ids == [&"blue_sky", &"clouds"] and _g(&"stage_sky") == 1.0 and _g(&"stage_clouds") == 1.0 and not bool(moment.call(&"is_playing")) and _started.is_empty(), "fired %s sky %.1f clouds %.1f started %s" % [str(fired_ids), _g(&"stage_sky"), _g(&"stage_clouds"), str(_started)])
	Game.sim = fresh
	_view.call(&"resync")
	await _frames(1)
	_check("resync: an unfired stage's moment goes back to its start", _g(&"stage_clouds") == 0.0 and not bool(_view.get_node("Clouds").call(&"is_done")), "clouds %.1f" % _g(&"stage_clouds"))


func _check_frost() -> void:
	await _install(_fresh({"day_seconds": NOON_SECONDS}))
	Game.sim = _fresh({"forcing_k": 46.5, "dry_ice_kpa": 0, "day_seconds": NOON_SECONDS})
	await _frames(1)
	var early: float = _g(&"planet_frost")
	await _seconds(SETTLE_SECONDS)
	var late: float = _g(&"planet_frost")
	# Halfway from the Clouds heat (240 K) to the Thaw heat (273 K): halfway from 1 to the 0.45 floor.
	_check("frost: eases from 1 and settles at 0.725 for heat 256.5", early > 0.9 and _near(late, 0.725, 0.01) and _near(_g(&"planet_heat"), 256.5, 0.5), "after 1 frame %.3f after %.0f s %.4f heat %.2f" % [early, SETTLE_SECONDS, late, _g(&"planet_heat")])
	await _shot("frost_half.png")
