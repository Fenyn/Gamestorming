class_name GameData
extends RefCounted
## Every design number, read from data/*.json, checked, and converted to ticks. The only file under
## core/ that reads files. Schemas are in docs/contracts.md section 4. Owner: scaffold.
##
## Invariant: when `errors` is empty every id one definition names (a cost item, a recipe input, a
## tech prerequisite, a stage, a deposit item) exists, and every time is a whole number of ticks
## of at least 1.

const TICKS_PER_SECOND: int = 20
const TICKS_PER_MINUTE: int = TICKS_PER_SECOND * 60
const DEFAULT_DIR: String = "res://data/"
const FILES: Array[String] = ["items", "recipes", "machines", "techs", "planet", "rules", "map", "goals"]
## The goal chain module, core/goals.gd. It has no class_name, and only this file may load scripts
## (tests/unit/test_core_scripts.gd), so Sim makes its instance from this constant.
const GoalsModule = preload("res://core/goals.gd")

const KINDS: Array[StringName] = [&"lander", &"drill", &"crafter", &"terraformer", &"lab", &"sampler", &"storage",
	&"generator", &"battery", &"pole", &"belt", &"splitter", &"inserter", &"pipe", &"tank", &"pump"]
## Kinds that hold solid items and so may have belt ports.
const ITEM_KINDS: Array[StringName] = [&"lander", &"drill", &"crafter", &"terraformer", &"lab", &"sampler", &"storage"]
const EFFECTS: Array[StringName] = [&"pressure", &"forcing", &"humidity"]
const LIVE_READINGS: Array[StringName] = [&"pressure", &"heat", &"humidity", &"forcing"]
const MODIFIER_KEYS: Array[StringName] = [&"solar_factor", &"air_seconds", &"pressure_factor", &"forcing_factor",
	&"humidity_factor", &"ground_melt_per_minute", &"leak_factor"]
const MODIFIER_OPS: Array[StringName] = [&"set", &"add", &"mul"]
const RECIPE_MODES: Array[StringName] = [&"pick", &"auto", &"fixed"]
const SOURCES: Array[StringName] = [&"solar", &"wind", &"constant"]
const AREAS: Array[StringName] = [&"build", &"pond"]
## Goal step type to the key naming its id ("" for none).
const STEP_FIELDS: Dictionary = {"kit_taken": "", "have": "item", "built": "def", "working": "def",
	"researched": "tech", "stage": "stage", "lander_piped": "fluid"}
## Step types that take `count`.
const COUNTED_STEPS: Array[String] = ["have", "built"]
## Marker kind to the key naming its id ("" for none).
const MARKER_FIELDS: Dictionary = {"lander": "", "deposit": "item", "machine": "def", "lander_port": "fluid"}
## Machine kinds that have a working flag (Machine's, or Research's for a lab), so a `working` step
## may name them.
const WORKING_KINDS: Array[StringName] = [&"drill", &"crafter", &"terraformer", &"sampler", &"pump", &"lab"]

const COMMON_KEYS: Array[String] = ["name", "kind", "size", "cost", "power_kw", "ports", "fluid_ports", "area", "fixed", "requires_stage"]
const KIND_KEYS: Dictionary = {
	"lander": ["slots", "accepts", "supply_kw", "fluid_capacity"],
	"drill": ["seconds", "output_slots"],
	"crafter": ["crafts", "recipe_mode", "recipe", "input_batches", "output_slots", "fluid_capacity"],
	"terraformer": ["input", "effect", "per_unit", "seconds", "input_limit", "per_second", "fluid_capacity"],
	"lab": ["seconds", "accepts", "input_limit"],
	"sampler": ["output", "seconds", "base_kpa", "min_seconds", "output_slots"],
	"storage": ["slots", "accepts"],
	"generator": ["source", "supply_kw", "kw_per_kpa", "max_kw"],
	"battery": ["capacity_kj", "rate_kw"],
	"pole": ["supply_radius", "link_radius"],
	"belt": ["slots", "cells_per_second"],
	"splitter": ["slots", "cells_per_second"],
	"inserter": ["per_second"],
	"pipe": ["capacity"],
	"tank": ["capacity"],
	"pump": ["output", "per_second", "fluid_capacity"],
}


class ItemDef:
	extends RefCounted
	var id: StringName
	var name: String
	## Items per slot; 0 for a fluid.
	var stack: int
	var fluid: bool
	## Position in items.json, from 0; item_ids[index] is this item.
	var index: int


class RecipeDef:
	extends RefCounted
	var id: StringName
	var name: String
	var category: StringName
	var ticks: int
	## Item or fluid id to amount, in file order.
	var inputs: Dictionary
	var outputs: Dictionary
	var hand: bool


class MachineDef:
	extends RefCounted
	var id: StringName
	var name: String
	var kind: StringName
	## Width (x) and depth (z) at rotation 0.
	var size: Vector2i
	## Part id to count, in file order. Empty for a fixed machine.
	var cost: Dictionary
	## Draw while built and connected. 0 for machines that draw nothing.
	var power_kw: float
	var area: StringName
	var fixed: bool
	## Placing it is refused (needs_stage) until this stage has fired; &"" for never.
	var requires_stage: StringName
	## Belt ports at rotation 0: {cell: Vector2i, side: int, dir: &"in"|&"out"}.
	var ports: Array[Dictionary]
	## Pipe ports at rotation 0: {cell, side, dir, fluid} with fluid &"" when the recipe decides.
	var fluid_ports: Array[Dictionary]
	## Cycle length: drill per item, terraformer per item, lab per pack round, sampler at base_kpa.
	var ticks: int
	## Sampler: the fastest cycle.
	var min_ticks: int
	var base_kpa: float
	var crafts: Array[StringName]
	var recipe_mode: StringName
	var recipe: StringName
	var input_batches: int
	var output_slots: int
	## Storage and lander slots; belt and splitter slots per cell.
	var slots: int
	var accepts: Array[StringName]
	var input_limit: int
	var input: StringName
	var effect: StringName
	var per_unit: float
	## Fluid units per tick: terraformer intake, pump output.
	var per_tick: float
	var output: StringName
	var source: StringName
	var supply_kw: float
	var kw_per_kpa: float
	var max_kw: float
	var capacity_kj: float
	var rate_kw: float
	## Metres between cell centres.
	var supply_radius: float
	var link_radius: float
	## Belt and splitter: ticks an item waits in each slot.
	var slot_ticks: int
	## Inserter: ticks from pick-up to drop at full power.
	var swing_ticks: int
	## Pipe and tank: fluid units held.
	var capacity: float
	## Each fluid buffer in a crafter, terraformer, pump or lander.
	var fluid_capacity: float
	var raw: Dictionary


class TechDef:
	extends RefCounted
	var id: StringName
	var name: String
	## Pack item id to count.
	var cost: Dictionary
	var needs: Array[StringName]
	var machines: Array[StringName]
	var recipes: Array[StringName]
	var in_build: bool


class GoalDef:
	extends RefCounted
	var id: StringName
	var name: String
	## 0 for the first goal in the file.
	var index: int
	var steps: Array[StepDef] = []

	## The place of step `step_id` in `steps`, or -1.
	func step_index(step_id: StringName) -> int:
		for i: int in range(steps.size()):
			if steps[i].id == step_id:
				return i
		return -1


class StepDef:
	extends RefCounted
	var id: StringName
	## A key of STEP_FIELDS.
	var type: StringName
	## The key that names this step's id (&"item", &"def", &"tech", &"stage", &"fluid"), or &"".
	var field: StringName
	## The id under `field`.
	var ref: StringName
	## have and built: how many; 1 for the other types.
	var count: int = 1
	## {kind: StringName} plus {item | def | fluid: StringName} for the kind; {} for none.
	var marker: Dictionary = {}


class StageDef:
	extends RefCounted
	var id: StringName
	var name: String
	## 1 for the first stage in the file.
	var index: int
	## Every condition must hold: {reading: StringName, op: &"at_least"|&"above", value: float}.
	var when: Array[Dictionary]
	## Applied once the stage fires: {key: StringName, op: &"set"|&"add"|&"mul", value: float}.
	var effects: Array[Dictionary]
	var daylight_moment: bool


class PlanetDef:
	extends RefCounted
	var start_pressure: float
	var start_forcing: float
	var start_humidity: float
	var start_dry_ice: float
	var start_day_tick: int
	var heat_base_k: float
	var heat_k_per_doubling: float
	var heat_reference_kpa: float
	var dry_ice_min_heat_k: float
	var dry_ice_per_tick: float
	var leak_floor_kpa: float
	var leak_per_tick: float
	var liquid_min_heat_k: float
	var liquid_above_kpa: float
	var humidity_max: float
	var day_ticks: int
	var light_ticks: int
	var ramp_ticks: int
	## Planet screen rows: {id: StringName, name: String, unit: String, target: float, locked: bool}.
	var readings: Array[Dictionary]
	var stages: Array[StageDef]


class RulesDef:
	extends RefCounted
	var backpack_slots: int
	var hand_mine_ticks: int
	var lander: StringName
	var start_kit: Dictionary
	## Fluid id to amount.
	var lander_stock: Dictionary
	## Fluid id to the amount at or below which the HUD warns that the lander runs low. Optional.
	var lander_low: Dictionary
	var air_ticks: int
	var water_ticks: int
	var food_ticks: int
	var oxygen_per_air_second: float
	var water_per_full_meter: float
	var ration: StringName
	var food_per_ration_ticks: int
	var blackout_ticks: int
	var slow_factor: float
	var walk_speed: float
	var sprint_speed: float
	var gravity: float
	## 0..1: the part of its power_kw an idle consumer draws (docs/contracts.md 5.6).
	var idle_power_share: float


class MapDef:
	extends RefCounted
	var lander_cell: Vector2i
	var lander_rotation: int
	## {centre: Vector2, radius: float, height: float}
	var build: Array[Dictionary]
	## {centre: Vector2, radius: float, height: float}
	var pond: Array[Dictionary]
	## {centre: Vector2, radius: float}
	var no_build: Array[Dictionary]
	## {item: StringName, centre: Vector2, size: Vector2i}
	var deposits: Array[Dictionary]


## Empty when the data is valid. Each entry reads "<file>: <where>: <problem>".
var errors: PackedStringArray = PackedStringArray()
var items: Dictionary[StringName, ItemDef] = {}
## Item ids in items.json order. An index into it is fixed for the life of this GameData, so views
## can pass item indices (Sim.belt_items_packed) instead of names.
var item_ids: Array[StringName] = []
var recipes: Dictionary[StringName, RecipeDef] = {}
var machines: Dictionary[StringName, MachineDef] = {}
var techs: Dictionary[StringName, TechDef] = {}
var start_machines: Array[StringName] = []
var start_recipes: Array[StringName] = []
var planet: PlanetDef = PlanetDef.new()
var rules: RulesDef = RulesDef.new()
var map: MapDef = MapDef.new()
## The goal chain in file order.
var goals: Array[GoalDef] = []
## Solid item id to stack size, for Inventory.
var stacks: Dictionary = {}


## Reads and checks every file in `dir`. Problems land in `errors`; nothing is pushed to the log.
static func load_dir(dir: String = DEFAULT_DIR) -> GameData:
	return from_dicts(read_dir(dir))


## The parsed JSON of each file in `dir`, keyed by file name without ".json". A file that is
## missing or does not parse is left out, and its problem is listed under "_errors".
static func read_dir(dir: String) -> Dictionary:
	var out: Dictionary = {}
	var problems: Array[String] = []
	for f: String in FILES:
		var path: String = dir.path_join(f + ".json")
		if not FileAccess.file_exists(path):
			problems.append("%s.json: missing file" % f)
			continue
		var text: String = FileAccess.get_file_as_string(path)
		var j: JSON = JSON.new()
		if j.parse(text) != OK:
			problems.append("%s.json: line %d: %s" % [f, j.get_error_line(), j.get_error_message()])
			continue
		out[f] = j.data
	out["_errors"] = problems
	return out


## Builds and checks data from parsed files (the shape read_dir returns). Tests use it to load
## changed copies of the fixture data.
static func from_dicts(files: Dictionary) -> GameData:
	var g: GameData = GameData.new()
	var pre: Array = files.get("_errors", [])
	for p: Variant in pre:
		g.errors.append(str(p))
	for f: String in FILES:
		if not files.has(f) and not _listed(pre, f):
			g.errors.append("%s.json: missing file" % f)
	g._parse_items(_obj(files, "items"))
	g._parse_recipes(_obj(files, "recipes"))
	g._parse_machines(_obj(files, "machines"))
	g._parse_techs(_obj(files, "techs"))
	g._parse_planet(_obj(files, "planet"))
	g._parse_rules(_obj(files, "rules"))
	g._parse_map(_obj(files, "map"))
	g._parse_goals(_obj(files, "goals"))
	if g.errors.is_empty():
		g._check_refs()
	return g


func is_valid() -> bool:
	return errors.is_empty()


func item(id: StringName) -> ItemDef:
	return items.get(id)


func recipe(id: StringName) -> RecipeDef:
	return recipes.get(id)


func machine(id: StringName) -> MachineDef:
	return machines.get(id)


func tech(id: StringName) -> TechDef:
	return techs.get(id)


func stage(id: StringName) -> StageDef:
	for s: StageDef in planet.stages:
		if s.id == id:
			return s
	return null


func goal(id: StringName) -> GoalDef:
	for g: GoalDef in goals:
		if g.id == id:
			return g
	return null


func is_fluid(id: StringName) -> bool:
	var it: ItemDef = items.get(id)
	return it != null and it.fluid


## The recipes whose category is one of `categories`, in file order.
func recipes_in(categories: Array[StringName]) -> Array[RecipeDef]:
	var out: Array[RecipeDef] = []
	for r: RecipeDef in recipes.values():
		if categories.has(r.category):
			out.append(r)
	return out


func hand_recipes() -> Array[RecipeDef]:
	var out: Array[RecipeDef] = []
	for r: RecipeDef in recipes.values():
		if r.hand:
			out.append(r)
	return out


## True when `id` is both an item and a machine: the packed machine from the starting kit.
func is_packed_machine(id: StringName) -> bool:
	return items.has(id) and machines.has(id)


static func seconds_to_ticks(seconds: float) -> int:
	return roundi(seconds * TICKS_PER_SECOND)


# --- items ------------------------------------------------------------------------------------

func _parse_items(d: Dictionary) -> void:
	for key: Variant in d:
		var id: StringName = StringName(str(key))
		var w: String = "items.json: %s" % id
		var row: Dictionary = _row(d, key, w)
		_keys(row, ["name", "stack", "fluid"], w)
		var it: ItemDef = ItemDef.new()
		it.id = id
		it.name = _text(row, "name", w)
		it.fluid = _flag(row, "fluid", w, false)
		if it.fluid:
			if row.has("stack"):
				_err(w, "a fluid has no 'stack'")
			it.stack = 0
		else:
			it.stack = _whole(row, "stack", w, true, 0, 1)
			stacks[id] = it.stack
		it.index = item_ids.size()
		item_ids.append(id)
		items[id] = it


# --- recipes ----------------------------------------------------------------------------------

func _parse_recipes(d: Dictionary) -> void:
	for key: Variant in d:
		var id: StringName = StringName(str(key))
		var w: String = "recipes.json: %s" % id
		var row: Dictionary = _row(d, key, w)
		_keys(row, ["name", "category", "seconds", "inputs", "outputs", "hand"], w)
		var r: RecipeDef = RecipeDef.new()
		r.id = id
		r.name = _text(row, "name", w)
		r.category = _name(row, "category", w, true)
		r.ticks = _ticks(row, "seconds", w, true)
		r.inputs = _amounts(row, "inputs", w, true)
		r.outputs = _amounts(row, "outputs", w, true)
		if row.has("outputs") and r.outputs.is_empty():
			_err(w, "'outputs' must not be empty")
		r.hand = _flag(row, "hand", w, false)
		recipes[id] = r


# --- machines ---------------------------------------------------------------------------------

func _parse_machines(d: Dictionary) -> void:
	for key: Variant in d:
		var id: StringName = StringName(str(key))
		var w: String = "machines.json: %s" % id
		var row: Dictionary = _row(d, key, w)
		var m: MachineDef = MachineDef.new()
		m.id = id
		m.raw = row
		m.kind = _name(row, "kind", w, true)
		if m.kind != &"" and not KINDS.has(m.kind):
			_err(w, "unknown kind '%s'" % m.kind)
			machines[id] = m
			continue
		var allowed: Array = COMMON_KEYS.duplicate()
		allowed.append_array(KIND_KEYS.get(String(m.kind), []))
		_keys(row, allowed, w)
		m.name = _text(row, "name", w)
		m.size = _cell(row, "size", w, true)
		if m.size.x < 1 or m.size.y < 1:
			_err(w, "'size' must be at least [1, 1]")
		m.fixed = _flag(row, "fixed", w, false)
		m.cost = _amounts(row, "cost", w, not m.fixed)
		m.power_kw = _number(row, "power_kw", w, false, 0.0, 0.0)
		m.area = _name(row, "area", w, false, &"build")
		if not AREAS.has(m.area):
			_err(w, "'area' must be one of %s" % [AREAS])
		m.requires_stage = _name(row, "requires_stage", w, false)
		m.ports = _ports(row, "ports", w, m.size, false)
		m.fluid_ports = _ports(row, "fluid_ports", w, m.size, true)
		if not m.ports.is_empty() and not ITEM_KINDS.has(m.kind):
			_err(w, "a %s has no solid items, so it takes no belt ports" % m.kind)
		_parse_kind(m, row, w)
		machines[id] = m


func _parse_kind(m: MachineDef, row: Dictionary, w: String) -> void:
	match m.kind:
		&"lander":
			m.slots = _whole(row, "slots", w, true, 0, 1)
			m.accepts = _names(row, "accepts", w, false)
			m.supply_kw = _number(row, "supply_kw", w, true, 0.0, 0.0)
			m.fluid_capacity = _number(row, "fluid_capacity", w, true, 0.0, 0.0)
		&"drill":
			m.ticks = _ticks(row, "seconds", w, true)
			m.output_slots = _whole(row, "output_slots", w, true, 0, 1)
		&"crafter":
			m.crafts = _names(row, "crafts", w, true)
			if row.has("crafts") and m.crafts.is_empty():
				_err(w, "'crafts' must not be empty")
			m.recipe_mode = _name(row, "recipe_mode", w, true)
			if m.recipe_mode != &"" and not RECIPE_MODES.has(m.recipe_mode):
				_err(w, "'recipe_mode' must be one of %s" % [RECIPE_MODES])
			m.recipe = _name(row, "recipe", w, m.recipe_mode == &"fixed")
			if m.recipe_mode != &"fixed" and row.has("recipe"):
				_err(w, "'recipe' is only for recipe_mode 'fixed'")
			m.input_batches = _whole(row, "input_batches", w, true, 0, 1)
			m.output_slots = _whole(row, "output_slots", w, true, 0, 1)
			m.fluid_capacity = _number(row, "fluid_capacity", w, false, 0.0, 0.0)
		&"terraformer":
			m.input = _name(row, "input", w, true)
			m.effect = _name(row, "effect", w, true)
			if m.effect != &"" and not EFFECTS.has(m.effect):
				_err(w, "'effect' must be one of %s" % [EFFECTS])
			m.per_unit = _number(row, "per_unit", w, true, 0.0, 0.0)
			if row.has("per_second"):
				m.per_tick = _number(row, "per_second", w, true, 0.0, 0.0) / TICKS_PER_SECOND
				m.fluid_capacity = _number(row, "fluid_capacity", w, true, 0.0, 0.0)
				if row.has("seconds") or row.has("input_limit"):
					_err(w, "a fluid terraformer takes 'per_second' and 'fluid_capacity', not 'seconds' or 'input_limit'")
			else:
				m.ticks = _ticks(row, "seconds", w, true)
				m.input_limit = _whole(row, "input_limit", w, true, 0, 1)
				if row.has("fluid_capacity"):
					_err(w, "an item terraformer takes 'seconds' and 'input_limit', not 'fluid_capacity'")
		&"lab":
			m.ticks = _ticks(row, "seconds", w, true)
			m.accepts = _names(row, "accepts", w, true)
			m.input_limit = _whole(row, "input_limit", w, true, 0, 1)
		&"sampler":
			m.output = _name(row, "output", w, true)
			m.ticks = _ticks(row, "seconds", w, true)
			m.base_kpa = _number(row, "base_kpa", w, true, 0.0, 0.0)
			if row.has("base_kpa") and m.base_kpa <= 0.0:
				_err(w, "'base_kpa' must be above 0")
			m.min_ticks = _ticks(row, "min_seconds", w, true)
			m.output_slots = _whole(row, "output_slots", w, true, 0, 1)
		&"storage":
			m.slots = _whole(row, "slots", w, true, 0, 1)
			m.accepts = _names(row, "accepts", w, false)
		&"generator":
			m.source = _name(row, "source", w, true)
			if m.source == &"wind":
				m.kw_per_kpa = _number(row, "kw_per_kpa", w, true, 0.0, 0.0)
				m.max_kw = _number(row, "max_kw", w, true, 0.0, 0.0)
				if row.has("supply_kw"):
					_err(w, "a wind generator takes 'kw_per_kpa' and 'max_kw', not 'supply_kw'")
			elif SOURCES.has(m.source):
				m.supply_kw = _number(row, "supply_kw", w, true, 0.0, 0.0)
				if row.has("kw_per_kpa") or row.has("max_kw"):
					_err(w, "only a wind generator takes 'kw_per_kpa' and 'max_kw'")
			elif m.source != &"":
				_err(w, "'source' must be one of %s" % [SOURCES])
		&"battery":
			m.capacity_kj = _number(row, "capacity_kj", w, true, 0.0, 0.0)
			m.rate_kw = _number(row, "rate_kw", w, true, 0.0, 0.0)
		&"pole":
			m.supply_radius = _number(row, "supply_radius", w, true, 0.0, 0.0)
			m.link_radius = _number(row, "link_radius", w, true, 0.0, 0.0)
		&"belt", &"splitter":
			m.slots = _whole(row, "slots", w, true, 0, 1)
			var cps: float = _number(row, "cells_per_second", w, true, 0.0, 0.0)
			if cps > 0.0 and m.slots > 0:
				m.slot_ticks = roundi(TICKS_PER_SECOND / (cps * m.slots))
				if m.slot_ticks < 1:
					_err(w, "'cells_per_second' times 'slots' must leave at least one tick per slot")
			elif row.has("cells_per_second"):
				_err(w, "'cells_per_second' must be above 0")
		&"inserter":
			var ips: float = _number(row, "per_second", w, true, 0.0, 0.0)
			if ips > 0.0:
				m.swing_ticks = roundi(TICKS_PER_SECOND / ips)
				if m.swing_ticks < 1:
					_err(w, "'per_second' must leave at least one tick per swing")
			elif row.has("per_second"):
				_err(w, "'per_second' must be above 0")
		&"pipe", &"tank":
			m.capacity = _number(row, "capacity", w, true, 0.0, 0.0)
		&"pump":
			m.output = _name(row, "output", w, true)
			m.per_tick = _number(row, "per_second", w, true, 0.0, 0.0) / TICKS_PER_SECOND
			m.fluid_capacity = _number(row, "fluid_capacity", w, true, 0.0, 0.0)


func _ports(row: Dictionary, key: String, w: String, size: Vector2i, fluid: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not row.has(key):
		return out
	var list: Variant = row[key]
	if not list is Array:
		_err(w, "'%s' must be a list" % key)
		return out
	var i: int = 0
	for p: Variant in list:
		var pw: String = "%s: %s[%d]" % [w, key, i]
		i += 1
		if not p is Dictionary:
			_err(pw, "must be an object")
			continue
		var pd: Dictionary = p
		var allowed: Array = ["cell", "side", "dir"]
		if fluid:
			allowed.append("fluid")
		_keys(pd, allowed, pw)
		var cell: Vector2i = _cell(pd, "cell", pw, true)
		var side: int = Grid.side_from_name(_text(pd, "side", pw))
		var dir: StringName = _name(pd, "dir", pw, true)
		if pd.has("side") and side < 0:
			_err(pw, "'side' must be one of n, e, s, w")
		if pd.has("dir") and dir != &"in" and dir != &"out":
			_err(pw, "'dir' must be 'in' or 'out'")
		if cell.x < 0 or cell.y < 0 or cell.x >= size.x or cell.y >= size.y:
			_err(pw, "'cell' %s is outside the %dx%d footprint" % [cell, size.x, size.y])
		elif side >= 0 and not _on_edge(cell, side, size):
			_err(pw, "'cell' %s is not on the %s edge" % [cell, Grid.SIDE_NAMES[side]])
		var port: Dictionary = {"cell": cell, "side": side, "dir": dir}
		if fluid:
			port["fluid"] = _name(pd, "fluid", pw, false)
		out.append(port)
	return out


static func _on_edge(cell: Vector2i, side: int, size: Vector2i) -> bool:
	if side == Grid.N:
		return cell.y == 0
	if side == Grid.S:
		return cell.y == size.y - 1
	if side == Grid.W:
		return cell.x == 0
	if side == Grid.E:
		return cell.x == size.x - 1
	return false


# --- techs ------------------------------------------------------------------------------------

func _parse_techs(d: Dictionary) -> void:
	_keys(d, ["start", "techs"], "techs.json")
	var start: Dictionary = _dict(d, "start", "techs.json", true)
	_keys(start, ["machines", "recipes"], "techs.json: start")
	start_machines = _names(start, "machines", "techs.json: start", true)
	start_recipes = _names(start, "recipes", "techs.json: start", true)
	var list: Dictionary = _dict(d, "techs", "techs.json", true)
	for key: Variant in list:
		var id: StringName = StringName(str(key))
		var w: String = "techs.json: %s" % id
		var row: Dictionary = _row(list, key, w)
		_keys(row, ["name", "cost", "needs", "machines", "recipes", "in_build"], w)
		var t: TechDef = TechDef.new()
		t.id = id
		t.name = _text(row, "name", w)
		t.cost = _amounts(row, "cost", w, true)
		if row.has("cost") and t.cost.is_empty():
			_err(w, "'cost' must not be empty")
		t.needs = _names(row, "needs", w, false)
		t.machines = _names(row, "machines", w, false)
		t.recipes = _names(row, "recipes", w, false)
		t.in_build = _flag(row, "in_build", w, true)
		techs[id] = t


# --- planet -----------------------------------------------------------------------------------

func _parse_planet(d: Dictionary) -> void:
	var f: String = "planet.json"
	_keys(d, ["start", "heat", "dry_ice", "leak", "liquid_water", "humidity_max", "day", "readings", "stages"], f)
	var p: PlanetDef = planet
	var st: Dictionary = _dict(d, "start", f, true)
	_keys(st, ["pressure_kpa", "forcing_k", "humidity", "dry_ice_kpa", "day_seconds"], f + ": start")
	p.start_pressure = _number(st, "pressure_kpa", f + ": start", true, 0.0, 0.0)
	p.start_forcing = _number(st, "forcing_k", f + ": start", true, 0.0, 0.0)
	p.start_humidity = _number(st, "humidity", f + ": start", true, 0.0, 0.0)
	p.start_dry_ice = _number(st, "dry_ice_kpa", f + ": start", true, 0.0, 0.0)
	p.start_day_tick = seconds_to_ticks(_number(st, "day_seconds", f + ": start", true, 0.0, 0.0))
	var heat: Dictionary = _dict(d, "heat", f, true)
	_keys(heat, ["base_k", "k_per_doubling", "reference_kpa"], f + ": heat")
	p.heat_base_k = _number(heat, "base_k", f + ": heat", true, 0.0, 0.0)
	p.heat_k_per_doubling = _number(heat, "k_per_doubling", f + ": heat", true, 0.0, 0.0)
	p.heat_reference_kpa = _number(heat, "reference_kpa", f + ": heat", true, 0.0, 0.0)
	if heat.has("reference_kpa") and p.heat_reference_kpa <= 0.0:
		_err(f + ": heat", "'reference_kpa' must be above 0")
	var ice: Dictionary = _dict(d, "dry_ice", f, true)
	_keys(ice, ["min_heat_k", "kpa_per_minute"], f + ": dry_ice")
	p.dry_ice_min_heat_k = _number(ice, "min_heat_k", f + ": dry_ice", true, 0.0, 0.0)
	p.dry_ice_per_tick = _number(ice, "kpa_per_minute", f + ": dry_ice", true, 0.0, 0.0) / TICKS_PER_MINUTE
	var leak: Dictionary = _dict(d, "leak", f, true)
	_keys(leak, ["floor_kpa", "fraction_per_minute"], f + ": leak")
	p.leak_floor_kpa = _number(leak, "floor_kpa", f + ": leak", true, 0.0, 0.0)
	var frac: float = _number(leak, "fraction_per_minute", f + ": leak", true, 0.0, 0.0)
	if frac > 1.0:
		_err(f + ": leak", "'fraction_per_minute' must be 1 or less")
	p.leak_per_tick = frac / TICKS_PER_MINUTE
	var lw: Dictionary = _dict(d, "liquid_water", f, true)
	_keys(lw, ["min_heat_k", "above_kpa"], f + ": liquid_water")
	p.liquid_min_heat_k = _number(lw, "min_heat_k", f + ": liquid_water", true, 0.0, 0.0)
	p.liquid_above_kpa = _number(lw, "above_kpa", f + ": liquid_water", true, 0.0, 0.0)
	p.humidity_max = _number(d, "humidity_max", f, true, 0.0, 0.0)
	var day: Dictionary = _dict(d, "day", f, true)
	_keys(day, ["seconds", "light_seconds", "ramp_seconds"], f + ": day")
	p.day_ticks = _ticks(day, "seconds", f + ": day", true)
	p.light_ticks = _ticks(day, "light_seconds", f + ": day", true)
	p.ramp_ticks = _ticks(day, "ramp_seconds", f + ": day", true)
	if p.light_ticks > p.day_ticks:
		_err(f + ": day", "'light_seconds' must not be longer than 'seconds'")
	if 2 * p.ramp_ticks > p.light_ticks:
		_err(f + ": day", "two ramps must fit inside 'light_seconds'")
	if p.start_day_tick >= p.day_ticks and p.day_ticks > 0:
		_err(f + ": start", "'day_seconds' must be less than the day length")
	p.readings = []
	var rows: Array = _list(d, "readings", f, true)
	var i: int = 0
	for r: Variant in rows:
		var w: String = "%s: readings[%d]" % [f, i]
		i += 1
		if not r is Dictionary:
			_err(w, "must be an object")
			continue
		var rd: Dictionary = r
		_keys(rd, ["id", "name", "unit", "target", "locked"], w)
		var row: Dictionary = {
			"id": _name(rd, "id", w, true), "name": _text(rd, "name", w), "unit": _text(rd, "unit", w, false),
			"target": _number(rd, "target", w, true, 0.0, 0.0), "locked": _flag(rd, "locked", w, false)}
		if not row["locked"] and not LIVE_READINGS.has(row["id"]):
			_err(w, "an unlocked reading must be one of %s" % [LIVE_READINGS])
		p.readings.append(row)
	p.stages = []
	var stages_raw: Array = _list(d, "stages", f, true)
	var seen: Array[StringName] = []
	for s: Variant in stages_raw:
		var w: String = "%s: stages[%d]" % [f, p.stages.size()]
		if not s is Dictionary:
			_err(w, "must be an object")
			continue
		var sd: Dictionary = s
		_keys(sd, ["id", "name", "when", "effects", "daylight_moment"], w)
		var sg: StageDef = StageDef.new()
		sg.id = _name(sd, "id", w, true)
		if seen.has(sg.id):
			_err(w, "stage id '%s' is used twice" % sg.id)
		seen.append(sg.id)
		sg.name = _text(sd, "name", w)
		sg.index = p.stages.size() + 1
		sg.daylight_moment = _flag(sd, "daylight_moment", w, false)
		sg.when = []
		for c: Variant in _list(sd, "when", w, true):
			sg.when.append(_condition(c, w + ": when"))
		if sd.has("when") and sg.when.is_empty():
			_err(w, "'when' must not be empty")
		sg.effects = []
		for e: Variant in _list(sd, "effects", w, false):
			sg.effects.append(_effect(e, w + ": effects"))
		p.stages.append(sg)


func _condition(c: Variant, w: String) -> Dictionary:
	if not c is Dictionary:
		_err(w, "each condition must be an object")
		return {}
	var cd: Dictionary = c
	_keys(cd, ["reading", "at_least", "above"], w)
	var reading: StringName = _name(cd, "reading", w, true)
	if reading != &"" and not LIVE_READINGS.has(reading):
		_err(w, "'reading' must be one of %s" % [LIVE_READINGS])
	if cd.has("at_least") == cd.has("above"):
		_err(w, "give exactly one of 'at_least' and 'above'")
		return {"reading": reading, "op": &"at_least", "value": 0.0}
	var op: StringName = &"at_least" if cd.has("at_least") else &"above"
	return {"reading": reading, "op": op, "value": _number(cd, String(op), w, true, 0.0, -INF)}


func _effect(e: Variant, w: String) -> Dictionary:
	if not e is Dictionary:
		_err(w, "each effect must be an object")
		return {}
	var ed: Dictionary = e
	_keys(ed, ["key", "op", "value"], w)
	var key: StringName = _name(ed, "key", w, true)
	if key != &"" and not MODIFIER_KEYS.has(key):
		_err(w, "'key' must be one of %s" % [MODIFIER_KEYS])
	var op: StringName = _name(ed, "op", w, true)
	if op != &"" and not MODIFIER_OPS.has(op):
		_err(w, "'op' must be one of %s" % [MODIFIER_OPS])
	return {"key": key, "op": op, "value": _number(ed, "value", w, true, 0.0, -INF)}


# --- rules ------------------------------------------------------------------------------------

func _parse_rules(d: Dictionary) -> void:
	var f: String = "rules.json"
	_keys(d, ["backpack_slots", "hand_mine_seconds", "lander", "start_kit", "lander_stock", "lander_low", "idle_power_share", "survival", "player"], f)
	var r: RulesDef = rules
	r.backpack_slots = _whole(d, "backpack_slots", f, true, 0, 1)
	r.idle_power_share = _number(d, "idle_power_share", f, true, 1.0, 0.0)
	if r.idle_power_share > 1.0:
		_err(f, "'idle_power_share' must be 1 or less")
		r.idle_power_share = 1.0
	r.hand_mine_ticks = _ticks(d, "hand_mine_seconds", f, true)
	r.lander = _name(d, "lander", f, true)
	r.start_kit = _amounts(d, "start_kit", f, true)
	r.lander_stock = {}
	var stock: Dictionary = _dict(d, "lander_stock", f, true)
	for key: Variant in stock:
		r.lander_stock[StringName(str(key))] = _number(stock, str(key), f + ": lander_stock", true, 0.0, 0.0)
	r.lander_low = {}
	var low: Dictionary = _dict(d, "lander_low", f, false)
	for key: Variant in low:
		r.lander_low[StringName(str(key))] = _number(low, str(key), f + ": lander_low", true, 0.0, 0.0)
	var sv: Dictionary = _dict(d, "survival", f, true)
	var w: String = f + ": survival"
	_keys(sv, ["air_seconds", "water_seconds", "food_seconds", "oxygen_per_air_second", "water_per_full_meter",
		"ration", "food_per_ration_seconds", "blackout_seconds", "slow_factor"], w)
	r.air_ticks = _ticks(sv, "air_seconds", w, true)
	r.water_ticks = _ticks(sv, "water_seconds", w, true)
	r.food_ticks = _ticks(sv, "food_seconds", w, true)
	r.oxygen_per_air_second = _number(sv, "oxygen_per_air_second", w, true, 0.0, 0.0)
	r.water_per_full_meter = _number(sv, "water_per_full_meter", w, true, 0.0, 0.0)
	r.ration = _name(sv, "ration", w, true)
	r.food_per_ration_ticks = _ticks(sv, "food_per_ration_seconds", w, true)
	r.blackout_ticks = _ticks(sv, "blackout_seconds", w, true)
	r.slow_factor = _number(sv, "slow_factor", w, true, 0.0, 0.0)
	var pl: Dictionary = _dict(d, "player", f, true)
	w = f + ": player"
	_keys(pl, ["walk_speed", "sprint_speed", "gravity"], w)
	r.walk_speed = _number(pl, "walk_speed", w, true, 0.0, 0.0)
	r.sprint_speed = _number(pl, "sprint_speed", w, true, 0.0, 0.0)
	r.gravity = _number(pl, "gravity", w, true, 0.0, 0.0)


# --- map --------------------------------------------------------------------------------------

func _parse_map(d: Dictionary) -> void:
	var f: String = "map.json"
	_keys(d, ["lander", "build", "pond", "no_build", "deposits"], f)
	var ld: Dictionary = _dict(d, "lander", f, true)
	_keys(ld, ["cell", "rotation"], f + ": lander")
	map.lander_cell = _cell(ld, "cell", f + ": lander", true)
	map.lander_rotation = _whole(ld, "rotation", f + ": lander", false, 0, 0)
	if map.lander_rotation > 3:
		_err(f + ": lander", "'rotation' must be 0 to 3")
	map.build = _discs(d, "build", f, true, true)
	map.pond = _discs(d, "pond", f, false, true)
	map.no_build = _discs(d, "no_build", f, false, false)
	map.deposits = []
	var i: int = 0
	for dep: Variant in _list(d, "deposits", f, false):
		var w: String = "%s: deposits[%d]" % [f, i]
		i += 1
		if not dep is Dictionary:
			_err(w, "must be an object")
			continue
		var dd: Dictionary = dep
		_keys(dd, ["item", "centre", "size"], w)
		var sz: Vector2i = _cell(dd, "size", w, true)
		if sz.x < 1 or sz.y < 1:
			_err(w, "'size' must be at least [1, 1]")
		map.deposits.append({"item": _name(dd, "item", w, true), "centre": _point(dd, "centre", w), "size": sz})


func _discs(d: Dictionary, key: String, f: String, required: bool, with_height: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var i: int = 0
	for r: Variant in _list(d, key, f, required):
		var w: String = "%s: %s[%d]" % [f, key, i]
		i += 1
		if not r is Dictionary:
			_err(w, "must be an object")
			continue
		var rd: Dictionary = r
		var allowed: Array = ["centre", "radius"]
		if with_height:
			allowed.append("height")
		_keys(rd, allowed, w)
		var disc: Dictionary = {"centre": _point(rd, "centre", w), "radius": _number(rd, "radius", w, true, 0.0, 0.0)}
		if with_height:
			disc["height"] = _number(rd, "height", w, false, 0.0, -INF)
		out.append(disc)
	return out


# --- goals ------------------------------------------------------------------------------------

func _parse_goals(d: Dictionary) -> void:
	var f: String = "goals.json"
	_keys(d, ["goals"], f)
	goals = []
	var seen: Array[StringName] = []
	var i: int = 0
	for gv: Variant in _list(d, "goals", f, true):
		var w: String = "%s: goals[%d]" % [f, i]
		i += 1
		if not gv is Dictionary:
			_err(w, "must be an object")
			continue
		var gd: Dictionary = gv
		var g: GoalDef = GoalDef.new()
		g.id = _name(gd, "id", w, true)
		if g.id != &"":
			w = "%s: %s" % [f, g.id]
		_keys(gd, ["id", "name", "steps"], w)
		if seen.has(g.id):
			_err(w, "goal id '%s' is used twice" % g.id)
		seen.append(g.id)
		g.name = _text(gd, "name", w)
		g.index = goals.size()
		var rows: Array = _list(gd, "steps", w, true)
		if gd.has("steps") and rows.is_empty():
			_err(w, "'steps' must not be empty")
		var ids: Array[StringName] = []
		for j: int in range(rows.size()):
			var st: StepDef = _goal_step(rows[j], "%s: steps[%d]" % [w, j])
			if st == null:
				continue
			if ids.has(st.id):
				_err("%s: steps[%d]" % [w, j], "step id '%s' is used twice in this goal" % st.id)
			ids.append(st.id)
			g.steps.append(st)
		goals.append(g)


func _goal_step(v: Variant, w: String) -> StepDef:
	if not v is Dictionary:
		_err(w, "must be an object")
		return null
	var sd: Dictionary = v
	var st: StepDef = StepDef.new()
	st.id = _name(sd, "id", w, true)
	st.type = _name(sd, "type", w, true)
	if st.type == &"":
		return st
	if not STEP_FIELDS.has(String(st.type)):
		_err(w, "unknown type '%s'" % st.type)
		return st
	var field: String = STEP_FIELDS[String(st.type)]
	var counted: bool = COUNTED_STEPS.has(String(st.type))
	var allowed: Array = ["id", "type", "marker"]
	if field != "":
		allowed.append(field)
	if counted:
		allowed.append("count")
	_keys(sd, allowed, w)
	st.field = StringName(field)
	if field != "":
		st.ref = _name(sd, field, w, true)
	if counted:
		st.count = _whole(sd, "count", w, false, 1, 1)
	if sd.has("marker"):
		st.marker = _goal_marker(sd["marker"], w + ": marker")
	return st


func _goal_marker(v: Variant, w: String) -> Dictionary:
	if not v is Dictionary:
		_err(w, "must be an object")
		return {}
	var md: Dictionary = v
	var kind: StringName = _name(md, "kind", w, true)
	if kind == &"":
		return {}
	if not MARKER_FIELDS.has(String(kind)):
		_err(w, "unknown kind '%s'" % kind)
		return {}
	var field: String = MARKER_FIELDS[String(kind)]
	var allowed: Array = ["kind"]
	if field != "":
		allowed.append(field)
	_keys(md, allowed, w)
	var out: Dictionary = {"kind": kind}
	if field != "":
		out[field] = _name(md, field, w, true)
	return out


## Every id a goal step or marker names exists, and fits the type: a `have` item is solid, a
## `working` machine has a working flag, a fluid has an in port on the lander, a deposit marker's
## item lies on the map.
func _check_goal_refs(lander: MachineDef) -> void:
	var lander_in: Array[StringName] = []
	if lander != null:
		for p: Dictionary in lander.fluid_ports:
			var fl: StringName = p.get("fluid", &"")
			if p["dir"] == &"in" and fl != &"":
				lander_in.append(fl)
	var deposit_items: Array[StringName] = []
	for dep: Dictionary in map.deposits:
		deposit_items.append(dep["item"])
	var kit_machines: bool = false
	for key: Variant in rules.start_kit:
		kit_machines = kit_machines or is_packed_machine(StringName(key))
	for g: GoalDef in goals:
		for st: StepDef in g.steps:
			var w: String = "goals.json: %s: %s" % [g.id, st.id]
			match st.type:
				&"kit_taken":
					if not kit_machines:
						_err(w, "the starting kit holds no packed machine, so 'kit_taken' has nothing to take")
				&"have":
					_known_items([st.ref], w, "item", true)
				&"built", &"working":
					var m: MachineDef = machines.get(st.ref)
					if m == null:
						_err(w, "'def' names unknown machine '%s'" % st.ref)
					elif st.type == &"working" and not WORKING_KINDS.has(m.kind):
						_err(w, "a %s has no working state, so 'working' cannot name '%s'" % [m.kind, st.ref])
				&"researched":
					if not techs.has(st.ref):
						_err(w, "'tech' names unknown tech '%s'" % st.ref)
				&"stage":
					if stage(st.ref) == null:
						_err(w, "'stage' names unknown stage '%s'" % st.ref)
				&"lander_piped":
					_lander_fluid(st.ref, lander_in, w, "fluid")
			if st.marker.is_empty():
				continue
			var mw: String = w + ": marker"
			match StringName(st.marker["kind"]):
				&"deposit":
					var item: StringName = st.marker["item"]
					if not deposit_items.has(item):
						_err(mw, "'item' names '%s', which no deposit on the map holds" % item)
				&"machine":
					if not machines.has(st.marker["def"]):
						_err(mw, "'def' names unknown machine '%s'" % st.marker["def"])
				&"lander_port":
					_lander_fluid(st.marker["fluid"], lander_in, mw, "fluid")


func _lander_fluid(fl: StringName, lander_in: Array[StringName], w: String, key: String) -> void:
	if not is_fluid(fl):
		_err(w, "'%s' names '%s', which is not a fluid" % [key, fl])
	elif not lander_in.has(fl):
		_err(w, "the lander has no in port for '%s'" % fl)


# --- cross references -------------------------------------------------------------------------

func _check_refs() -> void:
	for r: RecipeDef in recipes.values():
		var w: String = "recipes.json: %s" % r.id
		_known_items(r.inputs.keys(), w, "inputs", false)
		_known_items(r.outputs.keys(), w, "outputs", false)
		if r.hand:
			for id: Variant in r.inputs.keys() + r.outputs.keys():
				if is_fluid(StringName(id)):
					_err(w, "a hand recipe cannot use the fluid '%s'" % id)
	var categories: Array[StringName] = []
	for r: RecipeDef in recipes.values():
		if not categories.has(r.category):
			categories.append(r.category)
	for m: MachineDef in machines.values():
		var w: String = "machines.json: %s" % m.id
		_known_items(m.cost.keys(), w, "cost", true)
		_known_items(m.accepts, w, "accepts", true)
		if m.requires_stage != &"" and stage(m.requires_stage) == null:
			_err(w, "'requires_stage' names unknown stage '%s'" % m.requires_stage)
		for p: Dictionary in m.fluid_ports:
			var fl: StringName = p.get("fluid", &"")
			if fl != &"" and not is_fluid(fl):
				_err(w, "fluid port names '%s', which is not a fluid" % fl)
		for c: StringName in m.crafts:
			if not categories.has(c):
				_err(w, "'crafts' names category '%s', which no recipe uses" % c)
		if m.kind == &"crafter" and m.recipe_mode == &"fixed" and m.recipe != &"":
			var fr: RecipeDef = recipes.get(m.recipe)
			if fr == null:
				_err(w, "'recipe' names unknown recipe '%s'" % m.recipe)
			elif not m.crafts.has(fr.category):
				_err(w, "'recipe' %s is in category '%s', which this machine does not craft" % [m.recipe, fr.category])
		if m.kind == &"terraformer" and m.input != &"":
			if not items.has(m.input):
				_err(w, "'input' names unknown item '%s'" % m.input)
			elif is_fluid(m.input) != (m.per_tick > 0.0):
				_err(w, "'input' %s needs %s" % [m.input, "'per_second'" if is_fluid(m.input) else "'seconds'"])
		if m.kind == &"sampler" and m.output != &"":
			_known_items([m.output], w, "output", true)
		if m.kind == &"pump" and m.output != &"" and not is_fluid(m.output):
			_err(w, "'output' must be a fluid")
	var w2: String = "techs.json: start"
	for id: StringName in start_machines:
		if not machines.has(id):
			_err(w2, "unknown machine '%s'" % id)
	for id: StringName in start_recipes:
		if not recipes.has(id):
			_err(w2, "unknown recipe '%s'" % id)
	for t: TechDef in techs.values():
		var w: String = "techs.json: %s" % t.id
		_known_items(t.cost.keys(), w, "cost", true)
		for n: StringName in t.needs:
			if not techs.has(n):
				_err(w, "'needs' names unknown tech '%s'" % n)
		for id: StringName in t.machines:
			if not machines.has(id):
				_err(w, "'machines' names unknown machine '%s'" % id)
		for id: StringName in t.recipes:
			if not recipes.has(id):
				_err(w, "'recipes' names unknown recipe '%s'" % id)
	for t: TechDef in techs.values():
		if _needs_cycle(t.id, t.id, []):
			_err("techs.json: %s" % t.id, "'needs' loops back to itself")
	var lander: MachineDef = machines.get(rules.lander)
	if lander == null or lander.kind != &"lander":
		_err("rules.json", "'lander' must name a machine of kind lander")
	_known_items(rules.start_kit.keys(), "rules.json", "start_kit", true)
	for key: String in ["lander_stock", "lander_low"]:
		var amounts: Dictionary = rules.lander_stock if key == "lander_stock" else rules.lander_low
		for fl: Variant in amounts:
			if not is_fluid(StringName(fl)):
				_err("rules.json", "'%s' names '%s', which is not a fluid" % [key, fl])
			elif lander != null and float(amounts[fl]) > lander.fluid_capacity:
				_err("rules.json", "'%s' %s is more than the lander's fluid_capacity" % [key, fl])
	_known_items([rules.ration], "rules.json", "survival ration", true)
	for dep: Dictionary in map.deposits:
		_known_items([dep["item"]], "map.json", "deposits", true)
	_check_goal_refs(lander)


func _needs_cycle(start: StringName, at: StringName, path: Array[StringName]) -> bool:
	var t: TechDef = techs.get(at)
	if t == null or path.has(at):
		return false
	path.append(at)
	for n: StringName in t.needs:
		if n == start or _needs_cycle(start, n, path):
			return true
	return false


func _known_items(ids: Array, w: String, key: String, solid: bool) -> void:
	for id: Variant in ids:
		var it: ItemDef = items.get(StringName(id))
		if it == null:
			_err(w, "'%s' names unknown item '%s'" % [key, id])
		elif solid and it.fluid:
			_err(w, "'%s' names '%s', which is a fluid" % [key, id])


# --- readers ----------------------------------------------------------------------------------

func _err(where: String, msg: String) -> void:
	errors.append("%s: %s" % [where, msg])


static func _listed(problems: Array, f: String) -> bool:
	for p: Variant in problems:
		if str(p).begins_with(f + ".json"):
			return true
	return false


static func _obj(files: Dictionary, key: String) -> Dictionary:
	var v: Variant = files.get(key, {})
	if v is Dictionary:
		return v
	return {}


func _row(d: Dictionary, key: Variant, w: String) -> Dictionary:
	var v: Variant = d[key]
	if v is Dictionary:
		return v
	_err(w, "must be an object")
	return {}


func _keys(d: Dictionary, allowed: Array, w: String) -> void:
	for k: Variant in d:
		if not allowed.has(str(k)):
			_err(w, "unknown key '%s'" % k)


func _has(d: Dictionary, key: String, w: String, required: bool) -> bool:
	if d.has(key):
		return true
	if required:
		_err(w, "missing key '%s'" % key)
	return false


func _text(d: Dictionary, key: String, w: String, required: bool = true) -> String:
	if not _has(d, key, w, required):
		return ""
	var v: Variant = d[key]
	if v is String or v is StringName:
		return str(v)
	_err(w, "'%s' must be text" % key)
	return ""


func _name(d: Dictionary, key: String, w: String, required: bool, default: StringName = &"") -> StringName:
	if not _has(d, key, w, required):
		return default
	var v: Variant = d[key]
	if (v is String or v is StringName) and str(v) != "":
		return StringName(str(v))
	_err(w, "'%s' must be a non-empty id" % key)
	return default


func _names(d: Dictionary, key: String, w: String, required: bool) -> Array[StringName]:
	var out: Array[StringName] = []
	if not _has(d, key, w, required):
		return out
	var v: Variant = d[key]
	if not v is Array:
		_err(w, "'%s' must be a list of ids" % key)
		return out
	for e: Variant in v:
		if (e is String or e is StringName) and str(e) != "":
			out.append(StringName(str(e)))
		else:
			_err(w, "'%s' must hold only ids" % key)
	return out


func _flag(d: Dictionary, key: String, w: String, default: bool) -> bool:
	if not d.has(key):
		return default
	var v: Variant = d[key]
	if v is bool:
		return v
	_err(w, "'%s' must be true or false" % key)
	return default


func _number(d: Dictionary, key: String, w: String, required: bool, default: float, min_value: float) -> float:
	if not _has(d, key, w, required):
		return default
	var v: Variant = d[key]
	if not (v is int or v is float) or not is_finite(float(v)):
		_err(w, "'%s' must be a number" % key)
		return default
	var f: float = float(v)
	if f < min_value:
		_err(w, "'%s' must not be negative" % key if min_value == 0.0 else "'%s' must be at least %s" % [key, min_value])
		return default
	return f


func _whole(d: Dictionary, key: String, w: String, required: bool, default: int, min_value: int) -> int:
	if not _has(d, key, w, required):
		return default
	var v: Variant = d[key]
	if not Grid.is_whole(v):
		_err(w, "'%s' must be a whole number" % key)
		return default
	var n: int = int(v)
	if n < min_value:
		_err(w, "'%s' must be at least %d" % [key, min_value])
		return default
	return n


func _ticks(d: Dictionary, key: String, w: String, required: bool) -> int:
	if not _has(d, key, w, required):
		return 0
	var s: float = _number(d, key, w, true, 0.0, 0.0)
	var t: int = seconds_to_ticks(s)
	if t < 1:
		_err(w, "'%s' must be at least one tick (%s s)" % [key, 1.0 / TICKS_PER_SECOND])
		return 1
	return t


func _amounts(d: Dictionary, key: String, w: String, required: bool) -> Dictionary:
	var out: Dictionary = {}
	if not _has(d, key, w, required):
		return out
	var v: Variant = d[key]
	if not v is Dictionary:
		_err(w, "'%s' must be an object of id to count" % key)
		return out
	var dv: Dictionary = v
	for k: Variant in dv:
		var n: Variant = dv[k]
		if not Grid.is_whole(n) or int(n) < 1:
			_err(w, "'%s' %s must be a whole number of at least 1" % [key, k])
			continue
		out[StringName(str(k))] = int(n)
	return out


func _cell(d: Dictionary, key: String, w: String, required: bool) -> Vector2i:
	if not _has(d, key, w, required):
		return Vector2i.ZERO
	var c: Variant = Grid.cell_from(d[key])
	if c == null:
		_err(w, "'%s' must be two whole numbers" % key)
		return Vector2i.ZERO
	return c


func _point(d: Dictionary, key: String, w: String) -> Vector2:
	if not _has(d, key, w, true):
		return Vector2.ZERO
	var v: Variant = d[key]
	if v is Array and (v as Array).size() == 2:
		var a: Array = v
		if (a[0] is int or a[0] is float) and (a[1] is int or a[1] is float):
			return Vector2(float(a[0]), float(a[1]))
	_err(w, "'%s' must be two numbers" % key)
	return Vector2.ZERO


func _dict(d: Dictionary, key: String, w: String, required: bool) -> Dictionary:
	if not _has(d, key, w, required):
		return {}
	var v: Variant = d[key]
	if v is Dictionary:
		return v
	_err(w, "'%s' must be an object" % key)
	return {}


func _list(d: Dictionary, key: String, w: String, required: bool) -> Array:
	if not _has(d, key, w, required):
		return []
	var v: Variant = d[key]
	if v is Array:
		return v
	_err(w, "'%s' must be a list" % key)
	return []
