class_name GemStream
extends RefCounted
## One column's refill stream (rulings N1, N2). The shown next gem is stored, so it stays honest:
## a draw takes `next` first. Everything past `next` comes from `queue` (gems a test scripted),
## then from seeded draws `GemStream.seeded(seed_value, drawn, weights)` with `drawn` counting up.
## The draw mechanics live here so every caller shares them; `Refill` (task G1) seeds the streams
## of a board and wraps `draw` with the rules' weights.

var seed_value: int = 0
## Index of the next seeded draw. Seeded draws use indices 0, 1, 2, ... of `seed_value`.
var drawn: int = 0
## The gem the next-gem row shows for this column. NONE before `Refill.setup`.
var next: int = Gem.NONE
## Scripted gems that come after `next`, before any seeded draw. Empty in a real duel.
var queue: PackedInt32Array = PackedInt32Array()


static func make(seed_v: int, drawn_count: int, next_gem: int, scripted: PackedInt32Array = PackedInt32Array()) -> GemStream:
	var s: GemStream = GemStream.new()
	s.seed_value = seed_v
	s.drawn = drawn_count
	s.next = next_gem
	s.queue = scripted.duplicate()
	return s


## N2: the gem a stream with `stream_seed` gives at seeded index `index`, weighted in `Gem.ALL`
## order (red, blue, green, yellow, skull). NONE only when every weight is 0.
static func seeded(stream_seed: int, index: int, weights: PackedInt32Array) -> int:
	var i: int = SeedMix.pick_weighted(stream_seed, index, weights)
	if i < 0 or i >= Gem.ALL.size():
		return Gem.NONE
	return Gem.ALL[i]


## N1: returns the shown `next` gem and advances: the new `next` is the queue's first gem if
## any, otherwise the seeded gem at index `drawn`, and `drawn` goes up by one. A stream nobody
## set up (next NONE) first fills `next` the same way, so a draw never returns NONE.
func draw(weights: PackedInt32Array) -> int:
	if next == Gem.NONE:
		next = _advance(weights)
	var out: int = next
	next = _advance(weights)
	return out


## The next `count` gems a draw would give, first the shown one, without changing the stream.
func upcoming(count: int, weights: PackedInt32Array) -> PackedInt32Array:
	var probe: GemStream = clone()
	var out: PackedInt32Array = PackedInt32Array()
	for i: int in range(count):
		out.append(probe.draw(weights))
	return out


## Test hook: the column's upcoming gems become `gems`, first one shown next. Seeded draws
## resume after the last scripted gem, from the same `seed_value` and `drawn`.
func set_upcoming(gems: PackedInt32Array) -> void:
	if gems.is_empty():
		push_error("GemStream.set_upcoming: needs at least one gem")
		return
	next = gems[0]
	queue = gems.slice(1)


## For `sim_for`: every gem past the shown `next` is re-seeded from `new_seed`. `next` stays,
## the scripted queue is dropped (it is hidden information) and seeded draws restart at 0.
func reseed_hidden(new_seed: int) -> void:
	seed_value = new_seed
	drawn = 0
	queue = PackedInt32Array()


## A copy that shows `next` and nothing else: no seed, no draw count, no queue.
func public_copy() -> GemStream:
	return GemStream.make(0, 0, next)


func clone() -> GemStream:
	return GemStream.make(seed_value, drawn, next, queue)


func equals(other: GemStream) -> bool:
	return other != null and seed_value == other.seed_value and drawn == other.drawn and next == other.next and queue == other.queue


func to_dict() -> Dictionary:
	var q: Array[int] = []
	for g: int in queue:
		q.append(g)
	return {"seed": seed_value, "drawn": drawn, "next": next, "queue": q}


static func from_dict(d: Dictionary) -> GemStream:
	var q: PackedInt32Array = PackedInt32Array()
	var raw: Array = d.get("queue", [])
	for v: Variant in raw:
		q.append(int(v))
	return GemStream.make(int(d.get("seed", 0)), int(d.get("drawn", 0)), int(d.get("next", Gem.NONE)), q)


func _advance(weights: PackedInt32Array) -> int:
	if not queue.is_empty():
		var g: int = queue[0]
		queue = queue.slice(1)
		return g
	var s: int = GemStream.seeded(seed_value, drawn, weights)
	drawn += 1
	return s
