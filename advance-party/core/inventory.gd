class_name Inventory
extends RefCounted
## Slots of item stacks: the backpack, crates, the lander store, machine buffers and dropped
## packs. Fluids have no stack size and never enter an inventory. A slot count of 0 makes the
## inventory unbounded (it grows a slot at a time). Optional limits cap the total held of each
## item and refuse every item not listed. Owner: scaffold.
##
## Invariants: no slot holds more than its item's stack size; an empty slot holds &"" and 0; the
## total of an item only changes through add, remove, move_to and clear.

## What room_for reports for an unbounded inventory with no limit on the item.
const UNBOUNDED_ROOM: int = 1 << 40

var _size: int = 0
var _stacks: Dictionary = {}
var _items: Array[StringName] = []
var _counts: Array[int] = []
var _limits: Dictionary = {}


## An empty inventory of `slot_count` slots (0 for unbounded). `stacks` maps item id to stack size
## (GameData.stacks); the inventory keeps the reference and never changes it.
static func make(slot_count: int, stacks: Dictionary) -> Inventory:
	var inv: Inventory = Inventory.new()
	inv._size = maxi(slot_count, 0)
	inv._stacks = stacks
	for i: int in range(inv._size):
		inv._items.append(&"")
		inv._counts.append(0)
	return inv


## The fixed slot count, or 0 when unbounded.
func slot_count() -> int:
	return _size


## The stack size of `item`, or 0 for a fluid or an unknown id.
func stack_of(item: StringName) -> int:
	return int(_stacks.get(item, 0))


func count(item: StringName) -> int:
	var n: int = 0
	for i: int in range(_items.size()):
		if _items[i] == item:
			n += _counts[i]
	return n


## The total held of every item that is a key of `ids`, in one pass over the slots.
func count_any(ids: Dictionary) -> int:
	var n: int = 0
	for i: int in range(_items.size()):
		if ids.has(_items[i]):
			n += _counts[i]
	return n


## Item id to total held, in the order each item first appears in the slots.
func counts() -> Dictionary:
	var out: Dictionary = {}
	for i: int in range(_items.size()):
		var it: StringName = _items[i]
		if it == &"":
			continue
		out[it] = int(out.get(it, 0)) + _counts[i]
	return out


func total() -> int:
	var n: int = 0
	for c: int in _counts:
		n += c
	return n


func is_empty() -> bool:
	return total() == 0


## The distinct items held, in slot order.
func items() -> Array[StringName]:
	var out: Array[StringName] = []
	for it: StringName in _items:
		if it != &"" and not out.has(it):
			out.append(it)
	return out


## The item in the first slot that holds one, or &"" when empty: items()[0] without the array.
func first_item() -> StringName:
	for it: StringName in _items:
		if it != &"":
			return it
	return &""


## How many more of `item` fit now, counting stacks, free slots and the item's limit.
func room_for(item: StringName) -> int:
	var stack: int = stack_of(item)
	if stack <= 0:
		return 0
	var room: int = UNBOUNDED_ROOM
	if _size > 0:
		room = 0
		for i: int in range(_items.size()):
			if _items[i] == item:
				room += stack - _counts[i]
			elif _items[i] == &"":
				room += stack
	if not _limits.is_empty():
		var lim: int = int(_limits.get(item, 0))
		room = mini(room, maxi(lim - count(item), 0))
	return room


## True when `n` more of `item` fit. Any n of 0 or less fits.
func can_fit(item: StringName, n: int) -> bool:
	if n <= 0:
		return true
	return n <= room_for(item)


## True when every count in `items` (item id to count) fits at once, sharing the free slots.
func can_fit_all(items_in: Dictionary) -> bool:
	var new_slots: int = 0
	for key: Variant in items_in:
		var item: StringName = StringName(key)
		var n: int = int(items_in[key])
		if n <= 0:
			continue
		var stack: int = stack_of(item)
		if stack <= 0:
			return false
		if not _limits.is_empty() and count(item) + n > int(_limits.get(item, 0)):
			return false
		if _size == 0:
			continue
		var partial: int = 0
		for i: int in range(_items.size()):
			if _items[i] == item:
				partial += stack - _counts[i]
		var rest: int = n - partial
		if rest > 0:
			new_slots += ceili(float(rest) / float(stack))
	if _size == 0:
		return true
	return new_slots <= _free_slots()


## True when the inventory holds at least every count in `items_in`.
func has_all(items_in: Dictionary) -> bool:
	for key: Variant in items_in:
		if count(StringName(key)) < int(items_in[key]):
			return false
	return true


## Adds up to `n` of `item`: first onto stacks of it already held, in slot order, then into empty
## slots in order. Returns how many went in; the rest stay with the caller.
func add(item: StringName, n: int) -> int:
	if n <= 0:
		return 0
	var want: int = mini(n, room_for(item))
	if want <= 0:
		return 0
	var stack: int = stack_of(item)
	var left: int = want
	for i: int in range(_items.size()):
		if left == 0:
			break
		if _items[i] == item and _counts[i] < stack:
			var put: int = mini(stack - _counts[i], left)
			_counts[i] += put
			left -= put
	for i: int in range(_items.size()):
		if left == 0:
			break
		if _items[i] == &"":
			var put: int = mini(stack, left)
			_items[i] = item
			_counts[i] = put
			left -= put
	while left > 0 and _size == 0:
		var put: int = mini(stack, left)
		_items.append(item)
		_counts.append(put)
		left -= put
	return want - left


## Adds every count in `items_in` as far as it fits, in the dictionary's order. Returns what did
## not fit (item id to count), empty when everything went in.
func add_all(items_in: Dictionary) -> Dictionary:
	var left: Dictionary = {}
	for key: Variant in items_in:
		var item: StringName = StringName(key)
		var n: int = int(items_in[key])
		var added: int = add(item, n)
		if added < n:
			left[item] = n - added
	return left


## Removes up to `n` of `item`, from the last slot holding it backwards, so earlier slots keep
## their stacks. Returns how many came out.
func remove(item: StringName, n: int) -> int:
	if n <= 0:
		return 0
	var left: int = n
	for i: int in range(_items.size() - 1, -1, -1):
		if left == 0:
			break
		if _items[i] == item:
			var got: int = mini(_counts[i], left)
			_counts[i] -= got
			left -= got
			if _counts[i] == 0:
				_items[i] = &""
	_trim()
	return n - left


## Removes every count in `items_in` when all are held, and returns true; otherwise changes
## nothing and returns false.
func remove_all(items_in: Dictionary) -> bool:
	if not has_all(items_in):
		return false
	for key: Variant in items_in:
		remove(StringName(key), int(items_in[key]))
	return true


## Moves up to `n` of `item` into `other`, as many as this holds and `other` has room for.
## Returns how many moved.
func move_to(other: Inventory, item: StringName, n: int) -> int:
	var k: int = mini(mini(n, count(item)), other.room_for(item))
	if k <= 0:
		return 0
	remove(item, k)
	other.add(item, k)
	return k


## Empties the inventory and returns what it held, as counts().
func clear() -> Dictionary:
	var out: Dictionary = counts()
	for i: int in range(_items.size()):
		_items[i] = &""
		_counts[i] = 0
	_trim()
	return out


## Caps each listed item at its count and refuses every item not listed. An empty dictionary
## lifts all limits. Items already held over a new limit stay.
func set_limits(limits: Dictionary) -> void:
	_limits = {}
	for key: Variant in limits:
		_limits[StringName(key)] = int(limits[key])


func limits() -> Dictionary:
	return _limits.duplicate()


## One `{item, count}` per slot, in order; an empty slot is `{item: &"", count: 0}`.
func slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in range(_items.size()):
		out.append({"item": _items[i], "count": _counts[i]})
	return out


func to_dict() -> Dictionary:
	var slot_list: Array = []
	for i: int in range(_items.size()):
		if _items[i] == &"":
			slot_list.append(null)
		else:
			slot_list.append([String(_items[i]), _counts[i]])
	var lim: Dictionary = {}
	for key: StringName in _limits:
		lim[String(key)] = int(_limits[key])
	return {"size": _size, "slots": slot_list, "limits": lim}


## Rebuilds from to_dict() output, also after a JSON round trip. `stacks` as for make().
static func from_dict(d: Dictionary, stacks: Dictionary) -> Inventory:
	var inv: Inventory = Inventory.make(int(d.get("size", 0)), stacks)
	var slot_list: Array = d.get("slots", [])
	for i: int in range(slot_list.size()):
		if i >= inv._items.size():
			inv._items.append(&"")
			inv._counts.append(0)
		var s: Variant = slot_list[i]
		if s is Array:
			var pair: Array = s
			inv._items[i] = StringName(str(pair[0]))
			inv._counts[i] = int(pair[1])
	inv._trim()
	var lim: Dictionary = d.get("limits", {})
	inv.set_limits(lim)
	return inv


func _free_slots() -> int:
	var n: int = 0
	for it: StringName in _items:
		if it == &"":
			n += 1
	return n


## An unbounded inventory drops empty slots at its end so saves stay short.
func _trim() -> void:
	if _size > 0:
		return
	while not _items.is_empty() and _items[_items.size() - 1] == &"":
		_items.pop_back()
		_counts.pop_back()
