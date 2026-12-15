extends RefCounted

var checks: int = 0
var failures: int = 0
var pendings: int = 0
var fail_msgs: Array[String] = []
var pend_msgs: Array[String] = []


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
