class_name Planet
extends RefCounted
## Planet readings, the stage triggers and their effects, and the day clock. Rules: design 4.2,
## 4.3, 7 (solar ramp), 11 (day length) and 13 (moments wait for dawn). Contract and per-tick order:
## docs/contracts.md 5.5. Owner: wave 1, engineer B (planet).
##
## Per tick, in Planet.tick: (1) apply the terraform amounts added since the last tick, each
## multiplied by modifier("<effect>_factor", 1.0) at the time it was added; (2) if heat() is at or
## above dry_ice_min_heat_k and dry ice is left, release min(dry_ice_per_tick, left) into Pressure;
## (3) the leak: Pressure -= (Pressure - leak_floor_kpa) * leak_per_tick * modifier("leak_factor",
## 1.0), never below the floor; (4) humidity += modifier("ground_melt_per_minute", 0) / 1200;
## (5) clamp humidity to 0..humidity_max; (6) fire, in file order, every stage not yet fired whose
## conditions all hold, each with a stage event {id, name, index, daylight_moment, day_tick, is_day}.
## Heat = heat_base_k + forcing + heat_k_per_doubling * log2(Pressure / heat_reference_kpa).
##
## Invariants: a stage fires at most once and never un-fires; Pressure never drops below
## leak_floor_kpa through the leak; dry ice left never goes below 0.

## Set true when this file meets its contract. tests/integration/test_planet.gd then runs.
const READY: bool = true

# Kept from setup because add_terraform, modifier and the reading queries take no sim. It is data,
# not the Sim, so no reference cycle forms.
var _def: GameData.PlanetDef = GameData.PlanetDef.new()
var _pressure: float = 0.0
var _forcing: float = 0.0
var _humidity: float = 0.0
var _dry_ice: float = 0.0
var _day_tick: int = 0
var _day: int = 1
## Effect id (GameData.EFFECTS) to the amount waiting for the next tick, factor already applied.
var _queued: Dictionary = {}
var _fired: Array[StringName] = []
## Stage id to the tick it fired.
var _fire_tick: Dictionary = {}


## Sets every reading, the dry ice and the clock to data.planet's start values. No stage has fired.
func setup(sim: Sim) -> void:
	_def = sim.data.planet
	_pressure = _def.start_pressure
	_forcing = _def.start_forcing
	_humidity = _def.start_humidity
	_dry_ice = _def.start_dry_ice
	_day_tick = _def.start_day_tick
	_day = 1
	_queued = {}
	for e: StringName in GameData.EFFECTS:
		_queued[e] = 0.0
	_fired = []
	_fire_tick = {}


## Advances the clock one tick: day_tick = (day_tick + 1) mod day_ticks. Adds a dawn event
## {day} when day_tick becomes 0 and a dusk event {day} when it becomes light_ticks.
func advance_clock(sim: Sim) -> void:
	_day_tick = (_day_tick + 1) % _def.day_ticks
	if _day_tick == 0:
		_day += 1
		sim.events.add(Events.DAWN, {"day": _day})
	if _day_tick == _def.light_ticks:
		sim.events.add(Events.DUSK, {"day": _day})


## The per-tick planet rules, in the order in the header.
func tick(sim: Sim) -> void:
	_pressure += float(_queued[&"pressure"])
	_forcing += float(_queued[&"forcing"])
	_humidity += float(_queued[&"humidity"])
	for e: StringName in GameData.EFFECTS:
		_queued[e] = 0.0

	if _dry_ice > 0.0 and heat() >= _def.dry_ice_min_heat_k:
		var thawed: float = minf(_def.dry_ice_per_tick, _dry_ice)
		_pressure += thawed
		_dry_ice -= thawed

	if _pressure > _def.leak_floor_kpa:
		var leaked: float = (_pressure - _def.leak_floor_kpa) * _def.leak_per_tick * modifier(&"leak_factor", 1.0)
		_pressure = maxf(_pressure - leaked, _def.leak_floor_kpa)

	_humidity += modifier(&"ground_melt_per_minute", 0.0) / float(GameData.TICKS_PER_MINUTE)
	_humidity = clampf(_humidity, 0.0, _def.humidity_max)

	if _fired.size() == _def.stages.size():
		return
	for s: GameData.StageDef in _def.stages:
		if _fire_tick.has(s.id) or not _conditions_hold(s):
			continue
		_fired.append(s.id)
		_fire_tick[s.id] = sim.tick
		sim.events.add(Events.STAGE, {"id": s.id, "name": s.name, "index": s.index,
			"daylight_moment": s.daylight_moment, "day_tick": _day_tick, "is_day": is_day()})


## Queues `amount` of `effect` (&"pressure" kPa, &"forcing" K, &"humidity" points) for the next
## Planet.tick. Terraformers call it; the factor modifier is read now.
func add_terraform(effect: StringName, amount: float) -> void:
	if not _queued.has(effect):
		push_error("Planet.add_terraform: unknown effect '%s'" % effect)
		return
	var factor: float = modifier(StringName(String(effect) + "_factor"), 1.0)
	_queued[effect] = float(_queued[effect]) + amount * factor


## Pressure in kPa.
func pressure() -> float:
	return _pressure


## Heat in K, from the formula in the header.
func heat() -> float:
	return _heat_of(_pressure, _forcing)


## Humidity, 0..humidity_max.
func humidity() -> float:
	return _humidity


## Forcing in K added by dark dust and PFC gas.
func forcing() -> float:
	return _forcing


## kPa of dry ice still frozen.
func dry_ice_left() -> float:
	return _dry_ice


## The value of a live reading: &"pressure", &"heat", &"humidity" or &"forcing"; 0 for others.
func reading(id: StringName) -> float:
	match id:
		&"pressure":
			return _pressure
		&"heat":
			return heat()
		&"humidity":
			return _humidity
		&"forcing":
			return _forcing
	return 0.0


## True when heat() >= liquid_min_heat_k and pressure() > liquid_above_kpa.
func liquid_water() -> bool:
	return heat() >= _def.liquid_min_heat_k and _pressure > _def.liquid_above_kpa


func has_stage(id: StringName) -> bool:
	return _fire_tick.has(id)


## Fired stage ids in the order they fired.
func fired_stages() -> Array[StringName]:
	return _fired.duplicate()


## `base` with the effects for `key` of every fired stage applied in stage order (set replaces,
## add adds, mul multiplies).
func modifier(key: StringName, base: float) -> float:
	var v: float = base
	if _fired.is_empty():
		return v
	for s: GameData.StageDef in _def.stages:
		if not _fire_tick.has(s.id):
			continue
		for e: Dictionary in s.effects:
			if e["key"] != key:
				continue
			var x: float = e["value"]
			match e["op"]:
				&"set":
					v = x
				&"add":
					v += x
				&"mul":
					v *= x
	return v


## 0..day_ticks-1; 0 is the start of the dawn ramp.
func day_tick() -> int:
	return _day_tick


## 1 on the first day; +1 at each dawn.
func day_number() -> int:
	return _day


## 0..1: t / ramp_ticks on the dawn ramp, 1 in full light, (light_ticks - t) / ramp_ticks on the
## dusk ramp, 0 from light_ticks to the end of the day. Power multiplies solar output by it.
func sun_factor() -> float:
	var ramp: int = _def.ramp_ticks
	var light: int = _def.light_ticks
	if _day_tick >= light:
		return 0.0
	if _day_tick < ramp:
		return float(_day_tick) / float(ramp)
	if _day_tick > light - ramp:
		return float(light - _day_tick) / float(ramp)
	return 1.0


## True while sun_factor() > 0.
func is_day() -> bool:
	return sun_factor() > 0.0


## `{day_tick, day_ticks, day, sun, is_day}` for the sun and moon dial.
func clock_view(sim: Sim) -> Dictionary:
	return {"day_tick": _day_tick, "day_ticks": _def.day_ticks, "day": _day, "sun": sun_factor(), "is_day": is_day()}


## One row per data.planet reading row: `{id, name, unit, value, target, locked}`; value is 0 for
## a locked row.
func readings_view(sim: Sim) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Dictionary in _def.readings:
		var id: StringName = r["id"]
		var locked: bool = r["locked"]
		out.append({"id": id, "name": r["name"], "unit": r["unit"], "value": 0.0 if locked else reading(id),
			"target": r["target"], "locked": locked})
	return out


## One row per stage: `{id, name, index, fired (bool), tick (when fired, else -1)}`.
func stages_view(sim: Sim) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s: GameData.StageDef in _def.stages:
		var at: int = int(_fire_tick.get(s.id, -1))
		out.append({"id": s.id, "name": s.name, "index": s.index, "fired": at >= 0, "tick": at})
	return out


## The first stage not yet fired: `{id, name, progress}`, progress 0..1 as the least-met condition
## goes from its start value to its threshold. Empty when every stage has fired.
func next_stage(sim: Sim) -> Dictionary:
	for s: GameData.StageDef in _def.stages:
		if _fire_tick.has(s.id):
			continue
		var least: float = 1.0
		for c: Dictionary in s.when:
			least = minf(least, _condition_progress(c))
		return {"id": s.id, "name": s.name, "progress": least}
	return {}


## JSON-safe state. load_state(sim, save_state()) after setup restores it exactly.
func save_state() -> Dictionary:
	var queued: Dictionary = {}
	for e: StringName in GameData.EFFECTS:
		queued[String(e)] = _exact(float(_queued[e]))
	var fired: Array = []
	for id: StringName in _fired:
		fired.append({"id": String(id), "tick": int(_fire_tick[id])})
	return {"pressure": _exact(_pressure), "forcing": _exact(_forcing), "humidity": _exact(_humidity),
		"dry_ice": _exact(_dry_ice), "day_tick": _day_tick, "day": _day, "queued": queued, "fired": fired}


func load_state(sim: Sim, d: Dictionary) -> void:
	_pressure = _from_exact(d.get("pressure"), _pressure)
	_forcing = _from_exact(d.get("forcing"), _forcing)
	_humidity = _from_exact(d.get("humidity"), _humidity)
	_dry_ice = _from_exact(d.get("dry_ice"), _dry_ice)
	_day_tick = int(d.get("day_tick", _day_tick))
	_day = int(d.get("day", _day))
	var queued: Dictionary = d.get("queued", {})
	for e: StringName in GameData.EFFECTS:
		_queued[e] = _from_exact(queued.get(String(e)), 0.0)
	_fired = []
	_fire_tick = {}
	var fired: Array = d.get("fired", [])
	for v: Variant in fired:
		var fd: Dictionary = v
		var id: StringName = StringName(str(fd["id"]))
		if sim.data.stage(id) == null or _fire_tick.has(id):
			continue
		_fired.append(id)
		_fire_tick[id] = int(fd["tick"])


## `x` as the low and high 32-bit halves of its bits. Godot 4.6's JSON parser reads about one
## 17-digit float in seven back one unit in the last place off; whole numbers below 2^32 survive.
static func _exact(x: float) -> Array:
	var b: PackedByteArray = PackedByteArray()
	b.resize(8)
	b.encode_double(0, x)
	return [b.decode_u32(0), b.decode_u32(4)]


## The float _exact wrote, or a plain number as it is, or `fallback` when `v` is neither.
static func _from_exact(v: Variant, fallback: float) -> float:
	if v is Array and (v as Array).size() == 2:
		var halves: Array = v
		var b: PackedByteArray = PackedByteArray()
		b.resize(8)
		b.encode_u32(0, int(halves[0]))
		b.encode_u32(4, int(halves[1]))
		return b.decode_double(0)
	if v is float or v is int:
		return float(v)
	return fallback


func _heat_of(p: float, f: float) -> float:
	return _def.heat_base_k + f + _def.heat_k_per_doubling * (log(p / _def.heat_reference_kpa) / log(2.0))


func _conditions_hold(s: GameData.StageDef) -> bool:
	for c: Dictionary in s.when:
		if not _holds(c, reading(c["reading"])):
			return false
	return true


static func _holds(c: Dictionary, v: float) -> bool:
	var t: float = c["value"]
	if c["op"] == &"above":
		return v > t
	return v >= t


## 1 when `c` holds; otherwise how far its reading has come from the game-start value toward the
## threshold, 0..1. A reading that started at or past the threshold and has since fallen gives 0.
func _condition_progress(c: Dictionary) -> float:
	var id: StringName = c["reading"]
	var v: float = reading(id)
	if _holds(c, v):
		return 1.0
	var start: float = _start_reading(id)
	var t: float = c["value"]
	if t <= start:
		return 0.0
	return clampf((v - start) / (t - start), 0.0, 1.0)


func _start_reading(id: StringName) -> float:
	match id:
		&"pressure":
			return _def.start_pressure
		&"heat":
			return _heat_of(_def.start_pressure, _def.start_forcing)
		&"humidity":
			return _def.start_humidity
		&"forcing":
			return _def.start_forcing
	return 0.0
