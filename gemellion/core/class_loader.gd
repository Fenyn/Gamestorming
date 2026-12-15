class_name ClassLoader
extends RefCounted
## Reads `data/classes/<id>.json` into a `ClassDef` (contracts section 8). Owner: task G4b.
## Static only. `validate` implements the class-file table in `docs/api.md` section 3 and nothing
## else: required and optional keys for a class, Pattern, passive, skill, cost, step, area and
## rider; the keys each verb's step must have and the ones it refuses; the anchor rule; whole
## numbers only (1.5 is refused, never truncated; `SkillDef.is_whole` and `SkillDef.fraction_at`
## help); unknown keys refused at every level; R1 and the rider fit rules. A rule that is not in
## that table is not a reason to refuse a file. `ClassDef.from_dict` only maps types and refuses
## values it would have to change; it does not replace this check.

## The owner flips this when its own tests pass; tests in other modules that call this one pend
## until then.
const IMPLEMENTED: bool = true

const DIR: String = "res://data/classes/"

const MANA_NAMES: Array[String] = ["red", "blue", "green", "yellow"]
const GEM_NAMES: Array[String] = ["red", "blue", "green", "yellow", "skull"]
const MARK_NAMES: Array[String] = ["stone", "lock", "fuse", "fog"]
const SLOT_NAMES: Array[String] = ["engine", "payoff", "defence", "flex"]
const ANCHOR_NAMES: Array[String] = ["none", "enemy_cell", "own_cell"]
const RESERVED_SKILL_IDS: Array[String] = ["swap", "passive", "tick"]
const BOARDS: Array[String] = ["own", "enemy"]
const CONVERT_TO: Array[String] = ["stone", "lock", "fuse", "skull"]
const ADDS_NAMES: Array[String] = ["amount", "cells", "turns"]
const ANCHORED_KINDS: Array[String] = ["pattern", "cell", "row", "column"]

const CLASS_REQUIRED: Array[String] = ["id", "name", "hp", "affinity", "pattern", "passive", "skills"]
const PASSIVE_REQUIRED: Array[String] = ["trigger", "text", "steps"]
const PASSIVE_OPTIONAL: Array[String] = ["id", "name"]
const SKILL_REQUIRED: Array[String] = ["id", "name", "slot", "text", "cost", "cooldown", "anchor", "steps"]

## Pattern kind -> required keys. A Pattern has no optional keys.
const PATTERN_ROWS: Dictionary = {
	"column_from_bottom": ["kind", "length"],
	"row": ["kind"],
}

## Area kind -> [required keys, optional keys].
const AREA_ROWS: Dictionary = {
	"pattern": [["kind"], ["colour"]],
	"cell": [["kind"], ["colour"]],
	"row": [["kind"], ["colour"]],
	"column": [["kind"], ["colour"]],
	"colour": [["kind", "colour"], []],
	"mark": [["kind", "mark"], []],
}

## Verb -> [required keys, optional keys], both without `verb` itself.
const STEP_ROWS: Dictionary = {
	"convert": [["board", "area", "to"], ["turns", "riders"]],
	"harvest": [["board", "area"], ["riders"]],
	"shatter": [["board", "area"], ["riders"]],
	"strike": [["target", "amount"], ["riders"]],
	"guard": [["target", "amount"], ["riders"]],
	"riposte": [["target", "turns"], ["riders"]],
	"daze": [["target"], ["turns", "riders"]],
	"extra_turn": [["target"], ["riders"]],
	"reset_thaw": [["board"], ["riders"]],
}

## Rider kind -> required keys. A rider has no optional keys.
const RIDER_ROWS: Dictionary = {
	"per_held": ["kind", "colour", "per", "amount", "adds"],
	"hold": ["kind", "colour", "amount"],
	"each": ["kind", "amount", "adds"],
}


## The class with this id, or null with a push_error naming the file and the first problem. Also
## refuses a file whose `id` is not its file name, and a file that is not a JSON object.
static func load_class(id: StringName) -> ClassDef:
	var path: String = DIR + String(id) + ".json"
	if not FileAccess.file_exists(path):
		push_error("ClassLoader: %s does not exist" % path)
		return null
	var json: JSON = JSON.new()
	var code: int = json.parse(FileAccess.get_file_as_string(path))
	if code != OK:
		push_error("ClassLoader: %s is not valid JSON (line %d: %s)" % [path, json.get_error_line(), json.get_error_message()])
		return null
	if typeof(json.data) != TYPE_DICTIONARY:
		push_error("ClassLoader: %s is not a JSON object" % path)
		return null
	var d: Dictionary = json.data
	var problem: String = validate(d)
	if problem != "":
		push_error("ClassLoader: %s: %s" % [path, problem])
		return null
	if str(d["id"]) != String(id):
		push_error("ClassLoader: %s: id: '%s' is not the file name '%s'" % [path, str(d["id"]), String(id)])
		return null
	return ClassDef.from_dict(d)


## "" when `d` is a valid class object by the table in `docs/api.md` section 3, otherwise the
## first problem as "<path>: <what>", where path names the field the way the file nests it, for
## example `skills[1].steps[0].riders[0].per`. Never push_errors, so a test can read the message.
static func validate(d: Dictionary) -> String:
	var e: String = _keys(d, "", CLASS_REQUIRED, [])
	if e != "":
		return e
	e = _text(d["id"], "id")
	if e == "":
		e = _text(d["name"], "name")
	if e == "":
		e = _whole(d["hp"], "hp", 1)
	if e == "":
		e = _affinity(d["affinity"])
	if e == "":
		e = _pattern(d["pattern"])
	if e != "":
		return e
	var pattern: Dictionary = d["pattern"]
	var pkind: String = str(pattern["kind"])
	e = _passive(d["passive"], pkind)
	if e != "":
		return e
	return _skills(d, pkind)


## Every class id with a file in `DIR`, sorted.
static func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for f: String in DirAccess.get_files_at(DIR):
		if f.ends_with(".json"):
			out.append(StringName(f.get_basename()))
	out.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return out


# --- helpers ------------------------------------------------------------------------------------

static func _p(base: String, key: String) -> String:
	if base == "":
		return key
	return base + "." + key


static func _err(path: String, what: String) -> String:
	return "%s: %s" % [path, what]


## Unknown keys first, then missing required keys. `v` must be an object.
static func _keys(v: Variant, path: String, required: Array, optional: Array) -> String:
	if typeof(v) != TYPE_DICTIONARY:
		return _err(path, "must be an object")
	var d: Dictionary = v
	for k: Variant in d.keys():
		var key: String = str(k)
		if not required.has(key) and not optional.has(key):
			return _err(_p(path, key), "unknown key")
	for k: Variant in required:
		if not d.has(k):
			return _err(_p(path, str(k)), "required key is missing")
	return ""


static func _text(v: Variant, path: String) -> String:
	if typeof(v) != TYPE_STRING or str(v) == "":
		return _err(path, "must be a non-empty string")
	return ""


static func _whole(v: Variant, path: String, min_value: int) -> String:
	if not SkillDef.is_whole(v):
		return _err(path, "must be a whole number")
	var n: int = int(v)
	if n < min_value:
		return _err(path, "must be %d or more" % min_value)
	return ""


static func _name_in(v: Variant, path: String, allowed: Array) -> String:
	if typeof(v) != TYPE_STRING or not allowed.has(str(v)):
		return _err(path, "must be one of %s" % ", ".join(allowed))
	return ""


static func _list(v: Variant, path: String) -> String:
	if typeof(v) != TYPE_ARRAY:
		return _err(path, "must be a list")
	return ""


# --- class, Pattern, passive ----------------------------------------------------------------------

static func _affinity(v: Variant) -> String:
	var e: String = _list(v, "affinity")
	if e != "":
		return e
	var a: Array = v
	if a.size() != 2:
		return _err("affinity", "must hold exactly two colours")
	for i: int in range(2):
		e = _name_in(a[i], "affinity[%d]" % i, MANA_NAMES)
		if e != "":
			return e
	if str(a[0]) == str(a[1]):
		return _err("affinity[1]", "must differ from affinity[0]")
	return ""


static func _pattern(v: Variant) -> String:
	if typeof(v) != TYPE_DICTIONARY:
		return _err("pattern", "must be an object")
	var d: Dictionary = v
	if not d.has("kind"):
		return _err("pattern.kind", "required key is missing")
	var e: String = _name_in(d["kind"], "pattern.kind", PATTERN_ROWS.keys())
	if e != "":
		return e
	var required: Array = PATTERN_ROWS[str(d["kind"])]
	e = _keys(d, "pattern", required, [])
	if e != "":
		return e
	if d.has("length"):
		return _whole(d["length"], "pattern.length", 1)
	return ""


static func _passive(v: Variant, pkind: String) -> String:
	var e: String = _keys(v, "passive", PASSIVE_REQUIRED, PASSIVE_OPTIONAL)
	if e != "":
		return e
	var d: Dictionary = v
	e = _name_in(d["trigger"], "passive.trigger", SkillDef.TRIGGERS)
	if e == "":
		e = _text(d["text"], "passive.text")
	if e == "" and d.has("id"):
		e = _text(d["id"], "passive.id")
	if e == "" and d.has("name"):
		e = _text(d["name"], "passive.name")
	if e != "":
		return e
	e = _steps(d["steps"], "passive.steps", pkind)
	if e != "":
		return e
	var steps: Array = d["steps"]
	for i: int in range(steps.size()):
		var st: Dictionary = steps[i]
		if _anchored(st):
			return _err("passive.steps[%d].area" % i, "a passive never asks for a target, so no step may have an anchored area")
	return ""


# --- skills ---------------------------------------------------------------------------------------

static func _skills(d: Dictionary, pkind: String) -> String:
	var e: String = _list(d["skills"], "skills")
	if e != "":
		return e
	var list: Array = d["skills"]
	if list.size() != 4:
		return _err("skills", "must hold exactly four skills")
	var passive: Dictionary = d["passive"]
	var seen_ids: Array[String] = [str(passive.get("id", str(d["id"]) + "_passive"))]
	var seen_slots: Array[String] = []
	for i: int in range(4):
		var path: String = "skills[%d]" % i
		e = _skill(list[i], path, pkind)
		if e != "":
			return e
		var s: Dictionary = list[i]
		var sid: String = str(s["id"])
		if seen_ids.has(sid):
			return _err(path + ".id", "'%s' is already used by the passive or an earlier skill" % sid)
		seen_ids.append(sid)
		var slot: String = str(s["slot"])
		if seen_slots.has(slot):
			return _err(path + ".slot", "'%s' is already taken by an earlier skill" % slot)
		seen_slots.append(slot)
	return ""


static func _skill(v: Variant, path: String, pkind: String) -> String:
	var e: String = _keys(v, path, SKILL_REQUIRED, [])
	if e != "":
		return e
	var s: Dictionary = v
	e = _text(s["id"], path + ".id")
	if e == "" and RESERVED_SKILL_IDS.has(str(s["id"])):
		e = _err(path + ".id", "'%s' is an event cause and can't be a skill id" % str(s["id"]))
	if e == "":
		e = _text(s["name"], path + ".name")
	if e == "":
		e = _name_in(s["slot"], path + ".slot", SLOT_NAMES)
	if e == "":
		e = _text(s["text"], path + ".text")
	if e == "":
		e = _cost(s["cost"], path + ".cost")
	if e == "":
		e = _whole(s["cooldown"], path + ".cooldown", 0)
	if e == "":
		e = _name_in(s["anchor"], path + ".anchor", ANCHOR_NAMES)
	if e == "":
		e = _steps(s["steps"], path + ".steps", pkind)
	if e != "":
		return e
	return _anchor_rule(s, path)


static func _cost(v: Variant, path: String) -> String:
	if typeof(v) != TYPE_DICTIONARY:
		return _err(path, "must be an object")
	var d: Dictionary = v
	if d.is_empty():
		return _err(path, "must name at least one mana colour")
	for k: Variant in d.keys():
		var key: String = str(k)
		if not MANA_NAMES.has(key):
			return _err(_p(path, key), "is not a mana colour")
		var e: String = _whole(d[k], _p(path, key), 1)
		if e != "":
			return e
	return ""


static func _anchored(step: Dictionary) -> bool:
	var a: Variant = step.get("area", null)
	if typeof(a) != TYPE_DICTIONARY:
		return false
	var area: Dictionary = a
	return ANCHORED_KINDS.has(str(area.get("kind", "")))


static func _anchor_rule(s: Dictionary, path: String) -> String:
	var anchor: String = str(s["anchor"])
	var first: Dictionary = {}
	var steps: Array = s["steps"]
	for st: Variant in steps:
		var step: Dictionary = st
		if _anchored(step):
			first = step
			break
	if anchor == "none":
		if not first.is_empty():
			return _err(path + ".anchor", "is none but a step has an anchored area")
		return ""
	if first.is_empty():
		return _err(path + ".anchor", "is %s but no step has an anchored area" % anchor)
	var want: String = "enemy" if anchor == "enemy_cell" else "own"
	if str(first.get("board", "")) != want:
		return _err(path + ".anchor", "is %s but the first anchored step's board is not %s" % [anchor, want])
	return ""


# --- steps, areas, riders ---------------------------------------------------------------------------

static func _steps(v: Variant, path: String, pkind: String) -> String:
	var e: String = _list(v, path)
	if e != "":
		return e
	var list: Array = v
	if list.is_empty():
		return _err(path, "must hold at least one step")
	var earlier_area: bool = false
	for i: int in range(list.size()):
		e = _step(list[i], "%s[%d]" % [path, i], pkind, earlier_area)
		if e != "":
			return e
		var st: Dictionary = list[i]
		if st.has("area"):
			earlier_area = true
	return ""


static func _step(v: Variant, path: String, pkind: String, earlier_area: bool) -> String:
	if typeof(v) != TYPE_DICTIONARY:
		return _err(path, "must be an object")
	var d: Dictionary = v
	if not d.has("verb"):
		return _err(path + ".verb", "required key is missing")
	var verb: String = str(d["verb"])
	if typeof(d["verb"]) != TYPE_STRING or not VerbRegistry.has_verb(StringName(verb)):
		return _err(path + ".verb", "unknown verb")
	if not STEP_ROWS.has(verb):
		return _err(path + ".verb", "'%s' has no class-file row yet" % verb)
	var row: Array = STEP_ROWS[verb]
	var required: Array = ["verb"]
	required.append_array(row[0])
	var optional: Array = row[1]
	var e: String = _keys(d, path, required, optional)
	if e != "":
		return e
	e = _verb_values(verb, d, path)
	if e != "":
		return e
	if d.has("riders"):
		return _riders(d["riders"], path + ".riders", d, pkind, earlier_area)
	return ""


static func _verb_values(verb: String, d: Dictionary, path: String) -> String:
	var e: String = ""
	match verb:
		"convert":
			e = _name_in(d["board"], path + ".board", BOARDS)
			if e == "":
				e = _area(d["area"], path + ".area")
			if e == "":
				e = _name_in(d["to"], path + ".to", CONVERT_TO)
			if e != "":
				return e
			var to: String = str(d["to"])
			if to == "skull" and d.has("turns"):
				return _err(path + ".turns", "a Skull has no count")
			if to == "fuse" and not d.has("turns"):
				return _err(path + ".turns", "required key is missing for a Fuse")
			if d.has("turns"):
				return _whole(d["turns"], path + ".turns", 1)
		"harvest":
			e = _name_in(d["board"], path + ".board", ["own"])
			if e == "":
				e = _area(d["area"], path + ".area")
		"shatter":
			e = _name_in(d["board"], path + ".board", ["enemy"])
			if e == "":
				e = _area(d["area"], path + ".area")
		"strike":
			e = _name_in(d["target"], path + ".target", ["enemy"])
			if e == "":
				e = _whole(d["amount"], path + ".amount", 0)
		"guard":
			e = _name_in(d["target"], path + ".target", ["self"])
			if e == "":
				e = _whole(d["amount"], path + ".amount", 0)
		"riposte":
			e = _name_in(d["target"], path + ".target", ["self"])
			if e == "":
				e = _whole(d["turns"], path + ".turns", 1)
		"daze":
			e = _name_in(d["target"], path + ".target", ["enemy"])
			if e == "" and d.has("turns"):
				e = _whole(d["turns"], path + ".turns", 1)
		"extra_turn":
			e = _name_in(d["target"], path + ".target", ["self"])
		"reset_thaw":
			e = _name_in(d["board"], path + ".board", BOARDS)
	return e


static func _area(v: Variant, path: String) -> String:
	if typeof(v) != TYPE_DICTIONARY:
		return _err(path, "must be an object")
	var d: Dictionary = v
	if not d.has("kind"):
		return _err(path + ".kind", "required key is missing")
	var e: String = _name_in(d["kind"], path + ".kind", AREA_ROWS.keys())
	if e != "":
		return e
	var row: Array = AREA_ROWS[str(d["kind"])]
	e = _keys(d, path, row[0], row[1])
	if e != "":
		return e
	if d.has("colour"):
		e = _name_in(d["colour"], path + ".colour", GEM_NAMES)
	if e == "" and d.has("mark"):
		e = _name_in(d["mark"], path + ".mark", MARK_NAMES)
	return e


static func _riders(v: Variant, path: String, step: Dictionary, pkind: String, earlier_area: bool) -> String:
	var e: String = _list(v, path)
	if e != "":
		return e
	var list: Array = v
	for i: int in range(list.size()):
		e = _rider(list[i], "%s[%d]" % [path, i], step, pkind, earlier_area)
		if e != "":
			return e
	return ""


static func _rider(v: Variant, path: String, step: Dictionary, pkind: String, earlier_area: bool) -> String:
	if typeof(v) != TYPE_DICTIONARY:
		return _err(path, "must be an object")
	var d: Dictionary = v
	if not d.has("kind"):
		return _err(path + ".kind", "required key is missing")
	var e: String = _name_in(d["kind"], path + ".kind", RIDER_ROWS.keys())
	if e != "":
		return e
	var kind: String = str(d["kind"])
	e = _keys(d, path, RIDER_ROWS[kind], [])
	if e != "":
		return e
	if d.has("colour"):
		e = _name_in(d["colour"], path + ".colour", MANA_NAMES)
	if e == "" and d.has("per"):
		e = _whole(d["per"], path + ".per", 1)
	if e == "":
		e = _whole(d["amount"], path + ".amount", 1) if d.has("amount") else ""
	if e != "":
		return e
	if kind == "each" and not earlier_area:
		return _err(path + ".kind", "each needs an earlier step with an area")
	if d.has("adds"):
		return _adds(str(d["adds"]) if typeof(d["adds"]) == TYPE_STRING else "", path + ".adds", step, pkind)
	return ""


## Does the field a rider adds to fit the step (docs/api.md 3.4)?
static func _adds(adds: String, path: String, step: Dictionary, pkind: String) -> String:
	if not ADDS_NAMES.has(adds):
		return _err(path, "must be one of %s" % ", ".join(ADDS_NAMES))
	var verb: String = str(step["verb"])
	match adds:
		"amount":
			if verb != "strike" and verb != "guard":
				return _err(path, "'amount' fits only a strike or a guard step")
		"cells":
			var area: Dictionary = {}
			if typeof(step.get("area", null)) == TYPE_DICTIONARY:
				area = step["area"]
			if str(area.get("kind", "")) != "pattern" or pkind != "column_from_bottom":
				return _err(path, "'cells' fits only a pattern area on a column-from-bottom Pattern")
		"turns":
			var fits: bool = verb == "riposte" or verb == "daze"
			if verb == "convert":
				fits = str(step["to"]) != "skull"
			if not fits:
				return _err(path, "'turns' fits only riposte, daze, or a convert to stone, lock or fuse")
			if not step.has("turns"):
				return _err(path, "'turns' needs the step to write turns itself (R1)")
	return ""
