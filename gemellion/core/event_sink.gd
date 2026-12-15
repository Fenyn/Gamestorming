class_name EventSink
extends RefCounted
## Where every module appends events. The engine sets `cause` before an action, a step or a
## tick; `Board.cascade` sets `wave` while it runs and puts it back to 0. Modules call `add` and
## never stamp cause or wave themselves.

var cause: StringName = &""
var wave: int = 0
var events: Array[GameEvent] = []


func add(type: StringName, seat: int, board: int, data: Dictionary = {}) -> GameEvent:
	var e: GameEvent = GameEvent.make(type, seat, board, cause, wave, data)
	events.append(e)
	return e


## Every event since the last take, oldest first. The sink is empty afterwards.
func take() -> Array[GameEvent]:
	var out: Array[GameEvent] = events
	events = []
	return out


func count() -> int:
	return events.size()


## The events of one type, oldest first, without taking them.
func of_type(type: StringName) -> Array[GameEvent]:
	var out: Array[GameEvent] = []
	for e: GameEvent in events:
		if e.type == type:
			out.append(e)
	return out
