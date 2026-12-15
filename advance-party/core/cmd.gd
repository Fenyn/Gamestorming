class_name Cmd
extends RefCounted
## Builders for the commands `Sim.apply` takes, and the error codes it answers with. Presentation
## code builds commands here rather than by hand. Fields are listed in docs/contracts.md section 6.
## Owner: scaffold.

const PLACE: StringName = &"place"
const REMOVE: StringName = &"remove"
const ROTATE: StringName = &"rotate"
const SET_RECIPE: StringName = &"set_recipe"
const PUT: StringName = &"put"
const TAKE: StringName = &"take"
const CONTRIBUTE: StringName = &"contribute"
const MINE: StringName = &"mine"
const MINE_STOP: StringName = &"mine_stop"
const CRAFT: StringName = &"craft"
const CANCEL_CRAFT: StringName = &"cancel_craft"
const RESEARCH: StringName = &"research"
const REFILL: StringName = &"refill"
const EAT: StringName = &"eat"
const SET_SURVIVAL: StringName = &"set_survival"
const SET_PACK_POSITION: StringName = &"set_pack_position"
const RECOVER_PACK: StringName = &"recover_pack"

const TYPES: Array[StringName] = [PLACE, REMOVE, ROTATE, SET_RECIPE, PUT, TAKE, CONTRIBUTE, MINE, MINE_STOP,
	CRAFT, CANCEL_CRAFT, RESEARCH, REFILL, EAT, SET_SURVIVAL, SET_PACK_POSITION, RECOVER_PACK]

const NO_ERROR: StringName = &""
const BAD_COMMAND: StringName = &"bad_command"
const UNKNOWN_COMMAND: StringName = &"unknown_command"
const BAD_FIELD: StringName = &"bad_field"
const UNKNOWN_DEF: StringName = &"unknown_def"
const UNKNOWN_RECIPE: StringName = &"unknown_recipe"
const UNKNOWN_TECH: StringName = &"unknown_tech"
const UNKNOWN_ENTITY: StringName = &"unknown_entity"
const UNKNOWN_ITEM: StringName = &"unknown_item"
const UNKNOWN_PACK: StringName = &"unknown_pack"
const LOCKED: StringName = &"locked"
const NEEDS_STAGE: StringName = &"needs_stage"
const FIXED: StringName = &"fixed"
const BAD_ROTATION: StringName = &"bad_rotation"
const OUTSIDE_AREA: StringName = &"outside_area"
const BLOCKED: StringName = &"blocked"
const NEEDS_DEPOSIT: StringName = &"needs_deposit"
const FLUID_MIX: StringName = &"fluid_mix"
const BACKPACK_FULL: StringName = &"backpack_full"
const NOT_BUILT: StringName = &"not_built"
const NO_RECIPE_CHOICE: StringName = &"no_recipe_choice"
const WRONG_MACHINE: StringName = &"wrong_machine"
const BAD_COUNT: StringName = &"bad_count"
const MISSING_ITEMS: StringName = &"missing_items"
const NOT_ACCEPTED: StringName = &"not_accepted"
const NOTHING_TO_TAKE: StringName = &"nothing_to_take"
const NOT_BLUEPRINT: StringName = &"not_blueprint"
const NOTHING_NEEDED: StringName = &"nothing_needed"
const NO_DEPOSIT: StringName = &"no_deposit"
const NOT_HAND_RECIPE: StringName = &"not_hand_recipe"
const BAD_INDEX: StringName = &"bad_index"
const NOT_IN_BUILD: StringName = &"not_in_build"
const ALREADY_DONE: StringName = &"already_done"
const NEEDS_PREREQ: StringName = &"needs_prereq"
const NOTHING_TO_REFILL: StringName = &"nothing_to_refill"
const LANDER_EMPTY: StringName = &"lander_empty"
const NO_RATION: StringName = &"no_ration"
const FOOD_FULL: StringName = &"food_full"
const METER_OFF: StringName = &"meter_off"


static func place(def: StringName, origin: Vector2i, rotation: int) -> Dictionary:
	return {"type": PLACE, "def": def, "origin": origin, "rotation": rotation}


static func remove(id: int) -> Dictionary:
	return {"type": REMOVE, "id": id}


static func rotate(id: int) -> Dictionary:
	return {"type": ROTATE, "id": id}


static func set_recipe(id: int, recipe: StringName) -> Dictionary:
	return {"type": SET_RECIPE, "id": id, "recipe": recipe}


static func put(id: int, item: StringName, count: int) -> Dictionary:
	return {"type": PUT, "id": id, "item": item, "count": count}


static func take(id: int, item: StringName, count: int) -> Dictionary:
	return {"type": TAKE, "id": id, "item": item, "count": count}


static func contribute(id: int) -> Dictionary:
	return {"type": CONTRIBUTE, "id": id}


static func mine(cell: Vector2i) -> Dictionary:
	return {"type": MINE, "cell": cell}


static func mine_stop() -> Dictionary:
	return {"type": MINE_STOP}


static func craft(recipe: StringName, count: int) -> Dictionary:
	return {"type": CRAFT, "recipe": recipe, "count": count}


static func cancel_craft(index: int) -> Dictionary:
	return {"type": CANCEL_CRAFT, "index": index}


## `tech` &"" stops research.
static func research(tech: StringName) -> Dictionary:
	return {"type": RESEARCH, "tech": tech}


static func refill() -> Dictionary:
	return {"type": REFILL}


static func eat() -> Dictionary:
	return {"type": EAT}


static func set_survival(air: bool, water: bool, food: bool) -> Dictionary:
	return {"type": SET_SURVIVAL, "air": air, "water": water, "food": food}


## `position` is stored as given and handed back by `Sim.dropped_packs`. Use JSON-safe values,
## such as [x, y, z].
static func set_pack_position(pack: int, position: Array) -> Dictionary:
	return {"type": SET_PACK_POSITION, "pack": pack, "position": position}


static func recover_pack(pack: int) -> Dictionary:
	return {"type": RECOVER_PACK, "pack": pack}
