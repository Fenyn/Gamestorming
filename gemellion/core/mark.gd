class_name Mark
extends RefCounted
## Mark ids. A cell holds at most one mark (ruling K9). The rules for marks live in `Marks`.

const NONE: int = 0
const STONE: int = 1
const LOCK: int = 2
const FUSE: int = 3
const FOG: int = 4

const NAMES: Array[String] = ["none", "stone", "lock", "fuse", "fog"]
## Board DSL suffix letters, by id: `Rs3` is a Stone over red with 3 left.
const SUFFIXES: Array[String] = ["", "s", "l", "f", "o"]


static func from_name(s: String) -> int:
	var i: int = NAMES.find(s)
	if i <= 0:
		return NONE
	return i


static func name_of(m: int) -> String:
	if m < 0 or m >= NAMES.size():
		return "none"
	return NAMES[m]


static func from_suffix(c: String) -> int:
	var i: int = SUFFIXES.find(c)
	if i <= 0:
		return NONE
	return i


static func suffix(m: int) -> String:
	if m <= 0 or m >= SUFFIXES.size():
		return ""
	return SUFFIXES[m]
