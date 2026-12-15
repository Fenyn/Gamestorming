extends SceneTree
## Merges shard states written by run_sim.gd (`--json`) and prints the same report.
##   -s tests/sim/merge_sim.gd -- --in=a.json,b.json [--json=out.json]
## Refuses shards from runs with different settings. Exits 1 only on a tool error.

const SimReport: GDScript = preload("res://tests/sim/sim_report.gd")


func _init() -> void:
	var inputs: PackedStringArray = PackedStringArray()
	var json_path: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--in="):
			inputs = arg.substr(5).split(",", false)
		elif arg.begins_with("--json="):
			json_path = arg.substr(7)
		else:
			_fail("unknown flag: " + arg)
			return
	if inputs.is_empty():
		_fail("--in needs at least one json path")
		return
	var report: Variant = SimReport.new()
	for path: String in inputs:
		if not FileAccess.file_exists(path):
			_fail("no such file: " + path)
			return
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(parsed) != TYPE_DICTIONARY:
			_fail("not a sim state: " + path)
			return
		var why: String = report.absorb(parsed)
		if why != "":
			_fail("%s: %s" % [path, why])
			return
	for line: String in report.lines():
		print(line)
	if json_path != "":
		var file: FileAccess = FileAccess.open(json_path, FileAccess.WRITE)
		if file == null:
			_fail("cannot write " + json_path)
			return
		file.store_string(JSON.stringify(report.to_state(), "\t"))
		file.close()
	quit(0)


func _fail(text: String) -> void:
	printerr(text)
	quit(1)
