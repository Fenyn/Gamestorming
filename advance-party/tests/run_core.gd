extends SceneTree
## Headless test runner for core/. Finds tests/<suite>/test_*.gd for the suites below and runs every
## test_* method. Flags after "--": --suite=<name> runs one suite, --only=<name> runs
## test_<name>.gd wherever it is, --verbose also prints passing tests, --ignore-ready runs golden
## tests whose modules still have READY false (they fail against stubs; owners use it while
## building).
## Prints FAIL and PEND lines, a line per suite, then "N checks, M failures, P pending" and
## "TEST RESULT: PASS" or "TEST RESULT: FAIL (n)", and exits 0 or 1. A test fails when a check
## fails, when it makes no check and is not pending, or when it logs an error it did not declare.

const ROOT: String = "res://tests/"
const SUITES: Array[String] = ["unit", "integration", "sim"]


func _init() -> void:
	var suite: String = ""
	var only: String = ""
	var verbose: bool = false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--suite="):
			suite = arg.trim_prefix("--suite=")
			if not SUITES.has(suite):
				printerr("unknown suite: " + suite)
				quit(1)
				return
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
		elif arg == "--verbose":
			verbose = true
		elif arg == "--ignore-ready":
			pass
		else:
			printerr("unknown flag: " + arg)
			quit(1)
			return

	var files: Array[Dictionary] = _collect(suite, only)
	if files.is_empty():
		printerr("no test file matches --only=" + only if only != "" else "no test files found")
		quit(1)
		return

	var trap: Logger = (load("res://tests/support/error_trap.gd") as GDScript).new()
	OS.add_logger(trap)
	var totals: Dictionary = {}
	for f: Dictionary in files:
		var s: String = f["suite"]
		if not totals.has(s):
			totals[s] = {"checks": 0, "failures": 0, "pending": 0, "ms": 0}
		var t0: int = Time.get_ticks_msec()
		_run_file(f, totals[s], trap, verbose)
		totals[s]["ms"] += Time.get_ticks_msec() - t0
	OS.remove_logger(trap)

	var checks: int = 0
	var failures: int = 0
	var pend: int = 0
	for s: String in SUITES:
		if not totals.has(s):
			continue
		var t: Dictionary = totals[s]
		print("%s: %d checks, %d failures, %d pending, %d ms" % [s, t["checks"], t["failures"], t["pending"], t["ms"]])
		checks += int(t["checks"])
		failures += int(t["failures"])
		pend += int(t["pending"])
	print("%d checks, %d failures, %d pending" % [checks, failures, pend])
	if failures == 0:
		print("TEST RESULT: PASS")
		quit(0)
	else:
		print("TEST RESULT: FAIL (%d)" % failures)
		quit(1)


func _collect(suite: String, only: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s: String in SUITES:
		if suite != "" and s != suite:
			continue
		if not DirAccess.dir_exists_absolute(ROOT + s):
			continue
		var names: Array[String] = []
		for f: String in DirAccess.get_files_at(ROOT + s):
			if f.begins_with("test_") and f.ends_with(".gd"):
				names.append(f)
		names.sort()
		for f: String in names:
			if only == "" or f == "test_%s.gd" % only:
				out.append({"suite": s, "file": f})
	return out


func _run_file(f: Dictionary, tot: Dictionary, trap: Logger, verbose: bool) -> void:
	var label: String = "%s/%s" % [f["suite"], f["file"]]
	trap.take()
	var script: GDScript = load(ROOT + f["suite"] + "/" + f["file"]) as GDScript
	var load_errors: Array[String] = trap.take()
	if script == null or not script.can_instantiate() or not load_errors.is_empty():
		var why: String = load_errors[0] if not load_errors.is_empty() else "script did not load"
		print("FAIL  %s: %s" % [label, why])
		tot["failures"] += 1
		return
	var inst: Object = script.new()
	var init_errors: Array[String] = trap.take()
	if not init_errors.is_empty():
		print("FAIL  %s: %s" % [label, init_errors[0]])
		tot["failures"] += 1
		return
	var methods: Array[String] = []
	for m: Dictionary in script.get_script_method_list():
		var mname: String = m["name"]
		if mname.begins_with("test_") and not methods.has(mname):
			methods.append(mname)
	for mname: String in methods:
		_run_test(inst, label, mname, tot, trap, verbose)


func _run_test(inst: Object, label: String, mname: String, tot: Dictionary, trap: Logger, verbose: bool) -> void:
	var c0: int = inst.get("checks")
	var f0: int = inst.get("failures")
	var p0: int = inst.get("pendings")
	var fm0: int = (inst.get("fail_msgs") as Array).size()
	var pm0: int = (inst.get("pend_msgs") as Array).size()
	trap.take()
	inst.call("take_expected_errors")
	inst.call(mname)
	var errs: Array[String] = trap.take()
	var groups: Array[Dictionary] = inst.call("take_expected_errors")
	var extra_fail: Array[String] = []
	if not groups.is_empty():
		inst.set("checks", int(inst.get("checks")) + 1)
		var mismatch: String = _error_mismatch(groups, errs)
		if mismatch != "":
			extra_fail.append(mismatch)
		errs = []
	var made: int = int(inst.get("checks")) - c0
	var failed: int = int(inst.get("failures")) - f0 + extra_fail.size()
	var pended: int = int(inst.get("pendings")) - p0
	if not errs.is_empty():
		extra_fail.append("error: " + errs[0])
		failed += 1
	elif made == 0 and pended == 0:
		extra_fail.append("no checks ran")
		failed += 1
	tot["checks"] += made
	tot["failures"] += failed
	tot["pending"] += pended
	var fail_msgs: Array = inst.get("fail_msgs")
	for i: int in range(fm0, fail_msgs.size()):
		print("FAIL  %s::%s: %s" % [label, mname, fail_msgs[i]])
	for m: String in extra_fail:
		print("FAIL  %s::%s: %s" % [label, mname, m])
	var pend_msgs: Array = inst.get("pend_msgs")
	for i: int in range(pm0, pend_msgs.size()):
		print("PEND  %s::%s: %s" % [label, mname, pend_msgs[i]])
	if verbose and failed == 0 and pended == 0:
		print("ok    %s::%s" % [label, mname])


## "" when the logged errors match the declared groups in order, otherwise what differs.
func _error_mismatch(groups: Array[Dictionary], errs: Array[String]) -> String:
	var want: int = 0
	for g: Dictionary in groups:
		want += int(g["count"])
	var first: String = "none" if errs.is_empty() else "\"%s\"" % errs[0]
	if errs.size() != want:
		return "expected %d error(s), got %d; first: %s" % [want, errs.size(), first]
	var at: int = 0
	for g: Dictionary in groups:
		var text: String = g["text"]
		for i: int in range(at, at + int(g["count"])):
			if text != "" and not errs[i].contains(text):
				return "error %d does not contain \"%s\": \"%s\"" % [i + 1, text, errs[i]]
		at += int(g["count"])
	return ""
