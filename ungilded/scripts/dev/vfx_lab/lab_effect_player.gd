class_name LabEffectPlayer
extends RefCounted

static func spawn(entry: Dictionary, parent: Node3D, effect_scale: float) -> Node3D:
	var packed: PackedScene = load(String(entry.scene)) as PackedScene
	if packed == null:
		return null
	var effect: Node3D = packed.instantiate() as Node3D
	if effect == null:
		return null
	var native: bool = bool(entry.get("native", false))
	if native:
		_set_if_present(effect, &"Lifetime", 3.0)
		_set_if_present(effect, &"ImpactHeight", 0.75)
		_set_if_present(effect, &"FxScale", effect_scale * 0.72)
	else:
		_strip_demo_scripts(effect)
		effect.scale *= float(entry.get("scale", 1.0)) * effect_scale
	effect.position.y += float(entry.get("offset_y", 0.0))
	parent.add_child(effect)
	var emitters: Array[GPUParticles3D] = []
	_collect_emitters(effect, emitters)
	var subordinate: Array[Node] = []
	for emitter: GPUParticles3D in emitters:
		if not emitter.sub_emitter.is_empty():
			var child: Node = emitter.get_node_or_null(emitter.sub_emitter)
			if child != null:
				subordinate.append(child)
	for index: int in range(emitters.size()):
		var emitter: GPUParticles3D = emitters[index]
		emitter.use_fixed_seed = true
		emitter.seed = 4100 + index
		emitter.visibility_aabb = AABB(Vector3(-15, -10, -15), Vector3(30, 30, 30))
		if not native:
			emitter.local_coords = true
		if not subordinate.has(emitter) and (not native or emitter.emitting):
			emitter.restart()
	if not native:
		_play_animations(effect)
	return effect

static func _strip_demo_scripts(node: Node) -> void:
	for child: Node in node.get_children():
		_strip_demo_scripts(child)
	if node.get_script() != null:
		node.set_script(null)

static func _collect_emitters(node: Node, output: Array[GPUParticles3D]) -> void:
	if node is GPUParticles3D:
		output.append(node as GPUParticles3D)
	for child: Node in node.get_children():
		_collect_emitters(child, output)

static func _play_animations(node: Node) -> void:
	if node is AnimationPlayer:
		var player: AnimationPlayer = node as AnimationPlayer
		for animation: StringName in player.get_animation_list():
			if animation != &"RESET":
				player.play(animation)
				break
	for child: Node in node.get_children():
		_play_animations(child)

static func _set_if_present(node: Node, property: StringName, value: Variant) -> void:
	for info: Dictionary in node.get_property_list():
		if StringName(info.name) == property:
			node.set(property, value)
			return
