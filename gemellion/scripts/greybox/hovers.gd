extends RefCounted
## Hover text for the greybox: a skill's own text, then one line per keyword it uses.

const KEYWORDS_PATH: String = "res://data/keywords.json"

static var _entries: Array[Dictionary] = []


static func _load() -> void:
	if not _entries.is_empty():
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(KEYWORDS_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Hovers: %s is not a JSON object" % KEYWORDS_PATH)
		return
	var root: Dictionary = parsed
	var list: Array = root.get("keywords", [])
	for raw: Variant in list:
		var entry: Dictionary = raw
		var re: RegEx = RegEx.new()
		if re.compile(str(entry.get("match", ""))) != OK:
			push_error("Hovers: bad pattern for keyword %s" % str(entry.get("id", "")))
			continue
		_entries.append({"name": str(entry.get("name", "")), "rule": str(entry.get("rule", "")), "re": re})


## One "Name: rule" line per keyword found in `text`, in the order they first appear.
static func keyword_lines(text: String) -> Array[String]:
	_load()
	var found: Array[Vector2i] = []
	var lines: Array[String] = []
	for i: int in range(_entries.size()):
		var re: RegEx = _entries[i]["re"]
		var m: RegExMatch = re.search(text)
		if m != null:
			found.append(Vector2i(m.get_start(), i))
	found.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x)
	for f: Vector2i in found:
		var entry: Dictionary = _entries[f.y]
		lines.append("%s: %s" % [str(entry["name"]), str(entry["rule"])])
	return lines


## The skill's text, then its keyword lines, one per line.
static func skill_hover(text: String) -> String:
	var parts: Array[String] = [text]
	parts.append_array(keyword_lines(text))
	return "\n".join(parts)
