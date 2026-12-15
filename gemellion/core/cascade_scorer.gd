class_name CascadeScorer
extends RefCounted
## Who a cascade scores for and what scoring does. This base scores for nobody: it is the
## scorer for enemy boards, reflected steps, thaws and blasts (rulings K11, contracts section 7).
## `Economy.scorer(state, seat)` returns the subclass the engine uses for a seat's own action.
## Tests may subclass it to record calls.

## The scoring seat, -1 for nobody. `Board.cascade` copies it into every record and only calls
## `score` when it is 0 or 1.
var seat: int = -1


func _init(scoring_seat: int = -1) -> void:
	seat = scoring_seat


## Called once per record, in record order, after the wave's cells are removed and before the
## board falls. Returns false to stop the cascade at once because the duel ended (E17).
func score(_record: MatchRecord, _sink: EventSink) -> bool:
	return true


static func nobody() -> CascadeScorer:
	return CascadeScorer.new(-1)
