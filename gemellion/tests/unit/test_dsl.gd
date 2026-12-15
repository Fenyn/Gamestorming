extends "res://tests/support/test_case.gd"
## Task 0C: the board DSL every board test builds on (contracts section 3).

const Dsl = preload("res://tests/support/board_dsl.gd")
const SEEDS: Array[int] = [0, 1, 2, 3, 5, 8, 13, 21, 34, 55, 89, 144, 233, 377, 610, 987, 1597, 2584, 4181, 6765,
	10946, 17711, -1, -42]
const TOKENS: Array[String] = ["..", "R", "B", "G", "Y", "S", "Rs3", "Bl2", "Gf1", "Yo2", "Sf9@4", "Rs12@0", "Ys1@17"]


func test_parse_reads_gems_marks_counts_and_empties() -> void:
	var b: BoardData = Dsl.parse("R Rs3 ..\nBl2 Gf3 S")
	eq([b.cols, b.rows], [3, 2], "two rows of three tokens make a 3x2 board")
	eq([b.gem_at(Vector2i(0, 0)), b.mark_at(Vector2i(0, 0))], [Gem.RED, Mark.NONE], "R is a plain red gem")
	eq([b.gem_at(Vector2i(1, 0)), b.mark_at(Vector2i(1, 0)), b.at(Vector2i(1, 0)).turns], [Gem.RED, Mark.STONE, 3], "Rs3 is a Stone over red with 3 left")
	check(b.at(Vector2i(2, 0)).is_empty() and not b.at(Vector2i(2, 0)).has_mark(), ".. is an empty cell with no mark")
	eq([b.gem_at(Vector2i(0, 1)), b.mark_at(Vector2i(0, 1)), b.at(Vector2i(0, 1)).turns], [Gem.BLUE, Mark.LOCK, 2], "Bl2 is a Lock on blue with 2 left")
	eq([b.gem_at(Vector2i(1, 1)), b.mark_at(Vector2i(1, 1)), b.at(Vector2i(1, 1)).turns], [Gem.GREEN, Mark.FUSE, 3], "Gf3 is a Fuse on green with 3 left")
	eq([b.gem_at(Vector2i(2, 1)), b.mark_at(Vector2i(2, 1))], [Gem.SKULL, Mark.NONE], "S is a skull")


func test_parse_reads_the_run_a_mark_was_placed_in() -> void:
	var b: BoardData = Dsl.parse("Rf1@4 Rf1")
	eq(b.at(Vector2i(0, 0)).applied_run, 4, "@4 records run 4 as the run the mark was placed in (T1)")
	eq(b.at(Vector2i(1, 0)).applied_run, -1, "a mark without @ has no recorded run")


func test_parse_sets_the_board_owner() -> void:
	eq(Dsl.parse("R B", 1).owner, 1, "a board parsed for seat 1 belongs to seat 1, so its events carry board 1")


func test_dump_parse_round_trip_over_generated_boards() -> void:
	eq(_round_trip_problems(SEEDS), [], "dump(parse(text)) should equal text for every generated board")


func test_parse_ignores_blank_lines_indentation_and_tabs() -> void:
	eq(Dsl.dump(Dsl.parse("\n\t R  B\n\n   G\tY \n")), "R B\nG Y", "blank lines, indentation, doubled spaces and tabs should not matter")


func test_bad_tokens_are_refused_naming_row_col_and_token() -> void:
	var rows: Array[Array] = [
		["R Q", "row 0 col 1: bad token 'Q'"],
		["R B\nG Rx3", "row 1 col 1: bad token 'Rx3'"],
		["Rs", "row 0 col 0: bad token 'Rs'"],
		["Rs3@", "row 0 col 0: bad token 'Rs3@'"],
		["Rs3@x", "row 0 col 0: bad token 'Rs3@x'"],
		["R3", "row 0 col 0: bad token 'R3'"],
		["r", "row 0 col 0: bad token 'r'"],
		["R ...", "row 0 col 1: bad token '...'"],
		["Rs-1", "row 0 col 0: bad token 'Rs-1'"],
		["R B\nY G", ""],
	]
	eq(_error_problems(rows), [], "each bad token should be refused with its row, column and text; a good board gives no error")


func test_ragged_rows_are_refused() -> void:
	eq(Dsl.error("R B G\nY R"), "row 1 has 2 cells but row 0 has 3", "a short row should be refused")
	eq(Dsl.error("R B\nY R G"), "row 1 has 3 cells but row 0 has 2", "a long row should be refused")


func test_empty_text_is_refused() -> void:
	eq(Dsl.error(""), "no rows", "empty text is not a board")
	eq(Dsl.error("\n  \n\t\n"), "no rows", "whitespace only is not a board")


func test_script_column_shows_the_first_gem_and_draws_in_order() -> void:
	var b: BoardData = Dsl.parse("R B G\nY S R")
	Dsl.script_column(b, 1, "YBG")
	eq(Dsl.next_row(b), ". Y .", "the first scripted gem should show in the next-gem row; unscripted columns show nothing")
	eq(_draws(b, 1, 3), PackedInt32Array([Gem.YELLOW, Gem.BLUE, Gem.GREEN]), "draws should come in script order, shown gem first (N1)")


func test_script_columns_leave_empty_specs_alone() -> void:
	var b: BoardData = Dsl.parse("R B G\nY S R")
	Dsl.script_columns(b, ["R", "", "S S"])
	eq(Dsl.next_row(b), "R . S", "an empty spec leaves its column unscripted; spaces in a spec are ignored")
	eq(Dsl.gems("R G B"), PackedInt32Array([Gem.RED, Gem.GREEN, Gem.BLUE]), "a spec with spaces reads like one without")


# --- helpers ---------------------------------------------------------------------------------

func _weights() -> PackedInt32Array:
	return PackedInt32Array([22, 22, 22, 22, 12])


func _gen_text(s: int) -> String:
	var cols: int = 1 + SeedMix.roll(s, 0, 6)
	var rows: int = 1 + SeedMix.roll(s, 1, 6)
	var lines: PackedStringArray = PackedStringArray()
	var k: int = 2
	for r: int in range(rows):
		var toks: PackedStringArray = PackedStringArray()
		for c: int in range(cols):
			toks.append(TOKENS[SeedMix.roll(s, k, TOKENS.size())])
			k += 1
		lines.append(" ".join(toks))
	return "\n".join(lines)


func _round_trip_problems(seeds: Array[int]) -> Array[String]:
	var out: Array[String] = []
	for s: int in seeds:
		var text: String = _gen_text(s)
		var err: String = Dsl.error(text)
		if err != "":
			out.append("seed %d: %s" % [s, err])
			continue
		var back: String = Dsl.dump(Dsl.parse(text))
		if back != text:
			out.append("seed %d: %s came back as %s" % [s, text.c_escape(), back.c_escape()])
	return out


func _error_problems(rows: Array[Array]) -> Array[String]:
	var out: Array[String] = []
	for row: Array in rows:
		var text: String = row[0]
		var want: String = row[1]
		var got: String = Dsl.error(text)
		if got != want:
			out.append("%s: got \"%s\", want \"%s\"" % [text.c_escape(), got, want])
	return out


func _draws(b: BoardData, col: int, n: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for i: int in range(n):
		out.append(b.streams[col].draw(_weights()))
	return out
