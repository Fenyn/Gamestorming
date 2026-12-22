class_name Hands
extends RefCounted
## The player's two hand slots. Each holds one stack of one substance.

const COUNT: int = 2

var ids: Array[StringName] = [&"", &""]
var counts: Array[int] = [0, 0]
var _data: GameData


func _init(data: GameData) -> void:
	_data = data


func is_empty(h: int) -> bool:
	return counts[h] == 0


func room_for(h: int, substance: StringName) -> int:
	if is_empty(h):
		return _data.stack_size(substance)
	if ids[h] == substance:
		return _data.stack_size(substance) - counts[h]
	return 0


## Returns how many were added.
func add(h: int, substance: StringName, n: int) -> int:
	var added: int = mini(n, room_for(h, substance))
	if added <= 0:
		return 0
	ids[h] = substance
	counts[h] += added
	return added


## Returns how many were removed.
func take(h: int, n: int) -> int:
	var removed: int = mini(n, counts[h])
	counts[h] -= removed
	if counts[h] == 0:
		ids[h] = &""
	return removed
