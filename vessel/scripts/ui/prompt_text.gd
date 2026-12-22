class_name PromptText
extends RefCounted
## Turns prompt lines ("Q or E  Harvest", "Circle mouse  Grind") into BBCode with the input drawn
## as key caps. A line is "<input>  <action>", split at the first double space. Single keys
## ("Q", "LMB", "Esc") each get a cap; a gesture ("Circle mouse") gets one cap. A line with no
## double space is shown plain, and one that starts with BLOCKED is a reason the action can't
## happen, drawn in BLOCKED_COLOR.

const CAP_BG: String = "#d8ccb0"
const CAP_FG: String = "#1c1813"
const JOIN_COLOR: String = "#9a9184"
const BLOCKED: String = "!"
const BLOCKED_COLOR: String = "#e39a72"
const KEYS: Array[String] = ["Q", "E", "R", "B", "G", "S", "A", "D", "LMB", "RMB", "Esc", "Wheel",
	"Click", "Space", "Shift", "Tab", "1", "2", "3", "4"]


static func bbcode(text: String) -> String:
	var out: PackedStringArray = []
	for line: String in text.split("\n", false):
		out.append(_line(line))
	return "[center]%s[/center]" % "\n".join(out)


## One key cap, for text built outside a prompt (the build list, the hands).
static func cap(k: String) -> String:
	return "[bgcolor=%s][color=%s] %s [/color][/bgcolor]" % [CAP_BG, CAP_FG, _escape(k)]


static func blocked(reason: String) -> String:
	return BLOCKED + reason if reason != "" else ""


static func _line(line: String) -> String:
	if line.begins_with(BLOCKED):
		return "[color=%s]%s[/color]" % [BLOCKED_COLOR, _escape(line.substr(1))]
	var cut: int = line.find("  ")
	if cut < 0:
		return _escape(line)
	var keys: String = line.substr(0, cut).strip_edges()
	var action: String = line.substr(cut).strip_edges()
	return "%s  %s" % [_caps(keys), _escape(action)]


static func _caps(keys: String) -> String:
	var words: PackedStringArray = keys.split(" ", false)
	var all_keys: bool = true
	for w: String in words:
		if w != "or" and not KEYS.has(w):
			all_keys = false
	if not all_keys:
		return cap(keys)
	var parts: PackedStringArray = []
	for w: String in words:
		parts.append("[color=%s]or[/color]" % JOIN_COLOR if w == "or" else cap(w))
	return " ".join(parts)


static func _escape(s: String) -> String:
	return s.replace("[", "[lb]")
