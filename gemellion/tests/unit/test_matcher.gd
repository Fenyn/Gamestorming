extends "res://tests/support/test_case.gd"
## Task G1: finding matches (rulings M1, M2, M3, K5, K6, E2). Each record is written as
## [cells in reading order, colour, size].

const Dsl = preload("res://tests/support/board_dsl.gd")


# --- find: lines ------------------------------------------------------------------------------

func test_m1_line_of_two_does_not_match() -> void:
	eq(_find("R R B\nB G Y"), [], "M1: two reds in a row are not a match")


func test_m1_line_of_three_matches() -> void:
	eq(_find("R R R\nB G Y"), [[[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)], Gem.RED, 3]], "M1: three reds in a row are one match of size 3")


func test_m1_column_of_three_on_the_bottom_edge_matches() -> void:
	eq(_find("B R\nG Y\nG R\nG B"), [[[Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3)], Gem.GREEN, 3]], "M1: a column ending on the last row matches")


func test_m1_size_is_the_line_length() -> void:
	var rows: Array[Array] = [
		["B R R R R", [[[Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0)], Gem.RED, 4]]],
		["R R R R R B", [[[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0)], Gem.RED, 5]]],
	]
	eq(_find_problems(rows), [], "M1: a line of 4 has size 4 and a line of 5 has size 5, at either edge")


func test_e2_skulls_match_like_a_colour() -> void:
	eq(_find("S S S\nR B G"), [[[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)], Gem.SKULL, 3]], "E2: three skulls are a match")


func test_empty_cells_never_match() -> void:
	eq(_find(".. .. ..\nR B G"), [], "a row of empty cells is not a line")


# --- find: shapes (M2) ------------------------------------------------------------------------

func test_m2_l_of_five_is_one_record_of_size_three() -> void:
	eq(_find("R B G\nR G B\nR R R"), [[[Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2)], Gem.RED, 3]],
		"M2: the column and the row share (0,2), so they are one record of five gems, each once, with size 3")


func test_m2_group_size_is_its_longest_line() -> void:
	var rows: Array[Array] = [
		["B R B G\nR R R Y\nG R B G\nY R G B",
			[[[Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(1, 3)], Gem.RED, 4]]],
		["G R B Y\nB R G B\nR R R R\nY G B G",
			[[[Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2)], Gem.RED, 4]]],
	]
	eq(_find_problems(rows), [], "M2: a row of 3 across a column of 4, and a column of 3 across a row of 4, both have size 4")


func test_m2_parallel_lines_that_share_no_gem_are_two_records() -> void:
	eq(_find("R R R\nR R R\nB G B"), [
		[[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)], Gem.RED, 3],
		[[Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)], Gem.RED, 3],
	], "M2: two red rows side by side touch but share no gem, so they are two records")


func test_records_are_ordered_by_their_first_cell() -> void:
	eq(_find("G Y R B\nR R R B\nY G Y B"), [
		[[Vector2i(3, 0), Vector2i(3, 1), Vector2i(3, 2)], Gem.BLUE, 3],
		[[Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)], Gem.RED, 3],
	], "the blue column starts at (3,0), before the red row at (0,1)")


# --- find: marks ------------------------------------------------------------------------------

func test_stone_never_matches() -> void:
	var rows: Array[Array] = [
		["R R Rs2", []],
		["Rs1 R R R", [[[Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)], Gem.RED, 3]]],
	]
	eq(_find_problems(rows), [], "a Stone over red neither completes a red line nor joins one beside it")


func test_k5_k6_locked_and_fused_gems_match() -> void:
	eq(_find("Rl2 Rf3 R"), [[[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)], Gem.RED, 3]], "K5, K6: a Locked red and a Fused red make a line with a red")


# --- has_match --------------------------------------------------------------------------------

func test_has_match_is_true_only_for_a_line_of_three() -> void:
	var rows: Array[Array] = [
		["R R B\nB G R", false],
		["B G R\nR R R", true],
		["B R\nG R\nY R", true],
		["R Rs1 R R", false],
		["Rl1 Rf2 R", true],
		[".. .. ..", false],
		["B R R\nR G B", false],
		["R B\nR G\nB Y\nR S", false],
	]
	eq(_has_match_problems(rows), [],
		"lines of 2, a Stone in the line, empty cells, and reds that only line up by wrapping past an edge give no match; a bottom row, a right-edge column and marked gems do")


# --- would_match ------------------------------------------------------------------------------

func test_m3_would_match_sees_a_line_made_at_either_cell() -> void:
	var rows: Array[Array] = [
		["R B R R\nG Y G Y", Vector2i(0, 0), Vector2i(1, 0), true],
		["R B R R\nG Y G Y", Vector2i(1, 0), Vector2i(0, 0), true],
		["R B\nB R\nR G", Vector2i(0, 1), Vector2i(1, 1), true],
		["R B R R\nG Y G Y", Vector2i(1, 0), Vector2i(1, 1), false],
		["R R B\nG Y R", Vector2i(2, 0), Vector2i(3, 0), false],
	]
	eq(_would_match_problems(rows), [],
		"the red moving into (1,0) makes R R R whichever cell is named first; a red moving into (0,1) makes a column; swapping B and Y makes nothing; a cell past the edge makes nothing")


func test_would_match_ignores_locks_and_a_moved_stone_still_cannot_match() -> void:
	var rows: Array[Array] = [
		["Rl2 B R R", Vector2i(0, 0), Vector2i(1, 0), true],
		["Rs2 B R R", Vector2i(0, 0), Vector2i(1, 0), false],
	]
	eq(_would_match_problems(rows), [], "a Locked red moved beside two reds would match (legality is Board's call); a Stone moved there would not")


func test_would_match_leaves_the_board_as_it_found_it() -> void:
	var b: BoardData = Dsl.parse("R B R R\nG Y G Y")
	Matcher.would_match(b, Vector2i(0, 0), Vector2i(1, 0), _rules())
	eq(Dsl.dump(b), "R B R R\nG Y G Y", "the trial swap is undone")


# --- helpers ---------------------------------------------------------------------------------

func _rules() -> GameRules:
	return GameRules.from_dict({"match_line": 3})


## `Matcher.find` on a DSL board, each record as [cells, colour, size].
func _find(text: String) -> Array:
	var out: Array = []
	for r: MatchRecord in Matcher.find(Dsl.parse(text), _rules()):
		out.append([r.cells, r.colour, r.size])
	return out


func _find_problems(rows: Array[Array]) -> Array[String]:
	var out: Array[String] = []
	for row: Array in rows:
		var text: String = row[0]
		var want: Array = row[1]
		var got: Array = _find(text)
		if got != want:
			out.append("%s: got %s, want %s" % [text.c_escape(), got, want])
	return out


func _has_match_problems(rows: Array[Array]) -> Array[String]:
	var out: Array[String] = []
	for row: Array in rows:
		var text: String = row[0]
		var want: bool = row[1]
		var got: bool = Matcher.has_match(Dsl.parse(text), _rules())
		if got != want:
			out.append("%s: got %s, want %s" % [text.c_escape(), got, want])
	return out


func _would_match_problems(rows: Array[Array]) -> Array[String]:
	var out: Array[String] = []
	for row: Array in rows:
		var text: String = row[0]
		var a: Vector2i = row[1]
		var b: Vector2i = row[2]
		var want: bool = row[3]
		var got: bool = Matcher.would_match(Dsl.parse(text), a, b, _rules())
		if got != want:
			out.append("%s %s-%s: got %s, want %s" % [text.c_escape(), a, b, got, want])
	return out
