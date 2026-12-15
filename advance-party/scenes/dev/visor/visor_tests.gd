# Runs test_visor.gd. Same rules and output as tests/run_core.gd, for the visor, which needs the
# Game and EventBus autoloads and nodes in the tree.
#
#   Godot --headless --path advance-party -s res://scenes/dev/visor/visor_tests.gd [-- --verbose]
extends SceneTree

const TESTS: String = "res://scenes/dev/visor/test_visor.gd"
const ERROR_TRAP: String = "res://tests/support/error_trap.gd"

var _ran: bool = false


# The root window and the autoloads join the tree after _initialize.
func _process(_delta: float) -> bool:
	if not _ran:
		_ran = true
		_run()
	return false


func _run() -> void:
	var verbose: bool = OS.get_cmdline_user_args().has("--verbose")
	var trap: Logger = (load(ERROR_TRAP) as GDScript).new()
	OS.add_logger(trap)
	var script: GDScript = load(TESTS) as GDScript
	var load_errors: Array[String] = trap.take()
	if script == null or not script.can_instantiate() or not load_errors.is_empty():
		print("FAIL  %s: %s" % [TESTS, load_errors[0] if not load_errors.is_empty() else "script did not load"])
		print("TEST RESULT: FAIL (1)")
		OS.remove_logger(trap)
		quit(1)
		return
	var inst: Object = script.new()
	inst.set(&"tree", self)
	var checks: int = 0
	var failures: int = 0
	var pend: int = 0
	var t0: int = Time.get_ticks_msec()
	for m: Dictionary in script.get_script_method_list():
		var mname: String = m["name"]
		if not mname.begins_with("test_"):
			continue
		var c0: int = inst.get(&"checks")
		var f0: int = inst.get(&"failures")
		var p0: int = inst.get(&"pendings")
		var fm0: int = (inst.get(&"fail_msgs") as Array).size()
		var pm0: int = (inst.get(&"pend_msgs") as Array).size()
		trap.take()
		inst.call(&"take_expected_errors")
		inst.call(mname)
		inst.call(&"tear_down")
		var errs: Array[String] = trap.take()
		var made: int = int(inst.get(&"checks")) - c0
		var failed: int = int(inst.get(&"failures")) - f0
		var pended: int = int(inst.get(&"pendings")) - p0
		var fail_msgs: Array = inst.get(&"fail_msgs")
		for i: int in range(fm0, fail_msgs.size()):
			print("FAIL  %s: %s" % [mname, fail_msgs[i]])
		if not errs.is_empty():
			print("FAIL  %s: error: %s" % [mname, errs[0]])
			failed += 1
		elif made == 0 and pended == 0:
			print("FAIL  %s: no checks ran" % mname)
			failed += 1
		var pend_msgs: Array = inst.get(&"pend_msgs")
		for i: int in range(pm0, pend_msgs.size()):
			print("PEND  %s: %s" % [mname, pend_msgs[i]])
		if verbose and failed == 0 and pended == 0:
			print("ok    %s" % mname)
		checks += made
		failures += failed
		pend += pended
	OS.remove_logger(trap)
	print("visor: %d ms" % (Time.get_ticks_msec() - t0))
	print("%d checks, %d failures, %d pending" % [checks, failures, pend])
	if failures == 0:
		print("TEST RESULT: PASS")
		quit(0)
	else:
		print("TEST RESULT: FAIL (%d)" % failures)
		quit(1)
