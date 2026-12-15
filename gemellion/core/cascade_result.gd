class_name CascadeResult
extends RefCounted
## What `Board.cascade` hands back to the engine. The engine ORs `extra_turn` and `surge` into
## the turn's flags; it never reads them off events.

## How many waves matched. 0 when nothing matched.
var waves: int = 0
## Every record in order, with `wave` and `scorer` set.
var records: Array[MatchRecord] = []
## Every cell a match removed, wave by wave, each wave in reading order. A position can appear
## once per wave.
var removed: Array[Vector2i] = []
## The longest line in any wave.
var longest: int = 0
## M5: a line of `extra_turn_line` or more matched while the scorer was a seat.
var extra_turn: bool = false
## M7: a line of `surge_line` or more, or wave `surge_waves`, while the scorer was a seat.
var surge: bool = false
## E17: the scorer stopped the cascade because the duel ended. Nothing after it resolved.
var stopped: bool = false
