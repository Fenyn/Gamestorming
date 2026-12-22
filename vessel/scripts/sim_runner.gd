class_name SimRunner
extends Node
## Steps the sim at a fixed 10 Hz from frame time.

const MAX_TICKS_PER_FRAME: int = 5

var sim: VesselSim
var _acc: float = 0.0


## How far the next tick is, 0..1: views blend between the last two ticks with it.
func alpha() -> float:
	return clampf(_acc / VesselSim.DT, 0.0, 1.0)


func _process(delta: float) -> void:
	if sim == null:
		return
	_acc = minf(_acc + delta, VesselSim.DT * MAX_TICKS_PER_FRAME)
	while _acc >= VesselSim.DT:
		sim.tick()
		_acc -= VesselSim.DT
