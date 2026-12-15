extends Node3D
## One sim entity in the world: its machine scene stood on the grid, drawn as an outlined hologram
## over its footprint while it is a blueprint. Views (views.gd) makes, moves and frees these from
## sim events; this node only reads the sim. Once built it drives the scene's effects
## (scenes/fx/machines/machine_fx.gd): the working effects and lit parts from the machine's state,
## the build line when the sim reports it built, and a lab's flash when research finishes.

const Placement = preload("res://scripts/views/placement.gd")
const Looks = preload("res://scripts/views/looks.gd")
const ItemMeshes = preload("res://scripts/views/item_meshes.gd")
const BeltItems = preload("res://scripts/views/belt_items.gd")

## Kinds that get a status lamp at the scene's `glow` marker when they have no lit part of their own.
const LAMP_KINDS: Array[StringName] = [&"drill", &"crafter", &"terraformer", &"lab", &"sampler", &"pump"]
const LAMP_RADIUS: float = 0.05
## Glow level when idle, and the range a working machine pulses through over its cycle.
const GLOW_IDLE: float = 0.05
const GLOW_LOW: float = 0.35
const GLOW_HIGH: float = 1.0
## Seconds the build line takes to rise through a machine, and through a belt, pipe or splitter.
const BUILD_SECONDS: float = 1.2
const BUILD_SECONDS_PIECE: float = 0.3
## Sim seconds a machine that draws power must get none before its no-power sign shows, so a dip
## at dusk does not flash it.
const NO_POWER_HOLD: float = 1.0
const PIECE_KINDS: Array[StringName] = [&"belt", &"splitter", &"pipe"]
## The swing of the earlier one-piece arm, kept because scenes/dev/audit still reads them. The arm
## now follows _tip_path().
const ARM_PICK: float = PI * 0.58
const ARM_DROP: float = -PI * 0.58
const GRIP: float = 0.8
## Items show at the size belts draw them, so nothing changes size when the hand lets go.
const HELD_SCALE: float = 1.0
## Inserter arm (scenes/machines/inserter.tscn): Arm turns about Y, Upper and Fore bend about X in
## Arm's plane, Hand hangs level, and the held item's base sits at the finger tips. The hand is at
## the item when the sim takes it: through the tick before, it reaches from where it waits to the
## item the sim will take next. Shares of the swing: to SWING_LIFT the hand lifts the item, to
## SWING_IN it draws in, to SWING_TURN it turns over its own cell, to SWING_OUT it reaches out,
## and to 1 it lowers the item.
const SWING_LIFT: float = 0.24
const SWING_IN: float = 0.36
const SWING_TURN: float = 0.64
const SWING_OUT: float = 0.76
## Share of a tick the empty hand takes to reach down to the item the sim takes next.
const REACH_SHARE: float = 0.6
## The hand's reach from the turret axis while it turns, small enough that hand and item stay in
## the inserter's cell, and its reach when it rests folded.
const REACH_TURN: float = 0.28
const REACH_REST: float = 0.16
const REACH_MAX: float = 1.0
## Clearances: a carried item over the inserter's own body, an empty hand over the tallest item
## passing on a belt, and a held item short of the machine it serves.
const BODY_CLEAR: float = 0.04
const HOVER_CLEAR: float = 0.03
const FACE_GAP: float = 0.02
## Rays across the hand's path that find a machine's face: half the path's width, ray spacing,
## the height they cover over the handover point, and how far they look.
const FACE_HALF_WIDTH: float = 0.2
const FACE_STEP: float = 0.05
const FACE_HEIGHT: float = 0.9
const FACE_FAR: float = 1.5
## The wrist knuckle's height over the finger roots, the top of the hand.
const HAND_TOP: float = 0.06
## The arm's links keep this far from a machine's face: the widest joint's radius and a margin.
const LINK_CLEAR: float = 0.09
## Fingers: the gap to the held item's sides, and length and half spread with nothing held.
const FINGER_GAP: float = 0.008
const FINGER_EMPTY: float = 0.16
const SPREAD_EMPTY: float = 0.12
## Metres a second the fingers lengthen or shorten.
const FINGER_RATE: float = 1.2
const END_REST: int = 0
const END_BELT: int = 1
const END_FACE: int = 2
## Parts of a neighbour that move or glow, left out when finding its face.
const LOOSE: Array[String] = ["Fx", "Arm", "Rotor", "Lamp", "Held", "Surface"]
## Rotor turns per second at a turbine's max_kw.
const ROTOR_SPEED: float = 0.6
## An effect that sits on water looks for the ground this far above and below where its scene puts
## it, on the terrain's physics layer, and sits this high over what it finds.
const WATER_PROBE: float = 0.6
const TERRAIN_MASK: int = 1
const WATER_LIFT: float = 0.01

var entity_id: int = 0
var def_id: StringName = &""
var kind: StringName = &""
var origin: Vector2i = Vector2i.ZERO
var facing: int = 0
var built: bool = false
## The scene shown: def_id, or for a belt the straight or corner piece.
var piece: StringName = &""
var model: Node3D

var working: bool = false
var progress: float = 0.0
var satisfaction: float = 0.0
## True while the no-power sign should show: built, its build line risen, drawing power and
## getting none for NO_POWER_HOLD seconds. Views draws the signs.
var no_power: bool = false
## The sim tick its satisfaction fell to 0, or -1.
var _dark_since: int = -1

## Views by entity id, for the one listener that starts the build line on `built`.
static var _by_id: Dictionary = {}
static var _listening: bool = false
## Inserter views by entity id, told when something is built, turned or removed near them.
static var _arms_by_id: Dictionary = {}
## The widest reach and tallest height of any item mesh, read once.
static var _item_reach_max: float = -1.0
static var _item_h_max: float = 0.0

var _def: GameData.MachineDef
var _glow_meshes: Array[GeometryInstance3D] = []
var _fx: Node3D
var _phase: float = 0.0
var _rotor_share: float = 0.0
var _build_left: float = -1.0
var _build_seconds: float = BUILD_SECONDS
var _build_lo: float = 0.0
var _build_hi: float = 0.0
var _building: Array[GeometryInstance3D] = []
var _arm: Node3D
var _upper: Node3D
var _fore: Node3D
var _hand: Node3D
var _fingers: Array[Node3D] = []
var _shoulder_y: float = 0.0
var _upper_len: float = 0.0
var _fore_len: float = 0.0
var _palm_drop: float = 0.0
var _finger_half: float = 0.0
var _finger_len: float = FINGER_EMPTY
var _body_top: float = 0.0
## The pick-up end (behind) and drop end (in front): {kind, yaw, reach, y}, see _end_at().
var _ends: Array[Dictionary] = [{}, {}]
var _end_sigs: Array[String] = ["", ""]
var _ends_stale: bool = true
## Where the item an inserter took from a belt was drawn, in world space, or INF.
var _picked_at: Vector3 = Vector3.INF
## Where on its pick-up belt the inserter last took an item, world space, or INF: the empty hand
## waits over it.
var _pick_spot: Vector3 = Vector3.INF
## The item the sim takes on the next tick, as the hand reaches for it, or &"".
var _reach_item: StringName = &""
## How far arm_tip() stands ahead of the finger tips: at a machine, the front of the held item.
var _tip_front: float = 0.0
var _tip_yaw: float = 0.0
var _held: MeshInstance3D
var _held_item: StringName = &""
var _drop_tick: int = -1
var _drop_item: StringName = &""
var _last_held: StringName = &""
var _rotor: Node3D
var _rotor_axis: Vector3 = Vector3.FORWARD
var _rotor_angle: float = 0.0
var _stuck: bool = false


## Shows entity `e` (as Sim.entity gives it) with scene `piece_id`.
func setup(sim: Sim, e: Dictionary, piece_id: StringName) -> void:
	entity_id = e["id"]
	def_id = e["def"]
	built = e["built"]
	_def = sim.data.machine(def_id)
	kind = _def.kind if _def != null else &""
	name = "%s_%d" % [def_id, entity_id]
	set_meta(&"entity_id", entity_id)
	_phase = fposmod(float(entity_id) * 0.6180339, 1.0)
	_build_model(piece_id)
	place(sim, e)


func _ready() -> void:
	set_process(_build_left >= 0.0)


func _enter_tree() -> void:
	if _fx != null:
		_settle_on_water.call_deferred()
	_by_id[entity_id] = self
	if kind == &"inserter":
		_arms_by_id[entity_id] = self
		_ends_stale = true
	_listen()
	if kind == &"lab" and not EventBus.sim_event.is_connected(_on_lab_event):
		EventBus.sim_event.connect(_on_lab_event)


func _exit_tree() -> void:
	if _by_id.get(entity_id) == self:
		_by_id.erase(entity_id)
	if _arms_by_id.get(entity_id) == self:
		_arms_by_id.erase(entity_id)
	_wake_arms_near(self)
	if EventBus.sim_event.is_connected(_on_lab_event):
		EventBus.sim_event.disconnect(_on_lab_event)


## Views connect to sim_event before they make the first view, so this runs after them: a view a
## `built` event makes already exists when the event reaches here.
static func _listen() -> void:
	if _listening:
		return
	_listening = true
	EventBus.sim_event.connect(func(e: Dictionary) -> void: _on_bus_event(e))


static func _on_bus_event(e: Dictionary) -> void:
	var type: Variant = e.get("type")
	if type != Events.BUILT and type != Events.BLUEPRINT_PLACED and type != Events.ROTATED:
		return
	var v: Variant = _by_id.get(int(e.get("id", 0)))
	if v == null or not is_instance_valid(v):
		return
	_wake_arms_near(v as Node3D)
	if type == Events.BUILT:
		(v as Node3D).call(&"play_build")


## Has every inserter within two cells of view `v`'s footprint find its ends again: what it serves
## may have been built, turned or removed, or a belt beside it changed shape.
static func _wake_arms_near(v: Node3D) -> void:
	if _arms_by_id.is_empty():
		return
	var at: Vector2i = v.get(&"origin")
	var def: GameData.MachineDef = v.get(&"_def") as GameData.MachineDef
	var size: Vector2i = Grid.rotated_size(def.size, int(v.get(&"facing"))) if def != null else Vector2i.ONE
	var near: Rect2i = Rect2i(at - Vector2i(2, 2), size + Vector2i(4, 4))
	for arm: Variant in _arms_by_id.values():
		if is_instance_valid(arm) and near.has_point((arm as Node3D).get(&"origin")):
			(arm as Node3D).set(&"_ends_stale", true)


func _on_lab_event(e: Dictionary) -> void:
	if e.get("type") == Events.RESEARCH_DONE and built and working and _fx != null:
		_fx.call(&"pulse")


## Follows a new origin or rotation.
func place(sim: Sim, e: Dictionary) -> void:
	origin = e["origin"]
	facing = e["rotation"]
	_ends_stale = true
	if _def == null:
		return
	var turns: int = facing
	if kind == &"belt":
		turns = Placement.scene_turns(piece, facing)
	transform = Placement.entity_transform(sim, _def, origin, facing, turns)
	if _fx != null and is_inside_tree():
		_settle_on_water.call_deferred()


## Sets each effect whose scene is marked `on_water` onto the ground under it, which on the pond is
## the painted water on its bed. Without ground in reach it stays where the machine scene put it.
func _settle_on_water() -> void:
	if _fx == null or not is_inside_tree():
		return
	for n: Node in _fx.find_children("*", "Node3D", true, false):
		if not n.has_meta(&"on_water"):
			continue
		var node: Node3D = n as Node3D
		if not node.has_meta(&"home"):
			node.set_meta(&"home", node.position)
		var home: Vector3 = node.get_meta(&"home")
		node.position = home
		var at: Vector3 = node.global_position
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at + Vector3.UP * WATER_PROBE, at + Vector3.DOWN * WATER_PROBE, TERRAIN_MASK)
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty():
			var p: Vector3 = hit["position"]
			node.global_position = Vector3(at.x, p.y + WATER_LIFT, at.z)


## Swaps the belt piece shown, keeping position rules.
func set_piece(sim: Sim, piece_id: StringName) -> void:
	if piece_id == piece:
		return
	_build_model(piece_id)
	place(sim, sim.entity(entity_id))


func set_built(value: bool) -> void:
	if value == built:
		return
	built = value
	_apply_look()


## The cells a blueprint will take, drawn on the ground under it, or null once it is built or for a
## belt, splitter or pipe.
func footprint() -> MeshInstance3D:
	return get_node_or_null(NodePath(String(Looks.FOOTPRINT))) as MeshInstance3D


## Shows that a blueprint has every part in but the sim will not build it (fluids would mix):
## striped and still. Views sets it each tick for full blueprints; it clears once built.
func set_stuck(on: bool) -> void:
	on = on and not built
	if on == _stuck:
		return
	_stuck = on
	_paint_stuck()


func is_stuck() -> bool:
	return _stuck


func _paint_stuck() -> void:
	var fp: Node = footprint()
	for n: Node in find_children("*", "GeometryInstance3D", true, false):
		if n != fp and n != _held and not _in_fx(n):
			(n as GeometryInstance3D).set_instance_shader_parameter(&"stuck", 1.0 if _stuck else 0.0)


func _show_footprint(on: bool) -> void:
	var fp: MeshInstance3D = footprint()
	on = on and _def != null and not Looks.FLAT_KINDS.has(kind)
	if on and fp == null:
		add_child(Looks.make_footprint(_def.size, Looks.BLUEPRINT))
	elif not on and fp != null:
		remove_child(fp)
		fp.queue_free()


## Reads the machine's state; called once per sim tick.
func refresh(sim: Sim) -> void:
	if not built:
		return
	var w: bool = working
	var p: float = progress
	var s: float = satisfaction
	var v: Dictionary = sim.machine_view(entity_id)
	if not v.is_empty():
		w = bool(v.get("working", false))
		p = float(v.get("progress", 0.0))
		s = float(v.get("satisfaction", 0.0))
	else:
		s = sim.satisfaction(entity_id)
	if kind == &"inserter":
		var iv: Dictionary = sim.inserter_view(entity_id)
		var held: StringName = iv.get("held", &"")
		if held == &"" and _last_held != &"":
			_drop_tick = sim.tick
			_drop_item = _last_held
			_picked_at = Vector3.INF
		elif held != &"" and _last_held == &"":
			_picked_at = _belt_pick_point(sim, held)
			if _picked_at.is_finite():
				_pick_spot = _picked_at
		_last_held = held
		_reach_item = _next_pick(sim) if held == &"" else &""
		w = held != &""
		p = float(iv.get("progress", 0.0))
	if _rotor != null and _def != null and _def.max_kw > 0.0:
		_rotor_share = clampf(float(sim.power_view(entity_id).get("output", 0.0)) / _def.max_kw, 0.0, 1.0)
	_track_power(sim.tick, s)
	apply_state(w, p, s)


func _track_power(tick: int, s: float) -> void:
	if _def == null or _def.power_kw <= 0.0 or s > 0.0:
		_dark_since = -1
		no_power = false
		return
	if _dark_since < 0:
		_dark_since = tick
	no_power = not is_building() and float(tick - _dark_since) >= NO_POWER_HOLD * float(GameData.TICKS_PER_SECOND)


## Where the no-power sign stands, over the middle of the footprint (Looks.sign_spot).
func sign_point() -> Vector3:
	return global_position + Vector3.UP * Looks.sign_spot(_def, piece, facing).x


## Looks.set_signs' shape for this machine's sign.
func sign_shape() -> Vector3:
	var spot: Vector4 = Looks.sign_spot(_def, piece, facing)
	return Vector3(spot.y, spot.z, spot.w)


## Shows the machine working (or not) at `p` through its cycle with power satisfaction `s`: the
## lit parts' level and supply, and the effects. refresh() calls this from the sim; a dev tool may
## call it on a paused game.
func apply_state(w: bool, p: float, s: float) -> void:
	working = w
	progress = p
	satisfaction = s
	var level: float = lerpf(GLOW_LOW, GLOW_HIGH, clampf(progress, 0.0, 1.0)) if working else GLOW_IDLE
	for g: GeometryInstance3D in _glow_meshes:
		g.set_instance_shader_parameter(&"level", level)
		g.set_instance_shader_parameter(&"power", satisfaction)
		g.set_instance_shader_parameter(&"phase", _phase)
	if _fx != null and _build_left < 0.0:
		_fx.call(&"drive", satisfaction if working else 0.0, progress, level if working else 0.0, satisfaction, _phase)


## Moves the parts that animate between ticks: `fraction` (0..1) is how far past `tick` it is.
func animate(sim: Sim, tick: int, fraction: float, delta: float) -> void:
	if _hand != null:
		_animate_arm(sim, tick, fraction, delta)
	if _rotor != null and built:
		_rotor_angle = fposmod(_rotor_angle + _rotor_share * ROTOR_SPEED * TAU * delta, TAU)
		_rotor.basis = Basis(_rotor_axis, _rotor_angle)


## Raises the build line through the machine: its own materials below the line, the blueprint
## hologram above, sparks along it. Runs when the sim reports the entity built.
func play_build() -> void:
	if model == null or not built:
		return
	_end_build()
	_building.clear()
	var lo: float = INF
	var hi: float = -INF
	for n: Node in model.find_children("*", "GeometryInstance3D", true, false):
		var g: GeometryInstance3D = n as GeometryInstance3D
		if g.name == "Lamp" or _in_fx(g):
			continue
		var mi: MeshInstance3D = g as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var box: AABB = mi.global_transform * mi.mesh.get_aabb()
		lo = minf(lo, box.position.y)
		hi = maxf(hi, box.end.y)
		mi.material_override = null
		for i: int in range(mi.mesh.get_surface_count()):
			mi.set_surface_override_material(i, Looks.dissolve(mi.mesh.surface_get_material(i)))
		mi.material_overlay = Looks.build_line()
		Looks.mark_outline_centre(mi)
		_building.append(mi)
	if _building.is_empty():
		return
	var lamp: Node3D = model.get_node_or_null(^"Lamp") as Node3D
	if lamp != null:
		lamp.visible = false
	_build_lo = lo - 0.02
	_build_hi = hi + 0.02
	_build_seconds = BUILD_SECONDS_PIECE if PIECE_KINDS.has(kind) else BUILD_SECONDS
	_build_left = _build_seconds
	if _fx != null:
		_fx.call(&"set_enabled", true)
		_fx.call(&"drive", 0.0, 0.0, 0.0, 1.0, _phase)
	_set_cut(_build_lo)
	set_process(true)


## True while the build line is rising.
func is_building() -> bool:
	return _build_left >= 0.0


func _process(delta: float) -> void:
	if _build_left < 0.0:
		set_process(false)
		return
	_build_left -= delta
	var k: float = clampf(1.0 - _build_left / _build_seconds, 0.0, 1.0)
	var cut: float = lerpf(_build_lo, _build_hi, smoothstep(0.0, 1.0, k))
	_set_cut(cut)
	if _build_left <= 0.0:
		_end_build()
		_apply_look()
		set_process(false)


func _set_cut(cut: float) -> void:
	for g: GeometryInstance3D in _building:
		if is_instance_valid(g):
			g.set_instance_shader_parameter(&"build_cut", cut)
	if _fx != null:
		_fx.call(&"build_line", cut - global_position.y, _build_left > 0.0)


## Puts back the materials play_build swapped out.
func _end_build() -> void:
	var was_building: bool = not _building.is_empty()
	for g: GeometryInstance3D in _building:
		if not is_instance_valid(g):
			continue
		var mi: MeshInstance3D = g as MeshInstance3D
		for i: int in range(mi.get_surface_override_material_count()):
			mi.set_surface_override_material(i, null)
		mi.material_overlay = null
	_building.clear()
	if was_building and _fx != null and is_instance_valid(_fx):
		_fx.call(&"build_line", 0.0, false)
	_build_left = -1.0


func _in_fx(n: Node) -> bool:
	var cur: Node = n
	while cur != null and cur != model:
		if cur.has_meta(&"fx"):
			return true
		cur = cur.get_parent()
	return false


## The arm tip in world space, where the hand meets what it serves: over a belt the point between
## the finger tips, where the base of a held item sits; at a machine the front of that base, as
## far ahead as the held item (or, empty, the largest item) reaches. The view's position when it
## has no arm.
func arm_tip() -> Vector3:
	if _hand == null:
		return global_position
	var at: Vector3 = _hand.global_transform * Vector3(0.0, -(_palm_drop + _finger_len), 0.0)
	return at + global_basis * Vector3(sin(_tip_yaw), 0.0, cos(_tip_yaw)) * _tip_front


## The item the arm is drawn holding, &"" when empty.
func held_item() -> StringName:
	return _held_item if _held != null and _held.visible else &""


func held_node() -> MeshInstance3D:
	return _held


## Poses the arm at swing share `q` (0 at the pick-up, 1 at the drop) holding `item`, as the swing
## shows it, for checks that walk the whole swing. An empty `item` poses the hand at rest.
func pose_swing(q: float, item: StringName) -> void:
	if _hand == null or Game.sim == null:
		return
	if _ends_stale:
		_resolve_ends(Game.sim)
	_reach_item = &""
	_finger_len = _finger_target(item)
	var tip: Vector3 = _tip_path(q, item, false) if item != &"" else _idle_pose(0.0)
	_pose_arm(tip, item)
	_show_held(item, tip)


func _animate_arm(sim: Sim, tick: int, fraction: float, delta: float) -> void:
	if built and _ends_stale and is_inside_tree():
		_resolve_ends(sim)
	var held: StringName = &""
	var tip: Vector3 = _rest_pose()
	var q: float = 0.0
	if built:
		var v: Dictionary = sim.inserter_view(entity_id)
		held = v.get("held", &"")
		var swing: float = float(_def.swing_ticks)
		var s: float = sim.satisfaction(entity_id)
		if held != &"":
			# Progress counts the tick the item was taken, so the swing spans swing - s ticks.
			var done: float = float(v.get("progress", 0.0)) * swing
			q = clampf((done + fraction * s - s) / maxf(swing - s, 0.001), 0.0, 1.0)
			tip = _tip_path(q, held, false)
		elif tick == _drop_tick:
			tip = _tip_path(1.0 - fraction, _drop_item, true, fraction)
		else:
			tip = _idle_pose(fraction)
	var gripped: StringName = held
	if held == &"" and built:
		gripped = _drop_item if tick == _drop_tick and (fraction < 0.5 or _reach_item == &"") else _reach_item
	var want: float = _finger_target(gripped)
	_finger_len = move_toward(_finger_len, want, FINGER_RATE * delta) if delta > 0.0 else want
	_pose_arm(tip, gripped)
	_show_held(held, tip)


## Shows `item` in the hand at pose `tip`.
func _show_held(item: StringName, tip: Vector3) -> void:
	if item == &"":
		if _held != null:
			_held.visible = false
		return
	if _held == null:
		_held = MeshInstance3D.new()
		_held.name = "Held"
		add_child(_held)
	if item != _held_item:
		_held_item = item
		_held.mesh = ItemMeshes.mesh(item)
	_held.visible = true
	_held.transform = Transform3D(Basis(Vector3.UP, tip.x).scaled(Vector3.ONE * HELD_SCALE), _pose_point(tip))


## Where the base of a held item sits at swing share `q`, as (yaw, reach, height) in the view's
## frame: yaw 0 faces the pick-up cell (+Z), reach is from the turret axis, height over the base.
## `returning` is the empty hand going back after a drop, `fraction` through the tick it has for
## that; it ends where the hand waits, or at the item it reaches for.
func _tip_path(q: float, item: StringName, returning: bool, fraction: float = 0.0) -> Vector3:
	var a: Vector3 = _end_down(0, item)
	var b: Vector3 = _end_down(1, item)
	b.x = a.x + fposmod(b.x - a.x, TAU)
	var carry: float = _carry_height()
	var a_up: Vector3 = Vector3(a.x, a.y, carry)
	var b_up: Vector3 = Vector3(b.x, b.y, carry)
	var a_in: Vector3 = Vector3(a.x, minf(a.y, REACH_TURN), carry)
	var b_in: Vector3 = Vector3(b.x, minf(b.y, REACH_TURN), carry)
	if q < SWING_LIFT:
		var t: float = q / SWING_LIFT
		if returning:
			var wait: Vector3 = _idle_pose(fraction)
			wait.x = a_up.x + angle_difference(a_up.x, wait.x)
			return _ease(wait, a_up, t)
		return _ease(a, a_up, t)
	if q < SWING_IN:
		return _ease(a_up, a_in, (q - SWING_LIFT) / (SWING_IN - SWING_LIFT))
	if q < SWING_TURN:
		return _ease(a_in, b_in, (q - SWING_IN) / (SWING_TURN - SWING_IN))
	if q < SWING_OUT:
		return _ease(b_in, b_up, (q - SWING_TURN) / (SWING_OUT - SWING_TURN))
	return _ease(b_up, b, (q - SWING_OUT) / (1.0 - SWING_OUT))


static func _ease(from: Vector3, to: Vector3, t: float) -> Vector3:
	return from.lerp(to, smoothstep(0.0, 1.0, clampf(t, 0.0, 1.0)))


static func _pose_point(p: Vector3) -> Vector3:
	return Vector3(sin(p.x) * p.y, p.z, cos(p.x) * p.y)


## The handover pose at end `which` (0 pick-up, 1 drop) for `item`: on a belt the point the belt
## draws items at (or, picking up, where the taken item was drawn), at a machine just short of its
## face, and folded over the inserter when there is nothing there to serve.
func _end_down(which: int, item: StringName) -> Vector3:
	var end: Dictionary = _ends[which]
	var kind: int = end.get("kind", END_REST)
	var yaw: float = end.get("yaw", 0.0 if which == 0 else PI)
	if kind == END_BELT:
		if which == 0 and _picked_at.is_finite():
			var l: Vector3 = to_local(_picked_at)
			return Vector3(atan2(l.x, l.z), Vector2(l.x, l.z).length(), l.y)
		return Vector3(yaw, float(end["reach"]), float(end["y"]))
	if kind == END_FACE:
		return Vector3(yaw, _face_reach(which, item), float(end["y"]))
	return Vector3(yaw, REACH_REST, _carry_height())


## How far out the hand hands `item` over at machine end `which`: the item FACE_GAP short of the
## first solid part ahead of it and of the hand while it lowers or lifts there, drawn in further
## while the arm's links would touch the machine. With no `item` (an empty hand waiting at the
## pick-up end), as for the largest.
func _face_reach(which: int, item: StringName) -> float:
	var end: Dictionary = _ends[which]
	var known: bool = item != &""
	var cache: Dictionary = end["cache"]
	var key: StringName = item if known else &""
	if cache.has(key):
		var kept: float = cache[key]
		return kept
	var room: float = _item_reach(item) if known else _item_reach_max
	var tall: float = _finger_target(item) if known else _item_h_max
	var y0: float = end["y"]
	var carry: float = _carry_height()
	var top: float = carry + tall + _palm_drop + HAND_TOP
	var faces: PackedFloat32Array = end["faces"]
	var face: float = REACH_MAX + room + FACE_GAP
	for k: int in range(faces.size()):
		if y0 + float(k) * FACE_STEP <= top:
			face = minf(face, faces[k])
	var reach: float = clampf(face - room - FACE_GAP, REACH_REST, REACH_MAX)
	while reach > REACH_REST and not (_links_clear(reach, y0 + tall + _palm_drop, y0, faces) and _links_clear(reach, carry + tall + _palm_drop, y0, faces)):
		reach -= FACE_STEP * 0.5
	reach = maxf(reach, REACH_REST)
	cache[key] = reach
	return reach


## True when the upper arm and forearm, bent to put the wrist `reach` out at height `wrist_h`, stand
## LINK_CLEAR short of face profile `faces` (bands from height `y0`).
func _links_clear(reach: float, wrist_h: float, y0: float, faces: PackedFloat32Array) -> bool:
	var bend: Vector2 = _bend(Vector2(reach, wrist_h - _shoulder_y))
	var shoulder: Vector2 = Vector2(0.0, _shoulder_y)
	var elbow: Vector2 = shoulder + Vector2(cos(bend.x), sin(bend.x)) * _upper_len
	var wrist: Vector2 = elbow + Vector2(cos(bend.y), sin(bend.y)) * _fore_len
	var steps: int = 12
	for i: int in range(steps * 2 + 1):
		var p: Vector2 = shoulder.lerp(elbow, float(i) / float(steps)) if i <= steps else elbow.lerp(wrist, float(i - steps) / float(steps))
		var k: int = roundi((p.y - y0) / FACE_STEP)
		if k >= 0 and k < faces.size() and p.x + LINK_CLEAR > faces[k]:
			return false
	return true


## Upper arm and forearm angles (from level, toward the reach) that put the wrist at `rel` from
## the shoulder, elbow up.
func _bend(rel: Vector2) -> Vector2:
	var d: float = clampf(rel.length(), absf(_upper_len - _fore_len) + 0.001, _upper_len + _fore_len - 0.001)
	var open: float = acos(clampf((_upper_len * _upper_len + d * d - _fore_len * _fore_len) / (2.0 * _upper_len * d), -1.0, 1.0))
	var t1: float = atan2(rel.y, rel.x) + open
	var elbow: Vector2 = Vector2(cos(t1), sin(t1)) * _upper_len
	var to_wrist: Vector2 = rel.normalized() * d - elbow
	return Vector2(t1, atan2(to_wrist.y, to_wrist.x))


## The empty hand over a belt's handover point, or over where it last took an item from its
## pick-up belt, clear of the tallest item passing under it.
func _hover(which: int) -> Vector3:
	var end: Dictionary = _ends[which]
	var up: float = float(end["y"]) + _item_h_max + HOVER_CLEAR
	if which == 0 and _pick_spot.is_finite():
		var l: Vector3 = to_local(_pick_spot)
		return Vector3(atan2(l.x, l.z), Vector2(l.x, l.z).length(), up)
	return Vector3(float(end["yaw"]), float(end["reach"]), up)


## Where the empty hand is `fraction` through a tick: waiting over its pick-up belt or at its
## machine's face, or, when the sim takes an item next tick, reaching down to that item by
## REACH_SHARE of the tick.
func _idle_pose(fraction: float) -> Vector3:
	var t: float = clampf(fraction / REACH_SHARE, 0.0, 1.0)
	match int(_ends[0].get("kind", END_REST)):
		END_BELT:
			var wait: Vector3 = _hover(0)
			var item_at: Vector3 = _reach_point() if _reach_item != &"" else Vector3.INF
			if not item_at.is_finite():
				return wait
			var l: Vector3 = to_local(item_at)
			var reach: Vector3 = Vector3(atan2(l.x, l.z), Vector2(l.x, l.z).length(), l.y)
			reach.x = wait.x + angle_difference(wait.x, reach.x)
			return _ease(wait, reach, t)
		END_FACE:
			var wait: Vector3 = _end_down(0, &"")
			if _reach_item == &"":
				return wait
			return _ease(wait, _end_down(0, _reach_item), t)
	return _rest_pose()


## The item the sim's inserter takes on the next tick: the first item behind it that the cell in
## front takes now (core/inserter.gd _pick), or &"".
func _next_pick(sim: Sim) -> StringName:
	if _hand == null or sim.satisfaction(entity_id) <= 0.0:
		return &""
	var fwd: Vector2i = Grid.dir_vec(facing)
	for item: StringName in sim.cell_items(origin - fwd):
		if sim.cell_accepts(origin + fwd, item):
			return item
	return &""


## Where the front-most item on the pick-up belt is drawn this frame, or INF.
func _reach_point() -> Vector3:
	var drawer: BeltItems = _belt_drawer()
	if drawer == null:
		return Vector3.INF
	var cell: Vector2i = origin - Grid.dir_vec(facing)
	var best: int = -1
	var slot: int = -1
	for i: int in range(drawer.item_count()):
		if drawer.item_cell(i) == cell and drawer.item_slot(i) > slot:
			slot = drawer.item_slot(i)
			best = i
	return drawer.item_position(best) if best >= 0 else Vector3.INF


## Views' belt drawer, or null.
func _belt_drawer() -> BeltItems:
	var views: Node = get_parent()
	if views == null:
		return null
	return views.get(&"belt_items") as BeltItems


func _rest_pose() -> Vector3:
	return Vector3(0.0, REACH_REST, _body_top + BODY_CLEAR)


## The height a carried item's base travels at: over the inserter's own body, and over the
## tallest item on any belt it serves.
func _carry_height() -> float:
	var h: float = _body_top + BODY_CLEAR
	for end: Dictionary in _ends:
		if int(end.get("kind", END_REST)) == END_BELT:
			h = maxf(h, float(end["y"]) + _item_h_max + HOVER_CLEAR)
	return h


## Bends the arm so the finger tips meet `tip` (yaw, reach, height) with the hand level, the
## fingers spread for `item`.
func _pose_arm(tip: Vector3, item: StringName) -> void:
	_arm.rotation = Vector3(0.0, tip.x, 0.0)
	var bend: Vector2 = _bend(Vector2(tip.y, tip.z + _palm_drop + _finger_len - _shoulder_y))
	_upper.rotation = Vector3(PI * 0.5 - bend.x, 0.0, 0.0)
	_fore.rotation = Vector3(bend.x - bend.y, 0.0, 0.0)
	_hand.rotation = Vector3(bend.y - PI * 0.5, 0.0, 0.0)
	var spread: float = SPREAD_EMPTY
	if item != &"":
		var box: AABB = ItemMeshes.mesh(item).get_aabb()
		spread = maxf(absf(box.position.x), absf(box.end.x)) * HELD_SCALE + FINGER_GAP + _finger_half
	for i: int in range(_fingers.size()):
		var f: Node3D = _fingers[i]
		f.position.x = spread * (-1.0 if i == 0 else 1.0)
		f.scale = Vector3(1.0, _finger_len, 1.0)
	var near: Dictionary = _ends[0]
	if absf(angle_difference(tip.x, float(_ends[1].get("yaw", PI)))) < absf(angle_difference(tip.x, float(_ends[0].get("yaw", 0.0)))):
		near = _ends[1]
	_tip_yaw = tip.x
	_tip_front = 0.0
	if int(near.get("kind", END_REST)) == END_FACE:
		_tip_front = _item_reach(item) if item != &"" else maxf(_item_reach_max, 0.0)


## Fingers reach from the palm to the held item's base; empty, they are as long as the tallest item,
## so one taken into the hand never pokes through the palm.
func _finger_target(item: StringName) -> float:
	if item == &"":
		return _item_h_max if _item_reach_max >= 0.0 else FINGER_EMPTY
	return ItemMeshes.mesh(item).get_aabb().size.y * HELD_SCALE


func _item_reach(item: StringName) -> float:
	var box: AABB = ItemMeshes.mesh(item).get_aabb()
	return maxf(maxf(absf(box.position.x), absf(box.end.x)), maxf(absf(box.position.z), absf(box.end.z))) * HELD_SCALE


static func _measure_items(sim: Sim) -> void:
	_item_reach_max = 0.0
	for item: StringName in sim.data.item_ids:
		var box: AABB = ItemMeshes.mesh(item).get_aabb()
		_item_reach_max = maxf(_item_reach_max, maxf(maxf(absf(box.position.x), absf(box.end.x)), maxf(absf(box.position.z), absf(box.end.z))) * HELD_SCALE)
		_item_h_max = maxf(_item_h_max, box.size.y * HELD_SCALE)


## Finds what the inserter serves behind and in front: a built belt or splitter, a built machine,
## or nothing (empty, or a blueprint).
func _resolve_ends(sim: Sim) -> void:
	_ends_stale = false
	if _item_reach_max < 0.0:
		_measure_items(sim)
	var fwd: Vector2i = Grid.dir_vec(facing)
	var pick_sig: String = _end_sigs[0]
	_ends[0] = _end_at(sim, 0, origin - fwd, facing, 0.0)
	_ends[1] = _end_at(sim, 1, origin + fwd, Grid.opposite(facing), PI)
	if _end_sigs[0] != pick_sig:
		_pick_spot = Vector3.INF


## {kind, yaw, reach, y} for the cell at end `which`, the inserter standing on edge `side` of it.
## A belt's reach and y are its handover point; a machine's reach is the distance to its face.
func _end_at(sim: Sim, which: int, cell: Vector2i, side: int, yaw: float) -> Dictionary:
	var rest: Dictionary = {"kind": END_REST, "yaw": yaw}
	var id: int = sim.entity_at(cell)
	var e: Dictionary = sim.entity(id) if id != 0 else {}
	if e.is_empty() or not bool(e.get("built", false)):
		_end_sigs[which] = ""
		return rest
	var def: GameData.MachineDef = sim.data.machine(e["def"])
	if def == null:
		return rest
	var piece: StringName = def.id
	if def.kind == &"belt":
		piece = Placement.belt_piece(sim, cell, int(e["rotation"]))
	var sig: String = "%d %d %s %s %d %s" % [id, int(e["rotation"]), str(e["origin"]), piece, facing, str(origin)]
	if sig == _end_sigs[which] and not _ends[which].is_empty():
		return _ends[which]
	if def.kind == &"belt" or def.kind == &"splitter":
		var hp: Vector3 = Placement.belt_hand_point(sim, cell, side)
		if not hp.is_finite():
			return rest
		var l: Vector3 = to_local(hp)
		_end_sigs[which] = sig
		return {"kind": END_BELT, "yaw": atan2(l.x, l.z), "reach": Vector2(l.x, l.z).length(), "y": l.y}
	var other: Variant = _by_id.get(id)
	if other == null or not is_instance_valid(other):
		# Its view is not made yet; look again next frame.
		_ends_stale = true
		return rest
	var y0: float = float(Placement.info(Placement.BELT_STRAIGHT)["surface_y"])
	var dir: Vector3 = (global_basis * Vector3(sin(yaw), 0.0, cos(yaw))).normalized()
	var faces: PackedFloat32Array = _face_profile((other as Node3D).get(&"model") as Node3D, dir, y0)
	_end_sigs[which] = sig
	return {"kind": END_FACE, "yaw": yaw, "faces": faces, "y": y0, "cache": {}}


## How far from the turret axis, along `dir`, the first solid part of `model` stands across the
## hand's path, at each FACE_STEP of height from `y0` over the inserter's base up to FACE_HEIGHT
## above it. INF where nothing is there.
func _face_profile(model_node: Node3D, dir: Vector3, y0: float) -> PackedFloat32Array:
	var bands: int = floori(FACE_HEIGHT / FACE_STEP) + 1
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(bands)
	out.fill(INF)
	if model_node == null:
		return out
	var across: Vector3 = Vector3.UP.cross(dir).normalized()
	var base: Vector3 = global_position
	var path: AABB = AABB(base + Vector3.UP * y0 - across * FACE_HALF_WIDTH, Vector3.ZERO)
	path = path.expand(base + Vector3.UP * (y0 + FACE_HEIGHT) + across * FACE_HALF_WIDTH + dir * FACE_FAR)
	for n: Node in model_node.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh == null or _is_loose(mi, model_node):
			continue
		var xf: Transform3D = mi.global_transform
		if not (xf * mi.mesh.get_aabb()).intersects(path):
			continue
		var tm: TriangleMesh = mi.mesh.generate_triangle_mesh()
		if tm == null:
			continue
		var inv: Transform3D = xf.affine_inverse()
		var dir_l: Vector3 = inv.basis * dir
		var w: float = -FACE_HALF_WIDTH
		while w <= FACE_HALF_WIDTH + 0.001:
			for k: int in range(bands):
				var from: Vector3 = base + across * w + Vector3.UP * (y0 + float(k) * FACE_STEP)
				var hit: Dictionary = tm.intersect_ray(inv * from, dir_l)
				if not hit.is_empty():
					var dist: float = (xf * (hit["position"] as Vector3) - from).dot(dir)
					if dist >= 0.0 and dist < out[k]:
						out[k] = dist
			w += FACE_STEP
	return out


static func _is_loose(n: Node, top: Node) -> bool:
	var cur: Node = n
	while cur != null and cur != top:
		if LOOSE.has(String(cur.name)):
			return true
		cur = cur.get_parent()
	return false


## Where the item an inserter just took from a belt was drawn, or INF: Views' belt drawer keeps it
## for the tick the hand takes it.
func _belt_pick_point(sim: Sim, item: StringName) -> Vector3:
	if int(_ends[0].get("kind", END_REST)) != END_BELT:
		return Vector3.INF
	var drawer: BeltItems = _belt_drawer()
	if drawer == null:
		return Vector3.INF
	return drawer.picked_from(sim, origin - Grid.dir_vec(facing), item)


func _build_model(piece_id: StringName) -> void:
	_end_build()
	if model != null:
		remove_child(model)
		model.queue_free()
		model = null
	if _held != null:
		_held.queue_free()
		_held = null
		_held_item = &""
	_glow_meshes.clear()
	_arm = null
	_rotor = null
	_fx = null
	piece = piece_id
	var ps: PackedScene = Placement.scene(piece_id)
	if ps == null:
		push_warning("no scene for machine %s" % piece_id)
		model = Node3D.new()
	else:
		model = ps.instantiate() as Node3D
	model.name = "Model"
	add_child(model)
	for body: Node in model.find_children("*", "CollisionObject3D", true, false):
		body.set_meta(&"entity_id", entity_id)
	_arm = model.get_node_or_null(^"Arm") as Node3D
	_upper = model.get_node_or_null(^"Arm/Upper") as Node3D
	_fore = model.get_node_or_null(^"Arm/Upper/Fore") as Node3D
	_hand = model.get_node_or_null(^"Arm/Upper/Fore/Hand") as Node3D
	_fingers.clear()
	_ends_stale = true
	if _hand != null and _upper != null and _fore != null:
		_shoulder_y = _arm.position.y + _upper.position.y
		_upper_len = _fore.position.y
		_fore_len = _hand.position.y
		for f_name: String in ["FingerL", "FingerR"]:
			var f: MeshInstance3D = _hand.get_node_or_null(f_name) as MeshInstance3D
			if f != null:
				_fingers.append(f)
				_palm_drop = -f.position.y
				_finger_half = f.mesh.get_aabb().size.x * 0.5 if f.mesh != null else 0.0
		var body_mesh: MeshInstance3D = model.get_node_or_null(^"Body") as MeshInstance3D
		_body_top = body_mesh.mesh.get_aabb().end.y if body_mesh != null and body_mesh.mesh != null else 0.0
	else:
		_hand = null
	var rotor: MeshInstance3D = model.get_node_or_null(^"Rotor") as MeshInstance3D
	if rotor != null and rotor.mesh != null:
		_rotor = rotor
		_rotor_axis = _thinnest_axis(rotor.mesh.get_aabb())
	_fx = model.get_node_or_null(^"Fx") as Node3D
	_apply_look()


## Holograms while a blueprint, with no effects; once built, the scene's own materials with the
## belt scroll and the working glow laid over them, and the effects ready to run.
func _apply_look() -> void:
	if model == null:
		return
	if _build_left >= 0.0:
		_end_build()
	_glow_meshes.clear()
	var lamp: Node = model.get_node_or_null(^"Lamp")
	if _fx != null:
		_fx.call(&"set_enabled", built)
	_show_footprint(not built)
	if not built:
		if lamp != null:
			lamp.free()
		Looks.paint(model, Looks.ghost(Looks.BLUEPRINT))
		if _stuck:
			_paint_stuck()
		if _held != null:
			_held.visible = false
		return
	if _stuck:
		_stuck = false
		_paint_stuck()
	Looks.paint(model, null)
	var surface: GeometryInstance3D = model.get_node_or_null(^"Surface") as GeometryInstance3D
	if surface != null:
		surface.material_override = Looks.belt()
	var lit: bool = false
	var body: MeshInstance3D = model.get_node_or_null(^"Body") as MeshInstance3D
	if body != null and body.mesh != null:
		for i: int in range(body.mesh.get_surface_count()):
			if Looks.is_glow(body.mesh.surface_get_material(i)):
				body.set_surface_override_material(i, Looks.glow())
				lit = true
		if lit:
			_glow_meshes.append(body)
	var marker: Node3D = model.get_node_or_null(^"glow") as Node3D
	if not lit and marker != null and LAMP_KINDS.has(kind) and lamp == null:
		var lamp_mesh: MeshInstance3D = MeshInstance3D.new()
		lamp_mesh.name = "Lamp"
		var sphere: SphereMesh = SphereMesh.new()
		sphere.radius = LAMP_RADIUS
		sphere.height = LAMP_RADIUS * 2.0
		lamp_mesh.mesh = sphere
		lamp_mesh.material_override = Looks.lamp()
		lamp_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lamp_mesh.position = marker.position
		model.add_child(lamp_mesh)
		_glow_meshes.append(lamp_mesh)
	elif lamp != null:
		var g: GeometryInstance3D = lamp as GeometryInstance3D
		g.material_override = Looks.lamp()
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.visible = true
		_glow_meshes.append(g)
	apply_state(working, progress, satisfaction)


static func _thinnest_axis(box: AABB) -> Vector3:
	var s: Vector3 = box.size
	if s.x <= s.y and s.x <= s.z:
		return Vector3.RIGHT
	if s.y <= s.z:
		return Vector3.UP
	return Vector3.BACK
