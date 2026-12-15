class_name SeatView
extends RefCounted
## What one seat may see, for a screen or the wire. Owner: task G5b. Both boards and both
## next-gem rows are public (N1); stream seeds, draw counts, scripted queues, the reshuffle source
## and the duel's `seed_value` never are, in the view or in `to_dict`. If a screen needs more,
## extend this view.

## The owner flips this when its own tests pass; tests in other modules that call this one pend
## until then.
const IMPLEMENTED: bool = true

var seat: int = 0
var active: int = 0
var turn: int = 0
var run: int = 0
var over: bool = false
var winner: int = -1
var class_ids: Array[StringName] = []
## `BoardData.public_copy` of each board, by seat.
var boards: Array[BoardData] = []
## Copies of both seats' numbers, by seat. All of them are public.
var seats: Array[SeatData] = []
## `Duel.options(seat)` when it is this seat's turn, else empty.
var options: Array[Dictionary] = []


## The view of `state` for `seat`, carrying `seat_options`.
static func build(state: DuelState, for_seat: int, seat_options: Array[Dictionary]) -> SeatView:
	var v: SeatView = SeatView.new()
	v.seat = for_seat
	v.active = state.active
	v.turn = state.turn
	v.run = state.run
	v.over = state.over
	v.winner = state.winner if state.over else -1
	for c: ClassDef in state.classes:
		v.class_ids.append(c.id)
	for b: BoardData in state.boards:
		v.boards.append(b.public_copy())
	for s: SeatData in state.seats:
		v.seats.append(s.clone())
	for o: Dictionary in seat_options:
		v.options.append(o.duplicate(true))
	return v


## A wire form with no StringNames or Vector2i, as `GameEvent.to_dict` does.
func to_dict() -> Dictionary:
	var ids: Array = []
	for id: StringName in class_ids:
		ids.append(String(id))
	var bs: Array = []
	for b: BoardData in boards:
		var cs: Array = []
		for c: Cell in b.cells:
			cs.append(c.to_dict())
		var next: Array = []
		for g: int in b.next_row():
			next.append(g)
		bs.append({"cols": b.cols, "rows": b.rows, "owner": b.owner, "cells": cs, "next": next})
	var ss: Array = []
	for s: SeatData in seats:
		ss.append(s.to_dict())
	var opts: Array = []
	for o: Dictionary in options:
		opts.append(o.duplicate(true))
	return {"seat": seat, "active": active, "turn": turn, "run": run, "over": over, "winner": winner,
		"class_ids": ids, "boards": bs, "seats": ss, "options": opts}


static func from_dict(d: Dictionary) -> SeatView:
	var v: SeatView = SeatView.new()
	v.seat = int(d.get("seat", 0))
	v.active = int(d.get("active", 0))
	v.turn = int(d.get("turn", 0))
	v.run = int(d.get("run", 0))
	v.over = bool(d.get("over", false))
	v.winner = int(d.get("winner", -1))
	var ids: Array = d.get("class_ids", [])
	for id: Variant in ids:
		v.class_ids.append(StringName(str(id)))
	var bs: Array = d.get("boards", [])
	for raw: Variant in bs:
		var bd: Dictionary = raw
		var b: BoardData = BoardData.make(int(bd.get("cols", 0)), int(bd.get("rows", 0)), int(bd.get("owner", 0)))
		var cs: Array = bd.get("cells", [])
		for i: int in range(mini(cs.size(), b.cells.size())):
			var cd: Dictionary = cs[i]
			b.cells[i] = Cell.from_dict(cd)
		var next: Array = bd.get("next", [])
		for i: int in range(mini(next.size(), b.streams.size())):
			b.streams[i].next = int(next[i])
		v.boards.append(b)
	var ss: Array = d.get("seats", [])
	for raw: Variant in ss:
		var sd: Dictionary = raw
		v.seats.append(SeatData.from_dict(sd))
	var opts: Array = d.get("options", [])
	for raw: Variant in opts:
		var od: Dictionary = raw
		v.options.append(Commands.normalize(od))
	return v
