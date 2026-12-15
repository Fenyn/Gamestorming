extends RefCounted
## Daze (design section 4, ruling E7). Owner: task G4a. No class_name; reached through
## `VerbRegistry`. Step keys: target, turns (optional; `rules.daze_turns` when missing).


## `Statuses.apply_daze(ctx.state, ctx.seat_for(step), turns, ctx.events)`.
static func apply(ctx: ResolveCtx, step: Dictionary) -> void:
	if bool(step.get("skip", false)):
		return
	var turns: int = int(step.get("turns", ctx.state.rules.daze_turns))
	Statuses.apply_daze(ctx.state, ctx.seat_for(step), turns, ctx.events)
