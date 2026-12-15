extends SceneTree

const ROOT: String = "res://tests/"
const LEVELS: Array[String] = ["unit", "integration", "property"]


## "" when the logged errors match the declared groups, otherwise what went wrong. Groups are
## matched against the errors in logged order.
func _error_mismatch(groups: Array[Dictionary], errs: Array[String]) -> String:
	var want: int = 0
	for g: Dictionary in groups:
		var n: int = g["count"]
		want += n
	var first: String = "none" if errs.is_empty() else "\"%s\"" % errs[0]
	if errs.size() != want:
		return "expected %d error(s), got %d; first error: %s" % [want, errs.size(), first]
	var at: int = 0
	for g: Dictionary in groups:
		var n: int = g["count"]
		var text: String = g["text"]
		for i: int in range(at, at + n):
			if text != "" and not errs[i].contains(text):
				return "error %d of %d does not contain \"%s\": \"%s\" (expected %d error(s), got %d; first error: %s)" % [i + 1, errs.size(), text, errs[i], want, errs.size(), first]
		at += n
	return ""


func _init() -> void:
	var only: String = ""
	var suite: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.substr(7)
		elif arg.begins_with("--suite="):
			suite = arg.substr(8)
			if not LEVELS.has(suite):
				printerr("unknown --suite name: " + suite)
				quit(1)
				return
		else:
			printerr("unknown flag: " + arg)
			quit(1)
			return

	var entries: Array[Dictionary] = []
	for level: String in LEVELS:
		if suite != "" and level != suite:
			continue
		var names: Array[String] = []
		var dir: DirAccess = DirAccess.open(ROOT + level + "/")
		if dir != null:
			for f: String in dir.get_files():
				if f.begins_with("test_") and f.ends_with(".gd"):
					names.append(f)
		names.sort()
		for f: String in names:
			entries.append({"level": level, "file": f})

	if only != "":
		var want: String = "test_%s.gd" % only
		var picked: Array[Dictionary] = []
		for e: Dictionary in entries:
			if e["file"] == want:
				picked.append(e)
		if picked.is_empty():
			printerr("unknown --only name: " + only)
			quit(1)
			return
		entries = picked

	var ran_levels: Array[String] = []
	if only == "":
		for level: String in LEVELS:
			if suite == "" or level == suite:
				ran_levels.append(level)
	else:
		for e: Dictionary in entries:
			if not ran_levels.has(e["level"]):
				ran_levels.append(e["level"])
	var lv_checks: Dictionary = {}
	var lv_failures: Dictionary = {}
	var lv_pendings: Dictionary = {}
	for level: String in ran_levels:
		lv_checks[level] = 0
		lv_failures[level] = 0
		lv_pendings[level] = 0

	var trap: Logger = (load("res://tests/support/error_trap.gd") as GDScript).new()
	OS.add_logger(trap)

	for e: Dictionary in entries:
		var level: String = e["level"]
		var file: String = e["file"]
		var label: String = level + "/" + file
		trap.take()
		var script: Variant = load(ROOT + level + "/" + file)
		var load_errors: Array[String] = trap.take()
		if script == null or not (script as GDScript).can_instantiate() or not load_errors.is_empty():
			var why: String = "script failed to load"
			if not load_errors.is_empty():
				why = "error: " + load_errors[0]
			print("FAIL  %s::<load>: %s" % [label, why])
			lv_failures[level] += 1
			continue
		var inst: Variant = (script as GDScript).new()
		var new_errors: Array[String] = trap.take()
		if not new_errors.is_empty():
			print("FAIL  %s::<load>: error: %s" % [label, new_errors[0]])
			lv_failures[level] += 1
			continue
		var methods: Array[String] = []
		for m: Dictionary in (script as GDScript).get_script_method_list():
			var mname: String = m["name"]
			if mname.begins_with("test_"):
				methods.append(mname)
		for mname: String in methods:
			var c0: int = inst.checks
			var f0: int = inst.failures
			var p0: int = inst.pendings
			var fm0: int = inst.fail_msgs.size()
			var pm0: int = inst.pend_msgs.size()
			trap.take()
			inst.take_expected_errors()
			inst.call(mname)
			var errs: Array[String] = trap.take()
			var groups: Array[Dictionary] = inst.take_expected_errors()
			if not groups.is_empty():
				var mismatch: String = _error_mismatch(groups, errs)
				inst.checks += 1
				if mismatch != "":
					inst.failures += 1
					inst.fail_msgs.append(mismatch)
				errs = []
			var nf: int = inst.failures - f0
			lv_checks[level] += inst.checks - c0
			lv_failures[level] += nf
			var ran: int = (inst.checks - c0) + (inst.pendings - p0)
			var extra: int = 0
			if not errs.is_empty() or ran == 0:
				extra = 1
			lv_pendings[level] += inst.pendings - p0
			if nf > 0:
				for i: int in range(fm0, inst.fail_msgs.size()):
					print("FAIL  %s::%s: %s" % [label, mname, inst.fail_msgs[i]])
			if inst.pendings - p0 > 0:
				for i: int in range(pm0, inst.pend_msgs.size()):
					print("PEND  %s::%s: %s" % [label, mname, inst.pend_msgs[i]])
			if not errs.is_empty():
				print("FAIL  %s::%s: error: %s" % [label, mname, errs[0]])
			elif ran == 0:
				print("FAIL  %s::%s: no checks ran" % [label, mname])
			lv_failures[level] += extra
			if nf == 0 and extra == 0 and inst.pendings - p0 == 0:
				print("ok    %s::%s" % [label, mname])

	OS.remove_logger(trap)

	var checks: int = 0
	var failures: int = 0
	var pendings: int = 0
	for level: String in ran_levels:
		var c: int = lv_checks[level]
		var fl: int = lv_failures[level]
		var p: int = lv_pendings[level]
		print("%s: %d checks, %d failures, %d pending" % [level, c, fl, p])
		checks += c
		failures += fl
		pendings += p

	var summary: String = "%d checks, %d failures" % [checks, failures]
	if pendings > 0:
		summary += ", %d pending" % pendings
	print(summary)
	if failures == 0:
		print("TEST RESULT: PASS")
		quit(0)
	else:
		print("TEST RESULT: FAIL (%d)" % failures)
		quit(1)
