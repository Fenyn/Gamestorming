## Sky, sun, moons, fog and post for the basin.
##
## Reads day_time, sun_factor, planet_pressure and the stage_* globals from AtmoGlobals every
## frame and sets the lights, the sky material and the Environment from them. Stage moments
## find this node in the "atmosphere" group and write exposure_lift.
extends Node3D

const AtmoGlobals = preload("res://scripts/world/atmo_globals.gd")
## Below this energy the sun or moon light is hidden and its light joins the flat ambient.
const LIGHT_MIN: float = 0.001

## Share of the day with the sun up. The sun rises at day_time 0 and sets at this value.
@export_range(0.05, 0.95, 0.0001) var light_fraction: float = 0.6667

@export_group("Paths")
@export_range(5.0, 89.0, 0.5, "suffix:deg") var noon_elevation: float = 48.0
@export_range(-180.0, 180.0, 0.5, "suffix:deg") var path_yaw: float = 0.0
## Moon A rises at this day_time and turns this many times a day, east to west.
@export var moon_a_rise: float = 0.60
@export var moon_a_turns: float = 1.0
@export_range(5.0, 89.0, 0.5, "suffix:deg") var moon_a_noon_elevation: float = 58.0
## Moon B turns the other way, rising in the west.
@export var moon_b_rise: float = 0.75
@export var moon_b_turns: float = 3.0
@export_range(5.0, 89.0, 0.5, "suffix:deg") var moon_b_noon_elevation: float = 70.0
@export var star_turns: float = 1.0

@export_group("Sun")
@export var sun_energy_thin: float = 2.4
## Above the thin-air value because the air's orange low sun carries less light for its energy;
## the skylight makes up the rest at a low sun.
@export var sun_energy_air: float = 2.55
@export var sun_color_high_thin: Color = Color(1.0, 0.97, 0.93)
@export var sun_color_low_thin: Color = Color(1.0, 0.88, 0.76)
@export var sun_color_high_air: Color = Color(1.0, 0.95, 0.86)
@export var sun_color_low_air: Color = Color(1.0, 0.56, 0.26)
## Sun shadow softness as PCF blur. The sun keeps light_angular_distance at 0: soft shadows
## from light size (PCSS) stipple the crater floor and outline lit strips at a low sun,
## because the wide kernel samples the floor's own depth at a grazing angle.
@export var shadow_blur_thin: float = 0.5
@export var shadow_blur_air: float = 2.0
@export var shadow_blur_rain: float = 4.0
@export var cloud_light_dim: float = 0.25
## Share of the sun cut by a full storm. The overcast should leave about half the light.
@export var rain_light_dim: float = 0.4
## Share of the sun's highlight cut by a full storm, so soaked ground under the closed deck shows
## the sky in it rather than a sharp glint of the hidden sun.
@export_range(0.0, 1.0) var rain_glint_dim: float = 0.85

@export_group("Moon")
@export var moon_energy: float = 0.1
@export var moon_color: Color = Color(0.62, 0.72, 0.90)
## Share of the moonlight cut by heaped clouds and by a full storm. The storm lets some through
## so the ground under it is not black.
@export_range(0.0, 1.0) var cloud_moon_dim: float = 0.4
@export_range(0.0, 1.0) var rain_moon_dim: float = 0.45

@export_group("Ambient")
## Share of the sky's light used as ambient. Godot's ambient energy does not scale sky
## light, only the flat colour, so these shares are what dim or lift the shade. The air's
## share is never below the thin air's, so Blue sky never takes sky light away.
@export_range(0.0, 0.95) var sky_ambient_thin: float = 0.9
@export_range(0.0, 0.95) var sky_ambient_air: float = 0.9
@export_range(0.0, 0.95) var sky_ambient_night: float = 0.25
## Flat light added at night so the ground and machines still read.
@export var ambient_night_color: Color = Color(0.16, 0.19, 0.27)
@export var ambient_night_energy: float = 0.6

@export_group("Skylight")
## Light the air scatters onto ground the sun has not reached, as linear luminance on flat
## ground. It rises through twilight from skylight_from (the sun's height, sine of elevation)
## and is full by skylight_full, so the rim's shadow at sunrise is lit. It fades from
## skylight_fade_from to skylight_fade_to as the sun clears the rim and the sky takes over.
@export var skylight_thin: float = 0.2
## Added per unit of air: 1 after Blue sky at skylight_pressure_lo, 1 + skylight_pressure_gain
## at skylight_pressure_hi, on a log scale between.
@export var skylight_air: float = 0.15
@export var skylight_pressure_gain: float = 1.5
@export var skylight_pressure_lo: float = 2.0
@export var skylight_pressure_hi: float = 60.0
@export_range(-0.5, 0.5) var skylight_from: float = -0.25
@export_range(-0.5, 1.0) var skylight_full: float = 0.3
@export_range(0.0, 1.0) var skylight_fade_from: float = 0.35
@export_range(0.0, 1.0) var skylight_fade_to: float = 0.7
## Share of the thin air's skylight that stays with a high sun. The dust still scatters some light
## at noon, so shade there shows the ground in it rather than going black.
@export_range(0.0, 1.0) var skylight_thin_high: float = 0.55
## Share of the air's skylight that stays with a high sun, so thicker air keeps lifting the shade
## at noon.
@export_range(0.0, 1.0) var skylight_air_high: float = 0.4
## Share of the sun and moon light cut by heaped clouds that comes back as skylight, so the
## Clouds stage softens shadows rather than darkening the open ground.
@export_range(0.0, 1.0) var cloud_scatter: float = 1.0
@export var skylight_color_thin: Color = Color(0.30, 0.23, 0.18)
@export var skylight_color_air: Color = Color(0.55, 0.66, 0.85)

@export_group("Exposure")
@export var exposure_day_thin: float = 1.0
## Not below the thin air's, so Blue sky never dims what the eye sees.
@export var exposure_day_air: float = 1.0
@export var exposure_night: float = 1.2
## Extra exposure in stops. Stage moments animate it and leave it at 0.
@export var exposure_lift: float = 0.0

@export_group("Haze")
@export var haze_pressure_lo: float = 0.6
@export var haze_pressure_hi: float = 6.3
@export var fog_density_thin: float = 0.0018
@export var fog_density_air: float = 0.0016
@export var fog_pressure_gain: float = 1.2
@export var fog_rain_gain: float = 1.5
## At night a storm's haze takes this much more light, as the overcast spreads the moonlight.
@export var fog_rain_night_light: float = 0.1
@export var dust_color_thin: Color = Color(0.86, 0.66, 0.46)
@export var dust_color_air: Color = Color(0.82, 0.84, 0.88)
@export var vol_fog_density_thin: float = 0.002
@export var vol_fog_density_air: float = 0.003
## With volumetric fog off, this share of its density goes into the depth fog so the
## distance haze stays close to the higher settings.
@export var vol_fog_fallback: float = 0.4

@export_group("Quality")
## Index by Settings.fog_quality. Quality 0 turns volumetric fog off.
@export var fog_volume_size: PackedInt32Array = PackedInt32Array([0, 64, 128])
@export var fog_volume_depth: PackedInt32Array = PackedInt32Array([0, 64, 128])
@export var fog_volume_length: PackedFloat32Array = PackedFloat32Array([0.0, 96.0, 96.0])
## Index by Settings.ssao_quality. Soft sun shadows dither at low quality.
@export var soft_shadow_quality: PackedInt32Array = PackedInt32Array([2, 3, 4])

@onready var _world_env: WorldEnvironment = $WorldEnvironment
@onready var _sun: DirectionalLight3D = $Sun
@onready var _moon: DirectionalLight3D = $MoonLight

var _env: Environment = null
var _sky_mat: ShaderMaterial = null
var _sun_specular: float = 0.5


func _ready() -> void:
	add_to_group(&"atmosphere")
	_sun_specular = _sun.light_specular
	_env = _world_env.environment
	_sky_mat = _env.sky.sky_material as ShaderMaterial
	# The sky and the night are long dark gradients, which band at 8 bits without this.
	get_viewport().use_debanding = true
	_sky_mat.set_shader_parameter(&"haze_pressure_lo", haze_pressure_lo)
	_sky_mat.set_shader_parameter(&"haze_pressure_hi", haze_pressure_hi)
	var settings: Node = get_node_or_null(^"/root/Settings")
	if settings != null and settings.has_signal(&"changed"):
		settings.connect(&"changed", apply_quality)
	apply_quality()
	update_now()


func _process(_delta: float) -> void:
	update_now()


func is_daylight() -> bool:
	return fposmod(AtmoGlobals.get_value(&"day_time"), 1.0) < light_fraction


func sun_direction(day_time: float) -> Vector3:
	return path_direction(sun_angle(day_time, light_fraction), noon_elevation, path_yaw, false)


func moon_a_direction(day_time: float) -> Vector3:
	var theta: float = TAU * moon_a_turns * (day_time - moon_a_rise)
	return path_direction(theta, moon_a_noon_elevation, path_yaw, false)


func moon_b_direction(day_time: float) -> Vector3:
	var theta: float = TAU * moon_b_turns * (day_time - moon_b_rise)
	return path_direction(theta, moon_b_noon_elevation, path_yaw, true)


## Pole of the sky's turning, shared by the sun path and the stars.
func sky_axis() -> Vector3:
	var tilt: float = deg_to_rad(90.0 - noon_elevation)
	return Vector3(0.0, -sin(tilt), cos(tilt)).rotated(Vector3.UP, deg_to_rad(path_yaw)).normalized()


## Angle along the sun's path in radians: 0 at sunrise, PI at sunset, TAU at the next sunrise.
## The night half runs faster through midnight and matches the day speed at dusk and dawn,
## so twilight lasts as long as it would at day speed.
static func sun_angle(day_time: float, fraction: float) -> float:
	var u: float = fposmod(day_time, 1.0)
	if u < fraction:
		return PI * u / fraction
	var n: float = (u - fraction) / (1.0 - fraction)
	var c: float = clampf((2.0 * fraction - 1.0) / fraction, -0.9, 0.9)
	return PI + PI * (n - c * sin(TAU * n) / TAU)


## A point on a great circle that rises due east (due west when retrograde) and peaks
## toward the south at noon_elevation_deg.
static func path_direction(theta: float, noon_elevation_deg: float, yaw_deg: float, retrograde: bool) -> Vector3:
	var tilt: float = deg_to_rad(90.0 - noon_elevation_deg)
	var x: float = cos(theta)
	if retrograde:
		x = -x
	var v: Vector3 = Vector3(x, sin(theta) * cos(tilt), sin(theta) * sin(tilt))
	return v.rotated(Vector3.UP, deg_to_rad(yaw_deg)).normalized()


func apply_quality() -> void:
	var fog_q: int = 2
	var ssao_q: int = 2
	var settings: Node = get_node_or_null(^"/root/Settings")
	if settings != null:
		fog_q = clampi(int(settings.get(&"fog_quality")), 0, 2)
		ssao_q = clampi(int(settings.get(&"ssao_quality")), 0, 2)
	set_quality(fog_q, ssao_q)


## Fog and SSAO levels 0 to 2. Normally driven by Settings; dev captures call it directly.
func set_quality(fog_q: int, ssao_q: int) -> void:
	fog_q = clampi(fog_q, 0, 2)
	ssao_q = clampi(ssao_q, 0, 2)
	_env.volumetric_fog_enabled = fog_q > 0
	if fog_q > 0:
		RenderingServer.environment_set_volumetric_fog_volume_size(fog_volume_size[fog_q], fog_volume_depth[fog_q])
		RenderingServer.environment_set_volumetric_fog_filter_active(fog_q >= 2)
		_env.volumetric_fog_length = fog_volume_length[fog_q]
	_env.ssao_enabled = ssao_q > 0
	RenderingServer.directional_soft_shadow_filter_set_quality(soft_shadow_quality[ssao_q] as RenderingServer.ShadowQuality)
	if ssao_q == 1:
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_LOW, true, 0.5, 2, 50.0, 300.0)
	elif ssao_q == 2:
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_HIGH, false, 0.5, 2, 50.0, 300.0)


## Air past the thin air's, for the skylight: 0 before Blue sky, 1 after it at
## skylight_pressure_lo, then up by skylight_pressure_gain at skylight_pressure_hi.
func air_amount(k: float, pressure: float) -> float:
	var span: float = log(maxf(skylight_pressure_hi, skylight_pressure_lo * 1.001) / skylight_pressure_lo)
	var p: float = clampf(log(maxf(pressure, 0.001) / skylight_pressure_lo) / span, 0.0, 1.0)
	return k * (1.0 + skylight_pressure_gain * p)


## The lights, ambient and exposure for one moment of the sky. Keys: sun_d, sun_color,
## sun_energy, moon_d, moon_energy, day, share (the sky's share of the ambient), flat (the
## linear flat ambient after that share is taken out) and exposure.
func light_at(t: float, sun_factor: float, k: float, pressure: float, clouds: float, rain: float) -> Dictionary:
	var sun_d: Vector3 = sun_direction(t)
	var moon_a: Vector3 = moon_a_direction(t)
	var day: float = smoothstep(-0.10, 0.15, sun_d.y)

	var warm: float = smoothstep(0.0, 0.45, sun_d.y)
	var sun_thin: Color = sun_color_low_thin.lerp(sun_color_high_thin, warm)
	var sun_air: Color = sun_color_low_air.lerp(sun_color_high_air, warm)
	var sun_color: Color = sun_thin.lerp(sun_air, k)
	var sun_clear: float = lerpf(sun_energy_thin, sun_energy_air, k) * sun_factor
	sun_clear *= (1.0 - rain_light_dim * rain) * smoothstep(-0.02, 0.04, sun_d.y)
	var sun_energy: float = sun_clear * (1.0 - cloud_light_dim * clouds)

	# the big moon, by its height and phase
	var phase: float = 0.5 * (1.0 - moon_a.dot(sun_d))
	var moon_clear: float = moon_energy * smoothstep(-0.02, 0.2, moon_a.y) * phase * (1.0 - day)
	var moon_e: float = moon_clear * (1.0 - maxf(cloud_moon_dim * clouds, rain_moon_dim * rain))

	var rise: float = smoothstep(skylight_from, skylight_full, sun_d.y)
	var fade: float = 1.0 - smoothstep(skylight_fade_from, skylight_fade_to, sun_d.y)
	var flat: Color = _mad(Color(0, 0, 0), ambient_night_color.srgb_to_linear(), ambient_night_energy * (1.0 - day))
	flat = _mad(flat, _unit_tint(skylight_color_thin), skylight_thin * rise * lerpf(skylight_thin_high, 1.0, fade))
	flat = _mad(flat, _unit_tint(skylight_color_air), skylight_air * air_amount(k, pressure) * rise * lerpf(skylight_air_high, 1.0, fade))
	# what the clouds cut from the sun and moon on open ground, in their own colours
	var sun_cut: float = sun_clear * cloud_light_dim * clouds * maxf(sun_d.y, 0.0) * cloud_scatter
	var moon_cut: float = moon_clear * cloud_moon_dim * clouds * maxf(moon_a.y, 0.0) * cloud_scatter
	flat = _mad(flat, sun_color.srgb_to_linear(), sun_cut)
	flat = _mad(flat, moon_color.srgb_to_linear(), moon_cut)
	# a light too faint to be worth drawing goes into the flat fill, so hiding it loses nothing
	if sun_energy <= LIGHT_MIN:
		flat = _mad(flat, sun_color.srgb_to_linear(), sun_energy * maxf(sun_d.y, 0.0))
		sun_energy = 0.0
	if moon_e <= LIGHT_MIN:
		flat = _mad(flat, moon_color.srgb_to_linear(), moon_e * maxf(moon_a.y, 0.0))
		moon_e = 0.0

	return {
		"sun_d": sun_d,
		"sun_color": sun_color,
		"sun_energy": sun_energy,
		"moon_d": moon_a,
		"moon_energy": moon_e,
		"day": day,
		"share": lerpf(sky_ambient_night, lerpf(sky_ambient_thin, sky_ambient_air, k), day),
		"flat": flat,
		"exposure": lerpf(exposure_night, lerpf(exposure_day_thin, exposure_day_air, k), day) * pow(2.0, exposure_lift),
	}


static func _luma(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


static func _mad(acc: Color, c: Color, s: float) -> Color:
	return Color(acc.r + c.r * s, acc.g + c.g * s, acc.b + c.b * s)


## The colour in linear terms, scaled to a luminance of 1.
static func _unit_tint(c: Color) -> Color:
	var lin: Color = c.srgb_to_linear()
	var s: float = 1.0 / maxf(_luma(lin), 0.0001)
	return Color(lin.r * s, lin.g * s, lin.b * s)


func update_now() -> void:
	var t: float = AtmoGlobals.get_value(&"day_time")
	var sun_factor: float = clampf(AtmoGlobals.get_value(&"sun_factor"), 0.0, 1.0)
	var k: float = clampf(AtmoGlobals.get_value(&"stage_sky"), 0.0, 1.0)
	var clouds: float = clampf(AtmoGlobals.get_value(&"stage_clouds"), 0.0, 1.0)
	var rain: float = clampf(AtmoGlobals.get_value(&"stage_rain"), 0.0, 1.0)
	var pressure: float = AtmoGlobals.get_value(&"planet_pressure")
	var p_k: float = clampf((pressure - haze_pressure_lo) / maxf(haze_pressure_hi - haze_pressure_lo, 0.001), 0.0, 1.0)
	var light: Dictionary = light_at(t, sun_factor, k, pressure, clouds, rain)
	var sun_d: Vector3 = light["sun_d"]
	var moon_a: Vector3 = light["moon_d"]
	var sun_color: Color = light["sun_color"]
	var sun_energy: float = light["sun_energy"]
	var moon_e: float = light["moon_energy"]
	var day: float = light["day"]

	_sun.visible = sun_energy > 0.0
	if _sun.visible:
		_aim(_sun, sun_d)
		_sun.light_color = sun_color
		_sun.light_energy = sun_energy
		_sun.shadow_blur = lerpf(lerpf(shadow_blur_thin, shadow_blur_air, k), shadow_blur_rain, rain)
		_sun.light_specular = _sun_specular * (1.0 - rain_glint_dim * rain)

	_moon.visible = moon_e > 0.0
	if _moon.visible:
		_aim(_moon, moon_a)
		_moon.light_color = moon_color
		_moon.light_energy = moon_e

	# sky material
	var star_rot: Basis = Basis(sky_axis(), -TAU * star_turns * t)
	_sky_mat.set_shader_parameter(&"sun_dir", sun_d)
	_sky_mat.set_shader_parameter(&"moon_a_dir", moon_a)
	_sky_mat.set_shader_parameter(&"moon_b_dir", moon_b_direction(t))
	_sky_mat.set_shader_parameter(&"star_basis", star_rot)
	_sky_mat.set_shader_parameter(&"sun_tint", sun_color)
	_sky_mat.set_shader_parameter(&"moon_tint", moon_color)
	_sky_mat.set_shader_parameter(&"moon_light", moon_e / maxf(moon_energy, 0.001))

	# ambient = flat * (1 - share) + sky * share, so the flat part is divided back out; Godot
	# takes the colour as sRGB and turns it linear again
	var share: float = light["share"]
	var flat: Color = light["flat"]
	var top: float = maxf(flat.r, maxf(flat.g, flat.b))
	_env.ambient_light_sky_contribution = share
	if top > 0.0:
		_env.ambient_light_color = Color(flat.r / top, flat.g / top, flat.b / top).linear_to_srgb()
	_env.ambient_light_energy = top / (1.0 - share)
	_env.tonemap_exposure = light["exposure"]

	# haze
	var dust: Color = dust_color_thin.lerp(dust_color_air, k)
	var thicken: float = (1.0 + fog_pressure_gain * p_k) * (1.0 + fog_rain_gain * rain)
	var vol_density: float = lerpf(vol_fog_density_thin, vol_fog_density_air, k) * thicken
	var fog_density: float = lerpf(fog_density_thin, fog_density_air, k) * thicken
	if not _env.volumetric_fog_enabled:
		fog_density += vol_density * vol_fog_fallback
	_env.fog_density = fog_density
	_env.fog_light_color = dust * lerpf(0.05 + fog_rain_night_light * rain, 1.0, day)
	_env.volumetric_fog_albedo = dust.lerp(Color(0.7, 0.72, 0.76), rain)
	_env.volumetric_fog_density = vol_density


## Points a directional light so it shines from `from_dir` toward the ground.
func _aim(light: DirectionalLight3D, from_dir: Vector3) -> void:
	var up: Vector3 = Vector3.UP if absf(from_dir.y) < 0.99 else Vector3.BACK
	light.global_basis = Basis.looking_at(-from_dir, up)
