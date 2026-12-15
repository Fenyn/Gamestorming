## Base for the five stage moments: blue_sky, clouds, soft_suit, thaw and first_rain.
##
## Callers
## - Add the moment to the tree, then call play() or set_reached().
## - play() runs once over `duration` seconds while the player keeps control. It emits
##   sting_cue at `sting_time` seconds, then finished at the end. A second play(), or a play()
##   after set_reached(), does nothing.
## - set_reached() jumps to the end state with no animation and emits nothing. Use it for a
##   loaded save, or to cut a running moment short.
## - reset() puts the moment back to its start state, ready to play again, and emits nothing.
##   Use it for a new game, when the stage has not fired.
## - The moment does not wait for daylight itself. When needs_daylight is true and the sun is
##   down, the caller holds play() until the sun factor is above 0 (ruling 37). The stage's
##   unlock fires at once.
##
## Subclasses
## - Override _apply(t), where t runs from 0 to 1 across the duration. _apply(1.0) must leave
##   the full end state, because set_reached() calls nothing else. Read `duration` to turn t
##   into seconds.
## - Write planet globals through AtmoGlobals so other scripts can read them back.
extends Node

signal finished()
## Hook for the stage's sound sting. Nothing plays audio yet.
signal sting_cue()

enum State { IDLE, PLAYING, DONE }

@export var needs_daylight: bool = true
@export_range(1.0, 60.0, 0.1, "suffix:s") var duration: float = 15.0
@export_range(0.0, 60.0, 0.05, "suffix:s") var sting_time: float = 0.0

var _state: State = State.IDLE
var _elapsed: float = 0.0
var _stung: bool = false


func _ready() -> void:
	set_process(_state == State.PLAYING)


func play() -> void:
	if _state != State.IDLE:
		return
	_state = State.PLAYING
	_elapsed = 0.0
	_stung = false
	_apply(0.0)
	set_process(true)


func set_reached() -> void:
	_state = State.DONE
	set_process(false)
	_apply(1.0)


func reset() -> void:
	_state = State.IDLE
	_elapsed = 0.0
	_stung = false
	set_process(false)
	_apply(0.0)


func is_playing() -> bool:
	return _state == State.PLAYING


func is_done() -> bool:
	return _state == State.DONE


## 0 to 1 through the moment. 1 once reached.
func progress() -> float:
	if _state == State.DONE:
		return 1.0
	return clampf(_elapsed / duration, 0.0, 1.0)


func _process(delta: float) -> void:
	if _state != State.PLAYING:
		set_process(false)
		return
	_elapsed += delta
	if not _stung and _elapsed >= sting_time:
		_stung = true
		sting_cue.emit()
	var t: float = clampf(_elapsed / duration, 0.0, 1.0)
	if t >= 1.0:
		_state = State.DONE
		set_process(false)
		_apply(1.0)
		finished.emit()
		return
	_apply(t)


func _apply(_t: float) -> void:
	pass
