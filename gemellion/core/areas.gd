class_name Areas
extends RefCounted
## Which cells a step covers (design section 4 "Trigger and areas", rulings E14, E15). Owner:
## task G4b. Static only. Results are in reading order with no duplicates, clipped at the board
## edge with nothing wrapping (E15). Area and Pattern kinds are listed in `docs/api.md`.

## The owner flips this when its own tests pass; tests in other modules that call this one pend
## until then.
const IMPLEMENTED: bool = true

const ANCHORED_KINDS: Array[String] = ["pattern", "cell", "row", "column"]


## The cells `area` covers on `data` for a step anchored at `anchor`, using the caster's
## `pattern` when the area kind is "pattern". `extra_cells` adds Pattern cells beyond the shape
## (E14: Wall's extra Stones continue up the column). A "colour" filter in `area` keeps only gems
## of that colour; a Stone is never a gem of any colour. Empty cells are never returned.
static func cells(area: Dictionary, anchor: Vector2i, data: BoardData, pattern: Dictionary, extra_cells: int) -> Array[Vector2i]:
	var kind: String = str(area.get("kind", ""))
	var shape: Array[Vector2i] = []
	match kind:
		"cell":
			if data.in_bounds(anchor):
				shape.append(anchor)
		"row":
			shape = data.row_cells(anchor.y)
		"column":
			shape = data.column_cells(anchor.x)
		"pattern":
			shape = pattern_cells(pattern, anchor, data.cols, data.rows, extra_cells)
		"colour":
			var wanted: int = Gem.from_name(str(area.get("colour", "")))
			if wanted == Gem.NONE:
				return []
			return data.cells_with_gem(wanted)
		"mark":
			var found: Array[Vector2i] = []
			for v: Vector2i in data.cells_with_mark(Mark.from_name(str(area.get("mark", "")))):
				if data.gem_at(v) != Gem.NONE:
					found.append(v)
			return found
		_:
			push_error("Areas.cells: unknown area kind '%s'" % kind)
			return []
	var colour: int = Gem.NONE
	if area.has("colour"):
		colour = Gem.from_name(str(area["colour"]))
	var out: Array[Vector2i] = []
	for v: Vector2i in shape:
		var cell: Cell = data.at(v)
		if cell == null or cell.gem == Gem.NONE:
			continue
		if colour != Gem.NONE and (cell.gem != colour or cell.mark == Mark.STONE):
			continue
		out.append(v)
	return out


## The Pattern's cells for `anchor` on a `cols` x `rows` board, plus `extra_cells` beyond the
## shape, clipped at the edge (E14, E15). Does not look at what the cells hold.
## `column_from_bottom` (Mason, P1): any cell may be the anchor. The shape is the anchor and the
## `length - 1` cells straight above it; extra cells continue up the same column. Cells above row
## 0 are dropped. So on an 8x8 board every one of the 64 cells is an anchor with its own cell set;
## with length 3, an anchor in row 2 or below gives three cells, one in row 1 gives two (rows 0
## and 1) and one in row 0 gives one.
## `row` (Fencer): the anchor's whole row; extra cells add nothing.
static func pattern_cells(pattern: Dictionary, anchor: Vector2i, cols: int, rows: int, extra_cells: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if anchor.x < 0 or anchor.y < 0 or anchor.x >= cols or anchor.y >= rows:
		return out
	match str(pattern.get("kind", "")):
		"column_from_bottom":
			var length: int = int(pattern.get("length", 1))
			var top: int = anchor.y - (length - 1) - maxi(extra_cells, 0)
			for r: int in range(maxi(top, 0), anchor.y + 1):
				out.append(Vector2i(anchor.x, r))
		"row":
			for c: int in range(cols):
				out.append(Vector2i(c, anchor.y))
		_:
			push_error("Areas.pattern_cells: unknown Pattern kind '%s'" % str(pattern.get("kind", "")))
	return out


## The anchors a skill may be cast at, in reading order. Empty for a skill with no anchor. The
## anchored area is the area of the skill's first step whose area kind takes an anchor (pattern,
## cell, row, column). Every cell of `data` is a candidate; for each distinct set of cells that
## area covers before any colour filter (`pattern_cells` with 0 extra for a Pattern), only the
## first candidate in reading order is kept. A one-cell area keeps every cell. A column-from-bottom
## Pattern keeps every cell too, because clipping at the top edge gives each anchor a different
## cell set (P1): 64 anchors on an 8x8 board. A full-row Pattern keeps column 0 of each row.
## `data` is the board the anchor is picked on.
static func anchors(skill: SkillDef, pattern: Dictionary, data: BoardData) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var area: Dictionary = {}
	for st: Dictionary in skill.steps:
		var a: Variant = st.get("area", null)
		if typeof(a) == TYPE_DICTIONARY:
			var ad: Dictionary = a
			if ANCHORED_KINDS.has(str(ad.get("kind", ""))):
				area = ad
				break
	if area.is_empty():
		return out
	var seen: Dictionary = {}
	for v: Vector2i in data.reading_order():
		var covered: Array[Vector2i] = []
		match str(area["kind"]):
			"cell":
				covered = [v]
			"row":
				covered = data.row_cells(v.y)
			"column":
				covered = data.column_cells(v.x)
			_:
				covered = pattern_cells(pattern, v, data.cols, data.rows, 0)
		var key: String = str(covered)
		if seen.has(key):
			continue
		seen[key] = true
		out.append(v)
	return out
