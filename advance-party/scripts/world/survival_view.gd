extends Node3D
## The pioneer's survival in the world (design section 10, contracts 5.9, ruling 24): the visor's
## strain while air is out, the blackout and the wake at the lander, and one view for each dropped
## pack.
##
## On a blackout event the new pack is put on the terrain where the player stood, or the nearest spot
## to it that is clear of rocks, crystals, machines and other packs, the controls are taken, the
## visor closes to black, the player is moved to the spawn marker, and after a hold the visor opens
## and the controls come back. The sim keeps running throughout. Strain follows
## Sim.blackout_share(), held at 1 while the visor closes.

const WorldScript = preload("res://scripts/world/world.gd")

enum Phase { NONE, CLOSING, HOLDING, OPENING }

## Radians each pack id turns a pack further than the last, so packs side by side differ.
const PACK_TURN: float = 2.39996

@export var world: Node3D
@export var player: CharacterBody3D
## The visor's `strain` and `blackout` are set from here.
@export var visor: Control
@export var pack_scene: PackedScene
## The basin's ground body. Everything else on its physics layer (rocks, crystal hulls) is in the
## way of a pack, never under it.
@export var terrain: CollisionObject3D
## Presentation timings, set in world.tscn.
@export var close_seconds: float = 0.0
@export var hold_seconds: float = 0.0
@export var open_seconds: float = 0.0
## How far below the player the ground under them is looked for.
@export var drop_search: float = 0.0
## How far from where the player stood a pack may be moved to find clear ground, and the spacing
## of the spots tried on the way out.
@export var pack_clear_radius: float = 0.0
@export var pack_search_step: float = 0.0

var phase: Phase = Phase.NONE

var _w: WorldScript
var _t: float = 0.0
## Pack id -> its view.
var _packs: Dictionary = {}
## The pack collider's shape, its transform in the pack's frame and its physics layer, read from
## pack_scene on first use.
var _pack_shape: Shape3D = null
var _pack_shape_xf: Transform3D = Transform3D.IDENTITY
var _pack_layer: int = 0


func _ready() -> void:
	_w = world as WorldScript
	EventBus.sim_event.connect(_on_sim_event)
	Game.sim_replaced.connect(_on_sim_replaced)
	_sync_packs()
	_set_visor(0.0, 0.0)


## The view of dropped pack `id`, or null.
func pack_view(id: int) -> Node3D:
	var v: Node3D = _packs.get(id)
	return v


func pack_ids() -> Array[int]:
	var out: Array[int] = []
	for id: int in _packs:
		out.append(id)
	out.sort()
	return out


## Where pack `pack` comes to rest if the player blacks out now: the terrain under them when a pack
## lying there would touch nothing but the terrain, else the nearest such spot within
## pack_clear_radius, else the terrain under them. The player's own position when there is no
## terrain under them.
func fall_point(pack: int = 0) -> Vector3:
	var at: Vector3 = player.global_position
	var top: float = at.y + 0.5
	var under: Dictionary = _terrain_hit(at.x, at.z, top)
	if under.is_empty():
		return at
	if _clear(_rest_xf(pack, under)):
		return under["position"]
	# Terrain that rises above this within the radius is steeper than the player can stand on, and
	# the rays start under it and miss.
	top += pack_clear_radius * tan(player.floor_max_angle)
	var rings: int = floori(pack_clear_radius / pack_search_step) if pack_search_step > 0.0 else 0
	for r: int in range(1, rings + 1):
		var radius: float = float(r) * pack_search_step
		var around: int = ceili(TAU * radius / pack_search_step)
		for k: int in range(around):
			var angle: float = TAU * float(k) / float(around)
			var hit: Dictionary = _terrain_hit(at.x + cos(angle) * radius, at.z + sin(angle) * radius, top)
			if not hit.is_empty() and _clear(_rest_xf(pack, hit)):
				return hit["position"]
	return under["position"]


## The first hit on `terrain` straight down from (x, top, z), passing through anything else on its
## layer; empty when there is none within drop_search.
func _terrain_hit(x: float, z: float, top: float) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var layer: int = terrain.collision_layer if terrain != null else 1
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(x, top, z), Vector3(x, top - drop_search, z), layer)
	var skip: Array[RID] = []
	if player != null:
		skip.append(player.get_rid())
	q.exclude = skip
	var hit: Dictionary = space.intersect_ray(q)
	while not hit.is_empty() and terrain != null and hit["collider"] != terrain:
		var rid: RID = hit["rid"]
		skip.append(rid)
		q.exclude = skip
		hit = space.intersect_ray(q)
	return hit


## Pack `pack` lying on the terrain hit `hit`: its base square to the slope, turned by its own angle.
func _rest_xf(pack: int, hit: Dictionary) -> Transform3D:
	var up: Vector3 = hit["normal"]
	var yaw: Basis = Basis(Vector3.UP, float(pack) * PACK_TURN)
	var tilt: Basis = Basis(Quaternion(Vector3.UP, up))
	var at: Vector3 = hit["position"]
	return Transform3D(tilt * yaw, at)


## True when a pack placed at `xf` overlaps nothing the player collides with but the terrain, and no
## other pack.
func _clear(xf: Transform3D) -> bool:
	if _pack_shape == null:
		_read_pack_shape()
	if _pack_shape == null:
		return true
	var q: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	q.shape = _pack_shape
	q.transform = xf * _pack_shape_xf
	q.collision_mask = (player.collision_mask if player != null else 0) | _pack_layer
	var skip: Array[RID] = []
	if terrain != null:
		skip.append(terrain.get_rid())
	if player != null:
		skip.append(player.get_rid())
	q.exclude = skip
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _read_pack_shape() -> void:
	if pack_scene == null:
		return
	var probe: Node3D = pack_scene.instantiate() as Node3D
	var body: CollisionObject3D = probe.get_node_or_null(^"Body") as CollisionObject3D
	var cs: CollisionShape3D = probe.get_node_or_null(^"Body/Shape") as CollisionShape3D
	if body != null and cs != null:
		_pack_shape = cs.shape
		_pack_shape_xf = body.transform * cs.transform
		_pack_layer = body.collision_layer
	probe.free()


func _process(delta: float) -> void:
	var sim: Sim = Game.sim
	var share: float = sim.blackout_share() if sim != null else 0.0
	match phase:
		Phase.NONE:
			_set_visor(share, 0.0)
		Phase.CLOSING:
			_t += delta
			var closed: float = _t / close_seconds if close_seconds > 0.0 else 1.0
			if closed >= 1.0:
				closed = 1.0
				if _w != null:
					_w.respawn()
				_enter(Phase.HOLDING)
			_set_visor(1.0, closed)
		Phase.HOLDING:
			_t += delta
			_set_visor(share, 1.0)
			if _t >= hold_seconds:
				_enter(Phase.OPENING)
		Phase.OPENING:
			_t += delta
			var left: float = 1.0 - (_t / open_seconds if open_seconds > 0.0 else 1.0)
			if left <= 0.0:
				left = 0.0
				_enter(Phase.NONE)
			_set_visor(share, left)


func _enter(next: Phase) -> void:
	phase = next
	_t = 0.0
	if _w != null:
		_w.hold_controls(next != Phase.NONE)


func _set_visor(strain: float, blackout: float) -> void:
	if visor == null:
		return
	visor.set(&"strain", strain)
	visor.set(&"blackout", blackout)


func _on_sim_event(e: Dictionary) -> void:
	match StringName(str(e.get("type", ""))):
		Events.BLACKOUT:
			var pack: int = int(e.get("pack", 0))
			if pack != 0:
				var at: Vector3 = fall_point(pack)
				Game.send(Cmd.set_pack_position(pack, [at.x, at.y, at.z]))
				_sync_packs()
			_enter(Phase.CLOSING)
		Events.PACK_RECOVERED:
			if bool(e.get("emptied", false)):
				_drop_view(int(e.get("pack", 0)))


func _on_sim_replaced() -> void:
	if phase != Phase.NONE:
		_enter(Phase.NONE)
	_set_visor(0.0, 0.0)
	for id: int in pack_ids():
		_drop_view(id)
	_sync_packs()


## One view per row of Sim.dropped_packs(). A pack with no position yet (dropped while no world was
## there to place it) is put on the spawn marker.
func _sync_packs() -> void:
	var sim: Sim = Game.sim
	if sim == null:
		return
	var listed: Dictionary = {}
	for row: Dictionary in sim.dropped_packs():
		var id: int = int(row["id"])
		listed[id] = true
		if _packs.has(id):
			continue
		var pos: Array = row["position"]
		if pos.size() < 3 and _w != null and _w.spawn != null:
			var s: Vector3 = _w.spawn.global_position
			Game.send(Cmd.set_pack_position(id, [s.x, s.y, s.z]))
			pos = [s.x, s.y, s.z]
		if pos.size() < 3:
			continue
		_add_view(id, Vector3(float(pos[0]), float(pos[1]), float(pos[2])))
	for id: int in pack_ids():
		if not listed.has(id):
			_drop_view(id)


## Lies the pack at `at`, square to the terrain there, turned by an angle that differs from pack to
## pack.
func _add_view(id: int, at: Vector3) -> void:
	if pack_scene == null:
		return
	var v: Node3D = pack_scene.instantiate() as Node3D
	v.name = "Pack%d" % id
	add_child(v)
	var hit: Dictionary = _terrain_hit(at.x, at.z, at.y + 0.3)
	var up: Vector3 = hit["normal"] if not hit.is_empty() else Vector3.UP
	v.global_transform = _rest_xf(id, {"normal": up, "position": at})
	var body: Node = v.get_node_or_null(^"Body")
	if body != null:
		body.set_meta(&"pack", id)
	_packs[id] = v


func _drop_view(id: int) -> void:
	var v: Node3D = _packs.get(id)
	if v == null:
		return
	_packs.erase(id)
	remove_child(v)
	v.queue_free()
