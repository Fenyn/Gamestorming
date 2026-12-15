class_name Refill
extends RefCounted
## The per-column refill streams of a board (rulings N1, N2). Owner: task G1. Static only. The
## data and the draw mechanics live in `GemStream`; this module seeds a board's streams and
## passes the rules' weights.

## The owner flips this when its own tests pass; tests in other modules that call this one pend
## until then.
const IMPLEMENTED: bool = true

## Column seeds use salts 0 .. cols-1; the reshuffle source uses this one, which no column has.
const _SHUFFLE_SALT: int = -1


## Seeds every column's stream and the reshuffle source from one seed. Column `c` gets the seed
## `SeedMix.derive(seed_value, c)` (or another pure derivation), `drawn` 0, and its first seeded
## gem as `next`, so `drawn` ends at 1. The reshuffle source gets its own derived seed and
## `shuffle_count` 0. The same arguments always give the same streams.
static func setup(data: BoardData, seed_value: int, rules: GameRules) -> void:
	data.streams.resize(data.cols)
	for c: int in range(data.cols):
		var s: int = SeedMix.derive(seed_value, c)
		data.streams[c] = GemStream.make(s, 1, GemStream.seeded(s, 0, rules.gem_weights))
	data.shuffle_seed = SeedMix.derive(seed_value, _SHUFFLE_SALT)
	data.shuffle_count = 0


## The gem the next-gem row shows for `col`, without drawing. Same as `data.next_gem(col)`.
static func peek(data: BoardData, col: int) -> int:
	return data.next_gem(col)


## N1: `data.streams[col].draw(rules.gem_weights)`: the shown gem, then the stream advances.
static func draw(data: BoardData, col: int, rules: GameRules) -> int:
	if col < 0 or col >= data.streams.size():
		push_error("Refill.draw: column %d is off the board" % col)
		return Gem.NONE
	return data.streams[col].draw(rules.gem_weights)


## N2: `GemStream.seeded(stream_seed, index, rules.gem_weights)`.
static func seeded_gem(stream_seed: int, index: int, rules: GameRules) -> int:
	return GemStream.seeded(stream_seed, index, rules.gem_weights)


## For `Referee.sim_for`: column `c` gets `streams[c].reseed_hidden(SeedMix.derive(sample_seed, c))`
## (or another pure derivation that differs per column), and the reshuffle source gets a seed
## derived from `sample_seed` with `shuffle_count` 0. The next-gem row does not change, and the
## same `sample_seed` always gives the same hidden future.
static func reseed_hidden(data: BoardData, sample_seed: int) -> void:
	for c: int in range(data.streams.size()):
		data.streams[c].reseed_hidden(SeedMix.derive(sample_seed, c))
	data.shuffle_seed = SeedMix.derive(sample_seed, _SHUFFLE_SALT)
	data.shuffle_count = 0
