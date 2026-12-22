class_name PortDef
extends Resource
## One belt or pipe connection point on a machine.

## BELT_IN and BELT_OUT carry solids. PIPE_IN, PIPE_OUT, COOL_IN and COOL_OUT carry fluids one
## way. PIPE is two-way (tanks, junctions, valves). JOINT is a support post's anchor: it carries
## nothing itself and joins the belts or pipes that end on it.
enum Kind { BELT_IN, BELT_OUT, PIPE_IN, PIPE_OUT, PIPE, COOL_IN, COOL_OUT, JOINT }

@export var kind: Kind = Kind.BELT_IN
## In the machine's local space: origin at the footprint's bottom centre, front facing -Z.
@export var pos: Vector3 = Vector3.ZERO
## Outward direction in local space. Zero for a JOINT.
@export var dir: Vector3 = Vector3.FORWARD


func is_belt() -> bool:
	return kind == Kind.BELT_IN or kind == Kind.BELT_OUT


func is_pipe() -> bool:
	return kind != Kind.BELT_IN and kind != Kind.BELT_OUT and kind != Kind.JOINT


func is_in() -> bool:
	return kind == Kind.BELT_IN or kind == Kind.PIPE_IN or kind == Kind.COOL_IN


func is_out() -> bool:
	return kind == Kind.BELT_OUT or kind == Kind.PIPE_OUT or kind == Kind.COOL_OUT
