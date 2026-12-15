extends RefCounted
## Test sims on the fixture data in tests/fixtures/data/: the design doc's numbers, its section 20
## ids, and a small test map (iron at x 10..13 z 0..3, copper at z 10..13, carbonate at z 20..23,
## basalt at z 30..33, fluorite and ice at x -20..-17, the pond round (-5, 62), the lander on cells
## -2..2). Tests get exact numbers from here, so tuning data/ never breaks them.

const DIR: String = "res://tests/fixtures/data/"
## Every option on: parts free, power free, everything researched. For factory layouts.
const FREE: Dictionary = {"free_build": true, "free_power": true, "all_unlocked": true}

static var _raw: Dictionary = {}


## A deep copy of the parsed fixture files, keyed by file name.
static func raw() -> Dictionary:
	if _raw.is_empty():
		_raw = GameData.read_dir(DIR)
	return _raw.duplicate(true)


## Fixture data with `overrides` deep-merged in, for example
## {"planet": {"start": {"pressure_kpa": 2.0}}}. A null value removes a key.
static func data(overrides: Dictionary = {}) -> GameData:
	return GameData.from_dicts(merge(raw(), overrides))


## A new game on fixture data with `options` (Sim.OPTION_KEYS) and data `overrides`.
static func sim(options: Dictionary = {}, overrides: Dictionary = {}) -> Sim:
	return Sim.new_game(data(overrides), options)


static func merge(base: Dictionary, over: Dictionary) -> Dictionary:
	var out: Dictionary = base.duplicate(true)
	for key: Variant in over:
		var v: Variant = over[key]
		if v == null:
			out.erase(key)
		elif v is Dictionary and out.get(key) is Dictionary:
			out[key] = merge(out[key], v)
		else:
			out[key] = v
	return out


## Places `def` and returns its id, or 0 when refused. With free_build on it is built at once.
static func place(sim: Sim, def: StringName, origin: Vector2i, rotation: int = 0) -> int:
	var r: Dictionary = sim.apply(Cmd.place(def, origin, rotation))
	if not r["ok"]:
		return 0
	return r["id"]


static func steps(sim: Sim, n: int) -> void:
	for _i: int in range(n):
		sim.step()


## The events of `type` in `list`, in order.
static func of_type(list: Array[Dictionary], type: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in list:
		if e["type"] == type:
			out.append(e)
	return out


## What a save file holds, and back: the binary encoding of Sim.to_bytes().
static func save_round_trip(d: Dictionary) -> Dictionary:
	var back: Variant = bytes_to_var(var_to_bytes(d))
	return back


## The old name is kept because module owners' golden files still call it.
static func json_round_trip(d: Dictionary) -> Dictionary:
	return save_round_trip(d)
