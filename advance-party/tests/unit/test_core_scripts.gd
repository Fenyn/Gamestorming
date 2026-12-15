extends "res://tests/support/test_case.gd"
## Every core script parses and stays pure: a parse error anywhere would otherwise hide behind a
## pending golden test, and a Node, clock or global RNG call would break determinism.

const CORE: String = "res://core/"
const FILE_READER: String = "res://core/game_data.gd"


func test_every_core_script_loads_and_instantiates() -> void:
	var paths: Array[String] = _core_paths()
	check(paths.has("res://core/sim.gd") and paths.has("res://core/belt_net.gd"), "the scan should find sim.gd and belt_net.gd (found %d files)" % paths.size())
	eq(_load_problems(paths), [], "every script under core/ should load and instantiate")


func test_core_uses_no_nodes_clock_engine_or_global_rng() -> void:
	eq(_purity_problems(_core_paths()), [], "core/ should name no Node, scene tree, Time, OS, Engine, Input or global RNG call")


func test_only_game_data_reads_files() -> void:
	var readers: Array[String] = []
	var re: RegEx = RegEx.create_from_string("\\b(FileAccess|DirAccess|ResourceLoader|load|preload)\\s*[.(]")
	for p: String in _core_paths():
		if p != FILE_READER and re.search(_code(FileAccess.get_file_as_string(p))) != null:
			readers.append(p)
	eq(readers, [], "only core/game_data.gd may read files")


func test_every_module_stub_declares_ready() -> void:
	var missing: Array[String] = []
	for s: GDScript in [WorldGrid, Machine, BeltNet, Inserter, Planet, PowerNet, PipeNet, Research, Survival]:
		if not s.get_script_constant_map().has("READY"):
			missing.append(s.resource_path)
	eq(missing, [], "every module file needs a READY constant, or its golden tests never turn on")


func _core_paths() -> Array[String]:
	var out: Array[String] = []
	for f: String in DirAccess.get_files_at(CORE):
		if f.ends_with(".gd"):
			out.append(CORE + f)
	out.sort()
	return out


func _load_problems(paths: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for p: String in paths:
		var s: GDScript = load(p) as GDScript
		if s == null:
			out.append(p + ": did not load")
		elif not s.can_instantiate():
			out.append(p + ": cannot be instantiated")
		elif s.new() == null:
			out.append(p + ": new() gave null")
	return out


func _purity_problems(paths: Array[String]) -> Array[String]:
	var patterns: Array[String] = [
		"\\bNode(2D|3D)?\\b", "\\bSceneTree\\b", "\\bget_tree\\s*\\(", "\\bget_node\\s*\\(", "\\$[A-Za-z_\"]",
		"\\bTime\\s*\\.", "\\bOS\\s*\\.", "\\bEngine\\s*\\.", "\\bInput\\s*\\.",
		"\\brand(i|f|i_range|f_range|fn)\\s*\\(", "\\brandomize\\s*\\(", "\\bseed\\s*\\(",
		"\\bRandomNumberGenerator\\b", "\\.shuffle\\s*\\(", "\\.pick_random\\s*\\(", "\\.hash\\s*\\(",
	]
	var out: Array[String] = []
	for p: String in paths:
		var lines: PackedStringArray = FileAccess.get_file_as_string(p).split("\n")
		for i: int in range(lines.size()):
			var code: String = _code(lines[i])
			for pat: String in patterns:
				if RegEx.create_from_string(pat).search(code) != null:
					out.append("%s:%d: %s" % [p.get_file(), i + 1, pat])
	return out


## `text` with comments cut and string contents blanked, so words in docs and messages never count.
func _code(text: String) -> String:
	var out: String = ""
	var quote: String = ""
	var i: int = 0
	var in_comment: bool = false
	while i < text.length():
		var ch: String = text[i]
		if in_comment:
			if ch == "\n":
				in_comment = false
				out += ch
			i += 1
			continue
		if quote != "":
			if ch == "\\":
				i += 2
				out += "  "
				continue
			if ch == quote:
				quote = ""
				out += ch
			else:
				out += " "
		elif ch == "#":
			in_comment = true
		else:
			if ch == "\"" or ch == "'":
				quote = ch
			out += ch
		i += 1
	return out
