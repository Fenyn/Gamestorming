extends SceneTree
## Headless test runner. Runs every test_* method in tests/test_*.gd.
## Flag after "--": --only=<file stem> runs one file.
## Prints FAIL lines, then "N checks, M failures" and "TEST RESULT: PASS" or "TEST RESULT: FAIL".

const DIR: String = "res://tests/"


func _init() -> void:
	var only: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	var files: PackedStringArray = DirAccess.get_files_at(DIR)
	files.sort()
	var checks: int = 0
	var failures: int = 0
	var tests: int = 0
	for f: String in files:
		if not (f.begins_with("test_") and f.ends_with(".gd")) or f == "test_case.gd":
			continue
		if only != "" and f.get_basename() != only:
			continue
		var script: GDScript = load(DIR + f) as GDScript
		for method: Dictionary in script.get_script_method_list():
			var name: String = method["name"]
			if not name.begins_with("test_"):
				continue
			var t: RefCounted = script.new()
			t.call(name)
			tests += 1
			var c: int = int(t.get("checks"))
			var fails: Array = t.get("fails") as Array
			checks += c
			if c == 0:
				fails.append("made no checks")
			for msg: Variant in fails:
				print("FAIL %s::%s  %s" % [f.get_basename(), name, str(msg)])
			failures += fails.size()
	print("%d tests, %d checks, %d failures" % [tests, checks, failures])
	print("TEST RESULT: PASS" if failures == 0 and tests > 0 else "TEST RESULT: FAIL")
	quit(0 if failures == 0 and tests > 0 else 1)
