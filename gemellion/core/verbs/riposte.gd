extends RefCounted
## Riposte. Lasts N (design section 4, rulings E6, E10). Owner: task G4a. No class_name; reached
## through `VerbRegistry`. Step keys: target ("self"), turns.


## `Statuses.apply_riposte(ctx.state, ctx.seat_for(step), turns, ctx.events)`.
static func apply(ctx: ResolveCtx, step: Dictionary) -> void:
	if bool(step.get("skip", false)):
		return
	Statuses.apply_riposte(ctx.state, ctx.seat_for(step), int(step.get("turns", 1)), ctx.events)
