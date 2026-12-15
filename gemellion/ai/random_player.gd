class_name RandomPlayer
extends DuelPlayer
## Picks a uniformly random legal option. Owner: task G5b. Seeded through `SeedMix` with its own
## counter, never the global RNG, so the same seed and duel give the same picks.

## The owner flips this when its own tests pass; tests in other modules that call this one pend
## until then.
const IMPLEMENTED: bool = true

var seed_value: int = 0
var picks: int = 0


func _init(player_seed: int = 0) -> void:
	seed_value = player_seed


## `SeedMix.roll(seed_value, picks, n)` over `referee.options_for(seat)`, then `picks` + 1.
## {} when there are no options.
func choose(referee: Referee, seat: int) -> Dictionary:
	var opts: Array[Dictionary] = referee.options_for(seat)
	if opts.is_empty():
		return {}
	var pick: Dictionary = opts[SeedMix.roll(seed_value, picks, opts.size())]
	picks += 1
	return pick
