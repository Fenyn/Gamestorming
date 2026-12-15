extends "res://tests/support/test_case.gd"
## Task G4b: Riders (E13, E13a). Mana arrays are [red, blue, green, yellow].


# --- E13: per_held rounds down, after paying ------------------------------------------------------

func test_e13_per_held_gives_nothing_at_9_green_with_per_10() -> void:
	var out: Dictionary = Riders.resolve(_wall(), _ctx([0, 0, 9, 0], 0))
	eq(int(out.get("extra_cells", 0)), 0, "9 green held is under one lot of 10, so no extra Stone")


func test_e13_per_held_gives_one_at_10_green_with_per_10() -> void:
	var out: Dictionary = Riders.resolve(_wall(), _ctx([0, 0, 10, 0], 0))
	eq(out["extra_cells"], 1, "10 green held is exactly one lot of 10")


func test_e13_per_held_rounds_down_at_19_green() -> void:
	var out: Dictionary = Riders.resolve(_wall(), _ctx([0, 0, 19, 0], 0))
	eq(out["extra_cells"], 1, "19 green held is one lot of 10 and 9 left over, so +1")


func test_e13_per_held_gives_two_at_20_green() -> void:
	var out: Dictionary = Riders.resolve(_wall(), _ctx([0, 0, 20, 0], 0))
	eq(out["extra_cells"], 2, "20 green held is two lots of 10")


func test_e13_per_held_reads_the_riders_own_colour() -> void:
	var out: Dictionary = Riders.resolve(_wall(), _ctx([30, 30, 9, 30], 0))
	eq(int(out.get("extra_cells", 0)), 0, "30 of every other colour does not count toward a green rider")


func test_per_held_multiplies_each_lot_by_its_amount() -> void:
	var step: Dictionary = {"verb": "guard", "target": "self", "amount": 8,
		"riders": [{"kind": "per_held", "colour": "yellow", "per": 5, "adds": "amount", "amount": 2}]}
	eq(Riders.resolve(step, _ctx([0, 0, 0, 14], 0))["amount"], 12, "14 yellow is two lots of 5 at +2 each, on top of 8")
	eq(Riders.resolve(step, _ctx([0, 0, 0, 15], 0))["amount"], 14, "15 yellow is three lots of 5 at +2 each, on top of 8")
	eq(Riders.resolve(step, _ctx([0, 0, 0, 4], 0))["amount"], 8, "4 yellow is under one lot, so Guard stays 8")


func test_per_held_with_per_1_gives_one_lot_per_mana() -> void:
	var step: Dictionary = {"verb": "strike", "target": "enemy", "amount": 4,
		"riders": [{"kind": "per_held", "colour": "red", "per": 1, "adds": "amount", "amount": 1}]}
	eq(Riders.resolve(step, _ctx([7, 0, 0, 0], 0))["amount"], 11, "per 1 gives +1 for every red held: 4 + 7")


func test_per_held_adds_to_turns_when_the_rider_names_turns() -> void:
	var step: Dictionary = {"verb": "convert", "board": "enemy", "area": {"kind": "pattern"}, "to": "lock", "turns": 2,
		"riders": [{"kind": "per_held", "colour": "green", "per": 8, "adds": "turns", "amount": 1}]}
	eq(Riders.resolve(step, _ctx([0, 0, 16, 0], 0))["turns"], 4, "16 green is two lots of 8, so Lock 2 lasts 4")


func test_per_held_adds_to_an_extra_cells_already_on_the_step() -> void:
	var step: Dictionary = _wall()
	step["extra_cells"] = 1
	eq(Riders.resolve(step, _ctx([0, 0, 20, 0], 0))["extra_cells"], 3, "1 extra cell already there plus 2 from the rider")


func test_two_riders_on_one_field_both_add() -> void:
	var step: Dictionary = {"verb": "strike", "target": "enemy", "amount": 4, "riders": [
		{"kind": "per_held", "colour": "red", "per": 8, "adds": "amount", "amount": 1},
		{"kind": "per_held", "colour": "yellow", "per": 5, "adds": "amount", "amount": 1}]}
	eq(Riders.resolve(step, _ctx([16, 0, 0, 10], 0))["amount"], 8, "4 + 2 from red + 2 from yellow")


# --- Hold ---------------------------------------------------------------------------------------------

func test_e13_hold_is_met_at_exactly_15_green() -> void:
	var out: Dictionary = Riders.resolve(_hold_step(), _ctx([0, 0, 15, 0], 0))
	check(not out.has("skip"), "15 green meets Hold 15 green, so the step is not skipped")


func test_e13_hold_is_not_met_at_14_green() -> void:
	var out: Dictionary = Riders.resolve(_hold_step(), _ctx([0, 0, 14, 0], 0))
	eq(out.get("skip", false), true, "14 green is one short of Hold 15 green, so the step is skipped")


func test_hold_is_met_well_over_the_amount() -> void:
	check(Riders.hold_met({"kind": "hold", "colour": "green", "amount": 15}, PackedInt32Array([0, 0, 30, 0])), "30 green meets Hold 15 green")


func test_hold_counts_only_its_own_colour() -> void:
	check(not Riders.hold_met({"kind": "hold", "colour": "yellow", "amount": 15}, PackedInt32Array([20, 20, 20, 14])),
		"20 of every other colour does not meet Hold 15 yellow when yellow is 14")
	check(Riders.hold_met({"kind": "hold", "colour": "yellow", "amount": 15}, PackedInt32Array([0, 0, 0, 15])),
		"15 yellow meets Hold 15 yellow")


func test_hold_failure_keeps_the_rest_of_the_step() -> void:
	var out: Dictionary = Riders.resolve(_hold_step(), _ctx([0, 0, 3, 0], 0))
	eq(out["verb"], "extra_turn", "a skipped step still carries its verb")
	eq(out["target"], "self", "a skipped step still carries its target")


# --- each ----------------------------------------------------------------------------------------------

func test_each_with_count_0_adds_nothing() -> void:
	var out: Dictionary = Riders.resolve(_rubble_strike(), _ctx([0, 0, 0, 0], 0))
	eq(out["amount"], 0, "no Stone shattered, so Strike 3 each gives 0")


func test_each_with_count_1_adds_one_lot() -> void:
	var out: Dictionary = Riders.resolve(_rubble_strike(), _ctx([0, 0, 0, 0], 1))
	eq(out["amount"], 3, "one Stone shattered gives Strike 3")


func test_each_with_count_3_multiplies_by_the_count() -> void:
	var out: Dictionary = Riders.resolve(_rubble_strike(), _ctx([0, 0, 0, 0], 3))
	eq(out["amount"], 9, "three Stones shattered give Strike 9")


# --- the result ------------------------------------------------------------------------------------------

func test_resolve_removes_the_riders_list() -> void:
	var out: Dictionary = Riders.resolve(_wall(), _ctx([0, 0, 10, 0], 0))
	check(not out.has("riders"), "the verb is handed a step with its riders already applied and removed")


func test_resolve_leaves_the_class_steps_unchanged() -> void:
	var step: Dictionary = _wall()
	Riders.resolve(step, _ctx([0, 0, 20, 0], 0))
	check(step.has("riders"), "the shared class step still holds its riders list")
	check(not step.has("extra_cells"), "the shared class step gets no extra_cells written into it")


func test_resolve_of_a_step_with_no_riders_is_an_equal_copy() -> void:
	var step: Dictionary = {"verb": "strike", "target": "enemy", "amount": 4}
	var out: Dictionary = Riders.resolve(step, _ctx([5, 5, 5, 5], 2))
	eq(out, step, "a step with no riders comes back equal")
	out["amount"] = 99
	eq(step["amount"], 4, "and the copy is separate from the original")


func _ctx(mana: Array, count: int) -> ResolveCtx:
	var c: ResolveCtx = ResolveCtx.new()
	c.mana = PackedInt32Array(mana)
	c.count = count
	return c


func _wall() -> Dictionary:
	return {"verb": "convert", "board": "enemy", "area": {"kind": "pattern"}, "to": "stone",
		"riders": [{"kind": "per_held", "colour": "green", "per": 10, "adds": "cells", "amount": 1}]}


func _hold_step() -> Dictionary:
	return {"verb": "extra_turn", "target": "self", "riders": [{"kind": "hold", "colour": "green", "amount": 15}]}


func _rubble_strike() -> Dictionary:
	return {"verb": "strike", "target": "enemy", "amount": 0, "riders": [{"kind": "each", "adds": "amount", "amount": 3}]}
