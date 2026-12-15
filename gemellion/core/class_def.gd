class_name ClassDef
extends RefCounted
## A parsed class file (contracts section 8): numbers, Pattern, passive and the four skills.
## `ClassLoader` (task G4b) reads files and applies the class-file table (`docs/api.md` section
## 3); this class only maps the known fields to types. It never changes a value: a number that is
## not whole anywhere in the class, an `hp` that is not a number, an `affinity` or `skills` that is
## not a list and a `pattern` or `passive` that is not an object are refused, as `SkillDef` refuses
## its own. Missing keys keep their defaults. Immutable once built, shared by duels and clones.

var id: StringName = &""
var name: String = ""
var hp: int = 0
## Two affinity colours as gem ids.
var affinity: PackedInt32Array = PackedInt32Array()
## The class shape, e.g. {"kind": "column_from_bottom", "length": 3}. `Areas` reads it.
var pattern: Dictionary = {}
var passive: SkillDef = null
## Indexed by slot: engine, payoff, defence, flex.
var skills: Array[SkillDef] = []


## Null, with a push_error, when the skills do not fill the four slots exactly once each, or a
## value can't be mapped as written (see the class comment).
static func from_dict(d: Dictionary) -> ClassDef:
	var c: ClassDef = ClassDef.new()
	c.id = StringName(str(d.get("id", "")))
	var problem: String = _problem(d)
	if problem != "":
		push_error("ClassDef '%s': %s" % [c.id, problem])
		return null
	c.name = str(d.get("name", ""))
	c.hp = int(d.get("hp", 0))
	var aff: Array = d.get("affinity", [])
	for a: Variant in aff:
		var g: int = Gem.from_name(str(a))
		if not Gem.is_mana(g):
			push_error("ClassDef '%s': affinity '%s' is not a mana colour" % [c.id, str(a)])
			return null
		c.affinity.append(g)
	var pat: Variant = SkillDef.json_ints(d.get("pattern", {}))
	if typeof(pat) == TYPE_DICTIONARY:
		c.pattern = pat
	var pd: Variant = d.get("passive", null)
	if typeof(pd) == TYPE_DICTIONARY:
		c.passive = SkillDef.passive_from_dict(pd, c.id)
		if c.passive == null:
			return null
	var by_slot: Array[SkillDef] = [null, null, null, null]
	var raw: Array = d.get("skills", [])
	for v: Variant in raw:
		if typeof(v) != TYPE_DICTIONARY:
			push_error("ClassDef '%s': a skill is not an object" % c.id)
			return null
		var s: SkillDef = SkillDef.from_dict(v)
		if s == null:
			return null
		if by_slot[s.slot_index] != null:
			push_error("ClassDef '%s': two skills in slot '%s'" % [c.id, s.slot])
			return null
		by_slot[s.slot_index] = s
	for i: int in range(by_slot.size()):
		if by_slot[i] == null:
			push_error("ClassDef '%s': no skill in slot '%s'" % [c.id, SkillDef.SLOTS[i]])
			return null
	c.skills = by_slot
	return c


static func _problem(d: Dictionary) -> String:
	var frac: String = SkillDef.fraction_at(d, "")
	if frac != "":
		return "%s is not a whole number" % frac
	if d.has("hp") and not SkillDef.is_whole(d["hp"]):
		return "hp is not a whole number"
	for key: String in ["affinity", "skills"]:
		if d.has(key) and typeof(d[key]) != TYPE_ARRAY:
			return "%s is not a list" % key
	for key: String in ["pattern", "passive"]:
		if d.has(key) and typeof(d[key]) != TYPE_DICTIONARY:
			return "%s is not an object" % key
	return ""


func skill(slot_index: int) -> SkillDef:
	if slot_index < 0 or slot_index >= skills.size():
		return null
	return skills[slot_index]


func has_affinity(colour: int) -> bool:
	return affinity.has(colour)


func to_dict() -> Dictionary:
	var aff: Array = []
	for g: int in affinity:
		aff.append(Gem.name_of(g))
	var sk: Array = []
	for s: SkillDef in skills:
		sk.append(s.to_dict())
	var d: Dictionary = {"id": String(id), "name": name, "hp": hp, "affinity": aff,
		"pattern": pattern.duplicate(true), "skills": sk}
	if passive != null:
		d["passive"] = passive.to_dict()
	return d
