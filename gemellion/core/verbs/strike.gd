extends RefCounted
## Strike N (design section 4, rulings E3, E17). Owner: task G4a. No class_name; reached through
## `VerbRegistry`. Step keys: target, amount.


## `Economy.damage(ctx.state, ctx.seat_for(step), amount, GameEvent.DAMAGE_STRIKE, ctx.events)`.
static func apply(ctx: ResolveCtx, step: Dictionary) -> void:
	if bool(step.get("skip", false)):
		return
	Economy.damage(ctx.state, ctx.seat_for(step), int(step.get("amount", 0)), GameEvent.DAMAGE_STRIKE, ctx.events)
