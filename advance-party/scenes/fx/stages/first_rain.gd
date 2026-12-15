## First rain: the overcast closes and the light dims, then rain starts round the player and
## builds, and the pond fills over the back half. Animates stage_rain and pond_level from 0 to 1.
##
## After the moment this node owns the weather. stage_rain is the rain falling now: the first
## storm holds for storm_hold seconds after the moment and clears over storm_fade, then one
## shower comes each afternoon, skipping a shower that would start before the storm has cleared.
## weather_at() reads only the sim clock, so a loaded game shows the same weather with nothing
## saved; planet_view feeds the clock through set_clock(). pond_level stays at what the rain left.
##
## Hooks: sting_cue marks the first drops. rain_intensity (0 to 1) is how hard drops fall now; it
## follows stage_rain, and rain_intensity_changed fires whenever it changes, including on
## set_reached() and reset(), so a visor that connects early also hears a loaded save. finished
## and sting_cue never fire from set_reached().
extends "res://scenes/fx/stages/stage_moment.gd"

signal rain_intensity_changed(value: float)

const AtmoGlobals = preload("res://scripts/world/atmo_globals.gd")

## Fraction of the duration at which stage_rain reaches 1.
@export_range(0.0, 1.0) var dim_end: float = 0.5
## Drops start to fall once stage_rain passes drops_from, and fall in full at stage_rain 1.
@export_range(0.0, 1.0) var drops_from: float = 0.35
## Above 1 the first drops come sparse and the rain builds late.
@export_range(0.5, 4.0) var rain_ease: float = 2.0
## Fraction of the duration at which the pond starts to rise. It is full at the end.
@export_range(0.0, 1.0) var pond_start: float = 0.5
@export_range(0.5, 4.0) var pond_ease: float = 1.0

@export_group("Weather")
## Seconds the first storm keeps raining after the moment ends, then seconds it takes to clear.
@export var storm_hold: float = 150.0
@export var storm_fade: float = 30.0
## The daily shower starts this many seconds after dawn (day tick 0).
@export var shower_at: float = 330.0
@export var shower_length: float = 100.0
@export var shower_build: float = 20.0
@export var shower_clear: float = 20.0

var rain_intensity: float = 0.0

var _clocked: bool = false
var _start_tick: int = -1
var _tick: int = 0
var _day_tick: int = 0

@onready var _rain: Node3D = $Rain


## The sim clock: the tick this moment starts (planet_view's start_tick(), -1 before First rain
## fires), the tick now and the day tick now. Once the moment is reached, stage_rain follows
## weather_at() for it.
func set_clock(start_tick: int, tick: int, day_tick: int) -> void:
	_clocked = true
	_start_tick = start_tick
	_tick = tick
	_day_tick = day_tick
	if is_done():
		_set_rain(_weather_now())


## stage_rain from the sim clock alone: 0 before the moment's start tick, 1 through the moment
## and the storm's hold, then the storm clearing and each day's shower.
func weather_at(start_tick: int, tick: int, day_tick: int) -> float:
	if start_tick < 0 or tick < start_tick:
		return 0.0
	var tps: float = float(GameData.TICKS_PER_SECOND)
	var since: float = float(tick - start_tick) / tps
	var hold_end: float = duration + storm_hold
	var storm: float = 1.0
	if since > hold_end:
		storm = 1.0 - smoothstep(0.0, 1.0, (since - hold_end) / maxf(storm_fade, 0.001))
	var storm_over: int = start_tick + int(ceil((hold_end + storm_fade) * tps))
	var shower_start: int = tick - day_tick + int(round(shower_at * tps))
	var shower: float = 0.0
	if shower_start >= storm_over:
		shower = _shower(float(tick - shower_start) / tps)
	return maxf(storm, shower)


func rain_at(t: float) -> float:
	if t >= 1.0:
		return 1.0
	return smoothstep(0.0, 1.0, clampf(t / maxf(dim_end, 0.0001), 0.0, 1.0))


func pond_at(t: float) -> float:
	if t >= 1.0:
		return 1.0
	var u: float = clampf(inverse_lerp(pond_start, 1.0, t), 0.0, 1.0)
	return pow(smoothstep(0.0, 1.0, u), pond_ease)


## How hard drops fall for a given stage_rain.
func drops_for(rain: float) -> float:
	if rain <= drops_from:
		return 0.0
	return pow(clampf((rain - drops_from) / maxf(1.0 - drops_from, 0.0001), 0.0, 1.0), rain_ease)


## Seeds the rain, for captures that must repeat exactly.
func fix_seed(base_seed: int) -> void:
	_rain.call(&"fix_seed", base_seed)


func _apply(t: float) -> void:
	AtmoGlobals.set_value(&"pond_level", pond_at(t))
	if t >= 1.0:
		_set_rain(_weather_now())
	else:
		_set_rain(rain_at(t))


## With no clock fed yet, the storm is still on.
func _weather_now() -> float:
	if not _clocked:
		return 1.0
	return weather_at(_start_tick, _tick, _day_tick)


func _set_rain(rain: float) -> void:
	AtmoGlobals.set_value(&"stage_rain", rain)
	var drops: float = drops_for(rain)
	if is_node_ready():
		_rain.set(&"intensity", drops)
	if drops != rain_intensity:
		rain_intensity = drops
		rain_intensity_changed.emit(drops)


func _shower(x: float) -> float:
	if x <= 0.0 or x >= shower_length:
		return 0.0
	if x < shower_build:
		return smoothstep(0.0, shower_build, x)
	if x > shower_length - shower_clear:
		return 1.0 - smoothstep(shower_length - shower_clear, shower_length, x)
	return 1.0
