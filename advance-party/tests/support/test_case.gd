extends RefCounted
## Base class of every test file. A test is a method named test_*; it makes checks with check, eq
## and near, or marks itself pending. The runner fails a test that makes no check, raises a script
## error, or logs an error it did not declare with expect_errors.

var checks: int = 0
var failures: int = 0
var pendings: int = 0
var fail_msgs: Array[String] = []
var pend_msgs: Array[String] = []
var _expected: Array[Dictionary] = []


func check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		fail_msgs.append(msg)


## Equal values of the same type. String and StringName count as one type; int and float do not.
func eq(got: Variant, want: Variant, msg: String) -> void:
	checks += 1
	if not _same_type(got, want) or got != want:
		failures += 1
		fail_msgs.append("%s (got %s, want %s)" % [msg, var_to_str(got), var_to_str(want)])


## A float within `tol` of `want`.
func near(got: float, want: float, tol: float, msg: String) -> void:
	checks += 1
	if absf(got - want) > tol:
		failures += 1
		fail_msgs.append("%s (got %.9f, want %.9f within %s)" % [msg, got, want, tol])


func pending(msg: String) -> void:
	pendings += 1
	pend_msgs.append(msg)


## True, and the test is marked pending, when any of `modules` (core class names such as BeltNet)
## still has READY false. A golden test starts with `if needs([...]): return`, so it turns on by
## itself when the module owner sets READY to true. The runner flag --ignore-ready runs it anyway,
## so an owner can see the goldens fail or pass before flipping READY.
func needs(modules: Array) -> bool:
	if OS.get_cmdline_user_args().has("--ignore-ready"):
		return false
	var missing: Array[String] = []
	for m: Variant in modules:
		var s: GDScript = m
		if not bool(s.get_script_constant_map().get("READY", true)):
			missing.append(s.resource_path.get_file().get_basename())
	if missing.is_empty():
		return false
	pending("needs " + ", ".join(missing))
	return true


## Declares that the code about to run logs `count` errors, each containing `containing` when that
## is not empty. The runner checks the declaration after the test returns, as one check.
func expect_errors(count: int, containing: String = "") -> void:
	_expected.append({"count": count, "text": containing})


## Used by the runner: the declared groups, cleared for the next test.
func take_expected_errors() -> Array[Dictionary]:
	var out: Array[Dictionary] = _expected.duplicate()
	_expected.clear()
	return out


static func _same_type(a: Variant, b: Variant) -> bool:
	var ta: int = typeof(a)
	var tb: int = typeof(b)
	if ta == tb:
		return true
	var text: Array[int] = [TYPE_STRING, TYPE_STRING_NAME]
	return text.has(ta) and text.has(tb)
