extends RefCounted
## The event feed's rows. One command's events become one row for the seat that acted and, when
## anything changed for the other seat, one row for that seat. A row is
## {"seat": int, "name": String, "tokens": Array}; a token is
## {"kind": StringName, "icon": Texture2D or null, "text": String, "value": int}: an icon with a
## signed number (mana, HP, Guard, marks, skulls made), the cast skill's icon and name, a status
## icon, or a word (Extra turn, Surge, Pass). Damage shows on the row of the seat that lost the HP;
## the actor's row carries a bare skull when its skulls did it, since the number is on the other row.
## A gain the cap cut to nothing shows as +0.

const Pal = preload("res://scripts/ui/pal.gd")
const Hovers = preload("res://scripts/duel/hovers.gd")

const SKILL: StringName = &"skill"
const GEM: StringName = &"gem"
const SKULLS: StringName = &"skulls"
const CONVERTED: StringName = &"converted"
const HP: StringName = &"hp"
const GUARD: StringName = &"guard"
const MARK: StringName = &"mark"
const STATUS: StringName = &"status"
const WORD: StringName = &"word"

const ICON_HEART: String = "res://assets/icons/ui/heart.png"
const ICON_GUARD: String = "res://assets/icons/skills/bulwark.png"
const STATUS_ICONS: Dictionary = {
	&"daze": "res://assets/icons/ui/daze.png",
	&"riposte": "res://assets/icons/skills/riposte.png",
	&"ward": "res://assets/icons/ui/ward.png",
	&"hex": "res://assets/marks/hex.png",
}
const WORD_SURGE: String = "Surge"
const WORD_PASS: String = "Pass"


## What changed for one seat during one command.
class Tally extends RefCounted:
	var mana: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
	## A colour that had a mana event, even one the cap cut to 0 (ruling E1a).
	var mana_seen: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
	var skulls: int = 0
	var hp: int = 0
	var absorbed: int = 0
	var guard_set: int = -1
	var marks: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0])
	var skull_converts: int = 0
	var statuses: Array[StringName] = []
	var surge: bool = false
	var extra_turn: bool = false


## The rows for the events of one command, actor first. Empty when no seat acted (the duel's setup).
static func rows_for(events: Array[GameEvent], defs: Array[ClassDef]) -> Array[Dictionary]:
	var actor: int = -1
	for e: GameEvent in events:
		if e.type == GameEvent.SWAPPED or e.type == GameEvent.CAST or e.type == GameEvent.PASSED:
			actor = e.seat
			break
	if actor < 0 or actor > 1:
		return []
	var tally: Array[Tally] = [Tally.new(), Tally.new()]
	var lead: Array[Dictionary] = []
	for e: GameEvent in events:
		var who: int = e.seat
		match e.type:
			GameEvent.CAST:
				if who == actor and lead.is_empty():
					lead.append(_skill_token(defs, actor, int(e.data.get("slot", -1))))
			GameEvent.BLOCKED:
				lead.append(_status_token(GameEvent.STATUS_WARD))
			GameEvent.REFLECTED:
				lead.append(_status_token(GameEvent.STATUS_RIPOSTE))
			GameEvent.PASSED:
				lead.append(_word(WORD_PASS))
			GameEvent.MATCHED:
				if who == actor and int(e.data.get("colour", 0)) == Gem.SKULL:
					var cells: Array = e.data.get("cells", [])
					tally[actor].skulls += cells.size()
			GameEvent.MANA:
				var i: int = Gem.mana_index(int(e.data.get("colour", 0)))
				if _seat_ok(who) and i >= 0:
					tally[who].mana[i] += int(e.data.get("amount", 0))
					tally[who].mana_seen[i] = 1
			GameEvent.DAMAGE:
				if _seat_ok(who):
					var absorbed: int = int(e.data.get("absorbed", 0))
					tally[who].hp -= int(e.data.get("amount", 0)) - absorbed
					tally[who].absorbed += absorbed
			GameEvent.GUARD:
				if _seat_ok(who):
					tally[who].guard_set = int(e.data.get("total", e.data.get("amount", 0)))
			GameEvent.MEND:
				if _seat_ok(who):
					tally[who].hp += int(e.data.get("amount", 0))
			GameEvent.MARK_PLACED:
				var m: int = int(e.data.get("mark", 0))
				if _seat_ok(e.board) and m > 0 and m < 5:
					tally[e.board].marks[m] += 1
			GameEvent.CONVERTED:
				var cells: Array = e.data.get("cells", [])
				if _seat_ok(e.board) and int(e.data.get("gem", 0)) == Gem.SKULL:
					tally[e.board].skull_converts += cells.size()
			GameEvent.STATUS:
				if _seat_ok(who) and bool(e.data.get("on", false)) and e.cause != GameEvent.CAUSE_TICK:
					tally[who].statuses.append(StringName(str(e.data.get("name", ""))))
			GameEvent.SURGE:
				if _seat_ok(who):
					tally[who].surge = true
			GameEvent.EXTRA_TURN:
				if _seat_ok(who):
					tally[who].extra_turn = true
	var rows: Array[Dictionary] = []
	var first: Array[Dictionary] = lead.duplicate()
	first.append_array(_tokens(tally[actor], lead.is_empty()))
	rows.append(_row(defs, actor, first))
	var other: Array[Dictionary] = _tokens(tally[1 - actor], false)
	if not other.is_empty():
		rows.append(_row(defs, 1 - actor, other))
	return rows


## A row that is one plain sentence, for a message that is not an event.
static func message_row(text: String) -> Dictionary:
	return {"seat": -1, "name": "", "tokens": [_word(text)]}


static func _seat_ok(s: int) -> bool:
	return s == 0 or s == 1


static func _row(defs: Array[ClassDef], seat: int, tokens: Array[Dictionary]) -> Dictionary:
	var name: String = defs[seat].name if seat >= 0 and seat < defs.size() else ""
	return {"seat": seat, "name": name, "tokens": tokens}


## The tokens for one seat's tally in a fixed order: mana by gem id, skulls matched, skulls made by
## Convert, Guard, HP, Guard absorbed, marks, statuses, Surge, Extra turn. A colour the cap cut to
## nothing shows as +0 only when `zero_if_bare` and the row would otherwise be empty, so a capped
## swap still says what it matched without filling a busy row with zeros.
static func _tokens(t: Tally, zero_if_bare: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var zeros: Array[Dictionary] = []
	for i: int in range(Gem.MANA_COUNT):
		if t.mana_seen[i] == 0:
			continue
		var gem: int = Gem.from_mana_index(i)
		if t.mana[i] == 0:
			zeros.append(_token(GEM, Pal.gem_texture(gem), "+0", 0))
			continue
		var text: String = ("+%d" % t.mana[i]) if t.mana[i] > 0 else str(t.mana[i])
		out.append(_token(GEM, Pal.gem_texture(gem), text, t.mana[i]))
	out.append_array(_rest(t))
	if out.is_empty() and zero_if_bare:
		return zeros
	return out


static func _rest(t: Tally) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if t.skulls > 0:
		out.append(_token(SKULLS, Pal.gem_texture(Gem.SKULL), "", t.skulls))
	if t.skull_converts > 0:
		out.append(_token(CONVERTED, Pal.gem_texture(Gem.SKULL), _signed(t.skull_converts), t.skull_converts))
	if t.guard_set >= 0:
		out.append(_token(GUARD, load(ICON_GUARD) as Texture2D, str(t.guard_set), t.guard_set))
	if t.hp != 0:
		out.append(_token(HP, load(ICON_HEART) as Texture2D, _signed(t.hp), t.hp))
	if t.absorbed > 0:
		out.append(_token(GUARD, load(ICON_GUARD) as Texture2D, _signed(-t.absorbed), -t.absorbed))
	for m: int in range(1, t.marks.size()):
		if t.marks[m] > 0:
			out.append(_token(MARK, Hovers.mark_icon(m), _signed(t.marks[m]), t.marks[m]))
	for s: StringName in t.statuses:
		out.append(_status_token(s))
	if t.surge:
		out.append(_word(WORD_SURGE))
	if t.extra_turn:
		out.append(_word(Hovers.EXTRA_TURN))
	return out


static func _signed(n: int) -> String:
	return ("+%d" % n) if n > 0 else str(n)


static func _token(kind: StringName, icon: Texture2D, text: String, value: int) -> Dictionary:
	return {"kind": kind, "icon": icon, "text": text, "value": value}


static func _word(text: String) -> Dictionary:
	return _token(WORD, null, text, 0)


static func _status_token(status: StringName) -> Dictionary:
	var path: String = str(STATUS_ICONS.get(status, ""))
	var icon: Texture2D = load(path) as Texture2D if path != "" else null
	return _token(STATUS, icon, "", 0)


static func _skill_token(defs: Array[ClassDef], seat: int, slot: int) -> Dictionary:
	if seat < 0 or seat >= defs.size() or defs[seat].skill(slot) == null:
		return _word("?")
	var s: SkillDef = defs[seat].skill(slot)
	return _token(SKILL, Hovers.skill_icon(s), s.name, slot)
