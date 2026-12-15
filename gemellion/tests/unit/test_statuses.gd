extends "res://tests/support/test_case.gd"
## Task G3: Statuses. Counts by run (T1, T1a), cooldowns (E5), Riposte (E6), Daze (E7, E7a),
## Ward (E8), Hex, and the end-of-run tick. Runs are numbered as the duel numbers them: seat 0 has
## runs 1, 3, 5, 7 and the enemy has 2, 4, 6.


func _state() -> DuelState:
	var classes: Array[ClassDef] = []
	var boards: Array[BoardData] = []
	var a: SeatData = SeatData.new()
	var b: SeatData = SeatData.new()
	var seats: Array[SeatData] = [a, b]
	return DuelState.make(classes, boards, seats, GameRules.new())


# --- E5: cooldowns ------------------------------------------------------------------------

func test_e5_start_cooldown_sets_the_count_and_emits() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.run = 1
	Statuses.start_cooldown(st, 0, 2, 3, sink)
	eq(st.seats[0].cooldowns[2], 3, "slot 2 has a cooldown of 3")
	eq(sink.count(), 1, "one event")
	eq(sink.events[0].type, GameEvent.COOLDOWN, "a cooldown event")
	eq(sink.events[0].seat, 0, "for seat 0")
	eq(sink.events[0].data["slot"], 2, "slot 2")
	eq(sink.events[0].data["turns"], 3, "3 turns")


func test_e5_a_cooldown_of_zero_does_nothing() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	Statuses.start_cooldown(st, 0, 1, 0, sink)
	eq(sink.count(), 0, "no event")
	eq(st.seats[0].cooldowns.duplicate(), PackedInt32Array([0, 0, 0, 0]), "no cooldown set")
	eq(st.seats[0].cooldown_runs.duplicate(), PackedInt32Array([-1, -1, -1, -1]), "no run recorded")


func test_t1_a_cooldown_does_not_tick_at_the_end_of_the_run_it_was_set_in() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.run = 1
	Statuses.start_cooldown(st, 0, 0, 2, sink)
	var before: int = sink.count()
	Statuses.tick_run_end(st, 0, sink)
	eq(st.seats[0].cooldowns[0], 2, "still 2 after the run it was cast in")
	eq(sink.count(), before, "no tick event")


func test_e5_cooldown_2_blocks_the_rest_of_the_run_and_two_more_runs() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.run = 1
	Statuses.start_cooldown(st, 0, 0, 2, sink)
	eq(Statuses.slot_open(st, 0, 0), false, "blocked for the rest of the run it was cast in")
	Statuses.tick_run_end(st, 0, sink)
	st.run = 3
	eq(Statuses.slot_open(st, 0, 0), false, "blocked in the next run (count 2)")
	Statuses.tick_run_end(st, 0, sink)
	eq(st.seats[0].cooldowns[0], 1, "the count is 1 after the next run")
	st.run = 5
	eq(Statuses.slot_open(st, 0, 0), false, "blocked in the run after (count 1)")
	Statuses.tick_run_end(st, 0, sink)
	eq(st.seats[0].cooldowns[0], 0, "the count is 0 after the run after")
	st.run = 7
	eq(Statuses.slot_open(st, 0, 0), true, "open in the third run after the cast")


func test_e5_the_cooldown_tick_emits_the_count_after() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.run = 1
	Statuses.start_cooldown(st, 0, 3, 2, sink)
	st.run = 3
	sink.take()
	Statuses.tick_run_end(st, 0, sink)
	eq(sink.count(), 1, "one tick event")
	eq(sink.events[0].type, GameEvent.COOLDOWN, "a cooldown event")
	eq(sink.events[0].data["slot"], 3, "slot 3")
	eq(sink.events[0].data["turns"], 1, "1 left")


func test_t1_each_cooldown_skips_only_its_own_run() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.run = 1
	Statuses.start_cooldown(st, 0, 0, 2, sink)
	st.run = 3
	Statuses.start_cooldown(st, 0, 1, 2, sink)
	Statuses.tick_run_end(st, 0, sink)
	eq(st.seats[0].cooldowns[0], 1, "the slot set in run 1 ticks at the end of run 3")
	eq(st.seats[0].cooldowns[1], 2, "the slot set in run 3 does not")


func test_e5_a_slot_with_no_cooldown_and_no_daze_is_open() -> void:
	var st: DuelState = _state()
	st.seats[0].cooldowns[1] = 1
	eq(Statuses.slot_open(st, 0, 0), true, "slot 0 has no cooldown")
	eq(Statuses.slot_open(st, 0, 1), false, "slot 1 has a cooldown of 1")


func test_e7_a_dazed_seat_has_no_open_slot() -> void:
	var st: DuelState = _state()
	st.seats[0].daze_turns = 1
	eq(Statuses.slot_open(st, 0, 0), false, "a dazed seat can't cast even with no cooldown")
	eq(Statuses.slot_open(st, 1, 0), true, "the other seat is not dazed")


# --- X1: a skill with an Extra turn step, once per run ---------------------------------------

func test_x1_a_skill_with_an_extra_turn_step_shuts_its_slot_until_the_seats_next_run() -> void:
	var st: DuelState = _state()
	st.run = 3
	Statuses.note_cast(st, 0, _skill("payoff", [{"verb": "strike", "target": "enemy", "amount": 4},
		{"verb": "extra_turn", "target": "self", "riders": [{"kind": "hold", "colour": "yellow", "amount": 15}]}]))
	eq([Statuses.slot_open(st, 0, 1), Statuses.slot_open(st, 0, 0)], [false, true],
		"X1: the payoff slot is shut for the rest of run 3 though it has no cooldown; the engine slot is not")
	st.run = 5
	eq(Statuses.slot_open(st, 0, 1), true, "X1: the slot opens again when the seat's next run starts")


func test_x1_a_skill_without_an_extra_turn_step_leaves_its_slot_open() -> void:
	var st: DuelState = _state()
	st.run = 3
	Statuses.note_cast(st, 0, _skill("defence", [{"verb": "guard", "target": "self", "amount": 8}]))
	eq(Statuses.slot_open(st, 0, 2), true, "X1 binds only a skill with an Extra turn step")


func _skill(slot: String, steps: Array) -> SkillDef:
	return SkillDef.from_dict({"id": "x", "slot": slot, "steps": steps})


func test_t1_a_tick_never_takes_a_count_below_zero_and_emits_nothing_for_idle_counts() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.run = 3
	Statuses.tick_run_end(st, 0, sink)
	eq(sink.count(), 0, "nothing to tick, nothing emitted")
	eq(st.seats[0].cooldowns.duplicate(), PackedInt32Array([0, 0, 0, 0]), "cooldowns stay 0")


func test_t1_ticking_one_seat_leaves_the_other_seats_counts_alone() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.run = 1
	Statuses.start_cooldown(st, 1, 0, 2, sink)
	Statuses.apply_riposte(st, 1, 2, sink)
	st.run = 3
	Statuses.tick_run_end(st, 0, sink)
	eq(st.seats[1].cooldowns[0], 2, "seat 1's cooldown did not tick on seat 0's run end")
	eq(st.seats[1].riposte_turns, 2, "seat 1's Riposte did not tick on seat 0's run end")


# --- E6: Riposte --------------------------------------------------------------------------

func test_e6_riposte_lasts_3_enemy_runs_and_ticks_in_the_owners_next_runs() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.run = 1
	Statuses.apply_riposte(st, 0, 3, sink)
	Statuses.tick_run_end(st, 0, sink)
	eq(st.seats[0].riposte_turns, 3, "3 at the end of the run it was cast in")
	st.run = 3
	Statuses.tick_run_end(st, 0, sink)
	eq(st.seats[0].riposte_turns, 2, "2 after the next run")
	st.run = 5
	Statuses.tick_run_end(st, 0, sink)
	eq(st.seats[0].riposte_turns, 1, "1 after the run after")
	eq(st.seats[0].has_riposte(), true, "still up with 1 left")
	st.run = 7
	Statuses.tick_run_end(st, 0, sink)
	eq(st.seats[0].riposte_turns, 0, "gone after the third run after")
	eq(st.seats[0].has_riposte(), false, "no Riposte any more")


func test_e6_apply_riposte_emits_status_on_and_the_last_tick_emits_off() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.run = 1
	Statuses.apply_riposte(st, 0, 1, sink)
	eq(sink.events[0].type, GameEvent.STATUS, "a status event")
	eq(sink.events[0].data["name"], GameEvent.STATUS_RIPOSTE, "named riposte")
	eq(sink.events[0].data["turns"], 1, "1 turn")
	eq(sink.events[0].data["on"], true, "on")
	eq(sink.events[0].seat, 0, "for seat 0")
	st.run = 3
	Statuses.tick_run_end(st, 0, sink)
	eq(sink.events[1].data["turns"], 0, "0 after the tick")
	eq(sink.events[1].data["on"], false, "off")


func test_e6_a_new_riposte_replaces_the_old_one_and_restarts_its_run() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.run = 1
	Statuses.apply_riposte(st, 0, 3, sink)
	st.run = 3
	Statuses.apply_riposte(st, 0, 3, sink)
	Statuses.tick_run_end(st, 0, sink)
	eq(st.seats[0].riposte_turns, 3, "the replacement is 3 and does not tick in the run it was set in")


func test_e10_use_riposte_spends_it_and_emits_status_off() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[0].riposte_turns = 2
	eq(Statuses.use_riposte(st, 0, sink), true, "Riposte was up")
	eq(st.seats[0].riposte_turns, 0, "it is used up")
	eq(sink.count(), 1, "one event")
	eq(sink.events[0].data["name"], GameEvent.STATUS_RIPOSTE, "named riposte")
	eq(sink.events[0].data["turns"], 0, "0 turns")
	eq(sink.events[0].data["on"], false, "off")


func test_e10_use_riposte_with_none_up_returns_false_and_emits_nothing() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	eq(Statuses.use_riposte(st, 0, sink), false, "no Riposte")
	eq(sink.count(), 0, "no event")


# --- E7 and E7a: Daze ---------------------------------------------------------------------

func test_e7_daze_from_the_enemy_lasts_the_whole_next_run_and_ends_with_it() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.run = 2
	Statuses.apply_daze(st, 0, 1, sink)
	st.run = 3
	eq(Statuses.slot_open(st, 0, 0), false, "dazed during its next run, however many Extra turns it has")
	Statuses.tick_run_end(st, 0, sink)
	eq(st.seats[0].daze_turns, 0, "the Daze ends with that run")
	st.run = 5
	eq(Statuses.slot_open(st, 0, 0), true, "free in the run after")
	eq(sink.events[0].data["name"], GameEvent.STATUS_DAZE, "apply emitted a daze status")
	eq(sink.events[0].data["on"], true, "on")
	eq(sink.events[1].data["turns"], 0, "the tick emitted 0 turns")
	eq(sink.events[1].data["on"], false, "off")


func test_e7a_a_daze_on_its_own_caster_survives_the_end_of_the_run_it_landed_in() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.run = 1
	Statuses.apply_daze(st, 0, 1, sink)
	eq(Statuses.slot_open(st, 0, 0), false, "dazed for the rest of the run it landed in")
	var before: int = sink.count()
	Statuses.tick_run_end(st, 0, sink)
	eq(st.seats[0].daze_turns, 1, "the end of run 1 does not tick it")
	eq(sink.count(), before, "no tick event")
	st.run = 3
	eq(Statuses.slot_open(st, 0, 0), false, "still dazed in the caster's next run")
	Statuses.tick_run_end(st, 0, sink)
	eq(st.seats[0].daze_turns, 0, "it ends with the next run")


func test_e7_a_new_daze_replaces_the_old_count() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.run = 2
	Statuses.apply_daze(st, 0, 3, sink)
	Statuses.apply_daze(st, 0, 1, sink)
	eq(st.seats[0].daze_turns, 1, "the second Daze replaces the first")


# --- E8: Ward -----------------------------------------------------------------------------

func test_e8_ward_has_no_time_limit_and_a_second_ward_does_not_stack() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.run = 1
	Statuses.apply_ward(st, 0, sink)
	Statuses.apply_ward(st, 0, sink)
	for r: int in [1, 3, 5, 7, 9]:
		st.run = r
		Statuses.tick_run_end(st, 0, sink)
	eq(st.seats[0].ward, true, "the Ward is still up after five run ends")
	eq(sink.events[0].data["name"], GameEvent.STATUS_WARD, "named ward")
	eq(sink.events[0].data["turns"], 0, "turns 0")
	eq(sink.events[0].data["on"], true, "on")
	eq(Statuses.use_ward(st, 0, sink), true, "the first use blocks")
	eq(Statuses.use_ward(st, 0, sink), false, "there was only one Ward")


func test_e8_use_ward_spends_it_and_emits_status_off() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[1].ward = true
	eq(Statuses.use_ward(st, 1, sink), true, "the Ward was up")
	eq(st.seats[1].ward, false, "it is used up")
	eq(sink.count(), 1, "one event")
	eq(sink.events[0].seat, 1, "for seat 1")
	eq(sink.events[0].data["on"], false, "off")
	eq(sink.events[0].data["turns"], 0, "turns 0")


func test_e8_use_ward_with_none_up_returns_false_and_emits_nothing() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	eq(Statuses.use_ward(st, 0, sink), false, "no Ward")
	eq(sink.count(), 0, "no event")


# --- Hex ----------------------------------------------------------------------------------

func test_hex_lasts_its_turns_in_the_owners_runs_and_clears_its_colour_at_zero() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.run = 2
	Statuses.apply_hex(st, 0, Gem.BLUE, 2, sink)
	eq(sink.events[0].data["name"], GameEvent.STATUS_HEX, "named hex")
	eq(sink.events[0].data["turns"], 2, "2 turns")
	eq(sink.events[0].data["on"], true, "on")
	st.run = 3
	Statuses.tick_run_end(st, 0, sink)
	eq(st.seats[0].hex_turns, 1, "1 after the owner's next run")
	eq(st.seats[0].hex_colour, Gem.BLUE, "the colour is kept while a turn is left")
	st.run = 5
	Statuses.tick_run_end(st, 0, sink)
	eq(st.seats[0].hex_turns, 0, "0 after the second run")
	eq(st.seats[0].hex_colour, Gem.NONE, "the colour is cleared")
	eq(sink.events[2].data["on"], false, "the last tick says off")


func test_t1_a_hex_does_not_tick_at_the_end_of_the_run_it_was_applied_in() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.run = 1
	Statuses.apply_hex(st, 0, Gem.RED, 2, sink)
	Statuses.tick_run_end(st, 0, sink)
	eq(st.seats[0].hex_turns, 2, "still 2")
	eq(st.seats[0].hex_colour, Gem.RED, "the colour stays")
	eq(sink.count(), 1, "only the apply event")


# --- Order of the run-end tick ------------------------------------------------------------

func test_t1_the_run_end_tick_goes_daze_riposte_hex_then_slots_in_order() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.run = 1
	Statuses.start_cooldown(st, 0, 3, 2, sink)
	Statuses.start_cooldown(st, 0, 1, 2, sink)
	Statuses.apply_hex(st, 0, Gem.RED, 2, sink)
	Statuses.apply_riposte(st, 0, 2, sink)
	Statuses.apply_daze(st, 0, 2, sink)
	sink.take()
	st.run = 3
	Statuses.tick_run_end(st, 0, sink)
	eq(sink.count(), 5, "five tick events")
	eq(sink.events[0].data["name"], GameEvent.STATUS_DAZE, "Daze first")
	eq(sink.events[1].data["name"], GameEvent.STATUS_RIPOSTE, "Riposte second")
	eq(sink.events[2].data["name"], GameEvent.STATUS_HEX, "Hex third")
	eq(sink.events[3].type, GameEvent.COOLDOWN, "then cooldowns")
	eq(sink.events[3].data["slot"], 1, "slot 1 before slot 3")
	eq(sink.events[4].data["slot"], 3, "slot 3 last")
