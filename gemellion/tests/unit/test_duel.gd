extends "res://tests/support/test_case.gd"
## Task G5a: the turn engine through `Duel`'s public API, for what the goldens in
## `tests/integration/test_golden.gd` leave out: setup, the order and content of `options`,
## refusals, M9 at the first turn, M9a, M10 and M10a, C1 and clones. Seat 0 is Mason and seat 1 is
## Fencer, built from the golden fixture so tuning the class files never moves these tests; only
## the setup tests read the class files. Mana arrays are [red, blue, green, yellow]; row 0 is the
## top. Every board and its refill below was worked out by hand.

const Dsl = preload("res://tests/support/board_dsl.gd")
const Golden = preload("res://tests/integration/test_golden.gd")

const MASON: int = 0
const FENCER: int = 1

# Mason's quiet 4x3 board. Of its 17 adjacent pairs only (2,2)-(3,2) is legal: row 2 becomes
# R R R G. Columns 0 to 2 then refill R, B, R: R B R G / B Y S B / G S Y G, no match.
const QUIET: Array[String] = ["B Y S G", "G S Y B", "R R G R"]
const QUIET_SCRIPTS: Array[String] = ["R", "B", "R", ""]
# QUIET with skulls in row 2: the same swap makes a skull 3 and refills the same way.
const SKULLS: Array[String] = ["B Y S G", "G S Y B", "S S G S"]
# QUIET with a Fuse at 1 on (3,0), placed in run 3. The swap leaves column 3 where it is.
const QUIET_FUSE: Array[String] = ["B Y S Gf1@3", "G S Y B", "R R G R"]
# The swap (2,1)-(2,2) makes a red 4 in row 2. Every column drops one and refills R B R Y:
# R B R Y / B Y S G / G S G B, no match.
const FOUR: Array[String] = ["B Y S G", "G S R B", "R R G R"]
const FOUR_SCRIPTS: Array[String] = ["R", "B", "R", "Y"]
# A 3x3 board with no match whose swap (2,0)-(2,1) makes R R R in row 0.
const SMALL: Array[String] = ["R R B", "G B R", "B G G"]
# Each row and column holds each colour once, so no swap can make a line (M9).
const LATIN: Array[String] = ["R B G Y", "B G Y R", "G Y R B", "Y R B G"]
# Stones only: nothing swaps, and with no free gem no reshuffle can change that (M9a).
const ALL_STONE: Array[String] = ["Rs2@3 Bs2@3 Gs2@3", "Bs2@3 Gs2@3 Rs2@3", "Gs2@3 Rs2@3 Bs2@3"]
# The swap (2,1)-(2,2) makes a red 5 in row 2. Every column drops one and refills Y B G Y B:
# Y B G Y B / B G Y B G / G Y Y G Y, no match.
const FIVE: Array[String] = ["B G Y B G", "G Y R G Y", "R R Y R R"]
const FIVE_SCRIPTS: Array[String] = ["Y", "B", "G", "Y", "B"]
# Edge at (0,2) skulls the four reds of row 2: S S S S S. The same refill leaves
# Y B G Y B / B G Y B G / G Y B G Y, no match.
const EDGE_FIVE: Array[String] = ["B G Y B G", "G Y B G Y", "R R S R R"]
# No green gem, so Quarry harvests nothing and the board never changes. Its swap (2,0)-(2,1)
# makes R R R in row 0.
const NO_GREEN: Array[String] = ["R R B", "Y B R", "B Y Y"]


# --- setup ---------------------------------------------------------------------------------------

func test_n3_setup_gives_each_seat_its_own_playable_board() -> void:
	var st: DuelState = _real_duel(11).state
	eq([st.boards[0].owner, st.boards[1].owner], [0, 1], "board i belongs to seat i")
	eq([st.boards[0].has_empty(), st.boards[1].has_empty()], [false, false], "both starting boards are full")
	eq([Matcher.has_match(st.boards[0], st.rules), Matcher.has_match(st.boards[1], st.rules)], [false, false],
		"N3: no match stands on either starting board")
	eq([Board.has_legal_swap(st.boards[0], st.rules), Board.has_legal_swap(st.boards[1], st.rules)], [true, true],
		"N3: each starting board has a legal swap")
	check(st.boards[0].gems() != st.boards[1].gems(), "each board comes from its own seed, so the two boards differ")


func test_setup_seats_take_hp_and_affinity_from_their_class_files() -> void:
	var st: DuelState = _real_duel(11).state
	eq([st.seats[0].class_id, st.seats[0].hp, st.seats[0].max_hp, st.seats[0].affinity],
		[&"mason", 70, 70, PackedInt32Array([Gem.GREEN, Gem.YELLOW])], "seat 0 is Mason at 70 of 70 HP with green and yellow")
	eq([st.seats[1].class_id, st.seats[1].hp, st.seats[1].max_hp, st.seats[1].affinity],
		[&"fencer", 60, 60, PackedInt32Array([Gem.RED, Gem.YELLOW])], "seat 1 is Fencer at 60 of 60 HP with red and yellow")


func test_e18_only_the_second_player_starts_with_four_in_each_affinity_colour() -> void:
	var mason: ClassDef = ClassLoader.load_class(&"mason")
	var classes: Array[ClassDef] = [mason, mason]
	var duel: Duel = Duel.new()
	duel.setup(classes, 5, _rules())
	var st: DuelState = duel.state
	eq(st.seats[st.first].mana, PackedInt32Array([0, 0, 0, 0]), "E18: the seat that moves first starts with no mana")
	eq(st.seats[1 - st.first].mana, PackedInt32Array([0, 0, 4, 4]), "E18: the second seat starts with 4 green and 4 yellow, its affinity colours")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_kinds(ev, [GameEvent.MANA, GameEvent.TURN_START]), ["mana", "mana", "turn_start"], "the start mana is given before turn 1 starts")
	var gain: GameEvent = _of(ev, GameEvent.MANA)[0]
	eq([gain.seat, gain.cause, gain.data["from"]], [1 - st.first, &"", &"gain"], "a setup event for the second seat, with an empty cause")
	eq([_of(ev, GameEvent.TURN_START)[0].seat, _of(ev, GameEvent.TURN_START)[0].data], [st.first, {"turn": 1, "run": 1, "extra": false}],
		"turn 1 of run 1 starts for the first player")


func test_setup_refuses_a_missing_class_and_starts_no_duel() -> void:
	var classes: Array[ClassDef] = [ClassLoader.load_class(&"mason"), null]
	var duel: Duel = Duel.new()
	expect_errors(1, "Duel.setup")
	duel.setup(classes, 3, _rules())
	eq([duel.take_events().size(), duel.options(0).size(), duel.options(1).size()], [0, 0, 0], "a refused setup emits nothing and offers nothing")
	eq([duel.active_seat(), duel.is_over(), duel.winner()], [-1, false, -1], "no seat is to move in a duel that never started")
	check(duel.apply(0, Commands.swap(Vector2i(0, 0), Vector2i(1, 0))) != "", "a duel that never started refuses every command")


# --- options -------------------------------------------------------------------------------------

func test_options_list_swaps_then_casts_by_slot_with_wall_once_per_enemy_anchor() -> void:
	var st: DuelState = _state(QUIET, SMALL, MASON)
	st.seats[MASON].mana = PackedInt32Array([4, 4, 6, 8])
	var duel: Duel = _start(st)
	eq(duel.options(MASON), [
		Commands.swap(Vector2i(2, 2), Vector2i(3, 2)),
		Commands.cast(0, Vector2i(0, 0)), Commands.cast(0, Vector2i(1, 0)), Commands.cast(0, Vector2i(2, 0)),
		Commands.cast(0, Vector2i(0, 1)), Commands.cast(0, Vector2i(1, 1)), Commands.cast(0, Vector2i(2, 1)),
		Commands.cast(0, Vector2i(0, 2)), Commands.cast(0, Vector2i(1, 2)), Commands.cast(0, Vector2i(2, 2)),
		Commands.cast(1), Commands.cast(2), Commands.cast(3)],
		"the one swap, then Wall once per cell of Fencer's 3x3 board (not Mason's own 4x3), then Rubble, Bulwark and Quarry once each")


func test_options_list_an_own_cell_skill_once_per_row_of_the_casters_board() -> void:
	var st: DuelState = _state(["R B G", "B G R", "G R B", "R B G", "B G R"], QUIET, FENCER)
	st.seats[FENCER].mana = PackedInt32Array([6, 0, 3, 0])
	eq(_start(st).options(FENCER), [Commands.swap(Vector2i(2, 2), Vector2i(3, 2)),
		Commands.cast(0, Vector2i(0, 0)), Commands.cast(0, Vector2i(0, 1)), Commands.cast(0, Vector2i(0, 2))],
		"Edge's row Pattern on Fencer's own 3-row board: one anchor per row, at column 0; Mason's 5-row board plays no part")


func test_e5_options_leave_out_a_slot_on_cooldown() -> void:
	var st: DuelState = _state(QUIET, SMALL, MASON)
	st.seats[MASON].mana = PackedInt32Array([4, 4, 6, 8])
	st.seats[MASON].cooldowns[3] = 1
	st.seats[MASON].cooldown_runs[3] = 4
	var opts: Array[Dictionary] = _start(st).options(MASON)
	eq([_has(opts, Commands.cast(3)), _has(opts, Commands.cast(2))], [false, true], "E5: Quarry with 1 run of cooldown left is shut; Bulwark beside it is open")


func test_e7_options_leave_out_every_cast_while_dazed_and_keep_the_swap() -> void:
	var st: DuelState = _state(QUIET, SMALL, MASON)
	st.seats[MASON].mana = PackedInt32Array([4, 4, 6, 8])
	st.seats[MASON].daze_turns = 1
	st.seats[MASON].daze_run = 4
	eq(_start(st).options(MASON), [Commands.swap(Vector2i(2, 2), Vector2i(3, 2))], "E7: a dazed Mason that can pay for all four skills may only swap")


func test_options_offer_a_skill_whose_cost_is_met_exactly_and_not_one_short() -> void:
	var swap: Dictionary = Commands.swap(Vector2i(2, 2), Vector2i(3, 2))
	var rows: Array[Dictionary] = [
		{"mana": PackedInt32Array([0, 0, 3, 5]), "want": [swap, Commands.cast(2)], "what": "Bulwark's 5Y 3G held exactly"},
		{"mana": PackedInt32Array([0, 0, 3, 4]), "want": [swap], "what": "one yellow short"},
		{"mana": PackedInt32Array([0, 0, 2, 5]), "want": [swap], "what": "one green short"},
	]
	eq(_option_rows(rows), [], "a cost met exactly lists the skill; one short in either colour does not")


func test_options_are_empty_for_the_seat_whose_turn_it_is_not() -> void:
	var st: DuelState = _state(QUIET, SMALL, MASON)
	st.seats[FENCER].mana = PackedInt32Array([6, 4, 3, 5])
	eq(_start(st).options(FENCER), [], "Fencer has a legal swap and can pay for Edge and Riposte, but it is Mason's turn")


# --- refusals ------------------------------------------------------------------------------------

func test_apply_refuses_a_command_not_in_options_and_changes_nothing() -> void:
	var st: DuelState = _state(QUIET, SMALL, MASON)
	st.seats[MASON].mana = PackedInt32Array([4, 4, 6, 8])
	var duel: Duel = _start(st)
	var before: Dictionary = st.to_dict()
	var rows: Array[Dictionary] = [
		Commands.swap(Vector2i(0, 0), Vector2i(1, 0)),
		Commands.swap(Vector2i(2, 2), Vector2i(2, 0)),
		Commands.swap(Vector2i(3, 2), Vector2i(4, 2)),
		Commands.cast(0),
		Commands.cast(0, Vector2i(3, 0)),
		Commands.cast(1, Vector2i(0, 0)),
		Commands.cast(4),
		Commands.pass_turn(),
		{"type": "jump"},
		{},
	]
	eq(_accepted(duel, MASON, rows), [] as Array[String],
		"refused: a swap with no line, a swap of cells apart, a swap off the board, Wall with no anchor, Wall at (3,0) off Fencer's 3-wide board, Rubble with an anchor, slot 4, a pass while a swap is legal (M9a), an unknown type, nothing")
	eq(duel.take_events().size(), 0, "a refusal emits nothing")
	eq(st.to_dict(), before, "a refusal changes nothing")


func test_apply_refuses_the_seat_whose_turn_it_is_not_and_changes_nothing() -> void:
	var duel: Duel = _start(_state(QUIET, SMALL, MASON))
	var before: Dictionary = duel.state.to_dict()
	check(duel.apply(FENCER, Commands.swap(Vector2i(2, 0), Vector2i(2, 1))) != "", "Fencer's swap is legal on its own board but it is Mason's turn")
	eq(duel.take_events().size(), 0, "the refusal emits nothing")
	eq(duel.state.to_dict(), before, "the refusal changes nothing")


func test_e17_a_finished_duel_refuses_every_command_and_offers_nothing() -> void:
	var st: DuelState = _state(SKULLS, SMALL, MASON)
	st.seats[FENCER].hp = 3
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.swap(Vector2i(2, 2), Vector2i(3, 2))), "", "the skull swap should be accepted")
	duel.take_events()
	eq([duel.is_over(), duel.winner()], [true, MASON], "E17: three skulls take Fencer from 3 to 0 and Mason wins")
	var before: Dictionary = st.to_dict()
	check(duel.apply(MASON, Commands.swap(Vector2i(0, 1), Vector2i(1, 1))) != "", "Mason can't act after the duel is over")
	check(duel.apply(FENCER, Commands.swap(Vector2i(2, 0), Vector2i(2, 1))) != "", "nor can Fencer")
	eq([duel.options(MASON).size(), duel.options(FENCER).size()], [0, 0], "a finished duel offers no options")
	eq([duel.take_events().size(), st.to_dict() == before], [0, true], "the refusals emit nothing and change nothing")


func test_e17_winner_is_minus_one_while_the_duel_runs() -> void:
	var st: DuelState = _state(SKULLS, SMALL, MASON)
	Dsl.script_columns(st.boards[MASON], QUIET_SCRIPTS)
	st.seats[FENCER].hp = 4
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.swap(Vector2i(2, 2), Vector2i(3, 2))), "", "the skull swap should be accepted")
	eq([duel.is_over(), duel.winner(), st.seats[FENCER].hp], [false, -1, 1], "three skulls leave Fencer at 1 HP: the duel runs on and has no winner")


# --- M9 and M9a ---------------------------------------------------------------------------------

func test_m9_setup_state_reshuffles_the_active_seats_stuck_board_before_the_first_turn_start() -> void:
	var st: DuelState = _state(LATIN, SMALL, MASON)
	var duel: Duel = Duel.new()
	duel.setup_state(st)
	var ev: Array[GameEvent] = duel.take_events()
	eq(_kinds(ev, [GameEvent.RESHUFFLE, GameEvent.TURN_START]), ["reshuffle", "turn_start"],
		"M9: turn 9 begins with no legal swap on Mason's board, so it reshuffles before turn_start")
	eq([_of(ev, GameEvent.RESHUFFLE)[0].board, _of(ev, GameEvent.RESHUFFLE)[0].cause], [MASON, &""], "on Mason's board, as turn bookkeeping")
	eq([Board.has_legal_swap(st.boards[MASON], st.rules), Matcher.has_match(st.boards[MASON], st.rules)], [true, false],
		"after the reshuffle a swap is legal and no match stands")


func test_m9_only_the_active_seats_board_is_checked_and_a_playable_one_is_left_alone() -> void:
	var st: DuelState = _state(QUIET, LATIN, MASON)
	var duel: Duel = Duel.new()
	duel.setup_state(st)
	eq(_kinds(duel.take_events(), [GameEvent.RESHUFFLE, GameEvent.TURN_START]), ["turn_start"],
		"M9: Mason's board has a legal swap, and Fencer's stuck board waits for Fencer's own turn")
	eq([Dsl.dump(st.boards[MASON]), Dsl.dump(st.boards[FENCER])], [_text(QUIET), _text(LATIN)], "both boards are as they were")


func test_m9a_a_board_no_reshuffle_can_fix_stays_and_the_seat_may_still_cast() -> void:
	var st: DuelState = _state(ALL_STONE, SMALL, MASON)
	st.seats[MASON].mana = PackedInt32Array([0, 0, 3, 5])
	var duel: Duel = Duel.new()
	duel.setup_state(st)
	eq(_kinds(duel.take_events(), [GameEvent.RESHUFFLE, GameEvent.TURN_START]), ["turn_start"],
		"M9a: no arrangement of an all-Stone board has a legal swap, so the reshuffle gives up with no event and no error")
	eq(Dsl.dump(st.boards[MASON]), _text(ALL_STONE), "the board stays as it was")
	eq(duel.options(MASON), [Commands.cast(2)], "M9a: Mason can't swap but can pay for Bulwark, so that is its one option and no pass is offered")


func test_m9a_a_seat_that_can_neither_swap_nor_cast_has_only_a_pass() -> void:
	var duel: Duel = _start(_state(ALL_STONE, SMALL, MASON))
	eq(duel.options(MASON), [Commands.pass_turn()], "M9a: with no swap and no mana, the one option is a pass")


func test_m9a_a_pass_earns_nothing_and_ends_the_run_with_its_ticks() -> void:
	var st: DuelState = _state(ALL_STONE, SMALL, MASON)
	st.seats[MASON].cooldowns[3] = 1
	st.seats[MASON].cooldown_runs[3] = 4
	var duel: Duel = _start(st)
	var wire: Dictionary = JSON.parse_string('{"type": "pass"}')
	eq(duel.apply(MASON, wire), "", "M9a: the pass, in the form it takes over the wire, is accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_kinds(ev, [GameEvent.PASSED, GameEvent.MANA, GameEvent.EXTRA_TURN, GameEvent.TURN_END, GameEvent.COOLDOWN, GameEvent.MARK_TICK, GameEvent.TURN_START]),
		["passed", "turn_end", "cooldown", "mark_tick", "mark_tick", "mark_tick", "mark_tick", "mark_tick", "mark_tick", "mark_tick", "mark_tick", "mark_tick", "turn_start"],
		"M9a: a pass is a turn that earns nothing; Mason's run ends and its cooldown and all nine Stones tick")
	eq([_of(ev, GameEvent.PASSED)[0].seat, _of(ev, GameEvent.PASSED)[0].cause], [MASON, &""], "the pass is Mason's, as turn bookkeeping")
	eq(Dsl.dump(st.boards[MASON]), _text(["Rs1@3 Bs1@3 Gs1@3", "Bs1@3 Gs1@3 Rs1@3", "Gs1@3 Rs1@3 Bs1@3"]), "every Stone counts down from 2 to 1")
	eq([st.seats[MASON].mana, st.seats[MASON].cooldowns[3], st.active, st.run, st.turn], [PackedInt32Array([0, 0, 0, 0]), 0, FENCER, 6, 10],
		"no mana, Quarry's cooldown at 0, and Fencer's turn 10 in run 6")


# --- M10 and M10a -------------------------------------------------------------------------------

func test_m10_the_limit_turn_ends_the_duel_as_a_draw_after_its_run_end() -> void:
	var st: DuelState = _state(QUIET, SMALL, MASON, 10, 5, _rules(10))
	Dsl.script_columns(st.boards[MASON], QUIET_SCRIPTS)
	st.seats[MASON].cooldowns[3] = 2
	st.seats[MASON].cooldown_runs[3] = 3
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.swap(Vector2i(2, 2), Vector2i(3, 2))), "", "the swap should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_kinds(ev, [GameEvent.TURN_END, GameEvent.COOLDOWN, GameEvent.DUEL_OVER, GameEvent.TURN_START]), ["turn_end", "cooldown", "duel_over"],
		"M10: turn 10 of 10 ends, its run-end tick resolves, then the duel is over and no turn starts")
	var last: GameEvent = ev[ev.size() - 1]
	eq([last.type, last.seat, last.board, last.cause, last.data], [GameEvent.DUEL_OVER, -1, -1, &"", {"winner": -1, "reason": &"turn_limit"}],
		"the last event is a draw on the turn limit, about no seat and on no board")
	eq([duel.is_over(), duel.winner()], [true, -1], "the duel is over with no winner")


func test_m10_the_turn_before_the_limit_plays_on() -> void:
	var st: DuelState = _state(QUIET, SMALL, MASON, 9, 5, _rules(10))
	Dsl.script_columns(st.boards[MASON], QUIET_SCRIPTS)
	st.seats[MASON].cooldowns[3] = 2
	st.seats[MASON].cooldown_runs[3] = 3
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.swap(Vector2i(2, 2), Vector2i(3, 2))), "", "the swap should be accepted")
	eq(_kinds(duel.take_events(), [GameEvent.TURN_END, GameEvent.COOLDOWN, GameEvent.DUEL_OVER, GameEvent.TURN_START]), ["turn_end", "cooldown", "turn_start"],
		"M10: turn 9 of 10 ends as usual and Fencer's turn 10 starts")
	eq([duel.is_over(), st.turn, st.active], [false, 10, FENCER], "the duel runs on")


func test_m10a_an_extra_turn_earned_on_the_limit_turn_is_dropped_and_the_run_ends() -> void:
	var st: DuelState = _state(FOUR, SMALL, MASON, 10, 5, _rules(10))
	Dsl.script_columns(st.boards[MASON], FOUR_SCRIPTS)
	st.seats[MASON].cooldowns[3] = 2
	st.seats[MASON].cooldown_runs[3] = 3
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.swap(Vector2i(2, 1), Vector2i(2, 2))), "", "the red-4 swap should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_kinds(ev, [GameEvent.EXTRA_TURN, GameEvent.TURN_END, GameEvent.COOLDOWN, GameEvent.DUEL_OVER, GameEvent.TURN_START]),
		["extra_turn", "turn_end", "cooldown", "duel_over"],
		"M10a: the red 4 still announces its Extra turn, but turn 10 of 10 ends Mason's run, its tick resolves, and the duel ends with no turn_start")
	eq(ev[ev.size() - 1].data, {"winner": -1, "reason": &"turn_limit"}, "a draw on the turn limit")


func test_m10a_an_extra_turn_earned_the_turn_before_the_limit_is_taken() -> void:
	var st: DuelState = _state(FOUR, SMALL, MASON, 9, 5, _rules(10))
	Dsl.script_columns(st.boards[MASON], FOUR_SCRIPTS)
	st.seats[MASON].cooldowns[3] = 2
	st.seats[MASON].cooldown_runs[3] = 3
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.swap(Vector2i(2, 1), Vector2i(2, 2))), "", "the red-4 swap should be accepted")
	eq(_kinds(duel.take_events(), [GameEvent.EXTRA_TURN, GameEvent.TURN_END, GameEvent.COOLDOWN, GameEvent.DUEL_OVER, GameEvent.TURN_START]),
		["extra_turn", "turn_end", "turn_start"], "turn 9 of 10 keeps its Extra turn, which ticks nothing (T1)")
	eq([st.active, st.turn, st.turn_is_extra, st.run], [MASON, 10, true, 5], "Mason takes turn 10 as an Extra turn in run 5")


func test_m10a_a_blast_at_the_limit_turns_run_end_ends_the_duel_on_hp_not_as_a_draw() -> void:
	var st: DuelState = _state(QUIET_FUSE, SMALL, MASON, 10, 5, _rules(10))
	Dsl.script_columns(st.boards[MASON], QUIET_SCRIPTS)
	st.seats[MASON].hp = 6
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.swap(Vector2i(2, 2), Vector2i(3, 2))), "", "the swap should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq(_kinds(ev, [GameEvent.TURN_END, GameEvent.FUSE_BLAST, GameEvent.DAMAGE, GameEvent.DUEL_OVER, GameEvent.TURN_START]),
		["turn_end", "fuse_blast", "damage", "duel_over"], "K7, E17: the Fuse at (3,0) blasts at the end of turn 10 of 10 for 6, Mason's last 6 HP")
	eq(ev[ev.size() - 1].data, {"winner": FENCER, "reason": &"hp"}, "M10a: the duel ends on HP, Fencer winning, and no draw follows")
	eq([duel.is_over(), duel.winner(), st.seats[MASON].hp], [true, FENCER, 0], "Fencer wins with Mason at 0")


# --- C1 ------------------------------------------------------------------------------------------

func test_c1_surge_passive_and_extra_turn_carry_swap_after_a_swap() -> void:
	var st: DuelState = _state(FIVE, ["R R B", "G B R", "Bs2@4 G G"], MASON)
	Dsl.script_columns(st.boards[MASON], FIVE_SCRIPTS)
	var duel: Duel = _start(st)
	eq(duel.apply(MASON, Commands.swap(Vector2i(2, 1), Vector2i(2, 2))), "", "the red-5 swap should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	eq([_of(ev, GameEvent.SURGE)[0].cause, _of(ev, GameEvent.PASSIVE)[0].cause, _of(ev, GameEvent.EXTRA_TURN)[0].cause], [&"swap", &"swap", &"swap"],
		"C1: the red 5 Surges and gives the Extra turn, and all three events carry the swap's cause")
	eq(_seats_and_boards(_of(ev, GameEvent.SURGE) + _of(ev, GameEvent.PASSIVE) + _of(ev, GameEvent.EXTRA_TURN)), [[MASON, -1], [MASON, -1], [MASON, -1]],
		"all three are about Mason and happen on no board")
	eq(_of(ev, GameEvent.MARK_CHANGED)[0].cause, &"passive", "the passive's own step, resetting Fencer's Stone, carries cause passive")


func test_c1_surge_passive_and_extra_turn_carry_the_skill_id_after_a_cast() -> void:
	var st: DuelState = _state(SMALL, EDGE_FIVE, FENCER)
	Dsl.script_columns(st.boards[FENCER], FIVE_SCRIPTS)
	st.seats[FENCER].mana = PackedInt32Array([6, 0, 3, 0])
	var duel: Duel = _start(st)
	eq(duel.apply(FENCER, Commands.cast(0, Vector2i(0, 2))), "", "Edge on row 2 should be accepted")
	var ev: Array[GameEvent] = duel.take_events()
	var extra: GameEvent = _of(ev, GameEvent.EXTRA_TURN)[0]
	eq([_of(ev, GameEvent.SURGE)[0].cause, _of(ev, GameEvent.PASSIVE)[0].cause, extra.cause, extra.data["source"]], [&"edge", &"edge", &"edge", &"match"],
		"C1: the skull 5 Edge makes Surges and gives the Extra turn from the match; all three events carry Edge's id")


# --- X1: a skill with an Extra turn step, once per run --------------------------------------------

func test_x1_lunge_that_earns_its_extra_turn_is_shut_for_the_rest_of_the_run() -> void:
	var duel: Duel = _after_lunge_with_its_extra_turn()
	var st: DuelState = duel.state
	eq([st.active, st.turn, st.run, st.turn_is_extra, st.seats[FENCER].mana], [FENCER, 11, 6, true, PackedInt32Array([6, 4, 4, 15])],
		"Lunge paid 5R 4Y and left exactly 15 yellow, so Hold 15 gave Fencer turn 11 in run 6")
	eq(duel.options(FENCER), [Commands.swap(Vector2i(2, 2), Vector2i(3, 2)),
		Commands.cast(0, Vector2i(0, 0)), Commands.cast(0, Vector2i(0, 1)), Commands.cast(0, Vector2i(0, 2)), Commands.cast(2), Commands.cast(3)],
		"X1: the swap, Edge, Riposte and Feint are offered; Lunge is not, though Fencer can pay for it and it has no cooldown")


func test_x1_a_second_lunge_in_the_same_run_is_refused_and_changes_nothing() -> void:
	var duel: Duel = _after_lunge_with_its_extra_turn()
	var before: Dictionary = duel.state.to_dict()
	var why: String = duel.apply(FENCER, Commands.cast(1))
	check(why.contains("X1"), "X1: the second Lunge is refused with a reason that names the rule: \"%s\"" % why)
	eq(duel.take_events().size(), 0, "the refusal emits nothing")
	eq(duel.state.to_dict(), before, "the refusal changes nothing")


func test_x1_a_reflected_lunge_still_counts_as_cast_this_run() -> void:
	var st: DuelState = _state(SMALL, QUIET, FENCER, 10, 6)
	st.seats[FENCER].mana = PackedInt32Array([11, 4, 4, 19])
	st.seats[MASON].riposte_turns = 1
	st.seats[MASON].riposte_run = 5
	var duel: Duel = _start(st)
	eq(duel.apply(FENCER, Commands.cast(1)), "", "Lunge should be accepted")
	eq([_kinds(duel.take_events(), [GameEvent.REFLECTED, GameEvent.EXTRA_TURN]), st.seats[FENCER].hp], [["reflected", "extra_turn"], 56],
		"E10: Mason's Riposte turns Strike 4 onto Fencer, and the Extra turn step, aimed at the caster, still gives Fencer its Extra turn")
	var opts: Array[Dictionary] = duel.options(FENCER)
	eq([_has(opts, Commands.cast(1)), _has(opts, Commands.cast(2))], [false, true], "X1: the reflected Lunge was still cast, so it is shut for the rest of the run; Riposte is not")


func test_x1_lunge_without_its_extra_turn_ends_the_run_and_is_open_on_the_seats_next_run() -> void:
	var st: DuelState = _state(QUIET, SMALL, FENCER, 10, 6)
	Dsl.script_columns(st.boards[MASON], QUIET_SCRIPTS)
	st.seats[FENCER].mana = PackedInt32Array([10, 0, 0, 18])
	var duel: Duel = _start(st)
	eq(duel.apply(FENCER, Commands.cast(1)), "", "Lunge should be accepted")
	eq([_of(duel.take_events(), GameEvent.EXTRA_TURN).size(), st.active, st.run], [0, MASON, 7],
		"14 yellow after paying misses Hold 15 by one: no Extra turn, and play passes to Mason's run 7")
	eq(duel.apply(MASON, Commands.swap(Vector2i(2, 2), Vector2i(3, 2))), "", "Mason's swap ends run 7")
	eq([st.active, st.run, st.seats[FENCER].mana], [FENCER, 8, PackedInt32Array([5, 0, 0, 14])], "Fencer's run 8, holding 5 red and 14 yellow")
	check(_has(duel.options(FENCER), Commands.cast(1)), "X1: Lunge is open again when Fencer's next run starts")


func test_x1_quarry_is_shut_for_its_own_run_then_its_cooldown_decides() -> void:
	var st: DuelState = _state(NO_GREEN, SMALL, MASON)
	st.seats[MASON].mana = PackedInt32Array([0, 8, 28, 15])
	st.seats[FENCER].mana = PackedInt32Array([0, 12, 0, 15])
	var duel: Duel = _start(st)
	var offered: Array[bool] = []
	eq(duel.apply(MASON, Commands.cast(3)), "", "Quarry harvests no green and Hold 15 green is met with 24 held: an Extra turn in run 5")
	offered.append(_has(duel.options(MASON), Commands.cast(3)))
	eq(duel.apply(MASON, Commands.cast(2)), "", "Bulwark ends run 5")
	eq(duel.apply(FENCER, Commands.cast(2)), "", "Riposte ends Fencer's run 6")
	offered.append(_has(duel.options(MASON), Commands.cast(3)))
	eq(duel.apply(MASON, Commands.cast(2)), "", "Bulwark ends run 7")
	eq(duel.apply(FENCER, Commands.cast(2)), "", "Riposte ends Fencer's run 8")
	offered.append(_has(duel.options(MASON), Commands.cast(3)))
	eq(duel.apply(MASON, Commands.cast(2)), "", "Bulwark ends run 9")
	eq(duel.apply(FENCER, Commands.cast(2)), "", "Riposte ends Fencer's run 10")
	offered.append(_has(duel.options(MASON), Commands.cast(3)))
	eq([st.run, st.seats[MASON].mana, st.seats[MASON].cooldowns[3]], [11, PackedInt32Array([0, 4, 15, 0]), 0], "Mason's run 11 can pay 4G 4B and the cooldown is spent")
	eq(offered, [false, false, false, true] as Array[bool],
		"Quarry is shut in its own run's Extra turn (X1 and Cooldown 2), in runs 7 and 9 by its cooldown alone (E5), and open in run 11")


func test_x1_only_a_skill_with_an_extra_turn_step_is_shut_after_a_match_extra_turn() -> void:
	var with_step: Duel = _start(_harvest_state(true))
	var without_step: Duel = _start(_harvest_state(false))
	eq([with_step.apply(MASON, Commands.cast(3)), without_step.apply(MASON, Commands.cast(3))], ["", ""], "both Harvests should be accepted")
	eq([_kinds(with_step.take_events(), [GameEvent.EXTRA_TURN]), _kinds(without_step.take_events(), [GameEvent.EXTRA_TURN])], [["extra_turn"], ["extra_turn"]],
		"M5: each Harvest drops a yellow 4 into row 1, which gives an Extra turn")
	eq([_has(with_step.options(MASON), Commands.cast(3)), _has(without_step.options(MASON), Commands.cast(3))], [false, true],
		"X1: with no cooldown on either, only the Harvest that has an Extra turn step is shut for the rest of the run")
	eq(without_step.apply(MASON, Commands.cast(3)), "", "the Harvest with no Extra turn step is cast a second time in the same run")


# --- clones --------------------------------------------------------------------------------------

func test_clone_given_the_same_commands_emits_the_same_events() -> void:
	var duel: Duel = _real_duel(21)
	duel.take_events()
	_play_picks(duel, 4, 3)
	var copy: Duel = duel.clone()
	eq(_play_picks(copy, 8, 6), _play_picks(duel, 8, 6), "a clone taken mid-duel and given the same six commands emits the same events")


func test_playing_a_clone_leaves_the_original_alone() -> void:
	var duel: Duel = _real_duel(21)
	duel.take_events()
	var before: Dictionary = duel.state.to_dict()
	_play_picks(duel.clone(), 8, 6)
	eq(duel.state.to_dict(), before, "six commands on the clone change nothing in the original")
	eq(duel.take_events().size(), 0, "and put no event in the original's sink")


# --- fixture -------------------------------------------------------------------------------------

## The design numbers, fixed here so tuning `data/rules.json` never moves a test.
func _rules(turn_limit: int = 300) -> GameRules:
	return GameRules.from_dict({"board_cols": 8, "board_rows": 8, "match_line": 3, "mana_per_gem": 1, "affinity_bonus": 1,
		"mana_cap": 20, "affinity_cap": 30, "skull_damage": 1, "stone_turns": 3, "lock_turns": 2, "fog_turns": 2,
		"hex_turns": 2, "daze_turns": 1, "fuse_blast_damage": 6, "extra_turn_line": 4, "surge_line": 5,
		"surge_waves": 3, "second_player_mana": 4, "turn_limit": turn_limit, "long_duel_turns": 80,
		"gem_weights": {"red": 22, "blue": 22, "green": 22, "yellow": 22, "skull": 12}})


## Mason and Fencer from the golden fixture on the boards given, `active` to move in `turn` and
## `run`. Columns that refill must be scripted by the test.
func _state(mason_rows: Array[String], fencer_rows: Array[String], active: int, turn: int = 9, run: int = 5, rules: GameRules = null) -> DuelState:
	var classes: Array[ClassDef] = [ClassDef.from_dict(Golden.MASON_DEF), ClassDef.from_dict(Golden.FENCER_DEF)]
	var boards: Array[BoardData] = [Dsl.parse(_text(mason_rows), MASON), Dsl.parse(_text(fencer_rows), FENCER)]
	var seats: Array[SeatData] = [SeatData.from_class(classes[MASON]), SeatData.from_class(classes[FENCER])]
	var st: DuelState = DuelState.make(classes, boards, seats, rules if rules != null else _rules())
	st.first = MASON
	st.active = active
	st.turn = turn
	st.run = run
	return st


func _start(st: DuelState) -> Duel:
	var duel: Duel = Duel.new()
	duel.setup_state(st)
	duel.take_events()
	return duel


## Fencer, on QUIET in turn 10 of run 6 holding [11, 4, 4, 19], casts Lunge: it pays 5R 4Y,
## strikes Mason for 4 (6 red is under 8), and with exactly 15 yellow left takes turn 11 as an
## Extra turn. Mason sits on SMALL.
func _after_lunge_with_its_extra_turn() -> Duel:
	var st: DuelState = _state(SMALL, QUIET, FENCER, 10, 6)
	st.seats[FENCER].mana = PackedInt32Array([11, 4, 4, 19])
	var duel: Duel = _start(st)
	duel.apply(FENCER, Commands.cast(1))
	duel.take_events()
	return duel


## Mason on the golden M6 board holding [0, 8, 25, 0], with Quarry changed for one test only: no
## cooldown, and with or without its Extra turn step. Harvesting the two greens at the top of
## column 2 drops a yellow into row 1 for a yellow 4 (golden M6), and the board that leaves has no
## green, so a second Harvest removes nothing.
func _harvest_state(with_extra_turn_step: bool) -> DuelState:
	var st: DuelState = _state(Golden.M6_START, Golden.Q_START, MASON)
	Dsl.script_columns(st.boards[MASON], Golden.M6_SCRIPTS)
	st.seats[MASON].mana = PackedInt32Array([0, 8, 25, 0])
	var d: Dictionary = Golden.MASON_DEF.duplicate(true)
	var skills: Array = d["skills"]
	var quarry: Dictionary = skills[3]
	quarry["cooldown"] = 0
	if not with_extra_turn_step:
		var steps: Array = quarry["steps"]
		steps.resize(1)
	st.classes[MASON] = ClassDef.from_dict(d)
	return st


## A duel from `Duel.setup` with the class files, Mason in seat 0 and Fencer in seat 1.
func _real_duel(seed_value: int) -> Duel:
	var classes: Array[ClassDef] = [ClassLoader.load_class(&"mason"), ClassLoader.load_class(&"fencer")]
	var duel: Duel = Duel.new()
	duel.setup(classes, seed_value, _rules())
	return duel


## Applies `count` options picked by `pick_seed` and returns every event they emit, in wire form.
func _play_picks(duel: Duel, pick_seed: int, count: int) -> Array:
	var out: Array = []
	for k: int in range(count):
		var opts: Array[Dictionary] = duel.options(duel.active_seat())
		if opts.is_empty():
			break
		duel.apply(duel.active_seat(), opts[SeedMix.roll(pick_seed, k, opts.size())])
		for e: GameEvent in duel.take_events():
			out.append(e.to_dict())
	return out


## Each row's mana on QUIET against SMALL, and the options that differ from the row's `want`.
func _option_rows(rows: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in rows:
		var st: DuelState = _state(QUIET, SMALL, MASON)
		st.seats[MASON].mana = row["mana"]
		var got: Array[Dictionary] = _start(st).options(MASON)
		var want: Array = row["want"]
		if got != want:
			out.append("%s: got %s, want %s" % [row["what"], got, want])
	return out


## The rows `apply` accepted.
func _accepted(duel: Duel, seat: int, rows: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in rows:
		if duel.apply(seat, row) == "":
			out.append(str(row))
	return out


func _has(opts: Array[Dictionary], cmd: Dictionary) -> bool:
	for opt: Dictionary in opts:
		if Commands.same(opt, cmd):
			return true
	return false


func _text(rows: Array[String]) -> String:
	return "\n".join(PackedStringArray(rows))


func _of(events: Array[GameEvent], type: StringName) -> Array[GameEvent]:
	var out: Array[GameEvent] = []
	for e: GameEvent in events:
		if e.type == type:
			out.append(e)
	return out


func _seats_and_boards(events: Array) -> Array:
	var out: Array = []
	for v: Variant in events:
		var e: GameEvent = v
		out.append([e.seat, e.board])
	return out


## The types of the events whose type is in `wanted`, in order, as Strings.
func _kinds(events: Array[GameEvent], wanted: Array[StringName]) -> Array[String]:
	var out: Array[String] = []
	for e: GameEvent in events:
		if wanted.has(e.type):
			out.append(String(e.type))
	return out
