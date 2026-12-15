class_name Events
extends RefCounted
## The sim's event list. Modules add events while they run; `Sim.drain_events` hands them to the
## presentation layer. Every event is a Dictionary with `type` (StringName) and `tick` (int) plus
## the fields listed in docs/contracts.md section 7. Owner: scaffold.

const BUILT: StringName = &"built"
const BLUEPRINT_PLACED: StringName = &"blueprint_placed"
const BLUEPRINT_PROGRESS: StringName = &"blueprint_progress"
const REMOVED: StringName = &"removed"
const ROTATED: StringName = &"rotated"
const RECIPE_SET: StringName = &"recipe_set"
const CRAFT_QUEUED: StringName = &"craft_queued"
const CRAFT_DONE: StringName = &"craft_done"
const CRAFT_CANCELLED: StringName = &"craft_cancelled"
const MINED: StringName = &"mined"
const MINING_STOPPED: StringName = &"mining_stopped"
const MACHINE_DONE: StringName = &"machine_done"
const STAGE: StringName = &"stage"
const DAWN: StringName = &"dawn"
const DUSK: StringName = &"dusk"
const RESEARCH_STARTED: StringName = &"research_started"
const RESEARCH_DONE: StringName = &"research_done"
const METER_EMPTY: StringName = &"meter_empty"
const BLACKOUT: StringName = &"blackout"
const PACK_RECOVERED: StringName = &"pack_recovered"
const REFILLED: StringName = &"refilled"
const ATE: StringName = &"ate"
const SURVIVAL_SET: StringName = &"survival_set"
const GOAL_STEP_DONE: StringName = &"goal_step_done"
const GOAL_DONE: StringName = &"goal_done"

## Stamped onto every event added. The Sim sets it at the start of each step.
var tick: int = 0

var _list: Array[Dictionary] = []


## Appends an event of `type` with `fields`; `type` and `tick` are added and override any field of
## the same name.
func add(type: StringName, fields: Dictionary = {}) -> void:
	var e: Dictionary = fields.duplicate()
	e["type"] = type
	e["tick"] = tick
	_list.append(e)


## Every event added since the last drain, oldest first, and empties the list.
func drain() -> Array[Dictionary]:
	var out: Array[Dictionary] = _list
	_list = []
	return out


## The events not yet drained, without removing them.
func pending() -> Array[Dictionary]:
	return _list.duplicate()
