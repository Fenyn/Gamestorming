class_name BoardData
extends RefCounted
## One seat's board: `cols` x `rows` cells, row-major, row 0 at the top, plus one refill stream
## per column and a separate seeded source for reshuffles. Pure data and pure reads. The rules
## that change a board live in `Board`, `Matcher`, `Refill` and `Marks` (task G1).
## Nothing here assumes 8x8.

var cols: int = 0
var rows: int = 0
## The seat this board belongs to. Events about the board carry it as `board`.
var owner: int = 0
## Row-major: the cell at (col, row) is cells[row * cols + col].
var cells: Array[Cell] = []
## One stream per column, index = column.
var streams: Array[GemStream] = []
## Reshuffles draw from `SeedMix` with this seed and `shuffle_count` as the counter.
var shuffle_seed: int = 0
var shuffle_count: int = 0


## An empty board: every cell empty, every stream unseeded with no next gem.
static func make(num_cols: int, num_rows: int, owner_seat: int = 0) -> BoardData:
	var b: BoardData = BoardData.new()
	b.cols = num_cols
	b.rows = num_rows
	b.owner = owner_seat
	for i: int in range(num_cols * num_rows):
		b.cells.append(Cell.new())
	for c: int in range(num_cols):
		b.streams.append(GemStream.new())
	return b


func size() -> int:
	return cols * rows


func in_bounds(v: Vector2i) -> bool:
	return v.x >= 0 and v.y >= 0 and v.x < cols and v.y < rows


## Row-major index of a cell, -1 when out of bounds.
func index_of(v: Vector2i) -> int:
	if not in_bounds(v):
		return -1
	return v.y * cols + v.x


## The cell at a row-major index.
@warning_ignore("integer_division")
func pos_of(i: int) -> Vector2i:
	return Vector2i(i % cols, i / cols)


## The cell at `v`, or null when `v` is off the board.
func at(v: Vector2i) -> Cell:
	if not in_bounds(v):
		return null
	return cells[v.y * cols + v.x]


func at_index(i: int) -> Cell:
	if i < 0 or i >= cells.size():
		return null
	return cells[i]


## The gem at `v`; for a Stone, the gem it covers. NONE off the board.
func gem_at(v: Vector2i) -> int:
	var c: Cell = at(v)
	if c == null:
		return Gem.NONE
	return c.gem


func mark_at(v: Vector2i) -> int:
	var c: Cell = at(v)
	if c == null:
		return Mark.NONE
	return c.mark


## Sets the cell at `v` to a copy of `c`.
func put(v: Vector2i, c: Cell) -> void:
	var cell: Cell = at(v)
	if cell == null:
		push_error("BoardData.put: %s is off the board" % [v])
		return
	cell.copy_from(c)


## Every cell position in reading order: row 0 first, column 0 first.
func reading_order() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for r: int in range(rows):
		for c: int in range(cols):
			out.append(Vector2i(c, r))
	return out


## A row, left to right.
func row_cells(r: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if r < 0 or r >= rows:
		return out
	for c: int in range(cols):
		out.append(Vector2i(c, r))
	return out


## A column, top to bottom.
func column_cells(c: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if c < 0 or c >= cols:
		return out
	for r: int in range(rows):
		out.append(Vector2i(c, r))
	return out


## The orthogonal neighbours on the board, in reading order: up, left, right, down.
func neighbours(v: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d: Vector2i in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
		var n: Vector2i = v + d
		if in_bounds(n):
			out.append(n)
	return out


static func reading_less(a: Vector2i, b: Vector2i) -> bool:
	if a.y != b.y:
		return a.y < b.y
	return a.x < b.x


## A sorted copy of `list` in reading order. Duplicates are kept.
static func sort_reading(list: Array[Vector2i]) -> Array[Vector2i]:
	var out: Array[Vector2i] = list.duplicate()
	out.sort_custom(BoardData.reading_less)
	return out


## Cells holding `mark`, in reading order.
func cells_with_mark(m: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i: int in range(cells.size()):
		if cells[i].mark == m:
			out.append(pos_of(i))
	return out


func count_mark(m: int) -> int:
	var n: int = 0
	for c: Cell in cells:
		if c.mark == m:
			n += 1
	return n


## Cells showing gem `g`, in reading order. A Stone is not a gem, so a Stone's covered gem does
## not count. Locked and Fused gems do.
func cells_with_gem(g: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i: int in range(cells.size()):
		var c: Cell = cells[i]
		if c.gem == g and c.mark != Mark.STONE:
			out.append(pos_of(i))
	return out


func has_empty() -> bool:
	for c: Cell in cells:
		if c.gem == Gem.NONE:
			return true
	return false


## The gem id of every cell, row-major. Stones give the gem they cover.
func gems() -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for c: Cell in cells:
		out.append(c.gem)
	return out


## The next-gem row entry for a column, without drawing (ruling N1).
func next_gem(col: int) -> int:
	if col < 0 or col >= streams.size():
		return Gem.NONE
	return streams[col].next


## The whole next-gem row, left to right.
func next_row() -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for s: GemStream in streams:
		out.append(s.next)
	return out


func clone() -> BoardData:
	var b: BoardData = BoardData.new()
	b.cols = cols
	b.rows = rows
	b.owner = owner
	b.shuffle_seed = shuffle_seed
	b.shuffle_count = shuffle_count
	for c: Cell in cells:
		b.cells.append(c.clone())
	for s: GemStream in streams:
		b.streams.append(s.clone())
	return b


## A clone for a client: cells and the next-gem row only. Seeds, draw counts, scripted queues
## and the reshuffle source are zeroed.
func public_copy() -> BoardData:
	var b: BoardData = clone()
	b.shuffle_seed = 0
	b.shuffle_count = 0
	for i: int in range(b.streams.size()):
		b.streams[i] = streams[i].public_copy()
	return b


func equals(other: BoardData) -> bool:
	if other == null or cols != other.cols or rows != other.rows or owner != other.owner:
		return false
	if shuffle_seed != other.shuffle_seed or shuffle_count != other.shuffle_count:
		return false
	for i: int in range(cells.size()):
		if not cells[i].equals(other.cells[i]):
			return false
	for i: int in range(streams.size()):
		if not streams[i].equals(other.streams[i]):
			return false
	return true


## The full board, seeds, draw counts, queues and reshuffle source included: for saves and the
## referee. A client gets `public_copy`.
func to_dict() -> Dictionary:
	var cs: Array[Dictionary] = []
	for c: Cell in cells:
		cs.append(c.to_dict())
	var ss: Array[Dictionary] = []
	for s: GemStream in streams:
		ss.append(s.to_dict())
	return {"cols": cols, "rows": rows, "owner": owner, "cells": cs, "streams": ss,
		"shuffle_seed": shuffle_seed, "shuffle_count": shuffle_count}


static func from_dict(d: Dictionary) -> BoardData:
	var b: BoardData = BoardData.new()
	b.cols = int(d.get("cols", 0))
	b.rows = int(d.get("rows", 0))
	b.owner = int(d.get("owner", 0))
	b.shuffle_seed = int(d.get("shuffle_seed", 0))
	b.shuffle_count = int(d.get("shuffle_count", 0))
	var cs: Array = d.get("cells", [])
	for v: Variant in cs:
		var cd: Dictionary = v
		b.cells.append(Cell.from_dict(cd))
	var ss: Array = d.get("streams", [])
	for v: Variant in ss:
		var sd: Dictionary = v
		b.streams.append(GemStream.from_dict(sd))
	if b.cells.size() != b.cols * b.rows or b.streams.size() != b.cols:
		push_error("BoardData.from_dict: %d cells and %d streams for %dx%d" % [b.cells.size(), b.streams.size(), b.cols, b.rows])
	return b
