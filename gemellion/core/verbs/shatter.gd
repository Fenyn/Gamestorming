extends RefCounted
## Shatter [area] (design section 4, ruling K10). Owner: task G4a. No class_name; reached
## through `VerbRegistry`. Step keys: board, area, extra_cells.


## Removes every non-empty cell of `Areas.cells(...)` on `ctx.data_for(step)` with `Board.remove`
## (reason shatter; Stones and marks go too, a Fuse without a blast). Nobody gains anything. Ends
## with `ctx.touch(ctx.board_for(step), removed cells)`, so an `each` rider on a later step counts
## them (Rubble: Strike 3 each).
static func apply(ctx: ResolveCtx, step: Dictionary) -> void:
	if bool(step.get("skip", false)):
		return
	var board: int = ctx.board_for(step)
	var data: BoardData = ctx.data_for(step)
	var area: Dictionary = step.get("area", {})
	var extra_cells: int = int(step.get("extra_cells", 0))
	var cells: Array[Vector2i] = Areas.cells(area, ctx.anchor, data, ctx.pattern(), extra_cells)
	var removed: Array[Vector2i] = Board.remove(data, cells, GameEvent.REMOVED_SHATTER, ctx.events)
	ctx.touch(board, removed)
