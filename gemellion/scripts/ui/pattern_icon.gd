extends Control
## A class Pattern as a 16x16 diagram: a 5x5 grid of 2 px squares with 1 px gaps, the shape lit and
## the picked cell brightest. The shape comes from `Areas.pattern_cells` with the anchor at the grid
## centre, then the shape is centred in the grid. Palette colours only; no sprite.

const Pal = preload("res://scripts/ui/pal.gd")

const GRID: int = 5
const CELL: int = 2
const STEP: int = 3
const INSET: int = 1

## The class file's `pattern` object. Empty draws nothing.
var pattern: Dictionary = {}:
	set(v):
		pattern = v
		queue_redraw()


## The lit cells on the 5x5 grid after centring, and the anchor as the last entry.
func lit_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if pattern.is_empty():
		return out
	var anchor: Vector2i = Vector2i(GRID >> 1, GRID >> 1)
	var cells: Array[Vector2i] = Areas.pattern_cells(pattern, anchor, GRID, GRID, 0)
	if cells.is_empty():
		return out
	var lo: Vector2i = cells[0]
	var hi: Vector2i = cells[0]
	for v: Vector2i in cells:
		lo = Vector2i(mini(lo.x, v.x), mini(lo.y, v.y))
		hi = Vector2i(maxi(hi.x, v.x), maxi(hi.y, v.y))
	var shift: Vector2i = Vector2i(((GRID - (hi.x - lo.x + 1)) >> 1) - lo.x, ((GRID - (hi.y - lo.y + 1)) >> 1) - lo.y)
	for v: Vector2i in cells:
		if v != anchor:
			out.append(v + shift)
	out.append(anchor + shift)
	return out


func _draw() -> void:
	var lit: Array[Vector2i] = lit_cells()
	if lit.is_empty():
		return
	var anchor: Vector2i = lit[lit.size() - 1]
	for r: int in range(GRID):
		for c: int in range(GRID):
			var v: Vector2i = Vector2i(c, r)
			var colour: Color = Pal.RAISED
			if v == anchor:
				colour = Pal.BRIGHT
			elif lit.has(v):
				colour = Pal.RULE_LIT
			draw_rect(Rect2(INSET + c * STEP, INSET + r * STEP, CELL, CELL), colour)
