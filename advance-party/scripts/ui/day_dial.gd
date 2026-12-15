## Sun and moon dial. The ring is one day: the grey arc is light and the blue arc is dark, centred
## on noon at the top. The marker is now: the sun by day, a crescent moon with a halo by night.
extends Control

const RING_WIDTH: float = 5.0
const MARKER_RADIUS: float = 8.0
const OUTLINE: float = 2.0

var _t: float = 0.0
var _light: float = 0.5
var _is_day: bool = true


## `t` is 0..1 through the day from dawn, `light` the share of the day in light.
func show_clock(t: float, light: float, is_day: bool) -> void:
	if is_equal_approx(t, _t) and is_equal_approx(light, _light) and is_day == _is_day:
		return
	_t = t
	_light = light
	_is_day = is_day
	queue_redraw()


func is_showing_day() -> bool:
	return _is_day


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var r: float = minf(size.x, size.y) * 0.5 - MARKER_RADIUS - OUTLINE - 1.0
	var dawn: float = -PI * 0.5 - _light * PI
	var dusk: float = dawn + _light * TAU
	draw_circle(c, r + RING_WIDTH, get_theme_color(&"ring_back", &"Hud"))
	draw_arc(c, r, dawn, dusk, 48, get_theme_color(&"day", &"Hud"), RING_WIDTH, true)
	draw_arc(c, r, dusk, dawn + TAU, 48, get_theme_color(&"night", &"Hud"), RING_WIDTH, true)
	var p: Vector2 = c + Vector2.from_angle(dawn + _t * TAU) * r
	draw_circle(p, MARKER_RADIUS + OUTLINE, get_theme_color(&"marker_outline", &"Hud"))
	if _is_day:
		draw_circle(p, MARKER_RADIUS, get_theme_color(&"accent", &"Hud"))
		return
	var moon: Color = get_theme_color(&"moon", &"Hud")
	draw_circle(p, MARKER_RADIUS + OUTLINE + 2.0, Color(moon, 0.22))
	draw_circle(p, MARKER_RADIUS, moon)
	draw_circle(p + Vector2(MARKER_RADIUS * 0.45, -MARKER_RADIUS * 0.3), MARKER_RADIUS * 0.8, get_theme_color(&"moon_shadow", &"Hud"))
