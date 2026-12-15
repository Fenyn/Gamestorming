## Blue sky: a front of blue climbs from the horizon to the zenith, the daytime stars go out
## behind it, and exposure lifts when it closes overhead. Animates stage_sky from 0 to 1.
## Started at day_time 0 it plays as the first blue sunrise.
extends "res://scenes/fx/stages/stage_moment.gd"

const AtmoGlobals = preload("res://scripts/world/atmo_globals.gd")

## Fractions of the duration. The front leaves the horizon at sweep_start and closes
## overhead at sweep_end.
@export_range(0.0, 1.0) var sweep_start: float = 0.03
@export_range(0.0, 1.0) var sweep_end: float = 0.64
## 0 moves the front at a steady rate. 1 eases it in at the horizon and out overhead.
@export_range(0.0, 1.0) var sweep_ease: float = 0.5
@export var lift_stops: float = 0.55
## The lift peaks this far after the front closes, then falls back to 0 over lift_fall.
@export_range(0.0, 1.0) var lift_rise: float = 0.035
@export_range(0.0, 1.0) var lift_fall: float = 0.16


func sky_at(t: float) -> float:
	var u: float = clampf(inverse_lerp(sweep_start, sweep_end, t), 0.0, 1.0)
	return lerpf(u, smoothstep(0.0, 1.0, u), sweep_ease)


func lift_at(t: float) -> float:
	var peak: float = sweep_end + lift_rise
	if t <= sweep_end:
		return 0.0
	if t < peak:
		return lift_stops * smoothstep(sweep_end, peak, t)
	var fall: float = clampf((t - peak) / maxf(lift_fall, 0.001), 0.0, 1.0)
	return lift_stops * (1.0 - smoothstep(0.0, 1.0, fall))


func _apply(t: float) -> void:
	var sky: float = 1.0 if t >= 1.0 else sky_at(t)
	var lift: float = 0.0 if t >= 1.0 else lift_at(t)
	AtmoGlobals.set_value(&"stage_sky", sky)
	if not is_inside_tree():
		return
	var atmosphere: Node = get_tree().get_first_node_in_group(&"atmosphere")
	if atmosphere != null:
		atmosphere.set(&"exposure_lift", lift)
