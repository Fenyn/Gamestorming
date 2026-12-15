extends "res://tests/support/test_case.gd"
## The runner's error expectation. The failing directions are proved by hand with throwaway files.


func test_expected_error_with_matching_text_passes() -> void:
	expect_errors(1, "boom")
	push_error("boom x")
	check(true, "the declared error was raised")


func test_expected_errors_add_up_across_calls() -> void:
	expect_errors(1, "first")
	expect_errors(2, "second")
	push_error("first one")
	push_error("second one")
	push_error("second two")
	check(true, "three declared errors were raised")


func test_expected_errors_without_text_accept_any_text() -> void:
	expect_errors(2)
	push_error("anything")
	push_error("else")
	check(true, "two declared errors were raised")


func test_eq_fails_on_different_types_with_equal_looking_values() -> void:
	var probe: RefCounted = (load("res://tests/support/test_case.gd") as GDScript).new()
	probe.eq(3, 3.0, "int against float")
	probe.eq([1, 2], [1, 3], "arrays that differ")
	probe.eq({"a": 1}, {"a": 2}, "dictionaries that differ")
	eq(probe.failures, 3, "eq should fail on int against float, on differing arrays and on differing dictionaries")
	eq(probe.checks, 3, "each eq call is one check")
