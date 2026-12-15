class_name MatchRecord
extends RefCounted
## One match: lines of one colour that share a gem, cleared together (rulings M1, M2).

## Every gem in the group, in reading order, each once.
var cells: Array[Vector2i] = []
var colour: int = Gem.NONE
## The longest straight line in the group (M2). An L of five has size 3.
var size: int = 0
## 1 for the first wave of a cascade (M4). 0 until the cascade sets it.
var wave: int = 0
## The seat this record scores for, -1 for nobody.
var scorer: int = -1


static func make(gem_cells: Array[Vector2i], gem_colour: int, longest: int, wave_number: int = 0, scoring_seat: int = -1) -> MatchRecord:
	var r: MatchRecord = MatchRecord.new()
	r.cells = gem_cells.duplicate()
	r.colour = gem_colour
	r.size = longest
	r.wave = wave_number
	r.scorer = scoring_seat
	return r


func clone() -> MatchRecord:
	return MatchRecord.make(cells, colour, size, wave, scorer)


func to_dict() -> Dictionary:
	var cs: Array = []
	for c: Vector2i in cells:
		cs.append([c.x, c.y])
	return {"cells": cs, "colour": colour, "size": size, "wave": wave, "scorer": scorer}


static func from_dict(d: Dictionary) -> MatchRecord:
	var cs: Array[Vector2i] = []
	var raw: Array = d.get("cells", [])
	for v: Variant in raw:
		var a: Array = v
		cs.append(Vector2i(int(a[0]), int(a[1])))
	return MatchRecord.make(cs, int(d.get("colour", Gem.NONE)), int(d.get("size", 0)), int(d.get("wave", 0)), int(d.get("scorer", -1)))
