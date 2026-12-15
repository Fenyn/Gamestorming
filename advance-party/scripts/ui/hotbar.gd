## Eight machine slots. A key asks build mode for the slot's machine, or for an empty hand when that
## machine was the last one asked for. The orange frame follows what build mode reports holding, and
## the held slot shows which way the machine will face, as seen from the camera.
extends HBoxContainer

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const UiText = preload("res://scripts/ui/ui_text.gd")
const HotbarSlot = preload("res://scripts/ui/hotbar_slot.gd")

## What build mode last said it holds, and the rotation it will place at.
var hand: StringName = &""
var hand_rotation: int = 0

var _slots: Array[HotbarSlot] = []
## The slot last pressed or framed; the build menu fills it when the bar has no empty slot.
var _selected: int = 0
## The machine last asked for or reported, so a second press of its key clears the hand.
var _asked: StringName = &""
var _data: GameData = null


func _ready() -> void:
	for c: Node in get_children():
		var s: HotbarSlot = c as HotbarSlot
		if s != null:
			_slots.append(s)


## Fills the bar with the first unlocked machines in data order and empties the hand.
func reset(sim: Sim) -> void:
	_data = sim.data if sim != null else null
	var ids: Array[StringName] = UiKit.placeable_machines(sim)
	for i: int in _slots.size():
		var id: StringName = ids[i] if i < ids.size() else &""
		_slots[i].show_machine(_data, id, UiText.key_label(StringName("hotbar_%d" % (i + 1))))
	_selected = 0
	hand = &""
	hand_rotation = 0
	_asked = &""
	_update_states()


## Puts machines unlocked since the bar was filled into empty slots, in data order.
func fill_new(sim: Sim) -> void:
	for id: StringName in UiKit.placeable_machines(sim):
		if index_of(id) >= 0:
			continue
		var free: int = index_of(&"")
		if free < 0:
			return
		_slots[free].show_machine(_data, id, UiText.key_label(StringName("hotbar_%d" % (free + 1))))
	_update_states()


## Key `index` (0-based) was pressed. Returns the machine to ask build mode for, &"" to clear.
func press(index: int) -> StringName:
	if index < 0 or index >= _slots.size():
		return _asked
	_selected = index
	var id: StringName = _slots[index].def_id
	_asked = &"" if id == _asked else id
	_update_states()
	return _asked


## Build mode reports holding `id`, to be placed at `rotation`.
func on_selection(id: StringName, rotation: int = 0) -> void:
	hand = id
	hand_rotation = rotation
	_asked = id
	var at: int = index_of(id) if id != &"" else -1
	if at >= 0:
		_selected = at
	_update_states()


## The build menu picked `id`: the bar keeps it where it is, or puts it in the first empty slot,
## or else in the slot last used.
func assign(id: StringName) -> void:
	var at: int = index_of(id)
	if at < 0:
		var free: int = index_of(&"")
		if free >= 0:
			_selected = free
		_slots[_selected].show_machine(_data, id, UiText.key_label(StringName("hotbar_%d" % (_selected + 1))))
	else:
		_selected = at
	_asked = id
	_update_states()


## Fades the machines the backpack cannot pay for, and turns the held slot's arrow to the camera.
func refresh(sim: Sim) -> void:
	if sim == null:
		return
	var counts: Dictionary = UiKit.backpack_counts(sim)
	for s: HotbarSlot in _slots:
		s.set_faded(s.def_id != &"" and not UiKit.can_pay(sim.data, counts, s.def_id))
	var at: int = highlighted_index()
	if at >= 0:
		_slots[at].set_facing(facing_on_screen(hand_rotation, get_viewport().get_camera_3d()))


## The screen direction of grid direction `rotation` (0 north, -z) as seen from `cam`: up is away
## from the camera. North is up when there is no camera.
static func facing_on_screen(rotation: int, cam: Camera3D) -> Vector2:
	var d: Vector2i = Grid.dir_vec(posmod(rotation, 4))
	var world: Vector3 = Vector3(d.x, 0.0, d.y)
	if cam == null:
		return Vector2(world.x, world.z)
	var b: Basis = cam.global_basis
	var ahead: Vector3 = Vector3(-b.z.x, 0.0, -b.z.z)
	if ahead.length_squared() < 1e-6:
		ahead = Vector3(b.y.x, 0.0, b.y.z)
	ahead = ahead.normalized()
	var right: Vector3 = Vector3(ahead.z * -1.0, 0.0, ahead.x)
	return Vector2(world.dot(right), -world.dot(ahead)).normalized()


func index_of(id: StringName) -> int:
	for i: int in _slots.size():
		if _slots[i].def_id == id:
			return i
	return -1


func slot_def(index: int) -> StringName:
	return _slots[index].def_id


func slot_faded(index: int) -> bool:
	return _slots[index].faded


func slot(index: int) -> HotbarSlot:
	return _slots[index]


## The slot framed as in hand, or -1.
func highlighted_index() -> int:
	for i: int in _slots.size():
		if _slots[i].state == HotbarSlot.State.HAND:
			return i
	return -1


func selected_index() -> int:
	return _selected


func _update_states() -> void:
	for s: HotbarSlot in _slots:
		var held: bool = hand != &"" and s.def_id == hand
		s.set_state(HotbarSlot.State.HAND if held else HotbarSlot.State.IDLE)
		if not held:
			s.set_facing(Vector2.ZERO)
