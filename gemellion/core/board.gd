class_name Board
extends RefCounted
## Board rules on a `BoardData`: swaps, removal, gravity and refill, reshuffle, and the cascade
## loop of contracts section 5. Owner: task G1. Static only. Marks travel with their cell's
## content (K2).
## Events: every one goes to the sink with `board = data.owner`. `swapped`, `removed`, `fell` and
## `reshuffle` carry `seat = data.owner`; `matched` carries `seat = scorer.seat` (-1 for nobody).
## The engine sets the sink's cause; the cascade sets its wave. Every Array, `Array[Vector2i]` or
## `PackedInt32Array` put in event data is a new one that this module never changes afterwards,
## so a screen may keep it.

## The owner flips this when its own tests pass; tests in other modules that call this one pend
## until then.
const IMPLEMENTED: bool = true

## `create`: how many times one cell may redraw before it keeps the gem it has.
const FILL_REDRAWS: int = 32
## `reshuffle`: how many arrangements it tries before it gives up.
const RESHUFFLE_TRIES: int = 100
## `cascade`: a guard against refill weights that match forever (one colour only). No real
## weights come near it.
const _MAX_WAVES: int = 1000


## A new starting board for `owner` (N3). The same arguments always give the same board, made
## this way:
## 1. `BoardData.make(rules.board_cols, rules.board_rows, owner)`, then
##    `Refill.setup(data, seed_value, rules)`.
## 2. Fill the cells in reading order. Each cell draws from its own column's stream
##    (`Refill.draw`). While that gem would complete a line of `rules.match_line` with the cells
##    already filled to its left or above it, the cell draws again from the same stream, at most
##    `FILL_REDRAWS` times, and keeps the last gem drawn.
## 3. If a match stands or no swap is legal, `reshuffle(data, rules, EventSink.new())` and drop
##    that sink's events.
## The next-gem row afterwards is whatever the streams show after those draws. No events.
static func create(owner: int, seed_value: int, rules: GameRules) -> BoardData:
	var data: BoardData = BoardData.make(rules.board_cols, rules.board_rows, owner)
	Refill.setup(data, seed_value, rules)
	for i: int in range(data.size()):
		var v: Vector2i = data.pos_of(i)
		var g: int = Refill.draw(data, v.x, rules)
		var redraws: int = 0
		while redraws < FILL_REDRAWS and _completes_line(data, v, g, rules.match_line):
			g = Refill.draw(data, v.x, rules)
			redraws += 1
		data.cells[i].gem = g
	if Matcher.has_match(data, rules) or not has_legal_swap(data, rules):
		reshuffle(data, rules, EventSink.new())
	return data


## M3, K5: `a` and `b` are on the board and orthogonally adjacent, both pass `Marks.can_swap`
## (not empty, not a Stone, not a Lock; a Fused gem swaps, K6), and swapping them makes a match.
static func can_swap(data: BoardData, a: Vector2i, b: Vector2i, rules: GameRules) -> bool:
	if not data.in_bounds(a) or not data.in_bounds(b):
		return false
	if absi(a.x - b.x) + absi(a.y - b.y) != 1:
		return false
	if not Marks.can_swap(data.at(a)) or not Marks.can_swap(data.at(b)):
		return false
	return Matcher.would_match(data, a, b, rules)


## Every legal swap, each once as Vector4i(a.x, a.y, b.x, b.y) with `b` right of or below `a`,
## ordered by `a` in reading order, then right before down.
static func legal_swaps(data: BoardData, rules: GameRules) -> Array[Vector4i]:
	return _scan_swaps(data, rules, false)


## M9: true when at least one swap is legal. Stops at the first one found.
static func has_legal_swap(data: BoardData, rules: GameRules) -> bool:
	return not _scan_swaps(data, rules, true).is_empty()


## Swaps the whole contents of two cells (gem, mark, count, run) and emits `swapped` {a, b} with
## seat = data.owner. Does not check legality; callers check `can_swap` first.
static func swap(data: BoardData, a: Vector2i, b: Vector2i, sink: EventSink) -> void:
	var ca: Cell = data.at(a)
	var cb: Cell = data.at(b)
	if ca == null or cb == null:
		push_error("Board.swap: %s or %s is off the board" % [a, b])
		return
	var held: Cell = ca.clone()
	ca.copy_from(cb)
	cb.copy_from(held)
	sink.add(GameEvent.SWAPPED, data.owner, data.owner, {"a": a, "b": b})


## Empties `cells` whatever they hold (K10: Stones and marks go too, a Fuse without a blast) and
## emits one `removed` {cells (reading order, only cells that held something), reason}. Emits
## nothing when none held anything. Returns the cells it emptied, in reading order.
static func remove(data: BoardData, cells: Array[Vector2i], reason: StringName, sink: EventSink) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for v: Vector2i in BoardData.sort_reading(cells):
		var cell: Cell = data.at(v)
		if cell == null or (cell.is_empty() and not cell.has_mark()):
			continue
		cell.clear()
		out.append(v)
	if not out.is_empty():
		sink.add(GameEvent.REMOVED, data.owner, data.owner, {"cells": out.duplicate(), "reason": reason})
	return out


## K2, N1: everything falls straight down; each column then draws one gem per empty cell through
## `Refill.draw`. The first gem drawn lands lowest. Emits one `fell` {moves, spawned, next} when
## anything moved or spawned: moves are [from, to] pairs and spawned are [cell, gem] pairs, both in
## reading order of the destination cell, and next is the next-gem row afterwards. Returns true
## when anything moved or spawned.
static func collapse(data: BoardData, rules: GameRules, sink: EventSink) -> bool:
	var n: int = data.size()
	var came_from: PackedInt32Array = PackedInt32Array()
	came_from.resize(n)
	came_from.fill(-1)
	var spawned_gem: PackedInt32Array = PackedInt32Array()
	spawned_gem.resize(n)
	spawned_gem.fill(Gem.NONE)
	var changed: bool = false
	for c: int in range(data.cols):
		var low: int = data.rows - 1
		for r: int in range(data.rows - 1, -1, -1):
			var cell: Cell = data.at(Vector2i(c, r))
			if cell.is_empty():
				continue
			if r != low:
				var dest: Cell = data.at(Vector2i(c, low))
				dest.copy_from(cell)
				cell.clear()
				came_from[low * data.cols + c] = r * data.cols + c
				changed = true
			low -= 1
		for r: int in range(low, -1, -1):
			var g: int = Refill.draw(data, c, rules)
			var cell: Cell = data.at(Vector2i(c, r))
			cell.clear()
			cell.gem = g
			spawned_gem[r * data.cols + c] = g
			changed = true
	if not changed:
		return false
	var moves: Array = []
	var spawned: Array = []
	for i: int in range(n):
		if came_from[i] >= 0:
			moves.append([data.pos_of(came_from[i]), data.pos_of(i)])
		if spawned_gem[i] != Gem.NONE:
			spawned.append([data.pos_of(i), spawned_gem[i]])
	sink.add(GameEvent.FELL, data.owner, data.owner, {"moves": moves, "spawned": spawned, "next": data.next_row()})
	return true


## M9: the gems of the cells with no mark trade places until a swap is legal and no match stands.
## Marked cells keep their gem, mark, count and run, and no gem is added or lost. Each try:
## 1. Take the gems of the unmarked cells in reading order and shuffle them with
##    `SeedMix.shuffled(gems, SeedMix.derive(data.shuffle_seed, data.shuffle_count))`, then add 1
##    to `data.shuffle_count`.
## 2. Fill the unmarked cells in reading order. Each takes the first gem left in the shuffled list
##    that would not complete a line of `rules.match_line` with the cells to its left or above it
##    (marked cells included, a Stone never matching); when every gem left would, it takes the
##    first one.
## 3. The try succeeds when `Matcher.has_match` is false and `has_legal_swap` is true.
## A success emits one `reshuffle` {gems (every cell's gem afterwards, row-major)}. When none of
## `RESHUFFLE_TRIES` tries succeeds (M9a), every cell goes back to what it held before the call,
## with no event and no error; `shuffle_count` still advances once per try, so the outcome is the
## same on every replay. A board with no playable arrangement is a legal state: the caller checks
## `has_legal_swap` afterwards, and the seat may cast or pass.
static func reshuffle(data: BoardData, rules: GameRules, sink: EventSink) -> void:
	var free: PackedInt32Array = PackedInt32Array()
	var before: PackedInt32Array = PackedInt32Array()
	for i: int in range(data.size()):
		if data.cells[i].mark == Mark.NONE:
			free.append(i)
			before.append(data.cells[i].gem)
	var done: bool = false
	for _try: int in range(RESHUFFLE_TRIES):
		var gems: PackedInt32Array = PackedInt32Array()
		for i: int in free:
			gems.append(data.cells[i].gem)
		var left: PackedInt32Array = SeedMix.shuffled(gems, SeedMix.derive(data.shuffle_seed, data.shuffle_count))
		data.shuffle_count += 1
		for i: int in free:
			var v: Vector2i = data.pos_of(i)
			var pick: int = 0
			for k: int in range(left.size()):
				if not _completes_line(data, v, left[k], rules.match_line):
					pick = k
					break
			data.cells[i].gem = left[pick]
			left.remove_at(pick)
		if not Matcher.has_match(data, rules) and has_legal_swap(data, rules):
			done = true
			break
	if not done:
		for k: int in range(free.size()):
			data.cells[free[k]].gem = before[k]
		return
	sink.add(GameEvent.RESHUFFLE, data.owner, data.owner, {"gems": data.gems()})


## Contracts section 5 `cascade`, on one board for one scorer.
## 1. If the board has empty cells (after Harvest, Shatter or a blast), `collapse` first. Those
##    events carry wave 0.
## 2. Wave by wave: `Matcher.find`; stop when it finds none. Otherwise wave += 1, set `sink.wave`,
##    set each record's `wave` and `scorer = scorer.seat`, and emit `matched` {cells, colour, size}
##    per record with seat = scorer.seat. Then `Marks.crack_adjacent` on every matched cell (K4),
##    then one `remove` of every matched cell with reason match (a Fuse goes with its gem, K6).
## 3. If `scorer.seat >= 0`: call `scorer.score(record, sink)` per record in order. When it
##    returns false the duel is over (E17, E17a): the wave's matched cells are already removed;
##    set `stopped`, put `sink.wave` back to 0 and return at once, with no collapse, so nothing
##    falls. Then a line of `rules.extra_turn_line`+ sets `extra_turn` (M5) and a
##    line of `rules.surge_line`+ or wave `rules.surge_waves` sets `surge` (M7). Size is the
##    record's longest line (M2).
## 4. `collapse`, and go to the next wave.
## Before returning, `sink.wave` goes back to 0. With scorer seat -1 nothing scores and neither
## flag is set (K11, contracts section 7). A board with no empty cell and no standing match comes
## back unchanged with no events and `waves` 0, so the engine may call this after any step.
static func cascade(data: BoardData, scorer: CascadeScorer, rules: GameRules, sink: EventSink) -> CascadeResult:
	var res: CascadeResult = CascadeResult.new()
	sink.wave = 0
	if data.has_empty():
		collapse(data, rules, sink)
	var wave: int = 0
	while true:
		var records: Array[MatchRecord] = Matcher.find(data, rules)
		if records.is_empty():
			break
		if wave >= _MAX_WAVES:
			push_error("Board.cascade: still matching after %d waves" % _MAX_WAVES)
			break
		wave += 1
		sink.wave = wave
		res.waves = wave
		var matched: Array[Vector2i] = []
		for rec: MatchRecord in records:
			rec.wave = wave
			rec.scorer = scorer.seat
			sink.add(GameEvent.MATCHED, scorer.seat, data.owner, {"cells": rec.cells.duplicate(), "colour": rec.colour, "size": rec.size})
			matched.append_array(rec.cells)
			res.records.append(rec)
			res.longest = maxi(res.longest, rec.size)
		Marks.crack_adjacent(data, matched, sink)
		res.removed.append_array(remove(data, matched, GameEvent.REMOVED_MATCH, sink))
		if scorer.seat >= 0:
			for rec: MatchRecord in records:
				if not scorer.score(rec, sink):
					res.stopped = true
					sink.wave = 0
					return res
			for rec: MatchRecord in records:
				if rec.size >= rules.extra_turn_line:
					res.extra_turn = true
				if rec.size >= rules.surge_line:
					res.surge = true
			if wave >= rules.surge_waves:
				res.surge = true
		collapse(data, rules, sink)
	sink.wave = 0
	return res


## `legal_swaps` and `has_legal_swap` in one pass, the same rule as `can_swap` for every pair:
## each cell's match colour and swappability are read once per call, and a pair is checked by
## trading two entries of that colour list and looking only at the lines through those two cells.
## With `first_only` it stops at the first legal swap.
static func _scan_swaps(data: BoardData, rules: GameRules, first_only: bool) -> Array[Vector4i]:
	var out: Array[Vector4i] = []
	var n: int = data.size()
	var colours: PackedInt32Array = PackedInt32Array()
	var movable: PackedByteArray = PackedByteArray()
	colours.resize(n)
	movable.resize(n)
	for i: int in range(n):
		var cell: Cell = data.cells[i]
		colours[i] = cell.gem if Marks.can_match(cell) else Gem.NONE
		movable[i] = 1 if Marks.can_swap(cell) else 0
	for r: int in range(data.rows):
		for c: int in range(data.cols):
			var i: int = r * data.cols + c
			if movable[i] == 0:
				continue
			if c + 1 < data.cols and movable[i + 1] == 1 and _swap_makes_line(data, colours, c, r, c + 1, r, rules.match_line):
				out.append(Vector4i(c, r, c + 1, r))
				if first_only:
					return out
			if r + 1 < data.rows and movable[i + data.cols] == 1 and _swap_makes_line(data, colours, c, r, c, r + 1, rules.match_line):
				out.append(Vector4i(c, r, c, r + 1))
				if first_only:
					return out
	return out


## Trades the colours of (ac, ar) and (bc, br) in `colours`, checks for a line through either
## cell, and trades them back.
static func _swap_makes_line(data: BoardData, colours: PackedInt32Array, ac: int, ar: int, bc: int, br: int, line: int) -> bool:
	var ia: int = ar * data.cols + ac
	var ib: int = br * data.cols + bc
	var held: int = colours[ia]
	colours[ia] = colours[ib]
	colours[ib] = held
	var found: bool = _line_at(data, colours, ac, ar, line) or _line_at(data, colours, bc, br, line)
	colours[ib] = colours[ia]
	colours[ia] = held
	return found


static func _line_at(data: BoardData, colours: PackedInt32Array, c: int, r: int, line: int) -> bool:
	var g: int = colours[r * data.cols + c]
	if g == Gem.NONE:
		return false
	var across: int = 1
	var k: int = c - 1
	while k >= 0 and colours[r * data.cols + k] == g:
		across += 1
		k -= 1
	k = c + 1
	while k < data.cols and colours[r * data.cols + k] == g:
		across += 1
		k += 1
	if across >= line:
		return true
	var down: int = 1
	k = r - 1
	while k >= 0 and colours[k * data.cols + c] == g:
		down += 1
		k -= 1
	k = r + 1
	while k < data.rows and colours[k * data.cols + c] == g:
		down += 1
		k += 1
	return down >= line


## True when gem `g` at `v` would complete a line of `line` with the unbroken run of matchable
## cells of its colour straight to its left or straight above it.
static func _completes_line(data: BoardData, v: Vector2i, g: int, line: int) -> bool:
	if g == Gem.NONE:
		return false
	return _run_before(data, v, Vector2i(-1, 0), g) + 1 >= line or _run_before(data, v, Vector2i(0, -1), g) + 1 >= line


static func _run_before(data: BoardData, v: Vector2i, d: Vector2i, g: int) -> int:
	var n: int = 0
	var p: Vector2i = v + d
	while data.in_bounds(p):
		var cell: Cell = data.at(p)
		if not Marks.can_match(cell) or cell.gem != g:
			break
		n += 1
		p += d
	return n
