class_name SeatData
extends RefCounted
## One seat's numbers. Every count called "turns" is counted in this seat's runs and ticks at the
## end of its run, never in the run it was set in (ruling T1). Each count keeps the duel run it
## was set in, so the tick can skip it.

var class_id: StringName = &""
var hp: int = 0
var max_hp: int = 0
## E3, E4: absorbs damage first; no time limit; a new Guard replaces it only if larger.
var guard: int = 0
## Affinity colours as gem ids (E1).
var affinity: PackedInt32Array = PackedInt32Array()
## Mana by `Gem.mana_index`: red, blue, green, yellow.
var mana: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## E5: runs left by skill slot (engine, payoff, defence, flex). 0 means open.
var cooldowns: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## The run each cooldown was set in, -1 when never.
var cooldown_runs: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
## X1: by slot, the run in which a skill with an Extra turn step was last cast, -1 when never.
## Such a skill is cast once per run, so its slot stays shut while this equals the duel's run
## (`Statuses.slot_open`). A screen shows the slot closed for that reason when
## `extra_turn_cast_runs[slot] == SeatView.run`. Skills without an Extra turn step never set it.
var extra_turn_cast_runs: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
## E8: one Ward at most, no time limit.
var ward: bool = false
## E6: enemy runs Riposte still covers, counted at the end of this seat's runs.
var riposte_turns: int = 0
var riposte_run: int = -1
## E7: while above 0 this seat can't cast. Counted at the end of this seat's runs.
var daze_turns: int = 0
var daze_run: int = -1
## Hex on this seat: it gains no mana of `hex_colour`; the other seat gains it instead.
var hex_colour: int = Gem.NONE
var hex_turns: int = 0
var hex_run: int = -1
## M8: the turn number this seat's passive last fired in, -1 when never. Turns start at 1.
var passive_fired_turn: int = -1


## A fresh seat for a class: full HP, no mana, nothing on cooldown.
static func from_class(def: ClassDef) -> SeatData:
	var s: SeatData = SeatData.new()
	s.class_id = def.id
	s.hp = def.hp
	s.max_hp = def.hp
	s.affinity = def.affinity.duplicate()
	return s


func mana_of(colour: int) -> int:
	var i: int = Gem.mana_index(colour)
	if i < 0:
		return 0
	return mana[i]


func set_mana(colour: int, amount: int) -> void:
	var i: int = Gem.mana_index(colour)
	if i < 0:
		push_error("SeatData.set_mana: %d is not a mana colour" % colour)
		return
	mana[i] = amount


func has_affinity(colour: int) -> bool:
	return affinity.has(colour)


func is_dazed() -> bool:
	return daze_turns > 0


func has_riposte() -> bool:
	return riposte_turns > 0


func clone() -> SeatData:
	var s: SeatData = SeatData.new()
	s.class_id = class_id
	s.hp = hp
	s.max_hp = max_hp
	s.guard = guard
	s.affinity = affinity.duplicate()
	s.mana = mana.duplicate()
	s.cooldowns = cooldowns.duplicate()
	s.cooldown_runs = cooldown_runs.duplicate()
	s.extra_turn_cast_runs = extra_turn_cast_runs.duplicate()
	s.ward = ward
	s.riposte_turns = riposte_turns
	s.riposte_run = riposte_run
	s.daze_turns = daze_turns
	s.daze_run = daze_run
	s.hex_colour = hex_colour
	s.hex_turns = hex_turns
	s.hex_run = hex_run
	s.passive_fired_turn = passive_fired_turn
	return s


func equals(other: SeatData) -> bool:
	return other != null and to_dict() == other.to_dict()


func to_dict() -> Dictionary:
	return {"class_id": String(class_id), "hp": hp, "max_hp": max_hp, "guard": guard,
		"affinity": _ints(affinity), "mana": _ints(mana), "cooldowns": _ints(cooldowns),
		"cooldown_runs": _ints(cooldown_runs), "extra_turn_cast_runs": _ints(extra_turn_cast_runs), "ward": ward,
		"riposte_turns": riposte_turns, "riposte_run": riposte_run,
		"daze_turns": daze_turns, "daze_run": daze_run,
		"hex_colour": hex_colour, "hex_turns": hex_turns, "hex_run": hex_run,
		"passive_fired_turn": passive_fired_turn}


static func from_dict(d: Dictionary) -> SeatData:
	var s: SeatData = SeatData.new()
	s.class_id = StringName(str(d.get("class_id", "")))
	s.hp = int(d.get("hp", 0))
	s.max_hp = int(d.get("max_hp", 0))
	s.guard = int(d.get("guard", 0))
	s.affinity = _packed(d.get("affinity", []))
	s.mana = _packed(d.get("mana", [0, 0, 0, 0]))
	s.cooldowns = _packed(d.get("cooldowns", [0, 0, 0, 0]))
	s.cooldown_runs = _packed(d.get("cooldown_runs", [-1, -1, -1, -1]))
	s.extra_turn_cast_runs = _packed(d.get("extra_turn_cast_runs", [-1, -1, -1, -1]))
	s.ward = bool(d.get("ward", false))
	s.riposte_turns = int(d.get("riposte_turns", 0))
	s.riposte_run = int(d.get("riposte_run", -1))
	s.daze_turns = int(d.get("daze_turns", 0))
	s.daze_run = int(d.get("daze_run", -1))
	s.hex_colour = int(d.get("hex_colour", Gem.NONE))
	s.hex_turns = int(d.get("hex_turns", 0))
	s.hex_run = int(d.get("hex_run", -1))
	s.passive_fired_turn = int(d.get("passive_fired_turn", -1))
	return s


static func _ints(p: PackedInt32Array) -> Array:
	var out: Array = []
	for v: int in p:
		out.append(v)
	return out


static func _packed(v: Variant) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var a: Array = v
	for x: Variant in a:
		out.append(int(x))
	return out
