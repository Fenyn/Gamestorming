extends "res://tests/support/test_case.gd"
## Task G8: the simulation report and the match facts. Gates are design section 9; every expected
## value below is worked by hand from it. A hand-built match is `SimMatch.blank` with the fields
## a test cares about set.

const SimReport: GDScript = preload("res://tests/sim/sim_report.gd")
const SimMatch: GDScript = preload("res://tests/sim/sim_match.gd")


func _ids() -> Array[StringName]:
	return [&"mason", &"fencer"]


func _kinds() -> Array[String]:
	return ["random", "random"]


func _duel(first: int, winner: int, t0: int, t1: int) -> Dictionary:
	var m: Dictionary = SimMatch.blank(1, _ids(), _kinds())
	m["first"] = first
	m["winner"] = winner
	m["reason"] = "hp"
	m["turns_by_seat"] = [t0, t1]
	m["turns"] = t0 + t1
	return m


func _verdict(r: Variant, key: String) -> String:
	for line: String in r.lines():
		if line.begins_with("GATE ") and line.contains(key):
			return line.substr(5, 4)
	return "missing"


func _near(got: float, want: float, msg: String) -> void:
	check(absf(got - want) <= 0.0005, "%s (got %.4f, want %.4f)" % [msg, got, want])


func _wilson_row(k: int, n: int, low: float, high: float) -> void:
	var w: Array[float] = SimReport.wilson(k, n)
	_near(w[0], low, "Wilson low for %d of %d" % [k, n])
	_near(w[1], high, "Wilson high for %d of %d" % [k, n])


# --- Wilson interval, percentiles --------------------------------------------------------------

## Bug: the interval formula drops the z-squared terms and gives a normal interval, which for 0 of
## 10 would run below 0.
func test_wilson_zero_of_ten_starts_at_zero() -> void:
	_wilson_row(0, 10, 0.0, 0.2775)


func test_wilson_five_of_ten_is_centred() -> void:
	_wilson_row(5, 10, 0.2366, 0.7634)


func test_wilson_ten_of_ten_ends_at_one() -> void:
	_wilson_row(10, 10, 0.7225, 1.0)


func test_wilson_fifty_of_a_hundred() -> void:
	_wilson_row(50, 100, 0.4038, 0.5962)


## Bug: percentiles taken from the list in input order, or an off-by-one rank.
func test_percentile_uses_nearest_rank_on_the_sorted_list() -> void:
	var twenty: Array[int] = [20, 3, 1, 2, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19]
	eq(SimReport.percentile(twenty, 5), 1, "5th percentile of 1..20 is rank 1")
	eq(SimReport.percentile(twenty, 95), 19, "95th percentile of 1..20 is rank 19, not 20")
	var four: Array[int] = [30, 20, 20, 20]
	eq(SimReport.percentile(four, 95), 30, "rank 4 of 4 is the 30")


func test_median_of_an_even_list_is_the_mean_of_the_middle_two() -> void:
	var ten: Array[int] = [100, 10, 20, 30, 40, 50, 60, 70, 80, 90]
	eq(SimReport.median(ten), 55.0, "50 and 60 average to 55")


func test_median_of_an_odd_list_is_the_middle_value() -> void:
	var five: Array[int] = [3, 1, 2, 5, 4]
	eq(SimReport.median(five), 3.0, "the middle of 1..5 is 3")


# --- Gates at the edge and one past it ---------------------------------------------------------

## Bug: the length gate reads total turns instead of turns per player, or is off by one at an edge.
func test_length_gate_passes_at_20_and_30_and_fails_beside_them() -> void:
	var at_low: Variant = SimReport.new()
	at_low.add(_duel(0, 0, 20, 20))
	eq(_verdict(at_low, "duel length"), "PASS", "mean 20 turns per player passes")
	var below: Variant = SimReport.new()
	below.add(_duel(0, 0, 20, 19))
	eq(_verdict(below, "duel length"), "FAIL", "mean 19.5 fails")
	var at_high: Variant = SimReport.new()
	at_high.add(_duel(0, 0, 30, 30))
	eq(_verdict(at_high, "duel length"), "PASS", "mean 30 passes")
	var above: Variant = SimReport.new()
	above.add(_duel(0, 0, 30, 31))
	eq(_verdict(above, "duel length"), "FAIL", "mean 30.5 fails")


func _first_report(first_wins: int, total: int) -> Variant:
	var r: Variant = SimReport.new()
	for i: int in range(total):
		r.add(_duel(0, 0 if i < first_wins else 1, 25, 25))
	return r


## Bug: a closed edge becomes open, or the rate counts the wrong seat.
func test_first_player_gate_passes_at_45_and_55_and_fails_beside_them() -> void:
	eq(_verdict(_first_report(11, 20), "first player"), "PASS", "11 of 20 is 55%")
	eq(_verdict(_first_report(12, 20), "first player"), "FAIL", "12 of 20 is 60%")
	eq(_verdict(_first_report(9, 20), "first player"), "PASS", "9 of 20 is 45%")
	eq(_verdict(_first_report(8, 20), "first player"), "FAIL", "8 of 20 is 40%")


## Mason always in seat 0 and Fencer in seat 1, so Fencer wins every duel Mason loses.
func _class_report(mason_wins: int, fencer_wins: int, draws: int) -> Variant:
	var r: Variant = SimReport.new()
	for i: int in range(mason_wins):
		r.add(_duel(0, 0, 25, 25))
	for i: int in range(fencer_wins):
		r.add(_duel(0, 1, 25, 25))
	for i: int in range(draws):
		r.add(_duel(0, -1, 25, 25))
	return r


## Bug: the gate checks only one class, or one edge.
func test_class_gate_passes_at_42_and_58_and_fails_beside_them() -> void:
	eq(_verdict(_class_report(58, 42, 0), "every class"), "PASS", "58% and 42% both pass")
	eq(_verdict(_class_report(59, 41, 0), "every class"), "FAIL", "Mason at 59% fails")
	eq(_verdict(_class_report(41, 59, 0), "every class"), "FAIL", "Mason at 41% fails")


## Bug: a draw counted as a loss drags both classes under 42%.
func test_class_win_rate_leaves_draws_out() -> void:
	eq(_verdict(_class_report(1, 1, 8), "every class"), "PASS", "1 win each in 2 decided duels is 50%, not 10%")


func _cast_report(casts_0: int, casts_1: int) -> Variant:
	var r: Variant = SimReport.new()
	var m: Dictionary = _duel(0, 0, 50, 50)
	m["casts"] = [casts_0, casts_1]
	r.add(m)
	return r


## Bug: the cast share uses duels instead of turns, or rounds up.
func test_cast_gate_passes_at_30_percent_and_fails_one_cast_below() -> void:
	eq(_verdict(_cast_report(15, 15), "a skill is cast"), "PASS", "30 casts in 100 turns is 30%")
	eq(_verdict(_cast_report(15, 14), "a skill is cast"), "FAIL", "29 casts in 100 turns is 29%")


func _share_report(skill: int, passive: int) -> Variant:
	var r: Variant = SimReport.new()
	var m: Dictionary = _duel(0, 0, 25, 25)
	m["changes"] = [{"skill": skill, "passive": passive, "other": 0}, {"skill": 0, "passive": 0, "other": 0}]
	r.add(m)
	return r


## Bug: passive changes counted as skill changes, or the 70% edge open.
func test_skill_share_gate_passes_at_70_percent_and_fails_one_cell_below() -> void:
	eq(_verdict(_share_report(70, 30), "enemy-board"), "PASS", "70 of 100 cells from skills passes")
	eq(_verdict(_share_report(69, 31), "enemy-board"), "FAIL", "69 of 100 fails")


## Bug: the long-duel gate looks at total turns, or flags 80 itself.
func test_long_duel_gate_passes_at_80_turns_and_fails_at_81() -> void:
	var at_edge: Variant = SimReport.new()
	at_edge.add(_duel(0, 0, 80, 80))
	eq(_verdict(at_edge, "no duel passes"), "PASS", "80 turns for a player is allowed")
	var past: Variant = SimReport.new()
	past.add(_duel(0, 0, 81, 80))
	eq(_verdict(past, "no duel passes"), "FAIL", "81 turns for one player fails")
	var seen: Array[String] = []
	for line: String in past.lines():
		if line.begins_with("duels over 80"):
			seen.append(line)
	eq(seen, ["duels over 80 turns for a player: 1: seeds 1 (81 turns)"] as Array[String], "the long duel is listed with its seed")


## Bug: a stuck duel passes because its numbers look fine.
func test_stuck_gate_fails_on_a_turn_limit_and_on_an_error() -> void:
	var limit: Variant = SimReport.new()
	var m: Dictionary = _duel(0, -1, 40, 40)
	m["reason"] = "turn_limit"
	limit.add(m)
	eq(_verdict(limit, "no duel passes"), "FAIL", "a duel at the turn limit fails the gate")
	var broke: Variant = SimReport.new()
	var e: Dictionary = _duel(0, 0, 40, 40)
	e["error"] = "no end after 400 commands"
	broke.add(e)
	eq(_verdict(broke, "no duel passes"), "FAIL", "an errored duel fails the gate")


## Bug: the partial facts of a failed duel skew the numbers.
func test_errored_duel_is_left_out_of_the_length_numbers() -> void:
	var r: Variant = SimReport.new()
	var bad: Dictionary = _duel(0, 0, 100, 100)
	bad["error"] = "no end after 400 commands"
	r.add(bad)
	r.add(_duel(0, 0, 25, 25))
	eq(_verdict(r, "duel length"), "PASS", "only the 25-turn duel is measured")


# --- Merging -----------------------------------------------------------------------------------

func _four_duels() -> Array[Dictionary]:
	var a: Dictionary = _duel(0, 0, 22, 21)
	a["casts"] = [9, 7]
	a["slot_casts"] = [[5, 2, 1, 1], [3, 2, 1, 1]]
	a["damage"] = [{"skull": 12, "strike": 3, "blast": 0}, {"skull": 8, "strike": 0, "blast": 6}]
	a["changes"] = [{"skill": 6, "passive": 2, "other": 0}, {"skill": 4, "passive": 0, "other": 1}]
	var b: Dictionary = _duel(1, 1, 31, 30)
	b["classes"] = ["fencer", "mason"]
	b["extras"] = [2, 1]
	b["surges"] = [1, 3]
	var c: Dictionary = _duel(0, -1, 90, 90)
	c["reason"] = "turn_limit"
	c["seed"] = 7
	var d: Dictionary = _duel(1, 0, 10, 10)
	d["seed"] = 9
	d["error"] = "an offered option was refused"
	return [a, b, c, d]


## Bug: absorb drops a counter or a seed list, so a sharded run differs from the whole run.
func test_absorbing_two_halves_equals_adding_the_whole() -> void:
	var duels: Array[Dictionary] = _four_duels()
	var whole: Variant = SimReport.new()
	for m: Dictionary in duels:
		whole.add(m)
	var left: Variant = SimReport.new()
	left.add(duels[0])
	left.add(duels[2])
	var right: Variant = SimReport.new()
	right.add(duels[1])
	right.add(duels[3])
	var merged: Variant = SimReport.new()
	eq(merged.absorb(right.to_state()), "", "the right half is accepted")
	eq(merged.absorb(left.to_state()), "", "the left half is accepted")
	eq(merged.to_state(), whole.to_state(), "merged state equals the whole run's state")
	eq(merged.lines(), whole.lines(), "merged report lines equal the whole run's lines")


## Bug: floats from a JSON file make the merged counts differ from the in-memory ones.
func test_absorbing_a_state_read_back_from_json_text_equals_adding_the_whole() -> void:
	var duels: Array[Dictionary] = _four_duels()
	var whole: Variant = SimReport.new()
	var half: Variant = SimReport.new()
	for i: int in range(duels.size()):
		whole.add(duels[i])
		if i % 2 == 0:
			half.add(duels[i])
	var other: Variant = SimReport.new()
	other.add(duels[1])
	other.add(duels[3])
	var merged: Variant = SimReport.new()
	var first: Dictionary = JSON.parse_string(JSON.stringify(half.to_state()))
	var second: Dictionary = JSON.parse_string(JSON.stringify(other.to_state()))
	eq(merged.absorb(first), "", "the first shard file is accepted")
	eq(merged.absorb(second), "", "the second shard file is accepted")
	eq(merged.lines(), whole.lines(), "lines after a JSON round trip equal the whole run's lines")


## Bug: shards of different runs merge into numbers that mean nothing.
func test_absorb_refuses_a_state_from_a_different_configuration_and_changes_nothing() -> void:
	var a: Variant = SimReport.new()
	a.config = {"duels": "200", "seed": "1", "classes": "mason,fencer", "p0": "random", "p1": "random"}
	a.add(_duel(0, 0, 25, 25))
	var b: Variant = SimReport.new()
	b.config = {"duels": "200", "seed": "2", "classes": "mason,fencer", "p0": "random", "p1": "random"}
	b.add(_duel(0, 1, 25, 25))
	var before: Dictionary = a.to_state()
	var why: String = a.absorb(b.to_state())
	check(why.contains("seed"), "the refusal names the key that differs: '%s'" % why)
	eq(a.to_state(), before, "a refused state changes nothing")


## Bug: a shard file merged twice counts its duels twice.
func test_absorb_refuses_the_same_shard_twice_and_changes_nothing() -> void:
	var shard: Variant = SimReport.new()
	shard.shards = ["1/4"] as Array[String]
	shard.add(_duel(0, 0, 25, 25))
	var merged: Variant = SimReport.new()
	eq(merged.absorb(shard.to_state()), "", "the first copy is accepted")
	var before: Dictionary = merged.to_state()
	check(merged.absorb(shard.to_state()) != "", "the second copy of shard 1/4 is refused")
	eq(merged.to_state(), before, "a refused shard changes nothing")


# --- The pillar 2 tally ------------------------------------------------------------------------

func _turn_start(seat: int) -> GameEvent:
	return GameEvent.make(GameEvent.TURN_START, seat, -1, &"", 0, {"turn": 1, "run": 1, "extra": false})


func _facts() -> Dictionary:
	return SimMatch.blank(1, _ids(), _kinds())


## Bug: a passive's change counted as the skill's, or a skill's change lost.
func test_enemy_board_change_is_counted_by_skill_or_passive_cause() -> void:
	var facts: Dictionary = _facts()
	var events: Array[GameEvent] = [
		_turn_start(0),
		GameEvent.make(GameEvent.MARK_PLACED, 1, 1, &"wall", 0, {"cell": Vector2i(3, 3), "mark": &"stone", "turns": 3}),
		GameEvent.make(GameEvent.MARK_CHANGED, 1, 1, GameEvent.CAUSE_PASSIVE, 0, {"cell": Vector2i(3, 3), "mark": &"stone", "turns": 3}),
	]
	SimMatch.fold(facts, events, -1)
	eq((facts["changes"] as Array)[0], {"skill": 1, "passive": 1, "other": 0}, "seat 0 changed one cell by a skill and one by its passive")
	eq((facts["changes"] as Array)[1], {"skill": 0, "passive": 0, "other": 0}, "seat 1 changed nothing")


## Bug: a multi-cell event counted once, or a match or crack on the enemy board counted.
func test_enemy_board_tally_counts_every_cell_of_convert_shatter_and_blast_only() -> void:
	var facts: Dictionary = _facts()
	var three: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]
	var two: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 1)]
	var events: Array[GameEvent] = [
		_turn_start(1),
		GameEvent.make(GameEvent.CONVERTED, 0, 0, &"wall", 0, {"cells": three, "gem": 4}),
		GameEvent.make(GameEvent.REMOVED, 0, 0, &"rubble", 0, {"cells": two, "reason": GameEvent.REMOVED_SHATTER}),
		GameEvent.make(GameEvent.REMOVED, 0, 0, &"rubble", 1, {"cells": two, "reason": GameEvent.REMOVED_BLAST}),
		GameEvent.make(GameEvent.REMOVED, 0, 0, &"rubble", 1, {"cells": three, "reason": GameEvent.REMOVED_MATCH}),
		GameEvent.make(GameEvent.MATCHED, 0, 0, &"rubble", 1, {"cells": three, "colour": 0, "size": 3}),
		GameEvent.make(GameEvent.CRACKED, 0, 0, &"rubble", 1, {"cell": Vector2i(0, 0), "gem": 0}),
	]
	SimMatch.fold(facts, events, -1)
	eq((facts["changes"] as Array)[1], {"skill": 7, "passive": 0, "other": 0}, "3 converted + 2 shattered + 2 blasted cells; the match and the crack are not counted")


## Bug: the seat's own board counted as the enemy's, or a tick counted as a skill.
func test_enemy_board_tally_ignores_own_board_and_files_tick_changes_as_other() -> void:
	var facts: Dictionary = _facts()
	var events: Array[GameEvent] = [
		_turn_start(0),
		GameEvent.make(GameEvent.MARK_PLACED, 0, 0, &"wall", 0, {"cell": Vector2i(1, 1), "mark": &"stone", "turns": 3}),
		GameEvent.make(GameEvent.MARK_CHANGED, 1, 1, GameEvent.CAUSE_TICK, 0, {"cell": Vector2i(2, 2), "mark": &"stone", "turns": 1}),
	]
	SimMatch.fold(facts, events, -1)
	eq((facts["changes"] as Array)[0], {"skill": 0, "passive": 0, "other": 1}, "the own-board mark is ignored and the tick change on the enemy board is 'other'")


# --- Real duels --------------------------------------------------------------------------------

## Bug: the match facts lose or double-count an action, or name a winner for a drawn duel.
func test_four_random_duels_have_facts_that_add_up() -> void:
	var problems: Array[String] = []
	var played: int = 0
	for s: int in [1, 2, 3, 4]:
		var m: Dictionary = SimMatch.play(_ids(), s, _kinds())
		played += 1
		var tbs: Array = m["turns_by_seat"]
		var casts: Array = m["casts"]
		var swaps: Array = m["swaps"]
		var passes: Array = m["passes"]
		var slots: Array = m["slot_casts"]
		var winner: int = int(m["winner"])
		if str(m["error"]) != "":
			problems.append("seed %d: error %s" % [s, m["error"]])
			continue
		if int(m["turns"]) != int(tbs[0]) + int(tbs[1]):
			problems.append("seed %d: turns %d is not %d + %d" % [s, m["turns"], tbs[0], tbs[1]])
		for seat: int in range(2):
			if int(casts[seat]) + int(swaps[seat]) + int(passes[seat]) != int(tbs[seat]):
				problems.append("seed %d seat %d: %d casts + %d swaps + %d passes is not %d turns" % [s, seat, casts[seat], swaps[seat], passes[seat], tbs[seat]])
			var slot_sum: int = 0
			for n: Variant in (slots[seat] as Array):
				slot_sum += int(n)
			if slot_sum != int(casts[seat]):
				problems.append("seed %d seat %d: slot casts %d are not %d casts" % [s, seat, slot_sum, casts[seat]])
		if str(m["reason"]) == "hp":
			if winner != 0 and winner != 1:
				problems.append("seed %d: ended by HP with winner %d" % [s, winner])
			elif int((m["hp"] as Array)[1 - winner]) != 0 or int((m["hp"] as Array)[winner]) <= 0:
				problems.append("seed %d: winner %d with final HP %s" % [s, winner, m["hp"]])
		elif str(m["reason"]) == "turn_limit":
			if winner != -1:
				problems.append("seed %d: a turn-limit duel has winner %d" % [s, winner])
		else:
			problems.append("seed %d: end reason '%s'" % [s, m["reason"]])
		if int(m["first"]) != 0 and int(m["first"]) != 1:
			problems.append("seed %d: first seat %d" % [s, m["first"]])
	eq(played, 4, "four duels were played")
	eq(problems, [] as Array[String], "every duel's facts add up")
