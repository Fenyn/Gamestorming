## Thaw: the melt line leaves the thaw origin, crosses the crater floor over most of the moment,
## then runs out past the rim. A low band of mist lifts off the line while it is in the crater.
## Animates stage_thaw from 0 to 1.
##
## The terrain puts the line at thaw_reach * pow(stage_thaw, thaw_curve) metres from thaw_origin
## (terrain_common). This moment reads those uniforms from terrain_material, so the pacing here
## is in metres from the origin. After cross_end the global eases on to 1, which gives the
## terrain's far fade (from thaw_fade_start) the last second or so.
## Sound hooks: sting_cue is the deep crack at the start, rumble_cue a short low rumble at
## rumble_time. Neither has a position.
extends "res://scenes/fx/stages/stage_moment.gd"

signal rumble_cue()

const AtmoGlobals = preload("res://scripts/world/atmo_globals.gd")

@export_range(0.0, 60.0, 0.05, "suffix:s") var rumble_time: float = 5.0
## The material whose thaw_* uniforms turn stage_thaw into a radius.
@export var terrain_material: ShaderMaterial
## Height of the crater floor the mist rises from.
@export var ground_height: float = 0.0
## Fraction of the duration before the line leaves the origin.
@export_range(0.0, 1.0) var hold: float = 0.04
## The line is crater_radius metres out at cross_end, then runs on to its full reach at the end.
@export var crater_radius: float = 125.0
@export_range(0.0, 1.0) var cross_end: float = 0.75
## Above 1 the line starts slowly near the origin.
@export_range(0.5, 4.0) var cross_ease: float = 1.5
## Mist rises off the line while it is closer than this to the origin, and thins out over the
## last mist_fade metres.
@export var mist_reach: float = 150.0
@export var mist_fade: float = 40.0
## The mist emitter's full amount covers a line this long; a shorter line gets a share of it.
@export var mist_full_length: float = 800.0
## Metres added to half the terrain's warp when the mist searches for the line.
@export var search_margin: float = 8.0

var _rumbled: bool = false
var _bound: bool = false
var _reach: float = 0.0
var _curve: float = 1.0

@onready var _mist: GPUParticles3D = $Mist


func play() -> void:
	if not is_playing() and not is_done():
		_rumbled = false
	super()


func reset() -> void:
	_rumbled = false
	super()


## stage_thaw at fraction t of the moment.
func thaw_at(t: float) -> float:
	if t >= 1.0:
		return 1.0
	if t <= hold:
		return 0.0
	_bind()
	var at_rim: float = _thaw_for(crater_radius)
	if t <= cross_end:
		var u: float = (t - hold) / maxf(cross_end - hold, 0.0001)
		return _thaw_for(crater_radius * pow(u, cross_ease))
	var w: float = (t - cross_end) / maxf(1.0 - cross_end, 0.0001)
	return lerpf(at_rim, 1.0, smoothstep(0.0, 1.0, w))


## Metres from the thaw origin to the melt line at fraction t of the moment, before the terrain's
## warp.
func front_at(t: float) -> float:
	_bind()
	return _reach * pow(thaw_at(t), _curve)


func _thaw_for(metres: float) -> float:
	if _reach <= 0.0:
		return 0.0
	return pow(clampf(metres / _reach, 0.0, 1.0), 1.0 / _curve)


## Seeds the mist, for captures that must repeat exactly.
func fix_seed(base_seed: int) -> void:
	_mist.use_fixed_seed = true
	_mist.seed = base_seed


func _process(delta: float) -> void:
	var was_playing: bool = is_playing()
	super(delta)
	if was_playing and not _rumbled and _elapsed >= rumble_time:
		_rumbled = true
		rumble_cue.emit()


func _apply(t: float) -> void:
	AtmoGlobals.set_value(&"stage_thaw", thaw_at(t))
	if not is_node_ready():
		return
	var front: float = front_at(t)
	var ratio: float = 0.0
	if t > 0.0 and t < 1.0 and front > 0.0:
		var share: float = clampf(TAU * front / maxf(mist_full_length, 1.0), 0.04, 1.0)
		ratio = share * (1.0 - smoothstep(mist_reach - mist_fade, mist_reach, front))
	_mist.amount_ratio = ratio
	_mist.emitting = ratio > 0.0
	var mat: ShaderMaterial = _mist.process_material as ShaderMaterial
	mat.set_shader_parameter(&"front_metres", front)


## Reads the terrain's thaw uniforms into the pacing and the mist material, once.
func _bind() -> void:
	if _bound:
		return
	_bound = true
	if terrain_material == null or terrain_material.shader == null:
		_reach = crater_radius
		_curve = 1.0
		return
	_reach = _param(&"thaw_reach")
	_curve = maxf(_param(&"thaw_curve"), 0.001)
	if not is_node_ready():
		_bound = false
		return
	var mat: ShaderMaterial = _mist.process_material as ShaderMaterial
	for uniform_name: StringName in [&"thaw_origin", &"thaw_reach", &"thaw_band", &"thaw_warp", &"thaw_curve", &"thaw_fade_start", &"thaw_breakup", &"thaw_edge", &"noise_fbm"]:
		mat.set_shader_parameter(uniform_name, _value(uniform_name))
	mat.set_shader_parameter(&"ground_height", ground_height)
	mat.set_shader_parameter(&"search_half_width", _param(&"thaw_warp") * 0.5 + search_margin)


func _param(uniform_name: StringName) -> float:
	var v: Variant = _value(uniform_name)
	if v is float or v is int:
		return float(v)
	return 0.0


func _value(uniform_name: StringName) -> Variant:
	var v: Variant = terrain_material.get_shader_parameter(uniform_name)
	if v == null:
		v = RenderingServer.shader_get_parameter_default(terrain_material.shader.get_rid(), uniform_name)
	return v
