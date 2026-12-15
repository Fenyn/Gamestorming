class_name GameRules
extends RefCounted
## Every global number, typed, from `data/rules.json`. Skill numbers live in class data.
## Counts called "turns" here are counted in the owner's runs (ruling T1).

const DEFAULT_PATH: String = "res://data/rules.json"

## The JSON keys holding a single int, in file order. `gem_weights` is the one object.
const INT_KEYS: Array[String] = ["board_cols", "board_rows", "match_line", "mana_per_gem", "affinity_bonus",
	"mana_cap", "affinity_cap", "skull_damage", "stone_turns", "lock_turns", "fog_turns", "hex_turns",
	"daze_turns", "fuse_blast_damage", "extra_turn_line", "surge_line", "surge_waves",
	"second_player_mana", "turn_limit", "long_duel_turns"]

var board_cols: int = 8
var board_rows: int = 8
## M1: the shortest straight line that matches.
var match_line: int = 3
## E1: mana per matched gem, and the extra per gem of an affinity colour.
var mana_per_gem: int = 1
var affinity_bonus: int = 1
var mana_cap: int = 20
var affinity_cap: int = 30
## E2: damage per matched or harvested skull.
var skull_damage: int = 1
## K1 and the keyword rules: how many owner runs each mark or status lasts.
var stone_turns: int = 3
var lock_turns: int = 2
var fog_turns: int = 2
var hex_turns: int = 2
var daze_turns: int = 1
## K7.
var fuse_blast_damage: int = 6
## M5: a line this long gives the Extra turn. M7: a line this long, or this many waves, Surges.
var extra_turn_line: int = 4
var surge_line: int = 5
var surge_waves: int = 3
## E18: mana in each affinity colour for the second player.
var second_player_mana: int = 4
## M10: a duel that reaches this many turns is a draw; sims flag duels past `long_duel_turns`.
var turn_limit: int = 300
var long_duel_turns: int = 80
## N2: refill weights by gem, in `Gem.ALL` order (red, blue, green, yellow, skull).
var gem_weights: PackedInt32Array = PackedInt32Array([22, 22, 22, 22, 12])


static func load_default() -> GameRules:
	return load_file(DEFAULT_PATH)


## Reads and checks a rules file. Null, with a push_error, when it is missing or invalid.
static func load_file(path: String) -> GameRules:
	var text: String = FileAccess.get_file_as_string(path)
	if text == "":
		push_error("GameRules: cannot read %s" % path)
		return null
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("GameRules: %s is not a JSON object" % path)
		return null
	var d: Dictionary = parsed
	var problem: String = validate(d)
	if problem != "":
		push_error("GameRules: %s: %s" % [path, problem])
		return null
	return from_dict(d)


## "" when `d` is a complete rules object, otherwise the first problem found.
static func validate(d: Dictionary) -> String:
	var keys: Array = d.keys()
	keys.sort()
	for k: Variant in keys:
		var key: String = str(k)
		if key != "gem_weights" and not INT_KEYS.has(key):
			return "unknown key '%s'" % key
	for key: String in INT_KEYS:
		if not d.has(key):
			return "missing key '%s'" % key
		if not _is_int(d[key]):
			return "'%s' must be a whole number" % key
		if int(d[key]) < 0:
			return "'%s' must not be negative" % key
	if not d.has("gem_weights") or typeof(d["gem_weights"]) != TYPE_DICTIONARY:
		return "'gem_weights' must be an object"
	var w: Dictionary = d["gem_weights"]
	var total: int = 0
	for wk: Variant in w.keys():
		var name: String = str(wk)
		var g: int = Gem.from_name(name)
		if not Gem.ALL.has(g):
			return "unknown gem '%s' in gem_weights" % name
	for g: int in Gem.ALL:
		var name: String = Gem.name_of(g)
		if not w.has(name):
			return "gem_weights is missing '%s'" % name
		if not _is_int(w[name]) or int(w[name]) < 0:
			return "gem_weights '%s' must be a whole number, not negative" % name
		total += int(w[name])
	if total <= 0:
		return "gem_weights must not all be zero"
	if int(d["board_cols"]) < 1 or int(d["board_rows"]) < 1:
		return "the board must be at least 1x1"
	return ""


## Builds rules from a dictionary that passed `validate`. Missing keys keep their defaults.
static func from_dict(d: Dictionary) -> GameRules:
	var r: GameRules = GameRules.new()
	for key: String in INT_KEYS:
		if d.has(key):
			r.set(key, int(d[key]))
	if d.has("gem_weights") and typeof(d["gem_weights"]) == TYPE_DICTIONARY:
		var w: Dictionary = d["gem_weights"]
		var out: PackedInt32Array = PackedInt32Array()
		for g: int in Gem.ALL:
			out.append(int(w.get(Gem.name_of(g), 0)))
		r.gem_weights = out
	return r


func to_dict() -> Dictionary:
	var d: Dictionary = {}
	for key: String in INT_KEYS:
		d[key] = int(get(key))
	var w: Dictionary = {}
	for i: int in range(Gem.ALL.size()):
		w[Gem.name_of(Gem.ALL[i])] = gem_weights[i]
	d["gem_weights"] = w
	return d


func clone() -> GameRules:
	return GameRules.from_dict(to_dict())


## The refill weight of one gem.
func weight_of(g: int) -> int:
	var i: int = Gem.ALL.find(g)
	if i < 0:
		return 0
	return gem_weights[i]


## How many owner runs a mark lasts when a skill gives no number: Stone 3, Lock 2, Fog 2.
## Fuse always takes its number from the skill, so it gives 0 here.
func mark_turns(m: int) -> int:
	match m:
		Mark.STONE:
			return stone_turns
		Mark.LOCK:
			return lock_turns
		Mark.FOG:
			return fog_turns
	return 0


## E1: the cap for a colour, with or without affinity.
func cap(affine: bool) -> int:
	return affinity_cap if affine else mana_cap


static func _is_int(v: Variant) -> bool:
	if typeof(v) == TYPE_INT:
		return true
	if typeof(v) == TYPE_FLOAT:
		var f: float = v
		return f == floorf(f)
	return false
