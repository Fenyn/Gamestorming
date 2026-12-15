class_name Commands
extends RefCounted
## Builders and readers for command Dictionaries, the only form a command takes (contracts
## section 6): {"type": "swap", "a": [c, r], "b": [c, r]} and {"type": "cast", "slot": 0..3,
## "anchor": [c, r]}, with `anchor` left out for a skill with no target, and {"type": "pass"}
## (ruling M9a), which `Duel.options` offers only when the seat can neither swap nor cast. Cells
## are int arrays so the same Dictionary goes over the wire.

const TYPE_KEY: String = "type"
const SWAP: String = "swap"
const CAST: String = "cast"
const PASS: String = "pass"


static func swap(a: Vector2i, b: Vector2i) -> Dictionary:
	return {"type": SWAP, "a": [a.x, a.y], "b": [b.x, b.y]}


static func cast(slot: int, anchor: Vector2i = ResolveCtx.NO_ANCHOR) -> Dictionary:
	var d: Dictionary = {"type": CAST, "slot": slot}
	if anchor != ResolveCtx.NO_ANCHOR:
		d["anchor"] = [anchor.x, anchor.y]
	return d


## M9a. Named `pass_turn` because `pass` is a GDScript keyword.
static func pass_turn() -> Dictionary:
	return {"type": PASS}


static func type_of(cmd: Dictionary) -> String:
	return str(cmd.get(TYPE_KEY, ""))


static func is_swap(cmd: Dictionary) -> bool:
	return type_of(cmd) == SWAP


static func is_cast(cmd: Dictionary) -> bool:
	return type_of(cmd) == CAST


static func is_pass(cmd: Dictionary) -> bool:
	return type_of(cmd) == PASS


## The cell under `key`, or `ResolveCtx.NO_ANCHOR` when it is missing or malformed.
static func cell(cmd: Dictionary, key: String) -> Vector2i:
	var v: Variant = cmd.get(key, null)
	if typeof(v) == TYPE_VECTOR2I:
		return v
	if typeof(v) != TYPE_ARRAY:
		return ResolveCtx.NO_ANCHOR
	var a: Array = v
	if a.size() != 2:
		return ResolveCtx.NO_ANCHOR
	return Vector2i(int(a[0]), int(a[1]))


static func slot_of(cmd: Dictionary) -> int:
	return int(cmd.get("slot", -1))


static func has_anchor(cmd: Dictionary) -> bool:
	return cmd.has("anchor")


## The canonical form of a command: known keys only, ints everywhere (JSON gives floats), and a
## swap's `a` first in reading order. {} when it is not a well-formed command.
static func normalize(cmd: Dictionary) -> Dictionary:
	if is_swap(cmd):
		var a: Vector2i = cell(cmd, "a")
		var b: Vector2i = cell(cmd, "b")
		if a == ResolveCtx.NO_ANCHOR or b == ResolveCtx.NO_ANCHOR:
			return {}
		if BoardData.reading_less(b, a):
			return swap(b, a)
		return swap(a, b)
	if is_cast(cmd):
		if typeof(cmd.get("slot", null)) != TYPE_INT and typeof(cmd.get("slot", null)) != TYPE_FLOAT:
			return {}
		if has_anchor(cmd):
			var at: Vector2i = cell(cmd, "anchor")
			if at == ResolveCtx.NO_ANCHOR:
				return {}
			return cast(slot_of(cmd), at)
		return cast(slot_of(cmd))
	if is_pass(cmd):
		return pass_turn()
	return {}


## True when both are the same command once normalized.
static func same(x: Dictionary, y: Dictionary) -> bool:
	var nx: Dictionary = normalize(x)
	return not nx.is_empty() and nx == normalize(y)
