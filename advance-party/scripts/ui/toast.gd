## A short message near the crosshair that hides itself when its timer runs out. It rises a few
## pixels and brightens as it appears, so a repeat of the same message still shows. An optional
## caption sits above the text and a row of icons below it.
extends PanelContainer

@export var rise_pixels: float = 10.0
@export var appear_seconds: float = 0.16
## How bright the toast flashes as it appears, as a multiple of its colour.
@export var flash: float = 1.6

## Multiplies the toast's alpha. The HUD sets it to fade with the visor's blackout.
var fade: float = 1.0:
	set(value):
		fade = value
		_apply()
## Pixels the toast sits below its place in the scene. The HUD sets it to keep the toast off the
## look prompt.
var drop: float = 0.0:
	set(value):
		drop = value
		_place()

var _tween: Tween = null
var _rest_y: float = 0.0
## 0 just shown, 1 once the appear animation has ended.
var _appear: float = 1.0
## Pixels below the resting place while the appear animation runs.
var _rise: float = 0.0

@onready var _text: Label = $Box/Text
@onready var _caption: Label = get_node_or_null(^"Box/Caption") as Label
@onready var _icons: HBoxContainer = get_node_or_null(^"Box/Icons") as HBoxContainer
@onready var _timer: Timer = $Hide


func _ready() -> void:
	hide()
	_rest_y = offset_top
	_timer.timeout.connect(hide)


func show_text(text: String, caption: String = "", icons: Array[Texture2D] = []) -> void:
	_text.text = text
	if _caption != null:
		_caption.text = caption
		_caption.visible = caption != ""
	if _icons != null:
		for c: Node in _icons.get_children():
			_icons.remove_child(c)
			c.queue_free()
		for tex: Texture2D in icons:
			var r: TextureRect = TextureRect.new()
			r.texture = tex
			r.custom_minimum_size = Vector2(48, 48)
			r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_icons.add_child(r)
		_icons.visible = not icons.is_empty()
	var w: float = get_combined_minimum_size().x
	offset_left = -roundf(w * 0.5)
	offset_right = offset_left + w
	show()
	if _tween != null:
		_tween.kill()
	_set_appear(0.0)
	_set_rise(rise_pixels)
	_tween = create_tween().set_parallel(true)
	_tween.tween_method(_set_appear, 0.0, 1.0, appear_seconds)
	_tween.tween_method(_set_rise, rise_pixels, 0.0, appear_seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_timer.start()


func shown_text() -> String:
	return _text.text if visible else ""


func shown_caption() -> String:
	return _caption.text if visible and _caption != null and _caption.visible else ""


func icon_count() -> int:
	return _icons.get_child_count() if _icons != null and _icons.visible else 0


## The global rect the toast takes once it has risen into place, before any drop.
func rest_rect() -> Rect2:
	var r: Rect2 = get_global_rect()
	r.position.y -= drop + _rise
	r.size = get_combined_minimum_size().max(r.size)
	return r


func _set_appear(t: float) -> void:
	_appear = t
	_apply()


func _set_rise(px: float) -> void:
	_rise = px
	_place()


func _apply() -> void:
	var glow: float = lerpf(flash, 1.0, _appear)
	modulate = Color(glow, glow, glow, _appear * fade)


func _place() -> void:
	offset_top = _rest_y + drop + _rise
	offset_bottom = offset_top
