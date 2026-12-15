extends "res://tests/support/test_case.gd"
## Task G3: Economy. Mana and caps (E1, E1a), skulls (E2), Guard and damage (E3, E4), the end of
## the duel (E17), Mend, Steal, second-player mana (E18) and the Hex redirect.
## Fixture: seat 0 has red affinity, seat 1 has blue affinity, both at 20 HP, default rules.


func _state() -> DuelState:
	var classes: Array[ClassDef] = []
	var boards: Array[BoardData] = []
	var a: SeatData = SeatData.new()
	a.hp = 20
	a.max_hp = 20
	a.affinity = PackedInt32Array([Gem.RED])
	var b: SeatData = SeatData.new()
	b.hp = 20
	b.max_hp = 20
	b.affinity = PackedInt32Array([Gem.BLUE])
	var seats: Array[SeatData] = [a, b]
	return DuelState.make(classes, boards, seats, GameRules.new())


func _record(colour: int, size: int, scorer: int) -> MatchRecord:
	var cells: Array[Vector2i] = []
	for i: int in range(size):
		cells.append(Vector2i(i, 0))
	return MatchRecord.make(cells, colour, size, 1, scorer)


# --- E1: mana per gem ---------------------------------------------------------------------

func test_e1_a_non_affinity_match_gives_one_mana_per_gem() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	Economy.score(st, _record(Gem.GREEN, 3, 0), sink)
	eq(st.seats[0].mana_of(Gem.GREEN), 3, "three green gems, no affinity, give 3 green")
	eq(sink.count(), 1, "one match gives one mana event")
	var ev: GameEvent = sink.events[0]
	eq(ev.type, GameEvent.MANA, "the event is a mana event")
	eq(ev.seat, 0, "the mana event is for the scorer")
	eq(ev.data["amount"], 3, "the event reports 3 kept")
	eq(ev.data["total"], 3, "the event reports a total of 3")
	eq(ev.data["lost"], 0, "nothing was lost")
	eq(ev.data["from"], GameEvent.MANA_MATCH, "a scored match is from match")


func test_e1_an_affinity_match_gives_two_mana_per_gem() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	Economy.score(st, _record(Gem.RED, 4, 0), sink)
	eq(st.seats[0].mana_of(Gem.RED), 8, "four red gems, red affinity, give 8 red")
	eq(sink.events[0].data["amount"], 8, "the event reports 8 kept")


func test_e1_the_other_seats_affinity_does_not_double_the_scorer() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	Economy.score(st, _record(Gem.BLUE, 3, 0), sink)
	eq(st.seats[0].mana_of(Gem.BLUE), 3, "seat 0 has no blue affinity, so 3 blue gems give 3")
	eq(st.seats[1].mana_of(Gem.BLUE), 0, "seat 1 gains nothing from seat 0's match")


func test_c7_a_record_for_nobody_scores_nothing() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	Economy.score(st, _record(Gem.RED, 3, -1), sink)
	eq(st.seats[0].mana.duplicate(), PackedInt32Array([0, 0, 0, 0]), "seat 0 mana is unchanged")
	eq(st.seats[1].mana.duplicate(), PackedInt32Array([0, 0, 0, 0]), "seat 1 mana is unchanged")
	eq(sink.count(), 0, "a record for nobody emits no event")


func test_e12_harvest_marks_its_mana_event_from_harvest() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	Economy.score_gems(st, 0, Gem.YELLOW, 2, GameEvent.MANA_HARVEST, sink)
	eq(st.seats[0].mana_of(Gem.YELLOW), 2, "two yellow gems harvested give 2 yellow")
	eq(sink.events[0].data["from"], GameEvent.MANA_HARVEST, "the mana event says harvest")


func test_e12_scoring_zero_gems_does_nothing() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	Economy.score_gems(st, 0, Gem.RED, 0, GameEvent.MANA_HARVEST, sink)
	Economy.score_gems(st, 0, Gem.SKULL, 0, GameEvent.MANA_HARVEST, sink)
	eq(sink.count(), 0, "0 gems emit nothing")
	eq(st.seats[1].hp, 20, "0 skulls deal no damage")


# --- E1 and E1a: the cap ------------------------------------------------------------------

func test_e1_gain_to_exactly_the_cap_keeps_all() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[0].set_mana(Gem.GREEN, 19)
	var kept: int = Economy.gain(st, 0, Gem.GREEN, 1, GameEvent.MANA_MATCH, sink)
	eq(kept, 1, "19 plus 1 fits under 20")
	eq(st.seats[0].mana_of(Gem.GREEN), 20, "green is 20")
	eq(sink.events[0].data["lost"], 0, "nothing is lost at the cap exactly")


func test_e1a_gain_past_the_cap_by_one_loses_one_and_keeps_zero_at_a_full_cap() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[0].set_mana(Gem.GREEN, 20)
	var kept: int = Economy.gain(st, 0, Gem.GREEN, 1, GameEvent.MANA_MATCH, sink)
	eq(kept, 0, "a full colour keeps nothing")
	eq(st.seats[0].mana_of(Gem.GREEN), 20, "green stays 20")
	eq(sink.count(), 1, "an offer at a full cap still emits one mana event")
	eq(sink.events[0].data["amount"], 0, "the event keeps 0")
	eq(sink.events[0].data["total"], 20, "the event total is 20")
	eq(sink.events[0].data["lost"], 1, "the event loses the whole offer of 1")


func test_e1a_a_cut_offer_emits_one_event_with_the_kept_and_lost_parts() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[0].set_mana(Gem.GREEN, 19)
	var kept: int = Economy.gain(st, 0, Gem.GREEN, 3, GameEvent.MANA_MATCH, sink)
	eq(kept, 1, "19 plus 3 keeps 1")
	eq(st.seats[0].mana_of(Gem.GREEN), 20, "green is capped at 20")
	eq(sink.count(), 1, "a cut offer is one event")
	eq(sink.events[0].data["amount"], 1, "the event keeps 1")
	eq(sink.events[0].data["lost"], 2, "the event loses 2")


func test_e1_an_affinity_colour_caps_at_30_not_20() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[0].set_mana(Gem.RED, 29)
	eq(Economy.gain(st, 0, Gem.RED, 1, GameEvent.MANA_MATCH, sink), 1, "29 plus 1 fits under 30")
	eq(st.seats[0].mana_of(Gem.RED), 30, "red is 30")
	eq(Economy.gain(st, 0, Gem.RED, 1, GameEvent.MANA_MATCH, sink), 0, "30 plus 1 keeps nothing")
	eq(st.seats[0].mana_of(Gem.RED), 30, "red stays 30")
	eq(sink.events[1].data["lost"], 1, "the second event loses 1")


func test_e1_an_affinity_offer_over_30_is_cut() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[0].set_mana(Gem.RED, 29)
	eq(Economy.gain(st, 0, Gem.RED, 2, GameEvent.MANA_MATCH, sink), 1, "29 plus 2 keeps 1")
	eq(sink.events[0].data["lost"], 1, "1 is lost")


func test_e1_a_non_affinity_colour_on_an_affinity_seat_still_caps_at_20() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[0].set_mana(Gem.BLUE, 20)
	eq(Economy.gain(st, 0, Gem.BLUE, 1, GameEvent.MANA_MATCH, sink), 0, "blue is not seat 0's affinity, so 20 is full")


func test_e1a_an_offer_of_zero_or_less_emits_nothing_and_changes_nothing() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[0].set_mana(Gem.GREEN, 5)
	eq(Economy.gain(st, 0, Gem.GREEN, 0, GameEvent.MANA_MATCH, sink), 0, "an offer of 0 keeps 0")
	eq(Economy.gain(st, 0, Gem.GREEN, -2, GameEvent.MANA_MATCH, sink), 0, "an offer of -2 keeps 0")
	eq(sink.count(), 0, "no mana event for either")
	eq(st.seats[0].mana_of(Gem.GREEN), 5, "green is still 5")


func test_e1_a_scored_match_is_cut_at_the_cap_and_reports_the_loss() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[0].set_mana(Gem.RED, 28)
	Economy.score(st, _record(Gem.RED, 3, 0), sink)
	eq(st.seats[0].mana_of(Gem.RED), 30, "28 red plus 6 is cut at 30")
	eq(sink.events[0].data["amount"], 2, "2 kept")
	eq(sink.events[0].data["lost"], 4, "4 lost")


# --- E2: skulls ---------------------------------------------------------------------------

func test_e2_skulls_give_no_mana_and_hurt_the_scorers_enemy() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	Economy.score(st, _record(Gem.SKULL, 3, 0), sink)
	eq(st.seats[0].mana.duplicate(), PackedInt32Array([0, 0, 0, 0]), "skulls give seat 0 no mana")
	eq(st.seats[0].hp, 20, "the scorer is not hurt")
	eq(st.seats[1].hp, 17, "three skulls deal 3 to seat 1")
	eq(sink.count(), 1, "one damage event and no mana event")
	var ev: GameEvent = sink.events[0]
	eq(ev.type, GameEvent.DAMAGE, "the event is damage")
	eq(ev.seat, 1, "the damage event is for the one hurt")
	eq(ev.data["amount"], 3, "3 offered")
	eq(ev.data["source"], GameEvent.DAMAGE_SKULL, "the source is skull")


func test_e2_skull_damage_for_seat_one_lands_on_seat_zero() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	Economy.score(st, _record(Gem.SKULL, 4, 1), sink)
	eq(st.seats[0].hp, 16, "four skulls scored by seat 1 deal 4 to seat 0")
	eq(st.seats[1].hp, 20, "seat 1 is not hurt")


# --- Hex redirect -------------------------------------------------------------------------

func test_hex_a_hexed_colour_goes_to_the_other_seat_at_the_scorers_rate() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[0].hex_colour = Gem.RED
	st.seats[0].hex_turns = 2
	Economy.score_gems(st, 0, Gem.RED, 3, GameEvent.MANA_MATCH, sink)
	eq(st.seats[0].mana_of(Gem.RED), 0, "the hexed seat gains no red")
	eq(st.seats[1].mana_of(Gem.RED), 6, "seat 1 gains the 6 seat 0 would have had (red affinity, 3 gems)")
	eq(sink.count(), 1, "one mana event")
	eq(sink.events[0].seat, 1, "the event is for the receiving seat")
	eq(sink.events[0].data["from"], GameEvent.MANA_HEX, "the event says hex")


func test_hex_the_redirect_is_cut_at_the_receivers_cap() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[0].hex_colour = Gem.RED
	st.seats[0].hex_turns = 1
	st.seats[1].set_mana(Gem.RED, 18)
	Economy.score_gems(st, 0, Gem.RED, 3, GameEvent.MANA_MATCH, sink)
	eq(st.seats[1].mana_of(Gem.RED), 20, "seat 1 has no red affinity, so its cap is 20")
	eq(sink.events[0].data["lost"], 4, "6 offered, 2 kept, 4 lost")


func test_hex_other_colours_are_not_redirected() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[0].hex_colour = Gem.RED
	st.seats[0].hex_turns = 2
	Economy.score_gems(st, 0, Gem.GREEN, 3, GameEvent.MANA_MATCH, sink)
	eq(st.seats[0].mana_of(Gem.GREEN), 3, "green is not hexed and stays with seat 0")
	eq(st.seats[1].mana_of(Gem.GREEN), 0, "seat 1 gains nothing")


func test_hex_a_spent_hex_redirects_nothing() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[0].hex_colour = Gem.RED
	st.seats[0].hex_turns = 0
	Economy.score_gems(st, 0, Gem.RED, 3, GameEvent.MANA_MATCH, sink)
	eq(st.seats[0].mana_of(Gem.RED), 6, "with no turns left the red stays with seat 0")
	eq(st.seats[1].mana_of(Gem.RED), 0, "seat 1 gains nothing")


# --- The scorer object --------------------------------------------------------------------

func test_scorer_for_a_seat_scores_a_record_and_lets_the_cascade_go_on() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	var sc: CascadeScorer = Economy.scorer(st, 0)
	eq(sc.seat, 0, "the scorer is for seat 0")
	eq(sc.score(_record(Gem.RED, 3, 0), sink), true, "a harmless record lets the cascade continue")
	eq(st.seats[0].mana_of(Gem.RED), 6, "the record gave 6 red")


func test_e17_the_scorer_returns_false_when_its_skulls_end_the_duel() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[1].hp = 3
	var sc: CascadeScorer = Economy.scorer(st, 0)
	eq(sc.score(_record(Gem.SKULL, 3, 0), sink), false, "three skulls on 3 HP stop the cascade")
	eq(st.over, true, "the duel is over")


func test_scorer_for_nobody_is_seat_minus_one() -> void:
	var st: DuelState = _state()
	eq(Economy.scorer(st, -1).seat, -1, "seat -1 gets the scorer for nobody")


# --- Paying -------------------------------------------------------------------------------

func test_can_pay_is_true_when_every_colour_is_met_exactly() -> void:
	var seat: SeatData = SeatData.new()
	seat.mana = PackedInt32Array([3, 0, 2, 0])
	eq(Economy.can_pay(seat, PackedInt32Array([3, 0, 2, 0])), true, "3 red and 2 green are held exactly")


func test_can_pay_is_false_when_one_colour_is_one_short() -> void:
	var seat: SeatData = SeatData.new()
	seat.mana = PackedInt32Array([3, 0, 2, 0])
	eq(Economy.can_pay(seat, PackedInt32Array([3, 0, 3, 0])), false, "3 green is one more than held")
	eq(Economy.can_pay(seat, PackedInt32Array([4, 0, 2, 0])), false, "4 red is one more than held")


func test_can_pay_does_not_let_spare_mana_in_one_colour_cover_another() -> void:
	var seat: SeatData = SeatData.new()
	seat.mana = PackedInt32Array([9, 0, 0, 0])
	eq(Economy.can_pay(seat, PackedInt32Array([0, 1, 0, 0])), false, "9 red does not pay 1 blue")


func test_pay_takes_the_cost_from_each_colour() -> void:
	var st: DuelState = _state()
	st.seats[0].mana = PackedInt32Array([5, 2, 0, 1])
	Economy.pay(st, 0, PackedInt32Array([3, 2, 0, 0]))
	eq(st.seats[0].mana.duplicate(), PackedInt32Array([2, 0, 0, 1]), "3 red and 2 blue are taken")


func test_pay_of_an_exact_cost_leaves_zero() -> void:
	var st: DuelState = _state()
	st.seats[0].mana = PackedInt32Array([3, 0, 2, 0])
	Economy.pay(st, 0, PackedInt32Array([3, 0, 2, 0]))
	eq(st.seats[0].mana.duplicate(), PackedInt32Array([0, 0, 0, 0]), "an exact payment leaves nothing")


func test_pay_one_short_is_refused_and_mana_is_unchanged() -> void:
	var st: DuelState = _state()
	st.seats[0].mana = PackedInt32Array([3, 0, 2, 0])
	expect_errors(1, "cannot pay")
	Economy.pay(st, 0, PackedInt32Array([3, 0, 3, 0]))
	eq(st.seats[0].mana.duplicate(), PackedInt32Array([3, 0, 2, 0]), "a refused payment takes nothing, not even the red")


# --- E3: damage and Guard -----------------------------------------------------------------

func test_e3_guard_8_against_damage_7_absorbs_it_all() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[0].guard = 8
	Economy.damage(st, 0, 7, GameEvent.DAMAGE_STRIKE, sink)
	eq(st.seats[0].hp, 20, "HP is untouched")
	eq(st.seats[0].guard, 1, "1 Guard is left")
	var ev: GameEvent = sink.events[0]
	eq(ev.data["absorbed"], 7, "7 absorbed")
	eq(ev.data["hp"], 20, "event HP is 20")
	eq(ev.data["guard"], 1, "event Guard is 1")
	eq(ev.data["amount"], 7, "7 offered")
	eq(ev.data["source"], GameEvent.DAMAGE_STRIKE, "the source is passed through")
	eq(ev.seat, 0, "the event is for the one hurt")


func test_e3_guard_8_against_damage_8_absorbs_it_all_and_is_spent() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[0].guard = 8
	Economy.damage(st, 0, 8, GameEvent.DAMAGE_STRIKE, sink)
	eq(st.seats[0].hp, 20, "HP is untouched")
	eq(st.seats[0].guard, 0, "Guard is spent")
	eq(sink.events[0].data["absorbed"], 8, "8 absorbed")


func test_e3_guard_8_against_damage_9_lets_one_through() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[0].guard = 8
	Economy.damage(st, 0, 9, GameEvent.DAMAGE_STRIKE, sink)
	eq(st.seats[0].hp, 19, "1 damage reaches HP")
	eq(st.seats[0].guard, 0, "Guard is spent")
	eq(sink.events[0].data["absorbed"], 8, "8 absorbed")
	eq(sink.events[0].data["hp"], 19, "event HP is 19")


func test_e3_damage_with_no_guard_comes_off_hp() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	Economy.damage(st, 1, 6, GameEvent.DAMAGE_BLAST, sink)
	eq(st.seats[1].hp, 14, "6 off 20 is 14")
	eq(sink.events[0].data["absorbed"], 0, "nothing absorbed")


func test_e3_damage_of_zero_or_less_emits_nothing_and_changes_nothing() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[0].guard = 3
	Economy.damage(st, 0, 0, GameEvent.DAMAGE_STRIKE, sink)
	Economy.damage(st, 0, -4, GameEvent.DAMAGE_STRIKE, sink)
	eq(sink.count(), 0, "no event")
	eq(st.seats[0].hp, 20, "HP is unchanged")
	eq(st.seats[0].guard, 3, "Guard is unchanged")


# --- E17: the duel ends at 0 HP -----------------------------------------------------------

func test_e17_hp_1_taking_1_ends_the_duel_for_the_other_seat() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[0].hp = 1
	Economy.damage(st, 0, 1, GameEvent.DAMAGE_STRIKE, sink)
	eq(st.seats[0].hp, 0, "HP is 0")
	eq(st.over, true, "the duel is over")
	eq(st.winner, 1, "seat 1 wins")
	eq(st.end_reason, GameEvent.OVER_HP, "the reason is hp")
	eq(sink.count(), 2, "a damage event, then a duel_over event")
	eq(sink.events[0].type, GameEvent.DAMAGE, "damage comes first")
	eq(sink.events[1].type, GameEvent.DUEL_OVER, "duel_over comes second")
	eq(sink.events[1].seat, -1, "duel_over is for nobody")
	eq(sink.events[1].data["winner"], 1, "the event names seat 1")
	eq(sink.events[1].data["reason"], GameEvent.OVER_HP, "the event names hp")


func test_e17_hp_2_taking_1_does_not_end_the_duel() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[0].hp = 2
	Economy.damage(st, 0, 1, GameEvent.DAMAGE_STRIKE, sink)
	eq(st.seats[0].hp, 1, "HP is 1")
	eq(st.over, false, "the duel goes on")
	eq(sink.count(), 1, "damage only, no duel_over")


func test_e17_guard_that_absorbs_the_last_blow_keeps_the_duel_going() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[0].hp = 1
	st.seats[0].guard = 1
	Economy.damage(st, 0, 1, GameEvent.DAMAGE_STRIKE, sink)
	eq(st.seats[0].hp, 1, "HP stays 1")
	eq(st.over, false, "Guard took the blow, so the duel goes on")


func test_e17_overkill_stops_hp_at_zero() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[1].hp = 3
	Economy.damage(st, 1, 10, GameEvent.DAMAGE_STRIKE, sink)
	eq(st.seats[1].hp, 0, "HP never goes below 0")
	eq(sink.events[0].data["hp"], 0, "the event reports 0")
	eq(st.winner, 0, "seat 0 wins")


func test_e17_nothing_happens_after_the_duel_is_over() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[0].hp = 1
	Economy.damage(st, 0, 1, GameEvent.DAMAGE_STRIKE, sink)
	var before: int = sink.count()
	Economy.damage(st, 1, 5, GameEvent.DAMAGE_STRIKE, sink)
	eq(st.seats[1].hp, 20, "damage after the end does not land")
	eq(sink.count(), before, "no event after duel_over")
	eq(st.winner, 1, "the winner does not change")


# --- E4: Guard keeps the larger value -----------------------------------------------------

func test_e4_a_smaller_guard_does_not_replace_the_old_one() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[0].guard = 5
	Economy.add_guard(st, 0, 3, sink)
	eq(st.seats[0].guard, 5, "Guard 3 does not replace Guard 5")
	eq(sink.count(), 1, "the guard event is emitted either way")
	eq(sink.events[0].data["amount"], 3, "the event offers 3")
	eq(sink.events[0].data["total"], 5, "the event total is 5")
	eq(sink.events[0].seat, 0, "the event is for the seat")


func test_e4_an_equal_guard_does_not_stack() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[0].guard = 5
	Economy.add_guard(st, 0, 5, sink)
	eq(st.seats[0].guard, 5, "Guard 5 on Guard 5 is 5, not 10")


func test_e4_a_larger_guard_replaces_the_old_one() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[0].guard = 5
	Economy.add_guard(st, 0, 6, sink)
	eq(st.seats[0].guard, 6, "Guard 6 replaces Guard 5, not 11")
	eq(sink.events[0].data["total"], 6, "the event total is 6")


# --- Mend ---------------------------------------------------------------------------------

func test_mend_heals_the_amount_below_max_hp() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[0].hp = 15
	Economy.mend(st, 0, 4, sink)
	eq(st.seats[0].hp, 19, "15 plus 4 is 19")
	eq(sink.events[0].type, GameEvent.MEND, "a mend event")
	eq(sink.events[0].data["amount"], 4, "4 healed")
	eq(sink.events[0].data["total"], 19, "total 19")


func test_mend_reaching_max_hp_exactly_heals_it_all() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[0].hp = 15
	Economy.mend(st, 0, 5, sink)
	eq(st.seats[0].hp, 20, "15 plus 5 is 20")
	eq(sink.events[0].data["amount"], 5, "5 healed")


func test_mend_past_max_hp_heals_only_up_to_max() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[0].hp = 15
	Economy.mend(st, 0, 6, sink)
	eq(st.seats[0].hp, 20, "HP stops at max 20")
	eq(sink.events[0].data["amount"], 5, "only 5 were healed")


func test_mend_at_max_hp_heals_nothing() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	Economy.mend(st, 0, 3, sink)
	eq(st.seats[0].hp, 20, "HP stays 20")
	eq(sink.events[0].data["amount"], 0, "0 healed")


# --- Steal --------------------------------------------------------------------------------

func test_steal_moves_mana_and_emits_the_loss_then_the_gain() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[1].set_mana(Gem.GREEN, 5)
	var taken: int = Economy.steal(st, 0, Gem.GREEN, 3, sink)
	eq(taken, 3, "3 taken")
	eq(st.seats[1].mana_of(Gem.GREEN), 2, "the victim has 2 left")
	eq(st.seats[0].mana_of(Gem.GREEN), 3, "the thief has 3")
	eq(sink.count(), 2, "two mana events")
	eq(sink.events[0].seat, 1, "the loss comes first, on the victim")
	eq(sink.events[0].data["amount"], -3, "the loss is -3")
	eq(sink.events[0].data["total"], 2, "the victim total is 2")
	eq(sink.events[0].data["from"], GameEvent.MANA_STEAL, "from steal")
	eq(sink.events[1].seat, 0, "the gain comes second, on the thief")
	eq(sink.events[1].data["amount"], 3, "the gain is 3")
	eq(sink.events[1].data["from"], GameEvent.MANA_STEAL, "from steal")


func test_steal_takes_only_what_the_victim_holds() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[1].set_mana(Gem.GREEN, 5)
	eq(Economy.steal(st, 0, Gem.GREEN, 6, sink), 5, "6 asked, 5 held, 5 taken")
	eq(st.seats[1].mana_of(Gem.GREEN), 0, "the victim is empty")
	eq(st.seats[0].mana_of(Gem.GREEN), 5, "the thief has 5")


func test_steal_from_an_empty_colour_takes_nothing_and_emits_nothing() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	eq(Economy.steal(st, 0, Gem.GREEN, 3, sink), 0, "nothing to take")
	eq(sink.count(), 0, "no events")
	eq(st.seats[0].mana_of(Gem.GREEN), 0, "the thief has nothing")


func test_steal_over_the_thiefs_cap_loses_the_extra_but_the_victim_still_pays_it() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[0].set_mana(Gem.GREEN, 19)
	st.seats[1].set_mana(Gem.GREEN, 5)
	var taken: int = Economy.steal(st, 0, Gem.GREEN, 3, sink)
	eq(taken, 3, "3 leave the victim")
	eq(st.seats[1].mana_of(Gem.GREEN), 2, "the victim has 2")
	eq(st.seats[0].mana_of(Gem.GREEN), 20, "the thief stops at 20")
	eq(sink.events[1].data["amount"], 1, "the thief keeps 1")
	eq(sink.events[1].data["lost"], 2, "the thief loses 2")


# --- E18: second player ------------------------------------------------------------------

func test_e18_the_second_player_gets_4_in_each_affinity_colour() -> void:
	var st: DuelState = _state()
	var sink: EventSink = EventSink.new()
	st.seats[1].affinity = PackedInt32Array([Gem.BLUE, Gem.YELLOW])
	Economy.start_mana(st, 1, sink)
	eq(st.seats[1].mana.duplicate(), PackedInt32Array([0, 4, 0, 4]), "4 blue and 4 yellow, nothing else")
	eq(st.seats[0].mana.duplicate(), PackedInt32Array([0, 0, 0, 0]), "the first player gets none")
	eq(sink.count(), 2, "one mana event per affinity colour")
	eq(sink.events[0].seat, 1, "the events are for the second player")
	eq(sink.events[0].data["amount"], 4, "4 each")
	eq(sink.events[0].data["from"], GameEvent.MANA_GAIN, "from gain")
