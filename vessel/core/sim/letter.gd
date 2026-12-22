class_name Letter
extends RefCounted
## An open commission: the letter and the goods put toward it so far.

var def: CommissionDef
var got: Dictionary = {}  # substance id -> count


func _init(commission: CommissionDef) -> void:
	def = commission


## How many more of id the letter asks for.
func needs(id: StringName) -> int:
	return maxi(0, int(def.wants.get(id, 0)) - int(got.get(id, 0)))


func is_filled() -> bool:
	for k: StringName in def.wants:
		if needs(k) > 0:
			return false
	return true
