class_name DuelPlayer
extends RefCounted
## The interface every player behind a seat shares: the random player, the AI, a scripted test
## player. Subclasses override `choose`.


## One of `referee.options_for(seat)`, never a command built by hand. Called only when it is
## `seat`'s turn. A player learns about the duel through `options_for`, `view_for` and `sim_for`
## only. The referee keeps the real duel private.
func choose(referee: Referee, seat: int) -> Dictionary:
	push_error("DuelPlayer.choose: override this")
	return {}
