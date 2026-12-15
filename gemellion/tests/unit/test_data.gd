extends "res://tests/support/test_case.gd"
## Task 0C: the data classes, their wire forms and clones, and the purity of core/ and ai/.

const SEEDS: Array[int] = [0, 1, 2, 3, 7, 11, 42, 99, 256, 1234, 4096, 65535, 65536, 99991, 123456789, 2147483647,
	2147483648, 4294967295, 4294967296, 9007199254740993, -1, -2, -77, -4294967297]
const SCAN_DIRS: Array[String] = ["res://core/", "res://core/verbs/", "res://ai/"]
const Dsl = preload("res://tests/support/board_dsl.gd")


# --- every file parses, and core/ai stay pure ---------------------------------------------

func test_every_core_verb_and_ai_script_loads_and_instantiates() -> void:
	var paths: Array[String] = _scan_paths()
	check(paths.has("res://core/duel.gd") and paths.has("res://core/verbs/convert.gd") and paths.has("res://ai/random_player.gd"),
		"the scan should find core, verb and ai scripts (found %d)" % paths.size())
	eq(_load_problems(paths), [], "every script under core/, core/verbs/ and ai/ should parse, load and instantiate")


func test_every_verb_script_is_registered_and_every_registered_verb_has_a_script() -> void:
	eq(_verb_problems(_gd_files("res://core/verbs/")), [],
		"every file in core/verbs/ should have a VerbRegistry entry and every entry should name a file there")


func test_core_and_ai_code_uses_no_nodes_time_or_global_rng() -> void:
	eq(_purity_problems(_scan_paths()), [],
		"core/ and ai/ code should name no Node, scene tree, Time, OS, Engine or global RNG call")


# --- SeedMix --------------------------------------------------------------------------------

func test_seedmix_roll_stays_in_range_for_extreme_seeds() -> void:
	var extremes: Array[int] = [0, -1, 9223372036854775807, -9223372036854775807 - 1, 4294967295, 4294967296, -4294967297]
	eq(_roll_range_problems(extremes, [1, 2, 7, 64]), [], "roll(seed, i, n) should stay in 0..n-1 for any seed, negative or wide")


func test_seedmix_same_seed_repeats_and_other_seeds_differ() -> void:
	var a: Array[int] = _rolls(42, 32, 1000)
	eq(_rolls(42, 32, 1000), a, "the same seed should give the same 32 rolls")
	eq(_count_equal_sequences(SEEDS, 32, 1000), 0, "no two of the listed seeds should give the same 32 rolls")


func test_seedmix_derive_gives_a_different_seed_per_salt() -> void:
	eq(_distinct_derived(5, 200), 200, "200 salts on one seed should derive 200 different seeds")


func test_seedmix_hash_flips_about_half_the_bits_when_one_input_bit_flips() -> void:
	var total: int = _avalanche_bit_total(1000, 0)
	check(total >= 14000 and total <= 18000, "over 1000 inputs the mean differing bits should be 14 to 18 of 32 (total %d, so mean %.2f)" % [total, total / 1000.0])


func test_seedmix_hash_flips_about_half_the_bits_whichever_input_bit_flips() -> void:
	eq(_avalanche_outlier_bits(1000, 15000, 17000), [], "flipping any one of the 32 input bits should change 15 to 17 output bits on average (outlier bits listed)")


func test_seedmix_roll_with_no_choices_logs_an_error_and_gives_zero() -> void:
	expect_errors(1, "n must be at least 1")
	eq(SeedMix.roll(5, 0, 0), 0, "a roll among 0 choices is refused with 0")


func test_seedmix_weighted_pick_with_zero_total_logs_an_error_and_gives_minus_one() -> void:
	expect_errors(1, "weights sum to zero")
	eq(SeedMix.pick_weighted(5, 0, PackedInt32Array([0, 0, 0])), -1, "weights that sum to 0 are refused with -1")


func test_shuffled_pair_gives_both_orders_across_seeds() -> void:
	var orders: Array[int] = _pair_order_counts(64)
	check(orders[0] > 0, "some seed in 0..63 should leave [0, 1] as it was (%d of 64)" % orders[0])
	check(orders[1] > 0, "some seed in 0..63 should swap it to [1, 0] (%d of 64)" % orders[1])


func test_pick_weighted_follows_the_weights_over_many_draws() -> void:
	var counts: Array[int] = _pick_counts(12345, 10000, PackedInt32Array([22, 22, 22, 22, 12]))
	check(absi(counts[0] - 2200) <= 200, "red picks should be near 2200 of 10000 (got %d)" % counts[0])
	check(absi(counts[1] - 2200) <= 200, "blue picks should be near 2200 of 10000 (got %d)" % counts[1])
	check(absi(counts[2] - 2200) <= 200, "green picks should be near 2200 of 10000 (got %d)" % counts[2])
	check(absi(counts[3] - 2200) <= 200, "yellow picks should be near 2200 of 10000 (got %d)" % counts[3])
	check(absi(counts[4] - 1200) <= 150, "skull, the last weight, should be picked near 1200 of 10000 (got %d)" % counts[4])


func test_pick_weighted_never_picks_a_zero_weight() -> void:
	var counts: Array[int] = _pick_counts(7, 600, PackedInt32Array([0, 3, 0, 5, 0]))
	eq(counts[0] + counts[2] + counts[4], 0, "zero-weight indices 0, 2 and 4 should never be picked")
	check(counts[1] > 0 and counts[3] > 0, "both positive weights should be picked (got %d and %d)" % [counts[1], counts[3]])


func test_shuffled_is_a_permutation_that_repeats_per_seed() -> void:
	var values: PackedInt32Array = PackedInt32Array([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11])
	var once: PackedInt32Array = SeedMix.shuffled(values, 3)
	var sorted_once: PackedInt32Array = once.duplicate()
	sorted_once.sort()
	eq(sorted_once, PackedInt32Array([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]), "a shuffle should keep every value exactly once")
	eq(SeedMix.shuffled(values, 3), once, "the same seed should give the same order")
	eq(values, PackedInt32Array([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]), "the input array should be left alone")
	check(_distinct_shuffles(values, SEEDS) >= SEEDS.size() - 1, "the listed seeds should give nearly all different orders")


# --- GemStream (N1, N2, sim_for) ------------------------------------------------------------

func test_n1_stream_draws_shown_gem_then_scripted_queue_in_order() -> void:
	var s: GemStream = GemStream.make(9, 0, Gem.RED, PackedInt32Array([Gem.BLUE, Gem.SKULL]))
	eq(s.draw(_weights()), Gem.RED, "the first draw should be the shown next gem")
	eq(s.next, Gem.BLUE, "after it the first scripted gem should be shown")
	eq(s.draw(_weights()), Gem.BLUE, "the second draw should be the first scripted gem")
	eq(s.draw(_weights()), Gem.SKULL, "the third draw should be the second scripted gem")
	check(Gem.is_gem(s.next), "once the queue is used up, the shown gem should come from the seed (got %d)" % s.next)


func test_n2_seeded_draws_follow_the_weight_order() -> void:
	var skull_only: GemStream = GemStream.make(3, 0, Gem.RED)
	var blue_only: GemStream = GemStream.make(3, 0, Gem.RED)
	eq(skull_only.upcoming(6, PackedInt32Array([0, 0, 0, 0, 1])), PackedInt32Array([Gem.RED, Gem.SKULL, Gem.SKULL, Gem.SKULL, Gem.SKULL, Gem.SKULL]),
		"weights [0,0,0,0,1] should draw only skulls after the shown gem")
	eq(blue_only.upcoming(6, PackedInt32Array([0, 1, 0, 0, 0])), PackedInt32Array([Gem.RED, Gem.BLUE, Gem.BLUE, Gem.BLUE, Gem.BLUE, Gem.BLUE]),
		"weights [0,1,0,0,0] should draw only blue after the shown gem")


func test_n2_seeded_draws_use_indices_0_1_2_3_in_order() -> void:
	var w: PackedInt32Array = _weights()
	var s: GemStream = GemStream.make(7, 0, Gem.RED)
	var want: PackedInt32Array = PackedInt32Array([Gem.RED, Gem.ALL[SeedMix.pick_weighted(7, 0, w)], Gem.ALL[SeedMix.pick_weighted(7, 1, w)],
		Gem.ALL[SeedMix.pick_weighted(7, 2, w)], Gem.ALL[SeedMix.pick_weighted(7, 3, w)]])
	eq(_draw_n(s, 5), want, "after the shown gem, draws should be the seed's picks at indices 0, 1, 2, 3")


func test_n2_seeded_gem_is_none_when_every_weight_is_zero() -> void:
	expect_errors(1, "weights sum to zero")
	eq(GemStream.seeded(3, 0, PackedInt32Array([0, 0, 0, 0, 0])), Gem.NONE, "weights that sum to 0 give no gem")


func test_n2_seeded_gem_is_none_for_a_weight_slot_past_the_skull() -> void:
	eq(GemStream.seeded(3, 0, PackedInt32Array([0, 0, 0, 0, 0, 1])), Gem.NONE, "a sixth weight has no gem, so its pick gives no gem")


func test_stream_nobody_set_up_never_draws_an_empty_cell() -> void:
	var s: GemStream = GemStream.new()
	var first: int = s.draw(_weights())
	check(Gem.is_gem(first), "a draw from an unset stream should still give a gem (got %d)" % first)
	check(Gem.is_gem(s.next), "and should leave a gem shown next (got %d)" % s.next)


func test_upcoming_previews_without_changing_the_stream() -> void:
	var s: GemStream = GemStream.make(77, 4, Gem.GREEN, PackedInt32Array([Gem.YELLOW]))
	var preview: PackedInt32Array = s.upcoming(8, _weights())
	eq(preview.slice(0, 2), PackedInt32Array([Gem.GREEN, Gem.YELLOW]), "a preview should start with the shown gem, then the queue")
	eq(s.upcoming(8, _weights()), preview, "a second preview should match the first")
	eq(_draw_n(s, 8), preview, "the draws should be exactly what the preview showed")


func test_stream_clone_draws_do_not_advance_the_original() -> void:
	var s: GemStream = GemStream.make(11, 2, Gem.YELLOW, PackedInt32Array([Gem.RED, Gem.BLUE, Gem.GREEN]))
	var before: PackedInt32Array = s.upcoming(6, _weights())
	var c: GemStream = s.clone()
	_draw_n(c, 4)
	eq(s.upcoming(6, _weights()), before, "drawing from a clone should leave the original's future alone")
	eq(_draw_n(s, 2), PackedInt32Array([Gem.YELLOW, Gem.RED]), "the original should still draw its own shown and queued gems")


func test_reseed_hidden_keeps_the_shown_gem_and_drops_the_scripted_queue() -> void:
	var no_skulls: PackedInt32Array = PackedInt32Array([1, 1, 1, 1, 0])
	var s: GemStream = GemStream.make(5, 0, Gem.RED, PackedInt32Array([Gem.SKULL, Gem.SKULL, Gem.SKULL, Gem.SKULL]))
	s.reseed_hidden(31)
	var after: PackedInt32Array = s.upcoming(5, no_skulls)
	eq(after[0], Gem.RED, "the shown gem should stay")
	check(not after.slice(1).has(Gem.SKULL), "the scripted skulls are hidden information and should be gone (got %s)" % [after])


func test_reseed_hidden_restarts_the_seeded_draws_from_the_first() -> void:
	var s: GemStream = GemStream.make(5, 9, Gem.RED)
	s.reseed_hidden(31)
	eq(s.upcoming(6, _weights()), GemStream.make(31, 0, Gem.RED).upcoming(6, _weights()), "after reseed the stream should draw as a new stream with the sample seed would")


func test_reseed_hidden_future_follows_the_sample_seed() -> void:
	var bases: Array[int] = [1, 2, 3, 5, 8, 13, 21, 34, 55, 89, 144, 233, 377, 610, 987, 1597, 2584, 4181, 6765, 10946]
	var differ: int = 0
	var repeat_problems: Array[String] = []
	for base: int in bases:
		var s: GemStream = GemStream.make(base, 2, Gem.GREEN, PackedInt32Array([Gem.SKULL]))
		var a: GemStream = s.clone()
		var b: GemStream = s.clone()
		var a_again: GemStream = s.clone()
		a.reseed_hidden(101)
		b.reseed_hidden(202)
		a_again.reseed_hidden(101)
		var fa: PackedInt32Array = a.upcoming(12, _weights())
		if fa != b.upcoming(12, _weights()):
			differ += 1
		if fa != a_again.upcoming(12, _weights()):
			repeat_problems.append("base seed %d" % base)
	check(differ >= 18, "sample seeds 101 and 202 should give different futures for nearly every base seed (%d of 20 differed)" % differ)
	eq(repeat_problems, [], "the same sample seed twice should give the same future")


func test_stream_public_copy_reveals_only_the_shown_gem() -> void:
	var a: GemStream = GemStream.make(1, 0, Gem.GREEN, PackedInt32Array([Gem.RED, Gem.RED]))
	var b: GemStream = GemStream.make(999, 17, Gem.GREEN)
	var pa: PackedInt32Array = a.public_copy().upcoming(6, _weights())
	eq(pa[0], Gem.GREEN, "a public copy should still show the next gem")
	eq(b.public_copy().upcoming(6, _weights()), pa, "public copies of streams that differ only past the shown gem should predict the same")
	check(a.public_copy().equals(GemStream.make(0, 0, Gem.GREEN)), "a public copy should hold the shown gem and no seed, draw count or queue")


func test_stream_equals_sees_each_field() -> void:
	var base: GemStream = GemStream.make(1, 0, Gem.GREEN)
	check(base.equals(GemStream.make(1, 0, Gem.GREEN)), "a stream equals the same stream rebuilt")
	check(not base.equals(GemStream.make(2, 0, Gem.GREEN)), "a different seed should make streams unequal")
	check(not base.equals(GemStream.make(1, 1, Gem.GREEN)), "a different draw count should make streams unequal")
	check(not base.equals(GemStream.make(1, 0, Gem.RED)), "a different shown gem should make streams unequal")
	check(not base.equals(GemStream.make(1, 0, Gem.GREEN, PackedInt32Array([Gem.RED]))), "a scripted queue should make streams unequal")
	check(not base.equals(null), "a stream does not equal null")


func test_stream_round_trips_through_json() -> void:
	eq(_stream_round_trip_problems(SEEDS), [], "a stream should survive to_dict, JSON and from_dict with the same future")


# --- BoardData -----------------------------------------------------------------------------

func test_board_clone_changes_do_not_reach_the_original() -> void:
	eq(_board_clone_problems(SEEDS, true), [], "changing a board clone's cells, streams or reshuffle count should leave the original alone")


func test_board_original_changes_do_not_reach_the_clone() -> void:
	eq(_board_clone_problems(SEEDS, false), [], "changing the original board should leave its clone alone")


func test_board_round_trips_through_json() -> void:
	eq(_board_round_trip_problems(SEEDS), [], "a board should survive to_dict, JSON and from_dict")


func test_board_equals_sees_each_field() -> void:
	var text: String = "Rs3 B\nG Y"
	var base: BoardData = Dsl.parse(text)
	var seed_changed: BoardData = base.clone()
	seed_changed.streams[1].seed_value = 5
	var shuffle_seed_changed: BoardData = base.clone()
	shuffle_seed_changed.shuffle_seed = 9
	var shuffle_count_changed: BoardData = base.clone()
	shuffle_count_changed.shuffle_count = 1
	var run_changed: BoardData = base.clone()
	run_changed.at(Vector2i(0, 1)).applied_run = 4
	var turns_changed: BoardData = base.clone()
	turns_changed.at(Vector2i(0, 0)).turns = 2
	check(base.equals(base.clone()), "a clone equals its original")
	check(not base.equals(null), "a board does not equal null")
	check(not base.equals(Dsl.parse(text, 1)), "a different owner should make boards unequal")
	check(not base.equals(Dsl.parse(text + "\nR B")), "an extra row should make boards unequal")
	check(not base.equals(shuffle_count_changed), "only the reshuffle count changed, so the boards are unequal")
	check(not base.equals(shuffle_seed_changed), "only the reshuffle seed changed, so the boards are unequal")
	check(not base.equals(seed_changed), "only one stream's seed changed, so the boards are unequal")
	check(not base.equals(run_changed), "only one cell's applied run changed, so the boards are unequal")
	check(not base.equals(turns_changed), "only one cell's mark count changed, so the boards are unequal")


func test_board_rows_and_columns_stop_at_the_edge() -> void:
	var b: BoardData = Dsl.parse("R B G Y\nB G Y R\nG Y R B")
	eq(b.row_cells(0), [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)], "row 0 of a 4x3 board has four cells")
	eq(b.row_cells(2).size(), 4, "row 2, the last row, has four cells")
	eq(b.row_cells(3), [], "row 3 is off a 3-row board and has no cells")
	eq(b.column_cells(0), [Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2)], "column 0, the first column, has three cells")
	eq(b.column_cells(3), [Vector2i(3, 0), Vector2i(3, 1), Vector2i(3, 2)], "column 3, the last column, has three cells")
	eq(b.column_cells(4), [], "column 4 is off a 4-column board and has no cells")
	eq(b.column_cells(-1), [], "column -1 is off the board and has no cells")


func test_board_next_gem_is_none_off_the_board() -> void:
	var b: BoardData = Dsl.parse("R B G Y")
	Dsl.script_columns(b, ["R", "B", "G", "Y"])
	eq([b.next_gem(0), b.next_gem(3)], [Gem.RED, Gem.YELLOW], "the first and last columns show their scripted gems")
	eq([b.next_gem(4), b.next_gem(-1)], [Gem.NONE, Gem.NONE], "a column past the edge or before the first shows nothing")


func test_board_counts_marks_and_finds_empty_cells() -> void:
	var marked: BoardData = Dsl.parse("Rs3 Bl2 Gf1\nYs1 R B")
	eq([marked.count_mark(Mark.STONE), marked.count_mark(Mark.LOCK), marked.count_mark(Mark.FUSE), marked.count_mark(Mark.FOG)], [2, 1, 1, 0],
		"two Stones, one Lock, one Fuse and no Fog")
	eq(Dsl.parse("R ..\nB G").has_empty(), true, "a board with an empty cell reports it")
	eq(Dsl.parse("R B\nG Y").has_empty(), false, "a full board reports no empty cell")


func test_board_public_copy_hides_streams_and_the_reshuffle_source() -> void:
	var a: BoardData = _gen_board(42)
	var b: BoardData = _with_other_hidden_data(a)
	check(not a.equals(b), "the two boards should differ in hidden data")
	check(a.public_copy().equals(b.public_copy()), "boards that differ only in hidden refill data should have equal public copies")
	eq(a.public_copy().gems(), a.gems(), "a public copy should keep every cell")
	eq(a.public_copy().next_row(), a.next_row(), "a public copy should keep the next-gem row")


func test_board_index_and_position_agree_on_a_non_square_board() -> void:
	var b: BoardData = BoardData.make(4, 3)
	eq(b.index_of(Vector2i(3, 2)), 11, "(3, 2) on a 4x3 board should be index 11")
	eq(b.pos_of(11), Vector2i(3, 2), "index 11 on a 4x3 board should be (3, 2)")
	eq(b.index_of(Vector2i(1, 2)), 9, "(1, 2) on a 4x3 board should be index 9")
	eq(b.index_of(Vector2i(4, 0)), -1, "a column past the edge should be off the board (E15: nothing wraps)")
	eq(b.index_of(Vector2i(-1, 1)), -1, "a negative column should be off the board")
	eq(b.index_of(Vector2i(0, 3)), -1, "a row past the bottom should be off the board")
	check(b.at(Vector2i(0, 3)) == null, "at() off the board should give null")


func test_board_neighbours_clip_at_the_edge_in_reading_order() -> void:
	var b: BoardData = BoardData.make(4, 3)
	eq(b.neighbours(Vector2i(0, 0)), [Vector2i(1, 0), Vector2i(0, 1)], "a corner has two neighbours, right then down")
	eq(b.neighbours(Vector2i(2, 0)), [Vector2i(1, 0), Vector2i(3, 0), Vector2i(2, 1)], "a top-edge cell has left, right, down")
	eq(b.neighbours(Vector2i(1, 1)), [Vector2i(1, 0), Vector2i(0, 1), Vector2i(2, 1), Vector2i(1, 2)], "an inner cell has up, left, right, down")
	eq(b.neighbours(Vector2i(3, 2)), [Vector2i(3, 1), Vector2i(2, 2)], "the bottom-right corner has up and left")


func test_sort_reading_orders_rows_first_then_columns() -> void:
	var cells: Array[Vector2i] = [Vector2i(2, 1), Vector2i(0, 2), Vector2i(1, 1), Vector2i(3, 0), Vector2i(1, 1)]
	eq(BoardData.sort_reading(cells), [Vector2i(3, 0), Vector2i(1, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(0, 2)],
		"reading order is row 0 first, then column 0 first (K8)")
	eq(cells[0], Vector2i(2, 1), "sort_reading should leave its input alone")


func test_cells_with_gem_skip_stones_but_keep_locks_and_fuses() -> void:
	var b: BoardData = BoardData.make(4, 1)
	b.put(Vector2i(0, 0), Cell.make(Gem.RED))
	b.put(Vector2i(1, 0), Cell.make(Gem.RED, Mark.STONE, 2))
	b.put(Vector2i(2, 0), Cell.make(Gem.RED, Mark.LOCK, 2))
	b.put(Vector2i(3, 0), Cell.make(Gem.RED, Mark.FUSE, 3))
	eq(b.cells_with_gem(Gem.RED), [Vector2i(0, 0), Vector2i(2, 0), Vector2i(3, 0)], "a Stone's covered gem is not a red gem; Locked and Fused gems are")
	eq(b.cells_with_mark(Mark.STONE), [Vector2i(1, 0)], "the Stone is found by its mark")


# --- SeatData and DuelState ---------------------------------------------------------------

func test_seat_clone_changes_do_not_reach_the_original() -> void:
	var s: SeatData = _seat()
	var snap: Dictionary = s.to_dict()
	var c: SeatData = s.clone()
	c.mana[2] = 29
	c.cooldowns[1] = 3
	c.cooldown_runs[1] = 8
	c.extra_turn_cast_runs[1] = 9
	c.affinity[0] = Gem.BLUE
	c.riposte_turns = 0
	eq(s.to_dict(), snap, "changing a seat clone's mana, cooldowns, X1 cast runs, affinity or Riposte should leave the original alone")


func test_seat_original_changes_do_not_reach_the_clone() -> void:
	var s: SeatData = _seat()
	var c: SeatData = s.clone()
	var csnap: Dictionary = c.to_dict()
	s.mana[0] = 1
	s.cooldowns[3] = 2
	s.cooldown_runs[3] = 9
	s.extra_turn_cast_runs[3] = 9
	s.affinity[1] = Gem.RED
	s.guard = 0
	eq(c.to_dict(), csnap, "changing the original seat should leave its clone alone")


func test_seat_round_trips_through_json() -> void:
	var s: SeatData = _seat()
	var back: SeatData = SeatData.from_dict(_json(s.to_dict()))
	check(back.equals(s), "a seat with every status set should survive to_dict, JSON and from_dict")


func test_seat_mana_of_reads_by_colour_and_gives_zero_for_a_skull() -> void:
	var s: SeatData = SeatData.new()
	s.mana = PackedInt32Array([3, 0, 17, 25])
	eq([s.mana_of(Gem.RED), s.mana_of(Gem.GREEN), s.mana_of(Gem.YELLOW)], [3, 17, 25], "red, green and yellow read slots 0, 2 and 3")
	eq(s.mana_of(Gem.SKULL), 0, "a skull is not a mana colour, so it holds 0")


func test_duel_state_clone_changes_do_not_reach_the_original() -> void:
	var st: DuelState = _state()
	var snap: Dictionary = st.to_dict()
	var c: DuelState = st.clone()
	c.boards[0].at(Vector2i(0, 0)).gem = Gem.SKULL
	c.boards[1].streams[0].draw(_weights())
	c.seats[1].mana[0] = 19
	c.seats[0].hp = 1
	c.turn = 99
	eq(st.to_dict(), snap, "changing a clone's boards, streams, seats or turn should leave the original alone")


func test_duel_state_original_changes_do_not_reach_the_clone() -> void:
	var st: DuelState = _state()
	var c: DuelState = st.clone()
	var csnap: Dictionary = c.to_dict()
	st.boards[1].at(Vector2i(1, 1)).mark = Mark.FUSE
	st.boards[0].streams[2].draw(_weights())
	st.seats[0].daze_turns = 4
	st.run = 50
	eq(c.to_dict(), csnap, "changing the original duel state should leave its clone alone")


func test_duel_state_round_trips_through_json() -> void:
	var st: DuelState = _state()
	var back: DuelState = DuelState.from_dict(_json(st.to_dict()), st.classes)
	eq(back.to_dict(), st.to_dict(), "a duel state should survive to_dict, JSON and from_dict")
	check(back.boards[1].equals(st.boards[1]), "board 1 should come back equal, streams included")


# --- GameEvent, EventSink, MatchRecord -----------------------------------------------------

func test_every_event_type_survives_json_with_its_value_types() -> void:
	var rows: Array[GameEvent] = _event_rows()
	eq(_sorted_types(rows), _sorted_strings(GameEvent.TYPES), "the table should hold one row for every event type")
	eq(_event_round_trip_problems(rows), [], "every event should come back from JSON with the same cells, names, int lists and ints")


func test_event_equals_sees_the_wave_and_the_data() -> void:
	var base: GameEvent = GameEvent.make(GameEvent.MATCHED, 0, 0, &"swap", 1, {"size": 3})
	check(base.equals(GameEvent.make(GameEvent.MATCHED, 0, 0, &"swap", 1, {"size": 3})), "two events made with the same arguments are equal")
	check(not base.equals(GameEvent.make(GameEvent.MATCHED, 0, 0, &"swap", 2, {"size": 3})), "wave 1 against wave 2 should be unequal")
	check(not base.equals(GameEvent.make(GameEvent.MATCHED, 0, 0, &"swap", 1, {"size": 4})), "one changed data value should make events unequal")
	check(not base.equals(null), "an event does not equal null")


func test_sink_stamps_cause_and_wave_when_an_event_is_added() -> void:
	var sink: EventSink = EventSink.new()
	sink.cause = GameEvent.CAUSE_SWAP
	sink.wave = 2
	sink.add(GameEvent.MATCHED, 0, 0, {"size": 3})
	sink.cause = GameEvent.CAUSE_TICK
	sink.wave = 0
	sink.add(GameEvent.MARK_TICK, 1, 1, {"turns": 2})
	var out: Array[GameEvent] = sink.take()
	eq([out[0].cause, out[0].wave], [&"swap", 2], "the first event keeps the cause and wave it was added under")
	eq([out[1].cause, out[1].wave], [&"tick", 0], "the second event keeps its own cause and wave")
	eq(sink.count(), 0, "take should empty the sink")


# --- GameRules -------------------------------------------------------------------------------

func test_rules_file_is_valid_and_every_key_reaches_game_rules() -> void:
	var d: Dictionary = _ints(_read_json(GameRules.DEFAULT_PATH))
	eq(GameRules.validate(d), "", "data/rules.json should pass validation")
	eq(GameRules.load_default().to_dict(), d, "load_default should carry every number in data/rules.json")


func test_rules_map_each_key_to_its_own_field() -> void:
	var d: Dictionary = {"board_cols": 1, "board_rows": 2, "match_line": 3, "mana_per_gem": 4, "affinity_bonus": 5,
		"mana_cap": 6, "affinity_cap": 7, "skull_damage": 8, "stone_turns": 9, "lock_turns": 10, "fog_turns": 11,
		"hex_turns": 12, "daze_turns": 13, "fuse_blast_damage": 14, "extra_turn_line": 15, "surge_line": 16,
		"surge_waves": 17, "second_player_mana": 18, "turn_limit": 19, "long_duel_turns": 20,
		"gem_weights": {"red": 21, "blue": 22, "green": 23, "yellow": 24, "skull": 25}}
	eq(GameRules.validate(d), "", "the distinct-value rules object should be valid")
	eq(GameRules.from_dict(d).to_dict(), d, "each key should land in its own field and come back unchanged")


func test_rules_validate_refuses_bad_objects_with_a_clear_error() -> void:
	var rows: Array[Dictionary] = [
		{"set": {"stone_turn": 3}, "want": "unknown key 'stone_turn'"},
		{"drop": "lock_turns", "want": "missing key 'lock_turns'"},
		{"set": {"mana_cap": "20"}, "want": "'mana_cap' must be a whole number"},
		{"set": {"board_cols": 8.5}, "want": "'board_cols' must be a whole number"},
		{"set": {"gem_weights": [22, 22, 22, 22, 12]}, "want": "'gem_weights' must be an object"},
		{"set": {"gem_weights": {"red": 22, "blue": 22, "green": 22, "yellow": 22}}, "want": "gem_weights is missing 'skull'"},
		{"set": {"gem_weights": {"red": 1, "blue": 1, "green": 1, "yellow": 1, "skull": 1, "purple": 1}}, "want": "unknown gem 'purple' in gem_weights"},
		{"set": {"gem_weights": {"red": -2, "blue": 1, "green": 1, "yellow": 1, "skull": 1}}, "want": "gem_weights 'red' must be a whole number, not negative"},
		{"set": {"gem_weights": {"red": 0, "blue": 0, "green": 0, "yellow": 0, "skull": 0}}, "want": "gem_weights must not all be zero"},
		{"set": {"board_cols": 8.0, "turn_limit": 300.0}, "want": ""},
	]
	eq(_rules_row_problems(rows), [], "each bad rules object should be refused with its own message, and JSON whole floats accepted")


func test_rules_validate_limits_at_the_edge_and_one_past() -> void:
	var rows: Array[Dictionary] = [
		{"set": {"skull_damage": 0}, "want": ""},
		{"set": {"skull_damage": -1}, "want": "'skull_damage' must not be negative"},
		{"set": {"board_cols": 1}, "want": ""},
		{"set": {"board_cols": 0}, "want": "the board must be at least 1x1"},
		{"set": {"board_cols": -1}, "want": "'board_cols' must not be negative"},
		{"set": {"board_rows": 1}, "want": ""},
		{"set": {"board_rows": 0}, "want": "the board must be at least 1x1"},
		{"set": {"board_rows": -1}, "want": "'board_rows' must not be negative"},
		{"set": {"gem_weights": {"red": 0, "blue": 1, "green": 1, "yellow": 1, "skull": 1}}, "want": ""},
		{"set": {"gem_weights": {"red": -1, "blue": 1, "green": 1, "yellow": 1, "skull": 1}}, "want": "gem_weights 'red' must be a whole number, not negative"},
		{"set": {"gem_weights": {"red": 0, "blue": 0, "green": 0, "yellow": 0, "skull": 1}}, "want": ""},
		{"set": {"gem_weights": {"red": 0, "blue": 0, "green": 0, "yellow": 0, "skull": 0}}, "want": "gem_weights must not all be zero"},
	]
	eq(_rules_row_problems(rows), [], "each limit should accept its smallest legal value and refuse the next one down")


func test_rules_numbers_drive_caps_and_mark_counts() -> void:
	var d: Dictionary = _valid_rules()
	d["mana_cap"] = 7
	d["affinity_cap"] = 11
	d["stone_turns"] = 5
	d["lock_turns"] = 4
	d["fog_turns"] = 6
	var r: GameRules = GameRules.from_dict(d)
	eq([r.cap(false), r.cap(true)], [7, 11], "cap() should read mana_cap without affinity and affinity_cap with it (E1)")
	eq([r.mark_turns(Mark.STONE), r.mark_turns(Mark.LOCK), r.mark_turns(Mark.FOG), r.mark_turns(Mark.FUSE)], [5, 4, 6, 0],
		"mark_turns should read each mark's own count; a Fuse always takes the skill's number")


func test_rules_gem_weights_drive_stream_draws_whatever_the_key_order() -> void:
	var d: Dictionary = _valid_rules()
	d["gem_weights"] = {"skull": 0, "yellow": 5, "green": 0, "red": 0, "blue": 0}
	var r: GameRules = GameRules.from_dict(d)
	var s: GemStream = GemStream.make(21, 0, Gem.RED)
	eq(s.upcoming(5, r.gem_weights), PackedInt32Array([Gem.RED, Gem.YELLOW, Gem.YELLOW, Gem.YELLOW, Gem.YELLOW]),
		"a yellow-only weight table, written in any key order, should refill only yellow")


# --- SkillDef and ClassDef -------------------------------------------------------------------

func test_e9_skill_is_hostile_when_any_step_aims_at_the_enemy() -> void:
	var rows: Array[Dictionary] = [
		{"steps": [{"verb": "convert", "board": "enemy", "to": "stone"}], "want": true, "what": "Wall (enemy board)"},
		{"steps": [{"verb": "shatter", "board": "enemy"}, {"verb": "strike", "target": "enemy", "amount": 0}], "want": true, "what": "Rubble"},
		{"steps": [{"verb": "guard", "target": "self", "amount": 8}], "want": false, "what": "Bulwark (self)"},
		{"steps": [{"verb": "harvest", "board": "own"}, {"verb": "extra_turn", "target": "self"}], "want": false, "what": "Quarry (own board)"},
		{"steps": [{"verb": "strike", "target": "enemy", "amount": 4}, {"verb": "extra_turn", "target": "self"}], "want": true, "what": "Lunge (one enemy step)"},
		{"steps": [{"verb": "daze", "target": "enemy"}], "want": true, "what": "Feint"},
		{"steps": [{"verb": "riposte", "target": "self", "turns": 3}], "want": false, "what": "Riposte (self)"},
	]
	eq(_hostile_problems(rows), [], "a skill should be hostile exactly when some step aims at the enemy or the enemy board")


func test_e9_passive_aimed_at_the_enemy_board_is_not_hostile() -> void:
	var p: SkillDef = SkillDef.passive_from_dict({"trigger": "surge", "steps": [{"verb": "reset_thaw", "board": "enemy"}]}, &"mason")
	eq(p.hostile, false, "a passive is not a skill, so Ward and Riposte never catch it, even aimed at the enemy board")
	eq(p.id, &"mason_passive", "a passive with no id is named after its class")


func test_m8_grants_extra_turn_finds_the_verb_in_any_step() -> void:
	var fencer: SkillDef = SkillDef.passive_from_dict({"trigger": "surge", "steps": [{"verb": "extra_turn", "target": "self"}]}, &"fencer")
	var mason: SkillDef = SkillDef.passive_from_dict({"trigger": "surge", "steps": [{"verb": "reset_thaw", "board": "enemy"}]}, &"mason")
	var lunge: SkillDef = SkillDef.from_dict({"id": "lunge", "slot": "payoff", "steps": [
		{"verb": "strike", "target": "enemy", "amount": 4}, {"verb": "extra_turn", "target": "self"}]})
	eq([fencer.grants_extra_turn(), mason.grants_extra_turn(), lunge.grants_extra_turn()], [true, false, true],
		"M8 applies to the Extra-turn passive only, and the verb counts in any step")


func test_skill_cost_maps_colour_names_to_mana_slots() -> void:
	eq(SkillDef.cost_from_dict({"green": 6, "red": 4}), PackedInt32Array([4, 0, 6, 0]), "6G 4R should be [red 4, blue 0, green 6, yellow 0]")
	eq(SkillDef.cost_from_dict({"yellow": 8.0, "blue": 4.0}), PackedInt32Array([0, 4, 0, 8]), "JSON float costs should land as ints by colour")


func test_skill_steps_from_json_hold_ints_not_floats() -> void:
	var parsed: Variant = JSON.parse_string('{"id": "wall", "slot": "engine", "cost": {"green": 6, "red": 4}, "steps": [{"verb": "convert", "board": "enemy", "turns": 3, "riders": [{"kind": "per_held", "per": 10, "amount": 1}]}]}')
	var s: SkillDef = SkillDef.from_dict(parsed)
	var rider: Dictionary = s.steps[0]["riders"][0]
	eq(typeof(rider["per"]), TYPE_INT, "a rider's whole number from JSON should be an int, so verbs can use it as a count")
	eq(typeof(s.steps[0]["turns"]), TYPE_INT, "a step's whole number from JSON should be an int")


func test_class_skills_land_in_slot_order_whatever_the_file_order() -> void:
	var c: ClassDef = ClassDef.from_dict(_class_dict("test", {"kind": "row"}, ["flex", "engine", "defence", "payoff"]))
	eq([c.skill(0).id, c.skill(1).id, c.skill(2).id, c.skill(3).id], [&"s_engine", &"s_payoff", &"s_defence", &"s_flex"],
		"slot 0 should be the engine skill, so a cast command for slot 0 casts it")
	check(c.skill(4) == null and c.skill(-1) == null, "slots outside 0..3 should hold nothing")


# --- Commands --------------------------------------------------------------------------------

func test_normalize_puts_swap_cells_in_reading_order() -> void:
	var n: Dictionary = Commands.normalize(Commands.swap(Vector2i(1, 2), Vector2i(1, 1)))
	eq(n, {"type": "swap", "a": [1, 1], "b": [1, 2]}, "the earlier cell in reading order should become `a`")
	check(Commands.same(Commands.swap(Vector2i(3, 0), Vector2i(2, 0)), Commands.swap(Vector2i(2, 0), Vector2i(3, 0))),
		"a swap and its reverse should be the same command")


func test_normalize_turns_json_floats_into_ints() -> void:
	var parsed: Variant = JSON.parse_string('{"type": "cast", "slot": 2, "anchor": [3, 1]}')
	var n: Dictionary = Commands.normalize(parsed)
	eq(typeof(n["slot"]), TYPE_INT, "a wire slot should become an int")
	eq(typeof(n["anchor"][0]), TYPE_INT, "a wire anchor should hold ints")
	check(Commands.same(parsed, Commands.cast(2, Vector2i(3, 1))), "a wire cast should equal the same built cast")


func test_normalize_refuses_malformed_commands() -> void:
	var rows: Array[Dictionary] = [
		{}, {"type": "jump"}, {"type": "swap", "a": [0, 0]}, {"type": "swap", "a": [0], "b": [0, 1]},
		{"type": "swap", "a": "0,0", "b": [0, 1]}, {"type": "cast"}, {"type": "cast", "slot": "1"},
		{"type": "cast", "slot": 1, "anchor": [1, 2, 3]}, {"type": "cast", "slot": 1, "anchor": null},
	]
	eq(_normalize_accepted(rows), [], "every malformed command should normalize to {}")
	eq(Commands.same({}, {}), false, "two empty commands should not count as the same command")


func test_cast_with_and_without_an_anchor_are_different_commands() -> void:
	check(not Commands.cast(1).has("anchor"), "a cast with no target should carry no anchor key")
	eq(Commands.same(Commands.cast(1), Commands.cast(1, Vector2i(0, 0))), false, "a targeted cast should differ from an untargeted one")


# --- ResolveCtx (E10, E13 joins) ------------------------------------------------------------

func test_e10_reflect_sends_enemy_aimed_steps_to_the_caster() -> void:
	var ctx: ResolveCtx = ResolveCtx.make(_state(), 0, null, Vector2i(2, 1), &"wall", EventSink.new())
	var enemy_board: Dictionary = {"verb": "convert", "board": "enemy"}
	var own_board: Dictionary = {"verb": "harvest", "board": "own"}
	var enemy_seat: Dictionary = {"verb": "strike", "target": "enemy"}
	var self_seat: Dictionary = {"verb": "guard", "target": "self"}
	eq([ctx.board_for(enemy_board), ctx.scorer_for(enemy_board), ctx.board_for(own_board), ctx.scorer_for(own_board)], [1, -1, 0, 0],
		"before reflection: enemy board 1 scoring for nobody, own board 0 scoring for the caster")
	ctx.reflect()
	eq([ctx.board_for(enemy_board), ctx.scorer_for(enemy_board), ctx.seat_for(enemy_seat)], [0, -1, 0],
		"reflected: the enemy-aimed board step hits board 0 and still scores for nobody; the enemy-aimed seat step hits the caster")
	eq([ctx.board_for(own_board), ctx.scorer_for(own_board), ctx.seat_for(self_seat)], [0, 0, 0],
		"reflected: steps aimed at the caster resolve as usual")


func test_ctx_for_caster_seat_1_aims_enemy_steps_at_seat_0() -> void:
	var ctx: ResolveCtx = ResolveCtx.make(_state(), 1, null, ResolveCtx.NO_ANCHOR, &"wall", EventSink.new())
	eq(ctx.board_for({"verb": "convert", "board": "enemy"}), 0, "seat 1's enemy-board step works on board 0")
	eq(ctx.board_for({"verb": "harvest", "board": "own"}), 1, "seat 1's own-board step works on board 1")
	eq(ctx.seat_for({"verb": "strike", "target": "enemy"}), 0, "seat 1's enemy-target step hits seat 0")
	eq(ctx.seat_for({"verb": "guard", "target": "self"}), 1, "seat 1's self-target step hits seat 1")
	eq(ctx.enemy(), 0, "seat 1's enemy is seat 0")


func test_ctx_for_caster_seat_0_has_seat_1_as_its_enemy() -> void:
	var ctx: ResolveCtx = ResolveCtx.make(_state(), 0, null, ResolveCtx.NO_ANCHOR, &"wall", EventSink.new())
	eq(ctx.enemy(), 1, "seat 0's enemy is seat 1")
	eq(ctx.seat_for({"verb": "strike", "target": "enemy"}), 1, "seat 0's enemy-target step hits seat 1")


func test_e10_reflect_marks_the_ctx_and_aims_enemy_steps_at_the_caster() -> void:
	var ctx: ResolveCtx = ResolveCtx.make(_state(), 1, null, ResolveCtx.NO_ANCHOR, &"wall", EventSink.new())
	eq(ctx.reflected, false, "a new context is not reflected")
	eq(ctx.target, 0, "before reflection seat 1 aims at seat 0")
	ctx.reflect()
	eq(ctx.reflected, true, "after reflect() the context is reflected")
	eq(ctx.target, 1, "after reflection enemy-aimed steps hit the caster, seat 1")


func test_e10_reflected_step_keeps_the_casters_pattern_and_anchor() -> void:
	var ctx: ResolveCtx = ResolveCtx.make(_state(), 1, null, Vector2i(3, 2), &"wall", EventSink.new())
	ctx.reflect()
	eq(ctx.pattern(), {"kind": "column_from_bottom", "length": 3}, "a reflected step should use the caster's Pattern, not the target's")
	eq(ctx.anchor, Vector2i(3, 2), "and the same anchor")


func test_e13_ctx_mana_is_the_snapshot_after_paying() -> void:
	var st: DuelState = _state()
	st.seats[0].mana = PackedInt32Array([1, 2, 21, 4])
	var ctx: ResolveCtx = ResolveCtx.make(st, 0, null, ResolveCtx.NO_ANCHOR, &"quarry", EventSink.new())
	st.seats[0].mana[2] = 29
	eq(ctx.mana, PackedInt32Array([1, 2, 21, 4]), "riders should read the mana held right after paying, not mana a Harvest added later")


func test_touch_marks_the_board_and_keeps_the_count_for_each_riders() -> void:
	var ctx: ResolveCtx = ResolveCtx.make(_state(), 0, null, ResolveCtx.NO_ANCHOR, &"rubble", EventSink.new())
	ctx.begin_step()
	ctx.touch(1, [Vector2i(0, 0), Vector2i(2, 0), Vector2i(4, 1)])
	eq([ctx.touched_board(0), ctx.touched_board(1), ctx.count], [false, true, 3], "touching board 1 with three cells marks board 1 for a cascade")
	ctx.begin_step()
	eq([ctx.touched_board(1), ctx.count], [false, 3], "the next step starts untouched but still reads the last count (Strike 3 each)")
	ctx.touch(0, [])
	eq([ctx.touched_board(0), ctx.count], [false, 0], "an empty touch sets the count to 0 and asks for no cascade")


# --- helpers ---------------------------------------------------------------------------------

func _weights() -> PackedInt32Array:
	return PackedInt32Array([22, 22, 22, 22, 12])


func _scan_paths() -> Array[String]:
	var out: Array[String] = []
	for d: String in SCAN_DIRS:
		out.append_array(_gd_files(d))
	return out


func _gd_files(dir: String) -> Array[String]:
	var out: Array[String] = []
	var names: PackedStringArray = DirAccess.get_files_at(dir)
	for f: String in names:
		if f.ends_with(".gd"):
			out.append(dir + f)
	out.sort()
	return out


func _load_problems(paths: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for p: String in paths:
		var script: GDScript = load(p) as GDScript
		if script == null:
			out.append(p + ": did not load")
			continue
		if not script.can_instantiate():
			out.append(p + ": cannot be instantiated")
			continue
		var inst: Variant = script.new()
		if inst == null:
			out.append(p + ": new() gave null")
	return out


func _verb_problems(paths: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for p: String in paths:
		var id: String = p.get_file().get_basename()
		if not VerbRegistry.has_verb(StringName(id)):
			out.append(p + ": not in VerbRegistry")
	for id: StringName in VerbRegistry.ids():
		var path: String = "res://core/verbs/%s.gd" % id
		if not paths.has(path):
			out.append("%s: registered but %s is not in core/verbs/" % [id, path])
	return out


func _purity_problems(paths: Array[String]) -> Array[String]:
	var patterns: Array[String] = [
		"\\bNode(2D|3D)?\\b", "\\bControl\\b", "\\bSceneTree\\b", "\\bget_tree\\s*\\(", "\\bget_node\\s*\\(",
		"\\bTime\\s*\\.", "\\bOS\\s*\\.", "\\bEngine\\s*\\.", "\\bInput\\s*\\.", "\\$[A-Za-z_]",
		"\\brand(i|f|i_range|f_range|fn)\\s*\\(", "\\brandomize\\s*\\(", "\\bseed\\s*\\(", "\\bRandomNumberGenerator\\b",
		"\\.shuffle\\s*\\(", "\\.pick_random\\s*\\(",
	]
	var regs: Array[RegEx] = []
	for pat: String in patterns:
		regs.append(RegEx.create_from_string(pat))
	var out: Array[String] = []
	for p: String in paths:
		var lines: PackedStringArray = FileAccess.get_file_as_string(p).split("\n")
		for i: int in range(lines.size()):
			var code: String = _code_only(lines[i])
			for r: RegEx in regs:
				if r.search(code) != null:
					out.append("%s:%d: %s" % [p, i + 1, r.get_pattern()])
	return out


## The line with comments removed and string contents blanked, so words in text never count.
func _code_only(line: String) -> String:
	var out: String = ""
	var quote: String = ""
	var i: int = 0
	while i < line.length():
		var ch: String = line[i]
		if quote != "":
			if ch == "\\":
				out += "  "
				i += 2
				continue
			if ch == quote:
				quote = ""
				out += ch
			else:
				out += " "
		elif ch == "#":
			break
		else:
			if ch == "\"" or ch == "'":
				quote = ch
			out += ch
		i += 1
	return out


func _roll_range_problems(seeds: Array[int], ns: Array[int]) -> Array[String]:
	var out: Array[String] = []
	for s: int in seeds:
		for n: int in ns:
			for i: int in range(40):
				var v: int = SeedMix.roll(s, i, n)
				if v < 0 or v >= n:
					out.append("seed %d index %d n %d gave %d" % [s, i, n, v])
	return out


func _rolls(seed_value: int, count: int, n: int) -> Array[int]:
	var out: Array[int] = []
	for i: int in range(count):
		out.append(SeedMix.roll(seed_value, i, n))
	return out


func _count_equal_sequences(seeds: Array[int], count: int, n: int) -> int:
	var seen: Dictionary = {}
	var dupes: int = 0
	for s: int in seeds:
		var key: String = str(_rolls(s, count, n))
		if seen.has(key):
			dupes += 1
		seen[key] = true
	return dupes


func _distinct_derived(seed_value: int, salts: int) -> int:
	var seen: Dictionary = {}
	for salt: int in range(salts):
		seen[SeedMix.derive(seed_value, salt)] = true
	return seen.size()


func _pick_counts(seed_value: int, draws: int, weights: PackedInt32Array) -> Array[int]:
	var counts: Array[int] = []
	counts.resize(weights.size())
	counts.fill(0)
	for i: int in range(draws):
		var k: int = SeedMix.pick_weighted(seed_value, i, weights)
		counts[k] += 1
	return counts


func _avalanche_bit_total(count: int, flipped_bit: int) -> int:
	var total: int = 0
	for x: int in range(count):
		var diff: int = SeedMix.hash32(x) ^ SeedMix.hash32(x ^ (1 << flipped_bit))
		for bit: int in range(32):
			total += (diff >> bit) & 1
	return total


func _avalanche_outlier_bits(count: int, low_total: int, high_total: int) -> Array[int]:
	var out: Array[int] = []
	for flipped: int in range(32):
		var total: int = _avalanche_bit_total(count, flipped)
		if total < low_total or total > high_total:
			out.append(flipped)
	return out


func _pair_order_counts(count: int) -> Array[int]:
	var kept: int = 0
	var swapped: int = 0
	for s: int in range(count):
		var out: PackedInt32Array = SeedMix.shuffled(PackedInt32Array([0, 1]), s)
		if out[0] == 0:
			kept += 1
		else:
			swapped += 1
	return [kept, swapped]


func _distinct_shuffles(values: PackedInt32Array, seeds: Array[int]) -> int:
	var seen: Dictionary = {}
	for s: int in seeds:
		seen[str(SeedMix.shuffled(values, s))] = true
	return seen.size()


func _draw_n(s: GemStream, n: int) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for i: int in range(n):
		out.append(s.draw(_weights()))
	return out


func _stream_round_trip_problems(seeds: Array[int]) -> Array[String]:
	var out: Array[String] = []
	for s: int in seeds:
		var st: GemStream = GemStream.make(SeedMix.derive(s, 1), SeedMix.roll(s, 2, 9), Gem.ALL[SeedMix.roll(s, 3, 5)], PackedInt32Array([Gem.SKULL, Gem.BLUE]))
		var back: GemStream = GemStream.from_dict(_json(st.to_dict()))
		if not back.equals(st) or back.upcoming(6, _weights()) != st.upcoming(6, _weights()):
			out.append("seed %d: %s came back as %s" % [s, st.to_dict(), back.to_dict()])
	return out


## A board of 1..6 by 1..6 cells with empties, every mark, counts, runs, queues and seeds. Seeds
## are 32-bit derived values, as in a real duel.
func _gen_board(s: int) -> BoardData:
	var cols: int = 1 + SeedMix.roll(s, 0, 6)
	var rows: int = 1 + SeedMix.roll(s, 1, 6)
	var b: BoardData = BoardData.make(cols, rows, SeedMix.roll(s, 2, 2))
	var k: int = 3
	for i: int in range(cols * rows):
		var g: int = SeedMix.roll(s, k, 6)
		var m: int = SeedMix.roll(s, k + 1, 5)
		var turns: int = 1 + SeedMix.roll(s, k + 2, 9)
		var run: int = SeedMix.roll(s, k + 3, 40) - 1
		k += 4
		if g == Gem.NONE:
			continue
		if m == Mark.NONE:
			b.cells[i].copy_from(Cell.make(g))
		else:
			b.cells[i].copy_from(Cell.make(g, m, turns, run))
	for c: int in range(cols):
		var q: PackedInt32Array = PackedInt32Array()
		for j: int in range(SeedMix.roll(s, k, 4)):
			q.append(Gem.ALL[SeedMix.roll(s, k + 1 + j, 5)])
		b.streams[c] = GemStream.make(SeedMix.derive(s, 100 + c), SeedMix.roll(s, k + 6, 10), Gem.ALL[SeedMix.roll(s, k + 7, 5)], q)
		k += 8
	b.shuffle_seed = SeedMix.derive(s, 999)
	b.shuffle_count = SeedMix.roll(s, k, 7)
	return b


func _mutate_board(b: BoardData) -> void:
	b.cells[0].gem = Gem.SKULL if b.cells[0].gem != Gem.SKULL else Gem.RED
	b.cells[b.size() - 1].mark = Mark.FUSE if b.cells[b.size() - 1].mark != Mark.FUSE else Mark.LOCK
	b.cells[0].turns += 7
	b.streams[0].draw(_weights())
	b.streams[b.cols - 1].seed_value += 1
	b.shuffle_count += 1


func _board_clone_problems(seeds: Array[int], change_clone: bool) -> Array[String]:
	var out: Array[String] = []
	for s: int in seeds:
		var b: BoardData = _gen_board(s)
		var c: BoardData = b.clone()
		var kept: BoardData = c if not change_clone else b
		var changed: BoardData = c if change_clone else b
		var snap: Dictionary = kept.to_dict()
		_mutate_board(changed)
		if kept.to_dict() != snap:
			out.append("seed %d: changing the %s changed the other" % [s, "clone" if change_clone else "original"])
	return out


func _board_round_trip_problems(seeds: Array[int]) -> Array[String]:
	var out: Array[String] = []
	for s: int in seeds:
		var b: BoardData = _gen_board(s)
		var back: BoardData = BoardData.from_dict(_json(b.to_dict()))
		if not back.equals(b):
			out.append("seed %d: a %dx%d board did not survive JSON" % [s, b.cols, b.rows])
	return out


## A clone of `a` with the same cells and next-gem row but other seeds, queues and reshuffle source.
func _with_other_hidden_data(a: BoardData) -> BoardData:
	var b: BoardData = a.clone()
	b.shuffle_seed = 777
	b.shuffle_count = 5
	for c: int in range(b.cols):
		b.streams[c] = GemStream.make(c * 31 + 9, 3, a.next_gem(c), PackedInt32Array([Gem.SKULL]))
	return b


func _seat() -> SeatData:
	var s: SeatData = SeatData.new()
	s.class_id = &"mason"
	s.hp = 41
	s.max_hp = 70
	s.guard = 9
	s.affinity = PackedInt32Array([Gem.GREEN, Gem.YELLOW])
	s.mana = PackedInt32Array([3, 0, 17, 25])
	s.cooldowns = PackedInt32Array([0, 2, 0, 1])
	s.cooldown_runs = PackedInt32Array([-1, 6, -1, 7])
	s.extra_turn_cast_runs = PackedInt32Array([-1, 5, -1, 7])
	s.ward = true
	s.riposte_turns = 2
	s.riposte_run = 5
	s.daze_turns = 1
	s.daze_run = 6
	s.hex_colour = Gem.BLUE
	s.hex_turns = 2
	s.hex_run = 4
	s.passive_fired_turn = 11
	return s


func _class_dict(id: String, pattern: Dictionary, slots: Array[String]) -> Dictionary:
	var skills: Array = []
	for slot: String in slots:
		skills.append({"id": "s_" + slot, "name": slot, "slot": slot, "text": "Guard 1.", "cost": {"green": 1, "yellow": 1},
			"cooldown": 0, "anchor": "none", "steps": [{"verb": "guard", "target": "self", "amount": 1}]})
	return {"id": id, "name": id, "hp": 50, "affinity": ["green", "yellow"], "pattern": pattern,
		"passive": {"trigger": "surge", "text": "", "steps": [{"verb": "extra_turn", "target": "self"}]}, "skills": skills}


func _state() -> DuelState:
	var slots: Array[String] = ["engine", "payoff", "defence", "flex"]
	var classes: Array[ClassDef] = [
		ClassDef.from_dict(_class_dict("a", {"kind": "row"}, slots)),
		ClassDef.from_dict(_class_dict("b", {"kind": "column_from_bottom", "length": 3}, slots)),
	]
	var b0: BoardData = BoardData.make(3, 2, 0)
	var b1: BoardData = BoardData.make(3, 2, 1)
	var gems: Array[int] = [Gem.RED, Gem.BLUE, Gem.GREEN, Gem.YELLOW, Gem.SKULL, Gem.RED]
	for i: int in range(6):
		b0.cells[i].copy_from(Cell.make(gems[i]))
		b1.cells[i].copy_from(Cell.make(gems[5 - i]))
	b1.cells[4].copy_from(Cell.make(Gem.GREEN, Mark.STONE, 2, 3))
	for c: int in range(3):
		b0.streams[c] = GemStream.make(10 + c, 1, Gem.RED)
		b1.streams[c] = GemStream.make(20 + c, 2, Gem.BLUE, PackedInt32Array([Gem.SKULL]))
	var boards: Array[BoardData] = [b0, b1]
	var seats: Array[SeatData] = [SeatData.from_class(classes[0]), SeatData.from_class(classes[1])]
	seats[0].mana = PackedInt32Array([1, 2, 3, 4])
	var st: DuelState = DuelState.make(classes, boards, seats, GameRules.new())
	st.seed_value = 77
	st.turn = 4
	st.run = 3
	st.active = 1
	return st


func _json(d: Dictionary) -> Dictionary:
	var parsed: Variant = JSON.parse_string(JSON.stringify(d))
	var out: Dictionary = parsed
	return out


func _read_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var out: Dictionary = parsed
	return out


## A deep copy with whole-number floats as ints, as GameRules gives them back.
func _ints(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			var f: float = v
			return int(f) if f == floorf(f) else f
		TYPE_DICTIONARY:
			var src: Dictionary = v
			var out: Dictionary = {}
			for k: Variant in src.keys():
				out[k] = _ints(src[k])
			return out
		TYPE_ARRAY:
			var out_a: Array = []
			for x: Variant in v:
				out_a.append(_ints(x))
			return out_a
	return v


func _valid_rules() -> Dictionary:
	return {"board_cols": 8, "board_rows": 8, "match_line": 3, "mana_per_gem": 1, "affinity_bonus": 1,
		"mana_cap": 20, "affinity_cap": 30, "skull_damage": 1, "stone_turns": 3, "lock_turns": 2, "fog_turns": 2,
		"hex_turns": 2, "daze_turns": 1, "fuse_blast_damage": 6, "extra_turn_line": 4, "surge_line": 5,
		"surge_waves": 3, "second_player_mana": 4, "turn_limit": 300, "long_duel_turns": 80,
		"gem_weights": {"red": 22, "blue": 22, "green": 22, "yellow": 22, "skull": 12}}


func _rules_row_problems(rows: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in rows:
		var d: Dictionary = _valid_rules()
		if row.has("drop"):
			d.erase(row["drop"])
		var changes: Dictionary = row.get("set", {})
		for k: Variant in changes.keys():
			d[k] = changes[k]
		var got: String = GameRules.validate(d)
		var want: String = row["want"]
		if got != want:
			out.append("%s: got \"%s\", want \"%s\"" % [str(row), got, want])
	return out


func _hostile_problems(rows: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in rows:
		var s: SkillDef = SkillDef.from_dict({"id": "x", "slot": "engine", "steps": row["steps"]})
		var want: bool = row["want"]
		if s.hostile != want:
			out.append("%s: hostile %s, want %s" % [row["what"], s.hostile, want])
	return out


func _normalize_accepted(rows: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in rows:
		var n: Dictionary = Commands.normalize(row)
		if not n.is_empty():
			out.append("%s normalized to %s" % [str(row), str(n)])
	return out


func _event_rows() -> Array[GameEvent]:
	var three: Array[Vector2i] = [Vector2i(0, 4), Vector2i(1, 4), Vector2i(2, 4)]
	var blast: Array[Vector2i] = [Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 3)]
	var rows: Array[GameEvent] = [
		GameEvent.make(GameEvent.TURN_START, 0, -1, &"", 0, {"turn": 3, "run": 2, "extra": true}),
		GameEvent.make(GameEvent.SWAPPED, 0, 0, &"swap", 0, {"a": Vector2i(1, 2), "b": Vector2i(2, 2)}),
		GameEvent.make(GameEvent.MATCHED, 0, 0, &"swap", 1, {"cells": three, "colour": Gem.RED, "size": 3}),
		GameEvent.make(GameEvent.CRACKED, 1, 1, &"swap", 1, {"cell": Vector2i(2, 4), "gem": Gem.GREEN}),
		GameEvent.make(GameEvent.REMOVED, 1, 1, &"tick", 0, {"cells": blast, "reason": &"blast"}),
		GameEvent.make(GameEvent.FELL, 0, 0, &"swap", 2, {"moves": [[Vector2i(0, 0), Vector2i(0, 1)]], "spawned": [[Vector2i(0, 0), Gem.BLUE]], "next": PackedInt32Array([1, 2, 3])}),
		GameEvent.make(GameEvent.CONVERTED, 1, 1, &"edge", 0, {"cells": three, "gem": Gem.SKULL}),
		GameEvent.make(GameEvent.MANA, 1, -1, &"pickpocket", 0, {"colour": Gem.GREEN, "amount": -4, "total": 6, "lost": 0, "from": &"steal"}),
		GameEvent.make(GameEvent.DAMAGE, 1, -1, &"tick", 0, {"amount": 6, "absorbed": 4, "hp": 58, "guard": 0, "source": &"blast"}),
		GameEvent.make(GameEvent.GUARD, 0, -1, &"bulwark", 0, {"amount": 9, "total": 12}),
		GameEvent.make(GameEvent.MEND, 0, -1, &"unbind", 0, {"amount": 2, "total": 50}),
		GameEvent.make(GameEvent.MARK_PLACED, 1, 1, &"wall", 0, {"cell": Vector2i(4, 4), "mark": Mark.STONE, "turns": 3}),
		GameEvent.make(GameEvent.MARK_TICK, 1, 1, &"tick", 0, {"cell": Vector2i(4, 4), "mark": Mark.STONE, "turns": 2}),
		GameEvent.make(GameEvent.MARK_EXPIRED, 1, 1, &"tick", 0, {"cell": Vector2i(0, 1), "mark": Mark.STONE, "gem": Gem.RED}),
		GameEvent.make(GameEvent.MARK_CHANGED, 1, 1, &"passive", 0, {"cell": Vector2i(0, 0), "mark": Mark.STONE, "turns": 3}),
		GameEvent.make(GameEvent.FUSE_BLAST, 1, 1, &"tick", 0, {"cell": Vector2i(2, 2)}),
		GameEvent.make(GameEvent.RESHUFFLE, 0, 0, &"", 0, {"gems": PackedInt32Array([1, 2, 3, 4, 5, 1])}),
		GameEvent.make(GameEvent.CAST, 0, -1, &"wall", 0, {"skill": &"wall", "slot": 0, "anchor": Vector2i(4, 4), "paid": PackedInt32Array([4, 0, 6, 0])}),
		GameEvent.make(GameEvent.BLOCKED, 0, -1, &"wall", 0, {"skill": &"wall"}),
		GameEvent.make(GameEvent.REFLECTED, 0, -1, &"wall", 0, {"skill": &"wall"}),
		GameEvent.make(GameEvent.STATUS, 1, -1, &"wall", 0, {"name": &"riposte", "turns": 0, "on": false}),
		GameEvent.make(GameEvent.COOLDOWN, 0, -1, &"quarry", 0, {"slot": 3, "turns": 2}),
		GameEvent.make(GameEvent.SURGE, 0, -1, &"passive", 0, {"id": &"mason"}),
		GameEvent.make(GameEvent.PASSIVE, 0, -1, &"passive", 0, {"id": &"mason_passive"}),
		GameEvent.make(GameEvent.EXTRA_TURN, 0, -1, &"swap", 0, {"source": &"match"}),
		GameEvent.make(GameEvent.TURN_END, 0, -1, &"", 0, {"turn": 3}),
		GameEvent.make(GameEvent.DUEL_OVER, -1, -1, &"", 0, {"winner": -1, "reason": &"turn_limit"}),
		GameEvent.make(GameEvent.PASSED, 0, -1, &"", 0, {}),
	]
	return rows


func _event_round_trip_problems(rows: Array[GameEvent]) -> Array[String]:
	var out: Array[String] = []
	for e: GameEvent in rows:
		var back: GameEvent = GameEvent.from_dict(_json(e.to_dict()))
		var head: String = var_to_str([back.type, back.seat, back.board, back.cause, back.wave])
		var want_head: String = var_to_str([e.type, e.seat, e.board, e.cause, e.wave])
		if head != want_head:
			out.append("%s: header came back as %s, want %s" % [e.type, head, want_head])
		if _strict(back.data) != _strict(e.data):
			out.append("%s: data came back as %s, want %s" % [e.type, _strict(back.data), _strict(e.data)])
	return out


## Every value with its type spelled out (3 vs 3.0, &"x" vs "x", Vector2i vs [c, r]), keys sorted.
func _strict(d: Dictionary) -> String:
	var keys: Array = d.keys()
	keys.sort()
	var parts: PackedStringArray = PackedStringArray()
	for k: Variant in keys:
		parts.append("%s=%s" % [str(k), var_to_str(d[k])])
	return "{" + ", ".join(parts) + "}"


func _sorted_types(rows: Array[GameEvent]) -> Array[String]:
	var out: Array[String] = []
	for e: GameEvent in rows:
		out.append(String(e.type))
	out.sort()
	return out


func _sorted_strings(names: Array[StringName]) -> Array[String]:
	var out: Array[String] = []
	for n: StringName in names:
		out.append(String(n))
	out.sort()
	return out
