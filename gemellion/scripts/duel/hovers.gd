extends RefCounted
## What the skill card and the mark hover show: the keywords a skill's text uses (name, rule, icon),
## the text with each keyword in bold, the cost shortfall, the closed reason, and the outcome chips
## for a cast made now. Outcomes resolve the class data through `Riders` against the caster's mana
## after paying (ruling E13); nothing here repeats the rider arithmetic.

const KEYWORDS_PATH: String = "res://data/keywords.json"
const ICON_DIR: String = "res://assets/icons/skills/"
const MARK_DIR: String = "res://assets/marks/"
const ICON_STRIKE: String = "res://assets/icons/keywords/strike.png"
const ICON_GUARD: String = "res://assets/icons/skills/bulwark.png"
const ICON_LASTS: String = "res://assets/icons/keywords/lasts.png"
const ICON_EXTRA_TURN: String = "res://assets/icons/keywords/extra_turn.png"
const ICON_SKULL: String = "res://assets/gems/skull.png"

## Closed reasons, shown as a chip in the card's header.
const REASON_DAZED: String = "Dazed"
const REASON_COOLDOWN: String = "Cooldown %d"
const REASON_CAST_THIS_RUN: String = "Cast this run"
const REASON_NO_TARGET: String = "No target"
const EXTRA_TURN: String = "Extra turn"


## One keyword a text uses.
class Keyword extends RefCounted:
	var id: String = ""
	var name: String = ""
	var rule: String = ""
	var icon: Texture2D = null
	## True for Pattern: the row draws the class's own shape instead of an icon.
	var diagram: bool = false


## One outcome chip: an icon and a bold value. A Hold chip is a word that is lit when the Hold is met;
## when it is not, `gem` and `missing` say which colour is short and by how much.
class Outcome extends RefCounted:
	var icon: Texture2D = null
	var value: String = ""
	var lit: bool = true
	var gem: int = Gem.NONE
	var missing: int = 0


## Everything one skill card shows.
class Card extends RefCounted:
	var name: String = ""
	var icon: Texture2D = null
	## The skill's text with each keyword wrapped in [b] tags. The words are the class file's.
	var bbcode: String = ""
	## By mana index (red, blue, green, yellow).
	var cost: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
	## How much of each colour the seat lacks; all 0 when it can pay or there is no seat.
	var missing: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
	## "" or one of the REASON_ strings.
	var reason: String = ""
	var outcomes: Array[Outcome] = []
	var keywords: Array[Keyword] = []
	## The class Pattern, for the Pattern keyword's diagram.
	var pattern: Dictionary = {}


static var _entries: Array[Dictionary] = []


static func _load() -> void:
	if not _entries.is_empty():
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(KEYWORDS_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Hovers: %s is not a JSON object" % KEYWORDS_PATH)
		return
	var root: Dictionary = parsed
	var list: Array = root.get("keywords", [])
	for raw: Variant in list:
		var entry: Dictionary = raw
		var re: RegEx = RegEx.new()
		if re.compile(str(entry.get("match", ""))) != OK:
			push_error("Hovers: bad pattern for keyword %s" % str(entry.get("id", "")))
			continue
		_entries.append({"id": str(entry.get("id", "")), "name": str(entry.get("name", "")),
			"rule": str(entry.get("rule", "")), "icon": str(entry.get("icon", "")),
			"diagram": bool(entry.get("diagram", false)), "re": re})


static func _keyword_from(entry: Dictionary) -> Keyword:
	var k: Keyword = Keyword.new()
	k.id = str(entry["id"])
	k.name = str(entry["name"])
	k.rule = str(entry["rule"])
	k.diagram = bool(entry["diagram"])
	var path: String = str(entry["icon"])
	if path != "" and ResourceLoader.exists(path):
		k.icon = load(path) as Texture2D
	return k


## The keywords `text` uses, in the order they first appear.
static func keywords_in(text: String) -> Array[Keyword]:
	_load()
	var found: Array[Vector2i] = []
	for i: int in range(_entries.size()):
		var re: RegEx = _entries[i]["re"]
		var m: RegExMatch = re.search(text)
		if m != null:
			found.append(Vector2i(m.get_start(), i))
	found.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x)
	var out: Array[Keyword] = []
	for f: Vector2i in found:
		out.append(_keyword_from(_entries[f.y]))
	return out


## The keyword with this id, or null.
static func keyword(id: String) -> Keyword:
	_load()
	for e: Dictionary in _entries:
		if str(e["id"]) == id:
			return _keyword_from(e)
	return null


## The rule of the keyword with this id, or "".
static func rule_of(id: String) -> String:
	var k: Keyword = keyword(id)
	return "" if k == null else k.rule


## `text` with each keyword in [b] tags and any "[" escaped, so the words stay the class file's. Inside
## a match only the words of the keyword's own name are bold: "Hold 15 green:" bolds "Hold", and
## "Per 10 green held" bolds "Per" and "held", so the numbers and colours read plain.
static func bold_keywords(text: String) -> String:
	_load()
	var bold: PackedByteArray = PackedByteArray()
	bold.resize(text.length())
	bold.fill(0)
	var word_re: RegEx = RegEx.new()
	word_re.compile("[A-Za-z]+")
	for e: Dictionary in _entries:
		var re: RegEx = e["re"]
		var name_words: PackedStringArray = str(e["name"]).to_lower().split(" ")
		for m: RegExMatch in re.search_all(text):
			for w: RegExMatch in word_re.search_all(m.get_string()):
				if not name_words.has(w.get_string().to_lower()):
					continue
				for i: int in range(m.get_start() + w.get_start(), m.get_start() + w.get_end()):
					bold[i] = 1
	for i: int in range(1, text.length() - 1):
		if text[i] == " " and bold[i - 1] == 1 and bold[i + 1] == 1:
			bold[i] = 1
	var out: String = ""
	var open: bool = false
	for i: int in range(text.length()):
		var want: bool = bold[i] == 1
		if want and not open:
			out += "[b]"
		elif open and not want:
			out += "[/b]"
		open = want
		var ch: String = text[i]
		out += "[lb]" if ch == "[" else ch
	if open:
		out += "[/b]"
	return out


static func skill_icon(skill: SkillDef) -> Texture2D:
	var path: String = ICON_DIR + String(skill.id) + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


static func mark_icon(mark: int) -> Texture2D:
	var path: String = MARK_DIR + Mark.name_of(mark) + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## A card with no seat behind it (the setup screen): header, text and keywords, no live numbers.
static func plain_card(skill: SkillDef, def: ClassDef) -> Card:
	var c: Card = Card.new()
	c.name = skill.name
	c.icon = skill_icon(skill)
	c.bbcode = bold_keywords(skill.text)
	c.cost = skill.cost.duplicate()
	c.keywords = keywords_in(skill.text)
	c.pattern = def.pattern
	return c


## The card for `slot` of `seat` in `view`. `reason` is the closed reason the screen decided on ("" for
## none). Outcomes show only when the seat can pay, since mana after paying is what riders read (E13).
static func duel_card(view: SeatView, seat: int, slot: int, def: ClassDef, reason: String) -> Card:
	var skill: SkillDef = def.skill(slot)
	var c: Card = plain_card(skill, def)
	var data: SeatData = view.seats[seat]
	c.missing = shortfall(skill.cost, data.mana)
	c.reason = reason
	if Economy.can_pay(data, skill.cost):
		c.outcomes = outcomes(skill, def, data.mana, view.boards[seat], view.boards[1 - seat])
	return c


## How much of each colour `mana` lacks for `cost`, by mana index; 0 where it is met.
static func shortfall(cost: PackedInt32Array, mana: PackedInt32Array) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
	for i: int in range(mini(cost.size(), out.size())):
		var have: int = mana[i] if i < mana.size() else 0
		out[i] = maxi(cost[i] - have, 0)
	return out


## The chip for a closed skill, or "": Dazed, then the cooldown count, then Cast this run (X1) for
## the seat to move, then No target when the active seat could otherwise cast. A skill the seat
## cannot pay for gets no chip; its shortfall shows on the cost pips.
static func closed_reason(view: SeatView, seat: int, slot: int, def: ClassDef, closed: bool, to_move: bool) -> String:
	var data: SeatData = view.seats[seat]
	if data.daze_turns > 0:
		return REASON_DAZED
	if data.cooldowns[slot] > 0:
		return REASON_COOLDOWN % data.cooldowns[slot]
	if to_move and data.extra_turn_cast_runs[slot] == view.run:
		return REASON_CAST_THIS_RUN
	if to_move and closed and Economy.can_pay(data, def.skill(slot).cost):
		return REASON_NO_TARGET
	return ""


## The chips for a cast of `skill` now by a seat holding `mana`: one for each step number a rider
## changes (Strike, Guard, the cells a Convert covers, the turns a status lasts), and one for each
## Hold, lit when it is met. `own` and `enemy` are the caster's board and the other one.
static func outcomes(skill: SkillDef, def: ClassDef, mana: PackedInt32Array, own: BoardData, enemy: BoardData) -> Array[Outcome]:
	var out: Array[Outcome] = []
	var ctx: ResolveCtx = ResolveCtx.new()
	var after: PackedInt32Array = mana.duplicate()
	for i: int in range(mini(after.size(), skill.cost.size())):
		after[i] -= skill.cost[i]
	ctx.mana = after
	for step: Dictionary in skill.steps:
		var board: BoardData = own if str(step.get("board", "")) == SkillDef.AIM_OWN else enemy
		var riders: Array = step.get("riders", [])
		var resolved: Dictionary = Riders.resolve(step, ctx)
		if typeof(step.get("area", null)) == TYPE_DICTIONARY:
			ctx.count = _cells_covered(step, resolved, board, def.pattern).size()
		if riders.is_empty():
			continue
		var verb: String = str(step.get("verb", ""))
		if verb == SkillDef.VERB_EXTRA_TURN:
			out.append(_hold_chip(riders, after, not bool(resolved.get("skip", false))))
			continue
		var fields: Array[String] = []
		for r: Variant in riders:
			var rider: Dictionary = r
			var field: String = str(Riders.ADDS_FIELDS.get(str(rider.get("adds", "")), ""))
			if field != "" and not fields.has(field):
				fields.append(field)
		for field: String in fields:
			match field:
				"amount":
					out.append(_chip(_amount_icon(verb), int(resolved.get("amount", 0))))
				"extra_cells":
					out.append(_chip(_convert_icon(step), ctx.count))
				"turns":
					out.append(_chip(load(ICON_LASTS) as Texture2D, int(resolved.get("turns", 0))))
	return out


## The cells a step with an area would change. An anchored area is counted at the anchor that
## covers the most cells, so a Pattern near the edge (E15) does not shrink the count.
static func _cells_covered(step: Dictionary, resolved: Dictionary, board: BoardData, pattern: Dictionary) -> Array[Vector2i]:
	var area: Dictionary = step["area"]
	var extra: int = int(resolved.get("extra_cells", 0))
	if not Areas.ANCHORED_KINDS.has(str(area.get("kind", ""))):
		return Areas.cells(area, ResolveCtx.NO_ANCHOR, board, pattern, extra)
	var best: Array[Vector2i] = []
	for v: Vector2i in board.reading_order():
		var cells: Array[Vector2i] = Areas.cells(area, v, board, pattern, extra)
		if cells.size() > best.size():
			best = cells
	return best


static func _chip(icon: Texture2D, value: int) -> Outcome:
	var o: Outcome = Outcome.new()
	o.icon = icon
	o.value = str(value)
	return o


static func _hold_chip(riders: Array, after: PackedInt32Array, met: bool) -> Outcome:
	var o: Outcome = Outcome.new()
	o.icon = load(ICON_EXTRA_TURN) as Texture2D
	o.value = EXTRA_TURN
	o.lit = met
	if met:
		return o
	for r: Variant in riders:
		var rider: Dictionary = r
		if str(rider.get("kind", "")) != "hold" or Riders.hold_met(rider, after):
			continue
		o.gem = Gem.from_name(str(rider.get("colour", "")))
		var i: int = Gem.mana_index(o.gem)
		var have: int = after[i] if i >= 0 and i < after.size() else 0
		o.missing = int(rider.get("amount", 0)) - have
		break
	return o


static func _amount_icon(verb: String) -> Texture2D:
	match verb:
		"strike":
			return load(ICON_STRIKE) as Texture2D
		"guard":
			return load(ICON_GUARD) as Texture2D
	return null


static func _convert_icon(step: Dictionary) -> Texture2D:
	var to: String = str(step.get("to", ""))
	if to == Gem.name_of(Gem.SKULL):
		return load(ICON_SKULL) as Texture2D
	return mark_icon(Mark.from_name(to))
