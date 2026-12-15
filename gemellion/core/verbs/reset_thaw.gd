extends RefCounted
## Every Stone's thaw count resets (Mason's passive, ruling E16). Owner: task G4a. No
## class_name; reached through `VerbRegistry`. Step keys: board.


## `Marks.reset_thaw(ctx.data_for(step), ctx.state.rules.stone_turns, ctx.state.run, ctx.events)`.
## Counts only change, so it does not call `ctx.touch` and no cascade follows.
static func apply(ctx: ResolveCtx, step: Dictionary) -> void:
	if bool(step.get("skip", false)):
		return
	Marks.reset_thaw(ctx.data_for(step), ctx.state.rules.stone_turns, ctx.state.run, ctx.events)
