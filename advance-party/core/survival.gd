class_name Survival
extends RefCounted
## The air, water and food meters, their toggles, the blackout, dropped packs, and refills from
## the lander. Rules: design section 10 and 4.3 (Soft suit). Contract: docs/contracts.md 5.9.
## Owner: wave 2, builder D.
##
## Meters hold ticks left. Each tick every meter that is on drops by 1 to a floor of 0; a meter
## reaching 0 adds a meter_empty event {meter}. Air's full size is
## sim.planet.modifier(&"air_seconds", rules air seconds) in ticks; when it grows the meter's value
## stays. Each tick that starts with air on and at 0 adds 1 to a blackout count (reset to 0 whenever
## air is above 0); at blackout_ticks the pioneer blacks out: the backpack and
## sim.hands.drop_all() go into a new dropped pack (none is made when both are empty), air and water
## are filled in full (a meter that is off is not) without taking anything from the lander's stock,
## and a blackout event {pack, items} fires (pack 0 when no pack was made). Water or food at 0 sets
## move_factor to slow_factor and stops sprinting.
##
## Invariants: 0 <= meter <= its full size; a meter that is off never changes by itself; items
## leave a pack only into the backpack.

## Set true when this file meets its contract. tests/integration/test_survival.gd then runs.
const READY: bool = true

const METERS: Array[StringName] = [&"air", &"water", &"food"]
const OXYGEN: StringName = &"oxygen"
const WATER: StringName = &"water"
## Added before rounding down so a stock that exactly covers whole ticks is not short by one.
const EDGE: float = 1e-6

## Meter id to ticks left.
var _left: Dictionary = {}
var _on: Dictionary = {}
var _blackout_count: int = 0
var _next_pack: int = 1
## Rows `{id: int, position: Array, items: Inventory}`, ascending id.
var _packs: Array[Dictionary] = []
var _slow: float = 1.0


## Fills every meter and turns every toggle on. No packs.
func setup(sim: Sim) -> void:
	for m: StringName in METERS:
		_on[m] = true
		_left[m] = _full(sim, m)
	_blackout_count = 0
	_next_pack = 1
	_packs = []
	_slow = sim.data.rules.slow_factor


## Drains meters, counts the blackout, as in the header.
func tick(sim: Sim) -> void:
	var air_starts_empty: bool = _on[&"air"] and int(_left[&"air"]) == 0
	var air_starts_full: bool = int(_left[&"air"]) > 0
	for m: StringName in METERS:
		if _on[m] and int(_left[m]) > 0:
			_left[m] = int(_left[m]) - 1
			if int(_left[m]) == 0:
				sim.events.add(Events.METER_EMPTY, {"meter": m})
	if air_starts_empty:
		_blackout_count += 1
		if _blackout_count >= sim.data.rules.blackout_ticks:
			_black_out(sim)
	elif air_starts_full:
		_blackout_count = 0


## Turns meter `meter` (&"air", &"water", &"food") on or off. A meter keeps its value while off.
func set_enabled(sim: Sim, meter: StringName, on: bool) -> void:
	if METERS.has(meter):
		_on[meter] = on


func is_enabled(meter: StringName) -> bool:
	return bool(_on.get(meter, true))


## Tops up air and water from the lander's fluids (sim.lander_id(), Machine.fluid_take): air costs
## oxygen_per_air_second oxygen per second added, a full water meter costs water_per_full_meter
## water; each meter gets what the stock allows. Meters that are off are not filled. Returns
## `{error, air_s, water_s}` (seconds added) and on success adds a refilled event {air_s, water_s}.
## Errors: &"nothing_to_refill" when every meter that is on is full, &"lander_empty" when a meter
## needs filling but neither got any fluid.
func refill(sim: Sim) -> Dictionary:
	var out: Dictionary = {"error": &"", "air_s": 0.0, "water_s": 0.0}
	var rules: GameData.RulesDef = sim.data.rules
	var lander: int = sim.lander_id()
	var air_need: int = _need(sim, &"air")
	var water_need: int = _need(sim, &"water")
	if air_need == 0 and water_need == 0:
		out["error"] = Cmd.NOTHING_TO_REFILL
		return out
	var air_ticks: int = 0
	var water_ticks: int = 0
	if air_need > 0:
		var per_s: float = rules.oxygen_per_air_second
		var stock: float = sim.machines.fluid_amount(lander, OXYGEN)
		air_ticks = air_need
		if per_s > 0.0:
			air_ticks = mini(air_need, floori(stock * GameData.TICKS_PER_SECOND / per_s + EDGE))
		if air_ticks > 0:
			sim.machines.fluid_take(lander, OXYGEN, per_s * float(air_ticks) / GameData.TICKS_PER_SECOND)
	if water_need > 0:
		var per_full: float = rules.water_per_full_meter
		var stock_w: float = sim.machines.fluid_amount(lander, WATER)
		var full_w: int = _full(sim, &"water")
		water_ticks = water_need
		if per_full > 0.0:
			water_ticks = mini(water_need, floori(stock_w * float(full_w) / per_full + EDGE))
		if water_ticks > 0:
			sim.machines.fluid_take(lander, WATER, per_full * float(water_ticks) / float(full_w))
	if air_ticks == 0 and water_ticks == 0:
		out["error"] = Cmd.LANDER_EMPTY
		return out
	_left[&"air"] = int(_left[&"air"]) + air_ticks
	_left[&"water"] = int(_left[&"water"]) + water_ticks
	out["air_s"] = float(air_ticks) / GameData.TICKS_PER_SECOND
	out["water_s"] = float(water_ticks) / GameData.TICKS_PER_SECOND
	sim.events.add(Events.REFILLED, {"air_s": out["air_s"], "water_s": out["water_s"]})
	return out


## Eats one ration from the backpack: food += food_per_ration_ticks, capped at full, and adds an ate
## event {food_s} (seconds added). Errors: &"meter_off", &"food_full", &"no_ration".
func eat(sim: Sim) -> StringName:
	if not _on[&"food"]:
		return Cmd.METER_OFF
	var full: int = _full(sim, &"food")
	var before: int = int(_left[&"food"])
	if before >= full:
		return Cmd.FOOD_FULL
	if sim.backpack.count(sim.data.rules.ration) < 1:
		return Cmd.NO_RATION
	sim.backpack.remove(sim.data.rules.ration, 1)
	_left[&"food"] = mini(before + sim.data.rules.food_per_ration_ticks, full)
	sim.events.add(Events.ATE, {"food_s": float(int(_left[&"food"]) - before) / GameData.TICKS_PER_SECOND})
	return &""


## Stores `position` for pack `pack`, as given. Error &"unknown_pack".
func set_pack_position(pack: int, position: Array) -> StringName:
	var row: Dictionary = _pack(pack)
	if row.is_empty():
		return Cmd.UNKNOWN_PACK
	row["position"] = position.duplicate()
	return &""


## Moves as much of pack `pack` into the backpack as fits, in the pack's slot order. A pack left
## empty is deleted. Returns `{error, moved (item id to count), emptied (bool)}`. Errors:
## &"unknown_pack", &"backpack_full" when nothing fits. Adds a pack_recovered event.
func recover(sim: Sim, pack: int) -> Dictionary:
	var row: Dictionary = _pack(pack)
	if row.is_empty():
		return {"error": Cmd.UNKNOWN_PACK, "moved": {}, "emptied": false}
	var inv: Inventory = row["items"]
	var moved: Dictionary = {}
	for item: StringName in inv.items():
		var k: int = inv.move_to(sim.backpack, item, inv.count(item))
		if k > 0:
			moved[item] = k
	if moved.is_empty():
		return {"error": Cmd.BACKPACK_FULL, "moved": {}, "emptied": false}
	var emptied: bool = inv.is_empty()
	if emptied:
		_packs.erase(row)
	sim.events.add(Events.PACK_RECOVERED, {"pack": pack, "moved": moved.duplicate(), "emptied": emptied})
	return {"error": &"", "moved": moved, "emptied": emptied}


## `{air, water, food}`, each `{on, seconds, full_seconds, empty}`.
func meters(sim: Sim) -> Dictionary:
	var out: Dictionary = {}
	for m: StringName in METERS:
		out[String(m)] = {"on": bool(_on[m]), "seconds": float(int(_left[m])) / GameData.TICKS_PER_SECOND,
			"full_seconds": float(_full(sim, m)) / GameData.TICKS_PER_SECOND, "empty": int(_left[m]) == 0}
	return out


## 1.0, or slow_factor while water or food (whichever is on) is at 0.
func move_factor() -> float:
	return _slow if _slowed() else 1.0


func can_sprint() -> bool:
	return not _slowed()


## One row per pack, ascending id: `{id, position (Array, empty until set), items (item id to
## count)}`.
func packs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row: Dictionary in _packs:
		var pos: Array = row["position"]
		var inv: Inventory = row["items"]
		out.append({"id": row["id"], "position": pos.duplicate(), "items": inv.counts()})
	return out


## JSON-safe state. load_state(sim, save_state()) after setup restores it exactly.
func save_state() -> Dictionary:
	var packs_out: Array = []
	for row: Dictionary in _packs:
		var inv: Inventory = row["items"]
		packs_out.append({"id": row["id"], "position": (row["position"] as Array).duplicate(), "items": inv.to_dict()})
	var on_out: Dictionary = {}
	var left_out: Dictionary = {}
	for m: StringName in METERS:
		on_out[String(m)] = bool(_on[m])
		left_out[String(m)] = int(_left[m])
	return {"left": left_out, "on": on_out, "blackout": _blackout_count, "next_pack": _next_pack, "packs": packs_out}


func load_state(sim: Sim, d: Dictionary) -> void:
	setup(sim)
	var left_in: Dictionary = d.get("left", {})
	var on_in: Dictionary = d.get("on", {})
	for m: StringName in METERS:
		var key: String = String(m)
		_left[m] = int(left_in.get(key, _left[m]))
		_on[m] = bool(on_in.get(key, true))
	_blackout_count = int(d.get("blackout", 0))
	_next_pack = int(d.get("next_pack", 1))
	_packs = []
	var packs_in: Array = d.get("packs", [])
	for p: Variant in packs_in:
		var pd: Dictionary = p
		var pos_in: Array = pd.get("position", [])
		_packs.append({"id": int(pd["id"]), "position": pos_in.duplicate(),
			"items": Inventory.from_dict(pd["items"], sim.data.stacks)})


func _slowed() -> bool:
	for m: StringName in [&"water", &"food"]:
		if _on[m] and int(_left[m]) == 0:
			return true
	return false


## Full size of `meter` in ticks; air follows the planet's modifier.
func _full(sim: Sim, meter: StringName) -> int:
	var rules: GameData.RulesDef = sim.data.rules
	match meter:
		&"air":
			var secs: float = sim.planet.modifier(&"air_seconds", float(rules.air_ticks) / GameData.TICKS_PER_SECOND)
			return roundi(secs * GameData.TICKS_PER_SECOND)
		&"water":
			return rules.water_ticks
	return rules.food_ticks


## Ticks missing from `meter`; 0 when it is off.
func _need(sim: Sim, meter: StringName) -> int:
	if not _on[meter]:
		return 0
	return maxi(_full(sim, meter) - int(_left[meter]), 0)


func _pack(id: int) -> Dictionary:
	for row: Dictionary in _packs:
		if int(row["id"]) == id:
			return row
	return {}


func _black_out(sim: Sim) -> void:
	var carried: Dictionary = sim.backpack.clear()
	var held: Dictionary = sim.hands.drop_all(sim)
	var inv: Inventory = Inventory.make(0, sim.data.stacks)
	for key: Variant in carried:
		inv.add(StringName(key), int(carried[key]))
	for key: Variant in held:
		inv.add(StringName(key), int(held[key]))
	var pack_id: int = 0
	if not inv.is_empty():
		pack_id = _next_pack
		_next_pack += 1
		_packs.append({"id": pack_id, "position": [], "items": inv})
	_left[&"air"] = _full(sim, &"air")
	if _on[&"water"]:
		_left[&"water"] = _full(sim, &"water")
	_blackout_count = 0
	sim.events.add(Events.BLACKOUT, {"pack": pack_id, "items": inv.counts()})
