extends SceneTree
## Plays many duels headless and prints the greybox report.
##   -s tests/sim/run_sim.gd -- [--duels=200] [--seed=1] [--classes=mason,fencer]
##        [--players=ai|random] [--p0=ai|random] [--p1=ai|random] [--shard=i/n] [--json=path] [--quiet]
## The schedule is built first: duel i uses seed `--seed` + i, and the ordered class pairs (every
## pair of the listed classes, mirrors included) take turns. The seed rolls who moves first, so
## the schedule cannot choose it. A shard plays every n-th entry from i. Exits 1 only on a tool
## error, never on a failed gate.

const SimMatch: GDScript = preload("res://tests/sim/sim_match.gd")
const SimReport: GDScript = preload("res://tests/sim/sim_report.gd")
const KINDS: Array[String] = ["ai", "random"]


func _init() -> void:
	var duels: int = 200
	var base_seed: int = 1
	var class_text: String = "mason,fencer"
	var kinds: Array[String] = ["ai", "ai"]
	var shard_i: int = 0
	var shard_n: int = 1
	var json_path: String = ""
	var quiet: bool = false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--duels="):
			if not arg.substr(8).is_valid_int() or arg.substr(8).to_int() < 1:
				_fail("--duels needs a whole number of at least 1: " + arg)
				return
			duels = arg.substr(8).to_int()
		elif arg.begins_with("--seed="):
			if not arg.substr(7).is_valid_int():
				_fail("--seed needs a whole number: " + arg)
				return
			base_seed = arg.substr(7).to_int()
		elif arg.begins_with("--classes="):
			class_text = arg.substr(10)
		elif arg.begins_with("--players=") or arg.begins_with("--p0=") or arg.begins_with("--p1="):
			var kind: String = arg.get_slice("=", 1)
			if not KINDS.has(kind):
				_fail("player kind must be ai or random: " + arg)
				return
			if arg.begins_with("--players="):
				kinds = [kind, kind]
			elif arg.begins_with("--p0="):
				kinds[0] = kind
			else:
				kinds[1] = kind
		elif arg.begins_with("--shard="):
			var spec: String = arg.substr(8)
			var halves: PackedStringArray = spec.split("/")
			if halves.size() != 2 or not halves[0].is_valid_int() or not halves[1].is_valid_int():
				_fail("--shard needs i/n: " + arg)
				return
			shard_i = halves[0].to_int()
			shard_n = halves[1].to_int()
			if shard_n < 1 or shard_i < 0 or shard_i >= shard_n:
				_fail("--shard needs 0 <= i < n: " + arg)
				return
		elif arg.begins_with("--json="):
			json_path = arg.substr(7)
		elif arg == "--quiet":
			quiet = true
		else:
			_fail("unknown flag: " + arg)
			return

	var known: Array[StringName] = ClassLoader.ids()
	var classes: Array[StringName] = []
	for part: String in class_text.split(","):
		var id: StringName = StringName(part.strip_edges())
		if not known.has(id):
			_fail("unknown class '%s'; known: %s" % [part, ", ".join(PackedStringArray(known))])
			return
		if not classes.has(id):
			classes.append(id)
	if classes.is_empty():
		_fail("--classes lists no class")
		return

	var pairs: Array[Array] = []
	for a: StringName in classes:
		for b: StringName in classes:
			pairs.append([a, b])
	var schedule: Array[Dictionary] = []
	for i: int in range(duels):
		schedule.append({"seed": base_seed + i, "pair": pairs[i % pairs.size()]})

	var report: Variant = SimReport.new()
	report.config = {"duels": str(duels), "seed": str(base_seed), "classes": ",".join(PackedStringArray(classes)),
		"p0": kinds[0], "p1": kinds[1]}
	if shard_n > 1 or json_path != "":
		report.shards.append("%d/%d" % [shard_i, shard_n])

	var trap: Logger = (load("res://tests/support/error_trap.gd") as GDScript).new()
	OS.add_logger(trap)
	var started: int = Time.get_ticks_msec()
	var mine: int = 0
	for i: int in range(schedule.size()):
		if i % shard_n != shard_i:
			continue
		var entry: Dictionary = schedule[i]
		var pair: Array = entry["pair"]
		var ids: Array[StringName] = [pair[0], pair[1]]
		trap.take()
		var facts: Dictionary = SimMatch.play(ids, int(entry["seed"]), kinds)
		var raised: Array[String] = trap.take()
		if not raised.is_empty():
			facts["error"] = "engine error: " + raised[0]
		report.add(facts)
		mine += 1
		if not quiet and mine % 50 == 0:
			print("played %d duels" % mine)
	OS.remove_logger(trap)
	var elapsed: int = Time.get_ticks_msec() - started

	for line: String in report.lines():
		print(line)
	if json_path != "":
		var err: String = _write(json_path, JSON.stringify(report.to_state(), "\t"))
		if err != "":
			_fail(err)
			return
	if not quiet:
		print("time: %d ms for %d duels" % [elapsed, mine])
	quit(0)


func _write(path: String, text: String) -> String:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return "cannot write %s (error %d)" % [path, FileAccess.get_open_error()]
	file.store_string(text)
	file.close()
	return ""


func _fail(text: String) -> void:
	printerr(text)
	quit(1)
