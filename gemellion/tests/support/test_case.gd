extends RefCounted

var checks: int = 0
var failures: int = 0
var pendings: int = 0
var fail_msgs: Array[String] = []
var pend_msgs: Array[String] = []
var _expected_error_groups: Array[Dictionary] = []


func check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		fail_msgs.append(msg)


func eq(got: Variant, want: Variant, msg: String) -> void:
	checks += 1
	if typeof(got) != typeof(want) or got != want:
		failures += 1
		fail_msgs.append("%s (got %s, want %s)" % [msg, var_to_str(got), var_to_str(want)])


func pending(msg: String) -> void:
	pendings += 1
	pend_msgs.append(msg)


## Declares that the code about to run logs `count` errors (push_error), each containing
## `containing` when that is not empty. Call it before the code that raises. The runner checks
## the declaration after the test returns: a match passes as one check, any other count or text
## fails the test. Calls add up, and each call's text applies to its own errors in logged order.
func expect_errors(count: int, containing: String = "") -> void:
	_expected_error_groups.append({"count": count, "text": containing})


## Used by the runner. Returns the declared groups and clears them for the next test.
func take_expected_errors() -> Array[Dictionary]:
	var out: Array[Dictionary] = _expected_error_groups.duplicate()
	_expected_error_groups.clear()
	return out
