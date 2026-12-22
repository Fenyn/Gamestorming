class_name FluidNode
extends RefCounted
## A volume holding one fluid: a pipe, a tank, or a machine port's buffer.

const EPS: float = 0.0001

var fluid: StringName = &""
var amount: float = 0.0
var capacity: float = 1.0


func _init(cap: float = 1.0) -> void:
	capacity = cap


func fill() -> float:
	return amount / capacity if capacity > 0.0 else 0.0


func room() -> float:
	return maxf(0.0, capacity - amount)


func is_empty() -> bool:
	return amount <= EPS


## True when fluid f may go in: the node is empty or already holds f.
func takes(f: StringName) -> bool:
	return is_empty() or fluid == f


func add(f: StringName, n: float) -> void:
	if n <= 0.0:
		return
	fluid = f
	amount += n


func remove(n: float) -> void:
	amount -= n
	if amount <= EPS:
		amount = 0.0
		fluid = &""
