class_name LabEffectSupport
extends RefCounted

var sources: Array[Node3D] = []
var copies: Array[Node3D] = []

func attach(effect: Node3D, destination: Node3D) -> void:
	clear()
	_collect(effect, destination)
	sync()

func _collect(node: Node, destination: Node3D) -> void:
	if node is Light3D or node is Decal:
		var copy: Node3D = node.duplicate(0) as Node3D
		copy.set_script(null)
		destination.add_child(copy)
		sources.append(node as Node3D)
		copies.append(copy)
	for child: Node in node.get_children():
		_collect(child, destination)

func sync() -> void:
	for index: int in range(sources.size() - 1, -1, -1):
		if not is_instance_valid(sources[index]):
			copies[index].queue_free()
			sources.remove_at(index)
			copies.remove_at(index)
			continue
		var source: Node3D = sources[index]
		var copy: Node3D = copies[index]
		copy.global_transform = source.global_transform
		copy.visible = source.is_visible_in_tree()
		if source is Light3D:
			var source_light: Light3D = source as Light3D
			var copy_light: Light3D = copy as Light3D
			copy_light.light_energy = source_light.light_energy
			copy_light.light_color = source_light.light_color
		elif source is Decal:
			var source_decal: Decal = source as Decal
			var copy_decal: Decal = copy as Decal
			copy_decal.modulate = source_decal.modulate
			copy_decal.emission_energy = source_decal.emission_energy

func clear() -> void:
	for copy: Node3D in copies:
		if is_instance_valid(copy):
			copy.get_parent().remove_child(copy)
			copy.queue_free()
	sources.clear()
	copies.clear()
