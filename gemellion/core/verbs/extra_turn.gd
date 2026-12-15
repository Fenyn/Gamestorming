extends RefCounted
## Extra turn (design section 4, rulings M6, M8). Owner: task G4a. No class_name; reached
## through `VerbRegistry`. Step keys: target ("self").


## Sets `ctx.grant_extra_turn`. Emits nothing: the engine emits the turn's one `extra_turn`.
static func apply(ctx: ResolveCtx, step: Dictionary) -> void:
	if bool(step.get("skip", false)):
		return
	ctx.grant_extra_turn = true
