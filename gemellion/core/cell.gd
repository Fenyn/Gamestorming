class_name Cell
extends RefCounted
## One board cell. A Stone keeps the gem it covers in `gem` (ruling K3), so a crack or a thaw
## only clears the mark. An empty cell has gem NONE and no mark.

var gem: int = Gem.NONE
var mark: int = Mark.NONE
## The mark's count: Stone thaw, Lock or Fuse. Counted in the board owner's runs (ruling K1).
var turns: int = 0
## The duel run the mark was placed in, -1 when unknown. A mark never ticks at the end of the
## run it was placed in (ruling T1).
var applied_run: int = -1


static func make(gem_id: int, mark_id: int = Mark.NONE, mark_turns: int = 0, run: int = -1) -> Cell:
	var c: Cell = Cell.new()
	c.gem = gem_id
	c.mark = mark_id
	c.turns = mark_turns
	c.applied_run = run
	return c


func is_empty() -> bool:
	return gem == Gem.NONE


func has_mark() -> bool:
	return mark != Mark.NONE


func is_stone() -> bool:
	return mark == Mark.STONE


## Empties the cell: no gem, no mark.
func clear() -> void:
	gem = Gem.NONE
	clear_mark()


## Removes the mark and keeps the gem (a crack, a thaw, an expired Lock).
func clear_mark() -> void:
	mark = Mark.NONE
	turns = 0
	applied_run = -1


func copy_from(other: Cell) -> void:
	gem = other.gem
	mark = other.mark
	turns = other.turns
	applied_run = other.applied_run


func clone() -> Cell:
	return Cell.make(gem, mark, turns, applied_run)


func equals(other: Cell) -> bool:
	return other != null and gem == other.gem and mark == other.mark and turns == other.turns and applied_run == other.applied_run


func to_dict() -> Dictionary:
	return {"gem": gem, "mark": mark, "turns": turns, "run": applied_run}


static func from_dict(d: Dictionary) -> Cell:
	return Cell.make(int(d.get("gem", Gem.NONE)), int(d.get("mark", Mark.NONE)), int(d.get("turns", 0)), int(d.get("run", -1)))
