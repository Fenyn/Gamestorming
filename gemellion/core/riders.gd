class_name Riders
extends RefCounted
## Riders (design section 4, ruling E13). Owner: task G4b. Static only. Rider kinds and the
## resolved step keys are listed in `docs/api.md`.

## The owner flips this when its own tests pass; tests in other modules that call this one pend
## until then.
const IMPLEMENTED: bool = true

const ADDS_FIELDS: Dictionary = {"amount": "amount", "cells": "extra_cells", "turns": "turns"}


## A copy of `step` with its "riders" list applied and removed. Each bonus is added to the field
## its `adds` names ("amount" -> amount, "cells" -> extra_cells, "turns" -> turns). A missing
## `extra_cells` counts as 0. `amount` and `turns` are always written on a step a rider adds to,
## because the class loader refuses a file without them (`docs/api.md` section 3, R1). A Hold
## that is not met sets "skip": true. Mana riders read `ctx.mana` (the
## caster's mana right after paying, E13, rounding down); an `each` rider reads `ctx.count`;
## count riders read the board now. A step with no riders comes back as an equal copy. Never
## changes the duel and never emits.
static func resolve(step: Dictionary, ctx: ResolveCtx) -> Dictionary:
	var out: Dictionary = step.duplicate(true)
	out.erase("riders")
	var list: Variant = step.get("riders", [])
	if typeof(list) != TYPE_ARRAY:
		return out
	var riders: Array = list
	for r: Variant in riders:
		var rider: Dictionary = r
		if str(rider.get("kind", "")) == "hold":
			if not hold_met(rider, ctx.mana):
				out["skip"] = true
			continue
		var field: String = str(ADDS_FIELDS.get(str(rider.get("adds", "")), ""))
		if field == "":
			continue
		out[field] = int(out.get(field, 0)) + bonus(rider, ctx)
	return out


## Hold N [colour]: true when `mana` holds at least the rider's `amount` of its `colour`.
static func hold_met(rider: Dictionary, mana: PackedInt32Array) -> bool:
	return _held(rider, mana) >= int(rider.get("amount", 0))


## The bonus one non-Hold rider adds, before it is added to the field its `adds` names.
static func bonus(rider: Dictionary, ctx: ResolveCtx) -> int:
	var amount: int = int(rider.get("amount", 0))
	match str(rider.get("kind", "")):
		"per_held":
			var per: int = int(rider.get("per", 0))
			if per < 1:
				return 0
			@warning_ignore("integer_division")
			return (_held(rider, ctx.mana) / per) * amount
		"each":
			return ctx.count * amount
	return 0


static func _held(rider: Dictionary, mana: PackedInt32Array) -> int:
	var i: int = Gem.mana_index(Gem.from_name(str(rider.get("colour", ""))))
	if i < 0 or i >= mana.size():
		return 0
	return mana[i]
