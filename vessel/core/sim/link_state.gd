class_name LinkState
extends RefCounted
## One placed belt or pipe. Runs from anchor a (machine a, port a_port) to anchor b. Belts carry
## items from a to b. Plain data, changed only by VesselSim.

var def: LinkDef
# The machines hold their links, so a link holds its machines weakly to avoid a cycle.
var a: MachineState:
	get:
		return _a.get_ref() as MachineState if _a != null else null
	set(v):
		_a = weakref(v)
var a_port: int
var b: MachineState:
	get:
		return _b.get_ref() as MachineState if _b != null else null
	set(v):
		_b = weakref(v)
var b_port: int
var _a: WeakRef = null
var _b: WeakRef = null
var bends: PackedVector3Array
var curve: Curve3D
var length: float = 0.0
var paid: int = 0
## Grid cells the path passes through. A machine can't be placed over them.
var cells: Dictionary = {}  # Vector3i -> true

# BELT: items front first. pos is metres from a; prev is pos before the last tick, for drawing.
var item_ids: Array[StringName] = []
var item_pos: PackedFloat32Array = PackedFloat32Array()
var item_prev: PackedFloat32Array = PackedFloat32Array()
## The front item is at the end and the far anchor would not take it.
var stalled: bool = false

# PIPE
var pool: FluidNode = null
## Flasks a second moving from a toward b over the last tick (negative runs b toward a).
var flow: float = 0.0
var moved: float = 0.0


func is_belt() -> bool:
	return def.kind == LinkDef.Kind.BELT


## A pipe holding fluid that did not move last tick.
func is_still() -> bool:
	if is_belt():
		return stalled
	return pool != null and not pool.is_empty() and absf(flow) < 0.01


## The anchor at end e (0 is a, 1 is b): [machine, port index].
func end(e: int) -> Array:
	return [a, a_port] if e == 0 else [b, b_port]
