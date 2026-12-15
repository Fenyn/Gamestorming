class_name SkillDef
extends RefCounted
## One skill or a class passive, parsed from class JSON (contracts section 8). Immutable once
## built: duels share it and never clone it. Steps stay Dictionaries in JSON form (String
## values, whole numbers as ints); the step and rider keys are listed in `docs/api.md`.
## `from_dict` maps types and never changes a value: it refuses (null, push_error) a number that
## is not whole anywhere in the skill, a cooldown or cost that is not a number, an unknown cost
## colour, slot, anchor or trigger, and steps that are not a list of objects. A missing key keeps
## its default. Unknown keys, missing keys and every step rule are `ClassLoader.validate`'s
## (`docs/api.md` section 3).

## Fixed slot order (design rule 2). A command's `slot` is an index into this.
const SLOTS: Array[StringName] = [&"engine", &"payoff", &"defence", &"flex"]
const SLOT_PASSIVE: StringName = &"passive"

const ANCHOR_NONE: StringName = &"none"
const ANCHOR_ENEMY_CELL: StringName = &"enemy_cell"
const ANCHOR_OWN_CELL: StringName = &"own_cell"
const ANCHORS: Array[StringName] = [ANCHOR_NONE, ANCHOR_ENEMY_CELL, ANCHOR_OWN_CELL]

const TRIGGER_SURGE: StringName = &"surge"
const TRIGGERS: Array[StringName] = [TRIGGER_SURGE]

## Step aim values, as they appear in JSON. Board verbs use `board`, seat verbs use `target`.
const AIM_OWN: String = "own"
const AIM_SELF: String = "self"
const AIM_ENEMY: String = "enemy"

## The verb id M8 looks for in a passive.
const VERB_EXTRA_TURN: String = "extra_turn"

var id: StringName = &""
var name: String = ""
var slot: StringName = &""
## 0..3 by `SLOTS`; -1 for a passive.
var slot_index: int = -1
var text: String = ""
## Cost by `Gem.mana_index`: red, blue, green, yellow.
var cost: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## E5: own runs the skill stays shut after the run it was cast in. 0 for none.
var cooldown: int = 0
var anchor: StringName = ANCHOR_NONE
var steps: Array[Dictionary] = []
## Passives only: what fires it. Empty for a skill.
var trigger: StringName = &""
## E9: some step is aimed at the enemy seat or the enemy board, so Ward and Riposte catch it.
## Always false for a passive, because a passive is not a skill.
var hostile: bool = false


## Parses one entry of a class's `skills` list. Null, with a push_error, when the slot is unknown
## or a value can't be mapped as written (see the class comment).
static func from_dict(d: Dictionary) -> SkillDef:
	var s: SkillDef = SkillDef.new()
	s.id = StringName(str(d.get("id", "")))
	var problem: String = _skill_problem(d)
	if problem != "":
		push_error("SkillDef.from_dict: '%s' %s" % [s.id, problem])
		return null
	s.name = str(d.get("name", ""))
	s.slot = StringName(str(d.get("slot", "")))
	s.slot_index = SLOTS.find(s.slot)
	if s.slot_index < 0:
		push_error("SkillDef.from_dict: '%s' has unknown slot '%s'" % [s.id, s.slot])
		return null
	s.text = str(d.get("text", ""))
	s.cost = cost_from_dict(d.get("cost", {}))
	s.cooldown = int(d.get("cooldown", 0))
	s.anchor = StringName(str(d.get("anchor", String(ANCHOR_NONE))))
	s.steps = steps_from_array(d.get("steps", []))
	s.hostile = any_step_aims_enemy(s.steps)
	return s


## Parses a class's `passive`. Its id is `<class id>_passive` unless the JSON gives one. Null,
## with a push_error, when a value can't be mapped as written (see the class comment).
static func passive_from_dict(d: Dictionary, class_id: StringName) -> SkillDef:
	var s: SkillDef = SkillDef.new()
	s.id = StringName(str(d.get("id", String(class_id) + "_passive")))
	var problem: String = _passive_problem(d)
	if problem != "":
		push_error("SkillDef.passive_from_dict: '%s' %s" % [s.id, problem])
		return null
	s.name = str(d.get("name", ""))
	s.slot = SLOT_PASSIVE
	s.slot_index = -1
	s.text = str(d.get("text", ""))
	s.trigger = StringName(str(d.get("trigger", "")))
	s.steps = steps_from_array(d.get("steps", []))
	s.hostile = false
	return s


func is_passive() -> bool:
	return slot == SLOT_PASSIVE


func needs_anchor() -> bool:
	return anchor != ANCHOR_NONE


## M8 and design rule 9: some step grants an Extra turn. A passive with one can't fire on the turn
## right after a turn in which it fired; other passives can.
func grants_extra_turn() -> bool:
	for st: Dictionary in steps:
		if str(st.get("verb", "")) == VERB_EXTRA_TURN:
			return true
	return false


func to_dict() -> Dictionary:
	var d: Dictionary = {"id": String(id), "name": name, "text": text, "steps": steps.duplicate(true)}
	if is_passive():
		d["trigger"] = String(trigger)
		return d
	d["slot"] = String(slot)
	d["cost"] = cost_to_dict(cost)
	d["cooldown"] = cooldown
	d["anchor"] = String(anchor)
	return d


## E9: a step is hostile when its `board` or `target` is "enemy".
static func step_aims_enemy(step: Dictionary) -> bool:
	return str(step.get("board", "")) == AIM_ENEMY or str(step.get("target", "")) == AIM_ENEMY


static func any_step_aims_enemy(list: Array[Dictionary]) -> bool:
	for st: Dictionary in list:
		if step_aims_enemy(st):
			return true
	return false


## {"green": 6, "red": 4} -> [4, 0, 6, 0]. An unknown colour is a push_error and counts nothing.
static func cost_from_dict(v: Variant) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
	if typeof(v) != TYPE_DICTIONARY:
		return out
	var d: Dictionary = v
	for k: Variant in d.keys():
		var colour: int = Gem.from_name(str(k))
		var i: int = Gem.mana_index(colour)
		if i < 0:
			push_error("SkillDef: cost colour '%s' is not a mana colour" % str(k))
			continue
		out[i] = int(d[k])
	return out


static func cost_to_dict(c: PackedInt32Array) -> Dictionary:
	var d: Dictionary = {}
	for i: int in range(c.size()):
		if c[i] != 0:
			d[Gem.name_of(Gem.from_mana_index(i))] = c[i]
	return d


static func steps_from_array(v: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if typeof(v) != TYPE_ARRAY:
		return out
	var a: Array = v
	for x: Variant in a:
		if typeof(x) != TYPE_DICTIONARY:
			push_error("SkillDef: a step is not an object")
			continue
		var step: Dictionary = json_ints(x)
		out.append(step)
	return out


## True for an int, or a float with no fraction (JSON writes every number as a float). False for
## anything else, a String or a bool included.
static func is_whole(v: Variant) -> bool:
	if typeof(v) == TYPE_INT:
		return true
	if typeof(v) == TYPE_FLOAT:
		var f: float = v
		return f == floorf(f)
	return false


## The path of the first number in `v` that is not whole, for example `steps[0].amount`, or ""
## when every number is whole. Lists are walked in order and objects in sorted key order.
static func fraction_at(v: Variant, path: String) -> String:
	match typeof(v):
		TYPE_FLOAT:
			var f: float = v
			if f != floorf(f):
				return path if path != "" else "value"
		TYPE_ARRAY:
			var a: Array = v
			for i: int in range(a.size()):
				var at_i: String = fraction_at(a[i], "%s[%d]" % [path, i])
				if at_i != "":
					return at_i
		TYPE_DICTIONARY:
			var src: Dictionary = v
			var keys: Array = src.keys()
			keys.sort()
			for k: Variant in keys:
				var key: String = str(k)
				var at_k: String = fraction_at(src[k], key if path == "" else path + "." + key)
				if at_k != "":
					return at_k
	return ""


static func _skill_problem(d: Dictionary) -> String:
	var frac: String = fraction_at(d, "")
	if frac != "":
		return "has %s, which is not a whole number" % frac
	if d.has("cooldown") and not is_whole(d["cooldown"]):
		return "has a cooldown that is not a whole number"
	if d.has("cost"):
		if typeof(d["cost"]) != TYPE_DICTIONARY:
			return "has a cost that is not an object"
		var cost: Dictionary = d["cost"]
		for k: Variant in cost.keys():
			if Gem.mana_index(Gem.from_name(str(k))) < 0:
				return "has cost colour '%s', which is not a mana colour" % str(k)
			if not is_whole(cost[k]):
				return "has a '%s' cost that is not a whole number" % str(k)
	if d.has("anchor") and not ANCHORS.has(StringName(str(d["anchor"]))):
		return "has unknown anchor '%s'" % str(d["anchor"])
	return _steps_problem(d)


static func _passive_problem(d: Dictionary) -> String:
	var frac: String = fraction_at(d, "")
	if frac != "":
		return "has %s, which is not a whole number" % frac
	if d.has("trigger") and not TRIGGERS.has(StringName(str(d["trigger"]))):
		return "has unknown trigger '%s'" % str(d["trigger"])
	return _steps_problem(d)


static func _steps_problem(d: Dictionary) -> String:
	if not d.has("steps"):
		return ""
	if typeof(d["steps"]) != TYPE_ARRAY:
		return "has steps that are not a list"
	var raw: Array = d["steps"]
	for x: Variant in raw:
		if typeof(x) != TYPE_DICTIONARY:
			return "has a step that is not an object"
	return ""


## A deep copy of JSON data with every whole-number float turned into an int.
static func json_ints(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			var f: float = v
			if f == floorf(f):
				return int(f)
			return f
		TYPE_ARRAY:
			var out: Array = []
			for x: Variant in v:
				out.append(json_ints(x))
			return out
		TYPE_DICTIONARY:
			var src: Dictionary = v
			var out: Dictionary = {}
			for k: Variant in src.keys():
				out[k] = json_ints(src[k])
			return out
	return v
