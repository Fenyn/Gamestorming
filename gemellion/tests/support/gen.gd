extends RefCounted
## Seeded generators for property tests (docs/testing.md section 5). Load it by path:
##   const Gen = preload("res://tests/support/gen.gd")
## Everything here is a pure function of its seed. Boards get one seeded stream per column, built
## here rather than through `Refill`, so a generator never leans on the code a property checks.

## The design weights: red, blue, green, yellow 22 each, skull 12 (N2).
const WEIGHTS: Array[int] = [22, 22, 22, 22, 12]
const MARKS: Array[int] = [Mark.STONE, Mark.LOCK, Mark.FUSE]


## The design numbers on a `cols` x `rows` board, fixed here so tuning `data/rules.json` never
## moves a property.
static func rules(cols: int = 8, rows: int = 8) -> GameRules:
	return GameRules.from_dict({"board_cols": cols, "board_rows": rows, "match_line": 3, "extra_turn_line": 4,
		"surge_line": 5, "surge_waves": 3,
		"gem_weights": {"red": 22, "blue": 22, "green": 22, "yellow": 22, "skull": 12}})


## A whole number in lo .. hi from `seed_value` and `salt`.
static func between(seed_value: int, salt: int, lo: int, hi: int) -> int:
	return lo + SeedMix.roll(seed_value, salt, hi - lo + 1)


## Any board: each cell is empty with chance `empty_pct` percent, otherwise a gem from `colours`,
## and a gem carries a Stone, Lock or Fuse (1 to 3 left, placed in run 0 to 3) with chance
## `mark_pct` percent. It may hold standing matches and empty cells.
static func board(seed_value: int, cols: int, rows: int, colours: Array[int], mark_pct: int, empty_pct: int) -> BoardData:
	var b: BoardData = BoardData.make(cols, rows, 0)
	var k: int = 100
	for i: int in range(cols * rows):
		var roll_empty: int = SeedMix.roll(seed_value, k, 100)
		var g: int = colours[SeedMix.roll(seed_value, k + 1, colours.size())]
		var roll_mark: int = SeedMix.roll(seed_value, k + 2, 100)
		var m: int = MARKS[SeedMix.roll(seed_value, k + 3, MARKS.size())]
		var turns: int = 1 + SeedMix.roll(seed_value, k + 4, 3)
		var run: int = SeedMix.roll(seed_value, k + 5, 4)
		k += 6
		if roll_empty < empty_pct:
			continue
		if roll_mark < mark_pct:
			b.cells[i] = Cell.make(g, m, turns, run)
		else:
			b.cells[i] = Cell.make(g)
	seed_streams(b, seed_value)
	return b


## A full board with no standing match, built cell by cell: each cell takes the first colour,
## from a seeded start in `colours`, that does not complete a line of 3 with the run to its left
## or above it. Marks go on afterwards as in `board`; a Stone can only break a line, and a Lock
## or Fuse keeps its gem's colour, so no match stands. Null when `colours` is too small for
## that, with the seed and the reason added to `skipped`.
static func settled(seed_value: int, cols: int, rows: int, colours: Array[int], mark_pct: int, skipped: Array[String]) -> BoardData:
	var b: BoardData = BoardData.make(cols, rows, 0)
	var k: int = 100
	for i: int in range(cols * rows):
		var v: Vector2i = b.pos_of(i)
		var start: int = SeedMix.roll(seed_value, k, colours.size())
		var roll_mark: int = SeedMix.roll(seed_value, k + 1, 100)
		var m: int = MARKS[SeedMix.roll(seed_value, k + 2, MARKS.size())]
		var turns: int = 1 + SeedMix.roll(seed_value, k + 3, 3)
		var run: int = SeedMix.roll(seed_value, k + 4, 4)
		k += 5
		var placed: bool = false
		for j: int in range(colours.size()):
			var g: int = colours[(start + j) % colours.size()]
			if _run_before(b, v, Vector2i(-1, 0), g) < 2 and _run_before(b, v, Vector2i(0, -1), g) < 2:
				b.cells[i] = Cell.make(g)
				placed = true
				break
		if not placed:
			skipped.append("seed %d: filtered out, no colour fits %s without a line" % [seed_value, v])
			return null
		if roll_mark < mark_pct:
			b.cells[i].mark = m
			b.cells[i].turns = turns
			b.cells[i].applied_run = run
	seed_streams(b, seed_value)
	return b


## Gives every column of `b` its own seeded stream with the design weights, the shown gem set.
static func seed_streams(b: BoardData, seed_value: int) -> void:
	var w: PackedInt32Array = PackedInt32Array(WEIGHTS)
	for c: int in range(b.cols):
		var s: int = SeedMix.derive(seed_value, 7000 + c)
		b.streams[c] = GemStream.make(s, 1, GemStream.seeded(s, 0, w))
	b.shuffle_seed = SeedMix.derive(seed_value, 9001)
	b.shuffle_count = 0


## Plain gems of `colour` straight from `v` in direction `d`, `v` itself not counted. A Stone or an
## empty cell ends the run.
static func _run_before(b: BoardData, v: Vector2i, d: Vector2i, colour: int) -> int:
	var n: int = 0
	var p: Vector2i = v + d
	while b.in_bounds(p):
		var c: Cell = b.at(p)
		if c.gem != colour or c.mark == Mark.STONE:
			break
		n += 1
		p += d
	return n
