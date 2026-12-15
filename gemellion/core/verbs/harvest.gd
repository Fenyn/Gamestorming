extends RefCounted
## Harvest [area] (design section 4, rulings E12, K10). Owner: task G4a. No class_name; reached
## through `VerbRegistry`. Step keys: board ("own"), area, extra_cells.


## Reads the area's cells first, then removes every non-empty one with `Board.remove` (reason
## harvest; Stones and marks go too, no blast). Then, when `ctx.scorer_for(step)` is a seat, scores
## the removed gems by colour in `Gem.ALL` order (red, blue, green, yellow, skull) through
## `Economy.score_gems` with from harvest: a Stone gives nothing, a Locked or Fused gem gives its
## colour (K10). Stops when `ctx.state.over` (E17). The removal is not a match: no Extra turn or
## Surge from it (E12); the cascade the engine runs afterwards counts from wave 1. Ends with
## `ctx.touch(ctx.board_for(step), removed cells)`.
static func apply(ctx: ResolveCtx, step: Dictionary) -> void:
	if bool(step.get("skip", false)):
		return
	var board: int = ctx.board_for(step)
	var data: BoardData = ctx.data_for(step)
	var area: Dictionary = step.get("area", {})
	var extra_cells: int = int(step.get("extra_cells", 0))
	var cells: Array[Vector2i] = Areas.cells(area, ctx.anchor, data, ctx.pattern(), extra_cells)
	var by_gem: Dictionary = {}
	for v: Vector2i in cells:
		var cell: Cell = data.at(v)
		if cell.is_empty() or cell.is_stone():
			continue
		by_gem[cell.gem] = int(by_gem.get(cell.gem, 0)) + 1
	var removed: Array[Vector2i] = Board.remove(data, cells, GameEvent.REMOVED_HARVEST, ctx.events)
	var scorer: int = ctx.scorer_for(step)
	if scorer >= 0:
		for g: int in Gem.ALL:
			if ctx.state.over:
				break
			var n: int = int(by_gem.get(g, 0))
			if n > 0:
				Economy.score_gems(ctx.state, scorer, g, n, GameEvent.MANA_HARVEST, ctx.events)
	ctx.touch(board, removed)
