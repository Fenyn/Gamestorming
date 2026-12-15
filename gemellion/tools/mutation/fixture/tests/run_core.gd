extends SceneTree

const DIR: String = "res://tests/core/"


func _init() -> void:
	var only: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.substr(7)
		else:
			printerr("unknown flag: " + arg)
			quit(1)
			return

	var files: Array[String] = []
	var dir: DirAccess = DirAccess.open(DIR)
	if dir != null:
		for f: String in dir.get_files():
			if f.begins_with("test_") and f.ends_with(".gd"):
				files.append(f)
	files.sort()

	if only != "":
		var want: String = "test_%s.gd" % only
		if not files.has(want):
			printerr("unknown --only name: " + only)
			quit(1)
			return
		files = [want]

	var checks: int = 0
	var failures: int = 0
	var pendings: int = 0

	var trap: Logger = (load("res://tests/support/error_trap.gd") as GDScript).new()
	OS.add_logger(trap)

	for f: String in files:
		trap.take()
		var script: Variant = load(DIR + f)
		var load_errors: Array[String] = trap.take()
		if script == null or not (script as GDScript).can_instantiate() or not load_errors.is_empty():
			var why: String = "script failed to load"
			if not load_errors.is_empty():
				why = "error: " + load_errors[0]
			print("FAIL  %s::<load>: %s" % [f, why])
			failures += 1
			continue
		var inst: Variant = (script as GDScript).new()
		var new_errors: Array[String] = trap.take()
		if not new_errors.is_empty():
			print("FAIL  %s::<load>: error: %s" % [f, new_errors[0]])
			failures += 1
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
			inst.call(mname)
			var errs: Array[String] = trap.take()
			var nf: int = inst.failures - f0
			checks += inst.checks - c0
			failures += nf
			var ran: int = (inst.checks - c0) + (inst.pendings - p0)
			var extra: int = 0
			if not errs.is_empty() or ran == 0:
				extra = 1
			pendings += inst.pendings - p0
			if nf > 0:
				for i: int in range(fm0, inst.fail_msgs.size()):
					print("FAIL  %s::%s: %s" % [f, mname, inst.fail_msgs[i]])
			if inst.pendings - p0 > 0:
				for i: int in range(pm0, inst.pend_msgs.size()):
					print("PEND  %s::%s: %s" % [f, mname, inst.pend_msgs[i]])
			if not errs.is_empty():
				print("FAIL  %s::%s: error: %s" % [f, mname, errs[0]])
			elif ran == 0:
				print("FAIL  %s::%s: no checks ran" % [f, mname])
			failures += extra
			if nf == 0 and extra == 0 and inst.pendings - p0 == 0:
				print("ok    %s::%s" % [f, mname])

	OS.remove_logger(trap)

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
