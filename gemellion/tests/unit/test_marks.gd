extends "res://tests/support/test_case.gd"
## Task G1: Stone, Lock and Fuse on a board (rulings K1 to K10, T1, T1a, E16). Boards are in
## the DSL: `Rs3` is a Stone over red with 3 left, `Bl2` a Lock, `Gf1` a Fuse, `@n` the run the
## mark was placed in.

const Dsl = preload("res://tests/support/board_dsl.gd")


# --- what a marked cell can do ------------------------------------------------------------

func test_k5_k6_stone_lock_and_empty_cells_cannot_swap_and_fused_gems_can() -> void:
	var rows: Array[Array] = [
		["R", true],
		["Rs2", false],
		["Rl2", false],
		["Rf2", true],
		["..", false],
	]
	eq(_cell_problems(rows, true), [], "K5: a Lock and a Stone can't be half of a swap, nor can an empty cell; K6: a Fused gem swaps")


func test_k5_k6_locked_and_fused_gems_match_and_stones_and_empty_cells_do_not() -> void:
	var rows: Array[Array] = [
		["R", true],
		["Rs2", false],
		["Rl2", true],
		["Rf2", true],
		["..", false],
	]
	eq(_cell_problems(rows, false), [], "K5, K6: Locked and Fused gems match; a Stone and an empty cell never do")


# --- place ----------------------------------------------------------------------------------

func test_k9_place_replaces_the_mark_and_keeps_the_gem() -> void:
	var b: BoardData = Dsl.parse("Bl2@1 R", 1)
	var sink: EventSink = EventSink.new()
	Marks.place(b, Vector2i(0, 0), Mark.STONE, 3, 5, sink)
	eq(Dsl.dump(b), "Bs3@5 R", "K9, K3: the Stone replaces the Lock, covers the blue, and records run 5")
	eq(_events(sink), [["mark_placed", 1, 1, {"cell": Vector2i(0, 0), "mark": Mark.STONE, "turns": 3}]],
		"one mark_placed about seat 1's board")


func test_place_on_an_empty_or_off_board_cell_does_nothing() -> void:
	var b: BoardData = Dsl.parse(".. R")
	var sink: EventSink = EventSink.new()
	Marks.place(b, Vector2i(0, 0), Mark.STONE, 3, 5, sink)
	Marks.place(b, Vector2i(2, 0), Mark.STONE, 3, 5, sink)
	eq(Dsl.dump(b), ".. R", "an empty cell and a cell past the edge take no mark")
	eq(sink.count(), 0, "and nothing is emitted")


# --- crack ----------------------------------------------------------------------------------

func test_k3_k4_crack_turns_a_stone_back_into_the_gem_it_covers() -> void:
	var b: BoardData = Dsl.parse("R R R Gs2", 1)
	var sink: EventSink = EventSink.new()
	var cracked: Array[Vector2i] = Marks.crack_adjacent(b, [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)], sink)
	eq(cracked, [Vector2i(3, 0)], "K4: the Stone beside (2,0) cracks")
	eq(Dsl.dump(b), "R R R G", "K3: it becomes the green it covered, with no mark")
	eq(_events(sink), [["cracked", 1, 1, {"cell": Vector2i(3, 0), "gem": Gem.GREEN}]], "one cracked event naming the green")


func test_k4_only_orthogonal_neighbours_crack() -> void:
	var b: BoardData = Dsl.parse("Rs1 Bs1 Gs1\nYs1 R Bs1\nGs1 Ys1 Rs1")
	var cracked: Array[Vector2i] = Marks.crack_adjacent(b, [Vector2i(1, 1)], EventSink.new())
	eq(cracked, [Vector2i(1, 0), Vector2i(0, 1), Vector2i(2, 1), Vector2i(1, 2)], "K4: the four Stones beside (1,1) crack, in reading order")
	eq(Dsl.dump(b), "Rs1 B Gs1\nY R B\nGs1 Y Rs1", "the diagonal Stones stay")


func test_k4_a_stone_beside_two_matched_cells_cracks_once_and_stones_crack_in_reading_order() -> void:
	var b: BoardData = Dsl.parse("Bs1 Rs2 Gs3\nR Ys1 R")
	var sink: EventSink = EventSink.new()
	var cracked: Array[Vector2i] = Marks.crack_adjacent(b, [Vector2i(2, 1), Vector2i(0, 1)], sink)
	eq(cracked, [Vector2i(0, 0), Vector2i(2, 0), Vector2i(1, 1)], "reading order, whatever order the matched cells come in")
	eq(_data_of(sink, "gem"), [Gem.BLUE, Gem.GREEN, Gem.YELLOW], "one cracked event per Stone: (1,1) sits beside both cells and cracks once")
	eq(Dsl.dump(b), "B Rs2 G\nR Y R", "the Stone at (1,0) touches neither matched cell and stays")


# --- run-end ticks --------------------------------------------------------------------------

func test_k1_each_mark_counts_down_one_at_its_owners_run_end() -> void:
	var b: BoardData = Dsl.parse("Rs3 Bl2 Gf3 Y", 1)
	var sink: EventSink = EventSink.new()
	var fuses: Array[Vector2i] = Marks.tick_run_end(b, 6, sink)
	eq(_events(sink), [
		["mark_tick", 1, 1, {"cell": Vector2i(0, 0), "mark": Mark.STONE, "turns": 2}],
		["mark_tick", 1, 1, {"cell": Vector2i(1, 0), "mark": Mark.LOCK, "turns": 1}],
		["mark_tick", 1, 1, {"cell": Vector2i(2, 0), "mark": Mark.FUSE, "turns": 2}],
	], "K1: Stone 3, Lock 2 and Fuse 3 each tick once, in reading order, with the count after")
	eq(Dsl.dump(b), "Rs2 Bl1 Gf2 Y", "a count that reaches 1 keeps its mark")
	eq(fuses, [] as Array[Vector2i], "no Fuse reached 0")


func test_t1_a_mark_placed_in_the_ending_run_does_not_tick() -> void:
	var b: BoardData = Dsl.parse("Rs3@6 Bs3@5")
	var sink: EventSink = EventSink.new()
	Marks.tick_run_end(b, 6, sink)
	eq(Dsl.dump(b), "Rs3@6 Bs2@5", "T1: the Stone placed in run 6 skips run 6's tick; the one from run 5 ticks")
	eq(_data_of(sink, "cell"), [Vector2i(1, 0)], "one mark_tick, for (1,0)")


func test_k7a_first_pass_expires_stone_and_lock_at_zero_and_keeps_the_fuse() -> void:
	var b: BoardData = Dsl.parse("Rs1 Bl1 Gf1 Yf2", 1)
	var sink: EventSink = EventSink.new()
	var fuses: Array[Vector2i] = Marks.tick_run_end(b, 6, sink)
	eq(_events(sink), [
		["mark_tick", 1, 1, {"cell": Vector2i(0, 0), "mark": Mark.STONE, "turns": 0}],
		["mark_expired", 1, 1, {"cell": Vector2i(0, 0), "mark": Mark.STONE, "gem": Gem.RED}],
		["mark_tick", 1, 1, {"cell": Vector2i(1, 0), "mark": Mark.LOCK, "turns": 0}],
		["mark_expired", 1, 1, {"cell": Vector2i(1, 0), "mark": Mark.LOCK, "gem": Gem.BLUE}],
		["mark_tick", 1, 1, {"cell": Vector2i(2, 0), "mark": Mark.FUSE, "turns": 0}],
		["mark_tick", 1, 1, {"cell": Vector2i(3, 0), "mark": Mark.FUSE, "turns": 1}],
	], "K7a: each mark ticks, a Stone or Lock at 0 expires before the next cell ticks, and nothing blasts in this pass")
	eq(Dsl.dump(b), "R B Gf0 Yf1", "K3: the thawed Stone shows its red; the Fuse at 0 keeps its mark and its gem")
	eq(fuses, [Vector2i(2, 0)], "the Fuse at 0 comes back for the engine's second pass")


func test_k8_fuses_reaching_zero_come_back_in_reading_order() -> void:
	var b: BoardData = Dsl.parse("R B Gf2\nYf1 R B\nG Rf1 Y")
	var fuses: Array[Vector2i] = Marks.tick_run_end(b, 6, EventSink.new())
	eq(fuses, [Vector2i(0, 1), Vector2i(1, 2)], "K8: row 1 before row 2; the Fuse at 2 drops to 1 and is not listed")


# --- blast ------------------------------------------------------------------------------------

func test_k7_blast_removes_the_fuse_and_its_four_neighbours() -> void:
	var b: BoardData = Dsl.parse("R B G\nY Rf0 B\nG Y R", 1)
	var sink: EventSink = EventSink.new()
	var gone: Array[Vector2i] = Marks.blast(b, Vector2i(1, 1), sink)
	var want: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2)]
	eq(gone, want, "K7: the Fuse cell and the four cells beside it, in reading order")
	eq(Dsl.dump(b), "R .. G\n.. .. ..\nG .. R", "the diagonals stay and nothing falls")
	eq(_events(sink), [["removed", 1, 1, {"cells": want, "reason": GameEvent.REMOVED_BLAST}]], "one removed event with reason blast")


func test_k7_blast_in_a_corner_drops_the_cells_off_the_board() -> void:
	var b: BoardData = Dsl.parse("Rf0 B\nG Y")
	eq(Marks.blast(b, Vector2i(0, 0), EventSink.new()), [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)], "E15: the two neighbours on the board go, nothing wraps")
	eq(Dsl.dump(b), ".. ..\n.. Y", "the far corner stays")


func test_k7_k10_blast_takes_a_neighbour_fuse_and_stone_without_another_blast() -> void:
	var b: BoardData = Dsl.parse("Gs2 Rf0 Bf3")
	var sink: EventSink = EventSink.new()
	Marks.blast(b, Vector2i(1, 0), sink)
	eq(Dsl.dump(b), ".. .. ..", "K10: the Stone and the neighbour Fuse are removed with the blasting Fuse")
	eq(_types(sink), ["removed"], "K7: the shattered Fuse does not blast")


func test_k7_blast_lists_only_neighbours_that_held_something() -> void:
	var b: BoardData = Dsl.parse(".. Rf0 B")
	var sink: EventSink = EventSink.new()
	eq(Marks.blast(b, Vector2i(1, 0), sink), [Vector2i(1, 0), Vector2i(2, 0)], "the empty cell to the left is not listed")
	eq(_data_of(sink, "cells"), [[Vector2i(1, 0), Vector2i(2, 0)]], "nor is it in the removed event")


# --- reset_thaw -------------------------------------------------------------------------------

func test_e16_reset_thaw_sets_every_stone_back_and_records_the_run() -> void:
	var b: BoardData = Dsl.parse("Rs1@2 Bl1 Gs2@4 Yf1", 1)
	var sink: EventSink = EventSink.new()
	eq(Marks.reset_thaw(b, 3, 7, sink), 2, "two Stones reset")
	eq(Dsl.dump(b), "Rs3@7 Bl1 Gs3@7 Yf1", "E16: both Stones back to 3 in run 7; the Lock and the Fuse are untouched")
	eq(_events(sink), [
		["mark_changed", 1, 1, {"cell": Vector2i(0, 0), "mark": Mark.STONE, "turns": 3}],
		["mark_changed", 1, 1, {"cell": Vector2i(2, 0), "mark": Mark.STONE, "turns": 3}],
	], "one mark_changed per Stone, in reading order")


func test_t1a_a_reset_stone_skips_the_tick_of_the_run_it_was_reset_in() -> void:
	var b: BoardData = Dsl.parse("Rs1@2")
	Marks.reset_thaw(b, 3, 7, EventSink.new())
	var sink: EventSink = EventSink.new()
	Marks.tick_run_end(b, 7, sink)
	eq([sink.count(), Dsl.dump(b)], [0, "Rs3@7"], "T1a: reset in run 7, the Stone does not tick when run 7 ends")
	Marks.tick_run_end(b, 9, sink)
	eq(Dsl.dump(b), "Rs2@7", "it ticks at the end of the owner's next run")


func test_reset_thaw_on_a_board_with_no_stone_changes_nothing() -> void:
	var b: BoardData = Dsl.parse("Bl1 R")
	var sink: EventSink = EventSink.new()
	eq(Marks.reset_thaw(b, 3, 7, sink), 0, "no Stone, none reset")
	eq([sink.count(), Dsl.dump(b)], [0, "Bl1 R"], "no event, and the Lock keeps its count and run")


# --- helpers ---------------------------------------------------------------------------------

## Rows of [token, expected]; checks `Marks.can_swap` (or `can_match`) on that one cell.
func _cell_problems(rows: Array[Array], swap: bool) -> Array[String]:
	var out: Array[String] = []
	for row: Array in rows:
		var tok: String = row[0]
		var want: bool = row[1]
		var cell: Cell = Dsl.parse(tok).at(Vector2i(0, 0))
		var got: bool = Marks.can_swap(cell) if swap else Marks.can_match(cell)
		if got != want:
			out.append("%s: got %s, want %s" % [tok, got, want])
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


func _data_of(sink: EventSink, key: String) -> Array:
	var out: Array = []
	for e: GameEvent in sink.events:
		out.append(e.data.get(key))
	return out
