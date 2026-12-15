extends RefCounted
## Plain-word log lines built from events.


## "C3": column letter, then the row counted from the top.
static func cell_name(v: Vector2i) -> String:
	return "%s%d" % [char(65 + v.x), v.y + 1]


## One line for the event, or "" when the log skips it. `defs` holds each seat's class.
static func line(e: GameEvent, defs: Array[ClassDef]) -> String:
	var who: String = _name(defs, e.seat)
	match e.type:
		GameEvent.SWAPPED:
			var a: Vector2i = e.data.get("a", Vector2i.ZERO)
			var b: Vector2i = e.data.get("b", Vector2i.ZERO)
			return "%s: swap %s %s" % [who, cell_name(a), cell_name(b)]
		GameEvent.MATCHED:
			var owner: String = who if e.seat >= 0 else _name(defs, e.board) + " board"
			return "%s: %d %s" % [owner, int(e.data.get("size", 0)), Gem.name_of(int(e.data.get("colour", 0)))]
		GameEvent.CAST:
			var text: String = "%s: %s" % [who, _skill_name(defs, e.seat, int(e.data.get("slot", -1)))]
			if e.data.has("anchor"):
				var at: Vector2i = e.data["anchor"]
				text += " at " + cell_name(at)
			return text
		GameEvent.DAMAGE:
			var taken: int = int(e.data.get("amount", 0)) - int(e.data.get("absorbed", 0))
			var text: String = "%s takes %d" % [who, taken]
			if int(e.data.get("absorbed", 0)) > 0:
				text += " (Guard %d)" % int(e.data.get("absorbed", 0))
			return text
		GameEvent.GUARD:
			return "%s: Guard %d" % [who, int(e.data.get("amount", 0))]
		GameEvent.MEND:
			return "%s: Mend %d" % [who, int(e.data.get("amount", 0))]
		GameEvent.STATUS:
			if not bool(e.data.get("on", false)) or e.cause == GameEvent.CAUSE_TICK:
				return ""
			var turns: int = int(e.data.get("turns", 0))
			var label: String = str(e.data.get("name", "")).capitalize()
			return "%s: %s" % [who, label if turns <= 0 else "%s %d" % [label, turns]]
		GameEvent.BLOCKED:
			return "%s: %s blocked" % [who, _skill_by_id(defs, e.seat, StringName(str(e.data.get("skill", ""))))]
		GameEvent.REFLECTED:
			return "%s: %s reflected" % [who, _skill_by_id(defs, e.seat, StringName(str(e.data.get("skill", ""))))]
		GameEvent.FUSE_BLAST:
			var cell: Vector2i = e.data.get("cell", Vector2i.ZERO)
			return "%s: Fuse at %s blasts" % [who, cell_name(cell)]
		GameEvent.SURGE:
			return "%s: Surge" % who
		GameEvent.EXTRA_TURN:
			return "%s: Extra turn" % who
		GameEvent.RESHUFFLE:
			return "%s board reshuffles" % _name(defs, e.board if e.board >= 0 else e.seat)
		GameEvent.PASSED:
			return "%s: Pass" % who
	return ""


static func _name(defs: Array[ClassDef], seat: int) -> String:
	if seat < 0 or seat >= defs.size():
		return "Nobody"
	return defs[seat].name


static func _skill_name(defs: Array[ClassDef], seat: int, slot: int) -> String:
	if seat < 0 or seat >= defs.size():
		return "?"
	var s: SkillDef = defs[seat].skill(slot)
	return "?" if s == null else s.name


static func _skill_by_id(defs: Array[ClassDef], seat: int, id: StringName) -> String:
	if seat < 0 or seat >= defs.size():
		return "?"
	for s: SkillDef in defs[seat].skills:
		if s.id == id:
			return s.name
	return "?"
