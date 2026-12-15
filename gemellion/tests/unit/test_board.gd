extends "res://tests/support/test_case.gd"
## Task G1: swaps, removal, gravity and refill, reshuffle and the cascade loop (rulings M1 to M9,
## K2, K4, K6, K10, K11, N1, N3, N4, E17). Refills are scripted per column with the DSL, the
## first gem of a script shown and drawn first. Cascades score through `RecordingScorer` below,
## so no Economy is needed.

const Dsl = preload("res://tests/support/board_dsl.gd")

## Legal swaps, by hand: (0,0)-(1,0) makes row 0 B R R R, (0,0)-(0,1) makes row 1 R R R Y,
## (1,0)-(1,1) makes row 0 R R R R, (3,0)-(3,1) makes row 1 B R R R, (0,2)-(1,2) makes row 2
## Y G G G. The other twelve adjacent pairs make nothing.
const LEGAL_BOARD: String = "R B R R\nB R R Y\nG Y G G"
## Every row and column holds three colours once, so no swap makes a line.
const STUCK_BOARD: String = "R B G\nG R B\nB G R"
## One legal swap, the last vertical pair: (2,1)-(2,2) makes row 2 Y Y Y.
const LAST_PAIR_BOARD: String = "R B G\nG R Y\nY Y R"
## Column 0 has a Stone and a Lock over two empty cells; column 1 has one empty cell in row 1.
const FALL_BOARD: String = "Rs2@4 B\nGl1 ..\n.. Y\n.. R"
const FALL_SCRIPTS: Array[String] = ["YBG", "SY"]
## Two marked cells among fourteen plain gems: red 2, blue 4, green 4, yellow 4.
const SHUFFLE_BOARD: String = "R B G Y\nG Rl2@1 Y B\nB Y Bs3@2 G\nY G B R"


## Records each `score` call as [wave, colour, size, scorer] and the type of the event the sink
## held last at that moment. Stops the cascade on call `stop_on` (from 1), or never when 0.
class RecordingScorer extends CascadeScorer:
	var calls: Array = []
	var last_seen: Array[String] = []
	var stop_on: int = 0

	func _init(scoring_seat: int, stop_call: int = 0) -> void:
		super(scoring_seat)
		stop_on = stop_call

	func score(record: MatchRecord, sink: EventSink) -> bool:
		calls.append([record.wave, record.colour, record.size, record.scorer])
		last_seen.append(String(sink.events[sink.events.size() - 1].type))
		return stop_on == 0 or calls.size() < stop_on


# --- create (N3) ------------------------------------------------------------------------------

func test_n3_create_fills_a_board_of_the_rules_size_for_its_owner() -> void:
	var b: BoardData = Board.create(1, 77, _rules(6, 4))
	eq([b.cols, b.rows, b.owner], [6, 4, 1], "a 6x4 board for seat 1, as the rules say")
	eq(_cells_not_plain(b), 0, "every cell holds a gem with no mark")
	eq(_columns_without_next(b), 0, "N1: every column shows its next gem")


func test_n3_create_with_one_colour_keeps_the_last_redraw() -> void:
	var only_red: GameRules = GameRules.from_dict({"board_cols": 3, "board_rows": 1, "match_line": 3,
		"gem_weights": {"red": 1, "blue": 0, "green": 0, "yellow": 0, "skull": 0}})
	var b: BoardData = Board.create(0, 5, only_red)
	eq(Dsl.dump(b), "R R R", "the third cell stops redrawing and keeps a red; M9a: no arrangement of three reds is playable, so the reshuffle leaves it")


# --- can_swap (M3, K5, K6) --------------------------------------------------------------------

func test_m3_swap_that_makes_a_match_is_legal_in_either_order() -> void:
	var b: BoardData = Dsl.parse(LEGAL_BOARD)
	check(Board.can_swap(b, Vector2i(0, 2), Vector2i(1, 2), _rules()), "M3: (0,2)-(1,2) makes Y G G G")
	check(Board.can_swap(b, Vector2i(1, 2), Vector2i(0, 2), _rules()), "M3: the same swap named the other way round")


func test_m3_swap_that_makes_no_match_is_refused() -> void:
	var b: BoardData = Dsl.parse(LEGAL_BOARD)
	check(not Board.can_swap(b, Vector2i(1, 1), Vector2i(1, 2), _rules()), "M3: (1,1)-(1,2) makes no line")


func test_m3_only_orthogonal_neighbours_can_swap() -> void:
	var b: BoardData = Dsl.parse("R R B Y R\nG Y G R B")
	check(Matcher.would_match(b, Vector2i(2, 0), Vector2i(3, 1), _rules()) and Matcher.would_match(b, Vector2i(2, 0), Vector2i(4, 0), _rules()),
		"setup: both swaps below would put a red at (2,0) and make R R R")
	check(not Board.can_swap(b, Vector2i(2, 0), Vector2i(3, 1), _rules()), "M3: a diagonal swap is refused")
	check(not Board.can_swap(b, Vector2i(2, 0), Vector2i(4, 0), _rules()), "M3: a swap two cells apart is refused")
	check(not Board.can_swap(b, Vector2i(2, 0), Vector2i(2, 0), _rules()), "a cell can't swap with itself")


func test_m3_swap_past_the_board_edge_is_refused() -> void:
	var b: BoardData = Dsl.parse(LEGAL_BOARD)
	check(Board.can_swap(b, Vector2i(3, 0), Vector2i(3, 1), _rules()), "the edge cell (3,0) swaps down: B R R R")
	check(not Board.can_swap(b, Vector2i(3, 0), Vector2i(4, 0), _rules()), "one past the right edge is refused")
	check(not Board.can_swap(b, Vector2i(0, 2), Vector2i(0, 3), _rules()), "one past the bottom edge is refused")
	check(not Board.can_swap(b, Vector2i(-1, 0), Vector2i(0, 0), _rules()), "one past the left edge is refused")


func test_k5_locked_gem_cannot_be_either_half_of_a_swap() -> void:
	var b: BoardData = Dsl.parse("Rl2 B R R\nB R R Y\nG Y G G")
	check(not Board.can_swap(b, Vector2i(0, 0), Vector2i(1, 0), _rules()), "K5: the Locked red can't be the first half, though B R R R would match")
	check(not Board.can_swap(b, Vector2i(1, 0), Vector2i(0, 0), _rules()), "K5: nor the second half")


func test_stone_cannot_be_swapped() -> void:
	var b: BoardData = Dsl.parse("R Bs2 R R\nB R R Y\nG Y G G")
	check(not Board.can_swap(b, Vector2i(0, 0), Vector2i(1, 0), _rules()), "the Stone at (1,0) can't move, though the red moving in would make R R R")


func test_k6_fused_gem_can_be_swapped() -> void:
	var b: BoardData = Dsl.parse("Rf2 B R R\nB R R Y\nG Y G G")
	check(Board.can_swap(b, Vector2i(0, 0), Vector2i(1, 0), _rules()), "K6: the Fused red swaps into B R R R")


func test_empty_cell_cannot_be_swapped() -> void:
	var b: BoardData = Dsl.parse("R .. R R\nB R R Y\nG Y G G")
	check(not Board.can_swap(b, Vector2i(0, 0), Vector2i(1, 0), _rules()), "an empty cell is not half of a swap, though the red moving in would make R R R")


# --- legal_swaps, has_legal_swap (M3, M9) -----------------------------------------------------

func test_m3_legal_swaps_lists_each_swap_once_by_first_cell_then_right_before_down() -> void:
	eq(Board.legal_swaps(Dsl.parse(LEGAL_BOARD), _rules()),
		[Vector4i(0, 0, 1, 0), Vector4i(0, 0, 0, 1), Vector4i(1, 0, 1, 1), Vector4i(3, 0, 3, 1), Vector4i(0, 2, 1, 2)],
		"the five legal swaps, (0,0) right then down, then (1,0), (3,0) and (0,2)")


func test_m9_board_where_no_swap_makes_a_line_has_no_legal_swap() -> void:
	var b: BoardData = Dsl.parse(STUCK_BOARD)
	eq([Board.has_legal_swap(b, _rules()), Board.legal_swaps(b, _rules()).size()], [false, 0], "M9: no swap is legal, so the board needs a reshuffle")


func test_m9_one_legal_swap_in_the_last_pair_is_found() -> void:
	var b: BoardData = Dsl.parse(LAST_PAIR_BOARD)
	check(Board.has_legal_swap(b, _rules()), "M9: the board's only legal swap is its last vertical pair")
	eq(Board.legal_swaps(b, _rules()), [Vector4i(2, 1, 2, 2)], "and legal_swaps lists exactly that one")


# --- swap --------------------------------------------------------------------------------------

func test_k2_swap_moves_the_whole_cell_contents() -> void:
	var b: BoardData = Dsl.parse("Rf2@3 B\nG Y", 1)
	var sink: EventSink = EventSink.new()
	Board.swap(b, Vector2i(0, 0), Vector2i(1, 0), sink)
	eq(Dsl.dump(b), "B Rf2@3\nG Y", "the Fuse moves with its red, count and run")
	eq(_events(sink), [["swapped", 1, 1, {"a": Vector2i(0, 0), "b": Vector2i(1, 0)}]], "one swapped event about seat 1's board")


# --- remove (K10) ------------------------------------------------------------------------------

func test_k10_remove_empties_whatever_the_cells_hold() -> void:
	var b: BoardData = Dsl.parse("R Bs2 Gl1\nYf3 S R", 1)
	var sink: EventSink = EventSink.new()
	var gone: Array[Vector2i] = Board.remove(b, [Vector2i(0, 1), Vector2i(2, 0), Vector2i(1, 0)], GameEvent.REMOVED_SHATTER, sink)
	var want: Array[Vector2i] = [Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1)]
	eq(gone, want, "the Stone, the Lock and the Fuse are removed, in reading order")
	eq(Dsl.dump(b), "R .. ..\n.. S R", "their cells are empty and nothing falls")
	eq(_events(sink), [["removed", 1, 1, {"cells": want, "reason": GameEvent.REMOVED_SHATTER}]], "K10: one removed event and no blast for the Fuse")


func test_remove_lists_only_cells_that_held_something() -> void:
	var b: BoardData = Dsl.parse("R ..\n.. B")
	var sink: EventSink = EventSink.new()
	eq(Board.remove(b, [Vector2i(1, 0), Vector2i(0, 0)], GameEvent.REMOVED_HARVEST, sink), [Vector2i(0, 0)], "the empty (1,0) is not returned")
	eq(_data_of(sink, "cells"), [[Vector2i(0, 0)]], "nor is it in the event")


func test_remove_of_only_empty_cells_emits_nothing() -> void:
	var b: BoardData = Dsl.parse("R ..\n.. B")
	var sink: EventSink = EventSink.new()
	eq(Board.remove(b, [Vector2i(1, 0), Vector2i(0, 1)], GameEvent.REMOVED_HARVEST, sink), [], "nothing held anything")
	eq([sink.count(), Dsl.dump(b)], [0, "R ..\n.. B"], "no event and no change")


# --- collapse (K2, N1, N4) ---------------------------------------------------------------------

func test_k2_stones_and_marked_gems_fall_with_their_counts_and_runs() -> void:
	var b: BoardData = _fall_board()
	Board.collapse(b, _rules(), EventSink.new())
	eq(Dsl.dump(b), "B S\nY B\nRs2@4 Y\nGl1 R", "K2: the Stone and the Lock land on rows 2 and 3 as they were; the blue drops one row")


func test_n4_first_gem_drawn_lands_lowest() -> void:
	var b: BoardData = Dsl.parse("..\n..\n..\nR")
	Dsl.script_column(b, 0, "GBYS")
	Board.collapse(b, _rules(), EventSink.new())
	eq(Dsl.dump(b), "Y\nB\nG\nR", "N4: G is drawn first and lands lowest, then B, then Y on top")
	eq(Dsl.next_row(b), "S", "the column shows its next scripted gem")


func test_n1_fell_lists_moves_spawned_and_next_in_reading_order_of_the_destination() -> void:
	var b: BoardData = _fall_board()
	var sink: EventSink = EventSink.new()
	check(Board.collapse(b, _rules(), sink), "something fell")
	eq(_events(sink), [["fell", 1, 1, {
		"moves": [[Vector2i(1, 0), Vector2i(1, 1)], [Vector2i(0, 0), Vector2i(0, 2)], [Vector2i(0, 1), Vector2i(0, 3)]],
		"spawned": [[Vector2i(0, 0), Gem.BLUE], [Vector2i(1, 0), Gem.SKULL], [Vector2i(0, 1), Gem.YELLOW]],
		"next": PackedInt32Array([Gem.GREEN, Gem.YELLOW]),
	}]], "one fell event: (1,1) comes before (0,2) because row 1 is above row 2, and the next-gem row is G Y")


func test_collapse_of_a_full_board_changes_nothing() -> void:
	var b: BoardData = Dsl.parse("R B\nG Y")
	Dsl.script_columns(b, ["R", "B"])
	var sink: EventSink = EventSink.new()
	check(not Board.collapse(b, _rules(), sink), "nothing to fall or refill")
	eq([sink.count(), Dsl.dump(b), Dsl.next_row(b)], [0, "R B\nG Y", "R B"], "no event, no change, nothing drawn")


# --- reshuffle (M9) ----------------------------------------------------------------------------

func test_m9_reshuffle_keeps_marked_cells_where_they_are() -> void:
	var b: BoardData = _shuffle_board()
	Board.reshuffle(b, _rules(4, 4), EventSink.new())
	eq([Dsl.token(b.at(Vector2i(1, 1))), Dsl.token(b.at(Vector2i(2, 2)))], ["Rl2@1", "Bs3@2"], "M9: the Lock and the Stone keep their cell, gem, count and run")


func test_m9_reshuffle_keeps_the_gem_mix() -> void:
	var b: BoardData = _shuffle_board()
	Board.reshuffle(b, _rules(4, 4), EventSink.new())
	eq(_plain_counts(b), [2, 4, 4, 4, 0], "the fourteen plain cells still hold red 2, blue 4, green 4, yellow 4 and no skull")


func test_m9_reshuffle_ends_with_a_legal_swap_and_no_match() -> void:
	var b: BoardData = _shuffle_board()
	Board.reshuffle(b, _rules(4, 4), EventSink.new())
	eq([Matcher.has_match(b, _rules()), Board.has_legal_swap(b, _rules())], [false, true], "M9: no match stands and a swap is legal")


func test_m9_reshuffle_emits_one_event_with_every_gem_row_major() -> void:
	var b: BoardData = _shuffle_board()
	var sink: EventSink = EventSink.new()
	Board.reshuffle(b, _rules(4, 4), sink)
	eq(_types(sink), ["reshuffle"], "one reshuffle event")
	eq([sink.events[0].seat, sink.events[0].board, sink.events[0].data["gems"]], [1, 1, b.gems()], "about seat 1's board, holding the 16 gems as they now stand")


func test_m9a_reshuffle_with_no_playable_arrangement_leaves_the_board_as_it_was() -> void:
	var b: BoardData = Dsl.parse("R B G\nY S Bl1")
	var sink: EventSink = EventSink.new()
	Board.reshuffle(b, _rules(3, 2), sink)
	eq(Dsl.dump(b), "R B G\nY S Bl1", "M9a: no colour appears three times, so no try can work, and the cells go back as they were")
	eq(sink.count(), 0, "nothing moved, so no reshuffle event")
	check(not Board.has_legal_swap(b, _rules(3, 2)), "M9a: the board still has no legal swap; the seat casts or passes")


# --- cascade -----------------------------------------------------------------------------------

func test_cascade_on_a_full_board_with_no_match_does_nothing() -> void:
	var b: BoardData = Dsl.parse("R B G\nG R B")
	var sink: EventSink = EventSink.new()
	var scorer: RecordingScorer = RecordingScorer.new(0)
	var res: CascadeResult = Board.cascade(b, scorer, _rules(), sink)
	eq([res.waves, sink.count(), scorer.calls.size(), Dsl.dump(b)], [0, 0, 0, "R B G\nG R B"], "waves 0, no event, no score, no change")


func test_m4_each_fall_that_makes_new_matches_is_the_next_wave() -> void:
	var b: BoardData = Dsl.parse("R R R B B")
	Dsl.script_columns(b, ["Y", "Y", "BG", "R", "S"])
	var sink: EventSink = EventSink.new()
	var res: CascadeResult = Board.cascade(b, RecordingScorer.new(0), _rules(), sink)
	eq(_matched(sink), [[1, [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)], Gem.RED, 3], [2, [Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0)], Gem.BLUE, 3]],
		"M4: the red 3 is wave 1; the refill Y Y B lines up B B B, wave 2")
	eq([res.waves, Dsl.dump(b), sink.wave], [2, "Y Y G R S", 0], "two waves, the board after both refills, and the sink's wave back to 0")


func test_m5_line_of_three_sets_no_extra_turn() -> void:
	var b: BoardData = Dsl.parse("R R R B G")
	Dsl.script_columns(b, ["B", "G", "Y"])
	var res: CascadeResult = Board.cascade(b, RecordingScorer.new(0), _rules(), EventSink.new())
	eq([res.waves, res.longest, res.extra_turn, res.surge], [1, 3, false, false], "M5: a 3-line is no Extra turn")


func test_m5_line_of_four_sets_the_extra_turn_without_a_surge() -> void:
	var b: BoardData = Dsl.parse("R R R R G")
	Dsl.script_columns(b, ["B", "G", "Y", "S"])
	var res: CascadeResult = Board.cascade(b, RecordingScorer.new(0), _rules(), EventSink.new())
	eq([res.waves, res.longest, res.extra_turn, res.surge], [1, 4, true, false], "M5: a 4-line gives the Extra turn; M7: it is one short of a Surge")


func test_m7_line_of_five_sets_surge() -> void:
	var b: BoardData = Dsl.parse("R R R R R")
	Dsl.script_columns(b, ["B", "G", "Y", "S", "B"])
	var res: CascadeResult = Board.cascade(b, RecordingScorer.new(0), _rules(), EventSink.new())
	eq([res.waves, res.longest, res.surge], [1, 5, true], "M7: a 5-line is a Surge")


func test_m7_cascade_of_two_waves_does_not_surge() -> void:
	var b: BoardData = Dsl.parse("R R R B B")
	Dsl.script_columns(b, ["Y", "Y", "BG", "R", "S"])
	var res: CascadeResult = Board.cascade(b, RecordingScorer.new(0), _rules(), EventSink.new())
	eq([res.waves, res.surge], [2, false], "M7: two waves of 3-lines are no Surge")


func test_m7_cascade_reaching_wave_three_surges() -> void:
	var b: BoardData = Dsl.parse("R R R B B")
	Dsl.script_columns(b, ["YR", "YB", "BYG", "G", "S"])
	var res: CascadeResult = Board.cascade(b, RecordingScorer.new(0), _rules(), EventSink.new())
	eq([res.waves, res.longest, res.extra_turn, res.surge], [3, 3, false, true], "M7: red, blue, then yellow 3-lines reach wave 3, a Surge with no Extra turn")
	eq(Dsl.dump(b), "R B G G S", "the board after three refills")


func test_m2_l_of_five_sets_neither_flag() -> void:
	var b: BoardData = Dsl.parse("R B G\nR G B\nR R R")
	Dsl.script_columns(b, ["YSY", "S", "Y"])
	var res: CascadeResult = Board.cascade(b, RecordingScorer.new(0), _rules(), EventSink.new())
	eq([res.records.size(), res.records[0].cells.size(), res.longest, res.extra_turn, res.surge], [1, 5, 3, false, false],
		"M2: five gems in one record have size 3, so neither the Extra turn nor a Surge")
	eq(Dsl.dump(b), "Y S Y\nS B G\nY G B", "the board after the fall and refill")


func test_cascade_scores_each_record_in_order_with_its_wave_and_seat() -> void:
	var b: BoardData = Dsl.parse("R R R G\nB Y Y Y")
	Dsl.script_columns(b, ["GR", "BYS", "BSG", "R"])
	var scorer: RecordingScorer = RecordingScorer.new(1)
	Board.cascade(b, scorer, _rules(), EventSink.new())
	eq(scorer.calls, [[1, Gem.RED, 3, 1], [1, Gem.YELLOW, 3, 1], [2, Gem.BLUE, 3, 1]],
		"wave 1 scores the red row then the yellow row (reading order of first cell); wave 2 the blue row the refill makes")
	eq(Dsl.dump(b), "R S G R\nG Y S G", "the board after both waves")


func test_scoring_comes_after_the_removal_and_before_the_fall() -> void:
	var b: BoardData = Dsl.parse("R R R B G")
	Dsl.script_columns(b, ["B", "G", "Y"])
	var sink: EventSink = EventSink.new()
	var scorer: RecordingScorer = RecordingScorer.new(0)
	Board.cascade(b, scorer, _rules(), sink)
	eq(scorer.last_seen, ["removed"], "the record is scored right after its cells are removed")
	eq(_types(sink), ["matched", "removed", "fell"], "and the fall comes after")


func test_k11_nobody_scores_nothing_and_sets_no_flags() -> void:
	var b: BoardData = Dsl.parse("R R R R R", 1)
	Dsl.script_columns(b, ["B", "G", "Y", "S", "B"])
	var sink: EventSink = EventSink.new()
	var scorer: RecordingScorer = RecordingScorer.new(-1)
	var res: CascadeResult = Board.cascade(b, scorer, _rules(), sink)
	eq([scorer.calls.size(), res.extra_turn, res.surge], [0, false, false], "K11: a 5-line for nobody is never scored and gives no Extra turn or Surge")
	var m: GameEvent = sink.of_type(GameEvent.MATCHED)[0]
	eq([m.seat, m.board, res.records[0].scorer], [-1, 1, -1], "the match is about nobody, on seat 1's board")


func test_e17_stopping_scorer_ends_the_cascade_before_anything_falls() -> void:
	var b: BoardData = Dsl.parse("R R R G\nB Y Y Y")
	Dsl.script_columns(b, ["GR", "BYS", "BSG", "R"])
	var sink: EventSink = EventSink.new()
	var scorer: RecordingScorer = RecordingScorer.new(0, 1)
	var res: CascadeResult = Board.cascade(b, scorer, _rules(), sink)
	eq([res.stopped, res.waves, scorer.calls.size()], [true, 1, 1], "E17: the first record ends the duel, so the yellow row is never scored")
	eq(_types(sink), ["matched", "matched", "removed"], "E17a: the wave's cells are removed and nothing falls")
	eq([Dsl.dump(b), sink.wave], [".. .. .. G\nB .. .. ..", 0], "both rows' matched cells are gone and the sink's wave is back to 0")


func test_k4_stone_beside_a_match_cracks_and_its_gem_matches_from_the_next_wave() -> void:
	var b: BoardData = Dsl.parse("R R R Gs2 G G")
	Dsl.script_columns(b, ["B", "Y", "B", "R", "S", "Y"])
	var sink: EventSink = EventSink.new()
	Board.cascade(b, CascadeScorer.nobody(), _rules(), sink)
	eq(_types(sink), ["matched", "cracked", "removed", "fell", "matched", "removed", "fell"], "match, crack, removal and fall, then the next wave")
	eq(_data_of(sink, "gem"), [Gem.GREEN], "K3: the Stone cracks into its green")
	eq(_matched(sink), [[1, [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)], Gem.RED, 3], [2, [Vector2i(3, 0), Vector2i(4, 0), Vector2i(5, 0)], Gem.GREEN, 3]],
		"K4: the cracked green lines up with G G only in wave 2")
	eq(Dsl.dump(b), "B Y B R S Y", "the board after both waves")


func test_k6_matched_fused_gem_takes_its_fuse_with_it() -> void:
	var b: BoardData = Dsl.parse("Rf2 R R B")
	Dsl.script_columns(b, ["G", "B", "Y"])
	var sink: EventSink = EventSink.new()
	Board.cascade(b, CascadeScorer.nobody(), _rules(), sink)
	eq(Dsl.dump(b), "G B Y B", "K6: the Fuse leaves with its red, and the gem that falls in is plain")
	eq(_types(sink), ["matched", "removed", "fell"], "no blast")


func test_cascade_refills_empty_cells_first_in_wave_zero() -> void:
	var b: BoardData = Dsl.parse(".. R R")
	Dsl.script_columns(b, ["RB", "G", "Y"])
	var sink: EventSink = EventSink.new()
	var res: CascadeResult = Board.cascade(b, RecordingScorer.new(0), _rules(), sink)
	eq(_types_and_waves(sink), [["fell", 0], ["matched", 1], ["removed", 1], ["fell", 1]],
		"M4, E12: the refill after a removal is wave 0, and the R R R it makes is wave 1")
	eq([res.waves, Dsl.dump(b)], [1, "B G Y"], "one wave, then the board")


# --- helpers ---------------------------------------------------------------------------------

## The design numbers on a `cols` x `rows` board, fixed here so tuning `data/rules.json` never
## moves a test.
func _rules(cols: int = 8, rows: int = 8) -> GameRules:
	return GameRules.from_dict({"board_cols": cols, "board_rows": rows, "match_line": 3, "extra_turn_line": 4,
		"surge_line": 5, "surge_waves": 3})


func _fall_board() -> BoardData:
	var b: BoardData = Dsl.parse(FALL_BOARD, 1)
	Dsl.script_columns(b, FALL_SCRIPTS)
	return b


func _shuffle_board() -> BoardData:
	var b: BoardData = Dsl.parse(SHUFFLE_BOARD, 1)
	b.shuffle_seed = 4242
	return b


func _cells_not_plain(b: BoardData) -> int:
	var n: int = 0
	for c: Cell in b.cells:
		if not Gem.is_gem(c.gem) or c.has_mark():
			n += 1
	return n


func _columns_without_next(b: BoardData) -> int:
	var n: int = 0
	for c: int in range(b.cols):
		if not Gem.is_gem(b.next_gem(c)):
			n += 1
	return n


## How many unmarked cells hold each gem, in `Gem.ALL` order.
func _plain_counts(b: BoardData) -> Array[int]:
	var out: Array[int] = [0, 0, 0, 0, 0]
	for c: Cell in b.cells:
		if not c.has_mark() and Gem.is_gem(c.gem):
			out[Gem.ALL.find(c.gem)] += 1
	return out


## Each event as [type, seat, board, data].
func _events(sink: EventSink) -> Array:
	var out: Array = []
	for e: GameEvent in sink.events:
		out.append([String(e.type), e.seat, e.board, e.data])
	return out


func _types(sink: EventSink) -> Array[String]:
	var out: Array[String] = []
	for e: GameEvent in sink.events:
		out.append(String(e.type))
	return out


func _types_and_waves(sink: EventSink) -> Array:
	var out: Array = []
	for e: GameEvent in sink.events:
		out.append([String(e.type), e.wave])
	return out


func _data_of(sink: EventSink, key: String) -> Array:
	var out: Array = []
	for e: GameEvent in sink.events:
		if e.data.has(key):
			out.append(e.data[key])
	return out


## Each `matched` event as [wave, cells, colour, size].
func _matched(sink: EventSink) -> Array:
	var out: Array = []
	for e: GameEvent in sink.of_type(GameEvent.MATCHED):
		out.append([e.wave, e.data["cells"], e.data["colour"], e.data["size"]])
	return out
