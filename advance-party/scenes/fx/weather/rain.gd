## Rain round the active camera: streak layers in boxes that follow the camera, slanted by a
## steady wind, and splashes where the near layer's drops hit the ground. A GPUParticles3D child
## with the meta "rain_layer" is a drop layer. Drops are left behind in the world as the camera
## moves. intensity 0 stops new drops; the ones falling land first.
extends Node3D

@export_range(0.0, 1.0) var intensity: float = 0.0: set = set_intensity

var _layers: Array[GPUParticles3D] = []
var _splashes: Array[GPUParticles3D] = []
# A height field shown again keeps its old heights until the camera moves a whole metre.
var _ground_stale: bool = true

@onready var _ground: VisualInstance3D = $Ground


func _ready() -> void:
	for child: Node in get_children():
		var p: GPUParticles3D = child as GPUParticles3D
		if p == null:
			continue
		if p.has_meta(&"rain_layer"):
			_layers.append(p)
		else:
			_splashes.append(p)
	_apply()


func set_intensity(value: float) -> void:
	var v: float = clampf(value, 0.0, 1.0)
	if v == intensity:
		return
	intensity = v
	if is_node_ready():
		_apply()


## Seeds every layer, for captures that must repeat exactly.
func fix_seed(base_seed: int) -> void:
	var k: int = base_seed
	for p: GPUParticles3D in _layers + _splashes:
		p.use_fixed_seed = true
		p.seed = k
		k += 1


func is_raining() -> bool:
	for p: GPUParticles3D in _layers:
		if p.emitting:
			return true
	return false


func _apply() -> void:
	for p: GPUParticles3D in _layers:
		p.amount_ratio = intensity
		p.emitting = intensity > 0.0
	if not _ground.visible:
		_ground_stale = true
	_ground.visible = intensity > 0.0
	set_process(intensity > 0.0)
	_follow()


func _process(_delta: float) -> void:
	_follow()
	if _ground_stale:
		_ground_stale = false
		RenderingServer.particles_collision_height_field_update(_ground.get_base())


func _follow() -> void:
	if not is_inside_tree():
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null:
		global_position = cam.global_position
