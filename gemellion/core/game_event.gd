class_name GameEvent
extends RefCounted
## One rule change. Screens animate from events alone (contracts section 4). Use the constants
## below for every type and every StringName value; never type the string.
## `seat` is the seat the event is about (the gainer for `mana`, the one hurt for `damage`,
## the scorer for `matched`, -1 for nobody). `board` is the board it happened on, or -1.
## `cause` is what started it: `swap`, a skill id, `passive` or `tick`, or empty for turn
## bookkeeping (`turn_start`, `turn_end`, `reshuffle`, a turn-limit `duel_over`) and setup. A
## `surge`, `passive` or `extra_turn` event carries the cause of the action that set it off,
## `swap` or the skill id (C1); the passive's own steps and their cascades carry `passive`.
## `wave` is the cascade wave, 0 outside a cascade.
## Data value shapes, so `from_dict(to_dict())` gives back an equal event: a cell is a Vector2i,
## a cell list an `Array[Vector2i]`, an int list a `PackedInt32Array`, a name a StringName, and
## every other number an int.

# Types and their `data` keys.
const TURN_START: StringName = &"turn_start"        # turn, run, extra
const SWAPPED: StringName = &"swapped"              # a, b
const MATCHED: StringName = &"matched"              # cells, colour, size
const CRACKED: StringName = &"cracked"              # cell, gem
const REMOVED: StringName = &"removed"              # cells, reason
const FELL: StringName = &"fell"                    # moves, spawned, next
const CONVERTED: StringName = &"converted"          # cells, gem (added: Convert to Skull, K9)
const MANA: StringName = &"mana"                    # colour, amount, total, lost, from
const DAMAGE: StringName = &"damage"                # amount, absorbed, hp, guard, source
const GUARD: StringName = &"guard"                  # amount, total
const MEND: StringName = &"mend"                    # amount, total
const MARK_PLACED: StringName = &"mark_placed"      # cell, mark, turns
const MARK_TICK: StringName = &"mark_tick"          # cell, mark, turns
const MARK_EXPIRED: StringName = &"mark_expired"    # cell, mark, gem
const MARK_CHANGED: StringName = &"mark_changed"    # cell, mark, turns (added: a count set by a skill, E16)
const FUSE_BLAST: StringName = &"fuse_blast"        # cell
const RESHUFFLE: StringName = &"reshuffle"          # gems (renamed from cells: the new gems, row-major)
const CAST: StringName = &"cast"                    # skill, slot, anchor (only when the skill has one), paid
const BLOCKED: StringName = &"blocked"              # skill
const REFLECTED: StringName = &"reflected"          # skill
const STATUS: StringName = &"status"                # name, turns, on
const COOLDOWN: StringName = &"cooldown"            # slot, turns (added)
const SURGE: StringName = &"surge"                  # id (the seat's class id); cause = the action's (C1)
const PASSIVE: StringName = &"passive"              # id (the passive's id); cause = the action's (C1)
const EXTRA_TURN: StringName = &"extra_turn"        # source; cause = the action's (C1)
const TURN_END: StringName = &"turn_end"            # turn
const DUEL_OVER: StringName = &"duel_over"          # winner, reason
## M9a: the active seat passed, its one option. No data; `seat` is the seat that passed, board -1,
## cause empty.
const PASSED: StringName = &"passed"

const TYPES: Array[StringName] = [TURN_START, SWAPPED, MATCHED, CRACKED, REMOVED, FELL, CONVERTED, MANA,
	DAMAGE, GUARD, MEND, MARK_PLACED, MARK_TICK, MARK_EXPIRED, MARK_CHANGED, FUSE_BLAST, RESHUFFLE, CAST,
	BLOCKED, REFLECTED, STATUS, COOLDOWN, SURGE, PASSIVE, EXTRA_TURN, TURN_END, DUEL_OVER, PASSED]

# `removed.reason`
const REMOVED_MATCH: StringName = &"match"
const REMOVED_HARVEST: StringName = &"harvest"
const REMOVED_SHATTER: StringName = &"shatter"
const REMOVED_BLAST: StringName = &"blast"
# `mana.from`
const MANA_MATCH: StringName = &"match"
const MANA_HARVEST: StringName = &"harvest"
const MANA_GAIN: StringName = &"gain"
const MANA_STEAL: StringName = &"steal"
const MANA_HEX: StringName = &"hex"
# `damage.source`
const DAMAGE_SKULL: StringName = &"skull"
const DAMAGE_STRIKE: StringName = &"strike"
const DAMAGE_BLAST: StringName = &"blast"
# `extra_turn.source`
const EXTRA_MATCH: StringName = &"match"
const EXTRA_RIDER: StringName = &"rider"
const EXTRA_PASSIVE: StringName = &"passive"
# `duel_over.reason`
const OVER_HP: StringName = &"hp"
const OVER_TURN_LIMIT: StringName = &"turn_limit"
# `status.name`
const STATUS_DAZE: StringName = &"daze"
const STATUS_RIPOSTE: StringName = &"riposte"
const STATUS_HEX: StringName = &"hex"
const STATUS_WARD: StringName = &"ward"
# `cause`, besides skill ids
const CAUSE_SWAP: StringName = &"swap"
const CAUSE_PASSIVE: StringName = &"passive"
const CAUSE_TICK: StringName = &"tick"

# Wire schema for `from_dict`: which data keys hold which shapes.
const CELL_KEYS: Array[String] = ["a", "b", "cell", "anchor"]
const CELLS_KEYS: Array[String] = ["cells"]
const INTS_KEYS: Array[String] = ["next", "gems", "paid"]
const NAME_KEYS: Array[String] = ["reason", "from", "source", "skill", "id", "name"]
## [from cell, to cell] pairs.
const MOVES_KEY: String = "moves"
## [cell, gem] pairs.
const SPAWNED_KEY: String = "spawned"

var type: StringName = &""
var seat: int = -1
var board: int = -1
var cause: StringName = &""
var wave: int = 0
var data: Dictionary = {}


static func make(ev_type: StringName, ev_seat: int, ev_board: int, ev_cause: StringName, ev_wave: int, ev_data: Dictionary = {}) -> GameEvent:
	var e: GameEvent = GameEvent.new()
	e.type = ev_type
	e.seat = ev_seat
	e.board = ev_board
	e.cause = ev_cause
	e.wave = ev_wave
	e.data = ev_data
	return e


## A wire form: cells become [col, row] arrays, StringNames become Strings, int arrays become
## plain arrays. Safe for JSON and `var_to_bytes`.
func to_dict() -> Dictionary:
	var keys: Array = data.keys()
	keys.sort()
	var d: Dictionary = {}
	for k: Variant in keys:
		d[str(k)] = _wire(data[k])
	return {"type": String(type), "seat": seat, "board": board, "cause": String(cause), "wave": wave, "data": d}


## The inverse of `to_dict`. Also accepts JSON output, where every number is a float.
static func from_dict(d: Dictionary) -> GameEvent:
	var e: GameEvent = GameEvent.new()
	e.type = StringName(str(d.get("type", "")))
	e.seat = int(d.get("seat", -1))
	e.board = int(d.get("board", -1))
	e.cause = StringName(str(d.get("cause", "")))
	e.wave = int(d.get("wave", 0))
	var raw: Dictionary = d.get("data", {})
	for k: Variant in raw.keys():
		var key: String = str(k)
		e.data[key] = _unwire(key, raw[k])
	return e


func equals(other: GameEvent) -> bool:
	return other != null and to_dict() == other.to_dict()


func _to_string() -> String:
	return "%s seat=%d board=%d cause=%s wave=%d %s" % [type, seat, board, cause, wave, JSON.stringify(to_dict()["data"])]


static func _wire(v: Variant) -> Variant:
	match typeof(v):
		TYPE_VECTOR2I:
			var c: Vector2i = v
			return [c.x, c.y]
		TYPE_STRING_NAME:
			return String(v)
		TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY:
			var out: Array = []
			for x: Variant in v:
				out.append(int(x))
			return out
		TYPE_ARRAY:
			var out: Array = []
			for x: Variant in v:
				out.append(_wire(x))
			return out
		TYPE_DICTIONARY:
			var src: Dictionary = v
			var keys: Array = src.keys()
			keys.sort()
			var out: Dictionary = {}
			for k: Variant in keys:
				out[str(k)] = _wire(src[k])
			return out
		TYPE_FLOAT:
			return int(v)
	return v


static func _unwire(key: String, v: Variant) -> Variant:
	if CELL_KEYS.has(key):
		return _cell(v)
	if CELLS_KEYS.has(key):
		var cells: Array[Vector2i] = []
		var raw: Array = v
		for x: Variant in raw:
			cells.append(_cell(x))
		return cells
	if INTS_KEYS.has(key):
		var ints: PackedInt32Array = PackedInt32Array()
		var raw: Array = v
		for x: Variant in raw:
			ints.append(int(x))
		return ints
	if NAME_KEYS.has(key):
		return StringName(str(v))
	if key == MOVES_KEY:
		var moves: Array = []
		var raw: Array = v
		for pair: Variant in raw:
			var p: Array = pair
			moves.append([_cell(p[0]), _cell(p[1])])
		return moves
	if key == SPAWNED_KEY:
		var spawned: Array = []
		var raw: Array = v
		for pair: Variant in raw:
			var p: Array = pair
			spawned.append([_cell(p[0]), int(p[1])])
		return spawned
	return _plain(v)


static func _cell(v: Variant) -> Vector2i:
	if typeof(v) == TYPE_VECTOR2I:
		return v
	var a: Array = v
	return Vector2i(int(a[0]), int(a[1]))


static func _plain(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			return int(v)
		TYPE_ARRAY:
			var out: Array = []
			for x: Variant in v:
				out.append(_plain(x))
			return out
		TYPE_DICTIONARY:
			var src: Dictionary = v
			var out: Dictionary = {}
			for k: Variant in src.keys():
				out[str(k)] = _plain(src[k])
			return out
	return v
