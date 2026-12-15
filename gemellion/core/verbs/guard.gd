extends RefCounted
## Guard N (design section 4, ruling E4). Owner: task G4a. No class_name; reached through
## `VerbRegistry`. Step keys: target, amount.


## `Economy.add_guard(ctx.state, ctx.seat_for(step), amount, ctx.events)`.
static func apply(ctx: ResolveCtx, step: Dictionary) -> void:
	if bool(step.get("skip", false)):
		return
	Economy.add_guard(ctx.state, ctx.seat_for(step), int(step.get("amount", 0)), ctx.events)
