extends "res://tests/support/test_case.gd"
## Task G4b: Areas. Boards are 5x5 unless a test says otherwise; row 0 is the top.

const Dsl = preload("res://tests/support/board_dsl.gd")

const FULL_5X5: String = "R R R R R\nR R R R R\nR R R R R\nR R R R R\nR R R R R"
const MASON_PATTERN: Dictionary = {"kind": "column_from_bottom", "length": 3}
const FENCER_PATTERN: Dictionary = {"kind": "row"}


# --- P1: the column Pattern, any cell an anchor --------------------------------------------------

func test_p1_column_pattern_in_row_2_or_below_covers_three_cells() -> void:
	var got: Array[Vector2i] = Areas.pattern_cells(MASON_PATTERN, Vector2i(2, 2), 5, 5, 0)
	var want: Array[Vector2i] = [Vector2i(2, 0), Vector2i(2, 1), Vector2i(2, 2)]
	eq(got, want, "an anchor in row 2 covers rows 0, 1 and 2 of its column")
	var low: Array[Vector2i] = Areas.pattern_cells(MASON_PATTERN, Vector2i(2, 4), 5, 5, 0)
	var low_want: Array[Vector2i] = [Vector2i(2, 2), Vector2i(2, 3), Vector2i(2, 4)]
	eq(low, low_want, "an anchor in the bottom row covers that cell and the two above it")


func test_p1_column_pattern_in_row_1_covers_two_cells() -> void:
	var got: Array[Vector2i] = Areas.pattern_cells(MASON_PATTERN, Vector2i(2, 1), 5, 5, 0)
	var want: Array[Vector2i] = [Vector2i(2, 0), Vector2i(2, 1)]
	eq(got, want, "the third cell would sit above row 0 and is dropped")


func test_p1_column_pattern_in_row_0_covers_one_cell() -> void:
	var got: Array[Vector2i] = Areas.pattern_cells(MASON_PATTERN, Vector2i(4, 0), 5, 5, 0)
	var want: Array[Vector2i] = [Vector2i(4, 0)]
	eq(got, want, "an anchor in the top row covers only itself")


# --- E14 extra cells and E15 the edge -----------------------------------------------------------

func test_e14_extra_cells_continue_up_the_column() -> void:
	var one: Array[Vector2i] = Areas.pattern_cells(MASON_PATTERN, Vector2i(1, 4), 5, 5, 1)
	var one_want: Array[Vector2i] = [Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 3), Vector2i(1, 4)]
	eq(one, one_want, "one extra cell from row 4 adds row 1 above the three-cell shape")
	var two: Array[Vector2i] = Areas.pattern_cells(MASON_PATTERN, Vector2i(1, 4), 5, 5, 2)
	var two_want: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 3), Vector2i(1, 4)]
	eq(two, two_want, "two extra cells from row 4 reach row 0")


func test_e15_extra_cells_past_the_top_edge_are_dropped() -> void:
	var three: Array[Vector2i] = Areas.pattern_cells(MASON_PATTERN, Vector2i(1, 4), 5, 5, 3)
	var want: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 3), Vector2i(1, 4)]
	eq(three, want, "three extra cells from row 4 would pass row 0; the board holds five rows and nothing wraps")


func test_e14_extra_cells_after_a_clipped_shape_stay_in_the_board() -> void:
	var got: Array[Vector2i] = Areas.pattern_cells(MASON_PATTERN, Vector2i(3, 1), 5, 5, 2)
	var want: Array[Vector2i] = [Vector2i(3, 0), Vector2i(3, 1)]
	eq(got, want, "a shape already clipped at row 0 gains nothing from extra cells")


func test_e15_anchor_off_the_board_covers_nothing() -> void:
	var got: Array[Vector2i] = Areas.pattern_cells(MASON_PATTERN, Vector2i(5, 2), 5, 5, 0)
	eq(got.size(), 0, "column 5 is one past the right edge of a 5-column board")


# --- row Pattern -------------------------------------------------------------------------------------

func test_row_pattern_covers_the_whole_anchor_row_left_to_right() -> void:
	var got: Array[Vector2i] = Areas.pattern_cells(FENCER_PATTERN, Vector2i(3, 2), 5, 5, 0)
	var want: Array[Vector2i] = [Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2)]
	eq(got, want, "the row Pattern covers every column of row 2")


func test_row_pattern_extra_cells_add_nothing() -> void:
	var got: Array[Vector2i] = Areas.pattern_cells(FENCER_PATTERN, Vector2i(0, 0), 5, 5, 3)
	eq(got.size(), 5, "a row Pattern takes no extra cells, so three extra still give the five cells of the row")


# --- cells: kinds and the colour filter ------------------------------------------------------------

func test_pattern_area_colour_filter_skips_a_stone_and_keeps_a_lock() -> void:
	var board: BoardData = Dsl.parse("R Rs3 R Rl2 B\nR R R R R\nR R R R R\nR R R R R\nR R R R R")
	var area: Dictionary = {"kind": "pattern", "colour": "red"}
	var got: Array[Vector2i] = Areas.cells(area, Vector2i(0, 0), board, FENCER_PATTERN, 0)
	var want: Array[Vector2i] = [Vector2i(0, 0), Vector2i(2, 0), Vector2i(3, 0)]
	eq(got, want, "red filter drops the Stone over red at (1,0) and the blue gem at (4,0), keeps the Locked red gem at (3,0)")


func test_pattern_area_without_a_colour_keeps_every_gem_including_a_stone() -> void:
	var board: BoardData = Dsl.parse("R Rs3 B Rl2 S\nR R R R R\nR R R R R\nR R R R R\nR R R R R")
	var got: Array[Vector2i] = Areas.cells({"kind": "pattern"}, Vector2i(2, 0), board, FENCER_PATTERN, 0)
	eq(got.size(), 5, "with no colour filter every filled cell of the row is covered, a Stone and a skull included")


func test_pattern_area_never_returns_an_empty_cell() -> void:
	var board: BoardData = Dsl.parse("R R R R R\nR R .. R R\nR R R R R\nR R R R R\nR R R R R")
	var got: Array[Vector2i] = Areas.cells({"kind": "pattern"}, Vector2i(2, 2), board, MASON_PATTERN, 0)
	var want: Array[Vector2i] = [Vector2i(2, 0), Vector2i(2, 2)]
	eq(got, want, "the empty cell at (2,1) is left out of the Pattern")


func test_pattern_area_extra_cells_reach_the_cells_function() -> void:
	var board: BoardData = Dsl.parse(FULL_5X5)
	var got: Array[Vector2i] = Areas.cells({"kind": "pattern"}, Vector2i(0, 3), board, MASON_PATTERN, 1)
	var want: Array[Vector2i] = [Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3)]
	eq(got, want, "Wall with one extra Stone from row 3 covers rows 0 to 3, the clipped shape plus one")


func test_cell_area_is_the_anchor_cell_and_nothing_off_the_board() -> void:
	var board: BoardData = Dsl.parse(FULL_5X5)
	var on: Array[Vector2i] = Areas.cells({"kind": "cell"}, Vector2i(4, 4), board, MASON_PATTERN, 0)
	var on_want: Array[Vector2i] = [Vector2i(4, 4)]
	eq(on, on_want, "a cell area on the corner covers that cell")
	var off: Array[Vector2i] = Areas.cells({"kind": "cell"}, Vector2i(5, 4), board, MASON_PATTERN, 0)
	eq(off.size(), 0, "a cell area one past the edge covers nothing")


func test_row_and_column_areas_cover_the_anchor_line() -> void:
	var board: BoardData = Dsl.parse(FULL_5X5)
	var row: Array[Vector2i] = Areas.cells({"kind": "row"}, Vector2i(3, 1), board, MASON_PATTERN, 0)
	var row_want: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1)]
	eq(row, row_want, "a row area covers row 1")
	var col: Array[Vector2i] = Areas.cells({"kind": "column"}, Vector2i(3, 1), board, MASON_PATTERN, 0)
	var col_want: Array[Vector2i] = [Vector2i(3, 0), Vector2i(3, 1), Vector2i(3, 2), Vector2i(3, 3), Vector2i(3, 4)]
	eq(col, col_want, "a column area covers column 3")


func test_mark_area_lists_every_stone_in_reading_order() -> void:
	var board: BoardData = Dsl.parse("R R R Rs3 R\nR R R R R\nR Bs1 R R R\nGs2 R R R R\nR R R R Ys3")
	var got: Array[Vector2i] = Areas.cells({"kind": "mark", "mark": "stone"}, Vector2i(-1, -1), board, MASON_PATTERN, 0)
	var want: Array[Vector2i] = [Vector2i(3, 0), Vector2i(1, 2), Vector2i(0, 3), Vector2i(4, 4)]
	eq(got, want, "Rubble's four Stones come back top row first, left to right, whatever gem they cover")


func test_mark_area_ignores_other_marks() -> void:
	var board: BoardData = Dsl.parse("R Rl2 R Rf3 R\nR R R R R\nR R R R R\nR R R R R\nR R R R R")
	var got: Array[Vector2i] = Areas.cells({"kind": "mark", "mark": "stone"}, Vector2i(-1, -1), board, MASON_PATTERN, 0)
	eq(got.size(), 0, "a Lock and a Fuse are not Stones, so a board with none gives an empty list")


func test_colour_area_skips_a_stone_over_that_colour_and_keeps_a_locked_gem() -> void:
	var board: BoardData = Dsl.parse("G Gs3 B Gl2 G\nR R R R R\nR R R R R\nR R R R R\nG R R R R")
	var got: Array[Vector2i] = Areas.cells({"kind": "colour", "colour": "green"}, Vector2i(-1, -1), board, MASON_PATTERN, 0)
	var want: Array[Vector2i] = [Vector2i(0, 0), Vector2i(3, 0), Vector2i(4, 0), Vector2i(0, 4)]
	eq(got, want, "Quarry takes the plain and Locked green gems in reading order and not the Stone over green")


# --- anchors ---------------------------------------------------------------------------------------------

func test_p1_anchors_for_a_column_pattern_list_every_cell_in_reading_order() -> void:
	var board: BoardData = Dsl.parse(FULL_5X5)
	var skill: SkillDef = _skill("enemy_cell", [{"verb": "convert", "board": "enemy", "area": {"kind": "pattern"}, "to": "stone"}])
	var got: Array[Vector2i] = Areas.anchors(skill, MASON_PATTERN, board)
	eq(got.size(), 25, "all 25 cells of a 5x5 board are anchors, because row 0, row 1 and row 2 anchors each cover different cells")
	eq(got[0], Vector2i(0, 0), "the first anchor is the top-left cell")
	eq(got[1], Vector2i(1, 0), "reading order runs left to right along row 0")
	eq(got[5], Vector2i(0, 1), "row 1 follows row 0")
	eq(got[24], Vector2i(4, 4), "the last anchor is the bottom-right cell")


func test_anchors_for_a_row_pattern_keep_column_0_of_each_row() -> void:
	var board: BoardData = Dsl.parse(FULL_5X5)
	var skill: SkillDef = _skill("own_cell", [{"verb": "convert", "board": "own", "area": {"kind": "pattern", "colour": "red"}, "to": "skull"}])
	var got: Array[Vector2i] = Areas.anchors(skill, FENCER_PATTERN, board)
	var want: Array[Vector2i] = [Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 3), Vector2i(0, 4)]
	eq(got, want, "every cell in a row covers the same cells, so only column 0 of each row is an anchor; the colour filter does not split them")


func test_anchors_for_a_cell_area_keep_every_cell() -> void:
	var board: BoardData = Dsl.parse(FULL_5X5)
	var skill: SkillDef = _skill("enemy_cell", [{"verb": "convert", "board": "enemy", "area": {"kind": "cell"}, "to": "lock"}])
	eq(Areas.anchors(skill, MASON_PATTERN, board).size(), 25, "a one-cell area has a different cell set at every cell")


func test_anchors_for_a_column_area_keep_the_top_cell_of_each_column() -> void:
	var board: BoardData = Dsl.parse(FULL_5X5)
	var skill: SkillDef = _skill("enemy_cell", [{"verb": "convert", "board": "enemy", "area": {"kind": "column"}, "to": "lock"}])
	var got: Array[Vector2i] = Areas.anchors(skill, MASON_PATTERN, board)
	var want: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0)]
	eq(got, want, "every cell in a column covers the same column, so row 0 of each column is the anchor")


func test_anchors_for_a_skill_with_no_anchor_are_empty() -> void:
	var board: BoardData = Dsl.parse(FULL_5X5)
	var skill: SkillDef = _skill("none", [{"verb": "shatter", "board": "enemy", "area": {"kind": "mark", "mark": "stone"}}])
	eq(Areas.anchors(skill, MASON_PATTERN, board).size(), 0, "Rubble takes no target, so it has no anchors")


func test_anchors_read_the_first_anchored_step_not_an_earlier_unanchored_one() -> void:
	var board: BoardData = Dsl.parse(FULL_5X5)
	var skill: SkillDef = _skill("own_cell", [
		{"verb": "harvest", "board": "own", "area": {"kind": "colour", "colour": "red"}},
		{"verb": "convert", "board": "own", "area": {"kind": "row"}, "to": "lock"}])
	var got: Array[Vector2i] = Areas.anchors(skill, MASON_PATTERN, board)
	eq(got.size(), 5, "the row area of the second step sets the anchors: one per row")


func _skill(anchor: String, steps: Array) -> SkillDef:
	return SkillDef.from_dict({"id": "t", "name": "T", "slot": "engine", "text": "x", "cost": {"red": 1},
		"cooldown": 0, "anchor": anchor, "steps": steps})
