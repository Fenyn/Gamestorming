extends RefCounted
## Folds duel facts (`sim_match.gd`) into one report and checks the greybox gates of design section 9.
## No class_name: load it by path. Every count lives in the flat `counts` Dictionary, so shards merge
## by adding keys and the merge is exact. Reporting code: floats are fine here, but every gate
## compares integers.
##
## A duel that carries an `error` is listed and left out of every other number.
## Rates over duels with a winner ("decided"): first-seat wins, class wins. A draw is no win for
## anyone. A duel's length is counted once per seat, as that seat's number of turns (Extra turns
## included).

const Z: float = 1.959964
const LONG_TURNS: int = 80
const LENGTH_MIN: int = 20
const LENGTH_MAX: int = 30
const FIRST_MIN: int = 45
const FIRST_MAX: int = 55
const CLASS_MIN: int = 42
const CLASS_MAX: int = 58
const CAST_MIN: int = 30
const SKILL_SHARE_MIN: int = 70
const LISTED_SEEDS: int = 20

## What the run was asked for, as strings; shards of one run must agree on every key.
var config: Dictionary = {}
## "i/n" for every shard folded in so far.
var shards: Array[String] = []
var counts: Dictionary = {}
## class id -> skill ids by slot, for labels.
var skill_ids: Dictionary = {}
var errors: Array[Dictionary] = []
var long_duels: Array[Dictionary] = []
var limit_seeds: Array[int] = []


func add(m: Dictionary) -> void:
	_inc("duels", 1)
	var seed_value: int = int(m.get("seed", 0))
	var err: String = str(m.get("error", ""))
	if err != "":
		errors.append({"seed": seed_value, "text": err})
		return
	_inc("complete", 1)
	var classes: Array = m["classes"]
	var tbs: Array = m["turns_by_seat"]
	var winner: int = int(m["winner"])
	var reason: String = str(m["reason"])
	if reason == "turn_limit":
		_inc("limit_end", 1)
		limit_seeds.append(seed_value)
	else:
		_inc("hp_end", 1)
	if winner == -1:
		_inc("draws", 1)
	else:
		_inc("first.decided", 1)
		if winner == int(m["first"]):
			_inc("first.wins", 1)
	var longest: int = maxi(int(tbs[0]), int(tbs[1]))
	if longest > LONG_TURNS:
		long_duels.append({"seed": seed_value, "turns": longest})
	for s: int in range(2):
		var id: String = str(classes[s])
		var p: String = "c.%s." % id
		var ps: String = "c.%s.s%d." % [id, s]
		_inc("len.%d" % int(tbs[s]), 1)
		_inc(p + "games", 1)
		_inc(ps + "games", 1)
		if winner == s:
			_inc(p + "wins", 1)
			_inc(ps + "wins", 1)
		elif winner == -1:
			_inc(p + "draws", 1)
			_inc(ps + "draws", 1)
		_inc(p + "turns", int(tbs[s]))
		_inc(p + "casts", int((m["casts"] as Array)[s]))
		_inc(p + "swaps", int((m["swaps"] as Array)[s]))
		_inc(p + "passes", int((m["passes"] as Array)[s]))
		_inc(p + "extras", int((m["extras"] as Array)[s]))
		_inc(p + "surges", int((m["surges"] as Array)[s]))
		var slots: Array = (m["slot_casts"] as Array)[s]
		for k: int in range(slots.size()):
			_inc(p + "slot.%d" % k, int(slots[k]))
		var dmg: Dictionary = (m["damage"] as Array)[s]
		for src: Variant in dmg.keys():
			_inc(p + "dmg." + str(src), int(dmg[src]))
		var chg: Dictionary = (m["changes"] as Array)[s]
		for bucket: Variant in chg.keys():
			_inc(p + "chg." + str(bucket), int(chg[bucket]))
		if not skill_ids.has(id) and m.has("skill_ids"):
			var names: Array = (m["skill_ids"] as Array)[s]
			if not names.is_empty():
				skill_ids[id] = names.duplicate()


func to_state() -> Dictionary:
	var keys: Array = counts.keys()
	keys.sort()
	var sorted_counts: Dictionary = {}
	for k: Variant in keys:
		sorted_counts[str(k)] = int(counts[k])
	var errs: Array = _sorted_by_seed(errors)
	var longs: Array = _sorted_by_seed(long_duels)
	var limits: Array = []
	for s: int in _sorted_ints(limit_seeds):
		limits.append(s)
	var sh: Array = []
	for s: String in shards:
		sh.append(s)
	sh.sort()
	return {"config": config.duplicate(), "shards": sh, "counts": sorted_counts,
		"skill_ids": skill_ids.duplicate(true), "errors": errs, "long": longs, "limit": limits}


## "" when folded in, else why not (and nothing changed). State from JSON is accepted: numbers come
## back as floats and are read as ints.
func absorb(state: Dictionary) -> String:
	var theirs: Dictionary = state.get("config", {})
	if not config.is_empty() and not theirs.is_empty():
		var keys: Array = config.keys()
		for k: Variant in theirs.keys():
			if not keys.has(k):
				keys.append(k)
		for k: Variant in keys:
			if str(config.get(k, "")) != str(theirs.get(k, "")):
				return "configuration differs on '%s': '%s' against '%s'" % [k, str(config.get(k, "")), str(theirs.get(k, ""))]
	var their_shards: Array[String] = []
	for s: Variant in state.get("shards", []):
		their_shards.append(str(s))
	for s: String in their_shards:
		if shards.has(s):
			return "shard %s is folded in twice" % s
		for have: String in shards:
			if have.get_slice("/", 1) != s.get_slice("/", 1):
				return "shard %s and shard %s come from different splits" % [have, s]
	if config.is_empty():
		for k: Variant in theirs.keys():
			config[str(k)] = str(theirs[k])
	for s: String in their_shards:
		shards.append(s)
	var their_counts: Dictionary = state.get("counts", {})
	for k: Variant in their_counts.keys():
		_inc(str(k), int(their_counts[k]))
	var their_ids: Dictionary = state.get("skill_ids", {})
	for k: Variant in their_ids.keys():
		if not skill_ids.has(str(k)):
			skill_ids[str(k)] = (their_ids[k] as Array).duplicate()
	for e: Variant in state.get("errors", []):
		var ed: Dictionary = e
		errors.append({"seed": int(ed["seed"]), "text": str(ed["text"])})
	for e: Variant in state.get("long", []):
		var ld: Dictionary = e
		long_duels.append({"seed": int(ld["seed"]), "turns": int(ld["turns"])})
	for s: Variant in state.get("limit", []):
		limit_seeds.append(int(s))
	return ""


## [low, high] of the 95% Wilson interval for `k` of `n`, as fractions. [0, 1] when n is 0.
static func wilson(k: int, n: int) -> Array[float]:
	if n <= 0:
		return [0.0, 1.0]
	var nf: float = float(n)
	var p: float = float(k) / nf
	var z2: float = Z * Z
	var denom: float = 1.0 + z2 / nf
	var centre: float = (p + z2 / (2.0 * nf)) / denom
	var half: float = Z * sqrt(p * (1.0 - p) / nf + z2 / (4.0 * nf * nf)) / denom
	return [maxf(0.0, centre - half), minf(1.0, centre + half)]


## Nearest rank: the value at rank ceil(pct * n / 100) of the sorted list. 0 for an empty list.
@warning_ignore("integer_division")
static func percentile(values: Array[int], pct: int) -> int:
	if values.is_empty():
		return 0
	var sorted: Array[int] = _sorted_ints(values)
	var rank: int = (pct * sorted.size() + 99) / 100
	return sorted[clampi(rank, 1, sorted.size()) - 1]


## The middle value, or the mean of the two middle values for an even count. 0 for an empty list.
@warning_ignore("integer_division")
static func median(values: Array[int]) -> float:
	if values.is_empty():
		return 0.0
	var sorted: Array[int] = _sorted_ints(values)
	var n: int = sorted.size()
	if n % 2 == 1:
		return float(sorted[n / 2])
	return float(sorted[n / 2 - 1] + sorted[n / 2]) / 2.0


func lines() -> Array[String]:
	var out: Array[String] = []
	var duels: int = _c("duels")
	var complete: int = _c("complete")
	out.append("DUELS played %d, complete %d, errors %d" % [duels, complete, errors.size()])
	var lengths: Array[int] = _lengths()
	if lengths.is_empty():
		out.append("duel length: no data")
	else:
		out.append("duel length, turns per player: mean %.1f, median %.1f, 5th percentile %d, 95th percentile %d" % [
			float(_length_sum()) / float(lengths.size()), median(lengths), percentile(lengths, 5), percentile(lengths, 95)])
	out.append("first seat to act wins: %s (decided duels only)" % _rate(_c("first.wins"), _c("first.decided")))
	var ids: Array[String] = _class_ids()
	for id: String in ids:
		var p: String = "c.%s." % id
		out.append("CLASS %s" % id)
		out.append("  win rate overall %s" % _rate(_c(p + "wins"), _decided(id, -1)))
		for s: int in range(2):
			out.append("  win rate in seat %d %s" % [s, _rate(_c("c.%s.s%d.wins" % [id, s]), _decided(id, s))])
		out.append("  turns that were casts: %s; swaps %d, passes %d" % [
			_pct(_c(p + "casts"), _c(p + "turns")), _c(p + "swaps"), _c(p + "passes")])
		out.append("  casts per slot: %s" % _slot_text(id))
		var g: int = _c(p + "games")
		out.append("  per duel: Extra turns %.2f, Surges %.2f" % [_per(_c(p + "extras"), g), _per(_c(p + "surges"), g)])
		out.append("  damage dealt per duel: skull %.1f, strike %.1f, blast %.1f" % [
			_per(_c(p + "dmg.skull"), g), _per(_c(p + "dmg.strike"), g), _per(_c(p + "dmg.blast"), g)])
		var sk: int = _c(p + "chg.skill")
		var pa: int = _c(p + "chg.passive")
		var ot: int = _c(p + "chg.other")
		out.append("  enemy-board cells changed: %d by skills, %d by the passive, %d other; skill share %s" % [
			sk, pa, ot, _pct(sk, sk + pa + ot)])
	out.append("ended by HP %s, by the turn limit %s, draws %d" % [
		_pct(_c("hp_end"), complete), _pct(_c("limit_end"), complete), _c("draws")])
	out.append("duels over %d turns for a player: %d%s" % [LONG_TURNS, long_duels.size(), _seed_text(_sorted_by_seed(long_duels))])
	out.append("duels that hit the turn limit: %d%s" % [limit_seeds.size(), _seed_text_ints(limit_seeds)])
	out.append("duels with an error: %d%s" % [errors.size(), _error_text()])
	out.append_array(gate_lines())
	return out


func gate_lines() -> Array[String]:
	var out: Array[String] = []
	var n: int = _lengths().size()
	var sum: int = _length_sum()
	var mean: float = 0.0 if n == 0 else float(sum) / float(n)
	out.append(_gate(n > 0 and sum >= LENGTH_MIN * n and sum <= LENGTH_MAX * n,
		"duel length %d-%d turns per player" % [LENGTH_MIN, LENGTH_MAX], "mean %.2f" % mean))

	var fd: int = _c("first.decided")
	var fw: int = _c("first.wins")
	out.append(_gate(fd > 0 and 100 * fw >= FIRST_MIN * fd and 100 * fw <= FIRST_MAX * fd,
		"first player wins %d-%d%%" % [FIRST_MIN, FIRST_MAX], "%s" % _pct(fw, fd)))

	var every_class: bool = true
	var class_text: Array[String] = []
	for id: String in _class_ids():
		var d: int = _decided(id, -1)
		var w: int = _c("c.%s.wins" % id)
		if d == 0 or 100 * w < CLASS_MIN * d or 100 * w > CLASS_MAX * d:
			every_class = false
		class_text.append("%s %s" % [id, _pct(w, d)])
	out.append(_gate(every_class and not class_text.is_empty(),
		"every class wins %d-%d%%" % [CLASS_MIN, CLASS_MAX], ", ".join(class_text)))

	var casts: int = _sum_classes("casts")
	var turns: int = _sum_classes("turns")
	out.append(_gate(turns > 0 and 100 * casts >= CAST_MIN * turns,
		"a skill is cast on at least %d%% of turns" % CAST_MIN, "%s of %d turns" % [_pct(casts, turns), turns]))

	var sk: int = _sum_classes("chg.skill")
	var all: int = sk + _sum_classes("chg.passive") + _sum_classes("chg.other")
	out.append(_gate(all > 0 and 100 * sk >= SKILL_SHARE_MIN * all,
		"at least %d%% of enemy-board changes come from skills" % SKILL_SHARE_MIN, "%s of %d cells" % [_pct(sk, all), all]))

	out.append(_gate(long_duels.is_empty() and limit_seeds.is_empty() and errors.is_empty(),
		"no duel passes %d turns per player and none gets stuck" % LONG_TURNS,
		"%d over %d, %d at the turn limit, %d errors" % [long_duels.size(), LONG_TURNS, limit_seeds.size(), errors.size()]))
	return out


static func _gate(ok: bool, what: String, value: String) -> String:
	return "GATE %s | %s | %s" % ["PASS" if ok else "FAIL", what, value]


func _c(key: String) -> int:
	return int(counts.get(key, 0))


func _inc(key: String, by: int) -> void:
	counts[key] = int(counts.get(key, 0)) + by


func _class_ids() -> Array[String]:
	var out: Array[String] = []
	for k: Variant in counts.keys():
		var parts: PackedStringArray = str(k).split(".")
		if parts.size() == 3 and parts[0] == "c" and parts[2] == "games":
			out.append(parts[1])
	out.sort()
	return out


## Duels of class `id` that had a winner, in `seat` or in both (-1).
func _decided(id: String, seat: int) -> int:
	if seat < 0:
		return _c("c.%s.games" % id) - _c("c.%s.draws" % id)
	return _c("c.%s.s%d.games" % [id, seat]) - _c("c.%s.s%d.draws" % [id, seat])


func _sum_classes(stat: String) -> int:
	var total: int = 0
	for id: String in _class_ids():
		total += _c("c.%s.%s" % [id, stat])
	return total


func _lengths() -> Array[int]:
	var out: Array[int] = []
	for k: Variant in counts.keys():
		var key: String = str(k)
		if key.begins_with("len."):
			var turns: int = int(key.substr(4))
			for i: int in range(int(counts[k])):
				out.append(turns)
	out.sort()
	return out


func _length_sum() -> int:
	var total: int = 0
	for t: int in _lengths():
		total += t
	return total


func _slot_text(id: String) -> String:
	var names: Array = skill_ids.get(id, [])
	var casts: int = _c("c.%s.casts" % id)
	var parts: Array[String] = []
	var slots: int = maxi(4, names.size())
	for k: int in range(slots):
		var label: String = "slot %d" % k
		if k < names.size():
			label += " " + str(names[k])
		var n: int = _c("c.%s.slot.%d" % [id, k])
		parts.append("%s %d (%s)" % [label, n, _pct(n, casts)])
	return ", ".join(parts)


static func _per(total: int, games: int) -> float:
	return 0.0 if games == 0 else float(total) / float(games)


static func _pct(k: int, n: int) -> String:
	if n <= 0:
		return "n/a"
	return "%.1f%%" % (100.0 * float(k) / float(n))


static func _rate(k: int, n: int) -> String:
	if n <= 0:
		return "0 of 0"
	var w: Array[float] = wilson(k, n)
	return "%d of %d = %.1f%% (Wilson 95%%: %.1f%% to %.1f%%)" % [k, n, 100.0 * float(k) / float(n), 100.0 * w[0], 100.0 * w[1]]


static func _sorted_ints(values: Array[int]) -> Array[int]:
	var out: Array[int] = values.duplicate()
	out.sort()
	return out


static func _sorted_by_seed(list: Array[Dictionary]) -> Array:
	var out: Array = list.duplicate(true)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["seed"]) != int(b["seed"]):
			return int(a["seed"]) < int(b["seed"])
		return str(a.get("text", a.get("turns", ""))) < str(b.get("text", b.get("turns", ""))))
	return out


static func _seed_text(list: Array) -> String:
	if list.is_empty():
		return ""
	var parts: Array[String] = []
	for d: Variant in list:
		var dd: Dictionary = d
		parts.append("%d (%d turns)" % [int(dd["seed"]), int(dd["turns"])])
	return ": seeds " + _clip(parts)


func _seed_text_ints(list: Array[int]) -> String:
	if list.is_empty():
		return ""
	var parts: Array[String] = []
	for s: int in _sorted_ints(list):
		parts.append(str(s))
	return ": seeds " + _clip(parts)


func _error_text() -> String:
	if errors.is_empty():
		return ""
	var parts: Array[String] = []
	for d: Variant in _sorted_by_seed(errors):
		var dd: Dictionary = d
		parts.append("%d (%s)" % [int(dd["seed"]), str(dd["text"])])
	return ": seeds " + _clip(parts)


static func _clip(parts: Array[String]) -> String:
	if parts.size() <= LISTED_SEEDS:
		return ", ".join(parts)
	return ", ".join(parts.slice(0, LISTED_SEEDS)) + " and %d more" % (parts.size() - LISTED_SEEDS)
