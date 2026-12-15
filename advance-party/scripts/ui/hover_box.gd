## The hover text of whatever control the mouse rests on. While a screen is open the text sits in
## that screen's hover strip, the band inside the bottom margin of its panel, so it covers no
## control. With no screen open it floats below the control, or below the button it sits in (above
## when there is no room); a control with the meta `hover_beside`, or inside one, gets it to its
## right (left when there is no room). It reads the same tooltip_text Godot would, walking up from
## the hovered control the way Godot does; the theme hides Godot's own tooltip.
extends PanelContainer

@export var delay_seconds: float = 0.45
@export var gap: float = 6.0
@export var screen_margin: float = 8.0
@export var max_text_width: float = 460.0
## The strip's gap below the panel's content and above the panel's bottom edge.
@export var strip_top_gap: float = 6.0
@export var strip_bottom_gap: float = 12.0

## The control whose hover is showing, or waiting to show.
var owner_control: Control = null

var _wait: float = 0.0
## The open screen whose strip holds the text, or null.
var _panel: Control = null

@onready var _text: Label = $Text


func _ready() -> void:
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_level = true


## Puts every hover in `panel`'s strip until it is called again; null, or a panel with no strip,
## floats them.
func use_strip(panel: Control) -> void:
	_panel = panel if panel != null and has_strip(panel) else null
	owner_control = null
	_wait = 0.0
	if _panel == null:
		theme_type_variation = &"HoverPanel"
		_text.theme_type_variation = &"HoverLabel"
		_text.max_lines_visible = -1
		hide()
	else:
		theme_type_variation = &"HoverStrip"
		_text.theme_type_variation = &"HoverStripLabel"
		_text.text = ""
		_text.max_lines_visible = 2


func _process(delta: float) -> void:
	var found: Control = _owner_at(get_viewport().gui_get_hovered_control())
	if _panel != null:
		_show_strip(found)
		return
	if found != owner_control:
		owner_control = found
		_wait = 0.0
		hide()
	if owner_control == null:
		return
	if not owner_control.is_visible_in_tree():
		owner_control = null
		hide()
		return
	if not visible:
		_wait += delta
		if _wait < delay_seconds:
			return
	_show_for(owner_control)


func shown_text() -> String:
	return _text.text if visible else ""


## True when `panel`'s bottom margin holds a line of hover text. A screen with no hovers uses a
## panel style without the room, so it shows no empty strip.
func has_strip(panel: Control) -> bool:
	var font: Font = get_theme_font(&"font", &"HoverStripLabel")
	return strip_rect(panel).size.y >= font.get_height(get_theme_font_size(&"font_size", &"HoverStripLabel"))


## The band inside the bottom margin of `panel`, in global coordinates.
func strip_rect(panel: Control) -> Rect2:
	var r: Rect2 = panel.get_global_rect()
	var sb: StyleBox = panel.get_theme_stylebox(&"panel")
	var left: float = sb.get_margin(SIDE_LEFT)
	var right: float = sb.get_margin(SIDE_RIGHT)
	var bottom: float = sb.get_margin(SIDE_BOTTOM)
	var top: float = r.end.y - bottom + strip_top_gap
	return Rect2(r.position.x + left, top, r.size.x - left - right, bottom - strip_top_gap - strip_bottom_gap)


func _show_strip(found: Control) -> void:
	owner_control = found if found != null and found.is_visible_in_tree() else null
	var text: String = owner_control.tooltip_text if owner_control != null else ""
	var band: Rect2 = strip_rect(_panel)
	if _text.text != text:
		_text.text = text
	if _text.custom_minimum_size.x != band.size.x:
		_text.custom_minimum_size.x = band.size.x
	visible = _panel.is_visible_in_tree()
	if global_position != band.position:
		global_position = band.position
	if size != band.size:
		size = band.size


func _show_for(c: Control) -> void:
	var text: String = c.tooltip_text
	if _text.text != text or not visible:
		_text.text = text
		var font: Font = _text.get_theme_font(&"font")
		var font_size: int = _text.get_theme_font_size(&"font_size")
		var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
		_text.custom_minimum_size.x = minf(ceilf(w) + 1.0, max_text_width)
		show()
		reset_size()
	var screen: Rect2 = get_viewport().get_visible_rect()
	var r: Rect2 = _anchor_of(c).get_global_rect()
	var s: Vector2 = get_combined_minimum_size()
	var p: Vector2
	if _beside(c):
		p = Vector2(r.end.x + gap, r.position.y)
		if p.x + s.x > screen.end.x - screen_margin:
			p.x = r.position.x - gap - s.x
	else:
		p = Vector2(r.position.x, r.end.y + gap)
		if p.y + s.y > screen.end.y - screen_margin:
			p.y = r.position.y - gap - s.y
	p.x = clampf(p.x, screen.position.x + screen_margin, maxf(screen.end.x - screen_margin - s.x, screen_margin))
	p.y = clampf(p.y, screen.position.y + screen_margin, maxf(screen.end.y - screen_margin - s.y, screen_margin))
	global_position = p


## The row the box keeps clear of: the button `c` sits in (a cost chip inside a build entry), or
## `c` itself.
static func _anchor_of(c: Control) -> Control:
	var n: Node = c
	while n is Control:
		if n is BaseButton:
			return n as Control
		if (n as Control).top_level:
			break
		n = n.get_parent()
	return c


## True when `c` or a control it sits in has the meta `hover_beside`.
static func _beside(c: Control) -> bool:
	var n: Node = c
	while n is Control:
		if n.has_meta(&"hover_beside"):
			return true
		n = n.get_parent()
	return false


## The control Godot would take the tooltip from: the hovered control or the first parent with
## tooltip text, stopping at a control that stops the mouse or is top level.
static func _owner_at(c: Control) -> Control:
	while c != null:
		if c.tooltip_text != "":
			return c
		if c.mouse_filter == Control.MOUSE_FILTER_STOP or c.top_level:
			return null
		c = c.get_parent_control()
	return null
