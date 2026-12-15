class_name Marks
extends RefCounted
## The rules for Stone, Lock, Fuse and Fog on a board (rulings K1 to K10). Owner: task G1.
## Static only. Mark ids are in `Mark`. Every mark counts its board owner's runs (K1). Events go
## to the sink with `board = data.owner` and `seat = data.owner`; the engine sets the cause.

## The owner flips this when its own tests pass; tests in other modules that call this one pend
## until then.
const IMPLEMENTED: bool = true


## K5 and the Stone keyword: false for an empty cell, a Stone or a Lock. A Fused gem swaps (K6).
static func can_swap(cell: Cell) -> bool:
	if cell == null or cell.is_empty():
		return false
	return cell.mark != Mark.STONE and cell.mark != Mark.LOCK


## False for an empty cell or a Stone. Locked and Fused gems match (K5, K6).
static func can_match(cell: Cell) -> bool:
	if cell == null or cell.is_empty():
		return false
	return cell.mark != Mark.STONE


## K9: puts `mark` with `turns` on the gem at `v`, replacing any mark there, recording `run` as
## `applied_run`. A Stone keeps the gem in `gem` (K3). Emits `mark_placed` {cell, mark, turns}.
## Does nothing to an empty cell or an off-board `v`.
static func place(data: BoardData, v: Vector2i, mark: int, turns: int, run: int, sink: EventSink) -> void:
	var cell: Cell = data.at(v)
	if cell == null or cell.is_empty():
		return
	cell.mark = mark
	cell.turns = turns
	cell.applied_run = run
	sink.add(GameEvent.MARK_PLACED, data.owner, data.owner, {"cell": v, "mark": mark, "turns": turns})


## K3, K4: every Stone orthogonally next to a cell in `matched` turns back into the gem it covers
## (`Cell.clear_mark`). Emits `cracked` {cell, gem} once per Stone, in reading order. Returns the
## cracked cells in reading order. Called before the matched cells are removed, so a cracked gem
## first matches in the next wave.
static func crack_adjacent(data: BoardData, matched: Array[Vector2i], sink: EventSink) -> Array[Vector2i]:
	var near: PackedByteArray = PackedByteArray()
	near.resize(data.size())
	near.fill(0)
	for m: Vector2i in matched:
		if not data.in_bounds(m):
			continue
		for n: Vector2i in data.neighbours(m):
			near[data.index_of(n)] = 1
	var out: Array[Vector2i] = []
	for i: int in range(data.size()):
		var cell: Cell = data.cells[i]
		if near[i] == 0 or cell.mark != Mark.STONE:
			continue
		var v: Vector2i = data.pos_of(i)
		cell.clear_mark()
		out.append(v)
		sink.add(GameEvent.CRACKED, data.owner, data.owner, {"cell": v, "gem": cell.gem})
	return out


## K1, T1, K7a: the first of the two passes of contracts section 5 END OF RUN step 3, for the
## board of the seat whose run `run` ends. Every mark counts down first, and nothing blasts in
## this pass. In reading order, each mark whose `applied_run` is not `run` counts down 1 and emits
## `mark_tick` {cell, mark, turns (after)}; a Stone, Lock or Fog that reaches 0 then loses its mark
## and emits `mark_expired` {cell, mark, gem} before the next cell ticks. A thawed Stone shows the
## gem it covered (K3). A Fuse at 0 keeps its mark. Returns the cells whose Fuse reached 0 in this
## pass, in reading order (K8). The engine runs the second pass: each Fuse at 0 blasts, in reading
## order, skipping any Fuse an earlier blast removed. Does not blast, does not cascade.
static func tick_run_end(data: BoardData, run: int, sink: EventSink) -> Array[Vector2i]:
	var fuses: Array[Vector2i] = []
	for i: int in range(data.size()):
		var cell: Cell = data.cells[i]
		if cell.mark == Mark.NONE or cell.applied_run == run:
			continue
		var v: Vector2i = data.pos_of(i)
		var mark: int = cell.mark
		cell.turns = maxi(cell.turns - 1, 0)
		sink.add(GameEvent.MARK_TICK, data.owner, data.owner, {"cell": v, "mark": mark, "turns": cell.turns})
		if cell.turns > 0:
			continue
		if mark == Mark.FUSE:
			fuses.append(v)
		else:
			cell.clear_mark()
			sink.add(GameEvent.MARK_EXPIRED, data.owner, data.owner, {"cell": v, "mark": mark, "gem": cell.gem})
	return fuses


## K7, board part only: removes the Fuse at `v` with its gem and Shatters its orthogonal
## neighbours, whatever they hold (K10; a neighbour Fuse goes without a blast). Emits one `removed`
## {cells, reason blast} with the Fuse cell and the neighbours that held something, in reading
## order, and returns those cells. Does not collapse. In the second pass of END OF RUN step 3
## (K7a) the engine emits `fuse_blast` and deals the damage before calling this, and skips a
## listed cell whose Fuse an earlier blast removed (the cell holds no Fuse any more).
static func blast(data: BoardData, v: Vector2i, sink: EventSink) -> Array[Vector2i]:
	if not data.in_bounds(v):
		return []
	var cells: Array[Vector2i] = [v]
	cells.append_array(data.neighbours(v))
	return Board.remove(data, cells, GameEvent.REMOVED_BLAST, sink)


## E16: every Stone on the board goes back to `turns`, with `applied_run` set to `run` (T1: a
## count set in a run does not tick at that run's end). Emits `mark_changed` {cell, mark, turns}
## per Stone in reading order. Returns how many Stones it reset.
static func reset_thaw(data: BoardData, turns: int, run: int, sink: EventSink) -> int:
	var n: int = 0
	for i: int in range(data.size()):
		var cell: Cell = data.cells[i]
		if cell.mark != Mark.STONE:
			continue
		cell.turns = turns
		cell.applied_run = run
		n += 1
		sink.add(GameEvent.MARK_CHANGED, data.owner, data.owner, {"cell": data.pos_of(i), "mark": Mark.STONE, "turns": turns})
	return n
