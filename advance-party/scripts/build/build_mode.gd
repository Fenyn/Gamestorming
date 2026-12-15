extends Node
## What the player's buttons do in the world (design section 12). With a machine in hand a ghost
## and its footprint follow the ground under the crosshair: left places it (hold and drag for a
## line of belts or pipes), R turns it, right empties the hand. With an empty hand: hold left on a
## deposit to mine, E feeds a blueprint, opens a machine or picks up a dropped pack, R turns the
## machine looked at, hold right on it to remove it. Held buttons count as let go while the player
## has no controls.
## Every command goes through Game.send; a refusal goes out on EventBus.command_refused with the
## sim's answer, and so does a click on a ghost that is too far away or on top of the player, with
## no detail. A click on a ghost the sim would refuse goes to the sim, so its refusal names what the
## sim found, such as the fluids that would mix.
## While the hand holds a machine that carries, draws or makes power, the reach of every built pole
## near the player shows on the ground, and a pole's ghost shows its own. A ghost of a machine that
## draws power where no pole reaches carries the no-power sign. While it holds a pole, lines on the
## ground join the linked poles near the player, and the ghost to each pole it would link to.

const Placement = preload("res://scripts/views/placement.gd")
const Looks = preload("res://scripts/views/looks.gd")
const PlayerScript = preload("res://scripts/player/player.gd")
## Physics layer 1, the ground.
const TERRAIN_MASK: int = 1
## Physics layer 3, machines and blueprints.
const MACHINE_MASK: int = 4
## Physics layer 4, deposits.
const DEPOSIT_MASK: int = 8
## Physics layer 5, dropped packs.
const PICKUP_MASK: int = 16
## Metres across the ground from the player within which a built pole's reach shows.
const RING_RANGE: float = 80.0

@export var player: CharacterBody3D
## How far from the player, in metres across the ground, the ghost's footprint centre may be. The
## player's position is not in the sim, so reach is presentation; world.tscn sets it.
@export var reach: float = 0.0
## How far along the view the crosshair picks out a machine or blueprint, by its collider or by the
## ground under it. Deposits and packs keep the player's interact ray. world.tscn sets it.
@export var look_reach: float = 0.0
## Seconds right must stay held on a machine or blueprint to remove it. world.tscn sets it.
@export var remove_hold_seconds: float = 0.0

## The machine in hand, &"" for none, and the rotation it will be placed at.
var hand: StringName = &""
var hand_rotation: int = 0
## The ghost: shown while a machine is in hand and the ground is in view.
var ghost: Node3D
## The cells the ghost would take, on the ground under it in its tint; none for belts and pipes.
var footprint: MeshInstance3D
var ghost_origin: Vector2i = Vector2i.ZERO
var ghost_ok: bool = false
## Why the ghost is red: a sim error code, &"out_of_reach", &"player_inside" or &"" when green.
var ghost_error: StringName = &""
## What look_target_changed last sent.
var look_info: Dictionary = {"kind": "none"}
## The poles' reach on the ground, or null while the hand has no power role or no ring is in range;
## ring_ids lists the built poles it shows, ascending, and ghost_ring whether the ghost's is drawn.
var rings: MultiMeshInstance3D
var ring_ids: Array[int] = []
var ghost_ring: bool = false
## The no-power sign over the ghost, or null while it does not show.
var ghost_sign: MultiMeshInstance3D
## The links on the ground, or null while no pole is in hand or none shows; link_pairs lists the
## linked built poles drawn, as (lower id, higher id) in Sim.pole_links' order, and ghost_links the
## poles the ghost's lines run to, ascending.
var links: MultiMeshInstance3D
var link_pairs: Array[Vector2i] = []
var ghost_links: Array[int] = []

var _p: PlayerScript
var _ray: RayCast3D
## What the crosshair is on after _resolve_target.
var _target: Object = null
var _ghost_piece: StringName = &""
var _primary_held: bool = false
var _dragging: bool = false
var _drag_cell: Vector2i = Vector2i.ZERO
var _drag_ids: Dictionary = {}
var _mining_body: Object = null
var _remove_id: int = 0
var _remove_time: float = 0.0
## Stands for the entity on the cell under the crosshair when the ray met the ground or a deposit
## there rather than the entity's own collider: it carries the same entity_id meta.
var _occupant: RefCounted = RefCounted.new()
## Built entities with a supply radius: id to [ring centre, reach] as Looks.ring_of gives them.
## Filled on first use after each new sim, then kept by the sim's events.
var _poles: Dictionary = {}
var _poles_known: bool = false
## What the rings show now, so they are redrawn only when it changes.
var _ring_key: String = ""
## Sim.pole_links as last read, read again after any pole is built, removed or turned; what the
## ghost would link to and where it stood when that was read; what the links show now.
var _links_all: Array[Vector2i] = []
var _links_stale: bool = true
var _ghost_to: Array[int] = []
var _ghost_key: String = ""
var _link_key: String = ""


func _ready() -> void:
	_p = player as PlayerScript
	if _p == null:
		push_error("build mode needs the player")
		return
	_ray = _p.get_node_or_null(^"Head/InteractRay") as RayCast3D
	_p.primary_pressed.connect(_on_primary_pressed)
	_p.primary_released.connect(_on_primary_released)
	_p.secondary_pressed.connect(_on_secondary_pressed)
	_p.secondary_released.connect(_on_secondary_released)
	_p.interact_pressed.connect(_on_interact)
	_p.rotate_pressed.connect(_on_rotate)
	EventBus.build_select_requested.connect(select)
	EventBus.modal_changed.connect(_on_modal_changed)
	EventBus.sim_event.connect(_on_sim_event)
	Game.sim_replaced.connect(_on_sim_replaced)


## Takes `def_id` in hand, or empties the hand for &"".
func select(def_id: StringName) -> void:
	var sim: Sim = Game.sim
	if def_id != &"" and (sim == null or sim.data.machine(def_id) == null or sim.data.machine(def_id).fixed):
		def_id = &""
	_stop_mining()
	_dragging = false
	_remove_id = 0
	if def_id != hand:
		hand = def_id
		_free_ghost()
	EventBus.build_selection_changed.emit(hand, hand_rotation)


func _physics_process(delta: float) -> void:
	if _p == null or Game.sim == null:
		return
	if not _p.controls_enabled and (_primary_held or _dragging or _remove_id != 0 or _mining_body != null):
		_let_go()
	_update_look()
	_update_ghost()
	_update_power_marks()
	if _dragging and _primary_held:
		_drag_to(ghost_origin)
	if _mining_body != null and _target != _mining_body:
		_stop_mining()
		if _primary_held and hand == &"":
			_start_mining()
	if _remove_id != 0:
		if int(look_info.get("id", 0)) != _remove_id:
			_remove_id = 0
		else:
			_remove_time += delta
			if _remove_time >= remove_hold_seconds:
				var id: int = _remove_id
				_remove_id = 0
				_send(Cmd.remove(id))


func _on_primary_pressed() -> void:
	_primary_held = true
	_update_look()
	if hand != &"":
		_update_ghost()
		if ghost == null:
			return
		var r: Dictionary = _place(ghost_origin, hand_rotation)
		if _is_line_piece():
			_dragging = true
			_drag_cell = ghost_origin
			_drag_ids.clear()
			if bool(r.get("ok", false)):
				_drag_ids[ghost_origin] = int(r["id"])
		return
	_start_mining()


func _on_primary_released() -> void:
	_primary_held = false
	_dragging = false
	_stop_mining()


func _on_secondary_pressed() -> void:
	if hand != &"":
		select(&"")
		return
	_update_look()
	var kind: String = look_info.get("kind", "none")
	if kind == "machine" or kind == "blueprint":
		_remove_id = int(look_info["id"])
		_remove_time = 0.0


func _on_secondary_released() -> void:
	_remove_id = 0


func _on_interact() -> void:
	_update_look()
	var kind: String = look_info.get("kind", "none")
	if kind == "blueprint":
		_send(Cmd.contribute(int(look_info["id"])))
	elif kind == "machine":
		EventBus.machine_open_requested.emit(int(look_info["id"]))
	elif kind == "pack":
		_send(Cmd.recover_pack(int(look_info["pack"])))


func _on_rotate() -> void:
	if hand != &"":
		hand_rotation = (hand_rotation + 1) % 4
		_update_ghost()
		EventBus.build_selection_changed.emit(hand, hand_rotation)
		return
	_update_look()
	var kind: String = look_info.get("kind", "none")
	if kind == "machine" or kind == "blueprint":
		_send(Cmd.rotate(int(look_info["id"])))


func _on_modal_changed(open: bool) -> void:
	if open:
		_let_go()


func _let_go() -> void:
	_primary_held = false
	_dragging = false
	_remove_id = 0
	_stop_mining()


func _on_sim_replaced() -> void:
	_mining_body = null
	_target = null
	_dragging = false
	_remove_id = 0
	_free_ghost()
	_free_rings()
	_free_links()
	_set_ghost_sign(false)
	_poles.clear()
	_poles_known = false
	_links_stale = true
	look_info = {}
	_update_look()


func _on_sim_event(e: Dictionary) -> void:
	if not _poles_known:
		return
	var type: Variant = e.get("type")
	if type != Events.BUILT and type != Events.REMOVED and type != Events.ROTATED:
		return
	var id: int = int(e.get("id", 0))
	if type == Events.REMOVED:
		if _poles.erase(id):
			_ring_key = ""
			_links_stale = true
		return
	var sim: Sim = Game.sim
	var def: GameData.MachineDef = sim.def_of(id)
	if def != null and def.supply_radius > 0.0:
		_poles[id] = Looks.ring_of(sim, def, sim.origin_of(id), sim.rotation_of(id))
		_ring_key = ""
		_links_stale = true


# --- sending ----------------------------------------------------------------------------------

func _send(cmd: Dictionary) -> Dictionary:
	var r: Dictionary = Game.send(cmd)
	if not bool(r.get("ok", false)):
		EventBus.command_refused.emit(StringName(str(r.get("error", ""))), r)
	return r


func _place(origin: Vector2i, rotation: int) -> Dictionary:
	if not ghost_ok and ghost_error != &"" and _is_local_error(ghost_error):
		EventBus.command_refused.emit(ghost_error, {})
		return {"ok": false, "error": ghost_error}
	return _send(Cmd.place(hand, origin, rotation))


## Lays belts or pipes cell by cell, one step at a time, from the last cell of the line to `target`.
## Each belt faces the step that led out of it; pipes are not turned, since a pipe's piece follows
## what it joins. A cell that already holds something is passed over, and a cell the sim refuses
## stays empty while the rest of the line is laid.
func _drag_to(target: Vector2i) -> void:
	var belts: bool = Game.sim.data.machine(hand).kind == &"belt"
	var guard: int = 0
	while _drag_cell != target and guard < 64:
		guard += 1
		var delta: Vector2i = target - _drag_cell
		var step_dir: int
		if absi(delta.x) >= absi(delta.y):
			step_dir = Grid.E if delta.x > 0 else Grid.W
		else:
			step_dir = Grid.S if delta.y > 0 else Grid.N
		var at: int = int(_drag_ids.get(_drag_cell, 0))
		if at != 0 and belts:
			_turn_to(at, step_dir)
		var next: Vector2i = _drag_cell + Grid.dir_vec(step_dir)
		if belts and hand_rotation != step_dir:
			hand_rotation = step_dir
			EventBus.build_selection_changed.emit(hand, hand_rotation)
		_drag_cell = next
		if Game.sim.entity_at(next) != 0:
			continue
		var r: Dictionary = _send(Cmd.place(hand, next, step_dir))
		if bool(r.get("ok", false)):
			_drag_ids[next] = int(r["id"])


func _turn_to(id: int, dir: int) -> void:
	var e: Dictionary = Game.sim.entity(id)
	if e.is_empty():
		return
	var turns: int = posmod(dir - int(e["rotation"]), 4)
	for i: int in range(turns):
		if not bool(_send(Cmd.rotate(id)).get("ok", false)):
			return


## Mines the deposit cell under the crosshair: where the view ray meets the ground, or failing
## that where it meets the deposit's collider.
func _start_mining() -> void:
	if look_info.get("kind", "none") != "deposit":
		return
	var cell: Vector2i = Placement.cell_of(_p.look_point + _ray_dir() * 0.01)
	if _p.has_ground_point:
		var ground: Vector2i = Placement.cell_of(_p.ground_point)
		if Game.sim.deposit_at(ground) != &"":
			cell = ground
	var r: Dictionary = _send(Cmd.mine(cell))
	if bool(r.get("ok", false)):
		_mining_body = _target


func _stop_mining() -> void:
	if _mining_body == null:
		return
	_mining_body = null
	Game.send(Cmd.mine_stop())


# --- looking ----------------------------------------------------------------------------------

func _update_look() -> void:
	_target = _resolve_target()
	var info: Dictionary = describe(_target)
	if info != look_info:
		look_info = info
		EventBus.look_target_changed.emit(info)


## What the crosshair is on, in two steps: a machine collider the view meets before the ground is
## that machine; the ground the view meets inside an occupied cell, between a drill's legs say, is
## the entity there. Deposit volumes do not stop the view, since the player sees the ground through
## them. A dropped pack anywhere along the view before the ground beats both. Deposits and packs are
## picked out only within the player's interact ray.
func _resolve_target() -> Object:
	if _ray == null:
		return _p.look_target
	var from: Vector3 = _ray.global_position
	var dir: Vector3 = _ray_dir()
	var near: float = _ray.target_position.length()
	var far: float = maxf(look_reach, near)
	var space: PhysicsDirectSpaceState3D = _ray.get_world_3d().direct_space_state
	var ground_hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * far, TERRAIN_MASK))
	var ground_at: Vector3 = from + dir * far
	if not ground_hit.is_empty():
		ground_at = ground_hit["position"]
	var pack_hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, ground_at, PICKUP_MASK))
	if not pack_hit.is_empty() and from.distance_to(pack_hit["position"] as Vector3) <= near:
		var pack: Object = pack_hit["collider"]
		return pack
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, ground_at, MACHINE_MASK))
	if not hit.is_empty():
		var body: Object = hit["collider"]
		if body.has_meta(&"entity_id"):
			return body
	if not ground_hit.is_empty() and Game.sim != null:
		# A hair along the view, so a hit on a cell's edge counts for the cell the view goes into.
		var id: int = Game.sim.entity_at(Placement.cell_of(ground_at + dir * 0.001))
		if id != 0:
			_occupant.set_meta(&"entity_id", id)
			return _occupant
	var dep_hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, ground_at, DEPOSIT_MASK))
	if dep_hit.is_empty() or from.distance_to(dep_hit["position"] as Vector3) > near:
		return null
	var deposit: Object = dep_hit["collider"]
	return deposit if deposit.has_meta(&"item_id") else null


func _ray_dir() -> Vector3:
	if _ray == null:
		return -_p.get_camera().global_basis.z
	return (_ray.to_global(_ray.target_position) - _ray.global_position).normalized()


## What `target` (a collider the interact ray hit) is, in look_target_changed's shape.
func describe(target: Object) -> Dictionary:
	if target == null or Game.sim == null:
		return {"kind": "none"}
	if target.has_meta(&"entity_id"):
		var id: int = int(target.get_meta(&"entity_id"))
		var e: Dictionary = Game.sim.entity(id)
		if e.is_empty():
			return {"kind": "none"}
		var def_id: StringName = e["def"]
		return {"kind": "machine" if bool(e["built"]) else "blueprint", "id": id, "def": def_id}
	if target.has_meta(&"item_id"):
		var item: StringName = StringName(str(target.get_meta(&"item_id")))
		return {"kind": "deposit", "item": item}
	if target.has_meta(&"pack"):
		return {"kind": "pack", "pack": int(target.get_meta(&"pack"))}
	return {"kind": "none"}


# --- the ghost --------------------------------------------------------------------------------

func _update_ghost() -> void:
	var sim: Sim = Game.sim
	if hand == &"" or not _p.has_ground_point:
		if ghost != null:
			ghost.visible = false
		if footprint != null:
			footprint.visible = false
		ghost_ok = false
		return
	var def: GameData.MachineDef = sim.data.machine(hand)
	ghost_origin = Placement.origin_for(def, hand_rotation, _p.ground_point)
	var piece: StringName = hand
	var turns: int = hand_rotation
	var links: int = 0
	if def.kind == &"belt":
		piece = Placement.belt_piece(sim, ghost_origin, hand_rotation)
		turns = Placement.scene_turns(piece, hand_rotation)
	elif def.kind == &"pipe":
		links = Placement.pipe_links(sim, ghost_origin)
		var shape: Dictionary = Placement.pipe_shape(links, hand_rotation)
		piece = shape["piece"]
		turns = shape["turns"]
	if ghost == null or piece != _ghost_piece:
		_make_ghost(piece)
	if def.kind == &"pipe" and Placement.fit_caps(ghost, piece, turns, links) != null:
		ghost.set_meta(&"painted", -1)
	ghost.transform = Placement.entity_transform(sim, def, ghost_origin, hand_rotation, turns)
	ghost.visible = true
	ghost_error = sim.check_place(hand, ghost_origin, hand_rotation)
	if ghost_error == Cmd.NO_ERROR:
		ghost_error = _local_error(def)
	var ok: bool = ghost_error == Cmd.NO_ERROR
	if ok != ghost_ok or ghost.get_meta(&"painted", -1) != int(ok):
		Looks.paint(ghost, Looks.ghost(Looks.GHOST_OK if ok else Looks.GHOST_BAD))
		ghost.set_meta(&"painted", int(ok))
	ghost_ok = ok
	_place_footprint(def, Looks.GHOST_OK if ok else Looks.GHOST_BAD)


func _place_footprint(def: GameData.MachineDef, which: int) -> void:
	if Looks.FLAT_KINDS.has(def.kind):
		if footprint != null:
			footprint.visible = false
		return
	if footprint == null:
		footprint = Looks.make_footprint(def.size, which)
		footprint.set_meta(&"key", Vector3i(def.size.x, def.size.y, which))
		add_child(footprint)
	elif footprint.get_meta(&"key") != Vector3i(def.size.x, def.size.y, which):
		Looks.set_footprint(footprint, def.size, which)
		footprint.set_meta(&"key", Vector3i(def.size.x, def.size.y, which))
	footprint.transform = ghost.transform.translated_local(Vector3(0.0, Looks.FOOTPRINT_LIFT, 0.0))
	footprint.visible = true


## Reasons outside the sim to refuse a spot: too far away, or on top of the player.
func _local_error(def: GameData.MachineDef) -> StringName:
	var c: Vector2 = Placement.footprint_centre(def, ghost_origin, hand_rotation)
	var here: Vector2 = Vector2(_p.global_position.x, _p.global_position.z)
	if here.distance_to(c) > reach:
		return &"out_of_reach"
	var rs: Vector2i = Grid.rotated_size(def.size, hand_rotation)
	var radius: float = _player_radius()
	var lo: Vector2 = Vector2(ghost_origin) - Vector2.ONE * radius
	var hi: Vector2 = Vector2(ghost_origin + rs) + Vector2.ONE * radius
	if here.x > lo.x and here.x < hi.x and here.y > lo.y and here.y < hi.y:
		return &"player_inside"
	return Cmd.NO_ERROR


static func _is_local_error(err: StringName) -> bool:
	return err == &"out_of_reach" or err == &"player_inside"


func _player_radius() -> float:
	var shape_node: CollisionShape3D = _p.get_node_or_null(^"CollisionShape3D") as CollisionShape3D
	if shape_node != null and shape_node.shape is CapsuleShape3D:
		return (shape_node.shape as CapsuleShape3D).radius
	return 0.0


func _make_ghost(piece: StringName) -> void:
	_free_ghost()
	var ps: PackedScene = Placement.scene(piece)
	if ps == null:
		ghost = Node3D.new()
	else:
		ghost = ps.instantiate() as Node3D
	ghost.name = "Ghost"
	# The ghost must never stop the player or catch the interact ray.
	for body: Node in ghost.find_children("*", "CollisionObject3D", true, false):
		body.get_parent().remove_child(body)
		body.free()
	_ghost_piece = piece
	ghost_ok = false
	Looks.paint(ghost, Looks.ghost(Looks.GHOST_BAD))
	ghost.set_meta(&"painted", 0)
	add_child(ghost)


func _free_ghost() -> void:
	if ghost != null:
		ghost.queue_free()
		ghost = null
	if footprint != null:
		footprint.queue_free()
		footprint = null
	_ghost_piece = &""
	ghost_ok = false


func _is_line_piece() -> bool:
	var def: GameData.MachineDef = Game.sim.data.machine(hand)
	return def != null and (def.kind == &"belt" or def.kind == &"pipe")


# --- power ------------------------------------------------------------------------------------

## True for a machine that carries power (a supply radius), draws it, or makes or stores it.
static func has_power_role(def: GameData.MachineDef) -> bool:
	return def != null and (def.supply_radius > 0.0 or def.power_kw > 0.0 or def.kind == &"generator" or def.kind == &"battery")


func _update_power_marks() -> void:
	var sim: Sim = Game.sim
	var def: GameData.MachineDef = sim.data.machine(hand) if hand != &"" else null
	var shown: bool = ghost != null and ghost.visible
	_set_ghost_sign(shown and def != null and def.power_kw > 0.0 and sim.power_at(hand, ghost_origin, hand_rotation) == 0)
	if not has_power_role(def):
		_free_rings()
		_free_links()
		return
	if not _poles_known:
		_poles_known = true
		_poles.clear()
		for e: Dictionary in sim.entities():
			var pole_def: GameData.MachineDef = sim.data.machine(e["def"])
			if bool(e["built"]) and pole_def != null and pole_def.supply_radius > 0.0:
				_poles[int(e["id"])] = Looks.ring_of(sim, pole_def, e["origin"], e["rotation"])
		_ring_key = ""
		_links_stale = true
	var here: Vector2 = Vector2(_p.global_position.x, _p.global_position.z)
	var ids: Array[int] = []
	for id: int in _poles:
		var centre: Vector3 = _poles[id][0]
		if here.distance_to(Vector2(centre.x, centre.z)) <= RING_RANGE:
			ids.append(id)
	ids.sort()
	_update_links(sim, def, shown, ids)
	var own: bool = shown and def.supply_radius > 0.0
	var key: String = "%s %s %s %d" % [str(ids), str(own), str(ghost_origin), hand_rotation]
	if key == _ring_key:
		return
	_ring_key = key
	ring_ids = ids
	ghost_ring = own
	var drawn: Array[Array] = []
	for id: int in ids:
		drawn.append(_poles[id])
	if own:
		drawn.append(Looks.ring_of(sim, def, ghost_origin, hand_rotation))
	if drawn.is_empty():
		_free_rings()
		return
	if rings == null:
		rings = Looks.make_rings()
		add_child(rings)
	Looks.set_rings(rings, drawn)


func _free_rings() -> void:
	if rings != null:
		rings.queue_free()
		rings = null
	ring_ids = []
	ghost_ring = false
	_ring_key = ""


## Draws the links while a pole is in hand: each linked pair with a pole among `near` (the poles
## whose rings show), and from the ghost, when `shown`, to each pole Sim.pole_links_at names.
func _update_links(sim: Sim, def: GameData.MachineDef, shown: bool, near: Array[int]) -> void:
	if def.link_radius <= 0.0:
		_free_links()
		return
	if _links_stale:
		_links_stale = false
		_links_all = sim.pole_links()
		_ghost_key = ""
		_link_key = ""
	var ghost_key: String = "%s %d %s" % [str(ghost_origin), hand_rotation, str(shown)]
	if ghost_key != _ghost_key:
		_ghost_key = ghost_key
		_ghost_to = []
		if shown:
			_ghost_to = sim.pole_links_at(hand, ghost_origin, hand_rotation)
		_link_key = ""
	var key: String = "%s %s" % [str(near), ghost_key]
	if key == _link_key:
		return
	_link_key = key
	var pairs: Array[Vector2i] = []
	var ends: PackedVector3Array = PackedVector3Array()
	for pair: Vector2i in _links_all:
		if _poles.has(pair.x) and _poles.has(pair.y) and (near.has(pair.x) or near.has(pair.y)):
			pairs.append(pair)
			ends.append(_poles[pair.x][0])
			ends.append(_poles[pair.y][0])
	var to: Array[int] = []
	if not _ghost_to.is_empty():
		var from: Vector3 = Looks.ring_of(sim, def, ghost_origin, hand_rotation)[0]
		for id: int in _ghost_to:
			if _poles.has(id):
				to.append(id)
				ends.append(from)
				ends.append(_poles[id][0])
	link_pairs = pairs
	ghost_links = to
	if ends.is_empty():
		if links != null:
			links.queue_free()
			links = null
		return
	if links == null:
		links = Looks.make_links()
		add_child(links)
	Looks.set_links(links, ends)


func _free_links() -> void:
	if links != null:
		links.queue_free()
		links = null
	link_pairs = []
	ghost_links = []
	_link_key = ""
	_ghost_key = ""


func _set_ghost_sign(on: bool) -> void:
	if not on:
		if ghost_sign != null:
			ghost_sign.queue_free()
			ghost_sign = null
		return
	if ghost_sign == null:
		ghost_sign = Looks.make_signs()
		ghost_sign.name = "GhostSign"
		add_child(ghost_sign)
	var spot: Vector4 = Looks.sign_spot(Game.sim.data.machine(hand), _ghost_piece, hand_rotation)
	Looks.set_signs(ghost_sign, PackedVector3Array([ghost.global_position + Vector3.UP * spot.x]), PackedVector3Array([Vector3(spot.y, spot.z, spot.w)]))
