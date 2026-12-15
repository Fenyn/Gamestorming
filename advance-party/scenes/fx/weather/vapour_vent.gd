## A vapour vent built from GPUParticles3D layers that answer one force value: 0 is off and 1 is
## a full eruption. A layer's meta "force_range" (Vector2) is where its amount ramps from none to
## all. Its meta "speed_range" (Vector2), when set, scales its launch speed from x at
## force_range.x up to y at force 1. Each instance copies its process materials, so vents can run
## at different forces.
extends Node3D

var force: float = 0.0: set = set_force

var _layers: Array[GPUParticles3D] = []
var _base_speed: Array[Vector2] = []


func _ready() -> void:
	for child: Node in get_children():
		var layer: GPUParticles3D = child as GPUParticles3D
		if layer == null:
			continue
		var speed: Vector2 = Vector2.ZERO
		var mat: ParticleProcessMaterial = layer.process_material as ParticleProcessMaterial
		if mat != null:
			mat = mat.duplicate() as ParticleProcessMaterial
			layer.process_material = mat
			speed = Vector2(mat.initial_velocity_min, mat.initial_velocity_max)
		_layers.append(layer)
		_base_speed.append(speed)
	_apply_force()


func set_force(value: float) -> void:
	var f: float = clampf(value, 0.0, 1.0)
	if f == force:
		return
	force = f
	if is_node_ready():
		_apply_force()


## Seeds every layer, for captures that must repeat exactly.
func fix_seed(base_seed: int) -> void:
	for i: int in range(_layers.size()):
		_layers[i].use_fixed_seed = true
		_layers[i].seed = base_seed + i


func _apply_force() -> void:
	for i: int in range(_layers.size()):
		var layer: GPUParticles3D = _layers[i]
		var span: Vector2 = layer.get_meta(&"force_range", Vector2(0.0, 1.0))
		var ratio: float = 0.0
		if force > 0.0:
			ratio = smoothstep(span.x, span.y, force) if span.y > span.x else (1.0 if force >= span.x else 0.0)
		layer.amount_ratio = ratio
		layer.emitting = ratio > 0.0
		if layer.has_meta(&"speed_range"):
			var mat: ParticleProcessMaterial = layer.process_material as ParticleProcessMaterial
			var scale: Vector2 = layer.get_meta(&"speed_range")
			var k: float = lerpf(scale.x, scale.y, clampf(inverse_lerp(span.x, 1.0, force), 0.0, 1.0))
			mat.initial_velocity_min = _base_speed[i].x * k
			mat.initial_velocity_max = _base_speed[i].y * k
