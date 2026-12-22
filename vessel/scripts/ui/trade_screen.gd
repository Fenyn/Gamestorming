class_name TradeScreen
extends PanelContainer
## The order desk (catalogue pages and the town ledger) and the letter board. Open frees the
## mouse; Esc, Q or E closes. Reads the sim and calls its order, buy_town and pin actions.

signal closed

enum Mode { DESK, BOARD }

const TITLE_COLOR: Color = Color(1.0, 0.91, 0.7)
const TEXT_COLOR: Color = Color(0.93, 0.9, 0.84)
const DIM_COLOR: Color = Color(0.68, 0.64, 0.57)
const LETTER_COLOR: Color = Color(0.86, 0.8, 0.66)
const GOLD_COLOR: Color = Color(1.0, 0.86, 0.5)
const STEPS: Array[int] = [-5, -1, 1, 5]
const MAX_LINE: int = 60

var _sim: VesselSim
var _mode: Mode = Mode.DESK
## Catalogue page index, or the page count for the ledger.
var _tab: int = 0
var _slip: Dictionary = {}  # substance id -> count
var _title: Label
var _money: Label
var _tabs: HBoxContainer
var _body: VBoxContainer
var _info: Label
var _post: Button


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_CENTER, true)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	custom_minimum_size = Vector2(700, 0)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	var head: HBoxContainer = HBoxContainer.new()
	box.add_child(head)
	_title = _label("", 24, TITLE_COLOR)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_money = _label("", 18, GOLD_COLOR)
	head.add_child(_money)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 6)
	box.add_child(_tabs)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 8)
	box.add_child(_body)
	box.add_child(HSeparator.new())
	var foot: HBoxContainer = HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	box.add_child(foot)
	_info = _label("", 18, TEXT_COLOR)
	_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info.mouse_filter = Control.MOUSE_FILTER_STOP
	foot.add_child(_info)
	_post = _button("Post", _on_post)
	foot.add_child(_post)
	foot.add_child(_button("Close  Esc", close))


func bind(sim: VesselSim) -> void:
	_sim = sim
	sim.letter_arrived.connect(func(_l: Letter) -> void: _rebuild_if(Mode.BOARD))
	sim.commission_filled.connect(func(_l: Letter) -> void: _rebuild_if(Mode.BOARD))


func open(mode: Mode) -> void:
	_mode = mode
	_tab = 0
	visible = true
	_rebuild()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("use_left") \
			or event.is_action_pressed("use_right"):
		get_viewport().set_input_as_handled()
		close()


func _process(_delta: float) -> void:
	if not visible or _sim == null:
		return
	_money.text = "Coin %d   Gold %d" % [_sim.coin, _sim.gold]
	_post.visible = _mode == Mode.DESK and _tab < _sim.catalogue().size()
	if _post.visible:
		var total: int = _sim.order_total(_slip)
		_post.disabled = _sim.can_order(_slip) != VesselSim.Fit.OK
		var line: String = "Total %d coin" % maxi(total, 0)
		var due: float = _sim.delivery_due_in()
		if due >= 0.0:
			line += "      On the way  %d   next in %d s" % [_sim.deliveries.size(), ceili(due)]
		_info.text = line
		_info.tooltip_text = "Paid when posted. The carter leaves the crates at the delivery hatch %d s later." % roundi(_sim.delivery_seconds())
	elif _mode == Mode.DESK:
		_info.text = ""
		_info.tooltip_text = ""
	else:
		var next: float = _sim.letter_due_in()
		_info.text = "Board full" if next < 0.0 else "Next letter in %d:%02d" % [floori(next / 60.0), int(next) % 60]
		_info.tooltip_text = "A new letter comes every %d minutes while fewer than %d are on the board." % [
			roundi(_sim.data.workshop.letter_seconds / 60.0), _sim.data.workshop.max_letters]


func _rebuild_if(mode: Mode) -> void:
	if visible and _mode == mode:
		_rebuild()


func _rebuild() -> void:
	for c: Node in _tabs.get_children():
		c.queue_free()
	for c: Node in _body.get_children():
		c.queue_free()
	if _mode == Mode.BOARD:
		_title.text = "Letters"
		_tabs.visible = false
		_build_letters()
		return
	_title.text = "Order desk"
	_tabs.visible = true
	var pages: Array[CatalogPageDef] = _sim.catalogue()
	var names: PackedStringArray = []
	for p: CatalogPageDef in pages:
		names.append(p.title)
	names.append("Ledger")
	for i: int in names.size():
		var b: Button = _button(names[i], _on_tab.bind(i))
		b.toggle_mode = true
		b.button_pressed = i == _tab
		_tabs.add_child(b)
	if _tab < pages.size():
		_build_page(pages[_tab])
	else:
		_build_ledger()


func _build_page(page: CatalogPageDef) -> void:
	var grid: GridContainer = GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 6)
	_body.add_child(grid)
	var deal: Dictionary = _sim.bulk_deal()
	var keys: Array = page.items.keys()
	keys.sort_custom(func(a: StringName, b: StringName) -> bool: return _sim.data.name_of(a) < _sim.data.name_of(b))
	for k: StringName in keys:
		var name_label: Label = _label(_sim.data.name_of(k), 18, TEXT_COLOR)
		name_label.custom_minimum_size.x = 160
		grid.add_child(name_label)
		var price: Label = _label("%d coin" % int(page.items[k]), 18, DIM_COLOR)
		price.custom_minimum_size.x = 80
		if int(deal["size"]) > 0:
			price.mouse_filter = Control.MOUSE_FILTER_STOP
			price.tooltip_text = "Each full %d costs %d%% less." % [int(deal["size"]), roundi(float(deal["discount"]) * 100.0)]
		grid.add_child(price)
		var n: int = int(_slip.get(k, 0))
		for step: int in STEPS.slice(0, 2):
			grid.add_child(_button("%d" % step, _on_step.bind(k, step)))
		var qty: Label = _label(str(n), 18, TEXT_COLOR)
		qty.custom_minimum_size.x = 36
		qty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(qty)
		for step: int in STEPS.slice(2, 4):
			grid.add_child(_button("+%d" % step, _on_step.bind(k, step)))
		var cost: Label = _label("" if n == 0 else "%d coin" % _sim.order_cost(k, n), 18, GOLD_COLOR)
		cost.custom_minimum_size.x = 80
		grid.add_child(cost)


func _build_ledger() -> void:
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 6)
	_body.add_child(grid)
	for t: TownDef in _sim.data.town:
		var name_label: Label = _label(t.display_name, 18, TEXT_COLOR)
		name_label.custom_minimum_size.x = 260
		name_label.mouse_filter = Control.MOUSE_FILTER_STOP
		name_label.tooltip_text = t.hover
		grid.add_child(name_label)
		grid.add_child(_label("%d gold" % t.gold, 18, GOLD_COLOR))
		var fit: VesselSim.Fit = _sim.can_buy_town(t.id)
		var b: Button = _button("Bought" if fit == VesselSim.Fit.OWNED else "Buy", _on_buy.bind(t.id))
		b.disabled = fit != VesselSim.Fit.OK
		b.tooltip_text = t.hover
		grid.add_child(b)


func _build_letters() -> void:
	if _sim.letters.is_empty():
		_body.add_child(_label("No letters", 18, DIM_COLOR))
		return
	for l: Letter in _sim.letters:
		var card: VBoxContainer = VBoxContainer.new()
		card.add_theme_constant_override("separation", 4)
		_body.add_child(card)
		var top: HBoxContainer = HBoxContainer.new()
		card.add_child(top)
		var from: Label = _label(l.def.from, 18, TITLE_COLOR)
		from.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(from)
		var pinned: bool = _sim.pinned == l
		var pin: Button = _button("Unpin" if pinned else "Pin", _on_pin.bind(l))
		pin.tooltip_text = "Goods this letter asks for go to it at the turning hatch before anything is sold."
		top.add_child(pin)
		var text: Label = _label(l.def.text, 16, LETTER_COLOR)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size.x = 640
		card.add_child(text)
		var wants: PackedStringArray = []
		for k: StringName in l.def.wants:
			wants.append("%s %d / %d" % [_sim.data.name_of(k), int(l.got.get(k, 0)), int(l.def.wants[k])])
		var pay: String = "%d coin   %d gold" % [l.def.coin, l.def.gold]
		card.add_child(_label("   ".join(wants) + "      " + pay + ("      Pinned" if pinned else ""), 18, TEXT_COLOR))
		card.add_child(HSeparator.new())


func _on_tab(i: int) -> void:
	_tab = i
	_rebuild()


func _on_step(k: StringName, step: int) -> void:
	var n: int = clampi(int(_slip.get(k, 0)) + step, 0, MAX_LINE)
	if n == 0:
		_slip.erase(k)
	else:
		_slip[k] = n
	_rebuild()


func _on_post() -> void:
	if _sim.order(_slip):
		_slip.clear()
		_rebuild()


func _on_buy(id: StringName) -> void:
	if _sim.buy_town(id):
		_slip.clear()
		_rebuild()


func _on_pin(l: Letter) -> void:
	_sim.pin(null if _sim.pinned == l else l)
	_rebuild()


func _label(text: String, size: int, color: Color) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _button(text: String, on_press: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(on_press)
	return b
