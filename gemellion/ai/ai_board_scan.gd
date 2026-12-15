extends RefCounted
## First-wave reads of a board for the AI (task G6), with no clone and no events. Private to `ai/`:
## load it by path. It answers three questions on a grid of match colours: what one swap lines up,
## what the best swap on a board is worth, and which cells the other seat's swaps need. Cascades,
## refills and everything after the first wave are left to the sims.
##
## A cell's match colour is its gem when `Marks.can_match` allows it and `Gem.NONE` otherwise. A
## swap is legal when both cells pass `Marks.can_swap` and a line of `match_line` forms through
## either cell, the same test `Board.can_swap` makes. A swap of two gems of one colour changes
## nothing and is skipped. Lines through one cell share it (M2): their gems count once and the
## size is the longest line.

const Valuation = preload("res://ai/ai_valuation.gd")


## The best first-wave value among the legal swaps on `data`, as `val` values lines. 0 when no
## swap is legal. A pair is valued only when some cell next to it already has the colour that
## would arrive beside it, which no line can do without.
static func best_swap(data: BoardData, val: Valuation) -> float:
	var cols: int = data.cols
	var rows: int = data.rows
	var colours: PackedInt32Array = PackedInt32Array()
	var movable: PackedByteArray = PackedByteArray()
	_grid(data, colours, movable)
	var best: float = 0.0
	for r: int in range(rows):
		var up: bool = r >= 1
		var down: bool = r + 1 < rows
		for c: int in range(cols):
			var i: int = r * cols + c
			if movable[i] == 0:
				continue
			var ga: int = colours[i]
			var left: bool = c >= 1
			var right: bool = c + 1 < cols
			if right and movable[i + 1] == 1 and colours[i + 1] != ga:
				var gb: int = colours[i + 1]
				if (left and colours[i - 1] == gb) or (up and colours[i - cols] == gb) or (down and colours[i + cols] == gb) \
						or (c + 2 < cols and colours[i + 2] == ga) or (up and colours[i + 1 - cols] == ga) or (down and colours[i + 1 + cols] == ga):
					best = maxf(best, _pair(colours, cols, rows, i, i + 1, val))
			if down and movable[i + cols] == 1 and colours[i + cols] != ga:
				var gb: int = colours[i + cols]
				if (up and colours[i - cols] == gb) or (left and colours[i - 1] == gb) or (right and colours[i + 1] == gb) \
						or (r + 2 < rows and colours[i + 2 * cols] == ga) or (left and colours[i + cols - 1] == ga) or (right and colours[i + cols + 1] == ga):
					best = maxf(best, _pair(colours, cols, rows, i, i + cols, val))
	return best


## The match colour of every cell of `data`, row-major: the gem, or `Gem.NONE` for an empty cell
## or a Stone. A new array the caller may change.
static func colours_of(data: BoardData) -> PackedInt32Array:
	return _colours(data)


## The first-wave value of swapping `a` and `b` on `data`, whose match colours are `colours`
## (`colours_of`, left as it was on return). Every Fuse the lines take adds `defuse` divided by
## its count, and every Stone next to a line adds `crack` once.
@warning_ignore("integer_division")
static func swap_value(data: BoardData, colours: PackedInt32Array, a: Vector2i, b: Vector2i, val: Valuation, defuse: float, crack: float) -> float:
	var cols: int = data.cols
	var rows: int = data.rows
	var ia: int = data.index_of(a)
	var ib: int = data.index_of(b)
	if ia < 0 or ib < 0:
		return 0.0
	var value: float = _pair(colours, cols, rows, ia, ib, val)
	if value == 0.0 or (defuse == 0.0 and crack == 0.0) or not _has_mark(data):
		return value
	var ga: int = colours[ia]
	colours[ia] = colours[ib]
	colours[ib] = ga
	var line: PackedInt32Array = _line_cells(colours, cols, rows, ia, val.match_line)
	line.append_array(_line_cells(colours, cols, rows, ib, val.match_line))
	colours[ib] = colours[ia]
	colours[ia] = ga
	var stones: Dictionary = {}
	for k: int in line:
		var cell: Cell = data.cells[_source(k, ia, ib)]
		if cell.mark == Mark.FUSE:
			value += defuse / float(maxi(cell.turns, 1))
		var kc: int = k % cols
		var kr: int = k / cols
		for d: Vector2i in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
			var nc: int = kc + d.x
			var nr: int = kr + d.y
			if nc < 0 or nr < 0 or nc >= cols or nr >= rows:
				continue
			var n: int = nr * cols + nc
			if data.cells[_source(n, ia, ib)].mark == Mark.STONE and not stones.has(n):
				stones[n] = true
				value += crack
	return value


## The value of the lines of `match_line` or more that stand through any of `cells` (indices) on
## a `cols` x `rows` grid of match colours: each gem once, one Extra turn and one Surge at most.
static func standing_value(colours: PackedInt32Array, cols: int, rows: int, cells: PackedInt32Array, val: Valuation) -> float:
	var seen: PackedByteArray = PackedByteArray()
	seen.resize(colours.size())
	seen.fill(0)
	var v: float = 0.0
	var longest: int = 0
	var skulls: int = 0
	for i: int in cells:
		var runs: Vector2i = _runs(colours, cols, rows, i)
		longest = maxi(longest, _longest(runs, val.match_line))
		for k: int in _line_cells(colours, cols, rows, i, val.match_line):
			if seen[k] == 1:
				continue
			seen[k] = 1
			v += val.gem_value[colours[k]]
			if colours[k] == Gem.SKULL:
				skulls += 1
	if longest >= val.extra_line:
		v += val.extra
	if longest >= val.surge_line:
		v += val.surge
	if val.lethal_skulls > 0 and skulls >= val.lethal_skulls:
		v += val.win
	return v


## For each cell index of `data`, the value of the best legal swap that cell is needed for, as
## `val` values lines. Two lists: [0] counts only the two swapped cells (what a Lock there would
## stop), [1] also every cell of the lines the swap makes (what a Stone there would stop).
static func block_values(data: BoardData, val: Valuation) -> Array[PackedFloat64Array]:
	var cols: int = data.cols
	var rows: int = data.rows
	var by_swap: PackedFloat64Array = PackedFloat64Array()
	var by_line: PackedFloat64Array = PackedFloat64Array()
	by_swap.resize(data.size())
	by_line.resize(data.size())
	by_swap.fill(0.0)
	by_line.fill(0.0)
	var colours: PackedInt32Array = PackedInt32Array()
	var movable: PackedByteArray = PackedByteArray()
	_grid(data, colours, movable)
	for r: int in range(rows):
		for c: int in range(cols):
			var i: int = r * cols + c
			if movable[i] == 0:
				continue
			if c + 1 < cols and movable[i + 1] == 1 and colours[i] != colours[i + 1]:
				_note_block(colours, cols, rows, i, i + 1, val, by_swap, by_line)
			if r + 1 < rows and movable[i + cols] == 1 and colours[i] != colours[i + cols]:
				_note_block(colours, cols, rows, i, i + cols, val, by_swap, by_line)
	return [by_swap, by_line]


static func _note_block(colours: PackedInt32Array, cols: int, rows: int, ia: int, ib: int, val: Valuation,
		by_swap: PackedFloat64Array, by_line: PackedFloat64Array) -> void:
	var value: float = _pair(colours, cols, rows, ia, ib, val)
	if value <= 0.0:
		return
	by_swap[ia] = maxf(by_swap[ia], value)
	by_swap[ib] = maxf(by_swap[ib], value)
	by_line[ia] = maxf(by_line[ia], value)
	by_line[ib] = maxf(by_line[ib], value)
	var ga: int = colours[ia]
	colours[ia] = colours[ib]
	colours[ib] = ga
	var line: PackedInt32Array = _line_cells(colours, cols, rows, ia, val.match_line)
	line.append_array(_line_cells(colours, cols, rows, ib, val.match_line))
	colours[ib] = colours[ia]
	colours[ia] = ga
	for k: int in line:
		by_line[k] = maxf(by_line[k], value)


## Trades the colours of `ia` and `ib`, values the lines through both, and trades them back.
static func _pair(colours: PackedInt32Array, cols: int, rows: int, ia: int, ib: int, val: Valuation) -> float:
	var ga: int = colours[ia]
	var gb: int = colours[ib]
	colours[ia] = gb
	colours[ib] = ga
	var la: Vector2i = _runs(colours, cols, rows, ia)
	var lb: Vector2i = _runs(colours, cols, rows, ib)
	colours[ia] = ga
	colours[ib] = gb
	return _lines_value(gb, la, ga, lb, val)


## The value of the lines through two swapped cells: `g1` with runs `l1` at the first, `g2` with
## `l2` at the second. One Extra turn and one Surge at most (M6, M7).
static func _lines_value(g1: int, l1: Vector2i, g2: int, l2: Vector2i, val: Valuation) -> float:
	var line: int = val.match_line
	var gems1: int = _gems(l1, line)
	var gems2: int = _gems(l2, line)
	if gems1 == 0 and gems2 == 0:
		return 0.0
	var longest: int = maxi(_longest(l1, line), _longest(l2, line))
	var v: float = float(gems1) * val.gem_value[g1] + float(gems2) * val.gem_value[g2]
	if longest >= val.extra_line:
		v += val.extra
	if longest >= val.surge_line:
		v += val.surge
	var skulls: int = 0
	if g1 == Gem.SKULL:
		skulls += gems1
	if g2 == Gem.SKULL:
		skulls += gems2
	if val.lethal_skulls > 0 and skulls >= val.lethal_skulls:
		v += val.win
	return v


## Gems in the lines through one cell with runs `l` (x across, y down): each line of `line` or
## more counts, and the shared cell counts once.
static func _gems(l: Vector2i, line: int) -> int:
	var across: bool = l.x >= line
	var down: bool = l.y >= line
	if across and down:
		return l.x + l.y - 1
	if across:
		return l.x
	if down:
		return l.y
	return 0


static func _longest(l: Vector2i, line: int) -> int:
	var out: int = 0
	if l.x >= line:
		out = l.x
	if l.y >= line:
		out = maxi(out, l.y)
	return out


## The run lengths of the colour at index `i`: x across its row, y down its column. (0, 0) when the
## cell can't match.
@warning_ignore("integer_division")
static func _runs(colours: PackedInt32Array, cols: int, rows: int, i: int) -> Vector2i:
	var g: int = colours[i]
	if g == Gem.NONE:
		return Vector2i.ZERO
	var c: int = i % cols
	var r: int = i / cols
	var across: int = 1
	var k: int = c - 1
	while k >= 0 and colours[r * cols + k] == g:
		across += 1
		k -= 1
	k = c + 1
	while k < cols and colours[r * cols + k] == g:
		across += 1
		k += 1
	var down: int = 1
	k = r - 1
	while k >= 0 and colours[k * cols + c] == g:
		down += 1
		k -= 1
	k = r + 1
	while k < rows and colours[k * cols + c] == g:
		down += 1
		k += 1
	return Vector2i(across, down)


## The cell indices of the lines of `line` or more through index `i`, the shared cell once.
@warning_ignore("integer_division")
static func _line_cells(colours: PackedInt32Array, cols: int, rows: int, i: int, line: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var g: int = colours[i]
	if g == Gem.NONE:
		return out
	var c: int = i % cols
	var r: int = i / cols
	var left: int = c
	while left - 1 >= 0 and colours[r * cols + left - 1] == g:
		left -= 1
	var right: int = c
	while right + 1 < cols and colours[r * cols + right + 1] == g:
		right += 1
	var top: int = r
	while top - 1 >= 0 and colours[(top - 1) * cols + c] == g:
		top -= 1
	var bottom: int = r
	while bottom + 1 < rows and colours[(bottom + 1) * cols + c] == g:
		bottom += 1
	if right - left + 1 >= line:
		for k: int in range(left, right + 1):
			out.append(r * cols + k)
	if bottom - top + 1 >= line:
		for k: int in range(top, bottom + 1):
			if k != r or right - left + 1 < line:
				out.append(k * cols + c)
	return out


## Where the content now at index `k` came from, once `ia` and `ib` have traded places.
static func _source(k: int, ia: int, ib: int) -> int:
	if k == ia:
		return ib
	if k == ib:
		return ia
	return k


static func _colours(data: BoardData) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	out.resize(data.size())
	for i: int in range(data.size()):
		var cell: Cell = data.cells[i]
		out[i] = cell.gem if Marks.can_match(cell) else Gem.NONE
	return out


## Fills `colours` with each cell's match colour and `movable` with 1 where `Marks.can_swap`.
static func _grid(data: BoardData, colours: PackedInt32Array, movable: PackedByteArray) -> void:
	var n: int = data.size()
	colours.resize(n)
	movable.resize(n)
	for i: int in range(n):
		var cell: Cell = data.cells[i]
		colours[i] = cell.gem if Marks.can_match(cell) else Gem.NONE
		movable[i] = 1 if Marks.can_swap(cell) else 0


static func _has_mark(data: BoardData) -> bool:
	for cell: Cell in data.cells:
		if cell.mark != Mark.NONE:
			return true
	return false
