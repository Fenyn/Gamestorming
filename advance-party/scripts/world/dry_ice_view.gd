## Vents and sublimation for the dry ice patches in the basin. Finds the patches node
## (patches_path, or the first node named DryIcePatches in the tree), puts a jet on every Marker3D
## of each patch and a ground spread on the patch itself, and sets each slab's `sublimate`.
## The Clouds moment sets the forces. This node never reads the sim.
##
## The patches are found on the first call that needs them, and again at most once a second
## while none are found, so a moment can run before the basin joins the tree.
extends Node

@export var patches_path: NodePath
@export var patches_name: String = "DryIcePatches"
@export var slab_name: String = "Slab"
@export var jet_scene: PackedScene
@export var ground_scene: PackedScene
## Force of each vent relative to its patch, by marker order. The list repeats.
@export var vent_strengths: PackedFloat32Array = PackedFloat32Array([1.0])
## Seconds between searches while no patches are found.
@export var retry_seconds: float = 1.0

var _bound: bool = false
var _last_try_msec: int = -1
var _slabs: Array[GeometryInstance3D] = []
var _jets: Array[Array] = []
var _grounds: Array[Node3D] = []
var _forces: PackedFloat32Array = PackedFloat32Array()
var _sublimate: float = 0.0
var _seed: int = -1


## Number of patches found, 0 until bound.
func patch_count() -> int:
	_bind()
	return _forces.size()


## Force of patch `i`, 0 to 1, as last set.
func force(i: int) -> float:
	if i < 0 or i >= _forces.size():
		return 0.0
	return _forces[i]


func set_force(i: int, value: float) -> void:
	_bind()
	if i < 0 or i >= _forces.size():
		return
	var f: float = clampf(value, 0.0, 1.0)
	_forces[i] = f
	var jets: Array = _jets[i]
	for j: int in range(jets.size()):
		var jet: Node3D = jets[j]
		jet.set(&"force", f * _strength(j))
	if _grounds[i] != null:
		_grounds[i].set(&"force", f)


## The largest patch force, for a vent sound.
func strongest() -> float:
	var top: float = 0.0
	for f: float in _forces:
		top = maxf(top, f)
	return top


func sublimate() -> float:
	return _sublimate


## 0 keeps every slab whole, 1 has sublimated them all away. The shader cuts a slab away at 1
## but still draws it, so the slab is hidden there.
func set_sublimate(value: float) -> void:
	_bind()
	_sublimate = clampf(value, 0.0, 1.0)
	for slab: GeometryInstance3D in _slabs:
		_set_slab(slab)


func _set_slab(slab: GeometryInstance3D) -> void:
	slab.set_instance_shader_parameter(&"sublimate", _sublimate)
	slab.visible = _sublimate < 1.0


## Seeds every vent, for captures that must repeat exactly.
func fix_seed(base_seed: int) -> void:
	_seed = base_seed
	_seed_vents()


func _strength(j: int) -> float:
	if vent_strengths.is_empty():
		return 1.0
	return vent_strengths[j % vent_strengths.size()]


func _bind() -> void:
	if _bound or not is_inside_tree():
		return
	var now: int = Time.get_ticks_msec()
	if _last_try_msec >= 0 and float(now - _last_try_msec) < retry_seconds * 1000.0:
		return
	_last_try_msec = now
	var patches: Node = null
	if not patches_path.is_empty():
		patches = get_node_or_null(patches_path)
	if patches == null:
		patches = get_tree().root.find_child(patches_name, true, false)
	if patches == null:
		return
	_bound = true
	for child: Node in patches.get_children():
		var patch: Node3D = child as Node3D
		if patch == null:
			continue
		var slab: GeometryInstance3D = patch.get_node_or_null(NodePath(slab_name)) as GeometryInstance3D
		if slab != null:
			_slabs.append(slab)
			_set_slab(slab)
		var jets: Array[Node3D] = []
		if jet_scene != null:
			var markers: Array[Marker3D] = []
			for m: Node in patch.get_children():
				if m is Marker3D:
					markers.append(m as Marker3D)
			for m: Marker3D in markers:
				jets.append(_spawn(jet_scene, m.global_transform))
			if markers.is_empty():
				jets.append(_spawn(jet_scene, patch.global_transform))
		_jets.append(jets)
		_grounds.append(_spawn(ground_scene, patch.global_transform) if ground_scene != null else null)
		_forces.append(0.0)
	if _seed >= 0:
		_seed_vents()


func _spawn(scene: PackedScene, xform: Transform3D) -> Node3D:
	var node: Node3D = scene.instantiate() as Node3D
	add_child(node)
	# Unrotated, so the wind built into the vents stays in world axes.
	node.global_transform = Transform3D(Basis.IDENTITY, xform.origin)
	return node


func _seed_vents() -> void:
	var k: int = _seed
	for jets: Array in _jets:
		for jet: Variant in jets:
			(jet as Node).call(&"fix_seed", k)
			k += 8
	for g: Node3D in _grounds:
		if g != null:
			g.call(&"fix_seed", k)
			k += 8
