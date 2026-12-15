class_name DuelState
extends RefCounted
## Everything a duel holds, as plain data. `Duel` (task G5a) runs the rules on it; `Economy`,
## `Statuses`, the verbs and `ResolveCtx` read and write it. `clone` is what `sim_for` and the
## AI copy. Class definitions and rules are immutable and shared, never copied.

var rules: GameRules = null
## Indexed by seat. Shared with clones.
var classes: Array[ClassDef] = []
## Indexed by seat: board i belongs to seat i.
var boards: Array[BoardData] = []
var seats: Array[SeatData] = []
## The seed `Duel.setup` derived everything from, kept for replays. Hidden: `Referee.sim_for`
## overwrites it in a sim, and no client form carries it.
var seed_value: int = 0
## E18: the seat that took turn 1.
var first: int = 0
var active: int = 0
## Turn number, from 1. Every turn counts, Extra turns included (T2).
var turn: int = 1
## Run number, from 1. It goes up by one each time play passes (T1).
var run: int = 1
## This turn's flags. Cleared at the start of every turn.
var turn_is_extra: bool = false
var turn_extra: bool = false
var turn_extra_source: StringName = &""
var turn_surge: bool = false
var over: bool = false
## -1 for a draw or while the duel runs.
var winner: int = -1
var end_reason: StringName = &""


## Assembles a state from parts, as-is. No events, no checks of the rules.
static func make(class_defs: Array[ClassDef], board_list: Array[BoardData], seat_list: Array[SeatData], game_rules: GameRules) -> DuelState:
	var s: DuelState = DuelState.new()
	s.classes = class_defs.duplicate()
	s.boards = board_list.duplicate()
	s.seats = seat_list.duplicate()
	s.rules = game_rules
	for i: int in range(s.boards.size()):
		s.boards[i].owner = i
	return s


static func enemy_of(seat: int) -> int:
	return 1 - seat


func board_of(seat: int) -> BoardData:
	return boards[seat]


func seat_of(seat: int) -> SeatData:
	return seats[seat]


func class_of(seat: int) -> ClassDef:
	return classes[seat]


## A deep copy of boards and seats. Classes and rules are shared.
func clone() -> DuelState:
	var s: DuelState = DuelState.new()
	s.rules = rules
	s.classes = classes.duplicate()
	for b: BoardData in boards:
		s.boards.append(b.clone())
	for seat: SeatData in seats:
		s.seats.append(seat.clone())
	s.seed_value = seed_value
	s.first = first
	s.active = active
	s.turn = turn
	s.run = run
	s.turn_is_extra = turn_is_extra
	s.turn_extra = turn_extra
	s.turn_extra_source = turn_extra_source
	s.turn_surge = turn_surge
	s.over = over
	s.winner = winner
	s.end_reason = end_reason
	return s


## The full state, the seed and every hidden refill included: for saves and the referee, never
## for a client or a player (they get `SeatView.to_dict`).
func to_dict() -> Dictionary:
	var ids: Array = []
	for c: ClassDef in classes:
		ids.append(String(c.id))
	var bs: Array = []
	for b: BoardData in boards:
		bs.append(b.to_dict())
	var ss: Array = []
	for seat: SeatData in seats:
		ss.append(seat.to_dict())
	return {"classes": ids, "boards": bs, "seats": ss, "rules": rules.to_dict() if rules != null else {},
		"seed": seed_value, "first": first, "active": active, "turn": turn, "run": run,
		"turn_is_extra": turn_is_extra, "turn_extra": turn_extra, "turn_extra_source": String(turn_extra_source),
		"turn_surge": turn_surge, "over": over, "winner": winner, "end_reason": String(end_reason)}


## The inverse of `to_dict`. `class_defs` must be the classes named in `d`, by seat.
static func from_dict(d: Dictionary, class_defs: Array[ClassDef]) -> DuelState:
	var s: DuelState = DuelState.new()
	s.classes = class_defs.duplicate()
	var rd: Dictionary = d.get("rules", {})
	s.rules = GameRules.from_dict(rd)
	var bs: Array = d.get("boards", [])
	for v: Variant in bs:
		var bd: Dictionary = v
		s.boards.append(BoardData.from_dict(bd))
	var ss: Array = d.get("seats", [])
	for v: Variant in ss:
		var sd: Dictionary = v
		s.seats.append(SeatData.from_dict(sd))
	s.seed_value = int(d.get("seed", 0))
	s.first = int(d.get("first", 0))
	s.active = int(d.get("active", 0))
	s.turn = int(d.get("turn", 1))
	s.run = int(d.get("run", 1))
	s.turn_is_extra = bool(d.get("turn_is_extra", false))
	s.turn_extra = bool(d.get("turn_extra", false))
	s.turn_extra_source = StringName(str(d.get("turn_extra_source", "")))
	s.turn_surge = bool(d.get("turn_surge", false))
	s.over = bool(d.get("over", false))
	s.winner = int(d.get("winner", -1))
	s.end_reason = StringName(str(d.get("end_reason", "")))
	return s
