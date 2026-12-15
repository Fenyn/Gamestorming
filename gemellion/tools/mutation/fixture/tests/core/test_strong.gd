extends "res://tests/support/test_case.gd"

const Calc: GDScript = preload("res://core/calc.gd")


func test_tier_edges() -> void:
	eq(Calc.tier(0), 0, "tier 0")
	eq(Calc.tier(9), 0, "tier 9")
	eq(Calc.tier(10), 1, "tier 10")
	eq(Calc.tier(11), 1, "tier 11")
	eq(Calc.tier(49), 1, "tier 49")
	eq(Calc.tier(50), 2, "tier 50")
	eq(Calc.tier(99), 2, "tier 99")
	eq(Calc.tier(100), 3, "tier 100")
	eq(Calc.tier(101), 3, "tier 101")


func test_capped_sum() -> void:
	eq(Calc.capped_sum(2, 3, 10), 5, "under cap")
	eq(Calc.capped_sum(5, 5, 10), 10, "at cap")
	eq(Calc.capped_sum(6, 7, 10), 10, "over cap")
	eq(Calc.capped_sum(0, 0, 10), 0, "zero")


func test_can_cast() -> void:
	check(Calc.can_cast(3, 3, false), "exact mana casts")
	check(Calc.can_cast(4, 3, false), "spare mana casts")
	check(not Calc.can_cast(2, 3, false), "short mana fails")
	check(not Calc.can_cast(5, 3, true), "silenced fails")
	check(not Calc.can_cast(2, 3, true), "both fail")


func test_damage_after_armor() -> void:
	eq(Calc.damage_after_armor(10, 2), 8, "plain hit")
	eq(Calc.damage_after_armor(5, 3), 2, "two left counts")
	eq(Calc.damage_after_armor(4, 3), 0, "one left does nothing")
	eq(Calc.damage_after_armor(3, 3), 0, "none left does nothing")
	eq(Calc.damage_after_armor(1, 5), 0, "negative does nothing")
	eq(Calc.damage_after_armor(7, 0), 7, "no armor")


func test_count_to() -> void:
	eq(Calc.count_to(0), 0, "count to zero")
	eq(Calc.count_to(1), 1, "count to one")
	eq(Calc.count_to(5), 5, "count to five")


func test_label() -> void:
	eq(Calc.label(3), "Lv3", "label")
	eq(Calc.label(0), "Lv0", "label zero")
