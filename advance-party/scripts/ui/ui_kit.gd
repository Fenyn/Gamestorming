## Lookups the HUD and the screens share: icons, backpack totals, what the backpack can pay for and
## which power network to show.
extends RefCounted

const ICON_DIR: String = "res://assets/ui/icons/"
const POWER_KINDS: Array[StringName] = [&"generator", &"battery", &"pole"]
const FLUID_KINDS: Array[StringName] = [&"pipe", &"tank"]

static var _icons: Dictionary = {}


## The rendered icon for a machine, item or fluid id, or null when there is none yet. An item whose
## id is a machine id uses the machine icon.
static func icon(data: GameData, id: StringName) -> Texture2D:
	if id == &"":
		return null
	if _icons.has(id):
		return _icons[id]
	var folder: String = "items"
	if data != null and data.machines.has(id):
		folder = "machines"
	elif data != null and data.is_fluid(id):
		folder = "fluids"
	var path: String = "%s%s/%s.png" % [ICON_DIR, folder, id]
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path) as Texture2D
	if tex != null:
		_icons[id] = tex
	return tex


## Sends `cmd` and reports a refusal on EventBus.command_refused, as build mode does.
static func send(cmd: Dictionary) -> Dictionary:
	var r: Dictionary = Game.send(cmd)
	if not bool(r.get("ok", false)):
		EventBus.command_refused.emit(StringName(str(r.get("error", ""))), r)
	return r


## Draws `label` in WarnLabel's colour while `on`, keeping its own size and outline.
static func warn(label: Label, on: bool) -> void:
	if on == label.has_theme_color_override(&"font_color"):
		return
	if on:
		label.add_theme_color_override(&"font_color", label.get_theme_color(&"font_color", &"WarnLabel"))
	else:
		label.remove_theme_color_override(&"font_color")


static func is_warned(label: Label) -> bool:
	return label.has_theme_color_override(&"font_color")


## Item id to total held in the backpack.
static func backpack_counts(sim: Sim) -> Dictionary:
	var out: Dictionary = {}
	if sim == null:
		return out
	for slot: Dictionary in sim.backpack_slots():
		var item: StringName = slot["item"]
		if item == &"":
			continue
		out[item] = int(out.get(item, 0)) + int(slot["count"])
	return out


## True when placing `def_id` now builds at once: the backpack holds the packed machine or every
## part of its cost.
static func can_pay(data: GameData, counts: Dictionary, def_id: StringName) -> bool:
	if int(counts.get(def_id, 0)) > 0:
		return true
	var def: GameData.MachineDef = data.machine(def_id) if data != null else null
	if def == null:
		return false
	for key: Variant in def.cost:
		if int(counts.get(StringName(key), 0)) < int(def.cost[key]):
			return false
	return true


## True when entity `id` is built, its def draws power, and the last power solve gave it none.
static func unpowered(sim: Sim, id: int) -> bool:
	if sim == null or id <= 0 or not sim.is_built(id):
		return false
	var def: GameData.MachineDef = sim.def_of(id)
	return def != null and def.power_kw > 0.0 and sim.satisfaction(id) <= 0.0


## The power network entity `id` is on, or else the one whose id is nearest to it; {} when there
## is no network.
static func network_for(sim: Sim, id: int) -> Dictionary:
	if sim == null:
		return {}
	var net: int = sim.network_of(id) if id > 0 else 0
	var best: Dictionary = {}
	var best_gap: int = -1
	for row: Dictionary in sim.power_networks():
		if net != 0 and int(row["id"]) == net:
			return row
		var gap: int = absi(int(row["id"]) - id)
		if best_gap < 0 or gap < best_gap:
			best_gap = gap
			best = row
	return best


## Sets `scroll`'s height to whole rows of `list` (a VBoxContainer or GridContainer of rows of one
## height): every row it has, up to `max_rows`, so the scroll edge never cuts a row. Returns the
## rows shown.
static func fit_rows(scroll: ScrollContainer, list: Container, max_rows: int) -> int:
	var columns: int = maxi((list as GridContainer).columns, 1) if list is GridContainer else 1
	var sep: float = float(list.get_theme_constant(&"v_separation" if list is GridContainer else &"separation"))
	var row_h: float = 0.0
	var count: int = 0
	for c: Node in list.get_children():
		var ctl: Control = c as Control
		if ctl == null or not ctl.visible:
			continue
		count += 1
		row_h = maxf(row_h, ctl.get_combined_minimum_size().y)
	var rows: int = mini(ceili(float(count) / float(columns)), max_rows)
	var h: float = rows * row_h + maxf(rows - 1, 0) * sep
	if scroll.custom_minimum_size.y != h:
		scroll.custom_minimum_size.y = h
	return rows


## Keeps a centre-anchored screen at the size its contents need, growing or shrinking, centred in
## `area` (global), or on its anchor when `area` is empty.
static func centre_fit(c: Control, area: Rect2 = Rect2()) -> void:
	var want: Vector2 = c.get_combined_minimum_size()
	var centre: Vector2 = Vector2.ZERO
	var parent: Control = c.get_parent_control()
	if area.has_area() and parent != null:
		centre = (area.get_center() - parent.get_global_rect().get_center()).round()
	var left: float = centre.x - roundf(want.x * 0.5)
	var top: float = centre.y - roundf(want.y * 0.5)
	if c.size.is_equal_approx(want) and c.offset_left == left and c.offset_top == top:
		return
	c.offset_left = left
	c.offset_right = left + want.x
	c.offset_top = top
	c.offset_bottom = top + want.y


## Which panel the machine panel shows for entity `id`: &"machine" for anything Sim.machine_view
## covers, &"power" for generators, batteries and poles, &"fluid" for pipes and tanks, &"" for none.
static func panel_kind(sim: Sim, id: int) -> StringName:
	if sim == null:
		return &""
	var e: Dictionary = sim.entity(id)
	if e.is_empty() or not bool(e.get("built", false)):
		return &""
	if not sim.machine_view(id).is_empty():
		return &"machine"
	var def: GameData.MachineDef = sim.data.machine(e["def"])
	if def == null:
		return &""
	if POWER_KINDS.has(def.kind):
		return &"power"
	if FLUID_KINDS.has(def.kind):
		return &"fluid"
	return &""


## The icon for what a recipe makes: its first output.
static func recipe_icon(data: GameData, recipe_id: StringName) -> Texture2D:
	var r: GameData.RecipeDef = data.recipe(recipe_id) if data != null else null
	if r == null:
		return null
	for key: Variant in r.outputs:
		return icon(data, StringName(key))
	return null


## The power network row (Sim.power_networks) that entity `id` is on, or {} when it is on none.
static func power_network_of(sim: Sim, id: int) -> Dictionary:
	if sim == null:
		return {}
	var net: int = sim.network_of(id)
	if net == 0:
		return {}
	for row: Dictionary in sim.power_networks():
		if int(row["id"]) == net:
			return row
	return {}


## Unlocked machines the player can place, in data order.
static func placeable_machines(sim: Sim) -> Array[StringName]:
	var out: Array[StringName] = []
	if sim == null:
		return out
	for id: StringName in sim.data.machines:
		var def: GameData.MachineDef = sim.data.machines[id]
		if def.fixed:
			continue
		if sim.is_machine_unlocked(id):
			out.append(id)
	return out
