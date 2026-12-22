class_name BuildBar
extends Control
## The build menu: a bar along the bottom centre with the four tabs, a strip of cards for the
## pieces in the open tab (thumbnail, name, price) and a line of details for the picked piece.
## Reads BuildTool and the sim; the wheel and 1-4 still drive the picking in BuildTool.

const VISIBLE: int = 7
const CARD: Vector2 = Vector2(106, 138)
const ICON: Vector2 = Vector2(90, 82)
const ACCENT: Color = Color(0.91, 0.72, 0.4)
const TEXT: Color = Color(0.94, 0.9, 0.82)
const MUTED: Color = Color(0.6, 0.57, 0.52)
const FAINT: Color = Color(0.42, 0.4, 0.37)
const PRICE: Color = Color(1.0, 0.85, 0.54)
const BLOCKED: Color = Color(0.89, 0.6, 0.45)
const PANEL_BG: Color = Color(0.06, 0.05, 0.045, 0.9)
const CARD_BG: Color = Color(0.1, 0.09, 0.08, 0.92)
const CARD_SELECTED_BG: Color = Color(0.2, 0.16, 0.11, 0.96)
const EDGE: Color = Color(0.27, 0.24, 0.2)

var _sim: VesselSim
var _tool: BuildTool
var _icons: BuildIcons
var _box: VBoxContainer
var _detail_name: Label
var _detail_rows: RichTextLabel
var _tabs: HBoxContainer
var _groups: HBoxContainer
var _strip: HBoxContainer
var _more_left: Label
var _more_right: Label
var _cards: Array[PanelContainer] = []
var _keys: RichTextLabel
var _shown: String = ""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func bind(sim: VesselSim, tool: BuildTool) -> void:
	_sim = sim
	_tool = tool
	_icons = BuildIcons.new()
	add_child(_icons)
	_icons.build(sim.data)
	_layout()


## The bar's outline on screen, for placing the goal tip above it.
func bar_rect() -> Rect2:
	return _box.get_global_rect()


## "Needs High ceiling" for a machine still locked behind an upgrade or a town unlock.
static func needs_text(sim: VesselSim, def: MachineDef) -> String:
	if def.requires_upgrade != &"":
		var u: UpgradeDef = sim.data.upgrades.get(def.requires_upgrade) as UpgradeDef
		return "Needs %s" % (u.display_name if u != null else String(def.requires_upgrade))
	var t: TownDef = sim.data.town_def(def.requires_town)
	return "Needs %s" % (t.display_name if t != null else String(def.requires_town))


func _layout() -> void:
	_box = VBoxContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_constant_override("separation", 8)
	_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_box.offset_bottom = -20.0
	add_child(_box)

	var detail: PanelContainer = PanelContainer.new()
	detail.add_theme_stylebox_override("panel", _style(PANEL_BG, EDGE, 1, 8, Vector2(16, 8)))
	detail.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	detail.add_child(row)
	_detail_name = _label(22, TEXT)
	row.add_child(_detail_name)
	_detail_rows = RichTextLabel.new()
	_detail_rows.bbcode_enabled = true
	_detail_rows.fit_content = true
	_detail_rows.autowrap_mode = TextServer.AUTOWRAP_OFF
	_detail_rows.scroll_active = false
	_detail_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_rows.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_detail_rows.add_theme_font_size_override("normal_font_size", 16)
	row.add_child(_detail_rows)
	_box.add_child(detail)

	var shelf: PanelContainer = PanelContainer.new()
	# Wide enough for a full strip, so the bar keeps its size as groups change.
	shelf.custom_minimum_size.x = VISIBLE * (CARD.x + 8.0) + 60.0
	shelf.add_theme_stylebox_override("panel", _style(PANEL_BG, EDGE, 1, 10, Vector2(14, 12)))
	var inner: VBoxContainer = VBoxContainer.new()
	inner.add_theme_constant_override("separation", 10)
	shelf.add_child(inner)
	_box.add_child(shelf)

	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 6)
	_tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	for i: int in BuildTool.TAB_NAMES.size():
		_tabs.add_child(_pill(16, _tool.open_tab.bind(i)))
	inner.add_child(_tabs)
	shelf.gui_input.connect(_on_shelf_input)

	_groups = HBoxContainer.new()
	_groups.add_theme_constant_override("separation", 4)
	_groups.alignment = BoxContainer.ALIGNMENT_CENTER
	var most: int = 0
	for names: Array in BuildTool.GROUP_NAMES:
		most = maxi(most, names.size())
	for g: int in most:
		_groups.add_child(_pill(14, _tool.open_group.bind(g)))
	inner.add_child(_groups)

	var strip_row: HBoxContainer = HBoxContainer.new()
	strip_row.add_theme_constant_override("separation", 6)
	strip_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_more_left = _label(22, MUTED)
	_more_left.text = "<"
	_more_right = _label(22, MUTED)
	_more_right.text = ">"
	_strip = HBoxContainer.new()
	_strip.add_theme_constant_override("separation", 8)
	strip_row.add_child(_more_left)
	strip_row.add_child(_strip)
	strip_row.add_child(_more_right)
	inner.add_child(strip_row)
	for i: int in VISIBLE:
		_cards.append(_make_card())
		_strip.add_child(_cards[i])

	_keys = _rich(15)
	_keys.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	inner.add_child(_keys)


## A clickable pill holding one RichTextLabel; a left click calls `on_click`.
func _pill(size: int, on_click: Callable) -> PanelContainer:
	var pill: PanelContainer = PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_PASS
	pill.add_child(_rich(size))
	pill.gui_input.connect(func(e: InputEvent) -> void:
		if _is_click(e):
			on_click.call()
			pill.accept_event())
	return pill


static func _is_click(e: InputEvent) -> bool:
	var b: InputEventMouseButton = e as InputEventMouseButton
	return b != null and b.pressed and b.button_index == MOUSE_BUTTON_LEFT


## The wheel over the bar picks, as it does in the world.
func _on_shelf_input(e: InputEvent) -> void:
	var b: InputEventMouseButton = e as InputEventMouseButton
	if b == null or not b.pressed:
		return
	if b.button_index == MOUSE_BUTTON_WHEEL_UP:
		_tool.step(-1)
	elif b.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_tool.step(1)
	else:
		return
	get_viewport().set_input_as_handled()


func _make_card() -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = CARD
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.gui_input.connect(func(e: InputEvent) -> void:
		if _is_click(e) and card.has_meta("index"):
			_tool.pick(int(card.get_meta("index")))
			card.accept_event())
	card.mouse_entered.connect(func() -> void: card.modulate = Color(1.15, 1.12, 1.05))
	card.mouse_exited.connect(func() -> void: card.modulate = Color.WHITE)
	var v: VBoxContainer = VBoxContainer.new()
	v.name = "Box"
	v.add_theme_constant_override("separation", 2)
	card.add_child(v)
	var icon: TextureRect = TextureRect.new()
	icon.name = "Icon"
	icon.custom_minimum_size = ICON
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	v.add_child(icon)
	var name_l: Label = _label(14, TEXT)
	name_l.name = "Name"
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_l.custom_minimum_size.x = CARD.x - 12.0
	name_l.max_lines_visible = 2
	name_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	v.add_child(name_l)
	var price: Label = _label(14, PRICE)
	price.name = "Price"
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(price)
	return card


func _process(_delta: float) -> void:
	visible = _tool != null and _tool.active
	if not visible:
		_shown = ""
		return
	var key: String = "%d/%d/%d/%d/%d" % [_tool.tab, _tool.selected[_tool.tab], _sim.coin, _sim.upgrades.size(),
		_sim.town.size()]
	if key == _shown:
		return
	_shown = key
	_show_tabs()
	_show_groups()
	_show_cards()
	_show_detail()
	_show_keys()


func _show_tabs() -> void:
	for i: int in _tabs.get_child_count():
		var on: bool = i == _tool.tab
		var pill: PanelContainer = _tabs.get_child(i) as PanelContainer
		pill.add_theme_stylebox_override("panel", _style(ACCENT if on else Color(0, 0, 0, 0),
			ACCENT if on else EDGE, 1, 14, Vector2(10, 3)))
		var color: Color = Color(0.1, 0.08, 0.06) if on else MUTED
		(pill.get_child(0) as RichTextLabel).text = "[color=#%s][b]%d[/b]  %s[/color]" % [
			color.to_html(false), i + 1, BuildTool.TAB_NAMES[i]]


func _show_groups() -> void:
	var names: Array = BuildTool.GROUP_NAMES[_tool.tab]
	_groups.visible = names.size() > 1
	var current: int = _tool.group()
	for g: int in _groups.get_child_count():
		var pill: PanelContainer = _groups.get_child(g) as PanelContainer
		pill.visible = g < names.size() and _tool.group_range(g).x < _tool.group_range(g).y
		if not pill.visible:
			continue
		var on: bool = g == current
		var s: StyleBoxFlat = _style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, Vector2(10, 2))
		s.border_width_bottom = 2
		s.border_color = ACCENT if on else Color(0, 0, 0, 0)
		pill.add_theme_stylebox_override("panel", s)
		(pill.get_child(0) as RichTextLabel).text = "[color=#%s]%s[/color]" % [
			(TEXT if on else MUTED).to_html(false), names[g]]


func _show_cards() -> void:
	var list: Array = _tool.choices()
	var sel: int = clampi(_tool.selected[_tool.tab], 0, list.size() - 1)
	var r: Vector2i = _tool.group_range(_tool.group())
	var first: int = clampi(sel - VISIBLE / 2, r.x, maxi(r.x, r.y - VISIBLE))
	_more_left.modulate.a = 1.0 if first > r.x else 0.0
	_more_right.modulate.a = 1.0 if first + VISIBLE < r.y else 0.0
	for c: int in VISIBLE:
		var card: PanelContainer = _cards[c]
		var i: int = first + c
		card.visible = i < r.y
		if not card.visible:
			continue
		card.set_meta("index", i)
		var id: StringName = list[i]
		var on: bool = i == sel
		var info: Dictionary = _info(id)
		card.add_theme_stylebox_override("panel", _style(CARD_SELECTED_BG if on else CARD_BG,
			ACCENT if on else EDGE, 2 if on else 1, 8, Vector2(6, 6)))
		var icon: TextureRect = card.get_node("Box/Icon") as TextureRect
		icon.texture = _icons.icon(id)
		icon.modulate = Color(1, 1, 1, 0.35) if info["locked"] else Color.WHITE
		var name_l: Label = card.get_node("Box/Name") as Label
		name_l.text = info["name"]
		name_l.add_theme_color_override("font_color", TEXT if on else (FAINT if info["locked"] else MUTED.lerp(TEXT, 0.5)))
		var price: Label = card.get_node("Box/Price") as Label
		price.text = info["price"]
		price.add_theme_color_override("font_color", info["price_color"])


## Name, price text and its colour, and whether the piece is locked.
func _info(id: StringName) -> Dictionary:
	var out: Dictionary = {"locked": false}
	if _sim.data.links.has(id):
		var ld: LinkDef = _sim.data.links[id] as LinkDef
		out["name"] = ld.display_name
		out["price"] = "%d coin/m" % ld.price_per_m
		out["price_color"] = PRICE
	elif _sim.data.upgrades.has(id):
		var u: UpgradeDef = _sim.data.upgrades[id] as UpgradeDef
		out["name"] = u.display_name
		var owned: bool = _sim.upgrades.has(id)
		out["price"] = "Owned" if owned else "%d coin" % u.price
		out["price_color"] = MUTED if owned else (PRICE if _sim.coin >= u.price else BLOCKED)
	else:
		var def: MachineDef = _sim.data.machines[id] as MachineDef
		out["name"] = def.display_name
		out["locked"] = not _sim.is_unlocked(def)
		out["price"] = "Locked" if out["locked"] else "%d coin" % def.price
		out["price_color"] = FAINT if out["locked"] else (PRICE if _sim.coin >= def.price else BLOCKED)
	return out


func _show_detail() -> void:
	var id: StringName = _tool.selected_id()
	var info: Dictionary = _info(id)
	_detail_name.text = info["name"]
	var parts: PackedStringArray = []
	var def: MachineDef = _sim.data.machines.get(id) as MachineDef
	if def != null:
		parts.append(_pair("Size", "%d × %d" % [def.footprint.x, def.footprint.z]))
		parts.append(_pair("Height", str(def.footprint.y)))
		if info["locked"]:
			parts.append("[color=#%s]%s[/color]" % [BLOCKED.to_html(false), needs_text(_sim, def)])
	var ld: LinkDef = _sim.data.links.get(id) as LinkDef
	if ld != null:
		parts.append(_pair("Longest", "%d m" % roundi(ld.max_length)))
	var price_color: Color = info["price_color"]
	if not info["locked"]:
		parts.append("[color=#%s]%s[/color]" % [price_color.to_html(false), info["price"]])
	_detail_rows.text = "      ".join(parts)


func _pair(label: String, value: String) -> String:
	return "[color=#%s]%s[/color]  %s" % [MUTED.to_html(false), label, value]


func _show_keys() -> void:
	var keys: Array = [["Wheel", "Pick"]]
	if _tool.selected_upgrade() != null:
		keys.append(["LMB", "Buy"])
	elif _tool.selected_link() != null:
		keys.append(["LMB", "Start at a port"])
	else:
		keys.append_array([["LMB", "Place"], ["R", "Rotate"]])
	keys.append_array([["RMB", "Remove"], ["Tab", "Cursor"], ["B", "Close"]])
	var out: PackedStringArray = []
	for k: Array in keys:
		out.append("%s [color=#%s]%s[/color]" % [PromptText.cap(k[0]), MUTED.to_html(false), k[1]])
	_keys.text = "[center]%s[/center]" % "     ".join(out)


func _label(size: int, color: Color) -> Label:
	var l: Label = Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _rich(size: int) -> RichTextLabel:
	var r: RichTextLabel = RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.autowrap_mode = TextServer.AUTOWRAP_OFF
	r.scroll_active = false
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	return r


func _style(bg: Color, edge: Color, width: int, radius: int, pad: Vector2) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y
	s.content_margin_bottom = pad.y
	return s
