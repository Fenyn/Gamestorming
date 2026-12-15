## Air, Water and Food bars from Sim.meters(). A meter the sim does not report, or one switched
## off, is hidden; the panel hides when none is left. A bar turns amber under low_share of its
## full time and red, pulsing, under critical_share. A bar's length follows its tank: when a stage
## moment begins and a tank has grown (Soft suit), the bar grows to its new length.
extends PanelContainer

const UiText = preload("res://scripts/ui/ui_text.gd")

## Presentation thresholds, shares of the meter's full time.
@export var low_share: float = 0.25
@export var critical_share: float = 0.1
@export var pulse_hz: float = 1.6
@export var grow_seconds: float = 1.5

## Set by the HUD while an open screen overlaps the panel; it stays hidden until cleared.
var covered: bool = false

var _rows: Dictionary = {}
## Meter id to the bar's length at the starting tank size, and to that size in seconds.
var _base_width: Dictionary = {}
var _base_full: Dictionary = {}
## Meter id to the tank size the bar is drawn at now; it trails the sim's while growing.
var _shown_full: Dictionary = {}
var _tweens: Dictionary = {}
var _time: float = 0.0


func _ready() -> void:
	for id: StringName in Sim.METERS:
		var row: Control = get_node_or_null(NodePath("Box/" + String(id).capitalize())) as Control
		if row == null:
			continue
		_rows[id] = row
		(row.get_node("Name") as Label).text = str(UiText.METER_NAMES.get(id, String(id).capitalize()))
		_base_width[id] = (row.get_node("Bar") as Control).custom_minimum_size.x


func reset(sim: Sim) -> void:
	for t: Variant in _tweens.values():
		(t as Tween).kill()
	_tweens.clear()
	_shown_full.clear()
	_base_full.clear()
	if sim != null:
		var tps: float = float(GameData.TICKS_PER_SECOND)
		var r: GameData.RulesDef = sim.data.rules
		_base_full = {&"air": float(r.air_ticks) / tps, &"water": float(r.water_ticks) / tps, &"food": float(r.food_ticks) / tps}
	var m: Dictionary = sim.meters() if sim != null else {}
	for key: Variant in _rows:
		var id: StringName = StringName(key)
		(_rows[key] as Control).tooltip_text = UiText.meter_hover(sim.data if sim != null else null, id)
		var mv: Variant = m.get(String(id))
		if mv is Dictionary:
			_set_shown(float((mv as Dictionary).get("full_seconds", 0.0)), id)
	refresh(sim)


## A stage moment began: every bar whose tank changed grows or shrinks to it over grow_seconds.
func on_moment(sim: Sim) -> void:
	if sim == null:
		return
	var m: Dictionary = sim.meters()
	for key: Variant in _rows:
		var id: StringName = StringName(key)
		var mv: Variant = m.get(String(id))
		if not mv is Dictionary:
			continue
		var full: float = float((mv as Dictionary).get("full_seconds", 0.0))
		var from: float = float(_shown_full.get(id, full))
		if is_equal_approx(from, full):
			continue
		if _tweens.has(id):
			(_tweens[id] as Tween).kill()
		var t: Tween = create_tween()
		t.tween_method(_set_shown.bind(id), from, full, grow_seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_tweens[id] = t


func refresh(sim: Sim) -> void:
	_time += get_process_delta_time()
	var m: Dictionary = sim.meters() if sim != null else {}
	var any: bool = false
	for key: Variant in _rows:
		var id: StringName = StringName(key)
		var row: Control = _rows[key]
		var mv: Variant = m.get(String(id))
		if not mv is Dictionary or not bool((mv as Dictionary).get("on", false)):
			row.visible = false
			continue
		var md: Dictionary = mv
		row.visible = true
		any = true
		var full: float = maxf(float(md.get("full_seconds", 0.0)), 0.001)
		var shown: float = maxf(float(_shown_full.get(id, full)), 0.001)
		var secs: float = float(md.get("seconds", 0.0))
		var bar: ProgressBar = row.get_node("Bar") as ProgressBar
		bar.value = clampf(secs / shown, 0.0, 1.0)
		var share: float = secs / full
		var style: StringName = &"MeterBar"
		if bool(md.get("empty", false)):
			style = &"MeterBarEmpty"
		elif share < critical_share:
			style = &"MeterBarCritical"
		elif share < low_share:
			style = &"MeterBarLow"
		var value: Label = row.get_node("Value") as Label
		if bar.theme_type_variation != style:
			bar.theme_type_variation = style
			if style != &"MeterBar":
				value.add_theme_color_override(&"font_color", get_theme_color(&"low" if style == &"MeterBarLow" else &"warn_text", &"Hud"))
			else:
				value.remove_theme_color_override(&"font_color")
		var pulse: float = 1.0
		if style == &"MeterBarCritical" or style == &"MeterBarEmpty":
			pulse = 0.6 + 0.4 * cos(_time * TAU * pulse_hz)
		if bar.self_modulate.a != pulse:
			bar.self_modulate.a = pulse
		var text: String = UiText.clock(secs)
		if value.text != text:
			value.text = text
	if visible != (any and not covered):
		visible = any and not covered


## The style the bar of `id` shows now: MeterBar, MeterBarLow, MeterBarCritical or MeterBarEmpty.
func bar_style(id: StringName) -> StringName:
	var row: Control = _rows.get(id)
	return (row.get_node("Bar") as ProgressBar).theme_type_variation if row != null else &""


func bar_alpha(id: StringName) -> float:
	var row: Control = _rows.get(id)
	return (row.get_node("Bar") as ProgressBar).self_modulate.a if row != null else 0.0


func bar_width(id: StringName) -> float:
	var row: Control = _rows.get(id)
	return (row.get_node("Bar") as Control).custom_minimum_size.x if row != null else 0.0


func is_row_visible(id: StringName) -> bool:
	var row: Control = _rows.get(id)
	return row != null and row.visible


func _set_shown(full: float, id: StringName) -> void:
	_shown_full[id] = full
	var row: Control = _rows.get(id)
	if row == null:
		return
	var base_full: float = float(_base_full.get(id, full))
	var w: float = float(_base_width.get(id, 0.0))
	if base_full > 0.0:
		w *= full / base_full
	(row.get_node("Bar") as Control).custom_minimum_size.x = w
