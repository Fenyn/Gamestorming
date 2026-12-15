class_name Matcher
extends RefCounted
## Finding matches (rulings M1, M2). Owner: task G1. Static only, reads the board, changes nothing.
## A cell can match when `Marks.can_match` says so: Stones never match, Locked and Fused gems do.

## The owner flips this when its own tests pass; tests in other modules that call this one pend
## until then.
const IMPLEMENTED: bool = true


## M1, M2: every straight line of `rules.match_line` or more gems of one colour, with lines of
## one colour that share a gem joined into one record. A record's cells are in reading order,
## each once; its size is its longest line. Records are ordered by their first cell in reading
## order. `wave` and `scorer` are left at 0 and -1 for the cascade to set.
static func find(data: BoardData, rules: GameRules) -> Array[MatchRecord]:
	var colours: PackedInt32Array = _colours(data)
	var n: int = data.size()
	var in_row: PackedInt32Array = PackedInt32Array()
	var in_col: PackedInt32Array = PackedInt32Array()
	in_row.resize(n)
	in_row.fill(-1)
	in_col.resize(n)
	in_col.fill(-1)
	var lengths: PackedInt32Array = PackedInt32Array()
	for r: int in range(data.rows):
		var c: int = 0
		while c < data.cols:
			var start: int = r * data.cols + c
			var end: int = c + 1
			while end < data.cols and colours[r * data.cols + end] == colours[start]:
				end += 1
			if colours[start] != Gem.NONE and end - c >= rules.match_line:
				for k: int in range(c, end):
					in_row[r * data.cols + k] = lengths.size()
				lengths.append(end - c)
			c = end
	for c: int in range(data.cols):
		var r: int = 0
		while r < data.rows:
			var start: int = r * data.cols + c
			var end: int = r + 1
			while end < data.rows and colours[end * data.cols + c] == colours[start]:
				end += 1
			if colours[start] != Gem.NONE and end - r >= rules.match_line:
				for k: int in range(r, end):
					in_col[k * data.cols + c] = lengths.size()
				lengths.append(end - r)
			r = end

	var parent: PackedInt32Array = PackedInt32Array()
	for l: int in range(lengths.size()):
		parent.append(l)
	for i: int in range(n):
		if in_row[i] >= 0 and in_col[i] >= 0:
			var a: int = _root(parent, in_row[i])
			var b: int = _root(parent, in_col[i])
			if a != b:
				parent[maxi(a, b)] = mini(a, b)

	var record_of: PackedInt32Array = PackedInt32Array()
	record_of.resize(lengths.size())
	record_of.fill(-1)
	var out: Array[MatchRecord] = []
	for i: int in range(n):
		var line: int = in_row[i] if in_row[i] >= 0 else in_col[i]
		if line < 0:
			continue
		var root: int = _root(parent, line)
		if record_of[root] < 0:
			record_of[root] = out.size()
			var rec: MatchRecord = MatchRecord.new()
			rec.colour = colours[i]
			out.append(rec)
		out[record_of[root]].cells.append(data.pos_of(i))
	for l: int in range(lengths.size()):
		var rec: MatchRecord = out[record_of[_root(parent, l)]]
		rec.size = maxi(rec.size, lengths[l])
	return out


## True when any match stands on the board.
static func has_match(data: BoardData, rules: GameRules) -> bool:
	var colours: PackedInt32Array = _colours(data)
	for r: int in range(data.rows):
		var run: int = 0
		for c: int in range(data.cols):
			var g: int = colours[r * data.cols + c]
			if g != Gem.NONE and c > 0 and g == colours[r * data.cols + c - 1]:
				run += 1
			else:
				run = 1
			if g != Gem.NONE and run >= rules.match_line:
				return true
	for c: int in range(data.cols):
		var run: int = 0
		for r: int in range(data.rows):
			var g: int = colours[r * data.cols + c]
			if g != Gem.NONE and r > 0 and g == colours[(r - 1) * data.cols + c]:
				run += 1
			else:
				run = 1
			if g != Gem.NONE and run >= rules.match_line:
				return true
	return false


## True when swapping the contents of `a` and `b` would make a match. Ignores whether the cells
## may be swapped; `Board.can_swap` checks that. Leaves the board as it found it.
static func would_match(data: BoardData, a: Vector2i, b: Vector2i, rules: GameRules) -> bool:
	if not data.in_bounds(a) or not data.in_bounds(b):
		return false
	var colours: PackedInt32Array = _colours(data)
	var ia: int = data.index_of(a)
	var ib: int = data.index_of(b)
	var at_a: int = colours[ib]
	colours[ib] = colours[ia]
	colours[ia] = at_a
	return _line_through(data, colours, a, rules.match_line) or _line_through(data, colours, b, rules.match_line)


## The colour each cell can match as, row-major: NONE for an empty cell or a Stone.
static func _colours(data: BoardData) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	out.resize(data.size())
	for i: int in range(data.size()):
		var cell: Cell = data.cells[i]
		out[i] = cell.gem if Marks.can_match(cell) else Gem.NONE
	return out


static func _line_through(data: BoardData, colours: PackedInt32Array, v: Vector2i, line: int) -> bool:
	var g: int = colours[data.index_of(v)]
	if g == Gem.NONE:
		return false
	var across: int = 1 + _run(data, colours, v, Vector2i(-1, 0), g) + _run(data, colours, v, Vector2i(1, 0), g)
	var down: int = 1 + _run(data, colours, v, Vector2i(0, -1), g) + _run(data, colours, v, Vector2i(0, 1), g)
	return across >= line or down >= line


## How many cells past `v` in direction `d` hold colour `g`, without a gap.
static func _run(data: BoardData, colours: PackedInt32Array, v: Vector2i, d: Vector2i, g: int) -> int:
	var n: int = 0
	var p: Vector2i = v + d
	while data.in_bounds(p) and colours[data.index_of(p)] == g:
		n += 1
		p += d
	return n


static func _root(parent: PackedInt32Array, l: int) -> int:
	var x: int = l
	while parent[x] != x:
		x = parent[x]
	return x
