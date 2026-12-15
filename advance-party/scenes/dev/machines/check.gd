extends SceneTree
## Scripted check for the machine and item scenes against data/. Prints SPIKE RESULT: PASS or FAIL.
## Run: godot --headless --path . --script res://scenes/dev/machines/check.gd
##
## Every machine in data/machines.json, the belt and pipe pieces the views place for them, and every
## solid item. The audit (scenes/dev/audit) measures footprints at four rotations, colliders against
## the mesh, ports and neighbours in the world; this covers what it does not: each scene loads,
## fills its footprint, keeps its collider on the machines layer inside the footprint, has the parts
## the views drive by name, and each item is the size a belt carries.

const Placement = preload("res://scripts/views/placement.gd")

const EPS: float = 0.002
## How far a machine's foot may reach under the ground. A machine that stands in the pond (area
## "pond") floats at the full waterline and reaches down into the water, so it is not held to this.
const SINK_MAX: float = 0.05
const LAYER_MACHINES: int = 4
## A model fills at least FILL_ONE of its footprint along one axis and FILL_BOTH along both.
## Pipe pieces are thin by nature and skip it.
const FILL_ONE: float = 0.8
const FILL_BOTH: float = 0.4
## The pieces the views place for belt and pipe entities, each 1 x 1.
const PIECES: Array[StringName] = [&"belt_straight", &"belt_corner_left", &"belt_corner_right", &"pipe_straight", &"pipe_elbow", &"pipe_tee", &"pipe_cross"]
## Nodes the entity view finds by name and moves.
const MOVING: Dictionary = {&"inserter": ["Arm"], &"wind_turbine": ["Rotor"]}
## Nodes left out of the model's bounds: effects and port fittings always, and for its footprint
## and ground the parts that move, which the audit follows through their motion.
const NOT_MODEL: Array[String] = ["Fx", "Ports"]
const NOT_AT_REST: Array[String] = ["Fx", "Ports", "Arm", "Rotor", "Lamp"]
## A wind turbine is a mast under a rotor that sweeps its footprint, so it does not fill it.
const FILL_EXEMPT: Array[StringName] = [&"wind_turbine"]
## Item scenes are built about 0.3 m across (tools/assets/build_items.gd); a belt carries nothing
## larger than ITEM_MAX or smaller than ITEM_MIN on its longest side.
const ITEM_MAX: float = 0.31
const ITEM_MIN: float = 0.22
const ITEM_CENTRE: float = 0.03

var _fails: PackedStringArray = []


func _init() -> void:
	var data: GameData = GameData.load_dir()
	if not data.errors.is_empty():
		_fail("data/ does not load: " + "; ".join(data.errors))
	var machines: int = 0
	var ids: Array = data.machines.keys()
	ids.sort()
	for id: StringName in ids:
		var def: GameData.MachineDef = data.machine(id)
		_check_machine(id, def.size, def)
		machines += 1
	for piece: StringName in PIECES:
		_check_machine(piece, Vector2i.ONE, null)
		machines += 1
	if Placement.scene(&"pipe_cap") == null:
		_fail("pipe_cap: no scene")
	var items: int = 0
	for item: StringName in data.items:
		if data.is_fluid(item) or data.is_packed_machine(item):
			continue
		_check_item(item)
		items += 1
	for f: String in _fails:
		print("FAIL: ", f)
	print("machines and pieces %d, items %d, failures %d" % [machines, items, _fails.size()])
	print("SPIKE RESULT: ", "PASS" if _fails.is_empty() else "FAIL (%d)" % _fails.size())
	quit(0 if _fails.is_empty() else 1)


func _fail(msg: String) -> void:
	_fails.append(msg)


## The bounds of the model's meshes, leaving out any under a node named in `skip`.
func _bounds(root: Node3D, skip: Array[String]) -> AABB:
	var box: AABB = AABB()
	var first: bool = true
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh == null or _under(mi, root, skip):
			continue
		var b: AABB = _rel_xf(mi, root) * mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


static func _under(n: Node, root: Node, names: Array[String]) -> bool:
	var cur: Node = n
	while cur != null and cur != root:
		if names.has(String(cur.name)):
			return true
		cur = cur.get_parent()
	return false


static func _rel_xf(n: Node3D, root: Node3D) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	var cur: Node = n
	while cur != root and cur != null:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _check_machine(id: StringName, size: Vector2i, def: GameData.MachineDef) -> void:
	var ps: PackedScene = Placement.scene(id)
	if ps == null:
		_fail("%s: no scene" % id)
		return
	var root: Node3D = ps.instantiate() as Node3D
	if root == null:
		_fail("%s: root is not a Node3D" % id)
		return
	var w: float = float(size.x)
	var d: float = float(size.y)
	var body: MeshInstance3D = root.get_node_or_null(^"Body") as MeshInstance3D
	if body == null or body.mesh == null:
		_fail("%s: no Body mesh node" % id)
		root.free()
		return
	var box: AABB = _bounds(root, NOT_AT_REST)
	var whole: AABB = _bounds(root, NOT_MODEL)
	if box.position.x < -w * 0.5 - EPS or box.end.x > w * 0.5 + EPS:
		_fail("%s: model x %.3f..%.3f spills outside +-%.2f" % [id, box.position.x, box.end.x, w * 0.5])
	if box.position.z < -d * 0.5 - EPS or box.end.z > d * 0.5 + EPS:
		_fail("%s: model z %.3f..%.3f spills outside +-%.2f" % [id, box.position.z, box.end.z, d * 0.5])
	if box.position.y > EPS:
		_fail("%s: model base at y=%.3f floats over the ground" % [id, box.position.y])
	var in_pond: bool = def != null and def.area == &"pond"
	if box.position.y < -SINK_MAX and not in_pond:
		_fail("%s: model reaches %.3f m under the ground" % [id, -box.position.y])
	var fill_x: float = box.size.x / w
	var fill_z: float = box.size.z / d
	var thin: bool = String(id).begins_with("pipe") or FILL_EXEMPT.has(id)
	if not thin and (maxf(fill_x, fill_z) < FILL_ONE or minf(fill_x, fill_z) < FILL_BOTH):
		_fail("%s: model %.2f x %.2f does not fill its %d x %d footprint" % [id, box.size.x, box.size.z, size.x, size.y])
	_check_collider(id, root, w, d, whole)
	for part: String in MOVING.get(id, []):
		if root.get_node_or_null(NodePath(part)) == null:
			_fail("%s: no %s node" % [id, part])
	if String(id).begins_with("belt") and root.get_node_or_null(^"Surface") == null:
		_fail("%s: no Surface mesh node" % id)
	root.free()


## A Collider on the machines layer that hits nothing itself, with at least one box, every box
## inside the footprint, none under the ground and none above the model.
func _check_collider(id: StringName, root: Node3D, w: float, d: float, model: AABB) -> void:
	var sb: StaticBody3D = root.get_node_or_null(^"Collider") as StaticBody3D
	if sb == null:
		_fail("%s: no Collider StaticBody3D" % id)
		return
	if sb.collision_layer != LAYER_MACHINES or sb.collision_mask != 0:
		_fail("%s: collider layer %d mask %d, expected layer %d mask 0" % [id, sb.collision_layer, sb.collision_mask, LAYER_MACHINES])
	var shapes: Array[Node] = sb.find_children("*", "CollisionShape3D", true, false)
	if shapes.is_empty():
		_fail("%s: collider has no shapes" % id)
	for n: Node in shapes:
		var cs: CollisionShape3D = n as CollisionShape3D
		if cs.shape == null:
			_fail("%s: %s has no shape" % [id, cs.name])
			continue
		var b: AABB = _rel_xf(cs, root) * _shape_box(cs.shape)
		if b.position.x < -w * 0.5 - EPS or b.end.x > w * 0.5 + EPS or b.position.z < -d * 0.5 - EPS or b.end.z > d * 0.5 + EPS:
			_fail("%s: collider %s reaches outside the footprint (%s)" % [id, cs.name, str(b)])
		if b.position.y < -EPS:
			_fail("%s: collider %s starts %.3f m under the ground" % [id, cs.name, -b.position.y])
		if b.end.y > model.end.y + 0.05:
			_fail("%s: collider %s top %.3f m over the model's %.3f m" % [id, cs.name, b.end.y, model.end.y])


static func _shape_box(s: Shape3D) -> AABB:
	if s is BoxShape3D:
		var size: Vector3 = (s as BoxShape3D).size
		return AABB(-size * 0.5, size)
	if s is CylinderShape3D:
		var c: CylinderShape3D = s as CylinderShape3D
		return AABB(Vector3(-c.radius, -c.height * 0.5, -c.radius), Vector3(c.radius * 2.0, c.height, c.radius * 2.0))
	return s.get_debug_mesh().get_aabb()


func _check_item(id: StringName) -> void:
	var path: String = "res://scenes/items/%s.tscn" % id
	if not ResourceLoader.exists(path):
		_fail("item %s: no scene" % id)
		return
	var mi: MeshInstance3D = (load(path) as PackedScene).instantiate() as MeshInstance3D
	if mi == null or mi.mesh == null:
		_fail("item %s: root is not a MeshInstance3D with a mesh" % id)
		if mi != null:
			mi.free()
		return
	var b: AABB = mi.mesh.get_aabb()
	var longest: float = maxf(maxf(b.size.x, b.size.z), b.size.y)
	if absf(b.position.y) > EPS:
		_fail("item %s: base at y=%.3f, expected 0" % [id, b.position.y])
	if longest > ITEM_MAX:
		_fail("item %s: %.3f x %.3f x %.3f is over %.2f m" % [id, b.size.x, b.size.y, b.size.z, ITEM_MAX])
	if longest < ITEM_MIN:
		_fail("item %s: longest side %.3f is under %.2f m" % [id, longest, ITEM_MIN])
	if absf(b.get_center().x) > ITEM_CENTRE or absf(b.get_center().z) > ITEM_CENTRE:
		_fail("item %s: not centred on the origin" % id)
	if mi.position != Vector3.ZERO:
		_fail("item %s: root is not at the origin" % id)
	mi.free()
