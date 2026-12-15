## Clouds: the dry ice patches erupt in tall vapour jets one after another, and the first cloud
## wisps form overhead while the jets are at their height. Animates stage_clouds from 0 to 1 and
## sets the vents through its DryIceView child.
##
## After the moment each vent keeps a low plume while dry ice is left, and the slabs shrink as it
## goes. dry_ice_left carries the amount left; planet_view sets it every frame. During the moment
## the slabs shrink from whole to that amount, so a moment held until dawn still erupts from them.
extends "res://scenes/fx/stages/stage_moment.gd"

const AtmoGlobals = preload("res://scripts/world/atmo_globals.gd")

## Seconds after the start at which each patch erupts, in the order the patches node lists them.
## The list repeats for more patches.
@export var patch_starts: PackedFloat32Array = PackedFloat32Array([0.25])
## Seconds for a jet to reach full force.
@export_range(0.05, 5.0, 0.05, "suffix:s") var jet_rise: float = 0.7
## Fractions of the duration. The jets hold full force until settle_start, then ease down to the
## low plume by settle_end.
@export_range(0.0, 1.0) var settle_start: float = 0.55
@export_range(0.0, 1.0) var settle_end: float = 0.85
## Fractions of the duration over which stage_clouds goes from 0 to 1.
@export_range(0.0, 1.0) var clouds_start: float = 0.15
@export_range(0.0, 1.0) var clouds_end: float = 1.0
## Above 1, stage_clouds starts slowly. The sky shows cirrus from 0.05 and heaps from 0.3.
@export_range(0.5, 4.0) var clouds_ease: float = 1.2
## Force of the low plume once the eruption settles, 0 to 1.
@export_range(0.0, 1.0) var steady_force: float = 0.18
## Below this fraction of dry ice left, the plume tapers to nothing.
@export_range(0.0, 1.0) var taper_below: float = 0.1
## Fraction of the basin's dry ice still frozen: 1 whole, 0 gone. A stand-in until Sim has a dry
## ice query.
@export_range(0.0, 1.0) var dry_ice_left: float = 1.0: set = set_dry_ice_left

@onready var _view: Node = $DryIceView


func set_dry_ice_left(value: float) -> void:
	var v: float = clampf(value, 0.0, 1.0)
	if v == dry_ice_left:
		return
	dry_ice_left = v
	if is_node_ready() and is_done():
		_apply_vents(1.0)


## stage_clouds at fraction t of the moment.
func clouds_at(t: float) -> float:
	if t >= 1.0:
		return 1.0
	var u: float = clampf(inverse_lerp(clouds_start, clouds_end, t), 0.0, 1.0)
	return pow(u, clouds_ease)


## Force of patch `patch`, 0 to 1, at fraction t of the moment.
func jet_force(patch: int, t: float) -> float:
	if t <= 0.0:
		return 0.0
	var plume: float = plume_force()
	if t >= 1.0:
		return plume
	var start: float = 0.0
	if not patch_starts.is_empty():
		start = patch_starts[patch % patch_starts.size()]
	var rise: float = clampf((t * duration - start) / jet_rise, 0.0, 1.0)
	var on: float = 1.0 - (1.0 - rise) * (1.0 - rise)
	var settle: float = smoothstep(settle_start, settle_end, t)
	return on * (plume + (1.0 - plume) * (1.0 - settle))


## Force of the low plume left after the eruption, from dry_ice_left.
func plume_force() -> float:
	if taper_below <= 0.0:
		return steady_force if dry_ice_left > 0.0 else 0.0
	return steady_force * smoothstep(0.0, taper_below, dry_ice_left)


## The strongest vent force now, 0 to 1, for a vent sound.
func vent_force() -> float:
	return float(_view.call(&"strongest"))


## Seeds the vents, for captures that must repeat exactly.
func fix_seed(base_seed: int) -> void:
	_view.call(&"fix_seed", base_seed)


func _apply(t: float) -> void:
	AtmoGlobals.set_value(&"stage_clouds", clouds_at(t))
	_apply_vents(t)


func _apply_vents(t: float) -> void:
	if not is_node_ready():
		return
	var count: int = int(_view.call(&"patch_count"))
	for i: int in range(count):
		_view.call(&"set_force", i, jet_force(i, t))
	var gone: float = 1.0 - dry_ice_left
	_view.call(&"set_sublimate", gone if t >= 1.0 else gone * smoothstep(0.0, 1.0, t))
