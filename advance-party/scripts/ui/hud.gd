## The always-on HUD and the screens. Reads the sim only through Game.sim queries, changes it only
## with Game.send, and talks to build mode only through EventBus. One screen is open at a time:
## modal_changed(true) when the first opens, (false) once the last has closed and the key or button
## that closed it is up again, so the player never reads that same press as a new one.
extends Control

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const UiText = preload("res://scripts/ui/ui_text.gd")
const ReadingsStrip = preload("res://scripts/ui/readings_strip.gd")
const DayDial = preload("res://scripts/ui/day_dial.gd")
const PowerReadout = preload("res://scripts/ui/power_readout.gd")
const MetersPanel = preload("res://scripts/ui/meters_panel.gd")
const Hotbar = preload("res://scripts/ui/hotbar.gd")
const LookPrompt = preload("res://scripts/ui/look_prompt.gd")
const Toast = preload("res://scripts/ui/toast.gd")
const StageBanner = preload("res://scripts/ui/stage_banner.gd")
const BuildMenu = preload("res://scripts/ui/build_menu.gd")
const InventoryScreen = preload("res://scripts/ui/inventory_screen.gd")
const MachinePanel = preload("res://scripts/ui/machine_panel.gd")
const ResearchScreen = preload("res://scripts/ui/research_screen.gd")
const PlanetScreen = preload("res://scripts/ui/planet_screen.gd")
const SettingsScreen = preload("res://scripts/ui/settings_screen.gd")
const PauseMenu = preload("res://scripts/ui/pause_menu.gd")
const PackMarkers = preload("res://scripts/ui/pack_markers.gd")
const HoverBox = preload("res://scripts/ui/hover_box.gd")
const LanderStock = preload("res://scripts/ui/lander_stock.gd")
const Tracker = preload("res://scripts/ui/tracker.gd")
const GoalMarker = preload("res://scripts/ui/goal_marker.gd")
const ControlsScreen = preload("res://scripts/ui/controls_screen.gd")

const HOTBAR_ACTIONS: Array[StringName] = [&"hotbar_1", &"hotbar_2", &"hotbar_3", &"hotbar_4",
	&"hotbar_5", &"hotbar_6", &"hotbar_7", &"hotbar_8"]
## Actions the player reads by polling Input; modal_changed(false) waits until none is held.
const RELEASE_ACTIONS: Array[StringName] = [&"interact", &"primary", &"secondary"]
## Keys that open or close a screen, swallowed while the pause menu or settings is up.
const SCREEN_ACTIONS: Array[StringName] = [&"build_menu", &"inventory", &"research", &"planet", &"interact"]

## Shows the mouse while a screen is open and puts back the mode it found. Off in the game, where
## the world owns the mouse, and in the automated UI dev scenes.
@export var manage_mouse: bool = false
## Longest wait for a held key before modal_changed(false) goes out anyway. A press that old is no
## longer "just pressed" for anyone.
@export var release_wait_max: float = 1.0
@export var notice_seconds: float = 4.0
## Space kept between the crosshair toast and the look prompt; the toast drops below the prompt
## when they would meet.
@export var toast_gap: float = 8.0
## Space between an open screen's area and the hotbar, which stays in view below every screen.
@export var screen_gap: float = 8.0
## The visor whose `blackout` (0 to 1) the HUD fades with: its sibling under UI in world.tscn.
## With no visor there the HUD never fades.
@export var visor_path: NodePath = ^"../Visor":
	set(value):
		visor_path = value
		if is_inside_tree():
			_visor = get_node_or_null(visor_path)
## The blackout at which everything but the Air meter has gone. The Air meter fades from there to
## full black, so it stays readable until the last moment, and comes back first.
@export_range(0.05, 0.95) var hud_gone_at: float = 0.6

var _stock: LanderStock = LanderStock.new()
var _sim: Sim = null
var _visor: Node = null
## [everything else, the Air meter] as last applied.
var _fade: Vector2 = Vector2.ONE
var _screen: Control = null
var _mouse_before: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
## The last machine placed or opened; the power readout shows its network.
var _focus_id: int = 0
## What build mode last reported holding.
var _hand: StringName = &""
## True from modal_changed(true) until modal_changed(false) has gone out.
var _modal_on: bool = false
var _release_wait: bool = false
var _release_waited: float = 0.0
## Game.paused as it was before the pause menu opened, or null when the HUD has not paused.
var _paused_before: Variant = null
var _last_sample_tick: int = -1

@onready var _readings: ReadingsStrip = $Readings
@onready var _dial: DayDial = $TopRight/Clock/Row/Dial
@onready var _day: Label = $TopRight/Clock/Row/Day
@onready var _clock: Control = $TopRight/Clock
@onready var _power: PowerReadout = $TopRight/Power
@onready var _tracker: Tracker = $TopRight/Tracker
@onready var _meters: MetersPanel = $Meters
@onready var _hotbar: Hotbar = $Hotbar
@onready var _crosshair: Control = $Crosshair
@onready var _prompt: LookPrompt = $Prompt
@onready var _markers: PackMarkers = $PackMarkers
@onready var _goal_marker: GoalMarker = $GoalMarker
@onready var _toast: Toast = $Toast
@onready var _notice: Toast = $Notice
@onready var _banner: StageBanner = $Banner
@onready var _dim: Control = $Dim
@onready var _build_menu: BuildMenu = $BuildMenu
@onready var _inventory: InventoryScreen = $Inventory
@onready var _machine_panel: MachinePanel = $MachinePanel
@onready var _research: ResearchScreen = $Research
@onready var _planet: PlanetScreen = $Planet
@onready var _settings: SettingsScreen = $Settings
@onready var _controls: ControlsScreen = $Controls
@onready var _pause_menu: PauseMenu = $PauseMenu
@onready var _hover: HoverBox = $HoverBox


func _ready() -> void:
	EventBus.sim_event.connect(_on_sim_event)
	EventBus.build_selection_changed.connect(_on_selection_changed)
	EventBus.command_refused.connect(_on_refused)
	EventBus.machine_open_requested.connect(_on_open_machine)
	EventBus.look_target_changed.connect(_on_look_target)
	EventBus.stage_moment_started.connect(_on_moment_started)
	Game.sim_replaced.connect(_sync_sim)
	_build_menu.chosen.connect(_on_build_chosen)
	_pause_menu.resume_requested.connect(close_screen)
	_pause_menu.settings_requested.connect(func() -> void: _open(_settings))
	_pause_menu.controls_requested.connect(func() -> void: _open(_controls))
	_pause_menu.notice.connect(func(text: String) -> void: _toast.show_text(text))
	_settings.back_requested.connect(func() -> void: _open(_pause_menu))
	_controls.back_requested.connect(func() -> void: _open(_pause_menu))
	_build_menu.tracker = _tracker
	_inventory.tracker = _tracker
	_research.tracker = _tracker
	Game.hud_state_provider = _tracker.save_state
	Game.hud_reset.connect(_on_hud_reset)
	for s: Control in _screens():
		s.hide()
	_dim.hide()
	_visor = get_node_or_null(visor_path)
	_prompt.stock = _stock
	_machine_panel.stock = _stock
	_sync_sim()


func _exit_tree() -> void:
	if Game.hud_reset.is_connected(_on_hud_reset):
		Game.hud_reset.disconnect(_on_hud_reset)
	if Game.hud_state_provider == Callable(_tracker, &"save_state"):
		Game.hud_state_provider = Callable()


func _process(delta: float) -> void:
	if _release_wait:
		_release_waited += delta
		_try_release()
	_follow_visor()
	if _sim == null:
		return
	_readings.refresh(_sim)
	var clock: Dictionary = _sim.time_of_day()
	var day_ticks: int = maxi(1, int(clock["day_ticks"]))
	_dial.show_clock(float(clock["day_tick"]) / float(day_ticks), float(_sim.data.planet.light_ticks) / float(day_ticks), bool(clock["is_day"]))
	var day_text: String = UiText.DAY % int(clock["day"])
	if _day.text != day_text:
		_day.text = day_text
	_meters.refresh(_sim)
	_hotbar.refresh(_sim)
	_power.refresh(_sim, _focus_id, (_hand != &"" or _screen == _machine_panel) and not _machine_panel.shows_network())
	_tracker.refresh(_sim, delta)
	_prompt.refresh(_sim)
	_keep_toast_clear()
	var keep_out: Array[Rect2] = marker_keep_out()
	_markers.set_keep_out(keep_out)
	_markers.refresh(_sim)
	_goal_marker.set_keep_out(keep_out)
	_goal_marker.update_goal(_sim, _tracker.current_marker(), delta, _tracker.power_def())
	_tracker.idle_machine = _goal_marker.power_target()
	if _sim.tick != _last_sample_tick:
		_last_sample_tick = _sim.tick
		_planet.sample(_sim)
		_warn_stock()
	if _screen != null:
		_research.fit_area = screen_area()
		if not _screen.call(&"refresh", _sim):
			close_screen()
		else:
			UiKit.centre_fit(_screen, screen_area())
	_cover_plates()


func _input(event: InputEvent) -> void:
	if event.is_echo():
		return
	var paused_screen: bool = _screen == _pause_menu or _screen == _settings or _screen == _controls
	if event.is_action_pressed(&"pause"):
		if _screen == _settings or _screen == _controls:
			_open(_pause_menu)
		elif _screen != null:
			close_screen()
		else:
			_open(_pause_menu)
	elif paused_screen:
		if not _is_any(event, SCREEN_ACTIONS):
			return
	elif event.is_action_pressed(&"build_menu"):
		_toggle(_build_menu)
	elif event.is_action_pressed(&"inventory"):
		_toggle(_inventory)
	elif event.is_action_pressed(&"research"):
		_toggle(_research)
	elif event.is_action_pressed(&"planet"):
		_toggle(_planet)
	elif _screen == _machine_panel and event.is_action_pressed(&"interact"):
		close_screen()
	else:
		return
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _modal_on or event.is_echo():
		return
	for i: int in HOTBAR_ACTIONS.size():
		if event.is_action_pressed(HOTBAR_ACTIONS[i]):
			EventBus.build_select_requested.emit(_hotbar.press(i))
			get_viewport().set_input_as_handled()
			return


## The open screen, or null.
func open_screen() -> Control:
	return _screen


## True from modal_changed(true) until modal_changed(false) has gone out.
func is_modal() -> bool:
	return _modal_on


## Global rects of the HUD parts in view that pack markers stay off.
func marker_keep_out() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for part: Control in [_readings, _clock, _power, _tracker, _meters, _hotbar, _prompt, _toast, _notice]:
		if part.is_visible_in_tree():
			out.append(part.get_global_rect())
	return out


## Drops the crosshair toast below the look prompt while the two would meet.
func _keep_toast_clear() -> void:
	var want: float = 0.0
	if _toast.visible and _prompt.visible:
		var at: Rect2 = _toast.rest_rect()
		var p: Rect2 = _prompt.get_global_rect().grow(toast_gap)
		if at.intersects(p):
			want = ceilf(p.end.y - at.position.y)
	if _toast.drop != want:
		_toast.drop = want


## [everything else, the Air meter] alpha at visor blackout `b`.
func fade_at(b: float) -> Vector2:
	var x: float = clampf(b, 0.0, 1.0)
	return Vector2(clampf(1.0 - x / hud_gone_at, 0.0, 1.0), clampf((1.0 - x) / (1.0 - hud_gone_at), 0.0, 1.0))


## Fades every HUD part with the visor's blackout. The toasts and the banner animate their own
## modulate, so they take the fade through their own property.
func _follow_visor() -> void:
	var b: float = 0.0
	if is_instance_valid(_visor):
		var v: Variant = _visor.get(&"blackout")
		if v is float or v is int:
			b = float(v)
	var f: Vector2 = fade_at(b)
	if f == _fade:
		return
	_fade = f
	for child: Node in get_children():
		var c: CanvasItem = child as CanvasItem
		if c == null or c == _meters or c == _banner:
			continue
		if c is Toast:
			(c as Toast).fade = f.x
		else:
			c.modulate.a = f.x
	_banner.self_modulate.a = f.x
	_meters.self_modulate.a = f.x
	for row: Node in _meters.get_node("Box").get_children():
		(row as CanvasItem).modulate.a = f.y if row.name == &"Air" else f.x


## The global rect screens are centred in: the visible screen above the hotbar.
func screen_area() -> Rect2:
	var seen: Rect2 = get_viewport_rect()
	return Rect2(seen.position, Vector2(seen.size.x, _hotbar.get_global_rect().position.y - screen_gap - seen.position.y))


## Names of the HUD plates hidden because the open screen overlaps them. Each plate's meta
## `shown_rect` holds the global rect it last showed at.
func covered_plates() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for plate: Control in _plates():
		if plate.has_meta(&"covered") and bool(plate.get_meta(&"covered")):
			out.append(String(plate.name))
	return out


func close_screen() -> void:
	if _screen == null:
		return
	_screen.call(&"close_screen")
	_screen = null
	_hover.use_strip(null)
	_restore_pause()
	_dim.hide()
	_crosshair.show()
	_prompt.visible = _prompt.kind != "none"
	_release_wait = true
	_release_waited = 0.0
	_try_release()


func _open(screen: Control) -> void:
	if _screen == screen:
		return
	if _screen != null:
		_screen.call(&"close_screen")
	else:
		_dim.show()
		_crosshair.hide()
		_prompt.hide()
	_release_wait = false
	if not _modal_on:
		_modal_on = true
		EventBus.modal_changed.emit(true)
		if manage_mouse:
			_mouse_before = Input.mouse_mode
			InputManager.release_mouse()
	_screen = screen
	if screen == _pause_menu or screen == _settings or screen == _controls:
		_hold_pause()
	else:
		_restore_pause()
	_research.fit_area = screen_area()
	screen.call(&"open_screen", _sim)
	UiKit.centre_fit(screen, screen_area())
	_hover.use_strip(screen)


func _toggle(screen: Control) -> void:
	if _screen == screen:
		close_screen()
	else:
		_open(screen)


## Sends modal_changed(false) once nothing the player polls is still held.
func _try_release() -> void:
	if not _release_wait:
		return
	if _release_waited < release_wait_max:
		for a: StringName in RELEASE_ACTIONS:
			if InputMap.has_action(a) and Input.is_action_pressed(a):
				return
	_release_wait = false
	if not _modal_on:
		return
	_modal_on = false
	EventBus.modal_changed.emit(false)
	if manage_mouse and _mouse_before == Input.MOUSE_MODE_CAPTURED:
		InputManager.capture_mouse()


func _hold_pause() -> void:
	if _paused_before == null:
		_paused_before = Game.paused
	Game.paused = true


func _restore_pause() -> void:
	if _paused_before == null:
		return
	Game.paused = bool(_paused_before)
	_paused_before = null


func _screens() -> Array[Control]:
	return [_build_menu, _inventory, _machine_panel, _research, _planet, _settings, _controls, _pause_menu]


func _plates() -> Array[Control]:
	return [_readings, _clock, _power, _tracker, _meters]


## Hides each HUD plate the open screen overlaps or comes within screen_gap of, and shows it again
## once nothing does. The meters, the power readout and the tracker show or hide themselves too,
## so they take the flag; the others are shown here. A hidden plate is tested at the rect it last
## showed at: the clock's container shrinks once it hides, which would move it clear of the screen
## and show it again on the next frame.
func _cover_plates() -> void:
	var r: Rect2 = _screen.get_global_rect().grow(screen_gap) if _screen != null else Rect2()
	for plate: Control in _plates():
		if plate.is_visible_in_tree():
			plate.set_meta(&"shown_rect", plate.get_global_rect())
		var at: Rect2 = plate.get_meta(&"shown_rect", plate.get_global_rect())
		var covered: bool = _screen != null and r.intersects(at)
		if bool(plate.get_meta(&"covered", false)) == covered:
			continue
		plate.set_meta(&"covered", covered)
		if plate == _meters or plate == _power or plate == _tracker:
			plate.set(&"covered", covered)
		else:
			plate.visible = not covered


static func _is_any(event: InputEvent, actions: Array[StringName]) -> bool:
	for a: StringName in actions:
		if event.is_action_pressed(a):
			return true
	return false


func _sync_sim() -> void:
	_sim = Game.sim
	_focus_id = 0
	_last_sample_tick = -1
	_readings.reset(_sim)
	_hotbar.reset(_sim)
	_meters.reset(_sim)
	_planet.reset()
	_build_menu.clear_new()
	_tracker.reset(_sim)
	_goal_marker.reset(_sim)
	_stock.prime(_sim)
	_clock.tooltip_text = UiText.day_hover(_sim.data if _sim != null else null)
	_prompt.show_target({}, _sim)
	if _screen != null and (_sim == null or not _screen.call(&"refresh", _sim)):
		close_screen()


## Pins come back with a loaded game and go with a new one.
func _on_hud_reset(state: Dictionary) -> void:
	_tracker.load_state(state)


func _on_sim_event(e: Dictionary) -> void:
	match StringName(str(e.get("type", ""))):
		Events.BUILT, Events.BLUEPRINT_PLACED:
			_focus_id = int(e.get("id", 0))
		Events.RESEARCH_DONE:
			_on_research_done(e)
		Events.REMOVED:
			if _screen == _machine_panel and int(e.get("id", 0)) == _machine_panel.machine_id:
				close_screen()
		Events.BLACKOUT:
			close_screen()
		Events.REFILLED:
			_warn_stock()
			_on_refilled()


## One notice, on one line, for the lander fluids that have just fallen under their low line or
## run out. It has no icon row, so it stays above the lander's panel.
func _warn_stock() -> void:
	if _sim == null:
		return
	var falls: Array = _stock.falls(_sim)
	if falls.is_empty():
		return
	var out: PackedStringArray = PackedStringArray()
	var low: PackedStringArray = PackedStringArray()
	for fall: Array in falls:
		var fluid_name: String = UiText.name_of(_sim.data, StringName(fall[0]))
		if int(fall[1]) == LanderStock.EMPTY:
			out.append(fluid_name)
		else:
			low.append(fluid_name)
	var parts: PackedStringArray = PackedStringArray()
	if not out.is_empty():
		parts.append(UiText.STOCK_OUT % UiText.join(out))
	if not low.is_empty():
		parts.append(UiText.STOCK_LOW % UiText.join(low))
	_notice.show_text(UiText.LIST_SEP.join(parts), _lander_name())


## A refill that left a meter short of full names the meter.
func _on_refilled() -> void:
	var short: PackedStringArray = _short_meters()
	if not short.is_empty():
		var names: PackedStringArray = PackedStringArray()
		for m: String in short:
			names.append(str(UiText.METER_NAMES[StringName(m)]))
		_toast.show_text(UiText.NOT_FULL % UiText.join(names))


## The meters a refill fills that are on and not full.
func _short_meters() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var meters: Dictionary = _sim.meters()
	for m: Variant in UiText.METER_FLUIDS:
		var row: Dictionary = meters.get(String(m), {})
		if bool(row.get("on", false)) and float(row.get("seconds", 0.0)) < float(row.get("full_seconds", 0.0)):
			out.append(String(m))
	return out


func _lander_name() -> String:
	var e: Dictionary = _sim.entity(_sim.lander_id())
	return UiText.name_of(_sim.data, StringName(str(e.get("def", ""))))


func _on_research_done(e: Dictionary) -> void:
	_hotbar.fill_new(_sim)
	_machine_panel.invalidate()
	var machines: Array = e.get("machines", [])
	_build_menu.mark_new(machines)
	if _sim == null:
		return
	var tech: GameData.TechDef = _sim.data.tech(StringName(str(e.get("tech", ""))))
	var icons: Array[Texture2D] = []
	for m: Variant in machines:
		var tex: Texture2D = UiKit.icon(_sim.data, StringName(m))
		if tex != null:
			icons.append(tex)
	for r: Variant in e.get("recipes", []):
		var tex: Texture2D = UiKit.recipe_icon(_sim.data, StringName(r))
		if tex != null:
			icons.append(tex)
	_notice.show_text(tech.name if tech != null else str(e.get("tech", "")), UiText.RESEARCH_DONE, icons)


func _on_moment_started(stage_id: StringName) -> void:
	var st: GameData.StageDef = _sim.data.stage(stage_id) if _sim != null else null
	_banner.show_stage(st.name if st != null else String(stage_id))
	_meters.on_moment(_sim)


func _on_selection_changed(def_id: StringName, rotation: int) -> void:
	_hand = def_id
	_hotbar.on_selection(def_id, rotation)


func _on_refused(error: StringName, detail: Dictionary = {}) -> void:
	var hand: StringName = _hand
	if hand == &"":
		hand = _hotbar.slot_def(_hotbar.selected_index())
	var text: String = UiText.error_label(error, _sim.data if _sim != null else null, hand, detail)
	if error == Cmd.LANDER_EMPTY and _sim != null:
		text = _out_of_text(text)
	if text != "":
		_toast.show_text(text)


## "Out of Oxygen" for a refused refill: the fluids of the meters that wanted filling. `fallback`
## when none can be named.
func _out_of_text(fallback: String) -> String:
	var names: PackedStringArray = PackedStringArray()
	for m: String in _short_meters():
		names.append(UiText.name_of(_sim.data, StringName(UiText.METER_FLUIDS[StringName(m)])))
	return UiText.STOCK_OUT % UiText.join(names) if not names.is_empty() else fallback


func _on_open_machine(id: int) -> void:
	if _release_wait:
		return
	if UiKit.panel_kind(_sim, id) == &"":
		return
	_focus_id = id
	_machine_panel.set_machine(id)
	if _screen == _machine_panel:
		_machine_panel.refresh(_sim)
	else:
		_open(_machine_panel)


func _on_look_target(info: Dictionary) -> void:
	_prompt.show_target(info, _sim)
	if _screen != null:
		_prompt.hide()


func _on_build_chosen(def_id: StringName) -> void:
	_hotbar.assign(def_id)
	close_screen()
	EventBus.build_select_requested.emit(def_id)
