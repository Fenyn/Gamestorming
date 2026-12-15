extends RefCounted
## The presenter's copy of what is on screen: both boards with their next-gem rows, both seats'
## numbers, and the turn, run, active seat and result. It starts from a `SeatView` and changes only
## through `apply`, one `GameEvent` at a time. It never reads a `Duel`.
##
## Three things the events do not carry, so `resync_from` copies them from the next `SeatView`:
## - `SeatData.extra_turn_cast_runs` (X1): `cast` does not say the skill has an Extra turn step.
## - `SeatData.hex_colour` when a Hex starts: `status` {name hex} carries no colour.
## - `active` and `run` after a turn-limit `duel_over`: play passes without a `turn_start`.

const DisplayState = preload("res://scripts/duel/anim/display_state.gd")

## Field names `resync_from` may copy. Any other difference from a view is a bug.
const RESYNC_X1: String = "extra_turn_cast_runs"
const RESYNC_HEX: String = "hex_colour"
const RESYNC_ACTIVE: String = "active"
const RESYNC_RUN: String = "run"

## SeatData fields compared with a view, in this order.
const SEAT_KEYS: Array[String] = ["class_id", "hp", "max_hp", "guard", "affinity", "mana", "cooldowns",
	"cooldown_runs", "extra_turn_cast_runs", "ward", "riposte_turns", "riposte_run", "daze_turns", "daze_run",
	"hex_colour", "hex_turns", "hex_run", "passive_fired_turn"]

var boards: Array[BoardData] = []
var seats: Array[SeatData] = []
var turn: int = 0
var run: int = 0
var active: int = 0
var over: bool = false
var winner: int = -1


static func from_view(view: SeatView) -> DisplayState:
	var s: DisplayState = DisplayState.new()
	for b: BoardData in view.boards:
		s.boards.append(b.clone())
	for d: SeatData in view.seats:
		s.seats.append(d.clone())
	s.turn = view.turn
	s.run = view.run
	s.active = view.active
	s.over = view.over
	s.winner = view.winner
	return s


func clone() -> DisplayState:
	var s: DisplayState = DisplayState.new()
	for b: BoardData in boards:
		s.boards.append(b.clone())
	for d: SeatData in seats:
		s.seats.append(d.clone())
	s.turn = turn
	s.run = run
	s.active = active
	s.over = over
	s.winner = winner
	return s


## Advances the copy by one event. Events that change nothing on screen (matched, fuse_blast, cast
## bookkeeping beyond the cost, banners) leave it as it is.
func apply(e: GameEvent) -> void:
	match e.type:
		GameEvent.TURN_START:
			turn = int(e.data.get("turn", turn))
			run = int(e.data.get("run", run))
			active = e.seat
		GameEvent.SWAPPED:
			var a: Vector2i = e.data["a"]
			var b: Vector2i = e.data["b"]
			var board: BoardData = boards[e.board]
			var held: Cell = board.at(a).clone()
			board.at(a).copy_from(board.at(b))
			board.at(b).copy_from(held)
		GameEvent.CRACKED, GameEvent.MARK_EXPIRED:
			var v: Vector2i = e.data["cell"]
			boards[e.board].at(v).clear_mark()
		GameEvent.REMOVED:
			var cells: Array[Vector2i] = e.data["cells"]
			for v: Vector2i in cells:
				boards[e.board].at(v).clear()
		GameEvent.FELL:
			_fall(boards[e.board], e.data)
		GameEvent.CONVERTED:
			var cells: Array[Vector2i] = e.data["cells"]
			var gem: int = int(e.data["gem"])
			for v: Vector2i in cells:
				boards[e.board].at(v).gem = gem
		GameEvent.MARK_PLACED, GameEvent.MARK_CHANGED:
			var v: Vector2i = e.data["cell"]
			var cell: Cell = boards[e.board].at(v)
			cell.mark = int(e.data["mark"])
			cell.turns = int(e.data["turns"])
			cell.applied_run = run
		GameEvent.MARK_TICK:
			var v: Vector2i = e.data["cell"]
			boards[e.board].at(v).turns = int(e.data["turns"])
		GameEvent.RESHUFFLE:
			var gems: PackedInt32Array = e.data["gems"]
			var board: BoardData = boards[e.board]
			for i: int in range(mini(gems.size(), board.cells.size())):
				board.cells[i].gem = gems[i]
		GameEvent.MANA:
			var i: int = Gem.mana_index(int(e.data["colour"]))
			if i >= 0:
				seats[e.seat].mana[i] = int(e.data["total"])
		GameEvent.DAMAGE:
			seats[e.seat].hp = int(e.data["hp"])
			seats[e.seat].guard = int(e.data["guard"])
		GameEvent.GUARD:
			seats[e.seat].guard = int(e.data["total"])
		GameEvent.MEND:
			seats[e.seat].hp = int(e.data["total"])
		GameEvent.CAST:
			var paid: PackedInt32Array = e.data.get("paid", PackedInt32Array())
			var seat: SeatData = seats[e.seat]
			for i: int in range(mini(paid.size(), seat.mana.size())):
				seat.mana[i] -= paid[i]
		GameEvent.COOLDOWN:
			var slot: int = int(e.data["slot"])
			seats[e.seat].cooldowns[slot] = int(e.data["turns"])
			if e.cause != GameEvent.CAUSE_TICK:
				seats[e.seat].cooldown_runs[slot] = run
		GameEvent.STATUS:
			_status(seats[e.seat], e)
		GameEvent.PASSIVE:
			seats[e.seat].passive_fired_turn = turn
		GameEvent.DUEL_OVER:
			over = true
			winner = int(e.data.get("winner", -1))


## K2, N1: every move lands at once (a cell can be both a source and a destination), then the
## spawned gems fill their cells with no mark, then the next-gem row.
func _fall(board: BoardData, d: Dictionary) -> void:
	var moves: Array = d.get("moves", [])
	var held: Array[Cell] = []
	var dests: Array[Vector2i] = []
	for m: Variant in moves:
		var pair: Array = m
		var from: Vector2i = pair[0]
		var to: Vector2i = pair[1]
		held.append(board.at(from).clone())
		dests.append(to)
	for m: Variant in moves:
		var pair: Array = m
		var from: Vector2i = pair[0]
		board.at(from).clear()
	for i: int in range(dests.size()):
		board.at(dests[i]).copy_from(held[i])
	var spawned: Array = d.get("spawned", [])
	for s: Variant in spawned:
		var pair: Array = s
		var v: Vector2i = pair[0]
		var cell: Cell = board.at(v)
		cell.clear()
		cell.gem = int(pair[1])
	var next: PackedInt32Array = d.get("next", PackedInt32Array())
	for c: int in range(mini(next.size(), board.streams.size())):
		board.streams[c].next = next[c]


## A status set by a skill records the run; a tick (cause tick) only counts down.
func _status(seat: SeatData, e: GameEvent) -> void:
	var turns: int = int(e.data.get("turns", 0))
	var on: bool = bool(e.data.get("on", false))
	var set_now: bool = e.cause != GameEvent.CAUSE_TICK and on
	match StringName(str(e.data.get("name", ""))):
		GameEvent.STATUS_DAZE:
			seat.daze_turns = turns
			if set_now:
				seat.daze_run = run
		GameEvent.STATUS_RIPOSTE:
			seat.riposte_turns = turns
			if set_now:
				seat.riposte_run = run
		GameEvent.STATUS_HEX:
			seat.hex_turns = turns
			if turns == 0:
				seat.hex_colour = Gem.NONE
			if set_now:
				seat.hex_run = run
		GameEvent.STATUS_WARD:
			seat.ward = on


## The first field where this copy and `view` differ, as a readable path, or "" when they agree on
## the turn, run, active seat, result, every cell (gem, mark, count, run placed), both next-gem rows
## and every seat field.
func diff_view(view: SeatView) -> String:
	if turn != view.turn:
		return "turn %d, view %d" % [turn, view.turn]
	if run != view.run:
		return "run %d, view %d" % [run, view.run]
	if active != view.active:
		return "active %d, view %d" % [active, view.active]
	if over != view.over or winner != view.winner:
		return "over/winner %s/%d, view %s/%d" % [over, winner, view.over, view.winner]
	for b: int in range(boards.size()):
		var mine: BoardData = boards[b]
		var theirs: BoardData = view.boards[b]
		if mine.cols != theirs.cols or mine.rows != theirs.rows:
			return "board %d size" % b
		for i: int in range(mine.cells.size()):
			var c: Cell = mine.cells[i]
			var t: Cell = theirs.cells[i]
			if not c.equals(t):
				return "board %d cell %s: gem %d mark %d turns %d run %d, view gem %d mark %d turns %d run %d" % [
					b, mine.pos_of(i), c.gem, c.mark, c.turns, c.applied_run, t.gem, t.mark, t.turns, t.applied_run]
		if mine.next_row() != theirs.next_row():
			return "board %d next row %s, view %s" % [b, mine.next_row(), theirs.next_row()]
	for s: int in range(seats.size()):
		var mine: Dictionary = seats[s].to_dict()
		var theirs: Dictionary = view.seats[s].to_dict()
		for k: String in SEAT_KEYS:
			if mine[k] != theirs[k]:
				return "seat %d %s %s, view %s" % [s, k, str(mine[k]), str(theirs[k])]
	return ""


## Copies the fields the events do not carry from `view` and returns the names of those that
## differed (each name once per seat that differed).
func resync_from(view: SeatView) -> Array[String]:
	var out: Array[String] = []
	for s: int in range(seats.size()):
		var mine: SeatData = seats[s]
		var theirs: SeatData = view.seats[s]
		if mine.extra_turn_cast_runs != theirs.extra_turn_cast_runs:
			mine.extra_turn_cast_runs = theirs.extra_turn_cast_runs.duplicate()
			out.append(RESYNC_X1)
		if mine.hex_colour != theirs.hex_colour:
			mine.hex_colour = theirs.hex_colour
			out.append(RESYNC_HEX)
	if over and view.over:
		if active != view.active:
			active = view.active
			out.append(RESYNC_ACTIVE)
		if run != view.run:
			run = view.run
			out.append(RESYNC_RUN)
	return out
