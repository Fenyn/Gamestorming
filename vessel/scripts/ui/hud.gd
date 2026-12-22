class_name Hud
extends CanvasLayer
## Crosshair, key prompt, hands, inspect panel and build bar. Reads sim state, writes nothing.

const STATE_LABELS: Dictionary = {
	MachineState.State.IDLE: "Needs input",
	MachineState.State.READY: "Ready",
	MachineState.State.WORKING: "Working",
	MachineState.State.TOO_COLD: "Too cold",
	MachineState.State.TOO_HOT: "Too hot",
	MachineState.State.OUTPUT_FULL: "Output full",
	MachineState.State.BURNING: "Burning",
	MachineState.State.OUT: "Out",
	MachineState.State.STOCKED: "",
	MachineState.State.NO_COOLING: "No cooling",
	MachineState.State.BLOCKED_PIPE: "Blocked pipe",
}
const FIT_LABELS: Dictionary = {
	VesselSim.Fit.OUT_OF_BOUNDS: "Out of bounds",
	VesselSim.Fit.OCCUPIED: "Occupied",
	VesselSim.Fit.NO_SUPPORT: "No support",
	VesselSim.Fit.CANT_AFFORD: "Not enough coin",
	VesselSim.Fit.WRONG_FIREBOX: "Wrong firebox size",
	VesselSim.Fit.NOT_PLACEABLE: "",
	VesselSim.Fit.PORT_TAKEN: "Port taken",
	VesselSim.Fit.WRONG_PORT: "Wrong port",
	VesselSim.Fit.WRONG_WAY: "Output to input only",
	VesselSim.Fit.TOO_STEEP: "Too steep",
	VesselSim.Fit.TOO_TIGHT: "Bend too tight",
	VesselSim.Fit.TOO_LONG: "Too long",
	VesselSim.Fit.BLOCKED: "Blocked",
	VesselSim.Fit.LOCKED: "Locked",
}
const PORT_LABELS: Dictionary = {
	PortDef.Kind.BELT_IN: "Belt in",
	PortDef.Kind.BELT_OUT: "Belt out",
	PortDef.Kind.PIPE_IN: "Pipe in",
	PortDef.Kind.PIPE_OUT: "Pipe out",
	PortDef.Kind.PIPE: "Pipe",
	PortDef.Kind.COOL_IN: "Cooling in",
	PortDef.Kind.COOL_OUT: "Cooling out",
	PortDef.Kind.JOINT: "Post",
}
const REMOVE_BLOCKED_LABELS: Dictionary = {
	VesselSim.Fit.HOLDS_UP: "Something on top",
	VesselSim.Fit.NOT_EMPTY: "Not empty",
}
## The machine lamp colours, plus the firebox's own states.
var _state_colors: Dictionary = MachineView.LAMP_COLORS.merged({
	MachineState.State.IDLE: Color(0.6, 0.57, 0.52),
	MachineState.State.BURNING: Color(1.0, 0.6, 0.2),
	MachineState.State.OUT: Color(0.6, 0.57, 0.52),
}, true)
const HAND_KEYS: Array[String] = ["Q", "E"]
const ACTIVE_COLOR: Color = Color(1.0, 0.93, 0.75)
const IDLE_COLOR: Color = Color(0.6, 0.57, 0.52)

@onready var _crosshair: Control = $Frame/Crosshair
@onready var _prompt: RichTextLabel = %Prompt
@onready var _hold_bar: ProgressBar = %HoldBar
@onready var _inspect: PanelContainer = %Inspect
@onready var _title: Label = %Title
@onready var _state: Label = %State
@onready var _names: Label = %Names
@onready var _values: Label = %Values
@onready var _left: RichTextLabel = %LeftHand
@onready var _right: RichTextLabel = %RightHand
@onready var _hands: Control = $Frame/Hands
@onready var _coin: Label = %Coin
@onready var _goals: GoalTracker = %Goals
@onready var _tip: Label = %Tip
@onready var _toast: Label = %Toast

const WORK_SHIFT: float = 300.0
const TOAST_SECONDS: float = 3.0
## A notice with more waiting behind it shows this long instead.
const TOAST_QUEUED_SECONDS: float = 1.2
const TIP_GAP: float = 8.0

var _sim: VesselSim
var _player: Player
var _home: Dictionary = {}  # Control -> Vector2(offset_top, offset_bottom)
var _tip_home: Vector2  # offset_top, offset_bottom
var _toasts: Array[String] = []
var _toast_left: float = 0.0
var _prompt_raw: String = ""
var _screen: TradeScreen
var _build: BuildBar


func _ready() -> void:
	_build = BuildBar.new()
	_build.name = "BuildBar"
	_build.visible = false
	$Frame.add_child(_build)
	$Frame.move_child(_build, 0)
	for c: Control in [_prompt, _hold_bar]:
		_home[c] = Vector2(c.offset_top, c.offset_bottom)
	_tip_home = Vector2(_tip.offset_top, _tip.offset_bottom)
	_screen = TradeScreen.new()
	_screen.add_theme_stylebox_override("panel", _inspect.get_theme_stylebox("panel"))
	$Frame.add_child(_screen)


func bind(sim: VesselSim, player: Player) -> void:
	_sim = sim
	_player = player
	_goals.bind(sim)
	_screen.bind(sim)
	_build.bind(sim, player.build_tool)
	_screen.closed.connect(player.close_screen)
	player.interactor.opened.connect(_open_screen)
	if sim.goals != null:
		sim.goals.completed.connect(_on_goal_done)
	sim.letter_arrived.connect(func(l: Letter) -> void: _toasts.append("Letter from %s" % l.def.from))
	sim.commission_filled.connect(func(l: Letter) -> void:
		_toasts.append("Letter filled   +%d coin   +%d gold" % [l.def.coin, l.def.gold]))
	sim.delivered.connect(func(_items: Dictionary) -> void: _toasts.append("Delivery at the hatch"))


func _open_screen(m: MachineState) -> void:
	_player.open_screen()
	_screen.open(TradeScreen.Mode.BOARD if m.def.kind == MachineDef.Kind.BOARD else TradeScreen.Mode.DESK)


## For the smoke run: opens a screen without a key press.
func open_screen_for(m: MachineState) -> TradeScreen:
	_open_screen(m)
	return _screen


func _on_goal_done(g: GoalDef) -> void:
	_toasts.append("Goal done  %s" % g.title + ("   +%d coin" % g.reward_coin if g.reward_coin > 0 else ""))


func _show_toast(delta: float) -> void:
	if _toast_left <= 0.0 and not _toasts.is_empty():
		_toast.text = _toasts.pop_front()
		_toast_left = TOAST_SECONDS if _toasts.is_empty() else TOAST_QUEUED_SECONDS
	_toast_left = maxf(0.0, _toast_left - delta)
	_toast.visible = _toast_left > 0.0
	_toast.modulate.a = clampf(_toast_left / 0.5, 0.0, 1.0)


## The tip of the first open step whose anchor is in front of the player: the aimed machine, or
## the build panel while build mode is open.
func _show_tip(target: MachineState, building: bool, working: bool) -> void:
	_tip.visible = false
	if _sim.goals == null or working:
		return
	for g: GoalDef in _sim.goals.open:
		for i: int in g.steps.size():
			var s: GoalStepDef = g.steps[i]
			if s.tip == "" or _sim.goals.step_done(g, i):
				continue
			var here: bool = (building and s.anchor == &"build") \
				or (not building and target != null and s.anchor == target.def.id)
			if not here:
				continue
			_tip.text = s.tip
			_tip.visible = true
			if building:
				# Centred above the build bar.
				var fit: Vector2 = _tip.get_combined_minimum_size()
				var bar: Rect2 = _build.bar_rect()
				_tip.size = fit
				_tip.global_position = Vector2(bar.get_center().x - fit.x * 0.5, bar.position.y - fit.y - TIP_GAP)
			else:
				# Zero width at the centre anchor: the label grows both ways to fit its text.
				_tip.offset_left = 0.0
				_tip.offset_right = 0.0
				_tip.offset_top = _tip_home.x
				_tip.offset_bottom = _tip_home.y
			return


## Sets the prompt from plain lines; the BBCode is rebuilt only when the lines change.
func _set_prompt(raw: String) -> void:
	_prompt.visible = raw != ""
	if raw == _prompt_raw:
		return
	_prompt_raw = raw
	_prompt.text = PromptText.bbcode(raw)
	# Back to zero width so the plate shrinks to the new text.
	_prompt.offset_left = 0.0
	_prompt.offset_right = 0.0


func _process(delta: float) -> void:
	if _sim == null:
		return
	_show_toast(delta)
	_show_hands()
	_coin.text = "Coin %d   Gold %d" % [_sim.coin, _sim.gold]
	_goals.modulate.a = 0.0 if _screen.visible else 1.0
	if _screen.visible:
		_crosshair.visible = false
		_set_prompt("")
		_tip.visible = false
		_inspect.visible = false
		return
	var target: MachineState = _player.interactor.target
	var target_link: LinkState = _player.interactor.target_link
	if target_link != null and target == null:
		_show_link(target_link)
	else:
		_show_inspect(target)
	var work: MachineWork = _player.interactor.working
	if work != null and (not is_instance_valid(work) or not work.active):
		work = null
	_show_hold(work)
	_crosshair.visible = work == null
	# While working, the prompt and bar drop below the worked part so they don't cover it.
	var shift: float = WORK_SHIFT if work != null else 0.0
	for c: Control in [_prompt, _hold_bar]:
		c.offset_top = float(_home[c].x) + shift
		c.offset_bottom = float(_home[c].y) + shift
	var build: BuildTool = _player.build_tool
	# In build mode the bar fills the lower screen, so the prompt grows up from above the crosshair.
	if build.active and work == null:
		_prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_prompt.offset_top = -float(_home[_prompt].x)
		_prompt.offset_bottom = -float(_home[_prompt].x)
	else:
		_prompt.grow_vertical = Control.GROW_DIRECTION_END
	_hands.visible = not build.active
	if work != null:
		_set_prompt(work.prompt())
	elif build.active:
		_set_prompt(_build_prompt(build))
	else:
		_set_prompt(_use_prompt(target, _player.interactor.target_port))
	_show_tip(target, build.active, work != null)


func _show_hands() -> void:
	var labels: Array[RichTextLabel] = [_left, _right]
	for h: int in Hands.COUNT:
		var id: StringName = _sim.hands.ids[h]
		var held: String = "Empty" if id == &"" else "%s %d" % [_sim.data.name_of(id), _sim.hands.counts[h]]
		var color: Color = ACTIVE_COLOR if id != &"" else IDLE_COLOR
		var text: String = "%s  [color=#%s]%s[/color]" % [PromptText.cap(HAND_KEYS[h]), color.to_html(false), held]
		if labels[h].text != text:
			labels[h].text = text


func _show_hold(work: MachineWork) -> void:
	var p: float = work.progress() if work != null else -1.0
	_hold_bar.visible = p >= 0.0
	if p >= 0.0:
		_hold_bar.value = p


func _show_inspect(m: MachineState) -> void:
	_inspect.visible = m != null
	if m == null:
		return
	_title.text = m.def.display_name
	var runs: bool = m.def.kind in [MachineDef.Kind.VESSEL, MachineDef.Kind.BENCH, MachineDef.Kind.FIREBOX]
	_show_state(STATE_LABELS.get(m.state, "") if runs else "", _state_colors.get(m.state, IDLE_COLOR))
	var names: PackedStringArray = []
	var values: PackedStringArray = []
	match m.def.kind:
		MachineDef.Kind.VESSEL, MachineDef.Kind.BENCH:
			if m.def.kind == MachineDef.Kind.VESSEL:
				names.append("Temperature")
				values.append("%d °C" % roundi(m.temp))
				var band: RecipeDef = _heated_recipe(m)
				if band != null:
					names.append("Band")
					values.append("%d-%d °C" % [roundi(band.min_temp), roundi(band.max_temp)])
			if m.recipe != null and m.def.manual:
				names.append("Progress")
				values.append("%.1f / %d turns" % [m.work, roundi(m.recipe.turns)])
			elif m.recipe != null:
				names.append("Progress")
				values.append("%.1f / %.1f s" % [m.progress_ticks * VesselSim.DT, m.recipe.seconds])
			names.append("In")
			values.append(_list(m.inputs))
			names.append("Out")
			values.append(_list(m.outputs))
		MachineDef.Kind.FIREBOX:
			names.append("Fuel")
			if m.tank != null:
				values.append(_fluid(m.tank))
			else:
				values.append("-" if m.fuel_count == 0 else "%s %d" % [_sim.data.name_of(m.fuel), m.fuel_count])
			names.append("Damper")
			values.append("%d%%" % m.damper_pct)
			names.append("Fire")
			values.append("%d °C" % roundi(m.fire_temp))
			if m.tank == null:
				names.append("Burn")
				values.append("%d s" % ceili(m.burn_left / maxf(m.damper(), 0.01)) if m.burn_left > 0.0 else "-")
			if m.boost_left > 0.0:
				names.append("Bellows")
				values.append("%d s" % ceili(m.boost_left))
		MachineDef.Kind.SUPPLY:
			names.append("Holds")
			values.append(_sim.data.name_of(m.def.supply))
		MachineDef.Kind.GARDEN:
			names.append(_sim.data.name_of(m.def.supply))
			values.append("%d / %d" % [int(m.stock.get(m.def.supply, 0)), m.def.grow_amount])
			if m.progress_ticks > 0:
				names.append("Regrows")
				values.append("%d s" % ceili(m.def.grow_seconds - m.progress_ticks * VesselSim.DT))
		MachineDef.Kind.HATCH:
			if _sim.pinned != null:
				names.append("Pinned")
				values.append(_sim.pinned.def.from)
				for k: StringName in _sim.pinned.def.wants:
					names.append("   " + _sim.data.name_of(k))
					values.append("%d / %d" % [int(_sim.pinned.got.get(k, 0)), int(_sim.pinned.def.wants[k])])
			var keys: Array = _sim.prices.keys()
			keys.sort_custom(func(a: StringName, b: StringName) -> bool: return _sim.data.name_of(a) < _sim.data.name_of(b))
			for k: StringName in keys:
				names.append(_sim.data.name_of(k))
				values.append("%.1f coin" % _sim.price(k))
		MachineDef.Kind.DESK:
			var due: float = _sim.delivery_due_in()
			names.append("On the way")
			values.append("-" if due < 0.0 else "%d   next in %d s" % [_sim.deliveries.size(), ceili(due)])
		MachineDef.Kind.BOARD:
			names.append("Letters")
			values.append("%d / %d" % [_sim.letters.size(), _sim.data.workshop.max_letters])
		MachineDef.Kind.BATH:
			names.append("Holds")
			values.append(_fluid(m.tank))
			names.append("Caps at")
			values.append("%d °C" % roundi(m.def.bath_cap))
		MachineDef.Kind.BELLOWS:
			names.append("Fireboxes")
			values.append(str(_sim.fireboxes_beside(m).size()))
		MachineDef.Kind.CRATE:
			if not _sim.is_open(m):
				var t: TownDef = _sim.data.town_def(m.def.requires_town)
				names.append("Needs")
				values.append(t.display_name if t != null else String(m.def.requires_town))
			if m.def.id == _sim.data.workshop.delivery_machine and not _sim.deliveries.is_empty():
				names.append("On the way")
				values.append("%d   next in %d s" % [_sim.deliveries.size(), ceili(_sim.delivery_due_in())])
			names.append("Held")
			values.append("%d / %d" % [VesselSim.crate_total(m), m.def.slot_capacity])
			var keys: Array = m.stock.keys()
			keys.sort()
			for k: StringName in keys:
				names.append(("> " if k == m.selected else "   ") + _sim.data.name_of(k))
				values.append(str(m.stock[k]))
		MachineDef.Kind.TANK, MachineDef.Kind.JUNCTION, MachineDef.Kind.DRAIN:
			names.append("Holds")
			values.append(_fluid(m.tank))
		MachineDef.Kind.VALVE:
			names.append("Valve")
			values.append("Open" if m.valve_open else "Shut")
			names.append("Holds")
			values.append(_fluid(m.tank))
	# An empty row says nothing the player can act on.
	var i: int = names.size() - 1
	while i >= 0:
		if values[i] == "-":
			names.remove_at(i)
			values.remove_at(i)
		i -= 1
	_show_rows(names, values)


func _show_rows(names: PackedStringArray, values: PackedStringArray) -> void:
	_names.text = "\n".join(names)
	_values.text = "\n".join(values)
	_names.get_parent().visible = not names.is_empty()


## The status word under the title, coloured like the machine's lamp.
func _show_state(word: String, lamp: Color) -> void:
	_state.visible = word != ""
	_state.text = word
	# Lamp colours are tuned for glowing glass; lift them so the word reads on the dark panel.
	_state.add_theme_color_override("font_color", lamp.lerp(Color.WHITE, 0.25))


func _show_link(l: LinkState) -> void:
	_inspect.visible = true
	_title.text = l.def.display_name
	var names: PackedStringArray = ["Length"]
	var values: PackedStringArray = ["%.1f m" % l.length]
	var word: String = ""
	var color: Color = IDLE_COLOR
	if l.is_belt():
		var counts: Dictionary = {}
		for k: StringName in l.item_ids:
			counts[k] = int(counts.get(k, 0)) + 1
		names.append("Carries")
		values.append(_list(counts))
		if l.stalled:
			word = "Backed up"
			color = _state_colors[MachineState.State.OUTPUT_FULL]
	else:
		names.append("Holds")
		values.append(_fluid(l.pool))
		if l.is_still():
			word = "Still"
	_show_state(word, color)
	_show_rows(names, values)


func _fluid(n: FluidNode) -> String:
	if n == null or n.is_empty():
		return "-"
	return "%s %.1f / %d" % [_sim.data.name_of(n.fluid), n.amount, roundi(n.capacity)] if n.capacity >= 2.0 \
		else "%s %.1f" % [_sim.data.name_of(n.fluid), n.amount]


func _heated_recipe(m: MachineState) -> RecipeDef:
	for r: RecipeDef in _sim.data.recipes_for(m.def.id):
		if r.heated:
			return r
	return null


func _list(d: Dictionary) -> String:
	if d.is_empty():
		return "-"
	var parts: PackedStringArray = []
	for k: StringName in d:
		parts.append("%s %d" % [_sim.data.name_of(k), int(d[k])])
	return ", ".join(parts)


func _use_prompt(m: MachineState, port: VesselSim.Port) -> String:
	if m == null:
		return ""
	var lines: PackedStringArray = []
	for h: int in Hands.COUNT:
		var plan: Dictionary = _sim.plan(m, h, port)
		var item: String = _sim.data.name_of(plan["item"])
		match plan["act"]:
			VesselSim.Act.PUT:
				if m.def.kind == MachineDef.Kind.SUPPLY:
					lines.append("%s  Put back %s" % [HAND_KEYS[h], item])
				elif m.def.kind == MachineDef.Kind.HATCH:
					var for_letter: bool = _sim.pinned != null and _sim.pinned.needs(plan["item"]) > 0
					lines.append("%s  %s %s" % [HAND_KEYS[h], "Put in" if for_letter else "Sell", item])
				elif m.def.kind == MachineDef.Kind.FIREBOX and m.tank != null:
					lines.append("%s  Pour %s" % [HAND_KEYS[h], item])
				elif m.def.kind == MachineDef.Kind.FIREBOX:
					lines.append("%s  Add %s" % [HAND_KEYS[h], item])
				else:
					lines.append("%s  Put in %s" % [HAND_KEYS[h], item])
			VesselSim.Act.TAKE:
				lines.append("%s  Take %s" % [HAND_KEYS[h], item])
	# Both hands would do the same thing: one line with both keys.
	if lines.size() == 2 and lines[0].substr(1) == lines[1].substr(1):
		lines = PackedStringArray(["%s or %s%s" % [HAND_KEYS[0], HAND_KEYS[1], lines[0].substr(1)]])
	var work: MachineWork = _player.interactor.target_work
	if work != null and work.has_work(_sim, m):
		var keys: PackedStringArray = []
		for h: int in Hands.COUNT:
			if work.can_start(_sim, m, h):
				keys.append(HAND_KEYS[h])
		if keys.is_empty():
			lines.append(PromptText.blocked("Hands full"))
		else:
			lines.append("%s  %s" % [" or ".join(keys), work.verb])
	if m.def.kind == MachineDef.Kind.DESK:
		lines.append("Q or E  Order")
	elif m.def.kind == MachineDef.Kind.BOARD:
		lines.append("Q or E  Read")
	elif m.def.kind == MachineDef.Kind.FIREBOX:
		lines.append("Wheel  Damper")
	elif m.def.kind == MachineDef.Kind.CRATE and m.stock.size() > 1:
		lines.append("Wheel  Select")
	return "\n".join(lines)


func _build_prompt(build: BuildTool) -> String:
	var lines: PackedStringArray = []
	if build.selected_link() != null:
		return _link_prompt(build)
	var u: UpgradeDef = build.selected_upgrade()
	if u != null:
		var why: VesselSim.Fit = _sim.can_buy_upgrade(u.id)
		match why:
			VesselSim.Fit.OK:
				return "LMB  Buy %s   %d coin" % [u.display_name, u.price]
			VesselSim.Fit.OWNED:
				return "Bought"
		return PromptText.blocked(FIT_LABELS.get(why, ""))
	if build.has_cell:
		if build.blocked_by_player:
			lines.append(PromptText.blocked("Blocked"))
		elif build.fit == VesselSim.Fit.LOCKED:
			lines.append(PromptText.blocked(BuildBar.needs_text(_sim, build.selected_def())))
		elif build.fit != VesselSim.Fit.OK:
			lines.append(PromptText.blocked(FIT_LABELS.get(build.fit, "")))
	if build.remove_target != null:
		var why: VesselSim.Fit = _sim.can_remove(build.remove_target.cell)
		if why == VesselSim.Fit.OK:
			lines.append("RMB  Remove %s" % build.remove_target.def.display_name)
		else:
			lines.append(PromptText.blocked("%s: %s" % [build.remove_target.def.display_name, REMOVE_BLOCKED_LABELS.get(why, "")]))
	if build.remove_link != null:
		lines.append("RMB  Remove %s" % build.remove_link.def.display_name)
	return "\n".join(lines)


func _link_prompt(build: BuildTool) -> String:
	var lines: PackedStringArray = []
	var def: LinkDef = build.selected_link()
	if not build.aim_anchor.is_empty():
		var m: MachineState = build.aim_anchor["m"]
		var port: PortDef = m.def.ports[int(build.aim_anchor["port"])]
		lines.append("%s: %s" % [m.def.display_name, PORT_LABELS[port.kind]])
	if build.link_start.is_empty():
		if not build.aim_anchor.is_empty():
			lines.append("LMB  Start %s" % def.display_name)
		elif build.remove_link != null:
			lines.append("RMB  Remove %s" % build.remove_link.def.display_name)
		elif build.remove_target != null and _sim.can_remove(build.remove_target.cell) == VesselSim.Fit.OK:
			lines.append("RMB  Remove %s" % build.remove_target.def.display_name)
		return "\n".join(lines)
	if not build.link_plan.is_empty():
		var fit: VesselSim.Fit = build.link_plan["fit"]
		if fit == VesselSim.Fit.OK:
			lines.append("LMB  Finish   %d coin" % int(build.link_plan["price"]))
		else:
			lines.append(PromptText.blocked(FIT_LABELS.get(fit, "")))
	elif build.has_bend_point:
		lines.append("LMB  Bend")
	lines.append("Wheel  Height %.2f m" % build.bend_height)
	lines.append("RMB  Undo")
	return "\n".join(lines)
