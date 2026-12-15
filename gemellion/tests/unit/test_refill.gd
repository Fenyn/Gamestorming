extends "res://tests/support/test_case.gd"
## Task G1: the per-column refill streams (rulings N1, N2) and the re-seed a sim uses to hide
## everything past the next-gem row.

const Dsl = preload("res://tests/support/board_dsl.gd")

## How many gems of each column's future the stream checks compare.
const LOOK: int = 12


# --- draw and peek (N1) -----------------------------------------------------------------------

func test_n1_draw_takes_the_shown_gem_of_its_own_column() -> void:
	var b: BoardData = Dsl.parse("R B\nG Y")
	Dsl.script_columns(b, ["YS", "GB"])
	eq(Refill.draw(b, 1, _rules()), Gem.GREEN, "N1: column 1 gives the green it showed")
	eq(Dsl.next_row(b), "Y B", "column 1 now shows its blue; column 0 still shows its yellow")


func test_n1_peek_shows_the_next_gem_without_drawing() -> void:
	var b: BoardData = Dsl.parse("R B\nG Y")
	Dsl.script_columns(b, ["YS", "GB"])
	eq([Refill.peek(b, 0), Refill.peek(b, 0)], [Gem.YELLOW, Gem.YELLOW], "peeking twice shows the same yellow")
	eq(Refill.draw(b, 0, _rules()), Gem.YELLOW, "and the draw after it still gives that yellow")


# --- setup (N1, N2) ---------------------------------------------------------------------------

func test_n1_setup_shows_a_next_gem_in_every_column() -> void:
	var b: BoardData = BoardData.make(8, 1)
	Refill.setup(b, 5, _rules())
	eq(_columns_without_next(b), 0, "N1: after setup every column's next gem is on show")


func test_n1_setup_gives_each_column_its_own_stream() -> void:
	var b: BoardData = BoardData.make(8, 1)
	Refill.setup(b, 5, _rules())
	eq(_equal_column_pairs(_futures(b, 0)), 0, "N1: no two of the eight columns have the same next 12 gems")


func test_setup_with_the_same_seed_gives_the_same_streams() -> void:
	var a: BoardData = BoardData.make(6, 1)
	var b: BoardData = BoardData.make(6, 1)
	var c: BoardData = BoardData.make(6, 1)
	Refill.setup(a, 9, _rules())
	Refill.setup(b, 9, _rules())
	Refill.setup(c, 10, _rules())
	check(a.equals(b), "seed 9 twice gives the same streams and reshuffle source")
	check(not a.equals(c), "seed 10 gives other streams")


func test_n2_seeded_gem_reads_the_weights_in_gem_order() -> void:
	var rows: Array[Array] = [
		[{"red": 1, "blue": 0, "green": 0, "yellow": 0, "skull": 0}, Gem.RED],
		[{"red": 0, "blue": 1, "green": 0, "yellow": 0, "skull": 0}, Gem.BLUE],
		[{"red": 0, "blue": 0, "green": 0, "yellow": 0, "skull": 1}, Gem.SKULL],
	]
	eq(_only_gem_problems(rows), [], "N2: with all the weight on one gem, every seeded draw is that gem")


func test_n2_draws_use_the_rules_weights() -> void:
	var b: BoardData = BoardData.make(3, 1)
	var only_yellow: GameRules = GameRules.from_dict({"gem_weights": {"red": 0, "blue": 0, "green": 0, "yellow": 5, "skull": 0}})
	Refill.setup(b, 5, only_yellow)
	eq(Dsl.next_row(b), "Y Y Y", "N2: the shown gems follow the rules' weights")
	eq([Refill.draw(b, 0, only_yellow), Refill.draw(b, 0, only_yellow)], [Gem.YELLOW, Gem.YELLOW], "and so does every draw after them")


# --- reseed_hidden (fair AI) ------------------------------------------------------------------

func test_reseed_hidden_keeps_the_next_gem_row() -> void:
	var b: BoardData = _seeded_board()
	var shown: String = Dsl.next_row(b)
	Refill.reseed_hidden(b, 77)
	eq(Dsl.next_row(b), shown, "N1: both players saw this row, so a sim keeps it")


func test_reseed_hidden_changes_every_column_past_the_shown_gem() -> void:
	var b: BoardData = _seeded_board()
	var before: Array[PackedInt32Array] = _futures(b, 1)
	Refill.reseed_hidden(b, 77)
	eq(_unchanged_columns(before, _futures(b, 1)), 0, "no column keeps the 11 gems after its shown one")


func test_reseed_hidden_gives_each_column_its_own_future() -> void:
	var b: BoardData = _seeded_board()
	Refill.reseed_hidden(b, 77)
	eq(_equal_column_pairs(_futures(b, 1)), 0, "no two columns share their hidden gems")


func test_reseed_hidden_with_one_sample_seed_gives_one_future() -> void:
	var a: BoardData = _seeded_board()
	var b: BoardData = a.clone()
	var c: BoardData = a.clone()
	Refill.reseed_hidden(a, 77)
	Refill.reseed_hidden(b, 77)
	Refill.reseed_hidden(c, 78)
	check(a.equals(b), "sample seed 77 twice gives the same streams and reshuffle source")
	check(not a.equals(c), "sample seed 78 gives another")


func test_reseed_hidden_drops_scripted_gems() -> void:
	var b: BoardData = Dsl.parse("R")
	Dsl.script_column(b, 0, "RGB")
	Refill.reseed_hidden(b, 77)
	eq(b.streams[0].upcoming(3, PackedInt32Array([0, 0, 0, 0, 1])), PackedInt32Array([Gem.RED, Gem.SKULL, Gem.SKULL]),
		"the shown red stays; the scripted G and B were hidden, so seeded draws (all skull here) replace them")


func test_reseed_hidden_moves_the_reshuffle_source() -> void:
	var real: BoardData = Board.create(0, 31, _rules())
	var sim: BoardData = real.clone()
	Refill.reseed_hidden(sim, 77)
	Board.reshuffle(real, _rules(), EventSink.new())
	Board.reshuffle(sim, _rules(), EventSink.new())
	check(Dsl.dump(real) != Dsl.dump(sim), "a sim's reshuffle does not show the real one")


# --- helpers ---------------------------------------------------------------------------------

func _rules() -> GameRules:
	return GameRules.from_dict({"board_cols": 8, "board_rows": 8,
		"gem_weights": {"red": 22, "blue": 22, "green": 22, "yellow": 22, "skull": 12}})


func _seeded_board() -> BoardData:
	var b: BoardData = BoardData.make(8, 1)
	Refill.setup(b, 5, _rules())
	return b


## Each column's next `LOOK` gems, dropping the first `skip`.
func _futures(b: BoardData, skip: int) -> Array[PackedInt32Array]:
	var out: Array[PackedInt32Array] = []
	for s: GemStream in b.streams:
		out.append(s.upcoming(LOOK, _rules().gem_weights).slice(skip))
	return out


func _equal_column_pairs(futures: Array[PackedInt32Array]) -> int:
	var n: int = 0
	for i: int in range(futures.size()):
		for j: int in range(i + 1, futures.size()):
			if futures[i] == futures[j]:
				n += 1
	return n


func _unchanged_columns(before: Array[PackedInt32Array], after: Array[PackedInt32Array]) -> int:
	var n: int = 0
	for i: int in range(before.size()):
		if before[i] == after[i]:
			n += 1
	return n


func _columns_without_next(b: BoardData) -> int:
	var n: int = 0
	for c: int in range(b.cols):
		if not Gem.is_gem(b.next_gem(c)):
			n += 1
	return n


## Rows of [gem_weights, the one gem they allow]; checks the first 16 seeded gems of two seeds.
func _only_gem_problems(rows: Array[Array]) -> Array[String]:
	var out: Array[String] = []
	for row: Array in rows:
		var w: Dictionary = row[0]
		var want: int = row[1]
		var r: GameRules = GameRules.from_dict({"gem_weights": w})
		for s: int in [3, 40]:
			for i: int in range(16):
				var got: int = Refill.seeded_gem(s, i, r)
				if got != want:
					out.append("%s seed %d index %d: got %s, want %s" % [w, s, i, Gem.name_of(got), Gem.name_of(want)])
	return out
