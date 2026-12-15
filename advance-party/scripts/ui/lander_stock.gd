## The lander's fluid stock as the HUD shows it, and the falls worth a notice. A fluid reads low at
## or under its rules.lander_low line and empty at nothing. It reports once as it falls to low or
## to empty, and again only after it has climbed one full refill of the meter it feeds above that
## line, so a stock that hovers at a line while pipes trickle in and refills draw out reports it
## once. Amounts compare as shown, so a part refill that leaves a sliver reads as empty.
extends RefCounted

const UiText = preload("res://scripts/ui/ui_text.gd")

const OK: int = 0
const LOW: int = 1
const EMPTY: int = 2

## Fluid id to the amount at or under which it reads low, from rules.lander_low. A fluid with no
## line reads low only when empty.
var low: Dictionary = {}
## Fluid id to the worst level reported and not yet climbed back from.
var _told: Dictionary = {}


## Fluid id to amount in the lander, in the order of rules.lander_stock; {} with no lander.
static func amounts(sim: Sim) -> Dictionary:
	var out: Dictionary = {}
	if sim == null or sim.lander_id() == 0:
		return out
	var fluids: Dictionary = sim.machine_view(sim.lander_id()).get("fluids", {})
	for f: Variant in sim.data.rules.lander_stock:
		out[StringName(f)] = float(fluids.get(StringName(f), 0.0))
	return out


## Fluid id to what one full refill of the meter it feeds costs: a full air tank in Oxygen, a full
## water meter in Water.
static func margins(sim: Sim) -> Dictionary:
	var out: Dictionary = {}
	if sim == null:
		return out
	var rules: GameData.RulesDef = sim.data.rules
	var meters: Dictionary = sim.meters()
	for m: Variant in UiText.METER_FLUIDS:
		var fluid: StringName = UiText.METER_FLUIDS[m]
		match StringName(m):
			&"air":
				var air: Dictionary = meters.get("air", {})
				out[fluid] = float(air.get("full_seconds", 0.0)) * rules.oxygen_per_air_second
			&"water":
				out[fluid] = rules.water_per_full_meter
	return out


static func shown(amount: float) -> float:
	return float(int(UiText.amount(amount)))


static func level_of(amount: float, line: float) -> int:
	var s: float = shown(amount)
	if s <= 0.0:
		return EMPTY
	return LOW if s <= line else OK


func line(fluid: StringName) -> float:
	return float(low.get(fluid, 0.0))


func level(fluid: StringName, amount: float) -> int:
	return level_of(amount, line(fluid))


## Takes the lines from `sim`'s data and the levels now as known without reporting them, for a new
## or loaded game.
func prime(sim: Sim) -> void:
	low = sim.data.rules.lander_low.duplicate() if sim != null else {}
	_told.clear()
	var now: Dictionary = amounts(sim)
	for f: Variant in now:
		_told[f] = level(StringName(f), float(now[f]))


## [fluid id, LOW or EMPTY] for each fluid that has just fallen to a level it has not reported
## since it last climbed clear.
func falls(sim: Sim) -> Array:
	var out: Array = []
	var now: Dictionary = amounts(sim)
	var margin: Dictionary = margins(sim)
	for f: Variant in now:
		var fluid: StringName = StringName(f)
		var amount: float = float(now[f])
		var s: float = shown(amount)
		var gap: float = float(margin.get(fluid, 0.0))
		var told: int = int(_told.get(fluid, OK))
		if told == EMPTY and s > 0.0 and s >= gap:
			told = LOW
		if told == LOW and s > line(fluid) and s >= line(fluid) + gap:
			told = OK
		var l: int = level(fluid, amount)
		if l > told:
			out.append([fluid, l])
			told = l
		_told[fluid] = told
	return out
