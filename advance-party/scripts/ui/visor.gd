## The helmet visor: a full-screen overlay under the HUD that draws the glass, frost, dust, rain,
## strain and blackout on shaders/visor.gdshader, and plays the Soft suit moment, after which the
## frost is gone for good.
##
## Place it as the first child of the UI CanvasLayer so the HUD draws over it. It takes no input.
## - With use_sim on and Game.sim set: frost follows planet_frost and grows at night (sun_factor),
##   rain follows stage_rain, dust collects with time and clears in rain. A loaded game (_ready,
##   resync, Game.sim_replaced) with Soft suit fired jumps to clean glass with no animation.
## - A refilled or blackout sim event wipes the dust from the centre out, with or without a sim.
## - Otherwise frost, dust and rain follow test_frost, test_dust and test_rain.
## - EventBus.stage_moment_started with soft_suit_stage plays the moment. With sting_cue it sends
##   EventBus.stage_sting, and with soft_suit_finished EventBus.stage_moment_finished, both for
##   soft_suit_stage.
## - strain and blackout come from the survival presenter. The visor never reads them from the sim.
##   Both drive one closing view: strain darkens, greys and blurs from the edges in toward a small
##   clear oval and pulses slowly; blackout carries on from there to black. Blackout with strain
##   below 1 is the wake, which starts blurred and grey and clears as it opens. A refilled event
##   that adds air while strain shows fades that look out over refill_clear_seconds instead of
##   dropping it in one frame.
extends Control

## The Soft suit moment began: a warm front leaves the centre of the glass.
signal soft_suit_started()
## The beat for the Soft suit sound sting. Once per moment.
signal sting_cue()
## The Soft suit moment ended. The glass is clean and stays clean.
signal soft_suit_finished()

const AtmoGlobals = preload("res://scripts/world/atmo_globals.gd")
## The strain pulse stays under 2 beats a second so it never reads as flicker.
const PULSE_HZ_LIMIT: float = 1.9

enum Suit { IDLE, PLAYING, DONE }

## False hides every layer. The Soft suit moment still runs and emits its signals.
@export var enabled: bool = true:
	set(value):
		enabled = value
		if _glass != null:
			_glass.visible = value
## Off: every layer follows its test value even when Game.sim is set. For dev scenes and captures.
@export var use_sim: bool = true

@export_group("Layers")
@export_range(0.0, 1.0) var glass_strength: float = 1.0
@export_range(0.0, 1.0) var frost_strength: float = 1.0
@export_range(0.0, 1.0) var dust_strength: float = 1.0
@export_range(0.0, 1.0) var rain_strength: float = 1.0
## Scales strain before it shapes the view. Blackout always reaches full black.
@export_range(0.0, 1.0) var strain_strength: float = 1.0
## 1 bends the scene through rain drops. 0 keeps their shading and samples the scene straight.
@export_range(0.0, 1.0) var refraction: float = 1.0

@export_group("Survival")
## 0 to 1: the view closes in from the edges toward a small clear oval, with a slow pulse.
@export_range(0.0, 1.0) var strain: float = 0.0
## 0 to 1: the view closes on from where strain left it. 1 is fully black at any strain.
@export_range(0.0, 1.0) var blackout: float = 0.0

@export_group("Strain")
## The clear oval's height over its width.
@export_range(0.2, 1.0) var tunnel_squash: float = 0.6
## Where the dark starts at strain 0 and at strain 1, in half screen heights from the centre.
@export var edge_calm: float = 0.65
@export var edge_strained: float = 0.2
## How far the dark takes to go from clear to full, at strain 0 and at strain 1.
@export var soft_calm: float = 0.75
@export var soft_strained: float = 0.42
## Full dark at strain 1. Blackout takes it on to black.
@export_range(0.0, 1.0) var dark_strained: float = 0.95
## Above 1 the dark comes on fast at low strain and slows toward strain 1.
@export_range(1.0, 6.0) var dark_ease: float = 3.5
## Colour drained at the edge of view at strain 1. The centre loses a third of it.
@export_range(0.0, 1.0) var grey_strained: float = 0.85
## Blur at the edge of view at strain 1, in mip levels.
@export_range(0.0, 6.0) var blur_strained: float = 2.5
## Share of the soft width that colour and focus take to go, so the rim of the clear oval greys
## and blurs before it darkens.
@export_range(0.05, 1.0) var focus_share: float = 0.6
## Beats a second at strain 0 and at strain 1, never above PULSE_HZ_LIMIT.
@export_range(0.1, 1.9) var pulse_hz_calm: float = 0.6
@export_range(0.1, 1.9) var pulse_hz_strained: float = 1.3
## How far a beat pushes the dark in at strain 1, in half screen heights.
@export_range(0.0, 0.3) var pulse_depth: float = 0.06
## Blur (mip levels) and colour drained over the whole view as the wake begins.
@export_range(0.0, 6.0) var wake_blur: float = 4.0
@export_range(0.0, 1.0) var wake_grey: float = 0.8
## Seconds for the view to clear when a refill brings air back while strain shows. 0 clears at once.
@export_range(0.0, 2.0, 0.05, "suffix:s") var refill_clear_seconds: float = 0.5

@export_group("Without a sim")
@export_range(0.0, 1.0) var test_frost: float = 0.0
@export_range(0.0, 1.0) var test_dust: float = 0.0
@export_range(0.0, 1.0) var test_rain: float = 0.0

@export_group("Frost")
## Share of the frost that stays by day. Night (sun_factor 0) shows all of it.
@export_range(0.0, 1.0) var frost_day_share: float = 0.55
## The sun lights the frost from this many degrees off the view direction.
@export_range(1.0, 90.0, 0.5, "suffix:deg") var glint_cone_degrees: float = 70.0

@export_group("Dust")
## Seconds outside for clean glass to reach full dust.
@export var dust_collect_seconds: float = 150.0
## Seconds of full rain to wash full dust off.
@export var dust_wash_seconds: float = 20.0
## Seconds for the refill wipe to spread from the centre to the corners.
@export var wipe_seconds: float = 0.7

@export_group("Soft suit")
@export var soft_suit_stage: StringName = &"soft_suit"
@export_range(1.0, 30.0, 0.1, "suffix:s") var soft_suit_seconds: float = 10.0
@export_range(0.0, 30.0, 0.05, "suffix:s") var sting_time: float = 0.5
## Fractions of the moment. The front leaves the centre at front_start and passes the corners at
## front_end; front_curve below 1 crosses the clear middle fast and the frost slowly.
@export_range(0.0, 1.0) var front_start: float = 0.04
@export_range(0.0, 1.0) var front_end: float = 0.8
@export_range(0.1, 2.0) var front_curve: float = 0.55
## Melt drops rise from melt_from to melt_full, hold, and are gone from melt_fade to the end.
@export_range(0.0, 1.0) var melt_from: float = 0.2
@export_range(0.0, 1.0) var melt_full: float = 0.4
@export_range(0.0, 1.0) var melt_fade: float = 0.72
## A shine crosses the clean glass from flash_peak - flash_width to flash_peak + flash_width,
## brightest at flash_peak.
@export_range(0.0, 1.0) var flash_peak: float = 0.85
@export_range(0.0, 1.0) var flash_width: float = 0.1

var _glass: ColorRect = null
var _material: ShaderMaterial = null
var _time: float = 0.0
var _dust: float = 0.0
var _wipe: float = 0.0
var _wiping: bool = false
var _suit: Suit = Suit.IDLE
var _suit_elapsed: float = 0.0
var _stung: bool = false
var _pulse_phase: float = 0.0
## The strain look pushed last frame.
var _shown_strain: float = 0.0
## Seconds left to wait for strain to fall after a refill.
var _clear_wait: float = 0.0
## The strain look a refill is fading out, and how much of it is left, 1 down to 0 across
## refill_clear_seconds. 0 when nothing is fading.
var _clear_from: float = 0.0
var _clear_left: float = 0.0


func _ready() -> void:
	_glass = $Glass
	_material = _glass.material as ShaderMaterial
	_glass.visible = enabled
	resync()
	_push()


func _enter_tree() -> void:
	var bus: Node = get_node_or_null(^"/root/EventBus")
	if bus != null:
		_link(bus, &"sim_event", _on_sim_event)
		_link(bus, &"stage_moment_started", _on_moment_started)
	var game: Node = get_node_or_null(^"/root/Game")
	if game != null:
		_link(game, &"sim_replaced", resync)


func _exit_tree() -> void:
	var bus: Node = get_node_or_null(^"/root/EventBus")
	if bus != null:
		_unlink(bus, &"sim_event", _on_sim_event)
		_unlink(bus, &"stage_moment_started", _on_moment_started)
	var game: Node = get_node_or_null(^"/root/Game")
	if game != null:
		_unlink(game, &"sim_replaced", resync)


func _link(source: Node, sig: StringName, target: Callable) -> void:
	if source.has_signal(sig) and not source.is_connected(sig, target):
		source.connect(sig, target)


func _unlink(source: Node, sig: StringName, target: Callable) -> void:
	if source.has_signal(sig) and source.is_connected(sig, target):
		source.disconnect(sig, target)


func _process(delta: float) -> void:
	_time += delta
	_pulse_phase = fmod(_pulse_phase + delta * pulse_hz(maxf(_strain_look(), _shown_strain)), 1.0)
	_advance_suit(delta)
	_advance_clearing(delta)
	if _sim() != null and not bool(get_node(^"/root/Game").get(&"paused")):
		_collect_dust(delta)
	if _wiping:
		_wipe += delta / maxf(wipe_seconds, 0.001)
		if _wipe >= 1.0:
			_wiping = false
			_wipe = 0.0
			_dust = 0.0
	_push()


## Reads the Soft suit stage from Game.sim: fired means clean glass at once, with no signals;
## not fired puts the frost back. Clears collected dust. Does nothing without a sim.
func resync() -> void:
	var sim: Sim = _sim()
	if sim == null:
		return
	_dust = 0.0
	_wiping = false
	_wipe = 0.0
	_clear_wait = 0.0
	_clear_from = 0.0
	_clear_left = 0.0
	var fired: bool = false
	for row: Dictionary in sim.stages():
		if StringName(row["id"]) == soft_suit_stage:
			fired = bool(row["fired"])
	set_soft_suit_reached(fired)


## Starts the Soft suit moment. Does nothing while it plays or once it is done.
func play_soft_suit() -> void:
	if _suit == Suit.PLAYING or _suit == Suit.DONE:
		return
	_suit = Suit.PLAYING
	_suit_elapsed = 0.0
	_stung = false
	soft_suit_started.emit()


## True jumps to the end of the Soft suit moment, clean glass, with no animation and no signals.
## False puts the frost back and stops a moment that is playing, also with no signals.
func set_soft_suit_reached(reached: bool = true) -> void:
	_suit = Suit.DONE if reached else Suit.IDLE
	_suit_elapsed = soft_suit_seconds if reached else 0.0
	_stung = reached


func is_soft_suit_playing() -> bool:
	return _suit == Suit.PLAYING


func is_soft_suit_done() -> bool:
	return _suit == Suit.DONE


## Starts the wipe that clears the dust from the centre outward.
func wipe_dust() -> void:
	_wiping = true
	_wipe = 0.0


## The frost amount before frost_strength: 0 once Soft suit is done.
func frost_amount() -> float:
	if _suit == Suit.DONE:
		return 0.0
	if _sim() == null:
		return clampf(test_frost, 0.0, 1.0)
	var planet: float = clampf(AtmoGlobals.get_value(&"planet_frost"), 0.0, 1.0)
	var night: float = 1.0 - clampf(AtmoGlobals.get_value(&"sun_factor"), 0.0, 1.0)
	return planet * lerpf(frost_day_share, 1.0, night)


func rain_amount() -> float:
	if _sim() == null:
		return clampf(test_rain, 0.0, 1.0)
	return clampf(AtmoGlobals.get_value(&"stage_rain"), 0.0, 1.0)


func dust_amount() -> float:
	if _sim() == null:
		return clampf(test_dust, 0.0, 1.0)
	return _dust


## The front's reach, 0 at the centre to 1 past the corners, at `t` (0 to 1) through the moment.
func suit_front_at(t: float) -> float:
	var u: float = clampf(inverse_lerp(front_start, front_end, t), 0.0, 1.0)
	return pow(u, front_curve)


func suit_melt_at(t: float) -> float:
	var rise: float = smoothstep(melt_from, melt_full, t)
	return rise * (1.0 - smoothstep(melt_fade, 1.0, t))


func suit_flash_at(t: float) -> float:
	var off: float = absf(t - flash_peak) / maxf(flash_width, 0.001)
	return 1.0 - smoothstep(0.0, 1.0, off)


## Where the shine crosses the glass during the flash: 0 at its start, 1 at its end.
func suit_sweep_at(t: float) -> float:
	return clampf(inverse_lerp(flash_peak - flash_width, flash_peak + flash_width, t), 0.0, 1.0)


## How far screen point `uv` (0 to 1) is from the centre in the clear oval's units, half screen
## heights: 1 at the middle of the top and bottom edges. The shader measures the same way.
func vision_dist(uv: Vector2, aspect: float) -> float:
	return Vector2((uv.x - 0.5) * aspect * tunnel_squash, uv.y - 0.5).length() * 2.0


## Where the dark starts. `s` is strain after strain_strength, `b` blackout, `beat` the pulse 0 to 1.
## At blackout 1 it sits a full soft width inside the centre, so every point is at full dark.
func vision_edge(s: float, b: float, beat: float = 0.0) -> float:
	var open: float = lerpf(edge_calm, edge_strained, s) - pulse_depth * sqrt(s) * beat * (1.0 - b)
	return lerpf(open, -vision_soft(s), b)


func vision_soft(s: float) -> float:
	return lerpf(soft_calm, soft_strained, s)


func vision_dark(s: float, b: float) -> float:
	return lerpf(dark_strained * (1.0 - pow(1.0 - s, dark_ease)), 1.0, b)


## How dark the view is at distance `h` (vision_dist), 0 clear to 1 black. The shader's formula.
func darkness_at(h: float, s: float, b: float, beat: float = 0.0) -> float:
	var edge: float = vision_edge(s, b, beat)
	return vision_dark(s, b) * smoothstep(edge, edge + vision_soft(s), h)


## How much of vision_blur and vision_grey reaches distance `h`, 0 to 1. The shader's formula.
func focus_loss_at(h: float, s: float, b: float, beat: float = 0.0) -> float:
	var edge: float = vision_edge(s, b, beat)
	return smoothstep(edge, edge + vision_soft(s) * focus_share, h)


## The wake's blur and grey share: none while closing (strain 1), most as the view starts to open.
## `raw_strain` is before strain_strength.
func wake_haze(raw_strain: float, b: float) -> float:
	return (1.0 - clampf(raw_strain, 0.0, 1.0)) * b * (2.0 - b)


func pulse_hz(s: float) -> float:
	return minf(lerpf(pulse_hz_calm, pulse_hz_strained, s), PULSE_HZ_LIMIT)


## 0 between beats, 1 at the height of one, with no step anywhere in the cycle.
func beat_at(phase: float) -> float:
	return 0.5 - 0.5 * cos(TAU * phase)


func _strain_look() -> float:
	return clampf(strain, 0.0, 1.0) * strain_strength


func _sim() -> Sim:
	if not use_sim or not is_inside_tree():
		return null
	var game: Node = get_node_or_null(^"/root/Game")
	if game == null:
		return null
	return game.get(&"sim") as Sim


func _advance_suit(delta: float) -> void:
	if _suit != Suit.PLAYING:
		return
	_suit_elapsed += delta
	if not _stung and _suit_elapsed >= sting_time:
		_stung = true
		sting_cue.emit()
		_tell_bus(&"stage_sting")
	if _suit_elapsed >= soft_suit_seconds:
		_suit = Suit.DONE
		soft_suit_finished.emit()
		_tell_bus(&"stage_moment_finished")


func _tell_bus(sig: StringName) -> void:
	var bus: Node = get_node_or_null(^"/root/EventBus") if is_inside_tree() else null
	if bus != null and bus.has_signal(sig):
		bus.emit_signal(sig, soft_suit_stage)


func _collect_dust(delta: float) -> void:
	var rain: float = rain_amount()
	if rain > 0.0:
		_dust = maxf(_dust - delta * rain / maxf(dust_wash_seconds, 0.001), 0.0)
	else:
		_dust = minf(_dust + delta / maxf(dust_collect_seconds, 0.001), 1.0)


## The blackout event comes on the tick the tank refills for the wake, so the glass is clean by the
## time the view opens.
func _on_sim_event(e: Dictionary) -> void:
	match StringName(e.get("type", "")):
		&"refilled":
			wipe_dust()
			if float(e.get("air_s", 0.0)) > 0.0:
				_start_clearing()
		&"blackout":
			wipe_dust()


## Waits for the presenter to lower strain after the refill, for up to refill_clear_seconds. A
## fade already running carries on.
func _start_clearing() -> void:
	if refill_clear_seconds > 0.0 and blackout <= 0.0 and _shown_strain > 0.0 and _clear_left <= 0.0:
		_clear_wait = refill_clear_seconds


## The first frame with less strain than the last one shown starts the fade from the last one. The
## fade ends early if strain climbs past it again.
func _advance_clearing(delta: float) -> void:
	if _clear_wait > 0.0:
		if blackout > 0.0:
			_clear_wait = 0.0
		elif _strain_look() < _shown_strain:
			_clear_wait = 0.0
			_clear_from = _shown_strain
			_clear_left = 1.0
		else:
			_clear_wait = maxf(_clear_wait - delta, 0.0)
			return
	if _clear_left <= 0.0:
		return
	if not _fading_shows():
		_clear_left = 0.0
		_clear_from = 0.0
		return
	_clear_left = maxf(_clear_left - delta / refill_clear_seconds, 0.0)
	if _clear_left <= 0.0:
		_clear_from = 0.0


## True while the fading look is darker than the live one, measured at the top edge.
func _fading_shows() -> bool:
	if _clear_left <= 0.0:
		return false
	var live: float = darkness_at(1.0, _strain_look(), clampf(blackout, 0.0, 1.0))
	return live < darkness_at(1.0, _clear_from, 0.0) * _clear_left


func _on_moment_started(stage_id: StringName) -> void:
	if stage_id == soft_suit_stage:
		play_soft_suit()


func _push() -> void:
	if _material == null:
		return
	_glass.visible = enabled
	if not enabled:
		return
	var t: float = clampf(_suit_elapsed / maxf(soft_suit_seconds, 0.001), 0.0, 1.0)
	var playing: bool = _suit == Suit.PLAYING
	var sun: Vector3 = _sun_view()
	_material.set_shader_parameter(&"glass", glass_strength)
	_material.set_shader_parameter(&"frost", frost_amount() * frost_strength)
	_material.set_shader_parameter(&"dust", dust_amount() * dust_strength)
	_material.set_shader_parameter(&"dust_wipe", _wipe if _wiping else 0.0)
	_material.set_shader_parameter(&"rain", rain_amount() * rain_strength)
	var s: float = _strain_look()
	var b: float = clampf(blackout, 0.0, 1.0)
	var fade: float = 1.0
	if _fading_shows():
		s = _clear_from
		fade = _clear_left
	_shown_strain = s
	var haze: float = wake_haze(strain, b)
	_material.set_shader_parameter(&"vision_squash", tunnel_squash)
	_material.set_shader_parameter(&"vision_edge", vision_edge(s, b, beat_at(_pulse_phase)))
	_material.set_shader_parameter(&"vision_soft", vision_soft(s))
	_material.set_shader_parameter(&"vision_focus", focus_share)
	_material.set_shader_parameter(&"vision_dark", vision_dark(s, b) * fade)
	_material.set_shader_parameter(&"vision_grey", grey_strained * s * fade)
	_material.set_shader_parameter(&"vision_blur", blur_strained * s * fade)
	_material.set_shader_parameter(&"haze_grey", wake_grey * haze)
	_material.set_shader_parameter(&"haze_blur", wake_blur * haze)
	_material.set_shader_parameter(&"suit_front", suit_front_at(t) if playing else 0.0)
	_material.set_shader_parameter(&"suit_melt", suit_melt_at(t) if playing else 0.0)
	_material.set_shader_parameter(&"suit_flash", suit_flash_at(t) if playing else 0.0)
	_material.set_shader_parameter(&"suit_sweep", suit_sweep_at(t))
	_material.set_shader_parameter(&"visor_time", _time)
	_material.set_shader_parameter(&"sun_screen", Vector2(sun.x, sun.y))
	_material.set_shader_parameter(&"sun_glint", sun.z)
	_material.set_shader_parameter(&"refraction", refraction)


## (screen u, screen v, glint): where the sun sits on screen and how squarely the camera faces
## it, times sun_factor. Glint 0 with no camera or no atmosphere node.
func _sun_view() -> Vector3:
	var none: Vector3 = Vector3(0.5, -2.0, 0.0)
	if not is_inside_tree():
		return none
	var cam: Camera3D = get_viewport().get_camera_3d()
	var atmo: Node = get_tree().get_first_node_in_group(&"atmosphere")
	if cam == null or atmo == null or not atmo.has_method(&"sun_direction"):
		return none
	var sun_dir: Vector3 = atmo.call(&"sun_direction", AtmoGlobals.get_value(&"day_time"))
	var light: float = clampf(AtmoGlobals.get_value(&"sun_factor"), 0.0, 1.0)
	var forward: Vector3 = -cam.global_basis.z
	var facing: float = smoothstep(cos(deg_to_rad(glint_cone_degrees)), 1.0, forward.dot(sun_dir))
	var size: Vector2 = get_viewport().get_visible_rect().size
	var target: Vector3 = cam.global_position + sun_dir
	if cam.is_position_behind(target) or size.x <= 0.0 or size.y <= 0.0:
		return Vector3(none.x, none.y, 0.0)
	var screen: Vector2 = cam.unproject_position(target) / size
	return Vector3(screen.x, screen.y, facing * light)
