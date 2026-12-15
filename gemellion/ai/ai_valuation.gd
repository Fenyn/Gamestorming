extends RefCounted
## How one seat values what a line of gems gives it, for the AI (task G6). Private to `ai/`: load
## it by path. Built from an AI profile's numbers and the seat's class: mana by colour, weighted by
## what the kit's costs and its Hold and Per-held riders ask for; skulls by the damage they deal;
## the tempo of an Extra turn and a Surge; and a win. `ai_board_scan.gd` reads it. The AI builds
## one for the acting seat, and one for the enemy whose lines it counts as threats.

## Below this share of the kit's spending a colour still keeps some value.
const DEMAND_FLOOR: float = 0.25

## By `Gem.mana_index`: the value of one mana up to `target`, the target, and the seat's cap.
var unit: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
var target: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var cap: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## The share of `unit` one mana keeps between the target and the cap.
var over: float = 0.0
## By gem id, `Gem.NONE` to `Gem.SKULL`: the value of one gem of that kind in a line, at the
## seat's mana as it stands when the valuation is built.
var gem_value: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
var extra: float = 0.0
var surge: float = 0.0
var win: float = 0.0
## Skulls in one action that end the duel; 0 when skulls deal no damage.
var lethal_skulls: int = 0
var match_line: int = 3
var extra_line: int = 4
var surge_line: int = 5


## `seat`'s valuation in `state`. `mana_scale` is the value of one mana of a colour the kit spends
## an average share of; `colour_bias` (colour name -> factor) scales it per colour. `skull_value`
## is the value of one point of skull damage.
func setup(state: DuelState, seat: int, mana_scale: float, over_share: float, colour_bias: Dictionary,
		skull_value: float, extra_value: float, surge_value: float, win_value: float) -> void:
	var rules: GameRules = state.rules
	var def: ClassDef = state.classes[seat]
	var data: SeatData = state.seats[seat]
	over = over_share
	extra = extra_value
	surge = surge_value
	win = win_value
	match_line = rules.match_line
	extra_line = rules.extra_turn_line
	surge_line = rules.surge_line
	var spend: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
	var total: float = 0.0
	for skill: SkillDef in def.skills:
		for i: int in range(Gem.MANA_COUNT):
			spend[i] += float(skill.cost[i])
			total += float(skill.cost[i])
			target[i] = maxi(target[i], skill.cost[i])
		for step: Dictionary in skill.steps:
			_rider_targets(step, skill.cost)
	for i: int in range(Gem.MANA_COUNT):
		var colour: int = Gem.from_mana_index(i)
		cap[i] = Economy.cap_for(state, seat, colour)
		target[i] = mini(target[i], cap[i])
		var demand: float = 1.0
		if total > 0.0:
			demand = float(Gem.MANA_COUNT) * spend[i] / total
		var bias: float = float(colour_bias.get(Gem.name_of(colour), 1.0))
		unit[i] = mana_scale * maxf(demand, DEMAND_FLOOR) * bias
		var per_gem: int = rules.mana_per_gem
		if data.has_affinity(colour):
			per_gem += rules.affinity_bonus
		gem_value[colour] = float(per_gem) * marginal(i, data.mana[i])
	gem_value[Gem.SKULL] = float(rules.skull_damage) * skull_value
	var victim: SeatData = state.seats[DuelState.enemy_of(seat)]
	set_victim(victim.hp, victim.guard, rules.skull_damage)


## Sets `lethal_skulls` for a victim with `hp` and `guard` (E3: Guard takes damage first).
func set_victim(hp: int, guard: int, skull_damage: int) -> void:
	lethal_skulls = 0
	if skull_damage > 0:
		lethal_skulls = ceili(float(hp + guard) / float(skull_damage))


## The value of one more mana of colour `i` (a mana index) when the seat holds `held`.
func marginal(i: int, held: int) -> float:
	if held < target[i]:
		return unit[i]
	if held < cap[i]:
		return unit[i] * over
	return 0.0


## The value of holding `mana` (by mana index): full value up to each target, `over` of it up to
## the cap, nothing past the cap.
func mana_value(mana: PackedInt32Array) -> float:
	var v: float = 0.0
	for i: int in range(Gem.MANA_COUNT):
		var m: int = mini(mana[i], cap[i])
		if m <= target[i]:
			v += float(m) * unit[i]
		else:
			v += float(target[i]) * unit[i] + float(m - target[i]) * unit[i] * over
	return v


## A Hold rider raises its colour's target to the cost plus the amount held; a Per-held rider to
## the cost plus two steps of `per`.
func _rider_targets(step: Dictionary, cost: PackedInt32Array) -> void:
	var raw: Variant = step.get("riders", [])
	if typeof(raw) != TYPE_ARRAY:
		return
	var riders: Array = raw
	for r: Variant in riders:
		if typeof(r) != TYPE_DICTIONARY:
			continue
		var rider: Dictionary = r
		var i: int = Gem.mana_index(Gem.from_name(str(rider.get("colour", ""))))
		if i < 0:
			continue
		match str(rider.get("kind", "")):
			"hold":
				target[i] = maxi(target[i], cost[i] + int(rider.get("amount", 0)))
			"per_held":
				target[i] = maxi(target[i], cost[i] + 2 * int(rider.get("per", 0)))
