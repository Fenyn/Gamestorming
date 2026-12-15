extends "res://tests/support/test_case.gd"

const Calc: GDScript = preload("res://core/calc.gd")


func test_is_lethal_easy_side() -> void:
	check(Calc.is_lethal(10, 20), "big hit kills")
	check(not Calc.is_lethal(10, 1), "small hit does not")
