extends RefCounted
## Convert [area] to [X] (design section 4, ruling K9). Owner: task G4a. No class_name; reached
## through `VerbRegistry`. Step keys: board, area, to ("stone", "lock", "fuse" or "skull"),
## turns (optional for stone and lock: `rules.mark_turns` when missing; required for fuse),
## extra_cells (from riders).


## Cells: `Areas.cells(step.area, ctx.anchor, ctx.data_for(step), ctx.pattern(), extra_cells)`.
## To a mark: `Marks.place` on every non-empty cell with `ctx.state.run`, replacing any mark (K9).
## To skull: every cell that is not a Stone becomes a skull and keeps its Lock or Fuse; emits one
## `converted` {cells, gem} with the changed cells, seat = the board's owner. Ends with
## `ctx.touch(ctx.board_for(step), changed cells)`, an empty list when nothing changed.
static func apply(ctx: ResolveCtx, step: Dictionary) -> void:
	if bool(step.get("skip", false)):
		return
	var board: int = ctx.board_for(step)
	var data: BoardData = ctx.data_for(step)
	var area: Dictionary = step.get("area", {})
	var extra_cells: int = int(step.get("extra_cells", 0))
	var cells: Array[Vector2i] = Areas.cells(area, ctx.anchor, data, ctx.pattern(), extra_cells)
	var to: String = str(step.get("to", ""))
	var changed: Array[Vector2i] = []
	if to == "skull":
		for v: Vector2i in cells:
			var cell: Cell = data.at(v)
			if cell.is_empty() or cell.is_stone() or cell.gem == Gem.SKULL:
				continue
			cell.gem = Gem.SKULL
			changed.append(v)
		if not changed.is_empty():
			ctx.events.add(GameEvent.CONVERTED, board, board, {"cells": changed.duplicate(), "gem": Gem.SKULL})
	else:
		var mark: int = Mark.from_name(to)
		var turns: int = int(step.get("turns", ctx.state.rules.mark_turns(mark)))
		for v: Vector2i in cells:
			if data.at(v).is_empty():
				continue
			Marks.place(data, v, mark, turns, ctx.state.run, ctx.events)
			changed.append(v)
	ctx.touch(board, changed)
