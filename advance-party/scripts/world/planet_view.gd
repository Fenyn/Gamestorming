## The one writer of the planet shader globals. Copies Game.sim's readings and clock into them every
## frame and plays the stage moments that are its children.
##
## A child with a play() and a set_reached() is a stage moment. Its stage is the meta `stage_id`, or
## its node name in snake_case (BlueSky is blue_sky). A stage with no moment node gets its
## stage_* global set to 1 when it fires. A moment owns its own stage_* global; the First rain
## moment also owns pond_level, and stage_rain after it as the weather.
## A moment whose stage and node both ask for daylight starts on its start tick: the first tick at
## or after the fire tick with the sun factor above 0 (ruling 37). A stage with no moment node uses
## its daylight_moment flag alone; any other stage starts on its fire tick. start_tick() works it
## out from the clock data, so a loaded game agrees with the game that was saved. Every frame, a
## moment with set_clock() gets its stage's start tick and the clock, and one with dry_ice_left
## gets the share of dry ice left.
##
## The only sender of EventBus.stage_moment_started, once per stage that fires, when its moment
## begins; of EventBus.stage_moment_finished, when a moment node finishes; and of
## EventBus.stage_sting, when a moment node sends sting_cue. A stage with no node gets no finished
## and no sting. resync() sends nothing for a stage whose start tick has passed; one that fired
## but has not started yet is held and starts at daylight like a live one.
## Needs Game.sim, and scenes/world/atmosphere.tscn in the same scene to show anything.
extends Node

signal stage_moment_started(stage_id: StringName)
signal stage_moment_finished(stage_id: StringName)

const AtmoGlobals = preload("res://scripts/world/atmo_globals.gd")

const STAGE_GLOBALS: Dictionary = {
	&"blue_sky": &"stage_sky",
	&"clouds": &"stage_clouds",
	&"thaw": &"stage_thaw",
	&"first_rain": &"stage_rain",
}
const FROST_FULL_STAGE: StringName = &"clouds"
const FROST_FLOOR_STAGE: StringName = &"thaw"
const WETNESS_STARTS_STAGE: StringName = &"thaw"
const POND_FILLS_STAGE: StringName = &"first_rain"

## Seconds for a planet value to cover about two thirds of a jump in its target.
@export_range(0.05, 10.0, 0.05, "suffix:s") var smoothing_time: float = 1.0
## Frost left at the Thaw heat. It stays until the melt line clears it.
@export_range(0.0, 1.0) var frost_at_thaw: float = 0.45
## The frost left eases to 0 as stage_thaw goes from frost_clear_from to 1.
@export_range(0.0, 1.0) var frost_clear_from: float = 0.85

var _moments: Dictionary = {}
var _waiting_for_sun: Array[StringName] = []
## Stage ids whose start has been sent, or that had fired at the last resync.
var _sent: Dictionary = {}
var _smooth: Dictionary = {}
var _snap: bool = true


func _ready() -> void:
	process_priority = -100
	for child: Node in get_children():
		if child.has_method(&"play") and child.has_method(&"set_reached"):
			var id: StringName = StringName(child.get_meta(&"stage_id", String(child.name).to_snake_case()))
			_moments[id] = child
			child.connect(&"finished", _on_moment_finished.bind(id))
			child.connect(&"sting_cue", _on_moment_sting.bind(id))
	EventBus.sim_event.connect(_on_sim_event)
	Game.sim_replaced.connect(resync)
	resync()


## Re-reads every stage from Game.sim. A stage past its start tick jumps to its end state; one that
## fired but has not started is held for daylight; an unfired one goes back to its start. Call it
## when Game.sim is replaced.
func resync() -> void:
	_waiting_for_sun.clear()
	_sent.clear()
	_snap = true
	if Game.sim == null:
		return
	var rows: Array[Dictionary] = Game.sim.stages()
	_feed_moments(rows)
	for row: Dictionary in rows:
		var id: StringName = row["id"]
		var fired: bool = row["fired"]
		var started: bool = fired and Game.sim.tick >= start_tick(id, int(row["tick"]))
		if started:
			_sent[id] = true
		elif fired:
			_waiting_for_sun.append(id)
		if _moments.has(id):
			var moment: Node = _moments[id]
			if started:
				moment.call(&"set_reached")
			elif moment.has_method(&"reset"):
				moment.call(&"reset")
		elif STAGE_GLOBALS.has(id):
			AtmoGlobals.set_value(STAGE_GLOBALS[id], 1.0 if fired else 0.0)


## The tick the moment of `stage_id` begins, for a stage that fired on `fire_tick`: the fire tick,
## or for a stage that waits for daylight the first tick at or after it with the sun factor above
## 0. -1 for a stage that has not fired.
func start_tick(stage_id: StringName, fire_tick: int) -> int:
	if fire_tick < 0 or Game.sim == null or not _waits_for_sun(stage_id):
		return fire_tick
	var clock: Dictionary = Game.sim.time_of_day()
	var day_tick: int = clock["day_tick"]
	return daylight_start(fire_tick, Game.sim.tick, day_tick, Game.sim.data.planet)


## The first tick at or after `from_tick` with the sun factor above 0, for a clock that reads
## `day_tick` at `tick`. Follows Planet.sun_factor: the sun is up from day tick 1 (day tick 0 when
## there is no dawn ramp) until light_ticks.
static func daylight_start(from_tick: int, tick: int, day_tick: int, planet: GameData.PlanetDef) -> int:
	var first_lit: int = 0 if planet.ramp_ticks <= 0 else 1
	if planet.day_ticks <= 0 or planet.light_ticks <= first_lit:
		return from_tick
	var at: int = posmod(day_tick + from_tick - tick, planet.day_ticks)
	if at >= first_lit and at < planet.light_ticks:
		return from_tick
	if at < first_lit:
		return from_tick + first_lit - at
	return from_tick + planet.day_ticks - at + first_lit


func _waits_for_sun(stage_id: StringName) -> bool:
	var flagged: bool = false
	for s: GameData.StageDef in Game.sim.data.planet.stages:
		if s.id == stage_id:
			flagged = s.daylight_moment
	if not flagged:
		return false
	if _moments.has(stage_id):
		var moment: Node = _moments[stage_id]
		return moment.get(&"needs_daylight") == true
	return true


func _process(delta: float) -> void:
	if Game.sim == null:
		return
	var clock: Dictionary = Game.sim.time_of_day()
	var day_ticks: int = clock["day_ticks"]
	var day_tick: int = clock["day_tick"]
	var sun: float = clock["sun"]
	AtmoGlobals.set_value(&"day_time", float(day_tick) / float(day_ticks))
	AtmoGlobals.set_value(&"sun_factor", sun)
	if sun > 0.0 and not _waiting_for_sun.is_empty():
		var due: Array[StringName] = _waiting_for_sun.duplicate()
		_waiting_for_sun.clear()
		for id: StringName in due:
			_play(id)

	var heat: float = 0.0
	var pressure: float = 0.0
	var humidity: float = 0.0
	for row: Dictionary in Game.sim.readings():
		match row["id"]:
			&"heat":
				heat = row["value"]
			&"pressure":
				pressure = row["value"]
			&"humidity":
				humidity = row["value"]
	var rows: Array[Dictionary] = Game.sim.stages()
	var fired: Dictionary = {}
	for s: Dictionary in rows:
		fired[s["id"]] = s["fired"]
	_feed_moments(rows)

	var wet: float = 0.0
	if fired.get(WETNESS_STARTS_STAGE, false):
		wet = clampf(humidity / Game.data.planet.humidity_max, 0.0, 1.0)

	var k: float = 1.0 if _snap else 1.0 - exp(-delta / smoothing_time)
	_ease(&"planet_pressure", pressure, k)
	_ease(&"planet_heat", heat, k)
	_ease(&"planet_humidity", humidity, k)
	_ease(&"planet_frost", _frost_target(heat), k)
	_ease(&"planet_wetness", wet, k)
	_ease(&"planet_growth", 0.0, k)
	_update_pond_level(fired.get(POND_FILLS_STAGE, false))
	_snap = false


## A First rain moment owns pond_level. Without one the pond is full once the stage fires.
func _update_pond_level(first_rain_fired: bool) -> void:
	if _moments.has(POND_FILLS_STAGE):
		return
	AtmoGlobals.set_value(&"pond_level", 1.0 if first_rain_fired else 0.0)


## 1 at the Clouds heat, frost_at_thaw at the Thaw heat, then 0 as the melt line finishes
## (stage_thaw from frost_clear_from to 1). A Thaw reached in a loaded game has stage_thaw 1.
func _frost_target(heat: float) -> float:
	var full_below: float = _stage_heat_threshold(FROST_FULL_STAGE)
	var floor_at: float = _stage_heat_threshold(FROST_FLOOR_STAGE)
	var frost: float = frost_at_thaw
	if floor_at > full_below:
		frost = lerpf(1.0, frost_at_thaw, clampf((heat - full_below) / (floor_at - full_below), 0.0, 1.0))
	return frost * (1.0 - smoothstep(frost_clear_from, 1.0, AtmoGlobals.get_value(&"stage_thaw")))


func _stage_heat_threshold(stage_id: StringName) -> float:
	for s: GameData.StageDef in Game.data.planet.stages:
		if s.id != stage_id:
			continue
		for c: Dictionary in s.when:
			if c["reading"] == &"heat":
				return c["value"]
	return 0.0


func _feed_moments(rows: Array[Dictionary]) -> void:
	var clock: Dictionary = Game.sim.time_of_day()
	var day_tick: int = clock["day_tick"]
	for row: Dictionary in rows:
		var id: StringName = row["id"]
		if not _moments.has(id):
			continue
		var moment: Node = _moments[id]
		var fire_tick: int = row["tick"]
		if moment.has_method(&"set_clock"):
			moment.call(&"set_clock", start_tick(id, fire_tick), Game.sim.tick, day_tick)
		if &"dry_ice_left" in moment:
			moment.set(&"dry_ice_left", _dry_ice_left(fire_tick))


## The share of the basin's dry ice still frozen, from Sim.dry_ice_left() when the sim has it.
func _dry_ice_left(clouds_tick: int) -> float:
	if Game.sim.has_method(&"dry_ice_left"):
		var ice: Dictionary = Game.sim.call(&"dry_ice_left")
		var start: float = ice["start"]
		var left: float = ice["left"]
		return clampf(left / start, 0.0, 1.0) if start > 0.0 else 0.0
	return _estimate_dry_ice_left(clouds_tick)


## Fallback for a sim with no dry ice query: counts a thaw on every tick from the tick Clouds
## fired. Exact while Heat stays at or above the dry ice heat.
func _estimate_dry_ice_left(clouds_tick: int) -> float:
	var planet: GameData.PlanetDef = Game.sim.data.planet
	if planet.start_dry_ice <= 0.0:
		return 0.0
	if clouds_tick < 0:
		return 1.0
	var thawed: float = float(Game.sim.tick - clouds_tick + 1) * planet.dry_ice_per_tick
	return clampf(1.0 - thawed / planet.start_dry_ice, 0.0, 1.0)


func _ease(global_name: StringName, target: float, k: float) -> void:
	var now: float = target
	if _smooth.has(global_name) and k < 1.0:
		var before: float = _smooth[global_name]
		now = before + (target - before) * k
	_smooth[global_name] = now
	AtmoGlobals.set_value(global_name, now)


func _on_sim_event(e: Dictionary) -> void:
	if e["type"] == &"stage":
		_on_stage(e)


func _on_stage(e: Dictionary) -> void:
	var id: StringName = e["id"]
	if not _moments.has(id) and STAGE_GLOBALS.has(id):
		AtmoGlobals.set_value(STAGE_GLOBALS[id], 1.0)
	if _waits_for_sun(id) and not bool(e["is_day"]):
		if not _waiting_for_sun.has(id):
			_waiting_for_sun.append(id)
		return
	_play(id)


func _play(id: StringName) -> void:
	if _sent.has(id):
		return
	if _moments.has(id):
		var moment: Node = _moments[id]
		moment.call(&"play")
		if not bool(moment.call(&"is_playing")):
			return
		_sent[id] = true
		stage_moment_started.emit(id)
	else:
		_sent[id] = true
	EventBus.stage_moment_started.emit(id)


func _on_moment_finished(id: StringName) -> void:
	stage_moment_finished.emit(id)
	EventBus.stage_moment_finished.emit(id)


func _on_moment_sting(id: StringName) -> void:
	EventBus.stage_sting.emit(id)
