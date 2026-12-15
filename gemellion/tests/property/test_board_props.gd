extends "res://tests/support/test_case.gd"
## Task G1: rules of the board that hold for every input, over a fixed list of seeds. Every
## failure names its seed, so `Gen.board(seed, ...)` rebuilds the case. The oracles here are slow
## scans written from the rulings, not calls into the code they check.

const Gen = preload("res://tests/support/gen.gd")
const Dsl = preload("res://tests/support/board_dsl.gd")

const SEEDS: Array[int] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 17, 19, 23, 29, 31, 37, 41, 43, 47, 53, 59,
	61, 67, 71, 73, -5, -1000003]
const LINE: int = 3
const TWO: Array[int] = [Gem.RED, Gem.BLUE]
const THREE: Array[int] = [Gem.RED, Gem.BLUE, Gem.SKULL]
const FOUR: Array[int] = [Gem.RED, Gem.BLUE, Gem.GREEN, Gem.YELLOW]
const RIGHT_DOWN: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1)]
## The event types G1's modules emit, each of which the wire check must see at least once.
const G1_TYPES: Array[String] = ["swapped", "matched", "cracked", "removed", "fell", "mark_placed", "mark_tick",
	"mark_expired", "mark_changed"]


# --- cascade ---------------------------------------------------------------------------------

func test_cascade_leaves_no_standing_match_and_no_empty_cell() -> void:
	var problems: Array[String] = []
	for s: int in SEEDS:
		var b: BoardData = _any_board(s, 3, 8, 15, 15)
		var marks_before: Array[int] = _mark_counts(b)
		var sink: EventSink = EventSink.new()
		var res: CascadeResult = Board.cascade(b, CascadeScorer.new(s & 1), Gen.rules(b.cols, b.rows), sink)
		if not _brute_records(b).is_empty():
			problems.append("seed %d: a match stands after the cascade:\n%s" % [s, Dsl.dump(b)])
		if b.has_empty():
			problems.append("seed %d: an empty cell is left:\n%s" % [s, Dsl.dump(b)])
		if res.stopped or sink.wave != 0:
			problems.append("seed %d: stopped %s, sink wave %d" % [s, res.stopped, sink.wave])
		var after: Array[int] = _mark_counts(b)
		for m: int in [Mark.STONE, Mark.LOCK, Mark.FUSE]:
			if after[m] > marks_before[m]:
				problems.append("seed %d: %d %s marks became %d" % [s, marks_before[m], Mark.name_of(m), after[m]])
	eq(problems, [] as Array[String], "after any cascade no match stands, no cell is empty, and no mark appears from nowhere")


func test_cascade_on_a_clone_gives_the_same_events_and_board_and_leaves_the_original_alone() -> void:
	var problems: Array[String] = []
	for s: int in SEEDS:
		var b: BoardData = _any_board(s, 3, 8, 15, 15)
		var copy: BoardData = b.clone()
		var untouched: BoardData = b.clone()
		var sink_a: EventSink = EventSink.new()
		var sink_b: EventSink = EventSink.new()
		var rules: GameRules = Gen.rules(b.cols, b.rows)
		Board.cascade(b, CascadeScorer.new(0), rules, sink_a)
		if not copy.equals(untouched):
			problems.append("seed %d: cascading the original changed its clone" % s)
		Board.cascade(copy, CascadeScorer.new(0), rules, sink_b)
		if _wire(sink_a) != _wire(sink_b):
			problems.append("seed %d: the clone's events differ" % s)
		if not b.equals(copy):
			problems.append("seed %d: the clone ends on another board" % s)
	eq(problems, [] as Array[String], "the same board and streams always give the same cascade, and a clone shares nothing")


# --- matcher ---------------------------------------------------------------------------------

func test_matcher_find_agrees_with_a_brute_force_scan() -> void:
	var problems: Array[String] = []
	var found: int = 0
	for s: int in SEEDS:
		var colours: Array[int] = TWO if s % 2 == 0 else THREE
		var b: BoardData = Gen.board(s, Gen.between(s, 1, 1, 7), Gen.between(s, 2, 1, 7), colours, 20, 10)
		var want: Array = _brute_records(b)
		var got: Array = []
		for r: MatchRecord in Matcher.find(b, Gen.rules(b.cols, b.rows)):
			got.append([r.cells, r.colour, r.size])
		found += want.size()
		if got != want:
			problems.append("seed %d:\n%s\ngot  %s\nwant %s" % [s, Dsl.dump(b), got, want])
	eq(problems, [] as Array[String], "Matcher.find gives the brute-force records: cells, colour and longest line, in order")
	check(found >= 30, "the generated boards held %d matches in all, enough to exercise the oracle" % found)


# --- swaps -----------------------------------------------------------------------------------

func test_legal_swaps_agree_with_every_adjacent_pair_through_can_swap() -> void:
	var problems: Array[String] = []
	var legal: int = 0
	for s: int in SEEDS:
		var b: BoardData = _any_board(s, 2, 7, 25, 10)
		var rules: GameRules = Gen.rules(b.cols, b.rows)
		var want: Array[Vector4i] = []
		for a: Vector2i in b.reading_order():
			for d: Vector2i in RIGHT_DOWN:
				if Board.can_swap(b, a, a + d, rules):
					want.append(Vector4i(a.x, a.y, a.x + d.x, a.y + d.y))
				if Board.can_swap(b, a, a + d, rules) != Board.can_swap(b, a + d, a, rules):
					problems.append("seed %d: can_swap %s-%s depends on the order" % [s, a, a + d])
		var got: Array[Vector4i] = Board.legal_swaps(b, rules)
		legal += got.size()
		if got != want:
			problems.append("seed %d:\n%s\ngot  %s\nwant %s" % [s, Dsl.dump(b), got, want])
		if Board.has_legal_swap(b, rules) != not want.is_empty():
			problems.append("seed %d: has_legal_swap says %s with %d legal swaps" % [s, Board.has_legal_swap(b, rules), want.size()])
	eq(problems, [] as Array[String], "legal_swaps lists exactly the pairs can_swap allows, in order, and has_legal_swap agrees")
	check(legal >= 30, "the generated boards held %d legal swaps in all" % legal)


func test_can_swap_agrees_with_a_brute_force_swap_on_settled_boards() -> void:
	var problems: Array[String] = []
	var skipped: Array[String] = []
	var used: int = 0
	for s: int in SEEDS:
		var colours: Array[int] = [TWO, THREE, FOUR, Gem.ALL][absi(s) % 4]
		var b: BoardData = Gen.settled(s, Gen.between(s, 1, 2, 7), Gen.between(s, 2, 2, 7), colours, 20, skipped)
		if b == null:
			continue
		used += 1
		var before: String = Dsl.dump(b)
		var rules: GameRules = Gen.rules(b.cols, b.rows)
		for a: Vector2i in b.reading_order():
			for d: Vector2i in RIGHT_DOWN:
				if not b.in_bounds(a + d):
					continue
				var want: bool = _brute_legal(b, a, a + d)
				if Board.can_swap(b, a, a + d, rules) != want:
					problems.append("seed %d: can_swap %s-%s should be %s on\n%s" % [s, a, a + d, want, before])
		if Dsl.dump(b) != before:
			problems.append("seed %d: checking swaps changed the board" % s)
	eq(problems, [] as Array[String], "M3, K5, K6: a swap is legal exactly when neither gem is empty, Stone or Locked and the swapped board shows a line")
	check(used >= 20, "at least 20 seeds gave a settled board; filtered: %s" % [skipped])


# --- create (N3) -----------------------------------------------------------------------------

func test_n3_create_never_yields_a_standing_match_or_a_board_without_a_legal_swap() -> void:
	var problems: Array[String] = []
	var reshuffled: int = 0
	var reshuffled_8x8: Array[int] = []
	for s: int in SEEDS:
		for size: Vector2i in [Vector2i(8, 8), Vector2i(5, 5), Vector2i(4, 3), Vector2i(3, 3)]:
			var rules: GameRules = Gen.rules(size.x, size.y)
			var b: BoardData = Board.create(s & 1, s, rules)
			var label: String = "seed %d %dx%d" % [s, size.x, size.y]
			if b.cols != size.x or b.rows != size.y or b.has_empty() or b.count_mark(Mark.NONE) != b.size():
				problems.append("%s: not a full board of plain gems" % label)
			if not _brute_records(b).is_empty():
				problems.append("%s: a match stands:\n%s" % [label, Dsl.dump(b)])
			if not _brute_has_legal_swap(b):
				problems.append("%s: no legal swap:\n%s" % [label, Dsl.dump(b)])
			if not Board.create(s & 1, s, rules).equals(b):
				problems.append("%s: a second create with the same seed differs" % label)
			if b.shuffle_count > 0:
				reshuffled += 1
				if size == Vector2i(8, 8):
					reshuffled_8x8.append(s)
	eq(problems, [] as Array[String], "N3: every new board is full, has no standing match and has a legal swap, and the same seed gives it again")
	check(reshuffled >= 1, "the seeds sent %d boards through the reshuffle step" % reshuffled)
	eq(reshuffled_8x8, [] as Array[int], "N3: the fill redraws any gem that would complete a line across or down, so no 8x8 board needed the reshuffle step")


# --- reshuffle (M9) ---------------------------------------------------------------------------

func test_m9_reshuffle_keeps_marks_and_the_gem_mix_and_ends_playable() -> void:
	var problems: Array[String] = []
	var skipped: Array[String] = []
	for s: int in SEEDS:
		var b: BoardData = Gen.settled(s, Gen.between(s, 1, 5, 8), Gen.between(s, 2, 5, 8), Gem.ALL, 15, skipped)
		if b == null:
			continue
		var marked: Array[String] = _marked_tokens(b)
		var mix: Array[int] = _plain_counts(b)
		var sink: EventSink = EventSink.new()
		Board.reshuffle(b, Gen.rules(b.cols, b.rows), sink)
		if _marked_tokens(b) != marked:
			problems.append("seed %d: a marked cell moved or changed" % s)
		if _plain_counts(b) != mix:
			problems.append("seed %d: the gem mix went from %s to %s" % [s, mix, _plain_counts(b)])
		if not _brute_records(b).is_empty() or not _brute_has_legal_swap(b):
			problems.append("seed %d: ends with a match or with no legal swap:\n%s" % [s, Dsl.dump(b)])
		var ev: Array[GameEvent] = sink.of_type(GameEvent.RESHUFFLE)
		if sink.count() != 1 or ev.size() != 1 or ev[0].data["gems"] != b.gems():
			problems.append("seed %d: wanted one reshuffle event holding the board's gems" % s)
		else:
			problems.append_array(_wire_problems(ev[0], "seed %d" % s))
	eq(problems, [] as Array[String], "M9: marked cells stay, no gem is added or lost, and the board ends playable with one event")
	eq(skipped, [] as Array[String], "five colours always settle a board")


# --- collapse (K2, N1) ------------------------------------------------------------------------

func test_k2_collapse_keeps_each_columns_contents_in_order_and_fills_the_rest() -> void:
	var problems: Array[String] = []
	for s: int in SEEDS:
		var b: BoardData = _any_board(s, 1, 7, 20, 30)
		var before: Array[PackedStringArray] = _column_tokens(b)
		var empties: int = 0
		for c: Cell in b.cells:
			if c.is_empty():
				empties += 1
		var sink: EventSink = EventSink.new()
		var moved: bool = Board.collapse(b, Gen.rules(b.cols, b.rows), sink)
		var after: Array[PackedStringArray] = _column_tokens(b)
		for c: int in range(b.cols):
			var kept: PackedStringArray = after[c].slice(after[c].size() - before[c].size())
			if kept != before[c]:
				problems.append("seed %d column %d: %s fell as %s" % [s, c, before[c], kept])
			for r: int in range(b.rows - before[c].size()):
				if b.at(Vector2i(c, r)).has_mark() or b.at(Vector2i(c, r)).is_empty():
					problems.append("seed %d: (%d,%d) should hold a new plain gem" % [s, c, r])
		var fell: Array[GameEvent] = sink.of_type(GameEvent.FELL)
		var spawned: int = 0 if fell.is_empty() else (fell[0].data["spawned"] as Array).size()
		if spawned != empties or moved != (empties > 0) or fell.size() != (1 if empties > 0 else 0):
			problems.append("seed %d: %d empty cells, %d spawned, moved %s, %d fell events" % [s, empties, spawned, moved, fell.size()])
	eq(problems, [] as Array[String], "K2: each column keeps its contents, marks included, in order at the bottom, and one gem spawns per empty cell")


# --- events on the wire ------------------------------------------------------------------------

func test_board_events_survive_the_wire_with_their_types() -> void:
	var problems: Array[String] = []
	var seen: Array[String] = []
	for s: int in SEEDS:
		var b: BoardData = _any_board(s, 4, 7, 30, 5)
		var rules: GameRules = Gen.rules(b.cols, b.rows)
		var sink: EventSink = EventSink.new()
		Board.swap(b, Vector2i(0, 0), Vector2i(1, 0), sink)
		Board.cascade(b, CascadeScorer.new(0), rules, sink)
		Marks.place(b, Vector2i(0, 0), Mark.LOCK, 2, 3, sink)
		var fuses: Array[Vector2i] = Marks.tick_run_end(b, 9, sink)
		if not fuses.is_empty():
			Marks.blast(b, fuses[0], sink)
		Board.cascade(b, CascadeScorer.nobody(), rules, sink)
		Marks.reset_thaw(b, 3, 9, sink)
		for e: GameEvent in sink.events:
			if not seen.has(String(e.type)):
				seen.append(String(e.type))
			problems.append_array(_wire_problems(e, "seed %d" % s))
	eq(problems, [] as Array[String], "every event keeps its data shapes through to_dict and from_dict: cells as Vector2i, names as StringName, int lists packed")
	var missing: Array[String] = []
	for t: String in G1_TYPES:
		if not seen.has(t):
			missing.append(t)
	eq(missing, [] as Array[String], "the seeds produced every event type G1 emits")


# --- oracles -----------------------------------------------------------------------------------

## The colour a cell can match as, from the rulings: a gem with no Stone over it (M1, K5, K6).
func _colour(b: BoardData, v: Vector2i) -> int:
	var c: Cell = b.at(v)
	if c == null or c.gem == Gem.NONE or c.mark == Mark.STONE:
		return Gem.NONE
	return c.gem


## Every match as [cells, colour, size], found by marking each window of 3 one-colour cells
## across and down, then joining marked cells that sit beside each other in a marked direction.
func _brute_records(b: BoardData) -> Array:
	var across: PackedByteArray = PackedByteArray()
	var down: PackedByteArray = PackedByteArray()
	across.resize(b.size())
	down.resize(b.size())
	across.fill(0)
	down.fill(0)
	for v: Vector2i in b.reading_order():
		var g: int = _colour(b, v)
		if g == Gem.NONE:
			continue
		if _window(b, v, Vector2i(1, 0), g):
			for k: int in range(LINE):
				across[b.index_of(v + Vector2i(k, 0))] = 1
		if _window(b, v, Vector2i(0, 1), g):
			for k: int in range(LINE):
				down[b.index_of(v + Vector2i(0, k))] = 1
	var seen: PackedByteArray = PackedByteArray()
	seen.resize(b.size())
	seen.fill(0)
	var out: Array = []
	for i: int in range(b.size()):
		if seen[i] == 1 or (across[i] == 0 and down[i] == 0):
			continue
		var g: int = _colour(b, b.pos_of(i))
		var group: Array[Vector2i] = []
		var todo: Array[int] = [i]
		seen[i] = 1
		while not todo.is_empty():
			var x: int = todo.pop_back()
			var p: Vector2i = b.pos_of(x)
			group.append(p)
			for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				var q: Vector2i = p + d
				if not b.in_bounds(q) or _colour(b, q) != g:
					continue
				var y: int = b.index_of(q)
				var joined: bool = (d.y == 0 and across[x] == 1 and across[y] == 1) or (d.x == 0 and down[x] == 1 and down[y] == 1)
				if joined and seen[y] == 0:
					seen[y] = 1
					todo.append(y)
		var cells: Array[Vector2i] = BoardData.sort_reading(group)
		var longest: int = 0
		for p: Vector2i in cells:
			if across[b.index_of(p)] == 1:
				longest = maxi(longest, 1 + _count(b, p, Vector2i(-1, 0), g) + _count(b, p, Vector2i(1, 0), g))
			if down[b.index_of(p)] == 1:
				longest = maxi(longest, 1 + _count(b, p, Vector2i(0, -1), g) + _count(b, p, Vector2i(0, 1), g))
		out.append([cells, g, longest])
	return out


func _window(b: BoardData, v: Vector2i, d: Vector2i, g: int) -> bool:
	for k: int in range(LINE):
		if _colour(b, v + d * k) != g:
			return false
	return true


func _count(b: BoardData, v: Vector2i, d: Vector2i, g: int) -> int:
	var n: int = 0
	var p: Vector2i = v + d
	while _colour(b, p) == g:
		n += 1
		p += d
	return n


## M3, K5, K6 on a board with no standing match: both cells hold a gem with no Stone or Lock,
## and the board with their contents swapped shows a line.
func _brute_legal(b: BoardData, a: Vector2i, c: Vector2i) -> bool:
	for v: Vector2i in [a, c]:
		var cell: Cell = b.at(v)
		if cell.gem == Gem.NONE or cell.mark == Mark.STONE or cell.mark == Mark.LOCK:
			return false
	var t: BoardData = b.clone()
	var held: Cell = t.at(a).clone()
	t.at(a).copy_from(t.at(c))
	t.at(c).copy_from(held)
	return not _brute_records(t).is_empty()


func _brute_has_legal_swap(b: BoardData) -> bool:
	for a: Vector2i in b.reading_order():
		for d: Vector2i in RIGHT_DOWN:
			if b.in_bounds(a + d) and _brute_legal(b, a, a + d):
				return true
	return false


# --- helpers ---------------------------------------------------------------------------------

## A board from `Gen.board` with sides between `lo` and `hi` and four or five colours.
func _any_board(s: int, lo: int, hi: int, mark_pct: int, empty_pct: int) -> BoardData:
	var colours: Array[int] = FOUR if s % 2 == 0 else Gem.ALL
	return Gen.board(s, Gen.between(s, 1, lo, hi), Gen.between(s, 2, lo, hi), colours, mark_pct, empty_pct)


func _mark_counts(b: BoardData) -> Array[int]:
	var out: Array[int] = [0, 0, 0, 0, 0]
	for c: Cell in b.cells:
		out[c.mark] += 1
	return out


func _plain_counts(b: BoardData) -> Array[int]:
	var out: Array[int] = [0, 0, 0, 0, 0, 0]
	for c: Cell in b.cells:
		if not c.has_mark():
			out[c.gem] += 1
	return out


## The DSL token of every marked cell, row-major, "-" for an unmarked one.
func _marked_tokens(b: BoardData) -> Array[String]:
	var out: Array[String] = []
	for c: Cell in b.cells:
		out.append(Dsl.token(c) if c.has_mark() else "-")
	return out


## Each column's non-empty tokens, top to bottom.
func _column_tokens(b: BoardData) -> Array[PackedStringArray]:
	var out: Array[PackedStringArray] = []
	for c: int in range(b.cols):
		var col: PackedStringArray = PackedStringArray()
		for v: Vector2i in b.column_cells(c):
			if not b.at(v).is_empty():
				col.append(Dsl.token(b.at(v)))
		out.append(col)
	return out


func _wire(sink: EventSink) -> Array:
	var out: Array = []
	for e: GameEvent in sink.events:
		out.append(e.to_dict())
	return out


## Differences in value or type between an event's data and the data `from_dict(to_dict())`
## gives back, which is the shape screens and replays read.
func _wire_problems(e: GameEvent, label: String) -> Array[String]:
	var back: GameEvent = GameEvent.from_dict(e.to_dict())
	return _shape_problems(e.data, back.data, "%s %s" % [label, e.type])


func _shape_problems(got: Variant, want: Variant, path: String) -> Array[String]:
	var out: Array[String] = []
	if typeof(got) != typeof(want):
		out.append("%s: %s is a %s, the wire gives a %s" % [path, got, type_string(typeof(got)), type_string(typeof(want))])
		return out
	match typeof(got):
		TYPE_ARRAY:
			var ga: Array = got
			var wa: Array = want
			if ga.get_typed_builtin() != wa.get_typed_builtin() or ga.size() != wa.size():
				out.append("%s: %s is not shaped like %s" % [path, ga, wa])
				return out
			for i: int in range(ga.size()):
				out.append_array(_shape_problems(ga[i], wa[i], "%s[%d]" % [path, i]))
		TYPE_DICTIONARY:
			var gd: Dictionary = got
			var wd: Dictionary = want
			var keys: Array = gd.keys()
			keys.sort()
			for k: Variant in keys:
				if not wd.has(k):
					out.append("%s: key %s is lost on the wire" % [path, k])
					continue
				out.append_array(_shape_problems(gd[k], wd[k], "%s.%s" % [path, k]))
		_:
			if got != want:
				out.append("%s: %s came back as %s" % [path, got, want])
	return out
