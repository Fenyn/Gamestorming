class_name SeedMix
extends RefCounted
## Integer-only seeded randomness. Every random choice in the core is a pure function of a seed
## and a counter, so cloning a stream copies two ints and nothing touches the global RNG.
## All results are in 0 .. 2^32-1. GDScript refuses `>>` on negative ints, so inputs are folded
## to 32 bits before any shift.

const MASK32: int = 0xFFFFFFFF


## A 32-bit integer hash with good avalanche (lowbias32 family). Both multipliers are below 2^31,
## so a 32-bit input times either stays below 2^63 and never overflows.
static func hash32(x: int) -> int:
	var v: int = x & MASK32
	v ^= v >> 16
	v = (v * 0x21f0aaad) & MASK32
	v ^= v >> 15
	v = (v * 0x735a2d97) & MASK32
	v ^= v >> 15
	return v


## Any int, negative or wider than 32 bits, folded to a non-negative 32-bit value.
static func fold(x: int) -> int:
	var lo: int = x & MASK32
	var hi: int = (x & 0x7FFFFFFF00000000) >> 32
	if x < 0:
		hi |= 0x80000000
	return hash32(lo ^ hash32(hi))


## A new seed from a seed and a salt. Different salts give unrelated seeds.
static func derive(seed_value: int, salt: int) -> int:
	var a: int = hash32(fold(seed_value))
	var b: int = hash32(fold(salt) ^ 0x9e3779b9)
	return hash32(a ^ b)


## The `index`-th roll of the stream `seed_value`, in 0 .. n-1. n must be at least 1.
static func roll(seed_value: int, index: int, n: int) -> int:
	if n <= 0:
		push_error("SeedMix.roll: n must be at least 1")
		return 0
	return derive(seed_value, index) % n


## The `index`-th weighted pick of the stream: an index into `weights`. Weights are
## non-negative ints with a positive sum. Returns -1 when the sum is not positive.
static func pick_weighted(seed_value: int, index: int, weights: PackedInt32Array) -> int:
	var total: int = 0
	for w: int in weights:
		total += maxi(w, 0)
	if total <= 0:
		push_error("SeedMix.pick_weighted: weights sum to zero")
		return -1
	var r: int = derive(seed_value, index) % total
	for i: int in range(weights.size()):
		var w: int = maxi(weights[i], 0)
		if r < w:
			return i
		r -= w
	return weights.size() - 1


## A Fisher-Yates shuffle of `values` driven by `seed_value`. Returns a new array.
static func shuffled(values: PackedInt32Array, seed_value: int) -> PackedInt32Array:
	var out: PackedInt32Array = values.duplicate()
	var k: int = 0
	for i: int in range(out.size() - 1, 0, -1):
		var j: int = roll(seed_value, k, i + 1)
		k += 1
		var tmp: int = out[i]
		out[i] = out[j]
		out[j] = tmp
	return out
