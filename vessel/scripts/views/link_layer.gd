class_name LinkLayer
extends Node3D
## Keeps one LinkView per belt or pipe in the sim.

var _sim: VesselSim
var _runner: SimRunner
var _views: Dictionary = {}  # LinkState -> LinkView


func bind(sim: VesselSim, runner: SimRunner) -> void:
	_sim = sim
	_runner = runner
	for l: LinkState in sim.logistics.links:
		_spawn(l)
	sim.link_added.connect(_spawn)
	sim.link_removed.connect(_despawn)


func _spawn(l: LinkState) -> void:
	var v: LinkView = LinkView.new()
	v.link = l
	v.data = _sim.data
	v.runner = _runner
	add_child(v)
	_views[l] = v


func _despawn(l: LinkState) -> void:
	var v: LinkView = _views.get(l) as LinkView
	if v != null:
		v.queue_free()
	_views.erase(l)
